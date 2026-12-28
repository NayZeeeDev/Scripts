--[[
    nayzeee-cryptomining - self pickup: waypoint to the depot, crates into the van, crates out at the entrance.
    The server counts and checks. This file shows the way and carries the boxes.
]]

Freight = { job = nil }

local blip, crate

local function mark(p, label)
    if blip then RemoveBlip(blip) end
    blip = AddBlipForCoord(p.x + 0.0, p.y + 0.0, p.z + 0.0)
    SetBlipSprite(blip, 478) SetBlipColour(blip, 25) SetBlipScale(blip, 0.9) SetBlipRoute(blip, true)
    BeginTextCommandSetBlipName('STRING') AddTextComponentSubstringPlayerName(label) EndTextCommandSetBlipName(blip)
end

local function stop()
    Freight.job = nil
    Target.Remove('depot') Target.Remove('unload')
    if blip then RemoveBlip(blip) blip = nil end
    if crate and DoesEntityExist(crate) then DeleteEntity(crate) end
    crate = nil
    SendNUIMessage({ action = 'freight' })
end
Freight.Stop = stop

local function show(j) SendNUIMessage({ action = 'freight', data = { crates = j.crates, loaded = j.loaded, delivered = j.delivered } }) end

--- Carries one crate for a few seconds, then tells the server
local function carry(name)
    local ped, dict = PlayerPedId(), 'anim@heists@box_carry@'
    local hash = Grid.LoadModel('nz_parts_crate')
    if hash and Grid.LoadAnim(dict) then
        crate = CreateObjectNoOffset(hash, GetEntityCoords(ped), false, false, false)
        SetEntityCollision(crate, false, false)
        SetModelAsNoLongerNeeded(hash)
        AttachEntityToEntity(crate, ped, GetPedBoneIndex(ped, 60309), 0.025, 0.08, 0.255, -145.0, 290.0, 0.0, true, true, false, false, 2, true)
        TaskPlayAnim(ped, dict, 'idle', 4.0, -4.0, -1, 49, 0.0, false, false, false)
    end
    Wait(Config.Freight.seconds * 1000)
    if crate and DoesEntityExist(crate) then DeleteEntity(crate) end
    crate = nil
    StopAnimTask(ped, dict, 'idle', 2.0)
    return Grid.Try(name)
end

local function unloadZone(j)
    local e = j.entrance
    mark(e, j.label)
    Target.Box('unload', vector3(e.x, e.y, e.z), vector3(6.0, 6.0, 3.0), e.h or 0.0, {
        { label = 'Unload a crate', icon = 'box', onSelect = function()
            if Freight.busy or not Freight.job then return end
            Freight.busy = true
            local r = carry('freight:unload')
            Freight.busy = false
            if not r or not Freight.job then return end
            j.delivered = r.delivered
            show(j)
            if r.done then Grid.Toast('success', 'Freight', 'Everything is in the storage of the facility', 8000) stop() end
        end },
    })
end

function Freight.Start(d)
    if Freight.job then stop() end
    local j = { crates = d.crates, loaded = 0, delivered = 0, entrance = d.entrance, label = d.label }
    Freight.job = j
    local p = d.depot
    mark(p, 'Freight depot')
    show(j)
    Grid.Toast('info', 'Freight', ('Drive to the depot. %d crates are waiting.'):format(d.crates), 8000)
    Target.Box('depot', vector3(p.x, p.y, p.z), vector3(5.0, 5.0, 3.0), p.h or 0.0, {
        { label = 'Get the van', icon = 'truck', canInteract = function() return Freight.job ~= nil and not j.van end, onSelect = function()
            local r = Grid.Try('freight:van')
            if not r then return end
            j.van = r.net
            local stopAt = GetGameTimer() + 5000
            while not NetworkDoesNetworkIdExist(r.net) and GetGameTimer() < stopAt do Wait(50) end
            if NetworkDoesNetworkIdExist(r.net) then Config.OnVehicle(NetworkGetEntityFromNetworkId(r.net), r.plate) end
        end },
        { label = 'Load a crate', icon = 'box', canInteract = function() return Freight.job ~= nil and j.van ~= nil and j.loaded < j.crates end, onSelect = function()
            if Freight.busy then return end
            Freight.busy = true
            local r = carry('freight:load')
            Freight.busy = false
            if not r or not Freight.job then return end
            j.loaded = r.loaded
            show(j)
            if j.loaded >= j.crates then Target.Remove('depot') unloadZone(j) Grid.Toast('success', 'Freight', 'Loaded. Bring it to ' .. j.label, 8000) end
        end },
    })
end

RegisterNUICallback('freight', function(d, cb)
    cb({})
    if d.cancel then stop() CreateThread(function() Grid.Call('freight:cancel') end) elseif d.depot then Freight.Start(d) end
end)
