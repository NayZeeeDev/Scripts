--[[
    NAYZEEE RADIO LIST · player settings, key and panel

    Settings are saved on the player's PC (client KVP), so they cost the server
    nothing. Hold the key to hide / show the list, tap it to expand the roster.
]]

local KVP = 'nzrl_settings_v1'

-- keys a player may change, with their type and limits
local SCHEMA = {
    layout = { 'enum', { bar = true, list = true, both = true } },
    skin = { 'enum', { clear = true, glass = true, solid = true } },
    barStyle = { 'enum', { full = true, slim = true, dock = true } },
    listStyle = { 'enum', { roster = true, overlay = true, compact = true, cards = true } },
    talkStyle = { 'enum', { wave = true, noise = true, ring = true } },
    ringColor = { 'enum', { accent = true, green = true, custom = true } },
    accentColor = { 'color' }, textColor = { 'color' }, ringCustom = { 'color' }, bgColor = { 'color' },
    bgOpacity = { 'num', 0, 1.5 }, fontScale = { 'num', 0.8, 1.4 }, portraitScale = { 'num', 0.7, 1.5 },
    listWidth = { 'int', 220, 420 }, nameMax = { 'int', 8, 32 }, shadow = { 'num', 0, 1.5 }, alertVolume = { 'num', 0, 1 },
    nameFont = { 'enum', { lexend = true, mono = true, pixel = true } },
    nameMode = { 'enum', { full = true, first = true, initials = true, callsign = true } },
    sortMode = { 'enum', { join = true, name = true, callsign = true, distance = true } },
    selfMode = { 'enum', { first = true, order = true, hide = true } },
    motion = { 'enum', { full = true, reduced = true, off = true } },
    soundPack = { 'enum', { soft = true, radio = true, hacker = true, off = true } },
    namesUpper = { 'bool' }, showHeader = { 'bool' }, showFreq = { 'bool' }, showTimer = { 'bool' },
    showHint = { 'bool' }, showMeta = { 'bool' }, showCount = { 'bool' },
    showDistance = { 'bool' }, showTags = { 'bool' }, jobTheme = { 'bool' }, history = { 'bool' },
    avatarShape = { 'enum', { circle = true, square = true, octagon = true, hexagon = true, chamfer = true } },
    avatarSource = { 'enum', { auto = true, discord = true, headshot = true, initials = true } },
    weaponStyle = { 'enum', { image = true, silhouette = true } },
    listScale = { 'num', 0.6, 1.6 },
    animatedAvatars = { 'bool' }, snap = { 'bool' }, showActivity = { 'bool' }, activityLabels = { 'bool' },
    showShots = { 'bool' }, shotFeed = { 'bool' },
    shape = { 'enum', { cut = true, twin = true, mirror = true, bevel = true, crest = true, flip = true, step = true, blade = true, notch = true, round = true } },
    scale = { 'num', 0.6, 1.6 },
    opacity = { 'num', 0.4, 1.0 },
    volume = { 'num', 0, 1 },
    barTiles = { 'int', 3, 16 },
    listRows = { 'int', 4, 30 },
    autoHideLinger = { 'int', 1, 30 },
    showServerId = { 'bool' }, showCallsign = { 'bool' }, showJob = { 'bool' }, talkersFirst = { 'bool' },
    leetHeader = { 'bool' }, glitch = { 'bool' }, feed = { 'bool' }, sounds = { 'bool' }, autoHide = { 'bool' },
    headshots = { 'bool' },
    barPos = { 'pos' }, listPos = { 'pos' },
}

local function defaults()
    local d = {}
    for k in pairs(SCHEMA) do d[k] = Config.UI[k] end
    return d
end

local function clean(input, base)
    local out = base or defaults()
    if type(input) ~= 'table' then return out end
    for k, rule in pairs(SCHEMA) do
        local v = input[k]
        local t = rule[1]
        if v ~= nil then
            if t == 'bool' then
                out[k] = v == true
            elseif t == 'color' then
                if v == '' or (type(v) == 'string' and v:match('^#%x%x%x%x%x%x$')) then out[k] = v end
            elseif t == 'enum' then
                if rule[2][v] then out[k] = v end
            elseif t == 'num' or t == 'int' then
                v = tonumber(v)
                if v then
                    v = math.max(rule[2], math.min(rule[3], v))
                    out[k] = t == 'int' and math.floor(v + 0.5) or v
                end
            elseif t == 'pos' then
                if v == false then
                    out[k] = nil
                elseif type(v) == 'table' and tonumber(v.x) and tonumber(v.y) then
                    out[k] = { x = math.max(0, math.min(1, tonumber(v.x))), y = math.max(0, math.min(1, tonumber(v.y))) }
                end
            end
        end
    end
    return out
