--[[
    NAYZEEE RADIO LIST · ping, panic, distance (client)

    PING   key / /radioping: one ray from the camera (where you look, or where
           you stand) → the server → your channel gets a blip + feed line.
    PANIC  key / /radiopanic: the server sends your live position to your
           channel and on-duty responders; they get a flashing blip, a red
           banner and an alarm. Press again to cancel.
    DIST   while the setting is on, the server sends member positions every
           few seconds; this file turns them into metres + an arrow relative
           to your camera, refreshed every 400 ms only while you are on a channel.
]]

local P, K, D = Config.Ping or {}, Config.Panic or {}, Config.Distance or {}

-- ── blips ───────────────────────────────────────────────────────────
local function blip(x, y, z, label, color, seconds, flash, radius)
    local b = AddBlipForCoord(x + 0.0, y + 0.0, z + 0.0)
    SetBlipSprite(b, 1)
    SetBlipColour(b, color)
    SetBlipScale(b, 1.0)
    SetBlipAsShortRange(b, false)
    SetBlipFlashes(b, flash == true)
    BeginTextCommandSetBlipName('STRING')
    AddTextComponentSubstringPlayerName(label)
    EndTextCommandSetBlipName(b)
    local r
    if radius then
        r = AddBlipForRadius(x + 0.0, y + 0.0, z + 0.0, radius)
        SetBlipColour(r, color)
        SetBlipAlpha(r, 90)
    end
    if seconds then
        SetTimeout(seconds * 1000, function()
            if DoesBlipExist(b) then RemoveBlip(b) end
            if r and DoesBlipExist(r) then RemoveBlip(r) end
        end)
    end
    return b, r
end

local function distTo(x, y)
    local p = GetEntityCoords(PlayerPedId())
    local dx, dy = x - p.x, y - p.y
    return math.sqrt(dx * dx + dy * dy), dx, dy
end

-- arrow angle for CSS (clockwise degrees) relative to where the camera looks
local function arrow(dx, dy)
    local target = GetHeadingFromVector_2d(dx, dy)
    local cam = GetGameplayCamRot(2).z
    local rel = (target - cam) % 360
    return math.floor((-rel) % 360)
end

-- ── ping ────────────────────────────────────────────────────────────
local function aimPoint()
    local from = GetGameplayCamCoord()
    local rot = GetGameplayCamRot(2)
    local rx, rz = math.rad(rot.x), math.rad(rot.z)
    local dir = vector3(-math.sin(rz) * math.cos(rx), math.cos(rz) * math.cos(rx), math.sin(rx))
    local to = from + dir * (P.range or 600.0)
    local ray = StartExpensiveSynchronousShapeTestLosProbe(from.x, from.y, from.z, to.x, to.y, to.z, -1, PlayerPedId(), 4)
    local _, hit, at = GetShapeTestResult(ray)
    if hit == 1 then return at end
    return GetEntityCoords(PlayerPedId())
end

if P.enabled then
    RegisterCommand(Config.Commands.ping, function()
        if not NZ.own then return end
        local at = aimPoint()
        TriggerServerEvent('nzrl:s:ping', at.x, at.y, at.z)
    end, false)
    RegisterCommand('+nzrl_ping', function() ExecuteCommand(Config.Commands.ping) end, false)
    RegisterCommand('-nzrl_ping', function() end, false)
    RegisterKeyMapping('+nzrl_ping', L('key_ping'), 'keyboard', Config.Keys.ping or '')
end

RegisterNetEvent('nzrl:c:ping', function(key, id, x, y, z)
    local m = NZ.members[key] and NZ.members[key][id]
    local name = m and m.name or ('#' .. id)
    blip(x, y, z, 'Ping · ' .. name, 27, P.blipSeconds or 30, true)
    local d, dx, dy = distTo(x, y)
    NZ.Send('ping', { key = key, id = id, d = math.floor(d), a = arrow(dx, dy) })
end)

