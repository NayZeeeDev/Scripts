local _ENV = Sirens if not ON then return end      -- own space, see sirens/shared/env.lua
-- Panel, settings and the in-game vehicle editor.
UI = {}
local shown, mouse, lastSpeed = false, false, -1
local function msg(type, data) SendNUIMessage({ nzs = true, type = type, data = data }) end

local function tones(ids)
    local out = {}
    for i, id in ipairs(ids) do local t = Config.Tones[id] out[i] = { id = id, label = t.label, short = t.short } end
    return out
end

local function state()
    local s = Ctl.st
    return {
        l = s.l, s = s.s, a = s.a, h = s.h, t = s.t, d = s.d, al = s.al, ar = s.ar, i = s.i, r = s.r, p = s.p and true or false,
        horn = s.h and s.h == Ctl.setup.horn, manual = s.h and s.h ~= Ctl.setup.horn or false, locked = Ctl.locked, pa = Ctl.pa or false,
        label = s.h and Config.Tones[s.h].label or s.s and Config.Tones[s.s].label or s.a and Config.Tones[s.a].label or nil
    }
end

function UI.Show()
    shown, lastSpeed = true, -1
    msg('show', {
        frame = Config.Frame[Config.Frame.style] or Config.Frame.flat, style = Config.Frame.style, accent = Config.Accent, unit = Config.SpeedUnit, prefs = Prefs, locked = Config.Locked, tones = tones(Ctl.setup.tones),
        advisor = Ctl.setup.advisor ~= false, rumbler = Config.Rumbler.enabled, state = state(), keys = Config.Keys
    })
end
function UI.Hide()
    if not shown then return end
    shown = false
    if mouse then UI.Mouse(false) end
    msg('hide')
end
function UI.State() if shown and Ctl.st then msg('state', state()) end end
function UI.Click(kind) msg('click', kind) end
function UI.Speed(v)
    if v == lastSpeed or not Prefs.hud then return end
    lastSpeed = v
    local _, low, high = GetVehicleLightsState(Ctl.veh)
    msg('speed', { v = v, night = low == 1 or high == 1 or low == true or high == true })
end

function UI.Mouse(on)
    mouse = on
    SetNuiFocus(on, on)
    msg('mouse', on)
end

RegisterNUICallback('nzs_act', function(d, cb) cb(Ctl.Run(d.name, d.arg)) end)
RegisterNUICallback('nzs_close', function(_, cb) cb(true) UI.Mouse(false) end)
RegisterNUICallback('nzs_pref', function(d, cb)
    SavePref(d.k, d.v)
    cb(Prefs)
end)

RegisterCommand('sirenframe', function() if Ctl.veh then msg('grid') end end, false)
RegisterCommand('sirenreset', function() DeleteResourceKvp('siren_prefs') LoadPrefs() if Ctl.veh then UI.Show() end end, false)

-- ═══════════════════════════════════════════════════════════
--  VEHICLE EDITOR
-- ═══════════════════════════════════════════════════════════
RegisterCommand('sirensetup', function()
    if not IsSetupAdmin() then return msg('toast', { kind = 'warning', message = 'You are not allowed to change vehicle setups.' }) end
    local veh = GetVehiclePedIsIn(PlayerPedId(), false)
    if veh == 0 then return msg('toast', { kind = 'info', message = 'Sit in the vehicle you want to set up.' }) end
    local list = {}
    for e = 0, 20 do if DoesExtraExist(veh, e) then list[#list + 1] = { id = e, on = IsVehicleExtraTurnedOn(veh, e) == 1 or IsVehicleExtraTurnedOn(veh, e) == true } end end
    local ids = {}
    for id in pairs(Config.Tones) do ids[#ids + 1] = id end
    table.sort(ids)
    local model = (GetEntityArchetypeName(veh) or ''):lower()
    local setup = CleanVehicle(Fleet.setups[model] or Config.Vehicles[model])
    mouse = true
    SetNuiFocus(true, true)
    msg('setup', { model = model, name = GetLabelText(GetDisplayNameFromVehicleModel(GetEntityModel(veh))), extras = list, tones = tones(ids), setup = setup, saved = Fleet.setups[model] ~= nil, accent = Config.Accent })
end, false)

RegisterNUICallback('nzs_extra', function(d, cb)             -- try an extra on the car to see which light it is
    local veh = GetVehiclePedIsIn(PlayerPedId(), false)
    if IsSetupAdmin() and veh ~= 0 then SetExtras(veh, { tonumber(d.id) }, d.on == true) end
    cb(true)
end)
local preview
RegisterNUICallback('nzs_listen', function(d, cb)
    if preview then StopSound(preview) ReleaseSoundId(preview) preview = nil end
    local t = d.id and Config.Tones[d.id]
    local veh = GetVehiclePedIsIn(PlayerPedId(), false)
    if t and veh ~= 0 then
        preview = GetSoundId()
        local mine = preview
        PlaySoundFromEntity(mine, t.sound, veh, t.ref or 0, false, 0)
        SetTimeout(2500, function() if preview == mine then StopSound(mine) ReleaseSoundId(mine) preview = nil end end)
    end
    cb(true)
end)
RegisterNUICallback('nzs_savesetup', function(d, cb)
    TriggerServerEvent('nzs:setup', d.model, d.setup or false)
    cb(true)
end)

AddEventHandler('onResourceStop', function(res) if res == RES and mouse then SetNuiFocus(false, false) end end)
CreateThread(function()
    TriggerEvent('chat:addSuggestion', '/sirensetup', 'Set up tones and light stages of this vehicle')
    TriggerEvent('chat:addSuggestion', '/sirenreset', 'Put your siren panel back to the defaults')
end)
