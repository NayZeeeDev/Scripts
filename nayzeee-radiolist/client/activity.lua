--[[
    NAYZEEE RADIO LIST · activity watcher (client)

    Watches only YOUR ped, only while you are on a channel, and sends a change
    to the server only when what you are doing changes. No per-frame loop:
    one check every Config.Activities.sampleMs (400 ms), and every 120 ms while
    a gun is in your hands so shots are counted from the ammo in the clip.

    Detected (in priority order):
      status    down (dead / last stand), cuffed
      vehicles  heli, plane, boat, moto, cycle, train, emerg, truck, car (+ name, driver or passenger)
      movement  parachute, skydive, dive, swim, ragdoll, fall, climb
      needs     phone, eat, drink, smoke
      combat    reload, aim, melee, cover
      movement  sprint, run, walk, sneak, chill (scenario), afk, idle

    Other scripts:  exports['nayzeee-radiolist']:SetActivity('eat', 5000)
]]

local A = Config.Activities or {}
if not A.enabled then return end

NZ.Activity = {}

local SAMPLE = math.max(150, tonumber(A.sampleMs) or 400)
local ARMED_SAMPLE = 120
local AFK_MS = (tonumber(A.afkMinutes) or 0) * 60000

-- sticky codes need two samples in a row before they are sent (no flicker)
local STICKY = { idle = true, walk = true, run = true, sprint = true, sneak = true, aim = true, cover = true }

local EAT = {
    { 'mp_player_inteat@burger', 'mp_player_int_eat_burger' }, { 'mp_player_inteat@burger', 'mp_player_int_eat_burger_fp' },
    { 'mp_player_inteat@pnq', 'loop' }, { 'amb@code_human_wander_eating_donut@male@idle_a', 'idle_c' },
    { 'amb@code_human_wander_eating_donut@male@base', 'static' }, { 'mp_player_inteat@burger', 'mp_player_int_eat_exit_burger' },
}
local DRINK = {
    { 'mp_player_intdrink', 'loop_bottle' }, { 'mp_player_intdrink', 'loop' }, { 'mp_player_intdrink', 'intro_bottle' },
    { 'amb@world_human_drinking@coffee@male@idle_a', 'idle_c' }, { 'amb@world_human_drinking@beer@male@idle_a', 'idle_a' },
    { 'amb@world_human_drinking@coffee@male@base', 'base' }, { 'mp_player_inteat@pnq', 'intro' },
}
local SMOKE = {
    { 'amb@world_human_smoking@male@male_a@idle_a', 'idle_a' }, { 'amb@world_human_smoking@male@male_a@base', 'base' },
    { 'amb@world_human_aa_smoke@male@idle_a', 'idle_c' }, { 'timetable@gardener@smoking_joint', 'smoke_idle' },
}
local SMOKE_SCENARIOS = { 'WORLD_HUMAN_SMOKING', 'WORLD_HUMAN_SMOKING_POT', 'WORLD_HUMAN_AA_SMOKE' }
local DRINK_SCENARIOS = { 'WORLD_HUMAN_DRINKING', 'WORLD_HUMAN_AA_COFFEE', 'WORLD_HUMAN_PARTYING' }

local UNARMED = joaat('WEAPON_UNARMED')

local GROUPS = { -- GetWeapontypeGroup → class, for add-on weapons not in shared/weapons.lua
    [416676503] = 'pistol', [690389602] = 'pistol', [3337201093] = 'smg', [970310034] = 'rifle', [1159398588] = 'mg',
    [860033945] = 'shotgun', [3082541095] = 'sniper', [2725924767] = 'heavy', [1548507267] = 'throw',
}

local function playing(ped, list)
    for i = 1, #list do
        if IsEntityPlayingAnim(ped, list[i][1], list[i][2], 3) then return true end
    end
    return false
end

local function scenario(ped, list)
    for i = 1, #list do
        if IsPedUsingScenario(ped, list[i]) then return true end
    end
    return false
end

local function vehicleCode(veh)
    local cls = GetVehicleClass(veh)
    if cls == 15 then return 'heli' end
    if cls == 16 then return 'plane' end
    if cls == 14 then return 'boat' end
    if cls == 8 then return 'moto' end
    if cls == 13 then return 'cycle' end
    if cls == 21 then return 'train' end
    if cls == 18 then return 'emerg' end
    if cls == 10 or cls == 20 then return 'truck' end
    return 'car'
