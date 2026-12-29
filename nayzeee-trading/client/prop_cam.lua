-- Placed laptops: surface-snapped placement, streaming, interaction and the screen camera.

local LAPTOP, CAMERA = Config.Laptop, Config.Camera
local BLOCKED = { 14, 15, 16, 17, 24, 25, 37, 44, 140, 141, 142, 257, 263 }
local KEY_USE, KEY_PICKUP, KEY_CANCEL, KEY_AIM, KEY_FINE, SCROLL_UP, SCROLL_DOWN = 38, 47, 177, 25, 21, 15, 14
local TEAL, RED = { 8, 175, 162 }, { 229, 72, 77 }

local modelName, modelHash, model   -- resolved once: custom asset or fallback
local laptops, identity = {}, nil   -- id -> { id, owner, coords, rotation, entity }
local using, camera, radarWasHidden, swayOn = nil, nil, false, CAMERA.sway

local function resolveModel()
    if model then return end
    modelName = LAPTOP.model
    if not Config.LaptopModels[modelName] or not IsModelInCdimage(joaat(modelName)) then modelName = LAPTOP.fallbackModel end
    modelHash, model = joaat(modelName), Config.LaptopModels[modelName]
end

-- ── camera ──────────────────────────────────────────────────────

-- Distance at which the screen exactly fills the view (times the margin), whatever the
-- aspect ratio, and the share of the viewport it then covers.
local function framing()
    local half = math.tan(math.rad(CAMERA.fov / 2))
    local aspect = GetAspectRatio(false)
    local byHeight = (model.screenHeight / 2) / half
    local byWidth = (model.screenWidth / 2) / (half * aspect)
    local distance = math.max(byHeight, byWidth) * CAMERA.margin
    return distance, { w = byWidth / distance, h = byHeight / distance }
end

local function setSway(on)
    swayOn = on
    if not camera then return end
    if on then ShakeCam(camera, 'HAND_SHAKE', CAMERA.swayAmount) else StopCamShaking(camera, true) end
end

Terminal.onCamera(function(data) setSway(data.sway == true) end)

local function zoomIn(entity)
    local distance, frame = framing()
    local normal = norm(model.screenNormal)
    local c, n = model.screenCenterOffset, model.screenCenterOffset + normal * distance
    local eye = GetOffsetFromEntityInWorldCoords(entity, n.x, n.y, n.z)
    local target = GetOffsetFromEntityInWorldCoords(entity, c.x, c.y, c.z)
    local from, rotation = GetGameplayCamCoord(), GetGameplayCamRot(2)

    local start = CreateCamWithParams('DEFAULT_SCRIPTED_CAMERA', from.x, from.y, from.z, rotation.x, rotation.y, rotation.z, GetGameplayCamFov(), true, 2)
    camera = CreateCamWithParams('DEFAULT_SCRIPTED_CAMERA', eye.x, eye.y, eye.z, 0.0, 0.0, 0.0, CAMERA.fov, false, 2)
    PointCamAtCoord(camera, target.x, target.y, target.z)
    SetCamNearClip(camera, 0.01)
    RenderScriptCams(true, false, 0, true, true)
    SetCamActiveWithInterp(camera, start, CAMERA.duration, CAMERA.ease, CAMERA.ease)
    radarWasHidden = IsRadarHidden()
    DisplayRadar(false)
    Wait(CAMERA.duration)
    DestroyCam(start, false)
    if swayOn then setSway(true) end
    return frame
end

local function zoomOut()
    if not camera then return end
    StopCamShaking(camera, true)
    RenderScriptCams(false, true, CAMERA.duration, true, true)
    Wait(CAMERA.duration)
    DestroyCam(camera, false)
    camera = nil
    if not radarWasHidden then DisplayRadar(true) end
end

-- ── using a laptop ──────────────────────────────────────────────

-- Screen light on the player's face, and a safety exit if they die at the desk.
local function useLoop(laptop, ped)
    local glow, c = CAMERA.glow, model.screenCenterOffset + norm(model.screenNormal) * 0.18
    local light = GetOffsetFromEntityInWorldCoords(laptop.entity, c.x, c.y, c.z)
    while using == laptop.id do
        DrawLightWithRange(light.x, light.y, light.z, glow.r, glow.g, glow.b, glow.range, glow.intensity)
        if IsEntityDead(ped) then Terminal.requestClose() end
        Wait(0)
    end
