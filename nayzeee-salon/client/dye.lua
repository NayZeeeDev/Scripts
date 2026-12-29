-- Colour service: rinse at the basin, mix at the shelf, paint in the chair.
Dye = {}
local coverage, bowl = 0.0, nil

local function share(label, value, last)
    local step = math.floor(value * 25) * 4
    if step ~= last then UI.update({ progress = { label = label, value = step } }) end
    return step
end

-- 1. Basin wash ------------------------------------------------------------------
local function wash(s)
    local basin = C.layout.basins[s.basin]
    Svc.bring(Route.basins(basin))
    Svc.goTo(Logic.offset(basin, 0.0, -1.0), ('Meet %s at wash basin %d'):format(s.name, s.basin))
    Svc.waitFor()
    Svc.place('lie', basin, true)
    SetEntityHeading(PlayerPedId(), basin.w + 0.0)
    Wait(800)

    local ped = Svc.ped()
    local head = GetPedBoneCoords(ped, 31086, 0.0, 0.0, 0.0)
    local fwd, right = V.heading(basin.w), V.heading(basin.w - 90.0)
    Stage.open(head + vector3(0.0, 0.0, 0.85) - fwd * 0.18, vector3(-78.0, 0.0, basin.w + 0.0), 45.0)
    Stage.setTool('sprayer')
    Guide({ title = 'Rinse the hair', hint = 'Hold left click for water and steer it over every part', value = false, rows = false })

    -- The hair around the crown as a 4 x 3 patch; every part has to run clear.
    local n, cells, shown = Config.Dye.washCells, {}, 0
    for i = 0, n - 1 do cells[#cells + 1] = { x = (i % 4 - 1.5) * 0.06, y = (math.floor(i / 4) - 1) * 0.06, v = 0.0 } end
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
        local sum = 0.0
        for _, c in ipairs(cells) do
            local w = head + right * c.x - fwd * c.y + vector3(0.0, 0.0, 0.06)
            if Stage.held and #(w.xy - p.xy) < 0.055 then c.v = math.min(1.0, c.v + dt / 0.55 * Svc.speed(s)) end
            sum = sum + c.v
            if c.v < 1.0 then   -- suds still to rinse away
                DrawMarker(28, w.x, w.y, w.z, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.010, 0.010, 0.007, 246, 240, 232, math.floor(170 * (1 - c.v)) + 20, false, false, 2, false, nil, nil, false)
            end
        end
        shown = share('Rinsed', sum / n, shown)
        return sum >= n
    end)
    CallUntil('dye:washed')
    Stage.setTool(nil)
end

-- 2. Mixing. The tray on the page sends each action here ---------------------------------
local mixing   -- { todo = 'whisk' | 'swap' | 'done', drops }

local function trayData(b, extra)
    local d = extra or {}
    d.stock = UI.stock()
    if b then d.bowl = { drops = b.drops, whisked = b.whisked, colour = b.colour and UI.hex(b.colour) or false, test = b.test and UI.hex(b.test) or false }; mixing.drops = #b.drops end
    return d
end

local function openTray(s)
    Stage.at('colour', C.layout.colourShelf, { -0.25, 1.45, 1.55 }, { 0.0, 0.0, 1.18 }, 50.0)
    Guide({ title = 'Mix the colour', hint = 'Pour, whisk, then test a strand. Dark hair needs Lightener before a lighter shade shows', value = false, rows = false })
    UI.open('mix', trayData(nil, { request = UI.request('dye', s.req) }), true)
end

local function stand(s)
    local shelf, me = C.layout.colourShelf, PlayerPedId()
    Svc.goTo(Logic.offset(shelf, 0.35, 0.8), 'Go to the colour shelf')
    SetEntityHeading(me, shelf.w + 180.0)
    if not bowl then bowl = Props.hold(me, 'bowl') end
    openTray(s)
end

