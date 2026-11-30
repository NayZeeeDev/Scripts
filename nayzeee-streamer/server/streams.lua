-- Stream lifecycle: stream.start / stream.scene / stream.heartbeat / stream.end.
-- Scene rules are checked here, never trusted from the client, then the gateway is called.

local EVENT_FORCE_END = 'nayzeee-streamer:client:forceEnd'

local SCENES = { gameplay = true, tripod = true, handheld = true, phone = true, orbit = true }
local LAPTOP_RANGE = 3.0
local TITLE_MAX = 120
local TAGS_MAX = 6
local TAG_LENGTH = 20
local CATEGORY_LENGTH = 40
local VIEWERS_MAX = 10000000

local busy = {}

---------------------------------------------------------------------------------------------------
-- Helpers

local function err(code, message, extra)
    return Handlers.Err(code, message, extra)
end

local function actorOf(src, actor)
    if type(actor) == 'table' and type(actor.ref) == 'string' then return actor end
    if Api and Api.actor then
        local fresh = Api.actor(src)
        if type(fresh) == 'table' and type(fresh.ref) == 'string' then return fresh end
    end
    return nil
end

local function locked(src, fn, ...)
    if busy[src] then return err('busy') end
    busy[src] = true
    local ok, result = pcall(fn, ...)
    busy[src] = nil
    if not ok then
        Utils.Print('error', ('Stream handler error: %s'):format(tostring(result)))
        return err('unknown')
    end
    return result
end

local function getStreamer(src)
    if not (LiveState and LiveState.GetStreamer) then return nil end
    local rec = LiveState.GetStreamer(src)
    return type(rec) == 'table' and rec or nil
end

local function setStreamer(src, rec)
    if LiveState and LiveState.SetStreamer then LiveState.SetStreamer(src, rec) end
end

local function clearStreamer(src)
    if LiveState and LiveState.ClearStreamer then LiveState.ClearStreamer(src) end
end

local function networkSettings()
    if not (LiveState and LiveState.Network) then return nil end
    local ok, net = pcall(LiveState.Network)
    if not ok or type(net) ~= 'table' then return nil end
    if type(net.settings) == 'table' then return net.settings end
    if type(net.categories) == 'table' then return net end
    return nil
end

local function playerPos(src)
    local ped = GetPlayerPed(src)
    if not ped or ped == 0 or not DoesEntityExist(ped) then return nil end
    return GetEntityCoords(ped)
end

local function isoNow()
    return os.date('!%Y-%m-%dT%H:%M:%SZ')
end

local function int(value, lo, hi, fallback)
    value = tonumber(value)
    if not Utils.IsFinite(value) then return fallback end
    value = math.floor(value)
    if value < lo then value = lo elseif value > hi then value = hi end
    return value
end

--- Highest tier item of a kind ('camera' | 'mic') the player carries. Returns item, info.
local function bestOwned(src, kind)
    local list = Utils.ItemsOfKind(kind)   -- sorted by tier, lowest first
    for i = #list, 1, -1 do
        local name = list[i]
        if Bridge.GetItemCount(src, name) > 0 then
            return name, Utils.GetItemConfig(name)
        end
    end
    return nil, nil
end

local function hasLaptopItem(src)
    for _, name in ipairs(Utils.ItemsOfKind('laptop')) do
        if Bridge.GetItemCount(src, name) > 0 then return true end
    end
    return false
end

---------------------------------------------------------------------------------------------------
-- Capture and mic settings

local function captureFrom(cfg, tier, vertical, defaultFilter)
    cfg = type(cfg) == 'table' and cfg or {}
    local filter = cfg.filter
    if type(filter) ~= 'string' or not filter:match('^[a-z0-9_%-]+$') or #filter > 24 then filter = defaultFilter end
    return {
        width = int(cfg.width, 16, 7680, vertical and 540 or 1280),
        height = int(cfg.height, 16, 7680, vertical and 960 or 720),
        fps = int(cfg.fps, 1, 120, 30),
        bitrate = int(cfg.bitrate, 50, 100000, 2500),
        filter = filter,
        tier = int(tier, 0, 3, 0),
        vertical = vertical == true,
        dof = cfg.dof == true,
    }
end

local function quality(capture)
    return { width = capture.width, height = capture.height, fps = capture.fps, tier = capture.tier }
end

