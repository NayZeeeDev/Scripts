-- Real players as customers. The full price is held when they book; what the
-- grade does not earn is returned at the end, everything on a cancellation.

local function release(cust)
    Player(cust).state:set('nzHair', nil, true)
    TriggerClientEvent('nz_salon:book:release', cust)
end

function S.refundBooking(cust, why)
    local b = S.bookings[cust]
    if not b or not b.identifier then return end
    S.bookings[cust] = nil
    S.credit(b.identifier, b.price, 'salon-refund')
    if GetPlayerPed(cust) ~= 0 then   -- still connected, even if they just switched character
        if why then S.toast(cust, why) end
        release(cust)
    end
end

function S.refundWaitingBookings(why)
    local list = {}
    for cust, b in pairs(S.bookings) do if b.status == 'waiting' then list[#list + 1] = cust end end
    for _, cust in ipairs(list) do S.refundBooking(cust, why) end
end

RPC.on('book:create', { near = 'reception' }, function(src, d)
    local req = Logic.cleanRequest(d.kind, d.req)
    if not req then return nil, 'That is not on the menu.' end
    if not S.shift then return nil, 'The salon is closed.' end
    if S.bookings[src] then return nil, 'You already have a booking.' end
    if S.sessions[src] then return nil, 'Finish with your client first.' end
    if S.dutyCount() - (S.duty[src] and 1 or 0) < 1 then return nil, 'No one is on shift to take you right now.' end
    local rgb = { 74, 50, 36 }
    if type(d.rgb) == 'table' and Logic.int(d.rgb[1], 0, 255) and Logic.int(d.rgb[2], 0, 255) and Logic.int(d.rgb[3], 0, 255) then
        rgb = { d.rgb[1], d.rgb[2], d.rgb[3] }
    end
    local price = Logic.price(d.kind, req)
    S.bookings[src] = { status = 'paying' }   -- reserved before the payment can yield
    if not Bridge.remove(src, price, 'salon-booking') then
        S.bookings[src] = nil
        return nil, ('You need $%d in the bank.'):format(price)
    end
    S.bookings[src] = { identifier = S.ids[src], name = S.names[src], kind = d.kind, req = req, price = price, rgb = rgb, status = 'waiting' }
    for staff in pairs(S.duty) do
        if staff ~= src then TriggerClientEvent('nz_salon:book:alert', staff, { name = S.names[src], kind = d.kind, req = req }) end
    end
    return { price = price }
end)

RPC.on('book:cancel', {}, function(src)
    local b = S.bookings[src]
    if not b or b.status == 'paying' then return nil, 'You have no booking.' end
    if b.status == 'service' then
        local stylist = b.stylist
        S.abort(stylist)
        TriggerClientEvent('nz_salon:svc:stop', stylist, 'Your customer cancelled.')
        return true
    end
    S.refundBooking(src, 'Booking cancelled and refunded.')
    return true
end)

RPC.on('book:accept', { staff = true, near = 'reception' }, function(src, d)
    local b = Logic.num(d.id) and S.bookings[d.id]
    if not b or b.status ~= 'waiting' or d.id == src then return nil, 'That booking is gone.' end
    if S.sessions[src] then return nil, 'You are already with a client.' end
    if S.carry[src] or S.vac.holder == src then return nil, 'Empty your hands first.' end
    if not S.near(d.id, 'reception', 40.0) then return nil, 'Your customer has left the salon.' end
    local start = Config.Hair.startLength[1]
    local s, err = S.beginService(src, b.kind, b.req, { customer = d.id, hair = { start, start, start }, rgb = b.rgb })
    if not s then return nil, err end
    b.status, b.stylist = 'service', src
    TriggerClientEvent('nz_salon:book:start', d.id, { kind = b.kind, station = s.station, basin = s.basin, stylist = S.names[src] })
    return S.sessionView(s, b.name)
end)

--- Called from the grading code once the score is final.
function S.finishBooking(s, gross, score, detail, look)
    local cust, b = s.customer, S.bookings[s.customer]
    if not b then return end
    S.bookings[cust] = nil
    S.credit(b.identifier, b.price - gross, 'salon-part-refund')
    S.saveLook(b.identifier, look)
    b.done = { stylist = S.ids[s.src], paid = gross }
    S.tippable[cust] = { stylist = S.ids[s.src], until_ = GetGameTimer() + 120000 }
    Player(cust).state:set('nzHair', nil, true)
    if look.nails then Player(cust).state:set('nzNails', look.nails, true) end
    TriggerClientEvent('nz_salon:book:done', cust, {
        kind = s.kind, req = s.req, score = score, letter = Logic.letter(score), detail = detail, paid = gross, refund = b.price - gross,
        look = look, stylist = S.names[s.src], tips = Config.Pay.customerTips,
    })
end

-- Tips from real players go to the stylist in full.
S.tippable = {}
RPC.on('book:tip', {}, function(src, d)
    local t = S.tippable[src]
    if not t or GetGameTimer() > t.until_ then return nil, 'It is too late to tip for that visit.' end
    local allowed = false
    for _, v in ipairs(Config.Pay.customerTips) do if v == d.amount then allowed = true end end
    if not allowed then return nil, 'Pick one of the tip amounts.' end
    S.tippable[src] = nil
    if not Bridge.remove(src, d.amount, 'salon-tip') then
        S.tippable[src] = t
        return nil, 'You do not have that much in the bank.'
    end
    S.credit(t.stylist, d.amount, 'salon-tip')
    local them = S.srcOf(t.stylist)
    if them then S.toast(them, ('%s tipped you $%d.'):format(S.names[src], d.amount), 'good') end
    return true
end)
