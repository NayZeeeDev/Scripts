--[[
    nayzeee-cryptominig - draws the room: equipment, mounted parts, status strips. All objects are local
    to this client; the server only sends what stands where.
]]

World = { list = {} }

local objs = {}      -- equipment id -> { entity, sig, parts = { key -> { entity, model } } }
local version = 0

-- rack slot -> seats on the frame
local SEATS = { mobo = { 'mb_slot' }, cpu = { 'cpu_slot' }, ram = { 'ram_slot' }, m2 = { 'm2_slot' }, psu = { 'psu_slot_1', 'psu_slot_2' }, cooling = { 'cool_slot' } }

function World.Seats(slot)
    local n = slot:match('^gpu_(%d%d)$')
    return n and { 'gpu_slot_' .. n } or SEATS[slot] or {}
end

local function del(e) if e and DoesEntityExist(e) then DeleteEntity(e) end end

local function drop(id)
    local o = objs[id]
    if not o then return end
    objs[id] = nil
    for _, p in pairs(o.parts) do del(p.entity) end
    del(o.entity)
    Target.Remove('eq' .. id)
end

function World.Clear()
    version = version + 1
    for id in pairs(objs) do drop(id) end
    World.list = {}
end

--- Hides one attached part while the bench plays with its double
function World.Show(id, key, on)
    local p = objs[id] and objs[id].parts[key]
    if p and DoesEntityExist(p.entity) then SetEntityVisible(p.entity, on, false) end
end

function World.Entity(id) return objs[id] and objs[id].entity end

local function create(model, pos, heading)
    local hash = Grid.LoadModel(model)
    if not hash then return nil end
    local e = CreateObjectNoOffset(hash, pos.x, pos.y, pos.z, false, false, false)
    if heading then SetEntityHeading(e, heading) end
    FreezeEntityPosition(e, true)
    SetModelAsNoLongerNeeded(hash)
    return e
end

-- everything that should be attached to a piece of equipment: key -> { model, offset }
local function wanted(e)
    local out = {}
    local def = Catalog.Items[e.item]
    if def.cat ~= 'rack' then return out end
    local mounts = Props.Mounts[def.model]
    local live = e.state == 'on' or e.state == 'warn'
    -- moving parts of the board: the levers belong to it, the cooler comes with the processor and covers the latch
    if e.parts.mobo then
        out.clip1 = { model = 'nz_ram_clips', at = mounts.clip_slot_1 }
        out.clip2 = { model = 'nz_ram_clips', at = mounts.clip_slot_2, turn = 180.0 }
        if e.parts.cpu then out.cooler = { model = live and 'nz_cpu_cooler_on' or 'nz_cpu_cooler', at = mounts.cooler_slot }
        else out.latch = { model = 'nz_cpu_latch', at = mounts.latch_slot } end
    end
    for slot, item in pairs(e.parts) do
        local d = Catalog.Items[item]
        if d then
            for i, seat in ipairs(World.Seats(slot)) do
                if mounts[seat] then out[slot .. i] = { model = live and d.onModel or d.model, at = mounts[seat] } end
            end
        end
    end
    if e.state ~= 'off' then out.led = { model = 'nz_rack_led_' .. e.state, at = { 0.0, 0.0, 0.0 } } end
    return out
end

local function baseModel(e)
    local d = Catalog.Items[e.item]
    return e.state == 'on' and d.cat ~= 'rack' and d.onModel or d.model
end

local function options(id)
    local function cur() return World.list[id] end
    local e = cur()
    local isRack = Catalog.Items[e.item].cat == 'rack'
    local function idle() local c = cur() return c ~= nil and not Grid.Busy() and not (isRack and (c.state == 'on' or c.state == 'warn')) end
    local out = {}
    if isRack then out[1] = { label = 'Open bench', icon = 'screwdriver-wrench', canInteract = idle, onSelect = function() Bench.Open(id) end } end
    out[#out + 1] = { label = 'Relocate', icon = 'up-down-left-right', canInteract = idle, onSelect = function() Ghost.Move(id) end }
    out[#out + 1] = { label = 'Pack up', icon = 'box', canInteract = function() local c = cur() return idle() and next(c.parts) == nil end, onSelect = function()
        if Grid.Try('pack', { equip = id }) then Grid.Toast('success', nil, 'Packed into storage') end
    end }
    return out
end

local function draw(e, mine)
    local o, origin = objs[e.id], Grid.Origin()
    local model = baseModel(e)
    local sig = ('%s|%.3f|%.3f|%.3f|%.2f'):format(model, e.x, e.y, e.z, e.h)
    if not o or o.sig ~= sig then
        drop(e.id)
        local ent = create(model, vector3(origin.x + e.x, origin.y + e.y, origin.z + e.z), e.h)
        if not ent then return end
        if version ~= mine then del(ent) return end
        o = { entity = ent, sig = sig, parts = {} }
        objs[e.id] = o
        local w, d, h = Placement.Size(e.item)
        Target.Box('eq' .. e.id, vector3(origin.x + e.x, origin.y + e.y, origin.z + e.z + h / 2), vector3(w + 0.1, d + 0.1, h), e.h, options(e.id))
    end
    local want = wanted(e)
    for key, p in pairs(o.parts) do
        if not want[key] or want[key].model ~= p.model then del(p.entity) o.parts[key] = nil end
    end
    local n = 0
    for key, p in pairs(want) do
        if not o.parts[key] then
            local ent = create(p.model, GetEntityCoords(o.entity))
            if version ~= mine then del(ent) return end
            if ent then
                SetEntityCollision(ent, false, false)
                AttachEntityToEntity(ent, o.entity, 0, p.at[1] + 0.0, p.at[2] + 0.0, p.at[3] + 0.0, 0.0, 0.0, p.turn or 0.0, false, false, false, false, 2, true)
                o.parts[key] = { entity = ent, model = p.model }
            end
            n = n + 1
            if n % 12 == 0 then Wait(0) end
            if version ~= mine then return end
        end
    end
end

--- Brings the room in line with the list. A newer list always wins over one that is still loading.
function World.Apply(list)
    version = version + 1
    local mine, seen = version, {}
    local map = {}
    for _, e in ipairs(list) do map[e.id] = e seen[e.id] = true end
    World.list = map
    for id in pairs(objs) do if not seen[id] then drop(id) end end
    for _, e in ipairs(list) do
        if version ~= mine then return end
        draw(e, mine)
    end
end
