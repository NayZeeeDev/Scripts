--[[
    NAYZEEE TATTOO - Shared core (NZT)

    The namespace every file hangs off, plus small helpers both sides use:
      NZT.Resource / NZT.IsServer
      NZT.Debug(...) / NZT.Warn(...)
      NZT.Flow[workflow]          ordered step ids for 'stencil' and 'freehand'
      NZT.StepLabel[step]         display names
      NZT.Station(id) / NZT.Pose(id) / NZT.Zone(id)
      NZT.ZonesForGta(gtaZone)    body zones that map to a native tattoo zone
      NZT.Copy(t)                 deep copy
      NZT.Vec(v)                  any vector / table → vector3
]]

NZT = NZT or {}
NZT.Resource = GetCurrentResourceName()
NZT.IsServer = IsDuplicityVersion()
NZT.Event = function(name) return ('%s:%s'):format(NZT.Resource, name) end

function NZT.Debug(...)
    if not Config.Debug then return end
    local parts = {}
    for i = 1, select('#', ...) do
        local v = select(i, ...)
        parts[#parts + 1] = type(v) == 'table' and json.encode(v) or tostring(v)
    end
    print('^5[nayzeee-tattoo]^7 ' .. table.concat(parts, ' '))
end

function NZT.Warn(...)
    local parts = {}
    for i = 1, select('#', ...) do parts[#parts + 1] = tostring(select(i, ...)) end
    print('^3[nayzeee-tattoo]^7 ' .. table.concat(parts, ' '))
end

-- ═══════════════════════════════════════════════════════════════════════════
-- WORKFLOWS
-- ═══════════════════════════════════════════════════════════════════════════

NZT.Flow = {
    stencil  = { 'prep', 'gel', 'stencil', 'needle' },
    freehand = { 'prep', 'sketchLight', 'sketchDark', 'needle' },
}

NZT.StepLabel = {
    prep        = 'Sanitize & shave',
    gel         = 'Stencil gel',
    stencil     = 'Press & peel stencil',
    sketchLight = 'Rough sketch',
    sketchDark  = 'Detail pass',
    needle      = 'Needle work',
}

NZT.StepIcon = {
    prep = 'drop', gel = 'flask', stencil = 'file', sketchLight = 'edit', sketchDark = 'edit', needle = 'syringe',
}

NZT.WorkflowLabel = { stencil = 'Thermal stencil', freehand = 'Freehand custom' }

-- ═══════════════════════════════════════════════════════════════════════════
-- LOOKUPS
-- ═══════════════════════════════════════════════════════════════════════════

local stationById, poseById = {}, {}
for _, s in ipairs(Config.Stations) do stationById[s.id] = s end
for _, p in ipairs(Config.Poses) do poseById[p.id] = p end

function NZT.Station(id) return stationById[id] end
function NZT.Pose(id) return poseById[id] end
function NZT.Zone(id) return Config.Zones[id] end

function NZT.Seat(stationId, seatIndex)
    local s = stationById[stationId]
    return s and s.seats[tonumber(seatIndex) or 0] or nil
end

function NZT.ZonesForGta(gta)
    local out = {}
    for _, id in ipairs(Config.ZoneOrder) do
        if Config.Zones[id] and Config.Zones[id].gta == gta then out[#out + 1] = id end
    end
    return out
end

function NZT.PoseAllowsZone(poseId, zoneId)
    local p = poseById[poseId]
    if not p then return false end
    for _, z in ipairs(p.zones) do if z == zoneId then return true end end
    return false
end

-- ═══════════════════════════════════════════════════════════════════════════
-- HELPERS
-- ═══════════════════════════════════════════════════════════════════════════

function NZT.Copy(t)
    if type(t) ~= 'table' then return t end
    local out = {}
    for k, v in pairs(t) do out[k] = NZT.Copy(v) end
    return out
end

function NZT.Vec(v)
    if not v then return vector3(0.0, 0.0, 0.0) end
    return vector3((v.x or v[1] or 0.0) + 0.0, (v.y or v[2] or 0.0) + 0.0, (v.z or v[3] or 0.0) + 0.0)
end

function NZT.Clamp(v, lo, hi)
    if v < lo then return lo end
    if v > hi then return hi end
    return v
end

-- Rotate a seat-local x/y offset into world space around a heading (degrees)
function NZT.RotateOffset(offset, heading)
    local r = math.rad(heading or 0.0)
    local c, s = math.cos(r), math.sin(r)
    return vector3(offset.x * c - offset.y * s, offset.x * s + offset.y * c, offset.z or 0.0)
end
