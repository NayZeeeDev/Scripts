--[[
    ═══════════════════════════════════════════════════════════════════════════
    NAYZEEE TATTOO - Bridge (client)
    ═══════════════════════════════════════════════════════════════════════════

    OPEN FILE (escrow_ignore).

      Bridge.GetJob()               { name, grade, onDuty } from the nztJob state bag
      Bridge.IsArtist()  Bridge.Grade()

    TARGET (ox_target | qb-target), options use one shape:
      { name, label, icon (NAYZEEE icon name), distance, canInteract(entity), onSelect(entity) }
      Bridge.Target.Sphere(name, coords, radius, options)
      Bridge.Target.Players(options)     every other player ped
      Bridge.Target.RemoveAll()
]]

function Bridge.GetJob()
    return LocalPlayer.state.nztJob
end

function Bridge.IsArtist() return Bridge.IsArtistJob(Bridge.GetJob()) end
function Bridge.Grade() return Bridge.JobGrade(Bridge.GetJob()) end

-- NAYZEEE icon names → Font Awesome for the target eye
local FA = {
    sit = 'fa-solid fa-chair', user = 'fa-solid fa-user', hand = 'fa-solid fa-hand', print = 'fa-solid fa-print',
    syringe = 'fa-solid fa-pen-nib', stand = 'fa-solid fa-person-walking', palette = 'fa-solid fa-palette',
    close = 'fa-solid fa-xmark',
}
local function fa(icon) return FA[icon] or 'fa-solid fa-circle' end

Bridge.Target = {}
local made = { zones = {}, players = {} }

local function oxOptions(options)
    local out = {}
    for _, o in ipairs(options) do
        out[#out + 1] = {
            name = o.name, label = o.label, icon = fa(o.icon), distance = o.distance or 2.0,
            canInteract = o.canInteract and function(entity) return o.canInteract(entity) end or nil,
            onSelect = function(data) o.onSelect(data.entity) end,
        }
    end
    return out
end

local function qbOptions(options)
    local out = {}
    for _, o in ipairs(options) do
        out[#out + 1] = {
            label = o.label, icon = fa(o.icon),
            canInteract = o.canInteract and function(entity) return o.canInteract(entity) end or nil,
            action = function(entity) o.onSelect(entity) end,
        }
    end
    return out
end

function Bridge.Target.Sphere(name, coords, radius, options)
    if Bridge.TargetName == 'ox_target' then
        made.zones[#made.zones + 1] = exports.ox_target:addSphereZone({
            name = name, coords = coords, radius = radius, debug = Config.Debug, options = oxOptions(options),
        })
    elseif Bridge.TargetName == 'qb-target' then
        exports['qb-target']:AddCircleZone(name, coords, radius, { name = name, debugPoly = Config.Debug, useZ = true },
            { options = qbOptions(options), distance = options[1] and options[1].distance or 2.0 })
        made.zones[#made.zones + 1] = name
    else
        NZT.Warn('no target resource found (ox_target / qb-target)')
    end
end

function Bridge.Target.Players(options)
    if Bridge.TargetName == 'ox_target' then
        exports.ox_target:addGlobalPlayer(oxOptions(options))
    elseif Bridge.TargetName == 'qb-target' then
        exports['qb-target']:AddGlobalPlayer({ options = qbOptions(options), distance = options[1] and options[1].distance or 2.0 })
    end
    for _, o in ipairs(options) do made.players[#made.players + 1] = o end
end

function Bridge.Target.RemoveAll()
    if Bridge.TargetName == 'ox_target' then
        for _, id in ipairs(made.zones) do exports.ox_target:removeZone(id) end
        local names = {}
        for _, o in ipairs(made.players) do names[#names + 1] = o.name end
        if #names > 0 then exports.ox_target:removeGlobalPlayer(names) end
    elseif Bridge.TargetName == 'qb-target' then
        for _, id in ipairs(made.zones) do exports['qb-target']:RemoveZone(id) end
        local labels = {}
        for _, o in ipairs(made.players) do labels[#labels + 1] = o.label end
        if #labels > 0 then exports['qb-target']:RemoveGlobalPlayer(labels) end
    end
    made = { zones = {}, players = {} }
end

-- ask the server for a fresh job state after framework job / duty events
for _, ev in ipairs({ 'QBCore:Client:OnJobUpdate', 'QBCore:Client:SetDuty', 'esx:setJob', 'QBCore:Client:OnPlayerLoaded', 'esx:playerLoaded' }) do
    RegisterNetEvent(ev, function() TriggerServerEvent(NZT.Event('bridge:syncJob')) end)
end
