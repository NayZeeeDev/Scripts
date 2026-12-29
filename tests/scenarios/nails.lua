Sim.custom = true
local sv, sal = boot(); local c = join(sal, 1, 'Ana', true); openSalon(sv, sal, 1)
local cl = walkIn(sv, sal, 'nails', { shape = 'almond', polish = 'coral', length = 2 })
local f = c.Nails.frames(cl.net)
for i = 1, 10 do assert(f[i].nor.z > ((i == 1 or i == 6) and 0.4 or 0.9), 'nail ' .. i .. ' faces the wrong way') end; print('ok  all ten nails face up')
local before = bankOf(1)
local seen = consult(1, sal, cl); eq(seen.request.shape, 2, 'consultation shows the shape'); eq(seen.request.shade, 5, 'the polish'); eq(seen.request.length, 1, 'the length'); eq(seen.request.mood, 0, 'and an Excited client'); eq(seen.price, 230, 'and the price')
local s = sv.S.sessions[1]
refused(1, 'nails:step', { step = 3 }, 'skipping to step 3'); refused(1, 'nails:step', { step = 1 }, 'finishing step 1 instantly'); refused(1, 'svc:finish', nil, 'finishing before filing'); refused(1, 'nails:file', { i = 1, shape = 'almond' }, 'filing before cutting')
local desk = at(sal, 'desks', 1); tp(1, sv.Logic.offset(desk, 0, -0.9))
untilTrue(function() return c.cam end, 30000, 'no table camera')
local function frames() return c.Nails.frames(cl.net) end
local function step(n) untilTrue(function() return s.step == n end, 60000, 'step ' .. n); print('ok  step ' .. n - 1) end
local function beds() local o = {}; for i, x in ipairs(frames()) do o[i] = x.p + x.dir * 0.007 end return o end
local function strip() return c.page.data.mani end
eq(strip().step, 0, 'the strip starts at Prep'); sweep(c, beds, function() return s.step == 2 end, 60000, 75); print('ok  step 1')
sweep(c, beds, function() return c.page.guide and c.page.guide.title == 'Pick a tip' end, 60000, 60)
for i = 1, 10 do
    local fr = frames(); local m = Sim.vec(0, 0, 0); for k = 1, 10 do m = m + fr[k].p end
    local p = c.Logic.offset({ x = m.x / 10, y = m.y / 10, z = m.z / 10, w = desk.w }, 0.30, -0.08, -0.02)
    assert(aim(c, Sim.vec(p.x, p.y, p.z)), 'tip tray is off screen'); click(c); aim(c, beds()[i]); click(c)
end
step(3); c.bot.x, c.bot.y, c.bot.held = 0.5, 0.1, true
for i = 1, 40 do c.bot.y = 0.1 + i * 0.012; Sim.step(16) end
step(4); c.bot.held = false; idle(100); eq(strip().step, 3, 'the strip follows')
for i = 1, 10 do
    local fr = frames(); aim(c, fr[i].p + fr[i].dir * 0.017); c.bot.click = true
    untilTrue(function() return s.nails[i].cut end, 3000, 'nail ' .. i .. ' not cut'); assert(math.abs(s.nails[i].len - 17) < 0.6, 'cut in the wrong place')
