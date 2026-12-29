-- One shape for ox_target and qb-target. `Target.available` is false when neither runs.
Target = { available = false }

local ADAPTERS = {}

ADAPTERS.ox = {
    addZone = function(_, coords, radius, option)
        return exports.ox_target:addSphereZone({
            coords = coords, radius = radius, debug = Config.debug,
            options = { { name = option.name, icon = option.icon, label = option.label, distance = Config.interactDistance, onSelect = option.onSelect } },
        })
    end,
    removeZone = function(handle) exports.ox_target:removeZone(handle) end,
    addEntity = function(entity, option)
        exports.ox_target:addLocalEntity(entity, {
            { name = option.name, icon = option.icon, label = option.label, distance = Config.interactDistance, onSelect = option.onSelect },
        })
    end,
    removeEntity = function(entity, option) exports.ox_target:removeLocalEntity(entity, option.name) end,
}

local function qbOptions(option)
    return { options = { { icon = option.icon, label = option.label, action = option.onSelect } }, distance = Config.interactDistance }
end

ADAPTERS.qb = {
    addZone = function(name, coords, radius, option)
        exports['qb-target']:AddCircleZone(name, coords, radius, { name = name, debugPoly = Config.debug, useZ = true }, qbOptions(option))
        return name
    end,
    removeZone = function(handle) exports['qb-target']:RemoveZone(handle) end,
    addEntity = function(entity, option) exports['qb-target']:AddTargetEntity(entity, qbOptions(option)) end,
    removeEntity = function(entity, option) exports['qb-target']:RemoveTargetEntity(entity, option.label) end,
}

function Target.init()
    local adapter = ADAPTERS[Config.detect('target')]
    Target.available = adapter ~= nil
    for key, value in pairs(adapter or {}) do Target[key] = value end
end