local function bowlTop() return (bowl and GetEntityCoords(bowl) or GetPedBoneCoords(PlayerPedId(), 60309, 0.0, 0.0, 0.0)) + vector3(0.0, 0.0, 0.05) end

--- The bottle leaves its place on the shelf, tips over the bowl and goes back.
local function pourBottle(i)
    local slot, d = World.slot('dye', i), Config.Dyes[i]
    local onShelf, stock = World.bottles['dye_' .. d.id], C.stock['dye_' .. d.id]
    if onShelf and onShelf.o then SetEntityVisible(onShelf.o, false, false) end
    local o = Props.spawn('dye_bottle', slot, slot.w, i - 1, stock and stock[1] or Config.Uses)
    local a, start, time = V.of(slot), GetGameTimer(), 1100
    while GetGameTimer() - start < time do
        local t = (GetGameTimer() - start) / time
        local k = math.min(1.0, t < 0.5 and t / 0.32 or (1 - t) / 0.32)   -- out, hold, back
        k = k * k * (3 - 2 * k)
        local b = bowlTop() + vector3(0.0, 0.0, 0.13)
        local p = V.lerp(a, b, k) + vector3(0.0, 0.0, math.sin(k * math.pi) * 0.08)
        if o then
            SetEntityCoordsNoOffset(o, p.x, p.y, p.z, false, false, false)
            SetEntityRotation(o, 0.0, 125.0 * k, slot.w + 0.0, 2, true)
        end
        if k > 0.98 then
            local e = bowlTop()
            for n = -1, 1 do DrawLine(p.x + n * 0.002, p.y, p.z, e.x + n * 0.002, e.y, e.z, d.rgb[1], d.rgb[2], d.rgb[3], 255) end
        end
        Wait(0)
    end
    if o then DeleteEntity(o) end
    if onShelf and onShelf.o and DoesEntityExist(onShelf.o) then SetEntityVisible(onShelf.o, true, false) end
end

--- Nothing blends until the mouse has really stirred it.
local function whisk()
    UI.focus(false)
    local at = bowlTop()
    Stage.open(at + vector3(0.0, 0.0, 0.42) + V.heading(GetEntityHeading(PlayerPedId())) * -0.10, vector3(-76.0, 0.0, GetEntityHeading(PlayerPedId())), 42.0)
    Stage.setTool('whisk')
    local turned, lx, ly, spin = 0.0, nil, nil, 0.0
    Svc.loop(function()
        if lx then
            local moved = math.sqrt(((Stage.x - lx) * GetAspectRatio(false)) ^ 2 + (Stage.y - ly) ^ 2)
            turned = turned + math.min(moved, 0.12)
            spin = spin + moved * 9.0
        end
        lx, ly = Stage.x, Stage.y
        local p = bowlTop() + vector3(math.cos(spin), math.sin(spin), 0.0) * 0.03
        Stage.moveTool(p, vector3(180.0 + math.sin(spin) * 14.0, math.cos(spin) * 14.0, 0.0))
        Guide({ title = 'Whisk it', hint = 'Move the mouse in circles until it is one colour', value = math.min(1.0, math.floor(turned / 6.0 * 20) / 20) })
        return turned >= 6.0
    end)
    Stage.setTool(nil)
    local b = CallUntil('dye:whisk')
    openTray(Svc.active)
    UI.update(trayData(b))
end

--- Empty bottle to the bin, fresh one from the rack, back on the shelf.
local function swap(s, product)
    local L, p = C.layout, Logic.products[product]
    s.swap = product
    if bowl then DeleteEntity(bowl); bowl = nil end
    UI.screen = nil
    UI.rest()
    local function full() local b = C.stock[product]; return b and b[2] == 1 and b[1] > 0 end
    local function target()
        local carry = LocalPlayer.state.nzCarry
        if carry and carry.kind == 'empty' then return L.bin end
        if carry then return L.colourShelf end
        local b = C.stock[product]
        return b and b[2] == 1 and L.colourShelf or L.rack
    end
    Svc.walk(('Swap the %s'):format(p.name), 'Empty bottle to the stock room bin, then a fresh one from the rack back onto the shelf', target, full)
    s.swap = nil
    stand(s)
