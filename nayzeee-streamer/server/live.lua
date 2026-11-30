-- Live state (ARCHITECTURE §5.4): the network live list cache, go-live notifications, viewers and
-- watch-time points, live streamers on this server and their cleanup on drop.
--   LiveState.SetStreamer(src, { streamId, channelId, scene, gearId, startedAt }) / GetStreamer(src) / ClearStreamer(src)
--   LiveState.FindStreamer(streamId) -> src, entry
--   LiveState.GetCache() -> { at, age, cursor, streams, byId }    (read only)
--   LiveState.GetStream(streamId) -> StreamCard|nil
--   LiveState.DropStream(streamId)                                 (remove from the cache before the next poll)
--   LiveState.Visible(stream) -> bool                              (HiddenServers / ShowMature)
--   LiveState.Network() / SetNetwork(info)                         ({ ok, server, settings, error })
--   LiveState.OnUpdate(fn(cache))                                  (after every cache change)

LiveState = LiveState or {}

local POLL_MIN = 5                  -- seconds
local POINTS_MIN = 15               -- seconds
local POINTS_SHARE = 0.8            -- share of the interval a viewer must have watched
local TICK_BATCH = 2000             -- gateway limit for points.tick
local MAX_REFS = 5000               -- refs read per wentLive entry
local NOTIFIED_KEEP = 600           -- seconds a notified stream id is remembered after it ends
local UUID = '^%x%x%x%x%x%x%x%x%-%x%x%x%x%-%x%x%x%x%-%x%x%x%x%-%x%x%x%x%x%x%x%x%x%x%x%x$'

local EVENT_WENT_LIVE = 'nayzeee-streamer:client:wentLive'
local EVENT_POINTS = 'nayzeee-streamer:client:points'
local EVENT_FORCE_END = 'nayzeee-streamer:client:forceEnd'

local cache = { at = 0, cursor = nil, streams = {}, byId = {} }
local network = { ok = false, error = 'network' }
local streamers = {}                -- src -> { streamId, channelId, scene, gearId, startedAt, actor, ... }
local actors = {}                   -- src -> { ref, name }, cached on load so a drop can still end a stream
local Viewers = {}                  -- src -> { streamId, since (GetGameTimer ms) }
local notified = {}                 -- streamId -> os.time() of the go-live notification
local hooks = {}

---------------------------------------------------------------------------------------------------
-- Helpers

local function cut(value, max)
    if type(value) ~= 'string' then return nil end
    value = Utils.Trim((value:gsub('%c', ' ')))
    if value == '' then return nil end
    local length = utf8.len(value)
    if not length then return nil end
    if length > max then value = value:sub(1, utf8.offset(value, max + 1) - 1) .. '...' end
    return value
end

local hiddenSource, hiddenSet

local function hidden()
    local list = (Config.Network or {}).HiddenServers
    if list ~= hiddenSource then
        hiddenSource, hiddenSet = list, {}
        if type(list) == 'table' then
            for _, slug in pairs(list) do
                if type(slug) == 'string' then hiddenSet[Utils.Trim(slug):lower()] = true end
            end
        end
    end
    return hiddenSet
end

local function view()
    local age = cache.at > 0 and (GetGameTimer() - cache.at) / 1000 or math.huge
    return { at = cache.at, age = age, cursor = cache.cursor, streams = cache.streams, byId = cache.byId }
end

local function runHooks()
    if #hooks == 0 then return end
    local current = view()
    for i = 1, #hooks do
        local ok, err = pcall(hooks[i], current)
        if not ok then Utils.Print('error', ('live update hook failed: %s'):format(tostring(err))) end
    end
end

---------------------------------------------------------------------------------------------------
-- Cache and network

function LiveState.GetCache()
    return view()
end

function LiveState.GetStream(streamId)
    if type(streamId) ~= 'string' then return nil end
    return cache.byId[streamId:lower()]
end

function LiveState.Visible(stream)
    if type(stream) ~= 'table' then return false end
    if (Config.Network or {}).ShowMature == false and stream.mature == true then return false end
    local server = stream.server
    if type(server) == 'table' and type(server.slug) == 'string' and hidden()[server.slug:lower()] then
        return false
    end
    return true
end

