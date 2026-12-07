if not NAYZEEE_LOCK_OK then return end

--[[
    Server-authoritative session flow:
        select -> (play)   -> loaded -> (spawn) -> spawning -> (nzm:server:spawned) -> playing
        select -> (create) -> loaded -> (spawn) -> spawning -> (nzm:server:spawned) -> playing
    Every callback checks the stage, ownership and rate limits.

    Sessions[src] = { owner, stage, total, slotInfo, byId (Character), bySlot, raw (framework chars),
                      active, loadedAt, isNew, spawnOpts }
]]

local api = {}
Sessions = setmetatable({}, { __index = api })   -- helpers live in the metatable so pairs(Sessions) only yields players
local T = NZ.T
local Limited = Validate.Limited
local relogFlag = {}

-- src currently playing charId (nil when nobody is)
function api.Playing(charId)
    if not charId then return nil end
    for src, s in pairs(Sessions) do
        if s.active == charId or s.loadingId == charId then return src end
    end
    -- after a resource restart our sessions are empty while players are still logged in
    for _, p in ipairs(GetPlayers()) do
        local id = tonumber(p)
        if not Sessions[id] then                    -- tracked players were checked above
            local ok, active = pcall(Bridge.ActiveId, id)
            if ok and active ~= nil and tostring(active) == tostring(charId) then return id end
        end
    end
end

-- ── helpers ───────────────────────────────────────────────────────────────
local function flushPlaytime(s)
    if s and s.active and s.loadedAt then
        local now = os.time()
        DB.AddPlaytime(s.active, now - s.loadedAt)
        s.loadedAt = now
    end
end

local charName = Characters.Name

local function canDelete(src)
    local cfg = Config.Characters
    if not cfg.allowDelete then return false end
    if cfg.deleteAccess == 'ace' then return IsPlayerAceAllowed(src, cfg.deleteAce) end
    if cfg.deleteAccess == 'list' then
        for _, t in ipairs({ 'license', 'license2' }) do
            local l = GetPlayerIdentifierByType(src, t)
            for _, v in ipairs(cfg.deleteList) do if v == l then return true end end
        end
        return false
    end
    return true
end

-- Load (or reload) the session's character list
local function refresh(src)
    local s = Sessions[src]
    local total, info = Slots.Get(src, s.owner)
    local list, raw = Characters.List(src, s.owner, total)
    s.total, s.slotInfo, s.raw = total, info, raw
    s.byId, s.bySlot = {}, {}
    for i = 1, #list do
        s.byId[list[i].id] = list[i]
        s.bySlot[list[i].slot] = list[i]
    end
    return list
end

-- Rebuild one character after a pref change (fresh meta, cached framework row)
local function rebuild(src, s, charId)
    local c = Characters.Build(s.raw[charId], DB.Get(charId) or {}, src, s.total)
    local old = s.byId[charId]
    s.byId[charId] = c
    if old then s.bySlot[old.slot] = c end
    return c
end

-- Admin changes (rename / prefs reset / disable): rebuild that character in every lobby that lists it.
-- refetch = true re-reads the framework row (name / money changed).
function api.Reload(charId, refetch)
    local fresh
    for src, s in pairs(Sessions) do
        if s.byId and s.byId[charId] and s.raw and s.raw[charId] then
            if refetch and fresh == nil then
                local ok, rows = pcall(Bridge.FetchByIds, { charId })
                fresh = ok and rows and rows[1] or false
            end
            if fresh then
                fresh.slot = fresh.slot or s.raw[charId].slot
                s.raw[charId] = fresh
            end
            rebuild(src, s, charId)
        end
    end
end

local function selected(list)
    local mode = Config.Characters.autoSelect
    local fav, last, first
    for _, c in ipairs(list) do
        if not c.disabled and not c.locked then
            first = first or c
            if c.favorite then fav = c end
            if c.lastPlayed and (not last or c.lastPlayed > last.lastPlayed) then last = c end
        end
    end
    local pick
    if mode == 'favorite' then pick = fav or last or first
    elseif mode == 'first' then pick = first
    else pick = last or fav or first end
    return pick and pick.id or nil
end

