-- Freehand cut in three sections. Each snip is permanent.
Haircut = {}

--- Behind the chair, over the client's shoulder.
function Haircut.view(ped, ms)
    local f = Hair.frame(ped)
    local target = f.top - vector3(0.0, 0.0, 0.14)
    local pos = f.top + f.back * 0.92 + f.right * 0.16 + vector3(0.0, 0.0, 0.12)
    Stage.open(pos, Stage.lookRot(pos, target), 46.0, ms)
end

--- Section under the cursor and the length the blades would leave, in cm.
function Haircut.aim(ped)
    local f = Hair.frame(ped)
    local p = Stage.onPlane(f.top + f.back * 0.04, f.back)
    if not p then return end
    local d = p - f.top
    local side, depth = V.dot(d, f.right), -d.z
    if math.abs(side) > 0.14 then return nil, nil, p, f end
    local section = side < Hair.SPLIT[1][2] and 1 or side > Hair.SPLIT[3][1] and 3 or 2
    return section, depth / Config.Hair.metresPerCm, p, f
end

--- Walk both people to a styling chair and sit the client down.
function Haircut.seat(s)
    local chair = C.layout.chairs[s.station]
    s.arrived = false
    CreateThread(function()
        local ped = Svc.ped()
        if s.net and ped ~= 0 and Control(ped) then WalkIn(ped, Route.chairs(chair)) end
        s.arrived = true
    end)
    local stand = Logic.offset(chair, 0.0, -0.85)
    Svc.goTo(stand, ('Meet %s at chair %d'):format(s.name, s.station), 'Backspace twice cancels the service')
    while not s.arrived do Svc.check(); Wait(100) end
    s.poseStation = 'chair'
    Svc.place('seat', chair, Config.SeatHeight.chairs)
    local me = PlayerPedId()
    SetEntityCoords(me, stand.x, stand.y, stand.z, false, false, false, false)
    SetEntityHeading(me, chair.w + 0.0)
    Wait(900)
    return chair
end

function Haircut.run(s)
    Haircut.seat(s)
    local ped, cut = Svc.ped(), Logic.find(Config.Cuts, s.req.cut)
    local hair, sending, snips = { s.hair[1], s.hair[2], s.hair[3] }, false, 0
    Hair.preview(ped, hair, s.rgb)
    Haircut.view(ped)
    Anim(PlayerPedId(), 'cut')
    local inHand = 'scissors'
    Stage.setTool(inHand)
    Svc.hud({ step = 1, steps = 1, title = 'Cut each section to length', hint = 'Click to snip at the blade line. Enter when you are done', bars = { len = hair, target = cut.len }, strip = false })
    Svc.loop(function()
        local section, len, p, f = Haircut.aim(ped)
        if p then Stage.moveTool(p + f.back * 0.03, vector3(0.0, 0.0, f and C.layout.chairs[s.station].w or 0.0)) end
        local cuts = section and len and len >= Config.Hair.minLength and hair[section] - len >= 0.3
        -- Thinning shears for the last few centimetres of a section
        local tool = section and hair[section] - cut.len[section] <= 4 and 'thinning_shears' or 'scissors'
        if tool ~= inHand and p then inHand = tool; Stage.setTool(tool) end
        if section and len and len > 0 then
            local a, b = Hair.SPLIT[section][1], Hair.SPLIT[section][2]
            local d = len * Config.Hair.metresPerCm
            local l, r = Hair.point(f, a, d) + f.back * 0.004, Hair.point(f, b, d) + f.back * 0.004
            DrawLine(l.x, l.y, l.z, r.x, r.y, r.z, cuts and 8 or 200, cuts and 175 or 200, cuts and 162 or 200, 255)
        end
        Svc.hud({ strip = { { 'Blade', section and len and len > 0 and ('%.1f cm'):format(len) or '--' }, { 'Target', section and ('%d cm'):format(cut.len[section]) or '--' } }, section = section or false })
        if Stage.click and cuts and not sending then
            sending = true
            CreateThread(function()
                local r = Call('hair:snip', { s = section, len = len })
                if r then
                    Hair.active['local'] = nil   -- the server's lengths take over from here
                    hair = r.hair
                    snips = snips + 1
                    PlaySoundFrontend(-1, 'NAV_UP_DOWN', 'HUD_FRONTEND_DEFAULT_SOUNDSET', true)
                    Svc.hud({ bars = { len = hair, target = cut.len } })
                end
                sending = false
            end)
        end
        if Stage.enter and not sending then
            if snips > 0 then return true end
            Toast('Make at least one cut first.', 'warn')
        end
    end)
    Stage.setTool(nil)
    Haircut.finish(s, ped, cut)
