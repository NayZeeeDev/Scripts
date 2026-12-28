-- Notifications, vehicle keys, phone and Discord logs (server)
Core.Expose('Notify', function(src, message, kind, title, duration)
    src = Core.Src(src)
    if src then TriggerClientEvent('nayzeee-bridge:notify', src, message, kind, title, duration) end
end)

-- ═══════════════════════════════════════════════════════════
--  VEHICLE KEYS
--  Some key scripts only work from the server, the rest runs in the player's game (client/vehicle.lua)
-- ═══════════════════════════════════════════════════════════
Adapters.keys['nayzeee-garages'] = {
    give = function(src, _, plate) return exports['nayzeee-garages']:GiveKey(src, plate) end,
    remove = function(src, _, plate) return exports['nayzeee-garages']:RemoveKey(src, plate) end
}
Adapters.keys['qbx_vehiclekeys'] = {
    give = function(src, vehicle) return exports.qbx_vehiclekeys:GiveKeys(src, vehicle) end,
    remove = function(src, vehicle) return exports.qbx_vehiclekeys:RemoveKeys(src, vehicle) end
}
for _, res in ipairs({ 'qb-vehiclekeys', 'wasabi_carlock', 'MrNewbVehicleKeys', 'qs-vehiclekeys', 'Renewed-Vehiclekeys', 'vehicles_keys',
    'cd_garage', 'okokGarage', 't1ger_keys', 'mk_vehiclekeys', 'tgiann-hotwire' }) do
    Adapters.keys[res] = {}
end

local function keys(action, src, vehicle, plate)
    src = Core.Src(src)
    local name, a = Core.Pick('keys')
    if not src or not a then return false end
    if vehicle and not DoesEntityExist(vehicle) then vehicle = nil end
    plate = Core.Plate(plate or vehicle and GetVehicleNumberPlateText(vehicle))
    if not plate then return false end
    if a[action] then
        local ok, done = Core.Try(name .. ' ' .. action .. ' key', a[action], src, vehicle, plate)
        return ok and done ~= false
    end
    TriggerClientEvent('nayzeee-bridge:keys', src, action, vehicle and NetworkGetNetworkIdFromEntity(vehicle) or nil, plate)
    return true
end
-- vehicle = the entity on the server (NetworkGetEntityFromNetworkId). plate is read from it when left out.
Core.Expose('GiveKeys', function(src, vehicle, plate) return keys('give', src, vehicle, plate) end)
Core.Expose('RemoveKeys', function(src, vehicle, plate) return keys('remove', src, vehicle, plate) end)

-- ═══════════════════════════════════════════════════════════
--  DISCORD LOGS   sent in groups, so Discord does not block the server
-- ═══════════════════════════════════════════════════════════
local queue = {}
Core.Expose('Log', function(channel, title, message, color)
    local hooks = ServerConfig.Webhooks
    local url = hooks[channel] or hooks.default
    if not url or url == '' then return false end
    queue[url] = queue[url] or {}
    if #queue[url] >= 100 then return false end
    table.insert(queue[url], {
        title = tostring(title or ''):sub(1, 250), description = tostring(message or ''):sub(1, 1500), color = color or 569250,
        footer = { text = GetInvokingResource() or Core.Name }, timestamp = os.date('!%Y-%m-%dT%H:%M:%SZ')
    })
    return true
end)

CreateThread(function()
    while true do
        Wait(3000)
        for url, list in pairs(queue) do
            local embeds = {}
            while #list > 0 and #embeds < 3 do embeds[#embeds + 1] = table.remove(list, 1) end
            if #embeds > 0 then
                PerformHttpRequest(url, function(status)
                    if status >= 400 then Core.WarnOnce('hook' .. status, ('Discord refused a log (%d). Check config/server.lua.'):format(status)) end
                end, 'POST', json.encode({ username = ServerConfig.WebhookName, embeds = embeds, allowed_mentions = { parse = {} } }), { ['Content-Type'] = 'application/json' })
            end
        end
    end
end)
