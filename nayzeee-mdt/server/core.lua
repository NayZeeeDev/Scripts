-- Sessions, permissions, requests and live updates. Every request from the tablet, the CAD and the browser ends up in Handle().
Staff   = {}    -- [src] = department member who is online
Viewers = {}    -- [src] = true while a tablet or CAD is open
Actions = {}
local reqs = {}

-- ═══════════════════════════════════════════════════════════
--  INPUT HELPERS   nothing from a client is used without these
-- ═══════════════════════════════════════════════════════════
function Str(v, max)
    if type(v) ~= 'string' and type(v) ~= 'number' then return '' end
    v = Trim(tostring(v):gsub('[%z\1-\8\11\12\14-\31]', ''))
    max = max or 120
    if #v > max then
        v = v:sub(1, max)
        while #v > 0 and not utf8.len(v) do v = v:sub(1, -2) end   -- never cut a letter in half
    end
    return v
end

function Int(v, min, max)
    v = tonumber(v)
    if not v or v ~= v then return min or 0 end
    v = math.floor(math.max(-2147483648, math.min(2147483647, v)))
    if min and v < min then v = min end
    if max and v > max then v = max end
    return v
end

function StrList(v, count, len)
    local out = {}
    if type(v) ~= 'table' then return out end
    for _, s in ipairs(v) do
        s = Str(s, len or 60)
        if s ~= '' and not Has(out, s) then out[#out + 1] = s end
        if #out >= (count or 10) then break end
    end
    return out
end

function Marks(list) return ('?,'):rep(#list):sub(1, -2) end
function OneOf(v, list, fallback) return Has(list, v) and v or fallback end
function Plate(v) return Str(v, 12):upper() end

function Decode(raw)
    if type(raw) ~= 'string' or raw == '' then return {} end
    local ok, v = pcall(json.decode, raw)
    return ok and type(v) == 'table' and v or {}
end

-- photos: ids of our own camera, or https links when Config.Photos.allowLinks
function PhotoRef(v)
    v = Str(v, 255)
    if v:match('^photo:%w+$') then return v end
    if Config.Photos.allowLinks and v:match('^https://[%w%-%._~:/%?#%[%]@!%$&\'%(%)%*%+,;=%%]+$') then return v end
end
function PhotoList(v)
    local out = {}
    for _, p in ipairs(type(v) == 'table' and v or {}) do
        p = PhotoRef(p)
        if p and #out < 8 then out[#out + 1] = p end
    end
    return out
end

function Fail(msg) return { __error = msg } end

-- ═══════════════════════════════════════════════════════════
--  STAFF
-- ═══════════════════════════════════════════════════════════
local function gradeNeeded(service, perm, job)
    local need = (Config.Permissions[service] or {})[perm]
    if type(need) == 'table' then
        if need[job] ~= nil then return need[job] end
        return need.default
    end
    return need
end

function Can(me, perm)
    if not perm then return true end
    if type(perm) == 'table' then perm = perm[me.service] end
    local need = perm and gradeNeeded(me.service, perm, me.job)
    if need == nil or need == false then return false end
    return me.boss or me.grade >= need
end

local function endShift(s)
    local now = os.time()
    if now - s.since < 60 then return end
    MySQL.update('UPDATE nzm_staff SET minutes = minutes + ? WHERE id = ?', { math.floor((now - s.since) / 60), s.id })
    MySQL.insert('INSERT INTO nzm_shifts (staff_id, service, started, ended) VALUES (?, ?, ?, ?)', { s.id, s.service, s.since, now })
end

local function duty(p, off, row)
    if off then return false end
    if p.duty ~= nil then return p.duty end
    return row.on_duty == nil or row.on_duty == 1 or row.on_duty == true
end

-- load or refresh one player. Returns nil when they are in no department.
function Refresh(src)
    src = tonumber(src)
    local p = src and Bridge.Player(src)
    local dept, job, off = DepartmentOf(p and p.job)
    local s = src and Staff[src]
    if not dept then
        if s then Leave(src) end
        return nil
    end
    if not s or s.id ~= p.id then
        local row = MySQL.single.await('SELECT * FROM nzm_staff WHERE id = ?', { p.id }) or {}
        s = { src = src, id = p.id, callsign = row.callsign, photo = row.photo, status = 'available', since = os.time(), onDuty = duty(p, off, row) }
        Staff[src] = s
        MySQL.insert('INSERT INTO nzm_staff (id, name, job, grade, grade_label, on_duty, seen) VALUES (?, ?, ?, ?, ?, ?, ?) ON DUPLICATE KEY UPDATE seen = VALUES(seen)',
            { p.id, p.name, job, p.grade, p.gradeLabel, s.onDuty and 1 or 0, os.time() })
    elseif p.duty ~= nil or off then
        local on = duty(p, off, {})
        if on ~= s.onDuty then SetDuty(s, on, true) end
    end
    if s.job ~= job or s.grade ~= p.grade or s.name ~= p.name then
        MySQL.update('UPDATE nzm_staff SET name = ?, job = ?, grade = ?, grade_label = ? WHERE id = ?', { p.name, job, p.grade, p.gradeLabel, p.id })
    end
    s.name, s.job, s.grade, s.gradeLabel, s.boss = p.name, job, p.grade, p.gradeLabel, p.boss
    s.service, s.short, s.blip = dept.service, dept.short, dept.blip
    local tell = s.onDuty and s.service or false
    if s.told ~= tell then s.told = tell TriggerClientEvent('nzm:duty', src, tell) end
    return s
end

function Leave(src)
    local s = Staff[src]
    if not s then return end
    if s.onDuty then endShift(s) end
    Staff[src], Viewers[src] = nil, nil
    if Dispatch then Dispatch.DropUnit(s) end
    if Remote then Remote.Drop(s.id) end
    TriggerClientEvent('nzm:duty', src, false)
    Push('units', nil, { service = s.service })
end

function SetDuty(s, on, fromFramework)
    if s.onDuty == on then return end
    if s.onDuty then endShift(s) end
    s.onDuty, s.since, s.status = on, os.time(), 'available'
    MySQL.update('UPDATE nzm_staff SET on_duty = ? WHERE id = ?', { on and 1 or 0, s.id })
    if not on and Dispatch then Dispatch.DropUnit(s) end
    if not fromFramework then Bridge.SetDuty(s.src, on) end
    s.told = on and s.service or false
    TriggerClientEvent('nzm:duty', s.src, s.told)
    Push('units', nil, { service = s.service })
end

function StaffById(id)
    for _, s in pairs(Staff) do if s.id == id then return s end end
end

function Tag(s) return s.callsign and s.callsign ~= '' and s.callsign or s.short end

-- what other people may see about a unit
function PublicUnit(s)
    return {
        id = s.id, name = s.name, callsign = s.callsign, grade = s.gradeLabel, short = s.short, service = s.service, photo = s.photo,
        status = s.status, onDuty = s.onDuty, call = s.call, x = s.x, y = s.y, heading = s.h, vehicle = s.inVeh
    }
end

function Units(service, dutyOnly)
    local out = {}
    for _, s in pairs(Staff) do
        if (not service or s.service == service) and (not dutyOnly or s.onDuty) then out[#out + 1] = PublicUnit(s) end
    end
    table.sort(out, function(a, b) return a.name < b.name end)
    return out
end

-- ═══════════════════════════════════════════════════════════
--  LIVE UPDATES
-- ═══════════════════════════════════════════════════════════
-- opts: service, everyone = also on-duty units with the tablet closed, only = src
function Push(event, payload, opts)
    opts = opts or {}
    for src, s in pairs(Staff) do
        if (not opts.service or opts.service == 'all' or s.service == opts.service) and (not opts.only or opts.only(s)) and (Viewers[src] or (opts.everyone and s.onDuty)) then
            TriggerClientEvent('nzm:live', src, event, payload)
        end
    end
    if Remote then Remote.Queue(event, payload, opts.service, opts.only) end
end

function Notify(src, kind, title, message)
    TriggerClientEvent('nzm:toast', src, kind, title, message)
end

-- ═══════════════════════════════════════════════════════════
--  LOG
-- ═══════════════════════════════════════════════════════════
function Log(me, action, subject, target)
    MySQL.insert('INSERT INTO nzm_log (service, author, author_id, action, subject, target, created) VALUES (?, ?, ?, ?, ?, ?, ?)',
        { me.service, me.name, me.id, action, Str(subject, 160), target, os.time() })
end

function Webhook(channel, title, text)
    local url = Config.Server.webhooks[channel]
    if not url or url == '' then return end
    PerformHttpRequest(url, function() end, 'POST', json.encode({
        username = Config.Server.webhookName, allowed_mentions = { parse = {} },
        embeds = { { title = title, description = text, color = 569250, timestamp = os.date('!%Y-%m-%dT%H:%M:%SZ') } }
    }), { ['Content-Type'] = 'application/json' })
end

-- ═══════════════════════════════════════════════════════════
--  REQUESTS
-- ═══════════════════════════════════════════════════════════
-- perm: nil | 'name' | { police = 'name', ems = 'name' }. opts: service, inGame (refused in the browser MDT)
function Action(name, perm, fn, opts)
    Actions[name] = { perm = perm, fn = fn, opts = opts or {} }
end

local function allowRequest(src)
    local now = GetGameTimer()
    local r = reqs[src]
    if not r or now - r.at > 5000 then r = { at = now, n = 0 } reqs[src] = r end
    r.n = r.n + 1
    return r.n <= 60
end

local cooldowns = {}
function Cooldown(key, seconds)      -- true = still waiting
    local now = os.time()
    if (cooldowns[key] or 0) > now then return true end
    cooldowns[key] = now + seconds
    return false
end
CreateThread(function()
    while true do
        Wait(300000)
        local now = os.time()
        for k, t in pairs(cooldowns) do if t <= now then cooldowns[k] = nil end end
    end
end)

function Handle(src, name, data, remote)
    if not DB.ready then return { ok = false, error = 'The MDT is still starting.' } end
    if not allowRequest(src) then return { ok = false, error = 'Slow down a little.' } end
    local a = type(name) == 'string' and Actions[name]
    if not a then return { ok = false, error = 'Unknown request.' } end
    local me = Refresh(src)
    if not me then return { ok = false, error = 'You are not in a department.', kick = true } end
    if a.opts.service and a.opts.service ~= me.service then return { ok = false, error = 'Not available for your department.' } end
    if a.opts.inGame and remote then return { ok = false, error = 'This only works in game.' } end
    if not Can(me, a.perm) then return { ok = false, error = 'Your rank does not allow that.' } end
    if Config.Open.requireDuty and not me.onDuty and name ~= 'boot' and name ~= 'duty:set' then return { ok = false, error = 'Go on duty first.' } end
    local ok, res = pcall(a.fn, me, type(data) == 'table' and data or {}, remote)
    if not ok then
        print(('^1[nayzeee-mdt] %s: %s^7'):format(name, res))
        return { ok = false, error = 'Something went wrong. The server console has the details.' }
    end
    if type(res) == 'table' and res.__error then return { ok = false, error = res.__error } end
    return { ok = true, data = res == nil and true or res }
end

RegisterNetEvent('nzm:req', function(id, name, data)
    local src = source
    if type(id) ~= 'number' then return end
    local res = Handle(src, name, data)
    if name == 'photo:get' then TriggerLatentClientEvent('nzm:res', src, 1500000, id, res)
    else TriggerClientEvent('nzm:res', src, id, res) end
end)

-- a client that just started (join or resource restart) asks who it is
RegisterNetEvent('nzm:hello', function()
    local src = source
    if not DB.ready or Cooldown('hello:' .. src, 3) then return end
    if Staff[src] then Staff[src].told = nil end
    Refresh(src)
end)

RegisterNetEvent('nzm:viewer', function(open)
    local src = source
    if Staff[src] then Viewers[src] = open == true or nil end
end)

-- ═══════════════════════════════════════════════════════════
--  LIFECYCLE
-- ═══════════════════════════════════════════════════════════
Bridge.OnLoaded(function(src) CreateThread(function() Wait(1500) if DB.ready then Refresh(src) end end) end)
Bridge.OnJob(function(src) CreateThread(function() Wait(200) if DB.ready then Refresh(src) end end) end)
Bridge.OnUnloaded(function(src) reqs[src] = nil Leave(src) end)

CreateThread(function()
    while not DB.ready do Wait(200) end
    for _, src in ipairs(GetPlayers()) do Refresh(tonumber(src)) end
    if Config.Open.item then Bridge.UsableItem(Config.Open.item, function(src) TriggerClientEvent('nzm:open', src) end) end
end)

-- vehicle names: the server only knows model hashes, one client tells it the names once
local models, askedModels = {}, nil
function ModelName(m)
    if m == nil then return 'Unknown' end
    if type(m) == 'string' and not tonumber(m) then
        return models[tostring(joaat(m) & 0xFFFFFFFF)] or (m:sub(1, 1):upper() .. m:sub(2))
    end
    return models[tostring(math.floor(tonumber(m)) & 0xFFFFFFFF)] or 'Vehicle'
end

function AskModels(src)
    if next(models) or (askedModels and Staff[askedModels]) then return end
    askedModels = src
    TriggerClientEvent('nzm:models', src)
end

RegisterNetEvent('nzm:models', function(list)
    if source ~= askedModels or type(list) ~= 'table' or next(models) then return end
    local n = 0
    for k, v in pairs(list) do
        n = n + 1
        if n > 6000 then break end
        if type(v) == 'string' and tonumber(k) then models[tostring(k)] = Str(v, 40) end
    end
end)

-- ═══════════════════════════════════════════════════════════
--  BASICS
-- ═══════════════════════════════════════════════════════════
Action('boot', nil, function(me)
    AskModels(me.src)
    local perms = {}
    for perm in pairs(Config.Permissions[me.service]) do perms[perm] = Can(me, perm) end
    local dept = Config.Departments[me.job]
    return {
        me = { id = me.id, name = me.name, callsign = me.callsign, grade = me.gradeLabel, job = me.job, onDuty = me.onDuty, status = me.status, photo = me.photo, call = me.call },
        service = me.service, dept = { label = dept.label, short = dept.short }, perms = perms,
        cfg = {
            accent = Config.Accent[me.service], currency = Config.Currency, unit = Config.SpeedUnit, statuses = Config.Statuses, map = Config.Map, codes = Config.Codes,
            photos = { enabled = Config.Photos.enabled, links = Config.Photos.allowLinks }, remote = Config.Remote.enabled, radio = Services.RadioName(),
            zones = Config.Zones.kinds, certs = Config.Certificates[me.service] or {},
            cctv = me.service == 'police' and { range = Config.CCTV.scanRange, pan = Config.CCTV.pan, fov = Config.CCTV.fov.max } or nil,
            police = me.service == 'police' and {
                reportTypes = Config.Police.reportTypes, roles = Config.Police.roles, tags = Config.Police.tags, evidenceTypes = Config.Police.evidenceTypes, templates = Config.Police.templates or {}, stops = Config.Stops, pursuit = Config.Pursuit, impound = Config.Impound,
                lockers = Config.Police.lockers, maxReduction = Config.Police.maxReduction, charges = Config.Charges, jail = Services.JailName()
            } or nil,
            ems = me.service == 'ems' and {
                hospitals = (function() local o = {} for _, h in ipairs(Config.EMS.hospitals) do o[#o + 1] = { h.id, h.label } end return o end)(),
                dispositions = Config.EMS.dispositions, injuries = Config.EMS.injuries, xray = Config.EMS.xray, fee = Config.EMS.serviceFee, fees = Config.EMS.fees or {}, plans = Config.EMS.plans, pharmacy = Catalogue()
            } or nil,
            jobs = me.service == 'police' and Can(me, 'cctv.manage') and (function()
                local out = {}
                for job, d in pairs(Config.Departments) do if d.service == 'police' then out[#out + 1] = { id = job, label = d.short } end end
                return out
            end)() or nil
        }
    }
end)

Action('duty:set', nil, function(me, d)
    if DepartmentOf((Bridge.Player(me.src) or {}).job) and select(3, DepartmentOf(Bridge.Player(me.src).job)) then
        return Fail('Clock in at your station first.')
    end
    SetDuty(me, d.on == true)
    return { onDuty = me.onDuty }
end)

Action('staff:list', 'staff.view', function(me)
    local jobs = {}
    for job, d in pairs(Config.Departments) do if d.service == me.service then jobs[#jobs + 1] = job end end
    local rows = MySQL.query.await('SELECT id, name, job, grade, grade_label, callsign, photo, minutes, seen FROM nzm_staff WHERE job IN (' .. Marks(jobs) .. ') ORDER BY grade DESC, name LIMIT 300', jobs) or {}
    local out = {}
    for _, r in ipairs(rows) do
        local s = StaffById(r.id)
        out[#out + 1] = {
            id = r.id, name = r.name, grade = r.grade_label, level = r.grade, short = (Config.Departments[r.job] or {}).short, callsign = r.callsign, photo = r.photo,
            minutes = r.minutes, seen = r.seen, online = s ~= nil, onDuty = s and s.onDuty or false, status = s and s.status
        }
    end
    return out
end)

Action('staff:update', nil, function(me, d)
    local id = Str(d.id, 80)
    local own = id == me.id
    if not own and not Can(me, 'staff.manage') then return Fail('Your rank does not allow that.') end
    local row = MySQL.single.await('SELECT job, grade FROM nzm_staff WHERE id = ?', { id })
    local dept = row and Config.Departments[row.job]
    if not dept or dept.service ~= me.service then return Fail('Not a member of your service.') end
    if not own and not me.boss and row.grade >= me.grade then return Fail('They hold your rank or higher.') end
    local call = Str(d.callsign, 12):upper()
    if call ~= '' then
        local taken = MySQL.scalar.await('SELECT name FROM nzm_staff WHERE callsign = ? AND id <> ?', { call, id })
        if taken then return Fail(call .. ' is already used by ' .. taken .. '.') end
    end
    local photo = d.photo and PhotoRef(d.photo) or nil
    MySQL.update.await('UPDATE nzm_staff SET callsign = ?, photo = COALESCE(?, photo) WHERE id = ?', { call ~= '' and call or nil, photo, id })
    local s = StaffById(id)
    if s then s.callsign = call ~= '' and call or nil s.photo = photo or s.photo end
    Log(me, 'Callsign set', call, id)
    Push('units', nil, { service = me.service })
end)

Action('log:list', { ems = 'activity.view' }, function(me)
    return MySQL.query.await('SELECT id, author, action, subject, created FROM nzm_log WHERE service = ? ORDER BY id DESC LIMIT 120', { me.service })
end)

Action('util:waypoint', nil, function(me, d)
    local x, y = tonumber(d.x), tonumber(d.y)
    if not x or not y then return Fail('No position.') end
    TriggerClientEvent('nzm:waypoint', me.src, x + 0.0, y + 0.0)
end)

-- ═══════════════════════════════════════════════════════════
--  PHOTOS
-- ═══════════════════════════════════════════════════════════
local ALPHA = 'ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnopqrstuvwxyz23456789'
function RandomId(n)
    local out = {}
    for i = 1, n do local r = math.random(#ALPHA) out[i] = ALPHA:sub(r, r) end
    return table.concat(out)
end

RegisterNetEvent('nzm:photo', function(id, data, street)
    local src = source
    local function reply(res) TriggerClientEvent('nzm:res', src, id, res) end
    if type(id) ~= 'number' then return end
    local me = Config.Photos.enabled and DB.ready and Refresh(src)
    if not me then return reply({ ok = false, error = 'Photos are off.' }) end
    if type(data) ~= 'string' or #data > 1500000 or not data:match('^data:image/jpeg;base64,[%w+/=]+$') then return reply({ ok = false, error = 'That photo could not be read.' }) end
    me.shots = me.shots or {}
    local now, recent = os.time(), {}
    for _, t in ipairs(me.shots) do if now - t < 60 then recent[#recent + 1] = t end end
    me.shots = recent
    if #recent >= Config.Photos.perMinute then return reply({ ok = false, error = 'Too many photos, wait a moment.' }) end
    recent[#recent + 1] = now
    local pid = RandomId(16)
    MySQL.insert.await('INSERT INTO nzm_photos (id, data, service, author, author_id, street, created) VALUES (?, ?, ?, ?, ?, ?, ?)',
        { pid, data, me.service, me.name, me.id, Str(street, 80), now })
    reply({ ok = true, data = { id = 'photo:' .. pid } })
end)

Action('photo:get', nil, function(me, d)
    local pid = Str(d.id, 40):match('^photo:(%w+)$')
    if not pid then return Fail('No photo.') end
    local row = MySQL.single.await('SELECT data, service, author, street, created FROM nzm_photos WHERE id = ?', { pid })
    if not row or row.service ~= me.service then return Fail('Photo not found.') end
    return row
end)

Action('photo:recent', nil, function(me)
    return MySQL.query.await('SELECT CONCAT("photo:", id) AS id, street, created FROM nzm_photos WHERE author_id = ? ORDER BY created DESC LIMIT 12', { me.id })
end)
