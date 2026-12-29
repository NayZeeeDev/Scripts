local sv = Sim.server(); Sim.load(sv, Sim.files.shared); local L, C = sv.Logic, sv.Config
eq(#L.productList, 25, '25 products'); eq(#C.Dyes, 13, '13 dyes'); eq(#C.Polishes, 12, '12 polishes'); eq(#C.Cuts, 7, '7 cuts'); eq(#C.Shapes, 5, '5 shapes'); eq(#C.Designs, 12, '12 designs')
-- every colour can be matched on every natural hair colour, and dark hair needs more Lightener
for _, d in ipairs(C.Dyes) do
    local worst = 0
    for _, hair in ipairs(C.Hair.natural) do
        local need
        for lift = 0, 3 do
            local mix = { lightener = lift, [d.id] = d.id == 'lightener' and lift or 2 }
            if not need and L.colourScore(d.rgb, L.develop(mix, hair)) >= C.Dye.matched then need = lift end
        end
        if not need then error(('CHECK FAILED: %s cannot be matched on hair %s'):format(d.name, table.concat(hair, ','))) end
        worst = math.max(worst, need)
    end
    assert(worst + (d.id == 'lightener' and 0 or 2) <= C.Dye.maxMeasures, d.name .. ' does not fit the bowl')
    print(('ok  %s matches on all six hair colours, up to %d Lightener'):format(d.name, worst))
end
eq(L.colourScore(C.Dyes[1].rgb, L.develop({ black = 2 }, C.Hair.natural[1])), 100, 'black needs no Lightener')
check(L.colourScore(C.Dyes[3].rgb, L.develop({ copper = 2 }, C.Hair.natural[1])) < 60, 'copper straight onto dark hair does not show')
check(L.colourScore(C.Dyes[13].rgb, L.develop({ teal = 1, lightener = 3 }, C.Hair.natural[1])) < 90, 'one measure is too thin to cover')
for _, c in ipairs(C.Cuts) do eq(L.gradeCut(c.id, c.len), 100, c.name .. ' exact lengths score 100') end
local _, g = L.gradeCut('sienna', { 42, 45, 60 }); eq(g.sections[1], 100, 'on length is 100'); check(g.sections[2] <= 50 and L.letter(g.sections[2]) == 'F', 'too short is an F'); check(g.sections[3] > 50 and g.sections[3] < 90, 'left long loses a little: ' .. g.sections[3])
local rem = L.remaining('short_bob', { 60, 36, 12 }, { 60, 60, 60 }); eq(rem[1], 100, 'uncut is 100% left'); eq(rem[2], 50, 'halfway is 50%'); eq(rem[3], 0, 'at length is 0')
for _, sh in ipairs(C.Shapes) do for k = 1, 3 do
    local n = {}; for i = 1, 10 do n[i] = { len = C.Nails.lengths[k], shape = sh.id } end
    assert(L.gradeNails({ shape = sh.id, length = k, polish = 'mint' }, n, 'mint') == 100); assert(L.gradeNails({ shape = sh.id, length = k, polish = 'mint' }, n, 'plum') == 60)
end end
print('ok  every shape and length scores 100, and 60 in the wrong shade')
eq(L.gross(200, 0), 120, 'score 0 pays 60%'); eq(L.gross(200, 100), 200, 'score 100 pays 100%'); eq(L.gross(200, 50), 160, 'score 50 pays 80%')
eq(L.tip(200, 69, 100, 1, 100), 0, 'no tip under a C'); eq(L.tip(200, 100, 100, 1, 100), 70, 'full tip'); eq(L.letter(90), 'A', 'A from 90'); eq(L.letter(59), 'F', 'F under 60')
local a, b = L.split(101, 35); eq(a + b, 101, 'a split never loses money')
check(L.stars(100, 100, 100) == 5 and L.stars(0, 0, 0) == 1, 'stars run 1 to 5'); check(not L.num(0 / 0) and not L.num(1 / 0) and not L.num('5'), 'NaN, infinity and strings are not numbers')
check(not L.cleanRequest('nails', { shape = 'round', polish = 'mint', length = 9 }) and not L.cleanRequest('cut', { cut = 'mullet' }) and not L.cleanRequest('free', {}), 'off-menu requests are rejected')
for id, s in pairs(C.Salons) do if s.layout then check(L.placed(s.layout), id .. ' has every station'); eq(#s.layout.slots.dye, 13, '13 dye slots'); eq(#s.layout.slots.polish, 12, '12 polish slots') end end
local ok, missing = L.placed({ door = {} }); check(not ok and missing == 'entrance', 'an unplaced salon says what is missing')
