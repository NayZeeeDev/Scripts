-- Third eye (client): ox_target, qb-target and sleepless_interact with the same options.
-- A script that takes the place of ox_target or qb-target (provide 'ox_target' in its manifest) is used the same way.
-- option = { label, icon, onSelect = function(data) end, canInteract = function(entity, distance) end, distance,
--            jobs = 'police' | { police = 2 }, onDuty = true, item = 'lockpick', bones = { 'boot' } }      data = { entity, coords }
-- Everything is remembered per script and removed when that script stops.
local A = Adapters.target
local entries = {}      -- [script:id] = { owner, adapter name, how to add it again, handle }

local function allowed(o, entity, distance)
    if o.jobs and not API.HasJob(o.jobs, o.onDuty) then return false end
    if o.item and not API.HasItem(o.item) then return false end
    if not o.canInteract then return true end
    local ok, yes = pcall(o.canInteract, entity, distance)
    return ok and yes ~= false and yes ~= nil
end

local function select(o, entity, coords)
    if not o.onSelect then return end
    local has = type(entity) == 'number' and entity ~= 0 and DoesEntityExist(entity)
    o.onSelect({ entity = has and entity or nil, coords = coords or has and GetEntityCoords(entity) or nil })
end

-- ox_target -----------------------------------------------------------------
local function ox(id, options)
    local out, names = {}, {}
    for i, o in ipairs(options) do
        names[i] = id .. ':' .. i
        out[i] = {
            name = names[i], label = o.label, icon = o.icon, bones = o.bones, distance = (o.distance or 2.5) + 0.0,
            canInteract = function(entity, distance) return allowed(o, entity, distance) end,
            onSelect = function(d) d = d or {} select(o, d.entity, d.coords) end
        }
    end
    return out, names
end
-- sleepless_interact uses the same names, only its zones are different
local function family(res, zone, box)
    local function call(name, ...) return exports[res][name](nil, ...) end
    local function kind(add, remove, where)
        return {
            add = function(id, s, options)
                local list, names = ox(id, options)
                if where then call(add, s[where], list) else call(add, list) end
                return names
            end,
            remove = function(s, h) if where then call(remove, s[where], h) else call(remove, h) end end
        }
    end
    return {
        zone = zone, box = box,
        entity = kind('addLocalEntity', 'removeLocalEntity', 'entity'),
        model = kind('addModel', 'removeModel', 'models'),
        vehicle = kind('addGlobalVehicle', 'removeGlobalVehicle'),
        ped = kind('addGlobalPed', 'removeGlobalPed'),
        player = kind('addGlobalPlayer', 'removeGlobalPlayer')
    }
end

A['ox_target'] = family('ox_target', {
    add = function(id, s, options) return exports.ox_target:addSphereZone({ name = id, coords = s.coords, radius = s.radius, debug = Config.Debug, options = (ox(id, options)) }) end,
    remove = function(_, h) exports.ox_target:removeZone(h) end
}, {
    add = function(id, s, options)
        return exports.ox_target:addBoxZone({ name = id, coords = s.coords, size = s.size, rotation = s.heading, debug = Config.Debug, options = (ox(id, options)) })
    end,
    remove = function(_, h) exports.ox_target:removeZone(h) end
})

-- a floating prompt at a point. Two scripts can share a point, so only our own options are removed.
local point = {
    add = function(id, s, options)
        local list, names = ox(id, options)
        return { id = exports.sleepless_interact:addCoords(s.coords, list), names = names }
    end,
    remove = function(_, h) exports.sleepless_interact:removeCoords(h.id, h.names) end
}
A['sleepless_interact'] = family('sleepless_interact', point, point)

-- qb-target -----------------------------------------------------------------
local function atBone(o, entity)        -- it knows no bones on everything of a kind, so stand next to one
    if not o.bones then return true end
    local me = GetEntityCoords(PlayerPedId())
    for _, name in ipairs(type(o.bones) == 'table' and o.bones or { o.bones }) do
        local bone = GetEntityBoneIndexByName(entity, name)
        if bone ~= -1 and #(GetWorldPositionOfEntityBone(entity, bone) - me) <= (o.distance or 2.5) then return true end
    end
    return false
end
local function qb(options)
    local out, labels, far = {}, {}, 0.0
    for i, o in ipairs(options) do
        labels[i] = o.label
        far = math.max(far, (o.distance or 2.5) + 0.0)
        out[i] = {
            type = 'client', label = o.label, icon = o.icon,
            canInteract = function(entity, distance) return atBone(o, entity) and allowed(o, entity, distance) end,
            action = function(entity) select(o, entity) end
        }
    end
    return { options = out, distance = far }, labels
