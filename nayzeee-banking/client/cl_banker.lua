if BankLocked then return end

-- ═══════════════════════════════════════════════════════════
--  BANK SITES AND THE BANKERS WHO TALK
--
--  Which bank's site opens, and the conversation at the counter:
--  the camera turns to the banker, he greets the player out loud,
--  the player picks what they came for, and the site opens on that
--  page while he answers.
--
--  The page (web/js/banker.js) plays the recordings and draws the
--  choices and subtitles. It tells this file when he starts and
--  stops talking, so his face and hands move with the voice.
-- ═══════════════════════════════════════════════════════════

local function B() return Config.Banker or {} end

-- ── the player's own choices, kept on their PC ───────────
local function pref(key) return GetResourceKvpString('nz_bank:' .. key) end

local function siteMode()
    local saved = pref('mode')
    if saved == 'light' or saved == 'dark' then return saved end
    return Config.SiteMode == 'light' and 'light' or 'dark'
end

local function language()
    local saved = pref('lang')
    if saved and Bankers[saved] then return saved end
    local want = B().language
    if want == nil or want == 'auto' then want = Config.Locale end
    return Bankers[want] and want or 'en'
end

RegisterNUICallback('prefs', function(data, cb)
    if data and (data.mode == 'light' or data.mode == 'dark') then SetResourceKvp('nz_bank:mode', data.mode) end
    if data and data.rail ~= nil then SetResourceKvp('nz_bank:rail', data.rail and '1' or '0') end
    if data and data.lang and Bankers[data.lang] then SetResourceKvp('nz_bank:lang', data.lang) end
    cb(1)
end)

-- ═══════════════════════════════════════════════════════════
--  SITES
-- ═══════════════════════════════════════════════════════════
--- A bare file name lives in web/images/; a full URL is used as given.
local function imageUrl(file)
    if type(file) ~= 'string' or file == '' then return nil end
    if file:find('^%a[%w+.-]*://') then return file end
    return ('https://cfx-nui-%s/web/images/%s'):format(GetCurrentResourceName(), file)
end

--- A bank's logo, best first: the one named in Config.Sites, the files in
--- web/images/banks/, then the game's own picture of it (gameLogo), read from the
--- player's game. With none of them the page draws its own mark.
---
---   <id>.png             the logo, for dark pages     <id>-light.png       for light ones
---   <id>-icon.png        the badge on its own         <id>-icon-light.png  the same, light
---
--- Only the first is needed; each missing one falls back to the nearest that is there.
local files = {}
local function siteLogo(id)
    local s = Config.Sites[id]
    if s.logo and s.logo ~= '' then
        local full = imageUrl(s.logo)
        return { full = full, light = imageUrl(s.logoLight) or full, icon = imageUrl(s.icon) or full }
    end
    if not files[id] then
        local function find(name)
            local file = ('banks/%s.png'):format(name)
            return LoadResourceFile(GetCurrentResourceName(), 'web/images/' .. file) and imageUrl(file) or nil
        end
        local full, icon = find(id), find(id .. '-icon')
        files[id] = { full = full, light = find(id .. '-light') or full, icon = icon or full,
                      iconLight = find(id .. '-icon-light') or icon or find(id .. '-light') or full }
    end
    if files[id].icon then return files[id] end
    local g = s.gameLogo
    if g and HasStreamedTextureDictLoaded(g[1]) then
        return { icon = ('https://nui-img/%s/%s'):format(g[1], g[2] or g[1]) }
    end
end

-- the game's bank pictures are small: load them once and keep them
CreateThread(function()
    for _, s in pairs(Config.Sites or {}) do
        if s.gameLogo then RequestStreamedTextureDict(s.gameLogo[1], false) end
    end
end)

--- tagline / points may be one text for everyone or one per language.
local function spoken(v, lang)
    if type(v) == 'table' and (v.en or v[lang]) then return v[lang] or v.en end
    return v
end

