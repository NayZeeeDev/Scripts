-- Authoritative market: price model, order book, tape, candles, sessions and catalysts.

MarketEngine = {
    list = {},       -- instruments in config order
    bySymbol = {},
    viewers = {},    -- src -> { symbol = true } (symbols whose depth and tape they watch)
    news = {},
    calendar = {},
    session = 'open',
    dayKey = nil,
    ready = false,
}

local MARKET, SESSIONS = Config.Market, Config.Sessions
local DT = MARKET.tickMs / 1000
local HORIZON = MARKET.volHorizonMinutes * 60
local LEVELS = MARKET.bookLevels
local TIMEFRAMES, TF_ORDER = TradeMath.TIMEFRAMES, TradeMath.TF_ORDER
local FACTOR_VOL = { market = 0.009, coin = 0.030 }
local NEWS_KEEP, CALENDAR_KEEP = 60, 24

local random, sqrt, exp, log, abs = math.random, math.sqrt, math.exp, math.log, math.abs
local floor, max, min = math.floor, math.max, math.min
local roundTo = TradeMath.roundTo

local newsId, calendarId = 0, 0
local nextNews, nextEarnings, nextMacro, nextFunding, nextFlush = 0, 0, 0, 0, 0
local saveQueue = {}

-- ── helpers ─────────────────────────────────────────────────────

local function gauss()
    local u = random()
    if u < 1e-12 then u = 1e-12 end
    return sqrt(-2 * log(u)) * math.cos(6.283185307 * random())
end

local function between(range) return range[1] + random() * (range[2] - range[1]) end
local function clamp(v, lo, hi) return v < lo and lo or v > hi and hi or v end
local function sign(v) return v > 0 and 1 or v < 0 and -1 or 0 end

function MarketEngine.broadcast(event, payload)
    for src in pairs(MarketEngine.viewers) do TriggerClientEvent(event, src, payload) end
end

-- ── session clock ───────────────────────────────────────────────

local function localHour(t) return ((t + SESSIONS.utcOffset * 3600) % 86400) / 3600 end

local function within(hour, from, to)
    if from <= to then return hour >= from and hour < to end
    return hour >= from or hour < to
end

function MarketEngine.dayKeyAt(t)
    return os.date('!%Y-%m-%d', t + (SESSIONS.utcOffset - SESSIONS.dayStart) * 3600)
end

function MarketEngine.sessionAt(t)
    if not SESSIONS.enabled then return 'open' end
    if not SESSIONS.weekends then
        local day = tonumber(os.date('!%w', t + (SESSIONS.utcOffset - SESSIONS.dayStart) * 3600))
        if day == 0 or day == 6 then return 'closed' end
    end
    local hour = localHour(t)
    if within(hour, SESSIONS.open, SESSIONS.close) then return 'open' end
    if within(hour, SESSIONS.pre, SESSIONS.open) then return 'pre' end
    if within(hour, SESSIONS.close, SESSIONS.post) then return 'post' end
    return 'closed'
end

function MarketEngine.sessionInfo()
    local now = os.time()
    local info = { code = MarketEngine.session, enabled = SESSIONS.enabled }
    if not SESSIONS.enabled then return info end
    local hour, best = localHour(now), 24
    for _, mark in ipairs({ SESSIONS.pre, SESSIONS.open, SESSIONS.close, SESSIONS.post }) do
        local ahead = (mark - hour) % 24
        if ahead > 0 and ahead < best then best = ahead end
    end
    info.next = now + floor(best * 3600)
    return info
end

function MarketEngine.isTrading(s)
    if s.haltUntil > 0 then return false, s.sym .. ' is halted' end
    if s.class.always or MarketEngine.session ~= 'closed' then return true end
    return false, 'The equity market is closed'
end

local function isThin(s) return not s.class.always and MarketEngine.session ~= 'open' end

-- ── instruments ─────────────────────────────────────────────────

