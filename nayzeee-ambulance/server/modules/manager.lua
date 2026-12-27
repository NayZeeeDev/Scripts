--[[ Department Manager (admins and ranks with 'manage'): departments, ranks, permissions, points. ]]

local U = EMS.Util

-- admins manage everything, a chief only their own department (and cannot create or delete departments)
local function scope(src)
    if Bridge.IsAdmin(src) then return 'all' end
    if EMS.IsMedic(src) then
        local dept, rank = EMS.Dept.Of(src)
        if dept and rank and U.has(rank.perms, 'manage') then return dept.id end
    end
    return nil
end

local function allowed(src, deptId)
    local s = scope(src)
    return s == 'all' or (s ~= nil and s == tonumber(deptId))
end

local function snapshot(src)
    local s = scope(src)
    local depts, points = {}, {}
    for _, d in pairs(EMS.Dept.All()) do if s == 'all' or d.id == s then depts[#depts + 1] = d end end
    table.sort(depts, function(a, b) return a.id < b.id end)
    for _, p in ipairs(EMS.Points.Pack()) do if s == 'all' or p.department == s then points[#points + 1] = p end end
    table.sort(points, function(a, b) return a.id < b.id end)
    return { ok = true, admin = s == 'all', departments = depts, points = points }
end

lib.callback.register('ems:manager:open', function(src)
    if not scope(src) then return { ok = false, err = 'err.not_allowed' } end
    EMS.DB.Ready()
    local res = snapshot(src)
    res.permissions, res.jobs, res.defaultRanks = Config.Permissions, Config.Jobs.medic, Config.DefaultRanks
    res.types = {}
    for key, def in pairs(Config.Points) do res.types[#res.types + 1] = { key = key, icon = def.icon, kind = def.kind, vehicles = def.vehicles } end
    table.sort(res.types, function(a, b) return a.key < b.key end)
    return res
end)

local function reply(src, ok, err)
    if not ok then return { ok = false, err = 'manager.' .. (err or 'bad_name') } end
    local res = snapshot(src)
    res.id = ok
    return res
end

lib.callback.register('ems:manager:dept', function(src, data)
    if type(data) ~= 'table' then return { ok = false } end
    if not data.id and scope(src) ~= 'all' or data.id and not allowed(src, data.id) then return { ok = false, err = 'err.not_allowed' } end
    if scope(src) ~= 'all' then            -- a chief edits names of ranks and permissions, not which job the department belongs to
        local d = EMS.Dept.Get(data.id)
        data.job, data.name = d.job, d.name
    end
    return reply(src, EMS.Dept.Save(data))
end)

lib.callback.register('ems:manager:deleteDept', function(src, id)
    if scope(src) ~= 'all' then return { ok = false, err = 'err.not_allowed' } end
    return reply(src, EMS.Dept.Delete(id), 'not_found')
end)

-- vehicles a garage / helipad may hand out are chosen here, so clean the list
local function cleanData(kind, data)
    data = type(data) == 'table' and data or {}
    local out = {}
    if Config.Points[kind].vehicles then
        out.vehicles = {}
        for _, v in ipairs(type(data.vehicles) == 'table' and data.vehicles or Config.Points[kind].vehicles) do
            local name = U.str(v, 32)
            if name and name:match('^[%w_%-]+$') and #out.vehicles < 12 then out.vehicles[#out.vehicles + 1] = name:lower() end
        end
        local s = data.spawn
        if type(s) == 'table' then
            local x, y, z, h = U.num(s.x, -20000, 20000), U.num(s.y, -20000, 20000), U.num(s.z, -2000, 5000), U.num(s.h, -720, 720)
            if x and y and z then out.spawn = { x = x, y = y, z = z, h = h or 0.0 } end
        end
    end
    if data.noProp then out.noProp = true end        -- the map already has this bed / table
    if data.noRoom then out.noRoom = true end        -- ... and the equipment around it
    if data.radius then out.radius = U.num(data.radius, 0.5, 5) end
    return out
end

lib.callback.register('ems:manager:point', function(src, data)
    if type(data) ~= 'table' or not Config.Points[data.type] or not allowed(src, data.department) then return { ok = false, err = 'err.not_allowed' } end
    if data.id then
        local old = EMS.Points.Get(data.id)
        if not old or not allowed(src, old.department) then return { ok = false, err = 'err.not_allowed' } end
    end
    data.data = cleanData(data.type, data.data)
    return reply(src, EMS.Points.Save(data))
end)

lib.callback.register('ems:manager:deletePoint', function(src, id)
    local p = EMS.Points.Get(id)
    if not p or not allowed(src, p.department) then return { ok = false, err = 'err.not_allowed' } end
    return reply(src, EMS.Points.Delete(id), 'not_found')
end)

-- going to a point while editing (admins only)
lib.callback.register('ems:manager:goto', function(src, id)
    local p = EMS.Points.Get(id)
    if scope(src) ~= 'all' or not p then return { ok = false, err = 'err.not_allowed' } end
    SetEntityCoords(GetPlayerPed(src), p.coords.x, p.coords.y, p.coords.z + 0.2, false, false, false, false)
    return { ok = true }
end)
