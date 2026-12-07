if not NAYZEEE_LOCK_OK then return end

--[[
    Photo mode (CONTRACT §24). Free camera around the lobby scene with the UI hidden.
      WASD move · Q/E down/up · mouse look · scroll zoom · Shift fast
      F filter · R depth of field · ↑/↓ focus distance · Z/X pose · C mood · H hide hints
      Space / Enter take photo (screenshot-basic) · Backspace / Esc leave
    A taken photo opens a preview: save it to the in-game gallery (KVP, last N) or post it to Discord.
]]

Photo = { active = false, preview = false }

local KVP = 'nzm_photos'

local function cfg() return Config.Photo or {} end

local function canShoot() return GetResourceState('screenshot-basic') == 'started' end

local S = {}         -- live state: cam, pos, rot, fov, dof, focus, filter, pose, hud

function Photo.Available()
    return cfg().enabled ~= false and Main.open and Main.mode == 'lobby' and not Main.busy
        and Scene.loaded and not (Scene.theme and Scene.theme.flight) and not Photo.active
end

local function filters() return cfg().filters or {} end

local function state()
    local f = filters()[S.filter or 1]
    local pose = S.pose and Config.Poses[S.pose]
    return {
        on = true, hud = S.hud ~= false, fov = math.floor(S.fov + 0.5), dof = S.dof == true,
        focus = math.floor((S.focus or 0) * 10 + 0.5) / 10,
        filter = f and (f.label or f.id) or '—', pose = pose and pose.label or nil,
        mood = Lights.moodId, canShoot = canShoot(), preview = Photo.preview,
    }
end

local function push() U.Send('photo', state()) end

local function applyFilter()
    local f = filters()[S.filter or 1]
    ClearExtraTimecycleModifier()
    if f and f.modifier then
        SetExtraTimecycleModifier(f.modifier)
        SetExtraTimecycleModifierStrength((f.strength or 1.0) + 0.0)
    end
end

local function applyDof()
    if not S.cam then return end
    if S.dof then
        SetCamUseShallowDofMode(S.cam, true)
        SetCamNearDof(S.cam, math.max(0.05, S.focus - (cfg().dofNear or 0.6)) + 0.0)
        SetCamFarDof(S.cam, (S.focus + (cfg().dofFar or 1.8)) + 0.0)
        SetCamDofStrength(S.cam, 1.0)
    else
        SetCamUseShallowDofMode(S.cam, false)
        SetCamDofStrength(S.cam, 0.0)
    end
end

local function mainPed() return Actors.list[1] and Actors.list[1].ped end

