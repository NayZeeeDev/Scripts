--[[ Facility rules as plain maths. No natives, no state: the server decides with it, the tests run it. ]]

OpsRules = {}
local R, O, C = OpsRules, Config.Ops, Catalog
local max, min, floor, log10 = math.max, math.min, math.floor, function(x) return math.log(x) / math.log(10) end

--- Sum of one effect over everything that is unlocked (Catalog.Effects)
function R.fx(f, key)
    local own, sum = f.skills, 0
    if own then for _, a in ipairs(C.Adds[key] or {}) do if (own[a[1]] or 0) >= a[2] then sum = sum + a[3] end end end
    return sum
end
--- What the rest of the script asks for, base value included
local SKILL = {
    capacity = function(f) return 1 + R.fx(f, 'cap') end, speed = function(f) return 1 - R.fx(f, 'speed') end, yield = function(f) return R.fx(f, 'yield') end,
    reliability = function(f) return 1 - R.fx(f, 'wear') end, stability = function(f) return 1 - R.fx(f, 'heat') end, automation = function(f) return R.fx(f, 'queue') end,
    packing = function(f) return O.packBase + R.fx(f, 'pack') end, facility = function(f) return 1 + R.fx(f, 'tier') end,
}
function R.skill(f, id) return SKILL[id](f) end
--- Power a machine draws while it works
function R.watts(f, item)
    local d = C.Items[item]
    return d.cat == 'washer' and max(5, floor(d.power * (1 - R.fx(f, 'power')) + 0.5)) or d.power
end
function R.dose(f) return O.dose + R.fx(f, 'dose') end
function R.repair(f)
    local gain = O.repair.gain + R.fx(f, 'repair')
    for _, x in pairs(f.equip) do if C.Items[x.item].cat == 'maintenance' then return gain + O.repair.bench end end
    return gain
end

--- Everything about a load before it starts. w = washer entry, bills = { dyed, torn } shares 0..1
function R.quote(f, w, methodId, detergent, bills)
    local m, d = C.Methods[methodId], C.Items[w.item]
    local cap = min(O.maxLoad, floor(d.cap * R.skill(f, 'capacity') + 0.5))
    local det = C.Supplies[detergent or ''] or { yield = 0, heat = 1 }
    local y = m.yield + R.skill(f, 'yield') + det.yield - (bills and bills.dyed or 0) * O.dyePenalty * (1 - R.fx(f, 'dye'))
    if (f.temp or O.ambient) >= O.hotTemp then y = y - 0.05 end
    if w.cond < 50 then y = y - 0.03 end
    local heat = m.heat * d.heat * R.skill(f, 'stability') * det.heat
    local wear = m.wear * R.skill(f, 'reliability') * (1 + (bills and bills.torn or 0) * (1 - R.fx(f, 'clog'))) * ((f.temp or 0) >= O.hotTemp and 2 or 1)
    return {
        max = max(O.minLoad, floor(cap * m.share + 0.5)), cap = cap,
        yield = max(0.30, min(O.yieldCap, y)), time = floor(m.time * R.skill(f, 'speed')), heat = heat, wear = wear,
    }
end

function R.clean(amount, yield) return floor(amount * yield + 1e-6) end

--- Chance that a cycle ends in a fault
function R.fault(f, w, bills)
    local worn = max(0, 60 - w.cond) / 100
    return min(0.6, (0.015 + worn * 0.35 + (bills and bills.torn or 0) * O.clogPerTorn * 0.4 * (1 - R.fx(f, 'clog'))) * (1 - R.fx(f, 'fault')))
end

local function works(e) return e.cond >= O.lockout and not e.broken and not e.service end
R.works = works

function R.power(f)
    local supply, draw, gens = 0, 0, 0
    for _, e in pairs(f.equip) do
        local d = C.Items[e.item]
        if d.supply and e.on and works(e) then supply, gens = supply + d.supply, gens + 1 end
        if d.power and e.on and works(e) then
            if d.cat == 'washer' then draw = draw + (e.batch and not e.batch.done and R.watts(f, e.item) or 5) else draw = draw + d.power end
        end
    end
    return supply, draw, gens
end

--- Sum of sound sources, then what the room swallows
function R.noise(f)
    local sum = 0
    for _, e in pairs(f.equip) do
        local d = C.Items[e.item]
        local live = e.on and works(e) and (d.cat ~= 'washer' or (e.batch and not e.batch.done))
        if d.noise and live then
            local db = d.noise - (d.cat == 'generator' and (f.fittings.muffler or 0) * O.noise.muffler or 0)
            sum = sum + 10 ^ (db / 10)
        end
    end
    if sum == 0 then return 0 end
    return max(0, 10 * log10(sum) - (f.fittings.baffle or 0) * O.noise.baffle - R.fx(f, 'noise'))
end

--- °C per minute: gain, cooling
function R.climate(f, powered)
    local gain, cool, coolers = 0, 0, 0
    for _, e in pairs(f.equip) do
        local d = C.Items[e.item]
        if e.on and works(e) then
            if d.cat == 'washer' and powered and e.batch and not e.batch.done then gain = gain + e.batch.heat / (e.batch.time / 60) end
            if d.cat == 'generator' then gain = gain + d.heat end
            if d.cooling and powered then cool, coolers = cool + d.cooling * (1 + R.fx(f, 'cool')), coolers + 1 end
        end
    end
    return gain, cool, coolers
end

function R.room(f)
    local n = 0
    for _, e in pairs(f.equip) do n = n + (C.Items[e.item].room or 0) end
    return floor(n * (1 + R.fx(f, 'room')) + 0.5)
end
function R.dirty(f) return f.dirty.good + f.dirty.dyed + f.dirty.torn end
function R.used(f) return R.dirty(f) + f.clean end
function R.bills(f)
    local t = R.dirty(f)
    if t <= 0 then return { dyed = 0, torn = 0 } end
    return { dyed = f.dirty.dyed / t, torn = f.dirty.torn / t }
end

--- Cycles left before the machine locks out, from its own history
function R.forecast(f, e)
    local avg = (e.hist and e.hist.cycles or 0) > 0 and e.hist.wear / e.hist.cycles or 1.5 * R.skill(f, 'reliability')
    return max(0, floor((e.cond - O.lockout) / max(0.1, avg)))
end

function R.refund(f, e) return floor(C.Items[e.item].price * (O.refund.min + (O.refund.max - O.refund.min) * e.cond / 100) * (1 + R.fx(f, 'refund'))) end

--- The five systems a facility needs, in the order the laptop lists them
function R.ready(f)
    local has = {}
    for _, e in pairs(f.equip) do has[C.Items[e.item].cat] = true end
    return { laptop = f.laptop ~= nil, power = has.generator == true, washer = has.washer == true, storage = has.storage == true, packing = has.packing == true }
end
