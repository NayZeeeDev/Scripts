--[[
    nayzeee-cryptomining - placement preview. The only per-frame loop besides the assembly steps, and it
    only exists while something is being placed.
]]

Ghost = { active = false }

local floor, abs, rad, sin, cos, sqrt, max = math.floor, math.abs, math.rad, math.sin, math.cos, math.sqrt, math.max
local cancelled

function Ghost.Cancel() cancelled = true end

local function camRay()
    local c, r = GetGameplayCamCoord(), GetGameplayCamRot(2)
    local z, x = rad(r.z), rad(r.x)
    local n = abs(cos(x))
    return c, vector3(-sin(z) * n, cos(z) * n, sin(x))
end

local function snap(v, s) return floor(v / s + 0.5) * s end

-- the rack column the player looks at, if any: returns its top rack
local function aimedColumn(cam, dir, o, ignore)
    for i = 4, 80 do
        local t = i * 0.1
        local x, y, z = cam.x + dir.x * t - o.x, cam.y + dir.y * t - o.y, cam.z + dir.z * t - o.z
        if z < 0 then return nil end
        for id, e in pairs(World.list) do
            if id ~= ignore and Catalog.Items[e.item].cat == 'rack' and not Catalog.Items[e.item].immersion and Placement.Distance(e, x, y) < 0.02 then
                local _, _, h = Placement.Size(e.item)
                if z >= e.z and z <= e.z + h + 0.25 then
                    local top, child = e, Placement.Child(World.list, e.id)
                    while child and child.id ~= ignore do top = child child = Placement.Child(World.list, top.id) end
                    return top
                end
            end
        end
    end
end

-- ── alignment guides ─────────────────────────────────────────────────────────
local function tri(a, b, c, r, g, bl, al)
    DrawPoly(a.x, a.y, a.z, b.x, b.y, b.z, c.x, c.y, c.z, r, g, bl, al)
    DrawPoly(c.x, c.y, c.z, b.x, b.y, b.z, a.x, a.y, a.z, r, g, bl, al)
end

--- A glowing upright line that always faces the camera
local function beam(x, y, z0, z1, cam, col, strong)
    local dx, dy = x - cam.x, y - cam.y
    local len = max(0.01, sqrt(dx * dx + dy * dy))
    local px, py = -dy / len, dx / len
    for _, w in ipairs(strong and { { 0.030, 45 }, { 0.007, 190 } } or { { 0.020, 26 }, { 0.004, 120 } }) do
        local a, b = vector3(x - px * w[1], y - py * w[1], z0), vector3(x + px * w[1], y + py * w[1], z0)
        local c, d = vector3(x + px * w[1], y + py * w[1], z1), vector3(x - px * w[1], y - py * w[1], z1)
        tri(a, b, c, col[1], col[2], col[3], w[2])
        tri(a, c, d, col[1], col[2], col[3], w[2])
    end
end

