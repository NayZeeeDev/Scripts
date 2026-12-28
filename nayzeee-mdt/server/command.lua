-- Desk work: search everything, bulletins, case boards, officer files, statistics.

-- ═══════════════════════════════════════════════════════════
--  SEARCH   one box for the whole MDT
-- ═══════════════════════════════════════════════════════════
Action('search:all', nil, function(me, d)
    local q, out = Str(d.q, 60), {}
    if #q < 2 then return out end
    local like, n = Bridge.Like(q), tonumber(q:match('^#?(%d+)$')) or 0
    local function add(kind, perm, icon, sql, params, map)
        if not Can(me, perm) then return end
        for _, r in ipairs(MySQL.query.await(sql, params) or {}) do local o = map(r) o.kind, o.icon = kind, icon out[#out + 1] = o end
    end
    if Can(me, me.service == 'ems' and 'patients.view' or 'records.view') then
        for _, p in ipairs(Bridge.SearchPeople(q, 6)) do out[#out + 1] = { kind = 'person', icon = 'user', id = p.id, title = p.name, sub = p.dob } end
    end
    if me.service == 'police' then
        if Can(me, 'records.view') then for _, v in ipairs(Bridge.SearchVehicles(q, 6)) do out[#out + 1] = { kind = 'vehicle', icon = 'car', id = v.plate, title = v.plate, sub = ModelName(v.model) .. (v.ownerName and ', ' .. v.ownerName or '') } end end
        add('report', 'reports.view', 'file-lines', 'SELECT id, title, type FROM nzm_reports WHERE title LIKE ? OR id = ? ORDER BY id DESC LIMIT 5', { like, n }, function(r) return { id = r.id, title = r.title, sub = ('%s #%d'):format(r.type, r.id) } end)
        add('case', 'cases.view', 'diagram-project', 'SELECT id, title, status FROM nzm_cases WHERE title LIKE ? ORDER BY id DESC LIMIT 4', { like }, function(r) return { id = r.id, title = r.title, sub = 'Case #' .. r.id } end)
        add('warrant', 'warrants.view', 'gavel', 'SELECT id, name, title FROM nzm_warrants WHERE status = "active" AND (name LIKE ? OR title LIKE ?) ORDER BY id DESC LIMIT 4', { like, like }, function(r) return { id = r.id, title = r.name, sub = r.title } end)
        add('bolo', 'bolos.view', 'car-on', 'SELECT id, title, COALESCE(plate, name) AS who FROM nzm_bolos WHERE status = "active" AND (plate LIKE ? OR title LIKE ? OR name LIKE ?) ORDER BY id DESC LIMIT 4', { like, like, like }, function(r) return { id = r.id, title = r.title, sub = r.who } end)
        add('weapon', 'records.view', 'gun', 'SELECT serial, label, name FROM nzm_weapons WHERE serial LIKE ? ORDER BY updated DESC LIMIT 4', { like }, function(r) return { id = r.serial, title = r.serial, sub = (r.label or 'Firearm') .. (r.name and ', ' .. r.name or '') } end)
        add('evidence', 'evidence.view', 'box-archive', 'SELECT id, label, locker FROM nzm_evidence WHERE label LIKE ? OR id = ? ORDER BY id DESC LIMIT 4', { like, n }, function(r) return { id = r.id, title = r.label, sub = ('#%d, %s'):format(r.id, r.locker or '') } end)
    else
        add('care', 'patients.view', 'file-medical', 'SELECT id, title, name FROM nzm_care WHERE title LIKE ? OR name LIKE ? ORDER BY id DESC LIMIT 6', { like, like }, function(r) return { id = r.id, title = r.title, sub = r.name } end)
    end
    if Can(me, 'staff.view') then
        for _, s in pairs(Staff) do if s.service == me.service and (s.name .. ' ' .. (s.callsign or '')):lower():find(q:lower(), 1, true) then out[#out + 1] = { kind = 'staff', icon = 'id-badge', id = s.id, title = s.name, sub = s.callsign or s.gradeLabel } end end
    end
    return out
end)

-- ═══════════════════════════════════════════════════════════
--  CITY VIEW   what the map needs besides calls and units
-- ═══════════════════════════════════════════════════════════
local function bulletins(me, limit)
    return MySQL.query.await([[SELECT b.*, r.at AS seen, (SELECT COUNT(*) FROM nzm_reads x WHERE x.bulletin_id = b.id) AS readers FROM nzm_bulletins b
        LEFT JOIN nzm_reads r ON r.bulletin_id = b.id AND r.staff_id = ? WHERE b.service = ? AND (b.expires = 0 OR b.expires > ?) ORDER BY b.id DESC LIMIT ]] .. Int(limit, 1, 60), { me.id, me.service, os.time() }) or {}
end
Action('city:extra', 'dispatch.view', function(me)
    local zones = {}
    for _, z in pairs(Field.zones) do zones[#zones + 1] = z end
    return { zones = zones, pursuits = me.service == 'police' and Field.Pursuits(true) or {}, stop = Field.StopOf(me.id) or nil, bulletins = bulletins(me, 8) }
end)

Action('bulletins:list', nil, function(me) return bulletins(me, 60) end)
Action('bulletins:post', 'bulletins.post', function(me, d)
    local title, body = Str(d.title, 120), Str(d.body, 4000)
    if title == '' or body == '' then return Fail('Write a title and a text.') end
    local days, now = Int(d.days, 0, 60), os.time()
    local id = MySQL.insert.await('INSERT INTO nzm_bulletins (service, title, body, kind, author, author_id, created, expires) VALUES (?, ?, ?, ?, ?, ?, ?, ?)',
        { me.service, title, body, OneOf(d.kind, { 'info', 'urgent', 'training' }, 'info'), me.name, me.id, now, days > 0 and now + days * 86400 or 0 })
    MySQL.insert.await('INSERT INTO nzm_reads (bulletin_id, staff_id, name, at) VALUES (?, ?, ?, ?)', { id, me.id, me.name, now })
    Log(me, 'Bulletin posted', title)
    Push('bulletin', { id = id, title = title, by = me.name, kind = d.kind }, { service = me.service, everyone = true })
    return { id = id }
end)
Action('bulletins:read', nil, function(me, d)
    if MySQL.scalar.await('SELECT id FROM nzm_bulletins WHERE id = ? AND service = ?', { Int(d.id), me.service }) then
        MySQL.query.await('INSERT IGNORE INTO nzm_reads (bulletin_id, staff_id, name, at) VALUES (?, ?, ?, ?)', { Int(d.id), me.id, me.name, os.time() })
    end
end)
Action('bulletins:readers', 'bulletins.post', function(me, d)
    return MySQL.query.await('SELECT r.name, r.at FROM nzm_reads r JOIN nzm_bulletins b ON b.id = r.bulletin_id WHERE r.bulletin_id = ? AND b.service = ? ORDER BY r.at LIMIT 200', { Int(d.id), me.service }) or {}
end)
Action('bulletins:delete', 'bulletins.post', function(me, d)
    if MySQL.update.await('DELETE FROM nzm_bulletins WHERE id = ? AND service = ?', { Int(d.id), me.service }) == 0 then return Fail('That bulletin is gone.') end
    MySQL.update.await('DELETE FROM nzm_reads WHERE bulletin_id = ?', { Int(d.id) })
    Push('refresh', 'bulletins', { service = me.service })
end)

-- ═══════════════════════════════════════════════════════════
--  CASE BOARDS   people, cars, reports and evidence, joined with string
-- ═══════════════════════════════════════════════════════════
local KINDS = { 'person', 'vehicle', 'report', 'evidence', 'warrant', 'photo', 'note', 'place' }
local function cleanBoard(b)
    local out, known = { nodes = {}, links = {} }, {}
    if type(b) ~= 'table' then return out end
    for _, n in ipairs(type(b.nodes) == 'table' and b.nodes or {}) do
        local id = type(n) == 'table' and Str(n.id, 16) or ''
        if id ~= '' and not known[id] and Has(KINDS, n.kind) and #out.nodes < 80 then
            known[id] = true
            out.nodes[#out.nodes + 1] = { id = id, kind = n.kind, ref = n.ref and Str(tostring(n.ref), 80) or nil, x = Int(n.x, 0, 6000), y = Int(n.y, 0, 4000), title = Str(n.title, 90), sub = Str(n.sub, 400), photo = n.photo and PhotoRef(n.photo) or nil }
        end
    end
    for _, l in ipairs(type(b.links) == 'table' and b.links or {}) do
        if type(l) == 'table' and known[l.a] and known[l.b] and l.a ~= l.b and #out.links < 160 then out.links[#out.links + 1] = { a = l.a, b = l.b, label = Str(l.label, 40) } end
    end
    return out
end
Action('cases:list', 'cases.view', function(_, d)
    local where, p = d.filter == 'closed' and 'status = "closed"' or 'status = "open"', {}
    local q = Str(d.q, 60)
    if q ~= '' then where = where .. ' AND (title LIKE ? OR lead_name LIKE ?)' p = { Bridge.Like(q), Bridge.Like(q) } end
    local rows = MySQL.query.await('SELECT id, title, summary, status, lead_name, board, updated FROM nzm_cases WHERE ' .. where .. ' ORDER BY updated DESC LIMIT 60', p) or {}
    for _, r in ipairs(rows) do local b = Decode(r.board) r.items, r.links, r.board = #(b.nodes or {}), #(b.links or {}), nil end
    return rows
end, { service = 'police' })
Action('cases:get', 'cases.view', function(me, d)
    local r = MySQL.single.await('SELECT * FROM nzm_cases WHERE id = ?', { Int(d.id) })
    if not r then return Fail('That case does not exist.') end
    r.board = cleanBoard(Decode(r.board))
    r.canEdit = Can(me, 'cases.edit') and r.status == 'open'
    return r
end, { service = 'police' })
Action('cases:save', 'cases.edit', function(me, d)
    local id, title, now = Int(d.id), Str(d.title, 120), os.time()
    if title == '' then return Fail('Name the case.') end
    if id > 0 then
        if MySQL.update.await('UPDATE nzm_cases SET title = ?, summary = ?, status = ?, updated = ? WHERE id = ?', { title, Str(d.summary, 2000), d.status == 'closed' and 'closed' or 'open', now, id }) == 0 then return Fail('That case does not exist.') end
    else
        id = MySQL.insert.await('INSERT INTO nzm_cases (title, summary, status, lead_name, lead_id, board, rev, created, updated) VALUES (?, ?, "open", ?, ?, ?, 0, ?, ?)', { title, Str(d.summary, 2000), me.name, me.id, json.encode(cleanBoard(d.board)), now, now })
        Log(me, 'Case opened', ('#%d %s'):format(id, title))
    end
    Push('refresh', 'cases', { service = 'police' })
    return { id = id }
end, { service = 'police' })
-- rev stops two people from overwriting each other
Action('cases:board', 'cases.edit', function(me, d)
    local id, rev = Int(d.id), Int(d.rev)
    local n = MySQL.update.await('UPDATE nzm_cases SET board = ?, rev = rev + 1, updated = ? WHERE id = ? AND rev = ? AND status = "open"', { json.encode(cleanBoard(d.board)), os.time(), id, rev })
    if n == 0 then return Fail('Somebody else changed this board. It was reloaded.') end
    Push('case', { id = id, rev = rev + 1, by = me.id, name = me.name }, { service = 'police' })
    return { rev = rev + 1 }
end, { service = 'police' })
Action('cases:delete', 'cases.delete', function(me, d)
    local t = MySQL.scalar.await('SELECT title FROM nzm_cases WHERE id = ?', { Int(d.id) })
    if not t then return Fail('That case does not exist.') end
    MySQL.update.await('DELETE FROM nzm_cases WHERE id = ?', { Int(d.id) })
    Log(me, 'Case deleted', t)
    Push('refresh', 'cases', { service = 'police' })
end, { service = 'police' })

-- ═══════════════════════════════════════════════════════════
--  OFFICER FILES
-- ═══════════════════════════════════════════════════════════
local function member(me, id)
    local r = MySQL.single.await('SELECT * FROM nzm_staff WHERE id = ?', { Str(id, 80) })
    local dept = r and Config.Departments[r.job]
    if dept and dept.service == me.service then return r, dept end
end
local function above(me, r) return me.boss or r.grade < me.grade end

Action('staff:get', 'staff.view', function(me, d)
    local r, dept = member(me, d.id)
    if not r then return Fail('Not a member of your service.') end
    local s, since, now = StaffById(r.id), os.time() - 30 * 86400, os.time()
    local file = Can(me, 'staff.file') or r.id == me.id
    local days, total = {}, 0
    for i = 1, 14 do days[i] = 0 end
    local shifts = MySQL.query.await('SELECT started, ended FROM nzm_shifts WHERE staff_id = ? AND ended > ? ORDER BY id DESC LIMIT 200', { r.id, now - 14 * 86400 }) or {}
    if s and s.onDuty then shifts[#shifts + 1] = { started = s.since, ended = now } end
    for _, h in ipairs(shifts) do
        local i = 14 - math.floor((now - h.ended) / 86400)
        if i >= 1 then local m = math.floor((h.ended - h.started) / 60) days[i] = days[i] + m total = total + m end
    end
    local function count(sql) return MySQL.scalar.await(sql, { r.id, since }) or 0 end
    local work = me.service == 'police' and {
        { 'Reports', count('SELECT COUNT(*) FROM nzm_reports WHERE author_id = ? AND created > ?') }, { 'Charges', count('SELECT COUNT(*) FROM nzm_convictions WHERE officer_id = ? AND created > ?') },
        { 'Traffic stops', count('SELECT COUNT(*) FROM nzm_stops WHERE officer_id = ? AND started > ?') }
    } or { { 'Care reports', count('SELECT COUNT(*) FROM nzm_care WHERE author_id = ? AND created > ?') }, { 'X-rays', count('SELECT COUNT(*) FROM nzm_xray WHERE medic_id = ? AND created > ?') } }
    return {
        id = r.id, name = r.name, callsign = r.callsign, photo = r.photo, grade = r.grade_label, dept = dept.label, minutes = r.minutes, seen = r.seen, onDuty = s and s.onDuty or false, status = s and s.status,
        certs = Decode(r.certs), days = days, twoWeeks = total, work = work, canFile = Can(me, 'staff.file') and r.id ~= me.id and above(me, r),
        notes = file and MySQL.query.await('SELECT * FROM nzm_staff_notes WHERE staff_id = ? ORDER BY id DESC LIMIT 60', { r.id })
            or MySQL.query.await('SELECT * FROM nzm_staff_notes WHERE staff_id = ? AND kind = "commendation" ORDER BY id DESC LIMIT 60', { r.id })
    }
end)
Action('staff:file', 'staff.file', function(me, d)
    local r = member(me, d.id)
    if not r then return Fail('Not a member of your service.') end
    if r.id == me.id or not above(me, r) then return Fail('They hold your rank or higher.') end
    if d.certs then
        local list = {}
        for _, c in ipairs(StrList(d.certs, 20, 40)) do if Has(Config.Certificates[me.service], c) then list[#list + 1] = c end end
        MySQL.update.await('UPDATE nzm_staff SET certs = ? WHERE id = ?', { json.encode(list), r.id })
        Log(me, 'Certificates set', r.name, r.id)
    else
        local text = Str(d.text, 1000)
        if text == '' then return Fail('Write the note first.') end
        local kind = OneOf(d.kind, { 'commendation', 'training', 'warning' }, 'commendation')
        MySQL.insert.await('INSERT INTO nzm_staff_notes (staff_id, kind, text, author, author_id, created) VALUES (?, ?, ?, ?, ?, ?)', { r.id, kind, text, me.name, me.id, os.time() })
        Log(me, 'Officer file: ' .. kind, r.name, r.id)
        local s = StaffById(r.id)
        if s then Notify(s.src, kind == 'warning' and 'warning' or 'success', kind == 'commendation' and 'You received a commendation' or 'Added to your file', text) end
    end
end)

-- ═══════════════════════════════════════════════════════════
--  STATISTICS
-- ═══════════════════════════════════════════════════════════
Action('stats:overview', 'stats.view', function(me, d)
    local span = OneOf(Int(d.days), { 7, 14, 30 }, 7)
    local now = os.time()
    local since = now - span * 86400
    local days, hours, kinds, order, first, arrived = {}, {}, {}, {}, { 0, 0 }, { 0, 0 }
    for i = 1, span do days[i] = 0 end
    for i = 1, 24 do hours[i] = 0 end
    local rows = MySQL.query.await('SELECT data, created FROM nzm_calls WHERE service IN (?, "all") AND created > ? ORDER BY id DESC LIMIT 4000', { me.service, since }) or {}
    for _, r in ipairs(rows) do
        local c, i = Decode(r.data), span - math.floor((now - r.created) / 86400)
        if days[i] then days[i] = days[i] + 1 end
        local h = tonumber(os.date('%H', r.created)) + 1
        hours[h] = hours[h] + 1
        local k = c.code and c.code ~= '' and c.code or 'Other'
        if not kinds[k] then kinds[k] = { k, 0, c.title } order[#order + 1] = kinds[k] end
        kinds[k][2] = kinds[k][2] + 1
        if c.first then first[1], first[2] = first[1] + c.first - r.created, first[2] + 1 end
        if c.arrived then arrived[1], arrived[2] = arrived[1] + c.arrived - r.created, arrived[2] + 1 end
    end
    table.sort(order, function(a, b) return a[2] > b[2] end)
    for i = #order, 8, -1 do order[i] = nil end
    local names = {}
    for _, c in ipairs(Config.Codes) do names[c[1]] = c[2] end
    for _, o in ipairs(order) do o[3] = names[o[1]] or o[3] end
    local function n(sql) return tonumber(MySQL.scalar.await(sql, { since })) or 0 end
    local people = {}
    local function by(sql, key)
        for _, r in ipairs(MySQL.query.await(sql, { since }) or {}) do
            if r.id then people[r.id] = people[r.id] or { name = r.name, a = 0, b = 0, c = 0 } people[r.id][key] = tonumber(r.n) or 0 end
        end
    end
    local tiles, cols
    if me.service == 'police' then
        tiles = { { 'Reports', n('SELECT COUNT(*) FROM nzm_reports WHERE created > ?') }, { 'Charges filed', n('SELECT COUNT(*) FROM nzm_convictions WHERE created > ?') }, { 'Traffic stops', n('SELECT COUNT(*) FROM nzm_stops WHERE started > ?') }, { 'Plate hits', n('SELECT COUNT(*) FROM nzm_plates WHERE hit IS NOT NULL AND created > ?') }, { 'Pursuits', n('SELECT COUNT(*) FROM nzm_pursuits WHERE started > ?') } }
        cols = { 'Reports', 'Charges', 'Stops' }
        by('SELECT author_id AS id, MAX(author) AS name, COUNT(*) AS n FROM nzm_reports WHERE created > ? GROUP BY author_id', 'a')
        by('SELECT officer_id AS id, MAX(officer) AS name, COUNT(*) AS n FROM nzm_convictions WHERE created > ? GROUP BY officer_id', 'b')
        by('SELECT officer_id AS id, MAX(officer) AS name, COUNT(*) AS n FROM nzm_stops WHERE started > ? GROUP BY officer_id', 'c')
    else
        tiles = { { 'Care reports', n('SELECT COUNT(*) FROM nzm_care WHERE created > ?') }, { 'Signed', n('SELECT COUNT(*) FROM nzm_care WHERE status = "signed" AND created > ?') }, { 'X-rays', n('SELECT COUNT(*) FROM nzm_xray WHERE created > ?') }, { 'Mass casualty scenes', n('SELECT COUNT(*) FROM nzm_incidents WHERE created > ?') } }
        cols = { 'Reports', 'Signed', 'X-rays' }
        by('SELECT author_id AS id, MAX(author) AS name, COUNT(*) AS n FROM nzm_care WHERE created > ? GROUP BY author_id', 'a')
        by('SELECT author_id AS id, MAX(author) AS name, COUNT(*) AS n FROM nzm_care WHERE status = "signed" AND created > ? GROUP BY author_id', 'b')
        by('SELECT medic_id AS id, MAX(medic) AS name, COUNT(*) AS n FROM nzm_xray WHERE created > ? GROUP BY medic_id', 'c')
    end
    local board = {}
    for _, p in pairs(people) do board[#board + 1] = p end
    table.sort(board, function(x, y) local a, b = x.a + x.b + x.c, y.a + y.b + y.c if a == b then return (x.name or '') < (y.name or '') end return a > b end)
    for i = #board, 11, -1 do board[i] = nil end
    return { span = span, calls = #rows, days = days, hours = hours, kinds = order, response = first[2] > 0 and math.floor(first[1] / first[2]) or nil, arrival = arrived[2] > 0 and math.floor(arrived[1] / arrived[2]) or nil, tiles = tiles, cols = cols, board = board }
end)