end

--- Optional finishing pass. The iron has to keep moving: heat builds while it
--- sits still, and quality is the share of the work done without scorching.
function Haircut.finish(s, ped, cut)
    local wanted = Logic.wants(s.req, 'finish')
    s.finishPick = nil
    UI.send('finishPick', { wanted = wanted })
    UI.focus(true)
    while s.finishPick == nil do Svc.check(); Wait(50) end
    UI.send('finishPick', nil)
    UI.focus(false)
    local style = Logic.find(Config.Finishes, s.finishPick)
    if not style then return end
    Stage.setTool(style.tool)
    local brush = style.id == 'blowdry' and Props.hold(PlayerPedId(), 'round_brush') or nil
    local COLS, ROWS = 3, 5
    local depth = math.max(cut.len[1], cut.len[2], cut.len[3]) * Config.Hair.metresPerCm
    local cells, heat, burnt, time, last = {}, 0.0, 0.0, 0.0, nil
    for i = 1, COLS * ROWS do cells[i] = 0.0 end
    Svc.hud({ step = 2, steps = 2, title = style.name, hint = 'Hold left click and glide down each section. Keep it moving', bars = false, section = false })
    Svc.loop(function(dt)
        local f = Hair.frame(ped)
        local p = Stage.onPlane(f.top + f.back * 0.04, f.back)
        local side, down, speed = nil, nil, 0.0
        if p then
            Stage.moveTool(p + f.back * 0.05, vector3(style.id == 'blowdry' and 80.0 or 0.0, 0.0, C.layout.chairs[s.station].w + 0.0))
            local d = p - f.top
            side, down = V.dot(d, f.right), -d.z
            if last then speed = #(p - last) / math.max(dt, 0.001) end
            last = p
        end
        local full = 0
        for i = 1, #cells do
            local col, row = (i - 1) % COLS + 1, math.floor((i - 1) / COLS)
            local x0, x1, h = Hair.SPLIT[col][1], Hair.SPLIT[col][2], depth / ROWS
            if Stage.held and side and side > x0 - 0.01 and side < x1 + 0.01 and down > row * h - 0.015 and down < (row + 1) * h + 0.015 then
                cells[i] = math.min(1.0, cells[i] + dt / 0.45 * Svc.speed(s))
            end
            if cells[i] >= 1.0 then full = full + 1 elseif p then
                local c = Hair.point(f, (x0 + x1) / 2, (row + 0.5) * h) + f.back * 0.012
                DrawMarker(28, c.x, c.y, c.z, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.006, 0.006, 0.006, 8, 175, 162, 60 + math.floor(120 * (1 - cells[i])), false, false, 2, false, nil, nil, false)
            end
        end
        if Stage.held then
            heat = Logic.clamp(heat + dt * (speed < 0.06 and 0.75 or -0.5), 0.0, 1.0)
            time = time + dt
            if heat > 0.7 then burnt = burnt + dt end
        else heat = math.max(0.0, heat - dt) end
        Svc.hud({ done = full, total = #cells, gauge = math.floor(heat * 20) / 20, strip = { { 'Heat', ('%d%%'):format(math.floor(heat * 20) * 5) }, { 'Done', ('%d/%d'):format(full, #cells) } } })
        return full == #cells
    end)
    Stage.setTool(nil)
    if brush then DeleteEntity(brush) end
    local quality = Logic.clamp(1.0 - burnt / math.max(time, 0.1) * 2.0, 0.0, 1.0)
    for _ = 1, 12 do
        local ok, err = Call('hair:finish', { style = style.id, quality = quality }, true)
        if ok or not err then break end
        Svc.check(); Wait(700)
    end
end
UI.on('finish:pick', function(d) if Svc.active then Svc.active.finishPick = d.id or false end end)
