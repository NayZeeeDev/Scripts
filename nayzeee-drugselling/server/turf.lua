-- Territory: hood zones (where street selling works) that a crew can own.
if not CSS then return end
-- Zones live in cs_drug_zones (seeded from Config.Zones on first start) and reach clients through GlobalState.csZones.
local T = Config.Territory
local now, money = CSS.now, CSS.money
local Zones = {}          -- [id] = { id, label, coords = vec3, radius, points, hotspot, owner, cut, balance }  (points = drawn on the map, otherwise a circle)
local Alerted = {}        -- [src .. zone] = time
CSS.Zones = Zones

---------------------------------------------------------------------------
-- drawn zones: { { x, y }, ... } corners in order. Height doesn't matter, a zone goes all the way up and down.
---------------------------------------------------------------------------
-- winding number test, from PolyZone (MIT License, Copyright (c) 2019-2021 Michael Afrin)
local function isLeft(a, b, p) return (b.x - a.x) * (p.y - a.y) - (p.x - a.x) * (b.y - a.y) end
local function inside(points, p)
    local wn = 0
    for i = 1, #points do
        local a, b = points[i], points[i % #points + 1]
        if a.y <= p.y then
            if b.y > p.y and isLeft(a, b, p) > 0 then wn = wn + 1 end
        elseif b.y <= p.y and isLeft(a, b, p) < 0 then
            wn = wn - 1
        end
    end
    return wn ~= 0
end

local function area(z)
    if not z.points then return math.pi * z.radius ^ 2 end
    local sum = 0
    for i = 1, #z.points do
        local a, b = z.points[i], z.points[i % #z.points + 1]
        sum = sum + a.x * b.y - b.x * a.y
    end
    return math.abs(sum) / 2
end

local function crosses(a, b, c, d)
    return isLeft(a, b, c) * isLeft(a, b, d) < 0 and isLeft(c, d, a) * isLeft(c, d, b) < 0
end

-- checked corners, or nil and why not
local function cleanPoints(list)
    if type(list) ~= 'table' or #list < 3 then return nil, 'A zone needs at least 3 points.' end
    if #list > 40 then return nil, 'A zone can have up to 40 points.' end
    local out = {}
    for i, p in ipairs(list) do
        local x, y = type(p) == 'table' and tonumber(p.x), type(p) == 'table' and tonumber(p.y)
        if not x or not y or x ~= x or y ~= y or math.abs(x) > 9000 or math.abs(y) > 9000 then return nil, 'One of the points is off the map.' end
        out[i] = { x = math.floor(x * 10 + 0.5) / 10, y = math.floor(y * 10 + 0.5) / 10 }
    end
    for i = 1, #out do
        for j = i + 2, #out do
            if not (i == 1 and j == #out) and crosses(out[i], out[i + 1], out[j], out[j % #out + 1]) then return nil, 'The lines cross each other. Move a point.' end
        end
    end
    if area({ points = out }) < 50 then return nil, 'That zone is too small.' end
    return out
end

-- the middle and the reach of a drawn zone (labels, teleport, blips)
local function middle(points)
    local x, y, r = 0, 0, 0
    for _, p in ipairs(points) do x, y = x + p.x, y + p.y end
    x, y = x / #points, y / #points
    for _, p in ipairs(points) do r = math.max(r, math.sqrt((p.x - x) ^ 2 + (p.y - y) ^ 2)) end
    return x, y, r
end

local function publish()
    local list = {}
    for id, z in pairs(Zones) do
        list[#list + 1] = { id = id, label = z.label, x = z.coords.x, y = z.coords.y, z = z.coords.z, radius = z.radius, points = z.points, hotspot = z.hotspot, owner = z.owner }
    end
    table.sort(list, function(a, b) return a.label < b.label end)
    GlobalState.csZones = list
    -- keep Config.Zones in step for anything that still reads it
    local cfg = {}
    for _, z in ipairs(list) do cfg[#cfg + 1] = { id = z.id, label = z.label, coords = vec3(z.x, z.y, z.z), maxRange = z.radius, points = z.points, isHotSpot = z.hotspot } end
    Config.Zones = cfg
end

local function save(z)
    MySQL.prepare([[INSERT INTO cs_drug_zones (id, label, x, y, z, radius, hotspot, owner, cut, balance, points) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
        ON DUPLICATE KEY UPDATE label = VALUES(label), x = VALUES(x), y = VALUES(y), z = VALUES(z), radius = VALUES(radius),
        hotspot = VALUES(hotspot), owner = VALUES(owner), cut = VALUES(cut), balance = VALUES(balance), points = VALUES(points)]],
        { z.id, z.label, z.coords.x, z.coords.y, z.coords.z, z.radius, z.hotspot and 1 or 0, z.owner, z.cut, z.balance, z.points and json.encode(z.points) or nil })
end

CreateThread(function()
    while not CSS.ready do Wait(100) end
    local rows = MySQL.query.await('SELECT * FROM cs_drug_zones') or {}
    if #rows == 0 then       -- first start: copy Config.Zones in
        for i, c in ipairs(Config.Zones) do
            local points = c.points and cleanPoints(c.points) or nil
            local x, y, r
            if points then x, y, r = middle(points) else x, y, r = c.coords.x, c.coords.y, c.maxRange or 40.0 end
            local z = { id = c.id or ('zone' .. i), label = c.label or ('Zone ' .. i), coords = vec3(x, y, c.coords and c.coords.z or 0.0),
                radius = r, points = points, hotspot = c.isHotSpot == true, owner = nil, cut = nil, balance = 0 }
            Zones[z.id] = z
            save(z)
        end
    else
        for _, r in ipairs(rows) do
            Zones[r.id] = { id = r.id, label = r.label, coords = vec3(r.x, r.y, r.z), radius = tonumber(r.radius) or 40.0, points = r.points and json.decode(r.points) or nil,
                hotspot = r.hotspot == 1 or r.hotspot == true, owner = r.owner, cut = tonumber(r.cut), balance = tonumber(r.balance) or 0 }
        end
    end
    publish()
end)

-- the zone at a position (smallest one wins when they overlap)
function CSS.zoneAt(coords)
    local best
    for _, z in pairs(Zones) do
        local hit
        if z.points then hit = inside(z.points, coords) else hit = #(coords - z.coords) <= z.radius end
        if hit and (not best or area(z) < area(best)) then best = z end
    end
    if best then return { id = best.id, label = best.label, isHotSpot = best.hotspot, owner = best.owner } end
end

local function cutOf(z) return z.cut or T.cut end

---------------------------------------------------------------------------
-- OP Gangs (op-crime): its turf zones + loyalty decide who owns what; sales are reported to it
---------------------------------------------------------------------------
local OC = T.opCrime or {}
local function opMode()
    if not T.enabled or T.provider == 'builtin' then return false end
    if T.provider == 'op-crime' then return Bridge.OpRunning() end
    return Bridge.OpRunning()
end
function CSS.turfProvider() return opMode() and 'op-crime' or 'builtin' end

-- the OP turf zone the player is standing in (nil when none)
function CSS.opZone(src)
    if not opMode() then return nil end
    local turfId = Bridge.Op('getPlayerTurfZone', src)
    if not turfId then return nil end
    local z = Bridge.Op('getTurfZone', turfId)
    local owner = type(z) == 'table' and z.owner or nil
    return { id = 'op:' .. tostring(turfId), opId = turfId, label = type(z) == 'table' and z.name or ('Turf ' .. tostring(turfId)), isHotSpot = false,
        owner = owner and tostring(owner.jobId) or nil, ownerLabel = owner and owner.label or nil, percent = owner and owner.percent or nil,
        rivalry = Bridge.Op('isTurfZoneInRivalry', turfId) == true }
end

local function opMembers(orgId)
    local out = {}
    for _, id in ipairs(GetPlayers()) do
        local src = tonumber(id)
        local org = Bridge.OpOrg(src)
        if org and tostring(org.id) == orgId then out[#out + 1] = src end
    end
    return out
end

local function opSale(src, oz, total)
    if not oz then return total, 0, nil end
    local org = Bridge.OpOrg(src)
    local mine = org and tostring(org.id) or nil
    local result, cut = total, 0
    if oz.owner and mine == oz.owner then
        result = math.floor(total * (1 + T.ownerBonus))
    elseif oz.owner and OC.ownerCut ~= false and not (OC.noCutInRivalry ~= false and oz.rivalry) then
        cut = math.floor(total * T.cut)
        result = total - cut
        if cut > 0 then TriggerEvent('op-crime:addOrganisationMoney', tonumber(oz.owner) or oz.owner, cut, 'dirtymoney') end
        CSS.addHeat(Bridge.Identifier(src), T.foreignHeat)
        local key = src .. ':' .. oz.id
        if not Alerted[key] or now() - Alerted[key] >= T.alertEvery then
            Alerted[key] = now()
            local c = GetEntityCoords(GetPlayerPed(src))
            for _, m in ipairs(opMembers(oz.owner)) do
                TriggerClientEvent('cs_drugselling:client:turfAlert', m, { label = oz.label, coords = { x = c.x, y = c.y, z = c.z } })
            end
        end
    end
    -- loyalty + gang EXP in OP Gangs (server-side only, like its other drug script integrations)
    if OC.reportSales ~= false then TriggerEvent('op-crime:drugSold', src, oz.opId, total) end
    return result, cut, oz.ownerLabel or oz.label
end

local function groupLabel(name)
    for _, g in ipairs(Bridge.GroupList()) do if g.name == name then return g.label end end
    return name
end

-- every online member of a crew
local function members(group)
    local out = {}
    for _, id in ipairs(GetPlayers()) do
        local src = tonumber(id)
        if Bridge.Group(src) == group then out[#out + 1] = src end
    end
    return out
end

-- what the menu shows: whose turf you're on
function CSS.turfInfo(src, zone, oz)
    if opMode() then
        oz = oz or CSS.opZone(src)
        if not oz or not oz.owner then return oz and { owner = 'Nobody', mine = false, cut = 0, bonus = 0, zone = oz.label } or nil end
        local org = Bridge.OpOrg(src)
        local mine = org and tostring(org.id) == oz.owner
        local noCut = OC.ownerCut == false or (OC.noCutInRivalry ~= false and oz.rivalry)
        return { owner = oz.ownerLabel or Bridge.OpOrgLabel(oz.owner), mine = mine, cut = (mine or noCut) and 0 or math.floor(T.cut * 100),
            bonus = mine and math.floor(T.ownerBonus * 100) or 0, rivalry = oz.rivalry, zone = oz.label }
    end
    if not T.enabled or not zone or not zone.owner then return nil end
    local z = Zones[zone.id]
    local mine = Bridge.Group(src) == zone.owner
    return { owner = groupLabel(zone.owner), mine = mine, cut = mine and 0 or math.floor(cutOf(z) * 100), bonus = mine and math.floor(T.ownerBonus * 100) or 0 }
end

-- a street sale on a zone: returns the seller's total, the cut the owners took, and the turf label
function CSS.turfSale(src, zone, total, oz)
    if opMode() then return opSale(src, oz or CSS.opZone(src), total) end
    if not T.enabled or not zone or not zone.owner then return total, 0, nil end
    local z = Zones[zone.id]
    if not z then return total, 0, nil end
    if Bridge.Group(src) == z.owner then
        return math.floor(total * (1 + T.ownerBonus)), 0, z.label
    end
    local cut = math.floor(total * cutOf(z))
    z.balance = z.balance + cut
    MySQL.prepare('UPDATE cs_drug_zones SET balance = balance + ? WHERE id = ?', { cut, z.id })
    CSS.addHeat(Bridge.Identifier(src), T.foreignHeat)
    local key = src .. ':' .. z.id
    if not Alerted[key] or now() - Alerted[key] >= T.alertEvery then
        Alerted[key] = now()
        local c = GetEntityCoords(GetPlayerPed(src))
        for _, m in ipairs(members(z.owner)) do
            TriggerClientEvent('cs_drugselling:client:turfAlert', m, { label = z.label, coords = { x = c.x, y = c.y, z = c.z } })
        end
    end
    return total - cut, cut, z.label
end

-- turf the player's crew owns (burner Levels tab)
function CSS.turfFor(src)
    if opMode() then      -- OP Gangs: the zones your gang holds; the cut lands in the gang's dirty money (OP tablet)
        local org = Bridge.OpOrg(src)
        if not org then return nil end
        local list = {}
        for _, z in ipairs(Bridge.Op('getTurfZones') or {}) do
            if z.owner and tostring(z.owner.jobId) == tostring(org.id) then
                list[#list + 1] = { id = z.id, label = z.name, percent = z.owner.percent, cut = math.floor(T.cut * 100) }
            end
        end
        if #list == 0 then return nil end
        return { crew = Bridge.OpOrgLabel(org.id), zones = list, total = 0, canCollect = false, op = true }
    end
    local group, grade = Bridge.Group(src)
    if not group then return nil end
    local list, total = {}, 0
    for _, z in pairs(Zones) do
        if z.owner == group then
            list[#list + 1] = { id = z.id, label = z.label, balance = z.balance, cut = math.floor(cutOf(z) * 100) }
            total = total + z.balance
        end
    end
    if #list == 0 then return nil end
    table.sort(list, function(a, b) return a.label < b.label end)
    return { crew = groupLabel(group), zones = list, total = total, canCollect = grade >= T.collectGrade }
end

lib.callback.register('cs_drugselling:turf:collect', function(src)
    local group, grade = Bridge.Group(src)
    if not group then return false, 'You are not in a crew.' end
    if grade < T.collectGrade then return false, 'Your rank cannot collect.' end
    local total = 0
    for _, z in pairs(Zones) do
        if z.owner == group and z.balance > 0 then
            total = total + z.balance
            z.balance = 0
            MySQL.prepare('UPDATE cs_drug_zones SET balance = 0 WHERE id = ?', { z.id })
        end
    end
    if total <= 0 then return false, 'Nothing to collect yet.' end
    Bridge.AddMoney(src, 'black_money', total, 'turf-collect')
    CSS.ledger(Bridge.Identifier(src), 'turf', nil, total, 'turf cut')
    return true, ('Collected %s from your turf.'):format(money(total)), CSS.turfFor(src)
end)

---------------------------------------------------------------------------
-- Boss Panel
---------------------------------------------------------------------------
-- OP turf zones for the Boss Panel (read only - OP Gangs owns them)
function CSS.opZoneList()
    if not opMode() then return nil end
    local out = {}
    for _, z in ipairs(Bridge.Op('getTurfZones') or {}) do
        out[#out + 1] = { id = z.id, label = z.name, owner = z.owner and z.owner.label or nil, percent = z.owner and z.owner.percent or nil,
            gangs = z.loyalityList and #z.loyalityList or 0 }
    end
    return out
end

function CSS.zoneList()
    local out = {}
    for _, z in pairs(Zones) do
        out[#out + 1] = { id = z.id, label = z.label, x = z.coords.x, y = z.coords.y, z = z.coords.z, radius = z.radius, points = z.points, area = math.floor(area(z)), hotspot = z.hotspot,
            owner = z.owner, ownerLabel = z.owner and groupLabel(z.owner) or nil, cut = z.cut, defaultCut = T.cut, balance = z.balance }
    end
    table.sort(out, function(a, b) return a.label < b.label end)
    return out
end

local function slug(label)
    local base = (label or 'zone'):lower():gsub('[^%w]+', '_'):gsub('^_+', ''):gsub('_+$', ''):sub(1, 24)
    if base == '' then base = 'zone' end
    local id, n = base, 1
    while Zones[id] do n = n + 1; id = base .. n end
    return id
end

function CSS.zoneAdd(label, coords, radius, hotspot)
    local z = { id = slug(label), label = tostring(label or 'Zone'):sub(1, 64), coords = vec3(coords.x, coords.y, coords.z),
        radius = math.max(5, math.min(500, tonumber(radius) or 40)), hotspot = hotspot == true, balance = 0 }
    Zones[z.id] = z
    save(z)
    publish()
    return z.id
end

-- a zone drawn on the map: a new one, or a new shape for `id`
function CSS.zoneShape(id, list, label)
    local points, err = cleanPoints(list)
    if not points then return nil, err end
    local x, y, r = middle(points)
    local z = id and Zones[id]
    if id and not z then return nil, 'No such zone.' end
    if not z then
        z = { id = slug(label or 'zone'), label = 'Zone', hotspot = false, balance = 0 }
        Zones[z.id] = z
    end
    z.points, z.radius, z.coords = points, r, vec3(x, y, 0.0)
    save(z)
    publish()
    return z.id
end

function CSS.zoneEdit(id, data)
    local z = Zones[id]
    if not z then return false end
    if data.label then z.label = tostring(data.label):sub(1, 64) end
    if data.radius and not z.points then z.radius = math.max(5, math.min(500, tonumber(data.radius) or z.radius)) end
    if data.hotspot ~= nil then z.hotspot = data.hotspot == true end
    if data.owner ~= nil then z.owner = (data.owner ~= '' and data.owner ~= false) and tostring(data.owner):sub(1, 64) or nil end
    if data.cut ~= nil then z.cut = data.cut ~= false and math.max(0, math.min(0.9, tonumber(data.cut) or T.cut)) or nil end
    if data.move then
        if z.points then      -- slide the whole shape over
            local dx, dy = data.move.x - z.coords.x, data.move.y - z.coords.y
            local moved = {}
            for i, p in ipairs(z.points) do moved[i] = { x = math.floor((p.x + dx) * 10 + 0.5) / 10, y = math.floor((p.y + dy) * 10 + 0.5) / 10 } end
            z.points = moved
        end
        z.coords = vec3(data.move.x, data.move.y, data.move.z)
    end
    if data.clearBalance then z.balance = 0 end
    save(z)
    publish()
    return true
end

function CSS.zoneRemove(id)
    if not Zones[id] then return false end
    Zones[id] = nil
    MySQL.prepare('DELETE FROM cs_drug_zones WHERE id = ?', { id })
    publish()
    return true
end

AddEventHandler('playerDropped', function()
    local src = source
    for k in pairs(Alerted) do if k:find('^' .. src .. ':') then Alerted[k] = nil end end
end)
