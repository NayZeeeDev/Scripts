Sim.custom = true
local sv = boot(); local c = join(sv, 1, 'Ana', true)
for name, p in pairs(sv.Config.Props) do
    for level = 0, p.levels or 0 do for colour = 0, (p.colours or 1) - 1 do
        local _, custom = c.Props.resolve(name, p.levels and level, colour)
        if not custom then error(('CHECK FAILED: no compiled model for %s level %d colour %d'):format(name, level, colour)) end
    end end
end
print('ok  every prop, level and colour has a compiled model')
openSalon(sv, 1)
local cl = walkIn(sv, 'cut', { cut = 'sienna', addons = { 'finish' } })
tp(1, at(sv, 'waiting', cl.seat))
assert(Sim.page(1, 'consult:accept', { id = cl.id }).ok, 'accept failed')
local chair = at(sv, 'chairs', 1); tp(1, sv.Logic.offset(chair, 0, -0.85))
assert(Sim.untilTrue(function() return c.cam end, 30000), 'no camera: ' .. (Sim.errors[1] or ''))
local s = sv.S.sessions[1]
refused(1, 'svc:finish', nil, 'finishing at once')
refused(1, 'hair:snip', { s = 9, len = 10 }, 'a fourth section'); refused(1, 'hair:snip', { s = 1, len = 0 / 0 }, 'a NaN length')
local m = sv.Config.Hair.metresPerCm
local mid = { -0.065, 0, 0.065 }
local function snip(sec, cm)
    local f = c.Hair.frame(cl.net)
    aim(c, f.top + f.back * 0.04 + f.right * mid[sec] - Sim.vec(0, 0, cm * m)); c.bot.click = true
    Sim.untilTrue(function() return not c.bot.click end, 500); for _ = 1, 12 do Sim.step(16) end
end
snip(1, 45); check(math.abs(s.hair[1] - 45) < 0.3, ('blade height sets the length: %.1f'):format(s.hair[1]))
eq(s.hair[2], cl.hair[2], 'the other sections are untouched')
snip(1, 34); snip(2, 30); snip(3, 26)
snip(1, 50); check(math.abs(s.hair[1] - 34) < 0.3, 'a cut cannot be undone')
check(#sv.S.piles >= 3, #sv.S.piles .. ' piles of hair fell'); check(sv.S.cleanliness() < 100, 'cleanliness dropped to ' .. sv.S.cleanliness())
local tint = sv.S.piles[1].c; eq(tint[1], cl.look.rgb[1], 'piles match the hair colour')
Sim.untilTrue(function() return false end, 4000); c.bot.press[191] = true
finishPass(1, 'silk')
local L, m2 = sv.Logic.find(sv.Config.Cuts, 'sienna').len, sv.Config.Hair.metresPerCm
local function grid() local f, o = c.Hair.frame(cl.net), {}; for col = 1, 3 do for row = 0, 4 do o[#o + 1] = f.top + f.back * 0.04 + f.right * mid[col] - Sim.vec(0, 0, (row + 0.5) * 34 * m2 / 5) end end return o end
Sim.untilTrue(function() return c.last.svc.title == 'Silk press' end, 5000)
sweep(c, grid, function() return c.last.results end, 60000, 40)
assert(Sim.untilTrue(function() return c.last.results end, 20000), 'no results: ' .. (Sim.errors[1] or ''))
check(c.last.results.score >= 98, 'score ' .. c.last.results.score); eq(c.last.results.gross, sv.Logic.gross(285, c.last.results.score), 'the asked-for finish is paid'); eq(#c.last.results.detail.sections, 3, 'three sections graded'); eq(c.last.results.finish, 'silk', 'silk press recorded')
Sim.untilTrue(function() return false end, 300); eq(Sim.ents[cl.net].comp[2], sv.Logic.find(sv.Config.Cuts, 'sienna')[cl.look.g], 'finished style is on the client')
Sim.page(1, 'results:close')

-- vacuum
local dock = at(sv, 'dock'); tp(1, dock); press(1, 'Pick up the vacuum')
assert(Sim.untilTrue(function() return sv.S.vac.holder == 1 end, 5000), 'vacuum not taken')
sv.S.piles[1].k = 'f'; sv.S.piles[2].k = 's'; sv.GlobalState.nzPiles = sv.S.piles
local seat, floor = sv.S.piles[2], sv.S.piles[1]
refused(1, 'vac:clean', { id = floor.id }, 'vacuuming from across the room')
tp(1, seat); refused(1, 'vac:clean', { id = seat.id }, 'the seat with the floor head on')
c.bot.held = true
local function left(k) local n = 0; for _, p in ipairs(sv.S.piles) do if p.k == k then n = n + 1 end end; return n end
assert(Sim.untilTrue(function() for _, p in ipairs(sv.S.piles) do if p.k == 'f' then tp(1, p) return false end end return true end, 30000), 'floor not cleaned')
check(left('f') == 0 and left('s') > 0, 'floor is clean, seat is not')
tp(1, chair); press(1, 'Take off the extension', 'alt'); assert(Sim.untilTrue(function() return sv.S.vac.mode == 'hand' end, 5000), 'no handheld mode')
tp(1, dock); refused(1, 'vac:dock', nil, 'docking without the extension')
tp(1, chair); assert(Sim.untilTrue(function() return #sv.S.piles == 0 end, 20000), 'seat not cleaned'); eq(sv.S.cleanliness(), 100, 'back to 100%'); c.bot.held = false
press(1, 'Attach the extension', 'alt'); assert(Sim.untilTrue(function() return sv.S.vac.mode == 'floor' end, 5000), 'extension not attached')
tp(1, dock); press(1, 'Put the vacuum on charge'); check(Sim.untilTrue(function() return not sv.S.vac.holder end, 5000), 'vacuum is back on its dock')
