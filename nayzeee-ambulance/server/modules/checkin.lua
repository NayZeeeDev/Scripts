--[[
    Reception: tickets A-001 ..., the medics' queue and the lobby board.

      ems:checkin:info  (pointId)            -> { medics, waiting, fee, ticket, injuries }
      ems:checkin:take  (pointId, reason)    -> { ok, ticket = {...} } | { ok, ai = seconds, bed }
      ems:queue:list / ems:queue:action (ticketId, 'call' | 'done' | 'noshow')      medics with 'queue'
    The board of a department goes to everybody through ems:board (deptId, data); the client keeps it for its screens.
]]

local P, C, U = EMS.Patients, EMS.Const, EMS.Util
local cfg = Config.Checkin
local queues, last, number, nextId = {}, {}, {}, 0      -- queues[dept] = { ticket, ... }
local REASONS = { injury = true, pain = true, burn = true, breathing = true, checkup = true, visit = true }

local function no(err, ...) return { ok = false, err = err or 'err.request', args = { ... } } end

local function severity(p)
    local s = 0
    for _, inj in ipairs(p.injuries) do s = math.max(s, inj.severity) end
    return s
end

local function priorityOf(p)
    local s = severity(p)
    return s >= 3 and 1 or s >= 2 and 2 or 3
end

local function sorted(dept)
    local q = queues[dept] or {}
    table.sort(q, function(a, b)
        if a.priority ~= b.priority then return a.priority < b.priority end
        return a.id < b.id
    end)
    return q
end

