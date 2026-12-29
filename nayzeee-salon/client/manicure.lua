-- Eight-step manicure, seen from the technician's own chair.
Manicure = {}

local NATURAL, PRIMED, GLUE, TIP = { 226, 178, 166 }, { 236, 206, 196 }, { 214, 232, 236 }, { 246, 243, 238 }
local GOLD = { 216, 169, 103 }
local st, lampObj, trayObj

local function middle(frames)
    local m = vector3(0.0, 0.0, 0.0)
    for i = 1, 10 do m = m + frames[i].p end
    return m / 10.0
end

--- Every nail as it stands right now: natural, prepped, glued, tipped, painted, filed.
local function draw(frames)
    for i, f in ipairs(frames) do
        local n = st.nails[i]
        if n.tip then
            local profile = n.angle and Logic.profileFor(n.angle * n.filed) or Logic.nailProfile.square
            Nails.plate(f, { len = n.len, profile = profile, rgb = TIP })
            if n.paint > 0 then Nails.plate(f, { len = n.len, profile = profile, rgb = st.rgb, to = n.paint, lift = 0.0004 }) end
        else
            local round = Logic.nailProfile.round
            Nails.plate(f, { len = 11, profile = round, rgb = NATURAL })
            if n.prep > 0 then Nails.plate(f, { len = 11, profile = round, rgb = PRIMED, to = n.prep, lift = 0.0003 }) end
            if n.glue > 0 then Nails.plate(f, { len = 11, profile = round, rgb = GLUE, alpha = 190, to = n.glue, lift = 0.0006 }) end
        end
    end
end

local function nearest(frames, reach, want)
    local best, at = reach or 0.035, nil
    for i, f in ipairs(frames) do
        if want(st.nails[i]) then
            local d = Stage.reach(f.p + f.dir * 0.007)
            if d < best then best, at = d, i end
        end
    end
    return at
end

local function count(test) local n = 0; for i = 1, 10 do if test(st.nails[i]) then n = n + 1 end end; return n end
local function click() PlaySoundFrontend(-1, 'NAV_UP_DOWN', 'HUD_FRONTEND_DEFAULT_SOUNDSET', true) end

local function followCursor(frames, roll)
    local p = Stage.onPlane(middle(frames) + vector3(0.0, 0.0, 0.012), vector3(0.0, 0.0, 1.0))
    if p then Stage.moveTool(p, vector3(-35.0, roll or 0.0, st.desk.w)) end
    return p
end

--- Step and nail count on the strip along the bottom.
local function strip(n, done)
    if st.shown == n * 100 + done then return end
    st.shown = n * 100 + done
    UI.update({ mani = { step = n - 1, count = done } })
end
local function step(n, title, hint)
    strip(n, 0)
    Guide({ title = title, hint = hint, value = false, rows = false })
end

--- Hold the button over each nail until its field fills up.
local function fill(s, n, field, tool, seconds, quiet, colour)
    Stage.setTool(tool, colour)
    Svc.loop(function(dt)
        local frames = Nails.frames(Svc.ped())
        followCursor(frames)
        draw(frames)
        local at = nearest(frames, nil, function(x) return x[field] < 1 end)
        if at and Stage.held then
            local x = st.nails[at]
            x[field] = math.min(1.0, x[field] + dt / seconds * Svc.speed(s))
            if x[field] == 1.0 then click() end
        end
        local full = count(function(x) return x[field] >= 1 end)
        if quiet then Guide({ value = full / 10 }) else strip(n, full) end
        return full == 10
    end)
    Stage.setTool(nil)
end

