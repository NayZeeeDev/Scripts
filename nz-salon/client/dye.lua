-- Wash, mix, paint.
Dye = {}
local coverage, bowl

local function wash(s)
    local basin = C.layout.basins[s.basin]
    s.arrived, s.poseStation = false, 'basin'
    CreateThread(function()
        local ped = Svc.ped()
        if s.net and ped ~= 0 and Control(ped) then WalkIn(ped, Route.basins(basin)) end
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

    -- The hair around the crown as a 4 x 3 patch; each pass fills every part of it.
    local n = Config.Dye.washCells
    local function pass(seconds, water, title, hint, rgb, skippable)
        local cells = {}
        for i = 0, n - 1 do cells[#cells + 1] = { x = (i % 4 - 1.5) * 0.06, y = (math.floor(i / 4) - 1) * 0.06, v = 0.0 } end
        local skipped = false
        Svc.hud({ view = 'basin', step = 1, steps = 3, title = title, hint = hint, strip = false })
        Svc.loop(function(dt)
            local p = Stage.onPlane(head + vector3(0.0, 0.0, 0.05), vector3(0.0, 0.0, 1.0)) or head
            local tool = p - fwd * 0.10 + vector3(0.0, 0.0, water and 0.16 or 0.05)
            Stage.moveTool(tool, vector3(-50.0, 0.0, basin.w + 0.0))
            if Stage.held and water then
                for k = 0, 13 do   -- streams, fanned and flickering
                    local a = k / 14 * math.pi * 2 + GetGameTimer() * 0.004
                    local e = p + vector3(math.cos(a), math.sin(a), 0.0) * (0.012 + 0.028 * (k % 3) / 2)
                    DrawLine(tool.x, tool.y, tool.z, e.x, e.y, e.z - 0.03, 205, 228, 236, 150)
                end
            end
            local done = 0
            for _, c in ipairs(cells) do
                local w = head + right * c.x - fwd * c.y + vector3(0.0, 0.0, 0.06)
                if Stage.held and #(w.xy - p.xy) < 0.055 then c.v = math.min(1.0, c.v + dt / seconds * Svc.speed(s)) end
                if c.v >= 1.0 then done = done + 1 end
                if c.v < 1.0 or not water then
                    local a = water and math.floor(150 * (1 - c.v)) + 20 or math.floor(40 + 170 * c.v)
                    local size = water and 0.007 or 0.010 + 0.022 * c.v
                    DrawMarker(28, w.x, w.y, w.z, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, size, size, water and size or 0.006, rgb[1], rgb[2], rgb[3], a, false, false, 2, false, nil, nil, false)
                end
            end
            Svc.hud({ done = done, total = n })
            if skippable and Stage.enter then skipped = true; return true end
            return done == n
        end)
        return not skipped
    end
    pass(0.55, true, 'Rinse the hair', 'Hold left click for water and cover every part', { 8, 175, 162 })
    while not Call('dye:washed', nil, true) do Svc.check(); Wait(500) end

    -- Conditioning mask: asked for, or offered for a slightly better tip.
    local wanted = Logic.wants(s.req, 'mask')
    Stage.setTool('mask_brush')
    if pass(0.4, false, 'Conditioning mask', wanted and 'Hold left click and work it through' or 'Optional, for a better tip. Hold left click, or Enter to skip', { 236, 214, 186 }, not wanted) then
        for _ = 1, 10 do
            local ok, err = Call('dye:mask', nil, true)
            if ok or not err then break end
            Svc.check(); Wait(600)
        end
        Stage.setTool('sprayer')
        pass(0.25, true, 'Rinse it out', 'Hold left click for water', { 236, 214, 186 })
    end
    Stage.setTool(nil)
end

-- Mixing runs in the page: the strip sends each action here -------------------------
local mixing
local function mix(s)
    -- The client moves to the styling chair while the colour is mixed.
    CreateThread(function()
        local chair, ped = C.layout.chairs[s.station], Svc.ped()
        if s.net and ped ~= 0 and Control(ped) then
            FreezeEntityPosition(ped, false); ClearPedTasksImmediately(ped)
            WalkIn(ped, Route.chairs(chair))
            if Svc.active == s and DoesEntityExist(ped) then Sit(ped, chair, Config.SeatHeight.chairs) end
        elseif s.customer then s.poseStation = 'chair'; Svc.place('seat', chair, Config.SeatHeight.chairs) end
    end)
    local shelf = C.layout.colourShelf
    local stand = Logic.offset(shelf, 0.35, 0.8)
    Svc.goTo(stand, 'Go to the colour shelf', 'Backspace twice cancels the service')
    local me = PlayerPedId()
    SetEntityHeading(me, shelf.w + 180.0)
    bowl = Props.hold(me, 'bowl')
    Stage.at('colour', shelf, { -0.25, 1.45, 1.55 }, { 0.0, 0.0, 1.18 }, 50.0)
    Svc.hud({ view = 'mix', step = 2, steps = 3, title = 'Mix the formula', hint = 'Pour pigments, then whisk. Nothing blends until you stir', strip = false, done = 0, total = 0 })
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

--- Foils for highlights: two rows of four, each folded in with a click.
local function foils(s, ped, wet)
    Stage.setTool('foil')
    local placed, sending = {}, false
    Svc.hud({ view = 'paint', step = 3, steps = 3, title = 'Fold in the foils', hint = 'Click each marked strand', strip = false })
    Svc.loop(function()
        local f = Hair.frame(ped)
        local p = Stage.onPlane(f.top + f.back * 0.03, f.back)
        if p then Stage.moveTool(p + f.back * 0.03, vector3(0.0, 0.0, C.layout.chairs[s.station].w + 0.0)) end
        for i = 1, Config.Foils do
            local col, row = (i - 1) % 4, math.floor((i - 1) / 4)
            local x, y, up = -0.072 + col * 0.048 + row * 0.006, 0.0 + row * 0.085, f.back * 0.012
            local a, b = Hair.point(f, x - 0.018, y) + up, Hair.point(f, x + 0.018, y) + up
            local c, d = Hair.point(f, x + 0.018, y + 0.075) + up, Hair.point(f, x - 0.018, y + 0.075) + up
            if placed[i] then
                DrawQuad(a, b, c, d, 206, 212, 218, 255)
                local fold = vector3(0.0, 0.0, 0.010)
                DrawQuad(a + up * 0.1, b + up * 0.1, b - fold + up * 0.1, a - fold + up * 0.1, 160, 168, 176, 255)
            else
                DrawQuad(a, b, c, d, 8, 175, 162, 70)
                if Stage.click and not sending and Stage.reach((a + c) / 2.0) < 0.045 then
                    sending = true
                    CreateThread(function()
                        if Call('dye:foil', { i = i }) then placed[i] = true; PlaySoundFrontend(-1, 'SELECT', 'HUD_FRONTEND_DEFAULT_SOUNDSET', true) end
                        sending = false
                    end)
                end
            end
        end
        local n = 0
        for i = 1, Config.Foils do if placed[i] then n = n + 1 end end
        Svc.hud({ done = n, total = Config.Foils })
        return n == Config.Foils
    end)
end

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
    Svc.hud({ view = 'paint', step = 3, steps = 3, title = 'Paint it through', hint = 'Hold left click and brush every part. Enter finishes early', strip = false })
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
        Svc.hud({ done = pct, total = 100, cover = pct / 100 })
        if Stage.enter and coverage < 0.4 then Toast('Cover at least 40% first.', 'warn') end
        return coverage >= 0.995 or (Stage.enter and coverage >= 0.4)
    end)
    if Logic.wants(s.req, 'foils') then foils(s, ped, wet) end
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
