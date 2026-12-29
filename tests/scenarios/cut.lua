Sim.custom = true
local sv, sal = boot(); local c = join(sal, 1, 'Ana', true)
for name, p in pairs(sv.Config.Props) do for level = 0, p.levels or 0 do for colour = 0, (p.colours or 1) - 1 do
    local hash = c.Props.resolve(name, p.levels and level, colour)
    if not hash then error(('CHECK FAILED: no model for %s level %d colour %d'):format(name, level, colour)) end
end end end
print('ok  every prop, level and colour has a model')
openSalon(sv, sal, 1); idle(2500); eq(c.page.screen, 'shift', 'the shift bar shows once the sign is turned')
-- a polite no, and a client who gives up mid-conversation
local no, rating = walkIn(sv, sal, 'cut', { cut = 'daphne' }), sv.S.rating(sal)
tp(1, at(sal, 'waiting', no.seat)); press(1, 'Start the consultation'); untilTrue(function() return c.page.screen == 'consult' end, 5000, 'no consultation'); page(1, 'decline')
untilTrue(function() return not sal.clients[no.id] end, 5000, 'they stayed'); eq(sv.S.rating(sal), rating, 'declining leaves the rating alone'); eq(c.page.screen, 'shift', 'and closes the card')
local fed = walkIn(sv, sal, 'cut', { cut = 'daphne' }); fed.patience = 41; tp(1, at(sal, 'waiting', fed.seat)); press(1, 'Start the consultation'); untilTrue(function() return c.page.screen == 'consult' end, 5000, 'no consultation')
untilTrue(function() return c.page.data.request.mood == 3 end, 8000, 'mood does not move while you talk'); print('ok  the mood card turns to Annoyed while you talk')
fed.patience = 0.2; untilTrue(function() return c.page.screen == 'shift' end, 5000, 'card stayed open'); check(sv.S.rating(sal) < rating, 'a walk-out hurts the rating')

local cl = walkIn(sv, sal, 'cut', { cut = 'sienna' }); consult(1, sal, cl)
local chair = at(sal, 'chairs', 1); tp(1, sv.Logic.offset(chair, 0, -0.85)); untilTrue(function() return c.cam end, 30000, 'no camera')
local s = sv.S.sessions[1]; refused(1, 'svc:finish', nil, 'finishing at once'); refused(1, 'hair:snip', { s = 9, len = 10 }, 'a fourth section'); refused(1, 'hair:snip', { s = 1, len = 0 / 0 }, 'a NaN length')
local m, mid = sv.Config.Hair.metresPerCm, { -0.065, 0, 0.065 }
local function snip(sec, cm) local f = c.Hair.frame(cl.net); aim(c, f.top + f.back * 0.04 + f.right * mid[sec] - Sim.vec(0, 0, cm * m)); click(c); idle(200) end
eq(c.page.data.remaining[1], 100, 'bars start full'); snip(1, 50); check(math.abs(s.hair[1] - 50) < 0.3, 'blade height sets the length'); eq(s.hair[2], cl.hair[2], 'other sections are untouched')
check(c.page.data.remaining[1] < 60 and c.page.data.remaining[2] == 100, ('left bar drops to %d%%'):format(c.page.data.remaining[1]))
snip(1, 42); snip(1, 55); check(math.abs(s.hair[1] - 42) < 0.3, 'a cut cannot be undone'); snip(2, 48); snip(3, 52); eq(c.page.data.remaining[3], 0, 'right is at length'); idle(100); eq(c.page.guide.title, 'All at length', 'and the guide says so')
check(#sal.piles >= 3, #sal.piles .. ' piles of hair fell'); check(sv.S.cleanliness(sal) < 100, 'cleanliness dropped'); eq(sal.piles[1].c[1], cl.look.rgb[1], 'piles match the hair colour')
idle(4000); c.bot.press[191] = true; local r = results(c); check(r.score >= 98, 'score ' .. r.score); eq(#r.sections, 3, 'three sections graded'); eq(r.base, 265, 'base price')
eq(Sim.ents[cl.net].comp[2], sv.Logic.find(sv.Config.Cuts, 'sienna')[cl.look.g], 'the finished style is on the client'); page(1, 'close', { screen = 'results' })

-- vacuum
local dock = at(sal, 'dock'); tp(1, dock); press(1, 'Take the vacuum'); untilTrue(function() return sal.vac.holder == 1 end, 5000, 'vacuum not taken')
sal.piles[1].k, sal.piles[2].k = 'f', 's'; sv.S.pushPiles(sal); local floor, seat = sal.piles[1], sal.piles[2]
refused(1, 'vac:clean', { id = floor.id }, 'vacuuming from across the room'); tp(1, seat); refused(1, 'vac:clean', { id = seat.id }, 'the seat with the floor head on')
c.bot.held = true; local function left(k) local n = 0; for _, p in ipairs(sal.piles) do if p.k == k then n = n + 1 end end; return n end
untilTrue(function() for _, p in ipairs(sal.piles) do if p.k == 'f' then tp(1, p) return false end end return true end, 30000, 'floor not cleaned'); check(left('s') > 0, 'floor is clean, seat is not')
tp(1, chair); press(1, 'Hold to vacuum the floor', 'alt'); untilTrue(function() return sal.vac.mode == 'hand' end, 5000, 'no handheld mode'); check(sal.vac.ext, 'the extension stands on the floor')
tp(1, dock); refused(1, 'vac:dock', nil, 'docking without the extension'); tp(1, chair); untilTrue(function() return #sal.piles == 0 end, 20000, 'seat not cleaned'); eq(sv.S.cleanliness(sal), 100, 'back to 100%'); c.bot.held = false
press(1, 'Attach the extension', 'alt'); untilTrue(function() return sal.vac.mode == 'floor' end, 5000, 'not attached'); tp(1, { x = 0, y = 0, z = 28.3 }); untilTrue(function() return not sal.vac.holder end, 8000, 'vacuum left the building'); print('ok  walking off with the vacuum returns it')
