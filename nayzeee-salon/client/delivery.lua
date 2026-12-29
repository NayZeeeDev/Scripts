-- The truck and courier. One nearby client runs this; the server puts the box
-- on the kerb by itself if the scene never finishes.
RegisterNetEvent('nz_salon:delivery', function(id, salon)
    if salon ~= C.id then return end
    local L, S = C.layout, Config.Stock
    local truckHash, manHash = joaat(S.truck), joaat(S.courier)
    if not LoadModel(truckHash) or not LoadModel(manHash) then return end
    local a = L.truckSpawn
    local truck = CreateVehicle(truckHash, a.x + 0.0, a.y + 0.0, a.z + 0.5, a.w + 0.0, true, true)
    SetEntityAsMissionEntity(truck, true, true)
    SetVehicleNumberPlateText(truck, S.plate)
    SetVehicleOnGroundProperly(truck)
    if S.truckSign then Entity(truck).state:set('nzTruck', true, true) end
    local man = CreatePedInsideVehicle(truck, 26, manHash, -1, true, true)
    SetEntityAsMissionEntity(man, true, true)
    SetBlockingOfNonTemporaryEvents(man, true)
    SetModelAsNoLongerNeeded(truckHash); SetModelAsNoLongerNeeded(manHash)

    local stop = V.of(L.truckStop)
    TaskVehicleDriveToCoord(man, truck, stop.x, stop.y, stop.z, 11.0, 1.0, truckHash, 786603, 3.0, -1.0)
    local till = GetGameTimer() + 45000
    while #(GetEntityCoords(truck) - stop) > 6.0 and GetGameTimer() < till do Wait(250) end
    if #(GetEntityCoords(truck) - stop) > 25.0 then SetEntityCoords(truck, stop.x, stop.y, stop.z, false, false, false, false); SetEntityHeading(truck, L.truckStop.w + 0.0) end
    TaskVehicleTempAction(man, truck, 27, 2000)
    Wait(1500)
    SetVehicleDoorOpen(truck, 5, false, false)
    TaskLeaveVehicle(man, truck, 0)
    Wait(2500)

    local len = GetModelDimensions(truckHash)
    local rear = GetOffsetFromEntityInWorldCoords(truck, 0.0, len.y - 0.8, 0.0)
    WalkTo(man, { x = rear.x, y = rear.y, z = L.dropBox.z }, 12000)
    local box = Props.hold(man, 'supply_box')
    Anim(man, 'carry')
    WalkTo(man, { x = L.dropBox.x, y = L.dropBox.y, z = L.dropBox.z }, 20000)
    Anim(man, 'putdown', true)
    if box then DeleteEntity(box) end
    Call('box:dropped', { id = id }, true)
    ClearPedTasks(man)
    SetVehicleDoorShut(truck, 5, false)
    TaskEnterVehicle(man, truck, 15000, -1, 1.0, 1, 0)
    till = GetGameTimer() + 15000
    while not IsPedInVehicle(man, truck, false) and GetGameTimer() < till do Wait(250) end
    if not IsPedInVehicle(man, truck, false) then SetPedIntoVehicle(man, truck, -1) end
    local e = L.truckExit
    TaskVehicleDriveToCoord(man, truck, e.x + 0.0, e.y + 0.0, e.z + 0.0, 14.0, 1.0, truckHash, 786603, 5.0, -1.0)
    Wait(20000)
    if DoesEntityExist(man) then DeleteEntity(man) end
    if DoesEntityExist(truck) then DeleteEntity(truck) end
end)

-- The supplier's name on both sides of the box, drawn for everyone nearby. Where
-- the side panels are is measured on the truck itself.
local W, H = 1.35, 0.62   -- half size in metres

local function panel(truck, side)
    local lo, hi = GetModelDimensions(GetEntityModel(truck))
    local y, z = lo.y + (hi.y - lo.y) * 0.36, lo.z + (hi.z - lo.z) * 0.62
    local a, b = GetOffsetFromEntityInWorldCoords(truck, side * 4.0, y, z), GetOffsetFromEntityInWorldCoords(truck, 0.0, y, z)
    local _, hit, at = GetShapeTestResult(StartExpensiveSynchronousShapeTestLosProbe(a.x, a.y, a.z, b.x, b.y, b.z, 2, 0, 4))
    if hit ~= 1 and hit ~= true then return end
    local x = GetOffsetFromEntityGivenWorldCoords(truck, at.x, at.y, at.z).x + side * 0.015
    return { x = x, y = y, z = z, dir = side }
end

AddStateBagChangeHandler('nzTruck', nil, function(bag, _, v)
    if not v then return end
    CreateThread(function()
        local truck, sides = Looks.pedOf(bag), nil
        while truck and DoesEntityExist(truck) do
            local far = #(GetEntityCoords(truck) - GetFinalRenderedCamCoord()) > 60.0
            if not far then
                sides = sides or { panel(truck, 1.0), panel(truck, -1.0) }
                for _, s in pairs(sides) do
                    local function p(dy, dz) return GetOffsetFromEntityInWorldCoords(truck, s.x, s.y + dy * s.dir, s.z + dz) end
                    DrawTexQuad(p(-W, H), p(W, H), p(W, -H), p(-W, -H), 255, 255, 255, 255, 'truck_sign')
                end
            end
            Wait(far and 1000 or 0)
        end
    end)
end)
