--[[
    NAYZEEE TATTOO - Client: first-person bone camera (NZT.Cam)

    The artist's view while working. The follow cam is switched to first person
    (SetFollowPedCamViewMode(4)) and a scripted camera blends in at the artist's
    eyes, locked onto the customer's body zone with GetPedBoneCoords every frame,
    so it stays on the forearm / chest / back even while the customer's idle
    animation moves it.

      Cam.Start(customerPed, zoneId)   blend in
      Cam.Stop()                       blend back to the previous view mode
      Cam.Active()
      Cam.Zoom(dir)                    -1 in / +1 out (also mouse wheel)
      Cam.Look(enabled)                subtle mouse look (off while the NUI has the mouse)
      Cam.Shake(level)                 'idle' | 'skin' | nil (micro-shake + pad rumble on skin)

    Mouse look is clamped to ±Config.Camera.look degrees around the zone and
    eases back to centre, so the artist can inspect the stencil without
    losing it.
]]

NZT.Cam = {}
local Cam = NZT.Cam

local DEG = 180.0 / math.pi
local rig = nil

local function dirToRot(d)
    local flat = math.sqrt(d.x * d.x + d.y * d.y)
    return vector3(math.atan(d.z, flat) * DEG, 0.0, math.atan(-d.x, d.y) * DEG)
end

local function lerp(a, b, k) return a + (b - a) * k end

local function focusPoint(r)
    local z = r.zone
    local o = NZT.Vec(z.offset)
    return GetPedBoneCoords(r.target, z.bone, o.x, o.y, o.z)
end

local function eyePoint(r, focus)
    local cfg = Config.Camera
    local head = GetPedBoneCoords(r.artist, cfg.eyeBone, 0.0, 0.0, 0.0)
    local to = focus - head
    local len = #to
    if len > 0.001 then to = to / len end
    return head + to * cfg.eyeForward + vector3(0.0, 0.0, cfg.eyeUp)
end

local DISABLE = { 1, 2, 14, 15, 16, 17, 24, 25, 37, 44, 45, 47, 58, 69, 70, 92, 114, 140, 141, 142, 143, 199, 200, 241, 242, 257, 263, 264, 330, 331 }

local function tick(r)
    local cfg = Config.Camera
    for i = 1, #DISABLE do DisableControlAction(0, DISABLE[i], true) end
    DisableControlAction(0, 30, true) DisableControlAction(0, 31, true) -- no walking while working

    -- mouse look (clamped, eases back)
    if r.look then
        local s = cfg.look.sensitivity
        r.yaw = NZT.Clamp(r.yaw - GetDisabledControlNormal(0, 1) * s, -cfg.look.yaw, cfg.look.yaw)
        r.pitch = NZT.Clamp(r.pitch - GetDisabledControlNormal(0, 2) * s, -cfg.look.pitch, cfg.look.pitch)
    end
    r.yaw = lerp(r.yaw, 0.0, cfg.look.recenter * 0.25)
    r.pitch = lerp(r.pitch, 0.0, cfg.look.recenter * 0.25)

    -- wheel zoom
    if IsDisabledControlJustPressed(0, 241) or IsDisabledControlJustPressed(0, 15) then Cam.Zoom(-1) end
    if IsDisabledControlJustPressed(0, 242) or IsDisabledControlJustPressed(0, 14) then Cam.Zoom(1) end

    -- follow the bone
    local focus = focusPoint(r)
    local eye = eyePoint(r, focus)
    local k = cfg.follow
    r.focus = r.focus and (r.focus + (focus - r.focus) * k) or focus
    r.eye = r.eye and (r.eye + (eye - r.eye) * k) or eye
    r.fov = lerp(r.fov, r.fovTarget, 0.15)

    local rot = dirToRot(r.focus - r.eye)
    SetCamCoord(r.cam, r.eye.x, r.eye.y, r.eye.z)
    SetCamRot(r.cam, rot.x + r.pitch, 0.0, rot.z + r.yaw, 2)
    SetCamFov(r.cam, r.fov)

    -- keep the artist facing the work
    local d = r.focus - GetEntityCoords(r.artist)
    local heading = math.atan(-d.x, d.y) * DEG
    local cur = GetEntityHeading(r.artist)
    local diff = ((heading - cur + 540.0) % 360.0) - 180.0
    if math.abs(diff) > 2.0 then SetEntityHeading(r.artist, cur + diff * 0.08) end

    if r.shake == 'skin' and cfg.padShake and GetGameTimer() >= (r.nextPad or 0) then
        SetPadShake(0, cfg.padShake.duration, cfg.padShake.frequency)
        r.nextPad = GetGameTimer() + cfg.padShake.duration + 40
    end
end

function Cam.Start(targetPed, zoneId)
    local zone = NZT.Zone(zoneId)
    if not zone then return false end
    if rig then
        -- retarget without a new blend
        rig.target, rig.zone, rig.fovTarget = targetPed, zone, zone.fov or 40.0
        return true
    end
    local cfg = Config.Camera
    local artist = PlayerPedId()
    rig = {
        artist = artist, target = targetPed, zone = zone,
        yaw = 0.0, pitch = 0.0, look = true, shake = nil,
        fov = (zone.fov or 40.0) + 12.0, fovTarget = zone.fov or 40.0,
        prevView = GetFollowPedCamViewMode(),
    }
    if cfg.forceFirstPerson then SetFollowPedCamViewMode(4) end

    local focus = focusPoint(rig)
    local eye = eyePoint(rig, focus)
    local rot = dirToRot(focus - eye)
    rig.cam = CreateCamWithParams('DEFAULT_SCRIPTED_CAMERA', eye.x, eye.y, eye.z, rot.x, 0.0, rot.z, rig.fov, false, 2)
    SetCamActive(rig.cam, true)
    RenderScriptCams(true, true, cfg.transition, true, true)

    local r = rig
    CreateThread(function()
        while rig == r do
            tick(r)
            Wait(0)
        end
    end)
    return true
end

function Cam.Stop()
    local r = rig
    if not r then return end
    rig = nil
    StopCamShaking(r.cam, true)
    RenderScriptCams(false, true, Config.Camera.transition, true, true)
    SetTimeout(Config.Camera.transition + 50, function()
        if DoesCamExist(r.cam) then DestroyCam(r.cam, false) end
    end)
    if Config.Camera.forceFirstPerson and r.prevView then SetFollowPedCamViewMode(r.prevView) end
    StopPadShake(0)
end

function Cam.Active() return rig ~= nil end

function Cam.Zoom(dir)
    if not rig then return end
    local z = Config.Camera.zoom
    rig.fovTarget = NZT.Clamp(rig.fovTarget + dir * z.step, z.min, z.max)
end

function Cam.Look(enabled)
    if rig then rig.look = enabled == true end
end

function Cam.Shake(level)
    if not rig then return end
    if rig.shake == level then return end
    rig.shake = level
    local cfg = Config.Camera.shake
    local amp = level == 'skin' and cfg.skin or (level == 'idle' and cfg.idle or 0.0)
    if amp > 0.0 then
        ShakeCam(rig.cam, cfg.type, amp)
    else
        StopCamShaking(rig.cam, true)
        StopPadShake(0)
    end
end
