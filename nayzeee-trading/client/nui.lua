-- Terminal page: opening, closing, focus and batched message delivery.

Terminal = { isOpen = false, busy = false }

local FLUSH_MS = 80          -- at most 12 page updates per second
local pending, onClosed = {}, nil
local CAMERA_ACTIONS = {}

-- ── messaging ───────────────────────────────────────────────────

local function flushLoop()
    while Terminal.isOpen do
        if #pending > 0 then
            SendNUIMessage({ action = 'batch', list = pending })
            pending = {}
        end
        Wait(FLUSH_MS)
    end
    pending = {}
end

local function push(action, data)
    if Terminal.isOpen then
        pending[#pending + 1] = { a = action, d = data }
    else
        SendNUIMessage({ action = action, data = data })
    end
end

-- away = also delivered while the terminal is closed (cards and sounds)
local function relay(name, away)
    RegisterNetEvent('trading:' .. name, function(data)
        if Terminal.isOpen or away then push(name, data) end
    end)
end

for _, name in ipairs({ 'tick', 'news', 'calendar', 'session', 'halt', 'rollover', 'account', 'order' }) do relay(name) end
for _, name in ipairs({ 'fill', 'alert', 'margin', 'notice' }) do relay(name, Config.Notify == 'ui') end

function Terminal.notify(text, kind)
    if Config.Notify == 'ox' then return lib.notify({ description = text, type = kind or 'inform' }) end
    push('notice', { kind = kind or 'info', text = text })
end

if Config.Notify == 'ox' then
    local function away(event, format)
        RegisterNetEvent('trading:' .. event, function(d)
            if Terminal.isOpen then return end
            local text, kind = format(d)
            if text then lib.notify({ title = 'Trading', description = text, type = kind or 'inform' }) end
        end)
    end
    away('notice', function(d) return d.text, d.kind == 'info' and 'inform' or d.kind end)
    away('alert', function(d) return not d.silent and d.text or nil, 'warning' end)
    away('fill', function(d) return ('%s %s %s @ %s'):format(d.side == 'buy' and 'Bought' or 'Sold', d.qty, d.sym, d.price), 'success' end)
    away('margin', function(d) return d.stage == 'call' and 'Margin call: add funds or reduce now' or (d.sym .. ' was liquidated'), 'error' end)
end

function Terminal.sound(name) SendNUIMessage({ action = 'sound', data = name }) end

function Terminal.hint(keys) SendNUIMessage({ action = 'hint', data = keys or false }) end

-- ── opening & closing ───────────────────────────────────────────

-- Asks the server for access and loads everything the page needs.
function Terminal.prepare(device, propId)
    local allowed, why = lib.callback.await('trading:open', false, device, propId)
    if not allowed then return nil, why or 'Unavailable' end
    local response = lib.callback.await('trading:api', false, 'boot', {})
    if response and response.ok then return response.data end
    TriggerServerEvent('trading:closed')
    return nil, response and response.err or 'The market did not answer'
end

function Terminal.show(device, boot, frame, closed)
    Terminal.isOpen, onClosed = true, closed
    SetNuiFocus(true, true)
    SendNUIMessage({ action = 'open', data = { device = device, boot = boot, frame = frame } })
    CreateThread(flushLoop)
end

-- `power` is set when the player chose to close the lid or shut down from the screen.
local function finish(power)
    if not Terminal.isOpen then return end
    Terminal.isOpen = false
    SetNuiFocus(false, false)
    TriggerServerEvent('trading:closed')
    local handler = onClosed
    onClosed = nil
    if handler then CreateThread(function() handler(power) end) end
end

-- Lets the page play its exit animation first; it answers with 'close'.
function Terminal.requestClose()
    if Terminal.isOpen then SendNUIMessage({ action = 'shutdown' }) end
end

RegisterNUICallback('close', function(data, reply)
    reply(true)
    finish(type(data) == 'table' and data.power or nil)
end)

RegisterNUICallback('api', function(request, reply)
    reply(lib.callback.await('trading:api', false, request.action, request.data) or { ok = false, err = 'No response' })
end)

-- Per-player camera sway toggle from the settings page.
function Terminal.onCamera(handler) CAMERA_ACTIONS[#CAMERA_ACTIONS + 1] = handler end

RegisterNUICallback('camera', function(data, reply)
    reply(true)
    for _, handler in ipairs(CAMERA_ACTIONS) do handler(data) end
end)

-- ── fixed terminals & character lifecycle ───────────────────────

function Terminal.useFixed()
    if Terminal.busy then return end
    Terminal.busy = true
    local boot, why = Terminal.prepare('terminal')
    if not boot then
        Terminal.busy = false
        return Terminal.notify(why, 'error')
    end
    Terminal.show('terminal', boot, nil, function() Terminal.busy = false end)
end

for index, t in ipairs(Config.Terminals) do
    if t.blip then
        local blip = AddBlipForCoord(t.coords.x, t.coords.y, t.coords.z)
        SetBlipSprite(blip, t.blip.sprite)
        SetBlipColour(blip, t.blip.color)
        SetBlipScale(blip, t.blip.scale)
        SetBlipAsShortRange(blip, true)
        BeginTextCommandSetBlipName('STRING')
        AddTextComponentSubstringPlayerName(t.blip.label)
        EndTextCommandSetBlipName(blip)
    end
    Bridge.addSphereTarget('trading_terminal_' .. index, t.coords, t.radius, {
        { name = 'trading_terminal', icon = 'fa-solid fa-chart-line', label = t.label, distance = 2.0, onSelect = Terminal.useFixed },
    })
end

CreateThread(function()
    Wait(2000)
    TriggerServerEvent('trading:hello')   -- alerts and fills start arriving without opening a device
end)

AddEventHandler('onResourceStop', function(resource)
    if resource == GetCurrentResourceName() and Terminal.isOpen then SetNuiFocus(false, false) end
end)
