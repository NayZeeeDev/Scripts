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
--  PHONE CALLS   who hears each other
-- ═══════════════════════════════════════════════════════════
Adapters.voice['pma-voice'] = function(src, channel) exports['pma-voice']:setPlayerCall(src, channel) return true end

-- Everybody with the same number hears each other. 0 = off the call. false without a voice script that can do it.
Core.Expose('SetCallChannel', function(src, channel)
    local name, set = Core.Pick('voice')
    src, channel = Core.Src(src), tonumber(channel)
    if not set or not src or not channel or channel < 0 then return false end
    local ok, done = Core.Try(name .. ' call', set, src, math.floor(channel))
    return ok and done ~= false
end)

-- ═══════════════════════════════════════════════════════════
--  HUNGER, THIRST, STRESS   in percent. A negative number takes away.
-- ═══════════════════════════════════════════════════════════
Core.Expose('AddStatus', function(src, name, percent)
    src, percent = Core.Src(src), tonumber(percent)
    if not src or type(name) ~= 'string' or not percent or percent ~= percent or math.abs(percent) > 100 or not API.IsLoaded(src) then return false end
    if Core.Framework == 'esx' then      -- esx_status counts to a million, in the player's game
        if not Core.Started('esx_status') then return false end
        TriggerClientEvent(percent < 0 and 'esx_status:remove' or 'esx_status:add', src, name, math.floor(math.abs(percent) * 10000))
        return true
    end
    if Core.Alone or Core.Framework == 'none' then return false end
    local now = tonumber(API.GetMetadata(src, name)) or (name == 'stress' and 0 or 100)
    if not API.SetMetadata(src, name, math.max(0, math.min(100, now + percent))) then return false end
    if name == 'hunger' or name == 'thirst' then TriggerClientEvent('hud:client:UpdateNeeds', src, API.GetMetadata(src, 'hunger') or 100, API.GetMetadata(src, 'thirst') or 100) end
    if name == 'stress' then TriggerClientEvent('hud:client:UpdateStress', src, API.GetMetadata(src, 'stress') or 0) end
    return true
end)

-- ═══════════════════════════════════════════════════════════
--  SAVING THE LOOK FOR qb-clothing   It keeps the saved look on the server and has no function to read it.
--  A player can only change their own clothes with this, like with qb-clothing's own event.
-- ═══════════════════════════════════════════════════════════
local WEAR = { ['arms'] = 1, ['t-shirt'] = 1, ['torso2'] = 1, ['pants'] = 1, ['vest'] = 1, ['shoes'] = 1, ['bag'] = 1, ['mask'] = 1, ['hair'] = 1, ['accessory'] = 1,
    ['decals'] = 1, ['hat'] = 1, ['glass'] = 1, ['ear'] = 1, ['watch'] = 1, ['bracelet'] = 1 }
local lastSave = {}
RegisterNetEvent('nayzeee-bridge:saveLook', function(parts)
    local src = source
    if type(parts) ~= 'table' or Core.Pick('clothing') ~= 'qb-clothing' then return end
    local now, id = GetGameTimer(), API.GetIdentifier(src)
    if not id or lastSave[src] and now - lastSave[src] < 500 then return end
    lastSave[src] = now
    local row = MySQL.query.await('SELECT skin FROM playerskins WHERE citizenid = ? AND active = 1 LIMIT 1', { id })
    local skin = row and row[1] and Core.Json(row[1].skin)
    if not skin or not next(skin) then return end
    for name in pairs(WEAR) do
        local p = parts[name]
        local style, texture = type(p) == 'table' and tonumber(p[1]), type(p) == 'table' and tonumber(p[2])
        if style and texture and style >= -1 and style < 2000 and texture >= 0 and texture < 256 then
            skin[name] = type(skin[name]) == 'table' and skin[name] or { defaultItem = 0, defaultTexture = 0 }
            skin[name].item, skin[name].texture = math.floor(style), math.floor(texture)
        end
    end
    MySQL.update.await('UPDATE playerskins SET skin = ? WHERE citizenid = ? AND active = 1', { json.encode(skin), id })
    TriggerClientEvent('qb-clothing:client:loadPlayerClothing', src, skin)      -- so its own menu starts from the new look
end)
AddEventHandler('playerDropped', function() lastSave[source] = nil end)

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
