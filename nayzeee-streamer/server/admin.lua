-- Staff actions (ARCHITECTURE §2.2 "Reports and admin", §5.3). Every handler checks Bridge.IsAdmin first.
-- admin.* gateway calls are server-only (no actor); admin.give_sparks credits through sparks.credit with
-- the admin as actor and the target accountId.

-- server/*.lua load in alphabetical order, so this file runs before handlers.lua. This early Register
-- lets every file that loads before the router register at load time; handlers.lua replaces it with
-- the full version and keeps the same registry table.
Handlers = Handlers or {}
Handlers.registry = Handlers.registry or {}
if not Handlers.Register then
    function Handlers.Register(action, fn)
        if type(action) ~= 'string' or action == '' or type(fn) ~= 'function' then return false end
        Handlers.registry[action] = fn
        return true
    end
end

local UUID = '^%x%x%x%x%x%x%x%x%-%x%x%x%x%-%x%x%x%x%-%x%x%x%x%-%x%x%x%x%x%x%x%x%x%x%x%x$'
local REASON_MAX = 200
local SEARCH_MAX = 64
local CREDIT_MAX = 10000000
local REPORT_FILTERS = { open = true, reviewed = true, dismissed = true, actioned = true }
local REPORT_STATUSES = { reviewed = true, dismissed = true, actioned = true }

---------------------------------------------------------------------------------------------------
-- Helpers

local function uuid(value)
    if type(value) ~= 'string' then return nil end
    value = Utils.Trim(value):lower()
    if not value:match(UUID) then return nil end
    return value
end

--- Optional text: ok + value (nil when empty), or false when invalid / too long.
local function optionalText(value, max)
    if value == nil then return true, nil end
    if type(value) ~= 'string' then return false end
    value = Utils.Trim((value:gsub('%c', ' ')))
    if value == '' then return true, nil end
    local length = utf8.len(value)
    if not length or length > max then return false end
    return true, value
end

local function audit(src, what)
    local ok, name = pcall(Bridge.GetName, src)
    Utils.Print('info', ('staff %s (%s): %s'):format(ok and name or '?', tostring(src), what))
end

local function call(action, params, actor)
    local ok, data, message, extra = Api.call(action, params, actor)
    if ok then return Handlers.Ok(data) end
    return Handlers.Err(data, message, extra)
end

local function register(action, fn)
    Handlers.Register(action, function(src, params, actor)
        if not Bridge.IsAdmin(src) then return Handlers.Err('forbidden') end
        local ready, code = Api.ready()
        if not ready then return Handlers.Err(code) end
        return fn(src, params, actor)
    end)
end

---------------------------------------------------------------------------------------------------
-- Handlers

-- {} -> { streams: (StreamCard & { reports })[] }
register('admin.streams', function()
    return call('admin.streams', {})
end)

-- { streamId, reason? } -> gateway data. The streamer on this server gets forceEnd.
register('admin.end_stream', function(src, params)
    local streamId = uuid(params.streamId)
    local okReason, reason = optionalText(params.reason, REASON_MAX)
    if not streamId or not okReason then return Handlers.Err('bad_request') end
    reason = reason or 'admin'

    local result = call('admin.end_stream', { streamId = streamId, reason = reason })
    if not result.ok then return result end

    LiveState.DropStream(streamId)
    local target = LiveState.FindStreamer(streamId)
    if target then
        LiveState.ClearStreamer(target)
        TriggerClientEvent('nayzeee-streamer:client:forceEnd', target, { reason = 'admin' })
    end
    audit(src, ('ended stream %s (%s)'):format(streamId, reason))
    return result
end)

-- { accountId, banned, reason? }
register('admin.ban', function(src, params)
    local accountId = uuid(params.accountId)
    local okReason, reason = optionalText(params.reason, REASON_MAX)
    if not accountId or type(params.banned) ~= 'boolean' or not okReason then return Handlers.Err('bad_request') end

    local result = call('admin.ban', { accountId = accountId, banned = params.banned, reason = reason })
    if result.ok then
        audit(src, ('%s account %s%s'):format(params.banned and 'banned' or 'unbanned', accountId,
            reason and (' (' .. reason .. ')') or ''))
    end
    return result
end)

-- { status? } -> { reports }
register('admin.reports', function(_, params)
    local status = params.status
    if status == '' then status = nil end
    if status ~= nil and not REPORT_FILTERS[status] then return Handlers.Err('bad_request') end
    return call('admin.reports', { status = status })
end)

-- { id, status }
register('admin.report_update', function(src, params)
    local id = uuid(params.id)
    if not id or not REPORT_STATUSES[params.status] then return Handlers.Err('bad_request') end

    local result = call('admin.report_update', { id = id, status = params.status })
    if result.ok then audit(src, ('marked report %s %s'):format(id, params.status)) end
    return result
end)

-- { accountId, verified?, partner? } (network admin servers only; the gateway enforces it)
register('admin.verify', function(src, params)
    local accountId = uuid(params.accountId)
    local verified, partner = params.verified, params.partner
    if not accountId then return Handlers.Err('bad_request') end
    if verified ~= nil and type(verified) ~= 'boolean' then return Handlers.Err('bad_request') end
    if partner ~= nil and type(partner) ~= 'boolean' then return Handlers.Err('bad_request') end
    if verified == nil and partner == nil then return Handlers.Err('bad_request') end

    local result = call('admin.verify', { accountId = accountId, verified = verified, partner = partner })
    if result.ok then
        audit(src, ('set account %s verified=%s partner=%s'):format(accountId, tostring(verified), tostring(partner)))
    end
    return result
end)

-- { q } -> { accounts }
register('admin.lookup', function(_, params)
    local okQuery, q = optionalText(params.q, SEARCH_MAX)
    if not okQuery or not q then return Handlers.Err('bad_request') end
    return call('admin.lookup', { q = q })
end)

-- { accountId, amount } -> { sparks } (the target's new balance)
register('admin.give_sparks', function(src, params, actor)
    local accountId = uuid(params.accountId)
    if not accountId then return Handlers.Err('bad_request') end
    local amount = Utils.PositiveInt(params.amount, CREDIT_MAX)
    if not amount or tonumber(params.amount) ~= amount then return Handlers.Err('invalid_amount') end
    if not actor then return Handlers.Err('busy') end

    local result = call('sparks.credit', { amount = amount, reason = 'admin', accountId = accountId }, actor)
    if result.ok then audit(src, ('gave %d Sparks to account %s'):format(amount, accountId)) end
    return result
end)
