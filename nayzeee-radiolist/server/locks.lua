--[[
    NAYZEEE RADIO LIST · locked channels + join requests (server)

    The owner (whoever opened the channel, then the longest-serving member)
    or an admin can lock a channel:
      approve   joining sends a request to the owner, who accepts or denies
      password  joining needs /radiopass <channel> <password>
    A blocked player stays on the channel they were on (pma-voice is moved
    back before anyone sees a join). Locks clear when the channel empties.

      /channellock [off | approve | password <pw>]     /radiopass <ch> <pw>
      /radioknock <ch>    /radioaccept <id>    /radiodeny <id>
      nzrl:s:chan (op, data)   panel actions (lock, accept, deny, kick, info)
]]

local C = Config.Locks or {}
if not C.enabled then
    function RL.LockMode() return nil end
    function RL.AllowInto() end
    function RL.ChanInfo(src) TriggerClientEvent('nzrl:c:chaninfo', src, false) end
    return
end

local Locks = {}     -- [key] = { mode, pass, allow = { [src] = true }, req = { [src] = expires } }
local tries = {}     -- [src] = { n, until } password attempts

local function notify(src, msg, kind) TriggerClientEvent('nzrl:c:notify', src, msg, kind or 'inform') end

function RL.LockMode(key)
    local l = Locks[key]
    return l and l.mode or nil
end

-- admins moving a player into a locked channel let them in
function RL.AllowInto(key, src)
    if Locks[key] then Locks[key].allow[src] = true end
end

local function isOwner(src, key)
    local c = RL.Channels[key]
    return (c and c.owner == src) or Bridge.IsAdmin(src)
end