local function tips()
    local held, tray = false, nil
    Svc.loop(function()
        local frames = Nails.frames(Svc.ped())
        draw(frames)
        local c = middle(frames)
        if not tray then
            -- Beside the hands rather than at a fixed spot on the desk, so it is always in shot.
            tray = V.of(Logic.offset({ x = c.x, y = c.y, z = c.z, w = st.desk.w }, 0.30, -0.08, -0.02))
            trayObj = Props.spawn('tip_tray', tray, st.desk.w)
        end
        DrawMarker(28, tray.x, tray.y, tray.z + 0.01, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.035, 0.035, 0.008, GOLD[1], GOLD[2], GOLD[3], held and 40 or 130, false, false, 2, false, nil, nil, false)
        if held then
            local p = Stage.onPlane(c + vector3(0.0, 0.0, 0.015), vector3(0.0, 0.0, 1.0))
            if p then
                local dir, up = V.heading(st.desk.w) * -1.0, vector3(0.0, 0.0, 1.0)
                Nails.plate({ p = p, dir = dir, nor = up, right = V.cross(dir, up), hw = 0.0058 }, { len = 26, profile = Logic.nailProfile.square, rgb = TIP })
            end
        end
        if Stage.click then
            if held then
                local at = nearest(frames, 0.045, function(n) return not n.tip end)
                if at then st.nails[at].tip = true; held = false; click() end
            elseif Stage.reach(tray) < 0.10 then held = true end
        end
        local n = count(function(x) return x.tip end)
        strip(2, n)
        Guide({ title = held and 'Press it on' or 'Pick a tip', hint = held and 'Click a glued nail' or 'Click the tray beside the hands' })
        return n == 10
    end)
    if trayObj then DeleteEntity(trayObj); trayObj = nil end
end

local function lamp(s)
    local at, cured, grabbed = 0.0, 0.0, false
    lampObj = Props.spawn('uv_lamp', vector3(st.desk.x, st.desk.y, st.desk.z + 1.0), st.desk.w)
    if lampObj then SetEntityCollision(lampObj, false, false) end
    Svc.loop(function(dt)
        local frames = Nails.frames(Svc.ped())
        local c, away = middle(frames), V.heading(st.desk.w)
        draw(frames)
        if Stage.held and (grabbed or Stage.y < 0.45) then grabbed = true; at = math.max(at, Logic.clamp((Stage.y - 0.12) / 0.38, 0.0, 1.0)) end
        if not Stage.held then grabbed = false end
        if at < 1.0 and not Stage.held then at = math.max(0.0, at - dt * 0.6) end   -- slides back if you let go early
        local pos = c + away * (0.34 * (1.0 - at)) + vector3(0.0, 0.0, -0.03)
        if lampObj then SetEntityCoordsNoOffset(lampObj, pos.x, pos.y, pos.z, false, false, false) end
        if at >= 1.0 then
            cured = cured + dt * Svc.speed(s)
            DrawLightWithRange(c.x, c.y, c.z + 0.05, 130, 90, 255, 0.6, 14.0)
            Guide({ title = 'Curing', hint = 'Keep still under the light', value = math.floor(cured / Config.Nails.cure * 20) / 20 })
        end
        strip(3, math.min(10, math.floor(cured / Config.Nails.cure * 10)))
        return cured >= Config.Nails.cure
    end)
    if lampObj then DeleteEntity(lampObj); lampObj = nil end
end

local function cut(s)
    Stage.setTool('nail_clipper')
    local sending, target = false, Config.Nails.lengths[s.req.length]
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
                    local ax, ay, cx, cy = x1 * ar, y1, Stage.x * ar, Stage.y
                    local vx, vy = x2 * ar - ax, y2 - ay
                    local t = Logic.clamp(((cx - ax) * vx + (cy - ay) * vy) / math.max(1e-6, vx * vx + vy * vy), 0.0, 1.0)
                    local dx, dy = cx - (ax + vx * t), cy - (ay + vy * t)
                    local d = math.sqrt(dx * dx + dy * dy)
                    if d < best then best, at, len = d, i, math.max(Config.Nails.minLength, n.len * t) end
                end
            end
        end
        if at then   -- the line the clipper will cut along: sage when it is right
            local f, good = frames[at], math.abs(len - target) <= Config.Nails.lengthTolerance
            local p, r = f.p + f.dir * (len / 1000) + f.nor * 0.002, f.right * (f.hw * 1.7)
            DrawLine(p.x - r.x, p.y - r.y, p.z - r.z, p.x + r.x, p.y + r.y, p.z + r.z, good and 111 or 216, good and 163 or 169, good and 122 or 103, 255)
        end
        local n = count(function(x) return x.cut end)
        strip(4, n)
        Guide({ rows = { { 'Under the clipper', at and ('%.0f mm'):format(len) or '--' }, { 'Target', ('%d mm'):format(target) } } })
        if Stage.click and at and not sending then
            sending = true
            local i, want = at, len
            CreateThread(function()
                local r = Call('nails:cut', { i = i, len = want })
                if r and st then st.nails[i].len, st.nails[i].cut = r.len, true; click() end
                sending = false
            end)
        end
        return n == 10
    end)
    Stage.setTool(nil)
