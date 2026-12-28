--[[
    nayzeee-cryptomining - equipment standing in the room: racks, generators, cooling banks, storage units
]]

Equipment = {}

function Equipment.Level(f, e)
    local n, p = 1, e.parent
    while p and f.equipment[p] and n < 10 do n = n + 1 p = f.equipment[p].parent end
    return n
end

--- Parts mounted in a rack, slot -> component (the live table: read only)
function Equipment.Parts(f, id)
    return f.partsOf[id] or {}
end

--- What a client needs to draw the room
function Equipment.World(f)
    local out = {}
    local powered = Power.On(f)
    for id, e in pairs(f.equipment) do
        local r = e.rig
        local state = 'off'
        if r then
            if r.fault then state = 'fault' elseif Rigs.Active(f, e) then state = f.temp >= Config.Sim.warn and 'warn' or 'on' end
        elseif powered and not e.off then
            local cat = Catalog.Items[e.item].cat
            local hvac = cat == 'cooling' or cat == 'aircon' or cat == 'exhaust' or cat == 'drycooler'
            if cat == 'solar' then state = (f.live and f.live.sun or 0) > 0.02 and 'on' or 'off'
            elseif cat == 'ups' then state = (e.charge or 0) > 0.05 and 'on' or 'off'
            elseif not hvac or Power.On(f, 'hvac') then state = 'on' end
        end
        local parts = {}
        for slot, c in pairs(Equipment.Parts(f, id)) do parts[slot] = c.item end
        out[#out + 1] = { id = id, item = e.item, x = e.x, y = e.y, z = e.z, h = e.h, parent = e.parent, level = e.level, parts = parts, state = state, name = r and r.name, dust = r and not Catalog.Items[e.item].immersion and math.floor((r.dust or 0) / 10) * 10 or nil, fire = f.fires[id] and true or nil, row = r and Catalog.Row(f.shell, e.x) or nil }
    end
    return out
end

local function anyRunning(f)
    for _, e in pairs(f.equipment) do if e.rig and e.rig.running then return true end end
    return false
end

Equipment.Switchable = { generator = true, cooling = true, aircon = true, exhaust = true, drycooler = true, ups = true, solar = true, thermostat = true, suppression = true }

--- Generators, fans and air coolers standing in the room, for the Power and Cooling pages
function Equipment.Units(f)
    local out = {}
    for id, e in pairs(f.equipment) do
        local cat, c = Catalog.Items[e.item].cat, f.components[id]
        if Equipment.Switchable[cat] then
            local d = Catalog.Items[e.item]
            out[#out + 1] = { id = id, item = e.item, cat = cat, cond = Sim.Round(c.cond, 1), on = not e.off, fuel = d.litres and Sim.Round(e.fuel or d.litres, 1) or nil, litres = d.litres,
                charge = d.kwh and Sim.Round(e.charge or 0, 2) or nil, empty = c.d and c.d.empty or nil }
        end
    end
    table.sort(out, function(a, b) return a.item == b.item and a.id < b.id or a.item < b.item end)
    return out
end

--- Equipment that is switched on, or that running rigs depend on, stays where it is
local function movable(f, e)
    if Placement.Child(f.equipment, e.id) then return false, 'Take the rack on top away first' end
    if e.busy and next(e.busy) then return false, 'Somebody is working on this' end
    if e.rig then
        if e.rig.running then return false, 'Stop the rig first' end
    elseif Equipment.Switchable[Catalog.Items[e.item].cat] and Catalog.Items[e.item].cat ~= 'thermostat' and Catalog.Items[e.item].cat ~= 'suppression' and not e.off and anyRunning(f) then
        return false, 'Switch it off or stop every rig first'
    end
    return true
end

local POS = { x = V.num(-40, 40), y = V.num(-40, 40), z = V.num(-1, 20), h = V.num(-720, 720), parent = V.optional(V.serial) }

--- The player has to stand near the spot
local function reach(ctx, pos)
    local p = Core.LocalPos(ctx.src, ctx.f)
    return p ~= nil and ((p.x - pos.x) ^ 2 + (p.y - pos.y) ^ 2) ^ 0.5 <= Config.Distance.place
end

local function snap(pos, f, item)
    if item and Catalog.Items[item] and Catalog.Cat[Catalog.Items[item].cat].wall then local w = Placement.OnWall(f.shell, item, pos.x, pos.y) pos.x, pos.y, pos.z, pos.h, pos.parent = w.x, w.y, w.z, w.h, nil end
    pos.x, pos.y, pos.z, pos.h = Sim.Round(pos.x, 3), Sim.Round(pos.y, 3), Sim.Round(pos.z, 3), Sim.Round(pos.h % 360, 2)
    return pos
end

Core.Register('place', { args = { serial = V.serial, pos = V.obj(POS) }, where = 'inside', perm = 'build', limit = { 6, 5000 } }, function(ctx, a)
    local f, pos = ctx.f, a.pos
    local known = f.components[a.serial] or Components.carried[a.serial]
    pos = snap(pos, f, known and known.item)
    if not reach(ctx, pos) then return false, 'You are too far away' end
    local c, carried = Components.Available(f, ctx.src, a.serial)
    if not c then return false, carried end
    local d = Catalog.Items[c.item]
    if not Catalog.IsPlaceable(c.item) then return false, 'This can not be placed' end
    if d.tier > f.tier then return false, ('Needs a tier %d facility'):format(d.tier) end
    local n = 0
    for _ in pairs(f.equipment) do n = n + 1 end
    if n >= Config.Placement.maxEquipment then return false, 'The facility is full' end
    if d.cat == 'rack' then
        local racks = 0
        for _, o in pairs(f.equipment) do if o.rig then racks = racks + 1 end end
        if racks >= Config.TierRacks[f.tier] then return false, ('A tier %d facility holds %d racks'):format(f.tier, Config.TierRacks[f.tier]) end
    end
    local ok, level, parent = Placement.Check(f.shell, f.equipment, c.item, pos)
    if not ok then return false, level end
    if carried and not Components.Locked(c, ctx.src, Inv.Remove, ctx.src, c.item, c.serial) then return false, 'You do not have this part' end
    Components.Put(f, c, 'placed', c.serial)
    local e = { id = c.serial, item = c.item, x = pos.x, y = pos.y, z = pos.z, h = pos.h, parent = parent, level = level }
    if d.cat == 'rack' then
        local used, num = {}, 1
        for _, o in pairs(f.equipment) do if o.rig then used[o.rig.name] = true end end
        while used[('%s %02d'):format(d.immersion and 'Tank' or 'Rig', num)] do num = num + 1 end
        e.rig = { name = ('%s %02d'):format(d.immersion and 'Tank' or 'Rig', num), booted = false, running = false, profile = 'balanced', coin = Config.CoinOrder[1], dust = 0, rh = 100, ch = 100, riser = 'basic', cable = 'daisy' }
    end
    if d.litres and not c.d.fuel then e.fuel = d.litres elseif d.litres then e.fuel = c.d.fuel end -- new generators come with a full tank
    if d.kwh then e.charge = c.d.charge or 0 end
    f.equipment[e.id] = e
    DB.SaveEquipment(f, e)
    Log.Add(f, ctx, 'build', ('Placed %s'):format(e.rig and e.rig.name or d.label))
    Rigs.CheckLoad(f)
    Facilities.Sync(f)
    return true
end)

Core.Register('move', { args = { equip = V.serial, pos = V.obj(POS) }, where = 'inside', perm = 'build', limit = { 6, 5000 } }, function(ctx, a)
    local f, e = ctx.f, ctx.f.equipment[a.equip]
    if not e then return false, 'Not found' end
    local pos = snap(a.pos, f, e.item)
    -- in a big hall the old spot can be far away by now: being cleared at the old spot counts for two minutes
    local s = Core.sessions[ctx.src]
    local cleared = s.moving and s.moving.id == e.id and GetGameTimer() - s.moving.at < 120000
    if not reach(ctx, pos) or not (cleared or reach(ctx, e)) then return false, 'You are too far away' end
    local free, why = movable(f, e)
    if not free then return false, why end
    local ok, level, parent = Placement.Check(f.shell, f.equipment, e.item, pos, e.id)
    if not ok then return false, level end
    e.x, e.y, e.z, e.h, e.parent, e.level = pos.x, pos.y, pos.z, pos.h, parent, level
    DB.SaveEquipment(f, e)
    Rigs.CheckLoad(f) -- it may hang on another row now
    Facilities.Sync(f)
    return true
end)

-- asked before the ghost appears, so nobody lines up a rack that may not move
Core.Register('move:check', { args = { equip = V.serial }, where = 'equipment', perm = 'build', limit = { 8, 5000 } }, function(ctx)
    local ok, why = movable(ctx.f, ctx.e)
    if ok then Core.sessions[ctx.src].moving = { id = ctx.e.id, at = GetGameTimer() } end
    return ok, why
end)

--- Takes a piece of equipment out of the room into storage
local function store(f, e)
    local free, why = movable(f, e)
    if not free then return false, why end
    if next(Equipment.Parts(f, e.id)) then return false, 'Remove the parts first' end
    if f.fires[e.id] then return false, 'It is burning' end
    local c = f.components[e.id]
    -- packing a storage unit also takes its own space away
    if Components.Used(f) + 1 > Components.Capacity(f) - (Catalog.Items[e.item].space or 0) then return false, 'The storage is full' end
    f.equipment[e.id] = nil
    DB.DeleteEquipment(e.id)
    c.d.fuel, c.d.charge = e.fuel, e.charge -- the tank and the battery keep what is in them
    Components.Put(f, c, 'storage')
    Rigs.CheckLoad(f)
    Facilities.Sync(f)
    return true
end

Core.Register('pack', { args = { equip = V.serial }, where = 'equipment', perm = 'build', limit = { 6, 5000 } }, function(ctx) 
    local ok, why = store(ctx.f, ctx.e)
    if ok then Log.Add(ctx.f, ctx, 'build', 'Packed up ' .. (ctx.e.rig and ctx.e.rig.name or Catalog.Items[ctx.e.item].label)) end
    return ok, why
end)

-- the same from the laptop, for the units on the Power and Cooling pages
local SWITCH = Equipment.Switchable

local function unit(ctx, a)
    local e = ctx.f.equipment[a.equip]
    if not e or not SWITCH[Catalog.Items[e.item].cat] then return nil end
    return e
end

Core.Register('equip:store', { args = { equip = V.serial }, where = 'laptop', perm = 'build', limit = { 6, 5000 } }, function(ctx, a)
    local e = unit(ctx, a)
    if not e then return false, 'Not found' end
    return store(ctx.f, e)
end)

Core.Register('equip:toggle', { args = { equip = V.serial, on = V.bool }, where = 'laptop', perm = 'rigs', limit = { 8, 5000 } }, function(ctx, a)
    local f, e = ctx.f, unit(ctx, a)
    if not e then return false, 'Not found' end
    if a.on == not e.off then return true end
    local was = e.off
    e.off = not a.on or nil
    local live = Rigs.Refresh(f)
    -- switching a generator off under load would only trip the breaker
    if not a.on and not f.tripped and live.online > 0 and live.load > live.capacity then
        e.off = was
        Rigs.Refresh(f)
        return false, 'The rigs need this power. Stop a rig first'
    end
    DB.SaveEquipment(f, e)
    if Rigs.CheckLoad(f) then Facilities.Sync(f) return false, 'Too much power was used and a switch dropped. Reset it at the power panel' end
    Facilities.Sync(f)
    return true
end)
