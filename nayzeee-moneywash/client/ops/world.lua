--[[ Facilities: draws the room. Everything is local to this client; the server only sends what stands where. ]]

World = { list = {}, state = nil }

local C = Catalog
local shell, laptop, zones, objs, version = nil, nil, {}, {}, 0
local spinning = {}          -- drums that turn right now
local fans = {}              -- rotors of coolers that run
local dui

local put, del = Site.Put, Site.Del

local function offset(e, v) return GetOffsetFromEntityInWorldCoords(e, v[1] + 0.0, v[2] + 0.0, v[3] + 0.0) end

---------------------------------------------------------------------------------------------------
-- the picture on the laptop when nobody sits at it
---------------------------------------------------------------------------------------------------
local function screen(on)
    local L = C.Laptop
    if on and not dui then
        dui = CreateDui(('nui://%s/web/screen.html'):format(NZ.Resource), 1440, 864)
        local txd = CreateRuntimeTxd('nzmw_live')
        CreateRuntimeTextureFromDuiHandle(txd, 'laptop', GetDuiHandle(dui))
        AddReplaceTexture(L.txd, L.txn, 'nzmw_live', 'laptop')
    elseif not on and dui then
        RemoveReplaceTexture(L.txd, L.txn)
        DestroyDui(dui)
        dui = nil
    end
end
local function screenState(w)
    if not dui then return end
    local run, all, ready = 0, 0, 0
    for _, e in ipairs(w.equip) do if C.Items[e.item].cat == 'washer' then all = all + 1 if e.running then run = run + 1 elseif e.done then ready = ready + 1 end end end
    local i = Site.inside
    SendDuiMessage(dui, json.encode({ label = i and i.label, sub = i and Config.Shells[i.shell].label, temp = w.temp, powered = w.powered, fill = w.fill, run = run, all = all, ready = ready, draw = w.draw, supply = w.supply }))
end

---------------------------------------------------------------------------------------------------
-- machines
---------------------------------------------------------------------------------------------------
local function drop(id)
    local o = objs[id]
    if not o then return end
    objs[id], spinning[id], fans[id] = nil, nil, nil
    for _, p in pairs(o.parts) do del(p.e) end
    Money.Clear(o.bills)
    if o.fx then StopParticleFxLooped(o.fx, false) end
    del(o.e)
    Target.removeZone(o.zone)
end

function World.Entity(id) return objs[id] and objs[id].e end
function World.Part(id, key) local o = objs[id] return o and o.parts[key] and o.parts[key].e end
--- The bundles on the table step aside while the same cash is being counted
function World.HideCash(id, hidden)
    local o = objs[id]
    if o then for key, p in pairs(o.parts) do if key:find('^cash') then SetEntityVisible(p.e, not hidden, false) end end end
end
--- Doors of the safes swing open while the storage page is open
local doorsOpen, doorAt = false, 0.0
function World.Doors(open)
    if doorsOpen == open then return end
    doorsOpen = open
    CreateThread(function()
        local last = GetGameTimer()
        while Site.inside and doorsOpen == open and doorAt ~= (open and 1.0 or 0.0) do
            local dt = (GetGameTimer() - last) / 700
            last = GetGameTimer()
            doorAt = math.max(0.0, math.min(1.0, doorAt + (open and dt or -dt)))
            for id, o in pairs(objs) do
                local e = World.list[id]
                if o.parts.door and e and DoesEntityExist(o.parts.door.e) then SetEntityHeading(o.parts.door.e, (e.h + C.SafeDoor.open * doorAt * doorAt * (3 - 2 * doorAt)) % 360.0) end
            end
            Wait(0)
        end
    end)
end
function World.Hide(id, hidden)
    local o = objs[id]
    if not o then return end
    SetEntityVisible(o.e, not hidden, false)
    for _, p in pairs(o.parts) do SetEntityVisible(p.e, not hidden, false) end
    if o.bills then for _, n in ipairs(o.bills.list) do SetEntityVisible(n.e, not hidden, false) end end
    if hidden then spinning[id] = nil elseif o.parts.drum and o.live then spinning[id] = o.parts.drum.e end
