--[[ Facilities: placement preview for crates and the laptop. The loop only exists while something is being placed. ]]

Ghost = { active = false }

local O, C = Config.Ops, Catalog
local floor, abs, rad, sin, cos, sqrt, max = math.floor, math.abs, math.rad, math.sin, math.cos, math.sqrt, math.max
local cancelled
local BLOCK = { 24, 25, 36, 14, 15, 16, 17, 21, 22, 37, 38, 44, 45, 140, 141, 142, 143, 199, 200, 257, 263, 264, 241, 242, 177, 191, 201, 202 }

function Ghost.Cancel() cancelled = true end

local function ray()
    local c, r = GetGameplayCamCoord(), GetGameplayCamRot(2)
    local z, x = rad(r.z), rad(r.x)
    local n = abs(cos(x))
    return c, vec3(-sin(z) * n, cos(z) * n, sin(x))
end
local function snap(v, s) return floor(v / s + 0.5) * s end
local function down(c) return IsDisabledControlJustPressed(0, c) end

--- The MK1 the player looks at, if another one may go on top
local function aimed(cam, dir, item, ignore)
    if not C.Items[item].stack then return nil end
    for i = 4, 70 do
        local t = i * 0.1
        local x, y, z = cam.x + dir.x * t - O.origin.x, cam.y + dir.y * t - O.origin.y, cam.z + dir.z * t - O.origin.z
        if z < 0 then return nil end
        for id, e in pairs(World.list) do
            if id ~= ignore and e.item == item and not e.parent and Fit.Distance(e, x, y) < 0.02 then
                local _, _, h = Fit.Size(item)
                if z <= h * 2 + 0.1 then local on = Fit.Child(World.list, id) if not on or on.id == ignore then return e end end
            end
        end
    end
end

local function box(corners, z, ok)
    local r, g, b = 8, 175, 162
    if not ok then r, g, b = 240, 180, 60 end
    for i = 1, 4 do
        local a, n = corners[i], corners[i % 4 + 1]
        local p, q = Site.World(a[1], a[2], z + 0.01), Site.World(n[1], n[2], z + 0.01)
        DrawLine(p.x, p.y, p.z, q.x, q.y, q.z, r, g, b, 230)
        DrawLine(p.x, p.y, p.z, p.x, p.y, p.z + 0.35, r, g, b, 120)
    end
end

local KEYS = { { 'LMB', 'Place', true }, { 'Scroll', 'Rotate' }, { 'Shift', 'Fine' }, { 'E', 'Fine movement' }, { 'RMB', 'Cancel' } }

--- check(pos) -> ok, reason, pos. where(cam, dir, heading, fine) -> pos. Returns the confirmed position or nil.
local function run(model, title, heading, where, check, footprint)
    if Ghost.active then return nil end
    Ghost.active, cancelled = true, false
    local hash = Site.Model(model)
    if not hash then Ghost.active = false UI.toast(nil, 'The model is not streamed.', 'error') return nil end
    local ped, at = PlayerPedId(), Site.World(0.0, 0.0, 0.0)
    local ent = CreateObjectNoOffset(hash, at.x, at.y, at.z, false, false, false)
    SetModelAsNoLongerNeeded(hash)
    SetEntityCollision(ent, false, false)
    FreezeEntityPosition(ent, true)
    SetEntityAlpha(ent, 200, false)
    SetEntityDrawOutline(ent, true)
    SendNUIMessage({ action = 'keys', title = title, keys = KEYS })
    local nudge, line, result = nil, nil, nil
    while not cancelled and Site.inside and not IsEntityDead(ped) do
        Wait(0)
        for i = 1, #BLOCK do DisableControlAction(0, BLOCK[i], true) end
        local fine = IsDisabledControlPressed(0, 21)
        local step = fine and 1.0 or Fit.turn
        if down(241) or down(15) then heading = (heading + step) % 360 end
        if down(242) or down(14) then heading = (heading - step) % 360 end
        local cam, dir = ray()
        local pos
        if down(38) then -- hold the spot and shift it with the movement keys
            nudge = not nudge and where(cam, dir, heading, true) or nil
            FreezeEntityPosition(ped, nudge ~= nil)
            Wait(0)
        end
        if nudge then
            for _, c in ipairs({ 30, 31, 32, 33, 34, 35, 46 }) do DisableControlAction(0, c, true) end
            local s = (fine and 0.15 or 0.6) * GetFrameTime()
            local z = rad(GetGameplayCamRot(2).z)
            local f = (IsDisabledControlPressed(0, 32) and s or 0) - (IsDisabledControlPressed(0, 33) and s or 0)
            local r = (IsDisabledControlPressed(0, 35) and s or 0) - (IsDisabledControlPressed(0, 34) and s or 0)
            nudge.x, nudge.y, nudge.h = nudge.x - sin(z) * f + cos(z) * r, nudge.y + cos(z) * f + sin(z) * r, heading
            nudge.parent, nudge.z = nil, nudge.parent and 0.0 or nudge.z
            pos = nudge
        else pos = where(cam, dir, heading, fine) end
        local ok, why, fixed = check(pos)
        pos = fixed or pos
        local w = Site.World(pos.x, pos.y, pos.z)
        SetEntityCoordsNoOffset(ent, w.x, w.y, w.z, false, false, false)
        SetEntityHeading(ent, pos.h)
        if ok then SetEntityDrawOutlineColor(8, 175, 162, 255) else SetEntityDrawOutlineColor(240, 180, 60, 255) end
        if footprint then box(footprint(pos), pos.z, ok) end
        local now = (ok and '1' or '0') .. (why or '')
        if now ~= line then line = now SendNUIMessage({ action = 'keysState', ok = ok, text = why or 'Ready to place' }) end
        if down(24) or down(191) or down(201) then
            if ok then result = { x = pos.x, y = pos.y, z = pos.z, h = pos.h, parent = pos.parent } break end
            UI.toast(nil, why, 'warning', 2500)
        elseif down(25) or down(177) or down(202) then break end
    end
    FreezeEntityPosition(ped, false)
    SetEntityDrawOutline(ent, false)
    DeleteEntity(ent)
    SendNUIMessage({ action = 'keys' })
    Ghost.active = false
    return result
