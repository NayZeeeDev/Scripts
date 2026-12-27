--[[
    Cameras on a patient, wherever they are: on the ground, a bed, a stretcher, or in a (moving) ambulance.

      EMS.View.Body(ped)                       the whole body, head at the top of the screen
      EMS.View.Region(ped, region, dist)       close on one region
      EMS.View.Stop()
      EMS.View.OnBody(ped, region) -> hit      where the mouse is on the patient: { pos (vector3), along (m towards the head),
                                               side (m towards the patient's left) } measured from the region's bone
      EMS.View.At(ped, region, along, side, up) -> vector3   the reverse
]]

EMS.View = {}
local V, C = EMS.View, EMS.Const
local bayCam = nil

local function bone(ped, id) return GetPedBoneCoords(ped, id, 0.0, 0.0, 0.0) end

-- unit vectors of the body on the ground plane: towards the head, towards the patient's left when lying on the back
local function axes(ped)
    local h, p = bone(ped, 31086), bone(ped, 11816)
    local d = vector3(h.x - p.x, h.y - p.y, 0.0)
    local l = #d
    d = l > 0.05 and d / l or GetEntityForwardVector(ped)
    return d, vector3(-d.y, d.x, 0.0)
end
V.Axes = axes

local function stopBay()
    if not bayCam then return end
    RenderScriptCams(false, true, 400, true, true)
    DestroyCam(bayCam, false)
    bayCam = nil
end

local function bay(ped, on, id, fov)
    local veh = NetworkDoesNetworkIdExist(on.veh) and NetworkGetEntityFromNetworkId(on.veh) or 0
    if veh == 0 then return false end
    local def
    for name, d in pairs(Config.Attach.vehicles) do if joaat(name) == GetEntityModel(veh) then def = d end end
    if not def then return false end
    stopBay()
    bayCam = CreateCam('DEFAULT_SCRIPTED_CAMERA', true)
    AttachCamToEntity(bayCam, veh, def.cam.x, def.cam.y, def.cam.z, true)
    local target = GetOffsetFromEntityGivenWorldCoords(veh, bone(ped, id))
    PointCamAtEntity(bayCam, veh, target.x, target.y, target.z, true)
    SetCamFov(bayCam, fov)
    RenderScriptCams(true, true, 500, true, true)
    return true
end

local function placeOf(ped)
    local on = EMS.Bag(ped).on
    return type(on) == 'table' and on or nil
end

function V.Body(ped)
    local on = placeOf(ped)
    if on and on.kind == 'bay' and bay(ped, on, 24816, 62.0) then return end
    if EMS.Pose.IsLying(ped) then
        local d = axes(ped)
        EMS.Cam.TopDown({ entity = ped, bone = 24816 }, 2.35, { heading = GetHeadingFromVector_2d(d.x, d.y), orbit = false, pan = false, zoom = false, fov = 50.0 })
    else
        EMS.Cam.Orbit({ entity = ped, bone = 24816 }, { dist = 2.3, front = true, pitch = 4.0, pan = false, zoom = false, orbit = false, fov = 50.0 })
    end
end

function V.Region(ped, region, dist)
    local on, id = placeOf(ped), C.RegionBone[region] or 24818
    if on and on.kind == 'bay' and bay(ped, on, id, 38.0) then return end
    local d = axes(ped)
    EMS.Cam.TopDown({ entity = ped, bone = id }, dist or 1.0, { heading = GetHeadingFromVector_2d(d.x, d.y), minHeight = 0.4, orbit = false, pan = false, zoom = false, fov = 45.0 })
end

function V.Stop()
    stopBay()
    if EMS.Cam.Active() then EMS.Cam.Stop(400) end
end

function V.At(ped, region, along, side, up)
    local d, s = axes(ped)
    return bone(ped, C.RegionBone[region] or 24818) + d * along + s * side + vector3(0.0, 0.0, up or 0.0)
end

-- the mouse ray against a horizontal plane just above the body (a ray against a lying ped's capsule is not reliable)
function V.OnBody(ped, region, up)
    local base = bone(ped, C.RegionBone[region] or 24818)
    local sx, sy = EMS.Cam.CursorPosition()
    local from, dir = EMS.Cam.ScreenToWorld(sx, sy)
    if math.abs(dir.z) < 0.05 then return nil end
    local t = (base.z + (up or 0.12) - from.z) / dir.z
    if t <= 0 or t > 6 then return nil end
    local at = from + dir * t
    local d, s = axes(ped)
    local r = at - base
    return { pos = at, along = r.x * d.x + r.y * d.y, side = r.x * s.x + r.y * s.y }
end

AddEventHandler('onResourceStop', function(res) if res == EMS.Resource then stopBay() end end)