--- Everything the page needs to dress up as one bank.
function Bank.sitePayload(id)
    id = NZSites.valid(id) or NZSites.default()
    local s = id and Config.Sites[id]
    if not s then return nil end
    local lang = language()
    return {
        id = id, style = s.style or id, name = s.name or id, domain = s.domain or 'www.bank.ls',
        accent = s.accent, accentLight = s.accentLight, accentDark = s.accentDark,
        logo = siteLogo(id), rail = pref('rail') == '1', tagline = spoken(s.tagline, lang), points = spoken(s.points, lang),
        mode = siteMode(), signin = (Config.SignIn and Config.SignIn.enabled) and {
            seconds = tonumber(Config.SignIn.seconds) or 2.4, text = (Bankers[lang] or Bankers.en).signin
        } or nil
    }
end

--- The site an ATM belongs to.
function Bank.atmSite(model)
    local map = Config.ATMSites or {}
    return NZSites.valid(model and map[model]) or NZSites.valid(map.default) or NZSites.default()
end

--- Config.UI repainted for one bank, for the ATM's own screen.
function Bank.siteUI(ui, id)
    local s = Config.Sites and Config.Sites[NZSites.valid(id) or NZSites.default() or '']
    if not s then return ui end
    local out = {}
    for k, v in pairs(ui or {}) do out[k] = v end
    out.accent, out.accentLight, out.accentDark = s.accent or out.accent, s.accentLight or s.accent, s.accentDark or s.accent
    out.name = s.name or out.name
    -- the logo in the wide spots, the badge on the boot screen
    local logo = siteLogo(NZSites.valid(id) or NZSites.default()) or {}
    out.logo, out.mark = logo.full or '', logo.icon or ''
    out.badge = s.style or id
    return out
end

--- The branch the player is stood at: its place in Config.Banks.
function Bank.nearestBranch()
    local pos = GetEntityCoords(PlayerPedId())
    local best, bestD
    for i, b in ipairs(Config.Banks or {}) do
        local d = #(pos - vector3(b.coords.x, b.coords.y, b.coords.z))
        if not bestD or d < bestD then best, bestD = i, d end
    end
    return best, bestD
end

-- ═══════════════════════════════════════════════════════════
--  THE BANKER
-- ═══════════════════════════════════════════════════════════
local talk            -- { i, ped, cam, radar } while a conversation or its site is up
local speaker         -- the ped whose face the voice belongs to
local lastTalk = {}   -- [branch] = when, so he remembers someone who only just left

--- Bank.talking keeps the Banking Manager from rebuilding tellers under us.
Bank.talking = false

local function voiceOf(i, ped)
    local bank = Config.Banks[i] or {}
    if bank.voice then return bank.voice end
    if ped and DoesEntityExist(ped) and not IsPedMale(ped) then return B().femaleVoice or 'claire' end
    local s = Config.Sites and Config.Sites[NZSites.ofBank(bank)]
    return s and s.voice or 'marcus'
end

local function nameOf(i, voice)
    local bank = Config.Banks[i] or {}
    return bank.banker or (B().names and B().names[voice]) or (voice:sub(1, 1):upper() .. voice:sub(2))
end

