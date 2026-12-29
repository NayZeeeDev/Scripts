-- Two salons at once: nothing one does may touch the other.
local FAR = 500
Sim.tweak = function(env)
    local function shift(v) if type(v) ~= 'table' then return v end local o = {}; for k, x in pairs(v) do o[k] = k == 'x' and type(x) == 'number' and x + FAR or shift(x) end return o end
    env.Config.Salons.hills = { label = 'Hills', blip = false, layout = shift(env.Config.Salons.davis.layout) }
    env.Config.Salons.pier = { label = 'Pier', blip = false }   -- not placed yet
end
Sim.resources = { 'oxmysql', 'ccnailstu1.1', 'nz-salon-map' }; local sv, one = boot(); check(Sim.log:find('"ccnailstu1.1" puts a second building', 1, true), 'a second copy of the building is reported'); check(Sim.log:find('"nz-salon-map" puts', 1, true) and not Sim.log:find('"oxmysql" puts', 1, true), 'so is this resource under its old name, and nothing else'); local two, pier = sv.S.salons.hills, sv.S.salons.pier; check(one.live and two.live and not pier.live, 'two salons are ready, the unplaced one is not')
local a = join(one, 1, 'Ana', true); local b = join(two, 2, 'Bo'); eq(a.C.id, 'davis', 'Ana is at the first'); eq(b.C.id, 'hills', 'Bo is at the second')
openSalon(sv, one, 1); eq(two.shift, nil, 'opening one leaves the other closed'); eq(sv.GlobalState['nzShift:hills'].open, false, 'and its sign'); refused(2, 'shift:toggle', nil, 'opening a salon you do not work at')
openSalon(sv, two, 2); idle(2500); eq(a.page.screen, 'shift', 'both have a shift bar'); eq(b.page.screen, 'shift', 'of their own'); check(two.owner == 'license:2' and one.owner == 'license:1', 'separate owners')
one.stock.dye_black.uses = 2; sv.S.pushStock(one); idle(100); eq(two.stock.dye_black.uses, 5, 'separate stock'); eq(a.C.stock.dye_black[1], 2, 'Ana sees hers'); eq(b.C.stock.dye_black[1], 5, 'Bo sees his')
local c1, c2 = walkIn(sv, one, 'cut', { cut = 'short_bob' }), walkIn(sv, two, 'cut', { cut = 'metsi' }); eq(#b.C.clients, 1, 'separate waiting areas'); tp(2, at(two, 'waiting', c2.seat)); refused(2, 'client:accept', { id = c1.id }, "taking the other salon's client")
assert(call(2, 'client:accept', { id = c2.id })); tp(2, at(two, 'chairs', 1)); for i, l in ipairs({ 46, 50, 46 }) do assert(call(2, 'hair:snip', { s = i, len = l })) end; idle(5000); local r = assert(call(2, 'svc:finish')); eq(r.score, 100, 'a haircut at the second salon')
eq(two.shift.served, 1, 'counts there'); eq(one.shift.served, 0, 'and only there'); check(#two.piles > 0 and #one.piles == 0, 'and only its floor is dirty'); eq(count("nzsalon_ledger WHERE salon = 'davis'"), 0, 'separate books'); if b.Svc.active then b.Svc.active.stopped = true end
-- walking from one to the other
tp(1, at(two, 'reception')); untilTrue(function() return a.C.id == 'hills' end, 5000, 'did not switch'); idle(300); check(#a.C.piles == #two.piles and a.C.stock.dye_black[1] == 5, 'walking over shows the other salon'); refused(1, 'staff:clock', nil, "clocking in where you don't work"); eq(call(1, 'desk:open').owner, false, 'owning one salon does not open the books of another'); refused(1, 'owner:report', nil, "reading another owner's books")
idle(300); check(a.page.screen ~= 'shift', 'the shift bar stays with the salon you work at')
-- placing the third in game
tp(1, at(one, 'reception')); untilTrue(function() return a.C.id == 'davis' end, 5000, 'back'); refused(2, 'setup:save', { salon = 'pier', key = 'bin', value = { x = 1, y = 1, z = 1, w = 0 } }, 'a player placing stations'); refused(1, 'setup:save', { salon = 'pier', key = 'bin', value = { x = 1, y = 0 / 0, z = 1, w = 0 } }, 'a broken position'); refused(1, 'setup:save', { salon = 'davis', key = 'bin', value = { x = 1, y = 1, z = 1, w = 0 } }, 'moving stations while open')
for _, st in ipairs(sv.Logic.stations) do local p = { x = 5000, y = 0, z = 30, w = 0 }; r = assert(call(1, 'setup:save', { salon = 'pier', key = st.key, value = st.many and { p } or p })) end
eq(r.live, true, 'the last station opens the salon'); untilTrue(function() return a.C.layouts.pier end, 3000, 'clients not told'); print('ok  clients learn about it at once'); eq(Sim.json.decode(Sim.sql('scalar', "SELECT layout FROM nzsalon_salons WHERE id = 'pier'")).bin.x, 5000, 'and it is saved')
sv.commands.salonexport(1, { 'pier' }); idle(500); check(Sim.log:find('Config.Salons.pier.layout = {', 1, true), 'layout exports for the config'); Sim.spawn(function() sv.commands.salonreset(1, { 'pier' }) end); idle(300); check(not pier.live, '/salonreset takes it back')
sv.commands.salonsetup(1, { 'pier' }); idle(300); check(a.page.guide and a.page.guide.title == 'Station 1 of 20', 'setup guides you through 20 stations'); a.bot.press[194] = true; idle(300); check(not a.page.guide, 'and can be left')
