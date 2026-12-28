-- Homes (server). Several can run at once, apartments next to houses, so all of them are read.
--   homes(id)          -> list of home(...)      id = the character's identifier
--   key(raw, id, src)  -> true for someone with a key. raw = the house id, src only when online
-- Owners and tenants never need key(): they are found in homes().
local A = Adapters.housing

local function dec(v)
    if type(v) ~= 'string' then return v end
    local ok, t = pcall(json.decode, v)
    return ok and type(t) == 'table' and t or nil
end
local function tab(v) v = dec(v) return type(v) == 'table' and v or {} end

local function text(...)            -- the first value that is a real text
    for i = 1, select('#', ...) do
        local v = select(i, ...)
        if type(v) == 'number' then return tostring(v) end
        if type(v) == 'string' and Core.Trim(v) ~= '' then return Core.Trim(v) end
    end
end

local function point(v)             -- housing scripts store a place in many ways, this returns { x, y, z } or nil
    v = dec(v)
    local kind = type(v)
    if kind ~= 'table' and kind ~= 'vector3' and kind ~= 'vector4' then return nil end
    local x, y, z = v.x, v.y, v.z
    if kind == 'table' and not x then x, y, z = v[1], v[2], v[3] end
    x, y, z = tonumber(x), tonumber(y), tonumber(z)
    if x and y then return { x = x + 0.0, y = y + 0.0, z = (z or 0) + 0.0 } end
    if kind ~= 'table' then return nil end
    for _, k in ipairs({ 'enter', 'entrance', 'Entrance', 'entry', 'coords', 'door', 'front', 'flat', 'position', 'pos', 'menu' }) do
        local p = v[k] and point(v[k])
        if p then return p end
    end
end

local function place(...)           -- the first value with a place in it
    for i = 1, select('#', ...) do
        local p = point((select(i, ...)))
        if p then return p end
    end
end

local function person(v)            -- an owner is a text, or a table with one in it
    v = dec(v) or v
    if type(v) == 'table' then v = v.identifier or v.citizenid or v.id end
    return v ~= nil and v ~= '' and tostring(v) or nil
end

local function holds(list, id)      -- key holders: { id, id } or { { citizenid = id } } or { [id] = anything }
    for k, v in pairs(tab(list)) do
        if k == id and v ~= false then return true end
        if v == id then return true end
        if type(v) == 'table' and (v.citizenid == id or v.identifier == id or v.cid == id or v.identifierdata == id) then return true end
    end
    return false
end

local function home(raw, label, address, spot, role)
    return { raw = raw, label = text(label, address) or 'Property', address = text(address), coords = point(spot), role = role or 'owner' }
