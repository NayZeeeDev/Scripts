-- Phones (server). to = { src, id, number }: src only when the person is online.
--   notify(to, title, text)   mail(to, subject, text, sender)   number(src)   source(number)
Phones = {}

local function client(to, action, data)      -- a few phones only take this from the player's own game
    if not to.src then return false end
    TriggerClientEvent('nzm:phone', to.src, action, data)
    return true
end
local function add(name, a) Kit.Add('phone', name, a) end

-- lb-phone ------------------------------------------------------------------
local function lbNumber(to) return to.number or exports['lb-phone']:GetEquippedPhoneNumber(to.src or to.id) end
add('lb-phone', {
    from = 'docs', needs = { 'GetEquippedPhoneNumber', 'GetSourceFromNumber', 'SendNotification', 'GetEmailAddress', 'SendMail' },
    number = function(src) return exports['lb-phone']:GetEquippedPhoneNumber(src) end,
    source = function(number) return exports['lb-phone']:GetSourceFromNumber(number) end,
    notify = function(to, title, text)
        local target = to.src or lbNumber(to)
        if not target then return false end
        exports['lb-phone']:SendNotification(target, { title = title, content = text })
        return true
    end,
    mail = function(to, subject, text, sender)
        local number = lbNumber(to)
        local mail = number and exports['lb-phone']:GetEmailAddress(number)
        if not mail then return false end
        return exports['lb-phone']:SendMail({ to = mail, sender = sender, subject = subject, message = text }) ~= false
    end
})

-- YSeries / YPhone / YFlip --------------------------------------------------
for _, res in ipairs({ 'yseries', 'yflip-phone' }) do
    local function target(to)
        if to.src then return 'source', to.src end
        local number = to.number or exports[res]:GetPhoneNumberByIdentifier(to.id)
        if number then return 'phoneNumber', number end
    end
    add(res, {
        from = res == 'yseries' and 'docs' or 'unsure', needs = { 'SendNotification', 'SendMail', 'GetPhoneNumberBySourceId' },
        number = function(src) return exports[res]:GetPhoneNumberBySourceId(src) end,
        source = function(number) return exports[res]:GetPlayerSourceIdByPhoneNumber(number) end,
        notify = function(to, title, text)
            local kind, who = target(to)
            if not kind then return false end
            exports[res]:SendNotification({ app = 'settings', title = title, text = text, timeout = 8000 }, kind, who)
            return true
        end,
        mail = function(to, subject, text, sender)
            local kind, who = target(to)
            if not kind then return false end
            exports[res]:SendMail({ title = subject, sender = sender, senderDisplayName = sender, content = text }, kind, who)
            return true
        end
    })
end

-- Nano Phone: a server id is a number, a citizen ID is text --------------------
local function nn(name, ...) local r = exports['nn_phone'][name](exports['nn_phone'], ...) return type(r) == 'table' and r.success == true, type(r) == 'table' and r.data or nil end
add('nn_phone', {
    from = 'docs', needs = { 'PhoneGetNumber', 'PhoneGetPlayer', 'NotifySend', 'MailSend' },
    number = function(src) local ok, n = nn('PhoneGetNumber', src) return ok and n or nil end,
    source = function(number) local ok, p = nn('PhoneGetPlayer', tostring(number)) return ok and type(p) == 'table' and p.source or nil end,
    notify = function(to, title, text) return (nn('NotifySend', to.src or to.id, { app = 'messages', title = title:sub(1, 60), body = text:sub(1, 240) })) end,
    mail = function(to, subject, text, sender) return (nn('MailSend', to.src or to.id, { sender = sender, subject = subject, text = text })) end
})

-- 17mov Phone ---------------------------------------------------------------
add('17mov_Phone', {
    from = 'docs', needs = { 'GetNumberFromPlayer', 'GetPlayerSrcFromActiveNumber', 'SendNotificationToSrc', 'Email_SendEmailBySrc' },
    number = function(src) return exports['17mov_Phone']:GetNumberFromPlayer(src) end,
    source = function(number) return exports['17mov_Phone']:GetPlayerSrcFromActiveNumber(number) end,
    notify = function(to, title, text)
        if not to.src then return false end
        exports['17mov_Phone']:SendNotificationToSrc(to.src, { app = 'SYSTEM', title = title, message = text })
        return true
    end,
    mail = function(to, subject, text, sender)
        if to.src then exports['17mov_Phone']:Email_SendEmailBySrc(to.src, sender, subject, text, {}, true) return true end
        if to.number then exports['17mov_Phone']:Email_SendEmailByNumber(to.number, sender, subject, text, {}, true) return true end
        return false
    end
})

