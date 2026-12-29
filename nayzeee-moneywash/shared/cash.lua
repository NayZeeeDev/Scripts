--[[ Where cash props go. Plain maths on measured sizes: nothing floats, nothing clips, nothing hangs over an edge. ]]

Cash = {}
local floor, ceil, sin, cos, pi, max, min = math.floor, math.ceil, math.sin, math.cos, math.pi, math.max, math.min

--- area = { x0, x1, y0, y1, z, clear }. lo, hi = corners of the model. Returns spots of the model ORIGIN,
--- bottom layer first, or an empty list when the model does not fit at all.
function Cash.Layout(area, lo, hi, most)
    local w, d, h = hi.x - lo.x, hi.y - lo.y, hi.z - lo.z
    if w <= 0 or d <= 0 or h <= 0 then return {} end
    local W, D, gap = area[2] - area[1], area[4] - area[3], 0.012
    local best
    for _, turn in ipairs({ 0, 90 }) do
        local a, b = turn == 0 and w or d, turn == 0 and d or w
        local nx, ny, nz = floor((W + gap) / (a + gap)), floor((D + gap) / (b + gap)), floor(area[6] / (h + 0.002))
        if nx * ny * nz > 0 and (not best or nx * ny > best.nx * best.ny) then best = { turn = turn, a = a, b = b, nx = nx, ny = ny, nz = nz } end
    end
    local out = {}
    if not best then return out end
    local cx, cy = (lo.x + hi.x) / 2, (lo.y + hi.y) / 2
    if best.turn == 90 then cx, cy = -cy, cx end
    local sx, sy = W / best.nx, D / best.ny -- spread evenly over the shelf
    for layer = 0, best.nz - 1 do
        for j = 0, best.ny - 1 do
            for i = 0, best.nx - 1 do
                if #out >= most then return out end
                out[#out + 1] = { x = area[1] + (i + 0.5) * sx - cx, y = area[3] + (j + 0.5) * sy - cy, z = area[5] - lo.z + layer * (h + 0.002), h = best.turn + 0.0 }
            end
        end
    end
    return out
end

--- Fills shelves from the bottom up. models = { { name, lo, hi } } in the order of the config.
--- Returns { { name, x, y, z, h } }: the same fill always gives the same picture.
function Cash.Fill(shelves, models, fill, perShelf)
    local out, lots = {}, {}
    for s, area in ipairs(shelves) do
        local fits, largest = {}, 0
        for _, m in ipairs(models) do
            local spots = Cash.Layout(area, m[2], m[3], perShelf)
            if #spots > 0 then
                local v = (m[3].x - m[2].x) * (m[3].y - m[2].y) * (m[3].z - m[2].z)
                fits[#fits + 1] = { m[1], spots, v }
                largest = max(largest, v)
            end
        end
        -- shelves take turns between the larger models, small ones only when nothing else fits
        local good = {}
        for _, f in ipairs(fits) do if f[3] >= largest * 0.35 then good[#good + 1] = f end end
        lots[s] = good[(s - 1) % max(1, #good) + 1]
    end
    local total = 0
    for s = 1, #shelves do total = total + (lots[s] and #lots[s][2] or 0) end
    local left = fill <= 0 and 0 or max(1, ceil(total * min(1, fill) - 1e-6))
    for s = 1, #shelves do
        if lots[s] then
            for _, p in ipairs(lots[s][2]) do
                if left <= 0 then return out end
                left = left - 1
                out[#out + 1] = { name = lots[s][1], x = p.x, y = p.y, z = p.z, h = p.h }
            end
        end
    end
    return out
end

--- One bill in a turning drum: carried up along the wall, falls through the middle, starts again.
--- t = seconds, i = number of the bill, reach = how far its centre may get from the axis.
--- Returns x, z from the axis and a tilt in degrees. The drum turns once in Cash.Turn seconds, bottom towards -x.
Cash.Turn = 1.6
function Cash.Tumble(t, i, reach)
    local seed = (i * 0.61803) % 1
    local p = (t / (Cash.Turn * (1.0 + seed * 0.35)) + seed * 7.3) % 1
    local r, up = reach * (0.80 + 0.20 * ((i * 0.37) % 1)), 2.0 + seed * 0.45 -- angle where it lets go
    if p < 0.55 then
        local a = p / 0.55 * up
        return -r * sin(a), -r * cos(a), p / 0.55 * up * 180 / pi
    end
    local k = (p - 0.55) / 0.45
    local x0, z0 = -r * sin(up), -r * cos(up)
    -- parabola from the wall back to the lowest point, kept inside the drum
    local x, z = x0 * (1 - k), z0 + (-r - z0) * k * k + reach * 0.10 * sin(k * pi)
    return x, z, up * 180 / pi + k * 300
end
--- The same bill when the drum stands still: lying in the lowest part
function Cash.Rest(i, reach)
    local a = (((i * 0.61803) % 1) - 0.5) * 1.5
    return -reach * sin(a), -reach * cos(a), a * 180 / pi
end
