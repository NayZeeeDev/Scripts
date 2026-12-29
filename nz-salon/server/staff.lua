-- Hiring, clocking in, skills, and everything the reception panel shows.

local skillOf = { cut = { 'cutting', 'styling' }, dye = { 'colouring', 'styling' }, nails = { 'manicure' }, lash = { 'esthetics' }, facial = { 'esthetics' } }
local SKILLS = { 'colouring', 'cutting', 'styling', 'manicure', 'esthetics' }
local function fresh(row) for _, k in ipairs(SKILLS) do row[k] = row[k] or 0 end; row.served = row.served or 0; return row end

function S.staffRow(src) return S.staff[S.ids[src] or ''] end

--- Owners get a row too, so their skills and results are kept. It is created
--- the first time they clock in.
local function ensureOwnerRow(src)
    local id = S.ids[src]
    if S.staff[id] then return end
    S.staff[id] = fresh({ identifier = id, name = S.names[src], percent = 100 })
    MySQL.insert('INSERT IGNORE INTO nz_salon_staff (identifier, name, percent) VALUES (?, ?, 100)', { id, S.names[src] })
end

function S.levelFor(src, kind)
    local row = S.staffRow(src)
    return row and Logic.level(row[skillOf[kind][1]]) or 1
end

function S.addSkill(src, kind, score)
    local row = S.staffRow(src)
    if not row then return end
    local xp = Logic.round(Config.Staff.xpPerService * score / 100)
    for i, skill in ipairs(skillOf[kind]) do row[skill] = row[skill] + (i == 1 and xp or math.floor(xp / 2)) end
    row.served = row.served + 1
    MySQL.update('UPDATE nz_salon_staff SET colouring = ?, cutting = ?, styling = ?, manicure = ?, esthetics = ?, served = ? WHERE identifier = ?',
        { row.colouring, row.cutting, row.styling, row.manicure, row.esthetics, row.served, row.identifier })
end

function S.percentFor(src)
    if S.owner == nil or S.isOwner(src) then return 100 end
    local row = S.staffRow(src)
    return row and row.percent or 100
end

function S.clock(src, on)
    if on then
        S.duty[src] = true
    else
        S.dropCarry(src)
        if S.vac.holder == src then S.releaseVac() end
        S.duty[src] = nil
        if S.shift and S.dutyCount() == 0 then S.closeShift() end
    end
    Player(src).state:set('nzDuty', on or nil, true)
end

RPC.on('staff:clock', { near = 'reception' }, function(src)
    if not S.isStaff(src) then return nil, 'You do not work here yet. Apply from the Work here tab.' end
    if S.sessions[src] then return nil, 'Finish with your client first.' end
    if S.isOwner(src) then ensureOwnerRow(src) end
    S.clock(src, not S.duty[src])
    return { duty = S.duty[src] == true }
end)

