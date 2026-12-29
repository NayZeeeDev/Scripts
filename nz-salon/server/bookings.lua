-- Real players as customers. The full price is held when they book; what the
-- grade does not earn is returned as each service ends, and everything that is
-- left on a cancellation.

local visits = {}
function S.visits(id)
    if not visits[id] then visits[id] = MySQL.scalar.await('SELECT visits FROM nz_salon_loyalty WHERE identifier = ?', { id }) or 0 end
    return visits[id]
end
local function stamp(id)
    visits[id] = S.visits(id) + 1
    MySQL.insert('INSERT INTO nz_salon_loyalty (identifier, visits) VALUES (?, 1) ON DUPLICATE KEY UPDATE visits = visits + 1', { id })
end

local function release(cust)
    Player(cust).state:set('nzHair', nil, true)
    TriggerClientEvent('nz_salon:book:release', cust)
end

function S.refundBooking(cust, why)
    local b = S.bookings[cust]
    if not b or not b.identifier then return end
    S.bookings[cust] = nil
    S.credit(b.identifier, b.held, 'salon-refund')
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

--- d.kind + d.req for one service, or d.items = { cut = req, ... } for a visit
--- with several. A visit that matches a bundle from the menu gets its price.
local function orderItems(d)
    if type(d.items) == 'table' and d.bundle == nil then
        local kinds, off, title = {}, Config.OwnVisit.off, Config.OwnVisit.name
        for _, k in ipairs({ 'cut', 'dye', 'nails', 'lash', 'facial' }) do if d.items[k] ~= nil then kinds[#kinds + 1] = k end end
        if #kinds < 2 then return end
        for _, b in ipairs(Config.Bundles) do
            local all = #b.kinds == #kinds
            for _, k in ipairs(b.kinds) do all = all and d.items[k] ~= nil end
            if all then off, title = b.off, b.name end
        end
        local items = {}
        for i, kind in ipairs(kinds) do
            local req = Logic.cleanRequest(kind, d.items[kind])
            if not req then return end
            items[i] = { kind = kind, req = req, price = Logic.round(Logic.price(kind, req) * (1 - off)) }
        end
        return items, title
    end
    if d.bundle == nil then
        local req = Logic.cleanRequest(d.kind, d.req)
        return req and { { kind = d.kind, req = req, price = Logic.price(d.kind, req) } }
    end
    local b, items = Logic.find(Config.Bundles, d.bundle), {}
    if not b or type(d.items) ~= 'table' then return end
    for i, kind in ipairs(b.kinds) do
        local req = Logic.cleanRequest(kind, d.items[kind])
        if not req then return end
        items[i] = { kind = kind, req = req, price = Logic.round(Logic.price(kind, req) * (1 - b.off)) }
    end
    return items, b.name
end

RPC.on('book:create', { near = 'reception' }, function(src, d)
    local items, bundle = orderItems(d)
    if not items then return nil, 'That is not on the menu.' end
    if not S.shift then return nil, 'The salon is closed.' end
    if S.bookings[src] then return nil, 'You already have a booking.' end
    if S.sessions[src] then return nil, 'Finish with your client first.' end
    if S.dutyCount() - (S.duty[src] and 1 or 0) < 1 then return nil, 'No one is on shift to take you right now.' end
    local rgb = { 74, 50, 36 }
    if type(d.rgb) == 'table' and Logic.int(d.rgb[1], 0, 255) and Logic.int(d.rgb[2], 0, 255) and Logic.int(d.rgb[3], 0, 255) then
        rgb = { d.rgb[1], d.rgb[2], d.rgb[3] }
    end
    S.bookings[src] = { status = 'paying' }   -- reserved before anything below can yield
    local loyal = (S.visits(S.ids[src]) + 1) % Config.Loyalty.every == 0
    local price = 0
    for _, i in ipairs(items) do
        if loyal then i.price = Logic.round(i.price * (1 - Config.Loyalty.off)) end
        price = price + i.price
    end
    if not Bridge.remove(src, price, 'salon-booking') then
        S.bookings[src] = nil
        return nil, ('You need $%d in the bank.'):format(price)
    end
    S.bookings[src] = { identifier = S.ids[src], name = S.names[src], items = items, next = 1, bundle = bundle, held = price, rgb = rgb, status = 'waiting' }
    for staff in pairs(S.duty) do
        if staff ~= src then TriggerClientEvent('nz_salon:book:alert', staff, { name = S.names[src], items = items, bundle = bundle }) end
    end
    return { price = price, loyal = loyal }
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
    S.refundBooking(src, 'Booking cancelled. What was left of your payment is back in your bank.')
    return true
end)

--- Start the booking's next service.
function S.beginBooking(src, cust, b)
    local item, start = b.items[b.next], Config.Hair.startLength[1]
    local s, err = S.beginService(src, item, { customer = cust, hair = b.hair or { start, start, start }, rgb = b.rgb })
    if not s then return nil, err end
    b.status, b.stylist, b.next = 'service', src, b.next + 1
    TriggerClientEvent('nz_salon:book:start', cust, { kind = item.kind, station = s.station, basin = s.basin, stylist = S.names[src], first = b.next == 2 })
    return s
end

RPC.on('book:accept', { staff = true, near = 'reception' }, function(src, d)
    local b = Logic.num(d.id) and S.bookings[d.id]
    if not b or b.status ~= 'waiting' or d.id == src then return nil, 'That booking is gone.' end
    if S.sessions[src] then return nil, 'You are already with a client.' end
    if S.carry[src] or S.vac.holder == src then return nil, 'Empty your hands first.' end
    if not S.near(d.id, 'reception', 40.0) then return nil, 'Your customer has left the salon.' end
    local s, err = S.beginBooking(src, d.id, b)
    if not s then return nil, err end
    return S.sessionView(s, b.name)
end)

--- Called from the grading code once a score is final. True while there is more
--- of the bundle to do.
function S.finishBooking(s, gross, score, detail, look)
    local cust, b = s.customer, S.bookings[s.customer]
    if not b then return false end
    local item = b.items[b.next - 1]
    b.held = b.held - item.price
    S.credit(b.identifier, item.price - gross, 'salon-part-refund')
    if look.hair or look.nails or look.brow then S.saveLook(b.identifier, look) end
    if look.hair and look.hair.rgb then b.rgb = look.hair.rgb end
    local more = b.items[b.next] ~= nil
    S.tippable[cust] = { stylist = S.ids[s.src], until_ = GetGameTimer() + 120000 }
    S.reveal[cust] = { kind = s.kind, req = s.req, score = score, stylist = S.names[s.src], until_ = GetGameTimer() + Config.Gallery.revealMinutes * 60000 }
    if more then
        b.status = 'between'
        SetTimeout(120000, function() if S.bookings[cust] == b and b.status == 'between' then S.refundBooking(cust, 'Your stylist did not carry on. The rest of your payment was returned.') end end)
    else
        S.bookings[cust] = nil
        stamp(b.identifier)
    end
    Player(cust).state:set('nzHair', nil, true)
    if look.nails then Player(cust).state:set('nzNails', look.nails, true) end
    TriggerClientEvent('nz_salon:book:done', cust, {
        kind = s.kind, req = s.req, score = score, letter = Logic.letter(score), detail = detail, paid = gross, refund = item.price - gross,
        look = look, stylist = S.names[s.src], tips = Config.Pay.customerTips, more = more, visits = S.visits(b.identifier), every = Config.Loyalty.every,
    })
    return more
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

-- Reveal booth and lookbook gallery -----------------------------------------------
S.reveal = {}
RPC.on('booth:open', { near = 'booth' }, function(src)
    local r = S.reveal[src]
    if not r or GetGameTimer() > r.until_ then return nil, 'Come back after your next appointment to take your reveal photo.' end
    return { kind = r.kind, req = r.req, score = r.score, stylist = r.stylist }
end)

--- Only ever called from the customer's own "Add to lookbook" button.
RPC.on('booth:save', { near = 'booth' }, function(src, d)
    local r, G = S.reveal[src], Config.Gallery
    if not r or GetGameTimer() > r.until_ then return nil, 'It is too late to share that visit.' end
    if d.after == nil or not S.validPhoto(d.after, G.maxBytes) or not S.validPhoto(d.before, G.maxBytes) then return nil, 'That photo could not be used. Take it again.' end
    S.reveal[src] = nil
    MySQL.insert.await("INSERT INTO nz_salon_gallery (identifier, customer, stylist, kind, req, score, before_photo, after_photo) VALUES (?, ?, ?, ?, ?, ?, NULLIF(?, ''), ?)",
        { S.ids[src], S.names[src], r.stylist, r.kind, json.encode(r.req), r.score, d.before or '', d.after })
    local cut = MySQL.scalar.await('SELECT id FROM nz_salon_gallery ORDER BY id DESC LIMIT 1 OFFSET ' .. math.floor(G.keep))
    if cut then MySQL.update('DELETE FROM nz_salon_gallery WHERE id <= ?', { cut }) end
    return true
end)

RPC.on('gallery:list', { near = 'reception' }, function(src, d)
    local G = Config.Gallery
    local page = Logic.int(d.page, 0, 1000) and d.page or 0
    local rows = MySQL.query.await(('SELECT id, identifier, customer, stylist, kind, req, score, before_photo, after_photo FROM nz_salon_gallery ORDER BY id DESC LIMIT %d OFFSET %d'):format(G.perPage + 1, page * G.perPage))
    local out = { page = page, more = #rows > G.perPage, cards = {} }
    for i = 1, math.min(#rows, G.perPage) do
        local r = rows[i]
        out.cards[i] = { id = r.id, customer = r.customer, stylist = r.stylist, kind = r.kind, req = json.decode(r.req), score = r.score, letter = Logic.letter(r.score),
            before = r.before_photo, after = r.after_photo, mine = r.identifier == S.ids[src] or S.isOwner(src) }
    end
    return out
end)

RPC.on('gallery:remove', { near = 'reception' }, function(src, d)
    if not Logic.int(d.id, 1, 4294967295) then return nil, 'Unknown photo.' end
    local who = MySQL.scalar.await('SELECT identifier FROM nz_salon_gallery WHERE id = ?', { d.id })
    if not who or (who ~= S.ids[src] and not S.isOwner(src)) then return nil, 'Only the person in it or the owner can remove a photo.' end
    MySQL.update.await('DELETE FROM nz_salon_gallery WHERE id = ?', { d.id })
    return true
end)