--- Equipment on the same level whose centre line matches: { entry, from x, y, to x, y }
local function aligned(pos, ignore)
    local out = {}
    for id, e in pairs(World.list) do
        if id ~= ignore and abs(e.z - pos.z) < 0.05 and (abs(e.x - pos.x) < 0.015 or abs(e.y - pos.y) < 0.015) and (abs(e.x - pos.x) + abs(e.y - pos.y)) > 0.2 then out[#out + 1] = e end
    end
    -- the two closest are enough
    table.sort(out, function(a, b) return abs(a.x - pos.x) + abs(a.y - pos.y) < abs(b.x - pos.x) + abs(b.y - pos.y) end)
    return { out[1], out[2] }
end

local TEAL, RED = { 8, 175, 162 }, { 229, 72, 77 }

local function guides(o, pos, box, top, near, cam, ok)
    local col = ok and TEAL or RED
    for i = 1, 4 do
        local c, n = box[i], box[i % 4 + 1]
        beam(o.x + c[1], o.y + c[2], o.z + pos.z, o.z + top, cam, col, pos.parent ~= nil)
        DrawLine(o.x + c[1], o.y + c[2], o.z + pos.z + 0.01, o.x + n[1], o.y + n[2], o.z + pos.z + 0.01, col[1], col[2], col[3], 220)
    end
    for i = 1, #near do
        local e = near[i]
        DrawLine(o.x + pos.x, o.y + pos.y, o.z + pos.z + 0.02, o.x + e.x, o.y + e.y, o.z + pos.z + 0.02, 8, 175, 162, 230)
        beam(o.x + e.x, o.y + e.y, o.z + e.z, o.z + top, cam, TEAL, true)
    end
end

local BLOCK = { 24, 25, 36, 14, 15, 16, 17, 22, 37, 44, 45, 140, 141, 142, 143, 199, 200, 257, 263, 264, 241, 242, 177, 191, 201, 202 }

--- Runs the preview. Returns the confirmed position or nil.
local function run(item, start, ignore)
    if Ghost.active then return nil end
    local def = Catalog.Items[item]
    local hash = Grid.LoadModel(def.model)
    if not hash then Grid.Toast('error', nil, 'The model is not streamed') return nil end
    Ghost.active, cancelled = true, false
    local o, ped = Grid.Origin(), PlayerPedId()
    local ent = CreateObjectNoOffset(hash, o.x, o.y, o.z, false, false, false)
    SetModelAsNoLongerNeeded(hash)
    SetEntityCollision(ent, false, false)
    FreezeEntityPosition(ent, true)
    SetEntityAlpha(ent, 190, false)
    SetEntityDrawOutline(ent, true)
    local own = ignore and World.Entity(ignore)
    if own then SetEntityAlpha(own, 60, false) end
    local heading, pos, valid, why, shown = start or 0.0, nil, false, nil, nil
    local w, d, h = Placement.Size(item)
    local room = Config.Shells[Grid.inside.shell].size.h
    local last, box, near, top
    SendNUIMessage({ action = 'hints', keys = { { 'LMB', 'Place', true }, { 'Scroll', 'Rotate' }, { 'Ctrl', 'Free placement' }, { 'RMB', 'Cancel' } }, title = def.label })
    local result
    while not cancelled do
        Wait(0)
        if cancelled or not Grid.inside then break end -- the server may have put us out meanwhile
        for i = 1, #BLOCK do DisableControlAction(0, BLOCK[i], true) end
        local free = IsDisabledControlPressed(0, 36)
        local step = free and Config.Placement.rotateFree or Config.Placement.rotateSnap
        if IsDisabledControlJustPressed(0, 241) or IsDisabledControlJustPressed(0, 15) then heading = (heading + step) % 360 end
        if IsDisabledControlJustPressed(0, 242) or IsDisabledControlJustPressed(0, 14) then heading = (heading - step) % 360 end

        local cam, dir = camRay()
        local me = GetEntityCoords(ped)
        local base = def.cat == 'rack' and not def.immersion and not free and aimedColumn(cam, dir, o, ignore)
        if base then
            local s = Placement.StackOn(base)
            pos = { x = s.x, y = s.y, z = s.z, h = s.h, parent = s.parent }
        else
            local t = dir.z < -0.05 and (o.z - cam.z) / dir.z or 6.0
            local x, y = cam.x + dir.x * t, cam.y + dir.y * t
            -- stay within arm's reach of the player, with a little air to the server limit
            local dx, dy = x - me.x, y - me.y
            local len, reach = sqrt(dx * dx + dy * dy), Config.Distance.place - 1.0
            if len > reach then x, y = me.x + dx / len * reach, me.y + dy / len * reach end
            x, y = x - o.x, y - o.y
            if not free then x, y = snap(x, Config.Placement.grid), snap(y, Config.Placement.grid) heading = snap(heading, Config.Placement.rotateSnap) % 360 end
            pos = { x = x, y = y, z = 0.0, h = heading }
        end
        if Catalog.Cat[def.cat].wall then
            local wl = Placement.OnWall(Grid.inside.shell, item, pos.x, pos.y)
            pos = { x = wl.x, y = wl.y, z = wl.z, h = wl.h }
        end
        SetEntityCoordsNoOffset(ent, o.x + pos.x, o.y + pos.y, o.z + pos.z, false, false, false)
        SetEntityHeading(ent, pos.h)
        valid, why = Placement.Check(Grid.inside.shell, World.list, item, pos, ignore)
        -- corners and neighbours only change when the preview does
        local key = ('%.3f|%.3f|%.3f|%.1f'):format(pos.x, pos.y, pos.z, pos.h)
        if key ~= last then
            local bx, by = Placement.Centre(item, pos.x, pos.y, pos.h)
            last, box, near = key, Placement.Corners(bx, by, w, d, pos.h), aligned(pos, ignore)
            top = math.min(room, def.cat == 'rack' and max(pos.z + h, h * 3) or pos.z + h + 0.6)
        end
        guides(o, pos, box, top, near, cam, valid == true)
        if valid then SetEntityDrawOutlineColor(8, 175, 162, 255) why = pos.parent and 'Stacked on ' .. (base.name or 'rack') or near[1] and 'In line with ' .. (near[1].name or Catalog.Items[near[1].item].label) or nil else SetEntityDrawOutlineColor(229, 72, 77, 255) end
        local line = (valid and '1' or '0') .. (why or '')
        if line ~= shown then shown = line SendNUIMessage({ action = 'hintState', ok = valid == true, text = why }) end

        if IsDisabledControlJustPressed(0, 24) or IsDisabledControlJustPressed(0, 191) or IsDisabledControlJustPressed(0, 201) then
            if valid then result = pos break end
            Grid.Toast('warning', nil, why, 2500)
        elseif IsDisabledControlJustPressed(0, 25) or IsDisabledControlJustPressed(0, 177) or IsDisabledControlJustPressed(0, 202) then
            break
        end
        if IsEntityDead(ped) or not Grid.inside then break end
    end
    SetEntityDrawOutline(ent, false)
    DeleteEntity(ent)
    if own and DoesEntityExist(own) then ResetEntityAlpha(own) end
    SendNUIMessage({ action = 'hints' })
    Ghost.active = false
    return result
end

function Ghost.Place(item, serial)
    CreateThread(function()
        local pos = run(item, 0.0)
        if pos and Grid.Try('place', { serial = serial, pos = pos }) then Grid.Toast('success', nil, Catalog.Items[item].label .. ' placed') end
    end)
end

function Ghost.Move(id)
    CreateThread(function()
        local e = World.list[id]
        if not e or not Grid.Try('move:check', { equip = id }) then return end
        local pos = run(e.item, e.h, id)
        if pos then Grid.Try('move', { equip = id, pos = pos }) end
    end)
end