-- Applications ---------------------------------------------------------------
function S.validPhoto(p, max)
    return p == nil or (type(p) == 'string' and #p <= max and p:match('^data:image/%a+;base64,[%w+/=]+$') ~= nil)
end

RPC.on('staff:apply', { near = 'reception' }, function(src, d)
    local id, C = S.ids[src], Config.Staff
    if S.isStaff(src) then return nil, 'You already work here.' end
    if S.owner == nil then return nil, 'The salon has no owner to read applications yet.' end
    if S.apps[id] then return nil, 'Your application is already with the owner.' end
    if not Logic.int(d.percent, C.minPercent, C.maxPercent) then return nil, ('Pick a share from %d%% to %d%%.'):format(C.minPercent, C.maxPercent) end
    if type(d.note) ~= 'string' or #d.note > C.noteLength then return nil, ('Keep the note under %d characters.'):format(C.noteLength) end
    if not S.validPhoto(d.portrait, C.portraitMaxBytes) then return nil, 'That photo could not be used. Take it again.' end
    S.apps[id] = { identifier = id, name = S.names[src], percent = d.percent, note = d.note, portrait = d.portrait }
    MySQL.insert.await('INSERT INTO nz_salon_applications (identifier, name, percent, note, portrait) VALUES (?, ?, ?, ?, NULLIF(?, \'\'))',
        { id, S.names[src], d.percent, d.note, d.portrait or '' })
    local owner = S.srcOf(S.owner)
    if owner then S.toast(owner, ('%s applied to work at the salon.'):format(S.names[src])) end
    return true
end)

local function removeApp(id)
    S.apps[id] = nil
    MySQL.update('DELETE FROM nz_salon_applications WHERE identifier = ?', { id })
end

RPC.on('staff:withdraw', {}, function(src)
    if not S.apps[S.ids[src]] then return nil, 'You have no open application.' end
    removeApp(S.ids[src])
    return true
end)

RPC.on('staff:decide', { owner = true }, function(_, d)
    local a = type(d.identifier) == 'string' and S.apps[d.identifier]
    if not a then return nil, 'That application was withdrawn.' end
    removeApp(a.identifier)
    local them = S.srcOf(a.identifier)
    if d.accept == true then
        S.staff[a.identifier] = fresh({ identifier = a.identifier, name = a.name, percent = a.percent, portrait = a.portrait })
        MySQL.insert.await('INSERT INTO nz_salon_staff (identifier, name, percent, portrait) VALUES (?, ?, ?, NULLIF(?, \'\'))',
            { a.identifier, a.name, a.percent, a.portrait or '' })
        if them then S.toast(them, ('You are hired at %d%% per client. Clock in at reception.'):format(a.percent), 'good') end
    elseif them then
        S.toast(them, 'The salon turned down your application.')
    end
    return true
end)

RPC.on('staff:fire', { owner = true }, function(src, d)
    local row = type(d.identifier) == 'string' and S.staff[d.identifier]
    if not row or d.identifier == S.owner then return nil, 'That person does not work here.' end
    local them = S.srcOf(d.identifier)
    if them and S.sessions[them] then return nil, 'They are with a client. Try again when they finish.' end
    if them and S.duty[them] then S.clock(them, false) end
    S.staff[d.identifier] = nil
    MySQL.update('DELETE FROM nz_salon_staff WHERE identifier = ?', { d.identifier })
    if them then S.toast(them, 'You no longer work at the salon.') end
    return true
end)

-- Panel ----------------------------------------------------------------------
RPC.on('desk:open', { near = 'reception' }, function(src)
    local id, owner = S.ids[src], S.isOwner(src)
    local out = {
        owner = owner, staff = S.isStaff(src), duty = S.duty[src] == true, hasOwner = S.owner ~= nil,
        ownerName = S.ownerName, open = S.shift ~= nil, onDuty = S.dutyCount(), bank = Bridge.bank(src),
        canOrder = owner or (S.owner == nil and S.isStaff(src)),
        percent = S.percentFor(src), team = {}, apps = {}, bookings = {}, queue = {}, booking = nil, application = nil,
        visits = S.visits(id), every = Config.Loyalty.every, loyaltyOff = Config.Loyalty.off,
        serving = next(S.sessions) ~= nil, deliveries = S.isStaff(src) and S.deliveries() or nil,
    }
    for _, r in pairs(S.staff) do
        local them = S.srcOf(r.identifier)
        out.team[#out.team + 1] = {
            identifier = owner and r.identifier or nil, name = r.name, owner = r.identifier == S.owner,
            percent = (owner or r.identifier == id) and r.percent or nil, portrait = r.portrait, served = r.served,
            duty = them ~= nil and S.duty[them] == true, you = r.identifier == id,
            skills = {}, xp = {},   -- level, and how far along to the next
        }
        for _, k in ipairs(SKILLS) do
            local l, X = Logic.level(r[k]), Config.Staff
            local from, to = (l - 1) ^ 2 * X.xpBase, l ^ 2 * X.xpBase
            out.team[#out.team].skills[k] = l
            out.team[#out.team].xp[k] = l >= X.maxLevel and 1.0 or Logic.clamp(((r[k] or 0) - from) / (to - from), 0.0, 1.0)
        end
    end
    if owner then for _, a in pairs(S.apps) do out.apps[#out.apps + 1] = a end end
    if S.duty[src] then
        for cust, b in pairs(S.bookings) do
            if b.status == 'waiting' and cust ~= src then
                out.bookings[#out.bookings + 1] = { id = cust, name = b.name, items = b.items, price = b.held, bundle = b.bundle }
            end
        end
        for _, c in pairs(S.clients) do
            if c.status == 'waiting' then
                out.queue[#out.queue + 1] = { id = c.id, name = c.name, items = c.items, patience = c.patience, seat = c.seat,
                    waited = math.floor((GetGameTimer() - c.at) / 1000), price = S.itemsPrice(c.items) }
            end
        end
    end
    local mine = S.bookings[src]
    if mine and mine.items then out.booking = { items = mine.items, price = mine.held, status = mine.status, bundle = mine.bundle } end
    out.application = S.apps[id]
    return out
end)

-- Owner's reports: money by day, pay by person, latest entries ----------------------
RPC.on('owner:report', { owner = true }, function()
    local days = MySQL.query.await([[SELECT DATE_FORMAT(created_at, '%Y-%m-%d') AS day, SUM(gross + tip) AS taken, SUM(owner_cut) AS owner, SUM(kind NOT IN ('retail', 'kiosk')) AS served
        FROM nz_salon_log WHERE created_at >= CURDATE() - INTERVAL 13 DAY GROUP BY day ORDER BY day]])
    local kinds = MySQL.query.await('SELECT kind, SUM(gross + tip) AS taken, COUNT(*) AS n FROM nz_salon_log WHERE created_at >= CURDATE() - INTERVAL 13 DAY GROUP BY kind ORDER BY taken DESC')
    local pay = MySQL.query.await([[SELECT stylist, SUM(stylist_cut) AS cut, SUM(tip) AS tips, COUNT(*) AS n, AVG(NULLIF(score, 0)) AS score FROM nz_salon_log
        WHERE stylist <> '' AND created_at >= CURDATE() - INTERVAL 13 DAY GROUP BY stylist ORDER BY cut DESC]])
    local log = MySQL.query.await("SELECT stylist, kind, score, gross, tip, stylist_cut, owner_cut, DATE_FORMAT(created_at, '%d %b %H:%i') AS at FROM nz_salon_log ORDER BY id DESC LIMIT 40")
    local function name(id) return S.staff[id] and S.staff[id].name or (id == '' and '') or 'Former staff' end
    for _, r in ipairs(pay) do r.name, r.stylist = name(r.stylist), nil end
    for _, r in ipairs(log) do r.name, r.stylist = name(r.stylist), nil end
    local away = MySQL.query.await("SELECT settled AS amount, DATE_FORMAT(settled_at, '%d %b %H:%i') AS at FROM nz_salon_pending WHERE identifier = ? AND settled > 0", { S.owner })[1]
    return { today = os.date('%Y-%m-%d'), days = days, kinds = kinds, pay = pay, log = log, away = away }
end)