end

local function vehicleName(veh)
    if not A.vehicleNames then return nil end
    local model = GetDisplayNameFromVehicleModel(GetEntityModel(veh))
    local label = GetLabelText(model)
    if label == 'NULL' or label == '' then label = model end
    return label and label:sub(1, 1) .. label:sub(2):lower() or nil
end

local forced -- { code, untilT } from SetActivity / consumable events

local function state(key)
    local v = LocalPlayer.state[key]
    return v == true
end

-- Returns code, label, passenger
local function detect(ped, pid, now)
    if forced and now < forced.untilT then return forced.code end
    forced = nil

    if A.status then
        if IsPedDeadOrDying(ped, true) or IsPedFatallyInjured(ped) or state('isDead') or state('dead') or state('inLaststand') or state('isLastStand') then
            return 'down'
        end
        if IsPedCuffed(ped) or state('isCuffed') or state('handcuffed') or state('cuffed') or IsEntityPlayingAnim(ped, 'mp_arresting', 'idle', 3) then
            return 'cuffed'
        end
    end

    if A.vehicles then
        local veh = GetVehiclePedIsIn(ped, false)
        if veh ~= 0 then
            return vehicleCode(veh), vehicleName(veh), GetPedInVehicleSeat(veh, -1) ~= ped
        end
    end

    if A.movement then
        local chute = GetPedParachuteState(ped)
        if chute == 1 or chute == 2 then return 'parachute' end
        if IsPedInParachuteFreeFall(ped) then return 'skydive' end
        if IsPedSwimmingUnderWater(ped) then return 'dive' end
        if IsPedSwimming(ped) then return 'swim' end
        if IsPedRagdoll(ped) then return 'ragdoll' end
        if IsPedFalling(ped) then return 'fall' end
        if IsPedClimbing(ped) then return 'climb' end
    end

    if A.needs then
        if IsPedRunningMobilePhoneTask(ped) then return 'phone' end
        if playing(ped, EAT) then return 'eat' end
        if playing(ped, DRINK) or scenario(ped, DRINK_SCENARIOS) then return 'drink' end
        if playing(ped, SMOKE) or scenario(ped, SMOKE_SCENARIOS) then return 'smoke' end
    end

    if A.combat then
        if IsPedReloading(ped) then return 'reload' end
        if IsPlayerFreeAiming(pid) or IsPedAimingFromCover(ped) then return 'aim' end
        if IsPedInMeleeCombat(ped) then return 'melee' end
        if IsPedInCover(ped, false) then return 'cover' end
    end

    if A.movement then
        if IsPedSprinting(ped) then return 'sprint' end
        if IsPedRunning(ped) then return 'run' end
        if IsPedWalking(ped) then return GetPedStealthMovement(ped) and 'sneak' or 'walk' end
        if GetPedStealthMovement(ped) then return 'sneak' end
        if IsPedUsingAnyScenario(ped) then return 'chill' end
        return 'idle'
    end
    return nil
end

-- ── shots: counted from the ammo, sent at most every 350 ms ─────────
local lastW, lastClip, lastTotal = 0, 0, 0
local shots, shotName, lastFlush = 0, nil, 0

local function weaponName(hash)
    local e = NZRL.WeaponByHash[hash]
    if e then
        if e.class == 'melee' or e.class == 'misc' then return nil end
        return e.name
    end
    local g = GetWeapontypeGroup(hash) & 0xFFFFFFFF
    local cls = GROUPS[g]
    return cls and ('#' .. cls) or nil
end

local function countShots(ped, now)
    local hash = GetSelectedPedWeapon(ped)
    local name = hash ~= UNARMED and weaponName(hash) or nil
    if not name then lastW = 0 return false end

    local _, clip = GetAmmoInClip(ped, hash)
    local total = GetAmmoInPedWeapon(ped, hash)
    if hash == lastW then
        local fired = 0
        if clip < lastClip and not IsPedReloading(ped) then
            fired = lastClip - clip
        elseif total < lastTotal then
            fired = lastTotal - total
        end
        if fired == 0 and IsPedShooting(ped) then fired = 1 end
        if fired > 0 and fired < 60 then
            if shotName and shotName ~= name and shots > 0 then
                TriggerServerEvent('nzrl:s:shot', shotName, shots)
                shots = 0
            end
            shots, shotName = shots + fired, name
        end
    end
    lastW, lastClip, lastTotal = hash, clip, total

    if shots > 0 and now - lastFlush >= 350 then
        TriggerServerEvent('nzrl:s:shot', shotName, shots)
        shots, lastFlush = 0, now
    end
    return true