end

--- Step 5, at the wall itself: click the real bottle on the shelf.
local function pick(s)
    local wall, want = C.layout.polishWall, Logic.find(Config.Polishes, s.req.polish)
    Svc.goTo(Logic.offset(wall, 0.0, 0.9), 'Fetch the polish', ('Walk to the polish wall for %s'):format(want.name))
    Stage.at('polish', wall, { 0.0, 1.15, 1.42 }, { 0.0, 0.0, 1.30 }, 50.0)
    local sending, product = false, 'polish_' .. want.id
    Svc.loop(function()
        local best, at = 0.06, nil
        for i, p in ipairs(Config.Polishes) do
            local stock = C.stock['polish_' .. p.id]
            if stock and stock[2] == 1 then
                local d = Stage.reach(V.of(World.slot('polish', i)) + vector3(0.0, 0.0, 0.04))
                if d < best then best, at = d, i end
            end
        end
        if at then
            local b = World.slot('polish', at)
            DrawMarker(28, b.x, b.y, b.z - 0.02, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.035, 0.035, 0.006, GOLD[1], GOLD[2], GOLD[3], 200, false, false, 2, false, nil, nil, false)
        end
        local stock = C.stock[product]
        local out = not stock or stock[2] ~= 1
        Guide({ title = out and ('%s is out'):format(want.name) or 'Pick her polish', hint = out and ('Press %s for an emergency bottle, $%d'):format(Config.Keys.alt, Config.Stock.polishPrice * Config.Stock.emergencyMultiplier) or 'Click the bottle that matches the card',
            rows = { { 'On the card', want.name }, { 'Under the cursor', at and Config.Polishes[at].name or '--' } } })
        if sending then return false end
        if out and IsDisabledControlJustPressed(0, 47) then
            sending = true
            CreateThread(function()
                local r = Call('stock:emergency', { product = product })
                if r then Toast(('Fresh %s on the wall, $%d.'):format(r.name, r.price)) end
                sending = false
            end)
        elseif Stage.click and at then
            sending = true
            CreateThread(function()
                local id = Config.Polishes[at].id
                if Call('nails:grab', { polish = id }) then s.polish = id; click() end
                sending = false
            end)
        end
        return s.polish ~= nil
    end)
    Anim(PlayerPedId(), 'pour')
end