end

local function useLaptop(laptop)
    if Terminal.busy or not laptop.entity then return end
    Terminal.busy = true
    local ped, entity = PlayerPedId(), laptop.entity

    local stand = GetOffsetFromEntityInWorldCoords(entity, LAPTOP.standOffset.x, LAPTOP.standOffset.y, LAPTOP.standOffset.z)
    TaskGoStraightToCoord(ped, stand.x, stand.y, GetEntityCoords(ped).z, 1.0, LAPTOP.walkTimeout, GetEntityHeading(entity), 0.05)
    local deadline = GetGameTimer() + LAPTOP.walkTimeout
    while GetGameTimer() < deadline and #(GetEntityCoords(ped).xy - stand.xy) > 0.3 do Wait(50) end

    -- walk first, so the server's distance check sees the final position
    local boot, why = Terminal.prepare('laptop', laptop.id)
    if not boot then
        Terminal.busy = false
        ClearPedTasks(ped)
        return Terminal.notify(why, 'error')
    end

    TaskTurnPedToFaceEntity(ped, entity, 400)
    Wait(300)
    lib.requestAnimDict(LAPTOP.anim.dict)
    TaskPlayAnim(ped, LAPTOP.anim.dict, LAPTOP.anim.clip, 3.0, 3.0, -1, 1, 0, false, false, false)
    FreezeEntityPosition(ped, true)
    using = laptop.id
    CreateThread(function() useLoop(laptop, ped) end)

    local frame = zoomIn(entity)
    Terminal.show('laptop', boot, frame, function()
        zoomOut()
        using = nil
        FreezeEntityPosition(ped, false)
        StopAnimTask(ped, LAPTOP.anim.dict, LAPTOP.anim.clip, 2.0)
        RemoveAnimDict(LAPTOP.anim.dict)
        Terminal.busy = false
    end)
end

local function playOnce(clip)
    lib.requestAnimDict('pickup_object')
    TaskPlayAnim(PlayerPedId(), 'pickup_object', clip, 5.0, 1.5, 1000, 48, 0, false, false, false)
    RemoveAnimDict('pickup_object')
end

local function pickUp(laptop)
    if Terminal.busy or not laptop.entity then return end
    Terminal.busy = true
    TaskTurnPedToFaceEntity(PlayerPedId(), laptop.entity, 400)
    Wait(350)
    playOnce('pickup_low')
    Wait(700)
    local taken, why = lib.callback.await('trading:props:pickup', false, laptop.id)
    if not taken then Terminal.notify(why or 'Could not pick it up', 'error') end
    Terminal.busy = false
end

local function canPickUp(laptop) return LAPTOP.anyoneCanPickup or laptop.owner == identity end

-- ── placement ───────────────────────────────────────────────────

local function raycast(ignore)
    local origin, rotation = GetGameplayCamCoord(), GetGameplayCamRot(2)
    local pitch, yaw = math.rad(rotation.x), math.rad(rotation.z)
    local flat = math.abs(math.cos(pitch))
    local reach = origin + vec3(-math.sin(yaw) * flat, math.cos(yaw) * flat, math.sin(pitch)) * (LAPTOP.placeDistance + 8.0)
    local ray = StartExpensiveSynchronousShapeTestLosProbe(origin.x, origin.y, origin.z, reach.x, reach.y, reach.z, 1 | 16, ignore, 4)
    local _, hit, point, normal = GetShapeTestResult(ray)
    return hit == 1, point, normal
end

-- Rotation (order 2) that lies flat on a surface while keeping the chosen yaw.
local function surfaceRotation(normal, heading)
    local yaw = math.rad(heading)
    local forward = vec3(-math.sin(yaw), math.cos(yaw), 0.0)
    forward = norm(forward - normal * dot(forward, normal))
    local right = cross(forward, normal)
    return vec3(math.deg(math.asin(forward.z)), math.deg(math.atan(-right.z, normal.z)), math.deg(math.atan(-forward.x, forward.y)))
end

