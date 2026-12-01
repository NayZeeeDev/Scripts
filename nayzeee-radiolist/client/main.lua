--[[
    NAYZEEE RADIO LIST · client core

    No per-frame work. The server pushes roster diffs, pma-voice pushes talk
    states, and this file just forwards both to the NUI. One slow tick (500 ms)
    runs only while a channel is on screen, for the pause menu / hidden HUD
    and to pick up headshots of players who walked into range.
]]

NZ = {
    own = nil,        -- key of the channel you are on
    watch = nil,      -- key an admin is monitoring
    members = {},     -- [key] = { [id] = member }
    hidden = false,   -- hidden by the player (hold key / command)
    paused = false,   -- hidden by pause menu / HUD
    talking = {},     -- [id] = true on the shown channel
    viewer = {},      -- from the server: theme, speed (may share speed), tagger, job, admin
    muted = {},       -- [id] = true: you hear nothing from them on the radio (this session)
}

local myId
function NZ.Me()
    if not myId or myId == 0 then myId = GetPlayerServerId(PlayerId()) end
    return myId
end

function NZ.Send(a, d)
    d = d or {}
    d.a = a
    SendNUIMessage(d)
end

function NZ.Shown()
    return NZ.watch or NZ.own
end

-- ── roster from the server ──────────────────────────────────────────
local function remember(key, list)
    local map = {}
    for i = 1, #list do
        local m = list[i]
        if m and m.id then map[m.id] = m end
    end
    NZ.members[key] = map
end

local startTick

RegisterNetEvent('nzrl:c:sync', function(key, data)
    if type(key) ~= 'string' or type(data) ~= 'table' then return end
    if data.watch then
        if NZ.watch and NZ.watch ~= key then NZ.members[NZ.watch] = nil end
        NZ.watch = key
    else
        if NZ.own and NZ.own ~= key then NZ.members[NZ.own] = nil end
        NZ.own = key
    end
    remember(key, data.members or {})
    NZ.talking = {}
    if not data.watch and type(data.viewer) == 'table' then NZ.viewer = data.viewer end
    NZ.Send('sync', { key = key, d = data, me = NZ.Me() })
    NZ.Shots.Refresh()
    startTick()
    if not data.watch and NZ.Activity then NZ.Activity.Start() end
end)

RegisterNetEvent('nzrl:c:add', function(key, m)
    local map = NZ.members[key]
    if not map or type(m) ~= 'table' then return end
    map[m.id] = m
    NZ.Send('add', { key = key, m = m })
    if key == NZ.Shown() then NZ.Shots.Want(m.id) end
end)

RegisterNetEvent('nzrl:c:del', function(key, id)
    local map = NZ.members[key]
    if not map then return end
    map[id] = nil
    NZ.Send('del', { key = key, id = id })
    if key == NZ.Shown() then NZ.talking[id] = nil end
    NZ.Shots.Drop(id)
end)

RegisterNetEvent('nzrl:c:upd', function(key, m)
    local map = NZ.members[key]
    if not map or type(m) ~= 'table' then return end
    map[m.id] = m
    NZ.Send('upd', { key = key, m = m })
end)

RegisterNetEvent('nzrl:c:count', function(key, n)
    NZ.Send('count', { key = key, n = n })
end)

RegisterNetEvent('nzrl:c:meta', function(key, meta)
    NZ.Send('meta', { key = key, d = meta })
end)

RegisterNetEvent('nzrl:c:clear', function(key, wasWatch)
    if wasWatch then
        if NZ.watch then NZ.members[NZ.watch] = nil end
        NZ.watch = nil
    elseif not key or key == NZ.own then
        if NZ.own then NZ.members[NZ.own] = nil end
        NZ.own = nil
    end
    NZ.talking = {}
    NZ.Send('clear', { key = key or false, watch = wasWatch == true })
    NZ.Shots.Refresh()
end)

-- activities and shots (relayed by the server to this channel only)
RegisterNetEvent('nzrl:c:act', function(key, id, code, label, passenger, speed, siren)
    local map = NZ.members[key]
    local m = map and map[id]
    if m then m.act, m.actx, m.actp, m.spd, m.sir = code, label or nil, passenger or nil, speed or nil, siren or nil end
    NZ.Send('act', { key = key, id = id, code = code, label = label or nil, p = passenger == true, spd = speed or nil, sir = siren or nil })
end)

