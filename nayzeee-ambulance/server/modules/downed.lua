--[[ Wounded state: damage reports, going down, calling EMS, helping up, giving up, respawning, admin commands. ]]

local P, C, U = EMS.Patients, EMS.Const, EMS.Util
local lastCall, lastHit, calls, callId = {}, {}, {}, 0

-- ── damage (each client reports only its own body) ──────────────────────────

RegisterNetEvent('ems:damage', function(kind, region, severity)
    local src = source
    local p = P.OfSource(src)
    if not p or not Config.Damage.enabled or not Config.Injuries[kind] or not C.RegionBone[region] then return end
    local now = GetGameTimer()
    if lastHit[src] and now - lastHit[src] < 150 then return end
    lastHit[src] = now
    P.Injure(p, kind, region, U.num(severity, 1, 4) or 1)
end)

RegisterNetEvent('ems:down', function()
    local p = P.OfSource(source)
    if p then P.Down(p) end
end)

-- ── dispatch ────────────────────────────────────────────────────────────────

local function worst(p)
    local w
    for _, inj in ipairs(p.injuries) do if not w or inj.severity > w.severity then w = inj end end
    return w
end

-- → number of medics who got the call
function EMS.Dispatch(p, coords)
    callId = callId + 1
    local w = worst(p)
    local call = { id = callId, x = coords.x, y = coords.y, z = coords.z, patient = p.id, state = p.state,
        injury = w and w.type or nil, region = w and w.region or nil, severity = w and w.severity or 1, src = p.src, units = {} }
    calls[callId] = call
    local medics = EMS.Medics()
    for _, m in ipairs(medics) do if m ~= p.src then TriggerClientEvent('ems:call', m, call) end end
    return #medics
end

RegisterNetEvent('ems:callEms', function()
    local src = source
    local p = P.OfSource(src)
    if not p or (p.state ~= C.WOUNDED and p.state ~= C.ARREST) then return end
    local now = os.time()
    if lastCall[src] and now - lastCall[src] < Config.Downed.callEms.cooldown then return end
    lastCall[src] = now
    local n = EMS.Dispatch(p, P.Coords(p))
    EMS.Notify(src, n > 0 and 'downed.called' or 'downed.called_none', n > 0 and 'success' or 'warning')
end)

RegisterNetEvent('ems:call:respond', function(id)
    local src = source
    local call = calls[tonumber(id) or -1]
    if not call or call.units[src] or not EMS.IsMedic(src) then return end
    call.units[src] = true
    if call.src and GetPlayerName(call.src) then EMS.Notify(call.src, 'downed.unit_coming', 'success') end
end)

local function closeCalls(p)
    for id, call in pairs(calls) do
        if call.patient == p.id then
            calls[id] = nil
            for _, m in ipairs(EMS.Medics()) do TriggerClientEvent('ems:call:close', m, id) end
        end
    end
end

-- ── getting up ──────────────────────────────────────────────────────────────

-- true when nothing the patient has keeps them on the ground
function EMS.CanHelpUp(p)
    if p.state ~= C.WOUNDED or not P.Stabilised(p) then return false end
    for _, inj in ipairs(p.injuries) do if inj.severity > Config.Downed.helpUpMax then return false end end
    return true
end

local function revivePay(src, p)
    if p.lastMedic ~= src and EMS.IsMedic(src) and p.src ~= src then
        p.lastMedic = src
        local pay = EMS.Treat.Pay(src, Config.Pay.revive * (p.npc and Config.Pay.npc or 1.0), 'ems-revive')
        if pay > 0 then EMS.Notify(src, 'downed.paid', 'success', pay) end
    end
end

lib.callback.register('ems:helpUp', function(src, id)
    local p = P.Get(id)
    local at = p and P.Coords(p)
    if not p or not at or not EMS.Can(src, 'firstaid') then return { ok = false, err = 'err.not_allowed' } end
    if #(GetEntityCoords(GetPlayerPed(src)) - at) > 4.0 then return { ok = false, err = 'err.too_far' } end
    if not EMS.CanHelpUp(p) then return { ok = false, err = 'downed.not_ready' } end
    P.StandUp(p)
    revivePay(src, p)
    return { ok = true }
end)

-- the last injury treated: a wounded patient is back on their feet (or can leave the bed)
EMS.Bus.On('treatment:done', function(src, p)
    if #p.injuries == 0 and p.state == C.WOUNDED then
        P.StandUp(p)
        revivePay(src, p)
    end
end)

EMS.Bus.On('patient:state', function(p, _, new)
    if new == C.HEALTHY then closeCalls(p) end
    if new == C.WOUNDED or new == C.ARREST then p.lastMedic = nil end
end)
EMS.Bus.On('patient:removed', closeCalls)

-- ── giving up, respawning ───────────────────────────────────────────────────

RegisterNetEvent('ems:giveUp', function()
    local p = P.OfSource(source)
    if not p or (p.state ~= C.WOUNDED and p.state ~= C.ARREST) then return end
    if os.time() - (p.downAt or os.time()) < Config.Downed.giveUp.after or p.cpr or p.busy then return end
    P.Die(p)
end)

