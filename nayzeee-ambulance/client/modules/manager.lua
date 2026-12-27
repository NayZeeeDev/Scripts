--[[
    Department Manager window and the in-world placement tool.
    Preview: props show the real model, reception and pharmacy show a person, vehicles show the vehicle,
    everything else a see-through sphere. Beds get a lying patient so the height can be checked.
]]

local placing = false
local ACCENT, BAD = { 8, 175, 162 }, { 229, 87, 91 }

local function send(r) if type(r) == 'table' and r.ok then EMS.UI.Send('manager', 'state', r) end return r end
local function await(name, ...) return lib.callback.await(name, false, ...) end

local function open(tab)
    local r = await('ems:manager:open')
    if not r or not r.ok then return EMS.UI.Toast({ type = 'error', message = EMS.L(r and r.err or 'err.request') }) end
    r.tab = tab
    EMS.UI.Open('manager', r)
end
RegisterCommand(Config.Commands.manager, function() if not placing then open() end end, false)

EMS.UI.On('manager:dept', function(d) return await('ems:manager:dept', d) end)
EMS.UI.On('manager:deleteDept', function(d) return await('ems:manager:deleteDept', d.id) end)
EMS.UI.On('manager:deletePoint', function(d) return await('ems:manager:deletePoint', d.id) end)
EMS.UI.On('manager:goto', function(d) EMS.UI.Close('manager') return await('ems:manager:goto', d.id) end)
EMS.UI.On('manager:rename', function(d) return send(await('ems:manager:point', d)) end)

-- ── placement ───────────────────────────────────────────────────────────────

local function ghostOf(kind, def, at)
    local name = kind == 'npc' and def.ped or kind == 'vehicle' and def.vehicles[1] or kind == 'prop' and Config.Props[def.prop]
    if not name then return 0 end
    local e
    if kind == 'prop' then
        e = EMS.Props.Spawn(def.prop, at, { group = 'ghost', collision = false, alpha = 200 })
    else
        local hash = joaat(name)
        if not pcall(lib.requestModel, hash, 8000) then return 0 end
        e = kind == 'npc' and CreatePed(4, hash, at.x, at.y, at.z, 0.0, false, false) or CreateVehicle(hash, at.x, at.y, at.z, 0.0, false, false)
        SetModelAsNoLongerNeeded(hash)
        FreezeEntityPosition(e, true)
        SetEntityCollision(e, false, false)
        SetEntityInvincible(e, true)
        SetEntityAlpha(e, 170, false)
        if kind == 'npc' then SetBlockingOfNonTemporaryEvents(e, true) end
    end
    return e or 0
end

local function remove(e, kind)
    if not e or e == 0 then return end
    if kind == 'prop' then EMS.Props.Delete(e) elseif DoesEntityExist(e) then DeleteEntity(e) end
end

-- the lying preview on a bed
local function dummy(at)
    local hash = joaat('s_m_y_autopsy_01')
    if not pcall(lib.requestModel, hash, 8000) then return 0 end
    local e = CreatePed(4, hash, at.x, at.y, at.z, 0.0, false, false)
    SetModelAsNoLongerNeeded(hash)
    FreezeEntityPosition(e, true)
    SetEntityCollision(e, false, false)
    SetBlockingOfNonTemporaryEvents(e, true)
    SetEntityAlpha(e, 200, false)
    if lib.requestAnimDict('anim@gangops@morgue@table@', 4000) then TaskPlayAnim(e, 'anim@gangops@morgue@table@', 'body_search', 8.0, -8.0, -1, 1, 0.0, false, false, false) end
    return e
end