RegisterNetEvent('nzrl:c:viewer', function(v)
    if type(v) ~= 'table' then return end
    NZ.viewer = v
    NZ.Send('viewer', { v = v })
end)

RegisterNetEvent('nzrl:c:shot', function(key, id, weapon, count)
    if type(weapon) ~= 'string' then return end
    local e = NZRL.Weapons[weapon]
    local generic = weapon:match('^#(%a+)$')
    NZ.Send('shot', {
        key = key, id = id, n = tonumber(count) or 1,
        w = e and e.name or nil,
        label = e and e.label or 'Weapon',
        class = e and e.class or generic or 'pistol',
    })
end)

-- server talk relay: admin monitor, and own channel when the radio source is not pma-voice
RegisterNetEvent('nzrl:c:talk', function(key, id, on)
    if key == NZ.own and NZ.TalkOwn then return NZ.TalkOwn(id, on) end
    if key ~= NZ.watch then return end
    NZ.talking[id] = on or nil
    NZ.Send('talk', { key = key, id = id, on = on })
    if on then NZ.Shots.Want(id) end
end)

-- ── talking (straight from pma-voice, no server round trip) ─────────
local function talk(id, on)
    if not NZ.own then return end
    -- muted: pma-voice sets this player's radio volume as they key up; put it
    -- back to zero on the next tick (their proximity voice is untouched when they stop)
    if on and NZ.muted[id] and id ~= NZ.Me() then
        SetTimeout(0, function() if NZ.muted[id] then MumbleSetVolumeOverrideByServerId(id, 0.0) end end)
    end
    NZ.talking[id] = on or nil
    NZ.Send('talk', { key = NZ.own, id = id, on = on == true })
    if on then NZ.Shots.Want(id) end
end

NZ.TalkOwn = function(id, on) talk(tonumber(id), on) end
RegisterNetEvent('pma-voice:setTalkingOnRadio', function(id, on) talk(tonumber(id), on) end)
AddEventHandler('pma-voice:radioActive', function(on) talk(NZ.Me(), on) end)

-- Safety net: if pma-voice says we joined / left but the list did not follow
-- within a moment (missed state bag update), ask the server once.
local function verifySoon()
    SetTimeout(1500, function()
        local ch = tonumber(LocalPlayer.state.radioChannel) or 0
        local onChannel = ch > 0
        if onChannel ~= (NZ.own ~= nil) or (onChannel and NZRL.Key(ch) ~= NZ.own) then
            TriggerServerEvent('nzrl:s:resync')
        end
    end)
end
RegisterNetEvent('pma-voice:syncRadioData', verifySoon)
RegisterNetEvent('pma-voice:removePlayerFromRadio', function(id)
    if tonumber(id) == NZ.Me() then verifySoon() end
end)

-- ── slow tick: only while something is on screen ────────────────────
local ticking = false
function startTick()
    if ticking then return end
    ticking = true
    CreateThread(function()
        local n = 0
        while NZ.Shown() do
            local S = NZ.Settings or {}
            local paused = (Config.UI.hideInPauseMenu and IsPauseMenuActive())
                or (Config.UI.hideWhenHudHidden and IsHudHidden())
                or false
            if paused ~= NZ.paused then
                NZ.paused = paused
                NZ.Send('visible', { hidden = NZ.hidden, paused = paused })
            end
            n = n + 1
            if n % 4 == 0 and S.headshots ~= false then NZ.Shots.Retry() end
            Wait(500)
        end
        ticking = false
    end)
end

-- ── startup / shutdown ──────────────────────────────────────────────
CreateThread(function()
    Wait(1500)
    NZ.Send('self', { id = NZ.Me() })
    if (tonumber(LocalPlayer.state.radioChannel) or 0) > 0 then
        TriggerServerEvent('nzrl:s:resync')
    end
end)

AddEventHandler('onResourceStop', function(res)
    if res ~= NZRL.Resource then return end
    NZ.Shots.DropAll()
    SetNuiFocus(false, false)
end)

-- ── exports ─────────────────────────────────────────────────────────
exports('GetChannel', function()
    local map = NZ.own and NZ.members[NZ.own]
    return NZ.own and tonumber(NZ.own) or nil, map
end)

exports('GetMembers', function()
    local out = {}
    for id, m in pairs(NZ.own and NZ.members[NZ.own] or {}) do out[#out + 1] = m end
    return out
end)

exports('IsTalking', function(id) return NZ.talking[tonumber(id) or NZ.Me()] == true end)
