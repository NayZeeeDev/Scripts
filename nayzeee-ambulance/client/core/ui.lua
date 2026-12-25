--[[
    Lua <-> web page.

      EMS.UI.Open(view, data, opts)    opts: focus (true) cursor (true) keepInput (false)   one focused view at a time
      EMS.UI.Close(view)               EMS.UI.IsOpen(view)      EMS.UI.Send(view, message, data)
      EMS.UI.On(name, fn(data) -> result)          web: UI.post(name, data)
      EMS.UI.OnClose(view, fn)         runs once when the view closes for any reason
      EMS.UI.Toast{ message, type, title }   EMS.UI.Prompt(id, { key, label, sub })  EMS.UI.HidePrompt(id)
      EMS.UI.Dock(data | nil)          the bottom dock without a focused view (same format as UI.dock in web/core/ui.js)
      EMS.UI.Progress(label, ms, { cancel = true }) -> bool    waits; X cancels
      EMS.UI.Dui(file, w, h) -> { send(message, data), txd, tex, destroy() }     a live screen page from web/dui/
      EMS.UI.Screen(key, dui)          puts the page on a prop's screen texture (Config.PropScreens[key]); nil = original
]]

EMS.UI = {}
local UI = EMS.UI
local ready, queue = false, {}
local open, onClose, focused = {}, {}, nil

local function send(msg)
    if ready then SendNUIMessage(msg) else queue[#queue + 1] = msg end
end

RegisterNUICallback('ready', function(_, cb)
    ready = true
    SendNUIMessage({ t = 'config', data = { inGame = true, accent = Config.UI.accent, renderScale = Config.UI.renderScale,
        adaptive = Config.UI.adaptive, sounds = Config.UI.sounds, locale = EMS.Locale } })
    for _, m in ipairs(queue) do SendNUIMessage(m) end
    queue = {}
    cb({ ok = true })
end)

function UI.On(name, fn)
    RegisterNUICallback(name, function(data, cb)
        CreateThread(function()
            local ok, res = pcall(fn, data)
            if not ok then EMS.Warn('ui ' .. name .. ': ' .. tostring(res)) res = { ok = false } end
            cb(res == nil and { ok = true } or res)
        end)
    end)
end

function UI.Open(view, data, opts)
    opts = opts or {}
    open[view] = true
    send({ t = 'open', view = view, data = data or {} })
    if opts.focus ~= false then
        focused = view
        SetNuiFocus(true, opts.cursor ~= false)
        SetNuiFocusKeepInput(opts.keepInput == true)
    end
end

function UI.Close(view)
    if not open[view] then return end
    open[view] = nil
    send({ t = 'close', view = view })
    if focused == view then
        focused = nil
        SetNuiFocus(false, false)
        SetNuiFocusKeepInput(false)
    end
    local fn = onClose[view]
    onClose[view] = nil
    if fn then fn() end
end

function UI.IsOpen(view) return open[view] == true end
function UI.Focused() return focused end
function UI.OnClose(view, fn) onClose[view] = fn end
function UI.Send(view, message, data) send({ t = 'msg', view = view, m = message, data = data }) end

-- the page asks to be closed (Esc, a close button)
UI.On('close', function(data) if type(data) == 'table' and data.view then UI.Close(data.view) end end)

function UI.Toast(data) send({ t = 'toast', data = data }) end
AddEventHandler('nza:ui:toast', UI.Toast)
RegisterNetEvent('nza:ui:toast')

function UI.Prompt(id, data) send({ t = 'prompt', id = id, data = data }) end
function UI.HidePrompt(id) send({ t = 'prompt', id = id }) end
function UI.Dock(data) send({ t = 'dock', data = data or false }) end

local progress = nil
function UI.Progress(label, ms, opts)
    if progress then return false end
    opts = opts or {}
    progress = { stop = false }
    local mine = progress
    send({ t = 'progress', data = { label = label, ms = ms, cancel = opts.cancel ~= false } })
    local done = GetGameTimer() + ms
    while GetGameTimer() < done and not mine.stop do
        DisableControlAction(0, 73, true)
        DisableControlAction(0, 24, true)
        DisableControlAction(0, 25, true)
        if opts.freeze ~= false then
            for _, c in ipairs({ 30, 31, 21, 22 }) do DisableControlAction(0, c, true) end
        end
        if opts.cancel ~= false and IsDisabledControlJustPressed(0, 73) then mine.stop = true end
        if opts.check and not opts.check() then mine.stop = true end
        Wait(0)
    end
    progress = nil
    send({ t = 'progress', data = false })
    return not mine.stop
end
function UI.Busy() return progress ~= nil end

-- ── live screens ────────────────────────────────────────────────────────────

local duis, seq = {}, 0
function UI.Dui(file, w, h)
    seq = seq + 1
    local url = ('nui://%s/web/dui/%s'):format(EMS.Resource, file)
    local obj = CreateDui(url, w, h)
    local txd, tex = 'ems_dui_' .. seq, 'screen'
    CreateRuntimeTextureFromDuiHandle(CreateRuntimeTxd(txd), tex, GetDuiHandle(obj))
    local d = { txd = txd, tex = tex, obj = obj }
    function d.send(message, data) if d.obj then SendDuiMessage(d.obj, json.encode({ m = message, data = data })) end end
    function d.destroy()
        if not d.obj then return end
        if d.key then UI.Screen(d.key, nil) end
        DestroyDui(d.obj)
        d.obj, duis[d] = nil, nil
    end
    duis[d] = true
    return d
end

function UI.Screen(key, dui)
    local s = Config.PropScreens[key]
    if not s then return end
    if dui then
        AddReplaceTexture(s.txd, s.tex, dui.txd, dui.tex)
        dui.key = key
    else
        RemoveReplaceTexture(s.txd, s.tex)
    end
end

-- your own state can change under an open view: going down closes it
EMS.Bus.On('me:state', function(new)
    if new ~= EMS.Const.HEALTHY and focused and focused ~= 'downed' then UI.Close(focused) end
end)

AddEventHandler('onResourceStop', function(res)
    if res ~= EMS.Resource then return end
    SetNuiFocus(false, false)
    for d in pairs(duis) do d.destroy() end
end)
