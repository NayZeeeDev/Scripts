-- Camera network: cameras from the config plus the ones added in game (which can also override a config camera).
local cams = {}

local function load()
    cams = {}
    for _, c in ipairs(Config.CCTV.cameras) do
        cams[c.id] = { id = c.id, label = c.label, area = c.area, x = c.coords.x, y = c.coords.y, z = c.coords.z, rx = c.rot.x, ry = c.rot.y, rz = c.rot.z, above = c.above, jobs = c.jobs or {}, grade = c.grade or 0, enabled = true }
    end
    for _, r in ipairs(MySQL.query.await('SELECT * FROM nzm_cameras') or {}) do
        r.jobs, r.enabled, r.custom = Decode(r.jobs), r.enabled == 1 or r.enabled == true, true
        if r.above == 0 then r.above = nil end
        cams[r.id] = r
    end
end
CreateThread(function() while not DB.ready do Wait(200) end load() end)

local function allowed(me, c)
    if not c then return false end
    if Can(me, 'cctv.manage') then return true end
    if not c.enabled then return false end
    if #c.jobs > 0 and not Has(c.jobs, me.job) then return false end
    return me.boss or me.grade >= (c.grade or 0)
end

local function store(c)
    MySQL.query.await([[INSERT INTO nzm_cameras (id, label, area, x, y, z, rx, ry, rz, above, jobs, grade, enabled) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
        ON DUPLICATE KEY UPDATE label = VALUES(label), area = VALUES(area), x = VALUES(x), y = VALUES(y), z = VALUES(z), rx = VALUES(rx), ry = VALUES(ry), rz = VALUES(rz),
        above = VALUES(above), jobs = VALUES(jobs), grade = VALUES(grade), enabled = VALUES(enabled)]],
        { c.id, c.label, c.area, c.x, c.y, c.z, c.rx, c.ry, c.rz, c.above or 0, json.encode(c.jobs), c.grade, c.enabled and 1 or 0 })
    c.custom = true
    cams[c.id] = c
    Push('refresh', 'cctv', { service = 'police' })
end

Action('cctv:list', 'cctv.view', function(me)
    local out = {}
    for _, c in pairs(cams) do if allowed(me, c) then out[#out + 1] = c end end
    table.sort(out, function(a, b) return a.id < b.id end)
    return out
end)

Action('cctv:open', 'cctv.view', function(me, d)
    local c = cams[Str(d.id, 12)]
    if not allowed(me, c) then return Fail('You cannot view this camera.') end
    if not c.enabled then return Fail('This camera is offline.') end
    Log(me, 'Camera viewed', c.id .. ' ' .. c.label, c.id)
    return c
end, { inGame = true })

-- plates of every vehicle in front of the camera, read on the server
Action('cctv:scan', 'cctv.view', function(me, d)
    local c = cams[Str(d.id, 12)]
    if not allowed(me, c) or not c.enabled then return Fail('You cannot scan with this camera.') end
    if Cooldown('scan:' .. me.id, 2) then return Fail('Scanner is busy.') end
    local origin, out = vector3(c.x, c.y, c.z), {}
    local heading = math.rad(c.rz)
    local fx, fy = -math.sin(heading), math.cos(heading)
    local widest = math.cos(math.rad(math.min(170, Config.CCTV.pan + 35)))
    for _, veh in ipairs(GetAllVehicles()) do
        local pos = GetEntityCoords(veh)
        local diff = pos - origin
        local flat = math.sqrt(diff.x * diff.x + diff.y * diff.y)
        if #diff <= Config.CCTV.scanRange and (flat < 1.0 or (diff.x * fx + diff.y * fy) / flat >= widest) then
            local plate = Plate(GetVehicleNumberPlateText(veh))
            if plate ~= '' then
                out[#out + 1] = { plate = plate, model = ModelName(GetEntityModel(veh)), distance = math.floor(#diff), speed = Speed(veh) }
            end
        end
    end
    table.sort(out, function(a, b) return a.distance < b.distance end)
    for i = #out, 13, -1 do out[i] = nil end
    local now = os.time()
    for _, v in ipairs(out) do
        v.flag = PlateFlag(v.plate)
        local owner = Bridge.VehicleByPlate(v.plate)
        v.ownerName = owner and owner.ownerName
        MySQL.insert('INSERT INTO nzm_plates (plate, model, source, speed, street, x, y, hit, officer, created) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)',
            { v.plate, v.model, 'cctv ' .. c.id, v.speed, c.label, c.x, c.y, v.flag, me.name, now })
    end
    return out
end)

Action('cctv:save', 'cctv.manage', function(me, d)
    local id = Str(d.id, 12):upper()
    local c = cams[id]
    local label = Str(d.label, 80)
    if label == '' then return Fail('Name the camera.') end
    if not c then
        if type(d.pos) ~= 'table' or type(d.rot) ~= 'table' then return Fail('Stand where the camera should be and try again.') end
        local n = 1
        while cams[('C-%03d'):format(n)] do n = n + 1 end
        id = ('C-%03d'):format(n)
        c = { id = id, ry = 0.0 }
    end
    if type(d.pos) == 'table' and type(d.rot) == 'table' then
        local x, y, z = tonumber(d.pos.x), tonumber(d.pos.y), tonumber(d.pos.z)
        if not x or not y or not z then return Fail('No position.') end
        if #(GetEntityCoords(GetPlayerPed(me.src)) - vector3(x, y, z)) > 60.0 then return Fail('You are too far from that spot.') end
        c.x, c.y, c.z, c.rx, c.rz, c.above = x + 0.0, y + 0.0, z + 0.0, (tonumber(d.rot.x) or 0) + 0.0, (tonumber(d.rot.z) or 0) + 0.0, nil
    end
    c.label, c.area, c.grade, c.enabled = label, Str(d.area, 40) ~= '' and Str(d.area, 40) or 'Other', Int(d.grade, 0, 50), d.enabled ~= false
    local jobs = {}
    for _, j in ipairs(StrList(d.jobs, 10, 40)) do if Config.Departments[j] then jobs[#jobs + 1] = j end end
    c.jobs = jobs
    store(c)
    Log(me, 'Camera saved', c.id .. ' ' .. label, c.id)
    Webhook('cctv', 'Camera ' .. c.id, ('%s\nBy %s'):format(label, me.name))
    return { id = c.id }
end)

Action('cctv:delete', 'cctv.manage', function(me, d)
    local id = Str(d.id, 12)
    local c = cams[id]
    if not c then return Fail('That camera does not exist.') end
    MySQL.query.await('DELETE FROM nzm_cameras WHERE id = ?', { id })
    load()
    Push('refresh', 'cctv', { service = 'police' })
    Log(me, 'Camera removed', id .. ' ' .. c.label, id)
    return { reset = cams[id] ~= nil }      -- a config camera goes back to its config settings
end)
