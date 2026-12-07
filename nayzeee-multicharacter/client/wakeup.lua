if not NAYZEEE_LOCK_OK then return end

--[[
    "Wake up at home" (contract §13). Wake.Play(house) runs right after the housing script moved the player
    inside and blocks until the player stands with controls back. It owns the fade-in.
      bed       house.bed (server vec4, ped root) > nearest Config.WakeUp.bedProps prop within searchRadius
                (GetGamePool('CObject') + GetClosestObjectOfType per model) > none = standing wake-up
      lie point entry.offset (bed-local, ped root) or automatic from GetModelDimensions: footprint centre,
                z = bed z + min.z + mattress + Config.Scene.footHeight; heading = bed + entry.heading or the long axis
      sequence  black -> first person -> frozen on the bed playing `lie` -> blur -> NUI lids closed -> game fades
                in behind the lids -> lids open (2.6 s) + blur clears -> look around -> get up ('blink' | 'anim')
                -> stretch -> NUI done. Controls are disabled meanwhile (thread ends with the wake-up);
                any key skips after 1.5 s when skippable.
    NUI: wake { phase = 'closed' | 'open' | 'blink' | 'done', ms }
    Bed list = Config.WakeUp.bedProps merged with GlobalState.nzmBeds (DB wins), re-read on every lookup.
    Shared with the admin tools (editor.lua /mc_bed, admin.lua bed editor): Wake.Models, Wake.Entry, Wake.FindBed,
    Wake.ModelName, Wake.AutoPlacement, Wake.LiePoint, Wake.BedInfo, Wake.StandSpot.
]]

Wake = { active = false, token = 0 }

local W = Config.WakeUp or {}
-- Keys that skip (keyboard + mouse + pad): enter, space, mouse buttons, WASD, Q/E, shift, ESC / backspace, frontend
local SKIP_KEYS = { 18, 21, 22, 24, 25, 32, 33, 34, 35, 38, 44, 176, 177, 191, 194, 200, 201, 202, 322 }

