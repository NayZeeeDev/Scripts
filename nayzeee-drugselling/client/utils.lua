-- Shared client helpers.
CS = {}
CS.res = GetCurrentResourceName()

-- every notification goes through the script's own card (html/app.js). kind: inform | success | warning | error
function CS.notify(kind, msg, title, icon)
    SendNUIMessage({ action = 'notify', data = { type = kind or 'inform', message = msg, title = title, icon = icon, duration = Config.NotifyTime or 3000 } })
end

function ShowNotification(message) CS.notify('inform', message) end

RegisterNetEvent('cs_drugselling:client:notify', function(kind, msg, title, icon) CS.notify(kind, msg, title, icon) end)

RegisterNetEvent('cs_drugselling:client:coords', function(text)
    lib.setClipboard(text)
    print(text)
    CS.notify('success', text .. ' (copied)')
end)

-- ox_lib request helpers throw on timeout; these return true/false instead
function CS.model(m, timeout) return (pcall(lib.requestModel, m, timeout or 5000)) end
function CS.dict(d, timeout) return (pcall(lib.requestAnimDict, d, timeout or 3000)) end
function CS.animSet(a, timeout) return (pcall(lib.requestAnimSet, a, timeout or 3000)) end

function CS.money(n) return Config.Locale.currency .. lib.math.groupdigits(math.floor(n or 0)) end

-- request a model with a timeout; returns the hash that actually loaded (or nil)
function CS.loadModel(model, fallback, timeout)
    local hash = type(model) == 'string' and joaat(model) or model
    if IsModelInCdimage(hash) and IsModelValid(hash) then
        if CS.model(hash, timeout) then return hash end
    end
    if fallback then
        if Config.Debug then print(('[%s] model %s failed to load, using fallback'):format(CS.res, tostring(model))) end
        local fb = type(fallback) == 'string' and joaat(fallback) or fallback
        if CS.model(fb, timeout) then return fb end
    end
end

local function groundZ(c)
    local found, z = GetGroundZFor_3dCoord(c.x, c.y, c.z + 1.5, false)
    if found and math.abs(z - c.z) < 3.0 then return z end
    return c.z
end
CS.groundZ = groundZ

function CS.applyLook(ped, cfg)
    if cfg.components then
        for _, c in ipairs(cfg.components) do
            if IsPedComponentVariationValid(ped, c[1], c[2], c[3] or 0) then SetPedComponentVariation(ped, c[1], c[2], c[3] or 0, 0) end
        end
    else
        SetPedDefaultComponentVariation(ped)
    end
    if cfg.props then
        for _, p in ipairs(cfg.props) do SetPedPropIndex(ped, p[1], p[2], p[3] or 0, true) end
    end
end

-- spawns a frozen, invincible, oblivious local ped from a fence/courier config block
function CS.spawnPed(cfg, coords)
    local d = Config.FencePedDefaults
    local hash = CS.loadModel(cfg.model, cfg.fallbackModel or d.fallbackModel, d.loadTimeout)
    if not hash then return end
    local z = (cfg.snapToGround ~= false and d.snapToGround) and groundZ(coords) or coords.z
    local ped = CreatePed(cfg.pedType or d.pedType, hash, coords.x, coords.y, z, coords.w, false, true)
    SetModelAsNoLongerNeeded(hash)
    SetEntityHeading(ped, coords.w)
    FreezeEntityPosition(ped, true)
    SetEntityInvincible(ped, true)
    SetBlockingOfNonTemporaryEvents(ped, true)
    SetPedCanRagdoll(ped, false)
    SetPedFleeAttributes(ped, 0, false)
    SetPedDiesWhenInjured(ped, false)
    SetPedCanPlayAmbientAnims(ped, true)
    SetEntityAsMissionEntity(ped, true, true)
    CS.OwnPeds[ped] = true

    CS.applyLook(ped, cfg)
    CS.pedIdle(ped, cfg)
    return ped
end

CS.PedProps = {}   -- [ped] = prop entity in his hand
CS.OwnPeds = {}    -- peds this resource spawned (no street-offer target on them)

-- the ped's idle: weapon / hand prop / animation or scenario from its config block (safe to call again)
function CS.pedIdle(ped, cfg)
    if not ped or not DoesEntityExist(ped) then return end
    if cfg.weapon then
        local w = joaat(cfg.weapon)
        if not HasPedGotWeapon(ped, w, false) then GiveWeaponToPed(ped, w, 1, false, true) end
        SetCurrentPedWeapon(ped, w, true)
        SetPedCanSwitchWeapon(ped, false)
        SetPedDropsWeaponsWhenDead(ped, false)
        SetPedInfiniteAmmo(ped, false, w)
        if cfg.actionMode then SetPedUsingActionMode(ped, true, -1, 'DEFAULT_ACTION') end
    end
    if cfg.prop and not (CS.PedProps[ped] and DoesEntityExist(CS.PedProps[ped])) and CS.model(cfg.prop.model, 3000) then
        local p = cfg.prop
        local c = GetEntityCoords(ped)
        local obj = CreateObject(p.model, c.x, c.y, c.z, false, false, false)
        SetEntityCollision(obj, false, false)
        AttachEntityToEntity(obj, ped, GetPedBoneIndex(ped, p.bone), p.pos.x, p.pos.y, p.pos.z, p.rot.x, p.rot.y, p.rot.z, true, true, false, true, 1, true)
        SetModelAsNoLongerNeeded(p.model)
        CS.PedProps[ped] = obj
    end
    if cfg.animDict and cfg.animName then
        if CS.dict(cfg.animDict, 3000) then
            TaskPlayAnim(ped, cfg.animDict, cfg.animName, 2.0, 2.0, -1, 1, 0.0, false, false, false)
            RemoveAnimDict(cfg.animDict)
        end
    elseif cfg.scenario then
        TaskStartScenarioInPlace(ped, cfg.scenario, 0, true)
    end
end

function CS.tier(mult)
    for _, t in ipairs(Config.Tiers) do if mult >= t.min then return t.label end end
    return Config.Tiers[#Config.Tiers].label
end

-- closest vehicle around a point (for selling out of a trunk)
function CS.vehicleNear(coords, range)
    local veh = lib.getClosestVehicle(coords, range, false)
    if veh and DoesEntityExist(veh) and NetworkGetEntityIsNetworked(veh) then return veh end
end

function CS.handoff(ped)
    local me = PlayerPedId()
    if not CS.dict('mp_common', 2000) then return end
    if ped and DoesEntityExist(ped) then
        TaskTurnPedToFaceEntity(me, ped, 800)
        Wait(800)
        TaskPlayAnim(ped, 'mp_common', 'givetake1_b', 8.0, -8.0, 2000, 49, 0, false, false, false)
    end
    TaskPlayAnim(me, 'mp_common', 'givetake1_a', 8.0, -8.0, 2000, 49, 0, false, false, false)
    Wait(2000)
    RemoveAnimDict('mp_common')
end

-- delete a spawned ped together with whatever is in his hand
function CS.deletePed(ped)
    local obj = CS.PedProps[ped]
    if obj and DoesEntityExist(obj) then DeleteEntity(obj) end
    CS.PedProps[ped] = nil
    if ped and DoesEntityExist(ped) then DeleteEntity(ped) end
end
