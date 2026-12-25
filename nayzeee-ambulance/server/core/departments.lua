--[[
    Departments, ranks, permissions and points (data + API; the Department Manager UI is server/modules/manager.lua).

      EMS.Dept.All() -> { [id] = dept }        dept = { id, name, label, job, ranks = { { grade, name, perms } }, settings }
      EMS.Dept.Get(id)                         EMS.Dept.OfJob(jobName) -> dept | nil
      EMS.Dept.Of(src) -> dept, rank           the department of an on-duty medic (nil otherwise)
      EMS.Dept.Save(data) -> id | nil, err     create (no id) or update          EMS.Dept.Delete(id)
      EMS.Can(src, perm) -> bool               on duty + rank permission; police get Config.PolicePerms; admins everything
      EMS.IsMedic(src) -> bool                 on-duty medic                      EMS.Medics() -> { src, ... } on duty

      EMS.Points.All() -> { [id] = point }     point = { id, department, type, label, coords (vector3), heading, data }
      EMS.Points.Get(id)                       EMS.Points.Save(data) -> id        EMS.Points.Delete(id)
      EMS.Points.Near(coords, type, dist) -> point | nil, distance
      EMS.Points.Check(src, id, type, dist) -> point | nil       the player really stands there (server side check)

    Bus: 'points:changed', 'departments:changed'. Clients get everything through the 'ems:points' event / callback.
]]

EMS.Dept, EMS.Points = {}, {}
local U = EMS.Util
local depts, points = {}, {}

-- ── departments ─────────────────────────────────────────────────────────────

local function decode(s) local ok, v = pcall(json.decode, s or 'null') return ok and v or nil end

function EMS.Dept.All() return depts end
function EMS.Dept.Get(id) return depts[tonumber(id) or -1] end

function EMS.Dept.OfJob(job)
    local first
    for _, d in pairs(depts) do
        if d.job == job then return d end
        if not d.job or d.job == '' then first = first or d end
    end
    return first
end

local function rankOf(dept, grade)
    local best
    for _, r in ipairs(dept and dept.ranks or Config.DefaultRanks) do
        if r.grade <= grade and (not best or r.grade > best.grade) then best = r end
    end
    return best
end

function EMS.IsMedic(src)
    if not Bridge.IsMedic(src) then return false end
    return not Config.Jobs.requireDuty or Bridge.IsOnDuty(src)
end

function EMS.Dept.Of(src)
    if not Bridge.IsMedic(src) then return nil end
    local job = Bridge.GetJob(src)
    local grade = job and (type(job.grade) == 'table' and job.grade.level or tonumber(job.grade)) or 0
    local dept = job and EMS.Dept.OfJob(job.name) or nil
    return dept, rankOf(dept, grade)
end

function EMS.Can(src, perm)
    if EMS.IsMedic(src) then
        local _, rank = EMS.Dept.Of(src)
        if rank and U.has(rank.perms, perm) then return true end
    end
    if U.has(Config.PolicePerms, perm) and Bridge.IsPolice(src) then return true end
    return Bridge.IsAdmin(src)
end

