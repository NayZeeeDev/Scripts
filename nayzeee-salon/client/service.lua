-- Runs one service from walking your client over to the results screen.
Svc = { active = nil }

local Cancelled = {}   -- thrown to unwind out of whichever step is running

--- Tools work faster at higher skill levels.
function Svc.speed(s) return 1 + Config.Staff.levelSpeed * (s.level - 1) end

function Svc.check()
    if Svc.active and Svc.active.stopped then error(Cancelled, 0) end
end

local sure = 0
--- Asks twice before giving up a service. True once it is really over.
function Svc.stopPressed(key)
    if GetGameTimer() < sure then
        Call('svc:cancel', nil, true)
        if Svc.active then Svc.active.stopped = true end
        return true
    end
    sure = GetGameTimer() + 3000
    Toast(('Press %s again to stop. You will not be paid.'):format(key))
    return false
end

--- Per-frame loop for hands-on work. fn returns true when the step is done.
function Svc.loop(fn)
    while true do
        Wait(0)
        Svc.check()
        Stage.frame()
        if Stage.escape then CreateThread(function() Svc.stopPressed('Esc') end) end
        if fn(Stage.dt) then return end
    end
end

--- Give the player back control until fn() is true, with a marker over point().
function Svc.walk(title, hint, point, fn)
    Stage.close()
    ClearPedTasks(PlayerPedId())
    FreezeEntityPosition(PlayerPedId(), false)
    Guide({ title = title, hint = hint, value = false, rows = false })
    while not fn() do
        Svc.check()
        if IsControlJustPressed(0, 194) then CreateThread(function() Svc.stopPressed('Backspace') end) end
        local p = point()
        if p then DrawMarker(20, p.x + 0.0, p.y + 0.0, p.z + 1.1, 0.0, 0.0, 0.0, 180.0, 0.0, 0.0, 0.22, 0.22, 0.22, 216, 169, 103, 200, true, true, 2, false, nil, nil, false) end
        Wait(0)
    end
end
function Svc.goTo(p, title, hint, radius)
    Svc.walk(title, hint or 'Backspace twice cancels the service', function() return p end,
        function() return #(GetEntityCoords(PlayerPedId()).xy - vector2(p.x, p.y)) <= (radius or 1.4) end)
end

--- The ped in the chair: a walk-in, or another player's character.
function Svc.ped()
    local s = Svc.active
    if s.net then return NetworkDoesNetworkIdExist(s.net) and NetworkGetEntityFromNetworkId(s.net) or 0 end
    local p = GetPlayerFromServerId(s.customer)
    return p ~= -1 and GetPlayerPed(p) or 0
end

--- Send a walk-in along a route while you walk there yourself. Players walk on their own.
function Svc.bring(route)
    local s = Svc.active
    s.arrived = false
    CreateThread(function()
        local ped = Svc.ped()
        if s.net and ped ~= 0 and Control(ped) then
            FreezeEntityPosition(ped, false); ClearPedTasks(ped)
            WalkIn(ped, route, function() return Svc.active == s and not s.stopped end)
        end
        s.arrived = true
    end)
end
function Svc.waitFor() while not Svc.active.arrived do Svc.check(); Wait(100) end end

--- Put the client in a pose at a station. A real player's own game does it for them.
function Svc.place(key, point, atBasin)
    local s = Svc.active
    if s.customer then TriggerServerEvent('nz_salon:pose', key, atBasin == true); Wait(900); return end
    local ped = Svc.ped()
    if ped == 0 or not Control(ped) then return end
    if key == 'seat' then Sit(ped, point, Config.SeatHeight.chairs) else Pose(ped, key, point) end
end

--- Slow turn around the finished work.
local function reveal(s)
    local ped = Svc.ped()
    if ped == 0 then return end
    Guide(nil)
    UI.rest()
    C.busy = true
    local from, target, turn
    if s.kind == 'nails' then
        local pos
        pos, _, target = Nails.view(ped, 0.24)
        from, turn = pos - target, 26.0
    else
        target = Hair.frame(ped).top - vector3(0.0, 0.0, s.kind == 'dye' and 0.10 or 0.04)
        from, turn = Hair.frame(ped).back * 0.95 + vector3(0.0, 0.0, 0.16), 150.0
    end
    local function at(deg)
        local r = math.rad(deg)
        return target + vector3(from.x * math.cos(r) - from.y * math.sin(r), from.x * math.sin(r) + from.y * math.cos(r), from.z)
    end
    Stage.open(at(-turn / 2), Stage.lookRot(at(-turn / 2), target), 40.0)
    local start, time = GetGameTimer(), 5000
    while GetGameTimer() - start < time do
        Stage.frame()
        local t = (GetGameTimer() - start) / time
        local p = at(-turn / 2 + turn * (t * t * (3 - 2 * t)))
        local r = Stage.lookRot(p, target)
        SetCamCoord(Stage.cam, p.x, p.y, p.z)
        SetCamRot(Stage.cam, r.x, r.y, r.z, 2)
        if Stage.click and t > 0.2 then break end
        Wait(0)
    end
end

--- The page's results, from the server's.
function Svc.result(r)
    local out = { service = ({ nails = 0, cut = 1, dye = 2 })[r.kind], score = r.score, grade = r.letter, base = r.base, percent = r.percent, tip = r.tip or 0,
        share = r.share, earned = r.earned, nails = r.detail.nails, sections = r.detail.sections, mixed = r.detail.mixed and UI.hex(r.detail.mixed),
        wrongShade = r.detail.rightShade == false, paid = r.paid or false, refund = r.refund or false, tips = r.tips or false }
    return { request = UI.request(r.kind, r.req), result = out }
end

function Svc.start(s)
    Svc.active = s
    local run = ({ cut = Haircut, dye = Dye, nails = Manicure })[s.kind]
    local ok, result = pcall(function()
        run.run(s)
        while true do   -- "too quick" and distance answers can be tried again
            local res, err = Call('svc:finish', run.final and run.final() or nil)
            if res then return res end
            Svc.check()
            if err == 'You have no client.' then error(Cancelled, 0) end
            Wait(1500)
        end
    end)
    Stage.setTool(nil)
    if run.cleanup then run.cleanup(s) end
    Hair.endPreview()
    if ok then
        Wait(350)   -- the finished look reaches everyone first
        local fine, err = pcall(reveal, s)
        if not fine then print('[nayzeee-salon] reveal: ' .. tostring(err)) end
    elseif result ~= Cancelled then
        print('[nayzeee-salon] service failed: ' .. tostring(result))
        Call('svc:cancel', nil, true)
        Toast('Something went wrong, so the service was stopped.')
    end
    Guide(nil)
    Stage.close()
    local me = PlayerPedId()
    FreezeEntityPosition(me, false)
    ClearPedTasks(me)
    Svc.active, C.busy = nil, false
    if ok then
        C.busy = true
        UI.open('results', Svc.result(result), true)
    else UI.rest() end
end

RegisterNetEvent('nz_salon:svc:stop', function(why)
    if Svc.active then Svc.active.stopped = true end
    Toast(why)
end)