local function micInfo(src)
    local item, info = bestOwned(src, 'mic')
    local cfg = info and info.cfg or (Config.Microphones and Config.Microphones.none) or {}
    local label = item and Utils.ItemLabel(item) or cfg.label
    return {
        tier = int(cfg.tier, 0, 3, 0),
        label = type(label) == 'string' and label or 'Built-in mic',
        bitrate = tonumber(cfg.bitrate) or 24,
        highpass = tonumber(cfg.highpass) or 300,
        lowpass = tonumber(cfg.lowpass) or 3400,
        compressor = cfg.compressor == true,
        noise = tonumber(cfg.noise) or 0,
        gain = tonumber(cfg.gain) or 1.0,
        noiseSuppression = cfg.noiseSuppression ~= false,
        echoCancellation = cfg.echoCancellation ~= false,
    }
end

---------------------------------------------------------------------------------------------------
-- Scene rules

local function canUseGear(src, ref, g)
    if g.owner == ref then return true end
    if Config.Studio and Config.Studio.ShareGear then return true end
    return Bridge.IsAdmin(src) == true
end

local function mountedCamera(g)
    local item = type(g.data) == 'table' and g.data.camera or nil
    local cfg = type(item) == 'string' and Config.Cameras and Config.Cameras[item] or nil
    return item, cfg
end

local function resolveGameplay(src)
    if hasLaptopItem(src) then
        return { capture = captureFrom(Config.Gameplay, 0, false, 'screen'), vertical = false }
    end
    local pos = playerPos(src)
    if not pos or not GearServer then return nil, 'no_laptop' end
    local laptop = GearServer.FindNear(pos, 'laptop', LAPTOP_RANGE, function(g)
        local user = GearServer.UsedBy(g.id)
        return user == nil or user == src
    end)
    if not laptop then return nil, 'no_laptop' end
    return { capture = captureFrom(Config.Gameplay, 0, false, 'screen'), vertical = false, gearId = laptop.id, missing = 'no_laptop' }
end

local function resolveTripod(src, ref, gearId)
    if not GearServer then return nil, 'no_tripod' end
    local pos = playerPos(src)
    if not pos then return nil, 'too_far' end
    local useDistance = tonumber(Config.Studio and Config.Studio.UseDistance) or 15.0

    local g
    local id = tonumber(gearId)
    if id then
        g = GearServer.Get(id)
        if not g or g.type ~= 'tripod' then return nil, 'no_tripod' end
    else
        -- No id sent: the nearest tripod this player may use that has a camera on it.
        g = GearServer.FindNear(pos, 'tripod', useDistance, function(candidate)
            local _, cfg = mountedCamera(candidate)
            return cfg ~= nil and canUseGear(src, ref, candidate)
        end)
        if not g then return nil, 'no_tripod' end
    end

    if not canUseGear(src, ref, g) then return nil, 'not_owner' end
    local _, camera = mountedCamera(g)
    if not camera then return nil, 'no_tripod' end
    if #(pos - vector3(g.coords.x, g.coords.y, g.coords.z)) > useDistance then return nil, 'too_far' end
    local user = GearServer.UsedBy(g.id)
    if user and user ~= src then return nil, 'occupied' end

    return { capture = captureFrom(camera, camera.tier, false, 'clean'), vertical = false, gearId = g.id, missing = 'no_tripod' }
end

local function resolveHandheld(src)
    local item, info = bestOwned(src, 'camera')
    if not item then return nil, 'no_camera' end
    return { capture = captureFrom(info.cfg, info.tier, false, 'clean'), vertical = false }
end

local function resolvePhone()
    return { capture = captureFrom(Config.PhoneCamera, 0, true, 'phone'), vertical = true }
end

local function resolveOrbit(src, sceneCfg)
    local item, info = bestOwned(src, 'camera')
    if not item then return nil, 'no_camera' end
    local minTier = tonumber(sceneCfg.minTier) or 0
    if (tonumber(info.tier) or 0) < minTier then return nil, 'need_tier' end
    return { capture = captureFrom(info.cfg, info.tier, false, 'clean'), vertical = false }
end

--- Checks a scene for a player. Returns { capture, vertical, gearId?, missing? } or nil, code.
local function resolveScene(src, ref, scene, gearId)
    if type(scene) ~= 'string' or not SCENES[scene] then return nil, 'bad_request' end
    local sceneCfg = Config.Scenes and Config.Scenes[scene]
    if type(sceneCfg) ~= 'table' or not sceneCfg.enabled then return nil, 'scene_disabled' end

    if scene == 'gameplay' then return resolveGameplay(src) end
    if scene == 'tripod' then return resolveTripod(src, ref, gearId) end
    if scene == 'handheld' then return resolveHandheld(src) end
    if scene == 'phone' then return resolvePhone() end
    return resolveOrbit(src, sceneCfg)
