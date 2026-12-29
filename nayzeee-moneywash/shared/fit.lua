--[[ Placement rules. The client uses them for the ghost, the server repeats them before anything is stored.
     Coordinates are relative to the shell origin. ]]

Fit = { wall = 0.05, gap = 0.02, grid = 0.10, turn = 15.0 }
local abs, cos, sin, rad, max, min, floor = math.abs, math.cos, math.sin, math.rad, math.max, math.min, math.floor

function Fit.Size(item)
    local s = Catalog.Items[item] and Catalog.Items[item].size
    if s then return s[1], s[2], s[3] end
end

function Fit.Corners(x, y, w, d, h)
    local c, s, out = cos(rad(h)), sin(rad(h)), {}
    for i, q in ipairs({ { -w, -d }, { w, -d }, { w, d }, { -w, d } }) do
        local lx, ly = q[1] / 2, q[2] / 2
        out[i] = { x + lx * c - ly * s, y + lx * s + ly * c }
    end
    return out
end

-- separating axis test on two rotated rectangles
function Fit.Overlap(a, b, gap)
    for _, poly in ipairs({ a, b }) do
        for i = 1, 2 do
            local p, q = poly[i], poly[i + 1]
            local nx, ny = q[2] - p[2], p[1] - q[1]
            local len = (nx * nx + ny * ny) ^ 0.5
            nx, ny = nx / len, ny / len
            local a0, a1, b0, b1 = 1e9, -1e9, 1e9, -1e9
            for k = 1, 4 do
                local pa, pb = a[k][1] * nx + a[k][2] * ny, b[k][1] * nx + b[k][2] * ny
                a0, a1, b0, b1 = min(a0, pa), max(a1, pa), min(b0, pb), max(b1, pb)
            end
            if a1 + gap <= b0 or b1 + gap <= a0 then return false end
        end
    end
    return true
end

local function number(v) return type(v) == 'number' and v == v and abs(v) < 1e4 end

function Fit.Child(list, id) for _, e in pairs(list) do if e.parent == id then return e end end end

--- Where a second MK1 lands on top of the first
function Fit.StackOn(base)
    local _, _, h = Fit.Size(base.item)
    return { x = base.x, y = base.y, z = floor((base.z + h) * 1000 + 0.5) / 1000, h = base.h, parent = base.id }
end

--- list = equipment in the room, pos = { x, y, z, h, parent? }, ignore = id being moved. Returns true or false, reason
function Fit.Check(shellId, list, item, pos, ignore)
    local shell, def = Config.Shells[shellId], Catalog.Items[item]
    if not shell or not def or type(pos) ~= 'table' then return false, 'This can not be placed' end
    for _, k in ipairs({ 'x', 'y', 'z', 'h' }) do if not number(pos[k]) then return false, 'It does not fit here' end end
    local w, d, h = Fit.Size(item)
    local me = Fit.Corners(pos.x, pos.y, w, d, pos.h)
    local hw, hd = shell.size.w / 2 - Fit.wall, shell.size.d / 2 - Fit.wall
    for i = 1, 4 do if abs(me[i][1]) > hw or abs(me[i][2]) > hd then return false, 'Too close to the wall' end end
    if pos.z + h > shell.size.h then return false, 'Not enough height' end
    for _, b in ipairs(shell.high) do if pos.z + h > b[5] and Fit.Overlap(me, Fit.Corners(b[1], b[2], b[3], b[4], 0), 0) then return false, 'Not enough height up there' end end
    local parent
    if pos.parent then
        local base = list[pos.parent]
        if not base or base.id == ignore or base.item ~= item or not def.stack then return false, 'Only two MK1 washers can be stacked' end
        if base.parent then return false, 'Two high at most' end
        local spot, on = Fit.StackOn(base), Fit.Child(list, base.id)
        if on and on.id ~= ignore then return false, 'There is already one on top' end
        if abs(spot.x - pos.x) > 0.01 or abs(spot.y - pos.y) > 0.01 or abs(spot.z - pos.z) > 0.01 or abs((spot.h - pos.h + 180) % 360 - 180) > 0.6 then return false, 'Aim at the washer below' end
        parent = base.id
    elseif abs(pos.z) > 0.01 then return false, 'Has to stand on the floor'
    else
        for _, b in ipairs(shell.blocked) do if Fit.Overlap(me, Fit.Corners(b[1], b[2], b[3], b[4], 0), 0) then return false, 'Keep this area free' end end
    end
    for _, e in pairs(list) do
        if e.id ~= ignore and e.id ~= parent then
            local ew, ed, eh = Fit.Size(e.item)
            if ew and pos.z < e.z + eh - 0.005 and e.z < pos.z + h - 0.005 and Fit.Overlap(me, Fit.Corners(e.x, e.y, ew, ed, e.h), Fit.gap) then return false, 'Something is in the way' end
        end
    end
    return true
end

--- The laptop: any spot on the desk
function Fit.Desk(shellId, x, y, h)
    local d = Config.Shells[shellId] and Config.Shells[shellId].desk
    if not d or not number(x) or not number(y) or not number(h) then return nil end
    return { x = max(d.x - d.hw + 0.18, min(d.x + d.hw - 0.18, x)), y = max(d.y - d.hd + 0.13, min(d.y + d.hd - 0.13, y)), z = d.z, h = d.h + max(-35, min(35, (h - d.h + 180) % 360 - 180)) }
end

--- Horizontal distance from a point to the footprint of a placed machine
function Fit.Distance(e, x, y)
    local w, d = Fit.Size(e.item)
    local c, s = cos(rad(-e.h)), sin(rad(-e.h))
    local dx, dy = x - e.x, y - e.y
    local ox, oy = max(0, abs(dx * c - dy * s) - w / 2), max(0, abs(dx * s + dy * c) - d / 2)
    return (ox * ox + oy * oy) ^ 0.5
end
