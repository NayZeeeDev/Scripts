-- Furniture, shelves, the door sign and hair on the floor. Objects are local
-- and only exist near the salon; the drawing loop only runs within a few metres.
World = { objects = {}, bottles = {}, near = false }

-- Only for an interior of your own; the salon's interior brings its furniture with it.
-- The game's seats and beds face local -Y, so they stand turned round.
local FURNITURE = {   -- layout key, prop, offset { right, forward, up, heading }
    { 'chairs', 'styling_chair', { 0, 0, 0, 180 } },
    { 'basins', 'basin', { 0, 0, 0, 0 } },
    { 'desks', 'nail_desk', { 0, 0, 0, 0 } },
    { 'desks', 'nail_chair', { 0, 0.74, 0, 0 } },
    { 'desks', 'stool', { 0, -0.74, 0, 180 } },
    { 'reception', 'reception', { 0, 0.75, 0, 180 } },
    { 'rack', 'rack', { 0, 0, 0, 0 } },
    { 'bin', 'bin', { 0, 0, 0, 0 } },
    { 'dock', 'dock', { 0, 0, 0, 0 } },
    { 'kiosk', 'kiosk', { 0, 0, 0, 0 } },
    { 'waiting', 'lounge_seat', { 0, 0, 0, 180 } },
    { 'colourShelf', 'colour_shelf', { 0, 0, 1.15, 0 } },
    { 'polishWall', 'polish_shelf', { 0, 0, 1.15, 0 } },
    { 'retail', 'retail_shelf', { 0, 0, 1.15, 0 } },
    { 'beds', 'bed', { 0, 0, 0, 180 } },
    { 'beds', 'stool', { 0.25, -1.48, 0, 0 } },
    { 'booth', 'ring_light', { 0, 1.75, 0, 180 } },
}

