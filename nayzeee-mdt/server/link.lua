-- nayzeee-police link. When that script runs, both work as one: calls, units, duty, warrants, charges, jail, evidence and mugshots.
-- Nothing here does anything on its own; nayzeee-police calls these exports. Without it the MDT works as always.
local PD = 'nayzeee-police'
local mute = 0            -- > 0 while a change comes from nayzeee-police, so it is not sent straight back
local function emit(kind, ...) if mute == 0 and Started(PD) then TriggerEvent('nayzeee-mdt:link', kind, ...) end end
local function quiet(fn, ...)          -- fn must not wait for the database
    mute = mute + 1
    local ok, err = pcall(fn, ...)
    mute = mute - 1
    if not ok then print('^1[nayzeee-mdt] link: ' .. tostring(err) .. '^7') end
end

-- ═══════════════════════════════════════════════════════════
--  MDT -> nayzeee-police
-- ═══════════════════════════════════════════════════════════
local create, close, attach, detach = Dispatch.Create, Dispatch.Close, Dispatch.Attach, Dispatch.Detach

function Dispatch.Create(o)
    local id = create(o)
    local c = id and Dispatch.calls[id]
    if c and o.source ~= PD then emit('call:new', Dispatch.Public(c)) end
    return id
end
function Dispatch.Close(id, by)
    local ok = close(id, by)
    if ok then emit('call:close', id, by) end
    return ok
end
function Dispatch.Attach(c, s, status)
    attach(c, s, status)
    emit('unit', s.src, c.id, status)
end
function Dispatch.Detach(s)
    local had = s.call
    detach(s)
    if had then emit('unit', s.src, nil, 'available') end
end

local function after(name, fn)          -- run something once a request went through
    local a = Actions[name]
    if not a then return end
    local run = a.fn
    a.fn = function(me, d, remote)
        local res = run(me, d, remote)
        if not (type(res) == 'table' and res.__error) then fn(me, d) end
        return res
    end
end
after('dispatch:status', function(me) emit('unit', me.src, me.call, me.status) end)
after('dispatch:note', function(me, d) emit('note', Int(d.id), me.name, Str(d.text, 240)) end)
after('staff:update', function(_, d) emit('callsign', Str(d.id, 80), Str(d.callsign, 12):upper()) end)

-- nayzeee-police decides where officers may clock in
local setDuty = Actions['duty:set'].fn
Actions['duty:set'].fn = function(me, d, remote)
    if me.service == 'police' and Started(PD) then
        local ok, res = pcall(function() return exports[PD]:RequestDuty(me.src, d.on == true) end)
        if ok and type(res) == 'table' and res.officer then
            if not res.ok then return Fail(res.error or 'Clock in at your station first.') end
            return { onDuty = d.on == true }
        end
    end
    return setDuty(me, d, remote)
end

-- ═══════════════════════════════════════════════════════════
--  nayzeee-police -> MDT
-- ═══════════════════════════════════════════════════════════
exports('LinkReady', function() return DB.ready == true end)
exports('LinkJobs', function()
    local out = {}
    for job, d in pairs(Config.Departments) do out[job] = d.service end
    return out
end)

