World = {}
Preview = { isActive = false }
Uniform = {}

local SCAN_INTERVAL = 500
local ICONS = {
    boss = 'fa-solid fa-briefcase', stash = 'fa-solid fa-box-open', wardrobe = 'fa-solid fa-shirt', duty = 'fa-solid fa-user-clock',
}
local VERBS = { boss = 'Open', stash = 'Open', wardrobe = 'Open', duty = 'Use' }

local points = {}   -- everything the server knows
local spawned = {}  -- [pointId] = entity
local zones = {}    -- [pointId] = target zone handle
local nearby = {}   -- points close enough to draw or prompt this scan
local me = { job = nil, grade = 0, canOpen = false, onDuty = false, accent = Config.theme.accentTriplet }

--[[ Models -----------------------------------------------------------------]]

function World.loadModel(name)
    local model = GetHashKey(name)
    if not IsModelInCdimage(model) then return nil end
    RequestModel(model)
    local deadline = GetGameTimer() + 5000
    while not HasModelLoaded(model) do
        if GetGameTimer() > deadline then return nil end
        Wait(10)
    end
    return model
end

function World.spawn(mode, name, coords, heading, scenario)
    local model = World.loadModel(name)
    if not model then return nil end
    local entity
    if mode == 'npc' then
        entity = CreatePed(4, model, coords.x, coords.y, coords.z - 1.0, heading, false, false)
        SetBlockingOfNonTemporaryEvents(entity, true)
        SetPedFleeAttributes(entity, 0, false)
        SetPedDiesWhenInjured(entity, false)
        if scenario and scenario ~= '' then TaskStartScenarioInPlace(entity, scenario, 0, true) end
    else
        entity = CreateObjectNoOffset(model, coords.x, coords.y, coords.z, false, false, false)
        SetEntityHeading(entity, heading)
    end
    SetModelAsNoLongerNeeded(model)
    SetEntityInvincible(entity, true)
    FreezeEntityPosition(entity, true)
    return entity
end

--[[ Points -----------------------------------------------------------------]]

local function canUse(point)
    if point.job ~= me.job or me.grade < point.minGrade then return false end
    return point.kind ~= 'boss' or me.canOpen
end

local function use(point)
    TriggerServerEvent('bossmenu:usePoint', point.id)
end

local function toOption(point)
    return {
        name = 'bossmenu_' .. point.id, icon = ICONS[point.kind], label = point.label,
        onSelect = function() use(point) end,
    }
end

local function despawn(point)
    local entity = spawned[point.id]
    if not entity then return end
    spawned[point.id] = nil
    if Target.available and canUse(point) then pcall(Target.removeEntity, entity, toOption(point)) end
    if DoesEntityExist(entity) then DeleteEntity(entity) end
end

local function clearAll()
    for _, point in ipairs(points) do despawn(point) end
    for _, handle in pairs(zones) do pcall(Target.removeZone, handle) end
    zones, nearby = {}, {}
    Nui.hints(nil)
end

local function addZones()
    if not Target.available then return end
    for _, point in ipairs(points) do
        if point.mode == 'target' and canUse(point) then
            zones[point.id] = Target.addZone('bossmenu_' .. point.id, vector3(point.x, point.y, point.z), point.radius, toOption(point))
        end
    end
end

RegisterNetEvent('bossmenu:points', function(list)
    clearAll()
    points = list
    addZones()
end)

--- Swaps the interaction options without respawning anything, so NPCs do not flicker on every rank change.
local function setAccess(state)
    for _, point in ipairs(points) do
        local entity = spawned[point.id]
        if entity and Target.available and canUse(point) then pcall(Target.removeEntity, entity, toOption(point)) end
    end
    for _, handle in pairs(zones) do pcall(Target.removeZone, handle) end
    zones, nearby = {}, {}
    me = state
    addZones()
    for _, point in ipairs(points) do
        local entity = spawned[point.id]
        if entity and Target.available and canUse(point) then Target.addEntity(entity, toOption(point)) end
    end
end

RegisterNetEvent('bossmenu:self', setAccess)

local function isEntityMode(point) return point.mode == 'npc' or point.mode == 'prop' end

--- Zones and entities get a target option when a target script runs. Everything else uses a key prompt.
local function needsPrompt(point)
    return point.mode == 'marker' or not Target.available
end

