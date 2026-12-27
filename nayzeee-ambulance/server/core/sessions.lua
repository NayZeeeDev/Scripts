--[[
    Treatment sessions: every quick treatment and every hands-on procedure goes through here.

      EMS.Treat.Register(name, hooks)      name = key of Config.Treatments
        hooks.can(src, p, inj)   -> true | false, errKey     extra checks before the start
        hooks.data(src, p, inj, session) -> table            what the procedure needs to run (sent to the medic)
        hooks.finish(src, p, inj, result, session) -> score 0..100 | nil, errKey
                                                             the server's own judgement of the result
        hooks.ended(session, reason)                         always runs: 'done' 'cancel' 'paused' 'drop' 'expired' 'failed'
      A treatment without hooks uses the client's score, clamped.

      callback ems:treat:start  { treatment, patient (id), injury (id) } -> { ok, token, data, resume } | { ok = false, err }
      callback ems:treat:finish token, result                           -> { ok, score, pay } | { ok = false, err }
      event    ems:treat:stop   token, snapshot | nil                   cancel, or step away with a snapshot (max 20 kB)

      EMS.Treat.Of(src) -> session | nil     session = { token, src, patient, injury, name, startedAt, active (s), data }
      EMS.Treat.Pay(src, amount, reason)     medic pay + department share
      EMS.Treat.TakeItems / HasItems (src, { itemKey = n })
]]

EMS.Treat = {}
local T, U, P = EMS.Treat, EMS.Util, EMS.Patients
local hooks, sessions, paused, payAt = {}, {}, {}, {}
local seq = 0

function T.Register(name, h) hooks[name] = h end
function T.Of(src) return sessions[src] end

function T.HasItems(src, items)
    for key, n in pairs(items or {}) do
        if not Bridge.Inv.HasItem(src, Config.Items[key] or key, n) then return false, key end
    end
    return true
end

function T.TakeItems(src, items, keep)
    for key, n in pairs(items or {}) do
        if not (keep and keep[key] == false) then Bridge.Inv.RemoveItem(src, Config.Items[key] or key, n) end
    end
end

function T.Pay(src, amount, reason)
    amount = math.floor(amount or 0)
    if not Config.Pay.enabled or amount <= 0 then return 0 end
    Bridge.AddMoney(src, Config.Pay.account, amount, reason or 'ems')
    local dept = EMS.Dept.Of(src)
    if dept and dept.job and Config.Pay.society > 0 then Bridge.Society.Add(dept.job, math.floor(amount * Config.Pay.society)) end
    return amount
end

local function pkey(src, p, inj, name) return ('%s:%s:%s:%s'):format(src, p.id, inj.id, name) end

local function close(s, reason)
    if sessions[s.src] ~= s then return end
    sessions[s.src] = nil
    local p = P.Get(s.patient)
    if p and p.busy == s.token then p.busy = nil end
    local h = hooks[s.name]
    if h and h.ended then
        local ok, err = pcall(h.ended, s, reason)
        if not ok then print('^1[ems]^7 ' .. s.name .. '.ended: ' .. tostring(err)) end
    end
    if reason ~= 'done' and reason ~= 'cancel' and reason ~= 'paused' then TriggerClientEvent('ems:treat:closed', s.src, s.token, reason) end
end

local function near(src, p, dist)
    local a, b = GetPlayerPed(src), P.Coords(p)
    return a ~= 0 and b ~= nil and #(GetEntityCoords(a) - b) <= dist
end

lib.callback.register('ems:treat:start', function(src, req)
    local function no(err, ...) return { ok = false, err = err, args = { ... } } end
    if type(req) ~= 'table' then return no('err.request') end
    local def, p = Config.Treatments[req.treatment], P.Get(req.patient)
    if not def or not p then return no('err.request') end
    local me = P.OfSource(src)
    if not me or me.state ~= EMS.Const.HEALTHY then return no('err.you_are_down') end
    local own = p.src == src and def.kind == 'quick' and U.has({ 'bleed', 'ice', 'splint' }, req.treatment)      -- first aid on yourself needs no rank
    if not own and not EMS.Can(src, def.perm) then return no('err.not_allowed') end
    if p.state == EMS.Const.DEAD then return no('err.dead') end
    if p.state == EMS.Const.ARREST then return no('err.arrest') end
    local inj = P.Injury(p, tonumber(req.injury))
    if not inj or EMS.NextStep(inj, p.npc) ~= req.treatment then return no('err.not_needed') end
    if not near(src, p, Config.Procedures.distance) then return no('err.too_far') end
    if not EMS.WhereOk(p.on, def.where) then return no('err.where_' .. def.where) end
    local items = def.items
    if req.item and req.treatment == 'bleed' and U.has({ 'bandage', 'tourniquet' }, req.item) then      -- a tourniquet does the same on a limb
        if req.item == 'tourniquet' and not EMS.Const.Limb[inj.region] then return no('err.not_needed') end
        items = { [req.item] = 1 }
    end
    local has, missing = T.HasItems(src, items)
    if not has then return no('err.missing_item', Bridge.ItemLabel(Config.Items[missing] or missing)) end
    if sessions[src] then close(sessions[src], 'cancel') end
    if p.busy then return no('err.busy') end
    local h = hooks[req.treatment]
    if h and h.can then
        local ok, err = h.can(src, p, inj)
        if not ok then return no(err or 'err.not_needed') end
    end

    seq = seq + 1
    local s = { token = ('%d-%d'):format(seq, math.random(100000, 999999)), src = src, patient = p.id, injury = inj.id,
        name = req.treatment, items = items, startedAt = os.time(), active = 0 }
    local key, saved = pkey(src, p, inj, s.name), nil
    if paused[key] and os.time() - paused[key].at <= Config.Procedures.keepPaused then
        saved = paused[key]
        s.active = saved.active
    end
    paused[key] = nil
    p.busy = s.token
    sessions[src] = s
    s.data = saved and saved.data or (h and h.data and h.data(src, p, inj, s)) or {}
    return { ok = true, token = s.token, kind = def.kind, time = def.time, data = s.data, resume = saved and saved.snapshot or nil,
        injury = inj, patient = p.id }
end)

