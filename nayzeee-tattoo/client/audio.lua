--[[
    NAYZEEE TATTOO - Client: 3D spatial audio (NZT.Audio)

    The server announces sounds (server/sound.lua); this file plays them and
    positions them every 100 ms from the rendered camera:
        gain = volume × (1 - distance / range)²     pan = side of the camera the source is on
    so the machine buzz follows the artist around the room and moves across
    your ears as you turn.

    Backends
      'nui'    nui/app/audio.js - WebAudio, gapless loops, crossfaded layers
      'xsound' xsound's PlayUrlPos (one layer at a time)

    Local requests (artist side)
      Audio.Start(name, layer?)   Audio.Layer(name, layer)   Audio.Stop(name)
      'machine' is one sound with two layers: 'idle' (hovering) and 'skin' (needle on skin)
]]

NZT.Audio = {}
local Audio = NZT.Audio

local live = {}          -- id → { netId, coords, name, layer }
local mixing = false
local XS = 'xsound'

local function layersFor(name)
    local s = Config.Audio.sounds
    if name == 'machine' then
        return { idle = s.machine_idle, skin = s.machine_skin }, true
    end
    local def = s[name]
    if not def then return nil end
    return { main = def }, def.loop == true
end

local function url(file)
    return ('https://cfx-nui-%s/nui/sounds/%s'):format(NZT.Resource, file)
end

local function sourcePos(s)
    if s.netId and NetworkDoesNetworkIdExist(s.netId) then
        local ent = NetworkGetEntityFromNetworkId(s.netId)
        if ent and ent ~= 0 and DoesEntityExist(ent) then
            if IsEntityAPed(ent) then return GetPedBoneCoords(ent, 57005, 0.0, 0.0, 0.0) end
            return GetEntityCoords(ent)
        end
    end
    return s.coords and NZT.Vec(s.coords) or nil
end

-- ═══════════════════════════════════════════════════════════════════════════
-- MIXER
-- ═══════════════════════════════════════════════════════════════════════════

-- gain / pan of one source as heard from the rendered camera
local function gainPan(s, cam, rx, ry)
    local p = sourcePos(s)
    if not p then return 0.0, 0.0, nil end
    local d = p - cam
    local f = NZT.Clamp(1.0 - #d / Config.Audio.range, 0.0, 1.0)
    local pan = 0.0
    local flat = math.sqrt(d.x * d.x + d.y * d.y)
    if flat > 0.05 then pan = NZT.Clamp((d.x * rx + d.y * ry) / flat, -1.0, 1.0) * 0.85 end
    return Config.Audio.volume * f * f, pan, p
end

local function listener()
    local yaw = math.rad(GetFinalRenderedCamRot(2).z)
    return GetFinalRenderedCamCoord(), math.cos(yaw), math.sin(yaw)
end

local function mixOnce()
    local cam, rx, ry = listener()
    local out = {}
    for id, s in pairs(live) do
        local gain, pan, p = gainPan(s, cam, rx, ry)
        if Config.Audio.backend == XS then
            if p then
                pcall(function() exports[XS]:Position(id, p) end)
            end
        else
            out[#out + 1] = { id = id, gain = gain, pan = pan }
        end
    end
    if #out > 0 then NZT.UI.Send('audio:mix', { list = out }) end
end

local function ensureMixer()
    if mixing then return end
    mixing = true
    CreateThread(function()
        while next(live) do
            mixOnce()
            Wait(100)
        end
        mixing = false
    end)
end

-- ═══════════════════════════════════════════════════════════════════════════
-- PLAYBACK
-- ═══════════════════════════════════════════════════════════════════════════

local function play(payload)
    local layers, loop = layersFor(payload.name)
    if not layers then return end
    local active = payload.layer or (payload.name == 'machine' and 'idle' or 'main')
    live[payload.id] = { netId = payload.netId, coords = payload.coords, name = payload.name, layer = active, layers = layers, loop = loop }

    if Config.Audio.backend == XS then
        local def = layers[active]
        local p = sourcePos(live[payload.id]) or GetEntityCoords(PlayerPedId())
        pcall(function()
            exports[XS]:PlayUrlPos(payload.id, url(def.file), (def.volume or 1.0) * Config.Audio.volume, p, loop)
            exports[XS]:Distance(payload.id, Config.Audio.range)
        end)
        if not loop then SetTimeout(12000, function() live[payload.id] = nil end) end
    else
        local list = {}
        for k, def in pairs(layers) do list[k] = { file = def.file, volume = def.volume or 1.0 } end
        local gain, pan = gainPan(live[payload.id], listener())
        NZT.UI.Send('audio:play', { id = payload.id, layers = list, active = active, loop = loop, gain = gain, pan = pan })
    end
    ensureMixer()
end

local function setLayer(id, layer)
    local s = live[id]
    if not s or s.layer == layer then return end
    s.layer = layer
    if Config.Audio.backend == XS then
        local def = s.layers[layer]
        if not def then return end
        local p = sourcePos(s) or GetEntityCoords(PlayerPedId())
        pcall(function()
            exports[XS]:Destroy(id)
            exports[XS]:PlayUrlPos(id, url(def.file), (def.volume or 1.0) * Config.Audio.volume, p, true)
            exports[XS]:Distance(id, Config.Audio.range)
        end)
    else
        NZT.UI.Send('audio:layer', { id = id, active = layer })
    end
end

local function stop(id)
    if not live[id] then return end
    live[id] = nil
    if Config.Audio.backend == XS then
        pcall(function() exports[XS]:Destroy(id) end)
    else
        NZT.UI.Send('audio:stop', { id = id })
    end
end

RegisterNetEvent(NZT.Event('sound:play'), play)
RegisterNetEvent(NZT.Event('sound:layer'), setLayer)
RegisterNetEvent(NZT.Event('sound:stop'), stop)

RegisterNUICallback('audio:ended', function(d, cb)
    if d and d.id and live[d.id] and not live[d.id].loop then live[d.id] = nil end
    cb({})
end)

-- ═══════════════════════════════════════════════════════════════════════════
-- LOCAL REQUESTS (validated and relayed by the server)
-- ═══════════════════════════════════════════════════════════════════════════

function Audio.Start(name, layer) TriggerServerEvent(NZT.Event('sound:request'), name, layer) end
function Audio.Layer(name, layer) TriggerServerEvent(NZT.Event('sound:layer'), name, layer) end
function Audio.Stop(name) TriggerServerEvent(NZT.Event('sound:stop'), name) end

function Audio.StopEverything()
    for id in pairs(live) do stop(id) end
end
