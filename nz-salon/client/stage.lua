-- Vectors, walking and posing people, and the camera, cursor and tool used for
-- hands-on work.

-- Vectors ------------------------------------------------------------------------
V = {}
function V.of(p) return vector3(p.x + 0.0, p.y + 0.0, p.z + 0.0) end
function V.cross(a, b) return vector3(a.y * b.z - a.z * b.y, a.z * b.x - a.x * b.z, a.x * b.y - a.y * b.x) end
function V.dot(a, b) return a.x * b.x + a.y * b.y + a.z * b.z end
function V.norm(a) local l = #a; if l < 1e-6 then return vector3(0.0, 0.0, 1.0) end return a / l end
function V.lerp(a, b, t) return a + (b - a) * t end
function V.heading(h) local r = math.rad(h); return vector3(-math.sin(r), math.cos(r), 0.0) end

-- Loading ------------------------------------------------------------------------
function LoadModel(hash)
    if not IsModelInCdimage(hash) then return false end
    RequestModel(hash)
    local till = GetGameTimer() + 8000
    while not HasModelLoaded(hash) do if GetGameTimer() > till then return false end Wait(0) end
    return true
end

function LoadAnim(dict)
    if not DoesAnimDictExist(dict) then return false end
    RequestAnimDict(dict)
    local till = GetGameTimer() + 5000
    while not HasAnimDictLoaded(dict) do if GetGameTimer() > till then return false end Wait(0) end
    return true
end

--- Play an entry from Config.Anims. With wait, blocks for its duration.
function Anim(ped, key, wait)
    local a = Config.Anims[key]
    if a and LoadAnim(a[1]) then
        TaskPlayAnim(ped, a[1], a[2], 4.0, -4.0, a[4], a[3], 0.0, false, false, false)
        RemoveAnimDict(a[1])
    end
    if wait and a[4] > 0 then Wait(a[4]) end
end
function StopAnim(ped, key) local a = Config.Anims[key]; StopAnimTask(ped, a[1], a[2], 3.0) end

--- Hold a ped in a seated or lying animation at a station.
function Pose(ped, key, point)
    local o = Config.Pose[key]
    local p = Logic.offset(point, o[1], o[2], o[3])
    ClearPedTasksImmediately(ped)
    SetEntityCoordsNoOffset(ped, p.x, p.y, p.z, false, false, false)
    SetEntityHeading(ped, point.w + o[4])
    FreezeEntityPosition(ped, true)
    Anim(ped, key)
end

--- Height of whatever stands at a point, measured from the model itself, so the
--- game's own chairs and beds need no numbers. Falls back when nothing fits.
function SurfaceZ(p, default, low, high)
    local ray = StartExpensiveSynchronousShapeTestLosProbe(p.x + 0.0, p.y + 0.0, p.z + high + 0.05, p.x + 0.0, p.y + 0.0, p.z + low, 17, 0, 4)
    local _, hit, at = GetShapeTestResult(ray)
    local h = (hit == 1 or hit == true) and at.z - p.z or nil
    return h and h >= low and h <= high and h or default
end

function Sit(ped, point, height)
    height = SurfaceZ(point, height, 0.30, 0.70)
    FreezeEntityPosition(ped, false)
    TaskStartScenarioAtPosition(ped, Config.SeatScenario, point.x + 0.0, point.y + 0.0, point.z + height, point.w + 0.0, -1, true, true)
end

--- Cross the salon by way of the open middle of the room, then through each
--- point in turn, so nobody walks through furniture. `still` works as in WalkTo.
function WalkIn(ped, points, still)
    local hall = C.layout.hall
    -- The way in is a chain of points. Join it at the nearest, leave it nearest to where you are going.
    do
        local function nearest(p)
            local best, at = 1e9, 1
            for i, h in ipairs(hall) do local d = Logic.dist({ x = p.x, y = p.y, z = h.z }, h); if d < best then best, at = d, i end end
            return at
        end
        local i, j = nearest(GetEntityCoords(ped)), nearest(points[1])
        for k = i, j, j >= i and 1 or -1 do
            if still and not still() then return end
            WalkTo(ped, { x = hall[k].x, y = hall[k].y, z = hall[k].z }, 12000, still)
        end
    end
    for i, p in ipairs(points) do
        if still and not still() then return end
        local last = i == #points
        WalkTo(ped, last and p or { x = p.x, y = p.y, z = p.z }, 12000, still)
    end
end

--- How a client reaches each kind of station, ending beside it.
Route = {
    chairs = function(p) return { Logic.offset(p, 0.85, -1.4), Logic.offset(p, 0.85, 0.0) } end,
    basins = function(p) return { Logic.offset(p, -0.75, 1.3) } end,
    desks = function(p) return { Logic.offset(p, 0.0, 1.45) } end,
}

function Control(entity)
    local till = GetGameTimer() + 2500
    while not NetworkHasControlOfEntity(entity) do
        if GetGameTimer() > till or not DoesEntityExist(entity) then return false end
        NetworkRequestControlOfEntity(entity)
        Wait(20)
    end
    return true
end

--- Straight-line walk that always ends at the point: many interiors have no
--- usable navmesh, so anyone who gets stuck is placed there.
--- `still` may return false to give up without moving them.
function WalkTo(ped, p, timeout, still)
    FreezeEntityPosition(ped, false)
    TaskGoStraightToCoord(ped, p.x + 0.0, p.y + 0.0, p.z + 0.0, 1.0, -1, (p.w or 0.0) + 0.0, 0.1)
    local till = GetGameTimer() + timeout
    while DoesEntityExist(ped) and #(GetEntityCoords(ped).xy - vector2(p.x, p.y)) > 0.6 do
        if still and not still() then return end
        if GetGameTimer() > till then
            SetEntityCoords(ped, p.x + 0.0, p.y + 0.0, p.z + 0.0, false, false, false, false)
            break
        end
        Wait(150)
    end
    if p.w and DoesEntityExist(ped) then SetEntityHeading(ped, p.w + 0.0) end
