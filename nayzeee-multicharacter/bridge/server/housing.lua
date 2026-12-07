if not NAYZEEE_LOCK_OK then return end

--[[
    Owned properties shown in the spawn selector (CONTRACT §13 / §13.1). Housing.Get returns a list of:
        { id, label, desc, coords = vec4 (door / entrance), system, ref, extra, bed = vec4|nil, interior = vec4|nil }
      system    which housing script the home belongs to (key of Config.Housing.systems / Config.Housing.enter)
      ref       that script's own id for the home (passed to its "enter" hook as 'ref')
      extra     optional second id (qb-apartments type, bcs_housing apartment id) -> 'extra'
      bed       optional exact lie point (vec4) — wins over the bed-prop scan
      interior  optional exact inside point (vec4) — client teleports there instead of running the enter hook

    Built-in: qb-houses, qs-housing, ps-housing, qbx_properties, qb-apartments, vms_housing, rtx_housing,
    bcs_housing, ak47_housing (ESX), ak47_qb_housing (QB), nolag_properties. Each runs in its own pcall, so one
    broken integration never breaks the selector. Add any other script in Housing.Custom.
]]

Housing = {}

local function started(res) return GetResourceState(res) == 'started' end

local function num(v) return tonumber(v) end

-- Anything coords-like -> vec4 (heading default 0, or `heading` when the source has none)
local function toVec(t, heading, depth)
    if t == nil then return nil end
    depth = depth or 0
    if depth > 3 then return nil end
    local tt = type(t)
    if tt == 'string' then
        t = NZ.Decode(t)
        if not t then return nil end
        tt = type(t)
    end
    local h = num(heading) or 0.0
    if tt == 'vector4' then return vec4(t.x + 0.0, t.y + 0.0, t.z + 0.0, t.w + 0.0) end
    if tt == 'vector3' then return vec4(t.x + 0.0, t.y + 0.0, t.z + 0.0, h + 0.0) end
    if tt ~= 'table' then return nil end
    if t.enter ~= nil and t.x == nil then return toVec(t.enter, heading, depth + 1) end
    if t.coords ~= nil and t.x == nil then return toVec(t.coords, t.heading or t.w or heading, depth + 1) end
    local x, y, z = num(t.x), num(t.y), num(t.z)
    if x and y and z then
        return vec4(x + 0.0, y + 0.0, z + 0.0, (num(t.w) or num(t.heading) or num(t.h) or h) + 0.0)
    end
    x, y, z = num(t[1]), num(t[2]), num(t[3])
    if x and y and z then return vec4(x + 0.0, y + 0.0, z + 0.0, (num(t[4]) or h) + 0.0) end
    return nil
end
Housing.Vec = toVec

local function empty(t) return type(t) ~= 'table' or next(t) == nil end

local function add(out, seen, system, ref, label, coords, extra, desc)
    if ref == nil or not coords then return end
    local id = system .. ':' .. tostring(ref)
    if seen[id] then return end
    seen[id] = true
    out[#out + 1] = {
        id = id, system = system, ref = ref, extra = extra,
        label = (label ~= nil and label ~= '') and tostring(label) or nil,
        desc = (desc ~= nil and desc ~= '') and tostring(desc) or nil,
        coords = coords,
    }
end

local function call(resource, fn, ...)
    local args = table.pack(...)
    -- export proxies are function(self, ...): call with the colon form so the first real argument isn't eaten
    local ok, res = pcall(function() local ex = exports[resource]; return ex[fn](ex, table.unpack(args, 1, args.n)) end)
    if ok then return res end
    NZ.Debug('housing', resource, fn, res)
    return nil
end

