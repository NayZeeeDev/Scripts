--[[
    NAYZEEE TATTOO - Client: props (NZT.Props)

      Props.Hold(key)              attach Config.Props[key] to its hand bone (networked, one per key)
      Props.Drop(key)              Props.DropAll()
      Props.Get(key)               entity | nil
      Props.MachineFx(on, skin)    LED glow (+ optional ptfx at the tip while on skin)
      Props.Place(model, coords, heading, opts)   local static prop (station dressing, ink tray)
      Props.Remove(entity)         Props.RemovePlaced()

    Dev: /nzt_prop <key> (Config.Debug) - nudge the held prop with the arrow keys,
    PgUp/PgDn (z), hold Shift to rotate instead, Enter prints the pos / rot line.
]]

NZT.Props = {}
local Props = NZT.Props

local held = {}
local placed = {}

local function loadModel(model)
    local hash = type(model) == 'number' and model or joaat(model)
    if not IsModelInCdimage(hash) then return nil end
    if not HasModelLoaded(hash) then
        RequestModel(hash)
        local deadline = GetGameTimer() + 5000
        while not HasModelLoaded(hash) do
            if GetGameTimer() > deadline then return nil end
            Wait(0)
        end
    end
    return hash
end

local function resolveModel(def)
    local hash = loadModel(def.model)
    if not hash and def.fallback then hash = loadModel(def.fallback) end
    if not hash then NZT.Warn(('prop model "%s" is not in this game build'):format(tostring(def.model))) end
    return hash
end

function Props.Hold(key)
    local def = Config.Props[key]
    if not def then return nil end
    Props.Drop(key)
    local hash = resolveModel(def)
    if not hash then return nil end
    local ped = PlayerPedId()
    local c = GetEntityCoords(ped)
    local obj = CreateObject(hash, c.x, c.y, c.z + 0.2, true, true, false)
    SetEntityCollision(obj, false, false)
    local p, r = NZT.Vec(def.pos), NZT.Vec(def.rot)
    AttachEntityToEntity(obj, ped, GetPedBoneIndex(ped, def.bone or 57005), p.x, p.y, p.z, r.x, r.y, r.z, true, true, false, true, 1, true)
    SetModelAsNoLongerNeeded(hash)
    held[key] = obj
    return obj
end

function Props.Get(key) return held[key] end

function Props.Drop(key)
    local obj = held[key]
    if not obj then return end
    held[key] = nil
    if key == 'machine' then Props.MachineFx(false) end
    if DoesEntityExist(obj) then
        DetachEntity(obj, true, false)
        DeleteEntity(obj)
    end
end

function Props.DropAll()
    for k in pairs(held) do Props.Drop(k) end
end

-- ═══════════════════════════════════════════════════════════════════════════
-- MACHINE FX (LED glow + optional tip particle)
-- ═══════════════════════════════════════════════════════════════════════════

local fx = { on = false, skin = false, ptfx = nil }

local function stopPtfx()
    if fx.ptfx then StopParticleFxLooped(fx.ptfx, false) fx.ptfx = nil end
end

function Props.MachineFx(on, skin)
    local def = Config.Props.machine
    fx.skin = skin == true
    if not on then fx.on = false stopPtfx() return end

    -- tip particle only while the needle touches skin
    if def.ptfx and fx.skin and not fx.ptfx and held.machine then
        lib.requestNamedPtfxAsset(def.ptfx.asset)
        UseParticleFxAsset(def.ptfx.asset)
        local o = NZT.Vec(def.ptfx.offset)
        fx.ptfx = StartParticleFxLoopedOnEntity(def.ptfx.name, held.machine, o.x, o.y, o.z, 0.0, 0.0, 0.0, def.ptfx.scale or 0.03, false, false, false)
    elseif not fx.skin then
        stopPtfx()
    end

    if fx.on then return end
    fx.on = true
    if not def.light then return end
    CreateThread(function()
        local l = def.light
        local o = NZT.Vec(l.offset)
        while fx.on and held.machine and DoesEntityExist(held.machine) do
            local p = GetOffsetFromEntityInWorldCoords(held.machine, o.x, o.y, o.z)
            local k = fx.skin and 1.0 or 0.45
            DrawLightWithRange(p.x, p.y, p.z, l.color[1], l.color[2], l.color[3], l.range, l.intensity * k)
            Wait(0)
        end
        fx.on = false
    end)
