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
    end
    cb(NZ.Settings)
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
end)

AddEventHandler('onResourceStop', function(res)
    if res == NZRL.Resource and panelOpen then SetNuiFocus(false, false) end
end)
