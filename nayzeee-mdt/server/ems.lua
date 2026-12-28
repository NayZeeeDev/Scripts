-- Patients, care reports, X-rays, coverage, pharmacy, protocols.
local E = Config.EMS

local function optional(sql, params)       -- tables of nayzeee-ambulance, empty when it is not installed
    if not Started('nayzeee-ambulance') then return {} end
    local ok, rows = pcall(MySQL.query.await, sql, params)
    return ok and rows or {}
end

-- the pharmacy list without items that belong to a script this server does not run
function Catalogue()
    local out = {}
    for _, p in ipairs(E.pharmacy) do
        if not p.needs or Started(p.needs) then
            -- the inventory's picture, or the one the script itself brings
            local o = { pics = Items.Pics(p.item, p.image, p.needs and ('nui://%s/html/img/items/%s.png'):format(p.needs, p.item)) }
            for k, v in pairs(p) do o[k] = v end
            out[#out + 1] = o
        end
    end
    return out
end

function Policy(id)
    local r = optional('SELECT plan, expires, serial FROM nza_insurance WHERE identifier = ? AND expires > ?', { id, os.time() })[1]
    if not r then return nil end
    local plan = E.plans[r.plan] or { label = r.plan, cover = 0, pharmacy = 0 }
    return { plan = r.plan, label = plan.label, cover = plan.cover, pharmacy = plan.pharmacy, expires = r.expires, serial = r.serial }
end

-- ═══════════════════════════════════════════════════════════
--  PATIENTS
-- ═══════════════════════════════════════════════════════════
Action('patients:recent', { ems = 'patients.view' }, function()
    local rows = MySQL.query.await([[SELECT c.identifier AS id, MAX(c.name) AS name, MAX(c.updated) AS last, COUNT(*) AS reports, MAX(z.photo) AS photo FROM nzm_care c
        LEFT JOIN nzm_citizens z ON z.id = c.identifier GROUP BY c.identifier ORDER BY last DESC LIMIT 16]]) or {}
    return { patients = rows, care = MySQL.query.await('SELECT id, name, title, status, created FROM nzm_care ORDER BY id DESC LIMIT 12') }
end)

Action('patients:get', { ems = 'patients.view' }, function(me, d)
    local id = Str(d.id, 80)
    local p = Bridge.Person(id)
    if not p then return Fail('No record for that patient.') end
    local e = MySQL.single.await('SELECT photo, blood, allergies, med_notes FROM nzm_citizens WHERE id = ?', { id }) or {}
    if not Cooldown(('view:%s:%s'):format(me.id, id), 60) then Log(me, 'Viewed patient', p.name, id) end
    local events = {}
    for _, r in ipairs(optional('SELECT medic_name, action, summary, UNIX_TIMESTAMP(created) AS created FROM nza_records WHERE identifier = ? ORDER BY id DESC LIMIT 25', { id })) do
        local s = r.summary
        if type(s) == 'string' and s:sub(1, 1) == '{' then s = Decode(s) s = s.msg or s.text or s.label or '' end
        events[#events + 1] = { action = (r.action:gsub('_', ' '):gsub('^%l', string.upper)), text = Str(s, 200), by = r.medic_name, created = r.created }
    end
    return {
        id = p.id, name = p.name, dob = p.dob, sex = p.sex, phone = p.phone, photo = e.photo, blood = e.blood, allergies = e.allergies, notes = e.med_notes,
        online = Bridge.SourceOf(id) ~= nil, policy = Policy(id), events = events, homes = Housing.Of(id), condition = Ambulance.Condition(id),
        care = MySQL.query.await('SELECT id, title, status, narrative, disposition, author, signed_by, created FROM nzm_care WHERE identifier = ? ORDER BY id DESC LIMIT 30', { id }),
        xrays = MySQL.query.await('SELECT id, region, side, finding, status, created FROM nzm_xray WHERE identifier = ? ORDER BY id DESC LIMIT 20', { id })
    }
end)

Action('patients:save', { ems = 'patients.edit' }, function(me, d)
    local id = Str(d.id, 80)
    local p = Bridge.Person(id)
    if not p then return Fail('No record for that patient.') end
    MySQL.query.await([[INSERT INTO nzm_citizens (id, blood, allergies, med_notes, updated) VALUES (?, ?, ?, ?, ?)
        ON DUPLICATE KEY UPDATE blood = VALUES(blood), allergies = VALUES(allergies), med_notes = VALUES(med_notes), updated = VALUES(updated)]],
        { id, OneOf(d.blood, { 'O-', 'O+', 'A-', 'A+', 'B-', 'B+', 'AB-', 'AB+' }, nil), Str(d.allergies, 250), Str(d.notes, 3000), os.time() })
    Log(me, 'Patient file updated', p.name, id)
end)

-- ═══════════════════════════════════════════════════════════
--  CARE REPORTS   draft -> signed (locked) -> addenda only
-- ═══════════════════════════════════════════════════════════
Action('care:list', { ems = 'patients.view' }, function(me, d)
    local where, params = {}, {}
    if d.filter == 'draft' or d.filter == 'signed' then where[#where + 1] = 'status = ?' params[#params + 1] = d.filter end
    if d.filter == 'mine' then where[#where + 1] = 'author_id = ?' params[#params + 1] = me.id end
    local q = Str(d.q, 60)
    if q ~= '' then where[#where + 1] = '(name LIKE ? OR title LIKE ?)' params[#params + 1] = Bridge.Like(q) params[#params + 1] = Bridge.Like(q) end
    return MySQL.query.await('SELECT id, identifier, name, title, status, author, signed_by, created FROM nzm_care' .. (#where > 0 and ' WHERE ' .. table.concat(where, ' AND ') or '')
        .. ' ORDER BY id DESC LIMIT 80', params)
end)

local function careRow(id) return MySQL.single.await('SELECT * FROM nzm_care WHERE id = ?', { Int(id) }) end

Action('care:get', { ems = 'patients.view' }, function(me, d)
    local r = careRow(d.id)
    if not r then return Fail('That report does not exist.') end
    r.vitals, r.photos, r.injuries, r.vlog = Decode(r.vitals), Decode(r.photos), Decode(r.injuries), Decode(r.vlog)
    r.addenda = MySQL.query.await('SELECT id, author, body, created FROM nzm_addenda WHERE care_id = ? ORDER BY id', { r.id })
    r.xrays = MySQL.query.await('SELECT id, region, side, finding, status FROM nzm_xray WHERE care_id = ?', { r.id })
    local mine = r.author_id == me.id
    r.canEdit = r.status == 'draft' and (mine or Can(me, 'care.manage'))
    r.canSign = r.status == 'draft' and (mine and Can(me, 'care.sign') or Can(me, 'care.manage'))
    return r
end)

local VITALS = { 'hr', 'bp', 'spo2', 'rr', 'temp', 'gcs' }
local function readVitals(v)
    local out, any = {}, false
    for _, k in ipairs(VITALS) do out[k] = Str(type(v) == 'table' and v[k], 10) any = any or out[k] ~= '' end
    return out, any
end
-- marks on the body picture: { x, y = 0..100, side = 'front' | 'back', type, sev = 1..3 }
local function injuries(list)
    local out = {}
    for _, i in ipairs(type(list) == 'table' and list or {}) do
        if type(i) == 'table' and #out < 24 then out[#out + 1] = { x = Int(i.x, 0, 100), y = Int(i.y, 0, 100), side = i.side == 'back' and 'back' or 'front', type = OneOf(i.type, E.injuries, E.injuries[1]), sev = Int(i.sev or 1, 1, 3), part = Str(i.part, 30) } end
    end
    return out
end
Action('care:save', { ems = 'care.create' }, function(me, d)
    local title = Str(d.title, 120)
    if title == '' then return Fail('What is the report about? Add a title.') end
    local vitals, any = readVitals(d.vitals)
    local f = { title, Str(d.narrative, 12000), json.encode(vitals), Str(d.treatment, 4000), OneOf(d.disposition, E.dispositions, E.dispositions[1]), Str(d.location, 120), json.encode(PhotoList(d.photos)), json.encode(injuries(d.injuries)), os.time() }
    local id = Int(d.id)
    if id > 0 then
        local r = careRow(id)
        if not r then return Fail('That report does not exist.') end
        if r.status ~= 'draft' then return Fail('This report is signed and locked. Add an addendum instead.') end
        if r.author_id ~= me.id and not Can(me, 'care.manage') then return Fail('Only the author can edit this draft.') end
        f[#f + 1] = id
        -- "AND status" closes the gap between the check above and somebody signing right now
        local n = MySQL.update.await('UPDATE nzm_care SET title = ?, narrative = ?, vitals = ?, treatment = ?, disposition = ?, location = ?, photos = ?, injuries = ?, updated = ? WHERE id = ? AND status = "draft"', f)
        if n == 0 then return Fail('This report was just signed.') end
    else
        local p = Bridge.Person(Str(d.identifier, 80))
        if not p then return Fail('Pick a patient first.') end
        if p.id == me.id and not E.allowSelfPatients then return Fail('You cannot write a report about yourself.') end
        if any then vitals.at = os.time() end
        for _, v in ipairs({ p.id, p.name, me.name, me.id, os.time(), json.encode(any and { vitals } or {}) }) do f[#f + 1] = v end
        id = MySQL.insert.await([[INSERT INTO nzm_care (title, narrative, vitals, treatment, disposition, location, photos, injuries, updated, identifier, name, author, author_id, created, vlog)
            VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)]], f)
        Log(me, 'Care report started', p.name .. ': ' .. title, p.id)
    end
    Push('refresh', 'care', { service = 'ems' })
    return { id = id }
end)

-- another set of vitals: the last one is the current one, all of them make the trend
Action('care:vitals', { ems = 'care.create' }, function(me, d)
    local r = careRow(d.id)
    if not r then return Fail('That report does not exist.') end
    if r.status ~= 'draft' then return Fail('This report is signed and locked.') end
    if r.author_id ~= me.id and not Can(me, 'care.manage') then return Fail('Only the author can add vitals.') end
    local v, any = readVitals(d.vitals)
    if not any then return Fail('Enter at least one value.') end
    local log = Decode(r.vlog)
    if #log >= 40 then table.remove(log, 1) end
    local set = { at = os.time() }
    for k, x in pairs(v) do set[k] = x end
    log[#log + 1] = set
    MySQL.update.await('UPDATE nzm_care SET vitals = ?, vlog = ?, updated = ? WHERE id = ? AND status = "draft"', { json.encode(v), json.encode(log), os.time(), r.id })
end)

Action('care:sign', { ems = 'care.sign' }, function(me, d)
    local r = careRow(d.id)
    if not r then return Fail('That report does not exist.') end
    if r.status ~= 'draft' then return Fail('This report is already signed.') end
    if r.author_id ~= me.id and not Can(me, 'care.manage') then return Fail('Only the author can sign this report.') end
    if #Trim(r.narrative) < 10 then return Fail('Write the narrative before signing.') end
    MySQL.update.await('UPDATE nzm_care SET status = "signed", signed_by = ?, signed_at = ? WHERE id = ? AND status = "draft"', { me.name, os.time(), r.id })
    Log(me, 'Care report signed', r.name .. ': ' .. r.title, r.identifier)
    Webhook('ems', 'Care report signed', ('**%s**\n%s\nSigned by %s'):format(r.title, r.name, me.name))
    Push('refresh', 'care', { service = 'ems' })
end)

Action('care:addendum', { ems = 'care.create' }, function(me, d)
    local r, text = careRow(d.id), Str(d.text, 3000)
    if not r then return Fail('That report does not exist.') end
    if r.status ~= 'signed' then return Fail('Edit the draft instead.') end
    if text == '' then return Fail('Write the addendum first.') end
    MySQL.insert.await('INSERT INTO nzm_addenda (care_id, author, author_id, body, created) VALUES (?, ?, ?, ?, ?)', { r.id, me.name, me.id, text, os.time() })
    Log(me, 'Addendum added', r.name .. ': ' .. r.title, r.identifier)
    Webhook('ems', 'Addendum', ('**%s**\n%s\nBy %s'):format(r.title, r.name, me.name))
end)

Action('care:delete', { ems = 'care.create' }, function(me, d)
    local r = careRow(d.id)
    if not r then return Fail('That report does not exist.') end
    if r.status ~= 'draft' then return Fail('Signed reports cannot be deleted.') end
    if r.author_id ~= me.id and not Can(me, 'care.manage') then return Fail('Only the author can delete this draft.') end
    MySQL.update.await('DELETE FROM nzm_care WHERE id = ? AND status = "draft"', { r.id })
    Log(me, 'Draft deleted', r.name .. ': ' .. r.title, r.identifier)
    Push('refresh', 'care', { service = 'ems' })
end)

-- ═══════════════════════════════════════════════════════════
--  X-RAY
-- ═══════════════════════════════════════════════════════════
Action('xray:list', { ems = 'xray.view' }, function(_, d)
    local q = Str(d.q, 60)
    if q ~= '' then return MySQL.query.await('SELECT id, name, region, side, view, status, created FROM nzm_xray WHERE name LIKE ? OR region LIKE ? ORDER BY id DESC LIMIT 60', { Bridge.Like(q), Bridge.Like(q) }) end
    return MySQL.query.await('SELECT id, name, region, side, view, status, created FROM nzm_xray ORDER BY id DESC LIMIT 60')
end)

Action('xray:get', { ems = 'xray.view' }, function(_, d)
    local r = MySQL.single.await('SELECT x.*, c.title AS care_title FROM nzm_xray x LEFT JOIN nzm_care c ON c.id = x.care_id WHERE x.id = ?', { Int(d.id) })
    if not r then return Fail('That study does not exist.') end
    r.others = MySQL.query.await('SELECT id, region, side, view, finding, severity, status, created FROM nzm_xray WHERE identifier = ? AND id <> ? ORDER BY id DESC LIMIT 8', { r.identifier, r.id })
    r.cases = MySQL.query.await('SELECT id, title, status FROM nzm_care WHERE identifier = ? ORDER BY id DESC LIMIT 10', { r.identifier })
    return r
end)

Action('xray:create', { ems = 'xray.create' }, function(me, d)
    local p = Bridge.Person(Str(d.identifier, 80))
    if not p then return Fail('Pick a patient first.') end
    local region = OneOf(d.region, E.xray.regions, nil)
    if not region then return Fail('Pick a body region.') end
    local id = MySQL.insert.await('INSERT INTO nzm_xray (identifier, name, region, side, view, medic, medic_id, created) VALUES (?, ?, ?, ?, ?, ?, ?, ?)',
        { p.id, p.name, region, OneOf(d.side, { 'Left', 'Right' }, nil), OneOf(d.view, { 'AP', 'LAT' }, 'AP'), me.name, me.id, os.time() })
    Log(me, 'X-ray ordered', p.name .. ': ' .. region, p.id)
    Push('refresh', 'xray', { service = 'ems' })
    return { id = id }
end)

Action('xray:update', { ems = 'xray.create' }, function(me, d)
    local r = MySQL.single.await('SELECT * FROM nzm_xray WHERE id = ?', { Int(d.id) })
    if not r then return Fail('That study does not exist.') end
    if d.care ~= nil then
        local care = careRow(d.care)
        if not care or care.identifier ~= r.identifier then return Fail('That report belongs to another patient.') end
        MySQL.update.await('UPDATE nzm_xray SET care_id = ? WHERE id = ?', { care.id, r.id })
    else
        if r.status == 'reviewed' then return Fail('This study is already reviewed.') end
        local finding = OneOf(d.finding, E.xray.findings, nil)
        if not finding then return Fail('Pick a finding.') end
        local reviewed = d.review == true
        MySQL.update.await('UPDATE nzm_xray SET finding = ?, severity = ?, note = ?, status = ?, reviewed_by = ? WHERE id = ?',
            { finding, finding == E.xray.findings[1] and 0 or Int(d.severity, 1, 4), Str(d.note, 1500), reviewed and 'reviewed' or 'completed', reviewed and me.name or nil, r.id })
        Log(me, reviewed and 'X-ray reviewed' or 'X-ray read', ('%s: %s, %s'):format(r.name, r.region, finding), r.identifier)
    end
    Push('refresh', 'xray', { service = 'ems' })
end)

-- ═══════════════════════════════════════════════════════════
--  PHARMACY
-- ═══════════════════════════════════════════════════════════
Action('pharmacy:dispense', { ems = 'pharmacy.dispense' }, function(me, d)
    local item
    for _, p in ipairs(Catalogue()) do if p.item == d.item then item = p end end
    if not item then return Fail('That product is not in the catalogue.') end
    local id = Str(d.identifier, 80)
    local target = Bridge.SourceOf(id)
    if not target then return Fail('The patient is not in the city.') end
    if #(GetEntityCoords(GetPlayerPed(me.src)) - GetEntityCoords(GetPlayerPed(target))) > E.pharmacyRange then return Fail('Stand next to the patient.') end
    if Cooldown('rx:' .. me.id, 2) then return Fail('Wait a moment.') end
    local n = Int(d.count or 1, 1, 5)
    local policy = Policy(id)
    local total = math.floor(item.price * n * (1 - (policy and policy.pharmacy or 0)))
    if not Bridge.GiveItem(target, item.item, n) then return Fail('They cannot carry it, or the item does not exist on this server.') end
    local payment = Services.Charge({ target = id, officer = me.src, job = me.job, amount = total, reason = 'Pharmacy: ' .. item.label })
    local name = Bridge.Player(target).name
    Notify(target, 'info', 'Pharmacy', ('%dx %s, %s%d'):format(n, item.label, Config.Currency, total))
    Log(me, 'Medication dispensed', ('%s: %dx %s'):format(name, n, item.label), id)
    return { total = total, payment = payment, name = name }
end, { inGame = true })

-- patients within a few metres, for the dispense and report forms
Action('patients:nearby', { ems = 'patients.view' }, function(me)
    local out, here = {}, GetEntityCoords(GetPlayerPed(me.src))
    for _, src in ipairs(GetPlayers()) do
        src = tonumber(src)
        if src ~= me.src and #(GetEntityCoords(GetPlayerPed(src)) - here) <= E.pharmacyRange then
            local p = Bridge.Player(src)
            if p then out[#out + 1] = { id = p.id, name = p.name } end
        end
    end
    return out
end)

-- ═══════════════════════════════════════════════════════════
--  PROTOCOLS
-- ═══════════════════════════════════════════════════════════
Action('protocols:list', { ems = 'protocols.view' }, function()
    return MySQL.query.await('SELECT * FROM nzm_protocols ORDER BY title')
end)

Action('protocols:save', { ems = 'protocols.edit' }, function(me, d)
    local title, body, id = Str(d.title, 120), Str(d.body, 8000), Int(d.id)
    if title == '' or body == '' then return Fail('A protocol needs a title and steps.') end
    if id > 0 then MySQL.update.await('UPDATE nzm_protocols SET title = ?, body = ?, author = ?, updated = ? WHERE id = ?', { title, body, me.name, os.time(), id })
    else id = MySQL.insert.await('INSERT INTO nzm_protocols (title, body, author, updated) VALUES (?, ?, ?, ?)', { title, body, me.name, os.time() }) end
    Log(me, 'Protocol saved', title)
    return { id = id }
end)

Action('protocols:delete', { ems = 'protocols.edit' }, function(me, d)
    local title = MySQL.scalar.await('SELECT title FROM nzm_protocols WHERE id = ?', { Int(d.id) })
    if not title then return Fail('That protocol does not exist.') end
    MySQL.update.await('DELETE FROM nzm_protocols WHERE id = ?', { Int(d.id) })
    Log(me, 'Protocol deleted', title)
end)

-- ═══════════════════════════════════════════════════════════
--  HOME
-- ═══════════════════════════════════════════════════════════
Action('ems:home', 'dispatch.view', function(me)
    local patients = Can(me, 'patients.view')
    local cols = [[SELECT c.id, c.identifier, c.name, c.title, c.status, c.created, z.photo FROM nzm_care c LEFT JOIN nzm_citizens z ON z.id = c.identifier ]]
    return {
        calls = Dispatch.List(me), units = Units('ems', true),
        drafts = patients and MySQL.query.await(cols .. 'WHERE c.status = "draft" ORDER BY c.id DESC LIMIT 30') or {},
        recent = patients and MySQL.query.await(cols .. 'ORDER BY c.id DESC LIMIT 30') or {}
    }
end, { service = 'ems' })
