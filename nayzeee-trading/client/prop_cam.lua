-- Placed laptops: surface-snapped placement, streaming, interaction and the screen camera.

local LAPTOP, CAMERA = Config.Laptop, Config.Camera
local BLOCKED = { 14, 15, 16, 17, 24, 25, 37, 44, 140, 141, 142, 257, 263 }
local KEY_USE, KEY_PICKUP, KEY_LID, KEY_POWER, KEY_CANCEL, KEY_AIM, KEY_FINE, SCROLL_UP, SCROLL_DOWN = 38, 47, 74, 311, 177, 25, 21, 15, 14
local TEAL, RED = { 8, 175, 162 }, { 229, 72, 77 }

local modelName, model   -- resolved once: custom asset or fallback
local laptops, identity = {}, nil   -- id -> { id, owner, coords, rotation, open, on, entity, lid, angle }
local using, camera, radarWasHidden, swayOn = nil, nil, false, CAMERA.sway

local function resolveModel()
    if model then return end
    modelName = LAPTOP.model
    if not Config.LaptopModels[modelName] or not IsModelInCdimage(joaat(modelName)) then modelName = LAPTOP.fallbackModel end
    model = Config.LaptopModels[modelName]
end

-- ── lid & power ─────────────────────────────────────────────────

local spawnLaptop, despawnLaptop   -- defined with streaming below

-- 0 = open as modelled, hingeAngle = shut
local function poseLid(entity, lid, angle)
    local h = model.lid.hinge
    AttachEntityToEntity(lid, entity, 0, h.x, h.y, h.z, angle, 0.0, 0.0, false, false, true, false, 2, true)
end

-- Creates the base and, for models that have one, the lid.
local function createParts(coords, on, angle)
    local baseHash = joaat(not on and model.off or modelName)
    lib.requestModel(baseHash)
    local entity, lid = CreateObjectNoOffset(baseHash, coords.x, coords.y, coords.z, false, false, false), nil
    SetModelAsNoLongerNeeded(baseHash)
    if model.lid then
        local lidHash = joaat(on and model.lid.model or model.lid.off)
        lib.requestModel(lidHash)
        lid = CreateObjectNoOffset(lidHash, coords.x, coords.y, coords.z, false, false, false)
        SetModelAsNoLongerNeeded(lidHash)
        poseLid(entity, lid, angle)
    end
    return entity, lid
end

local function restAngle(laptop) return laptop.open and 0.0 or model.hingeAngle end

local function swingLid(laptop)
    if not laptop.lid or laptop.swinging then return end
    laptop.swinging = true
    CreateThread(function()
        local from, started = laptop.angle, GetGameTimer()
        local target = restAngle(laptop)
        while laptop.lid and DoesEntityExist(laptop.lid) do
            if restAngle(laptop) ~= target then from, target, started = laptop.angle, restAngle(laptop), GetGameTimer() end
            local t = math.min(1.0, (GetGameTimer() - started) / LAPTOP.lidTime)
            laptop.angle = from + (target - from) * (t * t * (3.0 - 2.0 * t))
            poseLid(laptop.entity, laptop.lid, laptop.angle)
            if t >= 1.0 then break end
            Wait(0)
        end
        laptop.swinging = nil
    end)
end

-- The lit and unlit looks are different models, so a power change swaps both parts.
-- Loading takes a moment; the loop catches changes that arrive meanwhile.
local function syncPower(laptop)
    if laptop.swapping then return end
    laptop.swapping = true
    while laptop.entity and laptop.shownOn ~= laptop.on do
        local old = { entity = laptop.entity, lid = laptop.lid, options = laptop.options }
        spawnLaptop(laptop)
        despawnLaptop(old)
    end
    laptop.swapping = nil
end

RegisterNetEvent('trading:props:state', function(d)
    local laptop = laptops[d.id]
    if not laptop then return end
    laptop.open, laptop.on, laptop.version = d.open, d.on, (laptop.version or 0) + 1
    if not laptop.entity then return end
    swingLid(laptop)
    syncPower(laptop)
end)

local function reach()
    lib.requestAnimDict('mp_common')
    TaskPlayAnim(PlayerPedId(), 'mp_common', 'givetake1_a', 4.0, 2.0, 900, 48, 0, false, false, false)
    RemoveAnimDict('mp_common')
end

-- action: 'open' | 'close' | 'on' | 'off'
local function setState(laptop, action)
    local done, why = lib.callback.await('trading:props:state', false, laptop.id, action)
    if done then Terminal.sound(action == 'on' and 'powerOn' or action == 'off' and 'powerOff' or 'lid') else Terminal.notify(why or 'That did not work', 'error') end
    return done
end

