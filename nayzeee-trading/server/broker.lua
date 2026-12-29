-- Accounts, margin, order matching, brackets, liquidation, risk limits and journaling.
-- Prices always come from the live book; the client only ever sends intent.

Broker = {
    accounts = {},   -- id -> account
    byOwner = {},    -- owner -> { [id] = account }
    online = {},     -- owner -> src
    working = {},    -- symbol -> { [id] = order }
    dirty = {},
    nextOrderId = 0,
}

local TRADING, MARGIN = Config.Trading, Config.Margin
local GAME_DAY = Config.GameDayMinutes * 60
local TYPES = { market = true, limit = true, stop = true, stop_limit = true, trail = true }
local TIFS = { day = true, gtc = true, ioc = true, fok = true }
local SNAPSHOT_BARS = 70

local abs, min, max, floor = math.abs, math.min, math.max, math.floor
local roundTo, floorTo, cents, notional = TradeMath.roundTo, TradeMath.floorTo, TradeMath.cents, TradeMath.notional

-- ── helpers ─────────────────────────────────────────────────────

local function positive(v)
    v = tonumber(v)
    if not v or v ~= v or v <= 0 or v == math.huge then return nil end
    return v
end

local function market(symbol) return MarketEngine.bySymbol[symbol] end
local function mark(s) return (s.bid + s.ask) / 2 end
local function signOf(side) return side == 'buy' and 1 or -1 end
local function opposite(side) return side == 'buy' and 'sell' or 'buy' end
local function remaining(o) return o.qty - o.filled end

local function send(owner, event, payload)
    local src = Broker.online[owner]
    if src then TriggerClientEvent(event, src, payload) end
end

local function notifyAway(owner, title, message)
    local src = Broker.online[owner]
    if src then Config.PhoneHook(src, title, message) end
end

local function touch(a) Broker.dirty[a.id] = a end

-- ── account maths ───────────────────────────────────────────────

function Broker.unrealized(a)
    local total = 0
    for symbol, pos in pairs(a.positions) do
        local s = market(symbol)
        total = total + TradeMath.pnl(s.inst, pos.avg, mark(s), pos.qty)
    end
    return total
end

function Broker.equity(a) return a.balance + Broker.unrealized(a) end

function Broker.leverage(a, class)
    if a.kind == 'cash' then return 1 end
    if a.kind == 'margin' and a.balance < Config.Accounts.margin.minEquity then return 1 end
    return class.leverage
end

local function costBasis(a)
    local total = 0
    for symbol, pos in pairs(a.positions) do total = total + notional(market(symbol).inst, pos.qty, pos.avg) end
    return total
end

function Broker.marginUsed(a)
    if a.kind == 'cash' then return costBasis(a) end
    local total = 0
    for symbol, pos in pairs(a.positions) do
        local s = market(symbol)
        total = total + TradeMath.initialMargin(s.class, s.inst, pos.qty, mark(s), Broker.leverage(a, s.class))
    end
    return total
end

function Broker.maintenance(a)
    if a.kind == 'cash' then return 0 end
    local total = 0
    for symbol, pos in pairs(a.positions) do
        local s = market(symbol)
        total = total + TradeMath.maintenanceMargin(s.class, s.inst, pos.qty, mark(s))
    end
    return total
end

local function unsettled(a, now)
    local list, total = a.meta.unsettled, 0
    if not list then return 0 end
    for i = #list, 1, -1 do
        if list[i][2] <= now then table.remove(list, i) else total = total + list[i][1] end
    end
    return total
end

-- Money available for new positions.
function Broker.available(a)
    if a.kind ~= 'cash' then return Broker.equity(a) - Broker.marginUsed(a) end
    local free, now = a.balance - costBasis(a), os.time()
    if (a.meta.restrictedUntil or 0) > now then free = free - unsettled(a, now) end
    return free
end

function Broker.withdrawable(a)
    if a.kind == 'cash' then return max(0, a.balance - costBasis(a) - unsettled(a, os.time())) end
    return max(0, min(a.balance, Broker.available(a)))
end

local function growth(a, s, signed)
    local pos = a.positions[s.sym]
    local current = pos and pos.qty or 0
    return abs(current + signed) - abs(current), current
end

local function reduces(a, symbol, signed)
    local pos = a.positions[symbol]
    return pos ~= nil and pos.qty * signed < 0 and abs(signed) <= abs(pos.qty) + 1e-9
end

function Broker.canAfford(a, s, signed, price)
    local grows, current = growth(a, s, signed)
    if grows <= 1e-9 then return true end
    -- flipping frees the margin of the old side first
    local opens = current * signed < 0 and abs(current + signed) or abs(signed)
    local freed = current * signed < 0 and notional(s.inst, current, price) or 0
    local leverage = Broker.leverage(a, s.class)
    local need = (notional(s.inst, opens, price) - freed) / leverage + max(0, TradeMath.fee(s.class, s.inst, signed, price, false))
    return need <= Broker.available(a) + 1e-6
end

-- ── risk limits ─────────────────────────────────────────────────

local function entryBlock(a, now)
    if a.status == 'failed' then return 'This account has been closed' end
    if a.meta.lockedDay and a.meta.lockedDay == MarketEngine.dayKey then return 'Daily loss limit reached. Entries unlock next session' end
    if (a.meta.cooldownUntil or 0) > now then
        return ('Cooldown after losses: %d min left'):format(math.ceil((a.meta.cooldownUntil - now) / 60))
    end
    return nil
end

local function guardrails(a, s, signed, reference, stopLoss)
    local risk = a.meta.risk or {}
    local pos = a.positions[s.sym]
    local size = notional(s.inst, (pos and pos.qty or 0) + signed, reference)
    if risk.maxPosition and size > risk.maxPosition then return ('Above your position limit of $%d'):format(risk.maxPosition) end
    if risk.maxRisk then
        if not stopLoss then return 'Your risk rules require a stop loss on every entry' end
        local loss = abs(TradeMath.pnl(s.inst, reference, stopLoss, signed))
        if loss > risk.maxRisk + 0.01 then return ('This trade risks $%.0f, above your limit of $%d'):format(loss, risk.maxRisk) end
    end
    return nil
end

function Broker.setRisk(a, input)
    if a.meta.lockedDay == MarketEngine.dayKey then return false, 'Limits cannot be changed while you are locked out' end
    local risk = {}
    for _, key in ipairs({ 'maxDailyLoss', 'maxPosition', 'maxRisk', 'lossStreak', 'cooldownMinutes' }) do
        local value = positive(input[key])
        if value then risk[key] = floor(min(value, 1e9)) end
    end
    if risk.lossStreak and not risk.cooldownMinutes then risk.cooldownMinutes = 15 end
    a.meta.risk = risk
    Database.commit({ Database.accountStatement(a) })
    touch(a)
    return true
