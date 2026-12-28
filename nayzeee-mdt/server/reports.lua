-- Reports (cases), warrants, BOLOs and evidence.
local P = Config.Police

local function unpackRow(r, ...)
    for _, k in ipairs({ ... }) do r[k] = Decode(r[k]) end
    return r
end
local function live() return 'status = "active" AND (expires = 0 OR expires > ' .. os.time() .. ')' end

-- ═══════════════════════════════════════════════════════════
--  REPORTS
-- ═══════════════════════════════════════════════════════════
Action('reports:list', 'reports.view', function(me, d)
    local where, params = {}, {}
    local q = Str(d.q, 60)
    if q ~= '' then
        local n = tonumber(q:match('^#?(%d+)$'))
        if n then where[#where + 1] = 'id = ?' params[#params + 1] = n
        else where[#where + 1] = '(title LIKE ? OR citizens LIKE ? OR tags LIKE ? OR vehicles LIKE ?)' for _ = 1, 4 do params[#params + 1] = Bridge.Like(q) end end
    end
    if d.filter == 'open' or d.filter == 'closed' then where[#where + 1] = 'status = ?' params[#params + 1] = d.filter end
    if d.filter == 'mine' then where[#where + 1] = 'author_id = ?' params[#params + 1] = me.id end
    return MySQL.query.await('SELECT id, type, title, location, status, author, created FROM nzm_reports' .. (#where > 0 and ' WHERE ' .. table.concat(where, ' AND ') or '')
        .. ' ORDER BY id DESC LIMIT 60', params)
end)

Action('reports:get', 'reports.view', function(me, d)
    local r = MySQL.single.await('SELECT * FROM nzm_reports WHERE id = ?', { Int(d.id) })
    if not r then return Fail('That report does not exist.') end
    unpackRow(r, 'officers', 'citizens', 'vehicles', 'tags', 'linked', 'photos')
    r.evidence = MySQL.query.await('SELECT id, label, item, type, locker, status, officer, created FROM nzm_evidence WHERE report_id = ? ORDER BY id', { r.id }) or {}
    for _, e in ipairs(r.evidence) do if e.item then e.pics = Items.Pics(e.item) end end
    r.convictions = MySQL.query.await('SELECT id, name, kind, charges, fine, jail, officer, created FROM nzm_convictions WHERE report_id = ? ORDER BY id', { r.id }) or {}
    for _, c in ipairs(r.convictions) do c.charges = Decode(c.charges) end
    r.warrants = MySQL.query.await('SELECT id, name, title, status FROM nzm_warrants WHERE report_id = ?', { r.id })
    r.bolos = MySQL.query.await('SELECT id, plate, title, status FROM nzm_bolos WHERE report_id = ?', { r.id })
    if #r.linked > 0 then
        r.linkedReports = MySQL.query.await('SELECT id, title, status FROM nzm_reports WHERE id IN (' .. Marks(r.linked) .. ')', r.linked)
    end
    r.canEdit = r.status == 'open' and (r.author_id == me.id or Can(me, 'reports.manage'))
    r.canClose = r.author_id == me.id or Can(me, 'reports.manage')
    return r
end)

Action('reports:save', 'reports.create', function(me, d)
    local title = Str(d.title, 120)
    if title == '' then return Fail('Give the report a title.') end
    local citizens, seen = {}, {}
    for _, c in ipairs(type(d.citizens) == 'table' and d.citizens or {}) do
        local id = Str(type(c) == 'table' and c.id, 80)
        if id ~= '' and not seen[id] and #citizens < 12 then
            local p = Bridge.Person(id)
            if p then seen[id] = true citizens[#citizens + 1] = { id = id, name = p.name, role = OneOf(c.role, P.roles, P.roles[1]) } end
        end
    end
    local plates = {}
    for _, v in ipairs(StrList(d.vehicles, 8, 12)) do plates[#plates + 1] = v:upper() end
    local id = Int(d.id)
    local linked = {}
    for _, l in ipairs(type(d.linked) == 'table' and d.linked or {}) do
        l = Int(l)
        if l > 0 and l ~= id and #linked < 10 and not Has(linked, l) and MySQL.scalar.await('SELECT id FROM nzm_reports WHERE id = ?', { l }) then linked[#linked + 1] = l end
    end
    local f = {
        OneOf(d.type, P.reportTypes, P.reportTypes[1]), title, Str(d.body, 12000), Str(d.location, 120), json.encode(StrList(d.officers, 12, 80)), json.encode(citizens),
        json.encode(plates), json.encode(StrList(d.tags, 8, 30)), json.encode(linked), json.encode(PhotoList(d.photos)), os.time()
    }
    if id > 0 then
        local r = MySQL.single.await('SELECT author_id, status FROM nzm_reports WHERE id = ?', { id })
        if not r then return Fail('That report does not exist.') end
        if r.status ~= 'open' then return Fail('This report is closed. Reopen it to edit.') end
        if r.author_id ~= me.id and not Can(me, 'reports.manage') then return Fail('Only the author or a supervisor can edit this.') end
        f[#f + 1] = id
        MySQL.update.await('UPDATE nzm_reports SET type = ?, title = ?, body = ?, location = ?, officers = ?, citizens = ?, vehicles = ?, tags = ?, linked = ?, photos = ?, updated = ? WHERE id = ?', f)
        Log(me, 'Report edited', ('#%d %s'):format(id, title), tostring(id))
    else
        for _, v in ipairs({ me.name, me.id, me.job, os.time() }) do f[#f + 1] = v end
        id = MySQL.insert.await([[INSERT INTO nzm_reports (type, title, body, location, officers, citizens, vehicles, tags, linked, photos, updated, author, author_id, job, created)
            VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)]], f)
        Log(me, 'Report created', ('#%d %s'):format(id, title), tostring(id))
        Webhook('records', ('Report #%d'):format(id), ('**%s**\nBy %s'):format(title, me.name))
    end
    -- a link goes both ways
    for _, l in ipairs(linked) do
        local other = Decode(MySQL.scalar.await('SELECT linked FROM nzm_reports WHERE id = ?', { l }))
        if not Has(other, id) and #other < 10 then other[#other + 1] = id MySQL.update('UPDATE nzm_reports SET linked = ? WHERE id = ?', { json.encode(other), l }) end
    end
    Push('refresh', 'reports', { service = 'police' })
    return { id = id }
end)

Action('reports:status', 'reports.create', function(me, d)
    local id = Int(d.id)
    local r = MySQL.single.await('SELECT author_id, title FROM nzm_reports WHERE id = ?', { id })
    if not r then return Fail('That report does not exist.') end
    if r.author_id ~= me.id and not Can(me, 'reports.manage') then return Fail('Only the author or a supervisor can do that.') end
    local status = d.status == 'closed' and 'closed' or 'open'
    MySQL.update.await('UPDATE nzm_reports SET status = ?, updated = ? WHERE id = ?', { status, os.time(), id })
    Log(me, status == 'closed' and 'Report closed' or 'Report reopened', ('#%d %s'):format(id, r.title), tostring(id))
    Push('refresh', 'reports', { service = 'police' })
end)

Action('reports:delete', 'reports.delete', function(me, d)
    local id = Int(d.id)
    local title = MySQL.scalar.await('SELECT title FROM nzm_reports WHERE id = ?', { id })
    if not title then return Fail('That report does not exist.') end
    if (MySQL.scalar.await('SELECT COUNT(*) FROM nzm_evidence WHERE report_id = ?', { id }) or 0) > 0 then return Fail('Move or remove its evidence first.') end
    MySQL.update.await('DELETE FROM nzm_reports WHERE id = ?', { id })
    Log(me, 'Report deleted', ('#%d %s'):format(id, title), tostring(id))
    Webhook('records', ('Report #%d deleted'):format(id), ('**%s**\nBy %s'):format(title, me.name))
    Push('refresh', 'reports', { service = 'police' })
end)

-- ═══════════════════════════════════════════════════════════
--  WARRANTS
-- ═══════════════════════════════════════════════════════════
function ActiveWarrants(limit)
    local rows = MySQL.query.await('SELECT id, identifier, name, title, status, officer, officer_id, created, expires FROM nzm_warrants WHERE ' .. live() .. ' ORDER BY id DESC LIMIT ' .. (limit or 100)) or {}
    local ids = {}
    for _, r in ipairs(rows) do if not Has(ids, r.identifier) then ids[#ids + 1] = r.identifier end end
    local marks = Marksheet(ids)
    for _, r in ipairs(rows) do r.photo = marks[r.identifier] and marks[r.identifier].photo end
    return rows
end

Action('warrants:list', 'warrants.view', function(me, d)
    if d.filter ~= 'closed' then
        local rows, out = ActiveWarrants(200), {}
        for _, r in ipairs(rows) do
            if d.filter ~= 'mine' or r.officer_id == me.id then r.officer_id = nil out[#out + 1] = r end
        end
        return out
    end
    return MySQL.query.await('SELECT id, identifier, name, title, status, officer, created, expires FROM nzm_warrants WHERE NOT (' .. live() .. ') ORDER BY id DESC LIMIT 100')
end)

Action('warrants:get', 'warrants.view', function(_, d)
    local r = MySQL.single.await('SELECT * FROM nzm_warrants WHERE id = ?', { Int(d.id) })
    if not r then return Fail('That warrant does not exist.') end
    unpackRow(r, 'charges', 'flags', 'photos')
    if r.status == 'active' and r.expires > 0 and r.expires <= os.time() then r.status = 'expired' end
    r.photo = MySQL.scalar.await('SELECT photo FROM nzm_citizens WHERE id = ?', { r.identifier })
    r.homes = Housing.Of(r.identifier)
    return r
end)

Action('warrants:create', 'warrants.create', function(me, d)
    local p = Bridge.Person(Str(d.identifier, 80))
    if not p then return Fail('Pick a citizen first.') end
    local title = Str(d.title, 120)
    if title == '' then return Fail('Give the warrant a title.') end
    local charges = ResolveCharges(d.charges)
    local id = MySQL.insert.await([[INSERT INTO nzm_warrants (identifier, name, title, body, charges, flags, photos, report_id, officer, officer_id, created, expires)
        VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)]], {
        p.id, p.name, title, Str(d.body, 3000), json.encode(charges), json.encode(StrList(d.flags, 6, 30)), json.encode(PhotoList(d.photos)), Int(d.report) > 0 and Int(d.report) or nil,
        me.name, me.id, os.time(), P.warrantDays > 0 and os.time() + P.warrantDays * 86400 or 0
    })
    Log(me, 'Warrant issued', p.name .. ': ' .. title, p.id)
    Webhook('records', 'Warrant issued', ('**%s** for %s\nBy %s'):format(title, p.name, me.name))
    Push('refresh', 'warrants', { service = 'police' })
    return { id = id }
end)

Action('warrants:close', 'warrants.manage', function(me, d)
    local r = MySQL.single.await('SELECT name, title, identifier, status FROM nzm_warrants WHERE id = ?', { Int(d.id) })
    if not r or r.status ~= 'active' then return Fail('That warrant is already closed.') end
    local status = d.status == 'served' and 'served' or 'cancelled'
    MySQL.update.await('UPDATE nzm_warrants SET status = ?, closed_by = ? WHERE id = ?', { status, me.name, Int(d.id) })
    Log(me, status == 'served' and 'Warrant served' or 'Warrant cancelled', r.name .. ': ' .. r.title, r.identifier)
    Push('refresh', 'warrants', { service = 'police' })
end)

-- ═══════════════════════════════════════════════════════════
--  BOLOS
-- ═══════════════════════════════════════════════════════════
function ActiveBolos(limit)
    local rows = MySQL.query.await('SELECT id, kind, plate, identifier, name, title, body, tags, photos, status, officer, created, expires FROM nzm_bolos WHERE ' .. live() .. ' ORDER BY id DESC LIMIT ' .. (limit or 80)) or {}
    for _, r in ipairs(rows) do unpackRow(r, 'tags', 'photos') end
    return rows
end

Action('bolos:list', 'bolos.view', function() return ActiveBolos() end)

Action('bolos:get', 'bolos.view', function(_, d)
    local r = MySQL.single.await('SELECT * FROM nzm_bolos WHERE id = ?', { Int(d.id) })
    if not r then return Fail('That BOLO does not exist.') end
    unpackRow(r, 'tags', 'photos')
    if r.status == 'active' and r.expires > 0 and r.expires <= os.time() then r.status = 'expired' end
    if r.plate then
        local v = Bridge.VehicleByPlate(r.plate)
        r.model, r.ownerName, r.ownerId = v and ModelName(v.model) or 'Not registered', v and v.ownerName, v and v.ownerId
        if #r.photos == 0 then r.carPhoto = MySQL.scalar.await('SELECT photo FROM nzm_vehicles WHERE plate = ?', { r.plate }) end
    end
    return r
end)

Action('bolos:create', 'bolos.create', function(me, d)
    local title = Str(d.title, 120)
    if title == '' then return Fail('Give the BOLO a title.') end
    local kind, plate, p = d.kind == 'person' and 'person' or 'vehicle', nil, nil
    if kind == 'vehicle' then
        plate = Plate(d.plate)
        if plate == '' then return Fail('Enter the plate.') end
    else
        p = Bridge.Person(Str(d.identifier, 80))
        if not p then return Fail('Pick a citizen first.') end
    end
    local id = MySQL.insert.await([[INSERT INTO nzm_bolos (kind, plate, identifier, name, title, body, tags, photos, report_id, officer, officer_id, created, expires)
        VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)]], {
        kind, plate, p and p.id, p and p.name, title, Str(d.body, 2000), json.encode(StrList(d.tags, 6, 30)), json.encode(PhotoList(d.photos)), Int(d.report) > 0 and Int(d.report) or nil,
        me.name, me.id, os.time(), P.boloHours > 0 and os.time() + P.boloHours * 3600 or 0
    })
    Log(me, 'BOLO issued', (plate or p.name) .. ': ' .. title, plate or p.id)
    Webhook('records', 'BOLO issued', ('**%s** (%s)\nBy %s'):format(title, plate or p.name, me.name))
    if ALPR then ALPR.Forget(plate) end
    Push('bolo:new', { id = id, title = title, plate = plate, name = p and p.name }, { service = 'police', everyone = true })
    return { id = id }
end)

Action('bolos:close', 'bolos.view', function(me, d)
    local r = MySQL.single.await('SELECT title, plate, identifier, officer_id, status FROM nzm_bolos WHERE id = ?', { Int(d.id) })
    if not r or r.status ~= 'active' then return Fail('That BOLO is already resolved.') end
    if r.officer_id ~= me.id and not Can(me, 'bolos.manage') then return Fail('Only the issuing officer or a supervisor can resolve it.') end
    MySQL.update.await('UPDATE nzm_bolos SET status = "resolved" WHERE id = ?', { Int(d.id) })
    if ALPR then ALPR.Forget(r.plate) end
    Log(me, 'BOLO resolved', r.title, r.plate or r.identifier)
    Push('refresh', 'bolos', { service = 'police' })
end)

-- ═══════════════════════════════════════════════════════════
--  EVIDENCE
-- ═══════════════════════════════════════════════════════════
local function pictured(rows)          -- the inventory's picture of the item
    for _, r in ipairs(rows or {}) do if r.item then r.pics = Items.Pics(r.item) end end
    return rows
end

Action('evidence:list', 'evidence.view', function(_, d)
    local q = Str(d.q, 60)
    if q == '' then return pictured(MySQL.query.await('SELECT id, report_id, label, item, type, locker, status, officer, created FROM nzm_evidence ORDER BY id DESC LIMIT 60')) end
    return pictured(MySQL.query.await('SELECT id, report_id, label, item, type, locker, status, officer, created FROM nzm_evidence WHERE label LIKE ? OR locker LIKE ? OR id = ? OR report_id = ? ORDER BY id DESC LIMIT 60',
        { Bridge.Like(q), Bridge.Like(q), tonumber(q) or 0, tonumber(q:match('^#(%d+)$')) or 0 }))
end)

Action('evidence:get', 'evidence.view', function(_, d)
    local r = MySQL.single.await('SELECT e.*, r.title AS report_title FROM nzm_evidence e LEFT JOIN nzm_reports r ON r.id = e.report_id WHERE e.id = ?', { Int(d.id) })
    if not r then return Fail('That exhibit does not exist.') end
    r.pics = r.item and Items.Pics(r.item)
    return unpackRow(r, 'photos', 'custody')
end)

Action('evidence:create', 'evidence.create', function(me, d)
    local label, report, it = Str(d.label, 120), Int(d.report), Items.Get(d.item)
    if label == '' and it then label = it.label end
    if label == '' then return Fail('Describe the exhibit.') end
    if report > 0 and not MySQL.scalar.await('SELECT id FROM nzm_reports WHERE id = ?', { report }) then return Fail('Report #' .. report .. ' does not exist.') end
    local locker = OneOf(d.locker, P.lockers, P.lockers[1])
    local id = MySQL.insert.await('INSERT INTO nzm_evidence (report_id, label, item, type, body, locker, photos, custody, officer, officer_id, created) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)', {
        report > 0 and report or nil, label, it and it.name or nil, OneOf(d.type, P.evidenceTypes, P.evidenceTypes[1]), Str(d.body, 2000), locker, json.encode(PhotoList(d.photos)),
        json.encode({ { by = me.name, text = 'Logged into ' .. locker, at = os.time() } }), me.name, me.id, os.time()
    })
    Log(me, 'Evidence logged', ('#%d %s'):format(id, label), tostring(id))
    Push('refresh', 'evidence', { service = 'police' })
    return { id = id }
end)

-- move, check out, return: every step stays in the chain of custody
Action('evidence:move', 'evidence.create', function(me, d)
    local id = Int(d.id)
    local r = MySQL.single.await('SELECT label, custody, status, locker FROM nzm_evidence WHERE id = ?', { id })
    if not r then return Fail('That exhibit does not exist.') end
    local text, status, locker = nil, r.status, r.locker
    if d.to == 'out' then
        if r.status == 'out' then return Fail('It is already checked out.') end
        text, status = 'Checked out' .. (Str(d.note, 120) ~= '' and ': ' .. Str(d.note, 120) or ''), 'out'
    elseif Has(P.lockers, d.to) then
        text, status, locker = 'Stored in ' .. d.to, 'stored', d.to
    else return Fail('Pick a locker.') end
    local log = Decode(r.custody)
    log[#log + 1] = { by = me.name, text = text, at = os.time() }
    MySQL.update.await('UPDATE nzm_evidence SET custody = ?, status = ?, locker = ? WHERE id = ?', { json.encode(log), status, locker, id })
    Log(me, 'Evidence moved', ('#%d %s: %s'):format(id, r.label, text), tostring(id))
end)

Action('evidence:delete', 'evidence.manage', function(me, d)
    local id = Int(d.id)
    local label = MySQL.scalar.await('SELECT label FROM nzm_evidence WHERE id = ?', { id })
    if not label then return Fail('That exhibit does not exist.') end
    MySQL.update.await('DELETE FROM nzm_evidence WHERE id = ?', { id })
    Log(me, 'Evidence destroyed', ('#%d %s'):format(id, label), tostring(id))
    Push('refresh', 'evidence', { service = 'police' })
end)

-- ═══════════════════════════════════════════════════════════
--  HOME SCREEN + CAD
-- ═══════════════════════════════════════════════════════════
Action('police:home', 'dispatch.view', function(me)
    return {
        calls = Dispatch.List(me), units = Units('police', true),
        warrants = Can(me, 'warrants.view') and ActiveWarrants(40) or {}, bolos = Can(me, 'bolos.view') and ActiveBolos(40) or {},
        chat = Can(me, 'chat.use') and ChatHistory('police', 25) or {}
    }
end, { service = 'police' })