end

local function load()
    if not Config.UI.allowPlayerSettings then return defaults() end
    local raw = GetResourceKvpString(KVP)
    if not raw or raw == '' then return defaults() end
    local ok, t = pcall(json.decode, raw)
    return clean(ok and t or nil)
end

NZ.Settings = load()

local function keyLabel()
    local s = GetControlInstructionalButton(0, joaat('+nzrl_peek') | 0x80000000, true)
    if type(s) == 'string' and s:sub(1, 2) == 't_' then return s:sub(3) end
    return nil
end

-- Weapon pictures: the inventory's own images when it has them.
local function weaponTemplate()
    local t = Config.WeaponImages
    if t ~= 'auto' then return type(t) == 'string' and t or '' end
    local known = {
        { 'ox_inventory', 'nui://ox_inventory/web/images/{NAME}.png' },
        { 'qb-inventory', 'nui://qb-inventory/html/images/{name}.png' },
        { 'ps-inventory', 'nui://ps-inventory/html/images/{name}.png' },
        { 'lj-inventory', 'nui://lj-inventory/html/images/{name}.png' },
        { 'qs-inventory', 'nui://qs-inventory/html/images/{name}.png' },
    }
    for _, k in ipairs(known) do
        if GetResourceState(k[1]) == 'started' then return k[2] end
    end
    return ''
end

local function pushConfig()
    local A = Config.Activities or {}
    NZ.Send('config', {
        s = NZ.Settings,
        key = keyLabel(),
        allow = Config.UI.allowPlayerSettings,
        holdMs = Config.Keys.holdMs,
        weaponImg = weaponTemplate(),
        activities = A.enabled == true,
        shooting = A.enabled == true and A.shooting == true,
        discord = Config.Avatars and Config.Avatars.discord ~= false,
        speedUnit = (A.speed and A.speed.unit == 'kmh') and 'KMH' or 'MPH',
        distUnit = (Config.Distance and Config.Distance.unit == 'ft') and 'ft' or 'm',
        features = {
            distance = Config.Distance and Config.Distance.enabled == true,
            ping = Config.Ping and Config.Ping.enabled == true,
            panic = Config.Panic and Config.Panic.enabled == true,
            locks = Config.Locks and Config.Locks.enabled == true,
            tags = Config.Tags and Config.Tags.enabled == true,
        },
        commands = Config.Commands,
        viewer = NZ.viewer,
    })
end
NZ.PushConfig = pushConfig

-- ── visibility ──────────────────────────────────────────────────────
function NZ.SetHidden(state)
    NZ.hidden = state == true
    NZ.Send('visible', { hidden = NZ.hidden, paused = NZ.paused })
end

exports('SetHidden', NZ.SetHidden)
exports('IsHidden', function() return NZ.hidden end)

-- ── key: hold = hide / show, tap = expand ───────────────────────────
local pressId, pressed, held = 0, false, false

RegisterCommand('+nzrl_peek', function()
    if not NZ.Shown() then return end
    pressId = pressId + 1
    local mine = pressId
    pressed, held = true, false
    SetTimeout(Config.Keys.holdMs or 450, function()
        if pressed and mine == pressId then
            held = true
            NZ.SetHidden(not NZ.hidden)
        end
    end)
end, false)

RegisterCommand('-nzrl_peek', function()
    if pressed and not held then
        if NZ.hidden then NZ.SetHidden(false) else NZ.Send('expand') end
    end
    pressed = false
end, false)

RegisterKeyMapping('+nzrl_peek', L('key_peek'), 'keyboard', Config.Keys.peek or '')

-- ── panel ───────────────────────────────────────────────────────────
local panelOpen = false

local function openPanel(tab, extra)
    panelOpen = true
    SetNuiFocus(true, true)
    pushConfig()
    local d = extra or {}
    d.tab = tab
    NZ.Send('panel', d)
end

