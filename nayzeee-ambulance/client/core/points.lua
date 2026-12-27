--[[
    Department points on the client: streaming of their props / NPCs and their interactions.

      EMS.Points.All() -> { [id] = point }       point = { id, type, label, department, coords (vector3), heading, data, entity }
      EMS.Points.Get(id)   EMS.Points.Near(type, dist) -> point | nil, distance
      EMS.Points.On(type, handler)
          handler.options(point) -> target options | nil     (Bridge.Target format; onSelect / canInteract close over the point)
          handler.spawned(point, entity)                     its prop / ped streamed in (entity 0 for marker points)
          handler.removed(point)                             streamed out, deleted or changed
      point.room[key]                                    equipment of the room (Config.Attach.room) while streamed in
      Bus 'points:loaded'

    Only one lib.points entry per point runs, and only while you are close.
]]

EMS.Points = {}
local PT = EMS.Points
local STREAM = 55.0
local points, handlers = {}, {}

function PT.All() return points end
function PT.Get(id) return points[id] end
function PT.On(kind, handler) handlers[kind] = handler end

function PT.Near(kind, dist)
    local pos, best, bestD = GetEntityCoords(PlayerPedId()), nil, nil
    for _, p in pairs(points) do
        if p.type == kind then
            local d = #(p.coords - pos)
            if d <= (dist or 5.0) and (not bestD or d < bestD) then best, bestD = p, d end
        end
    end
    return best, bestD
end

-- equipment that belongs to the room of a point (Config.Attach.room): p.room[key] = entity
local function spawnRoom(p)
    local set = Config.Attach.room[p.type]
    if not set or p.data.noRoom then return end
    p.room = {}
    local r = math.rad(p.heading)
    for _, e in ipairs(set) do
        if not p.live then break end
        local x = p.coords.x + e.pos.x * math.cos(r) - e.pos.y * math.sin(r)
        local y = p.coords.y + e.pos.x * math.sin(r) + e.pos.y * math.cos(r)
        p.room[e.key] = EMS.Props.Spawn(e.prop, vector3(x, y, p.coords.z + e.pos.z), { heading = (p.heading + e.heading) % 360, group = 'points', freeze = true })
    end
    if not p.live then for _, e in pairs(p.room) do EMS.Props.Delete(e) end p.room = nil end
end

local function spawn(p)
    local def, h = Config.Points[p.type], handlers[p.type]
    p.live = true
    p.entity = 0
    if def.kind == 'prop' and not p.data.noProp then
        p.entity = EMS.Props.Spawn(def.prop, p.coords, { heading = p.heading, group = 'points', freeze = true })
    elseif def.kind == 'npc' then
        local hash = joaat(def.ped)
        if pcall(lib.requestModel, hash, 8000) then
            local ped = CreatePed(4, hash, p.coords.x, p.coords.y, p.coords.z, p.heading, false, false)
            SetModelAsNoLongerNeeded(hash)
            SetEntityAsMissionEntity(ped, true, true)
            FreezeEntityPosition(ped, true)
            SetEntityInvincible(ped, true)
            SetBlockingOfNonTemporaryEvents(ped, true)
            p.entity = ped
        end
    end
    if not p.live then       -- left again while the model was loading
        if p.entity ~= 0 then DeleteEntity(p.entity) end
        return
    end
    local options = h and h.options and h.options(p)
    if options and #options > 0 then
        local radius = def.kind == 'marker' and (p.data.radius or def.radius or 1.2) or 1.4
        p.zone = Bridge.Target.Sphere('ems_point_' .. p.id, p.coords + vector3(0.0, 0.0, 0.9), radius + 0.0, options)
    end
    spawnRoom(p)
    if p.live and h and h.spawned then h.spawned(p, p.entity) end
end

local function despawn(p)
    if not p.live then return end
    p.live = false
    local h = handlers[p.type]
    if h and h.removed then h.removed(p) end
    for _, e in pairs(p.room or {}) do EMS.Props.Delete(e) end
    p.room = nil
    if p.zone then Bridge.Target.Remove(p.zone) p.zone = nil end
    if p.entity and p.entity ~= 0 then
        if Config.Points[p.type].kind == 'prop' then EMS.Props.Delete(p.entity) elseif DoesEntityExist(p.entity) then DeleteEntity(p.entity) end
    end
    p.entity = 0
end

local function same(a, b)
    return a.type == b.type and a.department == b.department and a.label == b.label and #(a.coords - b.coords) < 0.01
        and math.abs(a.heading - b.heading) < 0.1 and json.encode(a.data) == json.encode(b.data)
end

local function load(list)
    local new = {}
    for _, r in ipairs(list or {}) do
        if Config.Points[r.type] then
            new[r.id] = { id = r.id, type = r.type, label = r.label, department = r.department,
                coords = vector3(r.x + 0.0, r.y + 0.0, r.z + 0.0), heading = r.h + 0.0, data = r.data or {}, entity = 0 }
        end
    end
    for id, p in pairs(points) do
        if new[id] and same(p, new[id]) then new[id] = p else
            p.handle:remove()
            despawn(p)
        end
    end
    for _, p in pairs(new) do
        if not p.handle then
            local point = p
            p.handle = lib.points.new({ coords = p.coords, distance = STREAM,
                onEnter = function() CreateThread(function() spawn(point) end) end,
                onExit = function() despawn(point) end })
        end
    end
    points = new
    EMS.Bus.Emit('points:loaded')
end

RegisterNetEvent('ems:points', load)
CreateThread(function() Wait(1000) load(lib.callback.await('ems:points', false)) end)

AddEventHandler('onResourceStop', function(res)
    if res ~= EMS.Resource then return end
    for _, p in pairs(points) do
        if p.live and Config.Points[p.type].kind == 'npc' and p.entity ~= 0 then DeleteEntity(p.entity) end
    end
end)