end

-- ── main loop (only while on a channel) ─────────────────────────────
local running = false
local sent = {}                -- last sent { code, label, passenger }
local candidate, seen = nil, 0
local idleSince = 0

local quiet = false -- this channel never relays activities (hidden roster / activities = false)

local SPEED = A.speed or {}
local MPS = (SPEED.unit == 'kmh') and 3.6 or 2.236936
local lastSpeedAt = 0

-- speed (rounded to 5) and siren (3 = lights + sound, 2 = lights) for drivers
-- whose job may share it (the server says so in NZ.viewer.speed)
local function driving(ped)
    if not (SPEED.enabled and NZ.viewer and NZ.viewer.speed) then return nil, nil end
    local veh = GetVehiclePedIsIn(ped, false)
    if veh == 0 or GetPedInVehicleSeat(veh, -1) ~= ped then return nil, nil end
    local spd = math.floor(GetEntitySpeed(veh) * MPS / 5 + 0.5) * 5
    local siren = nil
    if IsVehicleSirenOn(veh) then siren = IsVehicleSirenAudioOn(veh) and 3 or 2 end
    return spd, siren
end

local function send(code, label, passenger, speed, siren)
    if quiet then return end
    local same = sent.code == code and sent.label == label and sent.passenger == passenger and sent.siren == siren
    if same then
        -- speed alone: only a real change, and not more than every 1.5 s
        if not speed or not sent.speed or math.abs(speed - sent.speed) < 10 then return end
        local now = GetGameTimer()
        if now - lastSpeedAt < 1500 then return end
        lastSpeedAt = now
    end
    sent = { code = code, label = label, passenger = passenger, speed = speed, siren = siren }
    TriggerServerEvent('nzrl:s:act', code, label, passenger, speed, siren)
end

function NZ.Activity.Start()
    sent = {}
    candidate, seen = nil, 0
    local def = NZ.own and NZRL.Def(tonumber(NZ.own))
    quiet = def and (def.activities == false or def.hideRoster == true) or false
    if running then return end
    running = true
    CreateThread(function()
        local nextSample = 0
        idleSince = GetGameTimer()
        while NZ.own do
            local ped, now = PlayerPedId(), GetGameTimer()
            local armed = A.shooting and not quiet and countShots(ped, now) or false

            if now >= nextSample then
                nextSample = now + SAMPLE
                local code, label, passenger = detect(ped, PlayerId(), now)
                if code == 'idle' then
                    if AFK_MS > 0 and now - idleSince >= AFK_MS then code = 'afk' end
                else
                    idleSince = now
                end
                if code then
                    if STICKY[code] then
                        if candidate == code then seen = seen + 1 else candidate, seen = code, 1 end
                        if seen >= 2 then send(code, nil, nil) end
                    else
                        candidate, seen = code, 2
                        local spd, siren
                        if NZRL.ActivityGroup[code] == 'vehicles' and not passenger then spd, siren = driving(ped) end
                        send(code, label, passenger == true, spd, siren)
                    end
                end
            end
            Wait(armed and ARMED_SAMPLE or SAMPLE)
        end
        if shots > 0 and shotName then TriggerServerEvent('nzrl:s:shot', shotName, shots) end
        shots, lastW = 0, 0
        running = false
    end)
end

-- ── hooks for other scripts ─────────────────────────────────────────
local function force(code, ms)
    if not NZRL.Activities[code] then return end
    forced = { code = code, untilT = GetGameTimer() + (tonumber(ms) or 5000) }
end
exports('SetActivity', force)

-- common consumable events (qb-smallresources / esx_basicneeds style)
for _, ev in ipairs({ 'consumables:client:Eat', 'esx_basicneeds:onEat', 'esx_basicneeds:onEatSandwich' }) do
    AddEventHandler(ev, function() force('eat', 5000) end)
end
for _, ev in ipairs({ 'consumables:client:Drink', 'consumables:client:DrinkAlcohol', 'esx_basicneeds:onDrink', 'esx_optionalneeds:onDrink' }) do
    AddEventHandler(ev, function() force('drink', 5000) end)
end
