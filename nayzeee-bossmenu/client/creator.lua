-- Live placement for the job creator: aim, rotate, confirm. The menu hides meanwhile and comes back with the result.
Placement = { isActive = false }

local RAY_LENGTH = 25.0
local GHOST_ALPHA = 170
local CONTROL = { place = 38, cancel = 177, rotateUp = 15, rotateDown = 14, fine = 19 }
local BLOCKED = { 14, 15, 16, 17, 24, 25, 37, 44, 140, 141, 142, 177, 199, 200, 257 }

Placement.hints = {
    { key = 'E', label = 'Place', primary = true }, { key = 'Scroll', label = 'Rotate' },
    { key = 'Alt', label = 'Fine' }, { key = 'Back', label = 'Cancel' },
}

local ghost

local function aim(ignored)
    local origin, rotation = GetGameplayCamCoord(), GetGameplayCamRot(2)
    local pitch, yaw = math.rad(rotation.x), math.rad(rotation.z)
    local direction = vector3(-math.sin(yaw) * math.abs(math.cos(pitch)), math.cos(yaw) * math.abs(math.cos(pitch)), math.sin(pitch))
    local target = origin + direction * RAY_LENGTH
    local ray = StartExpensiveSynchronousShapeTestLosProbe(origin.x, origin.y, origin.z, target.x, target.y, target.z, 1 + 16, ignored, 4)
    local _, hasHit, coords = GetShapeTestResult(ray)
    return hasHit == 1 or hasHit == true, coords
end

local function createGhost(data)
    if data.mode ~= 'npc' and data.mode ~= 'prop' then return nil, true end
    local entity = World.spawn(data.mode, tostring(data.model), GetEntityCoords(PlayerPedId()), 0.0)
    if not entity then return nil, false end
    SetEntityAlpha(entity, GHOST_ALPHA, false)
    SetEntityCollision(entity, false, false)
    return entity, true
end

local function removeGhost()
    if ghost and DoesEntityExist(ghost) then DeleteEntity(ghost) end
    ghost = nil
end

local function round(value) return math.floor(value * 1000 + 0.5) / 1000 end

--- Where a point sits for a surface hit: peds stand on it, props rest on it, zones float at chest height.
local function lift(mode, coords)
    if mode == 'npc' then return coords + vector3(0.0, 0.0, 1.0) end
    if mode == 'prop' then return coords end
    return coords + vector3(0.0, 0.0, 0.9)
end

local function drawGuide(coords)
    local red, green, blue = Config.theme.accentTriplet:match('(%d+) (%d+) (%d+)')
    DrawMarker(28, coords.x, coords.y, coords.z, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.25, 0.25, 0.25,
        tonumber(red), tonumber(green), tonumber(blue), 130, false, false, 2, false, nil, nil, false)
end

function Placement.start(data)
    if Placement.isActive then return false, 'You are already placing something.' end
    local isReady
    ghost, isReady = createGhost(data)
    if not isReady then return false, ('The model %s does not exist.'):format(tostring(data.model)) end

    Placement.isActive = true
    Nui.suspend(true)
    Nui.hints(Placement.hints)
    local heading, result = tonumber(data.heading) or GetEntityHeading(PlayerPedId()), nil
    while Placement.isActive do
        for _, control in ipairs(BLOCKED) do DisableControlAction(0, control, true) end
        local hasHit, surface = aim(ghost or PlayerPedId())
        local step = IsControlPressed(0, CONTROL.fine) and 1.0 or 10.0
        if IsDisabledControlJustPressed(0, CONTROL.rotateUp) then heading = (heading + step) % 360.0 end
        if IsDisabledControlJustPressed(0, CONTROL.rotateDown) then heading = (heading - step) % 360.0 end
        if hasHit then
            local coords = lift(data.mode, surface)
            if ghost then
                SetEntityCoordsNoOffset(ghost, coords.x, coords.y, coords.z, false, false, false)
                SetEntityHeading(ghost, heading)
            else
                drawGuide(coords)
            end
            if IsControlJustPressed(0, CONTROL.place) then
                result = { x = round(coords.x), y = round(coords.y), z = round(coords.z), heading = round(heading) }
                Placement.isActive = false
            end
        end
        if IsDisabledControlJustPressed(0, CONTROL.cancel) then Placement.isActive = false end
        Wait(0)
    end
    removeGhost()
    Nui.hints(nil)
    if Nui.isOpen then Nui.suspend(false) end
    if not result then return true, { cancelled = true } end
    return true, result
end

function Placement.cancel()
    Placement.isActive = false
    removeGhost()
end

--- Exactly where the admin stands, facing the way they face.
function Placement.here()
    local ped = PlayerPedId()
    local coords = GetEntityCoords(ped)
    return { x = round(coords.x), y = round(coords.y), z = round(coords.z), heading = round(GetEntityHeading(ped)) }
end

function Placement.goTo(data)
    local x, y, z = tonumber(data.x), tonumber(data.y), tonumber(data.z)
    if not x or not y or not z then return false, 'That point has no position.' end
    local ok, reason = Nui.request('creator:points', {}) -- only admins get an answer here
    if not ok then return false, reason end
    SetEntityCoords(PlayerPedId(), x, y, z, false, false, false, false)
    SetEntityHeading(PlayerPedId(), tonumber(data.heading) or 0.0)
    return true
end
