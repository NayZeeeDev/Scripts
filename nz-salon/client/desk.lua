-- Reception panel.
Interact.add(function()
    if Svc.active then return end
    return { { p = C.layout.reception, r = 1.8, tag = 'Reception', title = C.duty and 'Open the desk' or 'Book a service or apply', use = function()
        local d = Call('desk:open')
        if not d then return end
        C.busy = true; Interact.refresh()
        d.stock = C.stock
        C.deskOpen = true
        UI.send('desk', d)
        UI.focus(true)
    end } }
end)

--- Bottles and boxes keep moving while the panel is open.
Watch('stock', 'nzStock', function(v) if C.deskOpen then UI.send('stock', v) end end)
UI.on('desk:close', function() C.deskOpen = false; C.busy = false; UI.focus(false) end)
UI.on('desk:refresh', function()
    local d, err = Call('desk:open', nil, true)
    if d then d.stock = C.stock end
    return d or { err = err }
end)

UI.on('book:create', function(d)
    local r, err = Call('book:create', { kind = d.kind, req = d.req, bundle = d.bundle, items = d.items, rgb = Looks.currentRgb(PlayerPedId()) }, true)
    return { res = r, err = err }
end)

--- Take a waiting walk-in from the desk.
UI.on('queue:accept', function(d)
    local s, err = Call('client:accept', { id = d.id }, true)
    if not s then return { err = err } end
    C.deskOpen, C.busy = false, false
    UI.focus(false)
    CreateThread(function() Svc.start(s) end)
    return { ok = true }
end)

UI.on('book:accept', function(d)
    local s, err = Call('book:accept', { id = d.id }, true)
    if not s then return { err = err } end
    C.deskOpen, C.busy = false, false
    UI.focus(false)
    CreateThread(function() Svc.start(s) end)
    return { ok = true }
end)

--- Studio portrait: a transparent headshot the page composes onto a backdrop.
UI.on('portrait', function()
    local txd = Booth.headshot()
    return txd and { txd = txd } or { err = 'The photo did not come out. Try again.' }
end)