function NZ.OpenSettings(edit)
    if not Config.UI.allowPlayerSettings then return end
    openPanel('display', { edit = edit == true })
end
exports('OpenSettings', function() NZ.OpenSettings(false) end)
exports('OpenEditor', function() NZ.OpenSettings(true) end)

RegisterCommand(Config.Commands.settings, function(_, args)
    local a = args[1] and args[1]:lower()
    if a == 'hide' then return NZ.SetHidden(true) end
    if a == 'show' then return NZ.SetHidden(false) end
    if a == 'toggle' then return NZ.SetHidden(not NZ.hidden) end
    if a == 'edit' or a == 'move' then return NZ.OpenSettings(true) end
    if Config.UI.allowPlayerSettings then NZ.OpenSettings() else NZ.SetHidden(not NZ.hidden) end
end, false)

RegisterNetEvent('nzrl:c:admin:open', function(list, watching)
    openPanel('admin', { admin = list, watching = watching })
end)

RegisterNetEvent('nzrl:c:admin:overview', function(list, watching)
    NZ.Send('admin', { admin = list, watching = watching })
end)

-- ── NUI callbacks ───────────────────────────────────────────────────
RegisterNUICallback('ready', function(_, cb)
    pushConfig()
    NZ.Send('self', { id = NZ.Me() })
    cb(1)
end)

RegisterNUICallback('close', function(_, cb)
    panelOpen = false
    SetNuiFocus(false, false)
    cb(1)
end)

RegisterNUICallback('save', function(data, cb)
    if Config.UI.allowPlayerSettings then
        NZ.Settings = clean(data, NZ.Settings)
        SetResourceKvp(KVP, json.encode(NZ.Settings))
        if NZ.Settings.headshots == false then NZ.Shots.DropAll() else NZ.Shots.Refresh() end
        if NZ.SetDistance then NZ.SetDistance(NZ.Settings.showDistance) end
    end
    cb(NZ.Settings)
end)

-- channel panel (owner lock / requests / owner kick), tags, mute
RegisterNUICallback('chan', function(data, cb)
    if type(data) == 'table' and type(data.op) == 'string' then
        TriggerServerEvent('nzrl:s:chan', data.op, data)
    end
    cb(1)
end)

RegisterNUICallback('tag', function(data, cb)
    if type(data) == 'table' then TriggerServerEvent('nzrl:s:tag', tonumber(data.id), tostring(data.text or ''), tostring(data.icon or '')) end
    cb(1)
end)

RegisterNUICallback('mute', function(data, cb)
    local id = type(data) == 'table' and tonumber(data.id)
    if id and id ~= NZ.Me() then
        NZ.muted[id] = data.on == true or nil
        if NZ.muted[id] and NZ.talking[id] then MumbleSetVolumeOverrideByServerId(id, 0.0) end
        if not NZ.muted[id] then MumbleSetVolumeOverrideByServerId(id, -1.0) end
    end
    cb(1)
end)

RegisterNetEvent('nzrl:c:chaninfo', function(d) NZ.Send('chaninfo', { d = d or false }) end)
RegisterNetEvent('nzrl:c:req', function(key, r) NZ.Send('req', { key = key, r = r }) end)
RegisterNetEvent('nzrl:c:admin:stats', function(d) NZ.Send('stats', { d = d or false }) end)

CreateThread(function()
    Wait(2500)
    if NZ.SetDistance then NZ.SetDistance(NZ.Settings.showDistance) end
end)

-- ── profiles: 3 saved looks per player (client KVP) ─────────────────
local PROFILES = 'nzrl_profiles_v1'
local function loadProfiles()
    local raw = GetResourceKvpString(PROFILES)
    local ok, t = pcall(json.decode, raw or '')
    return ok and type(t) == 'table' and t or {}
end

RegisterNUICallback('profile', function(data, cb)
    local list = loadProfiles()
    local slot = type(data) == 'table' and tonumber(data.slot)
    if not slot or slot < 1 or slot > 3 then return cb(list) end
    slot = tostring(slot)
    if data.op == 'save' then
        list[slot] = { name = tostring(data.name or ('Profile ' .. slot)):sub(1, 20), s = clean(NZ.Settings, {}) }
        SetResourceKvp(PROFILES, json.encode(list))
    elseif data.op == 'delete' then
        list[slot] = nil
        SetResourceKvp(PROFILES, json.encode(list))
    elseif data.op == 'load' and list[slot] then
        NZ.Settings = clean(list[slot].s, NZ.Settings)
        SetResourceKvp(KVP, json.encode(NZ.Settings))
        pushConfig()
    end
    cb(loadProfiles())
end)

