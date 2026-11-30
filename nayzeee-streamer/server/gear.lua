-- Placed studio gear (tripods, ring lights, laptops): persistence, validation and sync.
-- Gear = { id, owner, ownerName, type = 'tripod'|'ringlight'|'laptop', item, model, coords = { x, y, z }, heading, data }
-- Public: GearServer.Get(id), GearServer.FindNear(coords, type, maxDist, owner?), GearServer.UsedBy(id).

GearServer = GearServer or {}

local TABLE = 'nayzeee_streamer_gear'
local EVENT_ADD = 'nayzeee-streamer:client:gearAdd'
local EVENT_UPDATE = 'nayzeee-streamer:client:gearUpdate'
local EVENT_REMOVE = 'nayzeee-streamer:client:gearRemove'

local TYPES = { tripod = true, ringlight = true, laptop = true }
local FALLBACK_MODELS = { tripod = 'prop_tv_cam_02', ringlight = 'prop_studio_light_02', laptop = 'prop_laptop_01a' }
local LIST_WAIT_MS = 15000       -- gear.list waits this long for the first load
local SAVE_DELAY_MS = 1500       -- gear.update writes are batched per gear

local gear = {}                  -- [id] = Gear
local loaded = false
local persist = false
local memoryId = 0
local busyPlayers = {}
local busyGear = {}
local pendingSave = {}

---------------------------------------------------------------------------------------------------
-- Config and small helpers

local function studio()
    return Config.Studio or {}
end

local function typeConfig(kind)
    local s = studio()
    if kind == 'tripod' then return s.Tripod or {} end
    if kind == 'ringlight' then return s.RingLight or {} end
    if kind == 'laptop' then return s.Laptop or {} end
    return {}
end

local function modelFor(kind)
    local model = typeConfig(kind).Model
    if type(model) == 'string' and model ~= '' then return model end
    if kind == 'laptop' then
        local laptop = Config.Devices and Config.Devices.Laptop
        if laptop and type(laptop.Prop) == 'string' and laptop.Prop ~= '' then return laptop.Prop end
    end
    return FALLBACK_MODELS[kind]
end

local function placeDistance()
    return (tonumber(studio().PlaceDistance) or 6.0) + 2.0
end

local function adjustDistance()
    return math.max(placeDistance(), tonumber(studio().UseDistance) or 15.0)
end

local function num(value)
    value = tonumber(value)
    if Utils.IsFinite(value) then return value end
    return nil
end

local function clampNum(value, lo, hi, decimals)
    value = num(value)
    if not value then return nil end
    if value < lo then value = lo elseif value > hi then value = hi end
    return Utils.Round(value, decimals)
end

local function cleanColor(color)
    if type(color) ~= 'table' then return nil end
    local r, g, b = num(color.r or color[1]), num(color.g or color[2]), num(color.b or color[3])
    if not (r and g and b) then return nil end
    return {
        r = Utils.Round(Utils.Clamp(r, 0, 255)),
        g = Utils.Round(Utils.Clamp(g, 0, 255)),
        b = Utils.Round(Utils.Clamp(b, 0, 255)),
    }
end

local function normalHeading(value)
    value = num(value) or 0.0
    value = value % 360.0
    return Utils.Round(value, 2)
end

local function playerPos(src)
    local ped = GetPlayerPed(src)
    if not ped or ped == 0 or not DoesEntityExist(ped) then return nil end
    return GetEntityCoords(ped)
end

local function gearPos(g)
    return vector3(g.coords.x, g.coords.y, g.coords.z)
end

local function within(src, g, maxDist)
    local pos = playerPos(src)
    if not pos then return false end
    return #(pos - gearPos(g)) <= maxDist
end

local function refOf(src, actor)
    if type(actor) == 'table' and type(actor.ref) == 'string' and actor.ref ~= '' then return actor.ref end
    local ref = Bridge.GetRef(src)
    if type(ref) == 'string' and ref ~= '' then return ref end
    return nil
end

