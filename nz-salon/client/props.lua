-- Turns a name from Config.Props into a model that exists on this client.
Props = {}
local resolved = {}

--- hash, isCustom, or nil when neither the custom nor a native model exists.
function Props.resolve(name, level)
    local p = Config.Props[name]
    local key = level and (name .. level) or name
    if resolved[key] == nil then
        local custom = joaat(level and p.model:format(level) or p.levels and p.model:format(p.levels) or p.model)
        if IsModelInCdimage(custom) then
            resolved[key] = { custom, true }
        else
            resolved[key] = false
            for _, m in ipairs(p.fallback or {}) do
                if IsModelInCdimage(joaat(m)) then resolved[key] = { joaat(m), false, m }; break end
            end
        end
    end
    if resolved[key] then return table.unpack(resolved[key]) end
end

function Props.isCustom(name) local _, custom = Props.resolve(name); return custom == true end

--- A local, uncollidable-by-default object. Callers delete it.
function Props.spawn(name, pos, heading, variant, level)
    local hash = Props.resolve(name, level)
    if not hash or not LoadModel(hash) then return end
    local o = CreateObjectNoOffset(hash, pos.x + 0.0, pos.y + 0.0, pos.z + 0.0, false, false, false)
    if heading then SetEntityHeading(o, heading + 0.0) end
    if variant then SetObjectTextureVariation(o, variant) end
    SetModelAsNoLongerNeeded(hash)
    return o
end

--- Same, fixed to a ped's hand using Config.Attach.
function Props.hold(ped, name, variant, level)
    local o = Props.spawn(name, GetEntityCoords(ped), nil, variant, level)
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
    print('[nz-salon] prop -> model')
    for name in pairs(Config.Props) do
        local _, custom, native = Props.resolve(name)
        print(('  %-15s %s'):format(name, custom and 'custom' or native or (custom == nil and 'none (drawn in code)')))
    end
    Toast('Prop list printed to the F8 console.')
end
