-- Everything said to and heard from the page. Screens follow web/INTEGRATION.md:
-- lists are numbered from 0 there, in the order of the lists in config/services.lua.
UI = { screen = nil, loaded = false }

local function post(message) SendNUIMessage(message) end
function Toast(text) post({ action = 'toast', message = text }) end
RegisterNetEvent('nz_salon:toast', Toast)

local focused = false
function UI.focus(on)
    if focused ~= on then focused = on; SetNuiFocus(on, on) end
end

-- Shift bar --------------------------------------------------------------------
local clockAt, clockFrom = 0, 0
local function elapsed() return clockFrom + math.floor((GetGameTimer() - clockAt) / 1000) end
local function barShown() return C.working() and C.shift.open and C.near end
local function bar()
    local s = C.shift
    return { clean = s.clean, served = s.served, rating = s.rating, revenue = s.revenue, seconds = elapsed(), running = s.open }
end

-- Screens ------------------------------------------------------------------------
--- Show a screen. focus gives the page the mouse and keyboard.
function UI.open(screen, data, focus)
    data = data or {}
    data.shift, data.shiftOn = bar(), barShown() == true
    UI.screen = screen
    post({ action = 'open', screen = screen, data = data })
    UI.focus(focus == true)
end

--- Change part of the screen that is up.
function UI.update(data) if UI.screen then post({ action = 'update', data = data }) end end

--- Back to playing: only the shift bar, or nothing.
local resting
function UI.rest()
    UI.screen, resting = nil, barShown() == true
    UI.focus(false)
    if resting then post({ action = 'open', screen = 'shift', data = { shift = bar() } }) else post({ action = 'close' }) end
end

function PushHud()
    if UI.screen then UI.update({ shift = bar(), shiftOn = barShown() == true })
    elseif (barShown() == true) ~= resting then UI.rest()
    elseif resting then post({ action = 'update', data = { shift = bar() } }) end
end

Watch('shift', 'nzShift', function(v)
    if v.open and not C.wasOpen then
        C.wasOpen = true
        CreateThread(function() clockFrom, clockAt = Call('elapsed', nil, true) or 0, GetGameTimer(); PushHud() end)
    elseif not v.open then C.wasOpen = false end
    PushHud()
end)

-- Guide: the card on the right that says what to do now -----------------------------
-- { title, hint, value = 0..1, rows = { { name, value } } }. Only changes are sent;
-- false removes a field and nil hides the card.
local guide
function Guide(t)
    if not t then
        if guide then guide = nil; post({ action = 'guide' }) end
        return
    end
    local before = guide and json.encode(guide)
    guide = guide or {}
    for k, v in pairs(t) do guide[k] = v or nil end
    if json.encode(guide) ~= before then post({ action = 'guide', data = guide }) end
end

local prompt
function UI.prompt(p)
    local key = p and table.concat({ p.key, p.title, p.sub or '', p.also and p.also.text or '' }, '|') or nil
    if key ~= prompt then prompt = key; post({ action = 'prompt', data = p }) end
end

-- Callbacks ------------------------------------------------------------------------
--- fn(data) returns true or a table of new state for the page, plus an optional
--- message. Returning nil and a text refuses, and the page shows the text.
function UI.on(name, fn)
    RegisterNUICallback(name, function(data, cb)
        CreateThread(function()
            local ok, res, text = pcall(fn, data or {})
            if not ok then print('[nayzeee-salon] ' .. name .. ': ' .. tostring(res)); cb({ ok = false, error = 'Something went wrong. Try again.' })
            elseif res == nil then cb({ ok = false, error = text or 'That is not available right now.' })
            else cb({ ok = true, data = type(res) == 'table' and res or nil, message = text }) end
        end)
    end)
end

--- What Escape and the close button do on each screen. Returning nil and a text keeps it open.
UI.closers = {}
UI.on('close', function()
    local fn = UI.closers[UI.screen]
    if fn then
        local ok, err = fn()
        if ok == nil then return nil, err end
    end
    C.busy = false
    UI.rest()
    return true
end)

-- Numbers for the page, ids for the game ---------------------------------------------
local SERVICE = { nails = 0, cut = 1, dye = 2 }
local function index(list, id) local _, i = Logic.find(list, id); return i and i - 1 or nil end
local function entry(list, i) return Logic.num(i) and list[i + 1] and list[i + 1].id or nil end

function UI.request(kind, req)
    return { service = SERVICE[kind], style = index(Config.Cuts, req.cut), dye = index(Config.Dyes, req.dye), shape = index(Config.Shapes, req.shape),
        shade = index(Config.Polishes, req.polish), length = req.length and req.length - 1 or nil }
end

--- The page's choice as kind and request. The server checks it against the menu.
function UI.choice(d)
    if d.service == 1 then return 'cut', { cut = entry(Config.Cuts, d.style) } end
    if d.service == 2 then return 'dye', { dye = entry(Config.Dyes, d.dye) } end
    return 'nails', { shape = entry(Config.Shapes, d.shape), polish = entry(Config.Polishes, d.shade), length = Logic.num(d.length) and d.length + 1 or nil }
end
function UI.mood(name) return index(Config.Moods, name) or 2 end
function UI.product(i) return Logic.num(i) and Logic.productList[i + 1] or nil end
function UI.hex(c) return ('#%02x%02x%02x'):format(c[1], c[2], c[3]) end

--- Uses left in every bottle on the shelf, and the spares behind it.
function UI.stock()
    local uses, spare = {}, {}
    for i, p in ipairs(Logic.productList) do
        local s = C.stock[p.id]
        uses[i], spare[i] = s and s[2] == 1 and s[1] or 0, s and s[3] or 0
    end
    return uses, spare
end

--- The menu, sent once so that the config decides every name, colour and price.
UI.on('ready', function()
    UI.loaded = true
    local function list(from) local out = {}; for i, v in ipairs(from) do out[i] = { name = v.name, hex = v.rgb and UI.hex(v.rgb), price = v.price, size = v.size } end; return out end
    return { catalog = {
        dyes = list(Config.Dyes), polishes = list(Config.Polishes), cuts = list(Config.Cuts), shapes = list(Config.Shapes), designs = list(Config.Designs),
        plain = Config.Kiosk.plain, design = Config.Kiosk.design, custom = Config.Custom.enabled and Config.Custom.price or 0, pictureHosts = Config.Custom.pictureHosts, dyePrice = Config.Stock.dyePrice, polishPrice = Config.Stock.polishPrice, maxOrder = Config.Stock.maxOrder,
        commission = { Config.Staff.minPercent, Config.Staff.maxPercent }, noteLength = Config.Staff.noteLength, keys = Config.Keys,
    } }
end)
