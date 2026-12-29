-- Eight-step manicure in a top-down view of the nail table.
Manicure = {}

local NATURAL, PRIMED, GLUE, TIP = { 226, 178, 166 }, { 236, 206, 196 }, { 214, 232, 236 }, { 246, 243, 238 }
local st, lampObj, trayObj

local function middle(frames)
    local m = vector3(0.0, 0.0, 0.0)
    for i = 1, 10 do m = m + frames[i].p end
    return m / 10.0
end

--- Every nail as it stands right now: natural, primed, glued, tipped, painted.
local function draw(frames)
    for i, f in ipairs(frames) do
        local n = st.nails[i]
        local profile = n.angle and Logic.profileFor(n.angle * n.filed) or Logic.nailProfile.square
        if n.tip then
            Nails.plate(f, { len = n.len, profile = profile, rgb = TIP })
            if n.paint > 0 then Nails.plate(f, { len = n.len, profile = profile, rgb = st.rgb, to = n.paint, lift = 0.0004 }) end
        else
            Nails.plate(f, { len = 11, profile = Logic.nailProfile.round, rgb = NATURAL })
            if n.prep > 0 then Nails.plate(f, { len = 11, profile = Logic.nailProfile.round, rgb = PRIMED, to = n.prep, lift = 0.0003 }) end
            if n.glue > 0 then Nails.plate(f, { len = 11, profile = Logic.nailProfile.round, rgb = GLUE, alpha = 190, to = n.glue, lift = 0.0006 }) end
        end
    end
end

local function nearest(frames, reach, want)
    local best, at = reach or 0.035, nil
    for i, f in ipairs(frames) do
        if not want or want(st.nails[i]) then
            local d = Stage.reach(f.p + f.dir * 0.007)
            if d < best then best, at = d, i end
        end
    end
    return at
end

--- Which of the ten nails are finished, thumb to little finger, left hand first.
local function dots(test) local s = ''; for i = 1, 10 do s = s .. (test(st.nails[i]) and '1' or '0') end; return s end
local function count(test) local n = 0; for i = 1, 10 do if test(st.nails[i]) then n = n + 1 end end; return n end

local function followCursor(frames, roll)
    local p = Stage.onPlane(middle(frames) + vector3(0.0, 0.0, 0.012), vector3(0.0, 0.0, 1.0))
    if p then Stage.moveTool(p, vector3(-35.0, roll or 0.0, st.desk.w)) end
    return p
end

local function step(s, n)
    local info = Config.NailSteps[n]
    st.step = n
    Svc.hud({ step = n, steps = 8, title = info[1], hint = info[2], strip = false })
end

--- Close a step on the server, waiting out its minimum time if needed.
local function done(n)
    for _ = 1, 20 do
        local r, err = Call('nails:step', { step = n }, true)
        if r then return end
        Svc.check()
        if not err then return end
        Wait(500)
    end
    error('step ' .. n .. ' was refused', 0)
end

--- Steps 1, 2 and 7: hold the button over each nail until its field fills up.
local function fill(s, field, tool, seconds)
    Stage.setTool(tool)
    local last
    Svc.loop(function(dt)
        local frames = Nails.frames(Svc.ped())
        followCursor(frames)
        draw(frames)
        local at = nearest(frames, nil, function(n) return n[field] < 1 end)
        if at and Stage.held then
            local n = st.nails[at]
            n[field] = math.min(1.0, n[field] + dt / seconds * Svc.speed(s))
            if n[field] == 1.0 then PlaySoundFrontend(-1, 'NAV_UP_DOWN', 'HUD_FRONTEND_DEFAULT_SOUNDSET', true) end
            last = at
        end
        local full = count(function(n) return n[field] >= 1 end)
        Svc.hud({ done = full, total = 10, dots = dots(function(x) return x[field] >= 1 end), cursor = at and Stage.held and math.floor(st.nails[at][field] * 20) / 20 or false })
        return full == 10
    end)
    Stage.setTool(nil)
end

