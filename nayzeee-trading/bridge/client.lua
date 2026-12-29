Bridge = {}

local function started(resource) return GetResourceState(resource) == 'started' end

local target = Config.Target
if target == 'auto' then
    target = started('ox_target') and 'ox' or started('qb-target') and 'qb' or 'none'
end
Bridge.target = target

-- options: { { name, icon, label, distance, canInteract, onSelect } }
local function toQb(options)
    local out = {}
    for i, o in ipairs(options) do
        out[i] = { icon = o.icon, label = o.label, canInteract = o.canInteract, action = o.onSelect }
    end
    return { options = out, distance = options[1].distance or 2.0 }
end

function Bridge.addEntityTarget(entity, options)
    if target == 'ox' then exports.ox_target:addLocalEntity(entity, options) end
    if target == 'qb' then exports['qb-target']:AddTargetEntity(entity, toQb(options)) end
end

function Bridge.removeEntityTarget(entity, options)
    local names = {}
    for i, o in ipairs(options) do names[i] = o.name end
    if target == 'ox' then exports.ox_target:removeLocalEntity(entity, names) end
    if target == 'qb' then exports['qb-target']:RemoveTargetEntity(entity) end
end

function Bridge.addSphereTarget(name, coords, radius, options)
    if target == 'ox' then exports.ox_target:addSphereZone({ name = name, coords = coords, radius = radius, options = options }) end
    if target == 'qb' then exports['qb-target']:AddCircleZone(name, coords, radius, { name = name }, toQb(options)) end
end
