-- Treatment suite: lash and brow, and the express facial. Both use the same
-- close view of a face lying on the bed.
Lash, Facial = {}, {}

--- Face frame: the bridge of the nose, the person's right, up the forehead, out.
local function face(ped)
    local L = Config.Lash
    local head = GetPedBoneCoords(ped, 31086, 0.0, 0.0, 0.0)
    local neck = GetPedBoneCoords(ped, 39317, 0.0, 0.0, 0.0)
    local up = V.norm(head - neck)
    local out = vector3(0.0, 0.0, 1.0)                 -- lying down, the face looks at the ceiling
    up = V.norm(up - out * V.dot(up, out))
    return { c = head + out * L.forward + up * 0.045, up = up, right = V.cross(up, out), out = out }
end
Lash.frame = face

local function at(f, x, y, lift) return f.c + f.right * x + f.up * y + f.out * (lift or 0.0) end

local function settle(s, title)
    local bed = C.layout.beds[s.station]
    s.arrived = false
    CreateThread(function()
        local ped = Svc.ped()
        if s.net and ped ~= 0 and Control(ped) then WalkIn(ped, Route.beds(bed)) end
        s.arrived = true
    end)
    Svc.goTo(Logic.offset(bed, -0.55, -1.35), ('Meet %s in the treatment room, bed %d'):format(s.name, s.station), 'Backspace twice cancels the service')
    while not s.arrived do Svc.check(); Wait(100) end
    s.poseStation = 'bed'
    Svc.place('bed', bed)
    SetEntityHeading(PlayerPedId(), bed.w + 0.0)
    Wait(900)
    local f = face(Svc.ped())
    -- Seen from the stylist's side: the forehead is at the bottom of the screen.
    local pos = f.c + f.out * 0.42 + f.up * 0.06
    local heading = math.deg(math.atan(f.up.x, -f.up.y))
    Stage.open(pos, vector3(-82.0, 0.0, heading), 40.0)
    Svc.hud({ title = title, strip = false })
    return Svc.ped()
end

local function submit(name, data)
    for _ = 1, 20 do
        local r, err = Call(name, data, true)
        if r then return end
        Svc.check()
        if not err then return end
        Wait(500)
    end
    error(name .. ' was refused', 0)
end

local function line(a, b, r, g, bl, alpha) DrawLine(a.x, a.y, a.z, b.x, b.y, b.z, r, g, bl, alpha) end
local function dot(p, size, r, g, b, a) DrawMarker(28, p.x, p.y, p.z, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, size, size, size, r, g, b, a, false, false, 2, false, nil, nil, false) end

