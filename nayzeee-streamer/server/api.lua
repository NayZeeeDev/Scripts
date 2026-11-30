-- HTTP client for the pulse-api gateway (ARCHITECTURE §2, §5.1, §5.2).
--   Api.call(action, params, actor) -> ok, dataOrCode, message, extra   (blocks the calling thread)
--   Api.fire(action, params, actor)                                      (fire and forget, never blocks)
--   Api.actor(src) -> { ref, name } | nil
--   Api.ready() -> configured, code
-- The server key is read from a convar and is never printed, logged or sent anywhere but the gateway.

Api = Api or {}

local DEFAULT_KEY_CONVAR = 'pulse_server_key'
local URL_CONVAR = 'pulse_api_url'
local PLACEHOLDER = 'YOUR-PROJECT-REF'
local RETRY_DELAY = 750             -- ms before the single retry of a read action

-- Reads that are safe to send twice (§5.2). account.me counts only without create.
local READ_ACTIONS = {
    ['channel.get'] = true,
    ['chat.history'] = true,
    ['wallet.get'] = true,
    ['server.hello'] = true,
    ['live.poll'] = true,
    ['rewards.list'] = true,
    ['subs.mine'] = true,
}

-- Fields of an error envelope that are not passed through as extra details.
local ENVELOPE_KEYS = { ok = true, error = true, message = true, data = true }

local warned            -- last configuration problem printed, so each one is printed once

---------------------------------------------------------------------------------------------------
-- Configuration

local function keyConvarName()
    local net = Config.Network or {}
    local name = net.KeyConvar
    if type(name) ~= 'string' or Utils.Trim(name) == '' then return DEFAULT_KEY_CONVAR end
    return Utils.Trim(name)
end

local function validUrl(url)
    if url == '' or url:find(PLACEHOLDER, 1, true) then return false end
    return url:match('^https?://[^%s]+$') ~= nil
end

--- Current URL and key. Convars are read on every call so a fixed server.cfg value works after
--- `set` in the console without a restart.
---@return string|nil url, string|nil key, string|nil problem
local function resolve()
    local url = Utils.Trim(GetConvar(URL_CONVAR, ''))
    if url == '' then
        local net = Config.Network or {}
        url = Utils.Trim(type(net.Url) == 'string' and net.Url or '')
    end
    if not validUrl(url) then return nil, nil, 'no_url' end

    local key = Utils.Trim(GetConvar(keyConvarName(), ''))
    if key == '' then return nil, nil, 'no_key' end
    return url, key, nil
end

local function warnOnce(problem)
    if warned == problem then return end
    warned = problem
    if problem == 'no_url' then
        Utils.Print('error', L('console.no_url'))
    else
        Utils.Print('error', L('console.no_key', keyConvarName()))
    end
end

local function timeoutMs()
    local net = Config.Network or {}
    local ms = tonumber(net.Timeout) or 10000
    return math.floor(Utils.Clamp(ms, 1000, 60000))
end

--- True when a gateway URL and a server key are set. Prints one red console line per problem.
---@return boolean ready, string|nil code
function Api.ready()
    local _, _, problem = resolve()
    if problem then
        warnOnce(problem)
        return false, 'not_configured'
    end
    warned = nil
    return true, nil
end

---------------------------------------------------------------------------------------------------
-- Actor

--- The player this server vouches for (§6). nil when the player has no character loaded.
---@param src number
---@return table|nil { ref, name }
function Api.actor(src)
    src = tonumber(src)
    if not src or src <= 0 or not GetPlayerName(src) then return nil end
    local okRef, ref = pcall(Bridge.GetRef, src)
    if not okRef or type(ref) ~= 'string' then return nil end
    local length = utf8.len(ref)
    if not length or length < 3 or length > 128 or ref:find('[%s%c]') then return nil end
    local okName, name = pcall(Bridge.GetName, src)
    if not okName or type(name) ~= 'string' or Utils.Trim(name) == '' then name = 'Player' end
    return { ref = ref, name = name }
end

---------------------------------------------------------------------------------------------------
-- Transport

local function isRead(action, params)
    if READ_ACTIONS[action] then return true end
    if action:sub(1, 7) == 'browse.' or action:sub(1, 5) == 'dash.' then return true end
    if action == 'account.me' then return not (type(params) == 'table' and params.create) end
    return false
end

local function encodeBody(action, params, actor)
    local body = { action = action, params = params }
    if actor then body.actor = { ref = actor.ref, name = actor.name } end
    local ok, encoded = pcall(json.encode, body)
    if ok and type(encoded) == 'string' then return encoded end
    return nil
end

local function decode(text)
    if type(text) ~= 'string' or text == '' then return nil end
    local ok, value = pcall(json.decode, text)
    if ok and type(value) == 'table' then return value end
    return nil
end

local function headers(key)
    return { ['Content-Type'] = 'application/json', ['x-pulse-key'] = key }
end