local function canManage(src, ref, g)
    if g.owner == ref then return true end
    if studio().ShareGear then return true end
    return Bridge.IsAdmin(src) == true
end

local function ownedCount(ref)
    local n = 0
    for _, g in pairs(gear) do
        if g.owner == ref then n = n + 1 end
    end
    return n
end

local function gearId(value)
    value = num(value)
    if not value then return nil end
    value = math.floor(value)
    if value < 1 then return nil end
    return value
end

local function isCameraItem(item)
    local info = Utils.GetItemConfig(item)
    return info ~= nil and info.kind == 'camera'
end

---------------------------------------------------------------------------------------------------
-- Gear data (defaults + clamping)

local function defaults(kind)
    local d = typeConfig(kind).Defaults or {}
    if kind == 'tripod' then
        return {
            camera = nil,
            pan = clampNum(d.pan, -180, 180, 1) or 0,
            tilt = clampNum(d.tilt, -45, 45, 1) or 0,
            fov = clampNum(d.fov, 15, 90, 1) or 50,
            focus = clampNum(d.focus, 0.5, 20, 2) or 2.5,
        }
    elseif kind == 'ringlight' then
        return {
            on = d.on ~= false,
            brightness = clampNum(d.brightness, 1, 20, 1) or 8.0,
            range = clampNum(d.range, 2, 12, 1) or 6.0,
            temperature = clampNum(d.temperature, 2700, 7500) or 5600,
            color = cleanColor(d.color),
        }
    end
    return {}
end

--- New data from a partial change. Fields that are missing or invalid keep their current value.
--- Ring light color: a valid { r, g, b } sets it; false, an invalid table, or a new temperature clears it.
local function applyData(kind, base, input)
    input = type(input) == 'table' and input or {}
    if kind == 'tripod' then
        return {
            camera = base.camera,
            pan = clampNum(input.pan, -180, 180, 1) or base.pan,
            tilt = clampNum(input.tilt, -45, 45, 1) or base.tilt,
            fov = clampNum(input.fov, 15, 90, 1) or base.fov,
            focus = clampNum(input.focus, 0.5, 20, 2) or base.focus,
        }
    elseif kind == 'ringlight' then
        local out = {
            on = base.on,
            brightness = clampNum(input.brightness, 1, 20, 1) or base.brightness,
            range = clampNum(input.range, 2, 12, 1) or base.range,
            temperature = clampNum(input.temperature, 2700, 7500) or base.temperature,
            color = base.color,
        }
        if type(input.on) == 'boolean' then out.on = input.on end
        if type(input.color) == 'table' then
            out.color = cleanColor(input.color)
        elseif input.color == false or input.temperature ~= nil then
            out.color = nil
        end
        return out
    end
    return {}
end

local function encodeData(data)
    local ok, encoded = pcall(json.encode, data or {})
    return ok and encoded or '{}'
end

local function decodeData(text)
    if type(text) ~= 'string' or text == '' then return {} end
    local ok, value = pcall(json.decode, text)
    return ok and type(value) == 'table' and value or {}
end

local function makeGear(id, owner, ownerName, kind, item, model, coords, heading, data)
    return {
        id = id,
        owner = owner,
        ownerName = ownerName,
        type = kind,
        item = item,
        model = model,
        coords = { x = Utils.Round(coords.x, 4), y = Utils.Round(coords.y, 4), z = Utils.Round(coords.z, 4) },
        heading = normalHeading(heading),
        data = data,
    }
end

---------------------------------------------------------------------------------------------------
-- Database

local function hasDb()
    return type(MySQL) == 'table' and MySQL.query ~= nil
end

local function dbAwait(method, sql, params)
    if not hasDb() or not MySQL[method] then return false, 'oxmysql missing' end
    local ok, result = pcall(MySQL[method].await, sql, params)
    if not ok then
        Utils.Print('error', ('Gear database error: %s'):format(tostring(result)))
        return false, result
    end
    return true, result
end

