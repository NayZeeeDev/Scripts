--[[
    NAYZEEE TATTOO - Client: chair / bed & poses (NZT.Chair)

      Chair.Sit(stationId, seatIndex)  pick a pose, claim the seat on the server, sit
      Chair.ChangePose()               pick another pose for the same seat
      Chair.Stand()                    get up (cancels a running session)
      Chair.Seated() → { station, seat, pose } | nil

    While seated: G change pose · X stand up. The pose animation is kept
    playing and the ped frozen so the artist's bone camera has a steady target.
]]

NZT.Chair = {}
local Chair = NZT.Chair

local seated = nil
local KEY_STAND, KEY_POSE = 73, 47 -- X, G

local function posesFor(seat)
    local out = {}
    for _, p in ipairs(Config.Poses) do
        if p.seat == seat.type then out[#out + 1] = p end
    end
    return out
end

local function pickPose(seat, current)
    local items = {}
    for _, p in ipairs(posesFor(seat)) do
        local zones = {}
        for _, z in ipairs(p.zones) do zones[#zones + 1] = Config.Zones[z] and Config.Zones[z].label or z end
        items[#items + 1] = {
            id = p.id, label = p.label, icon = p.icon or 'sit', desc = table.concat(zones, ' · '),
            tag = current == p.id and 'Current' or nil,
        }
    end
    return NZT.UI.Menu({ title = seat.label or 'Tattoo seat', sub = 'How do you want to sit?', icon = 'sit', items = items })
end

local function placeOn(seat, pose)
    local ped = PlayerPedId()
    local c = seat.coords
    local o = pose.offset or vec4(0.0, 0.0, 0.0, 0.0)
    local off = NZT.RotateOffset(vector3(o.x, o.y, 0.0), c.w)
    lib.requestAnimDict(pose.anim.dict)
    ClearPedTasksImmediately(ped)
    SetEntityCoordsNoOffset(ped, c.x + off.x, c.y + off.y, c.z + o.z, false, false, false)
    SetEntityHeading(ped, (c.w + (o.w or 0.0)) % 360.0)
    FreezeEntityPosition(ped, true)
    TaskPlayAnim(ped, pose.anim.dict, pose.anim.clip, 4.0, 4.0, -1, 1, 0.0, false, false, false)
end

local function hint()
    NZT.UI.Send('textui', { key = 'G', text = 'Change pose', sub = 'X  Stand up' })
end

local function loop()
    CreateThread(function()
        while seated do
            local ped = PlayerPedId()
            local pose = NZT.Pose(seated.pose)
            DisableControlAction(0, 30, true) DisableControlAction(0, 31, true)
            DisableControlAction(0, 21, true) DisableControlAction(0, 22, true)
            DisableControlAction(0, 23, true) DisableControlAction(0, 24, true)
            DisableControlAction(0, 25, true) DisableControlAction(0, 44, true)
            if pose and not IsEntityPlayingAnim(ped, pose.anim.dict, pose.anim.clip, 3) then
                TaskPlayAnim(ped, pose.anim.dict, pose.anim.clip, 8.0, 8.0, -1, 1, 0.0, false, false, false)
            end
            if not IsNuiFocused() then
                if IsControlJustPressed(0, KEY_STAND) then Chair.Stand() break end
                if IsDisabledControlJustPressed(0, KEY_POSE) or IsControlJustPressed(0, KEY_POSE) then
                    CreateThread(Chair.ChangePose)
                end
            end
            Wait(0)
        end
    end)
end

function Chair.Sit(stationId, seatIndex)
    if seated then return end
    local seat = NZT.Seat(stationId, seatIndex)
    if not seat then return end
    local poseId = pickPose(seat)
    if not poseId then return end
    local res = lib.callback.await(NZT.Event('seat:take'), false, stationId, seatIndex, poseId)
    if not (res and res.ok) then
        NZT.UI.Notify('error', 'Seat', res and res.error or 'Could not sit down')
        return
    end
    seated = { station = stationId, seat = seatIndex, pose = poseId }
    placeOn(seat, NZT.Pose(poseId))
    hint()
    loop()
end

function Chair.ChangePose()
    if not seated or Chair.picking then return end
    Chair.picking = true
    local seat = NZT.Seat(seated.station, seated.seat)
    local poseId = pickPose(seat, seated.pose)
    Chair.picking = false
    if not poseId or not seated or poseId == seated.pose then return end
    local res = lib.callback.await(NZT.Event('seat:pose'), false, poseId)
    if not (res and res.ok) then
        NZT.UI.Notify('error', 'Pose', res and res.error or 'Could not change pose')
        return
    end
    seated.pose = poseId
    placeOn(seat, NZT.Pose(poseId))
end

function Chair.Stand(silent)
    if not seated then return end
    local seat = NZT.Seat(seated.station, seated.seat)
    seated = nil
    local ped = PlayerPedId()
    FreezeEntityPosition(ped, false)
    ClearPedTasks(ped)
    if seat then
        local c = seat.coords
        local f = NZT.RotateOffset(vector3(0.0, 0.9, 0.0), c.w)
        SetEntityCoords(ped, c.x + f.x, c.y + f.y, c.z, false, false, false, false)
    end
    NZT.UI.Send('textui', { hide = true })
    if not silent then TriggerServerEvent(NZT.Event('seat:leave')) end
end

function Chair.Seated() return seated end
