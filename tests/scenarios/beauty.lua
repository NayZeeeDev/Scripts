Sim.custom = true
local sv = boot(); local c = join(sv, 1, 'Ana', true); local v = join(sv, 2, 'Cleo')
Sim.outside = { [2] = true }; idle(2500); local door = next(v.doors or {}); check(door and v.doors[door] == 1, 'shop doors are locked while closed')
openSalon(sv, 1); idle(2500); eq(v.doors[door], 0, 'and open with the salon')
-- a walk-in who wants the glow-up bundle: facial, then lashes
local cl = walkIn(sv, 'facial', { facial = 'glow' })
cl.items[2] = { kind = 'lash', req = { brow = 'arched', addons = {} }, price = 162 }
tp(1, at(sv, 'reception')); eq(#call(1, 'desk:open').queue, 1, 'the desk shows the queue'); assert(Sim.page(1, 'queue:accept', { id = cl.id }).ok, 'accept failed')
local bed = at(sv, 'beds', 1); tp(1, sv.Logic.offset(bed, -0.55, -1.35))
assert(Sim.untilTrue(function() return c.cam end, 60000), 'no treatment camera: ' .. (Sim.errors[1] or ''))
local s = sv.S.sessions[1]
refused(1, 'facial:step', { step = 1, quality = 1 }, 'steaming in no time'); refused(1, 'facial:step', { step = 4, quality = 1 }, 'peeling before the mask'); refused(1, 'svc:finish', nil, 'finishing before it starts')
local function areas() local f, o = c.Lash.frame(cl.net), {}; for i, a in ipairs(c.Facial.AREAS) do o[i] = f.c + f.right * a[1] * 0.00105 + f.up * a[2] * 0.00105 + f.out * 0.01 end return o end
for i = 1, 3 do assert(sweep(c, areas, function() return s.step > i end, 60000, 24), 'facial step ' .. i .. ' did not finish: ' .. (Sim.errors[1] or '')); print('ok  ' .. sv.Config.FacialSteps[i].name) end
idle(300); c.bot.held = true
for k = 0, 130 do local f = c.Lash.frame(cl.net); aim(c, f.c + f.up * (-0.052 + 0.125 * k / 125)); Sim.step(16) end
assert(Sim.untilTrue(function() return s.step == 5 end, 8000), 'mask not peeled: ' .. (Sim.errors[1] or '')); c.bot.held = false; check(s.quality[4] > 0.7, ('a steady pull counts: %.2f'):format(s.quality[4]))
assert(sweep(c, areas, function() return c.last.results end, 60000, 24), 'no facial results: ' .. (Sim.errors[1] or ''))
local r = c.last.results; check(r.score >= 70, 'facial scores ' .. r.score); eq(#r.detail.parts, 5, 'five parts graded'); eq(r.more, true, 'there is more of the bundle to do'); check(sv.S.clients[cl.id] ~= nil, 'she stays for it')
c.last.results = nil; Sim.page(1, 'results:close', { next = true })
assert(Sim.untilTrue(function() return sv.S.sessions[1] and sv.S.sessions[1].kind == 'lash' end, 5000), 'lash service did not start'); s = sv.S.sessions[1]; eq(s.price, 162, 'bundle price is kept')
Sim.untilTrue(function() return not c.cam end, 2000); tp(1, sv.Logic.offset(at(sv, 'beds', s.station), -0.55, -1.35)); assert(Sim.untilTrue(function() return c.cam and c.last.svc.title == 'Map the brows' end, 60000), 'no lash camera: ' .. (Sim.errors[1] or '')); idle(4500)
local pts = sv.Logic.find(sv.Config.Brows, 'arched').points
for i = 1, 6 do local f, p, sd = c.Lash.frame(cl.net), pts[(i - 1) % 3 + 1], i <= 3 and -1 or 1; aim(c, f.c + f.right * sd * p[1] * 0.00105 + f.up * p[2] * 0.00105); c.bot.click = true; idle(200) end
assert(Sim.untilTrue(function() return s.step == 2 end, 8000), 'brows not accepted: ' .. (Sim.errors[1] or '')); check(math.abs(s.brows[5][1] - pts[2][1]) < 0.4, ('brow points land where clicked: %.1f'):format(s.brows[5][1])); idle(2200)
for i = 1, 2 do Sim.untilTrue(function() return math.abs(c.last.svc.sweep or 99) <= 2 end, 5000, 8); c.bot.click = true; idle(300) end
assert(Sim.untilTrue(function() return s.step == 3 end, 8000), 'lift not set: ' .. (Sim.errors[1] or ''))
local function lash() local f, o = c.Lash.frame(cl.net), {}; for e = -1, 1, 2 do for i = 0, 8 do local u = i / 8; o[#o + 1] = f.c + f.right * e * (18 + 26 * u) * 0.00105 + f.up * (9 + 5 * math.sin(u * math.pi)) * 0.00105 end end return o end
sv.Config.RetailSale.npcChance, sv.Config.RetailSale.npcFrom = 1, 0; local sold = bankOf(1)
assert(sweep(c, lash, function() return c.last.results end, 60000, 24), 'no lash results: ' .. (Sim.errors[1] or ''))
r = c.last.results; check(r.score >= 80, 'lash and brow score ' .. r.score); eq(r.more, false, 'bundle done'); check(r.bought and r.bought.price > 0, 'she takes home ' .. (r.bought and r.bought.name or 'nothing')); eq(bankOf(1), sold + r.gross + r.tip + r.bought.price, 'and the salon is paid for it'); sv.Config.RetailSale.npcChance = 0; check(Sim.sql('scalar', 'SELECT esthetics FROM nz_salon_staff') > 40, 'esthetics skill rose'); Sim.page(1, 'results:close', {})
-- bundles, loyalty, gallery and retail with a real player
idle(12000); sv.S.shift.nextAt = math.huge; tp(1, at(sv, 'reception')); tp(2, at(sv, 'reception')); Sim.bank(2, 5000)
refused(2, 'book:create', { bundle = 'glow_up', items = { facial = { facial = 'glow' } } }, 'half a bundle'); refused(2, 'book:create', { bundle = 'vip', items = {} }, 'a made-up bundle')
Sim.sql('query', "INSERT INTO nz_salon_loyalty (identifier, visits) VALUES ('license:2', 3)")
local b = Sim.page(2, 'book:create', { bundle = 'new_look', items = { cut = { cut = 'short_bob', addons = { 'finish' } }, dye = { shade = 'jet' } } }); eq(b.res.price, 234 + 306, 'bundle takes 10% off each part'); eq(bankOf(2), 5000 - 540, 'held up front')
assert(Sim.page(1, 'book:accept', { id = 2 }).ok); s = sv.S.sessions[1]; assert(Sim.untilTrue(function() return v.last.photo end, 9000), 'no before photo'); eq(v.last.photo.slot, 'before', 'before photo is taken')
tp(1, at(sv, 'chairs', 1)); for i = 1, 3 do assert(call(1, 'hair:snip', { s = i, len = 12 })) end; idle(5000)
local fin = assert(call(1, 'svc:finish')); eq(fin.score, 100, 'clean bob'); eq(fin.gross, 198, 'the finish was asked for but not done, so it is not charged'); eq(bankOf(2), 5000 - 540 + 36, 'and is returned'); eq(fin.more, true, 'colour still to do')
assert(call(2, 'book:cancel')); eq(bankOf(2), 5000 - 198, 'cancelling the rest returns the rest'); check(not sv.S.bookings[2], 'booking closed'); idle(500)
if c.Svc.active then c.Svc.active.stopped = true; idle(1500) end
eq(sv.S.visits('license:2'), 3, 'an unfinished bundle earns no stamp')
local function quickCut() tp(1, at(sv, 'reception')); tp(2, at(sv, 'reception')); local x, e = call(2, 'book:create', { kind = 'cut', req = { cut = 'short_bob' } }); assert(x, e); assert(call(1, 'book:accept', { id = 2 })); tp(1, at(sv, 'chairs', sv.S.sessions[1].station)); for i = 1, 3 do call(1, 'hair:snip', { s = i, len = 12 }) end; idle(5000); assert(call(1, 'svc:finish')); return x end
eq(quickCut().price, 220, '4th visit at full price'); idle(10000); local fifth = quickCut(); eq(fifth.price, 176, '5th visit is 20% off'); eq(fifth.loyal, true, 'and says so'); eq(sv.S.visits('license:2'), 5, 'five stamps')
local pic = 'data:image/jpeg;base64,' .. ('QUJD'):rep(500)
tp(2, at(sv, 'reception')); refused(2, 'booth:save', { after = pic }, 'sharing from across the room'); Sim.untilTrue(function() return not v.C.busy end, 100); Sim.page(2, 'results:close', {}); idle(300)
tp(2, at(sv, 'booth')); press(2, 'Take your reveal photo'); assert(Sim.untilTrue(function() return v.last.reveal end, 20000), 'no reveal: ' .. (Sim.errors[1] or '')); eq(v.last.reveal.req.cut, 'short_bob', 'the reveal knows the look')
refused(2, 'booth:save', { after = 'data:text/html;base64,AAAA' }, 'something that is not a photo'); assert(call(2, 'booth:save', { before = pic, after = pic })); refused(2, 'booth:save', { after = pic }, 'sharing the same visit twice'); Sim.page(2, 'booth:close')
tp(1, at(sv, 'reception')); local g = assert(call(1, 'gallery:list', { page = 0 })); eq(#g.cards, 1, 'it is in the lookbook'); eq(g.cards[1].req.cut, 'short_bob', 'with a look to book'); eq(g.cards[1].before, pic, 'and both photos'); local w = join(sv, 3, 'Mo'); tp(3, at(sv, 'reception')); refused(3, 'gallery:remove', { id = g.cards[1].id }, "removing someone else's photo"); tp(2, at(sv, 'reception')); assert(call(2, 'gallery:remove', { id = g.cards[1].id })); eq(Sim.sql('scalar', 'SELECT COUNT(*) FROM nz_salon_gallery'), 0, 'you can take your own down')
local had, left = bankOf(2), sv.S.stock.retail_shampoo.uses; tp(2, at(sv, 'retail')); local buy = Sim.page(2, 'retail:buy', { product = 'retail_shampoo' }); check(buy.err and bankOf(2) == had and sv.S.stock.retail_shampoo.uses == left, 'no inventory to put it in: not charged, still on the shelf')
sv.Bridge.giveItem = function(_, item) Sim.given = item; return true end; buy = Sim.page(2, 'retail:buy', { product = 'retail_shampoo' }); eq(buy.price, 38, 'shampoo costs $38'); eq(Sim.given, 'salon_shampoo', 'and is handed over'); eq(bankOf(2), had - 38, 'charged once'); eq(sv.S.stock.retail_shampoo.uses, left - 1, 'one off the shelf')
refused(2, 'retail:buy', { product = 'dye_black' }, 'buying salon dye')