local function placeLaptop()
    if Terminal.busy then return end
    Terminal.busy = true
    resolveModel()
    local ped = PlayerPedId()
    lib.requestModel(modelHash)
    local ghost = CreateObjectNoOffset(modelHash, GetEntityCoords(ped), false, false, false)
    SetEntityCollision(ghost, false, false)
    SetEntityAlpha(ghost, 200, false)
    FreezeEntityPosition(ghost, true)
    SetEntityDrawOutlineShader(1)
    SetEntityDrawOutline(ghost, true)

    local lift = -GetModelDimensions(modelHash).z
    local heading, spot = GetEntityHeading(ped), nil
    Terminal.hint({ { 'E', 'Place', true }, { 'Scroll', 'Rotate' }, { 'Shift', 'Fine' }, { 'Backspace', 'Cancel' } })

    while true do
        for i = 1, #BLOCKED do DisableControlAction(0, BLOCKED[i], true) end
        local step = IsControlPressed(0, KEY_FINE) and 1.0 or LAPTOP.rotateStep
        if IsDisabledControlJustPressed(0, SCROLL_UP) then heading = (heading + step) % 360.0 end
        if IsDisabledControlJustPressed(0, SCROLL_DOWN) then heading = (heading - step) % 360.0 end

        local hit, point, normal = raycast(ped)
        local valid = hit and normal.z >= LAPTOP.maxSlope and #(GetEntityCoords(ped) - point) <= LAPTOP.placeDistance
        if hit then
            local up = valid and normal or vec3(0.0, 0.0, 1.0)
            local position, rotation = point + up * lift, surfaceRotation(up, heading)
            SetEntityCoordsNoOffset(ghost, position.x, position.y, position.z, false, false, false)
            SetEntityRotation(ghost, rotation.x, rotation.y, rotation.z, 2, false)
        end
        local color = valid and TEAL or RED
        SetEntityDrawOutlineColor(color[1], color[2], color[3], 255)

        if valid and IsControlJustPressed(0, KEY_USE) then
            local p, rotation = GetEntityCoords(ghost), GetEntityRotation(ghost, 2)
            spot = { x = p.x, y = p.y, z = p.z, rx = rotation.x, ry = rotation.y, rz = rotation.z }
            break
        end
        if IsControlJustPressed(0, KEY_CANCEL) or IsDisabledControlJustPressed(0, KEY_AIM) or IsEntityDead(ped) then break end
        Wait(0)
    end

    Terminal.hint(false)
    DeleteEntity(ghost)
    SetModelAsNoLongerNeeded(modelHash)
    if spot then
        TaskTurnPedToFaceCoord(ped, spot.x, spot.y, spot.z, 400)
        Wait(350)
        playOnce('putdown_low')
        Wait(600)
        local placed, why = lib.callback.await('trading:props:place', false, spot)
        if not placed then Terminal.notify(why or 'Could not place it', 'error') end
    end
    Terminal.busy = false
end

-- Item use: open your own laptop if you are standing at it, otherwise place a new one.
local function useItem()
    if Terminal.busy then return end
    local here = GetEntityCoords(PlayerPedId())
    for _, laptop in pairs(laptops) do
        if laptop.entity and laptop.owner == identity and #(here - laptop.coords) <= LAPTOP.reuseRange then return useLaptop(laptop) end
    end
    placeLaptop()
end

RegisterNetEvent('trading:useLaptopItem', useItem)
exports('useLaptop', useItem)

-- ── streaming ───────────────────────────────────────────────────

local function targetOptions(laptop)
    local range = LAPTOP.interactRange + 0.6
    return {
        { name = 'trading_use', icon = 'fa-solid fa-chart-line', label = 'Use laptop', distance = range,
            canInteract = function() return not Terminal.busy end, onSelect = function() useLaptop(laptop) end },
        { name = 'trading_pickup', icon = 'fa-solid fa-hand', label = 'Pick up laptop', distance = range,
            canInteract = function() return not Terminal.busy and canPickUp(laptop) end, onSelect = function() pickUp(laptop) end },
    }
end