end

-- ── loading ─────────────────────────────────────────────────────

local function track(o)
    local a = Broker.accounts[o.accountId]
    a.orders[o.id] = o
    Broker.working[o.sym] = Broker.working[o.sym] or {}
    Broker.working[o.sym][o.id] = o
end

local function untrack(o)
    local a = Broker.accounts[o.accountId]
    if a then a.orders[o.id] = nil end
    if Broker.working[o.sym] then Broker.working[o.sym][o.id] = nil end
end

local function touchDay(a)
    if a.dayKey == MarketEngine.dayKey then return end
    a.dayStart, a.dayKey = Broker.equity(a), MarketEngine.dayKey
    Database.commit({ Database.accountStatement(a) })
end

local function hydrate(a)
    if Broker.accounts[a.id] then return Broker.accounts[a.id] end
    Broker.accounts[a.id] = a
    for symbol, pos in pairs(Database.positionsOf(a.id)) do
        if market(symbol) then a.positions[symbol] = pos end
    end
    for _, o in ipairs(Database.workingOrders(a.id)) do
        if market(o.sym) then track(o) end
    end
    touchDay(a)
    return a
end

function Broker.init()
    Broker.nextOrderId = Database.maxOrderId()
    for _, a in ipairs(Database.exposedAccounts()) do hydrate(a) end
end

function Broker.loadOwner(owner)
    if Broker.byOwner[owner] then return Broker.byOwner[owner] end
    local set = {}
    for _, a in ipairs(Database.accountsOf(owner)) do
        local loaded = hydrate(a)
        set[loaded.id] = loaded
    end
    Broker.byOwner[owner] = set
    return set
end

function Broker.unload(owner)
    local set = Broker.byOwner[owner]
    if not set then return end
    Broker.byOwner[owner] = nil
    for id, a in pairs(set) do
        if not next(a.positions) and not next(a.orders) then Broker.accounts[id] = nil end
    end
end

function Broker.openAccount(owner, kind, balance, meta)
    local a = Database.createAccount(owner, kind, balance, meta)
    if not a then return nil end
    a.dayKey = MarketEngine.dayKey
    Broker.accounts[a.id] = a
    Broker.byOwner[owner][a.id] = a
    touch(a)
    return a
end

-- ── snapshots ───────────────────────────────────────────────────

local ORDER_FIELDS = { 'id', 'sym', 'side', 'type', 'qty', 'filled', 'limit', 'stop', 'trail', 'trailPct', 'tif', 'role', 'group', 'sl', 'tps', 'triggered', 'created' }

local function orderView(o)
    local out = {}
    for _, key in ipairs(ORDER_FIELDS) do out[key] = o[key] end
    return out
end

local function planOf(a)
    for _, plan in ipairs(Config.Evaluations) do if plan.id == a.meta.plan then return plan end end
end

local function evaluationView(a)
    local plan = planOf(a)
    if not plan then return nil end
    local days, best, total = 0, 0, 0
    for _, pnl in pairs(a.meta.days or {}) do
        days, best, total = days + 1, max(best, pnl), total + pnl
    end
    return { plan = plan, funded = a.meta.funded or false, days = days, bestDay = best, dayTotal = total,
        floor = a.meta.funded and min(a.startBalance, a.peak - plan.trailing) or a.peak - plan.trailing,
        dailyFloor = a.dayStart - plan.maxDaily, paid = a.meta.paid or 0, failReason = a.meta.failReason }
end