local function nextPose(dir)
    local list = Config.Poses
    if #list == 0 then return end
    S.pose = (((S.pose or 0) - 1 + dir) % #list) + 1
    Actors.Preview(1, 'pose', list[S.pose].id)
end

local function nextMood()
    local ids = {}
    for _, id in ipairs((Scene.theme and Scene.theme.moods) or {}) do ids[#ids + 1] = id end
    if #ids == 0 then for _, m in ipairs(Config.Moods) do ids[#ids + 1] = m.id end end
    if #ids == 0 then return end
    local i = 0
    for n, id in ipairs(ids) do if id == Lights.moodId then i = n end end
    Lights.SetMood(ids[(i % #ids) + 1])
end

-- ── gallery (KVP, newest first) ──────────────────────────────────────────
function Photo.Gallery()
    local raw = GetResourceKvpString(KVP)
    local list = raw and NZ.Decode(raw)
    return type(list) == 'table' and list or {}
end

function Photo.Save(thumb, meta)
    if type(thumb) ~= 'string' or not thumb:match('^data:image/') or #thumb > 400000 then return false end
    local list = Photo.Gallery()
    table.insert(list, 1, { img = thumb, at = GetCloudTimeAsInt(), name = meta and meta.name, theme = Scene.id })
    local max = math.max(1, tonumber(cfg().gallery) or 8)
    while #list > max do table.remove(list) end
    SetResourceKvp(KVP, json.encode(list))
    return true
end

function Photo.Delete(i)
    local list = Photo.Gallery()
    i = tonumber(i)
    if not i or not list[i] then return false end
    table.remove(list, i)
    SetResourceKvp(KVP, json.encode(list))
    return true
end

-- ── capture ──────────────────────────────────────────────────────────────
local function capture()
    if not canShoot() or Photo.preview or S.shooting then return end
    S.shooting = true
    U.Send('photo', { on = true, hud = false, shooting = true })
    Wait(120)                                       -- let the NUI drop its hints before the frame is grabbed
    local p = promise.new()
    local ok = pcall(function()
        exports['screenshot-basic']:requestScreenshot({ encoding = 'jpg', quality = (cfg().quality or 0.9) + 0.0 }, function(data)
            p:resolve(data)
        end)
    end)
    if not ok then p:resolve(nil) end
    SetTimeout(8000, function() p:resolve(nil) end)
    local img = Citizen.Await(p)
    S.shooting = false
    if type(img) ~= 'string' or img == '' then
        push()
        return U.Send('toast', { type = 'error', text = NZ.T('t_photo_failed') })
    end
    PlaySoundFrontend(-1, 'Camera_Shoot', 'Phone_Soundset_Franklin', true)
    Photo.preview = true
    SetNuiFocus(true, true)
    local c = Main.bySlot[Main.selected]
    U.Send('photoShot', { img = img, name = c and c.name, discord = cfg().discord ~= false })
    push()
end

-- Post the photo to the server's Discord channel (server holds the webhook)
function Photo.Discord(img)
    if cfg().discord == false or type(img) ~= 'string' or not img:match('^data:image/jpe?g;base64,') then return false end
    if #img > (cfg().maxBytes or 3000000) then return false end
    TriggerLatentServerEvent('nzm:server:photo', 250000, img)
    return true
end

RegisterNetEvent('nzm:client:photoPosted', function(ok, msg)
    U.Send('photoPosted', { ok = ok == true, msg = msg })
end)

-- Back to the free cam after the preview
function Photo.Resume()
    if not Photo.active then return end
    Photo.preview = false
    SetNuiFocus(false, false)
    push()
end

-- ── main loop ────────────────────────────────────────────────────────────
local function clampPos(p)
    local m = Scene.main
    local r = cfg().radius or 12.0
    local d = vec3(p.x - m.x, p.y - m.y, 0.0)
    local len = #d
    if len > r then p = vec3(m.x + d.x / len * r, m.y + d.y / len * r, p.z) end
    local floor = m.z - (Config.Scene.footHeight or 1.0)
    local z = math.min(math.max(p.z, floor + 0.15), floor + (cfg().height or 8.0))
    return vec3(p.x, p.y, z)
end

local function loop()
    local base = cfg().speed or 2.2
    while Photo.active do
        if not Main.open then Photo.Stop(true) break end
        local dt = GetFrameTime()
        DisableAllControlActions(0)
        EnableControlAction(0, 249, true)          -- push to talk
        if S.dof then SetUseHiDof() end
        if not Photo.preview and not S.shooting then
            -- look
            local lx, ly = GetDisabledControlNormal(0, 1), GetDisabledControlNormal(0, 2)
            local sens = (cfg().sensitivity or 8.0) * (S.fov / 50.0)
            S.rot = vec3(math.min(math.max(S.rot.x - ly * sens, -85.0), 85.0), 0.0, S.rot.z - lx * sens)
            -- move (camera-relative)
            local spd = base * dt * (IsDisabledControlPressed(0, 21) and 3.0 or 1.0)
            local rz, rx = math.rad(S.rot.z), math.rad(S.rot.x)
            local fwd = vec3(-math.sin(rz) * math.cos(rx), math.cos(rz) * math.cos(rx), math.sin(rx))
            local right = vec3(math.cos(rz), math.sin(rz), 0.0)
            local mv = vec3(0.0, 0.0, 0.0)
            if IsDisabledControlPressed(0, 32) then mv = mv + fwd end
            if IsDisabledControlPressed(0, 33) then mv = mv - fwd end
            if IsDisabledControlPressed(0, 35) then mv = mv + right end
            if IsDisabledControlPressed(0, 34) then mv = mv - right end
            if IsDisabledControlPressed(0, 38) then mv = mv + vec3(0.0, 0.0, 1.0) end
            if IsDisabledControlPressed(0, 44) then mv = mv - vec3(0.0, 0.0, 1.0) end
            if #mv > 0.001 then S.pos = clampPos(S.pos + mv * spd) end
            -- zoom
            local changed = false
            if IsDisabledControlJustPressed(0, 241) then S.fov = math.max(10.0, S.fov - 3.0) changed = true end
            if IsDisabledControlJustPressed(0, 242) then S.fov = math.min(90.0, S.fov + 3.0) changed = true end
            -- focus distance
            if IsDisabledControlPressed(0, 172) then S.focus = math.min(30.0, S.focus + dt * 3.0) applyDof() changed = true end
            if IsDisabledControlPressed(0, 173) then S.focus = math.max(0.3, S.focus - dt * 3.0) applyDof() changed = true end
            SetCamCoord(S.cam, S.pos.x, S.pos.y, S.pos.z)
            SetCamRot(S.cam, S.rot.x, S.rot.y, S.rot.z, 2)
            SetCamFov(S.cam, S.fov + 0.0)
            -- toggles
            if IsDisabledControlJustPressed(0, 23) then S.filter = (S.filter % math.max(1, #filters())) + 1 applyFilter() changed = true end
            if IsDisabledControlJustPressed(0, 45) then
                S.dof = not S.dof
                local ped = mainPed()
                if S.dof and ped then S.focus = #(GetEntityCoords(ped) - S.pos) end
                applyDof() changed = true
            end
            if IsDisabledControlJustPressed(0, 74) then S.hud = not S.hud changed = true end
            if IsDisabledControlJustPressed(0, 20) then nextPose(-1) changed = true end
            if IsDisabledControlJustPressed(0, 73) then nextPose(1) changed = true end
            if IsDisabledControlJustPressed(0, 26) then nextMood() changed = true end
            if IsDisabledControlJustPressed(0, 22) or IsDisabledControlJustPressed(0, 191) then CreateThread(capture) end
            if IsDisabledControlJustPressed(0, 177) or IsDisabledControlJustPressed(0, 200) or IsDisabledControlJustPressed(0, 202) then
                CreateThread(Photo.Stop)
            end
            if changed then
                local now = GetGameTimer()
                if not S.pushAt or now - S.pushAt > 120 then S.pushAt = now push() end
            end
        end
        Wait(0)
    end
end

function Photo.Start()
    if not Photo.Available() then return false end
    Photo.active, Photo.preview = true, false
    Main.mode = 'photo'
    -- stop the lobby camera's drift and take over from wherever it is
    Cam.seq = Cam.seq + 1
    Cam.driftOn = false
    local from = GetRenderingCam()
    local pos = (from ~= -1 and from ~= 0) and GetCamCoord(from) or GetFinalRenderedCamCoord()
    local rot = (from ~= -1 and from ~= 0) and GetCamRot(from, 2) or GetFinalRenderedCamRot(2)
    local fov = (from ~= -1 and from ~= 0) and GetCamFov(from) or 50.0
    S = { pos = clampPos(pos), rot = vec3(rot.x, 0.0, rot.z), fov = fov, dof = false, focus = 3.0, filter = 1, hud = true }
    S.cam = CreateCamWithParams('DEFAULT_SCRIPTED_CAMERA', S.pos.x, S.pos.y, S.pos.z, S.rot.x, 0.0, S.rot.z, S.fov, true, 2)
    SetCamActive(S.cam, true)
    RenderScriptCams(true, false, 0, true, true)
    SetNuiFocus(false, false)
    applyFilter()
    push()
    CreateThread(loop)
    return true
end

-- quiet = lobby closing (no camera restore / focus juggling)
function Photo.Stop(quiet)
    if not Photo.active then return end
    Photo.active, Photo.preview = false, false
    ClearExtraTimecycleModifier()
    if S.cam and DoesCamExist(S.cam) then
        SetCamActive(S.cam, false)
        DestroyCam(S.cam, false)
    end
    S.cam = nil
    if Actors.preview.pose ~= nil then Actors.Preview(1, 'pose', nil) end
    U.Send('photo', { on = false })
    if quiet then return end
    if Main.mode == 'photo' then Main.mode = 'lobby' end
    -- the mood picked with C stays as a preview of the saved mood: restore the saved one
    local c = Main.bySlot[Main.selected]
    if c then Lights.SetMood(Main.MoodFor(c, Scene.id)) end
    Cam.Mode(Main.camera, 0)
    SetNuiFocus(true, true)
    Main.SendData()
end
