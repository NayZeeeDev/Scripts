-- Housing (server). homes(id, src) -> { { label, address, x, y, z, role } }. Several can run at once: apartments and houses are read together.
Housing = {}
local function add(name, a) Kit.Add('housing', name, a) end
local P, T = Kit.Point, Kit.Table

local function text(...)            -- first value that is a real text
    for i = 1, select('#', ...) do
        local v = select(i, ...)
        if type(v) == 'number' then return tostring(v) end
        if type(v) == 'string' and Trim(v) ~= '' then return Trim(v) end
    end
end
local function home(label, address, spot, role)
    local x, y, z = P(spot)
    return { label = text(label, address) or 'Property', address = text(address), x = x, y = y, z = z, role = role or 'Owner' }
end
local function each(list, fn)       -- arrays, id keyed tables, or nothing
    local out = {}
    for k, v in pairs(type(list) == 'table' and list or {}) do
        local t = T(v)
        local h = t and fn(t, k)
        if h then out[#out + 1] = h end
    end
    return out
end
local function who(v)               -- owner fields hold an identifier or a table with one
    v = T(v) or v
    if type(v) == 'table' then return v.identifier or v.citizenid or v.id end
    return v
end

add('vms_housing', {
    from = 'docs', needs = { 'GetPlayerProperties' },
    homes = function(id)
        return each(exports['vms_housing']:GetPlayerProperties(id), function(p)
            local m = T(p.metadata) or {}
            return home(p.name, text(p.address) and p.region and p.address .. ', ' .. p.region or p.address, m.enter or m.menu, p.owner == id and 'Owner' or 'Tenant')
        end)
    end
})

add('rtx_housing', {
    from = 'docs', needs = { 'GetPlayerOwnedProperties' },
    homes = function(id)
        return each(exports['rtx_housing']:GetPlayerOwnedProperties(id), function(p) return home(p.propertyname, p.adress or p.address, p.enter or p.managment) end)
    end
})

add('nolag_properties', {
    from = 'docs', needs = { 'GetAllProperties' },
    homes = function(id)
        return each(exports['nolag_properties']:GetAllProperties(id, 'user', true), function(p) return home(p.label, p.address, p.coords, p.renter == id and 'Tenant' or 'Owner') end)
    end
})

add('op-housing', {
    from = 'docs', needs = { 'IsReady', 'GetOwnedProperties', 'GetProperty' },
    homes = function(id)
        if exports['op-housing']:IsReady() == false then return {} end
        local out = {}
        for _, pid in pairs(exports['op-housing']:GetOwnedProperties(id) or {}) do
            local p = exports['op-housing']:GetProperty(pid)
            if p then
                local spot
                for _, point in pairs(T(p.points) or {}) do
                    if not spot or tostring(point.kind):lower():find('ent') then spot = point.coords end
                end
                out[#out + 1] = home(p.label or p.name, p.address, spot or p.coords)
            end
        end
        return out
    end
})

add('rcore_housing', {
    from = 'docs', needs = { 'GetPlayerProperties' },
    homes = function(id)
        return each(exports['rcore_housing']:GetPlayerProperties(id), function(p) return home(p.name, p.address or p.region, p.coords, p.state == 'RENTED' and 'Tenant' or 'Owner') end)
    end
})

add('esx_property', {
    from = 'source', needs = { 'GetPlayerProperties' },
    homes = function(id)
        return each(exports['esx_property']:GetPlayerProperties(id), function(p) return home(text(p.setName, p.Name), p.Name, p.Entrance) end)
    end
})

-- one owner column per release, so every column is read
local HOUSES = [[SELECT h.*, l.label AS nz_label, l.coords AS nz_coords FROM player_houses h LEFT JOIN houselocations l ON l.name = h.house]]
local function qbHouses(id)
    if not Kit.HasTable('player_houses') then return {} end
    local out, column = {}, nil
    for _, r in ipairs(MySQL.query.await("SELECT COLUMN_NAME AS c FROM information_schema.COLUMNS WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = 'player_houses' AND COLUMN_NAME IN ('citizenid', 'owner')") or {}) do
        if r.c == 'citizenid' or not column then column = r.c end
    end
    if not column then return {} end
    for _, r in ipairs(MySQL.query.await(HOUSES .. ' WHERE h.' .. column .. ' = ? LIMIT 20', { id }) or {}) do out[#out + 1] = home(text(r.nz_label, r.house), r.nz_label, r.nz_coords) end
    return out
end
add('qs-housing', { from = 'yours', homes = qbHouses })
add('qb-houses', { from = 'source', homes = qbHouses })

add('ps-housing', {
    from = 'source',
    homes = function(id)
        local out = {}
        for _, r in ipairs(MySQL.query.await('SELECT property_id, street, region, apartment, door_data FROM properties WHERE owner_citizenid = ? LIMIT 20', { id }) or {}) do
            local flat = text(r.apartment)
            out[#out + 1] = home(flat and flat .. ' ' .. r.property_id or ('%s %s'):format(text(r.street) or 'Property', r.property_id), text(r.region, r.street), r.door_data)
        end
        return out
    end
})

add('qbx_properties', {
    from = 'source',
    homes = function(id)
        local out = {}
        for _, r in ipairs(MySQL.query.await('SELECT property_name, coords, rent_interval FROM properties WHERE owner = ? LIMIT 20', { id }) or {}) do
            out[#out + 1] = home(r.property_name, nil, r.coords, r.rent_interval and 'Tenant' or 'Owner')
        end
        return out
    end
})

add('qb-apartments', {
    from = 'source',
    homes = function(id)
        local out = {}
        for _, r in ipairs(MySQL.query.await('SELECT name, label FROM apartments WHERE citizenid = ? LIMIT 5', { id }) or {}) do out[#out + 1] = home(r.label, r.name, nil, 'Apartment') end
        return out
    end
})

add('RxHousing', {
    resources = { 'RxHousing', 'rxscripts_housing' }, from = 'unsure', needs = { 'GetAllProperties' },
    homes = function(id)
        return each(exports[Started('RxHousing') and 'RxHousing' or 'rxscripts_housing']:GetAllProperties(), function(p)
            local owner, tenant = who(p.owner) == id, who(p.renter or p.tenant) == id
            if owner or tenant then return home(text(p.label, p.name), p.address or p.street, p.coords, owner and 'Owner' or 'Tenant') end
        end)
    end
})

add('tk_housing', {
    from = 'unsure', needs = { 'getProperties' },
    homes = function(id)
        return each(exports['tk_housing']:getProperties(), function(p) if who(p.owner) == id then return home(text(p.name, p.label), p.address, p.coords) end end)
    end
})

add('bcs_housing', {
    from = 'unsure', needs = { 'GetHomes' },
    homes = function(id)
        return each(exports['bcs_housing']:GetHomes(), function(h)
            local p = T(h.properties) or h
            if who(p.owner or h.owner) == id then return home(text(p.name, p.label, h.identifier), p.address, T(p.data) or p.coords or p) end
        end)
    end
})

add('loaf_housing', {
    from = 'yours', needs = { 'GetHouses' },
    homes = function(id)
        local all, out = exports['loaf_housing']:GetHouses() or {}, {}
        for _, r in ipairs(MySQL.query.await('SELECT propertyid FROM loaf_properties WHERE owner = ? LIMIT 20', { id }) or {}) do
            local h = all[r.propertyid] or all[tonumber(r.propertyid) or 0] or {}
            out[#out + 1] = home(text(h.label, h.name) or 'House ' .. r.propertyid, h.address, h.entrance or h.coords)
        end
        return out
    end
})

-- ═══════════════════════════════════════════════════════════
local cache = {}
-- everywhere a citizen lives. Kept for a minute: some scripts have to go through all their houses for this.
function Housing.Of(id)
    if not id then return {} end
    local c = cache[id]
    if c and os.time() - c.at < 60 then return c.list end
    local out, seen = {}, {}
    local function take(list)
        for _, h in ipairs(type(list) == 'table' and list or {}) do
            local key = type(h) == 'table' and h.label and ('%s:%d:%d'):format(h.label, math.floor(tonumber(h.x) or 0), math.floor(tonumber(h.y) or 0))
            if key and not seen[key] and #out < 12 then
                seen[key] = true
                out[#out + 1] = { label = Str(h.label, 60), address = h.address and h.address ~= h.label and Str(h.address, 80) or nil, x = tonumber(h.x), y = tonumber(h.y), z = tonumber(h.z), role = Str(h.role or 'Owner', 20) }
            end
        end
    end
    for _, a in ipairs(Kit.All('housing')) do
        local ok, list = Kit.Run(a, 'homes', id)
        if ok then take(list) end
    end
    local ok, own = pcall(Config.Integrations.customHomes, id)
    if ok then take(own) end
    cache[id] = { at = os.time(), list = out }
    return out
end
CreateThread(function()
    while true do
        Wait(300000)
        for id, c in pairs(cache) do if os.time() - c.at > 60 then cache[id] = nil end end
    end
end)