lib.callback.register('ems:treat:finish', function(src, token, result)
    local s = sessions[src]
    if not s or s.token ~= token then return { ok = false, err = 'err.session' } end
    local def, p = Config.Treatments[s.name], P.Get(s.patient)
    local inj = p and P.Injury(p, s.injury)
    local function fail(err) close(s, 'failed') return { ok = false, err = err } end
    if not p or not inj or EMS.NextStep(inj, p.npc) ~= s.name then return fail('err.not_needed') end
    if not near(src, p, Config.Procedures.distance + 2.0) then return fail('err.too_far') end
    local spent = os.time() - s.startedAt + s.active
    local least = def.kind == 'quick' and math.floor(def.time / 1000) - 1 or def.time
    if spent < least then return fail('err.too_fast') end
    if not T.HasItems(src, s.items) then return fail('err.items_gone') end

    result = type(result) == 'table' and result or {}
    local h, score, err = hooks[s.name], U.num(result.score, 0, 100) or 0, nil
    if def.kind == 'quick' then score = 100 end
    if h and h.finish then
        score, err = h.finish(src, p, inj, result, s)
        if not score then return fail(err or 'err.failed') end
        score = U.clamp(score, 0, 100)
    end
    T.TakeItems(src, s.items, def.take)
    close(s, 'done')
    if score < Config.Procedures.passScore then return { ok = false, err = 'err.failed', score = score } end
    P.FinishStep(p, inj.id, s.name, math.floor(score))

    local pay, own = 0, p.src == src
    local cd = ('%s:%s:%s'):format(src, p.id, s.name)
    if (not own or Config.Pay.selfTreat) and (not payAt[cd] or os.time() - payAt[cd] >= Config.Pay.cooldown) and EMS.IsMedic(src) then
        payAt[cd] = os.time()
        pay = T.Pay(src, def.pay * (0.6 + 0.4 * score / 100) * (p.npc and Config.Pay.npc or 1.0), 'ems-treatment')
    end
    MySQL.prepare('INSERT INTO ems_treatments (medic, patient, treatment, region, score, pay) VALUES (?, ?, ?, ?, ?, ?)',
        { Bridge.GetIdentifier(src), p.identifier or 'npc', s.name, inj.region, math.floor(score), pay })
    EMS.Bus.Emit('treatment:done', src, p, inj, s.name, score)
    return { ok = true, score = math.floor(score), pay = pay }
end)

RegisterNetEvent('ems:treat:stop', function(token, snapshot)
    local src = source
    local s = sessions[src]
    if not s or s.token ~= token then return end
    local p = P.Get(s.patient)
    local inj = p and P.Injury(p, s.injury)
    if type(snapshot) == 'table' and inj and #json.encode(snapshot) <= 20000 then
        paused[pkey(src, p, inj, s.name)] = { at = os.time(), snapshot = snapshot, data = s.data, active = os.time() - s.startedAt + s.active }
        close(s, 'paused')
    else
        close(s, 'cancel')
    end
end)

AddEventHandler('playerDropped', function()
    if sessions[source] then close(sessions[source], 'drop') end
end)

EMS.Bus.On('patient:state', function(p, _, new)
    if new ~= EMS.Const.HEALTHY and p.src and sessions[p.src] then close(sessions[p.src], 'drop') end
    if new == EMS.Const.ARREST or new == EMS.Const.DEAD then
        for _, s in pairs(sessions) do if s.patient == p.id then close(s, 'drop') end end
    end
end)

EMS.Bus.On('patient:removed', function(p)
    for _, s in pairs(sessions) do if s.patient == p.id then close(s, 'drop') end end
end)

CreateThread(function()
    while true do
        Wait(60000)
        local now = os.time()
        for _, s in pairs(sessions) do if now - s.startedAt > Config.Procedures.maxSeconds then close(s, 'expired') end end
        for k, v in pairs(paused) do if now - v.at > Config.Procedures.keepPaused then paused[k] = nil end end
        for k, at in pairs(payAt) do if now - at > Config.Pay.cooldown then payAt[k] = nil end end
    end
end)
