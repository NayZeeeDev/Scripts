Sim.custom = true
local sv = boot(); local c = join(sv, 1, 'Ana', true)
openSalon(sv, 1)
local cl = walkIn(sv, 'dye', { shade = 'copper', addons = { 'mask', 'foils' } })
tp(1, at(sv, 'waiting', cl.seat)); assert(Sim.page(1, 'consult:accept', { id = cl.id }).ok, 'accept failed')
local basin = at(sv, 'basins', 1); tp(1, sv.Logic.offset(basin, 0, -1.0))
assert(Sim.untilTrue(function() return c.cam end, 30000), 'no basin camera: ' .. (Sim.errors[1] or ''))
c.bot.held = true
local s = sv.S.sessions[1]; local n = 0
assert(Sim.untilTrue(function()
    n = n + 1; local h = c.GetPedBoneCoords(cl.net, 31086)
    aim(c, h + Sim.vec(math.sin(n / 40) * 0.10, math.cos(n / 53) * 0.07, 0.05)); return s.done.mask end, 90000), 'wash did not finish: ' .. (Sim.errors[1] or ''))
print('ok  washed and masked')
assert(Sim.untilTrue(function()
    n = n + 1; local h = c.GetPedBoneCoords(cl.net, 31086)
    aim(c, h + Sim.vec(math.sin(n / 40) * 0.10, math.cos(n / 53) * 0.07, 0.05)); return not c.cam end, 60000), 'mask not rinsed out'); c.bot.held = false
tp(1, at(sv, 'waiting', 1)); refused(1, 'dye:pour', { dye = 'copper' }, 'pouring from across the room')
tp(1, sv.Logic.offset(at(sv, 'colourShelf'), 0.35, 0.8))
assert(Sim.untilTrue(function() return c.last.mix end, 30000), 'mix strip did not open: ' .. (Sim.errors[1] or ''))
check(Sim.page(1, 'mix:lock').err, 'cannot lock an empty bowl')
eq(Sim.page(1, 'mix:pour', { id = 'black' }).mix.black, 1, 'poured black'); eq(sv.S.stock.dye_black.uses, 4, 'one use gone from the bottle')
Sim.page(1, 'mix:whisk'); local t = Sim.page(1, 'mix:strand'); check(t.match < 60, 'black is no copper: ' .. t.match .. '%')
Sim.page(1, 'mix:discard')
for _, d in ipairs({ 'copper', 'copper', 'copper', 'gold', 'clear' }) do assert(Sim.page(1, 'mix:pour', { id = d }).mix, 'pour ' .. d) end
Sim.page(1, 'mix:whisk'); eq(Sim.page(1, 'mix:strand').match, 100, 'the formula matches')
Sim.page(1, 'mix:pour', { id = 'gold' }); check(Sim.page(1, 'mix:pour', { id = 'gold' }).err, 'bowl holds 6'); check(Sim.page(1, 'mix:lock').err, 'pouring again needs another whisk')
Sim.page(1, 'mix:discard')
sv.S.stock.dye_copper.uses = 0; check(Sim.page(1, 'mix:pour', { id = 'copper' }).err, 'empty bottle will not pour')
eq(Sim.page(1, 'stock:emergency', { product = 'dye_copper' }).price, 90, 'emergency copper')
for _, d in ipairs({ 'copper', 'copper', 'copper', 'gold', 'clear' }) do Sim.page(1, 'mix:pour', { id = d }) end
Sim.page(1, 'mix:whisk'); assert(Sim.page(1, 'mix:lock').ok, 'lock failed')
c.cam = nil; Sim.step(200); tp(1, sv.Logic.offset(at(sv, 'chairs', 1), 0, -0.85))
assert(Sim.untilTrue(function() return c.cam end, 20000), 'no painting camera: ' .. (Sim.errors[1] or ''))
c.bot.held = true; n = 0
assert(Sim.untilTrue(function()
    n = n + 1; local f = c.Hair.frame(cl.net); local row, k = math.floor(n / 40) % 6, (n % 40) / 40
    aim(c, f.top + f.back * 0.03 + f.right * (-0.085 + 0.17 * k) - Sim.vec(0, 0, -0.045 + row * 0.0517)); return c.last.svc.title == 'Fold in the foils' end, 60000), 'painting did not finish: ' .. (Sim.errors[1] or ''))
c.bot.held = false
for i = 1, 8 do
    local f = c.Hair.frame(cl.net); local col, row = (i - 1) % 4, math.floor((i - 1) / 4)
    aim(c, c.Hair.point(f, -0.072 + col * 0.048 + row * 0.006, row * 0.085 + 0.037) + f.back * 0.012); c.bot.click = true; idle(300)
end
assert(Sim.untilTrue(function() return c.last.results end, 20000), 'foils not finished: ' .. (Sim.errors[1] or ''))
local r = c.last.results
eq(r.score, 100, 'perfect colour'); eq(r.gross, 550, 'full price with mask and foils'); eq(r.detail.target[1], r.detail.mix[1], 'target and mix swatches match')
Sim.untilTrue(function() return false end, 300); eq(Sim.ents[cl.net].tint, 2, 'client leaves with the nearest hair tint')
check(Sim.sql('scalar', 'SELECT colouring FROM nz_salon_staff') == 40, 'colouring skill rose')

-- everything the script places belongs to a room, or it would be invisible indoors
local rooms, none = {}, 0
for _, e in pairs(Sim.ents) do if e.kind == 3 then if e.room then rooms[e.room] = (rooms[e.room] or 0) + 1 else none = none + 1 end end end
check(none == 0 and (rooms.salon_floor or 0) >= 31 and (rooms.salon_stock or 0) >= 1, ('objects have rooms: %d salon, %d stock room'):format(rooms.salon_floor or 0, rooms.salon_stock or 0))
-- empty bottle swap
Sim.page(1, 'results:close'); sv.S.stock.dye_ash.uses = 0; sv.S.pushStock()
tp(1, at(sv, 'colourShelf')); press(1, 'Take the empty Ash'); assert(Sim.untilTrue(function() return sv.S.carry[1] end, 5000), 'not lifted')
refused(1, 'stock:place', nil, 'putting an empty back as new')
tp(1, at(sv, 'bin')); press(1, 'Throw the empty bottle away'); assert(Sim.untilTrue(function() return not sv.S.carry[1] end, 5000), 'not binned')
local rack = sv.S.stock.dye_ash.rack; tp(1, at(sv, 'rack')); press(1, 'Take a new Ash'); assert(Sim.untilTrue(function() return sv.S.carry[1] end, 5000), 'no new bottle')
eq(sv.S.stock.dye_ash.rack, rack - 1, 'rack went down by one')
tp(1, at(sv, 'colourShelf')); press(1, 'Place the new Ash'); assert(Sim.untilTrue(function() return not sv.S.carry[1] end, 5000), 'not placed')
eq(sv.S.stock.dye_ash.uses, 5, 'Ash is full again'); eq(Sim.sql('scalar', "SELECT uses FROM nz_salon_stock WHERE product = 'dye_ash'"), 5, 'and saved')
