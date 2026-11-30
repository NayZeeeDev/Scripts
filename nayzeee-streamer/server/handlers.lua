-- The `api` callback router (ARCHITECTURE §5.3).
--   Handlers.Register(action, fn(src, params, actor) -> table)
--   Handlers.Ok(data) -> { ok = true, data = data }
--   Handlers.Err(code, message?, extra?) -> { ok = false, error = code, message = text, ...extra }
-- Calls from the NUI arrive as lib.callback 'nayzeee-streamer:api' (src, action, params). Local handlers
-- run first, then the passthrough allowlist forwards to the gateway with the player as actor.

Handlers = Handlers or {}
Handlers.registry = Handlers.registry or {}   -- shared with the early Register in admin.lua (load order)

local registry = Handlers.registry

local function errorText(code, message)
    if type(message) == 'string' and message ~= '' then return message end
    return Utils.ErrorText(code)
end

--- Registers a local handler. A later registration replaces an earlier one (with a warning).
---@param action string
---@param fn fun(src: number, params: table, actor: table|nil): table
function Handlers.Register(action, fn)
    if type(action) ~= 'string' or action == '' or type(fn) ~= 'function' then
        Utils.Print('error', ('Handlers.Register: invalid registration for %s'):format(tostring(action)))
        return false
    end
    if registry[action] and registry[action] ~= fn then
        Utils.Print('warn', ('Handlers.Register: "%s" registered twice, the last one wins'):format(action))
    end
    registry[action] = fn
    return true
end

function Handlers.Ok(data)
    if data == nil then data = {} end
    return { ok = true, data = data }
end

function Handlers.Err(code, message, extra)
    if type(code) ~= 'string' or code == '' then code = 'unknown' end
    local out = { ok = false, error = code, message = errorText(code, message) }
    if type(extra) == 'table' then
        for k, v in pairs(extra) do
            if type(k) == 'string' and out[k] == nil and k ~= 'data' then out[k] = v end
        end
    end
    return out
end

---------------------------------------------------------------------------------------------------
-- Rate limit: per player token bucket, 8 calls per second, burst 16

local RATE, BURST = 8, 16
local buckets = {}

local function take(src)
    local now = GetGameTimer()
    local bucket = buckets[src]
    if not bucket then
        bucket = { tokens = BURST, at = now }
        buckets[src] = bucket
    else
        local elapsed = (now - bucket.at) / 1000
        if elapsed > 0 then
            bucket.tokens = math.min(BURST, bucket.tokens + elapsed * RATE)
            bucket.at = now
        end
    end
    if bucket.tokens < 1 then return false end
    bucket.tokens = bucket.tokens - 1
    return true
end

AddEventHandler('playerDropped', function()
    buckets[source] = nil
end)

---------------------------------------------------------------------------------------------------
-- Passthrough allowlist (§5.3). The actor is always injected here, never taken from the client.

local PASSTHROUGH = {}
for _, action in ipairs({
    'account.update', 'account.handle_check', 'media.upload',
    'browse.home', 'browse.live', 'browse.search', 'browse.following', 'channel.get',
    'follow.set', 'sparks.cheer', 'sub.buy', 'sub.gift', 'sub.cancel', 'subs.mine',
    'stream.update', 'stream.watch',
    'chat.send', 'chat.history', 'chat.delete', 'chat.timeout', 'chat.ban', 'chat.unban', 'chat.clear', 'chat.settings',
    'mods.list', 'mods.set', 'bans.list', 'user.card',
    'rewards.list', 'rewards.save', 'rewards.delete', 'rewards.redeem', 'redemptions.list', 'redemptions.update',
    'poll.create', 'poll.vote', 'poll.end', 'raid.start',
    'dash.overview', 'dash.followers', 'dash.subs', 'activity.list',
    'report.create',
}) do
    PASSTHROUGH[action] = true
end

local function gateway(action, params, actor)
    local ok, data, message, extra = Api.call(action, params, actor)
    if ok then return Handlers.Ok(data) end
    return Handlers.Err(data, message, extra)
end

---------------------------------------------------------------------------------------------------
-- browse.live from the live cache

local CACHE_MAX_AGE = 20            -- seconds
local SLUG_MAX = 40

--- nil / '' -> ok with no value; otherwise a lower-case slug or failure.
local function slugParam(value)
    if value == nil then return true, nil end
    if type(value) ~= 'string' then return false end
    value = Utils.Trim(value):lower()
    if value == '' then return true, nil end
    if #value > SLUG_MAX or not value:match('^[a-z0-9][a-z0-9_%-]*$') then return false end
    return true, value
end

local function intParam(value, default, min, max)
    if value == nil then return default end
    value = tonumber(value)
    if not Utils.IsFinite(value) or value ~= math.floor(value) or value < min or value > max then return nil end
    return math.floor(value)
end

local function startedAt(stream)
    return type(stream.startedAt) == 'string' and stream.startedAt or ''
end

local function viewersOf(stream)
    local n = tonumber(stream.viewers)
    return Utils.IsFinite(n) and n or 0
end

local function newerFirst(a, b)
    local sa, sb = startedAt(a), startedAt(b)
    if sa ~= sb then return sa > sb end
    return tostring(a.id) < tostring(b.id)