end
print('ok  every tip is cut where it was clicked'); refused(1, 'nails:cut', { i = 1, len = 9 }, 'cutting a tip twice'); step(5)
-- at the wall: her bottle has run out, so buy one, then take it off the shelf
tp(1, at(sal, 'waiting', 1)); refused(1, 'nails:grab', { polish = 'coral' }, 'taking a polish from across the room')
sal.stock.polish_coral.uses, sal.stock.polish_coral.present = 0, false; sv.S.pushStock(sal)
c.cam = nil; tp(1, sv.Logic.offset(at(sal, 'polishWall'), 0, 0.9)); untilTrue(function() return c.cam end, 10000, 'no shelf camera')
untilTrue(function() return c.page.guide.title == 'Coral is out' end, 3000, 'an empty shade is not announced'); local had = bankOf(1)
c.bot.press[47] = true; untilTrue(function() return sal.stock.polish_coral.present end, 5000, 'no emergency bottle'); eq(bankOf(1), had - 50, 'an emergency bottle costs double')
idle(200); local b = c.World.slot('polish', 6); assert(aim(c, Sim.vec(b.x, b.y, b.z + 0.04)), 'bottle is off screen'); idle(100); eq(c.page.guide.rows[2][2], 'Coral', 'the bottle under the cursor is named')
click(c); untilTrue(function() return s.polish == 'coral' end, 5000, 'bottle not taken'); eq(sal.stock.polish_coral.uses, 4, 'one use gone')
c.cam = nil; tp(1, sv.Logic.offset(desk, 0, -0.9)); step(6); untilTrue(function() return c.cam end, 5000, 'no table camera')
sweep(c, beds, function() return s.step == 7 end, 60000, 90); print('ok  step 6')
c.bot.wheel = 2; idle(200); eq(c.page.guide.rows[1][2], 'Almond, 36°', 'two clicks of the wheel is almond')
sweep(c, beds, function() return s.step == 8 end, 60000, 90); print('ok  step 7')
click(c); local r = results(c)
eq(strip(), nil, 'the strip is gone'); check(r.score >= 95, 'careful work scores ' .. r.score); eq(r.grade, 'A', 'an A'); eq(#r.nails, 10, 'ten nails graded'); check(r.tip > 0, 'tip of $' .. r.tip)
eq(bankOf(1), before - 50 + sv.Logic.gross(230, r.score) + r.tip, 'the owner is paid in full, into the bank'); eq(sal.shift.served, 1, 'one served')
eq(count("nzsalon_ledger WHERE kind = 'service' AND paid = 1 AND salon = 'davis'"), 1, 'in the ledger'); check(Sim.sql('scalar', 'SELECT manicure FROM nzsalon_staff') > 30, 'manicure skill rose')
refused(1, 'svc:finish', nil, 'being paid twice'); page(1, 'close', { screen = 'results' }); eq(c.page.screen, 'shift', 'back to the shift bar')
untilTrue(function() return (nailsOn(cl.net)) == 10 end, 5000, 'no 3D nails'); local _, one = nailsOn(cl.net); check(tostring(one.model):find('^nz_salon_set_[tms]23_05$'), 'the client leaves in real nails: ' .. one.model)
local bones = {}; for _, e in pairs(Sim.ents) do if e.on and e.on.ped == cl.net and tostring(e.model):find('^nz_salon_set_') then bones[e.on.bone] = e.on end end
for l, r in pairs({ [4090] = 64017, [4170] = 64097, [4186] = 64113, [4138] = 64065, [4154] = 64081 }) do assert(bones[l] and bones[r], 'a fingertip has no nail'); assert(bones[l].y > 0 and bones[r].y < 0 and bones[l].rx == 0 and bones[r].rx == 180, 'right hand is not mirrored') end; print('ok  one on each fingertip bone, mirrored on the right hand')
-- fitting them
Sim.spawn(c.commands.nailfit or function() sv.commands.nailfit(1, {}) end); untilTrue(function() return c.page.guide and c.page.guide.title == 'Index nail' end, 5000, 'no fitting tool'); untilTrue(function() return (nailsOn(Sim.players[1].ped)) == 10 end, 5000, 'nothing to fit')
local function index() for _, e in pairs(Sim.ents) do if e.on and e.on.ped == Sim.players[1].ped and e.on.bone == 4170 then return e.on end end end
local was = index().y; c.bot.hold = 10; idle(400); c.bot.hold = nil; check(index().y > was + 0.001, 'raising the nail moves it at once'); c.bot.press[191] = true; untilTrue(function() return not c.C.busy end, 5000, 'tool did not close')
untilTrue(function() return sv.GlobalState.nzNailFit end, 5000, 'fit not saved'); check(sv.GlobalState.nzNailFit.f[2][2] > 6 and Sim.json.decode(Sim.kvp.nailfit).f[2][2] > 6, 'saved for everyone, and for the next restart'); eq(sv.GlobalState.nzNailFit.m[2][2], 6.8, 'the other character model keeps its own'); idle(2500); eq((nailsOn(Sim.players[1].ped)), 0, 'the test set comes off')
sv.commands.nailfit(1, { 'reset' }); idle(100); check(not sv.GlobalState.nzNailFit, '/nailfit reset')
check(Sim.untilTrue(function() return Sim.ents[cl.net] == nil end, 90000, 50), 'client walks out and is removed'); check(c.drawn > 1000, 'nails were drawn')
