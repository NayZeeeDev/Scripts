-- Runs one service from "walk your client over" to the results screen.
Svc = { active = nil }

local Cancelled = {}   -- thrown to unwind out of whichever step is running

--- Update the overlay. Only fields that changed are sent.
local last = {}
function Svc.hud(h)
    local out, any = {}, false
    for k, v in pairs(h) do
        local key = type(v) == 'table' and json.encode(v) or v
        if last[k] ~= key then last[k] = key; out[k] = v; any = true end
    end
    if any then UI.send('svc', out) end
end

--- Tools work faster at higher skill levels.
function Svc.speed(s) return 1 + Config.Staff.levelSpeed * (s.level - 1) end

function Svc.check()
    if Svc.active and Svc.active.stopped then error(Cancelled, 0) end
end

local sure = 0
local function stopPressed(key)
    if GetGameTimer() < sure then Call('svc:cancel', nil, true); error(Cancelled, 0) end
    sure = GetGameTimer() + 3000
    Toast(('Press %s again to stop. You will not be paid.'):format(key), 'warn')
end
Svc.stopPressed = stopPressed

--- Per-frame loop for hands-on work. fn returns true when the step is done.
function Svc.loop(fn)
    while true do
        Wait(0)
        Svc.check()
        Stage.frame()
        if Stage.escape then stopPressed('Esc') end
        if fn(Stage.dt) then return end
    end
end

--- Give the player back control until they reach a point.
function Svc.goTo(p, title, hint, radius)
    Stage.close()
    ClearPedTasks(PlayerPedId())
    FreezeEntityPosition(PlayerPedId(), false)
    Svc.hud({ title = title, hint = hint })
    while #(GetEntityCoords(PlayerPedId()).xy - vector2(p.x, p.y)) > (radius or 1.4) do
        Svc.check()
        if IsControlJustPressed(0, 194) then stopPressed('Backspace') end
        DrawMarker(20, p.x + 0.0, p.y + 0.0, p.z + 1.1, 0.0, 0.0, 0.0, 180.0, 0.0, 0.0, 0.22, 0.22, 0.22, 8, 175, 162, 190, true, true, 2, false, nil, nil, false)
        Wait(0)
    end
end

--- The ped in the chair: a walk-in, or another player's character.
function Svc.ped()
    local s = Svc.active
    if s.net then return NetworkDoesNetworkIdExist(s.net) and NetworkGetEntityFromNetworkId(s.net) or 0 end
    local p = GetPlayerFromServerId(s.customer)
    return p ~= -1 and GetPlayerPed(p) or 0
end

--- Put the client in a pose at a station. A real player's own game does it for them.
function Svc.place(key, point, seatHeight)
    local s = Svc.active
    if s.customer then TriggerServerEvent('nz_salon:pose', key, s.poseStation, seatHeight ~= nil); Wait(900); return end
    local ped = Svc.ped()
    if ped == 0 or not Control(ped) then return end
    if seatHeight then Sit(ped, point, seatHeight) else Pose(ped, key, point) end
end

function Svc.start(s)
    Svc.active = s
    last = {}
    UI.send('svcOpen', { kind = s.kind, req = s.req, name = s.name, patience = s.patience, decay = s.decay })
    local run = ({ cut = Haircut, dye = Dye, nails = Manicure, lash = Lash, facial = Facial })[s.kind]
    local ok, result = pcall(function()
        local r = run.run(s)
        while not r do   -- "too quick" and distance errors can be retried
            local res, err = Call('svc:finish', run.final and run.final(s) or nil)
            if res then return res end
            Svc.check()
            if err == 'You have no client.' then error(Cancelled, 0) end
            Wait(1500)
        end
        return r
    end)
    Stage.close()
    if run.cleanup then run.cleanup(s) end
    Hair.endPreview()
    local me = PlayerPedId()
    FreezeEntityPosition(me, false)
    ClearPedTasks(me)
    UI.send('finishPick', nil)
    Svc.active, C.busy = nil, false
    UI.send('svcClose')
    if ok and result then
        C.busy = true
        UI.send('results', result)
        UI.focus(true)
    elseif not ok and result ~= Cancelled then
        print('[nz-salon] service failed: ' .. tostring(result))
        Call('svc:cancel', nil, true)
        Toast('Something went wrong, so the service was stopped.', 'bad')
    end
end

--- "Next service" on the results of one part of a bundle, or just closing them.
UI.on('results:close', function(d)
    C.busy = false
    UI.focus(false)
    if d.next then CreateThread(function() local s = Call('svc:next'); if s then Svc.start(s) end end) end
end)
--- From a customer's results: point them at the ring light for their photo.
UI.on('results:booth', function()
    C.busy = false
    UI.focus(false)
    CreateThread(function()
        local b, till = C.layout.booth, GetGameTimer() + 45000
        Toast('The reveal booth is ready for you. Step onto the lit stage.', 'good')
        while GetGameTimer() < till and #(GetEntityCoords(PlayerPedId()) - V.of(b)) > 1.6 do
            DrawMarker(20, b.x + 0.0, b.y + 0.0, b.z + 1.2, 0.0, 0.0, 0.0, 180.0, 0.0, 0.0, 0.24, 0.24, 0.24, 8, 175, 162, 190, true, true, 2, false, nil, nil, false)
            Wait(0)
        end
    end)
end)
RegisterNetEvent('nz_salon:svc:stop', function(why)
    if Svc.active then Svc.active.stopped = true end
    UI.focus(false)
    Toast(why, 'warn')
end)

-- When the real customer is this player -----------------------------------------------------------
local customer
local hairBefore
RegisterNetEvent('nz_salon:book:start', function(b)
    customer = b
    local ped = PlayerPedId()
    hairBefore = { GetPedDrawableVariation(ped, 2), GetPedTextureVariation(ped, 2) }
    C.busy = true
    Interact.refresh()
    UI.send('chair', { stylist = b.stylist, kind = b.kind })
    if b.first then CreateThread(function() Booth.before() end) end
    local kind = ({ cut = 'chairs', dye = 'basins', nails = 'desks', lash = 'beds', facial = 'beds' })[b.kind]
    WalkIn(ped, Route[kind](C.layout[kind][b.kind == 'dye' and b.basin or b.station]), function() return customer == b end)
end)

RegisterNetEvent('nz_salon:pose', function(key, point, seat)
    if not customer then return end
    if seat then Sit(PlayerPedId(), point, seat) else Pose(PlayerPedId(), key, point) end
end)

local function standUp()
    customer, C.busy = nil, false
    UI.send('chair', nil)
    local me = PlayerPedId()
    FreezeEntityPosition(me, false)
    ClearPedTasks(me)
end
RegisterNetEvent('nz_salon:book:release', function()
    if customer and customer.kind == 'cut' then SetPedComponentVariation(PlayerPedId(), 2, hairBefore[1], hairBefore[2], 0) end
    standUp()
end)
RegisterNetEvent('nz_salon:book:done', function(r)
    standUp()
    if r.look.hair then Looks.applyHair(PlayerPedId(), r.look.hair, true) end
    if r.look.brow then Looks.applyHair(PlayerPedId(), { brow = r.look.brow }, true) end
    if r.look.boost then Facial.boost(r.look.boost) end
    C.busy = true
    r.customer = true
    UI.send('results', r)
    UI.focus(true)
end)
RegisterNetEvent('nz_salon:book:alert', function(b)
    UI.send('alert', b)
    PlaySoundFrontend(-1, 'Text_Arrive_Tone', 'Phone_SoundSet_Default', true)
end)