-- ── panic ───────────────────────────────────────────────────────────
local panicOn = false
if K.enabled then
    RegisterCommand(Config.Commands.panic, function()
        TriggerServerEvent('nzrl:s:panic', not panicOn)
    end, false)
    RegisterCommand('+nzrl_panic', function() ExecuteCommand(Config.Commands.panic) end, false)
    RegisterCommand('-nzrl_panic', function() end, false)
    RegisterKeyMapping('+nzrl_panic', L('key_panic'), 'keyboard', Config.Keys.panic or '')
end

local panicBlips = {} -- [id] = { blip, radius }

local function clearPanicBlip(id)
    local p = panicBlips[id]
    if not p then return end
    if DoesBlipExist(p[1]) then RemoveBlip(p[1]) end
    if p[2] and DoesBlipExist(p[2]) then RemoveBlip(p[2]) end
    panicBlips[id] = nil
end

RegisterNetEvent('nzrl:c:panic', function(id, data)
    if id == NZ.Me() then panicOn = data ~= false end
    if data == false then
        clearPanicBlip(id)
        NZ.Send('panic', { id = id, off = true })
        return
    end
    clearPanicBlip(id)
    local b, r = blip(data.x, data.y, data.z, 'PANIC · ' .. tostring(data.name), 1, data.ttl, true, 60.0)
    panicBlips[id] = { b, r }
    local d, dx, dy = distTo(data.x, data.y)
    data.id, data.d, data.a = id, math.floor(d), arrow(dx, dy)
    data.me = id == NZ.Me()
    NZ.Send('panic', data)
end)

-- ── distance + direction ────────────────────────────────────────────
local positions = {}   -- [key] = { [id] = { x, y } }
local wantPos = false

function NZ.SetDistance(on)
    on = on == true and D.enabled == true
    if on == wantPos then return end
    wantPos = on
    TriggerServerEvent('nzrl:s:pos', on)
    if not on then positions = {} NZ.Send('dist', { list = {} }) end
end

RegisterNetEvent('nzrl:c:pos', function(key, pos)
    if not wantPos or type(pos) ~= 'table' then return end
    positions[key] = pos
end)

local FT = (D.unit == 'ft') and 3.28084 or 1.0
local last = {}
CreateThread(function()
    while true do
        local key = NZ.Shown()
        local pos = key and positions[key]
        if wantPos and pos then
            local me = NZ.Me()
            local out, changed = {}, false
            local p = GetEntityCoords(PlayerPedId())
            local cam = GetGameplayCamRot(2).z
            for id, v in pairs(pos) do
                id = tonumber(id)
                if id ~= me and type(v) == 'table' then
                    local x, y = v[1] or v.x, v[2] or v.y
                    -- live coords when the player is near us, the server copy otherwise
                    local pl = GetPlayerFromServerId(id)
                    if pl ~= -1 then
                        local ped = GetPlayerPed(pl)
                        if ped ~= 0 then local c = GetEntityCoords(ped) x, y = c.x, c.y end
                    end
                    local dx, dy = x - p.x, y - p.y
                    local d = math.floor(math.sqrt(dx * dx + dy * dy) * FT)
                    local a = math.floor((-((GetHeadingFromVector_2d(dx, dy) - cam) % 360)) % 360)
                    local l = last[id]
                    if not l or math.abs(l.d - d) > math.max(3, d * 0.04) or math.abs(((l.a - a + 180) % 360) - 180) > 8 then
                        changed = true
                        last[id] = { d = d, a = a }
                    end
                    out[#out + 1] = { id, last[id].d, last[id].a }
                end
            end
            if changed then NZ.Send('dist', { key = key, list = out }) end
            Wait(400)
        else
            Wait(1500)
        end
    end
end)

AddEventHandler('onResourceStop', function(res)
    if res ~= NZRL.Resource then return end
    for id in pairs(panicBlips) do clearPanicBlip(id) end
end)
