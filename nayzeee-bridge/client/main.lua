-- The bridge's own police alert and the status panel (client)
RegisterNetEvent('nayzeee-bridge:alert', function(a)
    local c, b = a.coords, a.blip
    local s1, s2 = GetStreetNameAtCoord(c.x, c.y, c.z)
    local street = a.street or GetStreetNameFromHashKey(s1) .. (s2 ~= 0 and ' / ' .. GetStreetNameFromHashKey(s2) or '')
    API.Notify(a.message ~= '' and a.message .. '\n' .. street or street, a.priority == 1 and 'error' or 'warning', a.code .. ' ' .. a.title, 9000)
    if Config.Dispatch.sound then PlaySoundFrontend(-1, 'Lose_1st', 'GTAO_FM_Events_Soundset', true) end

    local blip = AddBlipForCoord(c.x, c.y, c.z)
    SetBlipSprite(blip, b.sprite)
    SetBlipColour(blip, b.color)
    SetBlipScale(blip, b.scale + 0.0)
    SetBlipFlashes(blip, a.priority == 1)
    BeginTextCommandSetBlipName('STRING')
    AddTextComponentSubstringPlayerName(a.code .. ' ' .. a.title)
    EndTextCommandSetBlipName(blip)
    local area
    if b.radius > 0 then
        area = AddBlipForRadius(c.x, c.y, c.z, b.radius)
        SetBlipColour(area, b.color)
        SetBlipAlpha(area, 90)
    end
    SetTimeout(b.seconds * 1000, function()
        RemoveBlip(blip)
        if area then RemoveBlip(area) end
    end)
end)

-- ═══════════════════════════════════════════════════════════
--  STATUS PANEL
-- ═══════════════════════════════════════════════════════════
local open = false
local CLIENT_KINDS = { 'fuel', 'target', 'clothing', 'notify', 'prompt', 'progress' }

RegisterNetEvent('nayzeee-bridge:panel', function(s)
    for _, kind in ipairs(CLIENT_KINDS) do s.systems[kind] = Core.Pick(kind) or false end
    open = true
    SetNuiFocus(true, true)
    SendNUIMessage({ action = 'panel', data = s })
end)

RegisterNUICallback('close', function(_, cb)
    open = false
    SetNuiFocus(false, false)
    cb(1)
end)

local TEST = {
    notify = function()
        for i, kind in ipairs({ 'success', 'info', 'warning', 'error' }) do
            API.Notify('This is how a ' .. kind .. ' message looks.', kind, 'NAYZEEE Bridge')
            if i < 4 then Wait(350) end
        end
    end,
    prompt = function()
        API.ShowPrompt('Open garage', 'E')
        Wait(4000)
        API.HidePrompt()
    end,
    progress = function() API.Progress({ label = 'Testing progress', duration = 4000, canCancel = true }) end
}
RegisterNUICallback('test', function(d, cb)
    cb(1)
    if open and TEST[d.what] then CreateThread(TEST[d.what]) end
end)

AddEventHandler('onResourceStop', function(res) if res == Core.Name and open then SetNuiFocus(false, false) end end)

-- ═══════════════════════════════════════════════════════════
--  PHONES THAT ONLY LISTEN TO THE PLAYER'S OWN GAME (server/phone.lua)
-- ═══════════════════════════════════════════════════════════
local PHONE = {
    npwd = function(d)
        exports.npwd:createNotification({ notisId = 'nayzeee:' .. GetGameTimer(), appId = 'MESSAGES', content = d.message, secondaryTitle = d.title,
            keepOpen = false, duration = 8000, path = '/' })
    end,
    qsmail = function(d) TriggerServerEvent(d.res .. ':server:sendNewMail', { sender = d.sender, subject = d.subject, message = d.message, button = {} }) end,
    roadmail = function(d) exports.roadphone:sendMail({ sender = d.sender, subject = d.subject, message = d.message }) end
}
RegisterNetEvent('nayzeee-bridge:phone', function(action, d)
    if PHONE[action] then Core.Try('phone ' .. action, PHONE[action], d) end
end)

-- ═══════════════════════════════════════════════════════════
--  STASHES AND SEARCHING, for inventories that open in the player's own game (server/storage.lua)
-- ═══════════════════════════════════════════════════════════
RegisterNetEvent('nayzeee-bridge:openLegacy', function(kind, id, data)
    if kind == 'jaksam' then Core.Try('open inventory', function() exports.jaksam_inventory:openInventory(id) end) return end
    TriggerServerEvent('inventory:server:OpenInventory', kind, id, data)
    if kind == 'stash' then TriggerEvent('inventory:client:SetCurrentStash', id) end
end)