end

-- ═══════════════════════════════════════════════════════════════════════════
-- LOCAL STATIC PROPS
-- ═══════════════════════════════════════════════════════════════════════════

function Props.Place(model, coords, heading, opts)
    opts = opts or {}
    local hash = loadModel(model)
    if not hash then
        NZT.Debug('skip prop', model, '(not in this game build)')
        return nil
    end
    local c = NZT.Vec(coords)
    local obj = CreateObjectNoOffset(hash, c.x, c.y, c.z, opts.networked == true, false, false)
    SetEntityHeading(obj, heading or 0.0)
    if opts.ground then PlaceObjectOnGroundProperly(obj) end
    FreezeEntityPosition(obj, true)
    SetEntityInvincible(obj, true)
    SetModelAsNoLongerNeeded(hash)
    placed[#placed + 1] = obj
    return obj
end

function Props.Remove(obj)
    if obj and DoesEntityExist(obj) then DeleteEntity(obj) end
end

function Props.RemovePlaced()
    for _, obj in ipairs(placed) do Props.Remove(obj) end
    placed = {}
end

-- ═══════════════════════════════════════════════════════════════════════════
-- DEV: live offset editor
-- ═══════════════════════════════════════════════════════════════════════════

if Config.Debug then
    RegisterCommand('nzt_prop', function(_, args)
        local key = args[1]
        local def = key and Config.Props[key]
        if not def then print('usage: /nzt_prop <' .. table.concat((function() local t = {} for k in pairs(Config.Props) do t[#t + 1] = k end return t end)(), '|') .. '>') return end
        local obj = Props.Hold(key)
        if not obj then return end
        local p, r = NZT.Vec(def.pos), NZT.Vec(def.rot)
        local ped = PlayerPedId()
        NZT.UI.Notify('info', 'Prop editor', 'Arrows / PgUp / PgDn move · hold Shift to rotate · Enter prints · Backspace exits')
        CreateThread(function()
            while true do
                local rot = IsControlPressed(0, 21)
                local step = rot and 2.0 or 0.005
                local dx, dy, dz = 0.0, 0.0, 0.0
                if IsControlPressed(0, 174) then dx = -step end -- left
                if IsControlPressed(0, 175) then dx = step end  -- right
                if IsControlPressed(0, 172) then dy = step end  -- up
                if IsControlPressed(0, 173) then dy = -step end -- down
                if IsControlPressed(0, 10) then dz = step end   -- page up
                if IsControlPressed(0, 11) then dz = -step end  -- page down
                if dx ~= 0.0 or dy ~= 0.0 or dz ~= 0.0 then
                    if rot then r = r + vector3(dx, dy, dz) else p = p + vector3(dx, dy, dz) end
                    AttachEntityToEntity(obj, ped, GetPedBoneIndex(ped, def.bone or 57005), p.x, p.y, p.z, r.x, r.y, r.z, true, true, false, true, 1, true)
                end
                if IsControlJustPressed(0, 191) then
                    print(('%s = { model = \'%s\', bone = %d, pos = vec3(%.3f, %.3f, %.3f), rot = vec3(%.1f, %.1f, %.1f) },')
                        :format(key, def.model, def.bone or 57005, p.x, p.y, p.z, r.x, r.y, r.z))
                end
                if IsControlJustPressed(0, 177) then Props.Drop(key) return end
                Wait(0)
            end
        end)
    end, false)
end
