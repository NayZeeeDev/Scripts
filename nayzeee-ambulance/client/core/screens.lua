--[[
    Live screens on props. One page (web/dui/screen.html) draws every kind of screen.

      EMS.Screens.Set(key, data, share)   key = Config.PropScreens key; data = table for its drawing, nil = switch off
                                          share = true: players nearby see it too (server checks who may do that)
    A screen exists only while it is used: a lobby board while one is streamed in, the others during a procedure.
]]

EMS.Screens = {}
local S = EMS.Screens
local SIZE = { tv_board = { 1280, 720 }, kiosk = { 640, 960 }, defib = { 640, 400 }, lightbox = { 1024, 768 },
    angio_monitor = { 1024, 768 }, us_cart = { 800, 600 }, blood_mixer = { 512, 256 } }
local live, sentAt = {}, {}

function S.Set(key, data, share)
    if share and (data == nil or GetGameTimer() - (sentAt[key] or -1000) > 220) then
        sentAt[key] = GetGameTimer()
        TriggerServerEvent('ems:screen', key, data)
    end
    local d = live[key]
    if data == nil then
        if d then live[key] = nil d.destroy() end
        return
    end
    if not d then
        local size = SIZE[key] or { 640, 400 }
        d = EMS.UI.Dui('screen.html?kind=' .. key, size[1], size[2])
        live[key] = d
        EMS.UI.Screen(key, d)
        CreateThread(function()             -- the page needs a moment before it can listen
            for n = 1, 12 do
                Wait(250)
                if live[key] ~= d then return end
                if n <= 4 then d.send('locale', EMS.LocaleFor('board', 'priority', 'checkin')) end
                d.send('data', d.last)
            end
        end)
    end
    d.last = data
    d.send('data', data)
end

function S.Live(key) return live[key] ~= nil end

RegisterNetEvent('ems:screen', function(key, data)
    S.Set(key, data, false)
end)
