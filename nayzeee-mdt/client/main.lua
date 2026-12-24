-- Opening and closing the tablet, requests, live updates, notifications.
MDT = { open = false, mode = nil, service = nil }     -- service = 'police' | 'ems' while on duty
local pending, reqId = {}, 0
local prop

-- ═══════════════════════════════════════════════════════════
--  REQUESTS   same call for the UI and for Lua
-- ═══════════════════════════════════════════════════════════
function Await(event, latent, ...)
    reqId = reqId + 1
    local id, p = reqId, promise.new()
    pending[id] = p
    if latent then TriggerLatentServerEvent(event, 600000, id, ...) else TriggerServerEvent(event, id, ...) end
    SetTimeout(latent and 45000 or 15000, function()
        if pending[id] then pending[id] = nil p:resolve({ ok = false, error = 'The server did not answer.' }) end
    end)
    return Citizen.Await(p)
end
function Request(action, data) return Await('nzm:req', false, action, data) end

RegisterNetEvent('nzm:res', function(id, res)
    local p = pending[id]
    pending[id] = nil
    if p then p:resolve(res) end
end)

function UI(type, data) SendNUIMessage({ type = type, data = data }) end
function Toast(kind, title, message) UI('toast', { kind = kind, title = title, message = message }) end
RegisterNetEvent('nzm:toast', Toast)

function Street(x, y, z)
    local a, b = GetStreetNameAtCoord(x + 0.0, y + 0.0, (z or 0) + 0.0)
    local name = GetStreetNameFromHashKey(a)
    if b and b ~= 0 then name = name .. ' / ' .. GetStreetNameFromHashKey(b) end
    local zone = GetLabelText(GetNameOfZone(x + 0.0, y + 0.0, (z or 0) + 0.0))
    if zone and zone ~= 'NULL' then name = name ~= '' and (name .. ', ' .. zone) or zone end
    return name
end

-- ═══════════════════════════════════════════════════════════
--  TABLET IN HAND
-- ═══════════════════════════════════════════════════════════
local T = Config.Tablet

local function waitFor(load, loaded, what)
    load(what)
    local stop = GetGameTimer() + 3000
    while not loaded(what) and GetGameTimer() < stop do Wait(10) end
    return loaded(what)
end
function LoadModel(name)
    local hash = joaat(name)
    if not IsModelInCdimage(hash) then return nil end
    return waitFor(RequestModel, HasModelLoaded, hash) and hash or nil
end

function HoldTablet()
    if not T.prop or prop then return end
    local ped = PlayerPedId()
    if IsPedInAnyVehicle(ped, true) or IsPedSwimming(ped) then return end
    local hash = LoadModel(T.model)
    if not hash or not waitFor(RequestAnimDict, HasAnimDictLoaded, T.dict) then return end
    if not MDT.open then return end
    local pos = GetEntityCoords(ped)
    prop = CreateObject(hash, pos.x, pos.y, pos.z, true, true, false)
    SetEntityCollision(prop, false, false)
    AttachEntityToEntity(prop, ped, GetPedBoneIndex(ped, T.bone), T.offset.x, T.offset.y, T.offset.z, T.rot.x, T.rot.y, T.rot.z, true, true, false, true, 1, true)
    SetModelAsNoLongerNeeded(hash)
    TaskPlayAnim(ped, T.dict, T.anim, 3.0, 3.0, -1, 49, 0.0, false, false, false)
end

function DropTablet()
    if not prop then return end
    DeleteEntity(prop)
    prop = nil
    StopAnimTask(PlayerPedId(), T.dict, T.anim, 2.0)
    RemoveAnimDict(T.dict)
end

-- ═══════════════════════════════════════════════════════════
--  OPEN / CLOSE
-- ═══════════════════════════════════════════════════════════
function Open(mode)
    if MDT.open or MDT.busy or IsPauseMenuActive() then return end
    if T.blockWhenDown and Bridge.IsDown() then return end
    MDT.busy = true
    local res = Request('boot')
    MDT.busy = false
    if not res.ok then return Toast('warning', nil, res.error) end
    if mode == 'cad' and not Config.CAD.services[res.data.service] then return Toast('warning', 'CAD', 'Not available for your department.') end
    MDT.open, MDT.mode = true, mode
    TriggerServerEvent('nzm:viewer', true)
    res.data.mode = mode
    res.data.vehicle = mode == 'cad' and CAD.Info() or nil
    UI('open', res.data)
    SetNuiFocus(true, true)
    if mode == 'tablet' then CreateThread(HoldTablet) end
    CreateThread(function()
        while MDT.open do
            Wait(500)
            if Bridge.IsDown() then Close() elseif MDT.mode == 'cad' and not CAD.InSeat() then Close() end
        end
    end)