-- ── integrations: function(src, charId, out, seen) ─────────────────────────
local systems = {}
local order = {}
local function system(name, resource, fn)
    systems[name] = { resource = resource, fn = fn }
    order[#order + 1] = name
end

-- qb-houses / qs-housing share player_houses + houselocations
local function qbStyle(name)
    return function(_, charId, out, seen)
        local owners = {}
        if Bridge.TableExists('player_houses', 'citizenid') then owners[#owners + 1] = 'h.citizenid = ?' end
        if name == 'qs-housing' and Bridge.TableExists('player_houses', 'identifier') then owners[#owners + 1] = 'h.identifier = ?' end
        if #owners == 0 or not Bridge.TableExists('houselocations', 'coords') then return end
        local params = {}
        for i = 1, #owners do params[i] = charId end
        local label = Bridge.TableExists('houselocations', 'label') and 'l.label' or 'l.name'
        local rows = MySQL.query.await(([[SELECT h.house, %s AS label, l.coords FROM player_houses h
            JOIN houselocations l ON l.name = h.house WHERE %s]]):format(label, table.concat(owners, ' OR ')), params) or {}
        for i = 1, #rows do
            local r = rows[i]
            add(out, seen, name, r.house, r.label or r.house, toVec(r.coords))
        end
    end
end
system('qb-houses', 'qb-houses', qbStyle('qb-houses'))
system('qs-housing', 'qs-housing', qbStyle('qs-housing'))

system('ps-housing', 'ps-housing', function(_, charId, out, seen)
    if not Bridge.TableExists('properties', 'owner_citizenid') then return end
    local rows = MySQL.query.await('SELECT property_id, street, door_data FROM properties WHERE owner_citizenid = ?', { charId }) or {}
    for i = 1, #rows do
        local r = rows[i]
        add(out, seen, 'ps-housing', r.property_id, r.street or ('Property ' .. tostring(r.property_id)), toVec(r.door_data))
    end
end)

system('qbx_properties', 'qbx_properties', function(_, charId, out, seen)
    if not Bridge.TableExists('properties', 'owner') or not Bridge.TableExists('properties', 'property_name') then return end
    local rows = MySQL.query.await('SELECT id, property_name, coords FROM properties WHERE owner = ?', { charId }) or {}
    for i = 1, #rows do
        local r = rows[i]
        add(out, seen, 'qbx_properties', r.id, r.property_name or ('Property ' .. tostring(r.id)), toVec(r.coords))
    end
end)

system('qb-apartments', 'qb-apartments', function(_, charId, out, seen)
    if not Bridge.TableExists('apartments', 'citizenid') then return end
    local rows = MySQL.query.await('SELECT name, type, label FROM apartments WHERE citizenid = ?', { charId }) or {}
    local cfg = Config.Housing.apartments or {}
    for i = 1, #rows do
        local r = rows[i]
        local a = r.type and cfg[r.type]
        if a and a.coords then
            add(out, seen, 'qb-apartments', r.name, a.label or r.label or r.name, toVec(a.coords), r.type)
        end
    end
end)

system('vms_housing', 'vms_housing', function(src, charId, out, seen)
    local list = call('vms_housing', 'GetPlayerProperties', charId)
    if empty(list) then list = call('vms_housing', 'GetPlayerProperties', src) end
    if empty(list) then return end
    for _, p in pairs(list) do
        if type(p) == 'table' and p.id ~= nil then
            local meta = NZ.Decode(p.metadata) or {}
            local door = toVec(meta.enter)
            if not door and p.object_id ~= nil then
                local obj = call('vms_housing', 'GetProperty', p.object_id)
                local om = type(obj) == 'table' and NZ.Decode(obj.metadata) or nil
                door = om and toVec(om.enter) or nil
            end
            local label = (p.name ~= nil and p.name ~= '') and p.name or p.address
            add(out, seen, 'vms_housing', p.id, label, door, nil, label ~= p.address and p.address or nil)
        end
    end
end)

system('rtx_housing', 'rtx_housing', function(src, _, out, seen)
    local list = call('rtx_housing', 'GetPlayerOwnedProperties', src)
    if empty(list) then return end
    for _, p in pairs(list) do
        if type(p) == 'table' and p.id ~= nil then
            local enter = p.enter
            local cx = type(p.partofcomplex) == 'table' and p.partofcomplex or nil
            if cx and cx.enabled and cx.complexid ~= nil then
                local data = call('rtx_housing', 'GetPropertyData', cx.complexid)
                if type(data) == 'table' and data.enter then enter = data.enter end
            end
            local door
            if type(enter) == 'table' and enter.coords ~= nil then door = toVec(enter.coords, enter.heading)
            else door = toVec(enter) end
            add(out, seen, 'rtx_housing', p.id, p.propertyname or p.adress, door, nil, p.propertyname and p.adress or nil)
        end
    end
end)

system('bcs_housing', 'bcs_housing', function(_, charId, out, seen)
    local homes = call('bcs_housing', 'GetOwnedHomeKeys', charId)
    if empty(homes) then return end
    local aptTable = Bridge.TableExists('house_apartment', 'owner') and Bridge.TableExists('house_apartment', 'apartment')
    for _, home in pairs(homes) do
        if type(home) == 'table' and home.identifier ~= nil then
            local props = type(home.properties) == 'table' and home.properties or {}
            local door
            if home.complex == 'Flat' then
                local flat = (type(home.data) == 'table' and home.data.flat) or props.flat
                door = type(flat) == 'table' and toVec(flat.coords) or nil
            end
            door = door or toVec(props.entry)
            local extra
            if aptTable and (home.complex == 'Apartment' or props.type == 'Apartment') then
                extra = MySQL.scalar.await('SELECT apartment FROM house_apartment WHERE identifier = ? AND owner = ? LIMIT 1',
                    { home.identifier, charId })
            end
            add(out, seen, 'bcs_housing', home.identifier, home.name, door, extra)
        end
    end
end)

-- ak47: same table layout for the ESX and QB versions
local function ak47(name, tables)
    return function(_, charId, out, seen)
        for _, tbl in ipairs(tables) do                                  -- fixed whitelist, never user input
            if Bridge.TableExists(tbl, 'owner') and Bridge.TableExists(tbl, 'enter') then
                local rows = MySQL.query.await(('SELECT * FROM `%s` WHERE owner = ?'):format(tbl), { charId }) or {}
                for i = 1, #rows do
                    local r = rows[i]
                    local ref = r.id
                    if ref == nil then ref = r.houseid end
                    local label = r.name or r.label or (ref ~= nil and ('House #' .. tostring(ref)) or nil)
                    add(out, seen, name, ref, label, toVec(r.enter))
                end
            end
        end
    end
end
system('ak47_housing', 'ak47_housing', ak47('ak47_housing', { 'ak47_housing' }))
system('ak47_qb_housing', 'ak47_qb_housing', ak47('ak47_qb_housing', { 'ak47_qb_housing', 'ak47_housing' }))

system('nolag_properties', 'nolag_properties', function(_, charId, out, seen)
    local list = call('nolag_properties', 'GetAllProperties', charId, 'user', true)
    if empty(list) then return end
    for _, p in pairs(list) do
        if type(p) == 'table' and p.id ~= nil then
            add(out, seen, 'nolag_properties', p.id, p.label, toVec(p.coords))
        end
    end
end)

-- ── your own housing script ──────────────────────────────────────────────
-- Return a list for this character (charId = ESX identifier or QB citizenid), or nil to use the built-ins.
-- Entries: { id, label, desc, coords, system = 'custom', ref, extra, bed, interior } (see the header).
function Housing.Custom(src, charId)
    return nil
end

local function normaliseCustom(list)
    local out = {}
    for i, h in pairs(list) do
        if type(h) == 'table' then
            local c = toVec(h.coords)
            if c then
                out[#out + 1] = {
                    id = h.id ~= nil and tostring(h.id) or ('custom:' .. tostring(i)),
                    label = h.label, desc = h.desc, coords = c,
                    system = h.system or 'custom', ref = h.ref ~= nil and h.ref or h.id, extra = h.extra,
                    bed = h.bed and toVec(h.bed) or nil, interior = h.interior and toVec(h.interior) or nil,
                }
            end
        end
    end
    return out
end

function Housing.Get(src, charId)
    if Config.Housing and Config.Housing.enabled == false then return {} end

    local cok, custom = pcall(Housing.Custom, src, charId)
    if not cok then print(('^1[nzm] housing (custom): %s^0'):format(custom))
    elseif type(custom) == 'table' then return normaliseCustom(custom) end

    local enabled = Config.Housing and Config.Housing.systems or {}
    local out, seen = {}, {}
    for _, name in ipairs(order) do
        local sys = systems[name]
        if enabled[name] and started(sys.resource) then
            local ok, err = pcall(sys.fn, src, charId, out, seen)
            if not ok then print(('^1[nzm] housing (%s): %s^0'):format(name, tostring(err))) end
        end
    end
    return out
end
