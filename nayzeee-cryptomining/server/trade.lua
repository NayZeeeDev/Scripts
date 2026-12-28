--[[
    nayzeee-cryptomining - coin orders, the used hardware marketplace, hash contracts, blueprints
]]

local function each(t) local out = {} for _, x in pairs(t or {}) do out[#out + 1] = x end return out end

-- ── coin orders: limit, stop, automatic payout ──────────────────────────────
Trades = { of = {} }

function Trades.Load() DB.EachRecord('trade', function(f, id, d) d.id = id Trades.of[f.id] = Trades.of[f.id] or {} Trades.of[f.id][id] = d end) end

function Trades.View(f)
    local out = each(Trades.of[f.id])
    table.sort(out, function(a, b) return a.at < b.at end)
    return out
end

local function dropTrade(f, id) Trades.of[f.id][id] = nil DB.DeleteRecord('trade', id) end
function Trades.Clear(f) for id in pairs(Trades.of[f.id] or {}) do DB.DeleteRecord('trade', id) end Trades.of[f.id] = nil end

--- After every price move
function Trades.Check()
    local now = Core.Now()
    for fid, list in pairs(Trades.of) do
        local f = Facilities.Get(fid)
        for id, t in pairs(list) do
            local price = Market.prices[t.coin].price
            if not f or not f.owner then list[id] = nil
            elseif t.type == 'auto' then
                if now >= t.next then
                    t.next = now + t.every * 3600
                    Market.AutoSell(f, t.coin, f.wallet[t.coin] * t.amount / 100, 'Automatic payout')
                    DB.SaveRecord('trade', id, fid, t)
                end
            elseif t.type == 'limit' and price >= t.price or t.type == 'stop' and price <= t.price then
                local paid = f.wallet[t.coin] > 0 and Market.AutoSell(f, t.coin, t.amount, t.type == 'limit' and 'Limit order' or 'Stop order') or 0
                if paid > 0 then
                    dropTrade(f, id)
                    Rigs.Tell(f, 'success', t.type == 'limit' and 'Limit order' or 'Stop order', ('Sold for $%d'):format(paid))
                    Facilities.Sync(f, false)
                end
            end
        end
    end
end

-- limit and stop: amount in coins and a price. auto: amount in percent of the balance, price = hours between two payouts
Core.Register('trade:create', { args = { coin = V.key(Config.Coins), type = V.str(5, '^%l+$'), amount = V.num(0.0001, 1e9), price = V.num(0.0001, 1e8) }, where = 'laptop', perm = 'sell', limit = { 6, 5000 } }, function(ctx, a)
    local f, n = ctx.f, 0
    if a.type ~= 'limit' and a.type ~= 'stop' and a.type ~= 'auto' then return false, 'This does not exist' end
    for _ in pairs(Trades.of[f.id] or {}) do n = n + 1 end
    if n >= Config.Trade.maxOrders then return false, ('%d open orders at most'):format(Config.Trade.maxOrders) end
    local now, t = Market.prices[a.coin].price, { coin = a.coin, type = a.type, amount = a.amount, at = Core.Now(), by = FW.Name(ctx.src) }
    if a.type == 'auto' then
        if a.amount > 100 or a.price < 1 or a.price > 168 then return false, 'Choose 1 to 100 percent and 1 to 168 hours' end
        t.every, t.next = Sim.Round(a.price, 1), Core.Now() + math.floor(a.price * 3600)
    else
        if a.type == 'limit' and a.price <= now then return false, 'Choose a price above the price right now' end
        if a.type == 'stop' and a.price >= now then return false, 'Choose a price below the price right now' end
        t.price = Sim.Round(a.price, 4)
    end
    t.id = Core.Serial('trade')
    Trades.of[f.id] = Trades.of[f.id] or {}
    Trades.of[f.id][t.id] = t
    DB.SaveRecord('trade', t.id, f.id, t)
    Log.Add(f, ctx, 'sale', ('New %s order for %s'):format(a.type, Config.Coins[a.coin].ticker))
    Facilities.Sync(f, false)
    return true
end)

Core.Register('trade:cancel', { args = { id = V.serial }, where = 'laptop', perm = 'sell', limit = { 8, 5000 } }, function(ctx, a)
    if not Trades.of[ctx.f.id] or not Trades.of[ctx.f.id][a.id] then return false, 'This order is gone' end
    dropTrade(ctx.f, a.id)
    Facilities.Sync(ctx.f, false)
    return true
end)

-- ── marketplace: parts and complete rigs between facilities ─────────────────
Listings = { list = {} }

function Listings.Load()
    DB.EachRecord('listing', function(f, id, d)
        local c = f.components[d.serial]
        if c and c.state == 'listed' then d.id, d.f = id, f.id Listings.list[id] = d else DB.DeleteRecord('listing', id) end
    end)
    -- a part marked as listed without its listing goes back to storage
    for _, f in pairs(Facilities.list) do
        for _, c in pairs(f.components) do
            local on for _, l in pairs(Listings.list) do if l.serial == c.serial then on = true end end
            if c.state == 'listed' and not on then Components.Put(f, c, 'storage') end
        end
    end
end

function Listings.View(f)
    local out = {}
    for _, l in pairs(Listings.list) do
        out[#out + 1] = { id = l.id, serial = l.serial, item = l.item, price = l.price, at = l.at, seller = l.seller, proof = l.proof, kind = l.kind, name = l.name, mine = l.f == f.id or nil }
    end
    table.sort(out, function(a, b) return a.at > b.at end)
    for i = #out, 81, -1 do out[i] = nil end
    return out
end

local function everybody() for src, s in pairs(Core.sessions) do local f = s.ui and Facilities.Get(s.id) if f then Facilities.Sync(f, false) end end end

local function back(f, l)
    Listings.list[l.id] = nil
    DB.DeleteRecord('listing', l.id)
    local c = f.components[l.serial]
    if c then Components.Put(f, c, 'storage') end
end
function Listings.Clear(f) for _, l in pairs(Listings.list) do if l.f == f.id then back(f, l) end end end

--- What the buyer gets to see. Measured values only when they were really measured.
local function proof(f, c)
    local p = Components.One(c)
    return { cond = p.cond, hours = p.hours or 0, paste = p.paste, q = p.q, fault = p.fault, repairs = p.repairs or 0 }
end

Core.Register('list:create', { args = { serial = V.serial, price = V.int(Config.Trade.minPrice, Config.Trade.maxPrice) }, where = 'laptop', perm = 'sell', limit = { 5, 5000 } }, function(ctx, a)
    local f, n = ctx.f, 0
    for _, l in pairs(Listings.list) do if l.f == f.id then n = n + 1 end end
    if n >= Config.Trade.maxListings then return false, ('%d offers at most'):format(Config.Trade.maxListings) end
    local c, e = f.components[a.serial], f.equipment[a.serial]
    if not c or c.lock then return false, 'Not found' end
    local l = { serial = c.serial, item = c.item, price = a.price, at = Core.Now(), f = f.id, seller = f.label, kind = 'part' }
    if e then -- a complete rig straight from the floor
        if not e.rig then return false, 'Put it back into storage first' end
        if e.rig.running then return false, 'Stop the rig first' end
        if e.busy and next(e.busy) or f.fires[e.id] then return false, 'Somebody is working on this rack' end
        if Placement.Child(f.equipment, e.id) then return false, 'Take the rack on top away first' end
    elseif c.state ~= 'storage' then return false, 'This part is not in storage' end
    local parts = f.partsOf[c.serial]
    for _, p in pairs(parts or {}) do if p.d.tn then return false, 'There are rented cards in this rack' end end
    if parts and next(parts) then
        l.kind, l.name = 'rig', e and e.rig.name or Catalog.Items[c.item].label
        local low, hours, list, items = 100, 0, {}, {}
        for _, p in pairs(parts) do low, hours = math.min(low, p.cond), math.max(hours, p.d.h or 0) list[#list + 1] = p items[p.item] = (items[p.item] or 0) + 1 end
        local s = Sim.Rig((function() local o = { { item = c.item } } for _, p in ipairs(list) do o[#o + 1] = { item = p.item, cond = p.cond, q = Silicon.Of(p), fault = p.d.f } end return o end)(), 'balanced', 1)
        local best = Sim.BestCoin(s.hash)
        l.proof = { cond = Sim.Round(low, 1), hours = Sim.Round(hours, 1), items = items, watts = Sim.Round(s.watts), hash = best and Sim.Round(s.hash[best], 1) or 0, coin = best }
    else l.proof = proof(f, c) end
    if e then
        f.equipment[e.id] = nil
        DB.DeleteEquipment(e.id)
    end
    l.id = Core.Serial('listing')
    Components.Put(f, c, 'listed')
    Listings.list[l.id] = l
    DB.SaveRecord('listing', l.id, f.id, l)
    Log.Add(f, ctx, 'sale', ('Offered %s for $%d'):format(l.name or c.serial, a.price))
    Rigs.Refresh(f)
    Facilities.Sync(f)
    everybody()
    return true
end)

Core.Register('list:cancel', { args = { id = V.serial }, where = 'laptop', perm = 'sell', limit = { 6, 5000 } }, function(ctx, a)
    local l = Listings.list[a.id]
    if not l or l.f ~= ctx.f.id then return false, 'This offer is gone' end
    back(ctx.f, l)
    everybody()
    return true
end)

Core.Register('list:buy', { args = { id = V.serial, price = V.int(1, Config.Trade.maxPrice) }, where = 'laptop', perm = 'storage', limit = { 4, 5000 } }, function(ctx, a)
    local f, l = ctx.f, Listings.list[a.id]
    if not l then return false, 'This offer is gone' end
    if l.f == f.id then return false, 'This is your own offer' end
    if l.price ~= a.price then return false, 'The price has changed' end
    local from = Facilities.Get(l.f)
    local c = from and from.components[l.serial]
    if not c or c.state ~= 'listed' then return false, 'This offer is gone' end
    if Catalog.Items[c.item].tier > f.tier then return false, ('Needs a tier %d facility'):format(Catalog.Items[c.item].tier) end
    for _, p in pairs(from.partsOf[c.serial] or {}) do if Catalog.Items[p.item].tier > f.tier then return false, ('%s needs a tier %d facility'):format(Catalog.Items[p.item].label, Catalog.Items[p.item].tier) end end
    if not Components.HasSpace(f) then return false, 'The storage is full' end
    Listings.list[l.id] = nil -- nobody else can buy it while the money moves
    if not FW.Charge(ctx.src, l.price, 'hardware-marketplace') then Listings.list[l.id] = l return false, 'You do not have enough money for this' end
    DB.DeleteRecord('listing', l.id)
    local parts = each(from.partsOf[c.serial])
    Components.Put(f, c, 'storage')
    for _, p in ipairs(parts) do local slot = p.slot Components.Put(f, p, 'installed', c.serial, slot) end
    local pay = math.floor(l.price * (1 - Config.Trade.listingFee))
    Market.Credit(from, pay, 'listing', l.serial)
    DB.Ledger(f, ctx.id, 'listing', -l.price, l.serial)
    Log.Add(from, nil, 'sale', ('%s was sold for $%d'):format(l.name or l.serial, pay))
    Log.Add(f, ctx, 'order', ('Bought %s for $%d'):format(l.name or l.serial, l.price))
    Rigs.Tell(from, 'success', 'Marketplace', ('%s was sold for $%d'):format(l.name or Catalog.Items[l.item].label, pay))
    Facilities.Sync(f)
    Facilities.Sync(from, false)
    everybody()
    return true
end)

-- ── hash contracts ──────────────────────────────────────────────────────────
Contracts = { offers = {}, of = {} }

function Contracts.Renew()
    local C = Config.Contracts
    if Contracts.at and Core.Now() < Contracts.at then return end
    Contracts.at, Contracts.offers = Core.Now() + C.renewMinutes * 60, {}
    for i = 1, C.offers do
        local coin = Config.CoinOrder[(i - 1) % #Config.CoinOrder + 1]
        local size = Sim.Round(C.size[1] + (C.size[2] - C.size[1]) * math.random() ^ 2, 1)
        local id = Core.Serial('contract')
        Contracts.offers[id] = { id = id, coin = coin, need = size, client = C.clients[math.random(#C.clients)], hours = math.random(C.hours[1], C.hours[2]),
            reward = math.floor(size * Config.Coins[coin].yield * Config.Coins[coin].price * C.bonus * (0.85 + math.random() * 0.4) / 50) * 50 }
    end
end

function Contracts.Load() DB.EachRecord('contract', function(f, id, d) d.id = id Contracts.of[f.id] = Contracts.of[f.id] or {} Contracts.of[f.id][id] = d end) Contracts.Renew() end
function Contracts.Clear(f) for id in pairs(Contracts.of[f.id] or {}) do DB.DeleteRecord('contract', id) end Contracts.of[f.id] = nil end

function Contracts.View(f)
    local offers, mine = each(Contracts.offers), each(Contracts.of[f.id])
    table.sort(offers, function(a, b) return a.reward > b.reward end)
    table.sort(mine, function(a, b) return a.due < b.due end)
    return { offers = offers, mine = mine, renew = Contracts.at }
end

--- Work done for a coin in this step, in GH/s hours
function Contracts.Feed(f, coin, gh)
    local now = Core.Now()
    for id, c in pairs(Contracts.of[f.id] or {}) do
        if now > c.due then
            Contracts.of[f.id][id] = nil
            DB.DeleteRecord('contract', id)
            Log.Add(f, nil, 'contract', c.client .. ': time ran out')
            Rigs.Tell(f, 'warning', 'Contract', c.client .. ': time ran out')
        elseif c.coin == coin then
            c.have = c.have + gh
            if c.have >= c.need then
                Contracts.of[f.id][id] = nil
                DB.DeleteRecord('contract', id)
                Market.Credit(f, c.reward, 'contract', c.client)
                Log.Add(f, nil, 'contract', ('%s paid $%d'):format(c.client, c.reward))
                Rigs.Tell(f, 'success', 'Contract fulfilled', ('%s paid $%d'):format(c.client, c.reward))
            elseif (Rigs.count or 0) % 5 == 0 then DB.SaveRecord('contract', id, f.id, c) end
            return -- the same hashrate only counts once
        end
    end
end

Core.Register('contract:accept', { args = { id = V.serial }, where = 'laptop', perm = 'rigs', limit = { 5, 5000 } }, function(ctx, a)
    local f, o, n = ctx.f, Contracts.offers[a.id], 0
    if not o then return false, 'This contract is gone' end
    for _ in pairs(Contracts.of[f.id] or {}) do n = n + 1 end
    if n >= Config.Contracts.active then return false, ('%d contracts at a time'):format(Config.Contracts.active) end
    Contracts.offers[a.id] = nil
    Contracts.of[f.id] = Contracts.of[f.id] or {}
    local c = { id = o.id, coin = o.coin, need = o.need, have = 0, client = o.client, reward = o.reward, due = Core.Now() + o.hours * 3600 }
    Contracts.of[f.id][c.id] = c
    DB.SaveRecord('contract', c.id, f.id, c)
    Log.Add(f, ctx, 'contract', 'Accepted a contract of ' .. c.client)
    Facilities.Sync(f, false)
    return true
end)

Core.Register('contract:drop', { args = { id = V.serial }, where = 'laptop', perm = 'rigs', limit = { 5, 5000 } }, function(ctx, a)
    local list = Contracts.of[ctx.f.id]
    if not list or not list[a.id] then return false, 'This contract is gone' end
    list[a.id] = nil
    DB.DeleteRecord('contract', a.id)
    Facilities.Sync(ctx.f, false)
    return true
end)

-- ── blueprints ──────────────────────────────────────────────────────────────
Plans = { of = {} }
function Plans.Load() DB.EachRecord('plan', function(f, id, d) d.id = id Plans.of[f.id] = Plans.of[f.id] or {} Plans.of[f.id][id] = d end) end
function Plans.View(f) local out = each(Plans.of[f.id]) table.sort(out, function(a, b) return a.name < b.name end) return out end

local part = V.optional(V.key(Catalog.Items))
local BUILD = V.obj({ rack = part, generator = part, mobo = part, cpu = part, ram = part, m2 = part, psu = part, cooling = part, profile = V.optional(V.key(Config.Profiles)), gpus = V.optional(V.map(V.key(Catalog.Items), V.int(1, 30), 8)) })

Core.Register('plan:save', { args = { name = V.str(30, nil, 1), build = BUILD }, where = 'laptop', perm = 'storage', limit = { 5, 5000 } }, function(ctx, a)
    local f, n = ctx.f, 0
    Plans.of[f.id] = Plans.of[f.id] or {}
    local id
    for k, p in pairs(Plans.of[f.id]) do n = n + 1 if p.name == a.name then id = k end end
    if not id and n >= Config.MaxPlans then return false, ('%d blueprints at most'):format(Config.MaxPlans) end
    id = id or Core.Serial('plan')
    Plans.of[f.id][id] = { id = id, name = a.name, build = a.build }
    DB.SaveRecord('plan', id, f.id, { name = a.name, build = a.build })
    Facilities.Sync(f, false)
    return true
end)

Core.Register('plan:delete', { args = { id = V.serial }, where = 'laptop', perm = 'storage', limit = { 6, 5000 } }, function(ctx, a)
    local list = Plans.of[ctx.f.id]
    if not list or not list[a.id] then return false, 'Not found' end
    list[a.id] = nil
    DB.DeleteRecord('plan', a.id)
    Facilities.Sync(ctx.f, false)
    return true
end)