local function spawnLaptop(laptop)
    resolveModel()
    lib.requestModel(modelHash)
    local entity = CreateObjectNoOffset(modelHash, laptop.coords.x, laptop.coords.y, laptop.coords.z, false, false, false)
    SetEntityRotation(entity, laptop.rotation.x, laptop.rotation.y, laptop.rotation.z, 2, false)
    FreezeEntityPosition(entity, true)
    SetModelAsNoLongerNeeded(modelHash)
    laptop.entity, laptop.options = entity, targetOptions(laptop)
    Bridge.addEntityTarget(entity, laptop.options)
end

local function despawnLaptop(laptop)
    Bridge.removeEntityTarget(laptop.entity, laptop.options)
    DeleteEntity(laptop.entity)
    laptop.entity = nil
end

local function addLaptop(d)
    laptops[d.id] = { id = d.id, owner = d.owner, coords = vec3(d.x, d.y, d.z), rotation = vec3(d.rx, d.ry, d.rz) }
end

RegisterNetEvent('trading:props:add', addLaptop)

RegisterNetEvent('trading:props:remove', function(id)
    local laptop = laptops[id]
    if not laptop then return end
    if using == id then Terminal.requestClose() end
    if laptop.entity then despawnLaptop(laptop) end
    laptops[id] = nil
end)

local function syncLaptops()
    local list, me = lib.callback.await('trading:props:list', false)
    identity = me
    for _, d in ipairs(list or {}) do if not laptops[d.id] then addLaptop(d) end end
end

RegisterNetEvent('esx:playerLoaded', syncLaptops)
RegisterNetEvent('QBCore:Client:OnPlayerLoaded', syncLaptops)

-- One distance check per second; nothing runs per frame unless a laptop screen is in view.
CreateThread(function()
    syncLaptops()
    while true do
        if next(laptops) then
            local here, visible = GetEntityCoords(PlayerPedId()), {}
            for _, laptop in pairs(laptops) do
                local distance = #(here - laptop.coords)
                if distance < LAPTOP.streamDistance then
                    if not laptop.entity then spawnLaptop(laptop) end
                    if distance < Config.ScreenPreview.range then visible[laptop.entity] = true end
                elseif laptop.entity and distance > LAPTOP.streamDistance + 10.0 then
                    despawnLaptop(laptop)
                end
            end
            ScreenPreview.update(visible, model)
        elseif model then
            ScreenPreview.update({}, model)
        end
        Wait(1000)
    end
end)

-- ── key prompts when no target resource is running ──────────────

local function nearestPrompt(here)
    for _, laptop in pairs(laptops) do
        if laptop.entity and #(here - laptop.coords) <= LAPTOP.interactRange then return laptop, laptop.coords, LAPTOP.interactRange end
    end
    for _, t in ipairs(Config.Terminals) do
        if #(here - t.coords) <= t.radius then return nil, t.coords, t.radius, t.label end
    end
end

if Bridge.target == 'none' then
    CreateThread(function()
        while true do
            local laptop, at, range, label
            if not Terminal.busy then laptop, at, range, label = nearestPrompt(GetEntityCoords(PlayerPedId())) end
            if at then
                local keys = { { 'E', laptop and 'Use laptop' or label, true } }
                if laptop and canPickUp(laptop) then keys[2] = { 'G', 'Pick up' } end
                Terminal.hint(keys)
                while not Terminal.busy and #(GetEntityCoords(PlayerPedId()) - at) <= range do
                    if IsControlJustPressed(0, KEY_USE) then
                        Terminal.hint(false)
                        if laptop then useLaptop(laptop) else Terminal.useFixed() end
                        break
                    end
                    if keys[2] and IsControlJustPressed(0, KEY_PICKUP) then
                        Terminal.hint(false)
                        pickUp(laptop)
                        break
                    end
                    Wait(0)
                end
                Terminal.hint(false)
            end
            Wait(at and 250 or 1000)
        end
    end)
end

AddEventHandler('onResourceStop', function(resource)
    if resource ~= GetCurrentResourceName() then return end
    for _, laptop in pairs(laptops) do if laptop.entity then DeleteEntity(laptop.entity) end end
    if using then FreezeEntityPosition(PlayerPedId(), false) end
    if camera then
        RenderScriptCams(false, false, 0, true, true)
        DestroyCam(camera, false)
        DisplayRadar(true)
    end
end)
