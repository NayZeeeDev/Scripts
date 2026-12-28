--[[
    nayzeee-cryptomining - sphere placement: sets the entrance of a facility by aiming at it. The sphere shows
    exactly the zone the server accepts. Runs per frame only while an admin is placing.
]]

Sphere = { active = false }

local rad, sin, cos, abs = math.rad, math.sin, math.cos, math.abs
local BLOCK = { 24, 25, 14, 15, 16, 17, 37, 38, 44, 45, 140, 141, 142, 143, 199, 200, 257, 263, 264, 241, 242, 177, 191, 201, 202 }
local REACH = 40.0
local cancelled

function Sphere.Cancel() cancelled = true end

local function ray(ped)
    local c, r = GetGameplayCamCoord(), GetGameplayCamRot(2)
    local z, x = rad(r.z), rad(r.x)
    local n = abs(cos(x))
    local to = vector3(c.x - sin(z) * n * REACH, c.y + cos(z) * n * REACH, c.z + sin(x) * REACH)
    local _, hit, at = GetShapeTestResult(StartExpensiveSynchronousShapeTestLosProbe(c.x, c.y, c.z, to.x, to.y, to.z, 1 + 16, ped, 4))
    if hit == 1 or hit == true then return at end
end

--- start: { h, r } of the current entrance. Returns { x, y, z, h, r } or nil when cancelled.
function Sphere.Place(start)
    if Sphere.active or Grid.inside then return nil end
    Sphere.active, cancelled = true, false
    local lim, ped = Config.Distance.entranceRadius, PlayerPedId()
    local r = math.max(lim[1], math.min(lim[2], tonumber(start.r) or Config.Distance.entrance))
    local h, own, pos, result, shown = tonumber(start.h) ~= 0 and tonumber(start.h) or GetEntityHeading(ped), false, nil, nil, nil
    SendNUIMessage({ action = 'hints', title = 'Entrance zone', keys = { { 'LMB', 'Set', true }, { 'Scroll', 'Size' }, { 'Ctrl + Scroll', 'Direction' }, { 'E', 'Around me' }, { 'RMB', 'Cancel' } } })
    while not cancelled do
        Wait(0)
        if cancelled or Grid.inside or IsEntityDead(ped) then break end
        for i = 1, #BLOCK do DisableControlAction(0, BLOCK[i], true) end
        if IsDisabledControlJustPressed(0, 38) then own = not own end
        if own then
            local p = GetEntityCoords(ped)
            pos = vector3(p.x, p.y, p.z)
        else
            local at = ray(ped)
            pos = at and vector3(at.x, at.y, at.z + 1.0) or nil -- hip height, like the position of a player
        end
        local turn = IsDisabledControlPressed(0, 36)
        local s = (IsDisabledControlJustPressed(0, 241) or IsDisabledControlJustPressed(0, 15)) and 1 or (IsDisabledControlJustPressed(0, 242) or IsDisabledControlJustPressed(0, 14)) and -1 or 0
        if s ~= 0 then if turn then h = (h + s * 7.5) % 360 else r = math.max(lim[1], math.min(lim[2], r + s * 0.25)) end end
        if pos then
            local d = r * 2.0
            DrawMarker(28, pos.x, pos.y, pos.z, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, r, r, r, 8, 175, 162, 60, false, false, 2, false, nil, nil, false)
            DrawMarker(28, pos.x, pos.y, pos.z, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.1, 0.1, 0.1, 8, 175, 162, 230, false, false, 2, false, nil, nil, false)
            DrawMarker(25, pos.x, pos.y, pos.z - 0.96, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, d, d, 1.0, 8, 175, 162, 200, false, false, 2, false, nil, nil, false)
            DrawLine(pos.x, pos.y, pos.z, pos.x - sin(rad(h)) * 1.6, pos.y + cos(rad(h)) * 1.6, pos.z, 255, 255, 255, 230)
        end
        local line = pos and ('Radius %.2f m, direction %d'):format(r, math.floor(h + 0.5) % 360) or 'Aim at the ground'
        if line ~= shown then shown = line SendNUIMessage({ action = 'hintState', ok = pos ~= nil, text = line }) end
        if IsDisabledControlJustPressed(0, 24) or IsDisabledControlJustPressed(0, 191) or IsDisabledControlJustPressed(0, 201) then
            if pos then result = { x = Sim.Round(pos.x, 2), y = Sim.Round(pos.y, 2), z = Sim.Round(pos.z, 2), h = Sim.Round(h, 1), r = Sim.Round(r, 2) } break end
        elseif IsDisabledControlJustPressed(0, 25) or IsDisabledControlJustPressed(0, 177) or IsDisabledControlJustPressed(0, 202) then
            break
        end
    end
    SendNUIMessage({ action = 'hints' })
    Sphere.active = false
    return result
end

-- The registry steps aside, and comes back with the new position
RegisterNUICallback('sphere', function(d, cb)
    if Nui.open ~= 'admin' then return cb({}) end
    if Grid.inside then Grid.Toast('warning', nil, 'Go outside first') return cb({}) end
    SetNuiFocus(false, false)
    CreateThread(function()
        Wait(150) -- the click on the button must not count as the first one
        local r = Sphere.Place(type(d) == 'table' and d or {})
        if Nui.open == 'admin' then SetNuiFocus(true, true) end
        cb(r or {})
    end)
end)
