--[[
    nayzeee-cryptomining - the live economy. config.lua and catalog.lua are the starting point; values changed in
    the admin panel are laid over them while the server runs. They are kept in the
    database (nayzeee_cryptomining_meta).
]]

Economy = {}

-- key -> { lowest, highest, where it lives }
Economy.General = {
    rate            = { 0, 1000, Config.Billing, 'rate' },
    generatorFactor = { 0, 2, Config.Billing, 'generatorFactor' },
    reviewHours     = { 0.25, 168, Config.Billing, 'reviewHours' },
    floor           = { 0, 10000000, Config.Billing, 'floor' },
    resell          = { 0, 1, Config, 'ResellRate' },
    sellFee         = { 0, 0.5, Config.Market, 'sellFee' },
    delivery        = { 0, 7200, Config.Delivery, 'baseSeconds' },
    output          = { 0, 10, Config.Balance, 'output' },
    wear            = { 0, 10, Config.Balance, 'wear' },
    heat            = { 0, 5, Config.Balance, 'heat' },
}
local COIN = { price = { 0.0001, 10000000 }, min = { 0.0001, 10000000 }, max = { 0.0001, 10000000 }, yield = { 0, 1000000 }, swing = { 0, 0.5 } }
local PRICE = { 0, 100000000 }
local RACKS = { 1, 200 }

local function ok(v, lim) return type(v) == 'number' and v == v and v >= lim[1] and v <= lim[2] end

--- Everything the panel can change, as it is right now
function Economy.Get()
    local out = { general = {}, tiers = {}, coins = {}, items = {}, supplies = {}, infra = {} }
    for k, f in pairs(Economy.General) do out.general[k] = f[3][f[4]] end
    for i = 1, Config.MaxTier do out.tiers[i] = { price = Config.TierPrice[i] or 0, racks = Config.TierRacks[i] } end
    for id, c in pairs(Config.Coins) do out.coins[id] = { price = c.price, min = c.min, max = c.max, yield = c.yield, swing = c.swing } end
    for id, d in pairs(Catalog.Items) do out.items[id] = d.price end
    for id, d in pairs(Catalog.Supplies) do out.supplies[id] = d.price end
    for id, d in pairs(Config.Infrastructure) do out.infra[id] = d.price end
    return out
end

--- Copies the known, valid values of `t` over the current ones. strict: nil when anything is out of range.
function Economy.Clean(t, strict)
    if type(t) ~= 'table' then return nil end
    local out, bad = Economy.Get(), false
    local function put(dst, key, v, lim, whole)
        if v == nil then return end
        if not ok(v, lim) then bad = true return end
        dst[key] = whole and math.floor(v + 0.5) or v
    end
    local function sub(k) return type(t[k]) == 'table' and t[k] or {} end
    for k, f in pairs(Economy.General) do put(out.general, k, sub('general')[k], f) end
    for i = 1, Config.MaxTier do
        local x = sub('tiers')[i] or sub('tiers')[tostring(i)]
        if type(x) == 'table' then
            if i > 1 then put(out.tiers[i], 'price', x.price, PRICE, true) end
            put(out.tiers[i], 'racks', x.racks, RACKS, true)
        end
    end
    for id, cur in pairs(out.coins) do
        local x = sub('coins')[id]
        if type(x) == 'table' then
            for k, lim in pairs(COIN) do put(cur, k, x[k], lim) end
            if cur.min > cur.max or cur.price < cur.min or cur.price > cur.max then
                bad = true
                local c = Config.Coins[id]
                cur.price, cur.min, cur.max = c.price, c.min, c.max
            end
        end
    end
    for id in pairs(out.items) do put(out.items, id, sub('items')[id], PRICE, true) end
    for id in pairs(out.supplies) do put(out.supplies, id, sub('supplies')[id], PRICE, true) end
    for id in pairs(out.infra) do put(out.infra, id, sub('infra')[id], PRICE, true) end
    if strict and bad then return nil end
    return out
end

function Economy.Apply(t)
    for k, f in pairs(Economy.General) do f[3][f[4]] = t.general[k] end
    for i = 1, Config.MaxTier do
        local x = t.tiers[i] or t.tiers[tostring(i)]
        if i > 1 then Config.TierPrice[i] = x.price end
        Config.TierRacks[i] = x.racks
    end
    for id, x in pairs(t.coins) do for k, v in pairs(x) do Config.Coins[id][k] = v end end
    for id, p in pairs(t.items) do Catalog.Items[id].price = p end
    for id, p in pairs(t.supplies) do Catalog.Supplies[id].price = p end
    for id, p in pairs(t.infra) do Config.Infrastructure[id].price = p end
end

Economy.Defaults = Economy.Get()
