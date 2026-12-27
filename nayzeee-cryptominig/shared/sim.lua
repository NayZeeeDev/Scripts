--[[
    nayzeee-cryptominig - simulation maths, shared so the planner on the laptop and the server
    use exactly the same numbers. Pure functions, no natives.
]]

Sim = {}

local floor, min, max = math.floor, math.min, math.max

function Sim.Round(v, d)
    local m = 10 ^ (d or 0)
    return floor(v * m + 0.5) / m
end

function Sim.Level(key, level)
    local t = Config.Levels[key]
    return t[max(1, min(#t, level or 1))]
end

-- Hashrate a worn card still delivers
function Sim.ConditionFactor(cond)
    if cond >= 60 then return 1.0 end
    return 0.5 + max(0, cond) / 60 * 0.5
end

function Sim.HeatFactor(temp)
    local s = Config.Sim
    if temp <= s.throttle then return 1.0 end
    return max(0.35, 1 - (temp - s.throttle) / (s.fault - s.throttle) * 0.65)
end

--- One rig. parts = list of { item, cond }. Returns watts, hash per coin and what the parts allow.
function Sim.Rig(parts, profile, network, temp)
    local p = Config.Profiles[profile] or Config.Profiles.balanced
    local out = { watts = 0, supply = 0, cool = 0, gpus = 0, maxGpus = 0, hash = {}, have = {} }
    for _, c in ipairs(Config.CoinOrder) do out.hash[c] = 0 end
    local limit, sync, gpuW, baseW = 999, 1.0, 0, 0
    for i = 1, #parts do
        local d = Catalog.Items[parts[i].item]
        if d then
            out.have[d.cat] = (out.have[d.cat] or 0) + 1
            if d.cat == 'gpu' then
                out.gpus = out.gpus + 1
                gpuW = gpuW + d.watts
                local f = Sim.ConditionFactor(parts[i].cond or 100)
                for c, h in pairs(d.hash) do out.hash[c] = out.hash[c] + h * f end
            else
                baseW = baseW + (d.watts or 0)
                if d.supply then out.supply = out.supply + d.supply end
                if d.cool then out.cool = out.cool + d.cool end
                if d.sync then sync = sync * d.sync end
                if d.maxGpus then limit = min(limit, d.maxGpus) end
                if d.slots then limit = min(limit, d.slots) end
            end
        end
    end
    out.maxGpus = limit == 999 and 0 or limit
    out.watts = baseW + gpuW * p.watts
    local k = p.hash * sync * (network or 1) * Sim.HeatFactor(temp or Config.Sim.ambient)
    for c, h in pairs(out.hash) do out.hash[c] = h * k end
    return out
end

-- Coins mined per hour for a hashrate, before the pool
function Sim.CoinsPerHour(coin, mhs) return mhs / 1000 * Config.Coins[coin].yield * Config.Balance.output end

-- Room temperature the facility settles at
function Sim.TargetTemp(heatKw, coolKw, shell)
    local per = Config.Sim.degreesPerKw * Config.Balance.heat * (shell == 'industrial' and Config.Sim.industrialFactor or 1)
    return min(90, Config.Sim.ambient + heatKw * 0.25 + max(0, heatKw - coolKw) * per)
end

-- 1 optimal, 2 warm, 3 hot, 4 critical
function Sim.Zone(temp)
    local s = Config.Sim
    return temp >= s.throttle and 4 or temp >= s.warn and 3 or temp >= s.warm and 2 or 1
end

--- Air coolers follow the demand: share of full power needed to remove the heat nothing else removes
function Sim.AirDuty(heatKw, passiveKw, airKw)
    if airKw <= 0 then return 0 end
    return max(0.08, min(1, (heatKw - passiveKw) / airKw))
end

function Sim.BestCoin(hash)
    local best, val
    for _, c in ipairs(Config.CoinOrder) do
        if (hash[c] or 0) > (val or 0) then best, val = c, hash[c] end
    end
    return best
end

--- Planner: what a build would do inside a facility.
--- build = { [slot category] = item, gpus = { [item] = count } }, now = current facility figures
function Sim.Project(build, now, prices)
    local parts, cost = {}, 0
    local extraKw = 0
    for _, cat in ipairs({ 'rack', 'generator', 'mobo', 'cpu', 'ram', 'm2', 'psu', 'cooling' }) do
        local d = build[cat] and Catalog.Items[build[cat]]
        if d and d.cat == cat then
            cost = cost + d.price
            if cat == 'generator' then extraKw = extraKw + d.kw else parts[#parts + 1] = { item = build[cat], cond = 100 } end
        end
    end
    for item, n in pairs(build.gpus or {}) do
        local d = Catalog.Items[item]
        if d and d.cat == 'gpu' then
            n = max(0, min(30, floor(tonumber(n) or 0)))
            cost = cost + d.price * n
            for _ = 1, n do parts[#parts + 1] = { item = item, cond = 100 } end
        end
    end
    local profile = Config.Profiles[build.profile] and build.profile or 'balanced'
    local cold = Sim.Rig(parts, profile, now.network, Config.Sim.ambient)
    local load = now.load + cold.watts / 1000
    local cap = now.capacity + extraKw
    local cool = now.cooling + cold.cool
    local temp = Sim.TargetTemp(load, cool, now.shell)
    local rig = Sim.Rig(parts, profile, now.network, temp)
    local out = {
        cost = cost, watts = Sim.Round(rig.watts), supply = rig.supply, gpus = rig.gpus, maxGpus = rig.maxGpus,
        load = Sim.Round(load, 2), capacity = Sim.Round(cap, 1), temp = Sim.Round(temp, 1), cooling = Sim.Round(cool, 1),
        coins = {}, best = Sim.BestCoin(rig.hash), issues = {}, hourly = Sim.Round(rig.watts / 1000 * Config.Billing.rate, 2),
    }
    for _, c in ipairs(Config.CoinOrder) do
        local perHour = Sim.CoinsPerHour(c, rig.hash[c])
        out.coins[#out.coins + 1] = { id = c, name = Config.Coins[c].name, hash = Sim.Round(rig.hash[c], 1), perHour = Sim.Round(perHour, 3),
            value = Sim.Round(perHour * (prices and prices[c] or Config.Coins[c].price)) }
    end
    local function issue(level, text) out.issues[#out.issues + 1] = { level = level, text = text } end
    for _, cat in ipairs({ 'rack', 'mobo', 'cpu', 'ram', 'm2', 'psu', 'cooling' }) do
        if not build[cat] then issue('info', Catalog.Cat[cat].label .. ' not selected') end
    end
    local slots = build.rack and Catalog.Items[build.rack] and Catalog.Items[build.rack].slots or 0
    if build.rack and rig.gpus > slots then issue('bad', ('%d cards do not fit a %d-slot rack'):format(rig.gpus, slots)) end
    for _, cat in ipairs({ 'mobo', 'cpu', 'ram' }) do
        local d = build[cat] and Catalog.Items[build[cat]]
        if d and rig.gpus > d.maxGpus then issue('bad', ('%s drives %d cards at most'):format(d.label, d.maxGpus)) end
    end
    if build.psu and rig.watts > rig.supply then issue('bad', ('Power supply is short: %d W needed, %d W available'):format(floor(rig.watts), rig.supply)) end
    if rig.gpus == 0 then issue('info', 'No graphics cards selected') end
    if load > cap then issue('bad', ('Breaker would trip: %.1f of %.1f kW'):format(load, cap)) end
    if temp >= Config.Sim.fault then issue('bad', ('Room would reach %.0f °C and shut down'):format(temp))
    elseif temp >= Config.Sim.warn then issue('warn', ('Room would settle at %.0f °C'):format(temp)) end
    return out
end