local function tips(s)
    local held, deskTop = false, nil
    Svc.loop(function()
        local frames = Nails.frames(Svc.ped())
        draw(frames)
        local c = middle(frames)
        if not trayObj and not deskTop then
            -- Beside the hands rather than at a fixed spot on the desk, so it is always in shot.
            deskTop = V.of(Logic.offset({ x = c.x, y = c.y, z = c.z, w = st.desk.w }, 0.30, -0.08, -0.02))
            trayObj = Props.spawn('tip_tray', deskTop, st.desk.w)
        end
        DrawMarker(28, deskTop.x, deskTop.y, deskTop.z + 0.01, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.035, 0.035, 0.008, 8, 175, 162, held and 40 or 130, false, false, 2, false, nil, nil, false)
        if held then
            local p = Stage.onPlane(c + vector3(0.0, 0.0, 0.015), vector3(0.0, 0.0, 1.0))
            if p then
                local f = V.heading(st.desk.w)
                Nails.plate({ p = p, dir = f * -1.0, nor = vector3(0.0, 0.0, 1.0), right = V.cross(f * -1.0, vector3(0.0, 0.0, 1.0)), hw = 0.0058 },
                    { len = 26, profile = Logic.nailProfile.square, rgb = TIP })
            end
        end
        if Stage.click then
            if held then
                local at = nearest(frames, 0.045, function(n) return not n.tip end)
                if at then st.nails[at].tip = true; held = false; PlaySoundFrontend(-1, 'SELECT', 'HUD_FRONTEND_DEFAULT_SOUNDSET', true) end
            elseif Stage.reach(deskTop) < 0.10 then held = true end
        end
        local n = count(function(x) return x.tip end)
        Svc.hud({ done = n, total = 10, dots = dots(function(x) return x.tip end), hint = held and 'Now click a glued nail' or 'Click a tip in the tray' })
        return n == 10
    end)
end

local function lamp(s)
    local at, cured, grabbed = 0.0, 0.0, false
    lampObj = Props.spawn('uv_lamp', vector3(st.desk.x, st.desk.y, st.desk.z + 1.0), st.desk.w)
    if lampObj then SetEntityCollision(lampObj, false, false) end
    Svc.loop(function(dt)
        local frames = Nails.frames(Svc.ped())
        local c = middle(frames)
        draw(frames)
        local away = V.heading(st.desk.w)
        if Stage.held and (grabbed or Stage.y < 0.45) then grabbed = true; at = math.max(at, Logic.clamp((Stage.y - 0.12) / 0.38, 0.0, 1.0)) end
        if not Stage.held then grabbed = false end
        if at < 1.0 and not Stage.held then at = math.max(0.0, at - dt * 0.6) end   -- slides back if you let go early
        local pos = c + away * (0.34 * (1.0 - at)) + vector3(0.0, 0.0, -0.03)
        if lampObj then SetEntityCoordsNoOffset(lampObj, pos.x, pos.y, pos.z, false, false, false) end
        if at >= 1.0 then
            cured = cured + dt * Svc.speed(s)
            DrawLightWithRange(c.x, c.y, c.z + 0.05, 130, 90, 255, 0.6, 14.0)
        end
        Svc.hud({ done = math.floor(at >= 1.0 and cured / Config.Nails.cure * 10 or 0), total = 10, dots = ('1'):rep(math.min(10, math.floor(at >= 1.0 and cured / Config.Nails.cure * 10 or 0))),
            hint = at >= 1.0 and 'Curing. Hold still' or Config.NailSteps[4][2] })
        return cured >= Config.Nails.cure
    end)
    if lampObj then DeleteEntity(lampObj); lampObj = nil end
end

