--[[
    NAYZEEE RADIO LIST · player commands
      /radioname [name]     /callsign [cs]     /channelname [name]
]]

local function notify(src, msg, kind)
    TriggerClientEvent('nzrl:c:notify', src, msg, kind or 'inform')
end

local cooldowns = {}
local function onCooldown(src, what, seconds)
    local key = what .. src
    local now = os.time()
    local left = (cooldowns[key] or 0) - now
    if left > 0 then
        notify(src, L('cooldown', left), 'error')
        return true
    end
    cooldowns[key] = now + (seconds or 0)
    return false
end

AddEventHandler('playerDropped', function()
    local src = source
    cooldowns['name' .. src], cooldowns['cs' .. src], cooldowns['chan' .. src] = nil, nil, nil
end)

local function argText(raw, cmd)
    return raw:sub(#cmd + 2)
end

local function blocked(text)
    local lower = text:lower()
    for _, word in ipairs(Config.Names.blacklist or {}) do
        if lower:find(word:lower(), 1, true) then return true end
    end
    return false
end

-- ── /radioname ──────────────────────────────────────────────────────
RegisterCommand(Config.Commands.name, function(src, _, raw)
    if src <= 0 then return end
    local N = Config.Names
    if not N.allowCustom then return notify(src, L('name_disabled'), 'error') end

    local fw = Bridge.Info(src)
    if N.lockOnDuty and RL.UsesCallsign(fw) and fw.duty then
        return notify(src, L('name_on_duty'), 'error')
    end

    local name = NZRL.Clean(argText(raw, Config.Commands.name), N.maxLength)
    if name == '' then
        if onCooldown(src, 'name', N.cooldown) then return end
        RL.SetCustomName(src, nil)
        RL.Refresh(src)
        return notify(src, L('name_reset'), 'success')
    end
    local len = NZRL.Len(name)
    if len < N.minLength then return notify(src, L('name_short', N.minLength), 'error') end
    if len > N.maxLength then return notify(src, L('name_long', N.maxLength), 'error') end
    if blocked(name) and not Bridge.IsAdmin(src) then return notify(src, L('name_blocked'), 'error') end
    if onCooldown(src, 'name', N.cooldown) then return end

    RL.SetCustomName(src, name)
    RL.Refresh(src)
    notify(src, L('name_set', name), 'success')
end, false)

-- ── /callsign ───────────────────────────────────────────────────────
if Config.Callsign.enabled then
    RegisterCommand(Config.Commands.callsign, function(src, _, raw)
        if src <= 0 then return end
        local C = Config.Callsign
        local fw = Bridge.Info(src)
        if not fw or not fw.job or not C.jobs[fw.job] then return notify(src, L('cs_denied'), 'error') end

        local cs = NZRL.Clean(argText(raw, Config.Commands.callsign), C.maxLength):upper()
        if NZRL.Len(cs) > C.maxLength then return notify(src, L('cs_long', C.maxLength), 'error') end
        if onCooldown(src, 'cs', 3) then return end

        RL.SetCallsign(src, cs ~= '' and cs or nil)
        Bridge.SetCallsignMeta(src, cs ~= '' and cs or nil)
        RL.Refresh(src)
        notify(src, cs ~= '' and L('cs_set', cs) or L('cs_reset'), 'success')
    end, false)
end

-- ── /channelname ────────────────────────────────────────────────────
RegisterCommand(Config.Commands.channelName, function(src, _, raw)
    if src <= 0 then return end
    local C = Config.ChannelNames
    local admin = Bridge.IsAdmin(src)
    if not C.allowPlayers and not admin then return notify(src, L('chan_disabled'), 'error') end

    local key = RL.PlayerKey[src]
    if not key then return notify(src, L('chan_need'), 'error') end
    local def = NZRL.Def(RL.Channels[key].ch)
    if def and def.lockName and not admin then return notify(src, L('chan_locked'), 'error') end

    local name = NZRL.Clean(argText(raw, Config.Commands.channelName), C.maxLength)
    if NZRL.Len(name) > C.maxLength then return notify(src, L('chan_long', C.maxLength), 'error') end
    if name ~= '' and blocked(name) and not admin then return notify(src, L('name_blocked'), 'error') end
    local okHook, allowed = pcall(ServerConfig.CanRenameChannel, src, RL.Channels[key].ch, name)
    if okHook and allowed == false then return notify(src, L('no_perm'), 'error') end
    if not admin and onCooldown(src, 'chan', C.cooldown) then return end

    RL.SetChannelName(key, name ~= '' and name or nil)
    RL.Fire('renamed', src, key, name)
    local who = RL.Info[src] and RL.Info[src].name or GetPlayerName(src)
    for member in pairs(RL.Channels[key].members) do
        notify(member, name ~= '' and L('chan_set', who, name) or L('chan_reset'), 'inform')
    end
end, false)
