--[[
    nayzeee-cryptomining - client bridge: character loaded / unloaded, and targeting.

    Target.Box(id, coords, size, heading, options)   options = { { label, icon, onSelect, canInteract? } }
    Target.Remove(id)

    Without a target resource the options become [E] [G] [H] prompts (rebindable under
    Settings > Key Bindings > FiveM). No per-frame loop is involved: a slow scan finds the closest
    entry, the keys are key mappings and the prompt itself is drawn by the UI.
]]

local _, _, tgt = Bridge.Detect()

--- Is a character active right now? Asks the framework itself, the login flag alone is not set by
--- every character selection.
function Bridge.Playing()
    local fw = Bridge.Detect()
    local ok, r = pcall(function()
        if fw == 'esx' then return exports['es_extended']:getSharedObject().IsPlayerLoaded() end
        if LocalPlayer.state.isLoggedIn then return true end
        local d
        if fw == 'qbx' then d = exports.qbx_core:GetPlayerData()
        elseif fw == 'qb' then d = exports['qb-core']:GetCoreObject().Functions.GetPlayerData() end
        return d ~= nil and d.citizenid ~= nil
    end)
    return ok and r == true
end

function Bridge.OnLoaded(cb)
    local done
    local function loaded() done = true cb() end
    RegisterNetEvent('esx:playerLoaded', loaded)
    RegisterNetEvent('QBCore:Client:OnPlayerLoaded', loaded)
    -- the script was started or restarted while the character is already playing: no event comes,
    -- so ask until there is an answer. During character selection the event above ends this.
    CreateThread(function()
        Wait(500)
        while not done do
            if Bridge.Playing() then loaded() break end
            Wait(1500)
        end
    end)
end

function Bridge.OnUnload(cb)
    RegisterNetEvent('QBCore:Client:OnPlayerUnload', cb)
    RegisterNetEvent('esx:onPlayerLogout', cb)
end

Target = { name = tgt, Hint = tgt and 'Hold your target key (usually ALT) and click on it' or 'Walk up to it and press the key on the screen' }
local entries = {}

if tgt == 'ox' then
    function Target.Box(id, coords, size, heading, options)
        Target.Remove(id)
        local list = {}
        for i, o in ipairs(options) do
            list[i] = { name = ('nayzeee-cryptomining:%s:%d'):format(id, i), label = o.label, icon = 'fa-solid fa-' .. o.icon, distance = 2.6, canInteract = o.canInteract, onSelect = function() CreateThread(o.onSelect) end }
        end
        entries[id] = exports.ox_target:addBoxZone({ coords = coords, size = size, rotation = heading, debug = Config.Debug, options = list })
    end
    function Target.Remove(id)
        if entries[id] then exports.ox_target:removeZone(entries[id]) entries[id] = nil end
    end
elseif tgt == 'qb' then
    function Target.Box(id, coords, size, heading, options)
        Target.Remove(id)
        local list = {}
        for i, o in ipairs(options) do
            list[i] = { label = o.label, icon = 'fa-solid fa-' .. o.icon, canInteract = o.canInteract, action = function() CreateThread(o.onSelect) end }
        end
        local name = 'nayzeee-cryptomining:' .. id
        exports['qb-target']:AddBoxZone(name, coords, size.y, size.x, { name = name, heading = heading, debugPoly = Config.Debug, minZ = coords.z - size.z / 2, maxZ = coords.z + size.z / 2 },
            { options = list, distance = 2.6 })
        entries[id] = name
    end
    function Target.Remove(id)
        if entries[id] then exports['qb-target']:RemoveZone(entries[id]) entries[id] = nil end
    end
else
    local current, scanning = nil, false

    local function usable(e)
        local out = {}
        for _, o in ipairs(e.options) do
            if #out < 3 and (not o.canInteract or o.canInteract()) then out[#out + 1] = o end
        end
        return out
    end

    -- distance to the rotated box, not to its centre: long racks stay reachable from both ends
    local function distance(e, p)
        local r = math.rad(-e.heading)
        local dx, dy = p.x - e.coords.x, p.y - e.coords.y
        local x, y = dx * math.cos(r) - dy * math.sin(r), dx * math.sin(r) + dy * math.cos(r)
        local ox, oy = math.max(0.0, math.abs(x) - e.size.x / 2), math.max(0.0, math.abs(y) - e.size.y / 2)
        local oz = math.max(0.0, math.abs(p.z - e.coords.z) - e.size.z / 2 - 1.0)
        return (ox * ox + oy * oy + oz * oz) ^ 0.5
    end

    local REACH = 1.2
    -- several things in reach (stacked racks): the one the camera points at
    local function lookedAt(list)
        local c, r = GetGameplayCamCoord(), GetGameplayCamRot(2)
        local z, x = math.rad(r.z), math.rad(r.x)
        local dx, dy, dz = -math.sin(z) * math.cos(x), math.cos(z) * math.cos(x), math.sin(x)
        local best, top = nil, -2
        for _, e in ipairs(list) do
            local ex, ey, ez = e.coords.x - c.x, e.coords.y - c.y, e.coords.z - c.z
            local dot = (ex * dx + ey * dy + ez * dz) / math.max(0.01, (ex * ex + ey * ey + ez * ez) ^ 0.5)
            if dot > top then best, top = e, dot end
        end
        return best
    end

    local shown = ''
    local function show(e)
        local labels = {}
        if e then for i, o in ipairs(usable(e)) do labels[i] = o.label end end
        current = #labels > 0 and e or nil
        local key = table.concat(labels, '|')
        if key == shown then return end
        shown = key
        SendNUIMessage({ action = 'prompt', labels = #labels > 0 and labels or nil })
    end

    local function scan()
        if scanning then return end
        scanning = true
        CreateThread(function()
            while next(entries) do
                local p, near, bd = GetEntityCoords(PlayerPedId()), {}, 1e9
                for _, e in pairs(entries) do
                    local d = distance(e, p)
                    if d < bd then bd = d end
                    if d <= REACH then near[#near + 1] = e end
                end
                show(#near > 0 and not Grid.Busy() and (#near == 1 and near[1] or lookedAt(near)) or nil)
                Wait(bd > 40 and 1500 or bd > 6 and 600 or 200)
            end
            show(nil)
            scanning = false
        end)
    end

    function Target.Box(id, coords, size, heading, options)
        entries[id] = { coords = coords, size = size, heading = heading, options = options }
        scan()
    end
    function Target.Remove(id)
        if current == entries[id] then show(nil) end
        entries[id] = nil
    end

    for i, key in ipairs({ 'E', 'G', 'H' }) do
        RegisterCommand('nayzeee_cryptomining_use' .. i, function()
            if not current or Grid.Busy() then return end
            local o = usable(current)[i]
            if o then show(nil) CreateThread(o.onSelect) end
        end, false)
        RegisterKeyMapping('nayzeee_cryptomining_use' .. i, 'Mining facility: option ' .. i, 'keyboard', key)
    end
end

function Target.Clear()
    for id in pairs(entries) do Target.Remove(id) end
end
