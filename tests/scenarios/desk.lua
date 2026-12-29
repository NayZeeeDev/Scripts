-- What the new reception, consultation and results screens rely on.
local sv = boot(); local c = join(sv, 1, 'Ana', true); local v = join(sv, 2, 'Cleo')
openSalon(sv, 1); idle(2500)
-- declining is a polite no
local cl, rating = walkIn(sv, 'cut', { cut = 'daphne' }), sv.S.rating()
refused(2, 'client:decline', { id = cl.id }, 'a customer turning clients away')
eq(Sim.page(1, 'consult:decline', { id = cl.id }).ok, true, 'decline from the consultation'); check(Sim.untilTrue(function() return not sv.S.clients[cl.id] end, 20000), 'they leave'); eq(sv.S.rating(), rating, 'and the rating is untouched')
refused(1, 'client:decline', { id = cl.id }, 'declining twice')
-- a visit put together by the customer
tp(1, at(sv, 'reception')); tp(2, at(sv, 'reception')); Sim.bank(2, 5000)
refused(2, 'book:create', { items = { cut = { cut = 'short_bob' } } }, 'a visit with one service'); refused(2, 'book:create', { items = { cut = { cut = 'short_bob' }, nails = { shape = 'hexagon' } } }, 'a visit with something not on the menu')
local nails, lash = { shape = 'round', polish = 'coral', length = 16 }, { brow = 'arched' }
local b = Sim.page(2, 'book:create', { items = { nails = nails, lash = lash, cut = { cut = 'short_bob', addons = { 'finish' } } } }); local P = sv.Logic
local full = P.price('cut', { cut = 'short_bob', addons = { 'finish' } }) + P.price('nails', { shape = 'round', polish = 'coral', length = 16, addons = {} }) + P.price('lash', { brow = 'arched', addons = {} })
check(math.abs(b.res.price - full * 0.9) <= 2, 'your own visit is 10% off: $' .. b.res.price); eq(sv.S.bookings[2].bundle, 'Your visit', 'under its own name'); eq(#sv.S.bookings[2].items, 3, 'three services'); assert(call(2, 'book:cancel')); eq(bankOf(2), 5000, 'refunded')
b = Sim.page(2, 'book:create', { items = { cut = { cut = 'short_bob' }, dye = { shade = 'jet' }, nails = nails, facial = { facial = 'glow' } } }); eq(sv.S.bookings[2].bundle, 'The full day', 'a visit that matches a bundle becomes that bundle')
local want = 0; for k, q in pairs({ cut = { cut = 'short_bob', addons = {} }, dye = { shade = 'jet', addons = {} }, nails = { shape = 'round', polish = 'coral', length = 16, addons = {} }, facial = { facial = 'glow', addons = {} } }) do want = want + P.round(P.price(k, q) * 0.85) end
eq(b.res.price, want, 'at its better price'); assert(call(2, 'book:cancel'))
-- rescue bottles: only while someone is working, for anyone on shift
sv.S.stock.dye_gold.uses = 0; refused(1, 'stock:emergency', { product = 'dye_gold' }, 'an emergency with nobody in the chair')
local d = call(1, 'desk:open'); eq(d.serving, false, 'the desk knows nobody is being served'); eq(d.deliveries.boxes, 0, 'no boxes outside'); check(d.team[1].xp.cutting >= 0 and d.team[1].xp.cutting <= 1, 'skill progress is a fraction')
eq(call(2, 'desk:open').deliveries, nil, 'customers do not see deliveries')
assert(call(2, 'book:create', { kind = 'cut', req = { cut = 'short_bob' } })); assert(Sim.page(1, 'book:accept', { id = 2 }).ok); eq(call(1, 'desk:open').serving, true, 'and when someone is')
Sim.bank(1, 1000); eq(assert(call(1, 'stock:emergency', { product = 'dye_gold' })).price, 90, 'then a rescue bottle costs double'); eq(sv.S.stock.dye_gold.uses, 5, 'and is on the shelf')
-- results carry what the footer shows
tp(1, at(sv, 'chairs', sv.S.sessions[1].station)); for i = 1, 3 do assert(call(1, 'hair:snip', { s = i, len = 12 })) end; idle(5000)
local r = assert(call(1, 'svc:finish')); eq(r.full, 220, 'full price'); eq(#r.rating, 2, 'rating before and after'); eq(r.rating[2], sv.S.rating(), 'after is the live rating'); eq(r.visits, 1, "the customer's stamps"); eq(r.every, 5, 'out of five')
if c.Svc.active then c.Svc.active.stopped = true end; idle(1500)
check(v.last.results and v.last.results.customer, 'the customer sees their own results'); Sim.page(2, 'results:booth', {}); idle(300); eq(v.C.busy, false, 'the booth button gives control back')
-- deliveries show up live
tp(1, at(sv, 'reception')); Sim.bank(1, 5000); assert(call(1, 'stock:order', { items = { dye_gold = 2, polish_coral = 3 } })); d = call(1, 'desk:open').deliveries; eq(d.road + d.kerb, 5, 'five products on their way')
check(Sim.untilTrue(function() return #sv.S.boxes == 1 end, 200000), 'box arrives'); d = call(1, 'desk:open').deliveries; eq(d.kerb, 5, 'five on the kerb'); eq(d.boxes, 1, 'in one box'); eq(d.road, 0, 'none on the road')
-- money made while away
Sim.sql('query', "INSERT INTO nz_salon_pending (identifier, amount) VALUES ('license:1', 640) ON DUPLICATE KEY UPDATE amount = 640"); assert(call(1, 'sync')); idle(200)
local away = call(1, 'owner:report').away; eq(away.amount, 640, 'the report shows what was paid while away'); check(#away.at > 5, 'and when')
