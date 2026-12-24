local _ENV = Sirens if not ON then return end      -- own space, see sirens/shared/env.lua
-- Key presses come from FiveM key mappings, so nothing polls the keyboard.
Keys = {}
local running = false

-- blocks what GTA does with the same keys. The only every-frame work, and only while you work a controller
function Keys.Start()
    if running then return end
    running = true
    CreateThread(function()
        local block = Config.Block
        while Ctl.veh do
            for i = 1, #block do DisableControlAction(0, block[i], true) end
            if Config.ToneKeys and Ctl.st.l > 0 then for c = 157, 165 do DisableControlAction(0, c, true) end end
            Wait(0)
        end
        running = false
    end)
end

local function free() return Ctl.veh and not IsPauseMenuActive() and not IsNuiFocused() end

local function tap(id, label, name, arg)
    RegisterCommand('nzs_' .. id, function() if free() then Ctl.Run(name, arg) end end, false)
    RegisterKeyMapping('nzs_' .. id, 'Siren: ' .. label, 'keyboard', Config.Keys[id] or '')
end
local function press(id, label)
    RegisterCommand('+nzs_' .. id, function() if free() then Ctl.Run(id, true) end end, false)
    RegisterCommand('-nzs_' .. id, function() Ctl.Run(id, false) end, false)
    RegisterKeyMapping('+nzs_' .. id, 'Siren: ' .. label, 'keyboard', Config.Keys[id] or '')
end

tap('lights', 'lights on / off', 'lights')
tap('stage', 'next light stage', 'stage')
tap('siren', 'siren on / off', 'siren')
press('manual', 'manual tone, next tone')
press('horn', 'air horn')
tap('aux', 'second siren', 'aux')
tap('advisorL', 'traffic advisor left', 'advisor', 1)
tap('advisorR', 'traffic advisor right', 'advisor', 2)
tap('advisorC', 'traffic advisor center', 'advisor', 3)
tap('takedown', 'takedown lights', 'takedown')
tap('alleyL', 'left alley light', 'alleyL')
tap('alleyR', 'right alley light', 'alleyR')
tap('spotlight', 'searchlight', 'spotlight')
tap('scene', 'scene mode', 'scene')
tap('signalL', 'left turn signal', 'signal', 1)
tap('signalR', 'right turn signal', 'signal', 2)
tap('rumbler', 'rumbler', 'rumbler')
press('pa', 'loudspeaker')
tap('lock', 'lock the controller', 'lock')

if Config.ToneKeys then
    for i = 1, 9 do
        RegisterCommand('nzs_tone' .. i, function() if free() and Ctl.st.l > 0 then Ctl.Run('tone', i) end end, false)
        RegisterKeyMapping('nzs_tone' .. i, 'Siren: tone ' .. i, 'keyboard', tostring(i))
    end
end

local held = false
RegisterCommand('+nzs_hazards', function()
    if not free() then return end
    held = true
    SetTimeout(Config.HazardHold, function() if held and free() then held = false Ctl.Run('signal', 3) end end)
end, false)
RegisterCommand('-nzs_hazards', function() held = false end, false)
RegisterKeyMapping('+nzs_hazards', 'Siren: hazard lights (hold)', 'keyboard', Config.Keys.hazards or '')

RegisterCommand('nzs_panel', function() if free() then UI.Mouse(true) end end, false)
RegisterKeyMapping('nzs_panel', 'Siren: use the panel with the mouse', 'keyboard', Config.Keys.panel or '')
