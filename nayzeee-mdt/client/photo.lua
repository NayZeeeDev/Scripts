-- Rear camera of the tablet. The picture is drawn by the UI straight from the game, no extra script needed.
Photo = {}
local active, oldView
local ZOOMS = { 1.0, 1.5, 2.0, 3.0, 5.0 }

function Photo.Stop()
    if not active then return end
    active = false
    SetFollowPedCamViewMode(oldView or 1)
    UI('camera', false)
    if MDT.open then SetNuiFocus(true, true) CreateThread(HoldTablet) end
end

RegisterNUICallback('camera', function(d, cb)
    if active or not MDT.open or not Config.Photos.enabled then return cb({ ok = false, error = 'The camera is not available.' }) end
    if IsPedInAnyVehicle(PlayerPedId(), false) then return cb({ ok = false, error = 'Get out of the vehicle to take photos.' }) end
    cb({ ok = true })
    active = true
    DropTablet()
    oldView = GetFollowPedCamViewMode()
    SetFollowPedCamViewMode(4)
    SetNuiFocus(false, false)
    local zoom = 1
    UI('camera', { label = d.label or 'Photo', width = Config.Photos.width, quality = Config.Photos.quality, zoom = ZOOMS[zoom], zooms = ZOOMS })
    CreateThread(function()
        while active do
            Wait(0)
            for _, c in ipairs({ 24, 25, 37, 44, 45, 68, 69, 70, 92, 140, 141, 142, 143, 200, 257, 263, 264, 177, 14, 15, 16, 17, 241, 242, 0 }) do DisableControlAction(0, c, true) end
            DisablePlayerFiring(PlayerId(), true)
            HideHudAndRadarThisFrame()
            local z = zoom
            if IsDisabledControlJustPressed(0, 241) then z = math.min(#ZOOMS, zoom + 1) end
            if IsDisabledControlJustPressed(0, 242) then z = math.max(1, zoom - 1) end
            if z ~= zoom then zoom = z UI('camerazoom', ZOOMS[zoom]) end
            if IsDisabledControlJustPressed(0, 24) then UI('shutter') PlaySoundFrontend(-1, 'Camera_Shoot', 'Phone_SoundSet_Default', true) end
            if IsDisabledControlJustPressed(0, 177) or IsDisabledControlJustPressed(0, 200) then Photo.Stop() end
        end
    end)
end)

RegisterNUICallback('camerastop', function(_, cb) cb(true) Photo.Stop() end)

RegisterNUICallback('upload', function(d, cb)
    local pos = GetEntityCoords(PlayerPedId())
    cb(Await('nzm:photo', true, d.data, d.street or Street(pos.x, pos.y, pos.z)))
end)