end

local function mix(s)
    -- The client moves to the styling chair while you mix.
    Svc.bring(Route.chairs(C.layout.chairs[s.station]))
    CreateThread(function()
        while not s.arrived do Wait(200) end
        if Svc.active == s and not s.stopped then Svc.place('seat', C.layout.chairs[s.station]) end
    end)
    mixing = { drops = 0 }
    stand(s)
    while mixing.todo ~= 'done' do
        local todo = mixing.todo
        mixing.todo = nil
        if todo == 'whisk' then whisk() elseif todo then swap(s, todo) end
        Wait(50)
        Svc.check()
    end
    mixing = nil
    UI.focus(false)
end

Watch('stock', 'nzStock', function() if mixing and UI.screen == 'mix' then UI.update({ stock = UI.stock() }) end end)

local function during(fn) return function(d) if not mixing or not Svc.active then return nil, 'You are not mixing.' end return fn(d) end end
UI.on('addPigment', during(function(d)
    local p = UI.product(d.id)
    if not p or p.kind ~= 'dye' then return nil, 'Unknown pigment.' end
    local b, err = Call('dye:pour', { dye = p.ref }, true)
    if not b then return nil, err end
    pourBottle(p.slot)
    return mixing and trayData(b) or true
end))
UI.on('clearBowl', during(function() local b, err = Call('dye:clear', nil, true); if not b then return nil, err end return trayData(b) end))
UI.on('whisk', during(function() if mixing.drops == 0 then return nil, 'Add pigment to the bowl first.' end mixing.todo = 'whisk'; return true end))
UI.on('strandTest', during(function()
    local b, err = Call('dye:strand', nil, true)
    if not b then return nil, err end
    return trayData(b), ('%d%% match on her hair.'):format(b.match)
end))
UI.on('applyColour', during(function()
    local r, err = Call('dye:apply', nil, true)
    if not r then return nil, err end
    Svc.active.result, mixing.todo = r.rgb, 'done'
    return true
end))
UI.on('swapBottle', during(function(d)
    local p = UI.product(d.id)
    local s = p and C.stock[p.id]
    if not s or p.kind ~= 'dye' then return nil, 'Unknown pigment.' end
    if s[3] < 1 then return nil, ('There is no spare %s in the stock room. Use Emergency Restock.'):format(p.name) end
    mixing.todo = p.id
    return true
end))
--- One bottle at a markup: the shade she wants first, then whatever else is empty.
UI.on('restock', during(function()
    local function empty(id) local s = C.stock[id]; return s and (s[2] ~= 1 or s[1] == 0) end
    local wanted, pick = 'dye_' .. Svc.active.req.dye, nil
    if empty(wanted) then pick = wanted end
    for _, p in ipairs(Logic.productList) do if not pick and p.kind == 'dye' and empty(p.id) then pick = p.id end end
    if not pick then return nil, 'No bottle is empty.' end
    local r, err = Call('stock:emergency', { product = pick }, true)
    if not r then return nil, err end
    Wait(150)   -- the shelf reaches us first
    return trayData(), ('Fresh %s on the shelf, $%d.'):format(r.name, r.price)
end))
UI.closers.mix = function()
    if Svc.active and Svc.stopPressed('Esc') then return true end
    return nil, 'Press Esc again to stop. You will not be paid.'
end