end

local SORTS = {
    viewers = function(a, b)
        local va, vb = viewersOf(a), viewersOf(b)
        if va ~= vb then return va > vb end
        return newerFirst(a, b)
    end,
    recent = newerFirst,
}

local function serverSlug(stream)
    local server = stream.server
    if type(server) == 'table' and type(server.slug) == 'string' then return server.slug:lower() end
    return nil
end

--- Answer for browse.live from the cache, or nil when the cache is too old.
local function browseFromCache(params)
    local cache = LiveState and LiveState.GetCache and LiveState.GetCache()
    if not cache or not cache.at or cache.at <= 0 or cache.age >= CACHE_MAX_AGE then return nil end

    local okCategory, category = slugParam(params.category)
    local okServer, server = slugParam(params.server)
    local sort = params.sort == nil and 'viewers' or params.sort
    local limit = intParam(params.limit, 60, 1, 100)
    local offset = intParam(params.offset, 0, 0, 1000000)
    if not okCategory or not okServer or not SORTS[sort] or not limit or not offset then
        return Handlers.Err('bad_request')
    end

    local list = {}
    for _, stream in ipairs(cache.streams) do
        if type(stream) == 'table' and LiveState.Visible(stream)
            and (not category or stream.category == category)
            and (not server or serverSlug(stream) == server) then
            list[#list + 1] = stream
        end
    end
    table.sort(list, SORTS[sort])

    local page = {}
    for i = offset + 1, math.min(#list, offset + limit) do
        page[#page + 1] = list[i]
    end
    return Handlers.Ok({ streams = page, total = #list })
end

--- Hidden servers and mature streams are also removed from a gateway answer.
local function filterBrowse(response)
    if not response.ok or type(response.data) ~= 'table' or type(response.data.streams) ~= 'table' then
        return response
    end
    local kept, removed = {}, 0
    for _, stream in ipairs(response.data.streams) do
        if LiveState.Visible(stream) then kept[#kept + 1] = stream else removed = removed + 1 end
    end
    if removed > 0 then
        response.data.streams = kept
        local total = tonumber(response.data.total)
        if total then response.data.total = math.max(#kept, total - removed) end
    end
    return response
end

---------------------------------------------------------------------------------------------------
-- Dispatch

local function runHandler(fn, src, action, params, actor)
    local ok, result = pcall(fn, src, params, actor)
    if not ok then
        Utils.Print('error', ('handler "%s" failed for %s: %s'):format(action, tostring(src), tostring(result)))
        return Handlers.Err('internal')
    end
    if type(result) ~= 'table' then return Handlers.Err('unknown') end
    if type(result.ok) ~= 'boolean' then return Handlers.Ok(result) end
    if result.ok == false and (type(result.error) ~= 'string' or result.error == '') then
        result.error = 'unknown'
    end
    if result.ok == false and type(result.message) ~= 'string' then
        result.message = Utils.ErrorText(result.error)
    end
    return result
end

local function validAction(action)
    return type(action) == 'string' and #action <= 64 and action:match('^[%a][%w_]*[%.%w_]*$') ~= nil
end

--- Shared by the NUI callback and the export.
local function dispatch(src, action, params)
    local handler = registry[action]
    if handler then
        return runHandler(handler, src, action, params, Api.actor(src))
    end

    if not PASSTHROUGH[action] then return Handlers.Err('bad_request') end

    if action == 'browse.live' then
        local cached = browseFromCache(params)
        if cached then return cached end
    end

    local ready, code = Api.ready()
    if not ready then return Handlers.Err(code) end

    local actor = Api.actor(src)
    if not actor then return Handlers.Err('busy') end

    local response = gateway(action, params, actor)
    if action == 'browse.live' then response = filterBrowse(response) end
    return response
end

lib.callback.register('nayzeee-streamer:api', function(src, action, params)
    src = tonumber(src)
    if not src or src <= 0 then return Handlers.Err('bad_request') end
    if not take(src) then return Handlers.Err('rate_limited') end
    if not validAction(action) then return Handlers.Err('bad_request') end
    if params == nil then params = {} end
    if type(params) ~= 'table' then return Handlers.Err('bad_request') end
    return dispatch(src, action, params)
end)

---------------------------------------------------------------------------------------------------
-- Export for other server resources (trusted code, so no allowlist or rate limit):
--   exports['nayzeee-streamer']:Api(action, params, src)
-- With src: local handlers run as that player, any other gateway action gets the player as actor.
-- Without src: a server-only gateway action. Returns the same envelope as the NUI callback.

exports('Api', function(action, params, src)
    if not validAction(action) then return Handlers.Err('bad_request') end
    if params == nil then params = {} end
    if type(params) ~= 'table' then return Handlers.Err('bad_request') end
    src = tonumber(src)
    if src and src <= 0 then src = nil end

    local handler = registry[action]
    if handler then
        if not src or not GetPlayerName(src) then return Handlers.Err('bad_request') end
        return runHandler(handler, src, action, params, Api.actor(src))
    end

    local actor
    if src then
        actor = Api.actor(src)
        if not actor then return Handlers.Err('busy') end
    end
    return gateway(action, params, actor)
end)
