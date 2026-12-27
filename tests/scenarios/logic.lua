local sv = Sim.server()
Sim.load(sv, Sim.files.shared)
local L, C = sv.Logic, sv.Config
eq(#L.productList, 25, '25 products'); eq(#C.Dyes, 13, '13 dyes'); eq(#C.Polishes, 12, '12 polishes')
eq(#C.Cuts, 7, '7 cuts'); eq(#C.Shapes, 5, '5 shapes'); eq(#C.Designs, 13, '12 designs plus plain'); eq(#C.Shades, 13, '13 shades')
for _, s in ipairs(C.Shades) do
    local mix, n = L.mix(s.recipe)
    eq(L.gradeDye(s.id, mix, 1), 100, s.name .. ' formula scores 100')
    check(n <= C.Dye.maxMeasures, s.name .. ' fits the bowl')
end
for i, a in ipairs(C.Shades) do for j, b in ipairs(C.Shades) do if j > i then
    local d = L.deltaE(a.rgb, b.rgb)
    if d < 4 then error(('%s and %s look the same (%.1f)'):format(a.name, b.name, d)) end
end end end
for _, c in ipairs(C.Cuts) do eq(L.gradeCut(c.id, c.len), 100, c.name .. ' exact lengths score 100') end
check(L.gradeCut('short_bob', { 60, 60, 60 }) == 0, 'uncut hair scores 0')
for _, sh in ipairs(C.Shapes) do
    local n = {}; for i = 1, 10 do n[i] = { len = 16, angle = sh.angle } end
    eq(L.gradeNails({ shape = sh.id, length = 16, polish = 'mint' }, n, 'mint'), 100, sh.name .. ' exact scores 100')
    eq(L.gradeNails({ shape = sh.id, length = 16, polish = 'mint' }, n, 'navy'), 60, sh.name .. ' wrong shade is x0.6')
end
eq(L.gross(200, 0), 120, 'score 0 pays 60%'); eq(L.gross(200, 100), 200, 'score 100 pays 100%'); eq(L.gross(200, 50), 160, 'score 50 pays 80%')
eq(L.tip(200, 74, 100, 1, 100), 0, 'no tip under 75'); eq(L.tip(200, 100, 100, 1, 100), 70, 'full tip')
eq(L.letter(100), 'A', 'A'); eq(L.letter(75), 'B', 'B'); eq(L.letter(44), 'F', 'F')
local a, b = L.split(101, 35); eq(a + b, 101, 'split never loses money')
check(L.stars(100, 100, 100) == 5 and L.stars(0, 0, 0) == 1, 'stars run 1 to 5')
check(not L.num(0 / 0) and not L.num(1 / 0) and not L.num('5'), 'NaN, infinity and strings are not numbers')
check(L.cleanRequest('nails', { shape = 'round', polish = 'mint', length = 99 }) == nil, 'off-menu length rejected')
