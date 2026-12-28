--[[
    nayzeee-cryptomining - draws the room: equipment, mounted parts, status strips. All objects are local
    to this client; the server only sends what stands where.
]]

World = { list = {} }

local objs = {}      -- equipment id -> { entity, sig, parts = { key -> { entity, model } } }
local version = 0

World.Seats = View.Seats

local function del(e) if e and DoesEntityExist(e) then DeleteEntity(e) end end

local function drop(id)
    local o = objs[id]
    if not o then return end
    objs[id] = nil
    for _, p in pairs(o.parts) do del(p.entity) end
    if o.fire then for _, x in ipairs(o.fire) do StopParticleFxLooped(x, false) end end
    del(o.entity)
    Target.Remove('eq' .. id)
end

function World.Clear()
    version = version + 1
    for id in pairs(objs) do drop(id) end
    World.list = {}
    World.Fluid(false)
end

--- Hides one attached part while the bench plays with its double
function World.Show(id, key, on)
    local p = objs[id] and objs[id].parts[key]
    if p and DoesEntityExist(p.entity) then SetEntityVisible(p.entity, on, false) end
end

--- Fades a piece of equipment with everything on it. nil = back to normal
function World.Fade(id, alpha, frameOnly)
    local o = objs[id]
    if not o then return end
    local function set(e, own) if not DoesEntityExist(e) then return end if alpha then SetEntityAlpha(e, alpha, false) elseif own then SetEntityAlpha(e, own, false) else ResetEntityAlpha(e) end end
    set(o.entity)
    if not frameOnly then for _, p in pairs(o.parts) do set(p.entity, p.alpha) end end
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
    -- moving parts of the board: levers and load plate belong to it, the cooler comes with the processor
    if e.parts.mobo then
        out.clip1 = { model = 'nz_ram_clips', at = mounts.clip_slot_1 }
        out.clip2 = { model = 'nz_ram_clips', at = mounts.clip_slot_2, turn = 180.0 }
        out.latch = { model = 'nz_cpu_latch', at = mounts.latch_slot }
        out.lever = { model = 'nz_cpu_lever', at = mounts.lever_slot }
        if e.parts.cpu then out.cooler = { model = live and 'nz_cpu_cooler_on' or 'nz_cpu_cooler', at = mounts.cooler_slot } end
    end
    for slot, item in pairs(e.parts) do
        local d = Catalog.Items[item]
        if d then
            for i, seat in ipairs(World.Seats(slot)) do
                if mounts[seat] then out[slot .. i] = { model = live and d.onModel or d.model, at = mounts[seat] } end
            end
        end
    end
    if def.immersion then
        out.fluid = { model = 'nz_tank_fluid', at = { 0.0, 0.0, 0.0 } }
    elseif (e.dust or 0) >= 10 then out.dust = { model = def.model:gsub('rack', 'dust'), at = { 0.0, 0.0, 0.0 }, alpha = math.floor(math.min(255, 40 + e.dust * 2.1)) } end
    if e.state ~= 'off' and not def.immersion then out.led = { model = 'nz_rack_led_' .. e.state, at = { 0.0, 0.0, 0.0 } } end
    return out
end

local function baseModel(e)
    local d = Catalog.Items[e.item]
    return e.state == 'on' and d.cat ~= 'rack' and d.onModel or d.model
end

