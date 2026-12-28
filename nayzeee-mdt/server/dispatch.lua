-- Calls, units, backup, panic and the API other scripts use.
Dispatch = { calls = {} }
local calls = Dispatch.calls
local TONES = {}
for _, s in ipairs(Config.Statuses) do TONES[s.id] = true end

local function public(c)
    local units = {}
    for id, u in pairs(c.units) do units[#units + 1] = { id = id, name = u.name, callsign = u.callsign, short = u.short, status = u.status } end
    table.sort(units, function(a, b) return a.name < b.name end)
    return {
        id = c.id, service = c.service, code = c.code, title = c.title, message = c.message, priority = c.priority, x = c.x, y = c.y, z = c.z, street = c.street,
        caller = c.caller, plate = c.plate, source = c.source, created = c.created, panic = c.panic, units = units, notes = c.notes, first = c.first, arrived = c.arrived, phone = c.phone, reports = c.reports, canReply = c.callerSrc ~= nil or nil
    }
end
Dispatch.Public = public

local function save(c)
    MySQL.update('UPDATE nzm_calls SET data = ? WHERE id = ?', { json.encode(public(c)), c.id })
end

local function changed(c)
    for _, u in pairs(c.units) do      -- for the response times
        c.first = c.first or os.time()
        if u.status == 'onscene' then c.arrived = c.arrived or os.time() end
    end
    save(c)
    Push('call', public(c), { service = c.service, everyone = true })
end

Dispatch.Changed = changed

local function sees(me, c) return c.service == 'all' or c.service == me.service end

-- ═══════════════════════════════════════════════════════════
--  CREATE / CLOSE
-- ═══════════════════════════════════════════════════════════
function Dispatch.Create(o)
    local x, y = tonumber(o.x), tonumber(o.y)
    if not x or not y or x ~= x or y ~= y then return nil end
    local c = {
        service = OneOf(o.service, { 'police', 'ems', 'all' }, 'police'), code = Str(o.code, 12), title = Str(o.title, 90), message = Str(o.message, 400),
        priority = Int(o.priority or 2, 1, 3), x = x + 0.0, y = y + 0.0, z = (tonumber(o.z) or 0) + 0.0, street = Str(o.street, 80), caller = Str(o.caller, 60),
        plate = o.plate and Plate(o.plate) or nil, source = Str(o.source or 'system', 24), created = os.time(), panic = o.panic == true or nil, units = {}, notes = {},
        phone = o.phone and Str(o.phone, 20) or nil, key = o.key and Str(o.key, 60) or nil
    }
    if c.title == '' then c.title = 'Dispatch call' end
    c.touched = c.created
    c.id = MySQL.insert.await('INSERT INTO nzm_calls (service, data, created) VALUES (?, ?, ?)', { c.service, '{}', c.created })
    if not c.id then return nil end
    calls[c.id] = c
    save(c)
    Push('call:new', public(c), { service = c.service, everyone = true })
    if c.street == '' then
        -- the server cannot read street names, any player's game can
        local helper = next(Staff) or tonumber(GetPlayers()[1])
        if helper then c.helper = helper TriggerClientEvent('nzm:street', helper, c.id, c.x, c.y, c.z) end
    end
    return c.id
end

RegisterNetEvent('nzm:street', function(id, street)
    local c = calls[tonumber(id) or 0]
    if not c or c.helper ~= source then return end
    c.helper, c.street = nil, Str(street, 80)
    changed(c)
end)

function Dispatch.Close(id, by)
    local c = calls[id]
    if not c then return false end
    calls[id] = nil
    for uid in pairs(c.units) do
        local s = StaffById(uid)
        if s and s.call == id then s.call = nil s.status = 'available' TriggerClientEvent('nzm:status', s.src, s.status, nil) end
    end
    MySQL.update('UPDATE nzm_calls SET status = ?, closed = ? WHERE id = ?', { 'closed', os.time(), id })
    Push('call:close', { id = id, by = by }, { service = c.service, everyone = true })
    Push('units', nil, { service = c.service })
    return true
end

function Dispatch.Attach(c, s, status)
    if s.call and s.call ~= c.id then Dispatch.Detach(s) end
    c.units[s.id] = { name = s.name, callsign = s.callsign, short = s.short, status = status }
    c.touched = os.time()
    s.call, s.status = c.id, status
    TriggerClientEvent('nzm:status', s.src, status, public(c))
    changed(c)
    Push('units', nil, { service = s.service })
end

function Dispatch.Detach(s)
    local c = s.call and calls[s.call]
    s.call = nil
    if c and c.units[s.id] then c.units[s.id] = nil changed(c) end
end

function Dispatch.DropUnit(s)
    Dispatch.Detach(s)
    s.status = 'available'
end

-- ═══════════════════════════════════════════════════════════
--  REQUESTS
-- ═══════════════════════════════════════════════════════════
function Dispatch.List(me)
    local out = {}
    for _, c in pairs(calls) do if sees(me, c) then out[#out + 1] = public(c) end end
    table.sort(out, function(a, b) return a.id > b.id end)
    return out
end

Action('dispatch:board', 'dispatch.view', function(me)
    return { calls = Dispatch.List(me), units = Units(me.service, true), others = Units(me.service == 'police' and 'ems' or 'police', true) }
end)

Action('dispatch:units', 'dispatch.view', function(me) return Units(me.service, true) end)

Action('dispatch:history', 'dispatch.view', function(me)
    local out = {}
    for _, r in ipairs(MySQL.query.await('SELECT data, closed FROM nzm_calls WHERE status = "closed" AND service IN (?, "all") ORDER BY id DESC LIMIT 60', { me.service }) or {}) do
        local c = Decode(r.data)
        c.closed = r.closed
        out[#out + 1] = c
    end
    return out
end)

Action('dispatch:create', 'dispatch.create', function(me, d)
    if Cooldown('call:' .. me.id, 3) then return Fail('Wait a moment before the next call.') end
    local x, y, z = tonumber(d.x), tonumber(d.y), 0
    if not x then
        local pos = GetEntityCoords(GetPlayerPed(me.src))
        x, y, z = pos.x, pos.y, pos.z
    end
    if Str(d.title, 90) == '' then return Fail('Give the call a title.') end
    local id = Dispatch.Create({
        service = OneOf(d.service, { 'police', 'ems', 'all' }, me.service), code = d.code, title = d.title, message = d.message, priority = d.priority,
        x = x, y = y, z = z, caller = me.name, source = 'mdt'
    })
    Log(me, 'Call created', '#' .. tostring(id) .. ' ' .. Str(d.title, 90))
    return { id = id }
end)

local function callFor(me, d)
    local c = calls[Int(d.id)]
    if c and sees(me, c) then return c end
end

Action('dispatch:respond', 'dispatch.view', function(me, d)
    local c = callFor(me, d)
    if not c then return Fail('That call is closed.') end
    if not me.onDuty then return Fail('Go on duty first.') end
    Dispatch.Attach(c, me, 'enroute')
end)

Action('dispatch:leave', 'dispatch.view', function(me)
    Dispatch.Detach(me)
    me.status = 'available'
    TriggerClientEvent('nzm:status', me.src, me.status, nil)
    Push('units', nil, { service = me.service })
end)

Action('dispatch:assign', 'dispatch.assign', function(me, d)
    local c, s = callFor(me, d), StaffById(Str(d.unit, 80))
    if not c then return Fail('That call is closed.') end
    if not s or not s.onDuty or s.service ~= me.service then return Fail('That unit is not on duty.') end
    if c.units[s.id] then
        Dispatch.Detach(s)
        s.status = 'available'
        TriggerClientEvent('nzm:status', s.src, s.status, nil)
        Push('units', nil, { service = s.service })
        return
    end
    Dispatch.Attach(c, s, 'enroute')
    if s ~= me then Notify(s.src, 'info', 'Assigned by dispatch', ('%s, %s'):format(c.title, c.street ~= '' and c.street or 'see map')) end
end)

Action('dispatch:close', 'dispatch.close', function(me, d)
    local c = callFor(me, d)
    if not c then return Fail('That call is already closed.') end
    Dispatch.Close(c.id, me.name)
    Log(me, 'Call closed', '#' .. c.id .. ' ' .. c.title)
end)

Action('dispatch:note', 'dispatch.view', function(me, d)
    local c, text = callFor(me, d), Str(d.text, 240)
    if not c then return Fail('That call is closed.') end
    if text == '' then return Fail('Write a note first.') end
    if #c.notes >= 30 then table.remove(c.notes, 1) end
    c.notes[#c.notes + 1] = { by = me.name, text = text, at = os.time() }
    c.touched = os.time()
    changed(c)
end)

-- text back to the person who called 911
Action('dispatch:reply', 'dispatch.view', function(me, d)
    local c, text = callFor(me, d), Str(d.text, 240)
    if not c then return Fail('That call is closed.') end
    if not c.callerSrc or not GetPlayerName(c.callerSrc) then return Fail('The caller cannot be reached.') end
    if text == '' then return Fail('Write a message first.') end
    if Cooldown('reply:' .. me.id, 2) then return Fail('Wait a moment.') end
    Notify(c.callerSrc, 'info', me.service == 'ems' and 'Ambulance dispatch' or 'Police dispatch', text)
    Notice.Reply(c, me.service, text)
    if #c.notes >= 30 then table.remove(c.notes, 1) end
    c.notes[#c.notes + 1] = { by = me.name .. ' to caller', text = text, at = os.time() }
    changed(c)
end)

Action('dispatch:status', 'dispatch.view', function(me, d)
    if not TONES[d.status] then return Fail('Unknown status.') end
    if not me.onDuty then return Fail('Go on duty first.') end
    me.status = d.status
    local c = me.call and calls[me.call]
    if c and (d.status == 'available' or d.status == 'unavailable') then Dispatch.Detach(me)
    elseif c then c.units[me.id].status = d.status changed(c) end
    TriggerClientEvent('nzm:status', me.src, me.status, me.call and calls[me.call] and public(calls[me.call]) or nil)
    Push('units', nil, { service = me.service })
end)

-- an open call for this service close to a spot, not older than so many seconds
function Dispatch.Near(service, pos, range, age, key)
    for _, c in pairs(calls) do
        if (c.service == service or c.service == 'all') and os.time() - c.created <= age and (not key or c.key == key or c.title == key) and #(vector2(pos.x, pos.y) - vector2(c.x, c.y)) <= range then return c end
    end
end

local function selfCall(me, o)
    local pos = GetEntityCoords(GetPlayerPed(me.src))
    o.x, o.y, o.z, o.caller, o.source = pos.x, pos.y, pos.z, me.name, o.source
    return Dispatch.Create(o)
end

Action('dispatch:backup', 'dispatch.view', function(me, d)
    if not me.onDuty then return Fail('Go on duty first.') end
    if Cooldown('backup:' .. me.id, Config.Dispatch.backupCooldown) then return Fail('Backup is already on the way out. Wait a few seconds.') end
    local code = Int(d.code or 2, 1, 3)
    return { id = selfCall(me, {
        service = me.service, code = 'Code ' .. code, title = ('%s needs backup'):format(Tag(me)), message = Str(d.note, 240), priority = code == 3 and 1 or 2, source = 'backup'
    }) }
end, { inGame = true })

local function panic(me)
    if not me.onDuty then return Fail('Go on duty first.') end
    if Cooldown('panic:' .. me.id, 20) then return Fail('Panic is already active.') end
    local id = selfCall(me, { service = 'all', code = '10-99', title = ('PANIC: %s %s'):format(Tag(me), me.name), message = 'All units respond.', priority = 1, panic = true, source = 'panic' })
    Log(me, 'Panic button', '#' .. tostring(id))
    return { id = id }
end
Action('dispatch:panic', 'dispatch.view', panic, { inGame = true })

-- ═══════════════════════════════════════════════════════════
--  UNIT POSITIONS, ARRIVALS, OLD CALLS
-- ═══════════════════════════════════════════════════════════
CreateThread(function()
    while not DB.ready do Wait(500) end
    -- calls that were open when the server stopped
    for _, r in ipairs(MySQL.query.await('SELECT id, data FROM nzm_calls WHERE status = "active" AND created > ?', { os.time() - Config.Dispatch.autoClose * 60 }) or {}) do
        local c = Decode(r.data)
        if c.x and c.title then
            c.id, c.units, c.notes, c.touched = r.id, {}, c.notes or {}, os.time()
            calls[r.id] = c
        end
    end
    MySQL.update('UPDATE nzm_calls SET status = "closed", closed = ? WHERE status = "active" AND created <= ?', { os.time(), os.time() - Config.Dispatch.autoClose * 60 })

    while true do
        Wait(Config.Dispatch.unitRefresh * 1000)
        local byService, any = { police = {}, ems = {} }, false
        for src, s in pairs(Staff) do
            local ped = s.onDuty and GetPlayerPed(src) or 0
            if ped ~= 0 then
                local pos = GetEntityCoords(ped)
                s.x, s.y, s.h, s.inVeh = math.floor(pos.x * 10) / 10, math.floor(pos.y * 10) / 10, math.floor(GetEntityHeading(ped)), GetVehiclePedIsIn(ped, false) ~= 0
                any = true
                local list = byService[s.service]
                list[#list + 1] = { id = s.id, src = src, x = s.x, y = s.y, h = s.h, z = math.floor(pos.z), tag = Tag(s), name = s.name, status = s.status, blip = s.blip }
                local c = s.call and calls[s.call]
                if c and s.status == 'enroute' and #(vector2(pos.x, pos.y) - vector2(c.x, c.y)) <= Config.Dispatch.onSceneRange then
                    s.status = 'onscene'
                    c.units[s.id].status, c.touched = 'onscene', os.time()
                    TriggerClientEvent('nzm:status', src, 'onscene', public(c))
                    changed(c)
                    Push('units', nil, { service = s.service })
                end
            end
        end
        if any then
            for service, list in pairs(byService) do
                if #list > 0 then Push('pos', list, { service = service, everyone = Config.Dispatch.unitBlips }) end
            end
        end
        local limit = os.time() - Config.Dispatch.autoClose * 60
        for id, c in pairs(calls) do
            if c.touched < limit and not next(c.units) then Dispatch.Close(id, 'Dispatch') end
        end
    end
end)

-- ═══════════════════════════════════════════════════════════
--  CIVILIAN COMMANDS
-- ═══════════════════════════════════════════════════════════
for name, c in pairs(Config.Dispatch.commands or {}) do
    RegisterCommand(name, function(src, args)
        if src == 0 or not DB.ready then return end
        local text = Str(table.concat(args, ' '), 240)
        if text == '' then return Notify(src, 'warning', c.title, ('Write what happened: /%s your message'):format(name)) end
        if Cooldown('civ:' .. src, Config.Dispatch.commandCooldown) then return Notify(src, 'warning', c.title, 'You just called. Wait a moment.') end
        local p, pos = Bridge.Player(src), GetEntityCoords(GetPlayerPed(src))
        local id = Dispatch.Create({ service = c.service, code = c.code, title = c.title, message = text, priority = c.priority, x = pos.x, y = pos.y, z = pos.z, caller = p and p.name, source = '911' })
        if id and Dispatch.calls[id] then Dispatch.calls[id].callerSrc = src Dispatch.Changed(Dispatch.calls[id]) end
        Notify(src, 'success', c.title, 'Your call has been sent. Help is on the way.')
    end, false)
end

RegisterCommand(Config.Dispatch.panicCommand, function(src)
    if src == 0 or not DB.ready then return end
    local me = Refresh(src)
    if not me then return end
    local res = panic(me)
    if res.__error then Notify(src, 'warning', 'Panic button', res.__error) end
end, false)

-- ═══════════════════════════════════════════════════════════
--  OTHER SCRIPTS
-- ═══════════════════════════════════════════════════════════
local function serviceFor(jobs)
    if type(jobs) == 'string' then jobs = { jobs } end
    local police, ems
    for _, j in ipairs(jobs or {}) do
        local d = Config.Departments[j]
        if d and d.service == 'ems' then ems = true elseif d then police = true end
    end
    return police and ems and 'all' or ems and 'ems' or 'police'
end

local PRIO = { high = 1, critical = 1, medium = 2, low = 3 }
local function fromExternal(o, source)
    if type(o) ~= 'table' then return nil end
    local pos = o.coords or o.position or o
    if type(pos) ~= 'table' and type(pos) ~= 'vector3' and type(pos) ~= 'vector2' then return nil end
    return Dispatch.Create({
        service = o.service or serviceFor(o.departments or o.jobs or o.job_table or o.job), code = o.code or o.tencode, title = o.title or o.message or o.label,
        message = o.message or o.description, priority = PRIO[o.priority] or tonumber(o.priority), x = pos.x, y = pos.y, z = type(pos) ~= 'vector2' and pos.z or 0,
        street = o.street or (type(o.location) == 'string' and o.location or nil), caller = o.caller, plate = o.plate, source = source
    })
end

-- an alert from another script. The same thing reported again nearby counts up on the open call instead of making a new one.
function Alerts.In(o)
    if type(o) ~= 'table' or not DB.ready then return nil end
    local service = o.service or Alerts.Service(o.jobs)
    if not service then return nil end                       -- meant for a job without a department here
    local pos = o.coords
    if (type(pos) ~= 'table' and type(pos) ~= 'vector3' and type(pos) ~= 'vector2') or not tonumber(pos.x) or not tonumber(pos.y) then return nil end
    local title = Str(o.title, 90)
    local same = Dispatch.Near(service, pos, 80.0, 90, o.key or title)
    if same and same.source == 'external' then
        same.reports, same.touched = (same.reports or 1) + 1, os.time()
        changed(same)
        return same.id
    end
    return Dispatch.Create({
        service = service, code = o.code, title = title, message = o.message, priority = PRIO[o.priority] or tonumber(o.priority), x = pos.x, y = pos.y, z = type(pos) ~= 'vector2' and pos.z or 0,
        street = o.street, plate = o.plate, caller = o.caller, source = 'external', key = o.key
    })
end

-- exports['nayzeee-mdt']:CreateCall({ service = 'police'|'ems'|'all', title, message, code, priority = 1..3, coords, street, plate }) -> id
-- Works from any thread; the id is only returned when the caller can wait for the database.
local function createCall(o) return fromExternal(o, 'export') end
exports('CreateCall', createCall)
exports('CreateDispatch', createCall)          -- same fields as wasabi_mdt
exports('CloseCall', function(id) return Dispatch.Close(tonumber(id), 'Dispatch') end)
exports('GetCalls', function(service)
    local out = {}
    for _, c in pairs(calls) do if not service or c.service == service or c.service == 'all' then out[#out + 1] = public(c) end end
    return out
end)
exports('GetUnits', function(service) return Units(service, true) end)
exports('OnDutyCount', function(service) return #Units(service, true) end)
exports('IsOfficer', function(src) local s = Staff[tonumber(src)] return s ~= nil and s.service == 'police' end)
exports('IsMedic', function(src) local s = Staff[tonumber(src)] return s ~= nil and s.service == 'ems' end)
exports('IsOnDuty', function(src) local s = Staff[tonumber(src)] return s ~= nil and s.onDuty end)

-- server-to-server only (not a net event)
AddEventHandler('wasabi_mdt:createExternalDispatch', function(o)
    if source ~= '' and tonumber(source) then return end
    CreateThread(function() fromExternal(o, 'external') end)
end)

-- a player's game may send four alerts in twenty seconds
local sent = {}
local function tooMany(src)
    local now, r = os.time(), sent[src]
    if not r or now - r.at >= 20 then r = { at = now, n = 0 } sent[src] = r end
    r.n = r.n + 1
    return r.n > 4
end
AddEventHandler('playerDropped', function() sent[source] = nil end)

local listen = { ['nzm:alert'] = true }
for event, on in pairs(Config.Dispatch.listen or {}) do listen[event] = on end
for event, on in pairs(listen) do
    if on then
        RegisterNetEvent(event, function(o)
            local src = tonumber(source)
            if type(o) ~= 'table' or not DB.ready then return end
            if event == 'cd_dispatch:AddNotification' and Started('nayzeee-police') then return end   -- it hears the same event and sends the call here
            if src and src > 0 and tooMany(src) then return end
            local convert = Alerts.Convert[event]
            if not convert then return fromExternal(o, 'external') end
            local ok, alert = pcall(convert, o)
            if ok then Alerts.In(alert) end
        end)
    end
end
