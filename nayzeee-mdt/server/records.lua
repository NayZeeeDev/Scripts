-- Citizens and vehicles.
local function extra(id)
    local r = MySQL.single.await('SELECT * FROM nzm_citizens WHERE id = ?', { id }) or {}
    return r
end

-- { [identifier] = { photo, wanted, warrants } } for a list of people
function Marksheet(ids)
    local out = {}
    if #ids == 0 then return out end
    local marks = Marks(ids)
    for _, id in ipairs(ids) do out[id] = { warrants = 0 } end
    for _, r in ipairs(MySQL.query.await('SELECT id, photo, wanted, tags FROM nzm_citizens WHERE id IN (' .. marks .. ')', ids) or {}) do
        local o = out[r.id]
        if o then o.photo, o.flagged, o.tags = r.photo, r.wanted == 1 or r.wanted == true, Decode(r.tags) end
    end
    local now = os.time()
    local params = { table.unpack(ids) }
    params[#params + 1] = now
    for _, r in ipairs(MySQL.query.await('SELECT identifier, COUNT(*) AS n FROM nzm_warrants WHERE identifier IN (' .. marks .. ') AND status = "active" AND (expires = 0 OR expires > ?) GROUP BY identifier', params) or {}) do
        if out[r.identifier] then out[r.identifier].warrants = r.n end
    end
    return out
end

local function card(p, m)
    m = m or {}
    return { id = p.id, name = p.name, dob = p.dob, sex = p.sex, phone = p.phone, photo = m.photo, tags = m.tags, wanted = (m.warrants or 0) > 0 or m.flagged or nil, warrants = m.warrants }
end

function PeopleCards(people)
    local ids = {}
    for i, p in ipairs(people) do ids[i] = p.id end
    local marks, out = Marksheet(ids), {}
    for i, p in ipairs(people) do out[i] = card(p, marks[p.id]) end
    return out
end

Action('citizens:search', { police = 'records.view', ems = 'patients.view' }, function(me, d)
    local q = Str(d.q, 60)
    if #q < 2 then return Fail('Type at least two letters.') end
    local list = PeopleCards(Bridge.SearchPeople(q, 24))
    if me.service == 'ems' then for _, c in ipairs(list) do c.wanted, c.warrants, c.tags = nil, nil, nil end end
    return list
end)

Action('citizens:recent', 'records.view', function(me)
    local rows = MySQL.query.await([[SELECT target, MAX(id) AS last FROM nzm_log WHERE service = 'police' AND author_id = ? AND action = 'Viewed citizen'
        GROUP BY target ORDER BY last DESC LIMIT 10]], { me.id }) or {}
    local people = {}
    for _, r in ipairs(rows) do people[#people + 1] = Bridge.Person(r.target) end
    return PeopleCards(people)
end)

Action('citizens:get', 'records.view', function(me, d)
    local id = Str(d.id, 80)
    local p = Bridge.Person(id)
    if not p then return Fail('No record for that citizen.') end
    local e = extra(id)
    local tag = '%"' .. id:gsub('([\\%%_])', '\\%1') .. '"%'
    if not Cooldown(('view:%s:%s'):format(me.id, id), 60) then Log(me, 'Viewed citizen', p.name, id) end
    -- the story behind each report, only for ranks that may open reports and evidence
    local full = Can(me, 'reports.view')
    local reports = MySQL.query.await('SELECT id, type, title, status, author, created' .. (full and ', location, LEFT(body, 700) AS body, officers, citizens, photos' or '') .. ' FROM nzm_reports WHERE citizens LIKE ? ORDER BY id DESC LIMIT 30', { tag }) or {}
    if full then for _, r in ipairs(reports) do r.officers, r.citizens, r.photos = Decode(r.officers), Decode(r.citizens), Decode(r.photos) end end
    local evidence = Can(me, 'evidence.view') and MySQL.query.await([[SELECT e.id, e.label, e.item, e.type, e.status, e.photos, e.created FROM nzm_evidence e JOIN nzm_reports r ON r.id = e.report_id
        WHERE r.citizens LIKE ? ORDER BY e.id DESC LIMIT 12]], { tag }) or {}
    for _, x in ipairs(evidence) do x.photos = Decode(x.photos) x.pics = x.item and Items.Pics(x.item) or nil end
    local vehicles = Bridge.VehiclesOf(id)
    for _, v in ipairs(vehicles) do v.model = ModelName(v.model) end
    local convictions = MySQL.query.await('SELECT * FROM nzm_convictions WHERE identifier = ? ORDER BY id DESC LIMIT 60', { id }) or {}
    for _, c in ipairs(convictions) do c.charges = Decode(c.charges) c.jailed = c.jailed == 1 or c.jailed == true end
    return {
        id = p.id, name = p.name, dob = p.dob, sex = p.sex, phone = p.phone, job = p.jobName, nationality = p.nationality, online = Bridge.SourceOf(id) ~= nil,
        photo = e.photo, notes = e.notes, tags = Decode(e.tags), wanted = e.wanted == 1 or e.wanted == true, licences = Bridge.Licences(id), vehicles = vehicles, convictions = convictions,
        warrants = MySQL.query.await('SELECT id, title, status, officer, created, expires FROM nzm_warrants WHERE identifier = ? ORDER BY id DESC LIMIT 30', { id }),
        reports = reports, evidence = evidence,
        homes = Housing.Of(id), weapons = Weapons.Pictured(MySQL.query.await('SELECT serial, label, model, status FROM nzm_weapons WHERE identifier = ? ORDER BY updated DESC LIMIT 20', { id })),
        bolos = MySQL.query.await('SELECT id, title, status, created FROM nzm_bolos WHERE identifier = ? ORDER BY id DESC LIMIT 10', { id }),
        exhibits = MySQL.scalar.await('SELECT COUNT(*) FROM nzm_evidence e JOIN nzm_reports r ON r.id = e.report_id WHERE r.citizens LIKE ?', { tag })
    }
end)

Action('citizens:save', 'records.edit', function(me, d)
    local id = Str(d.id, 80)
    local p = Bridge.Person(id)
    if not p then return Fail('No record for that citizen.') end
    local e = extra(id)
    local notes = d.notes ~= nil and Str(d.notes, 4000) or e.notes
    local tags = d.tags ~= nil and json.encode(StrList(d.tags, 8, 30)) or e.tags
    local wanted = e.wanted == 1 or e.wanted == true
    if d.wanted ~= nil then wanted = d.wanted == true end
    local photo = e.photo
    if d.photo == false then photo = nil elseif d.photo ~= nil then photo = PhotoRef(d.photo) or photo end
    MySQL.query.await([[INSERT INTO nzm_citizens (id, photo, notes, tags, wanted, updated) VALUES (?, ?, ?, ?, ?, ?)
        ON DUPLICATE KEY UPDATE photo = VALUES(photo), notes = VALUES(notes), tags = VALUES(tags), wanted = VALUES(wanted), updated = VALUES(updated)]],
        { id, photo, notes, tags, wanted and 1 or 0, os.time() })
    Log(me, 'Citizen updated', p.name, id)
end)

Action('citizens:licence', 'licences.edit', function(me, d)
    local id = Str(d.id, 80)
    local p = Bridge.Person(id)
    if not p then return Fail('No record for that citizen.') end
    if not Bridge.SetLicence(id, Str(d.licence, 20), d.on == true) then return Fail('That licence could not be changed.') end
    Log(me, d.on and 'Licence granted' or 'Licence revoked', p.name .. ': ' .. Str(d.licence, 20), id)
end)

-- ═══════════════════════════════════════════════════════════
--  VEHICLES
-- ═══════════════════════════════════════════════════════════
local function activeBolo(plate)
    return MySQL.single.await('SELECT id, title FROM nzm_bolos WHERE plate = ? AND status = "active" AND (expires = 0 OR expires > ?) ORDER BY id DESC', { plate, os.time() })
end

-- everything that makes a plate interesting: reason text or nil
function PlateFlag(plate)
    local b = activeBolo(plate)
    if b then return 'BOLO: ' .. b.title, b.id end
    local v = MySQL.scalar.await('SELECT stolen FROM nzm_vehicles WHERE plate = ?', { plate })
    if v == 1 or v == true then return 'Reported stolen' end
    local reg = Bridge.VehicleByPlate(plate)
    if reg and reg.ownerId then
        local w = MySQL.single.await('SELECT title, name FROM nzm_warrants WHERE identifier = ? AND status = "active" AND (expires = 0 OR expires > ?) LIMIT 1', { reg.ownerId, os.time() })
        if w then return ('Owner wanted: %s'):format(w.name or reg.ownerName or 'unknown') end
    end
end

Action('vehicles:search', 'records.view', function(_, d)
    local q = Str(d.q, 40)
    if #q < 2 then return Fail('Type at least two letters.') end
    local list = Bridge.SearchVehicles(q, 30)
    for _, v in ipairs(list) do v.model = ModelName(v.model) end
    return list
end)

Action('vehicles:home', 'records.view', function(me)
    local seen = MySQL.query.await([[SELECT target, MAX(id) AS last FROM nzm_log WHERE service = 'police' AND author_id = ? AND action = 'Viewed vehicle'
        GROUP BY target ORDER BY last DESC LIMIT 8]], { me.id }) or {}
    local recent = {}
    for _, r in ipairs(seen) do
        local v = Bridge.VehicleByPlate(r.target)
        recent[#recent + 1] = v and { plate = v.plate, model = ModelName(v.model), ownerName = v.ownerName } or { plate = r.target, model = 'Not registered' }
    end
    return { count = Bridge.VehicleCount(), recent = recent }
end)

Action('vehicles:get', 'records.view', function(me, d)
    local plate = Plate(d.plate)
    if plate == '' then return Fail('No plate given.') end
    local v = Bridge.VehicleByPlate(plate) or { plate = plate, unregistered = true }
    local e = MySQL.single.await('SELECT * FROM nzm_vehicles WHERE plate = ?', { plate }) or {}
    if not Cooldown(('view:%s:%s'):format(me.id, plate), 60) then Log(me, 'Viewed vehicle', plate, plate) end
    local flag = PlateFlag(plate)
    local bolos = MySQL.query.await('SELECT id, title, status, officer, created FROM nzm_bolos WHERE plate = ? ORDER BY id DESC LIMIT 10', { plate })
    return {
        plate = plate, model = v.unregistered and 'Not registered' or ModelName(v.model), ownerId = v.ownerId, ownerName = v.ownerName, unregistered = v.unregistered, flag = flag,
        notes = e.notes, tags = Decode(e.tags), photo = e.photo, stolen = e.stolen == 1 or e.stolen == true, bolos = bolos,
        stops = Can(me, 'stops.use') and MySQL.query.await('SELECT id, reason, outcome, officer, street, started FROM nzm_stops WHERE plate = ? AND ended IS NOT NULL ORDER BY id DESC LIMIT 10', { plate }) or {},
        impound = MySQL.single.await('SELECT id, lot, fee, reason, hold_until, created FROM nzm_impounds WHERE plate = ? AND status = "held"', { plate }),
        reads = MySQL.query.await('SELECT id, source, speed, street, officer, created, hit, x, y FROM nzm_plates WHERE plate = ? ORDER BY created DESC, id DESC LIMIT 20', { plate }),
        reports = MySQL.query.await('SELECT id, type, title, status, created FROM nzm_reports WHERE vehicles LIKE ? ORDER BY id DESC LIMIT 20', { '%"' .. plate:gsub('([\\%%_])', '\\%1') .. '"%' })
    }
end)

Action('vehicles:save', 'records.edit', function(me, d)
    local plate = Plate(d.plate)
    if plate == '' then return Fail('No plate given.') end
    local e = MySQL.single.await('SELECT * FROM nzm_vehicles WHERE plate = ?', { plate }) or {}
    local stolen = e.stolen == 1 or e.stolen == true
    if d.stolen ~= nil then stolen = d.stolen == true end
    MySQL.query.await([[INSERT INTO nzm_vehicles (plate, notes, tags, photo, stolen, updated) VALUES (?, ?, ?, ?, ?, ?)
        ON DUPLICATE KEY UPDATE notes = VALUES(notes), tags = VALUES(tags), photo = VALUES(photo), stolen = VALUES(stolen), updated = VALUES(updated)]], {
        plate, d.notes ~= nil and Str(d.notes, 2000) or e.notes, d.tags ~= nil and json.encode(StrList(d.tags, 8, 30)) or e.tags,
        d.photo ~= nil and PhotoRef(d.photo) or e.photo, stolen and 1 or 0, os.time()
    })
    Log(me, 'Vehicle updated', plate, plate)
end)
