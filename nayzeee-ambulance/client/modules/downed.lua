--[[ Your own body: injuries from damage, the wounded state (crawl, call EMS, give up), death and respawn. ]]

local C, U = EMS.Const, EMS.Util
local D = Config.Downed
local CRAWL = { dict = 'move_crawl', clip = 'onfront_fwd' }

-- ── damage -> injuries ──────────────────────────────────────────────────────

-- hashes arrive signed or unsigned depending on where they come from
local function u32(h) return h & 0xFFFFFFFF end
local weapons, groups = {}, {}
for name, kind in pairs(Config.Damage.weapons) do weapons[u32(joaat(name))] = kind end
for name, kind in pairs(Config.Damage.groups) do groups[u32(joaat(name))] = kind end
local BLUNT = { [u32(joaat('WEAPON_FALL'))] = true, [u32(joaat('WEAPON_RUN_OVER_BY_CAR'))] = true, [u32(joaat('WEAPON_RAMMED_BY_CAR'))] = true }

local health = 200
local reported = 0

local function severity(dmg)
    local s = 1
    for i, at in ipairs(Config.Damage.severityAt) do if dmg >= at then s = i + 1 end end
    return s
end

local function hurt(weapon, dmg, fatal)
    if not Config.Damage.enabled or (dmg < Config.Damage.minDamage and not fatal) then return end
    if EMS.Me().s ~= C.HEALTHY then return end
    weapon = u32(math.floor(weapon))
    local kind = weapons[weapon] or groups[u32(GetWeapontypeGroup(weapon))] or 'contusion'
    local ok, id = GetPedLastDamageBone(PlayerPedId())
    local region = ok and C.BoneRegion[id] or 'chest'
    local sev = severity(fatal and math.max(dmg, 40) or dmg)
    TriggerServerEvent('ems:damage', kind, region, sev)
    reported = GetGameTimer()
    if BLUNT[weapon] and sev >= 3 and math.random() < Config.Damage.internalChance then
        Wait(200)
        TriggerServerEvent('ems:damage', 'internal', 'abdomen', sev - 1)
    end
end

local function collapse()
    local ped = PlayerPedId()
    if EMS.Me().s == C.HEALTHY then TriggerServerEvent('ems:down') end
    local veh = GetVehiclePedIsIn(ped, false)
    local stop = GetGameTimer() + 6000
    while veh ~= 0 and GetEntitySpeed(veh) > 1.5 and GetGameTimer() < stop do Wait(100) end      -- let the wreck come to rest
    -- out of a vehicle: onto the ground on its left side
    local c = veh ~= 0 and GetOffsetFromEntityInWorldCoords(veh, -1.9, 0.2, 0.0) or GetEntityCoords(ped)
    NetworkResurrectLocalPlayer(c.x, c.y, c.z, GetEntityHeading(ped), true, false)
    ped = PlayerPedId()
    SetEntityHealth(ped, GetEntityMaxHealth(ped))
    SetEntityInvincible(ped, true)
    ClearPedBloodDamage(ped)
    health = GetEntityMaxHealth(ped)
end

local collapsing = false
local function died()
    if collapsing then return end
    collapsing = true
    CreateThread(function()
        if GetGameTimer() - reported > 1500 then hurt(GetPedCauseOfDeath(PlayerPedId()), 45, true) end
        Wait(900)
        collapse()
        Wait(500)
        collapsing = false
    end)
end

AddEventHandler('gameEventTriggered', function(name, args)
    if name ~= 'CEventNetworkEntityDamage' or args[1] ~= PlayerPedId() then return end
    local ped = args[1]
    local now = GetEntityHealth(ped)
    local dmg = math.max(0, health - now)
    health = now
    local weapon = args[7]
    if type(weapon) ~= 'number' or weapon == 0 or weapon == 1 then weapon = args[5] or 0 end
    local dead = IsEntityDead(ped)
    CreateThread(function() hurt(weapon, dmg, dead) end)
    if dead then died() end
end)

-- anything the event misses (scripts that kill, drowning) and the health bar between hits
CreateThread(function()
    while true do
        Wait(1000)
        local ped = PlayerPedId()
        if IsEntityDead(ped) then died() else health = GetEntityHealth(ped) end
    end
end)