-- Lash and brow ------------------------------------------------------------------------
function Lash.run(s)
    local ped = settle(s, 'Map the brows')
    local shape, mm = Logic.find(Config.Brows, s.req.brow), Config.Lash.mmToMetre
    local NAMES = { 'Head', 'Arch', 'Tail' }

    -- 1. Six points. The guide shows the shape; the second side mirrors the first.
    local placed = {}
    Svc.hud({ step = 1, steps = 3, title = 'Map the brows', hint = 'Click head, arch and tail on the guide, then match the other side' })
    Svc.loop(function()
        local f = face(ped)
        local p = Stage.onPlane(f.c, f.out)
        local n = #placed + 1
        local sideOf = function(i) return i <= 3 and -1.0 or 1.0 end
        line(at(f, 0.0, -0.02, 0.004), at(f, 0.0, 0.055, 0.004), 255, 255, 255, 60)        -- centre line
        for i = 1, 6 do
            local w, sd = shape.points[(i - 1) % 3 + 1], sideOf(i)
            local g = at(f, sd * w[1] * mm, w[2] * mm, 0.004)
            if i % 3 ~= 1 then local q = shape.points[(i - 2) % 3 + 1]; line(at(f, sd * q[1] * mm, q[2] * mm, 0.004), g, 8, 175, 162, 90) end
            if i >= n then dot(g, 0.0014, 8, 175, 162, i == n and 230 or 80) end
        end
        for i, b in ipairs(placed) do
            local sd = sideOf(i)
            dot(at(f, sd * b[1] * mm, b[2] * mm, 0.005), 0.0016, 255, 255, 255, 240)
            if i % 3 ~= 1 then local q = placed[i - 1]; line(at(f, sd * q[1] * mm, q[2] * mm, 0.005), at(f, sd * b[1] * mm, b[2] * mm, 0.005), 255, 255, 255, 220) end
            if i <= 3 and n > 3 and n <= 6 then dot(at(f, b[1] * mm, b[2] * mm, 0.004), 0.0010, 240, 200, 120, 200) end   -- where the mirror point falls
        end
        if not p or n > 6 then return n > 6 end
        local d = p - f.c
        local x, y = V.dot(d, f.right) / mm * sideOf(n), V.dot(d, f.up) / mm
        dot(p + f.out * 0.005, 0.0010, 255, 255, 255, 255)
        Svc.hud({ done = n - 1, total = 6, strip = { { NAMES[(n - 1) % 3 + 1], n <= 3 and 'First side' or 'Mirror it' }, { 'Out', ('%.1f mm'):format(math.max(0, x)) }, { 'Up', ('%.1f mm'):format(math.max(0, y)) } } })
        if Stage.click and x > 0 and y > 0 then placed[n] = { x, y }; PlaySoundFrontend(-1, 'NAV_UP_DOWN', 'HUD_FRONTEND_DEFAULT_SOUNDSET', true) end
        return #placed == 6
    end)
    submit('lash:step', { step = 1, brows = placed })

    -- 2. Lift: stop the curl gauge in the middle, once per eye.
    local lift, t = {}, 0.0
    Svc.hud({ step = 2, steps = 3, title = 'Set the lift', hint = 'Click when the marker is centred, one eye at a time', done = 0, total = 2 })
    Svc.loop(function(dt)
        t = t + dt * (1.15 + 0.35 * #lift)
        local v = math.sin(t * 2.2) * 50.0
        Svc.hud({ sweep = math.floor(v + 0.5), strip = { { 'Eye', #lift == 0 and 'First' or 'Second' } } })
        if Stage.click then lift[#lift + 1] = v; PlaySoundFrontend(-1, 'SELECT', 'HUD_FRONTEND_DEFAULT_SOUNDSET', true); Svc.hud({ done = #lift }) end
        return #lift == 2
    end)
    Svc.hud({ sweep = false })
    submit('lash:step', { step = 2, lift = lift })

    -- 3. Tint along each lash line without straying onto the skin.
    local N, cover, stray, hold = 9, { {}, {} }, { 0.0, 0.0 }, { 0.01, 0.01 }
    for e = 1, 2 do for i = 1, N do cover[e][i] = 0.0 end end
    Stage.setTool('mask_brush')
    Svc.hud({ step = 3, steps = 3, title = 'Brush in the tint', hint = 'Hold left click and follow each lash line', strip = false })
    Svc.loop(function(dt)
        local f = face(ped)
        local p = Stage.onPlane(f.c, f.out)
        if p then Stage.moveTool(p + f.out * 0.03, vector3(-150.0, 0.0, 0.0)) end
        local full, best, eye = 0, 1.0, nil
        for e = 1, 2 do
            local sd, prev = e == 1 and -1.0 or 1.0, nil
            for i = 1, N do
                local u = (i - 1) / (N - 1)
                local q = at(f, sd * (18 + 26 * u) * mm, (9 + 5 * math.sin(u * math.pi)) * mm, 0.004)
                if prev then line(prev, q, 8, 175, 162, 90) end
                prev = q
                if p then
                    local d = #(p - q)
                    if d < best then best, eye = d, e end
                    if Stage.held and d < 0.0075 then cover[e][i] = math.min(1.0, cover[e][i] + dt / 0.30 * Svc.speed(s)) end
                end
                local c = cover[e][i]
                if c > 0.02 then line(q, q + f.up * -0.010 * c + f.right * sd * 0.003, 24, 18, 18, 255) end
                if c >= 1.0 then full = full + 1 end
            end
        end
        if Stage.held and eye then
            hold[eye] = hold[eye] + dt
            if best > 0.011 then stray[eye] = stray[eye] + dt end
        end
        Svc.hud({ done = full, total = N * 2 })
        return full == N * 2 or (Stage.enter and full >= N)
    end)
    Stage.setTool(nil)
    local tint = {}
    for e = 1, 2 do
        local sum = 0.0
        for i = 1, N do sum = sum + cover[e][i] end
        tint[e] = { sum / N, math.min(1.0, stray[e] / hold[e]) }
    end
    submit('lash:step', { step = 3, tint = tint })
end

-- Facial ----------------------------------------------------------------------------------
local AREAS = { { 0, 62 }, { -30, 52 }, { 30, 52 }, { -38, 8 }, { 38, 8 }, { -24, -18 }, { 24, -18 }, { 0, -6 }, { 0, -42 } }   -- mm: forehead, cheeks, nose, chin
Facial.AREAS = AREAS

local function areaPoint(f, a, lift) local mm = Config.Lash.mmToMetre; return at(f, a[1] * mm, a[2] * mm, lift) end

--- Fill every area of the face. feel(dt, speed, moved, p) returns how much of
--- this frame counts as good work; its average is the step's quality.
local function cover(s, ped, seconds, look, feel)
    local v, good, time, last = {}, 0.0, 0.001, nil
    for i = 1, #AREAS do v[i] = 0.0 end
    Svc.loop(function(dt)
        local f = face(ped)
        local p = Stage.onPlane(f.c + f.out * 0.01, f.out)
        local speed = 0.0
        if p then
            Stage.moveTool(p + f.out * 0.05, vector3(-140.0, 0.0, 0.0))
            if last then speed = #(p - last) / math.max(dt, 0.001) end
            last = p
        end
        if Stage.held and p then
            good, time = good + feel(dt, speed) * dt, time + dt
            for i, a in ipairs(AREAS) do
                if #(p - areaPoint(f, a, 0.01)) < 0.030 then v[i] = math.min(1.0, v[i] + dt / seconds * Svc.speed(s)) end
            end
        end
        local full = 0
        for i, a in ipairs(AREAS) do look(f, a, v[i], areaPoint(f, a, 0.004)); if v[i] >= 1.0 then full = full + 1 end end
        Svc.hud({ done = full, total = #AREAS })
        return full == #AREAS
    end)
    return Logic.clamp(good / time, 0.0, 1.0)
end

local function guide(q, v) if v < 1.0 then dot(q, 0.0022, 8, 175, 162, 50 + math.floor(150 * (1 - v))) end end

function Facial.run(s)
    local ped = settle(s, Config.FacialSteps[1].name)
    local masked = 0.0
    local function begin(i)
        local st = Config.FacialSteps[i]
        Stage.setTool(st.tool or nil)
        Svc.hud({ step = i, steps = #Config.FacialSteps, title = st.name, hint = st.hint, strip = false, gauge = false })
    end

    begin(1)
    local heat = 0.0
    local q1 = cover(s, ped, 0.8, function(f, _, v, q)
        guide(q, v)
        if Stage.held then local a = GetGameTimer() * 0.002 + q.x * 90.0; line(q + f.out * 0.02, q + f.out * (0.05 + 0.01 * math.sin(a)) + f.right * 0.006 * math.cos(a), 235, 240, 242, math.floor(40 * (1 - v) + 10)) end
    end, function(dt, speed)
        heat = Logic.clamp(heat + dt * (speed < 0.03 and 0.9 or -0.7), 0.0, 1.0)
        Svc.hud({ gauge = math.floor(heat * 20) / 20 })
        return heat > 0.6 and 0.0 or 1.0
    end)
    submit('facial:step', { step = 1, quality = q1 })

    begin(2)
    local q2 = cover(s, ped, 0.9, function(_, _, v, q) guide(q, v); if v > 0 and v < 1 then dot(q, 0.006 * v, 245, 250, 250, 120) end end,
        function(_, speed) return (speed > 0.04 and speed < 0.55) and 1.0 or 0.35 end)
    submit('facial:step', { step = 2, quality = q2 })

    local MASK = { 92, 158, 150 }
    local function drawMask(f, peeled)
        for i, a in ipairs(AREAS) do
            local top = (a[2] + 48) / 115   -- 0 at the chin, 1 at the forehead
            if top >= peeled then
                local q, r, u = areaPoint(f, a, 0.005), f.right * 0.022, f.up * 0.020
                DrawQuad(q - r - u, q + r - u, q + r + u, q - r + u, MASK[1], MASK[2], MASK[3], math.floor(225 * (Facial.film and Facial.film[i] or 1.0)))
            end
        end
    end
    begin(3)
    Facial.film = {}
    local q3 = cover(s, ped, 0.55, function(f, a, v, q)
        guide(q, v)
        for i, x in ipairs(AREAS) do if x == a then Facial.film[i] = v end end
        if a == AREAS[#AREAS] then drawMask(f, 0.0) end
    end, function(_, speed) return speed < 0.8 and 1.0 or 0.5 end)
    submit('facial:step', { step = 3, quality = q3 })

    begin(4)
    local pulled, good, time, from, last = 0.0, 0.0, 0.001, nil, nil
    Svc.loop(function(dt)
        local f = face(ped)
        local p = Stage.onPlane(f.c, f.out)
        drawMask(f, pulled)
        if p and Stage.held then
            local y = (V.dot(p - f.c, f.up) / Config.Lash.mmToMetre + 48) / 115
            if not from and y < pulled + 0.18 then from = true end
            if from and y > pulled then
                local rate = (y - (last or y)) / math.max(dt, 0.001)       -- faces per second: a steady pull takes one to four seconds
                if last and rate > 0.02 then time = time + dt; if rate > 0.2 and rate < 1.1 then good = good + dt end end
                pulled = math.min(1.0, y)
            end
            last = y
        else from, last = nil, nil end
        Svc.hud({ done = math.floor(pulled * 100), total = 100, strip = { { 'Peeled', ('%d%%'):format(math.floor(pulled * 100)) } } })
        return pulled >= 0.97
    end)
    submit('facial:step', { step = 4, quality = Logic.clamp(good / time, 0.0, 1.0) })

    begin(5)
    local q5 = cover(s, ped, 0.5, function(_, _, v, q) guide(q, v) end, function(_, speed) return speed < 0.7 and 1.0 or 0.5 end)
    submit('facial:step', { step = 5, quality = q5 })
end

--- What a real player takes away: a little health now, easy breath for a while.
function Facial.boost(minutes)
    local B, me = Config.FacialBoost, PlayerPedId()
    SetEntityHealth(me, math.min(GetEntityMaxHealth(me), GetEntityHealth(me) + B.heal), 0)
    TriggerServerEvent('hud:server:RelieveStress', B.stress)     -- qb-hud and compatible; harmless elsewhere
    TriggerEvent('nz-salon:boost', minutes)
    Toast(('You feel refreshed. Your stamina recovers faster for %d minutes.'):format(minutes), 'good')
    CreateThread(function()
        local till = GetGameTimer() + minutes * 60000
        while GetGameTimer() < till do RestorePlayerStamina(PlayerId(), 0.35); Wait(1000) end
    end)
end