-- 3. Painting it through -----------------------------------------------------------------
local function paint(s)
    UI.open('colour', { request = UI.request('dye', s.req), progress = { label = 'Covered', value = 0 } })
    local chair, ped = Haircut.seat(s, ('Bring the bowl to %s'):format(s.name)), Svc.ped()
    Haircut.view(ped)
    -- The brush comes loaded in each shelf colour; the closest to this mix is used.
    local shade, best = 0, 1e9
    for i, d in ipairs(Config.Dyes) do local off = Logic.deltaE(d.rgb, s.result); if off < best then shade, best = i - 1, off end end
    Stage.setTool('tint_brush', shade)
    Guide({ title = 'Paint it through', hint = 'Hold left click and brush. Go back to the bowl when the brush runs dry', rows = false })
    local COLS, ROWS, TOP, BOTTOM, HALF = 5, 6, -0.07, 0.24, 0.095
    local cw, ch = HALF * 2 / COLS, (BOTTOM - TOP) / ROWS
    local cells, c, load, shown = {}, s.result, 0.0, 0
    for i = 1, COLS * ROWS do cells[i] = 0.0 end
    local wet = { math.floor(c[1] * 0.8), math.floor(c[2] * 0.8), math.floor(c[3] * 0.8) }
    local cm = BOTTOM / Config.Hair.metresPerCm
    Hair.preview(ped, { cm, cm, cm }, s.rgb)
    Svc.loop(function(dt)
        local f = Hair.frame(ped)
        local p = Stage.onPlane(f.top + f.back * 0.03, f.back)
        -- The bowl waits at the lower right of the view, in the off hand.
        local dip = Hair.point(f, 0.20, 0.20) + f.back * 0.05
        if bowl then DetachEntity(bowl, true, false); SetEntityCoordsNoOffset(bowl, dip.x, dip.y, dip.z, false, false, false); SetEntityRotation(bowl, 0.0, 0.0, chair.w + 0.0, 2, true) end
        local side, depth
        if p then
            Stage.moveTool(p + f.back * 0.03, vector3(-60.0, 0.0, chair.w + 0.0))
            local d = p - f.top
            side, depth = V.dot(d, f.right), -d.z
        end
        if Stage.reach(dip) < 0.09 then
            if load < 0.99 then PlaySoundFrontend(-1, 'NAV_UP_DOWN', 'HUD_FRONTEND_DEFAULT_SOUNDSET', true) end
            load = 1.0
        end
        local total = 0.0
        for i = 1, #cells do
            local col, row = (i - 1) % COLS, math.floor((i - 1) / COLS)
            local x, y = -HALF + cw * col, TOP + ch * row
            if p and Stage.held and load > 0 and cells[i] < 1.0 and math.abs(side - (x + cw / 2)) < cw * 0.95 and math.abs(depth - (y + ch / 2)) < ch * 0.95 then
                local add = math.min(1.0 - cells[i], dt / 0.5 * Svc.speed(s))
                cells[i] = cells[i] + add
                load = math.max(0.0, load - add / 7)   -- one dip covers seven patches
            end
            total = total + cells[i]
            if cells[i] > 0.02 then
                local up = f.back * 0.004
                DrawQuad(Hair.point(f, x, y) + up, Hair.point(f, x + cw, y) + up, Hair.point(f, x + cw, y + ch) + up, Hair.point(f, x, y + ch) + up,
                    wet[1], wet[2], wet[3], math.floor(245 * cells[i]))
            end
        end
        coverage = total / #cells
        shown = share('Covered', coverage, shown)
        Guide({ title = load <= 0 and 'Dip the brush' or 'Paint it through', hint = load <= 0 and 'Move the brush over the bowl on the right' or coverage >= 0.4 and 'Hold left click and brush. Enter finishes early' or 'Hold left click and brush every part',
            value = math.floor(load * 10) / 10 })
        return coverage >= 0.995 or (Stage.enter and coverage >= 0.4)
    end)
    Stage.setTool(nil)
end

function Dye.run(s)
    coverage = 0.0
    UI.open('colour', { request = UI.request('dye', s.req), progress = { label = 'Rinsed', value = 0 } })
    wash(s)
    mix(s)
    paint(s)
end
function Dye.final() return { coverage = coverage } end
function Dye.cleanup(s)
    mixing, s.swap = nil, nil
    if bowl then DeleteEntity(bowl); bowl = nil end
    if LocalPlayer.state.nzCarry then Call('stock:return', nil, true) end
end