local function newState(index, inst)
    local class = Config.Classes[inst.class]
    local s = {
        index = index, sym = inst.symbol, name = inst.name, inst = inst, class = class, classId = inst.class,
        sector = inst.sector, tick = inst.tick, vol = inst.vol, beta = inst.beta or 1,
        mid = inst.price, anchor = inst.price, impact = 0, heat = 1,
        last = inst.price, bid = inst.price, ask = inst.price,
        bids = {}, asks = {}, prints = {},
        volume = 0, delta = 0, high = inst.price, low = inst.price, open = inst.price,
        prevClose = inst.price, prevHigh = inst.price, prevLow = inst.price,
        vwapPv = 0, vwapVolume = 0, vwap = inst.price,
        shockPer = 0, shockTicks = 0, haltUntil = 0, bandRef = inst.price, bandAt = 0,
        funding = 0, soldVolume = 0, boughtVolume = 0, candles = {}, dirty = true,
    }
    for _, tf in ipairs(TF_ORDER) do s.candles[tf] = {} end
    for i = 1, LEVELS do s.bids[i], s.asks[i] = { 0, 0 }, { 0, 0 } end
    return s
end

local function pickRegime(s, now)
    local total = 0
    for _, regime in pairs(Config.Regimes) do total = total + regime.weight end
    local roll, chosen = random() * total, 'RANGE_CHOP'
    for name, regime in pairs(Config.Regimes) do
        roll = roll - regime.weight
        if roll <= 0 then chosen = name break end
    end
    MarketEngine.setRegime(s, chosen, now)
end

