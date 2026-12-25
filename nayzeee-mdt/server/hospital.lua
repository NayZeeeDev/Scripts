-- Bed board, waiting room and incoming transports. Shared by every medic.
local byId = {}
for _, h in ipairs(Config.EMS.hospitals) do byId[h.id] = h end

local function tickets(h)
    if not h.ambulanceId or not Started('nayzeee-ambulance') then return {} end
    local ok, rows = pcall(MySQL.query.await, 'SELECT prefix, number, name, triage, issued FROM nza_tickets WHERE hospital = ? AND status = "waiting" AND day = ? ORDER BY triage, issued LIMIT 20',
        { h.ambulanceId, os.date('%Y-%m-%d') })
    return ok and rows or {}
end

Action('hospital:board', { ems = 'hospital.view' }, function()
    local beds, queue = {}, {}
    for _, b in ipairs(MySQL.query.await('SELECT * FROM nzm_beds') or {}) do beds[b.hospital .. ':' .. b.bed] = b end
    for _, q in ipairs(MySQL.query.await('SELECT * FROM nzm_queue WHERE status = "waiting" ORDER BY id') or {}) do
        queue[q.hospital] = queue[q.hospital] or {}
        table.insert(queue[q.hospital], q)
    end
    local out, team = {}, Units('ems', true)
    for _, h in ipairs(Config.EMS.hospitals) do
        local item = { id = h.id, label = h.label, sub = h.sub, x = h.coords.x, y = h.coords.y, beds = {}, waiting = {}, incoming = {}, tickets = tickets(h) }
        for i = 1, h.beds do
            local b = beds[h.id .. ':' .. i] or {}
            item.beds[i] = { bed = i, status = b.status or 'available', name = b.name, identifier = b.identifier, medic = b.medic, updated = b.updated }
        end
        for _, q in ipairs(queue[h.id] or {}) do table.insert(q.kind == 'incoming' and item.incoming or item.waiting, q) end
        out[#out + 1] = item
    end
    return { hospitals = out, medics = #team, team = team }
end)

local function changed() Push('refresh', 'hospital', { service = 'ems' }) end

Action('hospital:bed', { ems = 'hospital.manage' }, function(me, d)
    local h, bed = byId[d.hospital], Int(d.bed)
    if not h or bed < 1 or bed > h.beds then return Fail('That bed does not exist.') end
    local status = OneOf(d.status, { 'available', 'occupied', 'reserved' }, 'available')
    local name, id = nil, nil
    if status ~= 'available' then
        local p = d.identifier and Bridge.Person(Str(d.identifier, 80))
        name, id = p and p.name or Str(d.name, 80), p and p.id
        if status == 'occupied' and name == '' then return Fail('Who is in this bed?') end
    end
    MySQL.query.await([[INSERT INTO nzm_beds (hospital, bed, status, identifier, name, medic, updated) VALUES (?, ?, ?, ?, ?, ?, ?)
        ON DUPLICATE KEY UPDATE status = VALUES(status), identifier = VALUES(identifier), name = VALUES(name), medic = VALUES(medic), updated = VALUES(updated)]],
        { h.id, bed, status, id, name, me.name, os.time() })
    if d.queue then MySQL.update.await('UPDATE nzm_queue SET status = "done" WHERE id = ?', { Int(d.queue) }) end
    Log(me, 'Bed ' .. status, ('%s bed %d%s'):format(h.label, bed, name and name ~= '' and (': ' .. name) or ''), id)
    changed()
end)

Action('hospital:queue', { ems = 'hospital.manage' }, function(me, d)
    local h = byId[d.hospital]
    if not h then return Fail('That hospital does not exist.') end
    local p = d.identifier and Bridge.Person(Str(d.identifier, 80))
    local name = p and p.name or Str(d.name, 80)
    if name == '' then return Fail('Add a name or a short description.') end
    local incoming = d.kind == 'incoming'
    local number = 0
    if not incoming then number = (MySQL.scalar.await('SELECT number FROM nzm_queue WHERE hospital = ? AND kind = "waiting" ORDER BY id DESC LIMIT 1', { h.id }) or 0) % 99 + 1 end
    MySQL.insert.await('INSERT INTO nzm_queue (hospital, kind, number, name, identifier, note, eta, created) VALUES (?, ?, ?, ?, ?, ?, ?, ?)',
        { h.id, incoming and 'incoming' or 'waiting', number, name, p and p.id, Str(d.note, 120), incoming and os.time() + Int(d.eta or 5, 1, 60) * 60 or 0, os.time() })
    if incoming then Push('toast', { kind = 'info', title = h.label, message = 'Incoming: ' .. name }, { service = 'ems', everyone = true }) end
    Log(me, incoming and 'Transport announced' or 'Added to waiting room', h.label .. ': ' .. name, p and p.id)
    changed()
end)

Action('hospital:done', { ems = 'hospital.manage' }, function(_, d)
    MySQL.update.await('UPDATE nzm_queue SET status = "done" WHERE id = ?', { Int(d.id) })
    changed()
end)
