-- Phones (server). to = { id = identifier, src = source or nil when offline, number = when already known }
--   number(to)   source(number)   message(to, title, message)   mail(to, sender, subject, message)
-- A phone that cannot reach someone offline returns false.
local P = Adapters.phone
local TEAL, ICON = '#08afa2', 'fas fa-bell'

local function game(to, action, data)      -- some phones only listen to the player's own game (client/main.lua)
    if not to.src then return false end
    TriggerClientEvent('nayzeee-bridge:phone', to.src, action, data)
    return true
end

P['lb-phone'] = {
    number = function(to) return exports['lb-phone']:GetEquippedPhoneNumber(to.src or to.id) end,
    source = function(number) return exports['lb-phone']:GetSourceFromNumber(number) end,
    message = function(to, title, message)
        local target = to.src or P['lb-phone'].number(to)
        if not target then return false end
        exports['lb-phone']:SendNotification(target, { title = title, content = message })
        return true
    end,
    mail = function(to, sender, subject, message)
        local number = P['lb-phone'].number(to)
        local address = number and exports['lb-phone']:GetEmailAddress(number)
        return address and exports['lb-phone']:SendMail({ to = address, sender = sender, subject = subject, message = message }) ~= false or false
    end
}

for _, res in ipairs({ 'yseries', 'yflip-phone' }) do
    local function target(to)
        if to.src then return 'source', to.src end
        local number = exports[res]:GetPhoneNumberByIdentifier(to.id)
        if number then return 'phoneNumber', number end
    end
    P[res] = {
        number = function(to) return to.src and exports[res]:GetPhoneNumberBySourceId(to.src) or exports[res]:GetPhoneNumberByIdentifier(to.id) end,
        source = function(number) return exports[res]:GetPlayerSourceIdByPhoneNumber(number) end,
        message = function(to, title, message)
            local kind, who = target(to)
            if not kind then return false end
            exports[res]:SendNotification({ app = 'settings', title = title, text = message, timeout = 8000 }, kind, who)
            return true
        end,
        mail = function(to, sender, subject, message)
            local kind, who = target(to)
            if not kind then return false end
            exports[res]:SendMail({ title = subject, sender = sender, senderDisplayName = sender, content = message }, kind, who)
            return true
        end
    }
end

-- Nano Phone: a source is a number, an identifier is a text. Every answer is { success, data }.
local function nano(name, ...)
    local r = exports.nn_phone[name](nil, ...)
    if type(r) == 'table' and r.success == true then return true, r.data end
    return false
end
P['nn_phone'] = {
    number = function(to) local ok, n = nano('PhoneGetNumber', to.src or to.id) return ok and n or nil end,
    source = function(number) local ok, p = nano('PhoneGetPlayer', number) return ok and type(p) == 'table' and p.source or nil end,
    message = function(to, title, message) return (nano('NotifySend', to.src or to.id, { app = 'messages', title = title:sub(1, 60), body = message:sub(1, 240) })) end,
    mail = function(to, sender, subject, message) return (nano('MailSend', to.src or to.id, { sender = sender, subject = subject, text = message })) end
}

P['17mov_Phone'] = {
    number = function(to) return to.src and exports['17mov_Phone']:GetNumberFromPlayer(to.src) or nil end,
    source = function(number) return exports['17mov_Phone']:GetPlayerSrcFromActiveNumber(number) end,
    message = function(to, title, message)
        if not to.src then return false end
        exports['17mov_Phone']:SendNotificationToSrc(to.src, { app = 'SYSTEM', title = title, message = message })
        return true
    end,
    mail = function(to, sender, subject, message)
        if to.src then exports['17mov_Phone']:Email_SendEmailBySrc(to.src, sender, subject, message, {}, true) return true end
        if to.number then exports['17mov_Phone']:Email_SendEmailByNumber(to.number, sender, subject, message, {}, true) return true end
        return false
    end
}

for _, res in ipairs({ 'qs-smartphone-pro', 'qs-smartphone' }) do
    P[res] = {
        number = function(to) return to.src and Core.Started('qs-base') and exports['qs-base']:GetPlayerPhone(to.src) or nil end,
        message = function(to, title, message)
            if not to.src then return false end
            TriggerClientEvent(res .. ':client:notification', to.src, { title = title, text = message, icon = ICON, color = TEAL, timeout = 8000 })
            return true
        end,
        mail = function(to, sender, subject, message) return game(to, 'qsmail', { res = res, sender = sender, subject = subject, message = message }) end
    }
end

P['gksphone'] = {
    number = function(to) return to.src and exports.gksphone:GetPhoneBySource(to.src) or nil end,
    message = function(to, title, message)
        if not to.src then return false end
        TriggerClientEvent('gksphone:NotificationShow', to.src, { title = title, message = message, icon = '/html/static/img/icons/messages.png', time = 8000 })
        return true
    end,
    mail = function(to, sender, subject, message)
        if not to.src then return false end
        exports.gksphone:SendNewMail(to.src, { sender = sender, image = '/html/static/img/icons/mail.png', subject = subject, message = message })
        return true
    end
}

