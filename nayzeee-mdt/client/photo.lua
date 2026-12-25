-- Camera of the tablet: rear and selfie, flash and night vision. The picture is drawn by the UI straight from the game.
Photo = {}
local active, oldView, selfie, mode, flashTill, cursor
local ZOOMS = { 1.0, 1.5, 2.0, 3.0, 5.0 }
local MODES = { 'photo', 'flash', 'night' }

local function facing(front)
    local ped = PlayerPedId()
    if front and not selfie then
        SetFollowPedCamViewMode(1)
        selfie = CreateCamWithParams('DEFAULT_SCRIPTED_CAMERA', GetEntityCoords(ped), 0.0, 0.0, 0.0, 45.0, true, 2)
        RenderScriptCams(true, false, 0, true, false)
    elseif not front and selfie then
        RenderScriptCams(false, false, 0, true, false)
        DestroyCam(selfie, false)
        selfie = nil
        if active then SetFollowPedCamViewMode(4) end
    end
end

local function setMode(m)
    mode = m
    SetNightvision(m == 'night')
end

local function state() UI('camerastate', { front = selfie ~= nil, mode = mode, cursor = cursor == true }) end

local function free(on)              -- mouse on the camera buttons, or back to aiming
    cursor = on
    SetNuiFocus(on, on)
    state()
end

function Photo.Stop()
    if not active then return end
    active = false
    facing(false)
    setMode('photo')
    cursor = false
    SetFollowPedCamViewMode(oldView or 1)
    SetNuiFocus(false, false)
    UI('camera', false)
    if MDT.open then SetNuiFocus(true, true) CreateThread(HoldTablet) end
end

local function nextMode()
    local i = 1
    for n, m in ipairs(MODES) do if m == mode then i = n end end
    setMode(MODES[i % #MODES + 1])
    state()
end

RegisterNUICallback('camera', function(d, cb)
    if active or not MDT.open or not Config.Photos.enabled then return cb({ ok = false, error = 'The camera is not available.' }) end
    if IsPedInAnyVehicle(PlayerPedId(), false) then return cb({ ok = false, error = 'Get out of the vehicle to take photos.' }) end
    cb({ ok = true })
    active, flashTill, cursor = true, 0, false
    mode = 'photo'
    DropTablet()
    oldView = GetFollowPedCamViewMode()
    SetFollowPedCamViewMode(4)
    SetNuiFocus(false, false)
    local zoom = 1
    UI('camera', { label = d.label or 'Photo', width = Config.Photos.width, quality = Config.Photos.quality, zoom = ZOOMS[zoom], zooms = ZOOMS })
    CreateThread(function()
        while active do
            Wait(0)
            local ped = PlayerPedId()
            for _, c in ipairs({ 19, 24, 25, 37, 38, 44, 45, 68, 69, 70, 92, 140, 141, 142, 143, 200, 257, 263, 264, 177, 14, 15, 16, 17, 241, 242, 0 }) do DisableControlAction(0, c, true) end
            DisablePlayerFiring(PlayerId(), true)
            HideHudAndRadarThisFrame()
            if selfie then
                DisableControlAction(0, 1, true)
                SetEntityHeading(ped, GetEntityHeading(ped) - GetDisabledControlNormal(0, 1) * 6.0)
                local head, f = GetPedBoneCoords(ped, 31086, 0.0, 0.0, 0.0), GetEntityForwardVector(ped)
                SetCamCoord(selfie, head.x + f.x * 0.75, head.y + f.y * 0.75, head.z + 0.06)
                PointCamAtCoord(selfie, head.x, head.y, head.z)
            end
            if GetGameTimer() < flashTill then
                local from = selfie and GetCamCoord(selfie) or GetGameplayCamCoord()
                DrawLightWithRange(from.x, from.y, from.z, 255, 250, 240, 14.0, 9.0)
            end
            if not cursor then
                local z = zoom
                if IsDisabledControlJustPressed(0, 241) then z = math.min(#ZOOMS, zoom + 1) end
                if IsDisabledControlJustPressed(0, 242) then z = math.max(1, zoom - 1) end
                if z ~= zoom then zoom = z UI('camerazoom', ZOOMS[zoom]) end
                if IsDisabledControlJustPressed(0, 24) then UI('shutter') end
                if IsDisabledControlJustPressed(0, 38) then facing(not selfie) state() end           -- E
                if IsDisabledControlJustPressed(0, 44) then nextMode() end                           -- Q
                if IsDisabledControlJustPressed(0, 19) then free(true) end                           -- left Alt
                if IsDisabledControlJustPressed(0, 177) or IsDisabledControlJustPressed(0, 200) then Photo.Stop() end
            end
        end
    end)
end)

-- the UI asks right before it reads the picture, so the flash is already in it
RegisterNUICallback('cameraflash', function(_, cb)
    if not active then return cb(false) end
    PlaySoundFrontend(-1, 'Camera_Shoot', 'Phone_SoundSet_Default', true)
    if mode ~= 'flash' then return cb(true) end
    flashTill = GetGameTimer() + 500
    SetTimeout(120, function() cb(true) end)
end)
RegisterNUICallback('cameraflip', function(_, cb) cb(true) if active then facing(not selfie) state() end end)
RegisterNUICallback('cameramode', function(_, cb) cb(true) if active then nextMode() end end)
RegisterNUICallback('cameraaim', function(_, cb) cb(true) if active then free(false) end end)
RegisterNUICallback('camerastop', function(_, cb) cb(true) Photo.Stop() end)

RegisterNUICallback('upload', function(d, cb)
    local pos = GetEntityCoords(PlayerPedId())
    cb(Await('nzm:photo', true, d.data, d.street or Street(pos.x, pos.y, pos.z)))
end)
