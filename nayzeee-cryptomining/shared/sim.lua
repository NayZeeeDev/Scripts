--[[
    nayzeee-cryptomining - simulation maths, shared so the planner on the laptop and the server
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

-- tuning that changes nothing
local STOCK = { core = 0, mem = 0, volt = 100, fan = 0 }

--- Fan speed in percent for a card temperature: fixed, or read from the curve (points at 45, 65, 85 degrees)
function Sim.FanSpeed(tune, temp)
    if tune.fan and tune.fan > 0 then return tune.fan end
    local c = tune.curve or Config.Tuning.curve
    if temp <= 45 then return c[1] end
    if temp <= 65 then return c[1] + (c[2] - c[1]) * (temp - 45) / 20 end
    if temp <= 85 then return c[2] + (c[3] - c[2]) * (temp - 65) / 20 end
    return c[3]
end

--- One rig. parts = list of { item, cond, q = silicon, paste, fault }. Returns watts, hash per coin and what the parts allow.
--- o (optional) = { tune, dust, room, fluid, load = share of the wiring rating }: with it the card temperature and stability are worked out too
function Sim.Rig(parts, profile, network, temp, o)
    local p = Config.Profiles[profile] or Config.Profiles.balanced
    local tune = profile == 'custom' and o and o.tune or STOCK
    local out = { watts = 0, supply = 0, cool = 0, gpus = 0, maxGpus = 0, hash = {}, have = {}, faults = 0, low = 100 }
    for _, c in ipairs(Config.CoinOrder) do out.hash[c] = 0 end
    local volt = tune.volt / 100
    local limit, sync, gpuW, baseW, fanW = 999, 1.0, 0, 0, 0
    local paste, therm, clock, n = 0, 0, 1e9, 0
    for i = 1, #parts do
        local x = parts[i]
        local d = Catalog.Items[x.item]
        if d then
            local cond, q, fault = x.cond or 100, x.q, x.fault
            out.have[d.cat] = (out.have[d.cat] or 0) + 1
            if fault then out.faults = out.faults + 1 end
            if d.cat == 'gpu' then
                out.gpus, n = out.gpus + 1, n + 1
                gpuW = gpuW + d.watts * (q and q.watts or 1) * (fault == 'vrm' and 0.25 or 1)
                local f = Sim.ConditionFactor(cond) * (q and q.hash or 1) * (fault == 'vrm' and 0 or fault == 'fan' and 0.6 or fault == 'riser' and 0 or 1)
                for c, h in pairs(d.hash) do
                    local w = Config.Tuning.weight[c] or { 0.5, 0.5 }
                    out.hash[c] = out.hash[c] + h * f * (1 + tune.core / 100 * w[1] + tune.mem / 100 * w[2])
                end
                paste = paste + (x.paste or 100)
                therm = therm + (q and q.therm or 1) * (fault == 'fan' and 1.5 or 1)
                clock = min(clock, q and q.clock or Config.Silicon.clock)
            else
                if d.cat == 'cooling' then
                    if fault ~= 'fan' then out.cool = out.cool + d.cool fanW = fanW + (d.watts or 0) end
                else
                    baseW = baseW + (d.watts or 0) * (q and q.watts or 1)
                end
                if d.supply then out.supply = out.supply + d.supply * (fault == 'psu' and 0.5 or 1) end
                if d.sync then sync = sync * d.sync end
                if q and d.cat == 'cpu' then sync = sync * (1 + (q.hash - 1) * 0.25) end
                if d.maxGpus then limit = min(limit, d.maxGpus) end
                if d.slots then limit = min(limit, d.slots) end
            end
        end
    end
    out.maxGpus = limit == 999 and 0 or limit
    local power = volt * volt * (1 + tune.core * 0.006 + tune.mem * 0.003)
    gpuW = gpuW * p.watts * power
    local room = temp or Config.Sim.ambient
    local k = p.hash * sync * (network or 1) * Sim.HeatFactor(o and o.fluid and Config.Sim.ambient or room)
    out.fan = 70
    if o and n > 0 then
        -- card temperature: room (or fluid) plus the rise from its own watts, less airflow, dry paste
        paste, therm = paste / n, therm / n
        local each = gpuW / n
        local dry = (1 + (100 - paste) / 100 * Config.Care.pasteHeat) * therm
        local core
        if o.fluid then
            core = o.fluid + each * 0.055 * dry
            out.fan = 0
        else
            core = room + 30
            for _ = 1, 6 do -- fans react to the heat and the heat to the fans
                local air = (0.35 + Sim.FanSpeed(tune, core) / 100 * 0.93) * (1 - (o.dust or 0) / 100 * Config.Care.dustAir)
                core = core * 0.4 + (room + each * 0.112 * dry * (0.72 + 0.28 * min(1.6, each / 300)) / max(0.25, air)) * 0.6
            end
            out.fan = Sim.FanSpeed(tune, core)
        end
        out.core = core
        if core > Config.Tuning.throttle then k = k * max(0.4, 1 - (core - Config.Tuning.throttle) * 0.035) end
        -- how far the settings are from what the weakest chip can hold
        local stress = max(0, tune.core) + max(0, tune.mem) * 0.55
        out.stable = clock + (tune.volt - 100) * 0.7 - max(0, core - 62) * 0.45 + (o.fluid and 7 or 0)
        out.over = max(0, stress - out.stable)
        out.paste = paste
        local s = out.fan / 70
        if not o.fluid then
            fanW = fanW * (0.35 + 0.65 * s * s)
            out.cool = out.cool * min(1.15, 0.55 + 0.45 * s) * (1 - (o.dust or 0) / 100 * Config.Care.dustAir * 0.6)
        end
        out.each = each
    end
    out.watts = baseW + fanW + gpuW
    for c, h in pairs(out.hash) do out.hash[c] = h * k end
    return out
end

--- Tariff band of an in-game hour: name, factor
function Sim.Band(hour)
    if not Config.Tariff.enabled then return 'day', 1.0 end
    for _, b in ipairs(Config.Tariff.bands) do
        local from, to = b[2], b[3]
        if from < to and hour >= from and hour < to or from > to and (hour >= from or hour < to) then return b[1], b[4] end
    end
    return 'day', 1.0
end

--- Share of its peak a solar panel delivers
function Sim.Sun(hour) return hour > 5 and hour < 20 and max(0, math.sin((hour - 5) / 15 * math.pi)) or 0 end

--- Fluid temperature of the tanks: heat they give off, what the dry coolers take
function Sim.Fluid(heat, dry)
    if heat <= 0.01 then return 30.0 end
    if dry <= 0 then return min(95, 34 + heat * 9) end
    local l = heat / dry
    return min(95, l <= 1 and 34 + 14 * l or 48 + (l - 1) * 45)
end

-- Factors of the block chain (difficulty, halvings, news). The server keeps them current.
Sim.Chain = {}

-- Coins mined per hour for a hashrate, before the pool
function Sim.CoinsPerHour(coin, mhs) return mhs / 1000 * Config.Coins[coin].yield * Config.Balance.output * (Sim.Chain[coin] or 1) end

--- A big hall warms up slower
function Sim.ShellFactor(shell) return shell == 'mega' and Config.Sim.megaFactor or shell == 'industrial' and Config.Sim.industrialFactor or 1 end

-- Room temperature the facility settles at
function Sim.TargetTemp(heatKw, coolKw, shell)
    local per = Config.Sim.degreesPerKw * Config.Balance.heat * Sim.ShellFactor(shell)
    return min(90, Config.Sim.ambient + heatKw * 0.25 + max(0, heatKw - coolKw) * per)
end

-- 1 optimal, 2 warm, 3 hot, 4 critical
function Sim.Zone(temp)
    local s = Config.Sim
    return temp >= s.throttle and 4 or temp >= s.warn and 3 or temp >= s.warm and 2 or 1
end

--- Air coolers follow the demand: share of full power needed to remove the heat nothing else removes.
--- With a thermostat the room may get as warm as its target, which saves power.
function Sim.AirDuty(heatKw, passiveKw, airKw, target, shell)
    if airKw <= 0 then return 0 end
    local spare = 0
    if target then
        local per = Config.Sim.degreesPerKw * Config.Balance.heat * Sim.ShellFactor(shell)
        spare = (target - Config.Sim.ambient - heatKw * 0.25) / per
    end
    return max(0.08, min(1, (heatKw - passiveKw - spare) / airKw))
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
    local tank = build.rack and Catalog.Items[build.rack] and Catalog.Items[build.rack].immersion
    local cool = now.cooling + (tank and 0 or cold.cool)
    local temp = Sim.TargetTemp((now.heat or now.load) + (tank and 0 or cold.watts / 1000), cool, now.shell)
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
