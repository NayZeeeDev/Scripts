-- Where the scripts from bridge/link meet the MDT: phone messages become calls, houses and weapons show up on files, alarms ring.

-- ═══════════════════════════════════════════════════════════
--  911 FROM THE PHONE
-- ═══════════════════════════════════════════════════════════
local I = Config.Integrations

local function serviceOf(company)
    company = type(company) == 'string' and company:lower() or ''
    local d = Config.Departments[company]
    return d and d.service or I.companies and I.companies[company]
end

-- somebody texted or called a department. A second message goes to the call that is already open.
local function fromPhone(o)         -- { service, src, number, text, x, y, z, hidden }
    if not DB.ready or not o.service then return end
    local me = o.src and Staff[o.src]
    if me and me.onDuty and me.service == o.service then return end           -- staff answering from the same app
    local text = Str(o.text, 400)
    for _, c in pairs(Dispatch.calls) do
        if c.source == 'phone' and c.service == o.service and ((o.src and c.callerSrc == o.src) or (o.number and c.phone == o.number)) and os.time() - c.touched < (I.followUp or 10) * 60 then
            if #c.notes >= 30 then table.remove(c.notes, 1) end
            c.notes[#c.notes + 1] = { by = 'Caller', text = text, at = os.time() }
            c.touched = os.time()
            Dispatch.Changed(c)
            return c.id
        end
    end
    if o.src and Cooldown('phone911:' .. o.src, 15) then return end
    local x, y, z = o.x, o.y, o.z
    if not x and o.src then local pos = GetEntityCoords(GetPlayerPed(o.src)) x, y, z = pos.x, pos.y, pos.z end
    if not x then return end
    local p = o.src and Bridge.Player(o.src)
    local id = Dispatch.Create({
        service = o.service, code = '911', title = o.service == 'ems' and 'Medical 911 call' or '911 call', message = text ~= '' and text or 'They called and need help.', priority = 2,
        x = x, y = y, z = z, caller = o.hidden and 'Anonymous' or p and p.name or 'Unknown caller', phone = not o.hidden and o.number or nil, source = 'phone'
    })
    local c = id and Dispatch.calls[id]
    if c and o.src then c.callerSrc = o.src Dispatch.Changed(c) end
    return id
end

-- lb-phone: the services app
AddEventHandler('lb-phone:newCompanyMessage', function(m)
    if type(m) ~= 'table' or m.sentByEmployee or (source ~= '' and tonumber(source)) then return end
    local service = serviceOf(m.company)
    if not service then return end
    CreateThread(function()
        local pos, number = m.coords, m.sender and tostring(m.sender)
        fromPhone({ service = service, src = number and Phones.Source(number), number = number, text = m.message, x = pos and pos.x, y = pos and pos.y, z = 0, hidden = m.anonymous == true })
    end)
end)

-- Quasar: the client sends it, so only the sender is trusted
for _, res in ipairs({ 'qs-smartphone', 'qs-smartphone-pro' }) do
    RegisterNetEvent(res .. ':server:sendJobAlert', function(a, b)
        local src, d = tonumber(source), type(a) == 'table' and a or type(b) == 'table' and b or {}
        local service = serviceOf(d.job or d.company or (type(b) == 'string' and b) or (type(a) == 'string' and a))
        if not src or not service or Cooldown('qsalert:' .. src, 5) then return end
        fromPhone({ service = service, src = src, number = Phones.Number(src), text = d.message or d.text or (type(a) == 'string' and a) })
    end)
end

-- npwd: real numbers people can dial
local function npwd()
    if not Started('npwd') then return end
    for number, service in pairs(I.numbers or {}) do
        pcall(function()
            exports.npwd:onCall(number, function(ctx)
                local who = ctx.incomingCaller or {}
                CreateThread(function() fromPhone({ service = service, src = tonumber(who.source), number = who.number, text = '' }) end)
                ctx.reply('Your call was passed on. Stay where you are.')
                ctx.next()
            end)
            exports.npwd:onMessage(number, function(ctx)
                local m = ctx.data or {}
                CreateThread(function() fromPhone({ service = service, src = tonumber(ctx.source), number = m.sourcePhoneNumber, text = m.message }) end)
            end)
        end)
    end
end
CreateThread(function() Wait(2000) npwd() end)
AddEventHandler('onResourceStart', function(res) if res == 'npwd' then SetTimeout(2000, npwd) end end)

-- any other phone: exports['nayzeee-mdt']:PhoneCall(source, 'police' | 'ems' | job name, message)
exports('PhoneCall', function(src, target, message)
    src = tonumber(src)
    local service = (target == 'police' or target == 'ems') and target or serviceOf(target)
    if not src or not service or not GetPlayerName(src) then return false end
    return fromPhone({ service = service, src = src, number = Phones.Number(src), text = message }) or false
end)

-- ═══════════════════════════════════════════════════════════
--  WHAT PEOPLE GET ON THEIR PHONE
-- ═══════════════════════════════════════════════════════════
Notice = {}
local function wants(kind) return Config.Integrations.phoneNotices and Config.Integrations.phoneNotices[kind] and Kit.Get('phone') ~= nil end
local function later(fn) CreateThread(function() local ok, err = pcall(fn) if not ok then print('^3[nayzeee-mdt] phone notice: ' .. tostring(err) .. '^7') end end) end

local PAID = { paid = 'It was taken from your bank account.', billed = 'You got an invoice for it.', unpaid = 'It could not be collected yet.' }
function Notice.Sentence(id, o)         -- { kind, charges, fine, jail, payment, officer }
    if not wants('fines') then return end
    later(function()
        local lines = {}
        for _, c in ipairs(o.charges) do lines[#lines + 1] = ('%s%s: %s%d'):format(c.count > 1 and c.count .. 'x ' or '', c.label, Config.Currency, c.fine) end
        lines[#lines + 1] = ''
        lines[#lines + 1] = ('Total: %s%d%s'):format(Config.Currency, o.fine, o.jail > 0 and (' and %d months'):format(o.jail) or '')
        if PAID[o.payment] and o.fine > 0 then lines[#lines + 1] = PAID[o.payment] end
        lines[#lines + 1] = 'Issued by ' .. o.officer
        Phones.Mail(id, o.kind == 'jail' and 'Your sentence' or 'You have been fined', table.concat(lines, '\n'), 'police')
    end)
end

function Notice.Impound(d)
    if not d.owner or not wants('impound') then return end
    later(function()
        local text = ('Your vehicle %s was impounded.\nReason: %s\nLot: %s\nFee: %s%d%s'):format(d.plate, d.reason ~= '' and d.reason or 'not given', d.lot, Config.Currency, d.fee,
            d.holdUntil > 0 and os.date('\nHeld until %d.%m.%Y', d.holdUntil) or '')
        Phones.Mail(d.owner, 'Your vehicle was impounded', text, 'police')
    end)
end
function Notice.Release(d)
    if not d.owner or not wants('impound') then return end
    later(function() Phones.Notify(d.owner, 'Vehicle released', ('%s is free again.'):format(d.plate)) end)
end
function Notice.Reply(c, service, text)
    if not c.callerSrc or not wants('replies') then return end
    later(function()
        local p = Bridge.Player(c.callerSrc)
        if p then Phones.Notify(p.id, service == 'ems' and 'Ambulance dispatch' or 'Police dispatch', text, c.callerSrc) end
    end)
end

-- ═══════════════════════════════════════════════════════════
--  ALARMS AND PLATE READERS OF OTHER SCRIPTS
-- ═══════════════════════════════════════════════════════════
local function fromServer() return source == '' or not tonumber(source) end       -- a player's game cannot trigger these

local function houseAlarm(o, about)
    if not fromServer() or type(o) ~= 'table' or not o.coords then return end
    CreateThread(function()
        Alerts.In({ jobs = 'police', code = '10-31', title = o.title or 'House alarm', message = about or o.message, coords = o.coords, street = o.address, priority = 1, key = 'home:' .. tostring(o.propertyId) })
    end)
end
AddEventHandler('op-housing:policeAlert', function(o) houseAlarm(o) end)
AddEventHandler('op-housing:alarm', function(o) houseAlarm(o, type(o) == 'table' and ('Alarm at %s%s'):format(tostring(o.label or 'a property'), o.reason and ', ' .. tostring(o.reason) or '') or nil) end)

-- the radar gun and plate reader of nn_policejob
AddEventHandler('nn_police:radar:plateScanned', function(src, scan)
    local me = fromServer() and DB.ready and Staff[tonumber(src)]
    if not me or type(scan) ~= 'table' or me.service ~= 'police' then return end
    CreateThread(function()
        local pos = GetEntityCoords(GetPlayerPed(me.src))
        ALPR.Seen(me, { plate = Plate(scan.plate), model = ModelName(scan.model), speed = Int(scan.speed), street = '', source = scan.antenna == 'handheld' and 'radar gun' or 'alpr', pos = pos })
    end)
end)

-- ═══════════════════════════════════════════════════════════
--  FIREARMS
-- ═══════════════════════════════════════════════════════════
local FIND = 'SELECT serial, label, model, identifier, name, status, note, author, created, updated FROM nzm_weapons'
Action('weapons:list', 'records.view', function(_, d)
    local where, p = {}, {}
    if Has(Weapons.Status, d.filter) then where[1] = 'status = ?' p[1] = d.filter end
    local q = Str(d.q, 40)
    if q ~= '' then
        where[#where + 1] = '(serial LIKE ? OR name LIKE ? OR label LIKE ?)'
        for _ = 1, 3 do p[#p + 1] = Bridge.Like(q) end
    end
    return Weapons.Pictured(MySQL.query.await(FIND .. (#where > 0 and ' WHERE ' .. table.concat(where, ' AND ') or '') .. ' ORDER BY updated DESC, serial LIMIT 80', p))
end, { service = 'police' })

-- where a gun has been: the registry, the evidence locker and reports in one list, newest first
local function history(me, w)
    local out = {}
    local function add(at, kind, text, by, open) out[#out + 1] = { at = at, kind = kind, text = text, by = by, open = open, n = #out } end
    local log = MySQL.query.await('SELECT kind, text, author, created FROM nzm_weapon_log WHERE serial = ? ORDER BY id DESC LIMIT 60', { w.serial }) or {}
    for _, r in ipairs(log) do add(r.created, r.kind, r.text, r.author) end
    if #log == 0 and w.created then add(w.created, 'registered', 'Put on file') end          -- filed before the history was kept
    if Can(me, 'evidence.view') then
        for _, e in ipairs(MySQL.query.await('SELECT id, custody FROM nzm_evidence WHERE label LIKE ? OR body LIKE ? ORDER BY id DESC LIMIT 10', { Bridge.Like(w.serial), Bridge.Like(w.serial) }) or {}) do
            local steps = Decode(e.custody)
            for i = #steps, 1, -1 do add(steps[i].at, 'evidence', ('Exhibit #%d %s'):format(e.id, (tostring(steps[i].text):gsub('^%u', string.lower))), steps[i].by, e.id) end
        end
    end
    if Can(me, 'reports.view') then
        for _, r in ipairs(MySQL.query.await('SELECT id, title, author, created FROM nzm_reports WHERE title LIKE ? OR body LIKE ? ORDER BY id DESC LIMIT 10', { Bridge.Like(w.serial), Bridge.Like(w.serial) }) or {}) do
            add(r.created, 'report', ('Named in report #%d, %s'):format(r.id, r.title), r.author, r.id)
        end
    end
    table.sort(out, function(a, b) if a.at ~= b.at then return (a.at or 0) > (b.at or 0) end return a.n < b.n end)
    for i, h in ipairs(out) do h.n = nil if i > 60 then out[i] = nil end end
    return out
end

-- everything known about one serial number
Action('weapons:get', 'records.view', function(me, d)
    local serial = Weapons.Clean(d.serial)
    if #serial < 3 then return Fail('Enter the serial number.') end
    local w = MySQL.single.await(FIND .. ' WHERE serial = ?', { serial }) or { serial = serial, status = 'unknown' }
    local other = Weapons.Outside(serial)
    if other then
        w.label, w.model = w.label or other.label, w.model or other.model
        if other.department then w.department = true end
        if w.status == 'unknown' then w.status = Has(Weapons.Status, other.status) and other.status or 'registered' w.source = other.script end
        if other.owner and not w.identifier then
            local p = Bridge.Person(other.owner)
            if p then w.identifier, w.name = p.id, p.name end
        end
    end
    if w.identifier then
        w.wanted = MySQL.scalar.await('SELECT id FROM nzm_warrants WHERE identifier = ? AND status = "active" AND (expires = 0 OR expires > ?) LIMIT 1', { w.identifier, os.time() }) ~= nil
        w.photo = MySQL.scalar.await('SELECT photo FROM nzm_citizens WHERE id = ?', { w.identifier })
    end
    if Can(me, 'evidence.view') then
        w.evidence = MySQL.query.await('SELECT id, label, item, type, status, officer, created FROM nzm_evidence WHERE label LIKE ? OR body LIKE ? ORDER BY id DESC LIMIT 10', { Bridge.Like(serial), Bridge.Like(serial) })
    end
    if Can(me, 'reports.view') then w.reports = MySQL.query.await('SELECT id, title, type, status, created FROM nzm_reports WHERE title LIKE ? OR body LIKE ? ORDER BY id DESC LIMIT 10', { Bridge.Like(serial), Bridge.Like(serial) }) end
    w.history = history(me, w)
    Weapons.Pictured({ w })
    for _, e in ipairs(w.evidence or {}) do if e.item then e.pics = Items.Pics(e.item) end end
    if not Cooldown(('weapon:%s:%s'):format(me.id, serial), 60) then Log(me, 'Checked serial', serial, serial) end
    return w
end, { service = 'police' })

Action('weapons:save', 'records.edit', function(me, d)
    local serial = Weapons.Clean(d.serial)
    if #serial < 3 then return Fail('Enter the serial number.') end
    local old = MySQL.single.await(FIND .. ' WHERE serial = ?', { serial }) or {}
    local p
    if d.identifier then
        p = Bridge.Person(Str(d.identifier, 80))
        if not p then return Fail('No record for that citizen.') end
    end
    local w = {
        serial = serial, label = d.label ~= nil and Str(d.label, 60) or old.label or 'Firearm', identifier = p and p.id or d.identifier == nil and old.identifier or nil, name = p and p.name or d.identifier == nil and old.name or nil,
        status = OneOf(d.status, Weapons.Status, old.status or 'registered'), note = d.note ~= nil and Str(d.note, 400) or old.note, by = me.name
    }
    -- picked from the inventory's list, or found by the name that was typed
    local it = Items.IsWeapon(d.model) and Items.Get(d.model)
    w.model = it and it.name or Items.FindWeapon(w.label) or w.label == old.label and old.model or nil
    Weapons.Save(w)
    if w.status ~= old.status then CreateThread(function() Weapons.Tell(serial, w.status) end) end
    Log(me, old.serial and 'Weapon updated' or 'Weapon registered', ('%s, %s'):format(serial, w.status), serial)
    Push('refresh', 'weapons', { service = 'police' })
    return { serial = serial }
end, { service = 'police' })

-- the serial numbers on the guns somebody next to you carries
Action('weapons:scan', 'records.view', function(me)
    if not me.onDuty then return Fail('Go on duty first.') end
    if Cooldown('scan:' .. me.id, 4) then return Fail('Wait a moment.') end
    local here, near, best = GetEntityCoords(GetPlayerPed(me.src)), nil, 3.0
    for _, p in ipairs(GetPlayers()) do
        local src = tonumber(p)
        if src ~= me.src then
            local far = #(GetEntityCoords(GetPlayerPed(src)) - here)
            if far <= best then near, best = src, far end
        end
    end
    if not near then return Fail('Nobody is close enough.') end
    local them = Bridge.Player(near)
    local list = Weapons.On(near)
    for _, w in ipairs(list) do
        if w.serial then
            local r = MySQL.single.await('SELECT status, name FROM nzm_weapons WHERE serial = ?', { w.serial })
            local other = not r and Weapons.Outside(w.serial)
            w.status = r and r.status or other and (Has(Weapons.Status, other.status) and other.status or 'registered') or 'unknown'
            w.owner = r and r.name or w.registered
            -- found on somebody: part of the history, once in ten minutes
            if not Cooldown(('found:%s:%s'):format(w.serial, them and them.id or near), 600) then Weapons.Note(w.serial, 'found', 'Carried by ' .. (them and them.name or 'an unknown person'), me.name) end
        else w.status = 'no serial' end
    end
    for _, w in ipairs(list) do w.pics, w.image = Items.Pics(w.name, w.image), nil end
    Notify(near, 'info', 'Police', me.name .. ' checks your weapons.')
    Log(me, 'Weapons checked', them and them.name or 'Unknown', them and them.id)
    return { name = them and them.name, id = them and them.id, weapons = list }
end, { service = 'police', inGame = true })

exports('RegisterWeapon', function(o)
    local serial = type(o) == 'table' and Weapons.Clean(o.serial) or ''
    if #serial < 3 or not DB.ready then return false end
    local p = o.identifier and Bridge.Person(o.identifier)
    Weapons.Save({ serial = serial, label = Str(o.label or 'Firearm', 60), model = Items.IsWeapon(o.model) and Str(o.model, 60) or Items.FindWeapon(o.label or ''), identifier = p and p.id, name = p and p.name, status = OneOf(o.status, Weapons.Status, 'registered'), note = Str(o.note, 400), by = Str(o.by or 'Weapon shop', 80), sold = o.by == nil })
    return true
end)
exports('GetWeapon', function(serial) return DB.ready and MySQL.single.await(FIND .. ' WHERE serial = ?', { Weapons.Clean(serial) }) or nil end)
exports('GetHomes', function(identifier) return Housing.Of(identifier) end)

-- ═══════════════════════════════════════════════════════════
CreateThread(function()
    while not DB.ready do Wait(500) end
    Wait(4000)
    local names = {}
    for _, kind in ipairs({ 'phone', 'garage', 'housing', 'ambulance', 'inventory', 'police' }) do
        for _, a in ipairs(kind == 'housing' and Kit.All(kind) or { Kit.Get(kind) }) do if not a.always then names[#names + 1] = a.name end end
    end
    if #names > 0 then print('^5[nayzeee-mdt]^7 Works with ' .. table.concat(names, ', ') .. '. Type mdtcheck to test them.') end
end)
