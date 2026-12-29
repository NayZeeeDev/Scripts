-- Client state, requests, NUI bridge, vector maths, camera and cursor.
C = {
    layout = Config.Layout, shift = { open = false }, stock = {}, clients = {}, piles = {}, vac = {}, boxes = {},
    duty = false, near = false, busy = false, ready = false,
}

-- Requests -------------------------------------------------------------------
local waiting, seq = {}, 0
RegisterNetEvent('nz_salon:rpc', function(id, res, err)
    local p = waiting[id]
    waiting[id] = nil
    if p then p:resolve({ res = res, err = err }) end
end)

--- Ask the server. Returns the result, or nil and a message. The message is
--- shown as a toast unless quiet is set.
function Call(name, data, quiet)
    seq = seq + 1
    local id, p = seq, promise.new()
    waiting[id] = p
    if name == 'staff:apply' then TriggerLatentServerEvent('nz_salon:rpc', 200000, id, name, data or {})
    else TriggerServerEvent('nz_salon:rpc', id, name, data or {}) end
    SetTimeout(12000, function()
        if waiting[id] then waiting[id] = nil; p:resolve({ err = 'The server did not answer. Try again.' }) end
    end)
    local r = Citizen.Await(p)
    if r.res == nil and r.err and not quiet then Toast(r.err, 'bad') end
    return r.res, r.err
end

-- NUI ------------------------------------------------------------------------
UI = {}
function UI.send(action, data) SendNUIMessage({ action = action, data = data }) end
function UI.focus(on) SetNuiFocus(on, on) end
function UI.on(name, fn)
    RegisterNUICallback(name, function(data, cb)
        CreateThread(function() cb(fn(data) or {}) end)
    end)
end
function Toast(text, kind) UI.send('toast', { text = text, kind = kind or 'info' }) end
RegisterNetEvent('nz_salon:toast', Toast)

-- The panels talk to the server through this one callback; every rule is
-- enforced there.
UI.on('rpc', function(d)
    local res, err = Call(d.name, d.data, true)
    return { res = res, err = err }
end)

-- Replicated state -------------------------------------------------------------
local watchers = {}
function Watch(field, key, fn)
    watchers[#watchers + 1] = function() local v = GlobalState[key]; if v ~= nil then C[field] = v; if fn then fn(v) end end end
    AddStateBagChangeHandler(key, 'global', function(_, _, v) C[field] = v or {}; if fn then fn(C[field]) end end)
end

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
    local p = Logic.offset(point, o[1], o[2], key == 'bed' and SurfaceZ(point, 0.60, 0.40, 1.20) + o[3] or o[3])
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
    local hall, d = C.layout.hall, C.layout.suiteDoor
    local function inSuite(p)
        local h = V.heading(d.w)
        return h.x * (p.x - d.x) + h.y * (p.y - d.y) > 0.3 and Logic.dist({ x = p.x, y = p.y, z = d.z }, d) < 7.0
    end
    if d and inSuite(GetEntityCoords(ped)) then
        if inSuite(points[#points]) then return WalkTo(ped, points[#points], 12000, still) end   -- already in the right room
        for _, f in ipairs({ 0.9, -0.9 }) do
            local p = Logic.offset(d, 0.0, f)
            WalkTo(ped, { x = p.x, y = p.y, z = p.z }, 12000, still)
        end
    end
    -- The way in is a chain of points. Join it at the nearest, leave it nearest to where you are going.
    if hall and hall.x then hall = { hall } end
    if hall and hall[1] then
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
    beds = function(p)
        local d = C.layout.suiteDoor
        return { Logic.offset(d, 0.0, -0.9), Logic.offset(d, 0.0, 0.9), Logic.offset(p, 0.0, 1.45) }
    end,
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

--- Open on a camera from Config.Layout.cameras, or the same view worked out from
--- the station when that station has been moved.
function Stage.at(name, point, from, to, fov)
    local c = Config.MLO.enabled and C.layout.cameras and C.layout.cameras[name]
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

function Stage.setTool(name)
    if Stage.tool then DeleteEntity(Stage.tool); Stage.tool = nil end
    if name then
        Stage.tool = Props.spawn(name, GetEntityCoords(PlayerPedId()))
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

-- Start ----------------------------------------------------------------------------
local clockAt, clockFrom = 0, 0
local function syncClock(elapsed) clockFrom, clockAt = elapsed, GetGameTimer() end
function Elapsed() return clockFrom + math.floor((GetGameTimer() - clockAt) / 1000) end

local function pushHud()
    UI.send('shift', { show = C.duty and C.shift.open and C.near, clean = C.shift.clean, served = C.shift.served,
        rating = C.shift.rating, revenue = C.shift.revenue, elapsed = Elapsed() })
end
PushHud = pushHud

Watch('shift', 'nzShift', function(v)
    if v.open and not C.wasOpen then
        C.wasOpen = true
        CreateThread(function() syncClock(Call('elapsed', nil, true) or 0); pushHud() end)
    elseif not v.open then C.wasOpen = false end
    pushHud()
end)
Watch('layout', 'nzLayout', function() if World then World.rebuild() end end)

AddStateBagChangeHandler('nzDuty', nil, function(bag, _, v)
    if bag == ('player:%d'):format(GetPlayerServerId(PlayerId())) then C.duty = v == true; pushHud() end
end)

local uiReady = false
UI.on('ready', function()
    uiReady = true
    return {
        keys = Config.Keys, dyes = Config.Dyes, polishes = Config.Polishes, retail = Config.Retail, brows = Config.Brows, facials = Config.Facials, addons = Config.Addons,
        finishes = Config.Finishes, bundles = Config.Bundles, boost = Config.FacialBoost.minutes, facialSteps = Config.FacialSteps, loyalty = Config.Loyalty, cuts = Config.Cuts, shades = Config.Shades,
        shapes = Config.Shapes, designs = Config.Designs, kiosk = Config.Kiosk, uses = Config.Uses, stock = Config.Stock, nailRange = Config.Nails.length,
        staff = { min = Config.Staff.minPercent, max = Config.Staff.maxPercent, note = Config.Staff.noteLength, maxLevel = Config.Staff.maxLevel },
        dye = { max = Config.Dye.maxMeasures, strands = Config.Dye.strandTests }, minShare = Config.Pay.minShare, ownVisit = Config.OwnVisit,
    }
end)

local syncing = false
ClientBridge.onReady(function()
    if syncing then return end
    syncing = true
    CreateThread(function()
        local r
        for _ = 1, 60 do   -- the character, the database and the page can each be late
            r = uiReady and Call('sync', nil, true) or nil
            if r then break end
            Wait(2000)
        end
        syncing = false
        if not r then return end
        for _, w in ipairs(watchers) do w() end
        syncClock(r.elapsed)
        C.duty, C.ready = r.duty, true
        pushHud()
        Wait(4000)   -- after the clothing resource has dressed the character
        Looks.applySaved(r.look)
    end)
end)

if Config.Blip.enabled then
    CreateThread(function()
        while not C.ready do Wait(1000) end
        local d = C.layout.door
        local b = AddBlipForCoord(d.x + 0.0, d.y + 0.0, d.z + 0.0)
        SetBlipSprite(b, Config.Blip.sprite); SetBlipColour(b, Config.Blip.colour); SetBlipScale(b, Config.Blip.scale); SetBlipAsShortRange(b, true)
        BeginTextCommandSetBlipName('STRING'); AddTextComponentSubstringPlayerName(Config.Name); EndTextCommandSetBlipName(b)
        C.blip = b
    end)
end
