--[[
    nayzeee-cryptomining - where to put the camera for a close-up. Pure maths in the space of the rack: tries
    viewpoints on the open side, throws out every one that has a post, a beam or a mounted part between
    itself and the seat, and takes the best of the rest.
]]

View = {}

local rad, sin, cos, abs, min, max = math.rad, math.sin, math.cos, math.abs, math.min, math.max

--- Does the line a -> b pass through a box (centre and size, grown by g)?
local function hits(a, b, x, g)
    local t0, t1 = 0, 1
    for i = 1, 3 do
        local lo, hi = x[i] - x[i + 3] / 2 - g, x[i] + x[i + 3] / 2 + g
        local d = b[i] - a[i]
        if abs(d) < 1e-9 then
            if a[i] < lo or a[i] > hi then return false end
        else
            local u, v = (lo - a[i]) / d, (hi - a[i]) / d
            if u > v then u, v = v, u end
            t0, t1 = max(t0, u), min(t1, v)
            if t0 > t1 then return false end
        end
    end
    return t0 < 0.985 -- touching the target itself is fine
end
View.Hits = hits

--- Boxes of the frame and of the parts that are already mounted. skip = slot that is being worked on
function View.Solids(model, parts, skip)
    local out = {}
    for _, b in ipairs(Props.Frame[model] or {}) do out[#out + 1] = b end
    for slot, item in pairs(parts or {}) do
        local d = Catalog.Items[item]
        if d and slot ~= skip then
            local s = Props.Size[d.model]
            for _, seat in ipairs(View.Seats(slot)) do
                local m = Props.Mounts[model][seat]
                if m and s then
                    -- the board is flat apart from the connectors and coolers along its back edge
                    if slot == 'mobo' then out[#out + 1] = { m[1], m[2], m[3] + 0.007, s[1], s[2], 0.014 } out[#out + 1] = { m[1], m[2] + s[2] / 2 - 0.018, m[3] + s[3] / 2, s[1], 0.036, s[3] }
                    else out[#out + 1] = { m[1], m[2], m[3] + s[3] / 2, s[1], s[2], s[3] } end
                end
            end
            if slot == 'cpu' and skip ~= 'cpu' then local m, c = Props.Mounts[model].cooler_slot, Props.Size.nz_cpu_cooler out[#out + 1] = { m[1], m[2], m[3] + c[3] / 2, c[1] * 0.8, c[2] * 0.8, c[3] } end
        end
    end
    return out
end

local SEATS = { mobo = { 'mb_slot' }, cpu = { 'cpu_slot' }, ram = { 'ram_slot' }, m2 = { 'm2_slot' }, psu = { 'psu_slot_1', 'psu_slot_2' }, cooling = { 'cool_slot' } }
--- Rack slot -> seats on the frame
function View.Seats(slot)
    local n = slot:match('^gpu_(%d%d)$')
    return n and { 'gpu_slot_' .. n } or SEATS[slot] or {}
end

--- target, wide = half size of what has to be visible, lean = preferred angle above the horizon, far = distances to try
--- Returns the camera position in rack space and how many of the five sight lines are still blocked.
function View.Best(target, solids, wide, lean, far)
    wide, lean = wide or 0.03, lean or 30
    local best, score, left
    local around = { { 0, 0 }, { -wide, 0 }, { wide, 0 }, { 0, wide * 0.6 }, { 0, -wide * 0.4 } }
    for _, dist in ipairs(far or { 0.42, 0.52, 0.64, 0.80 }) do
        for el = 4, 80, 8 do
            for az = -60, 60, 12 do
                local c = { target[1] + sin(rad(az)) * cos(rad(el)) * dist, target[2] - cos(rad(az)) * cos(rad(el)) * dist, target[3] + sin(rad(el)) * dist }
                local n, inside = 0, false
                for _, b in ipairs(solids) do
                    if abs(c[1] - b[1]) < b[4] / 2 + 0.06 and abs(c[2] - b[2]) < b[5] / 2 + 0.06 and abs(c[3] - b[3]) < b[6] / 2 + 0.06 then inside = true break end
                end
                if not inside then
                    for k, o in ipairs(around) do
                        local t = { target[1] + o[1], target[2], target[3] + o[2] }
                        for _, b in ipairs(solids) do if hits(c, t, b, 0.004) then n = n + (k == 1 and 3 or 1) break end end
                    end
                    local s = n * 100 + abs(az) * 0.10 + abs(el - lean) * 0.22 + abs(dist - 0.5) * 20
                    if not score or s < score then best, score, left = c, s, n end
                end
            end
        end
    end
    return best, left or 9
end
