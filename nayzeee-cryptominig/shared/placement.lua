--[[
    nayzeee-cryptominig - placement rules. The client uses them for the ghost, the server repeats the
    same check before anything is stored. Coordinates are relative to the shell origin.
]]

Placement = {}

local abs, cos, sin, rad, max = math.abs, math.cos, math.sin, math.rad, math.max

function Placement.Finite(v) return type(v) == 'number' and v == v and v > -1e6 and v < 1e6 end

function Placement.Size(item)
    local d = Catalog.Items[item]
    local s = d and Props.Size[d.model]
    if not s then return nil end
    return s[1], s[2], s[3]
end

local function corners(x, y, w, d, h)
    local c, s = cos(rad(h)), sin(rad(h))
    local out = {}
    for i, q in ipairs({ { -w, -d }, { w, -d }, { w, d }, { -w, d } }) do
        local lx, ly = q[1] / 2, q[2] / 2
        out[i] = { x + lx * c - ly * s, y + lx * s + ly * c }
    end
    return out
end
Placement.Corners = corners

-- separating axis test on two rotated rectangles
local function overlap(a, b, gap)
    for _, poly in ipairs({ a, b }) do
        for i = 1, 2 do
            local p, q = poly[i], poly[i + 1]
            local nx, ny = q[2] - p[2], p[1] - q[1]
            local len = (nx * nx + ny * ny) ^ 0.5
            nx, ny = nx / len, ny / len
            local a0, a1, b0, b1 = 1e9, -1e9, 1e9, -1e9
            for k = 1, 4 do
                local pa, pb = a[k][1] * nx + a[k][2] * ny, b[k][1] * nx + b[k][2] * ny
                if pa < a0 then a0 = pa end if pa > a1 then a1 = pa end
                if pb < b0 then b0 = pb end if pb > b1 then b1 = pb end
            end
            if a1 + gap <= b0 or b1 + gap <= a0 then return false end
        end
    end
    return true
end
Placement.Overlap = overlap

local function sameHeading(a, b)
    local d = abs((a - b) % 180)
    return d < 0.6 or d > 179.4
end

--- Equipment standing directly on `id`
function Placement.Child(list, id)
    for _, e in pairs(list) do if e.parent == id then return e end end
end

--- Wall equipment always hangs flush on the nearest wall at its own height
function Placement.OnWall(shellId, item, x, y)
    local s = Config.Shells[shellId].size
    local w, d = Placement.Size(item)
    local hw, hd = s.w / 2, s.d / 2
    local along = function(v, half) return max(-half + w / 2 + 0.1, math.min(half - w / 2 - 0.1, v)) end
    local gaps = { { hd - y, 'n' }, { y + hd, 's' }, { hw - x, 'e' }, { x + hw, 'w' } }
    table.sort(gaps, function(a, b) return a[1] < b[1] end)
    local side, z = gaps[1][2], Props.Wall[Catalog.Items[item].model] or 1.5
    -- the origin is the middle of the back plate; the footprint below is measured from its centre
    if side == 'n' then return { x = along(x, hw), y = hd, z = z, h = 0.0, cx = along(x, hw), cy = hd - d / 2 } end
    if side == 's' then return { x = along(x, hw), y = -hd, z = z, h = 180.0, cx = along(x, hw), cy = -hd + d / 2 } end
    if side == 'e' then return { x = hw, y = along(y, hd), z = z, h = 270.0, cx = hw - d / 2, cy = along(y, hd) } end
    return { x = -hw, y = along(y, hd), z = z, h = 90.0, cx = -hw + d / 2, cy = along(y, hd) }
end

--- Centre of the footprint: wall equipment has its origin on the wall
function Placement.Centre(item, x, y, h)
    if not Catalog.Cat[Catalog.Items[item].cat].wall then return x, y end
    local _, d = Placement.Size(item)
    return x + sin(rad(h)) * d / 2, y - cos(rad(h)) * d / 2
end

--- Where a rack lands when it is put on top of `base`
function Placement.StackOn(base)
    local _, _, h = Placement.Size(base.item)
    return { x = base.x, y = base.y, z = Sim.Round(base.z + h, 3), h = base.h, parent = base.id, level = (base.level or 1) + 1 }
end