-- ── bed models ───────────────────────────────────────────────────────────
-- Bed list = Config.WakeUp.bedProps merged with GlobalState.nzmBeds (admin panel, DB entries win).
-- Rebuilt on every lookup (GlobalState is read fresh: an admin save applies to the next wake-up).
local models, byHash = {}, {}
Wake.ignore = {}                 -- [entity] = true: never picked by FindBed (the admin bed editor's local prop)

local function keyHash(key)
    if type(key) == 'number' then return math.tointeger(key) end
    if type(key) ~= 'string' or key == '' then return nil end
    if key:match('^%-?%d+$') then return math.tointeger(tonumber(key)) end
    return joaat(key)
end

-- {x,y,z} | {x=,y=,z=} | vector3 -> vec3 (nil when incomplete)
local function toVec3(o)
    local t = type(o)
    if t ~= 'table' and t ~= 'vector3' and t ~= 'vector4' then return nil end
    local x, y, z = tonumber(o.x or o[1]), tonumber(o.y or o[2]), tonumber(o.z or o[3])
    if not x or not y or not z then return nil end
    return vec3(x + 0.0, y + 0.0, z + 0.0)
end
Wake.ToVec3 = toVec3

local function addModel(key, entry, source)
    local hash = keyHash(key)
    if not hash then return end
    local e = type(entry) == 'table' and entry or {}
    local m = { hash = hash, name = key, offset = toVec3(e.offset), heading = tonumber(e.heading),
        label = e.label, source = source }
    local h = U.Hash(hash)
    if not byHash[h] then models[#models + 1] = m
    else
        for i, o in ipairs(models) do if U.Hash(o.hash) == h then models[i] = m break end end
    end
    byHash[h] = m
end

local function buildModels()
    models, byHash = {}, {}
    for key, entry in pairs(W.bedProps or {}) do addModel(key, entry, 'config') end
    local db = GlobalState.nzmBeds
    if type(db) == 'table' then
        for key, entry in pairs(db) do addModel(key, entry, 'custom') end
    end
    return models, byHash
end

-- Merged bed list (fresh): array of { hash, name, offset = vec3|nil, heading|nil, label, source }, map by hash
function Wake.Models() return buildModels() end

-- Bed entry for a model name / hash (merged list), nil when unknown
function Wake.Entry(model)
    buildModels()
    local h = keyHash(model)
    return h and byHash[U.Hash(h)] or nil
end

-- Config / DB key (model name) of a bed model hash, nil when it is not a known bed
function Wake.ModelName(hash)
    buildModels()
    local m = byHash[U.Hash(hash)]
    return m and m.name or nil
end

-- Nearest bed prop around origin -> entity, bed entry ({ hash, name, offset, heading })
function Wake.FindBed(origin, radius)
    buildModels()
    if #models == 0 then return nil end
    local o = origin or GetEntityCoords(PlayerPedId())
    o = vec3(o.x, o.y, o.z)
    radius = (radius or W.searchRadius or 30.0) + 0.0
    local best, bestDef, bestD
    local function consider(obj, def)
        if not obj or obj == 0 or Wake.ignore[obj] or not DoesEntityExist(obj) then return end
        local d = #(GetEntityCoords(obj) - o)
        if d <= radius and (not bestD or d < bestD) then best, bestDef, bestD = obj, def, d end
    end
    -- furniture / shell props spawned by scripts
    for _, obj in ipairs(GetGamePool('CObject')) do
        local def = byHash[U.Hash(GetEntityModel(obj))]
        if def then consider(obj, def) end
    end
    -- map / interior beds
    for _, m in ipairs(models) do
        consider(GetClosestObjectOfType(o.x, o.y, o.z, radius, m.hash, false, false, false), m)
    end
    return best, bestDef
end

-- ── geometry ─────────────────────────────────────────────────────────────
-- Automatic placement from the model's dimensions (bed-local, ped root): footprint centre,
-- z = min.z + mattress + footHeight; heading (relative to the bed) along the long axis.
-- -> offset vec3, heading, size vec3, min, max
function Wake.AutoPlacement(model)
    local min, max = GetModelDimensions(model)
    local sx, sy = max.x - min.x, max.y - min.y
    local longY = sy >= sx                                -- the body lies along the long side
    local off = vec3((min.x + max.x) * 0.5, (min.y + max.y) * 0.5, min.z + (W.mattress or 0.6) + (Config.Scene.footHeight or 1.0))
    return off, (longY and 0.0 or 90.0), vec3(sx, sy, max.z - min.z), min, max
end

-- Lie point on a bed entity. entry = { offset = vec3 (bed-local right/forward/up) | nil, heading = rel | nil };
-- nil fields are automatic. -> world vec4 (ped root + heading), local offset used, relative heading used
function Wake.LiePoint(bed, entry)
    local autoOff, autoH = Wake.AutoPlacement(GetEntityModel(bed))
    local off = (entry and toVec3(entry.offset)) or autoOff
    local rel = (entry and tonumber(entry.heading)) or autoH
    local p = GetOffsetFromEntityInWorldCoords(bed, off.x, off.y, off.z)
    return vec4(p.x, p.y, p.z, (GetEntityHeading(bed) + rel) % 360.0), off, rel
end

-- info = { lie = vec4 (ped root), centre = vec3 (footprint centre on the floor), floorZ, across (unit), half, entity }
function Wake.BedInfo(bed, def)
    local min, max = GetModelDimensions(GetEntityModel(bed))
    local pos, bh = GetEntityCoords(bed), GetEntityHeading(bed)
    local centre = GetOffsetFromEntityInWorldCoords(bed, (min.x + max.x) * 0.5, (min.y + max.y) * 0.5, 0.0)
    local sx, sy = max.x - min.x, max.y - min.y
    local longY = sy >= sx
    local floorZ = pos.z + min.z
    local lie = Wake.LiePoint(bed, def)
    return {
        lie = lie,
        centre = vec3(centre.x, centre.y, floorZ), floorZ = floorZ,
        across = longY and NZ.Right(bh) or NZ.Fwd(bh), half = (longY and sx or sy) * 0.5,
        entity = bed,
    }
end
local bedInfo = Wake.BedInfo

-- Server-provided bed vec4 (ped root): no entity, sides are perpendicular to the lie heading
local function pointInfo(b)
    local h = (b.w or 0.0) + 0.0
    local floorZ = b.z - (Config.Scene.footHeight or 1.0) - (W.mattress or 0.6)
    return { lie = vec4(b.x, b.y, b.z, h), centre = vec3(b.x, b.y, floorZ), floorZ = floorZ, across = NZ.Right(h), half = 0.8 }
end

-- Horizontal free distance from (x, y, z) along dir (world + objects, the bed itself ignored)
local function freeLen(x, y, z, dir, maxd, ignore)
    local h = StartExpensiveSynchronousShapeTestLosProbe(x, y, z, x + dir.x * maxd, y + dir.y * maxd, z, 1 | 16, ignore or 0, 7)
    local _, hit, at = GetShapeTestResult(h)
    if hit == 1 or hit == true then
        local dx, dy = at.x - x, at.y - y
        return math.sqrt(dx * dx + dy * dy)
    end
    return maxd
end

-- Standing spot beside the bed: the side with more free floor, ground-snapped, facing away from the bed
function Wake.StandSpot(info)
    local foot = Config.Scene.footHeight or 1.0
    local best, bestScore
    for _, sgn in ipairs({ 1.0, -1.0 }) do
        local dir = vec3(info.across.x * sgn, info.across.y * sgn, 0.0)
        local ex, ey = info.centre.x + dir.x * (info.half + 0.05), info.centre.y + dir.y * (info.half + 0.05)
        local free = math.min(freeLen(ex, ey, info.floorZ + 0.35, dir, 1.6, info.entity),
                              freeLen(ex, ey, info.floorZ + 1.1, dir, 1.6, info.entity))
        local step = math.max(0.3, math.min(0.55, free - 0.3))
        local px, py = ex + dir.x * step, ey + dir.y * step
        local floor = U.Floor(px, py, info.floorZ + 0.2)
        local ok = floor ~= nil and math.abs(floor - info.floorZ) < 0.6
        local score = (ok and 10.0 or 0.0) + free
        if not bestScore or score > bestScore then
            bestScore = score
            local root = (ok and floor or info.floorZ) + foot
            best = vec4(px, py, root, NZ.HeadingTo(vec3(ex, ey, 0.0), vec3(px, py, 0.0)))
        end
    end
    return best
end

-- ── helpers ──────────────────────────────────────────────────────────────
local function sound(name, set)
    if W.sounds and not Settings.Get('muted') then PlaySoundFrontend(-1, name, set, true) end
end

local function loadDict(st, dict)
    if not dict then return false end
    if st.dicts[dict] then return true end
    if not DoesAnimDictExist(dict) or not pcall(lib.requestAnimDict, dict, 3000) then return false end
    st.dicts[dict] = true
    return true
end

-- Waits ms; false as soon as the player skipped
local function hold(st, ms)
    local deadline = GetGameTimer() + (ms or 0)
    while GetGameTimer() < deadline do
        if st.skip then return false end
        Wait(50)
    end
    return not st.skip
end

-- Off the bed onto the standing spot (or just unfrozen where the player is)
local function stand(st)
    local ped = PlayerPedId()
    ClearPedTasksImmediately(ped)
    local s = st.stand
    if s then
        SetEntityCoordsNoOffset(ped, s.x, s.y, s.z, false, false, false)
        SetEntityHeading(ped, s.w)
    end
    FreezeEntityPosition(ped, false)
    st.lying = false
    SetGameplayCamRelativeHeading(0.0)
end

local function stretch(st)
    local s = W.standing
    if not s or not loadDict(st, s.dict) then return end
    local ped = PlayerPedId()
    TaskPlayAnim(ped, s.dict, s.clip, 4.0, -4.0, s.time or -1, s.flag or 0, 0.0, false, false, false)
    hold(st, s.time or 4200)
    if IsEntityPlayingAnim(ped, s.dict, s.clip, 3) then StopAnimTask(ped, s.dict, s.clip, 2.0) end
end

-- Controls off every frame + skip keys + the scripted look-around. Ends with the wake-up (token).
local function controls(st)
    local my = st.token
    CreateThread(function()
        local t0 = GetGameTimer()
        local guard = t0 + 60000
        local skippable = W.skippable ~= false
        while Wake.token == my and GetGameTimer() < guard do
            DisableAllControlActions(0)
            DisableAllControlActions(1)
            DisableAllControlActions(2)
            EnableControlAction(0, 249, true)            -- push to talk
            SetPauseMenuActive(false)
            local now = GetGameTimer()
            if skippable and not st.skip and now - t0 > 1500 then
                for i = 1, #SKIP_KEYS do
                    if IsDisabledControlJustPressed(0, SKIP_KEYS[i]) then st.skip = true break end
                end
            end
            if st.lookStart then
                local t = (now - st.lookStart) / st.lookMs
                if t <= 1.0 then
                    -- one slow glance to one side and back across: sin over a full period
                    SetGameplayCamRelativeHeading(math.sin(t * 2.0 * math.pi) * 28.0)
                end
            end
            Wait(0)
        end
    end)
end

-- ── sequence ─────────────────────────────────────────────────────────────
local function run(house, st)
    local ped = PlayerPedId()
    U.Send('wake', { phase = 'closed' })
    if not IsScreenFadedOut() then DoScreenFadeOut(0) end

    local info
    local b = house.bed
    if type(b) == 'table' or type(b) == 'vector4' or type(b) == 'vector3' then
        if b.x then info = pointInfo(b) end
    end
    if not info then
        local bed, def = Wake.FindBed(GetEntityCoords(ped), W.searchRadius)
        if bed then info = bedInfo(bed, def) end
    end
    st.stand = info and Wake.StandSpot(info) or nil

    if W.firstPerson ~= false then
        st.view = GetFollowPedCamViewMode()
        Wake.view = st.view                         -- for onResourceStop
        SetFollowPedCamViewMode(4)
    end

    ClearPedTasksImmediately(ped)
    if info then
        local lie = info.lie
        SetEntityCoordsNoOffset(ped, lie.x, lie.y, lie.z, false, false, false)
        SetEntityHeading(ped, lie.w)
        FreezeEntityPosition(ped, true)
        st.lying = true
        local a = W.lie
        if a and loadDict(st, a.dict) then
            TaskPlayAnim(ped, a.dict, a.clip, 8.0, -8.0, -1, a.flag or 1, 0.0, false, false, false)
            local deadline = GetGameTimer() + 600
            while not IsEntityPlayingAnim(ped, a.dict, a.clip, 3) and GetGameTimer() < deadline do Wait(50) end
            if not IsEntityPlayingAnim(ped, a.dict, a.clip, 3) then
                TaskPlayAnim(ped, a.dict, a.clip, 8.0, -8.0, -1, a.flag or 1, 0.0, false, false, false)
            end
        end
    else
        FreezeEntityPosition(ped, true)                  -- standing wake-up on the spot
    end
    SetGameplayCamRelativeHeading(0.0)
    SetGameplayCamRelativePitch(0.0, 1.0)

    if W.blur ~= false then
        TriggerScreenblurFadeIn(0)
        st.blur = true
    end
    controls(st)

    -- the game fades in behind closed lids
    U.Send('wake', { phase = 'closed' })
    Wait(150)
    DoScreenFadeIn(0)
    if not hold(st, 700) then return end

    -- eyes open: two slow blinks while the blur clears
    sound('FocusIn', 'HintCamSounds')
    U.Send('wake', { phase = 'open', ms = 2600 })
    if st.blur then TriggerScreenblurFadeOut(2600) end
    if not hold(st, 2600) then return end

    if not info then
        FreezeEntityPosition(ped, false)
        stretch(st)
        return
    end

    -- look around
    st.lookStart, st.lookMs = GetGameTimer(), 2000
    local looked = hold(st, 2000)
    st.lookStart = nil
    SetGameplayCamRelativeHeading(0.0)
    if not looked then return end

    -- get up
    local g = W.getUpAnim
    if W.getUp == 'anim' and g and loadDict(st, g.dict) then
        local lie = info.lie
        sound('FocusOut', 'HintCamSounds')
        FreezeEntityPosition(ped, false)
        st.lying = false
        st.animating = true
        -- TaskPlayAnimAdvanced(ped, dict, clip, x, y, z, rx, ry, rz, blendIn, blendOut, duration, flag, animTime, p14, p15)
        TaskPlayAnimAdvanced(ped, g.dict, g.clip, lie.x, lie.y, lie.z, 0.0, 0.0, lie.w, 8.0, 8.0, g.time or -1, g.flag or 0, 0.0, 0, 0)
        if not hold(st, g.time or 8500) then return end
        st.animating = false
        ClearPedTasks(ped)
        -- the anim didn't land the ped on the floor (bed geometry differs): fall back to the standing spot
        local c = GetEntityCoords(ped)
        local floor = U.Floor(c.x, c.y, c.z - (Config.Scene.footHeight or 1.0) + 0.3)
        if not floor or math.abs(floor - info.floorZ) > 0.4 then stand(st) end
        return
    end

    U.Send('wake', { phase = 'blink' })
    sound('FocusOut', 'HintCamSounds')
    Wait(450)
    stand(st)
    U.Send('wake', { phase = 'open', ms = 900 })
    stretch(st)
end

local function finish(st)
    Wake.active = false
    Wake.token = Wake.token + 1                           -- ends the controls thread
    local ped = PlayerPedId()
    if st.lying or (st.skip and (st.animating or st.stand)) then
        stand(st)
    elseif st.skip then
        ClearPedTasksImmediately(ped)
    end
    FreezeEntityPosition(ped, false)
    SetGameplayCamRelativeHeading(0.0)
    if st.view then SetFollowPedCamViewMode(st.view) end
    Wake.view = nil
    if st.blur then TriggerScreenblurFadeOut(st.skip and 250 or 0) end
    U.Send('wake', { phase = 'done' })
    if IsScreenFadedOut() or IsScreenFadingOut() then DoScreenFadeIn(400) end
    for dict in pairs(st.dicts) do RemoveAnimDict(dict) end
    st.dicts = {}
end

-- Blocking. Safe with nil / partial house data (standing wake-up where the player is).
function Wake.Play(house)
    if Wake.active then return false end
    house = type(house) == 'table' and house or {}
    Wake.token = Wake.token + 1
    Wake.active = true
    local st = { token = Wake.token, dicts = {} }
    local ok, err = pcall(run, house, st)
    if not ok then print(('^1[nzm] wake-up failed: %s^0'):format(err)) end
    local ok2, err2 = pcall(finish, st)
    if not ok2 then
        Wake.active = false
        Wake.token = Wake.token + 1
        U.Send('wake', { phase = 'done' })
        FreezeEntityPosition(PlayerPedId(), false)
        if IsScreenFadedOut() then DoScreenFadeIn(400) end
        print(('^1[nzm] wake-up cleanup failed: %s^0'):format(err2))
    end
    return ok
end

AddEventHandler('onResourceStop', function(res)
    if res ~= NZ.Resource or not Wake.active then return end
    Wake.active = false
    Wake.token = Wake.token + 1
    TriggerScreenblurFadeOut(0)
    FreezeEntityPosition(PlayerPedId(), false)
    ClearPedTasks(PlayerPedId())
    if Wake.view then SetFollowPedCamViewMode(Wake.view) Wake.view = nil end
    SetGameplayCamRelativeHeading(0.0)
    DoScreenFadeIn(0)
end)
