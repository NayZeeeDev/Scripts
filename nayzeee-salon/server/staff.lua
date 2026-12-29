-- Hiring, clocking in, skills, and everything the reception desk shows.

local SKILLS = { 'colouring', 'cutting', 'styling', 'manicure' }
local TRAINS = { cut = { 'cutting', 'styling' }, dye = { 'colouring', 'styling' }, nails = { 'manicure' } }

function S.staffRow(sal, src) return sal.staff[S.ids[src] or ''] end

local function fresh(id, name, percent, portrait)
    return { identifier = id, name = name, percent = percent, portrait = portrait, colouring = 0, cutting = 0, styling = 0, manicure = 0, served = 0 }
end

--- Owners get a row too, so their skills are kept. Made the first time they clock in.
local function ensureOwnerRow(sal, src)
    local id = S.ids[src]
    if sal.staff[id] then return end
    sal.staff[id] = fresh(id, S.names[src], 100)
    MySQL.insert('INSERT IGNORE INTO nzsalon_staff (salon, identifier, name, percent) VALUES (?, ?, ?, 100)', { sal.id, id, S.names[src] })
end

function S.levelFor(sal, src, kind)
    local row = S.staffRow(sal, src)
    return row and Logic.level(row[TRAINS[kind][1]]) or 1
end

function S.addSkill(sal, src, kind, score)
    local row = S.staffRow(sal, src)
    if not row then return end
    local xp = Logic.round(Config.Staff.xpPerService * score / 100)
    for i, skill in ipairs(TRAINS[kind]) do row[skill] = row[skill] + (i == 1 and xp or math.floor(xp / 2)) end
    row.served = row.served + 1
    MySQL.update('UPDATE nzsalon_staff SET colouring = ?, cutting = ?, styling = ?, manicure = ?, served = ? WHERE salon = ? AND identifier = ?',
        { row.colouring, row.cutting, row.styling, row.manicure, row.served, sal.id, row.identifier })
end

--- The stylist's share of each service. The owner keeps their own work whole.
function S.percentFor(sal, src)
    if sal.owner == nil or S.isOwner(sal, src) then return 100 end
    local row = S.staffRow(sal, src)
    return row and row.percent or 100
end

function S.clock(sal, src, on)
    if on then
        S.duty[src] = sal
    else
        S.dropCarry(src)
        if sal.vac.holder == src then S.releaseVac(sal) end
        S.duty[src] = nil
        if sal.shift and S.dutyCount(sal) == 0 then S.closeShift(sal) end
    end
    Player(src).state:set('nzDuty', on and sal.id or nil, true)
end

RPC.on('staff:clock', { near = 'reception' }, function(src, _, sal)
    if not S.isStaff(sal, src) then return nil, 'You do not work here yet. Apply from the Work Here tab.' end
    if S.sessions[src] then return nil, 'Finish with your client first.' end
    if S.duty[src] and S.duty[src] ~= sal then return nil, 'You are still clocked in at your other salon.' end
    if S.isOwner(sal, src) then ensureOwnerRow(sal, src) end
    S.clock(sal, src, S.duty[src] == nil)
    return { duty = S.duty[src] ~= nil }
end)