function Broker.snapshot(a)
    touchDay(a)
    local positions, orders, now = {}, {}, os.time()
    for symbol, pos in pairs(a.positions) do
        positions[#positions + 1] = { sym = symbol, qty = pos.qty, avg = pos.avg, opened = pos.trade and pos.trade.opened, unsettledUntil = pos.trade and pos.trade.unsettledUntil }
    end
    for _, o in pairs(a.orders) do orders[#orders + 1] = orderView(o) end
    table.sort(positions, function(x, y) return x.sym < y.sym end)
    table.sort(orders, function(x, y) return x.id > y.id end)
    return {
        id = a.id, kind = a.kind, status = a.status, balance = a.balance, startBalance = a.startBalance,
        realized = a.realized, fees = a.fees, trades = a.trades, dayStart = a.dayStart, peak = a.peak,
        unsettled = unsettled(a, now), violations = a.meta.violations or 0, restrictedUntil = a.meta.restrictedUntil,
        washes = a.meta.washes or 0, risk = a.meta.risk or {}, streak = a.meta.streak or 0, cooldownUntil = a.meta.cooldownUntil,
        locked = a.meta.lockedDay == MarketEngine.dayKey, marginCallAt = a.marginCallAt, resetAt = a.meta.resetAt or 0,
        evaluation = evaluationView(a), positions = positions, orders = orders,
    }
end

function Broker.flush()
    for id, a in pairs(Broker.dirty) do
        Broker.dirty[id] = nil
        if Broker.accounts[id] then send(a.owner, 'trading:account', Broker.snapshot(a)) end
    end
end

-- ── order lifecycle ─────────────────────────────────────────────

local function newOrder(a, spec)
    Broker.nextOrderId = Broker.nextOrderId + 1
    local now = os.time()
    spec.id, spec.accountId, spec.filled, spec.status = Broker.nextOrderId, a.id, 0, 'working'
    spec.created, spec.updated, spec.tif = now, now, spec.tif or 'gtc'
    return spec
end

local function announce(a, o, kind, reason)
    send(a.owner, 'trading:order', { account = a.id, kind = kind, id = o.id, sym = o.sym, side = o.side, type = o.type, qty = o.qty, filled = o.filled, role = o.role, reason = reason })
end

function Broker.finish(a, o, status, reason, quiet)
    o.status, o.reason, o.updated = status, reason, os.time()
    untrack(o)
    Database.commit({ Database.orderStatement(o) })
    if not quiet then announce(a, o, status, reason) end
    touch(a)
end

local function eachInGroup(a, group, fn)
    local list = {}
    for _, o in pairs(a.orders) do if o.group == group then list[#list + 1] = o end end
    table.sort(list, function(x, y) return x.id < y.id end)
    for _, o in ipairs(list) do fn(o) end
end

local function addExit(a, parent, spec)
    spec.sym, spec.side, spec.group, spec.tif = parent.sym, opposite(parent.side), parent.id, 'gtc'
    local o = newOrder(a, spec)
    track(o)
    return o
end

-- Keeps the attached stop and targets equal to what the entry has filled so far.
local function syncBracket(a, entry, added, unit)
    if not entry.sl and not entry.tps then return end
    local s, stop, targets = market(entry.sym), nil, {}
    eachInGroup(a, entry.id, function(o)
        if o.role == 'sl' then stop = o elseif o.role == 'tp' then targets[o.pct .. ':' .. (o.limit or 0)] = o end
    end)
    if entry.sl then
        if stop then stop.qty = stop.qty + added else stop = addExit(a, entry, { type = 'stop', role = 'sl', stop = entry.sl, qty = added }) end
        unit[#unit + 1] = Database.orderStatement(stop)
    end
    local assigned = 0
    for i, target in ipairs(entry.tps or {}) do
        local qty = i == #entry.tps and entry.filled - assigned or floorTo(entry.filled * target.pct, s.inst.qtyStep)
        assigned = assigned + qty
        local o = targets[target.pct .. ':' .. target.price]
        if o then o.qty = qty elseif qty > 0 then o = addExit(a, entry, { type = 'limit', role = 'tp', limit = target.price, pct = target.pct, qty = qty }) end
        if o then unit[#unit + 1] = Database.orderStatement(o) end
    end
end

local function takeSnapshot(s, trade)
    local ring, bars = s.candles['1m'], {}
    local from = max(1, #ring - SNAPSHOT_BARS + 1)
    for i = from, #ring do
        if ring[i][1] >= trade.opened - 1800 then
            local c = ring[i]
            bars[#bars + 1] = { c[1], c[2], c[3], c[4], c[5] }
        end
    end
    return { tf = '1m', bars = bars, entryBars = trade.entryBars }
end

local function closeTrade(a, s, trade, now, unit)
    trade.closed, trade.snapshot = now, takeSnapshot(s, trade)
    trade.realized, trade.fees = cents(trade.realized), cents(trade.fees)
    unit[#unit + 1] = Database.journalStatement(a.id, s.sym, trade)
    Logs.trade(a, s.sym, trade)

    local net, risk = trade.realized - trade.fees, a.meta.risk or {}
    a.meta.streak = net < 0 and (a.meta.streak or 0) + 1 or 0
    if risk.lossStreak and a.meta.streak >= risk.lossStreak then
        a.meta.cooldownUntil, a.meta.streak = now + risk.cooldownMinutes * 60, 0
        send(a.owner, 'trading:notice', { kind = 'warning', title = 'Cooldown started', text = ('%d losses in a row. New entries pause for %d minutes.'):format(risk.lossStreak, risk.cooldownMinutes) })
    end
    if a.kind == 'evaluation' then
        a.meta.days = a.meta.days or {}
        a.meta.days[MarketEngine.dayKey] = cents((a.meta.days[MarketEngine.dayKey] or 0) + net)
    end
end

local function newTrade(s, side, now)
    local ring, bars = s.candles['1m'], {}
    for i = max(1, #ring - 29), #ring do bars[#bars + 1] = { ring[i][1], ring[i][2], ring[i][3], ring[i][4], ring[i][5] } end
    return { side = side, opened = now, entryQty = 0, entryCost = 0, exitQty = 0, exitCost = 0, maxQty = 0, realized = 0, fees = 0, mfe = 0, mae = 0, entryBars = bars }
end

-- Settlement and good-faith rules for cash accounts.
local function settleCash(a, pos, closing, cost, proceeds, now)
    if closing then
        a.meta.unsettled = a.meta.unsettled or {}
        table.insert(a.meta.unsettled, { cents(proceeds), now + Config.Accounts.cash.settlementGameDays * GAME_DAY })
        if pos.trade.unsettledUntil and pos.trade.unsettledUntil > now then
            a.meta.violations = (a.meta.violations or 0) + 1
            pos.trade.unsettledUntil = nil
            local limit = Config.Accounts.cash.maxViolations
            local text = ('You sold shares bought with unsettled funds (%d of %d).'):format(a.meta.violations, limit)
            if a.meta.violations >= limit then
                a.meta.restrictedUntil, a.meta.violations = now + Config.Accounts.cash.restrictGameDays * GAME_DAY, 0
                text = 'Too many violations. You can only trade settled cash for a while.'
            end
            send(a.owner, 'trading:notice', { kind = 'warning', title = 'Good-faith violation', text = text })
        end
        return
    end
    local settled = a.balance - costBasis(a) - unsettled(a, now)
    if cost > settled + 0.01 then
        local latest = now
        for _, item in ipairs(a.meta.unsettled or {}) do latest = max(latest, item[2]) end
        pos.trade.unsettledUntil = latest
    end
end

-- Books one execution. Everything it changes is committed in a single transaction.
function Broker.applyFill(a, o, qty, price, isMaker)
    local s, now, unit = market(o.sym), os.time(), {}
    local inst, direction = s.inst, signOf(o.side)
    local left, feeTotal, realizedTotal = qty, 0, 0
    local flips = false

    while left > 1e-9 do
        local pos = a.positions[o.sym]
        local closing = pos ~= nil and pos.qty * direction < 0
        local part = closing and min(left, abs(pos.qty)) or left
        local fee = TradeMath.fee(s.class, inst, part, price, isMaker)
        local realized = 0

        if closing then
            realized = TradeMath.pnl(inst, pos.avg, price, -direction * part)
            local trade = pos.trade
            trade.exitQty, trade.exitCost = trade.exitQty + part, trade.exitCost + part * price
            trade.realized, trade.fees = trade.realized + realized, trade.fees + fee
            if a.kind == 'cash' then settleCash(a, pos, true, 0, notional(inst, part, pos.avg) + realized - fee, now) end
            if realized < 0 then
                a.meta.lossAt = a.meta.lossAt or {}
                a.meta.lossAt[o.sym] = { now, cents(-realized) }
            end
            pos.qty = roundTo(pos.qty + direction * part, inst.qtyStep)
            if pos.qty == 0 then
                a.positions[o.sym] = nil
                closeTrade(a, s, trade, now, unit)
                flips = left - part > 1e-9
            end
        else
            if not pos then pos = { qty = 0, avg = price, trade = newTrade(s, direction > 0 and 'long' or 'short', now) } end
            if a.kind == 'cash' then settleCash(a, pos, false, notional(inst, part, price) + fee, 0, now) end
            local held = abs(pos.qty)
            pos.avg = (held * pos.avg + part * price) / (held + part)
            pos.qty = roundTo(pos.qty + direction * part, inst.qtyStep)
            a.positions[o.sym] = pos
            local trade = pos.trade
            trade.entryQty, trade.entryCost, trade.fees = trade.entryQty + part, trade.entryCost + part * price, trade.fees + fee
            trade.maxQty = max(trade.maxQty, abs(pos.qty))
            local loss = a.meta.lossAt and a.meta.lossAt[o.sym]
            if loss and now - loss[1] <= Config.WashSaleGameDays * GAME_DAY then
                a.meta.washes, trade.wash = cents((a.meta.washes or 0) + loss[2]), true
                a.meta.lossAt[o.sym] = nil
            end
        end

        a.balance, a.realized, a.fees = a.balance + realized - fee, a.realized + realized, a.fees + fee
        feeTotal, realizedTotal, left = feeTotal + fee, realizedTotal + realized, left - part
    end

    a.trades = a.trades + 1
    o.avgFill = ((o.avgFill or 0) * o.filled + price * qty) / (o.filled + qty)
    o.filled, o.updated = roundTo(o.filled + qty, inst.qtyStep), now

    local done = remaining(o) <= inst.qtyStep * 0.5
    if done then o.status = 'filled' untrack(o) end

    if not o.role then
        syncBracket(a, o, qty, unit)
    elseif o.role == 'tp' then
        eachInGroup(a, o.group, function(other)
            if other.role ~= 'sl' then return end
            other.qty = roundTo(other.qty - qty, inst.qtyStep)
            if remaining(other) <= 0 then Broker.finish(a, other, 'cancelled', 'Targets filled', true)
            else unit[#unit + 1] = Database.orderStatement(other) end
        end)
    end
    if not a.positions[o.sym] or flips then
        -- flat: exit orders have nothing left to protect
        for _, other in pairs(a.orders) do
            if other.sym == o.sym and other.role and other.id ~= o.id and other.group ~= o.id then Broker.finish(a, other, 'cancelled', 'Position closed', true) end
        end
    end

    unit[#unit + 1] = Database.accountStatement(a)
    unit[#unit + 1] = Database.positionStatement(a.id, o.sym, a.positions[o.sym])
    unit[#unit + 1] = Database.orderStatement(o)
    unit[#unit + 1] = Database.fillStatement({ accountId = a.id, orderId = o.id, sym = o.sym, side = o.side, qty = qty, price = price, fee = feeTotal, realized = realizedTotal, maker = isMaker, time = now })
    Database.commit(unit)

    send(a.owner, 'trading:fill', {
        account = a.id, id = o.id, sym = o.sym, side = o.side, type = o.type, role = o.role, qty = qty, price = price,
        fee = feeTotal, realized = realizedTotal, maker = isMaker, done = done, left = done and 0 or remaining(o), time = now,
        flat = a.positions[o.sym] == nil,
    })
    if o.role == 'sl' and done then notifyAway(a.owner, 'Stopped out', ('%s closed at %s'):format(o.sym, price)) end
    touch(a)
end

-- ── matching ────────────────────────────────────────────────────

local function queueAhead(s, o)
    local levels = o.side == 'buy' and s.bids or s.asks
    for _, level in ipairs(levels) do
        if abs(level[1] - o.limit) < s.tick * 0.5 then return level[2] end
    end
    local better = (o.limit - levels[1][1]) * signOf(o.side) > 0
    return better and 0 or levels[#levels][2]
end

local function liquidityWithin(s, side, limit)
    local levels, direction, total = side == 'buy' and s.asks or s.bids, signOf(side), 0
    for _, level in ipairs(levels) do
        if not limit or (limit - level[1]) * direction >= -1e-9 then total = total + level[2] end
    end
    return total
end

-- Exit orders can never open or flip a position. Returns false when the order is gone.
local function clampExit(a, o)
    if not o.role then return true end
    local pos = a.positions[o.sym]
    if not pos or pos.qty * signOf(o.side) >= 0 then
        Broker.finish(a, o, 'cancelled', 'Position closed', true)
        return false
    end
    if remaining(o) > abs(pos.qty) then o.qty = o.filled + abs(pos.qty) end
    return true
end

local function guardFill(a, s, o, qty, price)
    if o.role or reduces(a, o.sym, signOf(o.side) * qty) then return true end
    if Broker.canAfford(a, s, signOf(o.side) * qty, price) then return true end
    Broker.finish(a, o, 'rejected', 'Insufficient buying power')
    return false
end

-- Takes liquidity now. Used by market orders and marketable limits.
local function take(a, s, o, limit)
    if not guardFill(a, s, o, remaining(o), o.side == 'buy' and s.ask or s.bid) then return end
    local filled, average = MarketEngine.consume(s, o.side, remaining(o), limit)
    if filled > 0 then Broker.applyFill(a, o, filled, average, false) end
end

local function crosses(s, o) return o.side == 'buy' and s.ask <= o.limit or o.side == 'sell' and s.bid >= o.limit end

-- A resting limit order trades when the market comes to it or eats through its queue.
local function rest(a, s, o)
    local buying = o.side == 'buy'
    local best = buying and s.bid or s.ask
    local flow = buying and s.soldVolume or s.boughtVolume
    local qty = 0
    if crosses(s, o) then
        qty = min(remaining(o), liquidityWithin(s, o.side, o.limit))
    elseif abs(o.limit - best) < s.tick * 0.5 then
        o.queue = (o.queue or queueAhead(s, o)) - flow
        if o.queue < 0 then qty, o.queue = min(remaining(o), -o.queue), 0 end
    elseif (o.limit - best) * signOf(o.side) > 0 then
        qty = min(remaining(o), flow)
    end
    qty = floorTo(qty, s.inst.qtyStep)
    if qty <= 0 or not guardFill(a, s, o, qty, o.limit) then return end
    Broker.applyFill(a, o, qty, o.limit, true)
end

local function updateTrail(a, s, o)
    local distance = o.trailPct and s.last * o.trailPct / 100 or o.trail
    local level = roundTo(s.last + signOf(o.side) * distance, s.tick)
    if not o.stop or (o.stop - level) * signOf(o.side) > 0 then
        o.stop = level
        touch(a)
    end
end

local function triggered(s, o)
    if o.side == 'buy' then return s.last >= o.stop - 1e-9 end
    return s.last <= o.stop + 1e-9
end

local function process(a, s, o, isNew)
    if not MarketEngine.isTrading(s) or not clampExit(a, o) then return end

    if (o.type == 'stop' or o.type == 'stop_limit' or o.type == 'trail') and not o.triggered then
        if o.type == 'trail' then updateTrail(a, s, o) end
        if not triggered(s, o) then return end
        o.triggered = true
        if o.role == 'sl' then
            eachInGroup(a, o.group, function(other)
                if other.role == 'tp' then Broker.finish(a, other, 'cancelled', 'Stop triggered', true) end
            end)
        end
        announce(a, o, 'triggered')
        isNew = true
    end

    if o.type == 'limit' or o.type == 'stop_limit' then
        if isNew and crosses(s, o) then
            if o.tif == 'fok' and liquidityWithin(s, o.side, o.limit) < remaining(o) then
                return Broker.finish(a, o, 'cancelled', 'Could not fill completely')
            end
            take(a, s, o, o.limit)
        elseif not isNew then
            rest(a, s, o)
        end
        if o.status ~= 'working' then return end
        if isNew and (o.tif == 'ioc' or o.tif == 'fok') then return Broker.finish(a, o, 'cancelled', o.filled > 0 and 'Rest cancelled (IOC)' or 'Not marketable') end
        if isNew then o.queue = queueAhead(s, o) end
        return
    end

    if o.tif == 'fok' and isNew and liquidityWithin(s, o.side) < remaining(o) then
        return Broker.finish(a, o, 'cancelled', 'Could not fill completely')
    end
    take(a, s, o)
    if o.status == 'working' and o.tif == 'ioc' then Broker.finish(a, o, 'cancelled', 'Rest cancelled (IOC)') end
end

-- ── placing & managing orders ───────────────────────────────────

local function readTargets(s, input, side, reference)
    if type(input) ~= 'table' or #input == 0 then return nil end
    if #input > TRADING.maxTargets then return nil, 'Too many targets' end
    local out, sum = {}, 0
    for i, t in ipairs(input) do
        local price, pct = positive(type(t) == 'table' and t.price), positive(type(t) == 'table' and t.pct)
        if not price or not pct then return nil, 'Check your targets' end
        price = roundTo(price, s.tick)
        if (price - reference) * signOf(side) <= 0 then return nil, 'Take profit is on the wrong side of the entry' end
        out[i], sum = { price = price, pct = pct }, sum + pct
    end
    for _, t in ipairs(out) do t.pct = t.pct / sum end
    table.sort(out, function(x, y) return (y.price - x.price) * signOf(side) > 0 end)
    return out
end

local function readStop(s, input, side, reference)
    local stop = positive(input)
    if not stop then return nil end
    stop = roundTo(stop, s.tick)
    if (reference - stop) * signOf(side) <= 0 then return nil, 'Stop loss is on the wrong side of the entry' end
    return stop
end

function Broker.place(a, d)
    local s = type(d.symbol) == 'string' and market(d.symbol)
    if not s then return nil, 'Unknown symbol' end
    if (d.side ~= 'buy' and d.side ~= 'sell') or not TYPES[d.type] then return nil, 'Invalid order' end
    if a.kind == 'cash' and not Config.Accounts.cash.classes[s.classId] then return nil, s.class.label .. ' need a margin account' end

    local qty = floorTo(positive(d.qty) or 0, s.inst.qtyStep)
    if qty <= 0 then return nil, 'Enter a quantity' end
    local signed = signOf(d.side) * qty

    local limit, stop = positive(d.limit), positive(d.stop)
    local trail, trailPct = positive(d.trail), positive(d.trailPct)
    if d.join == true then limit = d.side == 'buy' and s.bid or s.ask end
    if (d.type == 'limit' or d.type == 'stop_limit') and not limit then return nil, 'Enter a limit price' end
    if (d.type == 'stop' or d.type == 'stop_limit') and not stop then return nil, 'Enter a stop price' end
    if d.type == 'trail' and not trail and not (trailPct and trailPct < 50) then return nil, 'Enter a trail amount' end
    limit, stop = limit and roundTo(limit, s.tick), stop and roundTo(stop, s.tick)
    if limit and limit <= 0 or stop and stop <= 0 then return nil, 'Invalid price' end

    local trading, why = MarketEngine.isTrading(s)
    if d.type == 'market' and not trading then return nil, why end
    if (d.type == 'stop' or d.type == 'stop_limit') and triggered(s, { side = d.side, stop = stop }) then
        return nil, d.side == 'buy' and 'A buy stop must be above the market' or 'A sell stop must be below the market'
    end

    local reference = limit or stop or (d.side == 'buy' and s.ask or s.bid)
    if notional(s.inst, qty, reference) > TRADING.maxNotional then return nil, 'Order is above the maximum order value' end

    local isExit = reduces(a, s.sym, signed)
    local sl, tps
    if not isExit then
        local blocked = entryBlock(a, os.time())
        if blocked then return nil, blocked end
        local pos = a.positions[s.sym]
        if (pos and pos.qty or 0) + signed < 0 and (a.kind == 'cash' or not s.class.short) then return nil, 'Short selling needs a margin account' end
        local err
        sl, err = readStop(s, d.sl, d.side, reference)
        if err then return nil, err end
        tps, err = readTargets(s, d.tps, d.side, reference)
        if err then return nil, err end
        err = guardrails(a, s, signed, reference, sl)
        if err then return nil, err end
        if not Broker.canAfford(a, s, signed, reference) then return nil, 'Insufficient buying power' end
    end

    local count = 0
    for _ in pairs(a.orders) do count = count + 1 end
    if count >= TRADING.maxWorking then return nil, 'Too many working orders' end

    local o = newOrder(a, {
        sym = s.sym, side = d.side, type = d.type, qty = qty, limit = limit, stop = stop,
        trail = trail and roundTo(trail, s.tick), trailPct = not trail and trailPct or nil,
        tif = TIFS[d.tif] and d.tif or 'day', sl = sl, tps = tps,
    })
    track(o)
    if d.type == 'trail' then updateTrail(a, s, o) end
    process(a, s, o, true)
    if o.status == 'working' then
        Database.commit({ Database.orderStatement(o) })
        announce(a, o, 'working')
    end
    touch(a)
    return o
end

-- Drag-to-modify from the chart, or edits from the order list.
function Broker.modify(a, d)
    local o = a.orders[tonumber(d.id)]
    if not o then return nil, 'Order is no longer working' end
    local s = market(o.sym)
    local limit, stop, qty = positive(d.limit), positive(d.stop), positive(d.qty)

    if limit and (o.type == 'limit' or o.type == 'stop_limit') then o.limit, o.queue = roundTo(limit, s.tick), nil end
    if stop and o.type ~= 'limit' and o.type ~= 'market' and not o.triggered then
        stop = roundTo(stop, s.tick)
        if triggered(s, { side = o.side, stop = stop }) then return nil, 'That stop would trigger immediately' end
        o.stop = stop
        if o.type == 'trail' then o.trail, o.trailPct = roundTo(abs(s.last - stop), s.tick), nil end
    end
    if qty and not o.role then
        qty = floorTo(qty, s.inst.qtyStep)
        if qty <= o.filled then return nil, 'Quantity is below what already filled' end
        if not reduces(a, o.sym, signOf(o.side) * (qty - o.filled)) and not Broker.canAfford(a, s, signOf(o.side) * (qty - o.filled), o.limit or o.stop) then
            return nil, 'Insufficient buying power'
        end
        o.qty = qty
    end
    -- brackets that are still waiting for their entry
    if not o.role and (d.sl or d.tps) then
        local reference = o.limit or o.stop
        local sl, err = readStop(s, d.sl, o.side, reference)
        if err then return nil, err end
        local tps
        tps, err = readTargets(s, d.tps, o.side, reference)
        if err then return nil, err end
        o.sl, o.tps = sl or o.sl, tps or o.tps
    end
    o.updated = os.time()
    process(a, s, o, o.type == 'limit')
    if o.status == 'working' then Database.commit({ Database.orderStatement(o) }) end
    touch(a)
    return o
end

-- Attaches a stop and targets to a position that is already open.
function Broker.protect(a, d)
    local pos = a.positions[d.symbol]
    if not pos then return nil, 'No open position' end
    local s, side = market(d.symbol), pos.qty > 0 and 'buy' or 'sell'
    local sl, err = readStop(s, d.sl, side, mark(s))
    if err then return nil, err end
    local tps
    tps, err = readTargets(s, d.tps, side, mark(s))
    if err then return nil, err end
    for _, o in pairs(a.orders) do
        if o.sym == d.symbol and o.role then Broker.finish(a, o, 'cancelled', 'Replaced', true) end
    end
    if not sl and not tps then return true end
    local unit = {}
    Broker.nextOrderId = Broker.nextOrderId + 1
    local parent = { id = Broker.nextOrderId, sym = d.symbol, side = side, filled = abs(pos.qty), sl = sl, tps = tps }
    syncBracket(a, parent, abs(pos.qty), unit)
    Database.commit(unit)
    touch(a)
    return true
end

function Broker.cancelAll(a, symbol, keepExits)
    local count = 0
    for _, o in pairs(a.orders) do
        if (not symbol or o.sym == symbol) and not (keepExits and o.role) then
            Broker.finish(a, o, 'cancelled', 'Cancelled', true)
            count = count + 1
        end
    end
    return count
end

local function marketOrder(a, symbol, side, qty, role)
    local o = newOrder(a, { sym = symbol, side = side, type = 'market', qty = qty, role = role, tif = 'gtc' })
    track(o)
    process(a, market(symbol), o, true)
    if o.status == 'working' then Database.commit({ Database.orderStatement(o) }) end
    return o
end

function Broker.reduce(a, symbol, fraction)
    local pos = a.positions[symbol]
    if not pos then return nil, 'No open position' end
    local s = market(symbol)
    local trading, why = MarketEngine.isTrading(s)
    if not trading then return nil, why end
    local qty = fraction >= 1 and abs(pos.qty) or max(s.inst.qtyStep, floorTo(abs(pos.qty) * fraction, s.inst.qtyStep))
    return marketOrder(a, symbol, pos.qty > 0 and 'sell' or 'buy', min(qty, abs(pos.qty)), 'exit')
end

function Broker.flatten(a, symbol)
    local closed, problem = 0, nil
    Broker.cancelAll(a, symbol)
    local symbols = {}
    for sym in pairs(a.positions) do if not symbol or sym == symbol then symbols[#symbols + 1] = sym end end
    for _, sym in ipairs(symbols) do
        local ok, err = Broker.reduce(a, sym, 1)
        if ok then closed = closed + 1 else problem = err end
    end
    return closed, problem
end

function Broker.reverse(a, symbol)
    local pos = a.positions[symbol]
    if not pos then return nil, 'No open position' end
    if a.kind == 'cash' and pos.qty > 0 then return nil, 'Short selling needs a margin account' end
    local blocked = entryBlock(a, os.time())
    if blocked then return nil, blocked end
    local s, qty = market(symbol), abs(pos.qty)
    local trading, why = MarketEngine.isTrading(s)
    if not trading then return nil, why end
    local side = pos.qty > 0 and 'sell' or 'buy'
    local err = guardrails(a, s, -pos.qty, mark(s), nil)
    if err and (a.meta.risk or {}).maxRisk then return nil, err end
    Broker.cancelAll(a, symbol)
    return marketOrder(a, symbol, side, qty * 2, nil)
end

-- Player limit orders shown in the depth ladder: price -> size.
function Broker.restingAt(symbol)
    local out = {}
    for _, o in pairs(Broker.working[symbol] or {}) do
        if o.type == 'limit' or (o.type == 'stop_limit' and o.triggered) then out[o.limit] = (out[o.limit] or 0) + remaining(o) end
    end
    return out
end

-- ── evaluations ─────────────────────────────────────────────────

local function failEvaluation(a, reason)
    Broker.flatten(a)
    a.status, a.meta.failReason = 'failed', reason
    Database.commit({ Database.accountStatement(a) })
    Logs.send('accounts', { title = a.meta.funded and 'Funded account lost' or 'Challenge failed', color = 'warn', owner = a.owner, fields = { { 'Challenge', planOf(a).label }, { 'Reason', reason } } })
    send(a.owner, 'trading:notice', { kind = 'error', title = a.meta.funded and 'Funded account closed' or 'Challenge failed', text = reason })
    touch(a)
end

local function checkEvaluation(a, equity)
    local plan = planOf(a)
    if not plan or a.status == 'failed' then return end
    if equity > a.peak then a.peak = equity end
    local view = evaluationView(a)
    if equity <= view.dailyFloor then return failEvaluation(a, 'Daily drawdown limit reached') end
    if equity <= view.floor then return failEvaluation(a, 'Trailing drawdown limit reached') end
    if a.meta.funded or next(a.positions) or next(a.orders) then return end
    local profit = a.balance - a.startBalance
    if profit < plan.target or view.days < plan.minDays or view.bestDay > profit * plan.consistency then return end
    a.meta.funded, a.meta.days = true, {}
    a.balance, a.peak, a.dayStart = a.startBalance, a.startBalance, a.startBalance
    Database.commit({ Database.accountStatement(a), Database.ledgerStatement(a.id, 'passed', 0, plan.label) })
    Logs.send('accounts', { title = 'Challenge passed', color = 'good', owner = a.owner, fields = { { 'Challenge', plan.label }, { 'Profit', Logs.money(profit) } } })
    send(a.owner, 'trading:notice', { kind = 'success', title = 'Challenge passed', text = ('You now trade a funded %s account with a %d%% profit split.'):format(plan.label, floor(plan.split * 100)) })
    touch(a)
end

function Broker.startEvaluation(owner, src, planId)
    local plan
    for _, p in ipairs(Config.Evaluations) do if p.id == planId then plan = p end end
    if not plan then return nil, 'Unknown challenge' end
    for _, a in pairs(Broker.byOwner[owner]) do
        if a.kind == 'evaluation' and a.status == 'active' then return nil, 'You already have an active challenge' end
    end
    if not Bridge.removeMoney(src, Config.Bank.account, plan.fee, 'Trading challenge fee') then return nil, 'You cannot afford the entry fee' end
    local a = Broker.openAccount(owner, 'evaluation', plan.size, { plan = plan.id, days = {} })
    if not a then
        Bridge.addMoney(src, Config.Bank.account, plan.fee, 'Trading challenge refund')
        return nil, 'Could not open the account'
    end
    Treasury.putIn(owner, plan.fee, false)   -- a cost of trading, so it lowers the taxable profit
    Database.commit({ Database.ledgerStatement(a.id, 'challenge fee', -plan.fee, plan.label), Treasury.statement(owner) })
    Logs.send('money', { title = 'Challenge started', owner = owner, src = src, fields = { { 'Challenge', plan.label }, { 'Fee', Logs.money(plan.fee) } } })
    return a
end

-- Shared by withdrawals and payouts: takes the money out of the account, holds back tax and
-- pays the bank. Everything is put back if the bank refuses. `apply` changes the account and
-- returns what is needed to undo it.
local function payToBank(a, src, amount, kind, note, apply)
    local books = Treasury.snapshot(a.owner)
    local undo = apply()
    local tax = Treasury.takeOut(a.owner, amount)
    if not Bridge.addMoney(src, Config.Bank.account, amount - tax, kind == 'payout' and 'Trading payout' or 'Brokerage withdrawal') then
        apply(undo)
        Treasury.restore(a.owner, books)
        return nil, 'Your bank rejected the transfer'
    end
    local unit = { Database.accountStatement(a), Database.ledgerStatement(a.id, kind, tax - amount, note), Treasury.statement(a.owner) }
    if tax > 0 then unit[#unit + 1] = Database.ledgerStatement(a.id, 'tax', -tax, 'Profit tax') end
    Database.commit(unit)
    touch(a)
    Treasury.collect(src, tax)
    Logs.transfer(kind == 'payout' and 'Challenge payout' or 'Withdrawal', a, src, amount, {
        { 'Amount', Logs.money(amount) }, { 'Tax', Logs.money(tax) }, { 'Paid to bank', Logs.money(amount - tax) }, { 'Account', a.kind }, { 'Left in account', Logs.money(a.balance) },
    }, 'warn')
    return { amount = amount, tax = tax, net = amount - tax }
end

function Broker.payout(a, src)
    local plan = planOf(a)
    if not plan or not a.meta.funded or a.status ~= 'active' then return nil, 'Only funded accounts can request payouts' end
    if next(a.positions) or next(a.orders) then return nil, 'Close your positions and orders first' end
    local profit = floor(a.balance - a.startBalance)
    if profit < Config.EvaluationMinPayout then return nil, ('You need at least $%d in profit'):format(Config.EvaluationMinPayout) end
    local view = evaluationView(a)
    if view.bestDay > profit * plan.consistency and view.days > 1 then return nil, 'Your best day is too large a share of your profit' end
    local paid = floor(profit * plan.split)
    if paid > Treasury.roomOut(a.owner) then   -- pay what today's limit allows; the rest stays in the account
        Treasury.refused(a, src, 'Take a payout', paid)
        paid = floor(Treasury.roomOut(a.owner))
        if paid <= 0 then return nil, 'You have reached your withdrawal limit for today' end
        profit = min(profit, math.ceil(paid / plan.split))
    end
    local paidOut, err = payToBank(a, src, paid, 'payout', plan.label, function(undo)
        if undo then
            a.balance, a.peak, a.dayStart, a.meta.days, a.meta.paid = undo[1], undo[2], undo[3], undo[4], undo[5]
            return
        end
        local before = { a.balance, a.peak, a.dayStart, a.meta.days, a.meta.paid }
        a.balance, a.meta.days, a.meta.paid = a.balance - profit, {}, (a.meta.paid or 0) + paid
        a.peak, a.dayStart = a.balance, a.balance
        return before
    end)
    return paidOut, err
end

-- ── cash movement ───────────────────────────────────────────────

function Broker.deposit(a, src, amount)
    if a.kind ~= 'cash' and a.kind ~= 'margin' then return nil, 'This account cannot be funded from your bank' end
    amount = floor(positive(amount) or 0)
    if amount < Config.Bank.minDeposit then return nil, ('The minimum deposit is $%d'):format(Config.Bank.minDeposit) end
    if amount > Config.Bank.maxDeposit then return nil, ('The most you can deposit at once is %s'):format(Logs.money(Config.Bank.maxDeposit)) end
    if amount > Treasury.roomIn(a.owner) then
        Treasury.refused(a, src, 'Deposit', amount)
        return nil, ('Above your daily deposit limit. %s left today'):format(Logs.money(Treasury.roomIn(a.owner)))
    end
    if not Bridge.removeMoney(src, Config.Bank.account, amount, 'Brokerage deposit') then return nil, 'Not enough money in your bank' end
    a.balance, a.dayStart, a.startBalance = a.balance + amount, a.dayStart + amount, a.startBalance + amount
    Treasury.putIn(a.owner, amount, true)
    Database.commit({ Database.accountStatement(a), Database.ledgerStatement(a.id, 'deposit', amount), Treasury.statement(a.owner) })
    touch(a)
    Logs.transfer('Deposit', a, src, amount, { { 'Amount', Logs.money(amount) }, { 'Account', a.kind }, { 'New balance', Logs.money(a.balance) } })
    return amount
end

function Broker.withdraw(a, src, amount)
    if a.kind ~= 'cash' and a.kind ~= 'margin' then return nil, 'This account cannot be withdrawn from' end
    amount = floor(positive(amount) or 0)
    if amount <= 0 then return nil, 'Enter an amount' end
    if amount > Broker.withdrawable(a) then return nil, 'Above your withdrawable cash' end
    if amount > Treasury.roomOut(a.owner) then
        Treasury.refused(a, src, 'Withdraw', amount)
        return nil, ('Above your daily withdrawal limit. %s left today'):format(Logs.money(Treasury.roomOut(a.owner)))
    end
    return payToBank(a, src, amount, 'withdraw', '', function(undo)
        local change = undo and amount or -amount
        a.balance, a.dayStart, a.startBalance = a.balance + change, a.dayStart + change, a.startBalance + change
        return true
    end)
end

function Broker.resetPaper(a)
    if a.kind ~= 'paper' then return nil, 'Only the paper account can be reset' end
    local wait = (a.meta.resetAt or 0) + Config.Accounts.paper.resetCooldown * 60 - os.time()
    if wait > 0 then return nil, ('Reset available in %d min'):format(math.ceil(wait / 60)) end
    Broker.cancelAll(a)
    local unit = {}
    for symbol in pairs(a.positions) do unit[#unit + 1] = Database.positionStatement(a.id, symbol, nil) end
    local start = Config.Accounts.paper.startingBalance
    a.positions, a.balance, a.startBalance, a.realized, a.fees, a.trades = {}, start, start, 0, 0, 0
    a.dayStart, a.peak, a.marginCallAt = start, start, nil
    a.meta = { risk = a.meta.risk, resetAt = os.time() }
    unit[#unit + 1] = Database.accountStatement(a)
    unit[#unit + 1] = Database.ledgerStatement(a.id, 'reset', start)
    Database.commit(unit)
    touch(a)
    return true
end

-- ── margin calls ────────────────────────────────────────────────

local function liquidate(a, s, why)
    local symbol = s.sym
    for _, o in pairs(a.orders) do if o.sym == symbol then Broker.finish(a, o, 'cancelled', 'Liquidation', true) end end
    Broker.reduce(a, symbol, 1)
    Logs.liquidation(a, symbol, why)
    send(a.owner, 'trading:margin', { account = a.id, stage = 'liquidated', sym = symbol, reason = why })
    notifyAway(a.owner, 'Position liquidated', ('%s was closed: %s'):format(symbol, why))
end

-- Closes the worst position first and stops as soon as the account is healthy again.
function Broker.liquidateUntilHealthy(a, why)
    Broker.cancelAll(a)
    for _ = 1, 50 do
        local maintenance = Broker.maintenance(a)
        if maintenance <= 0 or Broker.equity(a) >= maintenance then break end
        local worst, worstPnl
        for symbol, pos in pairs(a.positions) do
            local s = market(symbol)
            local pnl = TradeMath.pnl(s.inst, pos.avg, mark(s), pos.qty)
            if MarketEngine.isTrading(s) and (not worst or pnl < worstPnl) then worst, worstPnl = s, pnl end
        end
        if not worst then break end   -- everything left is halted or closed
        local before = a.positions[worst.sym].qty
        liquidate(a, worst, why)
        local pos = a.positions[worst.sym]
        if pos and pos.qty == before then break end
    end
end

local function checkMargin(a, equity, now)
    local maintenance = Broker.maintenance(a)
    if maintenance <= 0 or equity >= maintenance then
        if a.marginCallAt then
            a.marginCallAt = nil
            touch(a)
        end
        return
    end
    if equity < maintenance * MARGIN.instantRatio then
        a.marginCallAt = nil
        return Broker.liquidateUntilHealthy(a, 'equity fell far below maintenance')
    end
    if not a.marginCallAt then
        a.marginCallAt = now + MARGIN.callSeconds
        send(a.owner, 'trading:margin', { account = a.id, stage = 'call', at = a.marginCallAt, need = cents(maintenance - equity) })
        notifyAway(a.owner, 'Margin call', ('Add $%.0f or reduce within %d seconds'):format(maintenance - equity, MARGIN.callSeconds))
        touch(a)
    elseif now >= a.marginCallAt then
        a.marginCallAt = nil
        Broker.liquidateUntilHealthy(a, 'margin call expired')
        touch(a)
    end
end

-- ── clock-driven work ───────────────────────────────────────────

function Broker.chargeFunding(s, rate)
    if rate == 0 then return end
    for _, a in pairs(Broker.accounts) do
        local pos = a.positions[s.sym]
        if pos then
            local cost = cents((pos.qty > 0 and 1 or -1) * notional(s.inst, pos.qty, mark(s)) * rate)
            a.balance, a.fees, pos.trade.fees = a.balance - cost, a.fees + cost, pos.trade.fees + cost
            Database.commit({ Database.accountStatement(a), Database.ledgerStatement(a.id, 'funding', -cost, s.sym) })
            touch(a)
        end
    end
end

function Broker.onRollover()
    local swap = Config.Market.swapAnnual
    for _, a in pairs(Broker.accounts) do
        for _, o in pairs(a.orders) do
            if o.tif == 'day' and not o.role then Broker.finish(a, o, 'expired', 'Day order expired', true) end
        end
        for symbol, pos in pairs(a.positions) do
            local s = market(symbol)
            if s.classId == 'fx' then
                local cost = cents(notional(s.inst, pos.qty, mark(s)) * (swap[symbol] or swap.default) / 365)
                a.balance, a.fees, pos.trade.fees = a.balance - cost, a.fees + cost, pos.trade.fees + cost
                Database.commit({ Database.ledgerStatement(a.id, 'swap', -cost, symbol) })
            end
        end
        touchDay(a)
        touch(a)
    end
end

local function trackExtremes(a)
    for symbol, pos in pairs(a.positions) do
        local s, trade = market(symbol), pos.trade
        local pnl = trade.realized + TradeMath.pnl(s.inst, pos.avg, mark(s), pos.qty)
        if pnl > trade.mfe then trade.mfe = cents(pnl) elseif pnl < trade.mae then trade.mae = cents(pnl) end
    end
end

function Broker.tick(now)
    for symbol, orders in pairs(Broker.working) do
        if next(orders) then
            local s, ids = market(symbol), {}
            for id in pairs(orders) do ids[#ids + 1] = id end
            table.sort(ids)
            for _, id in ipairs(ids) do
                local o = orders[id]
                if o and o.status == 'working' then process(Broker.accounts[o.accountId], s, o, false) end
            end
        end
    end

    for _, a in pairs(Broker.accounts) do
        if next(a.positions) then
            trackExtremes(a)
            local equity = Broker.equity(a)
            checkMargin(a, equity, now)
            local risk = a.meta.risk
            if risk and risk.maxDailyLoss and a.meta.lockedDay ~= MarketEngine.dayKey and equity - a.dayStart <= -risk.maxDailyLoss then
                a.meta.lockedDay = MarketEngine.dayKey
                Broker.flatten(a)
                Database.commit({ Database.accountStatement(a) })
                send(a.owner, 'trading:notice', { kind = 'warning', title = 'Daily loss limit reached', text = 'Your positions were closed. New entries unlock next session.' })
            end
        end
        if a.kind == 'evaluation' then checkEvaluation(a, Broker.equity(a)) end
    end
end
