--[[
    nayzeee-cryptomining - rigs: first boot, start and stop, profiles, live figures, and the simulation step
    that produces heat, wear, electricity cost and coins
]]

Rigs = {}

local function rigParts(f, e)
    local out = { { item = e.item, cond = 100 } }
    for _, c in pairs(Equipment.Parts(f, e.id)) do out[#out + 1] = { item = c.item, cond = c.cond, q = Silicon.Of(c), paste = c.d.p, fault = c.d.f, c = c } end
    return out
end

--- Really mining: switched on, its row has power, and it is not waiting for the cheap tariff
function Rigs.Active(f, e)
    return e.rig ~= nil and e.rig.running and Power.On(f, 'row' .. Catalog.Row(f.shell, e.x)) and not (e.rig.night and Config.Tariff.enabled and Grid.band ~= 'night')
end

local function stats(f, e, net, profile)
    local r, d = e.rig, Catalog.Items[e.item]
    return Sim.Rig(rigParts(f, e), profile or r.profile, net, f.temp, { tune = r.tune or { core = 0, mem = 0, volt = 100, fan = 0 }, dust = d.immersion and 0 or r.dust, fluid = d.immersion and (f.fluid or 30) or nil })
end

--- Recalculates load, capacity, cooling and every rig. Called after each change and each step.
function Rigs.Refresh(f)
    local s, shell = f.s, Config.Shells[f.shell]
    local powered, hvac = Power.On(f), Power.On(f, 'hvac')
    local net = Power.On(f, 'aux') and Sim.Level('network', f.levels.network) or 1.0
    local grid = Sim.Level('power', f.levels.power) * Grid.level
    local live = { rigs = 0, online = 0, stats = {}, rows = {}, limits = {}, sun = Sim.Sun(Grid.hour), tanks = 0 }
    local gen, sol, ups, load, room = 0, 0, 0, 0, 0
    local fans, air, airMax, hvacLoad, dry, dryMax, tank = 0, 0, 0, 0, 0, 0, 0
    local kwh, charge = 0, 0
    for i = 1, shell.rows do live.rows['row' .. i] = 0 end
    for id, e in pairs(f.equipment) do
        local d, c = Catalog.Items[e.item], f.components[id]
        local alive = c ~= nil and c.cond > 0 and not e.off
        if d.cat == 'generator' then
            if alive and (not Config.Fuel.enabled or (e.fuel or d.litres) > 0.01) then gen = gen + d.kw end
        elseif d.cat == 'solar' then
            if alive then sol = sol + d.kw * live.sun end
        elseif d.cat == 'ups' then
            if alive then
                kwh, charge = kwh + d.kwh, charge + (e.charge or 0)
                live.batteryKw = (live.batteryKw or 0) + d.kw
                if (e.charge or 0) > 0.05 then ups = ups + d.kw end
            end
        elseif d.cat == 'cooling' or d.cat == 'exhaust' then
            if hvac and alive then fans = fans + d.cool * (c.d.f == 'fan' and 0 or 1) hvacLoad = hvacLoad + d.watts / 1000 end
        elseif d.cat == 'aircon' then
            if hvac and alive then air = air + d.cool airMax = airMax + d.watts / 1000 end
        elseif d.cat == 'drycooler' then
            if hvac and alive then dry = dry + d.dry dryMax = dryMax + d.watts / 1000 end
        elseif d.cat == 'thermostat' then
            live.thermostat = alive and powered or live.thermostat
        elseif e.rig then
            local st = stats(f, e, net)
            live.stats[id] = st
            live.rigs = live.rigs + 1
            if d.immersion then live.tanks = live.tanks + 1 end
            if st.faults > 0 or e.rig.fault then live.faulty = true end
            if Rigs.Active(f, e) then
                live.online = live.online + 1
                local kw, key = st.watts / 1000, 'row' .. Catalog.Row(f.shell, e.x)
                load, live.rows[key] = load + kw, live.rows[key] + kw
                if d.immersion then tank = tank + kw else room, fans = room + kw, fans + st.cool end
            end
        end
    end
    local cool = 0
    if powered then
        live.rows.light = Power.On(f, 'light') and Config.Circuits.lighting or 0
        live.rows.aux = Power.On(f, 'aux') and Config.Circuits.aux or 0
        local base = live.rows.light + live.rows.aux
        load, room = load + base, room + base
        if hvac then cool = cool + Sim.Level('cooling', f.levels.cooling) end
    end
    cool = cool + fans
    local heat = room + hvacLoad                         -- every watt inside becomes heat, air and dry coolers blow theirs outside
    live.duty = hvac and Sim.AirDuty(heat, cool, air, live.thermostat and s.target or nil, f.shell) or 0
    live.airDraw, live.airMax = Sim.Round(airMax * live.duty, 3), Sim.Round(airMax, 2)
    local dryDuty = tank > 0 and dry > 0 and math.max(0.15, math.min(1, tank / dry)) or 0
    hvacLoad = hvacLoad + airMax * live.duty + dryMax * dryDuty
    load, cool = load + hvacLoad, cool + air
    live.rows.hvac = hvacLoad
    live.fans, live.air = Sim.Round(fans, 2), Sim.Round(air, 2)
    live.dry, live.tankHeat, live.fluid = dry, tank, f.fluid or 30
    -- who delivers: sun, city grid, generators, battery. The battery steps in earlier during peak prices.
    local left = powered and load or 0
    local mix = { solar = math.min(left, sol) }
    left = left - mix.solar
    mix.ups = s.battery == 'peak' and Grid.band == 'peak' and math.min(left, ups) or 0
    left = left - mix.ups
    mix.grid = math.min(left, grid)
    left = left - mix.grid
    mix.gen = math.min(left, gen)
    left = left - mix.gen
    mix.ups = mix.ups + math.min(left, ups - mix.ups)
    -- charging uses what the grid has to spare, and only while power is not expensive
    mix.charge = powered and mix.ups == 0 and Grid.level >= 1 and charge < kwh - 0.01 and Grid.band ~= 'peak' and math.min((live.batteryKw or 0) * 0.6, math.max(0, (grid + sol - load) * 0.8)) or 0
    for k, v in pairs(mix) do mix[k] = Sim.Round(v, 3) end
    live.mix, live.charge, live.batteryKwh = mix, charge, kwh
    live.cost = powered and Sim.Round((mix.grid + mix.charge) * Grid.Rate() + (Config.Fuel.enabled and 0 or mix.gen * Config.Billing.generatorFactor * Config.Billing.rate), 2) or 0
    live.load, live.grid, live.generators, live.solar, live.ups = Sim.Round(load, 3), Sim.Round(grid, 2), gen, Sim.Round(sol, 2), ups
    live.capacity, live.cooling, live.heat = Sim.Round(grid + gen + sol + ups, 2), Sim.Round(cool, 2), Sim.Round(heat, 2)
    live.target = Sim.Round(Sim.TargetTemp(heat, cool, f.shell), 1)
    local C, supply = Config.Circuits, Sim.Level('power', f.levels.power) + gen + sol + ups
    for i = 1, shell.rows do live.limits['row' .. i] = s.legacy and supply or math.max(3.5, supply * (C.rowShare[shell.rows] or 0.6)) end
    live.limits.hvac = s.legacy and supply or math.max(C.hvacMin, supply * C.hvacShare)
    f.live = live
    -- blackout and nothing of its own: the whole building is dead until the grid is back
    local black = Grid.level < 0.1 and gen + sol + ups < 0.2 or nil
    if black ~= f.black then f.black = black return Rigs.Refresh(f) end
    return live
end

local function tell(f, kind, title, msg)
    for src, s in pairs(Core.sessions) do if s.id == f.id then Core.Notify(src, kind, title, msg, 7000) end end
    local owner = f.owner and FW.Source(f.owner)
    if owner and not (Core.sessions[owner] and Core.sessions[owner].id == f.id) then Core.Notify(owner, kind, f.label, msg, 7000) end
end
Rigs.Tell = tell

--- Switches running rigs off. resume = they were stopped by the building, not by a person
function Rigs.StopAll(f, resume)
    for _, e in pairs(f.equipment) do
        if e.rig and e.rig.running then
            e.rig.running, e.rig.resume = false, resume == true
            DB.SaveEquipment(f, e)
        end
    end
end

--- Drops every breaker that carries too much. Returns true when something tripped.
function Rigs.CheckLoad(f)
    local live = Rigs.Refresh(f)
    if not Power.On(f) then return false end
    local hit
    for k, limit in pairs(live.limits) do
        if not f.s.trip[k] and (live.rows[k] or 0) > limit + 0.001 then
            Power.Trip(f, k, live.rows[k], limit)
            hit = true
        end
    end
    if hit then live = Rigs.Refresh(f) end
    if live.load > live.capacity and Grid.level < 1 then
        -- not our fault: the rigs go down until the city grid is back, no breaker has to be reset
        Rigs.StopAll(f, true)
        Rigs.Refresh(f)
        Log.Add(f, nil, 'power', 'Rigs stopped: not enough power during the outage')
        return true
    end
    if live.load > live.capacity then
        f.tripped, hit = true, true
        Rigs.StopAll(f, true)
        Rigs.Refresh(f)
        Log.Add(f, nil, 'breaker', ('Main breaker tripped at %.1f of %.1f kW'):format(live.load, live.capacity))
        tell(f, 'error', 'Main switch dropped', ('Too much power: %.1f of %.1f kW. Stop a rig, then push the big lever up again.'):format(live.load, live.capacity))
    end
    if hit then DB.SaveFacility(f) end
    return hit == true
end

--- Automation: bring back what the building switched off, as long as it fits. row = only this row
function Rigs.Resume(f, row)
    if not Power.On(f) then return end
    local auto = f.levels.automation >= Config.AutoRestartLevel
    for _, e in pairs(f.equipment) do
        local n = e.rig and Catalog.Row(f.shell, e.x)
        if e.rig and e.rig.resume and (not row or row == n) and Power.On(f, 'row' .. n) then
            e.rig.resume = false
            if auto and e.rig.booted and not e.rig.fault then
                e.rig.running = true
                local live = Rigs.Refresh(f)
                if live.load > live.capacity or live.rows['row' .. n] > live.limits['row' .. n] then e.rig.running = false end
            end
            DB.SaveEquipment(f, e)
        end
    end
    Rigs.Refresh(f)
end

--- How hard the risers and cables work: 1 = what they are made for
function Rigs.Wiring(r, each)
    if not each then return 0 end
    return Sim.Round(math.max(each / Config.Wiring.riser[r.riser], each / Config.Wiring.cable[r.cable]), 2)
end

function Rigs.View(f)
    local out = {}
    for id, e in pairs(f.equipment) do
        if e.rig then
            local r, s = e.rig, f.live.stats[id]
            local parts, low, sum, n = {}, 100, 0, 0
            for slot, c in pairs(Equipment.Parts(f, id)) do
                parts[slot] = Components.One(c)
                low, sum, n = math.min(low, c.cond), sum + c.cond, n + 1
            end
            local missing = {}
            for _, step in ipairs(Catalog.Steps) do
                if step == 'gpu' then if s.gpus == 0 then missing[#missing + 1] = 'gpu' end
                elseif not parts[step] then missing[#missing + 1] = step end
            end
            local hash = {}
            for c, h in pairs(s.hash) do hash[c] = Sim.Round(h, 1) end
            local perHour = Sim.CoinsPerHour(r.coin, s.hash[r.coin]) * (1 - Config.Pools[f.pool].fee)
            out[#out + 1] = {
                id = id, name = r.name, item = e.item, slots = Catalog.Items[e.item].slots, gpus = s.gpus, parts = parts, missing = missing,
                booted = r.booted, running = r.running, profile = r.profile, coin = r.coin, best = Sim.BestCoin(s.hash), fault = r.fault,
                hash = hash, watts = Sim.Round(s.watts), supply = s.supply, cond = n > 0 and Sim.Round(low, 1) or 100, avg = n > 0 and Sim.Round(sum / n, 1) or 100,
                temp = Sim.Round(Rigs.Active(f, e) and s.core or f.temp, 1), row = Catalog.Row(f.shell, e.x), active = Rigs.Active(f, e), night = r.night, tank = Catalog.Items[e.item].immersion,
                dust = Sim.Round(r.dust or 0), paste = s.paste and Sim.Round(s.paste) or nil, fan = Sim.Round(s.fan or 0), tune = r.tune, stable = s.stable and Sim.Round(s.stable, 1) or nil, over = s.over and Sim.Round(s.over, 1) or nil,
                riser = r.riser, cable = r.cable, rh = Sim.Round(r.rh or 100), ch = Sim.Round(r.ch or 100), each = s.each and Sim.Round(s.each) or nil, wire = Rigs.Wiring(r, s.each), risk = Sim.Round(e.risk or 0), faults = s.faults, fire = f.fires[id] and true or nil,
                perHour = Sim.Round(perHour, 4), value = Sim.Round(perHour * Market.prices[r.coin].price),
            }
        end
    end
    table.sort(out, function(a, b) return a.name == b.name and a.id < b.id or a.name < b.name end)
    return out
end

-- ── requests ────────────────────────────────────────────────────────────────
local function rack(ctx, a)
    local e = ctx.f.equipment[a.rig]
    if not e or not e.rig then return nil end
    return e
end

--- Hardware check of the first boot. Returns the list of checks and whether all passed.
function Rigs.Integrity(f, e)
    local checks, pass = {}, true
    local parts = Equipment.Parts(f, e.id)
    local function add(label, ok, note)
        checks[#checks + 1] = { label = label, ok = ok, note = note }
        if not ok then pass = false end
    end
    for _, s in ipairs(Catalog.Steps) do
        if s ~= 'gpu' then
            local c = parts[s]
            if not c then add(Catalog.Cat[s].label, false, 'Not installed')
            else add(Catalog.Cat[s].label, c.cond >= Config.Bench.minCondition, ('%s  %.1f%%'):format(c.serial, c.cond)) end
        end
    end
    local n, bad = 0, 0
    for slot, c in pairs(parts) do
        if slot:sub(1, 3) == 'gpu' then n = n + 1 if c.cond < Config.Bench.minCondition then bad = bad + 1 end end
    end
    add('Graphics cards', n > 0 and bad == 0, n == 0 and 'None installed' or bad > 0 and ('%d of %d worn out'):format(bad, n) or ('%d detected'):format(n))
    local s = Sim.Rig(rigParts(f, e), 'balanced', 1, Config.Sim.ambient)
    add('Card support', n <= s.maxGpus, ('%d of %d'):format(n, s.maxGpus))
    local broken = 0
    for _, c in pairs(parts) do if c.d.f then broken = broken + 1 end end
    add('Self test', broken == 0, broken == 0 and 'No faults found' or ('%d part%s not answering'):format(broken, broken > 1 and 's' or ''))
    add('Risers and cables', (e.rig.rh or 100) > 10 and (e.rig.ch or 100) > 10, ('%d%% and %d%%'):format(math.floor(e.rig.rh or 100), math.floor(e.rig.ch or 100)))
    add('Power headroom', s.watts <= s.supply, ('%d W of %d W'):format(math.floor(s.watts), s.supply))
    return checks, pass
end

Core.Register('rig:boot', { args = { rig = V.serial }, where = 'laptop', perm = 'rigs', limit = { 4, 5000 } }, function(ctx, a)
    local e = rack(ctx, a)
    if not e then return false, 'Rig not found' end
    if e.rig.running then return false, 'This rig is already running' end
    if e.busy and next(e.busy) then return false, 'Somebody is working on this rack' end
    if ctx.f.fires[e.id] then return false, 'The rack is burning' end
    if not Power.On(ctx.f, 'row' .. Catalog.Row(ctx.f.shell, e.x)) then return false, 'This row has no power. Check its switch at the power panel' end
    local checks, pass = Rigs.Integrity(ctx.f, e)
    e.rig.booted = pass
    if pass then e.rig.fault = nil end
    DB.SaveEquipment(ctx.f, e)
    Facilities.Sync(ctx.f)
    return { checks = checks, pass = pass }
end)

Core.Register('rig:power', { args = { rig = V.serial, on = V.bool }, where = 'laptop', perm = 'rigs', limit = { 10, 5000 } }, function(ctx, a)
    local f, e = ctx.f, rack(ctx, a)
    if not e then return false, 'Rig not found' end
    local r = e.rig
    if a.on then
        if r.running then return false, 'This rig is already running' end
        if not r.booted then return false, 'Press First boot before you start it' end
        if e.busy and next(e.busy) then return false, 'Somebody is working on this rack' end
        if f.disconnected then return false, 'Your power was cut off. Pay the electricity bill first' end
        if f.tripped then return false, 'The main switch dropped. Push the big lever up at the power panel' end
        if not f.s.main then return false, 'The power is off. Push the big lever up at the power panel' end
        if not Power.On(f, 'row' .. Catalog.Row(f.shell, e.x)) then return false, 'The switch of this row is off. Turn it on at the power panel' end
        if f.temp >= Config.Sim.throttle and r.fault == 'overheat' then return false, 'The room is still too hot' end
        local s = stats(f, e, 1)
        if s.watts > s.supply then return false, 'The power supply of this rig is too weak for this. Choose Eco or build in a stronger one' end
        r.running, r.fault, r.resume = true, nil, false
        DB.SaveEquipment(f, e)
        Log.Add(f, ctx, 'rig', 'Started ' .. r.name)
        if Rigs.CheckLoad(f) then Facilities.Sync(f) return false, 'Too much power was used and a switch dropped. Reset it at the power panel' end
    else
        if not r.running then return false, 'This rig is not running' end
        r.running, r.resume = false, false
        DB.SaveEquipment(f, e)
        Log.Add(f, ctx, 'rig', 'Stopped ' .. r.name)
        Rigs.Refresh(f)
    end
    Facilities.Sync(f)
    return true
end)

Core.Register('rig:set', { args = { rig = V.serial, profile = V.optional(V.key(Config.Profiles)), coin = V.optional(V.key(Config.Coins)) }, where = 'laptop', perm = 'rigs', limit = { 12, 5000 } }, function(ctx, a)
    local f, e = ctx.f, rack(ctx, a)
    if not e then return false, 'Rig not found' end
    local r = e.rig
    if (a.profile or r.profile) == r.profile and (a.coin or r.coin) == r.coin then return true end
    if a.profile then
        local s = stats(f, e, 1, a.profile)
        if s.watts > s.supply and s.gpus > 0 then return false, 'The power supply of this rig is too weak for this. Choose Eco or build in a stronger one' end
        r.profile = a.profile
    end
    if a.coin then r.coin = a.coin end
    DB.SaveEquipment(f, e)
    if Rigs.CheckLoad(f) then Facilities.Sync(f) return false, 'Too much power was used and a switch dropped. Reset it at the power panel' end
    Facilities.Sync(f, false)
    return true
end)

local curve = function(v)
    if type(v) ~= 'table' or #v ~= 3 then return nil end
    local lo, hi = Config.Tuning.fan[1], Config.Tuning.fan[2]
    local out = {}
    for i = 1, 3 do local x = V.num(lo, hi)(v[i]) if not x or i > 1 and x < out[i - 1] then return nil end out[i] = math.floor(x) end
    return out
end
local T = Config.Tuning

--- Flashes own clocks, voltage and fans, and switches the rig to the Custom preset. The rig restarts.
Core.Register('rig:tune', { args = { rig = V.serial, core = V.int(T.core[1], T.core[2]), mem = V.int(T.mem[1], T.mem[2]), volt = V.int(T.volt[1], T.volt[2]), fan = V.int(0, 100), curve = V.optional(curve) }, where = 'laptop', perm = 'rigs', limit = { 6, 5000 } }, function(ctx, a)
    local f, e = ctx.f, rack(ctx, a)
    if not e then return false, 'Rig not found' end
    if a.fan ~= 0 and a.fan < T.fan[1] then return false, 'The fans need at least ' .. T.fan[1] .. '%' end
    local r, was, old = e.rig, e.rig.tune, e.rig.profile
    r.tune, r.profile = { core = a.core, mem = a.mem, volt = a.volt, fan = a.fan, curve = a.curve }, 'custom'
    local s = stats(f, e, 1)
    if s.gpus > 0 and s.watts > s.supply then r.tune, r.profile = was, old return false, 'The power supply of this rig is too weak for these settings. Lower the clocks' end
    r.fault = r.fault ~= 'crash' and r.fault or nil
    DB.SaveEquipment(f, e)
    Log.Add(f, ctx, 'rig', ('Flashed %s: core %+d%%, memory %+d%%, %d%% voltage'):format(r.name, a.core, a.mem, a.volt))
    if Rigs.CheckLoad(f) then Facilities.Sync(f) return false, 'Too much power was used and a switch dropped. Reset it at the power panel' end
    Facilities.Sync(f, false)
    return { stable = Sim.Round(s.stable or 0, 1), over = Sim.Round(s.over or 0, 1) }
end)

--- Mine only while the night tariff runs
Core.Register('rig:night', { args = { rig = V.serial, on = V.bool }, where = 'laptop', perm = 'rigs', limit = { 10, 5000 } }, function(ctx, a)
    local e = rack(ctx, a)
    if not e then return false, 'Rig not found' end
    e.rig.night = a.on or nil
    DB.SaveEquipment(ctx.f, e)
    if Rigs.CheckLoad(ctx.f) then Facilities.Sync(ctx.f) return false, 'Too much power was used and a switch dropped. Reset it at the power panel' end
    Facilities.Sync(ctx.f)
    return true
end)

Core.Register('pool:set', { args = { pool = V.key(Config.Pools) }, where = 'laptop', perm = 'rigs', limit = { 6, 5000 } }, function(ctx, a)
    if ctx.f.pool == a.pool then return true end
    ctx.f.pool = a.pool
    Log.Add(ctx.f, ctx, 'rig', 'Changed the pool to ' .. Config.Pools[a.pool].label)
    DB.SaveFacility(ctx.f)
    Facilities.Sync(ctx.f, false)
    return true
end)

-- ── simulation step ─────────────────────────────────────────────────────────
local function wearPart(c, cat, hours, factor, dirty)
    local w = Config.Wear[cat]
    if not w or c.cond <= 0 then return end
    c.cond = math.max(0, c.cond - w * hours * factor)
    dirty[#dirty + 1] = c
end

--- Fuel, battery and bill for `hours`. Returns true when a generator ran dry.
local function energy(f, live, hours)
    local mix, empty = live.mix, nil
    f.kwh = f.kwh + (live.load + mix.charge) * hours
    f.bill = f.bill + live.cost * hours
    if mix.gen > 0 and Config.Fuel.enabled then
        for _, e in pairs(f.equipment) do
            local d = Catalog.Items[e.item]
            if d.litres and not e.off and (e.fuel or d.litres) > 0 then
                e.fuel = math.max(0, (e.fuel or d.litres) - mix.gen * (d.kw / math.max(0.1, live.generators)) * hours * Config.Fuel.litresPerKwh)
                if e.fuel <= 0.01 then empty = true end
                if e.fuel < d.litres * Config.Fuel.warn and not e.dry then e.dry = true tell(f, 'warning', d.label, e.fuel <= 0.01 and 'The tank is empty' or 'The tank is almost empty') end
                f.touched[e.id] = e
            end
        end
    end
    if mix.ups > 0 or mix.charge > 0 then
        for _, e in pairs(f.equipment) do
            local d = Catalog.Items[e.item]
            if d.kwh and not e.off then
                local part = d.kw / math.max(0.1, live.batteryKw or 0)
                e.charge = math.max(0, math.min(d.kwh, (e.charge or 0) + (mix.charge * 0.92 - mix.ups) * part * hours))
                f.touched[e.id] = e
            end
        end
    end
    return empty
end

local FAULTS = { gpu = { 'fan', 'fan', 'vrm', 'riser' }, psu = { 'psu' }, cooling = { 'fan' } }

--- Dust, paste, hours, wiring, faults and crashes of one running rack. Returns the reason it stopped, if it did.
local function age(f, id, e, s, hours, mult, dirty)
    local r, C, tank = e.rig, Config.Care, Catalog.Items[e.item].immersion
    local fan, hot = (s.fan or 70) / 70, math.max(0, (s.core or 50) - 60) / 25
    if not tank then
        local pull = 1
        for _, x in pairs(f.equipment) do local d = Catalog.Items[x.item] if d.dust and not x.off then pull = math.max(pull, d.dust) end end
        r.dust = math.min(100, (r.dust or 0) + C.dust * hours * fan * pull)
    end
    -- cables and risers: overloaded ones age fast and get hot
    local wire = Rigs.Wiring(r, s.each)
    local w = Config.Wiring.wear * hours * (wire > 1 and 4 * wire or wire)
    r.ch = math.max(0, (r.ch or 100) - w * (s.each and s.each / Config.Wiring.cable[r.cable] > 1 and 1 or 0.3))
    r.rh = math.max(0, (r.rh or 100) - w * (s.each and s.each / Config.Wiring.riser[r.riser] > 1 and 1 or 0.3))
    local over = r.profile == 'custom' and r.tune and 1 + math.max(0, r.tune.volt - 100) * 0.05 + math.max(0, r.tune.core) * 0.01 or 1
    local pw, dead, found = Config.Profiles[r.profile].wear * over, nil, nil
    for slot, c in pairs(Equipment.Parts(f, id)) do
        local cat = Catalog.SlotCategory(slot)
        local m = mult
        if cat == 'gpu' or cat == 'psu' then m = m * pw * (1 + hot * 0.6) end
        if cat == 'cooling' then m = m * (0.5 + 0.5 * fan * fan) end
        wearPart(c, cat, hours, m, dirty)
        c.d.h = (c.d.h or 0) + hours
        if cat == 'gpu' or cat == 'cpu' then c.d.p = math.max(0, (c.d.p or 100) - C.paste * hours * (tank and 0.25 or 1 + hot)) end
        if c.cond <= 0 then dead = c end
        local list = FAULTS[cat]
        if list and not c.d.f and c.cond < 60 and math.random() < C.faults * hours * (1 + (60 - c.cond) / 12) * (cat == 'gpu' and r.rh < 30 and 3 or 1) then
            c.d.f, c.d.k, found = list[math.random(#list)], nil, c
            DB.SaveComponent(c)
        end
    end
    if found then
        Log.Add(f, nil, 'fault', ('%s in %s reports an error'):format(found.serial, r.name))
        tell(f, 'warning', r.name, ('%s is broken. Take it out and check it on the repair bench.'):format(Catalog.Items[found.item].label))
    end
    -- risk of a fire
    local critical = (s.core or 0) >= Config.Tuning.limit - 4 or f.temp >= Config.Sim.fault - 2 or wire > 1.12 and r.ch < 15
    e.risk = math.max(0, math.min(100, (e.risk or 0) + (critical and Config.Fire.build or -Config.Fire.cool) * hours * 60))
    if e.risk >= 100 then return 'fire' end
    if dead then return 'part', dead end
    if (s.core or 0) >= Config.Tuning.limit and e.hot then return 'overheat' end -- second step in a row
    e.hot = (s.core or 0) >= Config.Tuning.limit or nil
    if (s.over or 0) > 0.5 and math.random() < Config.Tuning.crash * s.over * hours * 4 then return 'crash' end
end

--- One step of `dt` seconds for one facility
function Rigs.Step(f, dt)
    local S, hours = Config.Sim, dt / 3600
    local live = Rigs.Refresh(f)
    local powered = Power.On(f)
    local before, sunny = f.temp, f.lastSun
    f.touched = f.touched or {} -- fuel, dust and wiring reach the database with the wear, every fifth step
    local share = 1 - (1 - S.inertia) ^ (dt / 60)
    f.temp = f.temp + (live.target - f.temp) * share
    f.fluid = (f.fluid or 30) + (Sim.Fluid(live.tankHeat, live.dry) - (f.fluid or 30)) * share * 0.7
    if powered then energy(f, live, hours) end

    -- automation protects the room before it gets dangerous
    if live.online > 0 and f.temp >= S.throttle and f.levels.automation >= Config.AutoEcoLevel then
        local changed
        for _, e in pairs(f.equipment) do
            if e.rig and e.rig.running and e.rig.profile ~= 'eco' then e.rig.profile = 'eco' changed = true DB.SaveEquipment(f, e) end
        end
        if changed then tell(f, 'warning', 'Automation', 'The room is too hot. Rigs were set to Eco') live = Rigs.Refresh(f) end
    end

    local dirty = f.dirty or {}
    f.dirty = dirty
    local mult = Config.Balance.wear * Sim.Level('automation', f.levels.automation) * (f.temp >= S.warn and Config.Wear.hot or 1)
    local mined, stopped, burning = {}, false, nil
    for id, e in pairs(f.equipment) do
        local r = e.rig
        if r and Rigs.Active(f, e) then
            local s = live.stats[id]
            local coins = Sim.CoinsPerHour(r.coin, s.hash[r.coin]) * hours
            coins = coins - Colo.Share(f, e, s, coins, hours)
            mined[r.coin] = (mined[r.coin] or 0) + coins
            Contracts.Feed(f, r.coin, s.hash[r.coin] * hours / 1000)
            f.touched[id] = e
            local why, part = age(f, id, e, s, hours, mult, dirty)
            if f.temp >= S.fault and why ~= 'fire' then why = 'overheat' end
            if why == 'fire' then burning = id
            elseif why == 'crash' then
                stopped = true
                r.running, r.fault = false, 'crash'
                if f.levels.automation >= Config.AutoRestartLevel then r.fault, r.running = nil, true end -- the watchdog reboots it
                for _, c in pairs(Equipment.Parts(f, id)) do if Catalog.Items[c.item].cat == 'gpu' then c.cond = math.max(1, c.cond - 0.15) dirty[#dirty + 1] = c end end
                Log.Add(f, nil, 'fault', r.name .. ' crashed: the settings are not stable')
                tell(f, 'warning', r.name, r.running and 'Crashed and restarted. The settings are not stable.' or 'Crashed. The settings are not stable.')
            elseif why then
                r.running, r.fault, stopped = false, why, true
                if why == 'part' then
                    r.booted = false
                    tell(f, 'error', r.name, ('%s has failed'):format(Catalog.Items[part.item].label))
                elseif f.temp < S.fault then tell(f, 'error', r.name, 'Cards too hot. Check dust, paste and fans.') end
                Log.Add(f, nil, 'fault', ('%s shut down: %s'):format(r.name, why == 'part' and 'a part failed' or 'overheated'))
            end
        elseif not r and powered and not e.off then
            local cat = Catalog.Items[e.item].cat
            local works = (cat == 'cooling' or cat == 'aircon' or cat == 'exhaust' or cat == 'drycooler') and Power.On(f, 'hvac') or cat == 'generator' and live.mix.gen > 0 or cat == 'ups' and live.mix.ups > 0 or cat == 'solar' and live.mix.solar > 0
            if works then wearPart(f.components[id], cat, hours, mult, dirty) end
        end
    end
    if stopped and f.temp >= S.fault then tell(f, 'error', 'Overheated', ('Rigs shut down at %.0f °C'):format(f.temp)) end

    Chain.Payout(f, mined, hours)
    History.Add(f, live)
    if burning then Fire.Start(f, burning) end
    local tripped = Rigs.CheckLoad(f)
    local switched = Power.Review(f)
    DB.SaveFacility(f)
    local warnChanged = (before >= S.warn) ~= (f.temp >= S.warn)
    local now = f.live.sun > 0.02
    f.lastSun = now
    -- the room only has to be redrawn when something looks different
    Facilities.Sync(f, stopped or warnChanged or tripped or switched == true or now ~= sunny or f.lastBand ~= Grid.band or (Rigs.count or 0) % 10 == 0)
    f.lastBand = Grid.band
end

-- ── history for the charts: one sample per step, kept in the key-value store ──────
History = {}

function History.Load(f)
    local ok, h = pcall(json.decode, GetResourceKvpString('history:' .. f.id) or '')
    f.history = ok and type(h) == 'table' and type(h.t) == 'table' and h or { t = {}, temp = {}, load = {}, cost = {} }
end

function History.Add(f, live)
    local h = f.history
    if not h then return end
    local n = #h.t + 1
    h.t[n], h.temp[n], h.load[n], h.cost[n] = Core.Now(), Sim.Round(f.temp, 1), Sim.Round(live.load, 2), live.cost
    while #h.t > Config.Sim.historyPoints do for _, k in ipairs({ 't', 'temp', 'load', 'cost' }) do table.remove(h[k], 1) end end
end

function History.Save(f) if f.history and #f.history.t > 0 then SetResourceKvp('history:' .. f.id, json.encode(f.history)) end end

function Rigs.SaveWear(f)
    for id, e in pairs(f.touched or {}) do if f.equipment[id] == e then DB.SaveEquipment(f, e) end end
    f.touched = nil
    if f.dirty and #f.dirty > 0 then
        local seen, list = {}, {}
        for _, c in ipairs(f.dirty) do if not seen[c.serial] and f.components[c.serial] == c then seen[c.serial] = true list[#list + 1] = c end end
        DB.SaveConditions(list)
        f.dirty = nil
    end
end

local lastStep
function Rigs.Tick()
    local now = Core.Now()
    local dt = math.min(Config.Sim.maxStep, now - (lastStep or now - Config.Sim.tick))
    lastStep = now
    if dt <= 0 then return end
    Rigs.count = (Rigs.count or 0) + 1
    Grid.Update(dt)
    Chain.Update()
    local list = {} -- a step may wait for the database (auto-pay), so walk over a copy
    for _, f in pairs(Facilities.list) do list[#list + 1] = f end
    for _, f in ipairs(list) do
        if f.owner and Facilities.list[f.id] == f then
            local ok, err = pcall(Rigs.Step, f, dt)
            if not ok then Core.Log('error', ('simulation of facility %d failed: %s'):format(f.id, err)) end
            if Rigs.count % 5 == 0 then Rigs.SaveWear(f) History.Save(f) end
        end
    end
end