local CREATE_SQL = [[
CREATE TABLE IF NOT EXISTS `nayzeee_streamer_gear` (
    `id` INT UNSIGNED NOT NULL AUTO_INCREMENT,
    `owner` VARCHAR(100) NOT NULL,
    `owner_name` VARCHAR(64) NULL DEFAULT NULL,
    `type` VARCHAR(16) NOT NULL,
    `item` VARCHAR(64) NOT NULL,
    `model` VARCHAR(64) NOT NULL,
    `x` DOUBLE NOT NULL,
    `y` DOUBLE NOT NULL,
    `z` DOUBLE NOT NULL,
    `heading` DOUBLE NOT NULL DEFAULT 0,
    `data` LONGTEXT NULL,
    `created_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (`id`),
    KEY `idx_nayzeee_streamer_gear_owner` (`owner`),
    KEY `idx_nayzeee_streamer_gear_type` (`type`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci]]

local function ensureTable()
    if not dbAwait('query', CREATE_SQL) then return false end
    -- Tables made from an older schema have no owner_name column.
    local ok, rows = dbAwait('query', ('SHOW COLUMNS FROM `%s` LIKE \'owner_name\''):format(TABLE))
    if ok and type(rows) == 'table' and #rows == 0 then
        dbAwait('query', ('ALTER TABLE `%s` ADD COLUMN `owner_name` VARCHAR(64) NULL DEFAULT NULL AFTER `owner`'):format(TABLE))
    end
    return true
end

local function fromRow(row)
    local id = gearId(row.id)
    local kind = row.type
    if not id or not TYPES[kind] then return nil end
    local x, y, z = num(row.x), num(row.y), num(row.z)
    if not (x and y and z) then return nil end

    local raw = decodeData(row.data)
    local data = applyData(kind, defaults(kind), raw)
    if kind == 'tripod' and type(raw.camera) == 'string' and raw.camera ~= '' then
        data.camera = raw.camera
    end

    local owner = tostring(row.owner or '')
    local ownerName = type(row.owner_name) == 'string' and row.owner_name or nil
    local item = type(row.item) == 'string' and row.item or ''
    local model = modelFor(kind) or row.model
    return makeGear(id, owner, ownerName, kind, item, model, { x = x, y = y, z = z }, row.heading, data)
end

local function loadAll()
    local ok, rows = dbAwait('query', ('SELECT `id`, `owner`, `owner_name`, `type`, `item`, `model`, `x`, `y`, `z`, `heading`, `data` FROM `%s`'):format(TABLE))
    if not ok or type(rows) ~= 'table' then return false end
    local count = 0
    for _, row in ipairs(rows) do
        local g = fromRow(row)
        if g then
            gear[g.id] = g
            count = count + 1
        end
    end
    DebugPrint('gear loaded', count)
    return true
end

local function insertGear(g)
    if not persist then
        memoryId = memoryId + 1
        return memoryId
    end
    local ok, id = dbAwait('insert',
        ('INSERT INTO `%s` (`owner`, `owner_name`, `type`, `item`, `model`, `x`, `y`, `z`, `heading`, `data`) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)'):format(TABLE),
        { g.owner, g.ownerName, g.type, g.item, g.model, g.coords.x, g.coords.y, g.coords.z, g.heading, encodeData(g.data) })
    if not ok then return nil end
    return gearId(id)
end

local function saveNow(g)
    if not persist then return true end
    local ok, result = dbAwait('update', ('UPDATE `%s` SET `data` = ?, `owner_name` = ? WHERE `id` = ?'):format(TABLE),
        { encodeData(g.data), g.ownerName, g.id })
    return ok and result ~= nil
end

local function deleteNow(id)
    if not persist then return true end
    local ok, result = dbAwait('update', ('DELETE FROM `%s` WHERE `id` = ?'):format(TABLE), { id })
    return ok and result ~= nil
end

local function writeAsync(g)
    if not persist or not hasDb() then return end
    local ok, err = pcall(MySQL.update, ('UPDATE `%s` SET `data` = ?, `owner_name` = ? WHERE `id` = ?'):format(TABLE),
        { encodeData(g.data), g.ownerName, g.id }, function() end)
    if not ok then Utils.Print('error', ('Gear save failed: %s'):format(tostring(err))) end
end

--- Batches gear.update writes (sliders can save often).
local function scheduleSave(id)
    if not persist or pendingSave[id] then return end
    pendingSave[id] = true
    SetTimeout(SAVE_DELAY_MS, function()
        if not pendingSave[id] then return end
        pendingSave[id] = nil
        local g = gear[id]
        if g then writeAsync(g) end
    end)
end

local function cancelSave(id)
    pendingSave[id] = nil
end

---------------------------------------------------------------------------------------------------
-- Sync

local function broadcastAdd(g)
    TriggerClientEvent(EVENT_ADD, -1, g)
end

local function broadcastUpdate(g)
    TriggerClientEvent(EVENT_UPDATE, -1, g)
end

local function broadcastRemove(id)
    TriggerClientEvent(EVENT_REMOVE, -1, id)
end

local function waitLoaded()
    local waited = 0
    while not loaded and waited < LIST_WAIT_MS do
        Wait(100)
        waited = waited + 100
    end
    return loaded
end

---------------------------------------------------------------------------------------------------
-- Public API

--- Gear by id, or nil.
function GearServer.Get(id)
    id = gearId(id)
    return id and gear[id] or nil
end

--- Nearest gear of a type within maxDist of coords.
--- owner: a ref string (only that owner's gear) or a function(gear) → bool filter. Returns gear, distance.
function GearServer.FindNear(coords, kind, maxDist, owner)
    local pos = Utils.ToVec3(coords)
    if not pos then return nil end
    maxDist = num(maxDist) or math.huge
    local best, bestDist
    for _, g in pairs(gear) do
        if (kind == nil or g.type == kind) then
            local match = true
            if type(owner) == 'string' then
                match = g.owner == owner
            elseif type(owner) == 'function' then
                local ok, res = pcall(owner, g)
                match = ok and res == true
            end
            if match then
                local dist = #(pos - gearPos(g))
                if dist <= maxDist and (not bestDist or dist < bestDist) then
                    best, bestDist = g, dist
                end
            end
        end
    end
    return best, bestDist
end

--- Player id streaming from this gear right now, or nil.
function GearServer.UsedBy(id)
    id = gearId(id)
    if not id or not (LiveState and LiveState.GetStreamer) then return nil end
    for _, player in ipairs(GetPlayers()) do
        local src = tonumber(player)
        if src then
            local ok, rec = pcall(LiveState.GetStreamer, src)
            if ok and type(rec) == 'table' and tonumber(rec.gearId) == id then return src end
        end
    end
    return nil
end

---------------------------------------------------------------------------------------------------
-- Handlers

local function locked(locks, key, fn, ...)
    if locks[key] then return Handlers.Err('busy') end
    locks[key] = true
    local ok, result = pcall(fn, ...)
    locks[key] = nil
    if not ok then
        Utils.Print('error', ('Gear handler error: %s'):format(tostring(result)))
        return Handlers.Err('unknown')
    end
    return result
end

local function place(src, params, actor)
    local item = params.item
    local info = Utils.GetItemConfig(item)
    local kind = info and info.kind
    if not TYPES[kind] then return Handlers.Err('invalid_item') end
    if kind == 'laptop' then
        local laptop = Config.Devices and Config.Devices.Laptop
        if not laptop or laptop.Placeable == false then return Handlers.Err('invalid_item') end
    end

    local ref = refOf(src, actor)
    if not ref then return Handlers.Err('unknown') end
    if not waitLoaded() then return Handlers.Err('busy') end

    local coords = Utils.ToVec3(params.coords)
    if not coords then return Handlers.Err('bad_request') end
    local pos = playerPos(src)
    if not pos or #(pos - coords) > placeDistance() then return Handlers.Err('too_far') end

    local limit = math.floor(tonumber(studio().MaxGearPerPlayer) or 6)
    if limit >= 0 and ownedCount(ref) >= limit then return Handlers.Err('gear_limit') end

    if not Bridge.RemoveItem(src, item, 1) then return Handlers.Err('no_item') end

    local g = makeGear(0, ref, Bridge.GetName(src), kind, item, modelFor(kind), coords, params.heading, defaults(kind))
    local id = insertGear(g)
    if not id then
        if not Bridge.AddItem(src, item, 1) then
            Utils.Print('error', ('Could not give %s back to player %s after a failed placement.'):format(item, src))
        end
        return Handlers.Err('unknown')
    end

    g.id = id
    gear[id] = g
    broadcastAdd(g)
    DebugPrint('gear placed', id, kind, ref)
    return Handlers.Ok({ gear = g })
end

local function pickup(src, g, ref)
    if not canManage(src, ref, g) then return Handlers.Err('not_owner') end
    if not within(src, g, placeDistance()) then return Handlers.Err('too_far') end
    if GearServer.UsedBy(g.id) then return Handlers.Err('occupied') end

    local camera = g.type == 'tripod' and g.data.camera or nil
    if camera and not Bridge.CanCarry(src, camera, 1) then return Handlers.Err('cant_carry') end
    if g.item ~= '' and not Bridge.CanCarry(src, g.item, 1) then return Handlers.Err('cant_carry') end

    -- Remove from the world first so nobody can take it twice, then hand the items out.
    gear[g.id] = nil
    cancelSave(g.id)

    if camera and not Bridge.AddItem(src, camera, 1) then
        gear[g.id] = g
        return Handlers.Err('cant_carry')
    end
    if g.item ~= '' and not Bridge.AddItem(src, g.item, 1) then
        if camera then Bridge.RemoveItem(src, camera, 1) end
        gear[g.id] = g
        return Handlers.Err('cant_carry')
    end

    if not deleteNow(g.id) then
        Wait(1000)
        if not deleteNow(g.id) then
            Utils.Print('error', ('Gear %s was picked up but could not be deleted from the database.'):format(g.id))
        end
    end

    broadcastRemove(g.id)
    DebugPrint('gear picked up', g.id, ref)
    return Handlers.Ok({ id = g.id, item = g.item, camera = camera })
end

local function mount(src, g, ref, item)
    if g.type ~= 'tripod' then return Handlers.Err('no_tripod') end
    if not canManage(src, ref, g) then return Handlers.Err('not_owner') end
    if not within(src, g, placeDistance()) then return Handlers.Err('too_far') end
    if type(item) ~= 'string' or not isCameraItem(item) then return Handlers.Err('invalid_item') end
    if GearServer.UsedBy(g.id) then return Handlers.Err('occupied') end

    local old = g.data.camera
    if old == item then return Handlers.Ok({ gear = g }) end
    if not Bridge.HasItem(src, item, 1) then return Handlers.Err('no_item') end
    if old and not Bridge.CanCarry(src, old, 1) then return Handlers.Err('cant_carry') end
    if not Bridge.RemoveItem(src, item, 1) then return Handlers.Err('no_item') end

    g.data.camera = item
    if not saveNow(g) then
        g.data.camera = old
        Bridge.AddItem(src, item, 1)
        return Handlers.Err('unknown')
    end

    if old and not Bridge.AddItem(src, old, 1) then
        -- Swap failed: put the old camera back on the stand and return the new one.
        g.data.camera = old
        saveNow(g)
        Bridge.AddItem(src, item, 1)
        return Handlers.Err('cant_carry')
    end

    broadcastUpdate(g)
    return Handlers.Ok({ gear = g })
end

local function unmount(src, g, ref)
    if g.type ~= 'tripod' then return Handlers.Err('no_tripod') end
    if not canManage(src, ref, g) then return Handlers.Err('not_owner') end
    if not within(src, g, placeDistance()) then return Handlers.Err('too_far') end
    local camera = g.data.camera
    if not camera then return Handlers.Err('no_camera') end
    if GearServer.UsedBy(g.id) then return Handlers.Err('occupied') end
    if not Bridge.CanCarry(src, camera, 1) then return Handlers.Err('cant_carry') end

    g.data.camera = nil
    if not saveNow(g) then
        g.data.camera = camera
        return Handlers.Err('unknown')
    end
    if not Bridge.AddItem(src, camera, 1) then
        g.data.camera = camera
        saveNow(g)
        return Handlers.Err('cant_carry')
    end

    broadcastUpdate(g)
    return Handlers.Ok({ gear = g, camera = camera })
end

local function update(src, g, ref, input)
    if not canManage(src, ref, g) then return Handlers.Err('not_owner') end
    if not within(src, g, adjustDistance()) then return Handlers.Err('too_far') end
    if type(input) ~= 'table' then return Handlers.Err('bad_request') end
    if g.type == 'laptop' then return Handlers.Ok({ gear = g }) end

    g.data = applyData(g.type, g.data, input)
    if g.owner == ref then g.ownerName = Bridge.GetName(src) end
    scheduleSave(g.id)
    broadcastUpdate(g)
    return Handlers.Ok({ gear = g })
end

--- Runs fn(src, gear, ref, ...) for an existing gear id with a per-gear lock.
local function withGear(src, params, actor, fn, ...)
    local id = gearId(params.id)
    if not id then return Handlers.Err('bad_request') end
    if not waitLoaded() then return Handlers.Err('busy') end
    local g = gear[id]
    if not g then return Handlers.Err('not_found') end
    local ref = refOf(src, actor)
    if not ref then return Handlers.Err('unknown') end
    local extra = table.pack(...)
    return locked(busyGear, id, function()
        -- The gear may have been picked up while we waited for the lock.
        if gear[id] ~= g then return Handlers.Err('not_found') end
        return fn(src, g, ref, table.unpack(extra, 1, extra.n))
    end)
end

CreateThread(function()
    while not (Handlers and Handlers.Register) do Wait(0) end

    Handlers.Register('gear.list', function()
        waitLoaded()
        local list = {}
        for _, g in pairs(gear) do list[#list + 1] = g end
        table.sort(list, function(a, b) return a.id < b.id end)
        return Handlers.Ok({ gear = list })
    end)

    Handlers.Register('gear.place', function(src, params, actor)
        params = type(params) == 'table' and params or {}
        return locked(busyPlayers, src, place, src, params, actor)
    end)

    Handlers.Register('gear.pickup', function(src, params, actor)
        params = type(params) == 'table' and params or {}
        return withGear(src, params, actor, pickup)
    end)

    Handlers.Register('gear.mount', function(src, params, actor)
        params = type(params) == 'table' and params or {}
        return withGear(src, params, actor, mount, params.item)
    end)

    Handlers.Register('gear.unmount', function(src, params, actor)
        params = type(params) == 'table' and params or {}
        return withGear(src, params, actor, unmount)
    end)

    Handlers.Register('gear.update', function(src, params, actor)
        params = type(params) == 'table' and params or {}
        return withGear(src, params, actor, update, params.data)
    end)
end)

---------------------------------------------------------------------------------------------------
-- Boot

CreateThread(function()
    persist = studio().Persist ~= false
    if persist and not hasDb() then
        Utils.Print('warn', 'oxmysql is not loaded. Placed gear is kept in memory until the next restart.')
        persist = false
    end
    if persist then
        if ensureTable() then
            if not loadAll() then
                Utils.Print('error', 'Could not load placed gear from the database.')
            end
        else
            Utils.Print('error', ('Could not create the %s table. Placing gear will fail until the database works.'):format(TABLE))
        end
    end
    loaded = true
end)

AddEventHandler('onResourceStop', function(resource)
    if resource ~= GetCurrentResourceName() then return end
    for id in pairs(pendingSave) do
        pendingSave[id] = nil
        local g = gear[id]
        if g then writeAsync(g) end
    end
end)
