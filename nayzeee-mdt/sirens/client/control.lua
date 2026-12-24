local _ENV = Sirens if not ON then return end      -- own space, see sirens/shared/env.lua
-- The controller of the car you sit in. Changes happen on your screen at once and go to the server as one small update.
Ctl = { veh = nil, st = nil, setup = nil, driver = false, locked = false, stage = 2 }
Prefs = {}
local override                   -- { tone back to, until } while a short tone change is running
local queued, holdHorn, holdManual, hornAt, denied = false, false, false, 0, {}

-- ═══════════════════════════════════════════════════════════
--  PREFERENCES
-- ═══════════════════════════════════════════════════════════
function LoadPrefs()
    local ok, saved = pcall(json.decode, GetResourceKvpString('siren_prefs') or '{}')
    saved = ok and type(saved) == 'table' and saved or {}
    for k, v in pairs(Config.Defaults) do
        if saved[k] ~= nil and type(saved[k]) == type(v) and not Config.Locked[k] then Prefs[k] = saved[k] else Prefs[k] = v end
    end
    Prefs.pos = type(saved.pos) == 'table' and saved.pos or nil
end
LoadPrefs()
function SavePref(k, v)
    if k == 'pos' then Prefs.pos = type(v) == 'table' and { x = tonumber(v.x) or 0, y = tonumber(v.y) or 0 } or nil
    elseif Config.Defaults[k] ~= nil and type(v) == type(Config.Defaults[k]) and not Config.Locked[k] then Prefs[k] = v
    else return end
    SetResourceKvp('siren_prefs', json.encode(Prefs))
end

-- ═══════════════════════════════════════════════════════════
--  STATE
-- ═══════════════════════════════════════════════════════════
local function send()
    queued = false
    local v = Ctl.out
    if v then TriggerServerEvent('nzs:set', v.net, v.st) end
end

function Ctl.Set(patch)
    if not Ctl.veh then return end
    local s, changed = {}, false
    for k, v in pairs(Ctl.st) do s[k] = v end
    for k, v in pairs(patch) do if s[k] ~= v then s[k] = v changed = true end end
    if not changed then return end
    if Config.Siren.needsLights and s.l == 0 then s.s, s.a = false, false end
    if not s.s then s.r = false end
    Ctl.st = s
    Fleet.Apply(Ctl.veh, s)
    Ctl.out = { net = Ctl.net, st = s }
    if not queued then queued = true SetTimeout(35, send) end        -- fast key presses become one update
    UI.State()
end

function Ctl.Remote(st) Ctl.st = st override = nil UI.State() end

RegisterNetEvent('nzs:denied', function(net)
    if not Ctl.veh or Ctl.net ~= net then return end
    local veh = Ctl.veh
    denied[veh] = true
    Ctl.Leave(true)
    Fleet.Apply(veh, Blank)
end)

local function usable(veh)
    if denied[veh] then return false end
    local model = GetEntityModel(veh)
    for _, n in ipairs(Config.Access.exclude) do if joaat(n) == model then return false end end
    if Config.Access.classes[GetVehicleClass(veh)] then return true end
    for _, n in ipairs(Config.Access.models) do if joaat(n) == model then return true end end
    return Fleet.setups[(GetEntityArchetypeName(veh) or ''):lower()] ~= nil
end

local function enter(veh, driver)
    Ctl.veh, Ctl.net, Ctl.setup, Ctl.driver, Ctl.locked = veh, NetworkGetNetworkIdFromEntity(veh), Fleet.Setup(veh), driver, false
    local st = {}
    for k, v in pairs(Entity(veh).state.nzs or Blank) do st[k] = v end
    if not Entity(veh).state.nzs and IsVehicleSirenOn(veh) then st.l = 2 end      -- lights were on before anyone used the controller
    st.by = nil
    Ctl.st, override, holdHorn, holdManual = st, nil, false, false
    Fleet.Apply(veh, st)
    UI.Show()
    Keys.Start()
    Auto.Start()
end

