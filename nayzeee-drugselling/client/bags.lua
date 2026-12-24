-- Stash bag: back prop for everyone in range, fill bar, inspect + skim, trunk loading, dropped bags.
local B = Config.Bags
local target = exports.ox_target
local myBag = false          -- { units, capacity, value, full } or false
local clipsetOn = false

CS.myBags = function() return myBag and 1 or 0 end
CS.myBag = function() return myBag end

---------------------------------------------------------------------------
-- HUD bar (pushed by the server whenever the bag changes)
---------------------------------------------------------------------------
local function setClipset(on)
    if not B.heavyClipset then return end
    local ped = PlayerPedId()
    if on and not clipsetOn then
        if CS.animSet(B.heavyClipset, 2000) then
            SetPedMovementClipset(ped, B.heavyClipset, 0.25)
            clipsetOn = true
        end
    elseif not on and clipsetOn then
        ResetPedMovementClipset(ped, 0.25)
        RemoveAnimSet(B.heavyClipset)
        clipsetOn = false
    end
end

---------------------------------------------------------------------------
-- duffel on your back: MP characters wear GTA's heist duffel (bag clothing slot)
---------------------------------------------------------------------------
local FREEMODE = { [`mp_m_freemode_01`] = 'male', [`mp_f_freemode_01`] = 'female' }
local savedBag = nil     -- { drawable, texture } the player had in the bag slot before

local function wearsClothingBag(ped)
    return B.clothing and FREEMODE[GetEntityModel(ped)] ~= nil
end

local function setBackBag(on)
    local ped = PlayerPedId()
    if not wearsClothingBag(ped) then return end
    local comp, want = B.clothing.component, B.clothing[FREEMODE[GetEntityModel(ped)]]
    if on then
        local cur = GetPedDrawableVariation(ped, comp)
        if cur ~= want[1] then
            savedBag = { cur, GetPedTextureVariation(ped, comp) }   -- also catches outfit changes while carrying
            SetPedComponentVariation(ped, comp, want[1], want[2], 0)
        end
    elseif savedBag then
        SetPedComponentVariation(ped, comp, savedBag[1], savedBag[2], 0)
        savedBag = nil
    end
end

RegisterNetEvent('cs_drugselling:client:bag', function(data)
    myBag = data or false
    if B.bar then SendNUIMessage({ action = 'bag', data = myBag }) end
    setClipset(myBag and myBag.full or false)
    setBackBag(myBag ~= false)
end)

---------------------------------------------------------------------------
-- back props for every carrier in range (local objects, never networked)
---------------------------------------------------------------------------
local Carriers = {}   -- [serverId] = { on = bool, ped, obj }

local function dropProp(c)
    if c.obj and DoesEntityExist(c.obj) then DeleteEntity(c.obj) end
    c.obj = nil
end

local function refreshCarrier(sid)
    local c = Carriers[sid]
    if not c then return end
    local ply = GetPlayerFromServerId(sid)
    local ped = ply ~= -1 and GetPlayerPed(ply) or 0
    local inRange = ped ~= 0 and DoesEntityExist(ped) and #(GetEntityCoords(ped) - GetEntityCoords(PlayerPedId())) < B.renderDistance
    if not c.on or not inRange then
        dropProp(c)
        if not c.on then Carriers[sid] = nil end
        return
    end
    if c.ped ~= ped then dropProp(c); c.ped = ped end
    if wearsClothingBag(ped) then return dropProp(c) end   -- they wear the clothing duffel, no prop needed
    if c.obj and DoesEntityExist(c.obj) and IsEntityAttachedToEntity(c.obj, ped) then return end
    dropProp(c)
    local p = B.prop
    if not CS.model(p.model, 3000) then return end
    local obj = CreateObject(p.model, 0.0, 0.0, 0.0, false, false, false)
    SetEntityCollision(obj, false, false)
    AttachEntityToEntity(obj, ped, GetPedBoneIndex(ped, p.bone), p.pos.x, p.pos.y, p.pos.z, p.rot.x, p.rot.y, p.rot.z, true, true, false, true, 1, true)
    SetModelAsNoLongerNeeded(p.model)
    c.obj = obj
end

local function setCarrier(sid, on)
    if on then
        Carriers[sid] = Carriers[sid] or {}
        Carriers[sid].on = true
    elseif Carriers[sid] then
        Carriers[sid].on = false
    end
    refreshCarrier(sid)
end

AddStateBagChangeHandler('csBags', nil, function(bagName, _, value)
    local ply = GetPlayerFromStateBagName(bagName)
    if not ply or ply == 0 then return end
    local sid = GetPlayerServerId(ply)
    SetTimeout(0, function() setCarrier(sid, (tonumber(value) or 0) > 0) end)
end)