-- Applications ---------------------------------------------------------------
local function validPhoto(p)
    return p == nil or (type(p) == 'string' and #p <= Config.Staff.portraitMaxBytes and p:match('^data:image/%a+;base64,[%w+/=]+$') ~= nil)
end

RPC.on('staff:apply', { near = 'reception' }, function(src, d, sal)
    local id, C = S.ids[src], Config.Staff
    if S.isStaff(sal, src) then return nil, 'You already work here.' end
    if sal.owner == nil then return nil, 'The salon has no owner to read applications yet.' end
    if sal.apps[id] then return nil, 'Your application is already with the owner.' end
    if not Logic.int(d.percent, C.minPercent, C.maxPercent) then return nil, ('Pick a commission from %d%% to %d%%.'):format(C.minPercent, C.maxPercent) end
    if type(d.note) ~= 'string' or #d.note > C.noteLength then return nil, ('Keep the note under %d characters.'):format(C.noteLength) end
    if not validPhoto(d.portrait) then return nil, 'That portrait could not be used. Take it again.' end
    local row = { identifier = id, name = S.names[src], percent = d.percent, note = d.note, portrait = d.portrait }
    sal.apps[id] = row
    row.id = MySQL.insert.await("INSERT INTO nzsalon_applications (salon, identifier, name, percent, note, portrait) VALUES (?, ?, ?, ?, ?, NULLIF(?, ''))",
        { sal.id, id, row.name, d.percent, d.note, d.portrait or '' })
    local owner = S.srcOf(sal.owner)
    if owner then S.toast(owner, ('%s applied to work at your salon.'):format(row.name)) end
    return true
end)

RPC.on('staff:decide', { owner = true, near = 'reception' }, function(_, d, sal)
    local a
    for _, row in pairs(sal.apps) do if row.id ~= nil and row.id == d.id then a = row end end
    if not a then return nil, 'That application was withdrawn.' end
    sal.apps[a.identifier] = nil
    MySQL.update('DELETE FROM nzsalon_applications WHERE id = ?', { a.id })
    local them = S.srcOf(a.identifier)
    if d.accept == true then
        sal.staff[a.identifier] = fresh(a.identifier, a.name, a.percent, a.portrait)
        MySQL.insert.await("INSERT INTO nzsalon_staff (salon, identifier, name, percent, portrait) VALUES (?, ?, ?, ?, NULLIF(?, ''))",
            { sal.id, a.identifier, a.name, a.percent, a.portrait or '' })
        if them then S.toast(them, ('You are hired at %d%% commission. Clock in at reception.'):format(a.percent)) end
    elseif them then
        S.toast(them, 'The salon turned down your application.')
    end
    return true
end)

RPC.on('staff:fire', { owner = true, near = 'reception' }, function(_, d, sal)
    local row = type(d.identifier) == 'string' and sal.staff[d.identifier]
    if not row or d.identifier == sal.owner then return nil, 'That person does not work here.' end
    local them = S.srcOf(d.identifier)
    if them and S.sessions[them] and S.sessions[them].sal == sal then return nil, 'They are with a client. Try again when they finish.' end
    if them and S.duty[them] == sal then S.clock(sal, them, false) end
    sal.staff[d.identifier] = nil
    MySQL.update('DELETE FROM nzsalon_staff WHERE salon = ? AND identifier = ?', { sal.id, d.identifier })
    if them then S.toast(them, 'You no longer work at the salon.') end
    return true
end)

-- Desk ------------------------------------------------------------------------
RPC.on('desk:open', { near = 'reception' }, function(src, _, sal)
    local id, owner = S.ids[src], S.isOwner(sal, src)
    local out = {
        owner = owner, staff = S.isStaff(sal, src), duty = S.duty[src] == sal, open = sal.shift ~= nil, hasOwner = sal.owner ~= nil,
        onDuty = S.dutyCount(sal), bank = Bridge.bank(src), canOrder = S.canOrder(sal, src), percent = S.percentFor(sal, src),
        submitted = sal.apps[id] ~= nil, apps = {}, team = {}, bookings = {},
    }
    if out.staff then
        out.deliveries = S.deliveries(sal)
        for _, r in pairs(sal.staff) do
            local them, skills = S.srcOf(r.identifier), {}
            for i, k in ipairs(SKILLS) do
                local l, base = Logic.level(r[k]), Config.Staff.xpBase
                local from, to = (l - 1) ^ 2 * base, l ^ 2 * base
                skills[i] = { l, l >= Config.Staff.maxLevel and 100 or Logic.round(Logic.clamp((r[k] - from) / (to - from), 0, 1) * 100) }
            end
            out.team[#out.team + 1] = {
                identifier = owner and r.identifier or nil, name = r.name, owner = r.identifier == sal.owner, you = r.identifier == id,
                percent = (owner or r.identifier == id) and r.percent or nil, portrait = r.portrait, served = r.served,
                duty = them ~= nil and S.duty[them] == sal, skills = skills,
            }
        end
        table.sort(out.team, function(a, b) return a.name < b.name end)
    end
    if owner then
        for _, a in pairs(sal.apps) do if a.id then out.apps[#out.apps + 1] = { id = a.id, name = a.name, percent = a.percent, note = a.note, portrait = a.portrait } end end
        table.sort(out.apps, function(a, b) return a.id < b.id end)
    end
    if S.duty[src] == sal then
        for cust, b in pairs(S.bookings) do
            if b.sal == sal and b.status == 'waiting' and cust ~= src then out.bookings[#out.bookings + 1] = { id = cust, name = b.name, kind = b.kind, req = b.req, price = b.price } end
        end
    end
    local mine = S.bookings[src]
    if mine and mine.status == 'waiting' and mine.sal == sal then out.booking = { kind = mine.kind, req = mine.req, price = mine.price } end
    return out
end)

--- The owner's books: the last two weeks by day, pay by person, latest entries.
RPC.on('owner:report', { owner = true, near = 'reception' }, function(_, _, sal)
    local who = { sal.id, sal.owner }
    local days = MySQL.query.await([[SELECT DATE_FORMAT(created_at, '%Y-%m-%d') AS day, SUM(amount) AS amount FROM nzsalon_ledger
        WHERE salon = ? AND identifier = ? AND kind <> 'refund' AND created_at >= CURDATE() - INTERVAL 13 DAY GROUP BY day ORDER BY day]], who)
    local pay = MySQL.query.await([[SELECT identifier, SUM(IF(kind = 'service', amount, 0)) AS share, SUM(IF(kind = 'tip', amount, 0)) AS tips, SUM(kind = 'service') AS n FROM nzsalon_ledger
        WHERE salon = ? AND kind IN ('service', 'tip') AND created_at >= CURDATE() - INTERVAL 13 DAY GROUP BY identifier ORDER BY share DESC]], { sal.id })
    local log = MySQL.query.await([[SELECT identifier, kind, service, amount, paid, DATE_FORMAT(created_at, '%d %b %H:%i') AS at FROM nzsalon_ledger
        WHERE salon = ? AND kind <> 'refund' ORDER BY id DESC LIMIT 30]], { sal.id })
    local function name(id) return id == sal.owner and 'You' or sal.staff[id] and sal.staff[id].name or 'Former staff' end
    for _, list in ipairs({ pay, log }) do for _, r in ipairs(list) do r.name, r.identifier = name(r.identifier), nil end end
    return { today = os.date('%Y-%m-%d'), days = days, pay = pay, log = log }
end)
