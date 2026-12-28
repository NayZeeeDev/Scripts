--[[
    nayzeee-cryptomining - silicon quality. Every processor and graphics card is a little different.
    The roll is worked out from the serial number, so it never changes, needs no storage and older
    parts have one too. Players only see it after a benchmark on the repair bench.
]]

Silicon = {}

local cache = setmetatable({}, { __mode = 'k' })

local function stream(serial)
    local h = 2166136261
    for i = 1, #serial do h = ((h ~ serial:byte(i)) * 16777619) & 0xffffffff end
    return function() -- xorshift32, 0..1
        h = h ~ ((h << 13) & 0xffffffff)
        h = h ~ (h >> 17)
        h = (h ~ (h << 5)) & 0xffffffff
        return h / 4294967296
    end
end

local function normal(r) return (r() + r() + r() + r() + r() + r() - 3) * 1.414 end

--- { hash, watts, therm, clock, grade, golden } or nil for parts without a chip
function Silicon.Of(c)
    local cat = Catalog.Items[c.item].cat
    if cat ~= 'gpu' and cat ~= 'cpu' then return nil end
    local q = cache[c]
    if q then return q end
    local S, r = Config.Silicon, stream(c.serial)
    for _ = 1, 4 do r() end
    local base = normal(r)
    local gold = base >= S.golden
    local function lim(v) return math.max(-2.6, math.min(2.6, v)) end
    q = {
        hash = 1 + lim(base) * S.hash * 0.5 + (gold and S.goldenHash or 0),
        watts = 1 - lim(base * 0.6 + normal(r) * 0.8) * S.watts * 0.5 - (gold and S.goldenWatts or 0),
        therm = 1 - lim(base * 0.4 + normal(r) * 0.9) * S.therm * 0.5,
        clock = math.max(2, S.clock + lim(base * 0.8 + normal(r) * 0.6) * S.clockSpread + (gold and S.goldenClock or 0)),
        golden = gold or nil,
    }
    local score = (q.hash - 1) * 9 + (1 - q.watts) * 7 + (1 - q.therm) * 2 + (q.clock - S.clock) / 12
    q.grade = gold and 'S' or score > 0.45 and 'A' or score > 0.05 and 'B' or score > -0.40 and 'C' or 'D'
    cache[c] = q
    return q
end

--- What a benchmark prints
function Silicon.Report(c)
    local q = Silicon.Of(c)
    if not q then return nil end
    return { grade = q.grade, golden = q.golden, hash = Sim.Round((q.hash - 1) * 100, 1), watts = Sim.Round((q.watts - 1) * 100, 1), therm = Sim.Round((q.therm - 1) * 100, 1), clock = Sim.Round(q.clock, 1) }
end