local function cut(s)
    Stage.setTool('nail_clipper')
    local sending = false
    Svc.loop(function()
        local frames = Nails.frames(Svc.ped())
        draw(frames)
        followCursor(frames)
        -- Project each tip to the screen and read how far along it the cursor is.
        local best, at, len = 0.03, nil, nil
        local ar = GetAspectRatio(false)
        for i, f in ipairs(frames) do
            local n = st.nails[i]
            if not n.cut then
                local e = f.p + f.dir * (n.len / 1000)
                local ok1, x1, y1 = GetScreenCoordFromWorldCoord(f.p.x, f.p.y, f.p.z)
                local ok2, x2, y2 = GetScreenCoordFromWorldCoord(e.x, e.y, e.z)
                if ok1 and ok2 then
                    local ax, ay, bx, by, cx, cy = x1 * ar, y1, x2 * ar, y2, Stage.x * ar, Stage.y
                    local vx, vy = bx - ax, by - ay
                    local t = Logic.clamp(((cx - ax) * vx + (cy - ay) * vy) / math.max(1e-6, vx * vx + vy * vy), 0.0, 1.0)
                    local dx, dy = cx - (ax + vx * t), cy - (ay + vy * t)
                    local d = math.sqrt(dx * dx + dy * dy)
                    if d < best then best, at, len = d, i, math.max(Config.Nails.minLength, n.len * t) end
                end
            end
        end
        if at then   -- the line the clipper will cut along
            local f = frames[at]
            local p = f.p + f.dir * (len / 1000) + f.nor * 0.002
            local r = f.right * (f.hw * 1.7)
            DrawLine(p.x - r.x, p.y - r.y, p.z - r.z, p.x + r.x, p.y + r.y, p.z + r.z, 8, 175, 162, 255)
        end
        local n = count(function(x) return x.cut end)
        Svc.hud({ done = n, total = 10, dots = dots(function(x) return x.cut end), strip = { { 'Length', at and ('%.1f mm'):format(len) or '--' }, { 'Target', ('%d mm'):format(s.req.length) } } })
        if Stage.click and at and not sending then
            sending = true
            local i, want = at, len
            CreateThread(function()
                local r = Call('nails:cut', { i = i, len = want })
                if r then st.nails[i].len, st.nails[i].cut = r.len, true; PlaySoundFrontend(-1, 'SELECT', 'HUD_FRONTEND_DEFAULT_SOUNDSET', true) end
                sending = false
            end)
        end
        return n == 10
    end)
    Stage.setTool(nil)
end

local function file(s)
    Stage.setTool('nail_file')
    local angle, pending = 0, 0
    Svc.loop(function(dt)
        local frames = Nails.frames(Svc.ped())
        angle = Logic.clamp(angle + Stage.wheel * 3, 0, 90)
        followCursor(frames, angle + 0.0)
        draw(frames)
        local at = nearest(frames, nil, function(n) return n.filed < 1 end)
        if at and Stage.held then
            local n = st.nails[at]
            if n.angle ~= angle then n.angle, n.filed = angle, 0.0 end    -- changing angle starts that nail again
            n.filed = math.min(1.0, n.filed + dt / Config.Nails.holdFile * Svc.speed(s))
            if n.filed == 1.0 then
                pending = pending + 1
                CreateThread(function()
                    if not Call('nails:file', { i = at, angle = angle }) then n.filed = 0.9 end
                    pending = pending - 1
                end)
            end
        end
        local closest
        for _, sh in ipairs(Config.Shapes) do if not closest or math.abs(sh.angle - angle) < math.abs(closest.angle - angle) then closest = sh end end
        local n = count(function(x) return x.filed >= 1 end)
        Svc.hud({ done = n, total = 10, dots = dots(function(x) return x.filed >= 1 end), strip = { { 'File angle', ('%d°'):format(angle) }, { 'Gives', closest.name } } })
        return n == 10 and pending == 0
    end)
    Stage.setTool(nil)
end

local function tableView()
    local d = st.desk
    local me = PlayerPedId()
    Pose(me, 'work', Logic.offset(d, 0.0, -0.72))
    Wait(300)
    local c = middle(Nails.frames(Svc.ped()))
    local back = V.heading(d.w) * -1.0
    Stage.open(c + vector3(0.0, 0.0, 0.52) + back * 0.12, vector3(-77.0, 0.0, d.w), 48.0)
end