end

--- After waiting on the gateway: is the gear the scene relies on still there and free?
local function sceneStillValid(src, resolved)
    if not resolved.gearId then return true end
    local g = GearServer and GearServer.Get(resolved.gearId)
    if not g then return false, resolved.missing or 'not_found' end
    local user = GearServer.UsedBy(g.id)
    if user and user ~= src then return false, 'occupied' end
    return true
end

---------------------------------------------------------------------------------------------------
-- Stream details

local function cleanTitle(value)
    if type(value) ~= 'string' then return nil end
    local text = value:gsub('%c', ' ')
    text = Utils.Trim(text:gsub('%s+', ' '))
    local length = utf8.len(text)
    if not length or length < 1 or length > TITLE_MAX then return nil end
    return text
end

local function cleanCategory(value)
    if type(value) ~= 'string' then return nil end
    local id = Utils.Trim(value):lower()
    if id == '' or #id > CATEGORY_LENGTH or not id:match('^[a-z0-9][a-z0-9_%-]*$') then return nil end
    local settings = networkSettings()
    local categories = settings and settings.categories
    if type(categories) == 'table' and #categories > 0 then
        for _, category in ipairs(categories) do
            if type(category) == 'table' and category.id == id then return id end
        end
        return nil
    end
    return id
end