local function payload(src, relog)
    local s = Sessions[src]
    local list = refresh(src)
    local info = s.slotInfo
    return {
        loaded     = false,
        characters = list,
        slots      = { total = s.total, used = #list, max = info.max, base = info.base, extra = info.extra },
        canDelete  = canDelete(src),
        online     = #GetPlayers(),
        maxPlayers = GetConvarInt('sv_maxclients', 48),
        selected   = selected(list),
        relog      = relog == true,
        season     = Seasons.Payload(),
        profile    = Profiles.Get(s.owner, src),     -- own Discord avatar / name (CONTRACT §18), nil when disabled
    }
end

-- Spawn options for the active character. Returns opts|nil, mode
local function spawnOptions(src, s, isNew)
    local cfg = Config.Spawn
    s.spawnOpts = {}
    if cfg.custom.enabled and (not cfg.custom.newOnly or isNew) then return nil, 'custom' end
    if not cfg.selector then return nil, isNew and 'first' or 'last' end
    if isNew and not cfg.forNew then return nil, 'first' end

    local opts, houseOf = {}, {}
    local raw = s.raw and s.raw[s.active]
    if cfg.lastLocation and not isNew then
        local pos = (raw and raw.position) or Bridge.Position(s.active)
        if pos then
            opts[#opts + 1] = { id = 'last', key = 'last', kind = 'last', label = T('last_location'), desc = T('last_location_sub'), icon = 'pin', coords = pos }
        end
    end
    if cfg.houses then
        local ok, houses = pcall(Housing.Get, src, s.active)
        if not ok then print(('^1[nzm] housing: %s^0'):format(houses)) end
        local wake = Config.WakeUp and Config.WakeUp.enabled == true or false
        local n = 0
        for _, h in ipairs(ok and type(houses) == 'table' and houses or {}) do
            if type(h) == 'table' and h.coords then
                n = n + 1
                local id = 'house:' .. n
                houseOf[id] = h                    -- full entry (system / ref / extra / bed / interior) stays server-side
                local ref = h.ref or h.id or h.label or n
                opts[#opts + 1] = { id = id, key = ('house@%s'):format(tostring(ref)):sub(1, 64), kind = 'house',
                                    label = h.label or T('your_house'), desc = h.desc or T('your_house'),
                                    icon = 'home', coords = h.coords, wake = wake }
            end
        end
    end
    -- §25 join a linked squadmate / partner who is in the city right now
    local tg = Config.Together or {}
    if tg.enabled ~= false and tg.joinInCity ~= false and not isNew then
        local okM, mates = pcall(Squads.Mates, s.active)
        for _, mate in ipairs(okM and mates or {}) do
            local msrc = Sessions.Playing(mate)
            local ms = msrc and Sessions[msrc]
            local ped = msrc and GetPlayerPed(msrc)
            if ms and ms.stage == 'playing' and ped and ped ~= 0 and GetPlayerRoutingBucket(msrc) == 0 then
                local p = GetEntityCoords(ped)
                local rows = Bridge.FetchByIds({ mate })
                local name = rows and rows[1] and Characters.Name(rows[1]) or GetPlayerName(msrc)
                opts[#opts + 1] = { id = 'squad:' .. mate, kind = 'squad', label = T('spawn_join', name), desc = T('spawn_join_sub'),
                                    icon = 'users', coords = vec4(p.x, p.y, p.z, GetEntityHeading(ped)), mate = mate }
            end
        end
    end
    local job, grade = Bridge.ActiveJob(src)
    local jobOpts = {}
    for _, p in ipairs(Config.SpawnPoints) do
        local ok = not p.newOnly or isNew
        if ok and p.jobs then ok = job ~= nil and p.jobs[job] ~= nil and (grade or 0) >= p.jobs[job] end
        if ok then
            local o = { id = 'point:' .. p.id, key = 'point:' .. p.id, kind = 'city', label = p.label, desc = p.desc, icon = p.icon,
                        coords = p.coords, job = p.jobs ~= nil or nil }
            -- §26 job spawns: points tied to the character's job go first (after last location / houses)
            if o.job and cfg.jobFirst ~= false then jobOpts[#jobOpts + 1] = o else opts[#opts + 1] = o end
        end
    end
    if #jobOpts > 0 then
        local at = 1
        for i, o in ipairs(opts) do if o.kind == 'last' or o.kind == 'house' then at = i + 1 end end
        for i, o in ipairs(jobOpts) do table.insert(opts, at + i - 1, o) end
    end
    if isNew then
        table.insert(opts, 1, { id = 'first', key = 'first', kind = 'first', label = T('first_spawn'), desc = T('first_spawn_sub'), icon = 'plane', coords = cfg.firstSpawn })
    end
    if #opts == 0 then return nil, isNew and 'first' or 'last' end
    -- §26 favourite spawn (per character)
    if cfg.favorites ~= false and not isNew then
        local fav = MySQL.scalar.await('SELECT `fav_spawn` FROM `multichar_characters` WHERE charid = ?', { s.active })
        if type(fav) == 'string' and fav ~= '' then
            for _, o in ipairs(opts) do if o.key == fav then o.fav = true end end
        end
    end
    for _, o in ipairs(opts) do
        local so = {}
        for k, v in pairs(o) do so[k] = v end
        so.house = houseOf[o.id]
        s.spawnOpts[o.id] = so
    end
    return opts, 'selector'
end

local function giveStarter(src, s, data)
    local st = Config.Starter
    Bridge.AddMoney(src, 'cash', st.money.cash or 0)
    Bridge.AddMoney(src, 'bank', st.money.bank or 0)
    for _, it in ipairs(st.items or {}) do
        local meta = it.metadata
        if type(meta) == 'function' then
            local ok, m = pcall(meta, src, data)
            meta = ok and m or nil
        end
        Bridge.AddItem(src, it.name, it.count or 1, meta)
    end
    if st.frameworkDefaults then pcall(Bridge.FrameworkStarter, src) end
end

-- The player is in the world: shared bucket, stage 'playing'
local function enterWorld(src, s)
    s.stage = 'playing'
    Buckets.World(src)
end

-- ── session start ─────────────────────────────────────────────────────────
lib.callback.register('nzm:boot', function(src)
    if not Bridge.Ready then return { loaded = false, error = 'no_framework' } end
    if Limited(src, 'boot') then return { loaded = false, error = 'rate' } end
    local deadline = GetGameTimer() + 30000
    while not Bridge.Ready() do
        if GetGameTimer() > deadline then return { loaded = false, error = 'framework_timeout' } end
        Wait(100)
    end
    DB.Wait()

    local owner = Bridge.Owner(src)
    if not owner then return { loaded = false, error = 'no_license' } end

    -- A boot while a load / create / spawn is still running would orphan that session (double login)
    local cur = Sessions[src]
    if cur and (cur.stage == 'loading' or cur.stage == 'creating' or cur.stage == 'relogging') then
        return { loaded = false, error = 'busy' }
    end

    -- Already loaded (resource restart mid-session): keep playing, and never leave them in the private bucket
    if Bridge.IsLoaded(src) then
        local s = Sessions[src]
        if not s or s.stage ~= 'select' then
            s = s or { owner = owner, active = Bridge.ActiveId(src), loadedAt = os.time() }
            s.stage = 'playing'
            Sessions[src] = s
            Buckets.World(src)
            return { loaded = true }
        end
    end

    local relog = relogFlag[src] == true
    relogFlag[src] = nil
    Sessions[src] = { owner = owner, stage = 'select' }
    Buckets.Lobby(src)
    Profiles.Refresh(src, owner)                      -- async: this boot uses the stored avatar, the next one the fresh one
    return payload(src, relog)
end)

-- Reload the list (e.g. after slots changed) without touching the bucket
lib.callback.register('nzm:refresh', function(src)
    local s = Sessions[src]
    if not s or s.stage ~= 'select' then return nil end
    if Limited(src, 'refresh') then return nil end
    return payload(src, false)
end)

-- ── prefs ─────────────────────────────────────────────────────────────────
local petNameMax = 24

-- key -> function(src, s, c, value) returning value to store (nil = clear) or false, msg
local prefs = {
    theme = function(_, _, _, v)
        if not Config.Scene.playerPick then return false end
        if v == nil then return nil end
        -- out-of-season holiday lobbies can't be picked (Config.Seasonal.availability)
        return type(v) == 'string' and NZ.Theme(v) and Seasons.Available(v) and v or false
    end,
    mood = function(_, _, c, v)
        if not Config.Scene.playerPick then return false end
        if v == nil then return nil end
        return type(v) == 'string' and Characters.MoodAllowed(c.prefs.theme, v) and v or false
    end,
    pose = function(_, _, _, v)
        if v == nil then return nil end
        return type(v) == 'string' and NZ.PoseById(v) and v or false
    end,
    couplePose = function(_, _, c, v)
        if not Config.Squad.enabled or not Config.Squad.couples then return false end
        if v == nil then return nil end
        if v == 'none' then return 'none' end        -- stored as-is: overrides the theme's default couple pose (§11.1)
        if type(v) ~= 'string' or not NZ.CoupleById(v) then return false end
        if not Squads.HasCouple(c.id) then return false end
        return v
    end,
    weapon = function(_, s, c, v)
        if not Config.WeaponShowcase.enabled then return false end
        if v == nil then return nil end
        return Weapons.Valid(c.id, v, s.raw[c.id] and s.raw[c.id].raw) or false
    end,
    pet = function(src, _, c, v)
        if not Config.Pets.enabled then return false end
        if v == nil then return nil end
        if type(v) ~= 'string' or not NZ.PetById(v) then return false end
        if not PetBridge.Can(src, c.id, v) then return false, T('t_not_owned') end
        return v
    end,
    petName = function(_, _, _, v)
        if not Config.Pets.enabled or not Config.Pets.names then return false end
        if v == nil or v == '' then return nil end
        return Validate.Text(v, petNameMax) or false
    end,
    outfit = function(_, s, c, v)
        if not Outfits.Enabled() then return false end
        if v == nil or v == '' or v == 'none' then return nil end
        local raw = s.raw[c.id]
        if type(v) ~= 'string' or not Outfits.Find(Outfits.Usable(raw and raw.outfits, c.model), v) then return false end
        return v
    end,
    vehicle = function(_, s, c, v)
        if not Vehicles.Enabled() then return false end
        if v == nil or v == '' or v == 'none' then return nil end      -- default (Config.LobbyVehicle.default)
        if v == 'theme' then return v end                              -- always the theme's car
        local raw = s.raw[c.id]
        if type(v) ~= 'string' or not Vehicles.Find(raw and raw.vehicles, v) then return false end
        return v
    end,
    backstory = function(_, _, _, v)
        if not Config.Registration.backstory.enabled then return false end
        local b = Validate.Backstory(v)
        if b == nil then return false, T('v_max', math.min(Config.Registration.backstory.max, 600)) end
        return b ~= '' and b or nil
    end,
}

lib.callback.register('nzm:pref', function(src, charId, key, value)
    local s = Sessions[src]
    if not s or s.stage ~= 'select' or not Validate.Id(charId) or not s.byId or not s.byId[charId] then return { ok = false, msg = T('t_error') } end
    if Limited(src, 'pref') then return { ok = false, msg = T('t_rate') } end
    local c = s.byId[charId]
    if c.disabled then return { ok = false, msg = T('t_disabled') } end
    -- the UI sends 'none' to clear these (JSON null does not survive the NUI bridge). couplePose keeps 'none'
    -- so it can switch off a holiday theme's default couple pose.
    if key == 'pet' and value == 'none' then value = nil end

    if key == 'favorite' then
        if type(value) ~= 'boolean' then return { ok = false, msg = T('t_invalid') } end
        DB.SetFavorite(s.owner, charId, value)
        for id in pairs(s.byId) do
            if id ~= charId and s.byId[id].favorite then s.byId[id].favorite = false end
        end
    else
        local check = type(key) == 'string' and prefs[key]
        if not check then return { ok = false, msg = T('t_invalid') } end
        local v, msg = check(src, s, c, value)
        if v == false then return { ok = false, msg = msg or T('t_invalid') } end
        DB.Set(charId, key, v)
    end
    return { ok = true, msg = T('t_saved'), character = rebuild(src, s, charId) }
end)

-- ── rename (CONTRACT §16) ─────────────────────────────────────────────────
lib.callback.register('nzm:rename', function(src, charId, first, last)
    local rc = Config.Characters.rename or {}
    local s = Sessions[src]
    if not s or s.stage ~= 'select' or not Validate.Id(charId) or not s.byId or not s.byId[charId] then return { ok = false, msg = T('t_error') } end
    if Limited(src, 'rename', ServerConfig.RateLimit.rename or 3000) then return { ok = false, msg = T('t_rate') } end
    if not rc.enabled then return { ok = false, msg = T('t_rename_off') } end
    local c = s.byId[charId]
    if c.disabled then return { ok = false, msg = T('t_disabled') } end
    if Sessions.Playing(charId) then return { ok = false, msg = T('t_relog_busy') } end

    local data, errors = Validate.Name(first, last, charId)
    if not data then
        local msgs = Validate.Messages(errors)
        return { ok = false, msg = msgs.firstname or msgs.lastname or T('t_invalid'), errors = msgs }
    end
    if data.firstname == c.firstname and data.lastname == c.lastname then return { ok = false, msg = T('t_rename_same') } end

    local wait = Characters.RenameAvailableAt(DB.Get(charId))
    if wait then return { ok = false, msg = T('t_rename_wait', math.max(1, math.ceil((wait - os.time()) / 86400))) } end

    local cost = math.max(0, math.floor(tonumber(rc.cost) or 0))
    -- ox_inventory keeps cash as an item and rewrites the framework's cash on login, so an offline cash charge
    -- would be undone: charge the bank instead
    local account = (rc.account == 'cash' and GetResourceState('ox_inventory') ~= 'started') and 'cash' or 'bank'
    local charge = cost > 0 and { account = account, amount = cost } or nil
    local ok, done, why = pcall(Bridge.Rename, charId, data.firstname, data.lastname, charge)
    if not ok then print(('^1[nzm] rename failed: %s^0'):format(done)) end
    if not ok or not done then
        if why == 'funds' then return { ok = false, msg = T('t_rename_funds', cost) } end
        return { ok = false, msg = T('t_error') }
    end

    DB.Ensure(charId, s.owner)
    DB.Set(charId, 'renamedAt', os.time())
    local okF, rows = pcall(Bridge.FetchByIds, { charId })
    local fresh = okF and rows and rows[1]
    if fresh then
        fresh.slot = fresh.slot or c.slot
        s.raw[charId] = fresh
    else
        s.raw[charId].firstname, s.raw[charId].lastname = data.firstname, data.lastname
    end
    Logs.Send('rename', src, { { 'From', charName(c) }, { 'To', data.firstname .. ' ' .. data.lastname }, { 'ID', charId }, { 'Cost', cost } })
    Squads.NotifyLinked(charId)                       -- linked lobbies show the new name
    return { ok = true, msg = T('t_renamed'), character = rebuild(src, s, charId) }
end)

-- ── play ─────────────────────────────────────────────────────────────────
lib.callback.register('nzm:play', function(src, charId)
    local s = Sessions[src]
    if not s or not Validate.Id(charId) then return { ok = false, msg = T('t_error') } end

    -- freshly created character asking for its spawn options (already logged in by nzm:create)
    if s.stage == 'loaded' and s.isNew and s.active == charId then
        local opts, mode = spawnOptions(src, s, true)
        s.spawnMode = mode
        return { ok = true, spawn = opts, mode = mode }
    end

    if s.stage ~= 'select' then return { ok = false } end
    if Limited(src, 'play') then return { ok = false, msg = T('t_rate') } end
    local c = s.byId and s.byId[charId]
    if not c then return { ok = false, msg = T('t_error') } end
    if c.disabled or NZ.Truthy((DB.Get(charId) or {}).disabled) then return { ok = false, msg = T('t_disabled') } end
    if c.locked then return { ok = false, msg = T('t_slot_locked') } end
    if Sessions.Playing(charId) then return { ok = false, msg = T('t_relog_busy') } end

    s.stage = 'loading'
    s.loadingId = charId                            -- guards admin delete / rename while the framework logs in
    local ok, loaded = pcall(Bridge.Load, src, s.raw[charId])
    s.loadingId = nil
    if not ok or not loaded then
        if not ok then print(('^1[nzm] load failed: %s^0'):format(loaded)) end
        s.stage = 'select'
        return { ok = false, msg = T('t_error') }
    end
    s.active, s.loadedAt, s.isNew = charId, os.time(), false
    s.stage = 'loaded'
    DB.Set(charId, 'lastPlayed', os.time())
    Logs.Send('loaded', src, { { 'Character', charName(c) }, { 'ID', charId } })
    Squads.NotifyLinked(charId)

    local opts, mode = spawnOptions(src, s, false)
    s.spawnMode = mode
    -- §25 deploying together: the leader picks the spawn, the others wait for it
    if Together.Waits(src, charId) then
        opts, mode = nil, 'together'
        s.spawnMode, s.spawnOpts = mode, {}
    elseif Together.of[src] and not (Together.groups[Together.of[src]] and Together.groups[Together.of[src]].leader == src
        and Together.groups[Together.of[src]].state == 'deploying') then
        Together.Leave(src)                           -- went solo: drop out of the group
    end
    local okS, skin = pcall(Outfits.Commit, s, c)     -- §22 wear the outfit picked in the lobby
    if not okS then print(('^1[nzm] outfit: %s^0'):format(skin)) skin = c.skin end
    return { ok = true, spawn = opts, mode = mode, skin = skin, model = c.model, gender = c.gender }
end)

-- ── create ───────────────────────────────────────────────────────────────
lib.callback.register('nzm:create', function(src, slot, form)
    local s = Sessions[src]
    if not s or s.stage ~= 'select' then return { ok = false, msg = T('t_error') } end
    if Limited(src, 'create') then return { ok = false, msg = T('t_rate') } end
    slot = tonumber(slot)
    if not slot or slot ~= math.floor(slot) or slot < 1 or slot > s.total then return { ok = false, msg = T('t_slot_locked') } end
    if s.bySlot[slot] then return { ok = false, msg = T('t_slot_taken') } end

    local data, errors = Validate.Registration(form)
    if not data then return { ok = false, errors = Validate.Messages(errors) } end

    s.stage = 'creating'
    local ok, created, charId = pcall(Bridge.Create, src, slot, data)
    if not ok or not created or not charId then
        if not ok then print(('^1[nzm] create failed: %s^0'):format(created)) end
        s.stage = 'select'
        return { ok = false, msg = T('t_error') }
    end

    -- The framework has loaded the new character: commit the session before anything else can fail
    s.active, s.loadedAt, s.isNew = charId, os.time(), true
    s.raw[charId] = { id = charId, slot = slot, firstname = data.firstname, lastname = data.lastname, gender = data.gender,
                      job = { name = 'unemployed' } }
    s.stage = 'loaded'

    local wrote, werr = pcall(function()
        DB.Ensure(charId, s.owner)
        DB.Set(charId, 'nationality', data.nationality)
        if data.backstory then DB.Set(charId, 'backstory', data.backstory) end
        DB.Set(charId, 'lastPlayed', os.time())
    end)
    if not wrote then print(('^1[nzm] create: saving lobby data failed: %s^0'):format(werr)) end
    local gave, gerr = pcall(giveStarter, src, s, data)
    if not gave then print(('^1[nzm] create: starter items failed: %s^0'):format(gerr)) end

    Logs.Send('created', src, {
        { 'Character', data.firstname .. ' ' .. data.lastname }, { 'ID', charId }, { 'Slot', slot },
        { 'DOB', ('%04d-%02d-%02d'):format(data.dobY, data.dobM, data.dobD) }, { 'Gender', data.gender }, { 'Nationality', data.nationality or '-' },
    })

    local opts, mode = spawnOptions(src, s, true)
    s.spawnMode = mode
    return { ok = true, msg = T('t_created'), charId = charId, gender = data.gender, spawn = opts, mode = mode }
end)

-- §26 star / unstar a spawn option for the active character (key from the current options, '' clears)
lib.callback.register('nzm:spawnFav', function(src, key)
    local s = Sessions[src]
    if Config.Spawn.favorites == false or not s or not s.active or (s.stage ~= 'loaded') or Validate.Limited(src, 'spawnFav', 600) then return { ok = false } end
    if type(key) ~= 'string' then return { ok = false } end
    if key ~= '' then
        local found = false
        for _, o in pairs(s.spawnOpts or {}) do if o.key == key and o.kind ~= 'first' then found = true break end end
        if not found then return { ok = false } end
    end
    DB.Set(s.active, 'favSpawn', key)                    -- '' = none
    return { ok = true, key = key }
end)

-- ── spawn ────────────────────────────────────────────────────────────────
-- The client only sends an option id; coordinates always come from the server.
-- The bucket stays private until nzm:server:spawned (the departure cutscene still plays in the lobby).
lib.callback.register('nzm:spawn', function(src, optionId)
    local s = Sessions[src]
    if not s or s.stage ~= 'loaded' then return nil end
    local coords, house
    local mode, opts = s.spawnMode, s.spawnOpts or {}
    -- 'first' / 'last' only when that is what this character was actually offered
    if optionId == 'first' then
        if not (s.isNew or mode == 'first' or opts.first) then return nil end
        coords = Config.Spawn.firstSpawn
    elseif optionId == 'last' or optionId == nil then
        if not (mode == 'last' or mode == 'custom' or opts.last or s.isNew) then return nil end
        coords = (not s.isNew and Bridge.Position(s.active)) or Config.Spawn.firstSpawn
    elseif optionId == 'together' then
        if mode ~= 'together' then return nil end
        -- §25 next to the group leader; leader gone / timed out = last location
        coords = Together.SpawnFor(src) or (not s.isNew and Bridge.Position(s.active)) or Config.Spawn.firstSpawn
    elseif type(optionId) == 'string' and s.spawnOpts and s.spawnOpts[optionId] then
        local o = s.spawnOpts[optionId]
        coords = o.coords
        house = o.kind == 'house' and o.house or nil
        if o.kind == 'squad' then
            -- squadmate's position NOW, a step behind them (they may have moved since the list was built)
            local msrc = Sessions.Playing(o.mate)
            local ped = msrc and Sessions[msrc] and Sessions[msrc].stage == 'playing' and GetPlayerPed(msrc)
            if ped and ped ~= 0 and GetPlayerRoutingBucket(msrc) == 0 then
                local p, h = GetEntityCoords(ped), GetEntityHeading(ped)
                local back = NZ.Fwd(h) * -1.4
                coords = vec4(p.x + back.x, p.y + back.y, p.z, h)
            end
        end
    end
    if not coords then return nil end
    if optionId ~= 'together' then Together.LeaderSpawned(src, coords) end
    s.stage = 'spawning'
    s.spawnHouse = house and { house = house, at = os.time(), used = false } or nil

    -- fail-safe: a client that never reports back still leaves the private bucket
    local active = s.active
    SetTimeout(60000, function()
        local cur = Sessions[src]
        if cur and cur.stage == 'spawning' and cur.active == active then enterWorld(src, cur) end
    end)
    local reply = { coords = coords, isNew = s.isNew }
    if house then
        reply.house = { system = house.system, ref = house.ref, extra = house.extra, label = house.label,
                        bed = house.bed, interior = house.interior }
    end
    return reply
end)

-- ── housing: server-side enter (CONTRACT §13.1) ───────────────────────────
-- Resolve one Config.Housing.enter arg from the SERVER-stored house entry:
--   'ref' / 'extra' / 'label' = that field, '=text' = literal "text", other strings / non-strings = literal,
--   tables = built recursively the same way.
local houseFields = { ref = true, extra = true, label = true }
local function houseArg(house, a, depth)
    if type(a) == 'string' then
        if a:sub(1, 1) == '=' then return a:sub(2) end
        if houseFields[a] then return house[a] end
        return a
    elseif type(a) == 'table' then
        if (depth or 0) > 4 then return nil end
        local t = {}
        for k, v in pairs(a) do t[k] = houseArg(house, v, (depth or 0) + 1) end
        return t
    end
    return a
end

RegisterNetEvent('nzm:server:enterHouse', function()
    local src = source
    local s = Sessions[src]
    if not s or not s.active or (s.stage ~= 'spawning' and s.stage ~= 'playing') then return end
    local sh = s.spawnHouse
    if not sh or sh.used or os.time() - (sh.at or 0) > 30 then return end
    local house = sh.house
    local hook = house and house.system and Config.Housing and Config.Housing.enter and Config.Housing.enter[house.system]
    if not hook or hook.side ~= 'serverExport' or type(hook.resource) ~= 'string' or type(hook.fn) ~= 'string' then return end
    sh.used = true
    if GetResourceState(hook.resource) ~= 'started' then
        print(('^1[nzm] enterHouse (%s): resource "%s" is not started^0'):format(house.system, hook.resource))
        return
    end

    -- arrays may hold nil (e.g. 'extra' unset): keep explicit positions
    local args, n = {}, 0
    for i, a in ipairs(hook.args or {}) do
        args[i] = houseArg(house, a)
        n = i
    end
    local ok, err = pcall(function()
        local ex = exports[hook.resource]           -- colon form: export proxies take (self, ...)
        return ex[hook.fn](ex, src, table.unpack(args, 1, n))
    end)
    if not ok then
        print(('^1[nzm] enterHouse (%s): %s:%s failed: %s^0'):format(house.system, hook.resource, hook.fn, tostring(err)))
    end
end)

RegisterNetEvent('nzm:server:spawned', function()
    local src = source
    local s = Sessions[src]
    if not s or not s.active then return end
    if s.stage == 'spawning' or s.stage == 'loaded' or s.stage == 'playing' then enterWorld(src, s) end
end)

-- Custom spawn handoff (Config.Spawn.custom): release the player to the other resource
lib.callback.register('nzm:handoff', function(src)
    local s = Sessions[src]
    if not s or (s.stage ~= 'loaded' and s.stage ~= 'spawning') or s.spawnMode ~= 'custom' then return false end
    enterWorld(src, s)
    return true
end)

-- ── delete ───────────────────────────────────────────────────────────────
lib.callback.register('nzm:delete', function(src, charId, typed)
    local s = Sessions[src]
    if not s or s.stage ~= 'select' then return { ok = false, msg = T('t_error') } end
    if not canDelete(src) then return { ok = false, msg = T('t_no_delete') } end
    if Limited(src, 'delete') then return { ok = false, msg = T('t_rate') } end
    local c = Validate.Id(charId) and s.byId[charId]
    if not c then return { ok = false, msg = T('t_error') } end
    -- a character an admin disabled stays put until an admin enables it again
    if c.disabled or NZ.Truthy((DB.Get(charId) or {}).disabled) then return { ok = false, msg = T('t_disabled') } end
    if Config.Characters.typeToConfirm and NZ.Trim(type(typed) == 'string' and typed or ''):lower() ~= charName(c):lower() then
        return { ok = false, msg = T('t_name_mismatch') }
    end
    local ok = Archive.Delete(src, charId, c, 'player')
    if not ok then return { ok = false, msg = T('t_error') } end
    s.byId[charId], s.bySlot[c.slot], s.raw[charId] = nil, nil, nil
    Logs.Send('deleted', src, { { 'Character', charName(c) }, { 'ID', charId }, { 'Archived', Archive.Enabled() and 'yes' or 'no' } })
    return { ok = true, msg = Archive.Enabled() and T('t_archived', (Config.Characters.archive or {}).days or 7) or T('t_deleted') }
end)

-- ── redeem (codes + Tebex) ───────────────────────────────────────────────
local function tebex(code)
    local cfg = ServerConfig.Tebex
    if not cfg.enabled then return nil end
    local secret = GetConvar(cfg.convar, '')
    if secret == '' then return nil end
    local p = promise.new()
    PerformHttpRequest(('https://plugin.tebex.io/payments/%s'):format(code), function(status, body)
        p:resolve(status == 200 and NZ.Decode(body) or nil)
    end, 'GET', '', { ['X-Tebex-Secret'] = secret })
    SetTimeout(8000, function() if p.state == 0 then p:resolve(nil) end end)
    local data = Citizen.Await(p)
    if not data or (data.status and data.status ~= 'Complete') then return nil end
    local add = 0
    for _, pkg in ipairs(data.packages or {}) do
        local per = cfg.packages[tostring(pkg.id)]
        if per then add = add + per * (tonumber(pkg.quantity) or 1) end
    end
    return add > 0 and add or nil
end

lib.callback.register('nzm:redeem', function(src, code)
    local s = Sessions[src]
    if not s then return { ok = false, msg = T('t_error') } end
    if Limited(src, 'redeem') then return { ok = false, msg = T('t_rate') } end
    code = NZ.Trim(type(code) == 'string' and code or '')
    if code == '' or #code > 64 or not code:match('^[%w%-_]+$') then return { ok = false, msg = T('t_redeem_bad') } end

    local add, kind
    local row = MySQL.single.await('SELECT slots, uses, used FROM `multichar_codes` WHERE code = ?', { code })
    if row then
        -- admin code: one redemption per owner (claimed first, so two sessions of one owner can't both pass),
        -- then the atomic use counter; give the claim back if the code is used up
        if MySQL.update.await('INSERT IGNORE INTO `multichar_redeemed` (code, owner, at) VALUES (?, ?, ?)', { code, s.owner, os.time() }) ~= 1 then
            return { ok = false, msg = T('t_redeem_bad') }
        end
        if MySQL.update.await('UPDATE `multichar_codes` SET used = used + 1 WHERE code = ? AND used < uses', { code }) ~= 1 then
            MySQL.update.await('DELETE FROM `multichar_redeemed` WHERE code = ? AND owner = ?', { code, s.owner })
            return { ok = false, msg = T('t_redeem_bad') }
        end
        add, kind = tonumber(row.slots) or 0, 'code'
    else
        if not ServerConfig.Tebex.enabled then return { ok = false, msg = T('t_redeem_bad') } end
        -- a transaction redeemed before stays redeemed even if an admin deleted its multichar_codes row
        if MySQL.scalar.await('SELECT 1 FROM `multichar_redeemed` WHERE code = ? LIMIT 1', { code }) then
            return { ok = false, msg = T('t_redeem_bad') }
        end
        add = tebex(code)
        if not add then return { ok = false, msg = T('t_redeem_bad') } end
        -- the primary key makes a transaction id redeemable exactly once, even under a race
        local ok, id = pcall(MySQL.insert.await, 'INSERT INTO `multichar_codes` (code, slots, uses, used, created_at) VALUES (?, ?, 1, 1, ?)', { code, add, os.time() })
        if not ok or not id then return { ok = false, msg = T('t_redeem_bad') } end
        kind = 'tebex'
    end
    MySQL.insert.await('INSERT IGNORE INTO `multichar_redeemed` (code, owner, at) VALUES (?, ?, ?)', { code, s.owner, os.time() })
    if add <= 0 then return { ok = false, msg = T('t_redeem_bad') } end

    DB.AddExtra(s.owner, add)
    Logs.Send('redeem', src, { { 'Code', code }, { 'Source', kind }, { 'Slots', add } })
    return { ok = true, msg = T('t_redeemed', add) }
end)

RegisterNetEvent('nzm:server:quit', function()
    local src = source
    local s = Sessions[src]
    if s and s.stage ~= 'playing' then DropPlayer(src, T('t_quit')) end
end)

-- ── relog ────────────────────────────────────────────────────────────────
local relogAt = {}

function Relog(src, force)
    local s = Sessions[src]
    if not s or s.stage ~= 'playing' then
        if not force then TriggerClientEvent('nzm:client:notify', src, T('t_relog_busy'), 'error') end
        return false
    end
    local cd = Config.Relog.command.cooldown or 0
    local now = os.time()
    if not force and relogAt[src] and now - relogAt[src] < cd then
        TriggerClientEvent('nzm:client:notify', src, T('t_relog_wait', cd - (now - relogAt[src])), 'error')
        return false
    end
    relogAt[src] = now

    s.stage = 'relogging'
    TriggerClientEvent('nzm:client:relogPrepare', src)
    Wait(700)
    if not GetPlayerName(src) or Sessions[src] ~= s then return false end   -- dropped meanwhile
    flushPlaytime(s)
    local name = s.raw and s.raw[s.active] and charName(s.raw[s.active]) or s.active
    local previous = s.active
    pcall(Bridge.Logout, src)
    if not GetPlayerName(src) then return false end
    Logs.Send('relog', src, { { 'From', name or '-' }, { 'Forced', force and 'yes' or 'no' } })
    Sessions[src] = nil
    Weapons.Forget(previous)
    relogFlag[src] = true
    TriggerClientEvent('nzm:client:open', src)
    Squads.NotifyLinked(previous)                     -- linked lobbies: online flag changed
    return true
end

-- Relog POINT (client/relog.lua): only valid while standing at one of the configured points
RegisterNetEvent('nzm:server:relog', function()
    local src = source
    local ped = GetPlayerPed(src)
    if not ped or ped == 0 then return end
    local pos, near = GetEntityCoords(ped), false
    for _, p in ipairs(Config.Relog.points or {}) do
        if #(pos - vector3(p.coords.x, p.coords.y, p.coords.z)) <= (Config.Relog.distance or 1.6) + 3.0 then near = true break end
    end
    if not near then return end
    Relog(src, false)
end)

-- ── lifecycle ────────────────────────────────────────────────────────────
local function closeSession(src)
    local s = Sessions[src]
    if not s then return end
    flushPlaytime(s)
    Sessions[src] = nil
    if s.active then
        Weapons.Forget(s.active)
        Squads.NotifyLinked(s.active)
    end
end

AddEventHandler('playerDropped', function()
    local src = source
    Buckets.World(src)
    closeSession(src)
    Validate.Forget(src)
    relogAt[src], relogFlag[src] = nil, nil
end)

AddEventHandler('onResourceStop', function(res)
    if res ~= NZ.Resource then return end
    for src, s in pairs(Sessions) do
        flushPlaytime(s)
        if s.stage ~= 'playing' then Buckets.World(src) end
    end
end)

-- Flush playtime every 5 minutes so crashes lose little
CreateThread(function()
    while true do
        Wait(300000)
        for _, s in pairs(Sessions) do
            if s.stage == 'playing' then flushPlaytime(s) end
        end
    end
end)

-- Framework logouts triggered by other resources (e.g. an admin menu) close our session too
local function frameworkLogout(src)
    local s = Sessions[src]
    if s and s.stage == 'playing' then closeSession(src) end
end

if NZ.IsQB then
    AddEventHandler('QBCore:Server:OnPlayerUnload', frameworkLogout)
    AddEventHandler('qbx_core:server:playerLoggedOut', frameworkLogout)
elseif NZ.IsESX then
    AddEventHandler('esx:playerLogout', frameworkLogout)
end