--- The wheel turns the file to the angle of each shape in turn.
local function file(s)
    Stage.setTool('nail_file')
    local now, pending = 1, 0
    Svc.loop(function(dt)
        local frames = Nails.frames(Svc.ped())
        now = Logic.clamp(now + Stage.wheel, 1, #Config.Shapes)
        local shape = Config.Shapes[now]
        followCursor(frames, shape.angle + 0.0)
        draw(frames)
        local at = nearest(frames, nil, function(n) return n.filed < 1 end)
        if at and Stage.held then
            local n = st.nails[at]
            if n.angle ~= shape.angle then n.angle, n.filed = shape.angle, 0.0 end    -- a new angle starts that nail again
            n.filed = math.min(1.0, n.filed + dt / Config.Nails.holdFile * Svc.speed(s))
            if n.filed == 1.0 then
                click()
                pending = pending + 1
                CreateThread(function()
                    if not Call('nails:file', { i = at, shape = shape.id }) then n.filed = 0.9 end
                    pending = pending - 1
                end)
            end
        end
        local n = count(function(x) return x.filed >= 1 end)
        strip(7, n)
        Guide({ rows = { { 'File angle', ('%s, %d°'):format(shape.name, shape.angle) }, { 'Target', Logic.find(Config.Shapes, s.req.shape).name } } })
        return n == 10 and pending == 0
    end)
    Stage.setTool(nil)
end

local function tableView()
    local d = st.desk
    Pose(PlayerPedId(), 'work', Logic.offset(d, 0.0, -0.72))
    Wait(300)
    local c = middle(Nails.frames(Svc.ped()))
    Stage.open(c + vector3(0.0, 0.0, 0.52) - V.heading(d.w) * 0.12, vector3(-77.0, 0.0, d.w), 48.0)
end

function Manicure.run(s)
    st = { desk = C.layout.desks[s.station], nails = {}, rgb = Logic.find(Config.Polishes, s.req.polish).rgb }
    for i = 1, 10 do st.nails[i] = { prep = 0.0, glue = 0.0, paint = 0.0, filed = 0.0, len = s.tips[i] } end
    UI.open('manicure', { request = UI.request(s.kind, s.req), mani = { step = 0, count = 0 } })
    local seat, stand = Logic.offset(st.desk, 0.0, 0.72), Logic.offset(st.desk, 0.0, -0.9)
    seat.w = st.desk.w + 180.0
    Svc.bring(Route.desks(st.desk))
    Svc.goTo(stand, ('Meet %s at nail table %d'):format(s.name, s.station))
    Svc.waitFor()
    Svc.place('hands', seat)
    st.ped = Svc.ped()
    Nails.bare[st.ped] = true      -- whatever they came in with is off while you work
    Nails.scan()
    Wait(600)
    tableView()

    local N = Config.Nails
    step(1, 'Prep the nails', 'Hold left click and run the e-file over each nail')
    fill(s, 1, 'prep', 'efile', N.holdPrep); CallUntil('nails:step', { step = 1 })
    step(2, 'Coat with glue', 'Hold left click and brush glue over each nail')
    fill(s, 2, 'glue', 'glue', N.holdGlue, true); Guide({ value = false }); tips(); CallUntil('nails:step', { step = 2 })
    step(3, 'Bring the lamp over', 'Hold left click at the top of the view and pull the lamp down over both hands')
    lamp(s); CallUntil('nails:step', { step = 3 })
    step(4, 'Cut to length', 'Move along a tip to read its length, click to clip it there')
    cut(s); CallUntil('nails:step', { step = 4 })

    -- Step 5 is on foot. The nails keep being drawn while you are away.
    step(5, 'Fetch the polish')
    st.walking = true
    CreateThread(function() while st and st.walking and Svc.active == s do local p = Svc.ped(); if p ~= 0 then draw(Nails.frames(p)) end; Wait(0) end end)
    pick(s)
    local picked = Logic.find(Config.Polishes, s.polish)
    st.rgb = picked.rgb
    strip(5, 10)
    Svc.goTo(stand, 'Back to the table', ('You have %s'):format(picked.name))
    st.walking = false
    CallUntil('nails:step', { step = 5 })

    tableView()
    step(6, 'Paint them on', 'Hold left click and glide the brush over each nail')
    local _, shade = Logic.find(Config.Polishes, s.polish)
    fill(s, 6, 'paint', 'polish_brush', N.holdPaint, false, shade - 1); CallUntil('nails:step', { step = 6 })
    step(7, 'File to shape', 'Scroll to set the file angle, then hold left click on each nail')
    file(s); CallUntil('nails:step', { step = 7 })
    step(8, 'Finish', 'Click to show her the result')
    strip(8, 10)
    Svc.loop(function() draw(Nails.frames(Svc.ped())); return Stage.click end)
end

function Manicure.cleanup()
    if st then st.walking = false; if st.ped then Nails.bare[st.ped] = nil; Nails.scan() end end
    if lampObj then DeleteEntity(lampObj); lampObj = nil end
    if trayObj then DeleteEntity(trayObj); trayObj = nil end
    st = nil
end