end

--- What hangs on a machine: key -> { model, offset, heading }
local function wanted(e, w)
    local out, d = {}, C.Items[e.item]
    local s = C.Seats[e.item]
    if s then
        out.cover = { d.model .. '_cover', s.cover }
        out.motor = { 'nzmw_motor', s.motor }
        out.drum = { d.model .. '_drum', s.drum }
        out.led = { d.model .. (e.broken and '_led_fault' or e.running and '_led_run' or e.done and '_led_done' or e.on and '_led_on' or '_led_off'), { 0, 0, 0 } }
    elseif e.item == 'cooler_ind' then
        for i, f in ipairs(C.Fans) do out['fan' .. i] = { 'nzmw_fan_rotor', f } end
    elseif d.cat == 'packing' then
        local t, k = C.Table.counter, C.Counter
        local function on(v, x) return { t[1] + (x or v[1]), t[2] + v[2], t[3] + v[3] } end
        out.counter, out.lid, out.rollers = { 'nzmw_counter', t }, { 'nzmw_counter_lid', on(k.lid) }, { 'nzmw_counter_rollers', on(k.rollers) }
        out.guideL, out.guideR = { 'nzmw_counter_guide', on(k.guides, -k.guides[1]) }, { 'nzmw_counter_guide', on(k.guides) }
        for key, p in pairs(Money.Shelves(e.item, math.min(1.0, w.tray / 5))) do out[key] = p end
    elseif d.cat == 'storage' then
        for key, p in pairs(Money.Shelves(e.item, w.fill)) do out[key] = p end
        if e.item == 'storage_safe' then
            out.door = { 'nzmw_storage_safe_door', C.SafeDoor.at, doorAt * C.SafeDoor.open }
            local n = math.ceil(w.fill * 4 - 0.001)
            if n > 0 then out.lamps = { 'nzmw_storage_safe_lamps_' .. math.min(4, n), { 0, 0, 0 } } end
        end
    end
    return out
end

local function smoke(o, e)
    local worn = e.broken or e.cond < Config.Ops.lockout
    if worn and not o.fx then
        RequestNamedPtfxAsset('core')
        local stop = GetGameTimer() + 1500
        while not HasNamedPtfxAssetLoaded('core') do if GetGameTimer() > stop then return end Wait(10) end
        if not DoesEntityExist(o.e) then return end
        local _, dp, h = Fit.Size(e.item)
        UseParticleFxAsset('core')
        o.fx = StartParticleFxLoopedOnEntity(e.broken and 'ent_amb_smoke_scrap' or 'ent_amb_smoke_foundry', o.e, 0.0, dp / 2 - 0.1, h - 0.15, 0.0, 0.0, 0.0, 0.35, false, false, false)
    elseif not worn and o.fx then StopParticleFxLooped(o.fx, false) o.fx = nil end
end

