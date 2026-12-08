if not NAYZEEE_LOCK_OK then return end

--[[
    NUI -> Lua callbacks (contract §7.2). Every reply shape is exact; slow work (cameras, scene rebuilds)
    runs in a thread so the UI never waits on it unless the contract asks for a result.
]]

-- ── UiConfig (reply of `ready`) ──────────────────────────────────────────
local function accent()
    local a = Config.UI.accent
    local list = Config.UI.accents or {}
    if type(a) == 'string' and list[a] then return list[a] end
    if type(a) == 'string' and a:sub(1, 1) == '#' then return { a, a, a } end
    for _, v in pairs(list) do return v end
    return { '#0fd4c4', '#08afa2', '#067d74' }
end

local function uiConfig()
    local themes = {}
    for _, id in ipairs(NZ.ThemeIds()) do
        local t = Config.LobbyThemes[id]
        themes[#themes + 1] = {
            id = id, label = t.label, description = t.description, icon = t.icon, category = t.category,
            palette = t.palette, mood = t.mood, moods = t.moods, inFlight = t.flight ~= nil, pets = t.pets ~= false,
            holiday = t.holiday and tonumber(t.holiday.month) or nil,          -- month badge / Seasonal filter (§11)
            holidayFrom = t.holiday and t.holiday.from or nil,                 -- 'MM-DD' window for the locked card label
            holidayTo = t.holiday and t.holiday.to or nil,
            decor = t.decor,
            showcase = Scene.ShowcaseIndex(t) ~= nil or nil,                      -- §23 owned car can stand here
        }
    end
    local moods = {}
    for _, m in ipairs(Config.Moods) do moods[#moods + 1] = { id = m.id, label = m.label, icon = m.icon, swatch = m.swatch } end
    local poses = {}
    for _, p in ipairs(Config.Poses) do
        poses[#poses + 1] = { id = p.id, label = p.label, icon = p.icon, category = p.category,
            prop = p.props ~= nil and #p.props > 0, weapon = p.weapon ~= false }
    end
    local couples = {}
    for _, c in ipairs(Config.CoupleAnimations) do couples[#couples + 1] = { id = c.id, label = c.label, icon = c.icon } end
    local pets = {}
    for _, p in ipairs(Config.Pets.list or {}) do pets[#pets + 1] = { id = p.id, label = p.label, icon = p.icon or p.kind, kind = p.kind } end

    local R, W, UI, SE = Config.Registration, Config.WeaponShowcase, Config.UI, Config.Seasonal or {}
    local PC, DA = UI.personalColors or {}, UI.discordAvatars or {}
    local RN = Config.Characters.rename or {}
    local CC, BD = Config.CharacterCard or {}, Config.Birthday or {}
    return {
        version = NZ.Version,
        veil    = Main.veil ~= false,                 -- false = drop the boot veil right away (e.g. resource restarted mid-game)
        locale  = (NZ.Strings and NZ.Strings.ui) or {},
        lang    = Locales[Config.Locale] and Config.Locale or 'en',   -- built-in UI language (web/src/i18n)
        ui = {
            serverName = UI.serverName, tagline = UI.tagline, logo = UI.logo, accent = accent(), accentKey = UI.accent,
            accents = UI.accents, socials = UI.socials, keys = UI.keys, scale = UI.scale, currency = UI.currency,
            dateFormat = UI.dateFormat, showOnline = UI.showOnline, nameplates = UI.nameplates,
            holidaySkin = UI.holidaySkin ~= false,                                      -- §14
            personalColors = {                                                          -- §15
                enabled = PC.enabled ~= false and next(PC) ~= nil,
                custom  = PC.custom ~= false,
                presets = type(PC.presets) == 'table' and PC.presets or {},
            },
            discordAvatars = { enabled = DA.enabled ~= false, animated = DA.animated ~= false, size = tonumber(DA.size) or 128 },   -- §18
        },
        rename = { enabled = RN.enabled == true, cooldownDays = tonumber(RN.cooldownDays) or 0,                       -- §16
            cost = tonumber(RN.cost) or 0, account = RN.account or 'bank' },
        card = { enabled = CC.enabled ~= false, money = CC.showMoney ~= false, location = CC.showLocation ~= false, phone = CC.showPhone ~= false },   -- §20
        birthday = { enabled = BD.enabled == true, banner = BD.banner ~= false },                                               -- §21
        vehicles = { enabled = (Config.LobbyVehicle or {}).enabled ~= false, default = (Config.LobbyVehicle or {}).default or 'first' },   -- §23
        together = { enabled = (Config.Together or {}).enabled ~= false and Config.Squad.enabled ~= false, joinInCity = (Config.Together or {}).joinInCity ~= false },   -- §25
        photo = { enabled = (Config.Photo or {}).enabled ~= false, discord = (Config.Photo or {}).discord ~= false,
            gallery = tonumber((Config.Photo or {}).gallery) or 8 },                                                                  -- §24
        outfits = { enabled = (Config.Outfits or {}).enabled ~= false },                                                         -- §22
        archive = { enabled = (Config.Characters.archive or {}).enabled ~= false, days = tonumber((Config.Characters.archive or {}).days) or 0 },   -- §19
        start = Config.StartScreen,
        themes = themes,
        moods = moods,
        poses = poses,
        couplePoses = couples,
        pets = pets,
        petOptions = { enabled = Config.Pets.enabled ~= false, names = Config.Pets.names ~= false },
        scenePick = Config.Scene.playerPick ~= false,
        weapon = { mode = W.mode, allowNone = W.allowNone ~= false, allowAuto = W.allowAuto ~= false, enabled = W.enabled ~= false },
        registration = {
            nameMin = R.name.min, nameMax = R.name.max, blacklist = R.name.blacklist, minAge = R.dob.minAge, maxAge = R.dob.maxAge,
            height = R.height, nationality = R.nationality, backstory = R.backstory, genders = R.genders,
        },
        nationalities = Config.Nationalities or {},
        cameraModes = { 'squad', 'duo', 'body', 'face' },
        squad = { enabled = Config.Squad.enabled ~= false, maxLinks = Config.Squad.maxLinks, searchMin = Config.Squad.searchMin,
            couples = Config.Squad.couples ~= false },
        audio = { ambience = Config.Audio.ambience ~= false, uiSounds = Config.Audio.uiSounds ~= false, volume = Config.Audio.volume },
        typeToConfirm = Config.Characters.typeToConfirm ~= false,
        seasonal = { enabled = SE.enabled ~= false, overlay = SE.overlay ~= false, showLocked = SE.showLocked ~= false },
        settings = Settings.data,
    }
end

-- ── helpers ──────────────────────────────────────────────────────────────
local function cb(name, fn)
    RegisterNUICallback(name, function(data, reply)
        local ok, res = pcall(fn, type(data) == 'table' and data or {})
        if not ok then
            print(('^1[nzm] NUI %s failed: %s^0'):format(name, res))
            res = { ok = false, msg = NZ.T('t_error') }
        end
        if res == nil then res = true end
        reply(res)
    end)
end

-- Async actions reply true right away and do their work in a thread
local function async(fn)
    return function(d)
        CreateThread(function()
            local ok, err = pcall(fn, d)
            if not ok then print(('^1[nzm] NUI async failed: %s^0'):format(err)) end
        end)
        return true
    end
end

-- Squad calls always act on the selected character; success refreshes squad + lobby actors
local function squadCall(name, ...)
    local id = Main.SelectedId()
    if not id or not Config.Squad.enabled then return { ok = false, msg = NZ.T('t_sq_disabled') } end
    local r = lib.callback.await(name, false, id, ...)
    if r and r.ok then CreateThread(Main.RefreshSquad) end
    return r or { ok = false, msg = NZ.T('t_error') }
end

-- ── callbacks ────────────────────────────────────────────────────────────
cb('frozen', function(d)
    local id = tonumber(d.id)
    if id then U.freezeAck[id] = d.ok == true end
    return true
end)

cb('ready', function()
    local config = uiConfig()          -- build first: if this errors, Lua must not think the UI is listening
    Main.nuiReady = true
    -- NUI reloaded (or loaded late) while the lobby is up: replay the current view
    if Main.open and Main.mode ~= 'busy' and Main.mode ~= 'boot' then
        CreateThread(function() Wait(100) Main.Resend() end)
    end
    return config
end)

cb('startContinue', async(function() Start.Continue() end))
cb('select',  async(function(d) Main.Select(d.slot) end))
cb('camera',  async(function(d) Main.SetCamera(d.mode) end))
cb('previewPref', async(function(d) Main.PreviewPref(d.slot, d.key, d.value) end))
cb('setPref', function(d) return Main.SetPref(d.slot, d.key, d.value) end)
cb('play',    async(function(d) Main.Play(d.slot) end))

-- §25 deploy together
cb('tgInvite',  function(d) return Main.TogetherInvite(d.targetId) end)
cb('tgRespond', function(d) return Main.TogetherRespond(d.accept == true) end)
cb('tgReady',   function(d) return Main.TogetherReady(d.on == true) end)
cb('tgLeave',   function() return lib.callback.await('nzm:tgLeave', false) or { ok = false } end)

-- §24 photo mode
cb('photoStart',   function() return { ok = Photo.Start() == true } end)
cb('photoResume',  function() Photo.Resume() return true end)
cb('photoExit',    async(function() Photo.Stop() end))
cb('photoSave',    function(d) return { ok = Photo.Save(d.thumb, { name = d.name }) } end)
cb('photoDiscord', function(d) return { ok = Photo.Discord(d.img) } end)
cb('photoGallery', function() return { list = Photo.Gallery() } end)
cb('photoDelete',  function(d) return { ok = Photo.Delete(d.i) } end)

cb('spawnHover',   async(function(d) Spawn.Hover(d.id) end))
cb('spawnFav',     function(d) return lib.callback.await('nzm:spawnFav', false, type(d.key) == 'string' and d.key or '') or { ok = false } end)
cb('spawnConfirm', function(d) return { ok = Spawn.Confirm(d.id) == true } end)

cb('createStart',  function(d) return Create.Start(d.slot) end)
cb('createGender', async(function(d) Create.Gender(d.gender) end))
cb('createCancel', async(function() Create.Cancel() end))
cb('createSubmit', function(d) return Create.Submit(d.form) end)

cb('delete', function(d) return Main.Delete(d.slot, d.confirm) end)
cb('rename', function(d) return Main.Rename(d.slot, d.firstname, d.lastname) end)

cb('squadSearch', function(d)
    local id = Main.SelectedId()
    local q = NZ.Trim(d.query)
    if not id or #q < (Config.Squad.searchMin or 3) and not tonumber(q) then return { results = {} } end
    local r = lib.callback.await('nzm:squad:search', false, id, q)
    return { results = type(r) == 'table' and r or {} }
end)
cb('squadRequest', function(d) return squadCall('nzm:squad:request', d.target, d.type) end)
cb('squadRespond', function(d) return squadCall('nzm:squad:respond', d.id, d.accept == true) end)
cb('squadRemove',  function(d) return { ok = squadCall('nzm:squad:remove', d.id).ok == true } end)
cb('squadSwitch',  function(d) return squadCall('nzm:squad:switch', d.id, d.type) end)
cb('squadSlot',    function(d) return { ok = squadCall('nzm:squad:slot', d.id, tonumber(d.slot)).ok == true } end)
cb('squadVisible', function(d) return { ok = squadCall('nzm:squad:visible', d.id, d.visible == true).ok == true } end)

cb('settings', function(d)
    local prev = NZ.Copy(Settings.data)
    local now = Settings.Save(d.settings or {})
    CreateThread(function()
        if prev.muted ~= now.muted or prev.ambientVolume ~= now.ambientVolume then Audio.Refresh() end
        if prev.perf ~= now.perf then
            Lights.Build()
            -- ambient particle FX are skipped entirely in performance mode (§12)
            if now.perf then Scene.StopFx() elseif Main.open and Scene.loaded then Scene.StartFx() end
        end
        -- sway / DoF / perf live on the camera itself: re-frame so the new look applies
        if (prev.sway ~= now.sway or prev.dof ~= now.dof or prev.perf ~= now.perf)
            and Main.open and not Main.busy and (Main.mode == 'lobby' or Main.mode == 'create') then
            Cam.Mode(Main.camera, 400)
        end
    end)
    return now
end)

cb('sound', function(d) Audio.Play(d.name) return true end)
cb('redeem', function(d) return Main.Redeem(NZ.Trim(d.code)) end)

cb('quit', function()
    TriggerServerEvent('nzm:server:quit')
    return true
end)
