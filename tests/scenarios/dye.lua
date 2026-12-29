Sim.custom = true
local sv, sal = boot(); local c = join(sal, 1, 'Ana', true); openSalon(sv, sal, 1)
local cl = walkIn(sv, sal, 'dye', { dye = 'copper' }); cl.look.rgb = { 38, 28, 24 }   -- the darkest hair
local before = bankOf(1); consult(1, sal, cl)
local basin, shelf = at(sal, 'basins', 1), sv.Logic.offset(at(sal, 'colourShelf'), 0.35, 0.8); tp(1, sv.Logic.offset(basin, 0, -1.0))
untilTrue(function() return c.cam end, 30000, 'no basin camera'); local s, n = sv.S.sessions[1], 0
refused(1, 'dye:pour', { dye = 'copper' }, 'mixing before the wash'); c.bot.held = true
untilTrue(function() n = n + 1; if c.cam then aim(c, c.GetPedBoneCoords(cl.net, 31086) + Sim.vec(math.sin(n / 40) * 0.10, math.cos(n / 53) * 0.07, 0.05)) end return s.step == 'mix' end, 90000, 'wash did not finish'); c.bot.held = false
eq(c.page.data.progress.value, 100, 'the rinse bar fills')
tp(1, at(sal, 'waiting', 1)); refused(1, 'dye:pour', { dye = 'copper' }, 'pouring from across the room'); tp(1, shelf); untilTrue(function() return c.page.screen == 'mix' end, 30000, 'tray did not open')
local function tray() return c.page.data end
eq(#tray().stock, 25, 'the tray gets 25 counts'); pageRefuses(1, 'whisk', nil, 'whisking an empty bowl'); pageRefuses(1, 'applyColour', nil, 'applying an empty bowl')
local b = page(1, 'addPigment', { id = 2 }); eq(b.bowl.drops[1], 2, 'poured copper'); eq(b.bowl.whisked, false, 'and it is not blended'); eq(sal.stock.dye_copper.uses, 4, 'one use gone'); eq(b.stock[3], 4, 'and the bottle shows it')
pageRefuses(1, 'strandTest', nil, 'testing before whisking')
local function whisk()   -- real circles with the mouse
    page(1, 'whisk'); local k = 0; untilTrue(function() return c.page.screen == 'mix' and not c.focus end, 3000, 'mouse not released')
    untilTrue(function() k = k + 1; c.bot.x, c.bot.y = 0.5 + math.cos(k / 5) * 0.08, 0.5 + math.sin(k / 5) * 0.12; return s.whisked and c.focus end, 30000, 'whisking did not finish')
end
assert(call(1, 'dye:pour', { dye = 'ash' })); refused(1, 'dye:whisk', nil, 'whisking in no time'); page(1, 'clearBowl'); page(1, 'addPigment', { id = 2 }); whisk(); idle(100); check(c.page.data.bowl.whisked and c.page.data.bowl.colour == '#c96533', 'the whisked bowl is copper')
local t = page(1, 'strandTest'); check(t.bowl.test ~= '#c96533', 'but on dark hair it is not: ' .. t.bowl.test)
b = page(1, 'clearBowl'); eq(#b.bowl.drops, 0, 'bowl emptied'); for _, id in ipairs({ 4, 4, 4, 2, 2 }) do page(1, 'addPigment', { id = id }) end
whisk(); eq(page(1, 'strandTest').bowl.test, '#c96533', 'three Lightener and two Copper match'); page(1, 'addPigment', { id = 0 }); pageRefuses(1, 'addPigment', { id = 0 }, 'a seventh dose'); pageRefuses(1, 'applyColour', nil, 'applying after pouring again')
page(1, 'clearBowl'); refused(1, 'dye:apply', nil, 'applying nothing')
-- an empty bottle mid-service: first at a markup, then by walking the stock room
sal.stock.dye_copper.uses, sal.stock.dye_lightener.uses = 0, 0; sv.S.pushStock(sal); idle(100); eq(tray().stock[3], 0, 'an empty bottle greys out'); pageRefuses(1, 'addPigment', { id = 2 }, 'pouring from an empty bottle')
local had = bankOf(1); page(1, 'restock'); eq(bankOf(1), had - 90, 'emergency restock charges double for one bottle'); eq(sal.stock.dye_copper.uses, 5, 'the shade she wants comes first'); eq(sal.stock.dye_lightener.uses, 0, 'and only that one')
sal.stock.dye_lightener.rack = 0; sv.S.pushStock(sal); idle(100); pageRefuses(1, 'swapBottle', { id = 4 }, 'swapping without a spare'); sal.stock.dye_lightener.rack = 2; sv.S.pushStock(sal); idle(100)
page(1, 'swapBottle', { id = 4 }); untilTrue(function() return c.Interact.current end, 8000, 'no swap prompt'); eq(c.focus, false, 'you can walk')
press(1, 'Take the empty Lightener'); untilTrue(function() return sv.S.carry[1] end, 5000, 'not lifted'); refused(1, 'stock:place', nil, 'putting an empty back as new')
tp(1, at(sal, 'bin')); press(1, 'Throw away the empty bottle'); untilTrue(function() return not sv.S.carry[1] end, 5000, 'not binned')
tp(1, at(sal, 'rack')); press(1, 'Take a fresh Lightener'); untilTrue(function() return sv.S.carry[1] end, 5000, 'no fresh bottle'); eq(sal.stock.dye_lightener.rack, 1, 'one spare fewer')
tp(1, at(sal, 'colourShelf')); press(1, 'Place the new Lightener'); untilTrue(function() return sal.stock.dye_lightener.uses == 5 end, 5000, 'not placed'); eq(Sim.sql('scalar', "SELECT uses FROM nzsalon_stock WHERE product = 'dye_lightener' AND salon = 'davis'"), 5, 'and saved')
tp(1, shelf); untilTrue(function() return c.page.screen == 'mix' and c.focus end, 10000, 'the tray did not come back'); print('ok  the tray opens again after the swap')
for _, id in ipairs({ 4, 4, 4, 2, 2 }) do page(1, 'addPigment', { id = id }) end; whisk(); page(1, 'strandTest'); page(1, 'applyColour')
c.cam = nil; idle(200); tp(1, sv.Logic.offset(at(sal, 'chairs', 1), 0, -0.85)); untilTrue(function() return c.cam end, 20000, 'no painting camera'); refused(1, 'svc:finish', { coverage = 1 }, 'claiming full coverage at once')
idle(300); eq(c.page.guide.title, 'Dip the brush', 'the brush starts dry'); local dips = 0; n = 0; c.bot.held = true
untilTrue(function()
    n = n + 1; if not c.cam or c.page.screen ~= 'colour' then return c.page.screen ~= 'colour' end
    local f = c.Hair.frame(cl.net)
    if c.page.guide and c.page.guide.title == 'Dip the brush' then dips = dips + 1; aim(c, c.Hair.point(f, 0.20, 0.20) + f.back * 0.05) return false end
    local row, k = math.floor(n / 90) % 6, (n % 90) / 90; aim(c, f.top + f.back * 0.03 + f.right * (-0.085 + 0.17 * k) - Sim.vec(0, 0, -0.045 + row * 0.0517)) return false
end, 90000, 'painting did not finish'); c.bot.held = false; check(dips > 3, 'the brush had to be dipped again')
local r = results(c); eq(r.score, 100, 'perfect colour'); eq(r.mixed, '#c96533', 'mixed colour matches the target'); eq(r.base, 420, 'base price'); eq(bankOf(1), before - 90 + 420 + r.tip, 'paid in full')
eq(Sim.ents[cl.net].tint, 2, 'client leaves with the nearest hair tint'); eq(Sim.sql('scalar', 'SELECT colouring FROM nzsalon_staff'), 40, 'colouring skill rose')
local none = 0; for _, e in pairs(Sim.ents) do if e.kind == 3 and not e.room then none = none + 1 end end; eq(none, 0, 'every object belongs to a room of the interior')
