-- Live events, alert card, blips on the game map.
local unitBlips, callBlips = {}, {}
local D = Config.Dispatch
local lastAlert, me = nil, GetPlayerServerId(PlayerId())

local function label(blip, text)
    BeginTextCommandSetBlipName('STRING')
    AddTextComponentSubstringPlayerName(text)
    EndTextCommandSetBlipName(blip)
end

function ClearBlips()
    for _, b in pairs(unitBlips) do RemoveBlip(b) end
    for _, b in pairs(callBlips) do RemoveBlip(b.blip) if b.area then RemoveBlip(b.area) end end
    unitBlips, callBlips, lastAlert = {}, {}, nil
    if DrawZones then DrawZones({}) end
end

local function removeCall(id)
    local b = callBlips[id]
    if not b then return end
    RemoveBlip(b.blip)
    if b.area then RemoveBlip(b.area) end
    callBlips[id] = nil
end

local COLOURS = { [1] = 1, [2] = 47, [3] = 38 }
local function addCall(c)
    removeCall(c.id)
    local blip = AddBlipForCoord(c.x, c.y, c.z or 0.0)
    SetBlipSprite(blip, c.panic and 161 or c.service == 'ems' and 153 or 161)
    SetBlipColour(blip, COLOURS[c.priority] or 47)
    SetBlipScale(blip, c.panic and 1.3 or 0.9)
    if c.priority == 1 then SetBlipFlashes(blip, true) end
    label(blip, (c.code ~= '' and c.code .. ' ' or '') .. c.title)
    callBlips[c.id] = { blip = blip }
    SetTimeout(D.callBlipTime * 1000, function()
        local b = callBlips[c.id]
        if b and b.blip == blip and not b.mine then removeCall(c.id) end
    end)
end

local function units(list)
    if not D.unitBlips or not MDT.service or Linked() then return end
    local seen = {}
    for _, u in ipairs(list) do
        if u.src ~= me then
            seen[u.id] = true
            local b = unitBlips[u.id]
            if not b or not DoesBlipExist(b) then
                b = AddBlipForCoord(u.x, u.y, u.z + 0.0)
                SetBlipSprite(b, 1)
                SetBlipScale(b, 0.8)
                SetBlipCategory(b, 7)
                ShowHeadingIndicatorOnBlip(b, true)
                unitBlips[u.id] = b
            end
            SetBlipCoords(b, u.x, u.y, u.z + 0.0)
            SetBlipRotation(b, u.h)
            SetBlipColour(b, u.blip or 38)
            label(b, u.tag .. ' ' .. u.name)
        end
    end
    for id, b in pairs(unitBlips) do if not seen[id] then RemoveBlip(b) unitBlips[id] = nil end end
end

local function beep(priority)
    PlaySoundFrontend(-1, priority == 1 and 'TIMER_STOP' or 'Menu_Accept', priority == 1 and 'HUD_MINI_GAME_SOUNDSET' or 'Phone_SoundSet_Default', true)
end

RegisterNetEvent('nzm:live', function(event, payload)
    if event == 'pos' then units(payload)
    elseif event == 'call:new' then
        if MDT.service and not Linked() then
            addCall(payload)
            beep(payload.priority)
            lastAlert = { id = payload.id, at = GetGameTimer() }
            local pos = GetEntityCoords(PlayerPedId())
            payload.distance = math.floor(#(vector2(pos.x, pos.y) - vector2(payload.x, payload.y)))
            UI('alert', { call = payload, seconds = D.cardTime, key = KeyName('nzm_respond', D.respondKey) })
        end
    elseif event == 'call:close' then
        removeCall(payload.id)
        if lastAlert and lastAlert.id == payload.id then lastAlert = nil end
    elseif event == 'call' then
        if callBlips[payload.id] then label(callBlips[payload.id].blip, (payload.code ~= '' and payload.code .. ' ' or '') .. payload.title) end
    elseif event == 'alpr:hit' then
        beep(1)
        ALPRPin(payload.x, payload.y)
        Toast('warning', 'ALPR hit ' .. payload.plate, payload.reason .. (payload.street ~= '' and '. ' .. payload.street or ''))
    elseif event == 'bolo:new' and not MDT.open then
        Toast('info', 'New BOLO', (payload.plate or payload.name or '') .. ', ' .. payload.title)
    elseif event == 'chat' and not MDT.open then
        UI('chatping', payload)
    elseif event == 'toast' then
        Toast(payload.kind, payload.title, payload.message)
    end
    if MDT.open then UI('live', { event = event, payload = payload }) end
end)

-- own status changed: keep the route of the current call
RegisterNetEvent('nzm:status', function(status, call)
    for id, b in pairs(callBlips) do
        if b.mine and (not call or call.id ~= id) then SetBlipRoute(b.blip, false) removeCall(id) end
    end
    if call and not Linked() then
        if not callBlips[call.id] then addCall(call) end
        local b = callBlips[call.id]
        b.mine = true
        SetBlipFlashes(b.blip, false)
        SetBlipRoute(b.blip, status == 'enroute')
    end
    UI('status', { status = status, call = call })
end)

-- the key a player really uses for a command (they can rebind it)
function KeyName(command, fallback)
    local name = GetControlInstructionalButton(0, joaat(command) | 0x80000000, true)
    if type(name) == 'string' and name:sub(1, 2) == 't_' then return name:sub(3) end
    return fallback or ''
end

RegisterCommand('nzm_respond', function()
    if WelfareOk() then return end
    if not lastAlert or not MDT.service or GetGameTimer() - lastAlert.at > D.cardTime * 1000 then return end
    local id = lastAlert.id
    lastAlert = nil
    local res = Request('dispatch:respond', { id = id })
    UI('alertdone', id)
    if res.ok then Toast('success', 'Responding', 'Route set to the call.') else Toast('warning', nil, res.error) end
end, false)
RegisterKeyMapping('nzm_respond', 'MDT: respond to the newest call', 'keyboard', D.respondKey or '')
if D.panicKey then RegisterKeyMapping(D.panicCommand, 'MDT: panic button', 'keyboard', D.panicKey) end