lib.callback.register('ems:respawn', function(src)
    local p = P.OfSource(src)
    if not p or p.state ~= C.DEAD then return { ok = false } end
    if os.time() - (p.deadAt or 0) < Config.Downed.respawnAfter then return { ok = false } end
    local at, best = P.Coords(p) or vector3(0.0, 0.0, 0.0), nil
    local spot = EMS.Points.Near(at, 'recovery', 20000.0)
    if spot then
        best = { x = spot.coords.x, y = spot.coords.y, z = spot.coords.z, h = spot.heading }
    else
        local bestD
        for _, v in ipairs(Config.Downed.respawns) do
            local d = #(at - vector3(v.x, v.y, v.z))
            if not bestD or d < bestD then best, bestD = { x = v.x, y = v.y, z = v.z, h = v.w }, d end
        end
    end
    local fee = Config.Downed.respawnFee
    if fee > 0 and not Bridge.RemoveMoney(src, 'bank', fee, 'ems-respawn') then Bridge.RemoveMoney(src, 'cash', fee, 'ems-respawn') end
    P.SetPlace(p, nil)
    if Config.Downed.healOnRespawn then P.Heal(p) else p.state = C.WOUNDED P.StandUp(p) end
    return { ok = true, at = best }
end)

-- ── admin commands ──────────────────────────────────────────────────────────

local function command(name, fn)
    if not name then return end
    RegisterCommand(name, function(src, args)
        if src ~= 0 and not Bridge.IsAdmin(src) then return EMS.Notify(src, 'err.not_allowed', 'error') end
        fn(src, args)
    end, false)
end

local function target(src, id)
    local p = P.OfSource(tonumber(id) or src)
    if not p and src ~= 0 then EMS.Notify(src, 'err.request', 'error') end
    return p
end

command(Config.Commands.revive, function(src, a) local p = target(src, a[1]) if p then P.SetPlace(p, nil) P.Heal(p) end end)
command(Config.Commands.heal, function(src, a) local p = target(src, a[1]) if p then P.Heal(p) end end)
-- /injure [id] [type] [region] [1-4]      type 'down' or 'arrest' puts the player on the ground
command(Config.Commands.injure, function(src, a)
    local p = target(src, a[1])
    if not p then return end
    if a[2] == 'down' then return P.Down(p) elseif a[2] == 'arrest' then return P.Arrest(p) elseif a[2] == 'dead' then return P.Die(p) end
    P.Injure(p, a[2] or 'laceration', a[3] or 'l_arm', tonumber(a[4]) or 2)
end)

-- /emspatient [type] [region] [1-4]       a practice patient in front of you ('arrest' = no pulse, 'clear' removes them)
command(Config.Commands.patient, function(src, a)
    if src == 0 then return end
    if a[1] == 'clear' then
        for _, p in pairs(P.All()) do if p.npc then P.Remove(p) end end
        return
    end
    local me = GetPlayerPed(src)
    local pos, h = GetEntityCoords(me), math.rad(GetEntityHeading(me))
    local models = { 'a_m_m_business_01', 'a_m_y_hipster_01', 'a_f_y_business_02', 'a_m_m_farmer_01' }
    local ped = CreatePed(4, joaat(models[math.random(#models)]), pos.x - math.sin(h) * 1.6, pos.y + math.cos(h) * 1.6, pos.z, math.deg(h) + 90.0, true, true)
    local stop = GetGameTimer() + 4000
    while not DoesEntityExist(ped) and GetGameTimer() < stop do Wait(50) end
    if not DoesEntityExist(ped) then return EMS.Notify(src, 'err.request', 'error') end
    local p = P.NewNpc(ped)
    local kind = Config.Injuries[a[1]] and a[1] or 'gunshot'
    if a[1] ~= 'arrest' then P.Injure(p, kind, a[2] or 'chest', tonumber(a[3]) or 2) end
    P.Down(p)
    if a[1] == 'arrest' then P.Arrest(p) end
end)

-- a treated practice patient walks off after a while
EMS.Bus.On('patient:state', function(p, _, new)
    if not p.npc or (new ~= C.HEALTHY and new ~= C.DEAD) then return end
    SetTimeout(20000, function() if P.Get(p.id) == p and p.state == new then P.Remove(p) end end)
end)

AddEventHandler('playerDropped', function() lastCall[source], lastHit[source] = nil, nil end)

-- ── for other scripts:  exports['nayzeee-ambulance']:Revive(source) ─────────

exports('Revive', function(src) local p = P.OfSource(src) if p then P.SetPlace(p, nil) P.Heal(p) end return p ~= nil end)
exports('Heal', function(src) local p = P.OfSource(src) if p then P.Heal(p) end return p ~= nil end)
exports('State', function(src) local p = P.OfSource(src) return p and p.state or nil end)          -- 'healthy' 'wounded' 'arrest' 'dead'
exports('Injure', function(src, kind, region, severity) local p = P.OfSource(src) return p ~= nil and P.Injure(p, kind, region, severity) ~= nil end)
