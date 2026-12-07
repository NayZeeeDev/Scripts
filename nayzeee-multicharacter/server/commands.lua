if not NAYZEEE_LOCK_OK then return end

local T = NZ.T
local ADMIN = ServerConfig.AdminAce

local function reply(src, msg, kind)
    if src <= 0 then print('[nzm] ' .. msg) else TriggerClientEvent('nzm:client:notify', src, msg, kind or 'info') end
end

--[[
    AdminOps: the admin internals shared by the /mc_ commands and the admin panel (server/admin.lua).
    Every function trusts its caller to have checked the ACE; they validate their own arguments.
]]
AdminOps = {}

-- License the admin log stores for src (console = 'console')
function AdminOps.License(src)
    if not src or src <= 0 then return 'console' end
    return GetPlayerIdentifierByType(src, 'license') or ('id:' .. tostring(src))
end

-- Write action -> multichar_admin_log + Discord log (event defaults to 'admin')
function AdminOps.Audit(src, action, target, details, event)
    local enc = nil
    if details ~= nil then
        local ok, j = pcall(json.encode, details)
        enc = ok and j or nil
    end
    MySQL.insert('INSERT INTO `multichar_admin_log` (admin, action, target, details, at) VALUES (?, ?, ?, ?, ?)', {
        AdminOps.License(src):sub(1, 64), tostring(action):sub(1, 32), target ~= nil and tostring(target):sub(1, 96) or nil, enc, os.time(),
    })
    local fields = { { 'Action', action } }
    if target ~= nil then fields[#fields + 1] = { 'Target', tostring(target) } end
    if type(details) == 'table' then
        local keys = {}
        for k in pairs(details) do keys[#keys + 1] = tostring(k) end
        table.sort(keys)
        for _, k in ipairs(keys) do
            local v = details[k]
            if type(v) == 'table' then local ok, j = pcall(json.encode, v) v = ok and j or '?' end
            fields[#fields + 1] = { k, tostring(v) }
        end
    end
    Logs.Send(event or 'admin', src, fields)
end

-- "12" / 12 (online server id) or a raw owner key (license). Returns owner, onlineSrc|nil
function AdminOps.Target(target)
    local n = tonumber(target)
    local id = n and math.tointeger(n)
    if id and id > 0 and GetPlayerName(id) then return Bridge.Owner(id), id end
    if type(target) == 'string' then
        target = NZ.Trim(target)
        if #target >= 8 and #target <= 64 and target:match('^[%w:_%-]+$') then
            return Bridge.NormOwner and Bridge.NormOwner(target) or target, nil
        end
    end
end

function AdminOps.SetExtra(src, owner, extra)
    extra = math.max(0, math.floor(extra))
    DB.SetExtra(owner, extra)
    AdminOps.Audit(src, 'setSlots', owner, { extra = extra }, 'slots')
    return extra
end

function AdminOps.AddExtra(src, owner, amount)
    amount = math.floor(amount)
    local extra = DB.AddExtra(owner, amount)
    AdminOps.Audit(src, 'addSlots', owner, { amount = amount, extra = extra }, 'slots')
    return extra
end

-- Redeem code: [%w-_] up to 64 chars, 1-5 slots, 1-10000 uses. Upserts. Returns code or nil, msgKey
function AdminOps.SaveCode(src, code, slots, uses)
    code = NZ.Trim(type(code) == 'string' and code or '')
    if code == '' or #code > 64 or not code:match('^[%w%-_]+$') then return nil, 't_invalid' end
    slots, uses = math.tointeger(tonumber(slots) or 0), math.tointeger(tonumber(uses or 1) or 0)
    if not slots or slots < 1 or slots > 5 or not uses or uses < 1 or uses > 10000 then return nil, 't_invalid' end
    MySQL.insert.await([[INSERT INTO `multichar_codes` (code, slots, uses, used, created_at) VALUES (?, ?, ?, 0, ?)
        ON DUPLICATE KEY UPDATE slots = VALUES(slots), uses = VALUES(uses)]], { code, slots, uses, os.time() })
    AdminOps.Audit(src, 'createCode', code, { slots = slots, uses = uses })
    return code
end

-- Delete a character everywhere. Refused while somebody is PLAYING it (force-relog them first).
-- Returns true or false, msgKey
-- permanent = true skips the archive (deleted for good right away)
function AdminOps.DeleteCharacter(src, charId, permanent)
    if not Validate.Id(charId) then return false, 'not_found' end
    if Sessions.Playing(charId) then return false, 'a_char_playing' end
    local found = Bridge.FetchByIds({ charId })[1]
    if not found and not DB.Get(charId) then return false, 'not_found' end
    local ok, msg
    if permanent then
        local pok, done = pcall(Bridge.Delete, 0, charId)
        if not pok then print(('^1[nzm] admin delete failed: %s^0'):format(done)) end
        ok = pok and done
        if ok then DB.Delete(charId) Squads.Purge(charId) Weapons.Forget(charId) end
        msg = 't_error'
    else
        ok, msg = Archive.Delete(0, charId, found, src > 0 and AdminOps.License(src) or 'console')
    end
    if not ok then return false, msg or 't_error' end
    for _, s in pairs(Sessions) do                    -- drop it from any open lobby list
        local c = s.byId and s.byId[charId]
        if c then
            s.byId[charId] = nil
            if s.bySlot and s.bySlot[c.slot] == c then s.bySlot[c.slot] = nil end
            if s.raw then s.raw[charId] = nil end
        end
    end
    AdminOps.Audit(src, permanent and 'purge' or 'delete', charId, { name = found and Characters.Name(found) or nil, archived = (not permanent and Archive.Enabled()) or nil })
    Logs.Send('deleted', src, { { 'Character', found and Characters.Name(found) or '-' }, { 'ID', charId }, { 'By', 'admin' } })
    return true
end

-- Disable / enable a character (live lobbies updated). Returns true or false, msgKey
function AdminOps.SetDisabled(src, charId, disabled)
    if not Validate.Id(charId) then return false, 'not_found' end
    local owner = Characters.OwnerOf(charId)
    if not owner then
        local c = Bridge.FetchByIds({ charId })[1]
        if not c then return false, 'not_found' end
        owner = c.owner or 'unknown'
    end
    DB.Ensure(charId, owner)
    DB.Set(charId, 'disabled', disabled)
    for _, s in pairs(Sessions) do
        if s.byId and s.byId[charId] then s.byId[charId].disabled = disabled end
    end
    Squads.Notify(charId)
    AdminOps.Audit(src, disabled and 'disable' or 'enable', charId)
    return true
end

-- ── player: relog ─────────────────────────────────────────────────────────
local rc = Config.Relog.command
if rc.enabled then
    lib.addCommand(rc.name, { help = T('c_relog') }, function(src)
        if src <= 0 then return end
        if rc.ace and not IsPlayerAceAllowed(src, rc.ace) then return end
        Relog(src, false)
    end)
end

-- ── admin: slots ──────────────────────────────────────────────────────────
lib.addCommand('mc_setslots', {
    help = T('c_setslots'), restricted = ADMIN,
    params = { { name = 'target', type = 'string', help = 'Server id or license' }, { name = 'extra', type = 'number', help = 'Extra slots' } },
}, function(src, args)
    local owner = AdminOps.Target(args.target)
    if not owner then return reply(src, T('not_found'), 'error') end
    AdminOps.SetExtra(src, owner, args.extra)
    reply(src, T('done'), 'success')
end)

lib.addCommand('mc_addslots', {
    help = T('c_addslots'), restricted = ADMIN,
    params = { { name = 'target', type = 'string', help = 'Server id or license' }, { name = 'amount', type = 'number', help = 'Slots to add (negative removes)' } },
}, function(src, args)
    local owner = AdminOps.Target(args.target)
    if not owner then return reply(src, T('not_found'), 'error') end
    local extra = AdminOps.AddExtra(src, owner, args.amount)
    reply(src, T('done') .. (' (%s)'):format(extra), 'success')
end)

lib.addCommand('mc_slotsinfo', {
    help = T('c_slotsinfo'), restricted = ADMIN,
    params = { { name = 'id', type = 'playerId', help = 'Server id' } },
}, function(src, args)
    local owner = Bridge.Owner(args.id)
    local total, info = Slots.Get(args.id, owner)
    reply(src, ('%s: %s slots (base %s from %s, +%s granted, cap %s)'):format(GetPlayerName(args.id), total, info.base, info.source, info.extra, info.max))
end)

-- Redeem code players type in Settings > Account
lib.addCommand('mc_code', {
    help = T('c_code'), restricted = ADMIN,
    params = {
        { name = 'code', type = 'string', help = 'Code (letters, numbers, - and _)' },
        { name = 'slots', type = 'number', help = 'Extra slots per redemption' },
        { name = 'uses', type = 'number', help = 'Total redemptions (one per player)', optional = true },
    },
}, function(src, args)
    local code, err = AdminOps.SaveCode(src, tostring(args.code), math.floor(args.slots), math.floor(args.uses or 1))
    if not code then return reply(src, T(err), 'error') end
    reply(src, T('done'), 'success')
end)

-- ── admin: characters ─────────────────────────────────────────────────────
lib.addCommand('mc_delchar', {
    help = T('c_delchar'), restricted = ADMIN,
    params = { { name = 'charid', type = 'string', help = 'ESX identifier (char1:xxx) or citizenid' } },
}, function(src, args)
    local ok, err = AdminOps.DeleteCharacter(src, args.charid)
    reply(src, ok and T('done') or T(err == 'a_char_playing' and 't_relog_busy' or err), ok and 'success' or 'error')
end)

local function toggle(disabled)
    return function(src, args)
        local ok, err = AdminOps.SetDisabled(src, args.charid, disabled)
        reply(src, ok and T('done') or T(err), ok and 'success' or 'error')
    end
end

lib.addCommand('mc_disable', {
    help = T('c_disable'), restricted = ADMIN,
    params = { { name = 'charid', type = 'string', help = 'Character id' } },
}, toggle(true))

lib.addCommand('mc_enable', {
    help = T('c_enable'), restricted = ADMIN,
    params = { { name = 'charid', type = 'string', help = 'Character id' } },
}, toggle(false))

lib.addCommand('mc_forcerelog', {
    help = T('c_forcerelog'), restricted = ADMIN,
    params = { { name = 'id', type = 'playerId', help = 'Server id' } },
}, function(src, args)
    local ok = Relog(args.id, true)
    if ok then AdminOps.Audit(src, 'relog', args.id) end
    reply(src, ok and T('done') or T('t_relog_busy'), ok and 'success' or 'error')
end)

-- ── admin: scene building ─────────────────────────────────────────────────
lib.addCommand('mc_coords', { help = T('c_coords'), restricted = ADMIN }, function(src)
    if src > 0 then TriggerClientEvent('nzm:client:coords', src) end
end)

lib.addCommand('mc_lobby', {
    help = T('c_lobby'), restricted = ADMIN,
    params = { { name = 'theme', type = 'string', help = table.concat(NZ.ThemeIds(), ' | ') } },
}, function(src, args)
    if src <= 0 then return end
    if not NZ.Theme(args.theme) then return reply(src, T('not_found') .. ': ' .. table.concat(NZ.ThemeIds(), ', '), 'error') end
    TriggerClientEvent('nzm:client:editor', src, args.theme)
end)

-- Wake-up bed tuning: lie where the player should lie, the client copies a Config.WakeUp.bedProps entry
lib.addCommand('mc_bed', { help = T('c_bed'), restricted = ADMIN }, function(src)
    if src > 0 then TriggerClientEvent('nzm:client:bed', src) end
end)

-- ── install doctor ────────────────────────────────────────────────────────
-- Catches the setup mistakes that break multicharacter scripts. Runs on start (Config.Doctor) and with /mc_doctor.
-- Returns { { level = 'ok'|'warn'|'error', text } ... } (admin panel 'doctor')
function AdminOps.Doctor()
    local problems, notes = {}, {}

    if NZ.Framework == 'none' then problems[#problems + 1] = 'No framework found (es_extended, qb-core or qbx_core).' end
    for _, dep in ipairs({ 'ox_lib', 'oxmysql' }) do
        if GetResourceState(dep) ~= 'started' then problems[#problems + 1] = dep .. ' is not started before this resource.' end
    end
    for _, res in ipairs(ServerConfig.Conflicts) do
        local st = GetResourceState(res)
        if st == 'started' or st == 'starting' then problems[#problems + 1] = ('"%s" is running. Stop or remove it; two multicharacters fight over the same player.'):format(res) end
    end

    if NZ.IsESX and Bridge.Ready then
        local deadline = GetGameTimer() + 10000
        while not Bridge.Ready() and GetGameTimer() < deadline do Wait(200) end
        local mc = Bridge.MulticharEnabled and Bridge.MulticharEnabled()
        if mc == false then
            problems[#problems + 1] = 'ESX multicharacter mode is OFF. In es_extended config set Config.Multichar = true, then restart.'
        elseif mc == nil then
            notes[#notes + 1] = 'Could not read ESX Config.Multichar. Make sure it is true.'
        end
    elseif NZ.IsQbox then
        notes[#notes + 1] = 'Qbox: set characters.useExternalCharacters = true in qbx_core/config/client.lua.'
    end

    -- config sanity
    if not NZ.Theme(Config.Scene.defaultTheme) then problems[#problems + 1] = ('Config.Scene.defaultTheme "%s" is not in config/themes.lua.'):format(tostring(Config.Scene.defaultTheme)) end
    for job, id in pairs(Config.Scene.autoByJob or {}) do
        if not NZ.Theme(id) then notes[#notes + 1] = ('Config.Scene.autoByJob.%s -> unknown theme "%s".'):format(job, id) end
    end
    for id, th in pairs(Config.LobbyThemes) do
        if th.mood and not NZ.MoodById(th.mood) then notes[#notes + 1] = ('Theme "%s" uses unknown mood "%s".'):format(id, th.mood) end
    end
    if Config.Pets.enabled and Config.Pets.access == 'bridge' then
        notes[#notes + 1] = 'Config.Pets.access = "bridge": link your pet script in bridge/server/pets.lua (PetBridge.Owned).'
    end

    -- housing scripts that teleport into the last property on join fight the spawn selector
    if Config.Housing and Config.Housing.enabled ~= false then
        local lastProperty = {
            { 'vms_housing', 'Config.TeleportToLastPropertyOnJoin' },
            { 'rtx_housing', 'Config.LastPropertyTeleport' },
            { 'bcs_housing', 'Config.EnableLastProperty' },
        }
        for _, lp in ipairs(lastProperty) do
            if GetResourceState(lp[1]) == 'started' and (not Config.Housing.systems or Config.Housing.systems[lp[1]]) then
                notes[#notes + 1] = ('%s: set %s = false in its config so the spawn selector decides where players wake up.'):format(lp[1], lp[2])
            end
        end
    end

    if ServerConfig.Logs.enabled and GetConvar(ServerConfig.Logs.convar, '') == '' then
        notes[#notes + 1] = ('Logs are enabled but the "%s" convar is empty.'):format(ServerConfig.Logs.convar)
    end
    if ServerConfig.Tebex.enabled and GetConvar(ServerConfig.Tebex.convar, '') == '' then
        notes[#notes + 1] = ('Tebex redeem is enabled but "%s" is not set.'):format(ServerConfig.Tebex.convar)
    end
    if Config.Slots.discord.enabled and GetConvar(ServerConfig.DiscordTokenConvar, '') == '' then
        notes[#notes + 1] = ('Discord role slots are enabled but "%s" is not set.'):format(ServerConfig.DiscordTokenConvar)
    end
    if Profiles.Enabled() and GetConvar(ServerConfig.DiscordTokenConvar, '') == '' then
        notes[#notes + 1] = ('Discord avatars are enabled but "%s" is not set: everyone gets Discord\'s default avatar.'):format(ServerConfig.DiscordTokenConvar)
    end

    local out = {}
    if #problems == 0 then out[1] = { level = 'ok', text = 'Install looks good.' } end
    for _, p in ipairs(problems) do out[#out + 1] = { level = 'error', text = p } end
    for _, n in ipairs(notes) do out[#out + 1] = { level = 'warn', text = n } end
    return out
end

local doctorColor = { ok = '^2  ', error = '^1  x ', warn = '^3  ! ' }
local function doctor()
    local list = AdminOps.Doctor()
    print(('^6[nayzeee-multicharacter]^7 v%s  framework: ^5%s^7'):format(NZ.Version, NZ.Framework))
    for _, d in ipairs(list) do print((doctorColor[d.level] or '  ') .. d.text .. '^7') end
    return list
end

lib.addCommand('mc_doctor', { help = T('c_doctor'), restricted = ADMIN }, function(src)
    doctor()
    if src > 0 then reply(src, T('done'), 'success') end
end)

if Config.Doctor then
    CreateThread(function()
        Wait(4000)
        doctor()
    end)
end