-- ── panel data for one player ───────────────────────────────────────
local function info(src)
    local key = RL.PlayerKey[src]
    if not key then return TriggerClientEvent('nzrl:c:chaninfo', src, false) end
    local l, c = Locks[key], RL.Channels[key]
    local owner = isOwner(src, key)
    local reqs = {}
    if owner and l then
        local now = os.time()
        for id, exp in pairs(l.req) do
            if exp > now and GetPlayerName(id) then
                reqs[#reqs + 1] = { id = id, name = (RL.Info[id] and RL.Info[id].name) or GetPlayerName(id), left = exp - now }
            else
                l.req[id] = nil
            end
        end
    end
    local def = NZRL.Def(c.ch)
    TriggerClientEvent('nzrl:c:chaninfo', src, {
        key = key, owner = c.owner, isOwner = owner, lock = l and l.mode or false,
        lockable = not (def and def.lockable == false), requests = reqs,
        ownerName = c.owner and RL.Info[c.owner] and RL.Info[c.owner].name or nil,
    })
end
RL.ChanInfo = info

local function pushOwner(key)
    local c = RL.Channels[key]
    if c and c.owner then info(c.owner) end
end

-- ── join check (runs before anyone is moved) ────────────────────────
local function request(src, key)
    local l = Locks[key]
    if not l or l.mode ~= 'approve' then return false end
    if l.req[src] and l.req[src] > os.time() then return true end
    l.req[src] = os.time() + (C.requestSeconds or 60)
    local c = RL.Channels[key]
    local name = (RL.Info[src] and RL.Info[src].name) or GetPlayerName(src)
    if c and c.owner then
        TriggerClientEvent('nzrl:c:req', c.owner, key, { id = src, name = name, ttl = C.requestSeconds or 60 })
        notify(c.owner, L('lock_request', name, src, Config.Commands.accept, src), 'inform')
        pushOwner(key)
    end
    RL.Log('locks', 'Join request', { RL.Who(src), '**Channel:** ' .. key }, 'blue')
    return true
end

RL.On('enter', function(src, key)
    local l = Locks[key]
    if not l or l.allow[src] then return true end
    if Bridge.IsAdmin(src) and Config.Admin.bypassRestrictions then return true end
    if l.mode == 'password' then
        notify(src, L('lock_password', RL.Meta(key).label, Config.Commands.pass, key), 'error')
    else
        request(src, key)
        notify(src, L('lock_asked', RL.Meta(key).label), 'inform')
    end
    return false
end)

RL.On('left', function(_, key, emptied)
    if emptied then Locks[key] = nil end
end)

-- ── actions ─────────────────────────────────────────────────────────
local function setLock(src, mode, pass)
    local key = RL.PlayerKey[src]
    if not key then return notify(src, L('chan_need'), 'error') end
    if not isOwner(src, key) then return notify(src, L('lock_owner'), 'error') end
    local def = NZRL.Def(RL.Channels[key].ch)
    if def and def.lockable == false and not Bridge.IsAdmin(src) then return notify(src, L('chan_locked'), 'error') end

    if mode == 'off' then
        Locks[key] = nil
    elseif mode == 'password' then
        pass = NZRL.Clean(pass or '', C.maxPassword or 24)
        if pass == '' then return notify(src, L('lock_need_pass'), 'error') end
        Locks[key] = { mode = 'password', pass = pass, allow = {}, req = {} }
    else
        Locks[key] = { mode = 'approve', allow = {}, req = {} }
    end
    -- everyone already on the channel stays allowed
    if Locks[key] then
        for m in pairs(RL.Channels[key].members) do Locks[key].allow[m] = true end
    end
    RL.PushMeta(key)
    for m in pairs(RL.Channels[key].members) do notify(m, L('lock_' .. (mode == 'off' and 'off' or mode == 'password' and 'pw' or 'on'), RL.Meta(key).label), 'inform') end
    RL.Log('locks', 'Channel ' .. (mode == 'off' and 'unlocked' or 'locked (' .. mode .. ')'), { RL.Who(src), '**Channel:** ' .. key }, mode == 'off' and 'grey' or 'blue')
    info(src)
end

local function answer(src, target, yes)
    target = tonumber(target)
    local key = RL.PlayerKey[src]
    if not key or not target then return notify(src, L('chan_need'), 'error') end
    if not isOwner(src, key) then return notify(src, L('lock_owner'), 'error') end
    local l = Locks[key]
    if not l or not l.req[target] then return notify(src, L('lock_no_req'), 'error') end
    l.req[target] = nil
    if yes then
        l.allow[target] = true
        pcall(function() RL.Voice():setPlayerRadio(target, RL.Channels[key].ch) end)
        notify(target, L('lock_accepted', RL.Meta(key).label), 'success')
    else
        notify(target, L('lock_denied', RL.Meta(key).label), 'error')
    end
    RL.Log('locks', yes and 'Request accepted' or 'Request denied', { '**Owner:** ' .. RL.Who(src), '**Player:** ' .. RL.Who(target), '**Channel:** ' .. key }, yes and 'teal' or 'red')
    info(src)
end

local function ownerKick(src, target)
    target = tonumber(target)
    local key = RL.PlayerKey[src]
    if not key or not target or RL.PlayerKey[target] ~= key or target == src then return end
    if not isOwner(src, key) then return notify(src, L('lock_owner'), 'error') end
    if not Locks[key] and not Bridge.IsAdmin(src) then return notify(src, L('lock_kick_need'), 'error') end
    if Locks[key] then Locks[key].allow[target] = nil end
    pcall(function() RL.Voice():setPlayerRadio(target, 0) end)
    notify(target, L('lock_kicked', RL.Meta(key).label), 'error')
    RL.Log('locks', 'Owner removed a player', { '**Owner:** ' .. RL.Who(src), '**Player:** ' .. RL.Who(target), '**Channel:** ' .. key }, 'red')
end

-- ── commands ────────────────────────────────────────────────────────
RegisterCommand(Config.Commands.lock, function(src, args)
    if src <= 0 then return end
    local a = (args[1] or ''):lower()
    if a == 'off' or a == 'open' or a == 'unlock' then return setLock(src, 'off') end
    if a == 'password' or a == 'pass' or a == 'pw' then return setLock(src, 'password', table.concat(args, ' ', 2)) end
    if a == '' then
        local key = RL.PlayerKey[src]
        return setLock(src, (key and Locks[key]) and 'off' or 'approve')
    end
    setLock(src, 'approve')
end, false)

RegisterCommand(Config.Commands.pass, function(src, args)
    if src <= 0 then return end
    local ch, pass = tonumber(args[1]), table.concat(args, ' ', 2)
    local key = ch and NZRL.Key(ch)
    local l = key and Locks[key]
    if not l or l.mode ~= 'password' then return notify(src, L('lock_not_pw'), 'error') end
    local t = tries[src]
    if t and t.n >= 3 and t.untilT > os.time() then return notify(src, L('cooldown', t.untilT - os.time()), 'error') end
    if NZRL.Clean(pass, C.maxPassword or 24) ~= l.pass then
        tries[src] = { n = (t and t.untilT > os.time() and t.n or 0) + 1, untilT = os.time() + 30 }
        return notify(src, L('lock_wrong'), 'error')
    end
    tries[src] = nil
    l.allow[src] = true
    pcall(function() RL.Voice():setPlayerRadio(src, RL.Channels[key].ch) end)
end, false)

RegisterCommand(Config.Commands.knock, function(src, args)
    if src <= 0 then return end
    local ch = tonumber(args[1])
    local key = ch and NZRL.Key(ch)
    if not key or not request(src, key) then return notify(src, L('lock_not_approve'), 'error') end
    notify(src, L('lock_asked', RL.Meta(key).label), 'inform')
end, false)

RegisterCommand(Config.Commands.accept, function(src, args) if src > 0 then answer(src, args[1], true) end end, false)
RegisterCommand(Config.Commands.deny, function(src, args) if src > 0 then answer(src, args[1], false) end end, false)

-- panel
local busy = {}
RegisterNetEvent('nzrl:s:chan', function(op, data)
    local src = source
    local now = GetGameTimer()
    if (busy[src] or 0) > now then return end
    busy[src] = now + 250
    data = type(data) == 'table' and data or {}
    if op == 'info' then info(src)
    elseif op == 'lock' then setLock(src, ({ off = 'off', approve = 'approve', password = 'password' })[data.mode] or 'approve', data.pass)
    elseif op == 'accept' then answer(src, data.id, true)
    elseif op == 'deny' then answer(src, data.id, false)
    elseif op == 'kick' then ownerKick(src, data.id) end
end)

AddEventHandler('playerDropped', function()
    local src = source
    tries[src], busy[src] = nil, nil
    for _, l in pairs(Locks) do l.req[src], l.allow[src] = nil, nil end
end)

-- ownership changed (owner left) → tell the new owner about requests
RL.On('left', function(_, key, emptied)
    if not emptied and Locks[key] then pushOwner(key) end
end)