local function add(name, p, off)
    if Config.Furniture[name] == false then return end
    local q = Logic.offset(p, off[1], off[2], off[3])
    local o = Props.spawn(name, q, p.w + off[4])
    if not o then return end
    FreezeEntityPosition(o, true)
    World.objects[#World.objects + 1] = o
    return o
end

local function each(key, fn)
    local v = C.layout[key]
    if v.x then fn(v, 1) else for i, p in ipairs(v) do fn(p, i) end end
end

-- Shelves ----------------------------------------------------------------------------
local ROWS = { dye = { 7, 6 }, polish = { 6, 6 }, retail = { 3, 3 } }
local SHELF = { dye = 'colourShelf', polish = 'polishWall', retail = 'retail' }
local MODEL = { dye = 'dye_bottle', polish = 'polish_bottle', retail = 'retail_product' }

--- Where bottle number n of a kind stands: from the layout, or two rows worked
--- out from the shelf in an interior of your own.
function World.slot(kind, n)
    local slots = Config.MLO.enabled and C.layout.slots
    if slots then return slots[kind][n] end
    local rows = ROWS[kind]
    local row = n <= rows[1] and 1 or 2
    local col = row == 1 and n or n - rows[1]
    local p = C.layout[SHELF[kind]]
    return Logic.offset(p, ((rows[row] + 1) / 2 - col) * 0.13, 0.09, row == 1 and 1.42 or 1.10)
end

local function clearBottles() for _, b in pairs(World.bottles) do if b.o then DeleteEntity(b.o) end end; World.bottles = {} end

function World.syncBottles()
    if not World.near then return end
    for _, p in ipairs(Logic.productList) do
        local s = C.stock[p.id]
        local level = s and s[2] == 1 and s[1] or -1
        local b = World.bottles[p.id]
        if s and (not b or b.level ~= level) then
            if b and b.o then DeleteEntity(b.o) end
            local at, o = World.slot(p.kind, p.slot), nil
            if level >= 0 then
                o = Props.spawn(p.prop or MODEL[p.kind], at, at.w, p.slot - 1, p.kind == 'dye' and level or nil)
                if o then FreezeEntityPosition(o, true) end
            end
            World.bottles[p.id] = { o = o, level = level, at = at, p = p }
        end
    end
end
Watch('stock', 'nzStock', function() World.syncBottles() end)

--- Level strip under each bottle in its own colour, readable at a glance and
--- the only colour cue while the native fallback bottles are in use.
local function drawLevels()
    for _, b in pairs(World.bottles) do
        if b.level >= 0 then
            local a, f = b.at, V.heading(b.at.w)
            local side = vector3(-f.y, f.x, 0.0)          -- viewer's right when facing the shelf
            local o = vector3(a.x, a.y, a.z - 0.035) + f * 0.045
            local full = 0.09 * b.level / Config.Uses
            local l, up = o - side * 0.045, vector3(0.0, 0.0, 0.012)
            local c = b.p.rgb
            DrawQuad(l + up, l + side * 0.09 + up, l + side * 0.09, l, 20, 26, 28, 200)
            if full > 0 then l = l + f * 0.001; DrawQuad(l + up, l + side * full + up, l + side * full, l, c[1], c[2], c[3], 255) end
        end
    end
end

-- Door sign ----------------------------------------------------------------------------
local angle = 180.0
local function drawSign()
    local want = C.shift.open and 0.0 or 180.0
    if angle ~= want then
        local step = GetFrameTime() * 260.0
        angle = math.abs(want - angle) <= step and want or angle + (want > angle and step or -step)
    end
    local d = C.layout.door
    if Props.isCustom('door_sign') then
        if not World.sign then World.sign = add('door_sign', d, { 0, 0, 0, 0 }) end
        if World.sign then SetEntityHeading(World.sign, d.w + angle) end
    end
    -- The lettering is always drawn, just proud of the prop's face when there is one.
    local gap = World.sign and 0.0105 or 0.004
    local h = math.rad(d.w + angle)
    local f = vector3(-math.sin(h), math.cos(h), 0.0)
    local c, up = V.of(d), vector3(0.0, 0.0, 0.12)
    for _, side in ipairs({ { f, 'sign_open' }, { f * -1.0, 'sign_closed' } }) do
        local n = side[1]
        local r = vector3(-n.y, n.x, 0.0) * 0.21             -- viewer's right when looking at this face
        local o = c + n * gap
        DrawTexQuad(o - r + up, o + r + up, o + r - up, o - r - up, 255, 255, 255, 255, side[2])
    end
end

-- Hair on the floor and chairs -----------------------------------------------------------
local pileObjects = {}
local function drawPiles()
    for _, p in ipairs(C.piles) do
        if not pileObjects[p.id] then
            local r = math.rad(p.r)
            local x, y = vector3(math.cos(r), math.sin(r), 0.0) * 0.13, vector3(-math.sin(r), math.cos(r), 0.0) * 0.13
            local o = V.of(p)
            DrawTexQuad(o - x + y, o + x + y, o + x - y, o - x - y, p.c[1], p.c[2], p.c[3], 255, 'hair' .. p.v)
        end
    end
end

function World.syncPiles()
    if not Props.isCustom('hair_floor') or not Props.isCustom('hair_seat') then return end
    local seen = {}
    for _, p in ipairs(World.near and C.piles or {}) do
        seen[p.id] = true
        if not pileObjects[p.id] then
            -- The cluster props come in the natural hair colours, so the nearest one is used.
            local best, at = 1e9, 0
            for i, rgb in ipairs(Config.Hair.natural) do local d = Logic.deltaE(rgb, p.c); if d < best then best, at = d, i - 1 end end
            pileObjects[p.id] = Props.spawn(p.k == 's' and 'hair_seat' or 'hair_floor', p, p.r, at)
        end
    end
    for id, o in pairs(pileObjects) do if not seen[id] then DeleteEntity(o); pileObjects[id] = nil end end
end
Watch('piles', 'nzPiles', function() World.syncPiles() end)

-- Delivery boxes on the kerb -----------------------------------------------------------------
local boxObjects = {}
function World.syncBoxes()
    for _, o in ipairs(boxObjects) do DeleteEntity(o) end
    boxObjects = {}
    if not World.near then return end
    for i, _ in ipairs(C.boxes) do
        local p = Logic.offset(C.layout.dropBox, ((i - 1) % 3) * 0.55, 0, math.floor((i - 1) / 3) * 0.4)
        local o = Props.spawn('supply_box', p, p.w)
        if o then PlaceObjectOnGroundProperly(o); FreezeEntityPosition(o, true); boxObjects[#boxObjects + 1] = o end
    end
end
Watch('boxes', 'nzBoxes', function() World.syncBoxes() end)

-- Building and clearing ------------------------------------------------------------------------
local function clear()
    for _, o in ipairs(World.objects) do DeleteEntity(o) end
    World.objects, World.sign = {}, nil
    clearBottles()
    World.syncPiles(); World.syncBoxes()
end

local function build()
    -- Wait for the interior, or the objects would end up in no room.
    local r = C.layout.reception
    local int, till = GetInteriorAtCoords(r.x + 0.0, r.y + 0.0, r.z + 0.5), GetGameTimer() + 10000
    while int ~= 0 and not IsInteriorReady(int) and GetGameTimer() < till do Wait(100) end
    if not World.near then return end
    if not Config.MLO.enabled then   -- our own building already has its furniture
        for _, f in ipairs(FURNITURE) do each(f[1], function(p) add(f[2], p, f[3]) end) end
    end
    World.syncBottles(); World.syncPiles(); World.syncBoxes()
end

function World.rebuild()
    if C.blip then SetBlipCoords(C.blip, C.layout.door.x + 0.0, C.layout.door.y + 0.0, C.layout.door.z + 0.0) end
    if World.near then clear(); CreateThread(build) end
end

local drawing = false
function World.update(dist)
    local near = dist < Config.Radius.props
    if near ~= World.near then
        World.near = near
        if near then CreateThread(build) else clear() end
    end
    World.drawNear = dist < Config.Radius.draw + 8.0
    if World.drawNear and not drawing then
        drawing = true
        CreateThread(function()
            while World.drawNear do
                drawSign(); drawPiles()
                local cam = GetFinalRenderedCamCoord()
                if #(cam - V.of(C.layout.colourShelf)) < 6.0 or #(cam - V.of(C.layout.polishWall)) < 6.0 or #(cam - V.of(C.layout.retail)) < 5.0 then drawLevels() end
                Wait(0)
            end
            drawing = false
        end)
    end
end

-- Prompts: door, shelves, bin, rack -----------------------------------------------------------------
Interact.add(function()
    if not C.duty then return end
    local out, L = {}, C.layout
    local carry = LocalPlayer.state.nzCarry
    out[1] = { p = L.door, r = 1.8, tag = 'Door sign', title = C.shift.open and 'Close the salon' or 'Open the salon', sub = 'Flip the sign',
        use = function()
            Anim(PlayerPedId(), 'flip', true)
            Call('shift:toggle')
        end }
    if carry then
        local p = carry.product and Logic.products[carry.product]
        if carry.kind == 'box' then
            out[#out + 1] = { p = L.rack, r = 2.2, tag = 'Delivery', title = ('Put away the box (%d products)'):format(carry.count), use = function()
                Anim(PlayerPedId(), 'putdown', true)
                if Call('box:store') then Toast('Stock room filled.', 'good') end
            end }
        else
            local spot = L[SHELF[p.kind]]
            local back = function() Call('stock:return') end
            if carry.kind == 'empty' then
                out[#out + 1] = { p = L.bin, r = 1.8, tag = 'Bottles', title = 'Throw the empty bottle away', sub = p.name, use = function()
                    Anim(PlayerPedId(), 'throw', true); Call('stock:trash')
                end }
                out[#out + 1] = { p = spot, r = 1.8, tag = 'Bottles', title = 'Put it back on the shelf', sub = ('Empty %s. The bin is in the stock room'):format(p.name), back = back }
            else
                out[#out + 1] = { p = spot, r = 1.8, tag = 'Bottles', title = ('Place the new %s'):format(p.name), use = function()
                    Anim(PlayerPedId(), 'pour', true); Call('stock:place')
                end }
                out[#out + 1] = { p = L.rack, r = 1.8, tag = 'Bottles', title = 'Put it back in the stock room', sub = p.name, back = back }
            end
        end
        return out
    end
    if #C.boxes > 0 then
        out[#out + 1] = { p = L.dropBox, r = 2.0, tag = 'Delivery', title = ('Pick up the order box, %d products'):format(C.boxes[1].count), use = function()
            Anim(PlayerPedId(), 'pickup', true); Call('box:pick')
        end }
    end
    for _, p in ipairs(Logic.productList) do
        local s = C.stock[p.id]
        if s and p.kind == 'dye' and s[2] == 1 and s[1] == 0 then
            out[#out + 1] = { p = L.colourShelf, r = 1.8, tag = 'Bottles', title = ('Take the empty %s'):format(p.name), use = function()
                Anim(PlayerPedId(), 'pour', true); Call('stock:take_empty', { product = p.id })
            end }
            break
        end
    end
    for _, p in ipairs(Logic.productList) do
        local s = C.stock[p.id]
        if s and s[2] == 0 and s[3] > 0 then
            out[#out + 1] = { p = L.rack, r = 1.8, tag = 'Bottles', title = ('Take a new %s'):format(p.name), sub = ('%d in the stock room'):format(s[3]), use = function()
                Anim(PlayerPedId(), 'pickup', true); Call('stock:take_new', { product = p.id })
            end }
            break
        end
    end
    return out
end)

-- Whatever anyone nearby is carrying, drawn on every client from their state bag ----------------------
local held = {}
AddStateBagChangeHandler('nzCarry', nil, function(bag, _, v)
    CreateThread(function()
        local ped = Looks.pedOf(bag)
        if held[bag] then DeleteEntity(held[bag]); held[bag] = nil end
        if not ped then return end
        local mine = ped == PlayerPedId()
        if not v then if mine then StopAnim(ped, 'carry') end return end
        if #(GetEntityCoords(ped) - V.of(C.layout.door)) > 80.0 then return end
        if v.kind == 'box' then
            held[bag] = Props.hold(ped, 'supply_box')
            if mine then Anim(ped, 'carry') end
        else
            local p = Logic.products[v.product]
            held[bag] = Props.hold(ped, MODEL[p.kind], p.slot - 1, p.kind == 'dye' and (v.kind == 'empty' and 0 or 5) or nil)
        end
    end)
end)

AddEventHandler('onResourceStop', function(name)
    if name ~= GetCurrentResourceName() then return end
    World.near = false
    clear()
    for _, o in pairs(held) do DeleteEntity(o) end
end)
