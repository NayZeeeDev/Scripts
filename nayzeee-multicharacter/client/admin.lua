if not NAYZEEE_LOCK_OK then return end

--[[
    Admin panel (contract §17) + live bed editor (§17.1). Client side is UI glue only: the server re-checks the
    ACE on every `nzm:admin` call.
      nzm:client:admin (tabs?)      server -> open the NUI `admin` view (in game or over the lobby), NUI focus on.
                                    The previous focus is remembered and restored on close.
    NUI callbacks
      admin      { action, data }   -> lib.callback 'nzm:admin' (reply passed back verbatim)
      adminClose {}                 -> bed editor stopped, focus restored, NUI `admin { open = false }`
      adminBed   { op, ... }        -> bed editor ops (start | set | orbit | preview | auto | nearest | stop)
    Bed editor: a LOCAL bed prop 2.5 m in front of the admin, a local clone of the admin lying on it at the given /
    automatic lie point (Wake.LiePoint: the same math as the real wake-up), a static scripted orbit camera.
    The admin ped is hidden + frozen meanwhile. No per-frame thread: only short-lived preview threads that end
    with the op (sequence guard) or the editor.
]]

Admin = { open = false, prev = nil }

local W = Config.WakeUp or {}
local TABS = { 'dashboard', 'players', 'characters', 'slots', 'codes', 'beds', 'seasons', 'tools' }

local E = { active = false, seq = 0, dicts = {} }        -- bed editor state

-- ── helpers ──────────────────────────────────────────────────────────────
local function txt(key, fallback, ...)
    local s = NZ.T(key, ...)
    if s == key then
        if select('#', ...) > 0 then
            local ok, out = pcall(string.format, fallback, ...)
            return ok and out or fallback
        end
        return fallback
    end
    return s
end

local function fail(key, fallback, ...) return { ok = false, msg = txt(key, fallback, ...) } end

local function round(n, places)
    local m = 10 ^ (places or 3)
    return math.floor((n or 0.0) * m + 0.5) / m
end

local function normH(h) return ((h or 0.0) + 180.0) % 360.0 - 180.0 end
local function clamp(v, lo, hi) return math.min(math.max(v, lo), hi) end
local function t3(v) return { x = round(v.x), y = round(v.y), z = round(v.z) } end

local function cb(name, fn)
    RegisterNUICallback(name, function(data, reply)
        local ok, res = pcall(fn, type(data) == 'table' and data or {})
        if not ok then
            print(('^1[nzm] NUI %s failed: %s^0'):format(name, res))
            res = { ok = false, msg = NZ.T('t_error') }
        end
        if res == nil then res = { ok = false, msg = NZ.T('t_error') } end
        reply(res)
    end)
end

-- Model name / hash from the UI -> signed hash, display key (nil when malformed)
local function resolveModel(m)
    local hash, key
    if type(m) == 'number' then
        hash, key = math.tointeger(m), m
    elseif type(m) == 'string' then
        m = NZ.Trim(m)
        if m == '' or #m > 64 then return nil end
        if m:match('^%-?%d+$') then
            hash, key = math.tointeger(tonumber(m)), m
        elseif m:match('^[%w_]+$') then
            hash, key = joaat(m), m
        end
    end
    if not hash then return nil end
    hash = hash & 0xFFFFFFFF
    if hash > 0x7FFFFFFF then hash = hash - 0x100000000 end
    return hash, key
end

local function loadDict(dict)
    if not dict then return false end
    if E.dicts[dict] then return true end
    if not DoesAnimDictExist(dict) or not pcall(lib.requestAnimDict, dict, 3000) then return false end
    E.dicts[dict] = true
    return true
end

-- New preview action: cancels any running preview thread
local function bump()
    E.seq = E.seq + 1
    return E.seq
end

local function alive(my, ped)
    return E.active and E.seq == my and E.ped == ped and DoesEntityExist(ped)
end