-- ── walking with a leg injury ───────────────────────────────────────────────

local limping, numbUntil = false, 0
local function limp(bag)
    local bad = false
    if bag.s == C.HEALTHY and GetGameTimer() > numbUntil then
        for _, inj in ipairs(bag.inj or {}) do if (inj.region == 'l_leg' or inj.region == 'r_leg') and inj.severity >= 2 then bad = true end end
    end
    if bad == limping then return end
    limping = bad
    if bad then
        if lib.requestAnimSet('move_m@injured', 5000) then SetPedMovementClipset(PlayerPedId(), 'move_m@injured', 0.6) end   -- stays loaded while used
    else
        ResetPedMovementClipset(PlayerPedId(), 0.6)
        RemoveAnimSet('move_m@injured')
    end
end
EMS.Bus.On('me:bag', limp)
EMS.Bus.On('painkillers', function(seconds)
    numbUntil = GetGameTimer() + seconds * 1000
    limp(EMS.Me())
    SetTimeout(seconds * 1000 + 200, function() limp(EMS.Me()) end)
end)

-- ── wounded ─────────────────────────────────────────────────────────────────

local active = false
local crawling = false
local downAt, deadAt, called = 0, 0, 0
local CONTROL = { E = 38, G = 47, H = 74, X = 73, F = 23 }

local function hud()
    local me = EMS.Me()
    EMS.UI.Send('downed', 'state', {
        s = me.s, left = EMS.ClockLeft(), run = me.x and me.x > 0, speed = me.x or 0, stable = me.st, cpr = me.s == C.ARREST and me.x == 0,
        injuries = me.inj, crawl = me.on == nil and me.s == C.WOUNDED, on = me.on ~= nil,
        respawn = math.max(0, D.respawnAfter - (GetGameTimer() - deadAt) / 1000), fee = D.respawnFee,
        giveUp = math.max(0, D.giveUp.after - (GetGameTimer() - downAt) / 1000),
        call = math.max(0, D.callEms.cooldown - (GetGameTimer() - called) / 1000), keys = { call = D.callEms.key, give = D.giveUp.key }, hold = D.giveUp.hold,
    })
end

local function stopCrawl(ped)
    if not crawling then return end
    crawling = false
    StopAnimTask(ped, CRAWL.dict, CRAWL.clip, 2.0)
    EMS.Pose.Override(ped, false)
    hud()
end

local function startCrawl(ped)
    if crawling or not lib.requestAnimDict(CRAWL.dict, 3000) then return end
    crawling = true
    EMS.Pose.Override(ped, true)
    SetPedCanRagdoll(ped, false)
    TaskPlayAnim(ped, CRAWL.dict, CRAWL.clip, 2.0, -2.0, -1, 1, 0.0, false, false, false)
end

local function respawn()
    DoScreenFadeOut(600)
    Wait(700)
    local r = lib.callback.await('ems:respawn', false)
    if r and r.ok then
        local a, ped = r.at, PlayerPedId()
        RequestCollisionAtCoord(a.x, a.y, a.z)
        SetEntityCoords(ped, a.x, a.y, a.z, false, false, false, false)
        SetEntityHeading(ped, a.h or 0.0)
        local stop = GetGameTimer() + 4000
        while not HasCollisionLoadedAroundEntity(ped) and GetGameTimer() < stop do Wait(50) end
        SetEntityHealth(ped, GetEntityMaxHealth(ped))
    end
    DoScreenFadeIn(800)
end