end

function Close()
    if not MDT.open then return end
    MDT.open, MDT.mode = false, nil
    if Photo then Photo.Stop() end
    if CCTV then CCTV.Stop() end
    SetNuiFocus(false, false)
    UI('close')
    DropTablet()
    TriggerServerEvent('nzm:viewer', false)
end

RegisterNetEvent('nzm:open', function() Open('tablet') end)
RegisterCommand(Config.Open.command, function() if MDT.open then Close() else Open('tablet') end end, false)
if Config.Open.key then
    RegisterCommand('+nzm_open', function() if not MDT.open then Open('tablet') end end, false)
    RegisterCommand('-nzm_open', function() end, false)
    -- F6 is the radial menu in nayzeee-police
    RegisterKeyMapping('+nzm_open', 'Open the MDT', 'keyboard', Config.Open.key == 'F6' and GetResourceState('nayzeee-police') ~= 'missing' and 'F5' or Config.Open.key)
end

-- ═══════════════════════════════════════════════════════════
--  UI CALLBACKS
-- ═══════════════════════════════════════════════════════════
RegisterNUICallback('api', function(d, cb) cb(Request(d.action, d.data)) end)
RegisterNUICallback('close', function(_, cb) cb(true) Close() end)
RegisterNUICallback('where', function(_, cb)
    local pos = GetEntityCoords(PlayerPedId())
    cb({ x = pos.x, y = pos.y, z = pos.z, street = Street(pos.x, pos.y, pos.z) })
end)
RegisterNUICallback('street', function(d, cb) cb(Street(tonumber(d.x) or 0, tonumber(d.y) or 0, 30.0)) end)
RegisterNUICallback('plate', function(_, cb)          -- closest vehicle, for the plate field
    local ped, best, dist = PlayerPedId(), nil, 12.0
    local here, own = GetEntityCoords(ped), GetVehiclePedIsIn(ped, false)
    for _, v in ipairs(GetGamePool('CVehicle')) do
        local d = #(GetEntityCoords(v) - here)
        if v ~= own and d < dist then best, dist = v, d end
    end
    cb(best and Trim(GetVehicleNumberPlateText(best)) or false)
end)

-- ═══════════════════════════════════════════════════════════
--  SERVER EVENTS
-- ═══════════════════════════════════════════════════════════
RegisterNetEvent('nzm:duty', function(service)
    local was = MDT.service
    MDT.service = service or nil
    if was ~= MDT.service and ALPRStop and not service then ALPRStop() end
    if not service and ClearBlips then ClearBlips() end
    UI('duty', service)
end)

RegisterNetEvent('nzm:waypoint', function(x, y)
    SetNewWaypoint(x, y)
    Toast('success', 'GPS', 'Waypoint set.')
end)

RegisterNetEvent('nzm:street', function(id, x, y, z) TriggerServerEvent('nzm:street', id, Street(x, y, z)) end)

RegisterNetEvent('nzm:models', function()
    local out, n = {}, 0
    for _, name in ipairs(GetAllVehicleModels()) do
        local hash = joaat(name)
        local label = GetLabelText(GetDisplayNameFromVehicleModel(hash))
        out[tostring(hash & 0xFFFFFFFF)] = label ~= 'NULL' and label or (name:sub(1, 1):upper() .. name:sub(2))
        n = n + 1
        if n % 150 == 0 then Wait(0) end
    end
    TriggerLatentServerEvent('nzm:models', 100000, out)
end)

AddEventHandler('onResourceStop', function(res)
    if res ~= RES then return end
    if MDT.open then SetNuiFocus(false, false) end
    if prop then DeleteEntity(prop) StopAnimTask(PlayerPedId(), T.dict, T.anim, 2.0) end
    if Photo then Photo.Stop() end
    if CCTV then CCTV.Stop() end
    if CAD then CAD.Clear() end
end)

CreateThread(function()
    Wait(4000)
    TriggerServerEvent('nzm:hello')
    TriggerEvent('chat:addSuggestion', '/' .. Config.Open.command, 'Open the MDT')
    for name, c in pairs(Config.Dispatch.commands or {}) do TriggerEvent('chat:addSuggestion', '/' .. name, c.title, { { name = 'message', help = 'What happened' } }) end
end)
