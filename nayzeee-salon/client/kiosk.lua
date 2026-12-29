-- The Nail Art Studio machine, open to anyone, and /checknails.
Interact.add(function()
    if Svc.active or LocalPlayer.state.nzCarry then return end
    return { { p = C.layout.kiosk, r = 1.6, title = 'Print your own nails', sub = 'Nail Art Studio', use = function()
        local d = Call('kiosk:open')
        if not d then return end
        C.busy = true; Interact.refresh()
        UI.open('kiosk', { selection = { shape = 2, shade = 0, design = -1 } }, true)
    end, altText = LocalPlayer.state.nzNails and 'Take yours off' or nil, alt = LocalPlayer.state.nzNails and function()
        Anim(PlayerPedId(), 'print')
        Wait(1500)
        StopAnim(PlayerPedId(), 'print')
        if Call('kiosk:remove') then Toast('Your nails are back to natural.') end
    end or nil } }
end)

local function printing(r)
    UI.rest()
    C.busy = true
    local me, k = PlayerPedId(), C.layout.kiosk
    local stand = Logic.offset(k, 0.0, 0.55)
    SetEntityCoords(me, stand.x, stand.y, stand.z, false, false, false, false)
    SetEntityHeading(me, k.w + 180.0)
    Anim(me, 'print')
    Wait(500)
    Stage.at('kiosk', k, { 0.55, 0.80, 1.60 }, { 0.0, 0.25, 1.0 }, 48.0)
    local start, bar = GetGameTimer(), V.of(Logic.offset(k, 0.0, 0.28, 1.05))
    local shown = 0
    while GetGameTimer() - start < r.time do
        local t = (GetGameTimer() - start) / r.time
        local finger = math.floor(t * 10) + 1
        if finger ~= shown then shown = finger; Nails.preview = { me, r.nails, finger }; Nails.scan() end
        Guide({ title = 'Printing', hint = ('Finger %d of 10'):format(finger), value = math.floor(t * 20) / 20 })
        local sweep = V.heading(k.w - 90.0) * (math.sin(t * 10 * math.pi * 2) * 0.12)
        DrawLightWithRange(bar.x + sweep.x, bar.y + sweep.y, bar.z, 216, 169, 103, 0.7, 6.0)
        DisableAllControlActions(0)
        Wait(0)
    end
    Nails.preview = { me, r.nails, 10 }
    SetTimeout(1500, function() Nails.preview = nil end)   -- by then everyone has been told
    StopAnim(me, 'print')
    Guide(nil)
    Stage.close()
    C.busy = false
    Toast('All done. Use /checknails to show them off.')
end

UI.on('printNails', function(d)
    local _, req = UI.choice({ shape = d.shape, shade = d.shade })
    local design = Logic.num(d.design) and d.design >= 0 and Config.Designs[d.design + 1] or nil
    if Logic.num(d.design) and d.design >= 0 and not design then return nil, 'Unknown design.' end
    local r, err = Call('kiosk:print', { shape = req.shape, polish = req.polish, design = design and design.id, own = d.own or nil }, true)
    if not r then return nil, err end
    if r.nails.own then Nails.know(r.nails.own, d.own.image) end   -- we already have the picture
    CreateThread(function() Wait(400); printing(r) end)
    return true
end)

local checking = false
RegisterCommand('checknails', function()
    if checking then checking = false; return end
    if C.busy or Svc.active then return end
    if not LocalPlayer.state.nzNails then return Toast('You have no nail art on. Visit the Nail Art Studio in a salon.') end
    local me = PlayerPedId()
    if IsPedInAnyVehicle(me, false) or IsEntityDead(me) then return end
    checking = true
    Anim(me, 'show')
    Wait(700)
    local pos, rot = Nails.view(me, 0.28)
    Stage.open(pos, rot, 50.0)
    Guide({ title = 'Your nails', hint = 'Press any key to put your hands down' })
    local start = GetGameTimer()
    while checking and GetGameTimer() - start < 20000 do
        DisableAllControlActions(0)
        HideHudAndRadarThisFrame()
        for _, c in ipairs({ 24, 25, 200, 22, 32, 33, 34, 35, 38, 73 }) do if IsDisabledControlJustPressed(0, c) then checking = false end end
        Wait(0)
    end
    checking = false
    Guide(nil)
    StopAnim(me, 'show')
    Stage.close()
end, false)
TriggerEvent('chat:addSuggestion', '/checknails', 'Hold your hands up and show off your nails')
