-- Zones on the game map, the pursuit card and the welfare check.
local blips, asked = {}, nil

local function text(blip, name)
    BeginTextCommandSetBlipName('STRING')
    AddTextComponentSubstringPlayerName(name)
    EndTextCommandSetBlipName(blip)
end

function DrawZones(list)
    for _, b in ipairs(blips) do RemoveBlip(b) end
    blips = {}
    if not Config.Zones.blips or not MDT.service then return end
    for _, z in ipairs(list or {}) do
        local area = AddBlipForRadius(z.x, z.y, 0.0, z.r + 0.0)
        SetBlipColour(area, z.colour or 25)
        SetBlipAlpha(area, 90)
        local dot = AddBlipForCoord(z.x, z.y, 0.0)
        SetBlipSprite(dot, 1)
        SetBlipScale(dot, 0.6)
        SetBlipColour(dot, z.colour or 25)
        text(dot, z.label)
        blips[#blips + 1], blips[#blips + 2] = area, dot
    end
end

RegisterNetEvent('nzm:duty', function(service)
    if not service then return end
    SetTimeout(500, function()
        local res = Request('map:zones')
        if res.ok then DrawZones(res.data) end
    end)
end)

RegisterNetEvent('nzm:live', function(event, payload)
    if event == 'zones' then DrawZones(payload)
    elseif event == 'pursuit' or event == 'pursuit:end' then UI('pursuit', event == 'pursuit' and payload or { over = payload })
    elseif event == 'bulletin' and not MDT.open then Toast(payload.kind == 'urgent' and 'warning' or 'info', 'New bulletin', payload.title) end
end)

-- traffic stop took long: answer with the respond key, or in the MDT
RegisterNetEvent('nzm:welfare', function(seconds)
    asked = GetGameTimer() + seconds * 1000
    PlaySoundFrontend(-1, 'TIMER_STOP', 'HUD_MINI_GAME_SOUNDSET', true)
    UI('welfare', { seconds = seconds, key = KeyName('nzm_respond', Config.Dispatch.respondKey) })
end)
function WelfareOk()
    if not asked or GetGameTimer() > asked then return false end
    asked = nil
    CreateThread(function() Request('stops:ok') UI('welfare', false) Toast('success', nil, 'Dispatch knows you are fine.') end)
    return true
end
RegisterNUICallback('welfareok', function(_, cb) cb(WelfareOk()) end)

AddEventHandler('onResourceStop', function(res) if res == RES then for _, b in ipairs(blips) do RemoveBlip(b) end end end)