--- One POST. Resolves on the response or after the configured timeout, whichever comes first.
local function request(url, key, body)
    local p = promise.new()
    local settled = false
    local function settle(status, text, errorData)
        if settled then return end
        settled = true
        p:resolve({ status = tonumber(status) or 0, body = text, errorData = errorData })
    end
    PerformHttpRequest(url, function(status, text, _, errorData)
        settle(status, text, errorData)
    end, 'POST', body, headers(key))
    SetTimeout(timeoutMs(), function() settle(0, nil, 'timeout') end)
    return Citizen.Await(p)
end

local function extraOf(envelope)
    local extra
    for k, v in pairs(envelope) do
        if type(k) == 'string' and not ENVELOPE_KEYS[k] then
            extra = extra or {}
            extra[k] = v
        end
    end
    return extra
end

local function codeForStatus(status)
    if status == 0 then return 'network' end
    if status == 401 or status == 403 then return 'unauthorized' end
    if status == 429 then return 'rate_limited' end
    if status == 502 or status == 503 or status == 504 then return 'network' end
    if status >= 500 then return 'internal' end
    return 'bad_request'
end

--- Turns a raw response into ok, dataOrCode, message, extra and whether a retry may help.
local function interpret(res)
    local status = res.status
    -- Error responses may carry the body in errorData on some server builds.
    local envelope = decode(res.body) or decode(res.errorData)

    if status >= 200 and status < 300 then
        if envelope and envelope.ok == true then
            local data = envelope.data
            if type(data) ~= 'table' then data = {} end
            return { true, data }, false
        end
        if envelope and envelope.ok == false and type(envelope.error) == 'string' then
            return { false, envelope.error, envelope.message, extraOf(envelope) }, false
        end
        return { false, 'internal', 'Unreadable gateway response' }, true
    end

    local retryable = status == 0 or status >= 500
    if envelope and envelope.ok == false and type(envelope.error) == 'string' then
        return { false, envelope.error, envelope.message, extraOf(envelope) }, retryable
    end
    return { false, codeForStatus(status), nil }, retryable
end

local function message(result)
    if type(result[3]) == 'string' and result[3] ~= '' then return result[3] end
    return Utils.ErrorText(result[2])
end

---------------------------------------------------------------------------------------------------
-- Public calls

--- Calls a gateway action and waits for the answer. Must run inside a thread (event handlers,
--- callbacks and CreateThread all are).
---@param action string
---@param params table|nil
---@param actor table|nil { ref, name } for [A] actions, nil for server-only ones
---@return boolean ok
---@return table|string dataOrCode data on success, error code on failure
---@return string|nil message
---@return table|nil extra extra error fields from the gateway (wait, until, ...)
function Api.call(action, params, actor)
    if type(action) ~= 'string' or action == '' or #action > 64 then
        return false, 'bad_request', Utils.ErrorText('bad_request')
    end
    if params == nil then params = {} end
    if type(params) ~= 'table' then return false, 'bad_request', Utils.ErrorText('bad_request') end
    if actor ~= nil and (type(actor) ~= 'table' or type(actor.ref) ~= 'string') then
        return false, 'bad_request', Utils.ErrorText('bad_request')
    end

    local url, key, problem = resolve()
    if problem then
        warnOnce(problem)
        return false, 'not_configured', Utils.ErrorText('not_configured')
    end

    if not coroutine.isyieldable() then
        Utils.Print('error', ('Api.call("%s") needs a thread (wrap it in CreateThread).'):format(action))
        return false, 'internal', Utils.ErrorText('internal')
    end

    local body = encodeBody(action, params, actor)
    if not body then
        DebugPrint(('api %s: params could not be encoded'):format(action))
        return false, 'bad_request', Utils.ErrorText('bad_request')
    end

    local attempts = isRead(action, params) and 2 or 1
    local started = GetGameTimer()
    local result, status
    for attempt = 1, attempts do
        local res = request(url, key, body)
        status = res.status
        local retryable
        result, retryable = interpret(res)
        if result[1] or not retryable or attempt == attempts then break end
        DebugPrint(('api %s: %s (HTTP %d), retrying'):format(action, tostring(result[2]), status))
        Wait(RETRY_DELAY)
    end

    if Config.Debug then
        DebugPrint(('api %s%s -> %s (HTTP %d, %d ms)'):format(
            action,
            actor and (' [' .. actor.ref .. ']') or '',
            result[1] and 'ok' or tostring(result[2]),
            status or 0,
            GetGameTimer() - started))
    end

    if result[1] then return true, result[2] end
    return false, result[2], message(result), result[4]
end

--- Sends an action without waiting for the answer (resource shutdown, drop cleanup).
---@return boolean sent
function Api.fire(action, params, actor)
    if type(action) ~= 'string' or action == '' then return false end
    local url, key, problem = resolve()
    if problem then return false end
    local body = encodeBody(action, type(params) == 'table' and params or {}, type(actor) == 'table' and actor or nil)
    if not body then return false end
    PerformHttpRequest(url, function(status)
        DebugPrint(('api %s (fire) -> HTTP %s'):format(action, tostring(status)))
    end, 'POST', body, headers(key))
    return true
end