function LiveState.DropStream(streamId)
    if type(streamId) ~= 'string' then return false end
    streamId = streamId:lower()
    if not cache.byId[streamId] then return false end
    local streams, byId = {}, {}
    for _, stream in ipairs(cache.streams) do
        if stream.id ~= streamId then
            streams[#streams + 1] = stream
            byId[stream.id] = stream
        end
    end
    cache.streams, cache.byId = streams, byId
    runHooks()
    return true
end

function LiveState.OnUpdate(fn)
    if type(fn) == 'function' then hooks[#hooks + 1] = fn end
end

function LiveState.Network()
    return { ok = network.ok, server = network.server, settings = network.settings, error = network.error }
end

function LiveState.SetNetwork(info)
    if type(info) ~= 'table' then return end
    local ok = info.ok == true
    network = {
        ok = ok,
        server = type(info.server) == 'table' and info.server or nil,
        settings = type(info.settings) == 'table' and info.settings or nil,
        error = not ok and (type(info.error) == 'string' and info.error or 'network') or nil,
    }
end

---------------------------------------------------------------------------------------------------
-- Streamers on this server

function LiveState.SetStreamer(src, info)
    src = tonumber(src)
    if not src or src <= 0 or type(info) ~= 'table' or type(info.streamId) ~= 'string' then return false end
    local previous = streamers[src]
    local given = type(info.actor) == 'table' and type(info.actor.ref) == 'string' and info.actor or nil
    local actor = given or Api.actor(src) or (previous and previous.actor) or actors[src]
    if actor then actors[src] = { ref = actor.ref, name = actor.name } end
    local entry = {}
    for k, v in pairs(info) do entry[k] = v end
    entry.streamId = info.streamId:lower()
    entry.startedAt = info.startedAt or os.time()
    entry.actor = actor
    streamers[src] = entry
    return true
end

function LiveState.GetStreamer(src)
    return streamers[tonumber(src) or -1]
end

--- The stream ended (by the player, staff or the network): forget it and drop it from the cache.
function LiveState.ClearStreamer(src)
    src = tonumber(src)
    if not src then return nil end
    local entry = streamers[src]
    streamers[src] = nil
    if entry then LiveState.DropStream(entry.streamId) end
    return entry
end

function LiveState.FindStreamer(streamId)
    if type(streamId) ~= 'string' then return nil end
    streamId = streamId:lower()
    for src, entry in pairs(streamers) do
        if entry.streamId == streamId then return src, entry end
    end
    return nil
end

--- Ends the stream of a player who left (or logged out of the character) with the cached actor.
local function endStreamFor(src, reason, tellClient)
    local entry = streamers[src]
    if not entry then return false end
    streamers[src] = nil
    LiveState.DropStream(entry.streamId)
    if tellClient and GetPlayerName(src) then
        TriggerClientEvent(EVENT_FORCE_END, src, { reason = reason })
    end
    local actor = entry.actor or actors[src] or Api.actor(src)
    if not actor then
        Utils.Print('warn', ('Could not end stream %s of player %s: no identity.'):format(entry.streamId, src))
        return false
    end
    CreateThread(function()
        local ok, code = Api.call('stream.end', { streamId = entry.streamId, reason = reason }, actor)
        DebugPrint(('stream %s ended (%s): %s'):format(entry.streamId, reason, ok and 'ok' or tostring(code)))
    end)
    return true
end

---------------------------------------------------------------------------------------------------
-- Go-live notifications

local function phoneNotify(src, title, message, icon)
    if type(Phone) ~= 'table' or type(Phone.NotifyPlayer) ~= 'function' then return end
    local ok, err = pcall(Phone.NotifyPlayer, src, title, message, type(icon) == 'string' and icon or nil)
    if not ok then DebugPrint('phone notification failed', tostring(err)) end
end

local function onlineRefs()
    local map = {}
    for _, src in ipairs(Bridge.LoadedPlayers()) do
        local ok, ref = pcall(Bridge.GetRef, src)
        if ok and type(ref) == 'string' then map[ref] = src end
    end
    return map
end

local function notifyWentLive(entries)
    if type(entries) ~= 'table' or #entries == 0 then return end
    local enabled = (Config.Notifications or {}).GoLive ~= false
    local now = os.time()
    local refs

    for _, entry in ipairs(entries) do
        local stream = type(entry) == 'table' and entry.stream or nil
        if type(stream) == 'table' and type(stream.id) == 'string' and not notified[stream.id] then
            notified[stream.id] = now
            if enabled and LiveState.Visible(stream) and type(entry.refs) == 'table' and #entry.refs > 0 then
                refs = refs or onlineRefs()
                local title = L('went_live_title')
                local message = L('went_live', cut(stream.name, 40) or cut(stream.handle, 20) or '?', cut(stream.title, 120) or '')
                for i = 1, math.min(#entry.refs, MAX_REFS) do
                    local src = refs[entry.refs[i]]
                    if src then
                        Bridge.Notify(src, message, 'info', title)
                        phoneNotify(src, title, message, stream.avatar)
                        TriggerClientEvent(EVENT_WENT_LIVE, src, stream)
                    end
                end
            end
        end
    end
end

local function pruneNotified()
    local now = os.time()
    for id, at in pairs(notified) do
        if not cache.byId[id] and now - at > NOTIFIED_KEEP then notified[id] = nil end
    end
end

---------------------------------------------------------------------------------------------------
-- Poller

local function poll()
    local first = cache.cursor == nil
    local ok, data = Api.call('live.poll', first and {} or { since = cache.cursor })
    if not ok then
        DebugPrint('live.poll failed:', tostring(data))
        return false, data
    end

    local streams, byId = {}, {}
    if type(data.live) == 'table' then
        for _, stream in ipairs(data.live) do
            if type(stream) == 'table' and type(stream.id) == 'string' then
                local id = stream.id:lower()
                if not byId[id] then
                    stream.id = id
                    streams[#streams + 1] = stream
                    byId[id] = stream
                end
            end
        end
    end
    cache.streams, cache.byId, cache.at = streams, byId, GetGameTimer()
    if type(data.cursor) == 'string' and #data.cursor <= 64 then cache.cursor = data.cursor end

    if first then
        -- Streams that were already live when this server started are not news.
        local now = os.time()
        if type(data.wentLive) == 'table' then
            for _, entry in ipairs(data.wentLive) do
                local stream = type(entry) == 'table' and entry.stream
                if type(stream) == 'table' and type(stream.id) == 'string' then notified[stream.id] = now end
            end
        end
        for id in pairs(byId) do notified[id] = notified[id] or now end
    else
        notifyWentLive(data.wentLive)
    end
    pruneNotified()

    -- A working poll proves the gateway is reachable with our key.
    if not network.ok and network.server then
        LiveState.SetNetwork({ ok = true, server = network.server, settings = network.settings })
    end

    runHooks()
    return true
end

CreateThread(function()
    Wait(1000)
    while true do
        local waitMs = math.max(POLL_MIN, tonumber((Config.Network or {}).PollInterval) or 15) * 1000
        if Api.ready() then
            local ok, code = poll()
            if not ok and (code == 'unauthorized' or code == 'not_configured') then
                waitMs = math.max(waitMs, 60000)
            end
        end
        Wait(waitMs)
    end
end)

---------------------------------------------------------------------------------------------------
-- Viewers and watch-time points

Handlers.Register('viewer.set', function(src, params)
    local streamId = params.streamId
    if streamId == nil or streamId == false or streamId == '' then
        Viewers[src] = nil
        return Handlers.Ok({ streamId = nil })
    end
    if type(streamId) ~= 'string' then return Handlers.Err('bad_request') end
    streamId = streamId:lower()
    if not streamId:match(UUID) then return Handlers.Err('bad_request') end
    local current = Viewers[src]
    if not current or current.streamId ~= streamId then
        Viewers[src] = { streamId = streamId, since = GetGameTimer() }
    end
    return Handlers.Ok({ streamId = streamId })
end)

local function sendPoints(batch, refToSrc)
    local ok, data = Api.call('points.tick', { viewers = batch })
    if not ok then
        DebugPrint('points.tick failed:', tostring(data))
        return
    end
    if type(data.awarded) ~= 'table' then return end
    for _, award in ipairs(data.awarded) do
        local src = type(award) == 'table' and refToSrc[award.ref]
        if src and GetPlayerName(src) then
            TriggerClientEvent(EVENT_POINTS, src, {
                channelId = award.channelId,
                points = tonumber(award.points) or 0,
                total = tonumber(award.total) or 0,
            })
        end
    end
end

local function pointsTick(now, last, intervalMs)
    local need = intervalMs * POINTS_SHARE
    local batch, refToSrc = {}, {}

    for src, watch in pairs(Viewers) do
        if not GetPlayerName(src) then
            Viewers[src] = nil
        elseif now - math.max(watch.since, last) >= need then
            local own = streamers[src]
            if not (own and own.streamId == watch.streamId) then
                local actor = Api.actor(src) or actors[src]
                if actor and not refToSrc[actor.ref] then
                    refToSrc[actor.ref] = src
                    batch[#batch + 1] = { ref = actor.ref, streamId = watch.streamId }
                end
            end
        end
    end

    local chunk = {}
    for i = 1, #batch do
        chunk[#chunk + 1] = batch[i]
        if #chunk == TICK_BATCH or i == #batch then
            sendPoints(chunk, refToSrc)
            chunk = {}
        end
    end
end

CreateThread(function()
    local last = GetGameTimer()
    while true do
        local intervalMs = math.max(POINTS_MIN, tonumber((Config.Network or {}).PointsInterval) or 60) * 1000
        Wait(intervalMs)
        local now = GetGameTimer()
        if next(Viewers) and Api.ready() then pointsTick(now, last, intervalMs) end
        last = now
    end
end)

---------------------------------------------------------------------------------------------------
-- Player lifecycle

Bridge.OnPlayerLoaded(function(src)
    local actor = Api.actor(src)
    if actor then actors[src] = actor end
end)

-- Character logout (or the bridge seeing a drop): the stream belonged to that character.
Bridge.OnPlayerUnloaded(function(src)
    Viewers[src] = nil
    endStreamFor(src, 'disconnect', true)
    actors[src] = nil
end)

AddEventHandler('playerDropped', function()
    local src = source
    Viewers[src] = nil
    endStreamFor(src, 'disconnect', false)
    actors[src] = nil
end)

-- A restart drops every publisher, so end their streams instead of waiting for the stale sweep.
AddEventHandler('onResourceStop', function(resource)
    if resource ~= GetCurrentResourceName() then return end
    for src, entry in pairs(streamers) do
        local actor = entry.actor or actors[src]
        if actor and entry.streamId then
            Api.fire('stream.end', { streamId = entry.streamId, reason = 'disconnect' }, actor)
        end
    end
end)
