--[[
    CPR and defibrillation. The medic's screen counts compressions; the server only believes what is possible in the
    time that passed, and rolls for the pulse itself.

      ems:cpr:start (patientId)          -> { ok, defib, rhythm }
      ems:cpr:cycle (good 0..1)          one cycle of Config.Cpr.cycle compressions
      ems:cpr:charge (energy)  ems:cpr:shock   -> { ok, rhythm, rosc }
      ems:cpr:stop
    Everybody nearby gets ems:cpr:scene { patient, medic, on, defib } and ems:cpr:fx (patient, 'shock' | 'rosc').
]]

local P, C, U = EMS.Patients, EMS.Const, EMS.Util
local cfg = Config.Cpr
local runs = {}      -- [src] = { patient, defib, cycles, last, charged, energy, boost }

local function near(src, p, d)
    local at = P.Coords(p)
    return at and #(GetEntityCoords(GetPlayerPed(src)) - at) <= d
end

local function stop(src)
    local r = runs[src]
    if not r then return end
    runs[src] = nil
    local p = P.Get(r.patient)
    if p and p.cpr == src then p.cpr = nil P.Sync(p) end
    TriggerClientEvent('ems:cpr:scene', -1, { patient = r.patient, medic = src, on = false })
end

lib.callback.register('ems:cpr:start', function(src, id)
    local p, me = P.Get(id), P.OfSource(src)
    if not p or not me or me.state ~= C.HEALTHY or not EMS.Can(src, 'firstaid') then return { ok = false, err = 'err.not_allowed' } end
    if p.state ~= C.ARREST then return { ok = false, err = 'err.not_needed' } end
    if p.cpr and p.cpr ~= src and GetPlayerName(p.cpr) then return { ok = false, err = 'err.busy' } end
    if not near(src, p, cfg.distance + 2.0) then return { ok = false, err = 'err.too_far' } end
    stop(src)
    local defib = EMS.IsMedic(src) and Bridge.Inv.HasItem(src, Config.Items[cfg.needDefib], 1) or false
    runs[src] = { patient = p.id, defib = defib, cycles = 0, last = GetGameTimer(), boost = 0 }
    p.cpr = src
    P.Sync(p)
    TriggerClientEvent('ems:cpr:scene', -1, { patient = p.id, medic = src, on = true, defib = defib })
    return { ok = true, defib = defib, rhythm = p.rhythm, left = p.arrestClock }
end)

local function current(src)
    local r = runs[src]
    local p = r and P.Get(r.patient)
    if not p or p.state ~= C.ARREST or p.cpr ~= src or not near(src, p, cfg.distance + 3.0) then stop(src) return nil end
    return r, p
end

local function pulse(src, r, p)
    TriggerClientEvent('ems:cpr:fx', -1, p.id, 'rosc')
    P.Rosc(p)
    runs[src] = nil
    TriggerClientEvent('ems:cpr:scene', -1, { patient = p.id, medic = src, on = false })
    if p.src ~= src and EMS.IsMedic(src) then
        local pay = EMS.Treat.Pay(src, Config.Pay.revive * (p.npc and Config.Pay.npc or 1.0), 'ems-cpr')
        if pay > 0 then EMS.Notify(src, 'downed.paid', 'success', pay) end
    end
end

lib.callback.register('ems:cpr:cycle', function(src, good)
    local r, p = current(src)
    if not r then return { ok = false } end
    local now = GetGameTimer()
    local least = cfg.cycle / (cfg.bpm * 1.35) * 60000      -- nobody pumps much faster than this
    if now - r.last < least then return { ok = false } end
    r.last, r.cycles = now, r.cycles + 1
    good = U.num(good, 0, 1) or 0
    local chance = (cfg.roscBase + r.boost) * good
    r.boost = r.boost * 0.5
    if r.cycles >= cfg.minCycles and (p.rhythm ~= 'vf' or not r.defib) and math.random() < chance then
        pulse(src, r, p)
        return { ok = true, rosc = true }
    end
    if p.rhythm == 'asystole' and good > 0.6 and math.random() < 0.35 then p.rhythm = 'vf' end   -- good CPR can bring back a rhythm to shock
    return { ok = true, rhythm = p.rhythm }
end)

RegisterNetEvent('ems:cpr:charge', function(energy)
    local r = runs[source]
    if not r or not r.defib or not U.has(cfg.energy, energy) then return end
    r.charged, r.energy = GetGameTimer() + cfg.chargeTime - 300, energy
end)

lib.callback.register('ems:cpr:shock', function(src)
    local r, p = current(src)
    if not r or not r.defib or not r.charged or GetGameTimer() < r.charged then return { ok = false } end
    r.charged = nil
    TriggerClientEvent('ems:cpr:fx', -1, p.id, 'shock')
    if p.rhythm ~= 'vf' then return { ok = true, rhythm = p.rhythm } end
    local power = r.energy / cfg.energy[#cfg.energy]
    if math.random() < 0.25 + 0.35 * power and r.cycles >= 1 then
        pulse(src, r, p)
        return { ok = true, rosc = true }
    end
    if math.random() < 0.5 + 0.3 * power then p.rhythm = 'pea' end
    r.boost = cfg.shockBonus
    return { ok = true, rhythm = p.rhythm }
end)

RegisterNetEvent('ems:cpr:stop', function() stop(source) end)
AddEventHandler('playerDropped', function() stop(source) end)
EMS.Bus.On('patient:state', function(p, _, new)
    if new == C.DEAD then for src, r in pairs(runs) do if r.patient == p.id then stop(src) end end end
    if p.src and new ~= C.HEALTHY then stop(p.src) end
end)