local function boardOf(dept)
    local called, waiting = {}, {}
    for _, t in ipairs(sorted(dept)) do
        if t.status == 'called' then called[#called + 1] = { no = t.no, room = t.room, at = t.calledAt }
        else waiting[#waiting + 1] = { no = t.no, priority = t.priority } end
    end
    table.sort(called, function(a, b) return a.at > b.at end)
    local d = EMS.Dept.Get(dept)
    return { name = d and d.label or '', called = called, waiting = waiting, medics = #EMS.Medics() }
end

local function changed(dept)
    TriggerClientEvent('ems:board', -1, dept, boardOf(dept))
    for _, m in ipairs(EMS.Medics()) do TriggerClientEvent('ems:queue:changed', m, dept) end
end

lib.callback.register('ems:board', function(_, dept) return boardOf(tonumber(dept)) end)

local function ticketOf(src)
    for dept, q in pairs(queues) do for i, t in ipairs(q) do if t.src == src then return t, dept, i end end end
end

local function close(t, dept, outcome)
    for i, x in ipairs(queues[dept] or {}) do if x == t then table.remove(queues[dept], i) break end end
    MySQL.update('UPDATE ems_checkins SET outcome = ? WHERE id = ?', { outcome, t.row or 0 })
    changed(dept)
end

lib.callback.register('ems:checkin:info', function(src, pointId)
    local pt = EMS.Points.Check(src, pointId, 'checkin', 4.0)
    local p = P.OfSource(src)
    if not pt or not p then return no('err.too_far') end
    local t = ticketOf(src)
    return { ok = true, medics = #EMS.Medics(), waiting = #(queues[pt.department] or {}), fee = cfg.fee, dept = EMS.Dept.Get(pt.department).label,
        ticket = t and { no = t.no, priority = t.priority, status = t.status } or nil, injuries = p.injuries, priority = priorityOf(p),
        ai = cfg.aiWhenAlone and #EMS.Medics() == 0 }
end)

local function freeBed(dept)
    for _, pt in pairs(EMS.Points.All()) do
        if pt.type == 'exam' and pt.department == dept then
            local taken = false
            for _, p in pairs(P.All()) do if p.on and p.on.point == pt.id then taken = true end end
            if not taken then return pt end
        end
    end
end

-- nobody on duty: the desk treats the player for the fee
local function deskTreatment(src, p, pt)
    if not cfg.aiWhenAlone then return no('checkin.nobody') end
    if #p.injuries == 0 then return no('checkin.healthy') end
    if not Bridge.RemoveMoney(src, cfg.account, cfg.fee, 'ems-checkin') then return no('pharmacy.no_money') end
    local bed = freeBed(pt.department)
    if bed then P.SetPlace(p, { kind = 'point', type = 'exam', point = bed.id, held = true }) end
    SetTimeout(cfg.aiSeconds * 1000, function()
        if P.Get(p.id) ~= p then return end
        if p.on and p.on.held then P.SetPlace(p, nil) end
        if p.state ~= C.DEAD then P.Heal(p) EMS.Notify(src, 'checkin.treated', 'success') end
    end)
    return { ok = true, ai = cfg.aiSeconds, bed = bed ~= nil }
end

lib.callback.register('ems:checkin:take', function(src, pointId, reason)
    local pt = EMS.Points.Check(src, pointId, 'checkin', 4.0)
    local p = P.OfSource(src)
    if not pt or not p or not REASONS[reason] then return no('err.too_far') end
    if p.state ~= C.HEALTHY then return no('err.you_are_down') end
    if ticketOf(src) then return no('checkin.has_ticket') end
    if last[src] and os.time() - last[src] < cfg.cooldown then return no('checkin.wait') end
    if #EMS.Medics() == 0 and cfg.aiWhenAlone then
        local res = deskTreatment(src, p, pt)
        if res.ok then last[src] = os.time() end
        return res
    end
    last[src] = os.time()
    local dept = pt.department
    number[dept] = (number[dept] or 0) % 999 + 1
    nextId = nextId + 1
    local t = { id = nextId, no = ('%s-%03d'):format(cfg.prefix, number[dept]), src = src, name = Bridge.GetName(src), reason = reason,
        priority = priorityOf(p), status = 'waiting', at = os.time() }
    queues[dept] = queues[dept] or {}
    table.insert(queues[dept], t)
    t.row = MySQL.insert.await('INSERT INTO ems_checkins (department, ticket, identifier, priority) VALUES (?, ?, ?, ?)',
        { dept, t.no, Bridge.GetIdentifier(src), cfg.priority[t.priority] })
    changed(dept)
    for _, m in ipairs(EMS.Medics()) do EMS.Notify(m, 'queue.new', 'info', t.no, EMS.L('priority.' .. cfg.priority[t.priority])) end
    local ahead = 0
    for _, x in ipairs(sorted(dept)) do if x == t then break end if x.status == 'waiting' then ahead = ahead + 1 end end
    return { ok = true, ticket = { no = t.no, priority = t.priority, ahead = ahead, dept = EMS.Dept.Get(dept).label, reason = reason, time = os.date('%H:%M'), date = os.date('%d.%m.%Y') } }
end)

lib.callback.register('ems:queue:list', function(src)
    if not EMS.Can(src, 'queue') then return no('err.not_allowed') end
    local list, own = {}, EMS.Dept.Of(src)
    for dept in pairs(queues) do
        if not own or own.id == dept or Bridge.IsAdmin(src) then
            for _, t in ipairs(sorted(dept)) do
                local p = P.OfSource(t.src)
                list[#list + 1] = { id = t.id, no = t.no, name = t.name, reason = t.reason, priority = t.priority, status = t.status,
                    wait = os.time() - t.at, injuries = p and #p.injuries or 0, medic = t.medic }
            end
        end
    end
    return { ok = true, list = list, beds = (function()
        local n, free = 0, 0
        for _, pt in pairs(EMS.Points.All()) do
            if pt.type == 'exam' then
                n, free = n + 1, free + 1
                for _, p in pairs(P.All()) do if p.on and p.on.point == pt.id then free = free - 1 break end end
            end
        end
        return { total = n, free = free }
    end)() }
end)

lib.callback.register('ems:queue:action', function(src, id, action, room)
    if not EMS.Can(src, 'queue') then return no('err.not_allowed') end
    for dept, q in pairs(queues) do
        for _, t in ipairs(q) do
            if t.id == tonumber(id) then
                if action == 'call' then
                    t.status, t.calledAt, t.medic = 'called', os.time(), Bridge.GetName(src)
                    t.room = U.num(room, 1, 20) and math.floor(room) or 1
                    EMS.Notify(t.src, 'queue.your_turn', 'success', t.no, t.room)
                    changed(dept)
                elseif action == 'done' then close(t, dept, 'treated')
                elseif action == 'noshow' then close(t, dept, 'noshow') end
                return { ok = true }
            end
        end
    end
    return no()
end)

AddEventHandler('playerDropped', function()
    local t, dept = ticketOf(source)
    if t then close(t, dept, 'left') end
end)

CreateThread(function()
    while true do
        Wait(15000)
        local now = os.time()
        for dept, q in pairs(queues) do
            for i = #q, 1, -1 do
                local t = q[i]
                if now - t.at > cfg.expire then close(t, dept, 'expired')
                elseif t.status == 'called' and now - t.calledAt > cfg.noShow then t.status, t.calledAt = 'waiting', nil changed(dept) end
            end
        end
    end
end)