P['okokPhone'] = {
    number = function(to) return to.src and exports.okokPhone:getPhoneNumberFromSource(to.src) or nil end,
    message = function(to, title, message)
        local number = to.number or P['okokPhone'].number(to)
        if not number then return false end
        exports.okokPhone:pushNotifyViaPhoneNumber(number, { app = 'messages', title = title, message = message, type = 'normal' })
        return true
    end,
    mail = function(to, sender, subject, message)
        local address = to.src and exports.okokPhone:getEmailAddressFromSource(to.src)
        return address and exports.okokPhone:sendEmail({ sender = sender, recipients = { address }, subject = subject, body = message }) ~= false or false
    end
}

P['npwd'] = {      -- has no mail app
    number = function(to) return to.src and exports.npwd:getPhoneNumber(to.src) or nil end,
    message = function(to, title, message) return game(to, 'npwd', { title = title, message = message }) end
}

P['roadphone'] = {
    message = function(to, title, message)
        if not to.src then return false end
        TriggerClientEvent('roadphone:notify', to.src, { app = 'Messages', title = title, message = message, timeout = 8000 })
        return true
    end,
    mail = function(to, sender, subject, message) return game(to, 'roadmail', { sender = sender, subject = subject, message = message }) end
}

P['high-phone'] = {
    message = function(to, title, message)
        if not to.src then return false end
        TriggerClientEvent('high_phone:notification', to.src, { title = title, message = message, app = 'messages', timeout = 8000 })
        return true
    end
}

for _, res in ipairs({ 'renewed-phone', 'qb-phone' }) do
    P[res] = {
        message = function(to, title, message)
            if not to.src then return false end
            TriggerClientEvent('qb-phone:client:CustomNotification', to.src, title, message, ICON, TEAL, 8000)
            return true
        end,
        mail = function(to, sender, subject, message)
            exports[res]:sendNewMailToOffline(to.id, { sender = sender, subject = subject, message = message })
            return true
        end
    }
end

-- ═══════════════════════════════════════════════════════════
local function run(action, ...)
    local name, a = Core.Pick('phone')
    if not a or not a[action] then return nil end
    local ok, result = Core.Try(name .. ' ' .. action, a[action], ...)
    return ok and result or nil
end

local function person(who)
    local id, src = Core.Who(who)
    return id and { id = id, src = src } or nil
end

local function numberOf(to)
    local number = run('number', to)
    if not number then      -- the framework keeps one too, QBCore and Qbox also for people who are offline
        local p = to.src and API.GetPlayer(to.src)
        number = p and p.phone
        if not number and not to.src and (Core.QBX or Core.Framework == 'qbcore') then
            local ok, info = Core.Try('offline number', MySQL.scalar.await, 'SELECT charinfo FROM players WHERE citizenid = ?', { to.id })
            if ok and type(info) == 'string' then ok, info = pcall(json.decode, info) end
            number = ok and type(info) == 'table' and info.phone or nil
        end
    end
    return number and tostring(number) or nil
end

-- who = a source, or an identifier for someone who may be offline
Core.Expose('GetPhoneNumber', function(who)
    local to = person(who)
    return to and numberOf(to) or nil
end)

-- the online player with this number. Spaces and dashes do not matter when the phone script has no search of its own.
Core.Expose('GetSourceByNumber', function(number)
    if number == nil or number == '' then return nil end
    number = tostring(number)
    local src = Core.Src(run('source', number))
    if src then return src end
    local want = number:gsub('%D', '')
    if want == '' then return nil end
    for _, p in ipairs(API.GetPlayers()) do
        local mine = numberOf({ id = p.identifier, src = p.source })
        if mine and mine:gsub('%D', '') == want then return p.source end
    end
    return nil
end)

local function message(to, title, text)
    if run('message', to, title, text) then return true, 'phone' end
    if to.src then API.Notify(to.src, text, 'info', title, 8000) return false, 'notify' end
    return false, nil
end

-- A short message that pops up on the phone. Returns true when the phone took it.
-- Second value: 'phone', 'notify' (no phone, shown as a normal notification) or nil (did not reach anyone)
Core.Expose('SendPhoneMessage', function(who, title, text)
    local to = person(who)
    if not to then return false, nil end
    return message(to, tostring(title or ''), tostring(text or ''))
end)

-- Returns true when it is in the mail app. Otherwise it was tried as a phone message, then as a notification.
-- Second value: 'mail', 'phone', 'notify' or nil (did not reach anyone)
Core.Expose('SendMail', function(who, sender, subject, text)
    local to = person(who)
    if not to then return false, nil end
    sender, subject, text = tostring(sender or ''), tostring(subject or ''), tostring(text or '')
    if not to.src then to.number = numberOf(to) end
    if run('mail', to, sender, subject, text) then return true, 'mail' end
    local _, how = message(to, subject, text)
    return false, how
end)