end
local function each(list, fn)       -- arrays, id keyed tables, or nothing
    local out = {}
    for k, v in pairs(tab(list)) do
        v = dec(v)
        local h = type(v) == 'table' and fn(v, k)
        if h then out[#out + 1] = h end
    end
    return out
end
local function role(owner, tenant, id)
    if person(owner) == id then return 'owner' end
    if person(tenant) == id then return 'tenant' end
end

local function query(sql, params) return MySQL.query.await(sql, params) or {} end
local known = {}
local function columns(name)        -- { [column] = true }, empty when there is no such table
    if known[name] then return known[name] end
    local out = {}
    for _, r in ipairs(query('SELECT COLUMN_NAME AS c FROM information_schema.COLUMNS WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = ?', { name })) do out[r.c] = true end
    if next(out) then known[name] = out end
    return out
end

-- qb-houses and qs-housing: the same two tables -----------------------------
-- the owner column changed between versions
local function ownerColumn()
    local c = columns('player_houses')
    return c.citizenid and 'citizenid' or c.owner and 'owner' or c.identifier and 'identifier' or nil
end
local qbHouses = {
    homes = function(id)
        local column = ownerColumn()
        if not column then return {} end
        return each(query(('SELECT h.house AS nz_house, l.* FROM player_houses h LEFT JOIN houselocations l ON l.name = h.house WHERE h.`%s` = ? LIMIT 20'):format(column), { id }),
            function(r) return home(r.nz_house, text(r.label, r.adress, r.nz_house), text(r.adress, r.label), r.coords) end)
    end,
    key = function(raw, id)
        for _, r in ipairs(query('SELECT * FROM player_houses WHERE house = ?', { raw })) do if holds(r.keyholders, id) then return true end end
        return false
    end
}
A['qb-houses'], A['qs-housing'] = qbHouses, qbHouses

A['qb-apartments'] = {
    homes = function(id)
        return each(query('SELECT name, label FROM apartments WHERE citizenid = ? LIMIT 5', { id }), function(r) return home(r.name, r.label, r.name) end)
    end
}
A['ps-housing'] = {
    homes = function(id)
        return each(query('SELECT * FROM properties WHERE owner_citizenid = ? LIMIT 20', { id }), function(r)
            return home(r.property_id, ('%s %s'):format(text(r.apartment, r.street) or 'Property', r.property_id), text(r.region, r.street), r.door_data)
        end)
    end,
    key = function(raw, id)
        local r = query('SELECT has_access FROM properties WHERE property_id = ?', { raw })[1]
        return r ~= nil and holds(r.has_access, id)
    end
}
A['qbx_properties'] = {
    homes = function(id)
        return each(query('SELECT * FROM properties WHERE owner = ? LIMIT 20', { id }), function(r)
            return home(r.id, r.property_name, nil, r.coords, r.rent_interval and 'tenant' or 'owner')
        end)
    end,
    key = function(raw, id)
        local r = query('SELECT * FROM properties WHERE id = ?', { raw })[1]
        return r ~= nil and holds(r.keyholders, id)
    end
}
A['esx_property'] = {
    homes = function(id)
        return each(exports.esx_property:GetProperties(), function(p, k)
            if p.Owned ~= false and p.Owner == id then return home(k, text(p.setName, p.Name), p.Name, p.Entrance) end
        end)
    end,
    key = function(raw, id) return exports.esx_property:DoesPlayerHaveKeys(raw, id) end
}
A['loaf_housing'] = {
    homes = function(id)
        local all = tab(exports.loaf_housing:GetHouses())
        return each(query('SELECT propertyid FROM loaf_properties WHERE owner = ? LIMIT 20', { id }), function(r)
            local h = all[r.propertyid] or all[tonumber(r.propertyid)] or {}
            return home(r.propertyid, text(h.label, h.name) or 'House ' .. r.propertyid, h.address, h.entrance or h.coords)
        end)
    end,
    key = function(raw, id)
        if not columns('loaf_keys').key_id then return false end
        for _, r in ipairs(query('SELECT key_id FROM loaf_keys WHERE identifier = ?', { id })) do
            if tostring(r.key_id):match('^housing_key_(%d+)_') == tostring(raw) then return true end
        end
        return false
    end
}
A['vms_housing'] = {
    homes = function(id)
        return each(exports.vms_housing:GetPlayerProperties(id), function(p, k)
            local m = tab(p.metadata)
            return home(p.id or k, p.name, text(p.address) and text(p.region) and p.address .. ', ' .. p.region or p.address, place(m.enter, m.menu), person(p.owner) == id and 'owner' or 'tenant')
        end)
    end,
    key = function(raw, id, src)
        local p = tab(exports.vms_housing:GetProperty(raw))
        if holds(p.keys, id) then return true end
        return src ~= nil and exports.vms_housing:HasKeys(src, id, raw)      -- keys that are items
    end
}
A['rtx_housing'] = {
    homes = function(id)
        return each(exports.rtx_housing:GetPlayerOwnedProperties(id), function(p, k) return home(p.houseid or k, p.propertyname, p.adress or p.address, p.enter or p.managment) end)
    end,
    key = function(raw, id)
        for k, p in pairs(tab(exports.rtx_housing:GetAllProperties())) do
            p = tab(p)
            if tostring(p.houseid or k) == tostring(raw) then return holds(p.permissions, id) end
        end
        return false
    end
}
A['nolag_properties'] = {
    homes = function(id)
        return each(exports.nolag_properties:GetAllProperties(id, 'user', true), function(p, k)
            return home(p.id or k, p.label, p.address, p.coords, person(p.renter) == id and 'tenant' or 'owner')
        end)
    end,
    key = function(raw, id) return exports.nolag_properties:HasKey(id, raw) end
}
A['op-housing'] = {
    homes = function(id)
        local res, out = exports['op-housing'], {}
        if res:IsReady() == false then return out end
        for _, pid in pairs(tab(res:GetOwnedProperties(id))) do
            local p = res:GetProperty(pid)
            if p then
                local spot
                for _, s in pairs(tab(p.points)) do if not spot or tostring(s.kind):lower():find('ent') then spot = s.coords end end
                out[#out + 1] = home(pid, text(p.label, p.name), p.address, spot or p.coords)
            end
        end
        return out
    end
}
A['rcore_housing'] = {
    homes = function(id)
        return each(exports.rcore_housing:GetPlayerProperties(id), function(p, k)
            return home(p.id or k, p.name, text(p.address, p.region), p.coords, p.state == 'RENTED' and 'tenant' or 'owner')
        end)
    end
}
for _, res in ipairs({ 'RxHousing', 'rxscripts_housing' }) do
    A[res] = {
        homes = function(id)
            return each(exports[res]:GetAllProperties(), function(p, k)
                local r = role(p.owner, p.renter or p.tenant, id)
                return r and home(p.id or k, text(p.label, p.name), text(p.address, p.street), p.coords, r)
            end)
        end,
        key = function(raw, id) return exports[res]:HasKey(raw, id) end
    }
end
A['tk_housing'] = {
    homes = function(id)
        return each(exports.tk_housing:getProperties(), function(p)
            return person(p.owner) == id and home(p.id, text(p.name, p.label), p.address, p.coords)
        end)
    end,
    key = function(raw, id) return holds(tab(exports.tk_housing:getPropertyData(raw)).permissions, id) end
}
A['bcs_housing'] = {
    homes = function(id)
        return each(exports.bcs_housing:GetHomes(), function(h, k)
            local p = type(h.properties) == 'table' and h.properties or h
            return person(p.owner or h.owner) == id and home(h.identifier or p.identifier or h.id or k, text(p.name, h.name), p.address, place(p.entry, h.entry, p.data, h.data))
        end)
    end,
    key = function(raw, id) return holds(exports.bcs_housing:GetKeyHolders(raw), id) end
}

-- ═══════════════════════════════════════════════════════════
local CACHE = 30000                 -- ms. Some scripts go through every house on the map for one player.
local cache = {}

local function read(id, fresh)
    local now, c = GetGameTimer(), cache[id]
    if c and not fresh and now - c.at < CACHE then return c.list end
    local out = {}
    for _, name in ipairs(Core.All('housing')) do
        local ok, list = Core.Try(name .. ' homes', A[name].homes, id)
        for _, h in ipairs(ok and list or {}) do
            out[#out + 1] = { id = name .. ':' .. tostring(h.raw), system = name, label = h.label, address = h.address, coords = h.coords, role = h.role }
        end
    end
    table.sort(out, function(a, b) return a.id < b.id end)
    for key, old in pairs(cache) do if now - old.at >= CACHE then cache[key] = nil end end
    cache[id] = { at = now, list = out }
    return out
end

-- { { id, system, label, address, coords = { x, y, z }, role = 'owner' | 'tenant' } }
Core.Expose('GetHouses', function(who)
    local id = Core.Who(who)
    return id and read(id) or {}
end)

-- owner, tenant or key holder. house = the id from GetHouses. Asks again every time, so a key that was taken back counts at once.
Core.Expose('HasHouseKey', function(who, house)
    local id, src = Core.Who(who)
    local name, raw = tostring(house):match('^([^:]+):(.+)$')
    if not id or not name then return false end
    local running = false
    for _, res in ipairs(Core.All('housing')) do running = running or res == name end
    if not running then return false end
    for _, h in ipairs(read(id, true)) do if h.id == house then return true end end
    if not A[name].key then return false end
    local ok, has = Core.Try(name .. ' key', A[name].key, math.tointeger(tonumber(raw)) or raw, id, src)
    return ok and has == true
end)
