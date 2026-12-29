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

-- Colour -------------------------------------------------------------------

local LIGHTENER = 'lightener'
local function pour(mix, only)
    local r, g, b, n = 0.0, 0.0, 0.0, 0
    for _, d in ipairs(Config.Dyes) do
        local k = mix[d.id]
        if k and k > 0 and (not only or d.id ~= LIGHTENER) then
            r = r + k * math.log(d.rgb[1]); g = g + k * math.log(d.rgb[2]); b = b + k * math.log(d.rgb[3]); n = n + k
        end
    end
    if n == 0 then return nil, 0 end
    return { math.exp(r / n), math.exp(g / n), math.exp(b / n) }, n
end
local function whole(c) return { Logic.round(c[1]), Logic.round(c[2]), Logic.round(c[3]) } end

--- What the whisked bowl looks like. A geometric mean, so dark pigments
--- dominate the way they do in real dye rather than in light.
function Logic.bowl(mix)
    local c, n = pour(mix)
    return c and whole(c), n
end

--- What that bowl does to hair of colour `base`. See HAIR COLOUR in the config.
function Logic.develop(mix, base)
    local D, pale = Config.Dye, Logic.find(Config.Dyes, LIGHTENER).rgb
    local lift = math.min(1, (mix[LIGHTENER] or 0) * D.lift)
    local pigment, n = pour(mix, true)
    local cover, out = math.min(1, n / D.cover), {}
    for i = 1, 3 do
        local hair = Logic.lerp(base[i], pale[i], lift)
        out[i] = hair
        if pigment then
            -- Hair darker than the pigment only takes a third of it.
            local shown = hair >= pigment[i] and pigment[i] or Logic.lerp(hair, pigment[i], 0.35)
            out[i] = Logic.lerp(hair, shown, cover)
        end
    end
    return whole(out)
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

-- Grading ------------------------------------------------------------------
function Logic.letter(score)
    for _, g in ipairs(Config.Grades) do if score >= g[2] then return g[1] end end
    return 'F'
end

local function falloff(off, tolerance, perUnit)
    return Logic.round(Logic.clamp(100 - math.max(0, off - tolerance) * perUnit, 0, 100))
end

--- nails: ten { len = mm, shape = id }, 1-5 left thumb to little, 6-10 right.
function Logic.gradeNails(req, nails, polish)
    local want, N, sum, out = Logic.find(Config.Shapes, req.shape), Config.Nails, 0, {}
    for i = 1, 10 do
        local n = nails[i]
        local filed = n.shape and Logic.find(Config.Shapes, n.shape)
        local l = falloff(math.abs(n.len - N.lengths[req.length]), N.lengthTolerance, N.pointsPerMm)
        local a = filed and falloff(math.abs(filed.angle - want.angle), N.angleTolerance, N.pointsPerDegree) or 0
        out[i] = Logic.round((l + a) / 2)
        sum = sum + out[i]
    end
    local right = polish == req.polish
    return Logic.round(sum / 10 * (right and 1 or N.wrongShade)), { nails = out, rightShade = right }
end

--- A section left long loses a little per centimetre. One cut too short fails.
function Logic.gradeCut(cutId, len)
    local cut, H, sum, out = Logic.find(Config.Cuts, cutId), Config.Hair, 0, {}
    for i = 1, 3 do
        local off = len[i] - cut.len[i]
        local s = falloff(math.abs(off), H.tolerance, H.pointsPerCm)
        out[i] = off < -H.tolerance and math.min(H.tooShort, s) or s
        sum = sum + out[i]
    end
    return Logic.round(sum / 3), { sections = out }
end

--- Percent of the hair above the target that is still on, per section.
function Logic.remaining(cutId, len, from)
    local cut, out = Logic.find(Config.Cuts, cutId), {}
    for i = 1, 3 do
        local left = len[i] - cut.len[i]
        out[i] = left <= Config.Hair.tolerance and 0 or math.max(1, Logic.round(Logic.clamp(left / math.max(1, from[i] - cut.len[i]), 0, 1) * 100))
    end
    return out
end

function Logic.gradeDye(dyeId, result, coverage)
    local match = Logic.colourScore(Logic.find(Config.Dyes, dyeId).rgb, result)
    local cover, w = Logic.round(Logic.clamp(coverage, 0, 1) * 100), Config.Dye.colourWeight
    return Logic.round(match * w + cover * (1 - w)), { match = match, coverage = cover, mixed = result }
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
function Logic.price(kind, req)
    if kind == 'cut' then return Logic.find(Config.Cuts, req.cut).price end
    if kind == 'dye' then return Logic.find(Config.Dyes, req.dye).price end
    return Logic.find(Config.Shapes, req.shape).price
end

--- Returns a clean request, or nil if any part of it is not on the menu.
function Logic.cleanRequest(kind, req)
    if type(req) ~= 'table' then return end
    if kind == 'cut' and Logic.find(Config.Cuts, req.cut) then return { cut = req.cut } end
    if kind == 'dye' and Logic.find(Config.Dyes, req.dye) then return { dye = req.dye } end
    if kind == 'nails' and Logic.find(Config.Shapes, req.shape) and Logic.find(Config.Polishes, req.polish) and Logic.int(req.length, 1, #Config.Nails.lengths) then
        return { shape = req.shape, polish = req.polish, length = req.length }
    end
end

-- Salons -------------------------------------------------------------------
Logic.salonIds = {}
for id in pairs(Config.Salons) do Logic.salonIds[#Logic.salonIds + 1] = id end
table.sort(Logic.salonIds)

-- Every station a salon needs. `many` holds a list, the rest a single point.
Logic.stations = {
    { key = 'entrance' }, { key = 'door' }, { key = 'hall', many = true }, { key = 'reception' }, { key = 'chairs', many = true },
    { key = 'basins', many = true }, { key = 'desks', many = true }, { key = 'colourShelf' }, { key = 'polishWall' }, { key = 'rack' },
    { key = 'bin' }, { key = 'dock' }, { key = 'waiting', many = true }, { key = 'kiosk' }, { key = 'dropBox' }, { key = 'clientSpawn' },
    { key = 'clientExit' }, { key = 'truckSpawn' }, { key = 'truckStop' }, { key = 'truckExit' },
}
--- Can this salon open? Returns false and the first station still missing.
function Logic.placed(layout)
    for _, s in ipairs(Logic.stations) do
        local v = layout and layout[s.key]
        if not v or (s.many and #v < 1) then return false, s.key end
    end
    return true
end

-- Nail outline -------------------------------------------------------------
-- Half-width (1 = full) at each distance along the nail, one row per shape.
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
