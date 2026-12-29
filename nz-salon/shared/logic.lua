-- Pure functions shared by client and server. No natives in here.
Logic = {}

function Logic.clamp(v, lo, hi) if v < lo then return lo elseif v > hi then return hi end return v end
function Logic.round(v) return math.floor(v + 0.5) end
function Logic.lerp(a, b, t) return a + (b - a) * t end

--- True for a real, finite number. Everything a client sends goes through this.
function Logic.num(v) return type(v) == 'number' and v == v and v > -1e9 and v < 1e9 end
function Logic.int(v, lo, hi) return Logic.num(v) and v % 1 == 0 and v >= lo and v <= hi end

function Logic.find(list, id)
    for i, v in ipairs(list) do if v.id == id then return v, i end end
end

function Logic.dist(a, b)
    local x, y, z = a.x - b.x, a.y - b.y, a.z - b.z
    return math.sqrt(x * x + y * y + z * z)
end

--- Offset a layout point: right, forward and up relative to its heading.
function Logic.offset(p, right, fwd, up)
    local h = math.rad(p.w or 0.0)
    local s, c = math.sin(h), math.cos(h)
    return { x = p.x + right * c - fwd * s, y = p.y + right * s + fwd * c, z = p.z + (up or 0.0), w = p.w or 0.0 }
end

