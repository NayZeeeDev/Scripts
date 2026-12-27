-- Self-service nail art machine and /checknails.
Interact.add(function()
    if Svc.active or LocalPlayer.state.nzCarry then return end
    return { { p = C.layout.kiosk, r = 1.6, tag = Config.Brand.kiosk, title = 'Print your own nails', use = function()
        local d = Call('kiosk:open')
        if not d then return end
        C.busy = true; Interact.refresh()
        UI.send('kiosk', d)
        UI.focus(true)
    end } }
end)

UI.on('kiosk:close', function() C.busy = false; UI.focus(false) end)
UI.on('kiosk:remove', function()
    local ok, err = Call('kiosk:remove', nil, true)
    return { ok = ok, err = err }
end)

--- Camera that frames the backs of both hands, wherever the pose puts them.
local function frameHands(ped, dist)
    local f = Nails.frames(ped)
    local mid, nor = vector3(0.0, 0.0, 0.0), vector3(0.0, 0.0, 0.0)
    for i = 1, 10 do mid = mid + f[i].p; if i ~= 1 and i ~= 6 then nor = nor + f[i].nor end end
    mid, nor = mid / 10.0, V.norm(nor)
    local spread = #(f[3].p - f[8].p)
    local pos = mid + nor * (dist + spread * 0.75)
    return pos, Stage.lookRot(pos, mid)
end

UI.on('kiosk:print', function(d)
    local r, err = Call('kiosk:print', { shape = d.shape, colour = d.colour, design = d.design }, true)
    if not r then return { err = err } end
    CreateThread(function()
        UI.focus(false)
        local me, k = PlayerPedId(), C.layout.kiosk
        local stand = Logic.offset(k, 0.0, 0.55)
        SetEntityCoords(me, stand.x, stand.y, stand.z, false, false, false, false)
        SetEntityHeading(me, k.w + 180.0)
        Anim(me, 'print')
        Wait(500)
        local side = V.of(Logic.offset(k, 0.55, 0.75, 1.55))
        Stage.open(side, Stage.lookRot(side, V.of(Logic.offset(k, 0.0, 0.25, 1.0))), 48.0)
        UI.send('printing', { time = r.time })
        local start, bar = GetGameTimer(), V.of(Logic.offset(k, 0.0, 0.28, 1.05))
        while GetGameTimer() - start < r.time do
            local t = (GetGameTimer() - start) / r.time
            Nails.set(me, r.nails, math.floor(t * 10) + 1)
            local sweep = V.heading(k.w - 90.0) * (math.sin(t * 10 * math.pi * 2) * 0.12)
            DrawLightWithRange(bar.x + sweep.x, bar.y + sweep.y, bar.z, 8, 175, 162, 0.7, 6.0)
            Wait(0)
        end
        StopAnim(me, 'print')
        UI.send('printing', nil)
        Stage.close()
        C.busy = false
        Toast('All done. Use /checknails to show them off.', 'good')
    end)
    return { ok = true }
end)

local checking = false
RegisterCommand('checknails', function()
    if checking then checking = false; return end
    if C.busy or Svc.active then return end
    if not LocalPlayer.state.nzNails then return Toast('You have no nail art on. Visit the machine in the salon.') end
    local me = PlayerPedId()
    if IsPedInAnyVehicle(me, false) or IsEntityDead(me) then return end
    checking = true
    Anim(me, 'show')
    Wait(700)
    local pos, rot = frameHands(me, 0.28)
    Stage.open(pos, rot, 50.0)
    UI.send('hint', 'Any key to put your hands down')
    local start = GetGameTimer()
    while checking and GetGameTimer() - start < 20000 do
        DisableAllControlActions(0)
        HideHudAndRadarThisFrame()
        for _, c in ipairs({ 24, 25, 200, 22, 32, 33, 34, 35, 38, 73 }) do if IsDisabledControlJustPressed(0, c) then checking = false end end
        Wait(0)
    end
    checking = false
    UI.send('hint', nil)
    StopAnim(me, 'show')
    Stage.close()
end, false)
TriggerEvent('chat:addSuggestion', '/checknails', 'Hold your hands up and show off your nails')
