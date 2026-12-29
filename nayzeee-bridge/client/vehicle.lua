-- Vehicle keys and fuel (client)
local K, F = Adapters.keys, Adapters.fuel

local function isVehicle(v) return type(v) == 'number' and v ~= 0 and DoesEntityExist(v) and IsEntityAVehicle(v) end
local function model(v) return isVehicle(v) and GetDisplayNameFromVehicleModel(GetEntityModel(v)) or nil end

K['qb-vehiclekeys'] = {
    give = function(_, plate) TriggerEvent('vehiclekeys:client:SetOwner', plate) end,
    remove = function(_, plate) TriggerEvent('qb-vehiclekeys:client:RemoveKeys', plate) end
}
K['wasabi_carlock'] = {
    give = function(_, plate) exports.wasabi_carlock:GiveKey(plate) end,
    remove = function(_, plate) exports.wasabi_carlock:RemoveKey(plate) end
}
K['MrNewbVehicleKeys'] = {
    give = function(v) exports.MrNewbVehicleKeys:GiveKeys(v) end,
    remove = function(v) exports.MrNewbVehicleKeys:RemoveKeys(v) end
}
K['qs-vehiclekeys'] = {
    give = function(v, plate) exports['qs-vehiclekeys']:GiveKeys(plate, model(v) or plate, true) end,
    remove = function(v, plate) exports['qs-vehiclekeys']:RemoveKeys(plate, model(v) or plate) end
}
K['Renewed-Vehiclekeys'] = {
    give = function(_, plate) exports['Renewed-Vehiclekeys']:addKey(plate) end,
    remove = function(_, plate) exports['Renewed-Vehiclekeys']:removeKey(plate) end
}
K['vehicles_keys'] = {
    give = function(_, plate) TriggerServerEvent('vehicles_keys:selfGiveVehicleKeys', plate) end,
    remove = function(_, plate) TriggerServerEvent('vehicles_keys:selfRemoveKeys', plate) end
}
K['cd_garage'] = { give = function(_, plate) TriggerEvent('cd_garage:AddKeys', plate) end }
K['okokGarage'] = { give = function(_, plate) TriggerServerEvent('okokGarage:GiveKeys', plate) end }
K['t1ger_keys'] = { give = function(_, plate) TriggerServerEvent('t1ger_keys:updateOwnedKeys', plate, true) end }
K['mk_vehiclekeys'] = { give = function(v) exports.mk_vehiclekeys:AddKey(v) end }
K['tgiann-hotwire'] = { give = function(_, plate) exports['tgiann-hotwire']:GiveKeyPlate(plate, true) end }
local SERVER_ONLY = { ['nayzeee-garages'] = true, ['qbx_vehiclekeys'] = true }
-- These give keys on the server only. The bridge has no event for it on purpose:
-- with one, a cheater could ask for the keys of any car.
K['nayzeee-garages'], K['qbx_vehiclekeys'] = {}, {}

local function keys(action, vehicle, plate)
    local name, a = Core.Pick('keys')
    if not a then return false end
    if not a[action] then
        if SERVER_ONLY[name] then Core.WarnOnce('serverkeys', ('%s only takes keys from the server. Use NZBridge.GiveKeys(source, vehicle) in a server file.'):format(name)) end      -- the others cannot take keys back
        return false
    end
    plate = Core.Plate(plate or isVehicle(vehicle) and GetVehicleNumberPlateText(vehicle))
    if not plate then return false end
    return (Core.Try(name .. ' ' .. action .. ' key', a[action], isVehicle(vehicle) and vehicle or nil, plate))
end
Core.Expose('GiveKeys', function(vehicle, plate) return keys('give', vehicle, plate) end)
Core.Expose('RemoveKeys', function(vehicle, plate) return keys('remove', vehicle, plate) end)

RegisterNetEvent('nayzeee-bridge:keys', function(action, netId, plate)
    local limit = GetGameTimer() + 3000      -- a car that was just made needs a moment to arrive here
    while netId and not NetworkDoesNetworkIdExist(netId) and GetGameTimer() < limit do Wait(50) end
    keys(action, netId and NetworkDoesNetworkIdExist(netId) and NetworkGetEntityFromNetworkId(netId) or nil, plate)
end)

-- ═══════════════════════════════════════════════════════════
--  FUEL   0 - 100
-- ═══════════════════════════════════════════════════════════
local statebag = {
    get = function(v) return Entity(v).state.fuel end,
    set = function(v, n) Entity(v).state:set('fuel', n, true) end
}
F['ox_fuel'], F['Renewed-Fuel'] = statebag, statebag
for _, res in ipairs({ 'LegacyFuel', 'cdn-fuel', 'ps-fuel', 'lj-fuel', 'okokGasStation', 'qs-fuelstations', 'ti_fuel', 'lc_fuel', 'qb-fuel', 'myFuel', 'ND_Fuel',
    'BigDaddy-Fuel', 'rcore_fuel', 'esx-sna-fuel' }) do
    F[res] = {
        get = function(v) return exports[res]:GetFuel(v) end,
        set = function(v, n) exports[res]:SetFuel(v, n) end
    }
end
F['native'] = { get = function(v) return GetVehicleFuelLevel(v) end, set = function() end }

Core.Expose('GetFuel', function(vehicle)
    if not isVehicle(vehicle) then return 0.0 end
    local name, a = Core.Pick('fuel')
    local ok, n = false, nil
    if a then ok, n = Core.Try(name .. ' get', a.get, vehicle) end
    return ok and tonumber(n) or GetVehicleFuelLevel(vehicle)
end)
Core.Expose('SetFuel', function(vehicle, n)
    n = tonumber(n)
    if not isVehicle(vehicle) or not n then return false end
    n = math.max(0.0, math.min(100.0, n + 0.0))
    local name, a = Core.Pick('fuel')
    if a then Core.Try(name .. ' set', a.set, vehicle, n) end
    SetVehicleFuelLevel(vehicle, n)
    return true
end)

-- ═══════════════════════════════════════════════════════════
--  LOOK OF A VEHICLE   colours, tuning and damage, saved the way your framework and garage save it
-- ═══════════════════════════════════════════════════════════
local function functions()
    if Core.ESX then return exports.es_extended:getSharedObject().Game end
    return exports['qb-core']:GetCoreObject().Functions
end
Core.Expose('GetVehicleProperties', function(vehicle)
    if not isVehicle(vehicle) or Core.Framework == 'none' or Core.Alone then return nil end
    local ok, props = Core.Try('get vehicle properties', function() return functions().GetVehicleProperties(vehicle) end)
    return ok and props or nil
end)
Core.Expose('SetVehicleProperties', function(vehicle, props)
    if not isVehicle(vehicle) or type(props) ~= 'table' or Core.Framework == 'none' or Core.Alone then return false end
    return (Core.Try('set vehicle properties', function() functions().SetVehicleProperties(vehicle, props) end))
end)
