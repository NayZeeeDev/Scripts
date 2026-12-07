if not NAYZEEE_LOCK_OK then return end

--[[
    In-game admin panel (CONTRACT §17). One callback: nzm:admin (action, data) -> { ok, msg?, data? }.

    Every call: Config.Admin.enabled, ACE re-check (Config.Admin.tabAce[tab] when that tab is listed, else
    ServerConfig.AdminAce), argument validation, pcall around the handler. Write actions are logged to
    multichar_admin_log + Discord (AdminOps.Audit). Shared internals live in AdminOps (server/commands.lua)
    so /mc_ commands and the panel run the same code.

    Characters that are being PLAYED are never deleted or renamed: force-relog the player first (players tab).
]]

local T = NZ.T
local CA = Config.Admin or {}
local BEDS = '`multichar_beds`'

-- ── input helpers ─────────────────────────────────────────────────────────
local function str(v, max, pattern)
    if type(v) ~= 'string' then return nil end
    v = NZ.Trim(v)
    if v == '' or #v > max then return nil end
    if pattern and not v:match(pattern) then return nil end
    return v
end

local function int(v, lo, hi)
    local n = tonumber(v)
    n = n and math.tointeger(n)
    if not n or n < lo or n > hi then return nil end
    return n
end

local function num(v, lo, hi)
    local n = tonumber(v)
    if not n or n ~= n or n < lo or n > hi then return nil end
    return n + 0.0
end

local function fail(key, ...) return { ok = false, msg = T(key, ...) } end
local function okData(data, msg) return { ok = true, data = data, msg = msg } end
local function done(data) return { ok = true, msg = T('done'), data = data } end

local function charOf(id)
    if not Validate.Id(id) then return nil end
    return Bridge.FetchByIds({ id })[1]
end

-- Squad payload without client-only fields (skins are big and the panel never draws peds)
local function lightSquad(sq)
    for _, l in ipairs(sq.links or {}) do
        if l.other then l.other.skin, l.other.model, l.other.weapon = nil, nil, nil end
    end
    return sq
end

-- ── beds: config + DB, GlobalState sync ───────────────────────────────────
local function vecT(v)
    if v == nil then return nil end
    local x, y, z = tonumber(v.x), tonumber(v.y), tonumber(v.z)
    if not x or not y or not z then return nil end
    return { x = x, y = y, z = z }
end

local function bedRows()
    return MySQL.query.await(('SELECT model, label, off_x, off_y, off_z, heading, author, updated_at FROM %s'):format(BEDS)) or {}
end

local function rowOffset(r)
    if r.off_x == nil or r.off_y == nil or r.off_z == nil then return nil end
    return { x = tonumber(r.off_x), y = tonumber(r.off_y), z = tonumber(r.off_z) }
end

-- GlobalState.nzmBeds = { [model] = { offset = {x,y,z}|nil, heading|nil, label } }  (DB rows only)
local function syncBeds()
    local out = {}
    for _, r in ipairs(bedRows()) do
        out[r.model] = { offset = rowOffset(r), heading = tonumber(r.heading), label = r.label or r.model }
    end
    GlobalState.nzmBeds = out
    return out
end

CreateThread(function()
    DB.Wait()
    local ok, err = pcall(syncBeds)
    if not ok then print(('^1[nzm] bed sync failed: %s^0'):format(err)) end
end)

-- ── players / characters helpers ──────────────────────────────────────────
-- Search result rows: [{ id, name, owner, slot, job, disabled, online, onlineId, lastPlayed, playtime }]
local function searchRows(list)
    local ids = {}
    for i, c in ipairs(list) do ids[i] = c.id end
    local meta = DB.Prefs(ids)
    local out = {}
    for _, c in ipairs(list) do
        local m = meta[c.id] or {}
        local on = Sessions.Playing(c.id)
        out[#out + 1] = {
            id = c.id, name = Characters.Name(c), owner = m.owner or c.owner, slot = c.slot,
            job = c.job and c.job.label or nil, disabled = NZ.Truthy(m.disabled),
            online = on ~= nil, onlineId = on, lastPlayed = tonumber(m.last_played), playtime = tonumber(m.playtime) or 0,
        }
    end
    return out
