--[[
    NAYZEEE RADIO LIST · activities and shots (server relay)

    Each client watches only itself and reports changes. This file checks
    every report (known code, known weapon, rate limit), remembers the last
    activity so people who join later see it, and passes it on to that one
    channel. Hidden-roster channels and channels with activities = false
    never relay anything.

      nzrl:s:act  (code, label?, passenger?, speed?, siren?) → nzrl:c:act (key, id, code, label, passenger, speed, siren)
      nzrl:s:shot (weapon, count)              → nzrl:c:shot (key, id, weapon, count)
]]

local A = Config.Activities or {}
if not A.enabled then return end

local buckets = {} -- [src] = { act = { t, n }, shot = { t, n } }

local function allow(src, kind, perSecond)
    local b = buckets[src]
    if not b then b = {} buckets[src] = b end
    local r = b[kind]
    local now = GetGameTimer()
    if not r or now - r.t >= 1000 then
        b[kind] = { t = now, n = 1 }
        return true
    end
    r.n = r.n + 1
    return r.n <= perSecond
end

local function relays(key)
    local c = RL.Channels[key]
    if not c then return false end
    local def = NZRL.Def(c.ch)
    return not (def and (def.activities == false or def.hideRoster))
end

local function relay(key, ev, ...)
    local c = RL.Channels[key]
    if c then
        for member in pairs(c.members) do
            if RL.Seeing[member] then TriggerClientEvent(ev, member, key, ...) end
        end
    end
    local w = RL.Watch[key]
    if w then
        for admin in pairs(w) do TriggerClientEvent(ev, admin, key, ...) end
    end
end

RegisterNetEvent('nzrl:s:act', function(code, label, passenger, speed, siren)
    local src = source
    if type(code) ~= 'string' or not NZRL.Activities[code] then return end
    if not A[NZRL.ActivityGroup[code]] then return end
    if not allow(src, 'act', 8) then return end

    if NZRL.ActivityGroup[code] == 'vehicles' and A.vehicleNames and type(label) == 'string' then
        label = NZRL.Clean(label, 24)
        if label == '' or NZRL.Len(label) > 24 then label = nil end
    else
        label = nil
    end
    passenger = passenger == true or nil

    -- speed + siren only for vehicles, the driver, and jobs allowed in Config.Activities.speed
    local v = RL.ViewerOf(src)
    if NZRL.ActivityGroup[code] == 'vehicles' and not passenger and v and v.speed then
        speed = tonumber(speed)
        speed = speed and math.max(0, math.min(500, math.floor(speed))) or nil
        siren = (siren == 2 or siren == 3) and siren or nil
    else
        speed, siren = nil, nil
    end

    local a = { code = code, label = label, passenger = passenger, speed = speed, siren = siren }
    RL.Act[src] = a

    local key = RL.PlayerKey[src]
    if not key then return end
    local m = RL.Info[src]
    if m then m.act, m.actx, m.actp, m.spd, m.sir = code, label, passenger, speed, siren end
    if relays(key) then relay(key, 'nzrl:c:act', src, code, label or false, passenger or false, speed or false, siren or false) end
end)

RegisterNetEvent('nzrl:s:shot', function(weapon, count)
    local src = source
    if not A.shooting or type(weapon) ~= 'string' then return end
    -- known weapons, or '#class' for add-on guns the client could only classify
    local generic = weapon:match('^#(%a+)$')
    if not NZRL.Weapons[weapon] and not (generic and ({ pistol = 1, smg = 1, rifle = 1, shotgun = 1, sniper = 1, mg = 1, heavy = 1, throw = 1 })[generic]) then return end
    if not allow(src, 'shot', 5) then return end
    count = math.max(1, math.min(99, math.floor(tonumber(count) or 1)))

    local key = RL.PlayerKey[src]
    if key and relays(key) then relay(key, 'nzrl:c:shot', src, weapon, count) end
end)

AddEventHandler('playerDropped', function()
    buckets[source] = nil
end)

-- Other scripts can push an activity for a player (e.g. a minigame).
exports('SetPlayerActivity', function(src, code, label)
    src = tonumber(src)
    if not src or (code and not NZRL.Activities[code]) then return false end
    RL.Act[src] = code and { code = code, label = label } or nil
    local key = RL.PlayerKey[src]
    local m = RL.Info[src]
    if m then m.act, m.actx, m.actp = code, label, nil end
    if key and relays(key) then relay(key, 'nzrl:c:act', src, code or 'idle', label or false, false) end
    return true
end)