local function run()
    if active then return end
    active = true
    EMS.UI.Open('downed', {}, { focus = false })
    hud()
    local held, tick, last = 0, 0, GetGameTimer()
    local callKey, giveKey = CONTROL[D.callEms.key] or 47, CONTROL[D.giveUp.key] or 38
    while active do
        local me, ped, now = EMS.Me(), PlayerPedId(), GetGameTimer()
        local dt = (now - last) / 1000
        last = now
        for _, c in ipairs(Config.Death.disableControls) do DisableControlAction(0, c, true) end
        for _, c in ipairs({ 30, 31, 32, 33, 34, 35, callKey, giveKey }) do DisableControlAction(0, c, true) end
        local free = not IsNuiFocused() and not IsPauseMenuActive()

        if me.s == C.WOUNDED and not me.on and free then
            if IsDisabledControlJustPressed(0, 32) then startCrawl(ped) hud() end
            if IsDisabledControlJustPressed(0, 33) then stopCrawl(ped) end
            local turn = (IsDisabledControlPressed(0, 34) and 1 or 0) - (IsDisabledControlPressed(0, 35) and 1 or 0)
            if turn ~= 0 then SetEntityHeading(ped, GetEntityHeading(ped) + turn * D.crawlTurn * dt) end
            if crawling then
                if IsEntityPlayingAnim(ped, CRAWL.dict, CRAWL.clip, 3) then SetEntityAnimSpeed(ped, CRAWL.dict, CRAWL.clip, D.crawlSpeed + 0.0)
                else crawling = false startCrawl(ped) end
            end
        elseif crawling then
            stopCrawl(ped)
        end

        if free and (me.s == C.WOUNDED or me.s == C.ARREST) and IsDisabledControlJustPressed(0, callKey) and now - called > D.callEms.cooldown * 1000 then
            called = now
            TriggerServerEvent('ems:callEms')
            hud()
        end

        local canGive = (me.s == C.WOUNDED or me.s == C.ARREST) and D.giveUp.enabled ~= false and now - downAt > D.giveUp.after * 1000
        local canRespawn = me.s == C.DEAD and now - deadAt > D.respawnAfter * 1000
        if free and (canGive or canRespawn) and IsDisabledControlPressed(0, giveKey) then
            held = held + dt * 1000
            EMS.UI.Send('downed', 'hold', held / D.giveUp.hold)
            if held >= D.giveUp.hold then
                held = -5000
                if canRespawn then respawn() else TriggerServerEvent('ems:giveUp') end
            end
        elseif held ~= 0 then
            held = 0
            EMS.UI.Send('downed', 'hold', 0)
        end

        tick = tick + dt
        if tick > 5 then tick = 0 hud() SetEntityHealth(ped, GetEntityMaxHealth(ped)) end
        Wait(0)
    end
    stopCrawl(PlayerPedId())
    EMS.UI.Close('downed')
end

EMS.Bus.On('me:state', function(new, old)
    local ped = PlayerPedId()
    if new == C.HEALTHY then
        active = false
        SetEntityInvincible(ped, false)
        SetEntityHealth(ped, GetEntityMaxHealth(ped))
        return
    end
    if old == C.HEALTHY then
        downAt, called = GetGameTimer(), -D.callEms.cooldown * 1000
        if IsEntityDead(ped) then died() else SetEntityInvincible(ped, true) end
        if not EMS.Me().on and not IsPedInAnyVehicle(ped, false) then EMS.Pose.Fall(PlayerPedId(), 1500) end
    end
    if new == C.DEAD then deadAt = GetGameTimer() end
    if active then hud() else CreateThread(run) end
end)
EMS.Bus.On('me:bag', function() if active then hud() end end)

AddEventHandler('onResourceStop', function(res)
    if res == EMS.Resource and EMS.Me().s ~= C.HEALTHY then SetEntityInvincible(PlayerPedId(), false) end
end)

-- ── lying on a bed or stretcher while healthy: X gets up ────────────────────

local resting = false
EMS.Bus.On('me:bag', function(bag)
    local on = bag.on
    if bag.s ~= C.HEALTHY or not on or on.type == 'donation' or on.held or resting then return end
    resting = true
    CreateThread(function()
        EMS.UI.Prompt('getup', { key = 'X', label = EMS.L('bed.get_up') })
        while EMS.Me().on and EMS.Me().s == C.HEALTHY do
            if IsControlJustPressed(0, 73) and not IsNuiFocused() then
                local r = lib.callback.await('ems:bed', false, 'leave')
                if r and not r.ok then EMS.UI.Toast({ type = 'error', message = EMS.L(r.err) }) end
            end
            Wait(0)
        end
        EMS.UI.HidePrompt('getup')
        resting = false
    end)
end)
