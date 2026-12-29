-- The reception desk: booking, clocking in, applications, the team and stock.
local portrait

--- The server's answer in the shape the page expects.
local function desk(d)
    local uses, spare = UI.stock()
    local out = {
        owner = d.owner, submitted = d.submitted, portrait = portrait or false, stock = uses, spare = spare, applicants = {},
        front = { staff = d.staff, duty = d.duty, open = d.open, hasOwner = d.hasOwner, onDuty = d.onDuty, bank = d.bank, percent = d.percent, canOrder = d.canOrder,
            team = d.team, bookings = {}, deliveries = d.deliveries or false, booking = false },
    }
    for i, a in ipairs(d.apps) do out.applicants[i] = { id = a.id, name = a.name, portrait = a.portrait, commission = a.percent, note = a.note } end
    for i, b in ipairs(d.bookings) do out.front.bookings[i] = { id = b.id, name = b.name, price = b.price, request = UI.request(b.kind, b.req) } end
    if d.booking then out.front.booking = { price = d.booking.price, request = UI.request(d.booking.kind, d.booking.req) } end
    return out
end
local function fresh() local d = Call('desk:open', nil, true); return d and desk(d) or true end

--- Ask the server, then answer with the desk as it is now.
local function act(name, data, message)
    local r, err = Call(name, data, true)
    if r == nil then return nil, err end
    return fresh(), message
end

Interact.add(function()
    if Svc.active or LocalPlayer.state.nzCarry then return end
    return { { p = C.layout.reception, r = 1.8, title = C.working() and 'Open the front desk' or 'Book a service or apply', sub = 'Reception', use = function()
        local d = Call('desk:open')
        if not d then return end
        C.busy = true; Interact.refresh()
        local out = desk(d)
        out.tab = d.staff and 6 or 0
        UI.open('desk', out, true)
    end } }
end)
Watch('stock', 'nzStock', function() if UI.screen == 'desk' then local uses, spare = UI.stock(); UI.update({ stock = uses, spare = spare }) end end)

RegisterNetEvent('nz_salon:book:alert', function(b)
    Toast(('%s booked %s. Take it at the front desk.'):format(b.name, ({ cut = 'a haircut', dye = 'a hair colour', nails = 'a manicure' })[b.kind]))
    PlaySoundFrontend(-1, 'Text_Arrive_Tone', 'Phone_SoundSet_Default', true)
    if UI.screen == 'desk' then local d = fresh(); if d ~= true then UI.update(d) end end
end)

UI.on('requestService', function(d)
    local kind, req = UI.choice(d)
    local r, err = Call('book:create', { kind = kind, req = req, rgb = Looks.currentRgb(PlayerPedId()) }, true)
    if not r then return nil, err end
    return fresh(), ('Booked for $%d. A stylist will call you over.'):format(r.price)
end)
UI.on('cancelBooking', function() return act('book:cancel') end)

UI.on('clock', function()
    local r, err = Call('staff:clock', nil, true)
    if not r then return nil, err end
    return fresh(), r.duty and 'You are clocked in. Flip the sign at the door to open.' or 'You are clocked out.'
end)

UI.on('acceptBooking', function(d)
    local s, err = Call('book:accept', { id = d.id }, true)
    if not s then return nil, err end
    C.busy = false
    CreateThread(function() Svc.start(s) end)
    return true
end)

-- Studio portrait: the game takes a cut-out headshot, the page sets it on a
-- backdrop and hands back a picture small enough to store.
local developing
UI.on('portraitReady', function(d)
    if developing then developing:resolve(type(d.image) == 'string' and d.image or false); developing = nil end
    return true
end)
UI.on('takePortrait', function()
    local shot, till = RegisterPedheadshotTransparent(PlayerPedId()), GetGameTimer() + 6000
    while not IsPedheadshotReady(shot) or not IsPedheadshotValid(shot) do
        if GetGameTimer() > till then UnregisterPedheadshot(shot); return nil, 'The portrait did not come out. Try again.' end
        Wait(50)
    end
    local p = promise.new()
    developing = p
    SendNUIMessage({ action = 'portrait', txd = GetPedheadshotTxdString(shot) })
    SetTimeout(2500, function() if developing == p then developing = nil; p:resolve(false) end end)
    local image = Citizen.Await(p)
    UnregisterPedheadshot(shot)
    if not image then return nil, 'The portrait did not come out. Try again.' end
    portrait = image
    return { portrait = image }
end)

UI.on('applyJob', function(d)
    if not portrait then return nil, 'Take a studio portrait first.' end
    return act('staff:apply', { percent = d.commission, note = d.note, portrait = portrait }, 'Your application is with the owner.')
end)
UI.on('hire', function(d) return act('staff:decide', { id = d.id, accept = true }) end)
UI.on('declineApplicant', function(d) return act('staff:decide', { id = d.id, accept = false }) end)
UI.on('fire', function(d) return act('staff:fire', { identifier = d.id }, 'They no longer work here.') end)
UI.on('report', function()
    local r, err = Call('owner:report', nil, true)
    if not r then return nil, err end
    return { report = r }
end)

UI.on('orderSupply', function(d)
    local items = {}
    for i, n in ipairs(type(d.quantities) == 'table' and d.quantities or {}) do
        local p = UI.product(i - 1)
        if p and Logic.num(n) and n > 0 then items[p.id] = n end
    end
    local r, err = Call('stock:order', { items = items }, true)
    if not r then return nil, err end
    return fresh(), ('%d bottles on the way, $%d.'):format(r.count, r.total)
end)