local function operate(laptop, action)
    if Terminal.busy or not laptop.entity then return end
    Terminal.busy = true
    TaskTurnPedToFaceEntity(PlayerPedId(), laptop.entity, 300)
    Wait(250)
    reach()
    Wait(350)
    setState(laptop, action)
    Terminal.busy = false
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
    Terminal.show('laptop', boot, frame, function(power)
        if power == 'off' then setState(laptop, 'off') end
        zoomOut()
        if power == 'close' then reach() setState(laptop, 'close') end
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
    local ghost, ghostLid = createParts(GetEntityCoords(ped), false, model.hingeAngle)
    SetEntityDrawOutlineShader(1)
    for _, part in ipairs({ ghost, ghostLid }) do
        SetEntityCollision(part, false, false)
        SetEntityAlpha(part, 200, false)
        SetEntityDrawOutline(part, true)
    end
    FreezeEntityPosition(ghost, true)

    local lift = -GetModelDimensions(GetEntityModel(ghost)).z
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
    if ghostLid then DeleteEntity(ghostLid) end
    DeleteEntity(ghost)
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

-- The next sensible step for a laptop: lift the lid, press power, then sit down.
local function advance(laptop)
    if not laptop.open and model.lid then return operate(laptop, 'open') end
    if not laptop.on then return operate(laptop, 'on') end
    if not laptop.open then return operate(laptop, 'open') end
    useLaptop(laptop)
end

-- Item use: work on your own laptop if you are standing at it, otherwise place a new one.
local function useItem()
    if Terminal.busy then return end
    local here = GetEntityCoords(PlayerPedId())
    for _, laptop in pairs(laptops) do
        if laptop.entity and laptop.owner == identity and #(here - laptop.coords) <= LAPTOP.reuseRange then return advance(laptop) end
    end
    placeLaptop()
end

RegisterNetEvent('trading:useLaptopItem', useItem)
exports('useLaptop', useItem)

-- ── streaming ───────────────────────────────────────────────────

-- Everything a player can do to a laptop, in the order it is offered.
local ACTIONS = {
    { id = 'use', key = 'E', control = KEY_USE, icon = 'chart-line', label = 'Use laptop', show = function(l) return l.open and l.on end, run = useLaptop },
    { id = 'open', key = 'E', control = KEY_USE, icon = 'laptop', label = 'Open laptop', show = function(l) return not l.open and model.lid ~= nil end, run = function(l) operate(l, 'open') end },
    { id = 'on', key = 'E', control = KEY_USE, icon = 'power-off', label = 'Turn on', show = function(l) return not l.on and (l.open or not model.lid) end, run = function(l) operate(l, 'on') end },
    { id = 'off', key = 'K', control = KEY_POWER, icon = 'power-off', label = 'Turn off', show = function(l) return l.open and l.on end, run = function(l) operate(l, 'off') end },
    { id = 'close', key = 'H', control = KEY_LID, icon = 'laptop', label = 'Close lid', show = function(l) return l.open and model.lid ~= nil end, run = function(l) operate(l, 'close') end },
    { id = 'pickup', key = 'G', control = KEY_PICKUP, icon = 'hand', label = 'Pick up laptop', show = canPickUp, run = pickUp },
}

local function targetOptions(laptop)
    local options, range = {}, LAPTOP.interactRange + 0.6
    for i, action in ipairs(ACTIONS) do
        options[i] = {
            name = 'trading_' .. action.id, icon = 'fa-solid fa-' .. action.icon, label = action.label, distance = range,
            canInteract = function() return not Terminal.busy and action.show(laptop) end,
            onSelect = function() action.run(laptop) end,
        }
    end
    return options
end

function spawnLaptop(laptop)
    resolveModel()
    laptop.angle = laptop.angle or (model.lid and restAngle(laptop) or 0.0)
    local on = laptop.on
    local entity, lid = createParts(laptop.coords, on, laptop.angle)
    if laptops[laptop.id] ~= laptop then   -- picked up while the model was loading
        if lid then DeleteEntity(lid) end
        return DeleteEntity(entity)
    end
    SetEntityRotation(entity, laptop.rotation.x, laptop.rotation.y, laptop.rotation.z, 2, false)
    FreezeEntityPosition(entity, true)
    laptop.entity, laptop.lid, laptop.options, laptop.shownOn = entity, lid, targetOptions(laptop), on
    Bridge.addEntityTarget(entity, laptop.options)
    if lid then Bridge.addEntityTarget(lid, laptop.options) end
end

function despawnLaptop(laptop)
    for _, part in pairs({ laptop.lid, laptop.entity }) do
        Bridge.removeEntityTarget(part, laptop.options)
        DeleteEntity(part)
    end
    laptop.entity, laptop.lid, laptop.angle = nil, nil, nil
end

local function addLaptop(d)
    laptops[d.id] = { id = d.id, owner = d.owner, coords = vec3(d.x, d.y, d.z), rotation = vec3(d.rx, d.ry, d.rz), open = d.open, on = d.on }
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
                    if laptop.entity and laptop.open and laptop.on and distance < Config.ScreenPreview.range then visible[laptop.entity] = true end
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
                local keys, choices, version = {}, {}, laptop and laptop.version
                for _, action in ipairs(laptop and ACTIONS or {}) do
                    if action.show(laptop) then
                        choices[#choices + 1] = action
                        keys[#keys + 1] = { action.key, action.label, #keys == 0 }
                    end
                end
                if not laptop then keys[1] = { 'E', label, true } end
                Terminal.hint(keys)
                while not Terminal.busy and #(GetEntityCoords(PlayerPedId()) - at) <= range and (not laptop or laptop.version == version) do
                    local chosen
                    for _, action in ipairs(choices) do if IsControlJustPressed(0, action.control) then chosen = action break end end
                    if chosen or (not laptop and IsControlJustPressed(0, KEY_USE)) then
                        Terminal.hint(false)
                        if chosen then chosen.run(laptop) else Terminal.useFixed() end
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
    for _, laptop in pairs(laptops) do
        if laptop.lid then DeleteEntity(laptop.lid) end
        if laptop.entity then DeleteEntity(laptop.entity) end
    end
    if using then FreezeEntityPosition(PlayerPedId(), false) end
    if camera then
        RenderScriptCams(false, false, 0, true, true)
        DestroyCam(camera, false)
        DisplayRadar(true)
    end
end)
