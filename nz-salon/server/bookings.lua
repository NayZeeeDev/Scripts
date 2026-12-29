-- Real players as customers. The full price is held when they book. What the
-- grade does not earn goes back to them at the end, and all of it on a cancellation.

local function close(b, status, stylist, paid, score)
    if not b.id then return end
    MySQL.update("UPDATE nzsalon_bookings SET status = ?, stylist = NULLIF(?, ''), paid = ?, score = ? WHERE id = ?", { status, stylist or '', paid or 0, score or 0, b.id })
end

function S.refundBooking(cust, why)
    local b = S.bookings[cust]
    if not b or b.status == 'paying' then return end
    S.bookings[cust] = nil
    close(b, 'refunded')
    S.credit(b.sal, b.identifier, b.price, 'refund', b.kind)
    if GetPlayerPed(cust) ~= 0 then   -- still connected, even if they just switched character
        if why then S.toast(cust, why) end
        Player(cust).state:set('nzHair', nil, true)
        TriggerClientEvent('nz_salon:book:release', cust)
    end
end

function S.refundWaiting(sal, why)
    local list = {}
    for cust, b in pairs(S.bookings) do if b.sal == sal and b.status == 'waiting' then list[#list + 1] = cust end end
    for _, cust in ipairs(list) do S.refundBooking(cust, why) end
end

--- Bookings cut short by a server stop or crash are refunded on the next start.
function S.refundUnfinished()
    for _, r in ipairs(MySQL.query.await("SELECT id, salon, customer, service, held FROM nzsalon_bookings WHERE status IN ('waiting', 'service')")) do
        if MySQL.update.await("UPDATE nzsalon_bookings SET status = 'refunded' WHERE id = ? AND status IN ('waiting', 'service')", { r.id }) > 0 then
            S.credit({ id = r.salon }, r.customer, r.held, 'refund', r.service)
        end
    end
end

RPC.on('book:create', { near = 'reception' }, function(src, d, sal)
    local req = Logic.cleanRequest(d.kind, d.req)
    if not req then return nil, 'That is not on the menu.' end
    if not sal.shift then return nil, 'The salon is closed.' end
    if S.bookings[src] then return nil, 'You already have a booking.' end
    if S.sessions[src] then return nil, 'Finish with your client first.' end
    if S.dutyCount(sal) - (S.duty[src] == sal and 1 or 0) < 1 then return nil, 'No one is on shift to take you right now.' end
    local rgb = Config.Hair.natural[2]
    if type(d.rgb) == 'table' and Logic.int(d.rgb[1], 0, 255) and Logic.int(d.rgb[2], 0, 255) and Logic.int(d.rgb[3], 0, 255) then
        rgb = { d.rgb[1], d.rgb[2], d.rgb[3] }
    end
    local price, id, name = Logic.price(d.kind, req), S.ids[src], S.names[src]
    S.bookings[src] = { status = 'paying' }   -- reserved before anything below can yield
    if not Bridge.remove(src, price, 'salon-booking') then
        S.bookings[src] = nil
        return nil, ('You need $%d in the bank.'):format(price)
    end
    local b = { sal = sal, identifier = id, name = name, kind = d.kind, req = req, price = price, rgb = rgb, status = 'waiting' }
    b.id = MySQL.insert.await('INSERT INTO nzsalon_bookings (salon, customer, customer_name, service, request, held) VALUES (?, ?, ?, ?, ?, ?)',
        { sal.id, id, name, d.kind, json.encode(req), price })
    S.bookings[src] = b
    if S.ids[src] ~= id or not sal.shift then S.refundBooking(src); return nil, 'The salon has closed. Your booking was refunded.' end
    for staff, at in pairs(S.duty) do
        if at == sal and staff ~= src then TriggerClientEvent('nz_salon:book:alert', staff, { name = name, kind = d.kind }) end
    end
    return { price = price }
end)

RPC.on('book:cancel', { anywhere = true }, function(src)
    local b = S.bookings[src]
    if not b or b.status == 'paying' then return nil, 'You have no booking.' end
    if b.status == 'service' then
        S.stopStylist(b, 'Your customer cancelled.', 'You left the chair. You were refunded in full.')
    else
        S.refundBooking(src, 'Booking cancelled. Your payment is back in your bank.')
    end
    return true
end)

--- End the service a customer is in, from the customer's side.
function S.stopStylist(b, toStylist, toCustomer)
    S.abort(b.stylist, toCustomer)
    TriggerClientEvent('nz_salon:svc:stop', b.stylist, toStylist)
end

RPC.on('book:accept', { staff = true, near = 'reception' }, function(src, d, sal)
    local b = Logic.num(d.id) and S.bookings[d.id]
    if not b or b.sal ~= sal or b.status ~= 'waiting' or d.id == src then return nil, 'That booking is gone.' end
    if not S.near(d.id, sal.layout.reception, 40.0) then return nil, 'Your customer has left the salon.' end
    local start = Config.Hair.startLength[1]
    local s, err = S.beginService(sal, src, b.kind, b.req, { customer = d.id, hair = { start, start, start }, rgb = b.rgb })
    if not s then return nil, err end
    b.status, b.stylist = 'service', src
    MySQL.update("UPDATE nzsalon_bookings SET status = 'service', stylist = ? WHERE id = ?", { S.ids[src], b.id })
    TriggerClientEvent('nz_salon:book:start', d.id, { salon = sal.id, kind = b.kind, station = s.station, basin = s.basin, stylist = S.names[src] })
    return S.sessionView(s, b.name)
end)

--- Called from the grading code once a score is final.
S.tippable = {}
function S.finishBooking(s, gross, score, detail, look)
    local cust, b = s.customer, S.bookings[s.customer]
    if not b then return end
    S.bookings[cust] = nil
    close(b, 'done', S.ids[s.src], gross, score)
    S.credit(s.sal, b.identifier, b.price - gross, 'refund', b.kind)
    S.saveLook(b.identifier, look)
    S.tippable[cust] = { sal = s.sal, stylist = S.ids[s.src], service = b.kind, till = GetGameTimer() + 120000 }
    Player(cust).state:set('nzHair', nil, true)
    if look.nails then Player(cust).state:set('nzNails', look.nails, true) end
    TriggerClientEvent('nz_salon:book:done', cust, {
        kind = s.kind, req = s.req, score = score, letter = Logic.letter(score), detail = detail, base = b.price, percent = Logic.round(gross / b.price * 1000) / 10,
        paid = gross, refund = b.price - gross, look = look, tips = Config.Pay.customerTips,
    })
end

-- Tips from real players go to the stylist in full.
RPC.on('book:tip', { anywhere = true }, function(src, d)
    local t = S.tippable[src]
    if not t or GetGameTimer() > t.till then return nil, 'It is too late to tip for that visit.' end
    local allowed = false
    for _, v in ipairs(Config.Pay.customerTips) do if v == d.amount then allowed = true end end
    if not allowed then return nil, 'Pick one of the tip amounts.' end
    S.tippable[src] = nil
    if not Bridge.remove(src, d.amount, 'salon-tip') then
        S.tippable[src] = t
        return nil, 'You do not have that much in the bank.'
    end
    S.credit(t.sal, t.stylist, d.amount, 'tip', t.service)
    local them = S.srcOf(t.stylist)
    if them then S.toast(them, ('%s tipped you $%d.'):format(S.names[src], d.amount)) end
    return true
end)
