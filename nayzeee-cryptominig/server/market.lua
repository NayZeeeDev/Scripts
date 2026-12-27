--[[
    nayzeee-cryptominig - hardware orders with timed delivery, and the coin market
]]

Market = { prices = {} }

-- ── deliveries ──────────────────────────────────────────────────────────────
function Market.View(f)
    local out = {}
    for _, o in ipairs(f.orders) do out[#out + 1] = { id = o.id, items = o.items, total = o.total, at = o.at, ready = o.ready } end
    return out
end

local ITEM = V.key(Catalog.Items)
local function kitKey(v) for _, k in ipairs(Catalog.Kits) do if k.id == v then return v end end return nil end

Core.Register('market:order', { args = { items = V.map(ITEM, V.int(1, 30), 30), kits = V.optional(V.map(kitKey, V.int(1, 5), 10)) }, where = 'laptop', perm = 'storage', limit = { 3, 5000 } }, function(ctx, a)
    local f = ctx.f
    local items, total, count = {}, 0, 0
    for item, n in pairs(a.items) do
        local d = Catalog.Items[item]
        if d.tier > f.tier then return false, ('%s needs a tier %d facility'):format(d.label, d.tier) end
        items[item] = (items[item] or 0) + n
        total, count = total + d.price * n, count + n
    end
    for _, kit in ipairs(Catalog.Kits) do
        local n = a.kits and a.kits[kit.id]
        if n then
            if kit.tier > f.tier then return false, ('%s needs a tier %d facility'):format(kit.label, kit.tier) end
            total = total + Catalog.KitPrice(kit) * n
            for item, q in pairs(kit.items) do items[item] = (items[item] or 0) + q * n count = count + q * n end
        end
    end
    if count == 0 then return false, 'The basket is empty' end
    if count > Config.Delivery.maxItems then return false, ('One order holds %d parts at most'):format(Config.Delivery.maxItems) end
    if #f.orders >= Config.Delivery.maxActive then return false, 'Too many open deliveries' end
    if not Components.HasSpace(f, count) then return false, 'Not enough storage space for this order' end
    if not FW.Charge(ctx.src, total, 'hardware-order') then return false, 'You can not afford this' end
    local now = Core.Now()
    local wait = math.min(Config.Delivery.maxSeconds, Config.Delivery.baseSeconds + count * Config.Delivery.perItemSeconds)
    local o = { id = Core.Serial('order'), items = items, total = total, buyer = ctx.id, at = now, ready = now + wait }
    f.orders[#f.orders + 1] = o
    DB.SaveOrder(f, o)
    DB.Ledger(f, ctx.id, 'order', -total, o.id)
    Facilities.Sync(f, false)
    return { ready = o.ready }
end)

function Market.Deliver(f, o)
    for i, x in ipairs(f.orders) do if x == o then table.remove(f.orders, i) break end end
    DB.DeleteOrder(o.id)
    local n = 0
    for item, q in pairs(o.items) do
        if Catalog.Items[item] then for _ = 1, q do Components.Create(f, item) n = n + 1 end end
    end
    Rigs.Tell(f, 'success', 'Delivery', ('%d parts arrived in storage'):format(n))
end

function Market.CheckDeliveries()
    local now = Core.Now()
    for _, f in pairs(Facilities.list) do
        local hit
        for i = #f.orders, 1, -1 do
            if f.orders[i].ready <= now then Market.Deliver(f, f.orders[i]) hit = true end
        end
        if hit then Facilities.Sync(f) end -- open benches look at the stock too
    end
end

-- ── coin prices ─────────────────────────────────────────────────────────────
function Market.Load()
    local saved = {}
    for _, r in ipairs(DB.Query('SELECT * FROM nayzeee_cryptominig_prices')) do saved[r.coin] = r end
    for _, id in ipairs(Config.CoinOrder) do
        local c, r = Config.Coins[id], saved[id]
        local ok, h = pcall(json.decode, r and r.history or '')
        local price = r and tonumber(r.price) or c.price
        Market.prices[id] = { price = math.max(c.min, math.min(c.max, price)), history = ok and type(h) == 'table' and #h > 0 and h or { price }, updated = r and r.updated_at or 0 }
    end
end

--- Random walk that is pulled back to the base price
function Market.Move()
    for _, id in ipairs(Config.CoinOrder) do
        local c, p = Config.Coins[id], Market.prices[id]
        local pull = (c.price - p.price) / c.price * 0.05
        local noise = (math.random() + math.random() + math.random()) / 1.5 - 1 -- -1..1, mostly small
        p.price = Sim.Round(math.max(c.min, math.min(c.max, p.price * (1 + pull + noise * c.swing))), 4)
        p.history[#p.history + 1] = p.price
        while #p.history > Config.Market.history do table.remove(p.history, 1) end
        DB.SavePrice(id, p)
    end
    for _, f in pairs(Facilities.list) do Facilities.Sync(f, false) end
end

function Market.PriceView()
    local out = {}
    for _, id in ipairs(Config.CoinOrder) do out[id] = { price = Market.prices[id].price, history = Market.prices[id].history } end
    return out
end

-- ── wallet ──────────────────────────────────────────────────────────────────
Core.Register('wallet:sell', { args = { coin = V.key(Config.Coins), amount = V.num(0.000001, 1e9) }, where = 'laptop', perm = 'sell', limit = { 5, 5000 } }, function(ctx, a)
    local f = ctx.f
    local have = f.wallet[a.coin]
    -- MAX sends the rounded figure from the screen: never let rounding sell more than there is
    local amount = a.amount
    if amount > have then
        if amount - have > 0.000001 * math.max(1, have) then return false, 'Not enough coins' end
        amount = have
    end
    local payout = math.floor(amount * Market.prices[a.coin].price * (1 - Config.Market.sellFee))
    if payout < Config.Market.minPayout then return false, 'This amount is worth less than $1' end
    f.wallet[a.coin] = math.max(0, have - amount) -- taken out before the money moves
    if not FW.Pay(ctx.src, payout, 'coin-sale') then
        f.wallet[a.coin] = have
        return false, 'The payment failed'
    end
    DB.SaveWallet(f, a.coin)
    DB.Ledger(f, ctx.id, 'sale', payout, ('%.6f %s'):format(amount, a.coin))
    Facilities.Sync(f, false)
    return { payout = payout }
end)
