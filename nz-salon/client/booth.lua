-- Reveal booth: a before and after photo for the lookbook, and the take-home shelf.
Booth = { shot = nil }

--- Transparent studio headshot of a ped, as a texture name the page can load.
function Booth.headshot()
    local shot = RegisterPedheadshotTransparent(PlayerPedId())
    local till = GetGameTimer() + 8000
    while not IsPedheadshotReady(shot) or not IsPedheadshotValid(shot) do
        if GetGameTimer() > till then UnregisterPedheadshot(shot); return end
        Wait(50)
    end
    SetTimeout(6000, function() UnregisterPedheadshot(shot) end)
    return GetPedheadshotTxdString(shot)
end

--- Taken quietly as an appointment starts. It stays in the page unless you
--- choose to share it at the booth.
function Booth.before()
    local txd = Booth.headshot()
    if txd then UI.send('photo', { slot = 'before', txd = txd }) end
end

Interact.add(function()
    if Svc.active or LocalPlayer.state.nzCarry then return end
    return { { p = C.layout.booth, r = 1.3, tag = 'Reveal booth', title = 'Take your reveal photo', sub = 'Before and after, for the lookbook', use = function()
        local r = Call('booth:open')
        if not r then return end
        local b, me = C.layout.booth, PlayerPedId()
        C.busy = true; Interact.refresh()
        SetEntityCoords(me, b.x, b.y, b.z + 0.04, false, false, false, false)
        SetEntityHeading(me, b.w + 0.0)
        Anim(me, 'pose')
        Stage.at('booth', b, { 0.0, 1.62, 1.52 }, { 0.0, 0.0, 1.45 }, 34.0)
        for i = 3, 1, -1 do UI.send('countdown', i); PlaySoundFrontend(-1, 'NAV_UP_DOWN', 'HUD_FRONTEND_DEFAULT_SOUNDSET', true); Wait(800) end
        UI.send('countdown', 0)
        PlaySoundFrontend(-1, 'Camera_Shoot', 'Phone_Soundset_Franklin', true)
        local txd = Booth.headshot()
        Wait(300)
        StopAnim(me, 'pose')
        ClearPedTasks(me)
        Stage.close()
        if not txd then C.busy = false; return Toast('The photo did not come out. Try again.', 'bad') end
        C.busy = true
        UI.send('reveal', { txd = txd, kind = r.kind, req = r.req, score = r.score, stylist = r.stylist })
        UI.focus(true)
    end } }
end)
UI.on('booth:close', function() C.busy = false; UI.focus(false) end)

Interact.add(function()
    if Svc.active or LocalPlayer.state.nzCarry then return end
    return { { p = C.layout.retail, r = 1.7, tag = 'Take-home shelf', title = 'Browse products', use = function()
        C.busy = true; Interact.refresh()
        UI.send('retail', { stock = C.stock })
        UI.focus(true)
    end } }
end)
UI.on('retail:close', function() C.busy = false; UI.focus(false) end)
UI.on('retail:buy', function(d)
    local r, err = Call('retail:buy', { product = d.product }, true)
    Wait(150)   -- let the shelf update arrive first
    return { err = err, name = r and r.name, price = r and r.price, stock = C.stock }
end)
