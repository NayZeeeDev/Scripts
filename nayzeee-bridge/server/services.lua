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
for _, res in ipairs({ 'qb-vehiclekeys', 'wasabi_carlock', 'MrNewbVehicleKeys', 'qs-vehiclekeys', 'Renewed-Vehiclekeys', 'vehicles_keys' }) do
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
--  PHONE   number(src)   mail(src, sender, subject, message)
-- ═══════════════════════════════════════════════════════════
local P = Adapters.phone

P['lb-phone'] = {
    number = function(src) return exports['lb-phone']:GetEquippedPhoneNumber(src) end,
    mail = function(src, sender, subject, message)
        local number = exports['lb-phone']:GetEquippedPhoneNumber(src)
        local address = number and exports['lb-phone']:GetEmailAddress(number)
        return address and exports['lb-phone']:SendMail({ to = address, sender = sender, subject = subject, message = message }) or false
    end
}
for _, res in ipairs({ 'yseries', 'yflip-phone' }) do
    P[res] = {
        number = function(src) return exports[res]:GetPhoneNumberBySourceId(src) end,
        mail = function(src, sender, subject, message)
            exports[res]:SendMail({ title = subject, sender = sender, senderDisplayName = sender, content = message }, 'source', src)
            return true
        end
    }
end
P['gksphone'] = {
    number = function(src) return exports.gksphone:GetPhoneBySource(src) end,
    mail = function(src, sender, subject, message)
        exports.gksphone:SendNewMail(src, { sender = sender, image = '/html/static/img/icons/mail.png', subject = subject, message = message })
        return true
    end
}
P['okokPhone'] = {
    number = function(src) return exports.okokPhone:getPhoneNumberFromSource(src) end,
    mail = function(src, sender, subject, message)
        local address = exports.okokPhone:getEmailAddressFromSource(src)
        return address and exports.okokPhone:sendEmail({ sender = sender, recipients = { address }, subject = subject, body = message }) or false
    end
}
for _, res in ipairs({ 'renewed-phone', 'qb-phone' }) do
    P[res] = {
        mail = function(src, sender, subject, message)
            exports[res]:sendNewMailToOffline(API.GetIdentifier(src), { sender = sender, subject = subject, message = message })
            return true
        end
    }
end

Core.Expose('GetPhoneNumber', function(src)
    local name, a = Core.Pick('phone')
    if a and a.number then
        local ok, number = Core.Try(name .. ' number', a.number, Core.Src(src))
        if ok and number then return tostring(number) end
    end
    local p = API.GetPlayer(src)
    return p and p.phone or nil
end)

-- without a phone script, or when it has no address yet, the player gets a notification instead
Core.Expose('SendMail', function(src, sender, subject, message)
    src = Core.Src(src)
    if not src then return false end
    local name, a = Core.Pick('phone')
    if a then
        local ok, sent = Core.Try(name .. ' mail', a.mail, src, sender, subject, message)
        if ok and sent then return true end
    end
    API.Notify(src, message, 'info', subject, 8000)
    return false
end)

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