function Manicure.run(s)
    st = { desk = C.layout.desks[s.station], nails = {}, rgb = Logic.find(Config.Polishes, s.req.polish).rgb }
    for i = 1, 10 do st.nails[i] = { prep = 0.0, glue = 0.0, paint = 0.0, filed = 0.0, len = s.tips[i] } end
    local client = Logic.offset(st.desk, 0.0, 0.72)
    client.w = st.desk.w + 180.0
    CreateThread(function()   -- your client walks over while you do
        local ped = Svc.ped()
        if s.net and ped ~= 0 and Control(ped) then WalkIn(ped, Route.desks(st.desk)) end
        s.arrived = true
    end)
    Svc.goTo(Logic.offset(st.desk, 0.0, -0.9), ('Meet %s at nail table %d'):format(s.name, s.station), 'Backspace twice cancels the service')
    while not s.arrived do Svc.check(); Wait(100) end
    Svc.place('hands', client)
    Wait(600)
    tableView()

    step(s, 1); fill(s, 'prep', 'efile', Config.Nails.holdPrep); done(1)
    step(s, 2); fill(s, 'glue', 'glue', Config.Nails.holdGlue); done(2)
    step(s, 3); tips(s); done(3)
    step(s, 4); lamp(s); done(4)
    step(s, 5); cut(s); done(5)

    -- Step 6 is on foot. The nails keep being drawn while the camera is away.
    step(s, 6)
    st.walking, s.need = true, 'polish'
    CreateThread(function() while st and st.walking and Svc.active == s do local p = Svc.ped(); if p ~= 0 then draw(Nails.frames(p)) end; Wait(0) end end)
    Stage.close()
    ClearPedTasks(PlayerPedId()); FreezeEntityPosition(PlayerPedId(), false)
    while not s.polish do Svc.check(); if IsControlJustPressed(0, 194) then Svc.stopPressed('Backspace') end; Wait(0) end
    s.need = nil
    st.rgb = Logic.find(Config.Polishes, s.polish).rgb
    Svc.goTo(Logic.offset(st.desk, 0.0, -0.9), 'Take it back to the table', ('You picked %s'):format(Logic.find(Config.Polishes, s.polish).name))
    st.walking = false
    done(6)

    tableView()
    step(s, 7); fill(s, 'paint', 'polish_brush', Config.Nails.holdPaint); done(7)
    step(s, 8); file(s)
    if Logic.wants(s.req, 'oil') then
        Svc.hud({ step = 8, steps = 8, title = 'Cuticle oil', hint = 'Hold left click on each cuticle', strip = false })
        for i = 1, 10 do st.nails[i].oil = 0.0 end
        fill(s, 'oil', 'cuticle_oil', 0.4)
        for _ = 1, 12 do
            local ok, err = Call('nails:oil', nil, true)
            if ok or not err then break end
            Svc.check(); Wait(700)
        end
    end
end

function Manicure.cleanup()
    if st then st.walking = false end
    if lampObj then DeleteEntity(lampObj); lampObj = nil end
    if trayObj then DeleteEntity(trayObj); trayObj = nil end
    st = nil
end

-- Step 6: the polish wall
Interact.add(function()
    local s = Svc.active
    if not s or s.need ~= 'polish' then return end
    return { { p = C.layout.polishWall, r = 2.0, first = true, tag = 'Polish wall', title = 'Pick a polish', sub = 'Match the shade on the card', use = function()
        C.busy = true
        UI.send('polishPick', { stock = C.stock, want = s.req.polish })
        UI.focus(true)
    end } }
end)

UI.on('polish:close', function() C.busy = false; UI.focus(false) end)
UI.on('polish:take', function(d)
    local ok, err = Call('nails:grab', { polish = d.id }, true)
    if not ok then return { err = err } end
    C.busy = false
    UI.focus(false)
    Anim(PlayerPedId(), 'pour')
    if Svc.active then Svc.active.polish = d.id end
    return { ok = true }
end)
UI.on('stock:emergency', function(d)
    local r, err = Call('stock:emergency', { product = d.product }, true)
    Wait(150)   -- let the replicated shelf arrive first
    return { err = err, price = r and r.price, stock = C.stock }
end)
