-- Laptop in the patrol car.
CAD = {}
local K = Config.CAD
local laptop, laptopVeh

function CAD.InSeat()
    local ped = PlayerPedId()
    local veh = GetVehiclePedIsIn(ped, false)
    if veh == 0 or not IsPatrol(veh) then return false end
    return GetPedInVehicleSeat(veh, -1) == ped or GetPedInVehicleSeat(veh, 0) == ped, veh
end

function CAD.Info()
    local _, veh = CAD.InSeat()
    if not veh then return nil end
    local aboard = IsVehicleSeatFree(veh, -1) and 0 or 1
    return {
        plate = Trim(GetVehicleNumberPlateText(veh)), model = GetLabelText(GetDisplayNameFromVehicleModel(GetEntityModel(veh))),
        speed = math.floor(GetEntitySpeed(veh) * (Config.SpeedUnit == 'kmh' and 3.6 or 2.236936) + 0.5), unit = Config.SpeedUnit,
        engine = GetIsVehicleEngineRunning(veh), aboard = aboard + GetVehicleNumberOfPassengers(veh)
    }
end

function CAD.Clear()
    if laptop and DoesEntityExist(laptop) then DeleteEntity(laptop) end
    laptop, laptopVeh = nil, nil
end

if not K.enabled then return end

local function mount(veh)
    if not K.prop.enabled or laptopVeh == veh then return end
    CAD.Clear()
    laptopVeh = veh
    local hash = LoadModel(K.prop.model)
    if not hash or laptopVeh ~= veh then return end
    local set
    for name, o in pairs(K.prop.perModel) do if joaat(name) == GetEntityModel(veh) then set = o end end
    local pos, off, rot = GetEntityCoords(veh), set and set.offset or K.prop.offset, set and set.rot or K.prop.rot
    laptop = CreateObject(hash, pos.x, pos.y, pos.z - 5.0, false, false, false)      -- only this player's game, nothing to sync
    SetEntityCollision(laptop, false, false)
    CAD.place = { off = off, rot = rot }
    CAD.Attach()
    SetModelAsNoLongerNeeded(hash)
end

function CAD.Attach()
    local p = CAD.place
    AttachEntityToEntity(laptop, laptopVeh, GetEntityBoneIndexByName(laptopVeh, K.prop.bone), p.off.x, p.off.y, p.off.z, p.rot.x, p.rot.y, p.rot.z, false, false, false, false, 2, true)
end

-- light check: is an on-duty officer in the front of a patrol car
CreateThread(function()
    while true do
        Wait(1500)
        if MDT.service and K.services[MDT.service] then
            local seat, veh = CAD.InSeat()
            if seat then mount(veh) elseif laptopVeh then CAD.Clear() end
        elseif laptopVeh then CAD.Clear() end
    end
end)

RegisterCommand(K.command, function()
    if MDT.open then return Close() end
    if not CAD.InSeat() then return Toast('warning', 'CAD', 'Sit in the front of a patrol car.') end
    Open('cad')
end, false)
if K.key then RegisterKeyMapping(K.command, 'Open the in-vehicle CAD', 'keyboard', K.key) end

RegisterNUICallback('engine', function(_, cb)
    local _, veh = CAD.InSeat()
    if not veh then return cb({ ok = false, error = 'Get into a patrol car first.' }) end
    if GetPedInVehicleSeat(veh, -1) ~= PlayerPedId() then return cb({ ok = false, error = 'Only the driver can do that.' }) end
    local on = not GetIsVehicleEngineRunning(veh)
    SetVehicleEngineOn(veh, on, false, true)
    cb({ ok = true, on = on })
end)
RegisterNUICallback('vehicle', function(_, cb) cb(CAD.Info() or false) end)

-- move the laptop in this car, then copy the printed line into config.lua > CAD.prop.perModel
RegisterCommand('cadadjust', function()
    if not laptop or CAD.adjusting then return end
    CAD.adjusting = true
    UI('hints', { { 'ARROWS', 'Move' }, { 'PGUP', 'PGDN', 'Height' }, { 'Q', 'E', 'Turn' }, { 'ENTER', 'Print' } })
    CreateThread(function()
        local p = { off = CAD.place.off, rot = CAD.place.rot }
        while laptop and DoesEntityExist(laptop) do
            Wait(0)
            for _, c in ipairs({ 172, 173, 174, 175, 10, 11, 44, 38, 191, 27, 85, 86, 201 }) do DisableControlAction(0, c, true) end
            local step = 0.004
            local d = vector3(0.0, 0.0, 0.0)
            if IsDisabledControlPressed(0, 172) then d = d + vector3(0.0, step, 0.0) end
            if IsDisabledControlPressed(0, 173) then d = d - vector3(0.0, step, 0.0) end
            if IsDisabledControlPressed(0, 174) then d = d - vector3(step, 0.0, 0.0) end
            if IsDisabledControlPressed(0, 175) then d = d + vector3(step, 0.0, 0.0) end
            if IsDisabledControlPressed(0, 10) then d = d + vector3(0.0, 0.0, step) end
            if IsDisabledControlPressed(0, 11) then d = d - vector3(0.0, 0.0, step) end
            local turn = (IsDisabledControlPressed(0, 44) and 1.0 or 0.0) - (IsDisabledControlPressed(0, 38) and 1.0 or 0.0)
            if #d > 0 or turn ~= 0 then
                p.off, p.rot = p.off + d, p.rot + vector3(0.0, 0.0, turn)
                CAD.place = p
                CAD.Attach()
            end
            if IsDisabledControlJustPressed(0, 191) or IsDisabledControlJustPressed(0, 201) then
                local name = GetEntityArchetypeName(laptopVeh)
                print(("['%s'] = { offset = vector3(%.3f, %.3f, %.3f), rot = vector3(%.1f, %.1f, %.1f) },"):format(name, p.off.x, p.off.y, p.off.z, p.rot.x, p.rot.y, p.rot.z))
                Toast('success', 'Laptop position', 'Printed in the F8 console. Copy it into config.lua.')
                break
            end
        end
        CAD.adjusting = false
        UI('hints', false)
    end)
end, false)