end

-- Stage: the scripted camera, on-screen cursor and tool used by hands-on work -----
Stage = { cam = nil, tool = nil }

function Stage.open(pos, rot, fov, ms)
    local new = CreateCamWithParams('DEFAULT_SCRIPTED_CAMERA', pos.x, pos.y, pos.z, rot.x, rot.y, rot.z, fov or 50.0, false, 2)
    SetCamNearClip(new, 0.02)
    if Stage.cam then
        local old = Stage.cam
        SetCamActiveWithInterp(new, old, ms or 700, 1, 1)
        SetTimeout((ms or 700) + 50, function() DestroyCam(old, false) end)
    else
        SetCamActive(new, true)
        RenderScriptCams(true, true, ms or 700, true, false)
    end
    Stage.cam = new
    C.busy = true
    Interact.refresh()
end

--- Open on one of the layout's cameras, or the same view worked out from the station.
function Stage.at(name, point, from, to, fov)
    local c = C.layout.cameras and C.layout.cameras[name]
    local a = V.of(c and c.pos or Logic.offset(point, from[1], from[2], from[3]))
    local b = V.of(c and c.look or Logic.offset(point, to[1], to[2], to[3]))
    Stage.open(a, Stage.lookRot(a, b), fov)
end

function Stage.lookRot(from, to)
    local d = to - from
    return vector3(math.deg(math.atan(d.z, math.sqrt(d.x * d.x + d.y * d.y))), 0.0, math.deg(math.atan(-d.x, d.y)))
end

function Stage.close()
    Stage.setTool(nil)
    if not Stage.cam then return end
    RenderScriptCams(false, true, 500, true, false)
    DestroyCam(Stage.cam, false)
    Stage.cam = nil
    C.busy = false
end

--- colour counts from 0, for tools that carry a shade.
function Stage.setTool(name, colour)
    if Stage.tool then DeleteEntity(Stage.tool); Stage.tool = nil end
    if name then
        Stage.tool = Props.spawn(name, GetEntityCoords(PlayerPedId()), nil, colour)
        if Stage.tool then SetEntityCollision(Stage.tool, false, false) end
    end
end

function Stage.moveTool(pos, rot)
    if Stage.tool then
        SetEntityCoordsNoOffset(Stage.tool, pos.x, pos.y, pos.z, false, false, false)
        SetEntityRotation(Stage.tool, rot.x, rot.y, rot.z, 2, true)
    end
end

--- Once per frame: freeze normal controls, show the cursor, read it.
function Stage.frame()
    DisableAllControlActions(0)
    SetMouseCursorThisFrame()
    HideHudAndRadarThisFrame()
    Stage.x, Stage.y = GetDisabledControlNormal(0, 239), GetDisabledControlNormal(0, 240)
    Stage.held = IsDisabledControlPressed(0, 24)
    Stage.click = IsDisabledControlJustPressed(0, 24)
    Stage.enter = IsDisabledControlJustPressed(0, 191)
    Stage.wheel = (IsDisabledControlJustPressed(0, 241) and 1 or 0) - (IsDisabledControlJustPressed(0, 242) and 1 or 0)
    Stage.dt = GetFrameTime()
    Stage.escape = IsDisabledControlJustPressed(0, 200)
    -- Our own head would fill a close camera, so it is hidden for this frame only.
    local me = PlayerPedId()
    if #(GetPedBoneCoords(me, 31086, 0.0, 0.0, 0.0) - GetFinalRenderedCamCoord()) < 0.4 then SetEntityLocallyInvisible(me) end
end

--- World ray through the cursor: origin, direction.
function Stage.ray()
    local pos, rot, fov = GetFinalRenderedCamCoord(), GetFinalRenderedCamRot(2), GetFinalRenderedCamFov()
    local px, rz, ry = math.rad(rot.x), math.rad(rot.z), math.rad(rot.y)
    local f = vector3(-math.sin(rz) * math.cos(px), math.cos(rz) * math.cos(px), math.sin(px))
    local r0 = vector3(math.cos(rz), math.sin(rz), 0.0)
    local u0 = V.cross(r0, f)
    local r = r0 * math.cos(ry) - u0 * math.sin(ry)
    local u = V.cross(r, f)
    local t = math.tan(math.rad(fov) / 2)
    return pos, V.norm(f + r * ((Stage.x * 2 - 1) * t * GetAspectRatio(false)) - u * ((Stage.y * 2 - 1) * t))
end

--- Where the cursor ray meets a plane, or nil if it never does.
function Stage.onPlane(point, normal)
    local o, d = Stage.ray()
    local k = V.dot(d, normal)
    if math.abs(k) < 1e-4 then return end
    local t = V.dot(point - o, normal) / k
    if t > 0 then return o + d * t end
end

--- Screen distance from the cursor to a world point, in screen heights.
function Stage.reach(p)
    local ok, x, y = GetScreenCoordFromWorldCoord(p.x, p.y, p.z)
    if not ok then return 9.0 end
    local dx, dy = (x - Stage.x) * GetAspectRatio(false), y - Stage.y
    return math.sqrt(dx * dx + dy * dy)
end