end
local function removeQbZone(_, h) exports['qb-target']:RemoveZone(h) end
A['qb-target'] = {
    zone = {
        add = function(id, s, options)
            exports['qb-target']:AddCircleZone(id, s.coords, s.radius, { name = id, debugPoly = Config.Debug, useZ = true }, (qb(options)))
            return id
        end,
        remove = removeQbZone
    },
    box = {
        add = function(id, s, options)
            exports['qb-target']:AddBoxZone(id, s.coords, s.size.y, s.size.x, { name = id, heading = s.heading, debugPoly = Config.Debug,
                minZ = s.coords.z - s.size.z / 2, maxZ = s.coords.z + s.size.z / 2 }, (qb(options)))
            return id
        end,
        remove = removeQbZone
    },
    entity = {
        add = function(_, s, options) local p, labels = qb(options) exports['qb-target']:AddTargetEntity(s.entity, p) return labels end,
        remove = function(s, h) exports['qb-target']:RemoveTargetEntity(s.entity, h) end
    },
    model = {
        add = function(_, s, options) local p, labels = qb(options) exports['qb-target']:AddTargetModel(s.models, p) return labels end,
        remove = function(s, h) exports['qb-target']:RemoveTargetModel(s.models, h) end
    },
    vehicle = {
        add = function(_, _, options) local p, labels = qb(options) exports['qb-target']:AddGlobalVehicle(p) return labels end,
        remove = function(_, h) exports['qb-target']:RemoveGlobalVehicle(h) end
    },
    ped = {
        add = function(_, _, options) local p, labels = qb(options) exports['qb-target']:AddGlobalPed(p) return labels end,
        remove = function(_, h) exports['qb-target']:RemoveGlobalPed(h) end
    },
    player = {
        add = function(_, _, options) local p, labels = qb(options) exports['qb-target']:AddGlobalPlayer(p) return labels end,
        remove = function(_, h) exports['qb-target']:RemoveGlobalPlayer(h) end
    }
}

-- ═══════════════════════════════════════════════════════════
local function create(key, e)
    local name, a = Core.Pick('target')
    if not a then return false end
    local ok, handle = Core.Try(name .. ' add ' .. e.kind, a[e.kind].add, key, e.spec, e.options)
    e.system, e.handle = ok and name or nil, handle
    return ok
end

local function remove(key)
    local e = entries[key]
    if not e then return end
    entries[key] = nil
    if e.system and Core.Started(e.system) then Core.Try(e.system .. ' remove ' .. e.kind, Adapters.target[e.system][e.kind].remove, e.spec, e.handle) end
end

local function add(kind, id, spec, options)
    if type(options) ~= 'table' then return false end
    if options.label then options = { options } end
    local owner = GetInvokingResource() or Core.Name
    local key = owner .. ':' .. tostring(id)
    remove(key)
    local e = { owner = owner, kind = kind, spec = spec, options = options }
    entries[key] = e
    return create(key, e)
end

-- id = your own name for it, used again in RemoveTarget. The same id replaces the old one.
Core.Expose('AddTargetZone', function(id, coords, radius, options) return add('zone', id, { coords = vector3(coords.x, coords.y, coords.z), radius = (radius or 1.5) + 0.0 }, options) end)
Core.Expose('AddTargetBox', function(id, coords, size, heading, options)
    return add('box', id, { coords = vector3(coords.x, coords.y, coords.z), size = size or vector3(1.5, 1.5, 2.0), heading = (heading or 0) + 0.0 }, options)
end)
Core.Expose('AddTargetEntity', function(id, entity, options) return DoesEntityExist(entity) and add('entity', id, { entity = entity }, options) or false end)
Core.Expose('AddTargetModel', function(id, models, options) return add('model', id, { models = type(models) == 'table' and models or { models } }, options) end)
Core.Expose('AddTargetVehicle', function(id, options) return add('vehicle', id, {}, options) end)
Core.Expose('AddTargetPed', function(id, options) return add('ped', id, {}, options) end)
Core.Expose('AddTargetPlayer', function(id, options) return add('player', id, {}, options) end)
Core.Expose('RemoveTarget', function(id) remove((GetInvokingResource() or Core.Name) .. ':' .. tostring(id)) end)
Core.Expose('HasTarget', function() return Core.Pick('target') ~= nil end)

local function runs(res, system) return system ~= nil and (res == system or Core.Provides(res, system)) end

AddEventHandler('onClientResourceStop', function(res)
    for key, e in pairs(entries) do
        if res == Core.Name or e.owner == res then remove(key)
        elseif runs(res, e.system) then e.system, e.handle = nil, nil end
    end
    local gone = false
    for name in pairs(A) do gone = gone or runs(res, name) end
    if gone and res ~= Core.Name then SetTimeout(100, function() TriggerEvent('nayzeee-bridge:targetChanged', (Core.Pick('target'))) end) end
end)
AddEventHandler('onClientResourceStart', function(res)
    local target = false
    for name in pairs(A) do target = target or runs(res, name) end
    if not target then return end
    SetTimeout(1000, function()      -- the target script was restarted: add everything again
        for key, e in pairs(entries) do
            if e.kind == 'entity' and not DoesEntityExist(e.spec.entity) then entries[key] = nil
            elseif not e.system then create(key, e) end
        end
        TriggerEvent('nayzeee-bridge:targetChanged', (Core.Pick('target')))
    end)
end)
