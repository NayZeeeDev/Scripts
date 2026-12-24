local _ENV = Sirens if not ON then return end      -- own space, see sirens/shared/env.lua
-- Turns the state stored on a vehicle into sound and light. Runs when a state changes, not every frame.
Fleet = { active = {}, setups = {} }
local active, me = Fleet.active, GetPlayerServerId(PlayerId())
local mute = SetVehicleHasMutedSirens or DisableVehicleImpactExplosionActivation     -- same native, old and new name

-- ═══════════════════════════════════════════════════════════
--  SETUP OF A MODEL
-- ═══════════════════════════════════════════════════════════
local byHash, cache = {}, {}
function Fleet.Rebuild(setups)
    byHash, cache, Fleet.setups = {}, {}, setups or {}
    for name, v in pairs(Config.Vehicles) do if name ~= 'default' then byHash[joaat(name)] = v end end
    for name, v in pairs(Fleet.setups) do byHash[joaat(name)] = v end
end
Fleet.Rebuild()

function Fleet.Setup(ent)
    local model = GetEntityModel(ent)
    if not cache[model] then
        local v = CleanVehicle(byHash[model] or Config.Vehicles.default)
        local lo, hi = GetModelDimensions(model)
        v.lo, v.hi = lo, hi
        cache[model] = v
    end
    return cache[model]
end

function SetExtras(ent, list, on)
    if not list or #list == 0 then return end
    SetVehicleAutoRepairDisabled(ent, true)       -- otherwise GTA repairs the car on every extra
    for _, e in ipairs(list) do
        if DoesExtraExist(ent, e) and (IsVehicleExtraTurnedOn(ent, e) == 1 or IsVehicleExtraTurnedOn(ent, e) == true) ~= on then SetVehicleExtra(ent, e, not on) end
    end
    SetVehicleAutoRepairDisabled(ent, false)
end

-- ═══════════════════════════════════════════════════════════
--  SOUND   three channels per car: siren, second siren, horn / manual
-- ═══════════════════════════════════════════════════════════
local function channel(rec, ent, name, tone)
    local c = rec.snd[name]
    if c and c.tone == tone then return end
    if c then
        StopSound(c.id)
        ReleaseSoundId(c.id)
        rec.snd[name] = nil
    end
    local t = tone and Config.Tones[tone]
    if not t then return end
    if t.bank then RequestScriptAudioBank(t.bank, false) end
    local id = GetSoundId()
    if id == -1 then return end
    PlaySoundFromEntity(id, t.sound, ent, t.ref or 0, false, 0)
    rec.snd[name] = { id = id, tone = tone }
end

local function drop(ent)
    local rec = active[ent]
    if not rec then return end
    for name in pairs(rec.snd) do channel(rec, ent, name, false) end
    active[ent] = nil
end
Fleet.Drop = drop

local watching = false
local function watch()               -- lets go of cars that left the area. Only runs while there are any
    if watching then return end
    watching = true
    CreateThread(function()
        while next(active) do
            Wait(1000)
            for ent, rec in pairs(active) do
                if not DoesEntityExist(ent) or IsEntityDead(ent) then drop(ent)
                elseif rec.st.r and Config.Rumbler.enabled then
                    local ped = PlayerPedId()
                    if IsPedInAnyVehicle(ped, false) and #(GetEntityCoords(ped) - GetEntityCoords(ent)) <= Config.Rumbler.range then
                        ShakeGameplayCam('VIBRATE_SHAKE', Config.Rumbler.strength)
                    end
                end
            end
        end
        watching = false
    end)
end

-- ═══════════════════════════════════════════════════════════
--  APPLY
-- ═══════════════════════════════════════════════════════════
function Fleet.Apply(ent, st)
    if not DoesEntityExist(ent) or GetEntityType(ent) ~= 2 then return end
    local rec = active[ent]
    if not rec then
        rec = { snd = {}, st = Blank }
        active[ent] = rec
        mute(ent, true)
    end
    local old, setup = rec.st, Fleet.Setup(ent)
    rec.st = st

    channel(rec, ent, 'main', not (st.x and st.h) and st.s or false)
    channel(rec, ent, 'aux', not (st.x and st.h) and st.a or false)
    channel(rec, ent, 'hold', st.h)

    -- the game shares these itself, so only the player who owns the car does it
    if NetworkHasControlOfEntity(ent) then
        if (st.l > 0) ~= (old.l > 0) or not rec.lit then
            SetVehicleSiren(ent, st.l > 0)
            local has, trailer = GetVehicleTrailerVehicle(ent)
            if has and trailer and trailer ~= 0 then SetVehicleSiren(trailer, st.l > 0) end
        end
        if st.l ~= old.l then
            local stage = setup.stages[tostring(st.l)]
            if stage then SetExtras(ent, stage.off, false) SetExtras(ent, stage.on, true)
            elseif st.l == 0 then for _, s in pairs(setup.stages) do SetExtras(ent, s.on, false) end end
        end
        for key, extra in pairs({ d = 'takedown', al = 'alleyL', ar = 'alleyR' }) do
            if st[key] ~= old[key] then SetExtras(ent, setup[extra], st[key]) end
        end
        if st.t ~= old.t and setup.advisor then
            local a = setup.advisor
            local want = ({ a.left, a.right, a.center })[st.t] or {}
            for _, list in ipairs({ a.left, a.right, a.center }) do if list ~= want then SetExtras(ent, list, false) end end
            SetExtras(ent, want, true)
        end
    end
    rec.lit = true

    if st.i ~= old.i then
        SetVehicleIndicatorLights(ent, 1, st.i == 1 or st.i == 3)
        SetVehicleIndicatorLights(ent, 0, st.i == 2 or st.i == 3)
    end
    Lights.Update(ent, st, setup)

    -- nothing left to do for this car
    local idle = st.l == 0 and st.i == 0 and st.t == 0 and not (st.s or st.a or st.h or st.d or st.al or st.ar)
    if idle and ent ~= Ctl.veh and not Lights.list[ent] then drop(ent) else watch() end
end

AddStateBagChangeHandler('nzs', nil, function(bag, _, value)
    if type(value) ~= 'table' then return end
    CreateThread(function()
        local ent, tries = GetEntityFromStateBagName(bag), 0
        while ent == 0 and tries < 40 do Wait(50) tries = tries + 1 ent = GetEntityFromStateBagName(bag) end
        if ent == 0 or not DoesEntityExist(ent) then return end
        if ent == Ctl.veh then
            if value.by == me then return end       -- our own change, already done without waiting for the server
            Ctl.Remote(value)
        end
        Fleet.Apply(ent, value)
    end)
end)

-- another unit within range on the same tone
function Fleet.Clash(ent, tone)
    local pos = GetEntityCoords(ent)
    for other, rec in pairs(active) do
        if other ~= ent and rec.st.s == tone and DoesEntityExist(other) and #(GetEntityCoords(other) - pos) <= Config.Siren.clashRange then return true end
    end
    return false
end

AddEventHandler('onResourceStop', function(res)
    if res ~= RES then return end
    for ent in pairs(active) do
        if DoesEntityExist(ent) then mute(ent, false) end
        drop(ent)
    end
end)