--- Full check. list = equipment in the facility, pos = { x, y, z, h, parent? }, ignore = id being moved.
--- Returns true, level, parent  or  false, reason
function Placement.Check(shellId, list, item, pos, ignore)
    local shell = Config.Shells[shellId]
    local def = Catalog.Items[item]
    if not shell or not def or not Catalog.IsPlaceable(item) then return false, 'This can not be placed' end
    for _, k in ipairs({ 'x', 'y', 'z', 'h' }) do if not Placement.Finite(pos[k]) then return false, 'Bad position' end end
    local w, d, h = Placement.Size(item)
    if not w then return false, 'This can not be placed' end
    local rules = Config.Placement
    if Catalog.Cat[def.cat].wall then
        local on = Placement.OnWall(shellId, item, pos.x, pos.y)
        if abs(on.x - pos.x) > 0.02 or abs(on.y - pos.y) > 0.02 or abs(on.z - pos.z) > 0.02 or not sameHeading(on.h, pos.h) then return false, 'Has to hang on a wall' end
        local me = corners(on.cx, on.cy, w, d, on.h)
        for _, p in ipairs(shell.panels) do
            if overlap(me, corners(p[1], p[2], 0.8, 0.5, 0), 0) then return false, 'Too close to the breaker panel' end
        end
        if overlap(me, corners(shell.door.x, -shell.size.d / 2, 1.8, 0.6, 0), 0) then return false, 'Keep the door free' end
        for _, e in pairs(list) do
            if e.id ~= ignore then
                local ew, ed, eh = Placement.Size(e.item)
                local ex, ey = Placement.Centre(e.item, e.x, e.y, e.h)
                if ew and pos.z < e.z + eh and e.z < pos.z + h and overlap(me, corners(ex, ey, ew, ed, e.h), 0) then return false, 'Something is in the way' end
            end
        end
        return true, 1, nil
    end
    local me = corners(pos.x, pos.y, w, d, pos.h)
    local hw, hd = shell.size.w / 2 - rules.wall, shell.size.d / 2 - rules.wall
    for i = 1, 4 do
        if abs(me[i][1]) > hw or abs(me[i][2]) > hd then return false, 'Too close to the wall' end
    end
    if pos.z + h > shell.size.h then return false, 'Not enough height' end

    local level, parent = 1, nil
    if pos.parent then
        local base = list[pos.parent]
        if not base or base.id == ignore then return false, 'Nothing to stand on' end
        if def.cat ~= 'rack' or Catalog.Items[base.item].cat ~= 'rack' then return false, 'Only racks can be stacked' end
        if def.immersion or Catalog.Items[base.item].immersion then return false, 'Tanks can not be stacked' end
        local spot = Placement.StackOn(base)
        if abs(spot.x - pos.x) > 0.01 or abs(spot.y - pos.y) > 0.01 or abs(spot.z - pos.z) > 0.01 or not sameHeading(spot.h, pos.h) then
            return false, 'Not lined up with the rack below'
        end
        local on = Placement.Child(list, base.id)
        if on and on.id ~= ignore then return false, 'There is already a rack on top' end
        level, parent = spot.level, base.id
        if level > rules.maxStack then return false, ('Racks stack %d high at most'):format(rules.maxStack) end
    elseif abs(pos.z) > 0.01 then
        return false, 'Has to stand on the floor'
    end

    if level == 1 then
        for _, b in ipairs(shell.blocked) do
            if overlap(me, corners(b[1], b[2], b[3], b[4], 0), 0) then return false, 'Keep this area free' end
        end
    end
    for _, e in pairs(list) do
        if e.id ~= ignore and e.id ~= parent then
            local ew, ed, eh = Placement.Size(e.item)
            local ex, ey = Placement.Centre(e.item, e.x, e.y, e.h)
            if ew and pos.z < e.z + eh - 0.005 and e.z < pos.z + h - 0.005
                and overlap(me, corners(ex, ey, ew, ed, e.h), rules.gap) then
                return false, 'Something is in the way'
            end
        end
    end
    return true, level, parent
end

--- Horizontal distance from a point to the footprint of placed equipment
function Placement.Distance(e, x, y)
    local w, d = Placement.Size(e.item)
    if not w then return 1e9 end
    local c, s = cos(rad(-e.h)), sin(rad(-e.h))
    local ex, ey = Placement.Centre(e.item, e.x, e.y, e.h)
    local dx, dy = x - ex, y - ey
    local lx, ly = dx * c - dy * s, dx * s + dy * c
    local ox, oy = max(0, abs(lx) - w / 2), max(0, abs(ly) - d / 2)
    return (ox * ox + oy * oy) ^ 0.5
end