local function scan()
    local coords, close = GetEntityCoords(PlayerPedId()), {}
    for _, point in ipairs(points) do
        local distance = #(coords - vector3(point.x, point.y, point.z))
        if isEntityMode(point) then
            if distance > Config.points.spawnDistance then
                despawn(point)
            elseif not spawned[point.id] then
                local list = points
                local entity = World.spawn(point.mode, point.model, point, point.heading, point.scenario)
                if list ~= points then -- the point list was replaced while the model loaded
                    if entity then DeleteEntity(entity) end
                    return
                end
                spawned[point.id] = entity
                if entity and Target.available and canUse(point) then Target.addEntity(entity, toOption(point)) end
            end
        end
        if distance <= Config.points.markerDistance and needsPrompt(point) and canUse(point) then close[#close + 1] = point end
    end
    nearby = close
end

local function drawPoint(point, distance)
    if isEntityMode(point) or distance > Config.points.markerDistance then return end
    local red, green, blue = me.accent:match('(%d+) (%d+) (%d+)')
    DrawMarker(Config.points.markerType, point.x, point.y, point.z, 0.0, 0.0, 0.0, 0.0, 180.0, 0.0, 0.3, 0.3, 0.3,
        tonumber(red), tonumber(green), tonumber(blue), 170, false, true, 2, false, nil, nil, false)
end

local function updateNearby()
    local coords, closest, closestDistance = GetEntityCoords(PlayerPedId()), nil, nil
    for _, point in ipairs(nearby) do
        local distance = #(coords - vector3(point.x, point.y, point.z))
        drawPoint(point, distance)
        if distance <= Config.interactDistance and distance < (closestDistance or math.huge) then
            closest, closestDistance = point, distance
        end
    end
    if not closest or Nui.isOpen or Placement.isActive then return Nui.hints(nil) end
    Nui.hints({ { key = 'E', label = ('%s %s'):format(VERBS[closest.kind], closest.label), primary = true } })
    if IsControlJustReleased(0, Config.points.interactKey) then use(closest) end
end

CreateThread(function()
    Target.init()
    while true do
        scan()
        if Nui.isOpen and IsEntityDead(PlayerPedId()) then Nui.close() end
        Wait(SCAN_INTERVAL)
    end
end)

CreateThread(function()
    while true do
        if #nearby == 0 then
            Nui.hints(Placement.isActive and Placement.hints or nil)
            Wait(250)
        else
            if not Placement.isActive then updateNearby() end
            Wait(0)
        end
    end
end)

--[[ Uniforms ---------------------------------------------------------------]]

-- Civilian clothes are remembered when the first uniform goes on, whatever clothing script the server runs.
local civilian

function Uniform.wear(outfit)
    civilian = civilian or Clothing.capture()
    Clothing.wear(outfit)
end

function Uniform.takeOff()
    if not civilian then return false end
    Clothing.wear(civilian)
    civilian = nil
    return true
end

--[[ Character preview camera -----------------------------------------------]]

local VIEWS = {
    full = { height = 0.05, distance = 2.6 }, head = { height = 0.65, distance = 0.9 },
    body = { height = 0.25, distance = 1.4 }, legs = { height = -0.55, distance = 1.5 },
}
local camera, original, startHeading

local function placeCamera(view)
    local ped = PlayerPedId()
    local coords = GetEntityCoords(ped)
    local angle = math.rad(startHeading)
    local forward = vector3(-math.sin(angle), math.cos(angle), 0.0)
    local side = vector3(math.cos(angle), math.sin(angle), 0.0)
    local position = coords + forward * view.distance + vector3(0.0, 0.0, view.height)
    -- aim beside the character so they stand clear of the editor panel
    local aim = coords + side * (view.distance * 0.22) + vector3(0.0, 0.0, view.height)
    SetCamCoord(camera, position.x, position.y, position.z)
    PointCamAtCoord(camera, aim.x, aim.y, aim.z)
end

function Preview.start()
    if Preview.isActive then return end
    Preview.isActive = true
    local ped = PlayerPedId()
    original, startHeading = Clothing.capture(), GetEntityHeading(ped)
    ClearPedTasksImmediately(ped)
    FreezeEntityPosition(ped, true)
    camera = CreateCamWithParams('DEFAULT_SCRIPTED_CAMERA', 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 40.0, false, 0)
    placeCamera(VIEWS.full)
    SetCamActive(camera, true)
    RenderScriptCams(true, true, 400, true, true)
end

function Preview.setView(name)
    if Preview.isActive then placeCamera(VIEWS[name] or VIEWS.full) end
end

function Preview.rotate(delta)
    if not Preview.isActive then return end
    local ped = PlayerPedId()
    SetEntityHeading(ped, (GetEntityHeading(ped) + math.max(-90.0, math.min(90.0, delta))) % 360.0)
end

--- Always puts the character back exactly as they were before the preview.
function Preview.stop()
    if not Preview.isActive then return end
    Preview.isActive = false
    local ped = PlayerPedId()
    Clothing.preview(original)
    SetEntityHeading(ped, startHeading)
    FreezeEntityPosition(ped, false)
    RenderScriptCams(false, true, 300, true, true)
    DestroyCam(camera, false)
    camera, original = nil, nil
end

--[[ Session ----------------------------------------------------------------]]

local function announce() TriggerServerEvent('bossmenu:ready') end

RegisterNetEvent('esx:playerLoaded', announce)
RegisterNetEvent('QBCore:Client:OnPlayerLoaded', announce)

-- covers a resource restart while players are already in the world
CreateThread(function()
    while not NetworkIsSessionStarted() do Wait(500) end
    Wait(1000)
    announce()
end)

local function logOut()
    Nui.close()
    setAccess({ job = nil, grade = 0, canOpen = false, onDuty = false, accent = Config.theme.accentTriplet })
    civilian = nil
end
RegisterNetEvent('QBCore:Client:OnPlayerUnload', logOut)
RegisterNetEvent('esx:onPlayerLogout', logOut)

-- inventories that still open stashes by event
RegisterNetEvent('bossmenu:openEventStash', function(id, slots, weight)
    TriggerServerEvent('inventory:server:OpenInventory', 'stash', id, { maxweight = weight, slots = slots })
    TriggerEvent('inventory:client:SetCurrentStash', id)
end)

AddEventHandler('onResourceStop', function(resource)
    if resource ~= GetCurrentResourceName() then return end
    Preview.stop()
    Placement.cancel()
    clearAll()
    if Nui.isOpen then SetNuiFocus(false, false) end
end)