function Ctl.Leave(silent)
    local veh = Ctl.veh
    if not veh then return end
    if not silent and DoesEntityExist(veh) and Ctl.driver then
        local p = { h = false, p = false }
        if Prefs.parkKill then p.s, p.a, p.r = false, false, false end
        Ctl.Set(p)
    elseif not silent and (holdHorn or holdManual) then Ctl.Set({ h = false }) end
    if Ctl.pa then Act.pa(false) end
    Ctl.veh, Ctl.st, Ctl.aim, override = nil, nil, nil, nil
    UI.Hide()
end

-- one check, twice a second, is all that runs while you are on foot
CreateThread(function()
    Wait(1500)
    TriggerServerEvent('nzs:hello')
    while true do
        local ped = PlayerPedId()
        local veh = GetVehiclePedIsIn(ped, false)
        local driver = veh ~= 0 and GetPedInVehicleSeat(veh, -1) == ped
        local seat = driver or (veh ~= 0 and Config.Access.passenger and GetPedInVehicleSeat(veh, 0) == ped)
        if Ctl.veh and (not seat or veh ~= Ctl.veh or GetIsTaskActive(ped, 2)) then Ctl.Leave()
        elseif not Ctl.veh and seat and not GetIsTaskActive(ped, 2) and NetworkGetEntityIsNetworked(veh) and usable(veh) then enter(veh, driver)
        elseif Ctl.veh then Ctl.driver = driver end
        Wait(500)
    end
end)

local admin = false
RegisterNetEvent('nzs:setups', function(setups, isAdmin)
    if isAdmin ~= nil then admin = isAdmin end
    Fleet.Rebuild(setups)
    if Ctl.veh then Ctl.setup = Fleet.Setup(Ctl.veh) UI.Show() end
end)
function IsSetupAdmin() return admin end

