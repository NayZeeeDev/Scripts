--[[
    nayzeee-cryptominig - rigs: first boot, start and stop, profiles, live figures, and the simulation step
    that produces heat, wear, electricity cost and coins
]]

Rigs = {}

local function rigParts(f, e)
    local out = { { item = e.item, cond = 100 } }
    for _, c in pairs(Equipment.Parts(f, e.id)) do out[#out + 1] = { item = c.item, cond = c.cond, c = c } end
    return out
end

--- Recalculates load, capacity, cooling and every rig. Called after each change and each step.
function Rigs.Refresh(f)
    local net = Sim.Level('network', f.levels.network)
    local powered = not f.tripped and not f.disconnected
    local grid, gen, cool, load = Sim.Level('power', f.levels.power), 0, 0, 0
    local fans, air, airMax = 0, 0, 0
    local live = { rigs = 0, online = 0, stats = {} }
    for id, e in pairs(f.equipment) do
        local d = Catalog.Items[e.item]
        local c = f.components[id]
        local alive = c ~= nil and c.cond > 0 and not e.off
        if d.cat == 'generator' then
            if alive then gen = gen + d.kw end
        elseif d.cat == 'cooling' then
            if powered and alive then fans = fans + d.cool load = load + d.watts / 1000 end
        elseif d.cat == 'aircon' then
            if powered and alive then air = air + d.cool airMax = airMax + d.watts / 1000 end
        elseif e.rig then
            local s = Sim.Rig(rigParts(f, e), e.rig.profile, net, f.temp)
            live.stats[id] = s
            live.rigs = live.rigs + 1
            if e.rig.running then
                live.online = live.online + 1
                load = load + s.watts / 1000
                fans = fans + s.cool
            end
        end
    end
    if powered then load = load + Config.Sim.baseDraw cool = cool + Sim.Level('cooling', f.levels.cooling) end
    cool = cool + fans
    local heat = load                                    -- every watt inside becomes heat, air coolers blow theirs outside
    live.duty = powered and Sim.AirDuty(heat, cool, air) or 0
    live.airDraw, live.airMax = Sim.Round(airMax * live.duty, 3), Sim.Round(airMax, 2)
    load, cool = load + airMax * live.duty, cool + air
    live.fans, live.air = Sim.Round(fans, 2), Sim.Round(air, 2)
    local own = math.min(load, gen)
    live.cost = powered and Sim.Round(((load - own) + own * Config.Billing.generatorFactor) * Config.Billing.rate, 2) or 0
    live.load, live.grid, live.generators = Sim.Round(load, 3), grid, gen
    live.capacity, live.cooling, live.heat = Sim.Round(grid + gen, 2), Sim.Round(cool, 2), Sim.Round(heat, 2)
    live.target = Sim.Round(Sim.TargetTemp(heat, cool, f.shell), 1)
    f.live = live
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

--- Trips the breaker when more is running than the supply allows
function Rigs.CheckLoad(f)
    local live = Rigs.Refresh(f)
    if f.tripped or f.disconnected or live.load <= live.capacity then return false end
    f.tripped = true
    Rigs.StopAll(f, true)
    Rigs.Refresh(f)
    DB.SaveFacility(f)
    tell(f, 'error', 'Breaker tripped', ('Load of %.1f kW on a %.1f kW supply'):format(live.load, live.capacity))
    return true
end

--- Automation: bring back what the building switched off, as long as it fits
function Rigs.Resume(f)
    if f.tripped or f.disconnected then return end
    local auto = f.levels.automation >= Config.AutoRestartLevel
    for _, e in pairs(f.equipment) do
        if e.rig and e.rig.resume then
            e.rig.resume = false
            if auto and e.rig.booted and not e.rig.fault then
                e.rig.running = true
                local live = Rigs.Refresh(f)
                if live.load > live.capacity then e.rig.running = false end
            end
            DB.SaveEquipment(f, e)
        end
    end
    Rigs.Refresh(f)
end

function Rigs.View(f)
    local out = {}
    for id, e in pairs(f.equipment) do
        if e.rig then
            local r, s = e.rig, f.live.stats[id]
            local parts, low, sum, n = {}, 100, 0, 0
            for slot, c in pairs(Equipment.Parts(f, id)) do
                parts[slot] = { serial = c.serial, item = c.item, cond = Sim.Round(c.cond, 1) }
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
                temp = Sim.Round(f.temp + (r.running and 24 * Config.Profiles[r.profile].watts or 0), 1),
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
    add('Power headroom', s.watts <= s.supply, ('%d W of %d W'):format(math.floor(s.watts), s.supply))
    return checks, pass
end

Core.Register('rig:boot', { args = { rig = V.serial }, where = 'laptop', perm = 'rigs', limit = { 4, 5000 } }, function(ctx, a)
    local e = rack(ctx, a)
    if not e then return false, 'Rig not found' end
    if e.rig.running then return false, 'This rig is already running' end
    if e.busy and next(e.busy) then return false, 'Somebody is working on this rack' end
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
        if not r.booted then return false, 'Run the first boot check' end
        if e.busy and next(e.busy) then return false, 'Somebody is working on this rack' end
        if f.disconnected then return false, 'The supply is disconnected. Pay the open bill' end
        if f.tripped then return false, 'Reset the breaker first' end
        if f.temp >= Config.Sim.throttle and r.fault == 'overheat' then return false, 'The room is still too hot' end
        local s = Sim.Rig(rigParts(f, e), r.profile, 1, Config.Sim.ambient)
        if s.watts > s.supply then return false, 'The power supply is too small for this profile' end
        r.running, r.fault, r.resume = true, nil, false
        DB.SaveEquipment(f, e)
        if Rigs.CheckLoad(f) then Facilities.Sync(f) return false, 'The breaker tripped' end
    else
        if not r.running then return false, 'This rig is not running' end
        r.running, r.resume = false, false
        DB.SaveEquipment(f, e)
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
        local s = Sim.Rig(rigParts(f, e), a.profile, 1, Config.Sim.ambient)
        if s.watts > s.supply and s.gpus > 0 then return false, 'The power supply is too small for this profile' end
        r.profile = a.profile
    end
    if a.coin then r.coin = a.coin end
    DB.SaveEquipment(f, e)
    if Rigs.CheckLoad(f) then Facilities.Sync(f) return false, 'The breaker tripped' end
    Facilities.Sync(f, false)
    return true
end)

Core.Register('pool:set', { args = { pool = V.key(Config.Pools) }, where = 'laptop', perm = 'rigs', limit = { 6, 5000 } }, function(ctx, a)
    if ctx.f.pool == a.pool then return true end
    ctx.f.pool = a.pool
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

--- One step of `dt` seconds for one facility
function Rigs.Step(f, dt)
    local S, hours = Config.Sim, dt / 3600
    local live = Rigs.Refresh(f)
    local powered = not f.tripped and not f.disconnected
    local before = f.temp
    f.temp = f.temp + (live.target - f.temp) * (1 - (1 - S.inertia) ^ (dt / 60))

    if powered then
        local kwh = live.load * hours
        local own = math.min(live.load, live.generators) * hours
        f.kwh = f.kwh + kwh
        f.bill = f.bill + ((kwh - own) + own * Config.Billing.generatorFactor) * Config.Billing.rate
    end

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
    local pool, mined, stopped = Config.Pools[f.pool], {}, false
    for id, e in pairs(f.equipment) do
        local r = e.rig
        if r and r.running then
            local s = live.stats[id]
            mined[r.coin] = (mined[r.coin] or 0) + Sim.CoinsPerHour(r.coin, s.hash[r.coin]) * hours
            local pw = Config.Profiles[r.profile].wear
            local dead
            for slot, c in pairs(Equipment.Parts(f, id)) do
                local cat = Catalog.SlotCategory(slot)
                wearPart(c, cat, hours, mult * ((cat == 'gpu' or cat == 'psu') and pw or 1), dirty)
                if c.cond <= 0 then dead = c end
            end
            if f.temp >= S.fault then
                r.running, r.fault, stopped = false, 'overheat', true
                DB.SaveEquipment(f, e)
            elseif dead then
                r.running, r.fault, r.booted, stopped = false, 'part', false, true
                DB.SaveEquipment(f, e)
                tell(f, 'error', r.name, ('%s has failed'):format(Catalog.Items[dead.item].label))
            end
        elseif not r and powered and not e.off then
            local cat = Catalog.Items[e.item].cat
            if cat == 'cooling' or cat == 'aircon' or (cat == 'generator' and live.load > live.grid) then wearPart(f.components[id], cat, hours, mult, dirty) end
        end
    end
    if stopped and f.temp >= S.fault then tell(f, 'error', 'Overheated', ('Rigs shut down at %.0f °C'):format(f.temp)) end

    for coin, amount in pairs(mined) do
        amount = amount * (1 - pool.fee)
        if pool.luck > 0 and math.random() < pool.luck then amount = amount * (1 + pool.bonus) end
        f.wallet[coin] = f.wallet[coin] + amount
        DB.SaveWallet(f, coin)
    end

    History.Add(f, live)
    local tripped = Rigs.CheckLoad(f)
    local switched = Power.Review(f)
    DB.SaveFacility(f)
    local warnChanged = (before >= S.warn) ~= (f.temp >= S.warn)
    Facilities.Sync(f, stopped or warnChanged or tripped or switched == true)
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
