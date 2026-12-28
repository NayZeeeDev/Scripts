--[[
    nayzeee-cryptomining - shows the next step on the screen and lets the thing to use glow. No loop: the outline
    is a flag of the object.
]]

local step, glow = nil, {}
local off = GetResourceKvpString('nayzeee-cryptomining:guide') == 'off'

local function unglow()
    for _, e in ipairs(glow) do if DoesEntityExist(e) then SetEntityDrawOutline(e, false) end end
    glow = {}
end

local function targets(s)
    local t = Guide.Steps[s.step].target
    if t == 'panel' then local p = Room.panels[1] return p and { p.box, p.door } or {} end
    if t == 'laptop' then return { Room.LaptopEntity() } end
    if t == 'rack' and s.rack then return { World.Entity(s.rack) } end
    return {}
end

--- s = { step, rack, pickup } from the server, nil = nothing to show
function Guide.Show(s)
    unglow()
    step = Grid.inside and not Grid.inside.guest and s or nil
    if not step or off then SendNUIMessage({ action = 'guide' }) return end
    local d = Guide.Steps[step.step]
    for _, e in pairs(targets(step)) do
        if e and DoesEntityExist(e) then
            SetEntityDrawOutline(e, true)
            glow[#glow + 1] = e
        end
    end
    SetEntityDrawOutlineColor(8, 175, 162, 255)
    SendNUIMessage({ action = 'guide', n = step.step, total = #Guide.Steps, title = d.title, how = Target.Hint,
        text = step.pickup and 'Your order waits at the depot. On the laptop, open Hardware Store and press Pick up.' or d.text })
end

function Guide.Clear() unglow() step = nil SendNUIMessage({ action = 'guide' }) end

function Guide.Toggle()
    off = not off
    SetResourceKvp('nayzeee-cryptomining:guide', off and 'off' or 'on')
    Guide.Show(step)
    return not off
end

RegisterNUICallback('guide', function(_, cb) cb({ on = Guide.Toggle() }) end)

if Config.Guide.enabled then
    RegisterCommand(Config.Guide.command, function()
        Grid.Toast('info', nil, Guide.Toggle() and 'The step by step help is on' or 'The step by step help is off')
    end, false)
    TriggerEvent('chat:addSuggestion', '/' .. Config.Guide.command, 'Mining: step by step help on or off')
end