-- Quasar ----------------------------------------------------------------------
for _, res in ipairs({ 'qs-smartphone-pro', 'qs-smartphone' }) do
    add(res, {
        from = 'yours',
        number = function(src) return Started('qs-base') and exports['qs-base']:GetPlayerPhone(src) or nil end,
        notify = function(to, title, text)
            if not to.src then return false end
            TriggerClientEvent(res .. ':client:notification', to.src, { title = title, text = text, icon = 'fas fa-shield-halved', color = '#08afa2', timeout = 8000 })
            return true
        end,
        mail = function(to, subject, text, sender) return client(to, 'qsmail', { res = res, sender = sender, subject = subject, message = text }) end
    })
end

-- GKSPHONE ------------------------------------------------------------------
add('gksphone', {
    from = 'yours', needs = { 'SendNewMail', 'GetPhoneBySource' },
    number = function(src) return exports['gksphone']:GetPhoneBySource(src) end,
    notify = function(to, title, text)
        if not to.src then return false end
        TriggerClientEvent('gksphone:NotificationShow', to.src, { title = title, message = text, icon = '/html/static/img/icons/messages.png', time = 8000 })
        return true
    end,
    mail = function(to, subject, text, sender)
        if not to.src then return false end
        exports['gksphone']:SendNewMail(to.src, { sender = sender, image = '/html/static/img/icons/mail.png', subject = subject, message = text })
        return true
    end
})

-- okokPhone -----------------------------------------------------------------
add('okokPhone', {
    from = 'yours', needs = { 'getPhoneNumberFromSource', 'pushNotifyViaPhoneNumber', 'getEmailAddressFromSource', 'sendEmail' },
    number = function(src) return exports.okokPhone:getPhoneNumberFromSource(src) end,
    notify = function(to, title, text)
        local number = to.number or to.src and exports.okokPhone:getPhoneNumberFromSource(to.src)
        if not number then return false end
        exports.okokPhone:pushNotifyViaPhoneNumber(number, { app = 'messages', title = title, message = text, type = 'normal' })
        return true
    end,
    mail = function(to, subject, text, sender)
        local mail = to.src and exports.okokPhone:getEmailAddressFromSource(to.src)
        if not mail then return false end
        return exports.okokPhone:sendEmail({ sender = sender, recipients = { mail }, subject = subject, body = text }) ~= false
    end
})

-- npwd has no mail: everything is a notification -----------------------------
add('npwd', {
    from = 'source', needs = { 'getPhoneNumber' },
    number = function(src) return exports.npwd:getPhoneNumber(src) end,
    notify = function(to, title, text) return client(to, 'npwd', { title = title, message = text }) end
})

add('roadphone', {
    from = 'yours',
    notify = function(to, title, text)
        if not to.src then return false end
        TriggerClientEvent('roadphone:notify', to.src, { app = 'Messages', title = title, message = text, timeout = 8000 })
        return true
    end,
    mail = function(to, subject, text, sender) return client(to, 'roadmail', { sender = sender, subject = subject, message = text }) end
})
add('high-phone', {
    from = 'yours',
    notify = function(to, title, text)
        if not to.src then return false end
        TriggerClientEvent('high_phone:notification', to.src, { title = title, message = text, app = 'messages', timeout = 8000 })
        return true
    end
})
for _, res in ipairs({ 'renewed-phone', 'qb-phone' }) do
    add(res, {
        from = 'source', needs = { 'sendNewMailToOffline' },
        notify = function(to, title, text)
            if not to.src then return false end
            TriggerClientEvent('qb-phone:client:CustomNotification', to.src, title, text, 'fas fa-shield-halved', '#08afa2', 8000)
            return true
        end,
        mail = function(to, subject, text, sender)
            exports[res]:sendNewMailToOffline(to.id, { sender = sender, subject = subject, message = text })
            return true
        end
    })
end

-- ═══════════════════════════════════════════════════════════
local function person(id, src)
    return { id = id, src = src or Bridge.SourceOf(id) }
end

function Phones.Notify(id, title, text, src)
    local to = person(id, src)
    local ok, sent = Kit.Run(Kit.Get('phone'), 'notify', to, title, text)
    return ok and sent == true
end

function Phones.Mail(id, subject, text, service, src)
    local to = person(id, src)
    local sender = Config.Integrations.mailSender[service] or 'City'
    local a = Kit.Get('phone')
    local ok, sent = Kit.Run(a, 'mail', to, subject, text, sender)
    if ok and sent then return true end
    ok, sent = pcall(Config.Integrations.customMail, to, subject, text)
    if ok and sent == true then return true end
    ok, sent = Kit.Run(a, 'notify', to, subject, text)        -- no mail app, or no address yet
    return ok and sent == true
end

function Phones.Number(src)
    local ok, n = Kit.Run(Kit.Get('phone'), 'number', src)
    return ok and n and tostring(n) or nil
end
function Phones.Source(number)
    local ok, src = Kit.Run(Kit.Get('phone'), 'source', number)
    return ok and tonumber(src) or nil
end
