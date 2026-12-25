--[[ Duty, department stash, ambulance garage and helipad. ]]

local out = {}      -- [src] = { [pointId] = netId } vehicles a medic has out

local function no(err) return { ok = false, err = err or 'err.request' } end

lib.callback.register('ems:duty', function(src, pointId)
    if not EMS.Points.Check(src, pointId, 'duty', 4.0) then return no('err.too_far') end
    if not Bridge.IsMedic(src) then return no('err.not_allowed') end
    local on = not Bridge.IsOnDuty(src)
    Bridge.SetDuty(src, on)
    EMS.Notify(src, on and 'duty.on' or 'duty.off', 'success')
    TriggerClientEvent('ems:access:refresh', src)
    return { ok = true, on = on }
end)

lib.callback.register('ems:stash', function(src, pointId)
    local p = EMS.Points.Check(src, pointId, 'stash', 4.0)
    if not p or not EMS.Can(src, 'stash') then return no('err.not_allowed') end
    local def = Config.Points.stash
    Bridge.Inv.OpenStash(src, 'ems_stash_' .. p.department, { label = p.label or EMS.L('point.stash'), slots = def.slots, weight = def.weight })
    return { ok = true }
end)

lib.callback.register('ems:vehicle:take', function(src, pointId, model)
    local p = EMS.Points.Check(src, pointId, nil, 6.0)
    if not p or (p.type ~= 'garage' and p.type ~= 'helipad') then return no('err.too_far') end
    if not EMS.Can(src, p.type) then return no('err.not_allowed') end
    if not EMS.Util.has(p.data.vehicles or Config.Points[p.type].vehicles, model) then return no() end
    out[src] = out[src] or {}
    local old = out[src][p.id] and NetworkGetEntityFromNetworkId(out[src][p.id]) or 0
    if old ~= 0 and DoesEntityExist(old) then return no('garage.already_out') end
    local s = p.data.spawn or { x = p.coords.x, y = p.coords.y, z = p.coords.z, h = p.heading }
    local at = vector3(s.x + 0.0, s.y + 0.0, s.z + 0.0)
    for _, v in ipairs(GetAllVehicles()) do if #(GetEntityCoords(v) - at) < 3.0 then return no('garage.blocked') end end
    local veh = CreateVehicleServerSetter(joaat(model), p.type == 'helipad' and 'heli' or 'automobile', at.x, at.y, at.z + 0.3, s.h + 0.0)
    local stop = GetGameTimer() + 5000
    while not DoesEntityExist(veh) and GetGameTimer() < stop do Wait(50) end
    if not DoesEntityExist(veh) then return no() end
    local plate = ('EMS %04d'):format(math.random(0, 9999))
    SetVehicleNumberPlateText(veh, plate)
    out[src][p.id] = NetworkGetNetworkIdFromEntity(veh)
    Bridge.Vehicle.GiveKeys(src, veh, plate)
    return { ok = true, net = out[src][p.id], plate = plate }
end)

lib.callback.register('ems:vehicle:store', function(src, pointId)
    local p = EMS.Points.Check(src, pointId, nil, 15.0)
    local veh = GetVehiclePedIsIn(GetPlayerPed(src), false)
    if not p or (p.type ~= 'garage' and p.type ~= 'helipad') or veh == 0 or not EMS.Can(src, p.type) then return no() end
    local known = false
    for _, name in ipairs(p.data.vehicles or Config.Points[p.type].vehicles) do if joaat(name) == GetEntityModel(veh) then known = true end end
    if not known then return no('garage.wrong') end
    for _, patient in pairs(EMS.Patients.All()) do
        if patient.on and patient.on.veh == NetworkGetNetworkIdFromEntity(veh) then return no('garage.patient_inside') end
    end
    DeleteEntity(veh)
    return { ok = true }
end)

AddEventHandler('playerDropped', function() out[source] = nil end)