end

local function floorSpot(item, ignore)
    return function(cam, dir, heading, fine)
        local base = aimed(cam, dir, item, ignore)
        if base and not fine then return Fit.StackOn(base) end
        local me = GetEntityCoords(PlayerPedId())
        local t = dir.z < -0.05 and (O.origin.z - cam.z) / dir.z or 6.0
        local x, y = cam.x + dir.x * t, cam.y + dir.y * t
        local dx, dy = x - me.x, y - me.y
        local len, reach = sqrt(dx * dx + dy * dy), O.distance.place - 1.0
        if len > reach then x, y = me.x + dx / len * reach, me.y + dy / len * reach end
        x, y = x - O.origin.x, y - O.origin.y
        if not fine then x, y = snap(x, Fit.grid), snap(y, Fit.grid) end
        return { x = x, y = y, z = 0.0, h = heading }
    end
end

local function place(item, heading, ignore)
    local w, d = Fit.Size(item)
    return run(C.Items[item].model, C.Items[item].label, heading, floorSpot(item, ignore), function(p)
        local ok, why = Fit.Check(Site.inside.shell, World.list, item, p, ignore)
        return ok, ok and p.parent and 'Stacked' or why
    end, function(p) return Fit.Corners(p.x, p.y, w, d, p.h) end)
end

function Ghost.Place(item)
    local me = Site.inside
    local pos = place(item, 0.0)
    if pos and Site.inside == me then
        Site.Anim('mini@repair', 'fixing_a_ped')
        local ok = UI.progress('Setting up ' .. C.Items[item].label, 3500)
        U.stopPed()
        if not ok then return end
        local r = Site.Try('place', { item = item, pos = pos })
        if r then Site.Sound('switch', 0.5) UI.toast(r.name, 'Installed and saved to this facility.', 'success') end
    end
end

function Ghost.Move(id)
    local e = World.list[id]
    if not e or not Site.Try('move:check', { id = id }) then return end
    World.Hide(id, true)
    local pos = place(e.item, e.h, id)
    World.Hide(id, false)
    if pos then Site.Try('move', { id = id, pos = pos }) end
end

--- The laptop slides over the desk top, wherever the player looks
function Ghost.Laptop()
    local d = Config.Shells[Site.inside.shell].desk
    local pos = run(C.Laptop.model, 'Laptop', d.h, function(cam, dir, heading)
        local t = dir.z < -0.02 and (O.origin.z + d.z - cam.z) / dir.z or 3.0
        return { x = cam.x + dir.x * t - O.origin.x, y = cam.y + dir.y * t - O.origin.y, z = d.z, h = heading }
    end, function(p)
        local on = Fit.Desk(Site.inside.shell, p.x, p.y, p.h)
        local me = GetEntityCoords(PlayerPedId())
        local far = #(me - Site.World(on.x, on.y, on.z))
        return far < 3.0, far >= 3.0 and 'Stand at the desk' or nil, on
    end)
    if pos and Site.Try('laptop:place', { x = pos.x, y = pos.y, h = pos.h }) then
        Site.Sound('switch', 0.4)
        UI.toast('Laptop ready', 'Use it to run the facility.', 'success')
    end
end