RegisterNUICallback('profiles', function(_, cb) cb(loadProfiles()) end)

-- import a shared look (a JSON string the NUI produced with Export)
RegisterNUICallback('import', function(data, cb)
    local ok, t = pcall(json.decode, type(data) == 'table' and data.code or '')
    if ok and type(t) == 'table' then
        NZ.Settings = clean(t, NZ.Settings)
        SetResourceKvp(KVP, json.encode(NZ.Settings))
        pushConfig()
        return cb({ ok = true })
    end
    cb({ ok = false })
end)

RegisterNUICallback('reset', function(_, cb)
    DeleteResourceKvp(KVP)
    NZ.Settings = defaults()
    pushConfig()
    NZ.Shots.Refresh()
    cb(NZ.Settings)
end)

local adminOps = {
    refresh = function() TriggerServerEvent('nzrl:s:admin:overview') end,
    watch = function(d) TriggerServerEvent('nzrl:s:admin:watch', type(d.key) == 'string' and d.key or false) end,
    kick = function(d) TriggerServerEvent('nzrl:s:admin:kick', tonumber(d.id)) end,
    move = function(d) TriggerServerEvent('nzrl:s:admin:move', tonumber(d.id), tonumber(d.ch)) end,
    rename = function(d) TriggerServerEvent('nzrl:s:admin:rename', d.key, tostring(d.name or '')) end,
}

RegisterNUICallback('admin', function(data, cb)
    local fn = type(data) == 'table' and adminOps[data.op]
    if fn then fn(data) end
    cb(1)
end)

-- ── chat suggestions ────────────────────────────────────────────────
CreateThread(function()
    local C = Config.Commands
    TriggerEvent('chat:addSuggestion', '/' .. C.settings, L('s_settings'), { { name = 'edit | hide | show | toggle', help = '' } })
    if Config.Names.allowCustom then
        TriggerEvent('chat:addSuggestion', '/' .. C.name, L('s_name'), { { name = L('s_name_arg'), help = '' } })
    end
    if Config.Callsign.enabled then
        TriggerEvent('chat:addSuggestion', '/' .. C.callsign, L('s_cs'), { { name = L('s_cs_arg'), help = '' } })
    end
    TriggerEvent('chat:addSuggestion', '/' .. C.channelName, L('s_chan'), { { name = L('s_chan_arg'), help = '' } })
    if Config.Admin.enabled then
        TriggerEvent('chat:addSuggestion', '/' .. C.admin, L('s_admin'))
    end
    if Config.Ping.enabled then TriggerEvent('chat:addSuggestion', '/' .. C.ping, L('s_ping')) end
    if Config.Panic.enabled then TriggerEvent('chat:addSuggestion', '/' .. C.panic, L('s_panic')) end
    if Config.Locks.enabled then
        TriggerEvent('chat:addSuggestion', '/' .. C.lock, L('s_lock'), { { name = 'off | approve | password', help = '' }, { name = 'password', help = '' } })
        TriggerEvent('chat:addSuggestion', '/' .. C.pass, L('s_pass'), { { name = 'channel', help = '' }, { name = 'password', help = '' } })
        TriggerEvent('chat:addSuggestion', '/' .. C.knock, L('s_knock'), { { name = 'channel', help = '' } })
        TriggerEvent('chat:addSuggestion', '/' .. C.accept, L('s_accept'), { { name = 'id', help = '' } })
        TriggerEvent('chat:addSuggestion', '/' .. C.deny, L('s_deny'), { { name = 'id', help = '' } })
    end
    if Config.Tags.enabled then
        TriggerEvent('chat:addSuggestion', '/' .. C.tag, L('s_tag'), { { name = 'id', help = '' }, { name = 'tag', help = '' }, { name = 'icon', help = 'star shield dog heli cross fire car moto boat eye bolt crown wrench badge' } })
    end
end)

AddEventHandler('onResourceStop', function(res)
    if res == NZRL.Resource and panelOpen then SetNuiFocus(false, false) end
end)