function MarketEngine.setRegime(s, name, now)
    local regime = Config.Regimes[name]
    if not regime then return false end
    now = now or os.time()
    s.regime, s.regimeStart = name, now
    s.regimeEnd = now + floor(between(regime.minutes) * 60)
    s.regimeCenter = s.mid
    if name == 'LIQUIDITY_SWEEP' then
        -- run stops beyond a recent extreme, then snap back to where it started
        local candles, up = s.candles['1m'], random() < 0.5
        local extreme = s.mid
        for i = max(1, #candles - 45), #candles do
            extreme = up and max(extreme, candles[i][3]) or min(extreme, candles[i][4])
        end
        s.sweepTarget = extreme * (1 + (up and 1 or -1) * s.vol * 0.12)
    end
    return true
end

-- ── order book ──────────────────────────────────────────────────

local function levelStep(s) return max(s.tick, roundTo(s.mid * 0.00005, s.tick)) end

local function baseSize(s, level)
    local dollars = s.inst.depth * (0.55 + 0.09 * level) * (isThin(s) and SESSIONS.thin or 1) / sqrt(s.heat)
    return dollars / TradeMath.notional(s.inst, 1, s.mid)
end

local function refreshBook(s, instant)
    local price = s.mid + s.impact
    local spread = max(s.tick, price * s.class.spreadBps * 0.0001 * s.heat * (isThin(s) and 2.5 or 1))
    local oldBid, oldAsk = s.bid, s.ask
    s.bid = roundTo(price - spread / 2, s.tick)
    s.ask = max(roundTo(price + spread / 2, s.tick), s.bid + s.tick)
    s.ask = roundTo(s.ask, s.tick)
    if s.bid ~= oldBid or s.ask ~= oldAsk then s.dirty = true end

    local step, qtyStep = levelStep(s), s.inst.qtyStep
    for i = 1, LEVELS do
        local bid, ask = s.bids[i], s.asks[i]
        bid[1] = max(s.tick, roundTo(s.bid - step * (i - 1), s.tick))
        ask[1] = roundTo(s.ask + step * (i - 1), s.tick)
        local target = baseSize(s, i)
        local rate = instant and 1 or 0.12
        bid[2] = TradeMath.roundTo(bid[2] + (target * (0.5 + random()) - bid[2]) * rate, qtyStep)
        ask[2] = TradeMath.roundTo(ask[2] + (target * (0.5 + random()) - ask[2]) * rate, qtyStep)
    end
end

-- Takes liquidity for a player order. Returns filled quantity and average price.
function MarketEngine.consume(s, side, qty, limit)
    local buying = side == 'buy'
    local levels, direction = buying and s.asks or s.bids, buying and 1 or -1
    local touch = levels[1][1]
    local cap = touch * (1 + direction * Config.Trading.marketSlipCap)
    if not limit or (limit - cap) * direction > 0 then limit = cap end

    local filled, average, lastPrice = TradeMath.walkBook(levels, qty, direction, limit)
    filled = TradeMath.floorTo(filled, s.inst.qtyStep)
    if filled <= 0 then return 0 end

    local left, share = filled, 0
    for i = 1, LEVELS do
        local level = levels[i]
        if left <= 0 then break end
        local take = min(left, level[2])
        if i == 1 and level[2] > 0 then share = take / level[2] end
        level[2], left = level[2] - take, left - take
    end

    local walked = abs(lastPrice - touch) + levelStep(s) * share * 0.5
    s.impact = s.impact + direction * walked * (1 - MARKET.impact.permanent) * 0.8
    s.mid = max(s.tick, s.mid + direction * walked * MARKET.impact.permanent)
    MarketEngine.print(s, lastPrice, filled, buying)
    return filled, average
end

-- ── tape & candles ──────────────────────────────────────────────

local function addToCandles(s, now, price, qty, signedQty)
    for _, tf in ipairs(TF_ORDER) do
        local ring = s.candles[tf]
        local bucket = TradeMath.bucket(now, TIMEFRAMES[tf])
        local c = ring[#ring]
        if not c or c[1] < bucket then
            if c then saveQueue[#saveQueue + 1] = { s.sym, tf, c } end
            c = { bucket, price, price, price, price, 0, 0 }
            ring[#ring + 1] = c
            if #ring > MARKET.ring then table.remove(ring, 1) end
        end
        if price > c[3] then c[3] = price end
        if price < c[4] then c[4] = price end
        c[5], c[6], c[7] = price, c[6] + qty, c[7] + signedQty
    end
end

function MarketEngine.print(s, price, qty, lifted)
    local signed = lifted and qty or -qty
    s.last, s.dirty = price, true
    s.volume, s.delta = s.volume + qty, s.delta + signed
    if price > s.high then s.high = price end
    if price < s.low then s.low = price end
    s.vwapPv, s.vwapVolume = s.vwapPv + price * qty, s.vwapVolume + qty
    s.vwap = s.vwapPv / s.vwapVolume
    if lifted then s.boughtVolume = s.boughtVolume + qty else s.soldVolume = s.soldVolume + qty end

    local block = qty * TradeMath.notional(s.inst, 1, price) >= s.inst.volume / 3600 * 6
    s.prints[#s.prints + 1] = { price, qty, lifted and 1 or 0, block and 1 or 0 }
    if block then s.blocks, s.blockAt = (s.blocks or 0) + 1, os.time() end
    addToCandles(s, os.time(), price, qty, signed)
end

-- ── price model ─────────────────────────────────────────────────

-- Returns the log return for one tick of dt seconds.
local function modelReturn(s, now, dt, factor)
    local regime = Config.Regimes[s.regime]
    local scale = sqrt(dt / HORIZON)
    local quiet = isThin(s) and 0.7 or 1
    local r = s.vol * regime.vol * s.heat * quiet * scale * gauss()
        + s.beta * factor * scale * quiet
        + regime.drift * s.vol * dt / HORIZON
        - MARKET.meanReversion * log(s.mid / s.anchor) * dt / HORIZON

    if s.regime == 'RANGE_CHOP' then
        r = r - log(s.mid / s.regimeCenter) * dt / 480
    elseif s.regime == 'LIQUIDITY_SWEEP' then
        local turn = s.regimeStart + (s.regimeEnd - s.regimeStart) * 0.5
        local goal, deadline = s.sweepTarget, turn
        if now >= turn then goal, deadline = s.regimeCenter, s.regimeEnd end
        r = r + log(goal / s.mid) * min(1, dt / max(deadline - now, dt))
    end

    if random() < MARKET.jumpsPerHour * dt / 3600 then
        r = r + gauss() * MARKET.jumpSize * s.vol
        s.heat = min(4, s.heat + 0.8)
    end
    if s.shockTicks > 0 then
        r, s.shockTicks = r + s.shockPer, s.shockTicks - 1
    end
    return r
end

function MarketEngine.applyShock(s, impact)
    local gap = impact * 0.4
    s.mid = max(s.tick, s.mid * (1 + gap))
    s.shockTicks = floor(between({ 25, 80 }) / DT)
    s.shockPer = (impact - gap) / s.shockTicks
    s.heat = min(5, s.heat + abs(impact) * 30)
    s.anchor = clamp(s.anchor * (1 + impact * 0.5), s.inst.price * 0.4, s.inst.price * 2.5)
end

local function simulateTape(s, moved)
    local regime = Config.Regimes[s.regime]
    local dollars = s.inst.volume * DT / 3600 * regime.volume * s.heat * (isThin(s) and SESSIONS.thin or 1)
    if random() > 0.75 then return end
    local buyBias = clamp(0.5 + sign(moved) * min(0.38, abs(moved) / (s.vol * sqrt(DT / HORIZON) + 1e-12) * 0.18), 0.08, 0.92)
    local unit = TradeMath.notional(s.inst, 1, s.mid)
    for _ = 1, random() < 0.45 and 2 or 1 do
        local size = dollars * (0.3 + random() * 1.4)
        if random() < 0.004 then size = size * (14 + random() * 25) end   -- block print
        local lifted = random() < buyBias
        local qty = max(s.inst.qtyStep, roundTo(size / unit, s.inst.qtyStep))
        MarketEngine.print(s, lifted and s.ask or s.bid, qty, lifted)
    end
end

-- ── halts ───────────────────────────────────────────────────────

function MarketEngine.halt(s, seconds)
    s.haltUntil = os.time() + (seconds or MARKET.halt.duration)
    s.dirty = true
    MarketEngine.pushNews({ kind = 'halt', symbol = s.sym, impact = 0, text = ('%s halted: volatility trading pause'):format(s.name) })
    MarketEngine.broadcast('trading:halt', { sym = s.sym, ['until'] = s.haltUntil })
end

local function resume(s, now)
    s.haltUntil, s.bandRef, s.bandAt, s.dirty = 0, s.mid, now, true
    s.impact = 0
    MarketEngine.broadcast('trading:halt', { sym = s.sym, ['until'] = 0 })
end

local function checkHalt(s, now)
    if not s.class.halts then return end
    if now - s.bandAt >= MARKET.halt.window then s.bandRef, s.bandAt = s.mid, now end
    if abs(s.mid / s.bandRef - 1) >= MARKET.halt.threshold then MarketEngine.halt(s) end
end

-- ── catalysts ───────────────────────────────────────────────────

function MarketEngine.pushNews(item)
    newsId = newsId + 1
    item.id, item.time = newsId, os.time()
    table.insert(MarketEngine.news, 1, item)
    MarketEngine.news[NEWS_KEEP + 1] = nil
    MarketEngine.broadcast('trading:news', item)
end

-- Moves everything matching `target`: a symbol, a sector, a class id or 'all'.
-- Used by the catalyst engine, the admin commands and the public export.
function MarketEngine.marketEvent(target, impact, headline)
    if type(impact) ~= 'number' or impact ~= impact then return false end
    impact = clamp(impact, -0.6, 0.6)
    local single, count = MarketEngine.bySymbol[target], 0
    for _, s in ipairs(MarketEngine.list) do
        if s == single then
            MarketEngine.applyShock(s, impact)
            count = count + 1
        elseif not single and (target == 'all' and s.classId ~= 'fx' or s.sector == target or s.classId == target) then
            local weight = target == 'all' and s.beta or 1
            MarketEngine.applyShock(s, impact * weight * (0.7 + random() * 0.6))
            count = count + 1
        end
    end
    if count == 0 then return false end
    if headline then
        MarketEngine.pushNews({ kind = single and 'company' or 'macro', symbol = single and target or nil,
            scope = not single and target or nil, impact = impact, text = headline })
    end
    return true
end

exports('marketEvent', MarketEngine.marketEvent)

local function randomHeadline()
    local template = Config.News.templates[random(#Config.News.templates)]
    local pool = {}
    for _, s in ipairs(MarketEngine.list) do
        for _, sector in ipairs(template.sectors) do
            if s.sector == sector and MarketEngine.isTrading(s) then pool[#pool + 1] = s break end
        end
    end
    if #pool == 0 then return end
    local s = pool[random(#pool)]
    local scale = min(1, s.vol / 0.025)   -- calmer products react less
    MarketEngine.marketEvent(s.sym, template.impact * (0.6 + random() * 0.8) * scale, template.text:format(s.name))
end

local function pendingCount(kind)
    local n = 0
    for _, ev in ipairs(MarketEngine.calendar) do
        if ev.kind == kind and not ev.actual then n = n + 1 end
    end
    return n
end

local function addCalendar(ev)
    calendarId = calendarId + 1
    ev.id = calendarId
    table.insert(MarketEngine.calendar, ev)
    table.sort(MarketEngine.calendar, function(a, b) return a.at < b.at end)
    while #MarketEngine.calendar > CALENDAR_KEEP do table.remove(MarketEngine.calendar, 1) end
    MarketEngine.broadcast('trading:calendar', MarketEngine.calendar)
end

local function scheduleEarnings(now)
    if pendingCount('earnings') >= Config.Earnings.maxPending then return end
    local busy, pool = {}, {}
    for _, ev in ipairs(MarketEngine.calendar) do if not ev.actual and ev.symbol then busy[ev.symbol] = true end end
    for _, s in ipairs(MarketEngine.list) do
        if s.classId == 'equity' and not busy[s.sym] then pool[#pool + 1] = s end
    end
    if #pool == 0 then return end
    local s = pool[random(#pool)]
    local estimate = TradeMath.cents(s.last / (18 + random() * 22) / 4)
    addCalendar({
        kind = 'earnings', symbol = s.sym, title = s.name .. ' earnings', unit = '$',
        at = now + floor(between(Config.Earnings.lead)), rating = s.beta >= 1.2 and 3 or 2,
        prior = TradeMath.cents(estimate * (0.88 + random() * 0.18)), consensus = estimate,
    })
end

local function scheduleMacro(now)
    if pendingCount('macro') >= 3 then return end
    local event = Config.Macro.events[random(#Config.Macro.events)]
    for _, ev in ipairs(MarketEngine.calendar) do if ev.macro == event.id and not ev.actual then return end end
    local prior = roundTo(event.base + gauss() * event.step, 0.01)
    addCalendar({
        kind = 'macro', macro = event.id, title = event.title, unit = event.unit, rating = event.rating,
        at = now + floor(between(Config.Macro.lead)),
        prior = prior, consensus = roundTo(prior + gauss() * event.step * 0.4, 0.01),
    })
end

local function release(ev)
    if ev.kind == 'earnings' then
        local s = MarketEngine.bySymbol[ev.symbol]
        local beat = random() < Config.Earnings.beatChance
        ev.actual = TradeMath.cents(ev.consensus * (1 + (beat and 1 or -1) * (0.03 + random() * 0.2)))
        if ev.actual == ev.consensus then ev.actual = ev.actual + (beat and 0.01 or -0.01) end
        -- guidance can overrule the headline number
        local raised = random() < (beat and 0.7 or 0.25)
        local move = between(Config.Earnings.move) * (beat and 1 or -1)
        if raised ~= beat then move = move * -0.45 end
        MarketEngine.applyShock(s, move)
        MarketEngine.pushNews({ kind = 'earnings', symbol = s.sym, impact = move,
            text = ('%s EPS $%.2f vs $%.2f est. (%s), guidance %s'):format(s.name, ev.actual, ev.consensus, beat and 'beat' or 'miss', raised and 'raised' or 'cut') })
        return
    end
    for _, event in ipairs(Config.Macro.events) do
        if event.id == ev.macro then
            local surprise = clamp(gauss(), -2.2, 2.2)
            ev.actual = roundTo(ev.consensus + surprise * event.step * 0.6, 0.01)
            local impact = event.impact * event.sign * surprise
            MarketEngine.marketEvent(event.sector or 'all', impact)
            MarketEngine.pushNews({ kind = 'macro', scope = event.sector or 'all', impact = impact,
                text = ('%s: %s%s vs %s%s expected'):format(ev.title, ev.actual, ev.unit, ev.consensus, ev.unit) })
            return
        end
    end
end

local function runCatalysts(now)
    if now >= nextNews then nextNews = now + between(Config.News.interval) randomHeadline() end
    if now >= nextEarnings then nextEarnings = now + between(Config.Earnings.schedule) scheduleEarnings(now) end
    if now >= nextMacro then nextMacro = now + between(Config.Macro.schedule) scheduleMacro(now) end

    local released = false
    for _, ev in ipairs(MarketEngine.calendar) do
        if not ev.actual and now >= ev.at then release(ev) released = true end
    end
    if released then MarketEngine.broadcast('trading:calendar', MarketEngine.calendar) end
end

-- ── main step ───────────────────────────────────────────────────

local function dayLevels()
    local levels = {}
    for i, s in ipairs(MarketEngine.list) do levels[i] = { s.prevClose, s.prevHigh, s.prevLow, s.open } end
    return levels
end

local function rollover(key)
    MarketEngine.dayKey = key
    for _, s in ipairs(MarketEngine.list) do
        s.prevClose, s.prevHigh, s.prevLow = s.last, s.high, s.low
        s.open, s.high, s.low, s.volume, s.delta, s.blocks = s.last, s.last, s.last, 0, 0, 0
        s.vwapPv, s.vwapVolume, s.vwap, s.dirty = 0, 0, s.last, true
    end
    Broker.onRollover()
    MarketEngine.broadcast('trading:rollover', dayLevels())
end

function MarketEngine.step(now)
    local session = MarketEngine.sessionAt(now)
    if session ~= MarketEngine.session then
        MarketEngine.session = session
        if session == 'open' then
            -- equities: the day's open is the first regular print, so gaps are measured from here
            for _, s in ipairs(MarketEngine.list) do if not s.class.always then s.open = s.last end end
            MarketEngine.broadcast('trading:rollover', dayLevels())
        end
        MarketEngine.broadcast('trading:session', MarketEngine.sessionInfo())
    end
    local key = MarketEngine.dayKeyAt(now)
    if key ~= MarketEngine.dayKey then rollover(key) end

    local marketFactor, coinFactor = gauss() * FACTOR_VOL.market, gauss() * FACTOR_VOL.coin
    local decay = 0.5 ^ (DT / MARKET.impact.halfLife)

    for _, s in ipairs(MarketEngine.list) do
        s.soldVolume, s.boughtVolume = 0, 0
        if s.haltUntil > 0 and now >= s.haltUntil then resume(s, now) end
        if MarketEngine.isTrading(s) then
            if now >= s.regimeEnd then pickRegime(s, now) end
            local moved = modelReturn(s, now, DT, s.classId == 'coin' and coinFactor or marketFactor)
            s.mid = max(s.tick * 2, s.mid * exp(moved))
            s.impact = s.impact * decay
            s.heat = 1 + (s.heat - 1) * exp(-DT / 150)
            refreshBook(s)
            simulateTape(s, moved)
            checkHalt(s, now)
        end
    end

    runCatalysts(now)

    if now >= nextFunding then
        nextFunding = now - now % (MARKET.fundingHours * 3600) + MARKET.fundingHours * 3600
        for _, s in ipairs(MarketEngine.list) do
            if s.classId == 'coin' then
                Broker.chargeFunding(s, s.funding)
                local drift = Config.Regimes[s.regime].drift
                s.funding = clamp(MARKET.fundingMax * (0.35 * gauss() + 0.4 * sign(drift)), -MARKET.fundingMax, MARKET.fundingMax)
            end
        end
    end

    if now >= nextFlush then
        nextFlush = now + 5
        MarketEngine.flushCandles()
    end
end

-- ── persistence ─────────────────────────────────────────────────

function MarketEngine.flushCandles()
    if #saveQueue == 0 then return end
    local rows, count = {}, min(#saveQueue, 10000)
    for i = 1, count do rows[i] = saveQueue[i] end
    local rest = {}
    for i = count + 1, #saveQueue do rest[#rest + 1] = saveQueue[i] end
    saveQueue = rest
    Database.saveCandles(rows)
end

function MarketEngine.saveState(includeCandles)
    local rows = {}
    for i, s in ipairs(MarketEngine.list) do
        rows[i] = { s.sym, s.mid, s.anchor, s.last, s.prevClose, s.prevHigh, s.prevLow, s.open, s.high, s.low, s.volume, s.delta, s.vwapPv, s.vwapVolume, MarketEngine.dayKey }
        if includeCandles then
            for _, tf in ipairs(TF_ORDER) do
                local ring = s.candles[tf]
                if #ring > 0 then saveQueue[#saveQueue + 1] = { s.sym, tf, ring[#ring] } end
            end
        end
    end
    Database.saveMarket(rows)
    if includeCandles then MarketEngine.flushCandles() end
end

-- Builds believable history for an instrument that has none: hourly bars for
-- two months, then minute bars for the last days, aggregated into every timeframe.
local function seedHistory(s, now)
    local bars, logPrice, trend = {}, 0, 0
    local function walk(from, to, seconds)
        local scale, t = sqrt(seconds / HORIZON), from
        while t < to do
            if s.class.always or MarketEngine.sessionAt(t) ~= 'closed' then
                trend = trend * exp(-seconds / 5400) + gauss() * s.vol * 0.9 * sqrt(seconds / 5400)
                local open = logPrice
                local sigma = s.vol * scale * 0.9
                logPrice = logPrice + sigma * gauss() + trend * seconds / HORIZON - 0.02 * logPrice * scale
                local wick = sigma * 0.45
                local volume = s.inst.volume * seconds / 3600 / TradeMath.notional(s.inst, 1, s.inst.price) * (0.5 + random())
                local bias = clamp((logPrice - open) / (sigma + 1e-12) * 0.35, -0.8, 0.8)
                bars[#bars + 1] = { t, open, max(open, logPrice) + wick * abs(gauss()), min(open, logPrice) - wick * abs(gauss()), logPrice, volume, volume * bias, seconds }
            end
            t = t + seconds
        end
    end
    local split = TradeMath.bucket(now - 3 * 86400, 3600)
    walk(TradeMath.bucket(now - 62 * 86400, 86400), split, 3600)
    walk(split, now - now % 60, 60)

    local base = s.mid / exp(logPrice)
    for _, tf in ipairs(TF_ORDER) do
        local seconds, ring, current = TIMEFRAMES[tf], {}, nil
        for _, bar in ipairs(bars) do
            if bar[8] <= seconds then
                local bucket = TradeMath.bucket(bar[1], seconds)
                local high, low = roundTo(exp(bar[3]) * base, s.tick), roundTo(exp(bar[4]) * base, s.tick)
                local close = roundTo(exp(bar[5]) * base, s.tick)
                local volume, delta = roundTo(bar[6], s.inst.qtyStep), roundTo(bar[7], s.inst.qtyStep)
                if not current or current[1] < bucket then
                    current = { bucket, roundTo(exp(bar[2]) * base, s.tick), high, low, close, volume, delta }
                    ring[#ring + 1] = current
                else
                    current[3], current[4], current[5] = max(current[3], high), min(current[4], low), close
                    current[6], current[7] = current[6] + volume, current[7] + delta
                end
            end
        end
        local trimmed = {}
        for i = max(1, #ring - MARKET.ring + 1), #ring do
            trimmed[#trimmed + 1] = ring[i]
            saveQueue[#saveQueue + 1] = { s.sym, tf, ring[i] }
        end
        s.candles[tf] = trimmed
    end
end

local function restoreDay(s, row, now)
    local daily = s.candles['1d']
    local today, previous = daily[#daily], daily[#daily - 1]
    if row and row.day_key == MarketEngine.dayKey then
        s.prevClose, s.prevHigh, s.prevLow = row.prev_close, row.prev_high, row.prev_low
        s.open, s.high, s.low = row.day_open, row.day_high, row.day_low
        s.volume, s.delta, s.vwapPv, s.vwapVolume = row.volume, row.delta, row.vwap_pv, row.vwap_volume
    elseif today and today[1] == TradeMath.bucket(now, 86400) then
        s.open, s.high, s.low, s.volume, s.delta = today[2], today[3], today[4], today[6], today[7]
        s.vwapPv, s.vwapVolume = (today[3] + today[4] + today[5]) / 3 * today[6], today[6]
        if previous then s.prevClose, s.prevHigh, s.prevLow = previous[5], previous[3], previous[4] end
        if not s.class.always then
            for _, c in ipairs(s.candles['5m']) do
                if c[1] >= today[1] and MarketEngine.sessionAt(c[1]) == 'open' then s.open = c[2] break end
            end
        end
    elseif today then
        s.prevClose, s.prevHigh, s.prevLow = today[5], today[3], today[4]
        s.open, s.high, s.low = s.mid, s.mid, s.mid
    end
    s.vwap = s.vwapVolume > 0 and s.vwapPv / s.vwapVolume or s.last
end

function MarketEngine.init()
    local now = os.time()
    MarketEngine.session, MarketEngine.dayKey = MarketEngine.sessionAt(now), MarketEngine.dayKeyAt(now)
    local saved = Database.loadMarket()

    for index, inst in ipairs(Config.Instruments) do
        local s = newState(index, inst)
        MarketEngine.list[index], MarketEngine.bySymbol[s.sym] = s, s
        local row = saved[s.sym]
        if row then
            s.mid, s.anchor, s.last = row.price, row.anchor, row.last
            for _, tf in ipairs(TF_ORDER) do s.candles[tf] = Database.loadCandles(s.sym, tf, MARKET.ring) end
        end
        if #s.candles['1m'] == 0 then
            seedHistory(s, now)
            local ring = s.candles['1m']
            s.last = ring[#ring] and ring[#ring][5] or roundTo(s.mid, s.tick)
        end
        restoreDay(s, row, now)
        s.bandRef, s.bandAt = s.mid, now
        s.funding = s.classId == 'coin' and MARKET.fundingMax * 0.25 * gauss() or 0
        pickRegime(s, now)
        refreshBook(s, true)
        Wait(0)
    end

    nextNews, nextEarnings, nextMacro = now + between(Config.News.interval), now + 20, now + 40
    nextFunding = now - now % (MARKET.fundingHours * 3600) + MARKET.fundingHours * 3600
    MarketEngine.ready = true
end

-- ── client payloads ─────────────────────────────────────────────

local function quoteRow(s)
    return { s.last, s.bid, s.ask, s.volume, s.high, s.low, s.delta, s.vwap }
end

function MarketEngine.meta()
    local out = {}
    for i, s in ipairs(MarketEngine.list) do
        local spark, ring = {}, s.candles['5m']
        for k = max(1, #ring - 47), #ring do spark[#spark + 1] = ring[k][5] end
        local averageVolume, daily = 0, s.candles['1d']
        local from = max(1, #daily - 10)
        for k = from, #daily - 1 do averageVolume = averageVolume + daily[k][6] end
        out[i] = {
            s = s.sym, n = s.name, c = s.classId, sec = s.sector, ex = s.class.exchange,
            tick = s.tick, mult = s.inst.multiplier, step = s.inst.qtyStep, inv = s.inst.inverse or nil, pip = s.inst.pip,
            pc = s.prevClose, ph = s.prevHigh, pl = s.prevLow, o = s.open, halt = s.haltUntil, fund = s.funding,
            spark = spark, av = averageVolume / max(1, #daily - from), blocks = s.blocks or 0, q = quoteRow(s),
        }
    end
    return out
end

function MarketEngine.candles(symbol, tf)
    local s = MarketEngine.bySymbol[symbol]
    return s and s.candles[tf] or nil
end

function MarketEngine.depth(s)
    local resting = Broker.restingAt(s.sym)
    local function side(levels)
        local out = {}
        for i = 1, LEVELS do
            out[i] = { levels[i][1], levels[i][2] + (resting[levels[i][1]] or 0) }
        end
        return out
    end
    return { b = side(s.bids), a = side(s.asks) }
end

local pushCount = 0

-- Sends only what changed. Symbols on someone's chart update every push; the rest
-- of the list once a second, which keeps an open terminal cheap on bandwidth.
function MarketEngine.push(now)
    pushCount = pushCount + 1
    local everything = pushCount % math.max(1, floor(1000 / MARKET.pushMs)) == 0
    local onScreen = {}
    for _, watched in pairs(MarketEngine.viewers) do
        for symbol in pairs(watched) do onScreen[symbol] = true end
    end

    local quotes, changed = {}, false
    for i, s in ipairs(MarketEngine.list) do
        if s.dirty and (everything or onScreen[s.sym]) then
            quotes[tostring(i)], changed, s.dirty = quoteRow(s), true, false
        end
    end

    local books = {}
    for symbol in pairs(onScreen) do
        local s = MarketEngine.bySymbol[symbol]
        books[symbol] = { d = MarketEngine.depth(s), p = s.prints }
    end
    for src, watched in pairs(MarketEngine.viewers) do
        local depth
        for symbol in pairs(watched) do
            depth = depth or {}
            depth[symbol] = books[symbol]
        end
        TriggerClientEvent('trading:tick', src, { t = now, q = changed and quotes or nil, b = depth })
    end
    for _, s in ipairs(MarketEngine.list) do s.prints = {} end
end

function MarketEngine.tickerStrip()
    local out = {}
    for _, symbol in ipairs(Config.ScreenPreview.symbols) do
        local s = MarketEngine.bySymbol[symbol]
        if s then out[#out + 1] = { s = s.sym, p = s.last, c = (s.last / s.prevClose - 1) * 100, k = s.tick } end
    end
    return out
end