-- Products -----------------------------------------------------------------
Logic.products, Logic.productList = {}, {}
for i, d in ipairs(Config.Dyes) do
    local p = { id = 'dye_' .. d.id, ref = d.id, kind = 'dye', name = d.name, rgb = d.rgb, slot = i, price = Config.Stock.dyePrice }
    Logic.products[p.id] = p; Logic.productList[#Logic.productList + 1] = p
end
for i, d in ipairs(Config.Polishes) do
    local p = { id = 'polish_' .. d.id, ref = d.id, kind = 'polish', name = d.name, rgb = d.rgb, slot = i, price = Config.Stock.polishPrice }
    Logic.products[p.id] = p; Logic.productList[#Logic.productList + 1] = p
end

for i, d in ipairs(Config.Retail) do
    local p = { id = 'retail_' .. d.id, ref = d.id, kind = 'retail', name = d.name, rgb = d.rgb, slot = i, price = d.cost, sell = d.price, item = d.item, prop = d.prop }
    Logic.products[p.id] = p; Logic.productList[#Logic.productList + 1] = p
end

-- Colour -------------------------------------------------------------------

--- Blend pigments like dye rather than like light: a weighted geometric mean,
--- so dark pigments dominate the way they do in a bowl.
function Logic.mix(recipe)
    local r, g, b, total, count = 0.0, 0.0, 0.0, 0.0, 0
    for _, d in ipairs(Config.Dyes) do
        local n = recipe[d.id]
        if n and n > 0 then
            local w = n * d.strength
            r = r + w * math.log(d.rgb[1]); g = g + w * math.log(d.rgb[2]); b = b + w * math.log(d.rgb[3])
            total = total + w; count = count + n
        end
    end
    if total == 0 then return nil, 0 end
    return { Logic.round(math.exp(r / total)), Logic.round(math.exp(g / total)), Logic.round(math.exp(b / total)) }, count
end

local function lab(c)
    local function lin(v) v = v / 255; return v > 0.04045 and ((v + 0.055) / 1.055) ^ 2.4 or v / 12.92 end
    local r, g, b = lin(c[1]), lin(c[2]), lin(c[3])
    local function f(t) return t > 0.008856 and t ^ (1 / 3) or 7.787 * t + 16 / 116 end
    local x = f((0.4124 * r + 0.3576 * g + 0.1805 * b) / 0.95047)
    local y = f(0.2126 * r + 0.7152 * g + 0.0722 * b)
    local z = f((0.0193 * r + 0.1192 * g + 0.9505 * b) / 1.08883)
    return 116 * y - 16, 500 * (x - y), 200 * (y - z)
end

--- CIE76 difference: 0 is identical, about 2 is the smallest visible step.
function Logic.deltaE(a, b)
    local l1, a1, b1 = lab(a)
    local l2, a2, b2 = lab(b)
    return math.sqrt((l1 - l2) ^ 2 + (a1 - a2) ^ 2 + (b1 - b2) ^ 2)
end

function Logic.colourScore(target, mix)
    local over = math.max(0, Logic.deltaE(target, mix) - Config.Dye.forgiving)
    return Logic.round(Logic.clamp(100 - over * Config.Dye.pointsPerDelta, 0, 100))
end

for _, s in ipairs(Config.Shades) do s.rgb = Logic.mix(s.recipe) end

-- Grading ------------------------------------------------------------------
function Logic.letter(score)
    for _, g in ipairs(Config.Grades) do if score >= g[2] then return g[1] end end
    return 'F'
end

local function falloff(off, tolerance, perUnit)
    return Logic.round(Logic.clamp(100 - math.max(0, off - tolerance) * perUnit, 0, 100))
end

--- nails: ten { len = mm, angle = degrees }, 1-5 left thumb to little, 6-10 right.
function Logic.gradeNails(req, nails, polish)
    local shape = Logic.find(Config.Shapes, req.shape)
    local N, sum, out = Config.Nails, 0, {}
    for i = 1, 10 do
        local n = nails[i]
        local l = falloff(math.abs(n.len - req.length), N.lengthTolerance, N.pointsPerMm)
        local a = n.angle and falloff(math.abs(n.angle - shape.angle), N.angleTolerance, N.pointsPerDegree) or 0
        local s = Logic.round((l + a) / 2)
        out[i] = { score = s, letter = Logic.letter(s), length = l, shape = a, len = n.len }
        sum = sum + s
    end
    local total = sum / 10
    local right = polish == req.polish
    if not right then total = total * N.wrongShade end
    total = Logic.round(total)
    return total, { nails = out, rightShade = right }
end

function Logic.gradeCut(cutId, len)
    local cut, sum, out = Logic.find(Config.Cuts, cutId), 0, {}
    for i = 1, 3 do
        local s = falloff(math.abs(len[i] - cut.len[i]), Config.Hair.tolerance, Config.Hair.pointsPerCm)
        out[i] = { score = s, letter = Logic.letter(s), len = Logic.round(len[i]), target = cut.len[i] }
        sum = sum + s
    end
    return Logic.round(sum / 3), { sections = out }
end

function Logic.gradeDye(shadeId, mix, coverage)
    local shade = Logic.find(Config.Shades, shadeId)
    local match = Logic.colourScore(shade.rgb, mix)
    local cover = Logic.round(Logic.clamp(coverage, 0, 1) * 100)
    local w = Config.Dye.colourWeight
    return Logic.round(match * w + cover * (1 - w)), { match = match, coverage = cover, target = shade.rgb, mix = mix, shade = shade.name }
end

--- brows: six { x, y } in mm, 1-3 left head to tail, 4-6 right. lift: percent
--- off centre per eye. tint: { cover, spill } per eye, 0 to 1.
function Logic.gradeLash(shapeId, brows, lift, tint)
    local shape, L = Logic.find(Config.Brows, shapeId), Config.Lash
    local points, even = 0, 0
    for i = 1, 6 do
        local want, got = shape.points[(i - 1) % 3 + 1], brows[i]
        points = points + falloff(math.sqrt((got[1] - want[1]) ^ 2 + (got[2] - want[2]) ^ 2), L.tolerance, L.pointsPerMm)
    end
    for i = 1, 3 do
        local a, b = brows[i], brows[i + 3]
        even = even + falloff(math.sqrt((a[1] - b[1]) ^ 2 + (a[2] - b[2]) ^ 2), L.symmetryTolerance, L.symmetryPerMm)
    end
    local out = {
        { name = 'Shape', score = Logic.round(points / 6) }, { name = 'Symmetry', score = Logic.round(even / 3) },
        { name = 'Lift', score = Logic.round((falloff(math.abs(lift[1]), L.liftTolerance, L.liftPer) + falloff(math.abs(lift[2]), L.liftTolerance, L.liftPer)) / 2) },
        { name = 'Tint', score = Logic.round((Logic.clamp(tint[1][1] - tint[1][2] * 0.6, 0, 1) + Logic.clamp(tint[2][1] - tint[2][2] * 0.6, 0, 1)) * 50) },
    }
    for _, p in ipairs(out) do p.letter = Logic.letter(p.score) end
    return Logic.round(out[1].score * 0.3 + out[2].score * 0.25 + out[3].score * 0.225 + out[4].score * 0.225), { parts = out }
end

--- quality: 0 to 1 for each of the five steps.
function Logic.gradeFacial(quality)
    local sum, out = 0, {}
    for i, step in ipairs(Config.FacialSteps) do
        local s = Logic.round(Logic.clamp(quality[i], 0, 1) * 100)
        out[i] = { name = step.name, score = s, letter = Logic.letter(s) }
        sum = sum + s
    end
    return Logic.round(sum / #out), { parts = out }
end

-- Money, rating, skill -----------------------------------------------------
function Logic.gross(price, score)
    local m = Config.Pay.minShare
    return Logic.round(price * (m + (1 - m) * Logic.clamp(score, 0, 100) / 100))
end

function Logic.tip(price, score, patience, level, cleanliness)
    local P = Config.Pay
    if score < P.tipFrom then return 0 end
    local quality = 0.4 + 0.6 * (score - P.tipFrom) / (100 - P.tipFrom)
    local t = price * P.tipMax * quality * (Logic.clamp(patience, 0, 100) / 100)
    return Logic.round(t * (1 + P.levelTip * (level - 1)) * (0.5 + 0.5 * cleanliness / 100))
end

--- Gross split. No owner, or the owner working themselves, keeps everything.
function Logic.split(gross, percent)
    local stylist = Logic.round(gross * Logic.clamp(percent, 0, 100) / 100)
    return stylist, gross - stylist
end

function Logic.stars(score, patience, cleanliness)
    return Logic.clamp(1 + 4 * (0.75 * score + 0.15 * patience + 0.10 * cleanliness) / 100, 1, 5)
end

function Logic.level(xp)
    local S = Config.Staff
    return math.min(S.maxLevel, math.floor(math.sqrt((xp or 0) / S.xpBase)) + 1)
end

function Logic.mood(patience)
    for _, m in ipairs(Config.Moods) do if patience >= m.min then return m.id end end
    return 'Angry'
end

-- Prices and requests. Always worked out here, never sent by a client.
function Logic.basePrice(kind, req)
    if kind == 'cut' then return Logic.find(Config.Cuts, req.cut).price end
    if kind == 'dye' then return Logic.find(Config.Shades, req.shade).price end
    if kind == 'lash' then return Logic.find(Config.Brows, req.brow).price end
    if kind == 'facial' then return Logic.find(Config.Facials, req.facial).price end
    return Logic.find(Config.Shapes, req.shape).price
end

--- Price with add-ons. With done given, only the add-ons in it are counted.
function Logic.price(kind, req, done)
    local total = Logic.basePrice(kind, req)
    for _, id in ipairs(req.addons or {}) do
        if not done or done[id] then total = total + Logic.find(Config.Addons, id).price end
    end
    return total
end

function Logic.wants(req, addon)
    for _, id in ipairs(req.addons or {}) do if id == addon then return true end end
    return false
end

--- Returns a clean request, or nil if any part of it is not on the menu.
function Logic.cleanRequest(kind, req)
    if type(req) ~= 'table' then return end
    local out
    if kind == 'cut' and Logic.find(Config.Cuts, req.cut) then out = { cut = req.cut }
    elseif kind == 'dye' and Logic.find(Config.Shades, req.shade) then out = { shade = req.shade }
    elseif kind == 'lash' and Logic.find(Config.Brows, req.brow) then out = { brow = req.brow }
    elseif kind == 'facial' and Logic.find(Config.Facials, req.facial) then out = { facial = req.facial }
    elseif kind == 'nails' and Logic.find(Config.Shapes, req.shape) and Logic.find(Config.Polishes, req.polish)
        and Logic.int(req.length, Config.Nails.length[1], Config.Nails.length[2]) then
        out = { shape = req.shape, polish = req.polish, length = req.length }
    end
    if not out then return end
    out.addons = {}
    if type(req.addons) == 'table' then
        for _, a in ipairs(Config.Addons) do   -- in menu order, each at most once
            if a.kind == kind and Logic.wants(req, a.id) then out.addons[#out.addons + 1] = a.id end
        end
    end
    return out
end

-- Nail outline -------------------------------------------------------------
-- Half-width (1 = full) at each distance along the nail, one row per shape.
-- web/js/art.js keeps the same table so previews match what is drawn in game.
Logic.nailV = { 0.0, 0.12, 0.40, 0.60, 0.78, 0.92, 1.0 }
Logic.nailProfile = {
    square   = { 0.80, 1.0, 1.0, 1.0, 1.0, 0.99, 0.94 },
    round    = { 0.80, 1.0, 1.0, 1.0, 0.93, 0.66, 0.22 },
    almond   = { 0.80, 1.0, 1.0, 0.90, 0.68, 0.40, 0.08 },
    coffin   = { 0.80, 1.0, 1.0, 0.86, 0.68, 0.54, 0.46 },
    stiletto = { 0.80, 1.0, 0.94, 0.70, 0.42, 0.17, 0.02 },
}

--- Outline for any file angle, blending between the two nearest shapes.
function Logic.profileFor(angle)
    local shapes = Config.Shapes
    if angle <= shapes[1].angle then return Logic.nailProfile[shapes[1].id] end
    for i = 2, #shapes do
        local a, b = shapes[i - 1], shapes[i]
        if angle <= b.angle then
            local t, out = (angle - a.angle) / (b.angle - a.angle), {}
            for k = 1, #Logic.nailV do out[k] = Logic.lerp(Logic.nailProfile[a.id][k], Logic.nailProfile[b.id][k], t) end
            return out
        end
    end
    return Logic.nailProfile[shapes[#shapes].id]
end
