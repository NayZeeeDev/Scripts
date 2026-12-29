-- Turns a name from Config.Props into a model that exists on this client.
Props = {}
local resolved = {}

--- hash, isCustom, or nil when neither the custom nor a native model exists.
--- level is how full a dye bottle is, colour counts from 0.
function Props.resolve(name, level, colour)
    local p = Config.Props[name]
    local custom = p.model
    if p.levels then custom = custom:format(level or p.levels, colour or 0)
    elseif p.colours then custom = custom:format(colour or 0) end
    if resolved[custom] == nil then
        if IsModelInCdimage(joaat(custom)) then
            resolved[custom] = { joaat(custom), true }
        else
            resolved[custom] = false
            for _, m in ipairs(p.fallback or {}) do
                if IsModelInCdimage(joaat(m)) then resolved[custom] = { joaat(m), false, m }; break end
            end
        end
    end
    if resolved[custom] then return table.unpack(resolved[custom]) end
end

function Props.isCustom(name) local _, custom = Props.resolve(name); return custom == true end

--- Objects made by a script are not in any room until they are told, and an
--- object in no room is invisible from inside an interior.
local function setRoom(o, pos)
    local int = GetInteriorAtCoords(pos.x + 0.0, pos.y + 0.0, pos.z + 0.5)
    if int == 0 or not IsInteriorReady(int) then return end
    local M, key = C.cfg and C.cfg.mlo, 0
    if M then
        local a = math.rad(M.w)
        local dx, dy = pos.x - M.x, pos.y - M.y
        local x, y = dx * math.cos(a) + dy * math.sin(a), dy * math.cos(a) - dx * math.sin(a)
        for _, r in ipairs(M.rooms) do
            if x >= r.x0 - 0.2 and x <= r.x1 + 0.2 and y >= r.y0 and y <= r.y1 then key = joaat(r.name); break end
        end
    elseif GetInteriorFromEntity(PlayerPedId()) == int then
        key = GetRoomKeyFromEntity(PlayerPedId())
    end
    if key ~= 0 then ForceRoomForEntity(o, int, key) end
end

--- A local object from a model hash. Callers delete it.
function Props.model(model, pos, heading)
    local hash = type(model) == 'string' and joaat(model) or model
    if not LoadModel(hash) then return end
    local o = CreateObjectNoOffset(hash, pos.x + 0.0, pos.y + 0.0, pos.z + 0.0, false, false, false)
    if heading then SetEntityHeading(o, heading + 0.0) end
    setRoom(o, pos)
    SetModelAsNoLongerNeeded(hash)
    return o
end

--- The same by its name in Config.Props.
function Props.spawn(name, pos, heading, colour, level)
    local hash = Props.resolve(name, level, colour)
    return hash and Props.model(hash, pos, heading) or nil
end

--- Same, fixed to a ped's hand using Config.Attach.
function Props.hold(ped, name, colour, level)
    local o = Props.spawn(name, GetEntityCoords(ped), nil, colour, level)
    if not o then return end
    SetEntityCollision(o, false, false)
    Props.attach(o, ped, name)
    return o
end

function Props.attach(o, ped, name, override)
    local a = Config.Attach[name]
    local t = override or (Props.isCustom(name) and a.custom or a.native)
    AttachEntityToEntity(o, ped, GetPedBoneIndex(ped, a.bone), t[1], t[2], t[3], t[4], t[5], t[6], true, true, false, true, 2, true)
end

function Props.report()
    print('[nayzeee-salon] prop -> model')
    for name in pairs(Config.Props) do
        local _, custom, native = Props.resolve(name)
        print(('  %-15s %s'):format(name, custom and 'custom' or native or (custom == nil and 'none (drawn in code)')))
    end
    Toast('Prop list printed to the F8 console.')
end