end

local function ownerVariants(q)
    local bare = q:gsub('^license2?:', '')
    local seen, out = {}, {}
    for _, v in ipairs({ q, bare, 'license:' .. bare, 'license2:' .. bare }) do
        if not seen[v] then seen[v] = true out[#out + 1] = v end
    end
    return out
end

-- ── handlers: function(src, data) -> reply, audit|nil  (audit = { target, details } logged when reply.ok) ──
local H, TAB = {}, {}
local function action(tab, name, fn) H[name], TAB[name] = fn, tab end

-- dashboard ---------------------------------------------------------------
action('dashboard', 'overview', function()
    local stages, inLobby, playing = {}, 0, 0
    for _, s in pairs(Sessions) do
        stages[s.stage] = (stages[s.stage] or 0) + 1
        if s.stage == 'playing' then playing = playing + 1 else inLobby = inLobby + 1 end
    end
    local function count(sql) return tonumber(MySQL.scalar.await(sql)) or 0 end
    return okData({
        online     = #GetPlayers(),
        inLobby    = inLobby,
        playing    = playing,
        stages     = stages,
        characters = count('SELECT COUNT(*) FROM `multichar_characters`'),
        links      = count("SELECT COUNT(*) FROM `multichar_squads` WHERE status = 'accepted'"),
        codes      = count('SELECT COUNT(*) FROM `multichar_codes`'),
        beds       = count('SELECT COUNT(*) FROM `multichar_beds`'),
        season     = Seasons.Payload(),
        override   = Seasons.Override(),
    })
end)

-- players -----------------------------------------------------------------
action('players', 'players', function()
    local list, need = {}, {}
    for _, p in ipairs(GetPlayers()) do
        local id = tonumber(p)
        local s = Sessions[id]
        local row = {
            id = id, name = GetPlayerName(id) or '?', license = GetPlayerIdentifierByType(id, 'license'),
            stage = s and s.stage or 'none', ping = GetPlayerPing(id), char = nil,
        }
        if s and s.active then
            local raw = s.raw and s.raw[s.active]
            row.char = { id = s.active, name = raw and Characters.Name(raw) or nil }
            if not raw then need[#need + 1] = s.active end
        end
        list[#list + 1] = row
    end
    if #need > 0 then
        local names = {}
        for _, c in ipairs(Bridge.FetchByIds(need)) do names[c.id] = Characters.Name(c) end
        for _, r in ipairs(list) do
            if r.char and not r.char.name then r.char.name = names[r.char.id] or r.char.id end
        end
    end
    table.sort(list, function(a, b) return a.id < b.id end)
    return okData(list)
end)

action('players', 'relog', function(_, d)
    local id = int(d.id, 1, 65535)
    if not id or not GetPlayerName(id) then return fail('not_found') end
    if not Relog(id, true) then return fail('a_not_playing') end
    return done(), { target = id, details = { name = GetPlayerName(id) } }
end)

-- characters --------------------------------------------------------------
action('characters', 'search', function(_, d)
    local q = str(d.query, 64)
    if not q then return fail('a_bad_input') end
    local found, seen, LIMIT = {}, {}, 50
    local function add(list)
        for _, c in ipairs(list or {}) do
            if #found >= LIMIT then return end
            if c.id and not seen[c.id] then seen[c.id] = true found[#found + 1] = c end
        end
    end

    local sid = int(q, 1, 65535)
    if sid and GetPlayerName(sid) then                         -- online server id -> that player's characters
        local owner = Bridge.Owner(sid)
        if owner then add(Bridge.Fetch(sid, owner)) end
    end
    if Validate.Id(q) then add(Bridge.FetchByIds({ q })) end   -- citizenid / ESX identifier (exact)
    if q:match('^license2?:%x+$') or (#q >= 32 and q:match('^%x+$')) then
        for _, o in ipairs(ownerVariants(q)) do add(Bridge.FetchByOwner(o)) end
    end
    if #found < LIMIT and #q >= 2 and q:match('%a') then       -- name LIKE
        local hits = Bridge.Search(q, false, LIMIT)
        local ids = {}
        for _, h in ipairs(hits) do if not seen[h.id] then ids[#ids + 1] = h.id end end
        if #ids > 0 then add(Bridge.FetchByIds(ids)) end
    end
    return okData(searchRows(found))
end)

action('characters', 'character', function(_, d)
    local c = charOf(d.id)
    if not c then return fail('not_found') end
    local m = DB.Get(c.id) or {}
    local on = Sessions.Playing(c.id)
    return okData({
        id = c.id, name = Characters.Name(c), firstname = c.firstname, lastname = c.lastname,
        owner = m.owner or c.owner, slot = c.slot, dob = c.dob, gender = c.gender,
        nationality = m.nationality or c.nationality, height = c.height, backstory = m.backstory, phone = c.phone,
        job = c.job, cash = c.cash, bank = c.bank,
        disabled = NZ.Truthy(m.disabled), favorite = NZ.Truthy(m.favorite),
        lastPlayed = tonumber(m.last_played), playtime = tonumber(m.playtime) or 0, createdAt = tonumber(m.created_at),
        renamedAt = tonumber(m.renamed_at), renameAvailableAt = Characters.RenameAvailableAt(m),
        online = on ~= nil, onlineId = on,
        avatar = Profiles.Avatar(m.owner or c.owner),
        prefs = Characters.Prefs(m),
        links = lightSquad(Squads.Get(c.id)),
    })
end)

-- Admin rename: same name rules, no cooldown / cost, renamed_at untouched
action('characters', 'rename', function(_, d)
    local c = charOf(d.id)
    if not c then return fail('not_found') end
    if Sessions.Playing(c.id) then return fail('a_char_playing') end
    local data, errors = Validate.Name(d.firstname, d.lastname, c.id)
    if not data then
        local msgs = Validate.Messages(errors)
        return { ok = false, msg = msgs.firstname or msgs.lastname or T('t_invalid'), errors = msgs }
    end
    local ok, why = Bridge.Rename(c.id, data.firstname, data.lastname)
    if not ok then return fail(why == 'missing' and 'not_found' or 't_error') end
    Sessions.Reload(c.id, true)
    Squads.NotifyLinked(c.id)
    local to = data.firstname .. ' ' .. data.lastname
    return done({ id = c.id, name = to }), { target = c.id, details = { from = Characters.Name(c), to = to } }
end)

action('characters', 'delete', function(src, d)
    local ok, err = AdminOps.DeleteCharacter(src, d.id, d.permanent == true)   -- audits itself
    if not ok then return fail(err) end
    return done({ archived = d.permanent ~= true and Archive.Enabled() })
end)

-- ── archive (restore deleted characters, CONTRACT §19) ───────────────────
action('characters', 'archive', function(_, d)
    local q = d.query ~= nil and str(d.query, 64) or ''
    return okData({ enabled = Archive.Enabled(), days = tonumber((Config.Characters.archive or {}).days) or 0, rows = Archive.List(q) })
end)

action('characters', 'restore', function(_, d)
    local id = int(d.id, 1, 2147483647)
    if not id then return fail('a_bad_input') end
    local ok, res = Archive.Restore(id)
    if not ok then return fail(res) end
    Logs.Send('admin', 0, { { 'Action', 'restore' }, { 'Character', res.name or '-' }, { 'ID', res.charId } })
    return { ok = true, msg = T('a_restored', res.name or res.charId, res.slot), data = res },
        { target = res.charId, details = { name = res.name, slot = res.slot } }
end)

action('characters', 'purge', function(_, d)
    local id = int(d.id, 1, 2147483647)
    if not id then return fail('a_bad_input') end
    local ok, r = Archive.Purge(id)
    if not ok then return fail(r) end
    return done(), { target = r.original_id, details = { name = r.name } }
end)

action('characters', 'disable', function(src, d)
    if type(d.value) ~= 'boolean' then return fail('a_bad_input') end
    local ok, err = AdminOps.SetDisabled(src, d.id, d.value)    -- audits itself
    if not ok then return fail(err) end
    return done({ id = d.id, disabled = d.value })
end)

action('characters', 'resetPrefs', function(_, d)
    if not Validate.Id(d.id) then return fail('not_found') end
    if not DB.Get(d.id) then return fail('not_found') end
    DB.ResetPrefs(d.id)
    Sessions.Reload(d.id, false)
    Squads.NotifyLinked(d.id)
    return done(), { target = d.id }
end)

action('characters', 'removeLink', function(_, d)
    local linkId = Validate.LinkId(d.linkId)
    if not linkId then return fail('a_bad_input') end
    local res = Squads.AdminRemove(linkId)
    if not res or not res.ok then return res or fail('t_error') end
    return done(res.data), { target = linkId, details = res.data }
end)

-- slots -------------------------------------------------------------------
local function slotsOf(target)
    local owner, online = AdminOps.Target(target)
    if not owner then return nil end
    local total, info = Slots.Get(online, owner)
    return {
        owner = owner, online = online, name = online and GetPlayerName(online) or nil,
        base = info.base, source = info.source, extra = info.extra, total = total, max = info.max, sources = info.sources,
    }
end

action('slots', 'slots', function(_, d)
    local r = slotsOf(d.target)
    if not r then return fail('not_found') end
    return okData(r)
end)

action('slots', 'setSlots', function(src, d)
    local owner = AdminOps.Target(d.target)
    local extra = int(d.extra, 0, 100)
    if not owner then return fail('not_found') end
    if not extra then return fail('a_bad_input') end
    AdminOps.SetExtra(src, owner, extra)                       -- audits itself
    return done(slotsOf(d.target))
end)

action('slots', 'addSlots', function(src, d)
    local owner = AdminOps.Target(d.target)
    local amount = int(d.amount, -100, 100)
    if not owner then return fail('not_found') end
    if not amount or amount == 0 then return fail('a_bad_input') end
    AdminOps.AddExtra(src, owner, amount)                      -- audits itself
    return done(slotsOf(d.target))
end)

-- codes -------------------------------------------------------------------
local CHARS = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789'
local function randomCode()
    for _ = 1, 10 do
        local t = {}
        for i = 1, 10 do
            local k = math.random(1, #CHARS)
            t[i] = CHARS:sub(k, k)
        end
        local code = table.concat(t)
        if not MySQL.scalar.await('SELECT 1 FROM `multichar_codes` WHERE code = ?', { code }) then return code end
    end
end

action('codes', 'codes', function()
    local rows = MySQL.query.await('SELECT code, slots, uses, used, created_at FROM `multichar_codes` ORDER BY created_at DESC LIMIT 500') or {}
    local out = {}
    for i, r in ipairs(rows) do
        out[i] = { code = r.code, slots = tonumber(r.slots), uses = tonumber(r.uses), used = tonumber(r.used), createdAt = tonumber(r.created_at) }
    end
    return okData(out)
end)

action('codes', 'createCode', function(src, d)
    local code = d.code
    if code == nil or code == '' then
        code = randomCode()
        if not code then return fail('t_error') end
    elseif not str(code, 64, '^[%w%-_]+$') then
        return fail('a_bad_input')
    end
    local slots, uses = int(d.slots, 1, 5), int(d.uses == nil and 1 or d.uses, 1, 10000)
    if not slots or not uses then return fail('a_bad_input') end
    local saved, err = AdminOps.SaveCode(src, code, slots, uses)   -- audits itself
    if not saved then return fail(err) end
    return done({ code = saved, slots = slots, uses = uses })
end)

action('codes', 'deleteCode', function(_, d)
    local code = str(d.code, 64, '^[%w%-_]+$')
    if not code then return fail('a_bad_input') end
    local n = MySQL.update.await('DELETE FROM `multichar_codes` WHERE code = ?', { code })
    if (n or 0) < 1 then return fail('not_found') end
    return done(), { target = code }
end)

-- beds --------------------------------------------------------------------
action('beds', 'beds', function()
    local map = {}
    for key, e in pairs((Config.WakeUp and Config.WakeUp.bedProps) or {}) do
        local model = tostring(key):lower()
        e = type(e) == 'table' and e or {}
        map[model] = { model = model, label = e.label or model, offset = vecT(e.offset), heading = tonumber(e.heading), source = 'config' }
    end
    for _, r in ipairs(bedRows()) do
        map[r.model] = {
            model = r.model, label = r.label or r.model, offset = rowOffset(r), heading = tonumber(r.heading),
            source = 'custom', author = r.author, updatedAt = tonumber(r.updated_at),
            inConfig = map[r.model] ~= nil,
        }
    end
    local out = {}
    for _, b in pairs(map) do out[#out + 1] = b end
    table.sort(out, function(a, b)
        if a.source ~= b.source then return a.source == 'custom' end
        return a.model < b.model
    end)
    return okData(out)
end)

-- Validated bed entry or nil (exposed for tests)
function AdminOps.BedInput(d)
    if type(d) ~= 'table' then return nil end
    local model = str(d.model, 64, '^[%w_]+$')
    if not model then return nil end
    local label = d.label ~= nil and d.label ~= '' and Validate.Text(d.label, 64) or nil
    if d.label ~= nil and d.label ~= '' and not label then return nil end
    local offset
    if d.offset ~= nil then
        if type(d.offset) ~= 'table' then return nil end
        local x, y, z = num(d.offset.x, -5, 5), num(d.offset.y, -5, 5), num(d.offset.z, -5, 5)
        if not x or not y or not z then return nil end
        offset = { x = x, y = y, z = z }
    end
    local heading
    if d.heading ~= nil then
        heading = num(d.heading, 0, 360)
        if not heading then return nil end
    end
    return { model = model:lower(), label = label or model:lower(), offset = offset, heading = heading }
end

action('beds', 'saveBed', function(src, d)
    local b = AdminOps.BedInput(d)
    if not b then return fail('a_bad_input') end
    local o = b.offset or {}
    MySQL.insert.await(([[INSERT INTO %s (model, label, off_x, off_y, off_z, heading, author, updated_at) VALUES (?, ?, ?, ?, ?, ?, ?, ?)
        ON DUPLICATE KEY UPDATE label = VALUES(label), off_x = VALUES(off_x), off_y = VALUES(off_y), off_z = VALUES(off_z),
        heading = VALUES(heading), author = VALUES(author), updated_at = VALUES(updated_at)]]):format(BEDS),
        { b.model, b.label, o.x, o.y, o.z, b.heading, AdminOps.License(src):sub(1, 64), os.time() })
    syncBeds()
    return done(b), { target = b.model, details = { offset = b.offset, heading = b.heading, label = b.label } }
end)

action('beds', 'deleteBed', function(_, d)
    local model = str(d.model, 64, '^[%w_]+$')
    if not model then return fail('a_bad_input') end
    model = model:lower()
    local n = MySQL.update.await(('DELETE FROM %s WHERE model = ?'):format(BEDS), { model })
    if (n or 0) < 1 then return fail('not_found') end
    syncBeds()
    return done(), { target = model }
end)

-- seasons -----------------------------------------------------------------
local function holidayThemes()
    local out = {}
    for _, id in ipairs(NZ.ThemeIds()) do
        local th = Config.LobbyThemes[id]
        if th.holiday then out[#out + 1] = { id = id, label = th.label or id, month = tonumber(th.holiday.month) } end
    end
    return out
end

local function seasonData()
    return { now = Seasons.Payload(), override = Seasons.Override(), themes = holidayThemes() }
end

action('seasons', 'season', function() return okData(seasonData()) end)

action('seasons', 'setSeasonOverride', function(_, d)
    local id = d.theme
    if id == nil or id == '' or id == false then
        Seasons.SetOverride(nil)
    else
        id = str(id, 32, '^[%w_%-]+$')
        if not id or not Seasons.IsHoliday(id) then return fail('a_bad_input') end
        Seasons.SetOverride(id)
    end
    return done(seasonData()), { target = id or 'none' }
end)

-- tools -------------------------------------------------------------------
action('tools', 'doctor', function() return okData(AdminOps.Doctor()) end)

action('tools', 'logs', function(_, d)
    local limit = d.limit == nil and 50 or int(d.limit, 1, 200)
    if not limit then return fail('a_bad_input') end
    local rows = MySQL.query.await(('SELECT id, admin, action, target, details, at FROM `multichar_admin_log` ORDER BY id DESC LIMIT %d'):format(limit)) or {}
    local out = {}
    for i, r in ipairs(rows) do
        out[i] = { id = tonumber(r.id), admin = r.admin, action = r.action, target = r.target,
                   details = NZ.Decode(r.details) or r.details, at = tonumber(r.at) }
    end
    return okData(out)
end)

-- ── permissions ───────────────────────────────────────────────────────────
-- A tab listed in Config.Admin.tabAce needs that ace instead of the admin ace
local function allowed(src, tab)
    local ace = (CA.tabAce or {})[tab] or ServerConfig.AdminAce
    return IsPlayerAceAllowed(src, ace)
end

local TABS = { 'dashboard', 'players', 'characters', 'slots', 'codes', 'beds', 'seasons', 'tools' }

-- Which tabs this admin may open (the panel hides the others)
action('dashboard', 'perms', function(src)
    local tabs = {}
    for _, t in ipairs(TABS) do tabs[t] = allowed(src, t) end
    return okData({ tabs = tabs })
end)

-- ── dispatcher ────────────────────────────────────────────────────────────
local function anyTab(src)
    for _, t in ipairs(TABS) do if allowed(src, t) then return true end end
    return false
end

lib.callback.register('nzm:admin', function(src, act, data)
    if CA.enabled == false then return fail('t_no_permission') end
    if type(act) ~= 'string' or not H[act] then return fail('a_bad_input') end
    local tab = TAB[act]
    local permitted = (act == 'perms') and anyTab(src) or allowed(src, tab)
    if not permitted then return { ok = false, msg = T('t_no_permission') } end
    if data ~= nil and type(data) ~= 'table' then return fail('a_bad_input') end
    if Validate.Limited(src, 'admin:' .. act, ServerConfig.RateLimit.admin or 150) then return fail('t_rate') end
    DB.Wait()

    local ok, res, audit = pcall(H[act], src, data or {})
    if not ok then
        print(('^1[nzm] admin %s failed: %s^0'):format(act, res))
        return { ok = false, msg = T('t_error') }
    end
    if type(res) ~= 'table' then return { ok = false, msg = T('t_error') } end
    if res.ok and audit then
        pcall(AdminOps.Audit, src, act, audit.target, audit.details)
    end
    return res
end)

-- ── /mc_admin ─────────────────────────────────────────────────────────────
if CA.enabled then
    lib.addCommand(CA.command or 'mc_admin', { help = T('c_admin'), restricted = ServerConfig.AdminAce }, function(src)
        if src <= 0 then return end
        TriggerClientEvent('nzm:client:admin', src)
    end)
end