CreateThread(function()
    local scan = 0
    while true do
        Wait(1500)
        for sid in pairs(Carriers) do refreshCarrier(sid) end
        scan = scan + 1
        if scan >= 7 then   -- every ~10s: pick up carriers that streamed in, keep the heavy walk applied
            scan = 0
            local myPos = GetEntityCoords(PlayerPedId())
            for _, ply in ipairs(GetActivePlayers()) do
                local sid = GetPlayerServerId(ply)
                if not Carriers[sid] and #(GetEntityCoords(GetPlayerPed(ply)) - myPos) < B.renderDistance then
                    if (Player(sid).state.csBags or 0) > 0 then setCarrier(sid, true) end
                end
            end
            if clipsetOn then SetPedMovementClipset(PlayerPedId(), B.heavyClipset, 0.25) end
            if myBag then setBackBag(true) end
        end
    end
end)

---------------------------------------------------------------------------
-- drop the bag when downed / cuffed (only watches while you carry one)
---------------------------------------------------------------------------
CreateThread(function()
    local armed = true
    while true do
        if myBag then
            Wait(500)
            local hit = (B.drop.onDeath and Config.IsDowned()) or (B.drop.onCuffed and Config.IsRestrained())
            if hit and armed then
                armed = false
                TriggerServerEvent('cs_drugselling:server:dropAll')
                CS.notify('error', 'You dropped your stash bag!')
            elseif not hit then
                armed = true
            end
        else
            armed = true
            Wait(2000)
        end
    end
end)

---------------------------------------------------------------------------
-- dropped bags in the world
---------------------------------------------------------------------------
local World = {}

local function removeWorld(id)
    local w = World[id]
    if not w then return end
    if w.obj and DoesEntityExist(w.obj) then target:removeLocalEntity(w.obj); DeleteEntity(w.obj) end
    if w.point then w.point:remove() end
    World[id] = nil
end

local policeGroups = {}
for job in pairs(B.drop.policeJobs) do policeGroups[job] = 0 end
for _, job in ipairs(Config.Police.jobs) do policeGroups[job] = 0 end

local function worldOptions(id)
    return {
        {
            name = 'cs_world_take', icon = 'fas fa-sack-dollar', label = 'Grab stash bag', distance = 2.0,
            canInteract = function() return not myBag and not Config.IsDowned() end,
            onSelect = function()
                if lib.progressBar({ duration = B.drop.pickupTime, label = 'Grabbing the bag', canCancel = true,
                    disable = { move = true, car = true, combat = true }, anim = { dict = 'pickup_object', clip = 'pickup_low' } }) then
                    local ok, msg = lib.callback.await('cs_drugselling:world:pickup', false, id)
                    CS.notify(ok and 'success' or 'error', msg)
                end
            end,
        },
        {
            name = 'cs_world_seize', icon = 'fas fa-handcuffs', label = 'Seize as evidence', distance = 2.0, groups = policeGroups,
            onSelect = function()
                if lib.progressBar({ duration = B.drop.seizeTime, label = 'Bagging evidence', canCancel = true,
                    disable = { move = true, car = true, combat = true }, anim = { dict = 'amb@medic@standing@kneel@base', clip = 'base' } }) then
                    local ok, msg = lib.callback.await('cs_drugselling:world:seize', false, id)
                    CS.notify(ok and 'success' or 'error', msg)
                end
            end,
        },
    }
end

local function addWorld(id, coords)
    removeWorld(id)
    local w = { coords = coords }
    World[id] = w
    w.point = lib.points.new({
        coords = coords, distance = 60.0,
        onEnter = function()
            if not CS.model(B.drop.model, 3000) then return end
            w.obj = CreateObject(B.drop.model, coords.x, coords.y, CS.groundZ(coords), false, false, false)
            PlaceObjectOnGroundProperly(w.obj)
            FreezeEntityPosition(w.obj, true)
            SetModelAsNoLongerNeeded(B.drop.model)
            target:addLocalEntity(w.obj, worldOptions(id))
        end,
        onExit = function()
            if w.obj and DoesEntityExist(w.obj) then target:removeLocalEntity(w.obj); DeleteEntity(w.obj) end
            w.obj = nil
        end,
    })
end

RegisterNetEvent('cs_drugselling:client:worldAdd', function(list)
    for _, b in ipairs(list) do addWorld(b.id, vec3(b.coords.x, b.coords.y, b.coords.z)) end
end)
RegisterNetEvent('cs_drugselling:client:worldRemove', function(id) removeWorld(id) end)