-- Looping / one-shot anim with a few retries (fresh clones sometimes drop the first task)
local function play(ped, a, flag, my)
    if not a or not loadDict(a.dict) then return false end
    TaskPlayAnim(ped, a.dict, a.clip, 8.0, -8.0, -1, flag, 0.0, false, false, false)
    CreateThread(function()
        for _ = 1, 6 do
            Wait(150)
            if not alive(my, ped) or IsEntityPlayingAnim(ped, a.dict, a.clip, 3) then return end
            TaskPlayAnim(ped, a.dict, a.clip, 8.0, -8.0, -1, flag, 0.0, false, false, false)
        end
    end)
    return true
end

-- Preview ped back to its editor state: frozen, no collision, opaque
local function settle(ped)
    FreezeEntityPosition(ped, true)
    SetEntityCollision(ped, false, false)
    ResetEntityAlpha(ped)
end

local function entry() return { offset = E.offset, heading = E.heading } end

local function lieAt()
    local lie = Wake.LiePoint(E.bed, entry())
    SetEntityCoordsNoOffset(E.ped, lie.x, lie.y, lie.z, false, false, false)
    SetEntityHeading(E.ped, lie.w)
    return lie
end

local function showLie()
    local ped, my = E.ped, bump()
    ClearPedTasksImmediately(ped)
    settle(ped)
    lieAt()
    play(ped, W.lie, (W.lie and W.lie.flag) or 1, my)
    E.what = 'lie'
end

local function standSpot()
    local spot = Wake.StandSpot(Wake.BedInfo(E.bed, entry()))
    if spot then return spot end
    local c = GetEntityCoords(E.bed)
    return vec4(c.x, c.y, c.z + (Config.Scene.footHeight or 1.0), GetEntityHeading(E.bed))
end

local function placeStanding(ped, spot)
    ClearPedTasksImmediately(ped)
    settle(ped)
    SetEntityCoordsNoOffset(ped, spot.x, spot.y, spot.z, false, false, false)
    SetEntityHeading(ped, spot.w)
end

local function showStand()
    local ped, my = E.ped, bump()
    placeStanding(ped, standSpot())
    play(ped, W.standing, 1, my)                 -- looped so the pose stays readable while tuning
    E.what = 'stand'
end

-- getUp = 'blink': the ped fades out on the bed and back in standing beside it (stretch once)
local function showBlink()
    local ped, my = E.ped, bump()
    E.what = 'getup'
    local spot = standSpot()
    CreateThread(function()
        for a = 204, 0, -51 do
            if not alive(my, ped) then return end
            SetEntityAlpha(ped, a, false)
            Wait(40)
        end
        Wait(300)                                 -- the real wake-up keeps the lids shut ~450 ms
        if not alive(my, ped) then return end
        placeStanding(ped, spot)
        SetEntityAlpha(ped, 0, false)
        play(ped, W.standing, (W.standing and W.standing.flag) or 0, my)
        for a = 51, 255, 51 do
            Wait(40)
            if not alive(my, ped) then return end
            SetEntityAlpha(ped, a, false)
        end
        ResetEntityAlpha(ped)
    end)
end

-- getUp = 'anim': TaskPlayAnimAdvanced at the lie point (unfrozen + collision, like the real player ped)
local function showGetUpAnim()
    local g = W.getUpAnim
    if not g or not loadDict(g.dict) then return showBlink() end
    local ped, my = E.ped, bump()
    E.what = 'getup'
    ClearPedTasksImmediately(ped)
    ResetEntityAlpha(ped)
    local lie = lieAt()
    SetEntityCollision(ped, true, true)
    FreezeEntityPosition(ped, false)
    TaskPlayAnimAdvanced(ped, g.dict, g.clip, lie.x, lie.y, lie.z, 0.0, 0.0, lie.w, 8.0, 8.0, g.time or -1, g.flag or 0, 0.0, 0, 0)
    CreateThread(function()
        local deadline = GetGameTimer() + (g.time or 8500)
        while GetGameTimer() < deadline do
            if not alive(my, ped) then return end
            Wait(100)
        end
        if not alive(my, ped) then return end
        ClearPedTasks(ped)
        settle(ped)
        -- same check as the wake-up: the anim did not land on the floor -> standing spot
        local info = Wake.BedInfo(E.bed, entry())
        local c = GetEntityCoords(ped)
        local floor = U.Floor(c.x, c.y, c.z - (Config.Scene.footHeight or 1.0) + 0.3)
        if not floor or math.abs(floor - info.floorZ) > 0.4 then
            local spot = Wake.StandSpot(info)
            if spot then placeStanding(ped, spot) end
        end
    end)
