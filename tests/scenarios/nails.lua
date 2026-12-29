Sim.custom = true
local sv = boot(); local c = join(sv, 1, 'Ana', true)
openSalon(sv, 1)
local cl = walkIn(sv, 'nails', { shape = 'almond', polish = 'coral', length = 16, addons = { 'oil' } })
local f = c.Nails.frames(cl.net)
for i = 1, 10 do if i ~= 1 and i ~= 6 then check(f[i].nor.z > 0.9, 'nail ' .. i .. ' faces up when the palm is down') else check(f[i].nor.z > 0.4, 'thumb nail ' .. i .. ' faces up and out') end end
local across = f[8].p - f[3].p; local function side(n) return n.x * across.x + n.y * across.y end
check(side(f[1].nor) * side(f[6].nor) < 0, 'thumb nails mirror each other')
tp(1, at(sv, 'waiting', cl.seat)); press(1, 'See what they want')
assert(Sim.untilTrue(function() return c.last.consult end, 5000), 'no consult panel'); eq(c.last.consult.items[1].req.length, 16, 'consult shows the target length')
local before = bankOf(1)
assert(Sim.page(1, 'consult:accept', { id = cl.id }).ok, 'accept failed')
refused(1, 'nails:step', { step = 3 }, 'skipping to step 3')
refused(1, 'nails:step', { step = 1 }, 'finishing step 1 instantly')
refused(1, 'svc:finish', nil, 'finishing before filing')
local desk = at(sv, 'desks', 1)
tp(1, sv.Logic.offset(desk, 0, -0.9))
local function step(n) return Sim.untilTrue(function() return sv.S.sessions[1] and sv.S.sessions[1].step == n end, 60000) end
local s = sv.S.sessions[1]
local function frames() return c.Nails.frames(cl.net) end
local running = true
local mode
Sim.spawn(function()   -- the bot
    while running do
        if c.cam and mode then mode(frames()) end
        Sim.wait(0)
    end
end)
local cur = 1
local function sweep(field) return function(fr) c.bot.held = true; aim(c, fr[cur].p + fr[cur].dir * 0.007) end end
local function holdAll(n)
    mode = sweep(); 
    for i = 1, 10 do cur = i; Sim.untilTrue(function() return sv.S.sessions[1].step ~= n end, 1300) end
    c.bot.held = false
    assert(step(n + 1), 'step ' .. n .. ' did not finish: ' .. (Sim.errors[1] or ''))
    print('ok  step ' .. n)
end
Sim.untilTrue(function() return c.cam end, 20000); holdAll(1); holdAll(2)
mode = nil
for i = 1, 10 do
    local fr = frames()
    local mid = Sim.vec(0, 0, 0); for k = 1, 10 do mid = mid + fr[k].p end
    local p = c.Logic.offset({ x = mid.x / 10, y = mid.y / 10, z = mid.z / 10, w = desk.w }, 0.30, -0.08, -0.02)
    check(aim(c, Sim.vec(p.x, p.y, p.z)), 'tip tray is on screen'); c.bot.click = true; Sim.untilTrue(function() return not c.bot.click end, 500)
    aim(c, fr[i].p + fr[i].dir * 0.007); c.bot.click = true; Sim.untilTrue(function() return not c.bot.click end, 500)
end
assert(step(4), 'tips did not go on: ' .. (Sim.errors[1] or '')); print('ok  step 3')
c.bot.x, c.bot.y, c.bot.held = 0.5, 0.1, true
for i = 1, 40 do c.bot.y = 0.1 + i * 0.012; Sim.step(16) end
assert(step(5), 'lamp did not cure'); print('ok  step 4'); c.bot.held = false
for i = 1, 10 do
    local fr = frames(); aim(c, fr[i].p + fr[i].dir * 0.016); c.bot.click = true
    assert(Sim.untilTrue(function() return s.nails[i].cut end, 3000), 'nail ' .. i .. ' not cut')
    check(math.abs(s.nails[i].len - 16) < 0.6, ('nail %d cut where clicked: %.1f mm'):format(i, s.nails[i].len))
end
refused(1, 'nails:cut', { i = 1, len = 9 }, 'cutting the same tip twice')
assert(step(6), 'step 5 did not close'); print('ok  step 5')
tp(1, at(sv, 'waiting', 1)); refused(1, 'nails:grab', { polish = 'coral' }, 'taking polish from across the room')
tp(1, at(sv, 'polishWall')); press(1, 'Pick a polish')
Sim.untilTrue(function() return c.last.polishPick end, 3000)
sv.S.stock.polish_coral.uses = 1
assert(Sim.page(1, 'polish:take', { id = 'coral' }).ok, 'could not take the polish')
check(sv.S.stock.polish_coral.uses == 0 and not sv.S.stock.polish_coral.present, 'empty polish leaves the wall')
local e = Sim.page(1, 'stock:emergency', { product = 'polish_coral' }); eq(e.price, 50, 'emergency bottle costs double'); eq(sv.S.stock.polish_coral.uses, 5, 'and is full')
tp(1, sv.Logic.offset(desk, 0, -0.9))
assert(step(7), 'did not get back to the table: ' .. (Sim.errors[1] or '')); print('ok  step 6')
c.cam = nil; Sim.untilTrue(function() return c.cam end, 3000); holdAll(7)
c.bot.wheel = 12   -- 36 degrees: almond
for _ = 1, 30 do Sim.step(16) end
mode = sweep()
for i = 1, 10 do cur = i; Sim.untilTrue(function() return s.nails[i].angle end, 3000) end
assert(Sim.untilTrue(function() return c.last.svc and c.last.svc.title == 'Cuticle oil' end, 20000), 'no oil step: ' .. (Sim.errors[1] or ''))
for i = 1, 10 do cur = i; Sim.untilTrue(function() return c.last.results end, 800) end
assert(Sim.untilTrue(function() return c.last.results end, 20000), 'no results: ' .. (Sim.errors[1] or '')); running = false
local r = c.last.results
check(r.score >= 95, 'careful work scores ' .. r.score); eq(#r.detail.nails, 10, 'ten nails graded'); check(r.tip > 0, 'tip of $' .. r.tip)
eq(bankOf(1), before - 50 + r.gross + r.tip + (r.bought and r.bought.price or 0), 'owner keeps the full price and tip, in the bank')
eq(r.gross, sv.Logic.gross(195, r.score), 'pay follows the grade')
eq(sv.S.shift.served, 1, 'one served'); eq(Sim.sql('scalar', 'SELECT COUNT(*) FROM nz_salon_log WHERE kind = "nails"'), 1, 'logged')
check(Sim.sql('scalar', 'SELECT manicure FROM nz_salon_staff') > 30, 'manicure skill rose')
refused(1, 'svc:finish', nil, 'being paid twice')
check(Sim.untilTrue(function() return Sim.ents[cl.net] == nil end, 90000, 50), 'client walks out and is removed')
check(c.drawn > 1000, 'nails were drawn')
