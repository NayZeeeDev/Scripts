-- In-world TV tuning (ARCHITECTURE §5.3, §7): which live stream each screen shows, synced to every client.
--   screen.tune { key, streamId|nil } -> { key, streamId|nil }   broadcasts screenTune { key, streamId|nil }
--   screen.list {}                    -> { [key] = streamId }
-- A screen whose stream leaves the live cache is turned off on the next poll.

local KEY_MIN, KEY_MAX = 3, 64
local KEY_PATTERN = '^[%w_:%.%-]+$'
local MAX_SCREENS = 512
local TUNE_GAP = 1000               -- ms between tunes by one player (each one is broadcast to everyone)
local UUID = '^%x%x%x%x%x%x%x%x%-%x%x%x%x%-%x%x%x%x%-%x%x%x%x%-%x%x%x%x%x%x%x%x%x%x%x%x$'
local EVENT = 'nayzeee-streamer:client:screenTune'

local Screens = {}                  -- key -> { streamId, by, at }
local count = 0
local lastTune = {}                 -- src -> GetGameTimer() of the last tune

local function enabled()
    return type(Config.Screens) ~= 'table' or Config.Screens.Enabled ~= false
end

local function validKey(key)
    if type(key) ~= 'string' or #key < KEY_MIN or #key > KEY_MAX then return nil end
    if not key:match(KEY_PATTERN) then return nil end
    return key
end

local function broadcast(key, streamId)
    TriggerClientEvent(EVENT, -1, { key = key, streamId = streamId })
end

local function clear(key)
    if not Screens[key] then return false end
    Screens[key] = nil
    count = count - 1
    broadcast(key, nil)
    return true
end

Handlers.Register('screen.tune', function(src, params)
    if not enabled() then return Handlers.Err('disabled') end

    local key = validKey(params.key)
    if not key then return Handlers.Err('bad_request') end

    local streamId = params.streamId
    if streamId ~= nil and streamId ~= false and streamId ~= '' then
        if type(streamId) ~= 'string' then return Handlers.Err('bad_request') end
        streamId = streamId:lower()
        if not streamId:match(UUID) then return Handlers.Err('bad_request') end
    else
        streamId = nil
    end

    local now = GetGameTimer()
    if lastTune[src] and now - lastTune[src] < TUNE_GAP then return Handlers.Err('rate_limited') end

    if not streamId then
        lastTune[src] = now
        clear(key)
        return Handlers.Ok({ key = key, streamId = nil })
    end

    local stream = LiveState.GetStream(streamId)
    if not stream or not LiveState.Visible(stream) then return Handlers.Err('offline') end

    local current = Screens[key]
    if current and current.streamId == streamId then
        return Handlers.Ok({ key = key, streamId = streamId })
    end
    if not current then
        if count >= MAX_SCREENS then return Handlers.Err('busy') end
        count = count + 1
    end

    lastTune[src] = now
    Screens[key] = { streamId = streamId, by = src, at = os.time() }
    broadcast(key, streamId)
    return Handlers.Ok({ key = key, streamId = streamId })
end)

Handlers.Register('screen.list', function()
    local map = {}
    for key, entry in pairs(Screens) do
        map[key] = entry.streamId
    end
    return Handlers.Ok(map)
end)

-- Turn off screens whose stream ended or is no longer visible.
LiveState.OnUpdate(function(cache)
    for key, entry in pairs(Screens) do
        local stream = cache.byId[entry.streamId]
        if not stream or not LiveState.Visible(stream) then clear(key) end
    end
end)

AddEventHandler('playerDropped', function()
    lastTune[source] = nil
end)