local function cleanTags(value)
    local out, seen = {}, {}
    if type(value) ~= 'table' then return out end
    for _, raw in ipairs(value) do
        if #out >= TAGS_MAX then break end
        if type(raw) == 'string' then
            local tag = raw:lower():gsub('[^a-z0-9%- ]', '')
            tag = Utils.Trim(tag:gsub('%s+', ' '))
            if #tag > TAG_LENGTH then tag = Utils.Trim(tag:sub(1, TAG_LENGTH)) end
            if tag ~= '' and not seen[tag] then
                seen[tag] = true
                out[#out + 1] = tag
            end
        end
    end
    return out
end

local function cleanLanguage(value)
    local languages = Config.Languages
    local hasList = type(languages) == 'table' and #languages > 0
    local fallback = hasList and type(languages[1]) == 'string' and languages[1] or 'en'
    if type(value) ~= 'string' then return fallback end
    local code = Utils.Trim(value):lower()
    if hasList then
        return Utils.Contains(languages, code) and code or fallback
    end
    if code:match('^%l%l%l?$') or code:match('^%l%l%l?%-[%l%d][%l%d]+$') then return code end
    return fallback
end

local function cleanHealth(params)
    local source = type(params.health) == 'table' and params.health or params
    local health, any = {}, false
    local function put(key, lo, hi)
        local value = tonumber(source[key])
        if Utils.IsFinite(value) then
            if value < lo then value = lo elseif value > hi then value = hi end
            health[key] = Utils.Round(value, 2)
            any = true
        end
    end
    put('bitrate', 0, 1000000)
    put('fps', 0, 240)
    put('packetLoss', 0, 100)
    return any and health or nil
end

local function copyRecord(rec)
    local out = {}
    for k, v in pairs(rec) do out[k] = v end
    return out
end

---------------------------------------------------------------------------------------------------
-- Handlers

local function start(src, params, actor)
    if getStreamer(src) then return err('already_live') end

    local title = cleanTitle(params.title)
    if not title then return err('title_invalid') end
    local category = cleanCategory(params.category)
    if not category then return err('bad_request') end

    local scene = params.scene
    local resolved, code = resolveScene(src, actor.ref, scene, params.gearId)
    if not resolved then return err(code) end
    local mic = micInfo(src)

    local ok, data, message, extra = Api.call('stream.start', {
        title = title,
        category = category,
        tags = cleanTags(params.tags),
        language = cleanLanguage(params.language),
        mature = params.mature == true,
        scene = scene,
        vertical = resolved.vertical,
        quality = quality(resolved.capture),
        micTier = mic.tier,
    }, actor)
    if not ok then return err(data, message, extra) end

    data = type(data) == 'table' and data or {}
    local stream = data.stream
    if type(stream) ~= 'table' or type(stream.id) ~= 'string' then return err('unknown') end

    -- The player may have left, or someone took the gear, while we waited on the gateway.
    local valid, reason = sceneStillValid(src, resolved)
    if not GetPlayerName(src) or not valid then
        Api.call('stream.end', { streamId = stream.id, reason = GetPlayerName(src) and 'user' or 'disconnect' }, actor)
        return err(reason or 'unknown')
    end

    setStreamer(src, {
        streamId = stream.id,
        channelId = stream.channelId,
        scene = scene,
        gearId = resolved.gearId,
        startedAt = stream.startedAt or isoNow(),
        vertical = resolved.vertical,
        actor = { ref = actor.ref, name = actor.name },
    })
    DebugPrint('stream started', src, stream.id, scene)

    return Handlers.Ok({
        stream = stream,
        livekit = data.livekit,
        capture = resolved.capture,
        mic = mic,
        scene = scene,
        vertical = resolved.vertical,
    })
end

local function switchScene(src, params, actor)
    local current = getStreamer(src)
    if not current then return err('not_live') end

    local scene = params.scene
    local resolved, code = resolveScene(src, actor.ref, scene, params.gearId)
    if not resolved then return err(code) end
    local mic = micInfo(src)

    local ok, data, message, extra = Api.call('stream.update', {
        streamId = current.streamId,
        scene = scene,
        vertical = resolved.vertical,
        quality = quality(resolved.capture),
    }, actor)
    if not ok then return err(data, message, extra) end

    local now = getStreamer(src)
    if not now or now.streamId ~= current.streamId then return err('not_live') end
    local valid, reason = sceneStillValid(src, resolved)
    if not valid then return err(reason) end

    local rec = copyRecord(now)
    rec.scene = scene
    rec.gearId = resolved.gearId
    rec.vertical = resolved.vertical
    setStreamer(src, rec)
    DebugPrint('stream scene', src, current.streamId, scene)

    return Handlers.Ok({ capture = resolved.capture, mic = mic, scene = scene, vertical = resolved.vertical })
end

local function endedRemotely(src, streamId, reason)
    local still = getStreamer(src)
    if still and still.streamId == streamId then clearStreamer(src) end
    TriggerClientEvent(EVENT_FORCE_END, src, { reason = type(reason) == 'string' and reason or 'unknown' })
end

local function heartbeat(src, params, actor)
    local current = getStreamer(src)
    if not current then return err('not_live') end
    if params.streamId ~= nil and tostring(params.streamId) ~= tostring(current.streamId) then return err('not_live') end

    local ok, data, message, extra = Api.call('stream.heartbeat', {
        streamId = current.streamId,
        viewers = int(params.viewers, 0, VIEWERS_MAX, 0),
        health = cleanHealth(params),
    }, actor)

    if not ok then
        -- The stream is gone on the network side: stop it here too.
        if data == 'banned' or data == 'not_found' then
            endedRemotely(src, current.streamId, data == 'banned' and 'banned' or 'unknown')
        end
        return err(data, message, extra)
    end

    data = type(data) == 'table' and data or {}
    if data.status == 'ended' then
        endedRemotely(src, current.streamId, data.reason)
    end
    return Handlers.Ok(data)
end

local function stop(src, _, actor)
    local current = getStreamer(src)
    if not current then return err('not_live') end
    clearStreamer(src)

    local ok, data = Api.call('stream.end', { streamId = current.streamId, reason = 'user' }, actor)
    if not ok then
        -- Local state is already cleared; the gateway ends the stream as stale within a minute.
        DebugPrint('stream.end failed', src, current.streamId, data)
        return Handlers.Ok({ summary = nil })
    end
    DebugPrint('stream ended', src, current.streamId)
    return Handlers.Ok({ summary = type(data) == 'table' and data.summary or nil })
end

---------------------------------------------------------------------------------------------------
-- Registration

local function register(action, fn, useLock)
    Handlers.Register(action, function(src, params, actor)
        params = type(params) == 'table' and params or {}
        actor = actorOf(src, actor)
        if not actor then return err('busy') end
        if useLock then return locked(src, fn, src, params, actor) end
        return fn(src, params, actor)
    end)
end

CreateThread(function()
    while not (Handlers and Handlers.Register) do Wait(0) end
    register('stream.start', start, true)
    register('stream.scene', switchScene, true)
    register('stream.heartbeat', heartbeat, false)
    register('stream.end', stop, true)
end)
