-- Live camera view with pan, zoom, plate tags and snapshots.
CCTV = {}
local C = Config.CCTV
local cam, active

local function speedOf(veh) return math.floor(GetEntitySpeed(veh) * (Config.SpeedUnit == 'kmh' and 3.6 or 2.236936) + 0.5) end

local function clock() return ('%02d:%02d:%02d'):format(GetClockHours(), GetClockMinutes(), GetClockSeconds()) end

-- plate tags over vehicles the camera can really see
local function tags(origin)
    local out = {}
    for _, veh in ipairs(GetGamePool('CVehicle')) do
        local pos = GetEntityCoords(veh)
        if #(pos - origin) <= C.scanRange and #out < 10 then
            local on, x, y = GetScreenCoordFromWorldCoord(pos.x, pos.y, pos.z + 1.1)
            if on and HasEntityClearLosToCoord(veh, origin) then
                out[#out + 1] = { id = veh, x = x, y = y, plate = Trim(GetVehicleNumberPlateText(veh)), speed = speedOf(veh) }
            end
        end
    end
    return out
end

function HasEntityClearLosToCoord(ent, from)
    local to = GetEntityCoords(ent)
    local ray = StartExpensiveSynchronousShapeTestLosProbe(from.x, from.y, from.z, to.x, to.y, to.z, 1, ent, 4)   -- world only
    local _, hit = GetShapeTestResult(ray)
    return hit == 0 or hit == false
end

function CCTV.Stop()
    if not active then return end
    active = nil
    ClearTimecycleModifier()
    RenderScriptCams(false, false, 0, true, false)
    if cam then DestroyCam(cam, false) cam = nil end
    ClearFocus()
    FreezeEntityPosition(PlayerPedId(), false)
    DisplayRadar(true)
    UI('feed', false)
    if MDT.open then SetNuiFocus(true, true) CreateThread(HoldTablet) end
end

local function run(c)
    active = c.id
    DoScreenFadeOut(200)
    Wait(220)
    DropTablet()
    local ped = PlayerPedId()
    FreezeEntityPosition(ped, true)
    SetFocusPosAndVel(c.x, c.y, c.z, 0.0, 0.0, 0.0)
    local z = c.z
    if c.above then
        for _ = 1, 40 do
            RequestCollisionAtCoord(c.x, c.y, c.z)
            local ok, ground = GetGroundZFor_3dCoord(c.x, c.y, c.z + 40.0, false)
            if ok and ground > 0.5 then z = ground + c.above break end
            Wait(50)
        end
    else
        Wait(300)
    end
    local origin = vector3(c.x, c.y, z)
    local pitch, yaw, fov = c.rx, 0.0, C.fov.max
    cam = CreateCamWithParams('DEFAULT_SCRIPTED_CAMERA', origin.x, origin.y, origin.z, pitch, c.ry or 0.0, c.rz, fov, true, 2)
    RenderScriptCams(true, false, 0, true, false)
    SetTimecycleModifier('scanline_cam_cheap')
    SetTimecycleModifierStrength(1.2)
    DisplayRadar(false)
    SetNuiFocus(false, false)
    UI('feed', { id = c.id, label = c.label, street = c.area })
    DoScreenFadeIn(250)

    local nextTags = 0
    while active == c.id do
        Wait(0)
        DisableAllControlActions(0)
        EnableControlAction(0, 249, true)                       -- keep push to talk
        HideHudAndRadarThisFrame()
        local speed = fov / C.fov.max
        yaw = math.max(-C.pan, math.min(C.pan, yaw - GetDisabledControlNormal(0, 1) * 6.0 * speed))
        pitch = math.max(-75.0, math.min(15.0, pitch - GetDisabledControlNormal(0, 2) * 5.0 * speed))
        if IsDisabledControlJustPressed(0, 241) then fov = math.max(C.fov.min, fov - 5.0) end
        if IsDisabledControlJustPressed(0, 242) then fov = math.min(C.fov.max, fov + 5.0) end
        SetCamRot(cam, pitch, c.ry or 0.0, c.rz + yaw, 2)
        SetCamFov(cam, fov)
        if IsDisabledControlJustPressed(0, 38) then               -- E
            CreateThread(function()
                local res = Request('cctv:scan', { id = c.id })
                if active == c.id then UI('feedscan', res.ok and res.data or { error = res.error }) end
            end)
        end
        if IsDisabledControlJustPressed(0, 23) then UI('feedshot', { street = c.label }) end      -- F
        if IsDisabledControlJustPressed(0, 177) or IsDisabledControlJustPressed(0, 200) then break end
        local now = GetGameTimer()
        if now > nextTags then
            nextTags = now + 60
            UI('feedtags', { tags = tags(origin), clock = clock(), zoom = C.fov.max / fov, heading = math.floor((360 - (c.rz + yaw)) % 360) })
        end
    end
    if active == c.id then
        DoScreenFadeOut(150)
        Wait(170)
        CCTV.Stop()
        DoScreenFadeIn(200)
    end
end

RegisterNUICallback('feed', function(d, cb)
    if active or not MDT.open then return cb({ ok = false, error = 'A camera is already open.' }) end
    if MDT.mode == 'cad' then return cb({ ok = false, error = 'Open the camera from the tablet.' }) end
    local res = Request('cctv:open', { id = d.id })
    cb({ ok = res.ok, error = res.error })
    if res.ok then CreateThread(function() run(res.data) end) end
end)

-- position for a new camera: where the player's view is right now
RegisterNUICallback('viewpoint', function(_, cb)
    local p, r = GetGameplayCamCoord(), GetGameplayCamRot(2)
    cb({ pos = { x = p.x, y = p.y, z = p.z }, rot = { x = r.x, z = r.z }, street = Street(p.x, p.y, p.z) })
end)