--- What the page needs to speak as this banker, in every language there is.
local function bankerPayload(i, ped)
    local voice = voiceOf(i, ped)
    local langs = {}
    for id, b in pairs(Bankers) do
        langs[#langs + 1] = { id = id, name = b.name or id, lines = b.lines or {}, menu = b.menu or {} }
    end
    -- English first, the rest by name
    table.sort(langs, function(a, b) if (a.id == 'en') ~= (b.id == 'en') then return a.id == 'en' end return a.id < b.id end)
    local s = Config.Sounds or {}
    return {
        name = nameOf(i, voice), voice = voice, lang = language(), langs = langs,
        subtitles = B().subtitles ~= false,
        volume = s.enabled and (tonumber(B().volume) or 0.8) or 0
    }
end

--- One line from the banker of branch `i`, with no conversation around it.
function Bank.bankerSay(i, line)
    if B().enabled == false or not Config.SpawnPeds then return end
    i = i or Bank.nearestBranch()
    local ped = i and Bank.peds[i]
    if not ped or not DoesEntityExist(ped) then return end
    speaker = ped
    SendNUIMessage({ action = 'say', line = line, banker = bankerPayload(i, ped) })
end

-- ── face and hands ───────────────────────────────────────
local GESTURES = {
    hello = 'gesture_hello', bye = 'gesture_bye_soft', sure = 'gesture_nod_yes_soft',
    explain = 'gesture_hand_down', sorry = 'gesture_shrug_soft'
}

local function dict(name)
    if HasAnimDictLoaded(name) then return true end
    if not DoesAnimDictExist(name) then return false end
    return pcall(lib.requestAnimDict, name, 1500)
end

RegisterNUICallback('bankerSpeak', function(data, cb)
    cb(1)
    local ped = speaker
    if not ped or not DoesEntityExist(ped) then return end
    local male = IsPedMale(ped)
    if not (data and data.on) then
        local mood = male and 'facials@gen_male@variations@normal' or 'facials@gen_female@variations@normal'
        if dict(mood) then PlayFacialAnim(ped, 'mood_normal_1', mood) end
        return
    end
    if dict('mp_facial') then PlayFacialAnim(ped, 'mic_chatter', 'mp_facial') end
    -- hands only in a conversation: at the money counter they are busy
    local clip = talk and talk.ped == ped and GESTURES[data.gesture or 'explain']
    local d = male and 'gestures@m@standing@casual' or 'gestures@f@standing@casual'
    if clip and dict(d) then TaskPlayAnim(ped, d, clip, 4.0, -4.0, 2200, 48, 0.0, false, false, false) end
end)

-- ── the camera ───────────────────────────────────────────
local function faceCamera(ped)
    local c = B().camera or {}
    local head = GetPedBoneCoords(ped, 31086, 0.0, 0.0, 0.0)
    local fwd, right = GetEntityForwardVector(ped), nil
    right = vector3(fwd.y, -fwd.x, 0.0)
    local at = head + fwd * (c.distance or 1.15) + right * (c.side or 0.18) + vector3(0.0, 0.0, c.up or 0.02)
    -- looking past his left shoulder leaves the right of the screen free for the choices
    local look = head - right * (c.offset or 0.24) - vector3(0.0, 0.0, 0.06)
    local cam = CreateCam('DEFAULT_SCRIPTED_CAMERA', true)
    SetCamCoord(cam, at.x, at.y, at.z)
    PointCamAtCoord(cam, look.x, look.y, look.z)
    SetCamFov(cam, (c.fov or 42.0) + 0.0)
    SetCamActive(cam, true)
    RenderScriptCams(true, true, 650, true, true)
    return cam
end

local function dropCamera(t, ease)
    if t.cam then
        RenderScriptCams(false, ease ~= 0, ease or 500, true, true)
        DestroyCam(t.cam, false)
        t.cam = nil
    end
    if t.radar then DisplayRadar(true) t.radar = nil end
end

--- The conversation is over: camera back, banker back to idling.
function Bank.endTalk(ease)
    local t = talk
    if not t then return end
    talk = nil
    Bank.talking = false
    dropCamera(t, ease)
    lastTalk[t.i] = GetGameTimer()
    if DoesEntityExist(t.ped) then
        TaskClearLookAt(t.ped)
        ClearPedTasks(t.ped)
        TaskStartScenarioInPlace(t.ped, 'WORLD_HUMAN_STAND_IMPATIENT', 0, true)
    end
end

--- Someone knocked over, dragged off or driven away is not talking any more.
local function watch(t)
    CreateThread(function()
        while talk == t do
            local me = PlayerPedId()
            if not Bank.isOpen and not t.opening and (IsEntityDead(me) or IsPedRagdoll(me)
                or IsPedInAnyVehicle(me, false) or not DoesEntityExist(t.ped)
                or #(GetEntityCoords(me) - GetEntityCoords(t.ped)) > 5.0) then
                SendNUIMessage({ action = 'talkEnd' })
                SetNuiFocus(false, false)
                Bank.endTalk()
                return
            end
            -- the player stands where the camera does; hidden on this screen only
            SetEntityLocallyInvisible(me)
            Wait(0)
        end
    end)
end

local OPTIONS = {
    account = { page = 'dashboard' },
    card    = { page = 'cards',   feature = function() return Config.Cards and Config.Cards.enabled end },
    loan    = { page = 'loans',   feature = function() return Config.Loans and Config.Loans.enabled end },
    savings = { page = 'savings', feature = function() return Config.Savings and Config.Savings.enabled end },
    bills   = { page = 'bills',   feature = function() return Config.Bills and Config.Bills.enabled end },
}

local function greeting(i, siteId)
    local before = lastTalk[i]
    if before and GetGameTimer() - before < (B().remember or 180) * 1000 then return { 'greet_back' } end
    local h = GetClockHours()
    local hello = (h >= 5 and h < 12) and 'greet_morning' or (h >= 12 and h < 18) and 'greet_afternoon' or 'greet_evening'
    return { hello, 'welcome_' .. siteId }
end

--- Walk up to the banker of branch `i`.
function Bank.talk(i)
    if talk or Bank.isOpen or Bank.managerOpen or Bank.placing or Bank.tellerBusy then return end
    local ped = Bank.peds[i]
    if B().enabled == false or not ped or not DoesEntityExist(ped) then
        return Bank.openUI('bank', { branch = i })
    end

    if not Bank.branchOpen() then
        Bank.bankerSay(i, 'closed')
        return Bank.notify(L('branch_closed'), L('branch_opens', Config.WorkingHours.openHour), 'error')
    end

    local siteId = NZSites.ofBank(Config.Banks[i])
    local options = {}
    for _, id in ipairs(B().options or { 'account', 'card', 'loan', 'savings', 'bills' }) do
        local o = OPTIONS[id]
        if o and (not o.feature or o.feature()) then options[#options + 1] = id end
    end

    local t = { i = i, ped = ped }
    talk, speaker, Bank.talking = t, ped, true
    ClearPedTasks(ped)
    TaskLookAtEntity(ped, PlayerPedId(), -1, 2048, 3)
    if not IsRadarHidden() then t.radar = true DisplayRadar(false) end
    if B().camera and B().camera.enabled ~= false then t.cam = faceCamera(ped) end

    SetNuiFocus(true, true)
    SendNUIMessage({ action = 'talk', site = Bank.sitePayload(siteId), banker = bankerPayload(i, ped),
                     options = options, greet = greeting(i, siteId) })
    watch(t)
end

RegisterNUICallback('talkPick', function(data, cb)
    cb(1)
    local t, o = talk, data and OPTIONS[data.id]
    if not t or not o or t.opening then return end
    t.opening = true
    local opened = Bank.openUI('bank', { branch = t.i, page = o.page })
    t.opening = false
    if opened then return end
    SendNUIMessage({ action = 'talkEnd' })
    SetNuiFocus(false, false)
    Bank.endTalk()
end)

RegisterNUICallback('talkLeave', function(_, cb)
    cb(1)
    if not talk or talk.opening or Bank.isOpen then return end
    SetNuiFocus(false, false)
    Bank.endTalk()
end)

AddEventHandler('onResourceStop', function(resource)
    if resource ~= GetCurrentResourceName() or not talk then return end
    dropCamera(talk, 0)
end)

--- Another resource can open the conversation with the nearest banker.
exports('talkToBanker', function()
    local i, d = Bank.nearestBranch()
    if i and d <= 6.0 then Bank.talk(i) end
end)