function EMS.Medics()
    local out = {}
    for _, id in ipairs(GetPlayers()) do
        local src = tonumber(id)
        if EMS.IsMedic(src) then out[#out + 1] = src end
    end
    return out
end

local function cleanRanks(ranks)
    local out, seen = {}, {}
    for _, r in ipairs(type(ranks) == 'table' and ranks or Config.DefaultRanks) do
        local grade = U.num(r.grade, 0, 50)
        local name = U.str(r.name, 32)
        if grade and name and not seen[grade] and #out < 20 then
            seen[grade] = true
            local perms = {}
            for _, p in ipairs(type(r.perms) == 'table' and r.perms or {}) do
                if U.has(Config.Permissions, p) then perms[#perms + 1] = p end
            end
            out[#out + 1] = { grade = math.floor(grade), name = name, perms = perms }
        end
    end
    table.sort(out, function(a, b) return a.grade < b.grade end)
    return out
end

function EMS.Dept.Save(data)
    local label = U.str(data.label, 64)
    local name = U.str(data.name, 48)
    if not label or not name or not name:match('^[%w_]+$') then return nil, 'bad_name' end
    name = name:lower()
    local id = tonumber(data.id)
    for _, d in pairs(depts) do if d.name == name and d.id ~= id then return nil, 'name_taken' end end
    local dept = { name = name, label = label, job = U.str(data.job, 48), ranks = cleanRanks(data.ranks),
        settings = type(data.settings) == 'table' and data.settings or {} }
    if id then
        if not depts[id] then return nil, 'not_found' end
        MySQL.update.await('UPDATE ems_departments SET name = ?, label = ?, job = ?, ranks = ?, settings = ? WHERE id = ?',
            { dept.name, dept.label, dept.job, json.encode(dept.ranks), json.encode(dept.settings), id })
    else
        id = MySQL.insert.await('INSERT INTO ems_departments (name, label, job, ranks, settings) VALUES (?, ?, ?, ?, ?)',
            { dept.name, dept.label, dept.job, json.encode(dept.ranks), json.encode(dept.settings) })
        if not id then return nil, 'database' end
    end
    dept.id = id
    depts[id] = dept
    EMS.Bus.Emit('departments:changed')
    return id
end

function EMS.Dept.Delete(id)
    id = tonumber(id)
    if not depts[id or -1] then return false end
    MySQL.update.await('DELETE FROM ems_departments WHERE id = ?', { id })
    depts[id] = nil
    for pid, p in pairs(points) do if p.department == id then points[pid] = nil end end
    EMS.Bus.Emit('departments:changed')
    EMS.Points.Push()
    return true
end

-- ── points ──────────────────────────────────────────────────────────────────

local function pack(p)
    return { id = p.id, department = p.department, type = p.type, label = p.label,
        x = p.coords.x, y = p.coords.y, z = p.coords.z, h = p.heading, data = p.data }
end

function EMS.Points.Pack()
    local out = {}
    for _, p in pairs(points) do out[#out + 1] = pack(p) end
    return out
end

function EMS.Points.Push(target)
    if not target then EMS.Bus.Emit('points:changed') end
    TriggerClientEvent('ems:points', target or -1, EMS.Points.Pack())
end

function EMS.Points.All() return points end
function EMS.Points.Get(id) return points[tonumber(id) or -1] end

function EMS.Points.Near(coords, kind, dist)
    local best, bestD
    for _, p in pairs(points) do
        if not kind or p.type == kind then
            local d = #(p.coords - coords)
            if d <= (dist or 5.0) and (not bestD or d < bestD) then best, bestD = p, d end
        end
    end
    return best, bestD
end

function EMS.Points.Check(src, id, kind, dist)
    local p = EMS.Points.Get(id)
    if not p or (kind and p.type ~= kind) then return nil end
    local ped = GetPlayerPed(src)
    if not ped or ped == 0 or #(GetEntityCoords(ped) - p.coords) > (dist or 4.0) then return nil end
    return p
end

function EMS.Points.Save(data)
    local def = Config.Points[data.type]
    local x, y, z, h = U.num(data.x, -20000, 20000), U.num(data.y, -20000, 20000), U.num(data.z, -2000, 5000), U.num(data.h, -720, 720)
    local dept = EMS.Dept.Get(data.department)
    if not def or not dept or not (x and y and z) then return nil, 'bad_point' end
    local extra = type(data.data) == 'table' and data.data or {}
    local p = { department = dept.id, type = data.type, label = U.str(data.label, 64), coords = vector3(x, y, z),
        heading = (h or 0.0) % 360.0, data = extra }
    local id = tonumber(data.id)
    if id then
        if not points[id] then return nil, 'not_found' end
        MySQL.update.await('UPDATE ems_points SET department = ?, type = ?, label = ?, x = ?, y = ?, z = ?, h = ?, data = ? WHERE id = ?',
            { p.department, p.type, p.label, x, y, z, p.heading, json.encode(extra), id })
    else
        id = MySQL.insert.await('INSERT INTO ems_points (department, type, label, x, y, z, h, data) VALUES (?, ?, ?, ?, ?, ?, ?, ?)',
            { p.department, p.type, p.label, x, y, z, p.heading, json.encode(extra) })
        if not id then return nil, 'database' end
    end
    p.id = id
    points[id] = p
    EMS.Points.Push()
    return id
end

function EMS.Points.Delete(id)
    id = tonumber(id)
    if not points[id or -1] then return false end
    MySQL.update.await('DELETE FROM ems_points WHERE id = ?', { id })
    points[id] = nil
    EMS.Points.Push()
    return true
end

lib.callback.register('ems:points', function() EMS.DB.Ready() return EMS.Points.Pack() end)

EMS.Bus.On('db:ready', function()
    for _, r in ipairs(MySQL.query.await('SELECT * FROM ems_departments') or {}) do
        depts[r.id] = { id = r.id, name = r.name, label = r.label, job = r.job, ranks = cleanRanks(decode(r.ranks)), settings = decode(r.settings) or {} }
    end
    for _, r in ipairs(MySQL.query.await('SELECT * FROM ems_points') or {}) do
        if Config.Points[r.type] then
            points[r.id] = { id = r.id, department = r.department, type = r.type, label = r.label,
                coords = vector3(r.x + 0.0, r.y + 0.0, r.z + 0.0), heading = r.h + 0.0, data = decode(r.data) or {} }
        end
    end
    EMS.Points.Push()
end)