-- → { x, y, z, h, noProp } | nil
local function place(kind, def, title, start)
    placing = true
    local ped = PlayerPedId()
    local h, up, noProp = start or GetEntityHeading(ped), 0.0, false
    local here = GetEntityCoords(ped)
    local ghost = ghostOf(kind, def, here)
    local body = def.bed and dummy(here) or 0
    local lie = def.bed and Config.Attach.lie[def.prop == 'exam_bed' and 'exam' or def.prop == 'xray_table' and 'xray' or 'procedure']
    local hints = { { keys = { 'LMB' }, label = EMS.L('place.confirm') }, { keys = { 'Wheel' }, label = EMS.L('place.turn') }, { keys = { '↑', '↓' }, label = EMS.L('place.height') } }
    if def.bed then hints[#hints + 1] = { keys = { 'E' }, label = EMS.L('place.own_bed') } end
    hints[#hints + 1] = { keys = { 'X' }, label = EMS.L('place.cancel') }
    EMS.UI.Dock({ title = title, text = EMS.L('place.help'), hints = hints })
    local result, stopAt = nil, false
    while not stopAt do
        for _, c in ipairs({ 24, 25, 14, 15, 16, 17, 37, 38, 73, 140, 141, 142, 257, 263, 27, 172, 173 }) do DisableControlAction(0, c, true) end
        local from = GetGameplayCamCoord()
        local rot = GetGameplayCamRot(2)
        local rx, rz = math.rad(rot.x), math.rad(rot.z)
        local dir = vector3(-math.sin(rz) * math.cos(rx), math.cos(rz) * math.cos(rx), math.sin(rx))
        local to = from + dir * 14.0
        local ray = StartExpensiveSynchronousShapeTestLosProbe(from.x, from.y, from.z, to.x, to.y, to.z, 1 + 16, ped, 7)
        local _, hit, at, normal = GetShapeTestResult(ray)
        hit = hit == 1 or hit == true
        if hit and def.prop == 'tv_board' and math.abs(normal.z) < 0.5 then h = GetHeadingFromVector_2d(normal.x, normal.y) end      -- flat on the wall
        if not hit then at = from + dir * 6.0 end
        local fast = IsControlPressed(0, 21) and 3.0 or 1.0
        if IsDisabledControlJustPressed(0, 15) or IsDisabledControlJustPressed(0, 17) then h = (h + 5.0 * fast) % 360 end
        if IsDisabledControlJustPressed(0, 14) or IsDisabledControlJustPressed(0, 16) then h = (h - 5.0 * fast) % 360 end
        if IsDisabledControlPressed(0, 172) then up = math.min(3.0, up + GetFrameTime() * 0.4 * fast) end
        if IsDisabledControlPressed(0, 173) then up = math.max(-3.0, up - GetFrameTime() * 0.4 * fast) end
        if def.bed and IsDisabledControlJustPressed(0, 38) then
            noProp = not noProp
            if ghost ~= 0 then SetEntityVisible(ghost, not noProp, false) end
        end
        local z = at.z + up
        if ghost ~= 0 then
            SetEntityCoordsNoOffset(ghost, at.x, at.y, kind == 'npc' and z + 1.0 or kind == 'vehicle' and z + 0.5 or z, false, false, false)
            SetEntityHeading(ghost, h)
        end
        if body ~= 0 then
            -- on the script's own bed the body lies on its mattress; on a bed of the map it lies where you point
            SetEntityCoordsNoOffset(body, at.x, at.y, z + (noProp and 0.0 or lie.pos.z) + Config.Attach.lieLift, false, false, false)
            SetEntityHeading(body, h + lie.heading)
        end
        local c = hit and ACCENT or BAD
        if kind == 'marker' then
            DrawMarker(28, at.x, at.y, z + 0.6, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, def.radius, def.radius, 0.6, c[1], c[2], c[3], 70, false, false, 2, false, nil, nil, false)
        end
        if kind ~= 'prop' then DrawMarker(26, at.x, at.y, z + 0.04, 0.0, 0.0, 0.0, 0.0, 0.0, h, 0.7, 0.7, 0.5, c[1], c[2], c[3], 190, false, false, 2, false, nil, nil, false) end
        if IsDisabledControlJustPressed(0, 24) and hit then
            result = { x = at.x, y = at.y, z = (def.bed and noProp) and z - lie.pos.z or z, h = h, noProp = noProp }
            stopAt = true
        elseif IsDisabledControlJustPressed(0, 73) or IsControlJustPressed(0, 200) or EMS.Me().s ~= EMS.Const.HEALTHY then
            stopAt = true
        end
        Wait(0)
    end
    EMS.UI.Dock(nil)
    remove(ghost, kind)
    remove(body, 'npc')
    placing = false
    return result
end

-- d = { department, type, id?, label?, data?, h?, spawn = true (only the vehicle spawn spot) }
EMS.UI.On('manager:place', function(d)
    local def = Config.Points[d.type]
    if not def or placing then return { ok = false } end
    EMS.UI.Close('manager')
    CreateThread(function()
        Wait(200)
        local name = EMS.L('point.' .. d.type)
        d.data = type(d.data) == 'table' and d.data or {}
        local save = true
        if def.kind == 'vehicle' then
            -- two spots: where medics stand, then where the vehicle appears
            local desk = not d.spawnOnly and place('marker', { radius = 1.2 }, EMS.L('place.desk', name), d.h) or nil
            if desk then d.x, d.y, d.z, d.h = desk.x, desk.y, desk.z, desk.h end
            local spot = (desk or d.spawnOnly) and place('vehicle', def, EMS.L('place.vehicle', name), d.h)
            if spot then d.data.spawn = { x = spot.x, y = spot.y, z = spot.z, h = spot.h } else save = false end
        else
            local r = place(def.kind, def, EMS.L('place.point', name), d.h)
            if r then d.x, d.y, d.z, d.h, d.data.noProp = r.x, r.y, r.z, r.h, r.noProp or nil else save = false end
        end
        if save then
            local r = await('ems:manager:point', d)
            if not r or not r.ok then EMS.UI.Toast({ type = 'error', message = EMS.L(r and r.err or 'err.request') }) end
        end
        open({ dept = d.department, view = 'points' })
    end)
    return { ok = true }
end)

-- markers of every point while the manager's owner walks around with 'Show points'
local showing = false
EMS.UI.On('manager:show', function(d)
    showing = d.on == true
    if not showing then return end
    CreateThread(function()
        while showing do
            local pos, any = GetEntityCoords(PlayerPedId()), false
            for _, p in pairs(EMS.Points.All()) do
                if #(p.coords - pos) < 40.0 then
                    any = true
                    DrawMarker(28, p.coords.x, p.coords.y, p.coords.z + 0.1, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.18, 0.18, 0.18, 8, 175, 162, 170, false, false, 2, false, nil, nil, false)
                    local ok, x, y = GetScreenCoordFromWorldCoord(p.coords.x, p.coords.y, p.coords.z + 0.5)
                    if ok then
                        SetTextFont(4) SetTextScale(0.0, 0.32) SetTextCentre(true) SetTextOutline()
                        BeginTextCommandDisplayText('STRING')
                        AddTextComponentSubstringPlayerName(p.label or EMS.L('point.' .. p.type))
                        EndTextCommandDisplayText(x, y)
                    end
                end
            end
            Wait(any and 0 or 500)
        end
    end)
end)
