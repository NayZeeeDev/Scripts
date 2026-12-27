-- Wash, mix, paint.
Dye = {}
local coverage, bowl

local function wash(s)
    local basin = C.layout.basins[s.basin]
    s.arrived, s.poseStation = false, 'basin'
    CreateThread(function()
        local ped = Svc.ped()
        if s.net and ped ~= 0 and Control(ped) then WalkIn(ped, Logic.offset(basin, 0.75, 1.3), 14000) end
        s.arrived = true
    end)
    local stand = Logic.offset(basin, 0.0, -1.0)
    Svc.goTo(stand, ('Meet %s at wash basin %d'):format(s.name, s.basin), 'Backspace twice cancels the service')
    while not s.arrived do Svc.check(); Wait(100) end
    Svc.place('lie', basin)
    SetEntityHeading(PlayerPedId(), basin.w + 0.0)
    Wait(800)

    local ped = Svc.ped()
    local head = GetPedBoneCoords(ped, 31086, 0.0, 0.0, 0.0)
    local fwd, right = V.heading(basin.w), V.heading(basin.w - 90.0)
    Stage.open(head + vector3(0.0, 0.0, 0.85) - fwd * 0.18, vector3(-78.0, 0.0, basin.w + 0.0), 45.0)
    Stage.setTool('sprayer')

    -- Wetness on a 4 x 3 patch of hair around the crown.
    local cells, n = {}, Config.Dye.washCells
    for i = 0, n - 1 do cells[#cells + 1] = { x = (i % 4 - 1.5) * 0.06, y = (math.floor(i / 4) - 1) * 0.06, wet = 0.0 } end
    Svc.hud({ step = 1, steps = 3, title = 'Rinse the hair', hint = 'Hold left click for water and cover every part', strip = false })
    Svc.loop(function(dt)
        local p = Stage.onPlane(head + vector3(0.0, 0.0, 0.05), vector3(0.0, 0.0, 1.0)) or head
        local tool = p - fwd * 0.10 + vector3(0.0, 0.0, 0.16)
        Stage.moveTool(tool, vector3(-50.0, 0.0, basin.w + 0.0))
        if Stage.held then
            for k = 0, 13 do   -- streams, fanned and flickering
                local a = k / 14 * math.pi * 2 + GetGameTimer() * 0.004
                local e = p + vector3(math.cos(a), math.sin(a), 0.0) * (0.012 + 0.028 * (k % 3) / 2)
                DrawLine(tool.x, tool.y, tool.z, e.x, e.y, e.z - 0.03, 205, 228, 236, 150)
            end
        end
        local wet = 0
        for _, c in ipairs(cells) do
            local w = head + right * c.x - fwd * c.y + vector3(0.0, 0.0, 0.06)
            if Stage.held and #(w.xy - p.xy) < 0.055 then c.wet = math.min(1.0, c.wet + dt / 0.55) end
            if c.wet >= 1.0 then wet = wet + 1 else
                DrawMarker(28, w.x, w.y, w.z, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.007, 0.007, 0.007, 8, 175, 162, math.floor(150 * (1 - c.wet)) + 20, false, false, 2, false, nil, nil, false)
            end
        end
        Svc.hud({ done = wet, total = n })
        return wet == n
    end)
    Stage.setTool(nil)
    while not Call('dye:washed', nil, true) do Svc.check(); Wait(500) end
end

-- Mixing runs in the page: the strip sends each action here -------------------------
local mixing
local function mix(s)
    -- The client moves to the styling chair while the colour is mixed.
    CreateThread(function()
        local chair, ped = C.layout.chairs[s.station], Svc.ped()
        if s.net and ped ~= 0 and Control(ped) then
            FreezeEntityPosition(ped, false); ClearPedTasksImmediately(ped)
            WalkIn(ped, Logic.offset(chair, 0.85, 0.0), 14000)
            if Svc.active == s and DoesEntityExist(ped) then Sit(ped, chair, Config.SeatHeight.chairs) end
        elseif s.customer then s.poseStation = 'chair'; Svc.place('seat', chair, Config.SeatHeight.chairs) end
    end)
    local shelf = C.layout.colourShelf
    local stand = Logic.offset(shelf, 0.35, 0.8)
    Svc.goTo(stand, 'Go to the colour shelf', 'Backspace twice cancels the service')
    local me = PlayerPedId()
    SetEntityHeading(me, shelf.w + 180.0)
    bowl = Props.hold(me, 'bowl')
    local pos = vector3(0.0, 0.0, 0.0) + V.of(Logic.offset(shelf, -0.25, 1.35, 1.5))
    Stage.open(pos, Stage.lookRot(pos, V.of(Logic.offset(shelf, 0.0, 0.0, 1.12))), 50.0)
    Svc.hud({ step = 2, steps = 3, title = 'Mix the formula', hint = 'Pour pigments, then whisk. Nothing blends until you stir', strip = false, done = 0, total = 0 })
    mixing = true
    UI.send('mix', { stock = C.stock, shade = s.req.shade })
    UI.focus(true)
    while mixing do Wait(100); Svc.check() end
    UI.send('mix', nil)
    UI.focus(false)
end

Watch('stock', 'nzStock', function(v) if mixing then UI.send('mixStock', v) end end)

local function during(fn) return function(d) if not mixing or not Svc.active then return { err = 'You are not mixing.' } end return fn(d) end end
UI.on('mix:pour', during(function(d)
    local r, err = Call('dye:pour', { dye = d.id }, true)
    if r then
        local _, i = Logic.find(Config.Dyes, d.id)
        local bottle = Props.hold(PlayerPedId(), 'dye_bottle', i - 1, 5)
        Anim(PlayerPedId(), 'pour', true)
        if bottle then DeleteEntity(bottle) end
    end
    return { err = err, mix = r and r.mix }
end))
UI.on('mix:whisk', during(function() local r, err = Call('dye:whisk', nil, true); return { err = err, rgb = r and r.rgb } end))
UI.on('mix:strand', during(function() local r, err = Call('dye:strand', nil, true); return r or { err = err } end))
UI.on('mix:discard', during(function() local ok, err = Call('dye:discard', nil, true); return { ok = ok, err = err } end))
UI.on('mix:cancel', during(function() Call('svc:cancel', nil, true); if Svc.active then Svc.active.stopped = true end return {} end))
UI.on('mix:lock', during(function()
    local r, err = Call('dye:lock', nil, true)
    if not r then return { err = err } end
    Svc.active.mixRgb = r.rgb
    mixing = false
    return { ok = true }
end))

local function paint(s)
    local chair = C.layout.chairs[s.station]
    local stand = Logic.offset(chair, 0.0, -0.85)
    Svc.goTo(stand, ('Bring the bowl to %s'):format(s.name), 'Backspace twice cancels the service')
    local me, ped = PlayerPedId(), Svc.ped()
    if s.net and Control(ped) then Sit(ped, chair, Config.SeatHeight.chairs) end
    SetEntityCoords(me, stand.x, stand.y, stand.z, false, false, false, false)
    SetEntityHeading(me, chair.w + 0.0)
    Wait(700)
    Haircut.view(ped)
    Stage.setTool('tint_brush')
    local COLS, ROWS, TOP, BOTTOM, HALF = 5, 6, -0.07, 0.24, 0.095
    local cw, ch = HALF * 2 / COLS, (BOTTOM - TOP) / ROWS
    local cells, c = {}, s.mixRgb
    for i = 1, COLS * ROWS do cells[i] = 0.0 end
    local wet = { math.floor(c[1] * 0.8), math.floor(c[2] * 0.8), math.floor(c[3] * 0.8) }
    -- The unpainted hair behind the wet patches, at the length she came in with.
    local lens = { BOTTOM / Config.Hair.metresPerCm, BOTTOM / Config.Hair.metresPerCm, BOTTOM / Config.Hair.metresPerCm }
    Hair.preview(ped, lens, s.rgb)
    Svc.hud({ step = 3, steps = 3, title = 'Paint it through', hint = 'Hold left click and brush every part. Enter finishes early' })
    Svc.loop(function(dt)
        local f = Hair.frame(ped)
        local p = Stage.onPlane(f.top + f.back * 0.03, f.back)
        local side, depth
        if p then
            Stage.moveTool(p + f.back * 0.03, vector3(-60.0, 0.0, chair.w + 0.0))
            local d = p - f.top
            side, depth = V.dot(d, f.right), -d.z
        end
        local total = 0.0
        for i = 1, #cells do
            local col, row = (i - 1) % COLS, math.floor((i - 1) / COLS)
            local x, y = -HALF + cw * col, TOP + ch * row
            if p and Stage.held and math.abs(side - (x + cw / 2)) < cw * 0.95 and math.abs(depth - (y + ch / 2)) < ch * 0.95 then
                cells[i] = math.min(1.0, cells[i] + dt / 0.5 * Svc.speed(s))
            end
            total = total + cells[i]
            if cells[i] > 0.02 then
                local up = f.back * 0.004
                DrawQuad(Hair.point(f, x, y) + up, Hair.point(f, x + cw, y) + up, Hair.point(f, x + cw, y + ch) + up, Hair.point(f, x, y + ch) + up,
                    wet[1], wet[2], wet[3], math.floor(245 * cells[i]))
            end
        end
        coverage = total / #cells
        local pct = math.floor(coverage * 100)
        Svc.hud({ done = pct, total = 100, strip = { { 'Coverage', pct .. '%' } } })
        if Stage.enter and coverage < 0.4 then Toast('Cover at least 40% first.', 'warn') end
        return coverage >= 0.995 or (Stage.enter and coverage >= 0.4)
    end)
    Stage.setTool(nil)
end

function Dye.run(s)
    coverage = 0.0
    wash(s)
    mix(s)
    paint(s)
end
function Dye.final() return { coverage = coverage } end
function Dye.cleanup()
    if mixing then mixing = false; UI.send('mix', nil); UI.focus(false) end
    if bowl then DeleteEntity(bowl); bowl = nil end
end