-- calls it made before a restart are sent again, so drop the old copies. Returns the MDT's own open calls.
exports('LinkReset', function()
    local own = {}
    for id, c in pairs(Dispatch.calls) do
        if c.source == PD then quiet(Dispatch.Close, id, 'Dispatch') elseif c.service ~= 'ems' then own[#own + 1] = Dispatch.Public(c) end
    end
    return own
end)

exports('LinkCall', function(o) o.source = PD return Dispatch.Create(o) end)

-- bring a call and its police units in line. units = { { src, status } }
exports('LinkSync', function(id, o, units)
    local c = Dispatch.calls[tonumber(id)]
    if not c then return false end
    quiet(function()
        local dirty = false
        for k, v in pairs({ title = Str(o.title, 90), message = Str(o.message, 400), code = Str(o.code, 12), street = Str(o.street, 80), priority = Int(o.priority or 2, 1, 3), x = tonumber(o.x), y = tonumber(o.y), z = tonumber(o.z) }) do
            if v ~= nil and c[k] ~= v then c[k] = v dirty = true end
        end
        c.touched = os.time()
        local want = {}
        for _, u in ipairs(units or {}) do
            local s = Staff[tonumber(u.src)]
            if s then
                want[s.id] = true
                local cur = c.units[s.id]
                if s.onDuty and (not cur or cur.status ~= u.status or s.call ~= c.id) then Dispatch.Attach(c, s, u.status) dirty = false end
            end
        end
        for uid in pairs(c.units) do
            local s = StaffById(uid)
            if s and s.service == 'police' and not want[uid] then
                Dispatch.Detach(s)
                s.status = 'available'
                TriggerClientEvent('nzm:status', s.src, s.status, nil)
                Push('units', nil, { service = 'police' })
            end
        end
        if dirty then
            MySQL.update('UPDATE nzm_calls SET data = ? WHERE id = ?', { json.encode(Dispatch.Public(c)), c.id })
            Push('call', Dispatch.Public(c), { service = c.service, everyone = true })
        end
    end)
    return true
end)

exports('LinkClose', function(id, by) quiet(Dispatch.Close, tonumber(id), Str(by, 60)) end)

exports('LinkStatus', function(src, status)
    local s = Staff[tonumber(src)]
    if not s or not s.onDuty or s.status == status then return end
    quiet(function()
        s.status = status
        local c = s.call and Dispatch.calls[s.call]
        if c and c.units[s.id] then c.units[s.id].status = status Push('call', Dispatch.Public(c), { service = c.service, everyone = true }) end
        TriggerClientEvent('nzm:status', s.src, status, c and Dispatch.Public(c) or nil)
        Push('units', nil, { service = s.service })
    end)
end)

-- duty and callsign as nayzeee-police has them. Returns the service, or nil when the MDT has no department for this job.
exports('LinkDuty', function(src, on, callsign)
    local s = DB.ready and Refresh(src)
    if not s then return nil end
    callsign = Str(callsign, 12):upper()
    if callsign ~= '' and callsign ~= s.callsign and not MySQL.scalar.await('SELECT id FROM nzm_staff WHERE callsign = ? AND id <> ?', { callsign, s.id }) then
        s.callsign = callsign
        MySQL.update('UPDATE nzm_staff SET callsign = ? WHERE id = ?', { callsign, s.id })
    end
    if s.service == 'police' then quiet(SetDuty, s, on == true, true) end
    return s.service
end)
exports('LinkService', function(src) local s = Staff[tonumber(src)] return s and s.service or nil end)

exports('LinkRadio', function(src, freq) return Services.SetFreq(tonumber(src), tonumber(freq) or 0) end)

-- ═══════════════════════════════════════════════════════════
--  RECORDS
-- ═══════════════════════════════════════════════════════════
-- plates: how the plate may be written, the first one with a hit wins
exports('LinkPlate', function(plates)
    for _, p in ipairs(plates or {}) do
        local flag = PlateFlag(Plate(p))
        if flag then return flag end
    end
end)

exports('LinkPerson', function(id)
    id = Str(id, 80)
    local out = {}
    for _, w in ipairs(MySQL.query.await('SELECT title FROM nzm_warrants WHERE identifier = ? AND status = "active" AND (expires = 0 OR expires > ?) ORDER BY id DESC LIMIT 4', { id, os.time() }) or {}) do out[#out + 1] = 'WANTED: ' .. w.title end
    local r = MySQL.single.await('SELECT wanted, tags FROM nzm_citizens WHERE id = ?', { id })
    if r and #out == 0 and (r.wanted == 1 or r.wanted == true) then out[1] = 'WANTED' end
    local wanted = #out > 0
    for _, t in ipairs(r and Decode(r.tags) or {}) do out[#out + 1] = t end
    return { wanted = wanted, flags = out }
end)

exports('LinkMugshot', function(id, name, data, by, byId)
    if type(data) ~= 'string' or #data > 1500000 or not data:match('^data:image/jpeg;base64,[%w+/=]+$') then return false end
    local pid = RandomId(16)
    MySQL.insert.await('INSERT INTO nzm_photos (id, data, service, author, author_id, street, created) VALUES (?, ?, "police", ?, ?, "Booking", ?)', { pid, data, Str(by, 80), Str(byId, 80), os.time() })
    MySQL.insert.await('INSERT INTO nzm_citizens (id, photo, updated) VALUES (?, ?, ?) ON DUPLICATE KEY UPDATE photo = VALUES(photo), updated = VALUES(updated)', { Str(id, 80), 'photo:' .. pid, os.time() })
    return true
end)

local TYPE = { casing = { 'ballist', 'firearm', 'weapon' }, blood = { 'biolog', 'dna', 'blood' }, bodycam = { 'digital', 'video', 'photo' } }
local function evidenceType(kind)
    for _, want in ipairs(TYPE[kind] or {}) do for _, t in ipairs(Config.Police.evidenceTypes) do if t:lower():find(want, 1, true) then return t end end end
    return Config.Police.evidenceTypes[#Config.Police.evidenceTypes]
end
exports('LinkEvidence', function(o)
    local locker = Config.Police.lockers[1]
    local id = MySQL.insert.await('INSERT INTO nzm_evidence (label, type, body, locker, photos, custody, officer, officer_id, created) VALUES (?, ?, ?, ?, "[]", ?, ?, ?, ?)',
        { Str(o.label, 120), evidenceType(o.kind), Str(o.body, 2000), locker, json.encode({ { by = Str(o.by, 80), text = 'Collected, logged into ' .. locker, at = os.time() } }), Str(o.by, 80), Str(o.byId, 80), os.time() })
    Push('refresh', 'evidence', { service = 'police' })
    return id
end)
exports('LinkEvidenceNote', function(id, by, text, body)
    local r = MySQL.single.await('SELECT custody, body FROM nzm_evidence WHERE id = ?', { tonumber(id) or 0 })
    if not r then return false end
    local log = Decode(r.custody)
    log[#log + 1] = { by = Str(by, 80), text = Str(text, 200), at = os.time() }
    MySQL.update.await('UPDATE nzm_evidence SET custody = ?, body = ? WHERE id = ?', { json.encode(log), Str((r.body or '') .. (body and ('\n' .. body) or ''), 2000), tonumber(id) })
    Push('refresh', 'evidence', { service = 'police' })
    return true
end)

-- somebody booked at the station instead of through the MDT
exports('LinkBooking', function(o)
    MySQL.insert.await('INSERT INTO nzm_convictions (identifier, name, kind, charges, fine, jail, note, payment, jailed, officer, officer_id, created) VALUES (?, ?, "jail", ?, 0, ?, "Booked at the station", "recorded", 1, ?, ?, ?)',
        { Str(o.id, 80), Str(o.name, 80), json.encode({ { id = 'booking', label = Str(o.charges, 200) ~= '' and Str(o.charges, 200) or 'Booked', count = 1, fine = 0, jail = Int(o.months, 0, 9999) } }), Int(o.months, 0, 9999), Str(o.by, 80), Str(o.byId, 80), os.time() })
    MySQL.update('UPDATE nzm_warrants SET status = "served", closed_by = ? WHERE identifier = ? AND status = "active"', { Str(o.by, 80), Str(o.id, 80) })
    Push('refresh', 'warrants', { service = 'police' })
end)

exports('LinkBoloAdd', function(plate, text, by, byId)
    plate = Plate(plate)
    local id = MySQL.insert.await('INSERT INTO nzm_bolos (kind, plate, title, body, tags, photos, officer, officer_id, created, expires) VALUES ("vehicle", ?, ?, ?, "[]", "[]", ?, ?, ?, ?)',
        { plate ~= '' and plate or nil, Str(text, 120) ~= '' and Str(text, 120) or 'Be on the lookout', Str(text, 2000), Str(by, 80), Str(byId, 80), os.time(), Config.Police.boloHours > 0 and os.time() + Config.Police.boloHours * 3600 or 0 })
    ALPR.Forget(plate)
    Push('refresh', 'bolos', { service = 'police' })
    return id
end)
exports('LinkBolos', function()
    return MySQL.query.await('SELECT id, plate, COALESCE(name, "") AS name, title, officer, created FROM nzm_bolos WHERE status = "active" AND (expires = 0 OR expires > ?) ORDER BY id DESC LIMIT 50', { os.time() }) or {}
end)
exports('LinkBoloClose', function(id)
    local plate = MySQL.scalar.await('SELECT plate FROM nzm_bolos WHERE id = ?', { tonumber(id) or 0 })
    MySQL.update.await('UPDATE nzm_bolos SET status = "resolved" WHERE id = ?', { tonumber(id) or 0 })
    ALPR.Forget(plate)
    Push('refresh', 'bolos', { service = 'police' })
end)

-- how many people each officer charged and how many reports they wrote
exports('LinkStats', function(since)
    local out = {}
    local function add(q, k)
        for _, r in ipairs(MySQL.query.await(q, { tonumber(since) or 0 }) or {}) do
            if r.id then out[r.id] = out[r.id] or { charges = 0, reports = 0 } out[r.id][k] = tonumber(r.n) or 0 end
        end
    end
    add('SELECT officer_id AS id, COUNT(*) AS n FROM nzm_convictions WHERE created >= ? GROUP BY officer_id', 'charges')
    add('SELECT author_id AS id, COUNT(*) AS n FROM nzm_reports WHERE created >= ? GROUP BY author_id', 'reports')
    return out
end)