local function options(id)
    local function cur() return World.list[id] end
    local cat = C.Items[cur().item].cat
    local function mine() return Site.inside and Site.inside.role and not Site.Busy() end
    local out = {}
    local function add(name, label, icon, can, fn) out[#out + 1] = { name = name, label = label, icon = 'fas fa-' .. icon, canInteract = function() local c = cur() return c ~= nil and can(c) end, onSelect = fn } end
    if cat == 'washer' then
        add('collect', 'Empty the drum', 'hand-holding-dollar', function(c) return mine() and c.done end, function() Work.Empty(id) end)
        add('load', 'Washer controls', 'soap', function(c) return mine() and not c.done end, function() Work.Washer(id) end)
    elseif cat == 'storage' then
        add('store', 'Open storage', 'vault', mine, function() Work.Storage() end)
        add('seize', 'Seize dirty cash', 'handcuffs', function() return Site.inside.how == 'police' and not Site.Busy() end, function() Work.Seize() end)
    elseif cat == 'packing' then add('table', 'Packing table', 'money-bill-wave', mine, function() Work.Table(id) end) end
    add('repair', 'Repair', 'screwdriver-wrench', function(c) return mine() and not c.service and not c.running and (c.broken or c.cond < 95) and cat ~= 'storage' and cat ~= 'packing' and cat ~= 'maintenance' end, function() Repair.Start(id) end)
    add('power', 'Switch on or off', 'power-off', function(c) return mine() and not c.service and (cat == 'generator' or cat == 'cooling' or cat == 'washer') end, function() local c = cur() Site.Sound('switch', 0.6) Site.Try('toggle', { id = id, on = not c.on }) end)
    add('move', 'Move', 'up-down-left-right', function(c) return mine() and not c.loaded and not c.service end, function() Ghost.Move(id) end)
    add('stow', 'Pack into a crate', 'box', function(c) return mine() and not c.loaded and not c.service end, function() Work.Stow(id) end)
    return out
end

--- Coolers have a second model with a lit display
local function modelOf(e, w)
    local d = C.Items[e.item]
    return d.cat == 'cooling' and e.on and w.powered and not e.broken and d.model .. '_on' or d.model
end

local function draw(e, w, mine)
    local o, model = objs[e.id], modelOf(e, w)
    local sig = ('%s|%.3f|%.3f|%.3f|%.1f'):format(model, e.x, e.y, e.z, e.h)
    if not o or o.sig ~= sig then
        drop(e.id)
        local at = Site.World(e.x, e.y, e.z)
        local ent = put(model, at, e.h)
        if not ent then return end
        if version ~= mine then del(ent) return end
        local wd, dp, h = Fit.Size(e.item)
        o = { e = ent, sig = sig, parts = {}, zone = Target.addBox('nzmw_eq' .. e.id, vec3(at.x, at.y, at.z + h / 2), vec3(wd + 0.1, dp + 0.1, h), e.h, options(e.id)) }
        objs[e.id] = o
    end
    local want = wanted(e, w)
    for key, p in pairs(o.parts) do if not want[key] or want[key][1] ~= p.model or want[key][2][1] ~= p.at[1] or want[key][2][3] ~= p.at[3] then del(p.e) o.parts[key] = nil end end
    for key, p in pairs(want) do
        if not o.parts[key] then
            local ent = put(p[1], offset(o.e, p[2]), e.h + (p[3] or 0.0), false)
            if version ~= mine then del(ent) return end
            if ent then o.parts[key] = { e = ent, model = p[1], at = p[2] } end
        end
    end
    if C.Seats[e.item] then
        if e.loaded and not o.bills then
            local set = Money.Drum(e.item, o.e)
            if version ~= mine or objs[e.id] ~= o then Money.Clear(set) return end
            o.bills = set
        elseif not e.loaded and o.bills then Money.Clear(o.bills) o.bills = nil end
        if o.bills and not e.running then Money.Tumble(o.bills, o.e, e.h) end
    end
    o.live = e.running
    spinning[e.id] = e.running and o.parts.drum and o.parts.drum.e or nil
    fans[e.id] = o.parts.fan1 and e.on and w.powered and not e.broken and { o.parts.fan1.e, o.parts.fan2 and o.parts.fan2.e } or nil
    if Repair.active == e.id then World.Hide(e.id, true) end
    if Count.Table() == e.id then World.HideCash(e.id, true) end
    smoke(o, e)
end

--- One loop for everything that turns. The angle comes from the network clock, so all players and all
--- washers of a stack see the same movement.
local function spin()
    CreateThread(function()
        while Site.inside do
            local busy = next(spinning) ~= nil or next(fans) ~= nil
            if busy then
                local t = GetNetworkTime()
                local me = GetEntityCoords(PlayerPedId())
                for id, ent in pairs(spinning) do
                    local e, o = World.list[id], objs[id]
                    if e and o and DoesEntityExist(ent) then
                        -- the drum lifts the bills on one side and drops them through the middle
                        SetEntityRotation(ent, 0.0, (t % (Cash.Turn * 1000)) / (Cash.Turn * 1000) * 360.0, e.h + 0.0, 2, true)
                        if o.bills and #(GetEntityCoords(o.e) - me) < Config.MoneyProps.drawNotes then Money.Tumble(o.bills, o.e, e.h, (t % 86400000) / 1000) end
                    end
                end
                for id, pair in pairs(fans) do
                    local e = World.list[id]
                    for _, ent in ipairs(pair) do if e and DoesEntityExist(ent) then SetEntityRotation(ent, 0.0, (t % 600) / 600 * 360.0, e.h + 0.0, 2, true) end end
                end
            end
            Wait(busy and 0 or 400)
        end
    end)
end

--- Hum of the room, once a second, only as loud as the closest machine
local function hum()
    CreateThread(function()
        while Site.inside do
            Wait(1000)
            local best, me = 0.0, GetEntityCoords(PlayerPedId())
            for id, e in pairs(World.list) do
                if e.running or (C.Items[e.item].cat == 'generator' and e.on) then
                    local ent = World.Entity(id)
                    if ent then best = math.max(best, 1.0 - #(GetEntityCoords(ent) - me) / 14.0) end
                end
            end
            SendNUIMessage({ action = 'hum', volume = Site.inside and best * 0.22 or 0 })
        end
        SendNUIMessage({ action = 'hum', volume = 0 })
    end)
end

---------------------------------------------------------------------------------------------------
-- the room
---------------------------------------------------------------------------------------------------
function World.LaptopEntity() return laptop end

local function applyLaptop(p)
    if p and not laptop then
        laptop = put(C.Laptop.model, Site.World(p.x, p.y, p.z), p.h)
        screen(true)
        zones.laptop = Target.addBox('nzmw_laptop', Site.World(p.x, p.y, p.z + 0.12), vec3(0.5, 0.45, 0.4), p.h, {
            { name = 'use', label = 'Use laptop', icon = 'fas fa-laptop', canInteract = function() return Site.inside and Site.inside.role and not Site.Busy() end, onSelect = function() Laptop.Open() end },
            { name = 'take', label = 'Pick up laptop', icon = 'fas fa-hand', canInteract = function() return Site.inside and (Site.inside.role == 'owner' or Site.inside.role == 'manager') and not Site.Busy() end, onSelect = function() Site.Try('laptop:take') end },
        })
    elseif not p and laptop then
        del(laptop) laptop = nil
        Target.removeZone(zones.laptop) zones.laptop = nil
        screen(false)
    end
end

function World.Build(id)
    local s = Config.Shells[id]
    shell = put(s.model, Site.World(0.0, 0.0, 0.0))
    if not shell then return false end
    SetTimecycleModifier(Config.Ops.lit)
    SetTimecycleModifierStrength(1.0)
    SetRainLevel(0.0)
    zones.exit = Target.addBox('nzmw_exit', Site.World(s.door.x, s.door.y - 0.55, 1.1), vec3(1.5, 0.8, 2.2), 0.0, {
        { name = 'leave', label = 'Leave', icon = 'fas fa-door-open', canInteract = function() return not Site.Busy() end, onSelect = function() Site.Leave() end },
    })
    Money.Preload()
    spin()
    hum()
    return true
end

--- A newer state always wins over one that is still loading its models
function World.Apply(w)
    version = version + 1
    local mine, map = version, {}
    for _, e in ipairs(w.equip) do map[e.id] = e end
    World.list, World.state = map, w
    for id in pairs(objs) do if not map[id] then drop(id) end end
    applyLaptop(w.laptop)
    SendNUIMessage({ action = 'room', data = Site.inside and Site.inside.role and { label = Site.inside.label, temp = w.temp, draw = w.draw, supply = w.supply, powered = w.powered, soon = w.soon, now = w.now, badges = Config.Ops.badges, timer = Config.Ops.timer } or nil })
    screenState(w)
    for _, e in ipairs(w.equip) do
        if version ~= mine then return end
        draw(e, w, mine)
    end
end

function World.Clear()
    SendNUIMessage({ action = 'room' })
    version = version + 1
    for id in pairs(objs) do drop(id) end
    for _, z in pairs(zones) do Target.removeZone(z) end
    doorsOpen, doorAt = false, 0.0
    screen(false)
    del(laptop) del(shell)
    zones, laptop, shell, World.list, World.state = {}, nil, nil, {}, nil
    ClearTimecycleModifier()
    SetRainLevel(-1.0)
end
