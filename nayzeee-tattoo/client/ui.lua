--[[
    NAYZEEE TATTOO - Client: NUI wrapper (NZT.UI)

    One NUI page (nui/index.html) in the NAYZEEE style. Blocking helpers run
    inside a thread and return when the player answers.

      UI.Send(action, data)
      UI.Notify(kind, title, text)             kind: success | error | warn | info
      UI.Progress({ label, duration, icon })  → true | false (cancelled with X)
      UI.Confirm({ title, text, confirm, cancel, danger, icon, timeout }) → true | false | nil (timed out)
      UI.Menu({ title, sub, icon, items = { { id, label, desc, icon, disabled, right, tag } } }) → id | nil
      UI.Hud(data | false)                     first-person session overlay (no focus)
      UI.Printer(open, data)                   thermal printer catalog
      UI.Trace({ glyph, pass, seconds, tolerance }) → true | false
]]

NZT.UI = {}
local UI = NZT.UI

local pending = {}        -- kind → promise
local focusStack = 0
local ready = false

function UI.Send(action, data)
    SendNUIMessage({ action = action, data = data or {} })
end

local function focus(on)
    focusStack = math.max(0, focusStack + (on and 1 or -1))
    SetNuiFocus(focusStack > 0, focusStack > 0)
end

local function waitFor(kind)
    if pending[kind] then pending[kind]:resolve(nil) end
    local p = promise.new()
    pending[kind] = p
    return p
end

local function resolve(kind, value)
    local p = pending[kind]
    if p then pending[kind] = nil p:resolve(value) end
end

-- ═══════════════════════════════════════════════════════════════════════════
-- NOTIFY / PROGRESS
-- ═══════════════════════════════════════════════════════════════════════════

function UI.Notify(kind, title, text)
    if Config.UI.notify == 'ox' then
        lib.notify({ type = kind == 'warn' and 'warning' or kind, title = title, description = text })
        return
    end
    UI.Send('notify', { type = kind, title = title, text = text })
end

RegisterNetEvent(NZT.Event('notify'), function(d) UI.Notify(d.type, d.title, d.text) end)

local CANCEL_KEY = 73 -- X

function UI.Progress(opts)
    if Config.UI.progress == 'ox' then
        return lib.progressCircle({
            duration = opts.duration, label = opts.label, position = 'bottom', canCancel = opts.canCancel ~= false,
            disable = { move = true, car = true, combat = true, mouse = false },
        })
    end
    UI.Send('progress', { label = opts.label, duration = opts.duration, icon = opts.icon or 'timer', canCancel = opts.canCancel ~= false })
    local stop = GetGameTimer() + opts.duration
    while GetGameTimer() < stop do
        DisableControlAction(0, 30, true) DisableControlAction(0, 31, true)
        DisableControlAction(0, 21, true) DisableControlAction(0, 22, true)
        DisableControlAction(0, 24, true) DisableControlAction(0, 25, true)
        if opts.canCancel ~= false and IsControlJustPressed(0, CANCEL_KEY) then
            UI.Send('progressCancel')
            return false
        end
        if opts.abort and opts.abort() then
            UI.Send('progressCancel')
            return false
        end
        Wait(0)
    end
    return true
end

-- ═══════════════════════════════════════════════════════════════════════════
-- CONFIRM / MENU
-- ═══════════════════════════════════════════════════════════════════════════

function UI.Confirm(opts)
    local p = waitFor('confirm')
    focus(true)
    UI.Send('confirm', opts)
    if opts.timeout then
        SetTimeout(opts.timeout * 1000, function()
            if pending.confirm == p then UI.Send('confirmClose') resolve('confirm', nil) end
        end)
    end
    local res = Citizen.Await(p)
    focus(false)
    return res
end

RegisterNUICallback('confirm', function(d, cb) resolve('confirm', d and d.ok == true) cb({}) end)

function UI.Menu(opts)
    local p = waitFor('menu')
    focus(true)
    UI.Send('menu', opts)
    local res = Citizen.Await(p)
    focus(false)
    return res
end

RegisterNUICallback('menu', function(d, cb) resolve('menu', d and d.id) cb({}) end)

-- ═══════════════════════════════════════════════════════════════════════════
-- HUD (no focus)
-- ═══════════════════════════════════════════════════════════════════════════

function UI.Hud(data)
    if data == false then UI.Send('hud', { hide = true }) return end
    UI.Send('hud', data)
end

-- ═══════════════════════════════════════════════════════════════════════════
-- PRINTER
-- ═══════════════════════════════════════════════════════════════════════════

local printerOpen = false
UI.OnPrint = nil -- set by client/station.lua

function UI.Printer(open, data)
    if open and not printerOpen then
        printerOpen = true
        focus(true)
        UI.Send('printer', data)
    elseif not open and printerOpen then
        printerOpen = false
        UI.Send('printerClose')
        focus(false)
    end
end

RegisterNUICallback('printer:print', function(d, cb)
    if not UI.OnPrint then cb({ ok = false, error = 'Printer offline' }) return end
    CreateThread(function() cb(UI.OnPrint(d.key) or { ok = false }) end)
end)

RegisterNUICallback('printer:close', function(_, cb)
    if printerOpen then printerOpen = false focus(false) end
    cb({})
end)

-- ═══════════════════════════════════════════════════════════════════════════
-- TRACE (freehand sketch minigame, NUI has the mouse)
-- ═══════════════════════════════════════════════════════════════════════════

UI.OnTraceHold = nil -- set by client/artist.lua (marker sound on / off)

function UI.Trace(opts)
    local p = waitFor('trace')
    focus(true)
    UI.Send('trace', opts)
    local res = Citizen.Await(p)
    focus(false)
    return res == true
end

RegisterNUICallback('trace:hold', function(d, cb) if UI.OnTraceHold then UI.OnTraceHold(d.hold == true) end cb({}) end)
RegisterNUICallback('trace:done', function(_, cb) resolve('trace', true) cb({}) end)
RegisterNUICallback('trace:cancel', function(_, cb) resolve('trace', false) cb({}) end)
RegisterNUICallback('cam:zoom', function(d, cb) if NZT.Cam then NZT.Cam.Zoom(tonumber(d.dir) or 0) end cb({}) end)

-- ═══════════════════════════════════════════════════════════════════════════
-- GENERIC
-- ═══════════════════════════════════════════════════════════════════════════

RegisterNUICallback('close', function(_, cb)
    resolve('menu', nil)
    resolve('confirm', false)
    cb({})
end)

RegisterNUICallback('ready', function(_, cb)
    ready = true
    UI.Send('shape', { shape = Config.UI.shape })
    cb({ audio = Config.Audio.backend == 'nui' })
end)

function UI.Ready() return ready end

function UI.Reset()
    for k in pairs(pending) do resolve(k, nil) end
    focusStack = 0
    printerOpen = false
    SetNuiFocus(false, false)
    UI.Send('reset')
end
