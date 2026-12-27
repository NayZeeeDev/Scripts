-- Reception panel.
Interact.add(function()
    if Svc.active then return end
    return { { p = C.layout.reception, r = 1.8, tag = 'Reception', title = C.duty and 'Open the desk' or 'Book a service or apply', use = function()
        local d = Call('desk:open')
        if not d then return end
        C.busy = true; Interact.refresh()
        d.stock = C.stock
        UI.send('desk', d)
        UI.focus(true)
    end } }
end)

UI.on('desk:close', function() C.busy = false; UI.focus(false) end)
UI.on('desk:refresh', function()
    local d, err = Call('desk:open', nil, true)
    if d then d.stock = C.stock end
    return d or { err = err }
end)

UI.on('book:create', function(d)
    local r, err = Call('book:create', { kind = d.kind, req = d.req, rgb = Looks.currentRgb(PlayerPedId()) }, true)
    return { res = r, err = err }
end)

UI.on('book:accept', function(d)
    local s, err = Call('book:accept', { id = d.id }, true)
    if not s then return { err = err } end
    C.busy = false
    UI.focus(false)
    CreateThread(function() Svc.start(s) end)
    return { ok = true }
end)

--- Studio portrait: a transparent headshot the page composes onto a backdrop.
UI.on('portrait', function()
    local shot = RegisterPedheadshotTransparent(PlayerPedId())
    local till = GetGameTimer() + 8000
    while not IsPedheadshotReady(shot) or not IsPedheadshotValid(shot) do
        if GetGameTimer() > till then UnregisterPedheadshot(shot); return { err = 'The photo did not come out. Try again.' } end
        Wait(50)
    end
    SetTimeout(5000, function() UnregisterPedheadshot(shot) end)
    return { txd = GetPedheadshotTxdString(shot) }
end)