local function options(id)
    local function cur() return World.list[id] end
    local e = cur()
    local cat = Catalog.Items[e.item].cat
    local isRack = cat == 'rack'
    local function calm() local c = cur() return c ~= nil and not c.fire and not Grid.Busy() end
    local function idle() local c = cur() return calm() and not (isRack and (c.state == 'on' or c.state == 'warn')) end
    local out = {}
    local function add(label, icon, can, fn) out[#out + 1] = { label = label, icon = icon, canInteract = can, onSelect = fn } end
    -- without a target resource only the first three that apply get a key, so the order matters
    if isRack then
        add('Extinguish', 'fire-extinguisher', function() local c = cur() return c ~= nil and c.fire == true and not Grid.Busy() end, function() Service.Extinguish(id) end)
        add('Open bench', 'screwdriver-wrench', idle, function() Bench.Open(id) end)
        add('Blow out the dust', 'spray-can', function() local c = cur() return calm() and (c.dust or 0) >= 10 end, function() Service.Dust(id) end)
    elseif cat == 'service' then add('Use repair bench', 'screwdriver-wrench', calm, function() Service.Open(id) end)
    elseif cat == 'tools' then add('Thermal camera', 'temperature-high', calm, function() Service.Thermal() end)
    elseif cat == 'generator' then add('Refuel', 'gas-pump', calm, function() Service.Refuel(id) end)
    elseif cat == 'suppression' then add('Refill', 'fire-extinguisher', calm, function() Service.Canister(id) end) end
    add('Relocate', 'up-down-left-right', idle, function() Ghost.Move(id) end)
    add('Pack up', 'box', function() local c = cur() return idle() and next(c.parts) == nil end, function()
        if Grid.Try('pack', { equip = id }) then Grid.Toast('success', nil, 'Packed into storage') end
    end)
    return out
end

-- ── moving fluid: one off-screen page is laid over the fluid texture of every tank ──
local dui

function World.Fluid(on)
    if on and not dui and CreateDui then
        dui = CreateDui(('nui://%s/html/fluid.html'):format(GetCurrentResourceName()), 256, 256)
        local txd = CreateRuntimeTxd('nayzeee_cryptomining_live')
        CreateRuntimeTextureFromDuiHandle(txd, 'fluid', GetDuiHandle(dui))
        AddReplaceTexture('nayzeee_cryptomining_txd', 'nzg_fluid_d', 'nayzeee_cryptomining_live', 'fluid')
    elseif not on and dui then
        RemoveReplaceTexture('nayzeee_cryptomining_txd', 'nzg_fluid_d')
        DestroyDui(dui)
        dui = nil
    end
end

local function burn(o, on)
    if on and not o.fire then
        o.fire = {}
        RequestNamedPtfxAsset('core')
        local stop = GetGameTimer() + 2000
        while not HasNamedPtfxAssetLoaded('core') do if GetGameTimer() > stop then return end Wait(10) end
        if not o.fire or not DoesEntityExist(o.entity) then return end
        for _, x in ipairs({ { 'ent_amb_barrel_fire', -0.3, 0.45, 0.9 }, { 'ent_amb_barrel_fire', 0.35, 0.35, 0.8 }, { 'ent_amb_smoke_scrap', 0.0, 0.9, 0.6 } }) do
            UseParticleFxAsset('core')
            o.fire[#o.fire + 1] = StartParticleFxLoopedOnEntity(x[1], o.entity, x[2], 0.0, x[3], 0.0, 0.0, 0.0, x[4], false, false, false)
        end
        Room.Sound('alarm', GetEntityCoords(o.entity), 0.9)
    elseif not on and o.fire then
        for _, x in ipairs(o.fire) do StopParticleFxLooped(x, false) end
        o.fire = nil
    end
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
        local cx, cy = Placement.Centre(e.item, e.x, e.y, e.h)
        Target.Box('eq' .. e.id, vector3(origin.x + cx, origin.y + cy, origin.z + e.z + h / 2), vector3(w + 0.1, d + 0.1, h), e.h, options(e.id))
    end
    local want = wanted(e)
    for key, p in pairs(o.parts) do
        if not want[key] or want[key].model ~= p.model then del(p.entity) o.parts[key] = nil
        elseif want[key].alpha and want[key].alpha ~= p.alpha then p.alpha = want[key].alpha SetEntityAlpha(p.entity, p.alpha, false) end
    end
    local n = 0
    for key, p in pairs(want) do
        if not o.parts[key] then
            local ent = create(p.model, GetEntityCoords(o.entity))
            if version ~= mine then del(ent) return end
            if ent then
                SetEntityCollision(ent, false, false)
                AttachEntityToEntity(ent, o.entity, 0, p.at[1] + 0.0, p.at[2] + 0.0, p.at[3] + 0.0, 0.0, 0.0, p.turn or 0.0, false, false, false, false, 2, true)
                if p.alpha then SetEntityAlpha(ent, p.alpha, false) end
                o.parts[key] = { entity = ent, model = p.model, alpha = p.alpha }
            end
            n = n + 1
            if n % 12 == 0 then Wait(0) end
            if version ~= mine then return end
        end
    end
    burn(o, e.fire)
end

--- Brings the room in line with the list. A newer list always wins over one that is still loading.
function World.Apply(list)
    version = version + 1
    local mine, seen = version, {}
    local map = {}
    local tanks = false
    for _, e in ipairs(list) do map[e.id] = e seen[e.id] = true tanks = tanks or Catalog.Items[e.item].immersion == true end
    World.list = map
    for id in pairs(objs) do if not seen[id] then drop(id) end end
    World.Fluid(tanks)
    for _, e in ipairs(list) do
        if version ~= mine then return end
        draw(e, mine)
    end
end
