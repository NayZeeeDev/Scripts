-- Mass casualty scenes: every patient gets a tag and a colour, the whole crew sees the same board.
local COLOURS = { 'red', 'yellow', 'green', 'black' }
local function changed() Push('refresh', 'triage', { service = 'ems' }) end
local function open(id) return MySQL.single.await('SELECT * FROM nzm_incidents WHERE id = ? AND status = "open"', { Int(id) }) end

Action('triage:board', { ems = 'triage.use' }, function(_, d)
    local list = MySQL.query.await('SELECT i.*, (SELECT COUNT(*) FROM nzm_triage t WHERE t.incident = i.id) AS patients FROM nzm_incidents i ORDER BY (i.status = "open") DESC, i.id DESC LIMIT 20') or {}
    local id = Int(d.id)
    if id == 0 and list[1] and list[1].status == 'open' then id = list[1].id end
    return { incidents = list, id = id, patients = id > 0 and MySQL.query.await('SELECT * FROM nzm_triage WHERE incident = ? ORDER BY tag', { id }) or {} }
end)
Action('triage:open', { ems = 'triage.use' }, function(me, d)
    local title = Str(d.title, 120)
    if title == '' then return Fail('Name the scene.') end
    if Cooldown('mci:' .. me.id, 5) then return Fail('Wait a moment.') end
    local pos = GetEntityCoords(GetPlayerPed(me.src))
    local id = MySQL.insert.await('INSERT INTO nzm_incidents (title, x, y, street, author, created) VALUES (?, ?, ?, ?, ?, ?)', { title, pos.x, pos.y, Str(d.street, 80), me.name, os.time() })
    Log(me, 'Mass casualty scene', title)
    Push('toast', { kind = 'warning', title = 'Mass casualty scene', message = title .. (Str(d.street, 80) ~= '' and '. ' .. Str(d.street, 80) or '') }, { service = 'ems', everyone = true })
    changed()
    return { id = id }
end)
Action('triage:add', { ems = 'triage.use' }, function(me, d)
    local i = open(d.incident)
    if not i then return Fail('That scene is closed.') end
    local p = d.identifier and Bridge.Person(Str(d.identifier, 80))
    local now = os.time()
    local tag = (MySQL.scalar.await('SELECT MAX(tag) FROM nzm_triage WHERE incident = ?', { i.id }) or 0) + 1
    if tag > 60 then return Fail('This scene is full.') end
    MySQL.insert.await('INSERT INTO nzm_triage (incident, tag, colour, name, identifier, note, place, medic, created, updated) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)',
        { i.id, tag, OneOf(d.colour, COLOURS, 'yellow'), p and p.name or Str(d.name, 80), p and p.id, Str(d.note, 200), Str(d.place, 80), me.name, now, now })
    changed()
    return { tag = tag }
end)
Action('triage:move', { ems = 'triage.use' }, function(me, d)
    if not Has(COLOURS, d.colour) then return Fail('Unknown colour.') end
    if MySQL.update.await('UPDATE nzm_triage SET colour = ?, medic = ?, updated = ? WHERE id = ? AND status = "scene"', { d.colour, me.name, os.time(), Int(d.id) }) == 0 then return Fail('That patient has left the scene.') end
    changed()
end)
Action('triage:send', { ems = 'triage.use' }, function(me, d)
    local t, h = MySQL.single.await('SELECT * FROM nzm_triage WHERE id = ?', { Int(d.id) }), nil
    for _, x in ipairs(Config.EMS.hospitals) do if x.id == d.hospital then h = x end end
    if not t or t.status ~= 'scene' then return Fail('That patient has left the scene.') end
    if not h then return Fail('Pick a hospital.') end
    MySQL.update.await('UPDATE nzm_triage SET status = "sent", hospital = ?, medic = ?, updated = ? WHERE id = ?', { h.label, me.name, os.time(), t.id })
    MySQL.insert.await('INSERT INTO nzm_queue (hospital, kind, number, name, identifier, note, eta, created) VALUES (?, "incoming", 0, ?, ?, ?, ?, ?)',
        { h.id, t.name ~= '' and t.name or 'Triage tag ' .. t.tag, t.identifier, Str(('%s tag. %s'):format(t.colour:gsub('^%l', string.upper), t.note or ''), 120), os.time() + Int(d.eta or 5, 1, 60) * 60, os.time() })
    Push('refresh', 'hospital', { service = 'ems' })
    changed()
end)
Action('triage:close', { ems = 'triage.use' }, function(me, d)
    local i = open(d.id)
    if not i then return Fail('That scene is closed.') end
    MySQL.update.await('UPDATE nzm_incidents SET status = "closed", closed = ? WHERE id = ?', { os.time(), i.id })
    Log(me, 'Mass casualty scene closed', i.title)
    changed()
end)