-- ═══════════════════════════════════════════════════════════
--  TONES
-- ═══════════════════════════════════════════════════════════
local function indexOf(tone) for i, t in ipairs(Ctl.setup.tones) do if t == tone then return i end end return 0 end
local function after(tone) local l = Ctl.setup.tones return l[indexOf(tone) % #l + 1] end

function Ctl.Tone(tone, manual)      -- manual = picked by the player, ends any short change
    if manual then override = nil Ctl.last = tone or Ctl.last end
    Ctl.Set({ s = tone })
end

-- play another tone for a few seconds, then go back
function Ctl.Short(tone, seconds)
    if not Ctl.st.s or Ctl.st.s == tone then
        if override then override.till = GetGameTimer() + seconds * 1000 end
        return
    end
    override = { back = override and override.back or Ctl.st.s, till = GetGameTimer() + seconds * 1000 }
    Ctl.Set({ s = tone })
end
function Ctl.TickShort(now)
    if override and now > override.till then
        local back = override.back
        override = nil
        if Ctl.st.s then Ctl.Set({ s = back }) end
    end
    return override ~= nil
end
function Ctl.Next() return after(Ctl.st.s) end

local function startTone()
    local tone = Prefs.remember and Ctl.last and indexOf(Ctl.last) > 0 and Ctl.last or Ctl.setup.tones[1]
    if Prefs.antiClash then
        for _ = 1, #Ctl.setup.tones do
            if not Fleet.Clash(Ctl.veh, tone) then break end
            tone = after(tone)
        end
    end
    return tone
end

-- ═══════════════════════════════════════════════════════════
--  ACTIONS   keys, panel buttons and exports all end up here
-- ═══════════════════════════════════════════════════════════
Act = {}
local click = function(kind) UI.Click(kind) end

function Act.lights()
    if Ctl.st.l > 0 then
        Ctl.stage = Ctl.st.l
        override = nil
        Ctl.Set({ l = 0, s = false, a = false, r = false })
        click('off')
    else
        Ctl.Set({ l = Ctl.stage })
        click('on')
    end
end
function Act.stage(n)
    n = tonumber(n)
    local to = n and math.max(0, math.min(3, math.floor(n))) or Ctl.st.l % 3 + 1
    if to > 0 then Ctl.stage = to end
    Ctl.Set({ l = to })
    click(to > 0 and 'on' or 'off')
end
local function canSound()
    if Ctl.st.l > 0 or not Config.Siren.needsLights then return true end
    click('deny')
    return false
end
function Act.siren()
    if Ctl.st.s then Ctl.last = override and override.back or Ctl.st.s override = nil Ctl.Set({ s = false, r = false }) click('down')
    elseif canSound() then Ctl.Tone(startTone()) click('up') end
end
function Act.tone(i)
    local tone = Ctl.setup.tones[tonumber(i) or 0]
    if not tone or not canSound() then return end
    if Ctl.st.s == tone and not override then Ctl.last = tone Ctl.Set({ s = false, r = false }) click('down')
    else Ctl.Tone(tone, true) click('up') end
end
function Act.aux()
    if Ctl.st.a then Ctl.Set({ a = false }) click('down')
    elseif canSound() then Ctl.Set({ a = Ctl.setup.aux }) click('up') end
end

local function hold()
    -- horn and manual together play the fast tone
    local tone = holdHorn and holdManual and Ctl.setup.fast or holdHorn and Ctl.setup.horn or holdManual and Ctl.setup.manual or false
    Ctl.Set({ h = tone, x = holdHorn and Prefs.hornInterrupt or false })
end
function Act.horn(down)
    if down == holdHorn then return end
    holdHorn = down
    if down then hornAt = GetGameTimer() end
    hold()
    if not down and Prefs.hornTap and Ctl.st.s and GetGameTimer() - hornAt < 260 then Ctl.Short(after(override and override.back or Ctl.st.s), Config.HornTapSeconds) end
end
function Act.manual(down)
    if down and Ctl.st.s then Ctl.Tone(after(override and override.back or Ctl.st.s), true) return click('up') end
    if down == holdManual then return end
    holdManual = down
    hold()
end

function Act.advisor(n)
    if Ctl.setup.advisor == false then return click('deny') end
    n = tonumber(n) or 0
    local to = Ctl.st.t == n and 0 or n
    Ctl.Set({ t = to })
    click(to > 0 and 'up' or 'down')
end
local FLOOD = { takedown = 'd', alleyL = 'al', alleyR = 'ar' }
for name, key in pairs(FLOOD) do
    Act[name] = function()
        Ctl.Set({ [key] = not Ctl.st[key] })
        click(Ctl.st[key] and 'up' or 'down')
    end
end
function Act.spotlight()
    if Ctl.st.p then Ctl.aim = nil Ctl.Set({ p = false }) click('down') else Ctl.aim = Aim() Ctl.Set({ p = Ctl.aim }) click('up') end
end
function Act.scene()
    local on = not (Ctl.st.d and Ctl.st.al and Ctl.st.ar)
    override = nil
    local p = { d = on, al = on, ar = on }
    if on then p.l, p.s, p.a, p.r = math.max(Ctl.st.l, 1), false, false, false end
    Ctl.Set(p)
    click(on and 'on' or 'down')
end
function Act.signal(n)
    n = tonumber(n) or 0
    local to = Ctl.st.i == n and 0 or n
    Ctl.turn = to > 0 and to < 3 and { from = GetEntityHeading(Ctl.veh), turned = false } or nil
    Ctl.Set({ i = to })
    click(to > 0 and 'tick' or 'tock')
end
function Act.rumbler()
    if not Config.Rumbler.enabled or not Ctl.st.s then return click('deny') end
    Ctl.Set({ r = not Ctl.st.r })
    click(Ctl.st.r and 'up' or 'down')
end
function Act.pa(down)
    if GetResourceState('pma-voice') ~= 'started' then return end
    Ctl.pa = down
    pcall(function()
        if down then exports['pma-voice']:overrideProximityRange(Config.PA.range + 0.0, true) else exports['pma-voice']:clearProximityOverride() end
    end)
    UI.State()
end
function Act.lock()
    Ctl.locked = not Ctl.locked
    click('lock')
    UI.State()
end

local HOLD = { horn = true, manual = true, pa = true }
-- returns true when the action ran
function Ctl.Run(name, arg)
    if not Ctl.veh or not Act[name] then return false end
    if Ctl.locked and name ~= 'lock' and not (HOLD[name] and arg == false) then
        if arg ~= false then click('deny') end
        return false
    end
    if name == 'signal' and not Ctl.driver then return false end
    Act[name](arg)
    return true
end

exports('GetSirenState', function() return Ctl.st end)
exports('RunSiren', function(name, arg) return Ctl.Run(name, arg) end)
exports('IsSirenLocked', function() return Ctl.locked end)
