-- Boot (ARCHITECTURE §5): gateway handshake with retry, the startup line, the `me` and `account.create`
-- handlers and the staff command.

local RESOURCE = GetCurrentResourceName()
local VERSION = GetResourceMetadata(RESOURCE, 'version', 0) or '0.0.0'

local REFRESH = 300000              -- ms between server.hello refreshes while connected
local RETRY_MIN, RETRY_MAX = 5000, 60000
local NOT_CONFIGURED_WAIT = 30000   -- ms between checks for a key set later in the console
local ON_DEMAND_GAP = 10000         -- ms between handshakes a player's `me` can trigger
local NAME_MAX = 40

-- Failures that mean the network (not the request) is the problem.
local NETWORK_CODES = { network = true, not_configured = true, unauthorized = true, internal = true, rate_limited = true }

local helloBusy = false
local lastHello = 0
local lastCode
local announced = false

---------------------------------------------------------------------------------------------------
-- Startup line

local function phoneName()
    if type(Phone) ~= 'table' or type(Phone.Name) ~= 'function' then return 'none' end
    local ok, name = pcall(Phone.Name)
    if ok and type(name) == 'string' and name ~= '' then return name end
    return 'none'
end

local function serverLabel(server)
    if type(server) ~= 'table' then return '?' end
    local tag = type(server.tag) == 'string' and server.tag or '?'
    if type(server.name) == 'string' and server.name ~= '' then return ('%s [%s]'):format(server.name, tag) end
    return tag
end

local function announce(networkText)
    if announced then return end
    announced = true
    local brand = Config.Brand and Config.Brand.Name or 'Pulse'
    print(('^5[%s]^7 ^6%s^7 v%s | framework ^5%s^7 | inventory ^5%s^7 | phone ^5%s^7 | network %s'):format(
        RESOURCE, brand, VERSION, tostring(Bridge.Framework or 'none'), tostring(Bridge.InventoryName or 'none'),
        phoneName(), networkText))
end

---------------------------------------------------------------------------------------------------
-- Handshake

--- One server.hello. Stores the result for LiveState.Network().
---@return boolean ok, string|nil code
local function hello()
    if helloBusy then
        local current = LiveState.Network()
        return current.ok, current.error
    end
    helloBusy = true
    lastHello = GetGameTimer()
    local wasOk = LiveState.Network().ok
    local called, ok, data = pcall(Api.call, 'server.hello', {})
    helloBusy = false

    if called and ok and type(data) == 'table' and type(data.server) == 'table' then
        LiveState.SetNetwork({ ok = true, server = data.server, settings = data.settings })
        if announced and not wasOk then Utils.Print('info', L('console.ready', serverLabel(data.server))) end
        lastCode = nil
        return true, nil
    end

    local code = 'internal'
    if called and not ok and type(data) == 'string' then code = data end
    if not called then Utils.Print('error', ('server.hello failed: %s'):format(tostring(ok))) end
    local previous = LiveState.Network()
    LiveState.SetNetwork({ ok = false, error = code, server = previous.server, settings = previous.settings })
    if code ~= lastCode then
        lastCode = code
        if code ~= 'not_configured' then
            Utils.Print(code == 'unauthorized' and 'error' or 'warn', L('console.unreachable', code))
        end
    end
    return false, code
end

CreateThread(function()
    local failures = 0
    while true do
        local waitMs
        if not Api.ready() then
            LiveState.SetNetwork({ ok = false, error = 'not_configured' })
            announce('^1not configured^7')
            lastCode = 'not_configured'
            waitMs = NOT_CONFIGURED_WAIT
        else
            local ok, code = hello()
            if ok then
                failures = 0
                announce('^2' .. serverLabel(LiveState.Network().server) .. '^7')
                waitMs = REFRESH
            else
                failures = math.min(failures + 1, 8)
                announce(('^3offline (%s)^7'):format(tostring(code)))
                if code == 'unauthorized' then
                    waitMs = RETRY_MAX
                else
                    waitMs = math.min(RETRY_MAX, RETRY_MIN * 2 ^ (failures - 1))
                end
            end
        end
        Wait(math.floor(waitMs))
    end
end)

--- Network state for a player request. Retries the handshake (throttled) while it is down.
local function currentNetwork()
    if not Api.ready() then return { ok = false, error = 'not_configured' } end
    local net = LiveState.Network()
    if net.ok or helloBusy or GetGameTimer() - lastHello < ON_DEMAND_GAP then return net end
    hello()
    return LiveState.Network()
end

---------------------------------------------------------------------------------------------------
-- Handlers

-- { account: Me|nil, isAdmin, network: { ok, server, settings, error? }, accountError? }
-- Always answers, also when the network is down or not configured.
Handlers.Register('me', function(src, _, actor)
    local isAdmin = Bridge.IsAdmin(src) == true
    local net = currentNetwork()
    local account, accountError

    if actor and net.ok then
        local ok, data = Api.call('account.me', {}, actor)
        if ok then
            account = type(data.account) == 'table' and data.account or nil
        elseif NETWORK_CODES[data] then
            net = { ok = false, error = data, server = net.server, settings = net.settings }
        else
            accountError = data
        end
    end

    return Handlers.Ok({
        account = account,
        isAdmin = isAdmin,
        network = { ok = net.ok == true, server = net.server, settings = net.settings, error = net.error },
        accountError = accountError,
    })
end)

-- { name? } -> { account: Me }
Handlers.Register('account.create', function(_, params, actor)
    local ready, code = Api.ready()
    if not ready then return Handlers.Err(code) end
    if not actor then return Handlers.Err('busy') end

    local name = params.name
    if name ~= nil then
        if type(name) ~= 'string' then return Handlers.Err('bad_request') end
        name = Utils.Trim((name:gsub('%c', ' '):gsub('%s+', ' ')))
        if name == '' then
            name = nil
        else
            local length = utf8.len(name)
            if not length then return Handlers.Err('bad_request') end
            if length > NAME_MAX then return Handlers.Err('too_long') end
        end
    end

    local ok, data, message, extra = Api.call('account.me', { create = true, name = name or actor.name }, actor)
    if not ok then return Handlers.Err(data, message, extra) end
    return Handlers.Ok({ account = type(data.account) == 'table' and data.account or nil })
end)

---------------------------------------------------------------------------------------------------
-- Staff command

local adminCommand = type(Config.Admin) == 'table' and Config.Admin.Command or nil

if type(adminCommand) == 'string' and adminCommand ~= '' then
    RegisterCommand(adminCommand, function(src)
        src = tonumber(src) or 0
        if src <= 0 then
            print(('[%s] /%s opens the staff panel in game.'):format(RESOURCE, adminCommand))
            return
        end
        if not Bridge.IsAdmin(src) then
            Bridge.Notify(src, Utils.ErrorText('forbidden'), 'error')
            return
        end
        TriggerClientEvent('nayzeee-streamer:client:openAdmin', src)
    end, false)

    -- Chat suggestion for staff only, so other players don't see the command.
    Bridge.OnPlayerLoaded(function(src)
        if Bridge.IsAdmin(src) then
            TriggerClientEvent('chat:addSuggestion', src, '/' .. adminCommand, L('commands.admin'))
        end
    end)
end