---------------------------------------------------------------------------
-- inspect + skim
---------------------------------------------------------------------------
local function openInspect()
    local bag = lib.callback.await('cs_drugselling:bags:inspect', false)
    if not bag then return CS.notify('error', 'You are not carrying a stash bag. Anything you steal starts one.') end
    local opts = {
        { title = ('%s street value'):format(CS.money(bag.value)), icon = 'sack-dollar', readOnly = true,
          description = ('%d / %d space%s%s'):format(bag.units, bag.capacity, bag.full and ' · FULL - load it into a trunk' or '', bag.marked and ' · marked bills inside' or '') },
    }
    for _, c in ipairs(bag.contents) do
        opts[#opts + 1] = { title = ('%dx %s'):format(c.qty, c.label), readOnly = true,
            icon = Config.Categories[c.category] and Config.Categories[c.category].icon or 'box' }
    end
    for _, c in ipairs(bag.contents) do
        if c.canSkim then
            local s = Config.Skim[c.item]
            opts[#opts + 1] = {
                title = ('Skim a %s'):format(c.label), icon = 'scissors', iconColor = '#08afa2',
                description = ('Cut out %dx baggies for the corner. The bag loses a little value.'):format(s.amount),
                onSelect = function()
                    if not lib.progressBar({ duration = s.time, label = 'Skimming the brick', canCancel = true, disable = { move = true, car = true, combat = true },
                        anim = { dict = 'anim@amb@business@coc@coc_unpack_cut_left@', clip = 'coke_cut_v1_coccutter' } }) then return end
                    local ok, msg = lib.callback.await('cs_drugselling:bags:skim', false, c.item)
                    CS.notify(ok and 'success' or 'error', msg)
                end,
            }
        end
    end
    lib.registerContext({ id = 'cs_stashbag', title = bag.full and 'Stash Bag (Full)' or 'Stash Bag', options = opts })
    lib.showContext('cs_stashbag')
end

RegisterCommand(B.command, openInspect, false)
if B.radial then lib.addRadialItem({ id = 'cs_stashbag', icon = 'sack-dollar', label = 'Stash Bag', onSelect = openInspect }) end
-- ox_inventory item: client = { export = 'nayzeee-drugselling.useStashBag' }
exports('useStashBag', function() openInspect() end)
AddEventHandler('__cfx_export_CS-Drugselling_useStashBag', function(setCB) setCB(function() openInspect() end) end)   -- items.lua still on the old name

---------------------------------------------------------------------------
-- vehicle trunks
---------------------------------------------------------------------------
local function blocked(entity) return B.trunk.blockedClasses[GetVehicleClass(entity)] end

target:addGlobalVehicle({
    {
        name = 'cs_trunk_load', icon = 'fas fa-sack-dollar', label = 'Load stash bag', bones = { 'boot' }, distance = B.trunk.distance,
        canInteract = function(entity) return myBag and (myBag.full or not B.trunk.requireFull) and not blocked(entity) end,
        onSelect = function(data)
            if not lib.progressBar({ duration = B.trunk.loadTime, label = 'Loading the trunk', canCancel = true, disable = { move = true, car = true, combat = true },
                anim = { dict = 'anim@heists@narcotics@trash', clip = 'throw_b' } }) then return end
            local ok, msg = lib.callback.await('cs_drugselling:trunk:load', false, NetworkGetNetworkIdFromEntity(data.entity), GetVehicleClass(data.entity))
            CS.notify(ok and 'success' or 'error', msg)
        end,
    },
    {
        name = 'cs_trunk_unload', icon = 'fas fa-box-open', label = 'Take a stash bag', bones = { 'boot' }, distance = B.trunk.distance,
        canInteract = function(entity) return not myBag and not blocked(entity) end,
        onSelect = function(data)
            if not lib.progressBar({ duration = B.trunk.loadTime, label = 'Grabbing a bag', canCancel = true, disable = { move = true, car = true, combat = true },
                anim = { dict = 'anim@heists@ornate_bank@grab_cash', clip = 'grab' } }) then return end
            local ok, msg = lib.callback.await('cs_drugselling:trunk:unload', false, NetworkGetNetworkIdFromEntity(data.entity))
            CS.notify(ok and 'success' or 'error', msg)
        end,
    },
    {
        name = 'cs_trunk_check', icon = 'fas fa-eye', label = 'Check stash bags', bones = { 'boot' }, distance = B.trunk.distance,
        canInteract = function(entity) return not blocked(entity) end,
        onSelect = function(data)
            local info = lib.callback.await('cs_drugselling:trunk:info', false, NetworkGetNetworkIdFromEntity(data.entity), GetVehicleClass(data.entity))
            if info then CS.notify('inform', ('%d / %d stash bags · %s street value'):format(info.count, info.limit, CS.money(info.value)), 'Trunk ' .. info.plate) end
        end,
    },
})

---------------------------------------------------------------------------
-- start / stop
---------------------------------------------------------------------------
local function sync() lib.callback.await('cs_drugselling:bags:sync', false) end

CreateThread(function()
    Wait(1500)
    sync()
    for _, b in ipairs(lib.callback.await('cs_drugselling:world:list', false) or {}) do
        addWorld(b.id, vec3(b.coords.x, b.coords.y, b.coords.z))
    end
end)
RegisterNetEvent('esx:playerLoaded', function() SetTimeout(2000, sync) end)
RegisterNetEvent('QBCore:Client:OnPlayerLoaded', function() SetTimeout(2000, sync) end)

AddEventHandler('onResourceStop', function(res)
    if res ~= CS.res then return end
    for _, c in pairs(Carriers) do dropProp(c) end
    for id in pairs(World) do removeWorld(id) end
    setClipset(false)
    setBackBag(false)
    target:removeGlobalVehicle({ 'cs_trunk_load', 'cs_trunk_unload', 'cs_trunk_check' })
end)