end

-- ── camera ───────────────────────────────────────────────────────────────
-- yaw = degrees around the bed relative to its heading (0 = the bed's forward side), pitch above the horizon, zoom m
local function camUpdate()
    if not E.cam or not DoesCamExist(E.cam) or not DoesEntityExist(E.bed) then return end
    local c = E.centre
    local pr = math.rad(E.pitch)
    local f = NZ.Fwd(GetEntityHeading(E.bed) + E.yaw)
    local d = E.zoom * math.cos(pr)
    SetCamCoord(E.cam, c.x + f.x * d, c.y + f.y * d, c.z + E.zoom * math.sin(pr))
    PointCamAtCoord(E.cam, c.x, c.y, c.z)
    if not IsCamActive(E.cam) then SetCamActive(E.cam, true) end
    if not IsCamRendering(E.cam) then RenderScriptCams(true, false, 0, true, true) end
end

local function camState() return { yaw = round(E.yaw, 1), pitch = round(E.pitch, 1), zoom = round(E.zoom, 2) } end

-- ── editor lifecycle ─────────────────────────────────────────────────────
local function deleteEnt(ent)
    if ent and ent ~= 0 and DoesEntityExist(ent) then
        SetEntityAsMissionEntity(ent, true, true)
        DeleteEntity(ent)
    end
end

local function deleteProps()
    if E.ped then deleteEnt(E.ped) end
    if E.bed then
        Wake.ignore[E.bed] = nil
        deleteEnt(E.bed)
    end
    E.ped, E.bed = nil, nil
end

local function hideAdmin()
    local ped = PlayerPedId()
    E.saved = {
        lobby = Main.open == true,
        visible = IsEntityVisible(ped),
        frozen = IsEntityPositionFrozen and IsEntityPositionFrozen(ped) or false,
        invincible = GetPlayerInvincible(PlayerId()),
    }
    SetEntityVisible(ped, false, false)
    FreezeEntityPosition(ped, true)
    SetEntityInvincible(ped, true)
    SetPlayerInvincible(PlayerId(), true)
end

local function restoreAdmin()
    local s = E.saved
    E.saved = nil
    -- lobby: the parked ped stays hidden/frozen (and if the lobby closed meanwhile, the spawn flow already showed it)
    if not s or s.lobby or Main.open then return end
    local ped = PlayerPedId()
    SetEntityVisible(ped, s.visible ~= false, false)
    FreezeEntityPosition(ped, s.frozen == true)
    SetEntityInvincible(ped, s.invincible == true)
    SetPlayerInvincible(PlayerId(), s.invincible == true)
end

-- Exactly once; safe to call any time. restoreCam = false on resource stop (main.lua owns the lobby cams then).
function Admin.BedStop(restoreCam)
    E.gen = (E.gen or 0) + 1                      -- also cancels a start that is still loading its model
    if not E.active then return end
    E.active = false
    bump()                                        -- ends every preview thread
    deleteProps()
    if E.cam then
        if DoesCamExist(E.cam) then
            SetCamActive(E.cam, false)
            DestroyCam(E.cam, false)
        end
        E.cam = nil
    end
    local lobbyCam = false
    if restoreCam ~= false and Main.open and (Main.mode == 'lobby' or Main.mode == 'create') then
        lobbyCam = Cam.Mode(Main.camera, 0) == true
    end
    if not lobbyCam then RenderScriptCams(false, false, 0, true, true) end
    restoreAdmin()
    for dict in pairs(E.dicts) do RemoveAnimDict(dict) end
    E.dicts = {}
    if E.hash then SetModelAsNoLongerNeeded(E.hash) end
    E.hash, E.name, E.centre, E.dims, E.what, E.offset, E.heading = nil, nil, nil, nil, nil, nil, nil
end

local function autoReply()
    local off, h = Wake.AutoPlacement(E.hash)
    return { offset = t3(off), heading = round(normH(h), 1) }
end

local function bedStart(d)
    if Editor and Editor.active then return fail('adm_bed_busy', 'Leave the scene editor first') end
    if Wake.active then return fail('adm_bed_busy', 'Not now') end
    -- only where the camera + ped can be handed back: the world, or the lobby / creator when idle (not in flight)
    if Main.open and (Main.busy or (Main.mode ~= 'lobby' and Main.mode ~= 'create') or Scene.flying) then
        return fail('adm_bed_busy', 'Not now')
    end
    local hash, key = resolveModel(d.model)
    if not hash or not IsModelInCdimage(hash) or IsModelAVehicle(hash) then
        return fail('adm_bed_model', 'Unknown model: %s', tostring(d.model))
    end
    local gen = E.gen or 0
    if not U.Model(hash) then return fail('adm_bed_model', 'Unknown model: %s', tostring(d.model)) end
    -- stopped / panel closed while the model streamed in: don't start a preview nobody can leave
    if gen ~= (E.gen or 0) or not Admin.open then
        if not E.active or E.hash ~= hash then SetModelAsNoLongerNeeded(hash) end
        return fail('adm_bed_busy', 'Not now')
    end

    -- restart on another model: keep the hidden admin + camera, replace prop + preview ped
    local restart = E.active
    if restart then
        bump()
        deleteProps()
        if E.hash and E.hash ~= hash then SetModelAsNoLongerNeeded(E.hash) end
    end

    local ped = PlayerPedId()
    local pos, h = GetEntityCoords(ped), GetEntityHeading(ped)
    local fwd = NZ.Fwd(h)
    local x, y = pos.x + fwd.x * 2.5, pos.y + fwd.y * 2.5
    local floor = U.Floor(x, y, pos.z)
    local min = GetModelDimensions(hash)
    local z = (floor or (pos.z - (Config.Scene.footHeight or 1.0))) - min.z
    local bed = CreateObjectNoOffset(hash, x, y, z, false, false, false)
    if not bed or bed == 0 then
        SetModelAsNoLongerNeeded(hash)
        if restart then Admin.BedStop() end
        return fail('adm_bed_model', 'Unknown model: %s', tostring(d.model))
    end
    SetEntityHeading(bed, (h + 180.0) % 360.0)
    if floor then PlaceObjectOnGroundProperly(bed) end
    FreezeEntityPosition(bed, true)
    Wake.ignore[bed] = true

    local clone = ClonePed(ped, false, false, true)
    if not clone or clone == 0 then
        Wake.ignore[bed] = nil
        deleteEnt(bed)
        SetModelAsNoLongerNeeded(hash)
        if restart then Admin.BedStop() end
        return fail('t_error', 'Something went wrong. Try again.')
    end
    SetEntityVisible(clone, true, false)
    SetEntityInvincible(clone, true)
    SetEntityCanBeDamaged(clone, false)
    SetBlockingOfNonTemporaryEvents(clone, true)
    SetPedCanRagdoll(clone, false)
    SetPedConfigFlag(clone, 185, true)
    RemoveAllPedWeapons(clone, true)
    SetEntityNoCollisionEntity(clone, bed, false)
    settle(clone)

    E.active, E.bed, E.ped, E.hash, E.name = true, bed, clone, hash, key
    if not restart then hideAdmin() end

    local autoOff, autoH, size, mn, mx = Wake.AutoPlacement(hash)
    E.dims = size
    E.offset = Wake.ToVec3(d.offset) or autoOff
    E.heading = tonumber(d.heading) and normH(tonumber(d.heading)) or autoH
    E.centre = GetOffsetFromEntityInWorldCoords(bed, (mn.x + mx.x) * 0.5, (mn.y + mx.y) * 0.5, mn.z + size.z * 0.5)
    showLie()

    if not restart or not E.cam or not DoesCamExist(E.cam) then
        if Main.open then Cam.Stop() end            -- lobby drift / DoF threads must not fight the editor cam
        E.yaw, E.pitch = 135.0, 40.0
        E.cam = CreateCamWithParams('DEFAULT_SCRIPTED_CAMERA', E.centre.x, E.centre.y, E.centre.z + 2.0, 0.0, 0.0, 0.0, 50.0, false, 2)
        SetCamActive(E.cam, true)
        RenderScriptCams(true, false, 0, true, true)
    end
    E.zoom = clamp(math.max(size.x, size.y) * 1.1 + 1.6, 1.5, 8.0)
    camUpdate()

    return {
        ok = true, model = key, hash = U.Hash(hash),
        auto = { offset = t3(autoOff), heading = round(normH(autoH), 1) },
        offset = t3(E.offset), heading = round(normH(E.heading), 1),
        dims = t3(size), cam = camState(), getUp = W.getUp or 'blink',
    }
end

local function notRunning() return fail('adm_bed_off', 'The bed editor is not running') end

local OPS = {}

OPS.start = bedStart

OPS.set = function(d)
    if not E.active then return notRunning() end
    local off = Wake.ToVec3(d.offset)
    if off then E.offset = vec3(clamp(off.x, -10.0, 10.0), clamp(off.y, -10.0, 10.0), clamp(off.z, -5.0, 5.0)) end
    local h = tonumber(d.heading)
    if h then E.heading = normH(h) end
    if E.what == 'lie' then lieAt() else showLie() end
    return { ok = true, offset = t3(E.offset), heading = round(normH(E.heading), 1) }
end

OPS.orbit = function(d)
    if not E.active then return notRunning() end
    local yaw, pitch, zoom = tonumber(d.yaw), tonumber(d.pitch), tonumber(d.zoom)
    if yaw then E.yaw = yaw % 360.0 end
    if pitch then E.pitch = clamp(pitch, -10.0, 80.0) end
    if zoom then E.zoom = clamp(zoom, 1.5, 8.0) end
    camUpdate()
    local r = camState()
    r.ok = true
    return r
end

OPS.preview = function(d)
    if not E.active then return notRunning() end
    local what = d.what
    if what == 'getup' then
        if W.getUp == 'anim' then showGetUpAnim() else showBlink() end
    elseif what == 'stand' then
        showStand()
    else
        what = 'lie'
        showLie()
    end
    return { ok = true, what = what, getUp = W.getUp or 'blink' }
end

OPS.auto = function()
    if not E.active then return notRunning() end
    local off, h = Wake.AutoPlacement(E.hash)
    E.offset, E.heading = off, h
    showLie()
    local a = autoReply()
    return { ok = true, auto = a, offset = a.offset, heading = a.heading }
end

-- Nearest known bed prop to the admin's REAL position + the admin's placement relative to it (like /mc_bed)
OPS.nearest = function()
    local ped = PlayerPedId()
    local pos, h = GetEntityCoords(ped), GetEntityHeading(ped)
    local radius = math.min(W.searchRadius or 30.0, 10.0)
    local bed, def = Wake.FindBed(pos, radius)
    if not bed then return fail('adm_bed_none', 'No known bed prop within %.0f m', radius) end
    local model = GetEntityModel(bed)
    local l = GetOffsetFromEntityGivenWorldCoords(bed, pos.x, pos.y, pos.z)
    local name = def and def.name or Wake.ModelName(model)
    -- a model the server's saveBed accepts: the spawn name, else the unsigned hash as text
    if type(name) ~= 'string' or not name:match('^[%w_]+$') then name = tostring(U.Hash(model)) end
    return {
        ok = true, model = name, hash = U.Hash(model), label = def and def.label or nil,
        source = def and def.source or nil,
        offset = t3(l), heading = round(normH(h - GetEntityHeading(bed)), 1),
        distance = round(#(GetEntityCoords(bed) - pos), 2),
        current = def and { offset = def.offset and t3(def.offset) or nil, heading = def.heading } or nil,
    }
end

OPS.stop = function()
    Admin.BedStop()
    return { ok = true }
end

-- ── panel ────────────────────────────────────────────────────────────────
local function isFocused() return IsNuiFocused and IsNuiFocused() or false end
local function keepsInput() return IsNuiFocusKeepingInput and IsNuiFocusKeepingInput() or false end

function Admin.Open(tabs)
    if not Admin.open then
        Admin.prev = { focus = isFocused(), keep = keepsInput(), lobby = Main.open == true }
    end
    Admin.open = true
    U.Send('admin', {
        open = true,
        tabs = (type(tabs) == 'table' and #tabs > 0) and tabs or TABS,
        lobby = Main.open == true,
        bed = { getUp = W.getUp or 'blink', mattress = W.mattress, searchRadius = W.searchRadius },
    })
    SetNuiFocus(true, true)
    if keepsInput() then SetNuiFocusKeepInput(false) end
end

function Admin.Close()
    Admin.BedStop()
    if Admin.open then
        Admin.open = false
        local p = Admin.prev or {}
        local focus = p.focus == true
        if p.lobby and not Main.open then focus = false end          -- the lobby closed meanwhile
        if not p.lobby and Main.open then focus = true end           -- relogged into the lobby meanwhile
        SetNuiFocus(focus, focus)
        if p.keep then SetNuiFocusKeepInput(true) end
        Admin.prev = nil
    end
    U.Send('admin', { open = false })
end

RegisterNetEvent('nzm:client:admin', function(tabs)
    if Config.Admin and Config.Admin.enabled == false then return end
    Admin.Open(tabs)
end)

cb('admin', function(d)
    if not Admin.open then return fail('t_error', 'Something went wrong. Try again.') end
    if type(d.action) ~= 'string' or d.action == '' then return fail('t_error', 'Something went wrong. Try again.') end
    local ok, r = pcall(lib.callback.await, 'nzm:admin', false, d.action, d.data)
    if not ok then
        print(('^1[nzm] admin %s failed: %s^0'):format(d.action, r))
        return fail('t_error', 'Something went wrong. Try again.')
    end
    if r == nil then return fail('t_error', 'Something went wrong. Try again.') end
    return r
end)

cb('adminClose', function()
    Admin.Close()
    return { ok = true }
end)

cb('adminBed', function(d)
    local fn = OPS[d.op]
    if not fn then return fail('t_error', 'Something went wrong. Try again.') end
    if d.op ~= 'stop' and not Admin.open then return fail('t_error', 'Something went wrong. Try again.') end
    local ok, r = pcall(fn, d)
    if not ok then
        print(('^1[nzm] adminBed %s failed: %s^0'):format(tostring(d.op), r))
        if d.op == 'start' then pcall(Admin.BedStop) end
        return fail('t_error', 'Something went wrong. Try again.')
    end
    return r
end)

AddEventHandler('onResourceStop', function(res)
    if res ~= NZ.Resource then return end
    if E.active then pcall(Admin.BedStop, false) end
    if Admin.open then
        Admin.open = false
        if not Main.open then SetNuiFocus(false, false) end
    end
end)
