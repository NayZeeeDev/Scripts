-- The burner as a phone: player texts and calls by SIM number, saved names, notes, settings, the Market app and dealer calls.
if not CSS then return end
-- Everything is stored on the SIM (cs_phone_data), so burning it wipes the lot and whoever seizes the phone can read it.
local now = CSS.now
local OpenPhones = CSS.OpenPhones
local Data = {}          -- [sim] = { names, blocked, notes, settings, calls }
local Calls = {}         -- [src] = { id, peer = src, sim, number (the other end), state = 'ringing'|'talking', caller, at }
local nextCall = 0

local function digits(v) local n = tostring(v or ''):gsub('%D', '') return #n == 10 and n or nil end
local function clean(s, max) return (tostring(s or ''):gsub('[%c<>]', ' '):gsub('^%s+', ''):gsub('%s+$', ''):sub(1, max)) end
local function phoneOf(src) local ph = OpenPhones[src] if ph and not ph.evidence then return ph end end

---------------------------------------------------------------------------
-- what is saved on a SIM
---------------------------------------------------------------------------
local function data(sim)
    if Data[sim] then return Data[sim] end
    local raw = MySQL.scalar.await('SELECT data FROM cs_phone_data WHERE sim = ?', { sim })
    local ok, d = pcall(json.decode, raw or '{}')
    d = ok and type(d) == 'table' and d or {}
    for _, k in ipairs({ 'names', 'blocked', 'notes', 'settings', 'calls' }) do if type(d[k]) ~= 'table' then d[k] = {} end end
    Data[sim] = d
    return d
end
CSS.phoneData = data

local function store(sim)
    MySQL.prepare('INSERT INTO cs_phone_data (sim, data) VALUES (?, ?) ON DUPLICATE KEY UPDATE data = VALUES(data)', { sim, json.encode(Data[sim]) })
end

function CSS.wipePhone(sim)
    Data[sim] = nil
    MySQL.update.await('DELETE FROM cs_phone_data WHERE sim = ?', { sim })
end

local function clampInt(v, lo, hi, def) v = tonumber(v) return v and math.floor(math.max(lo, math.min(hi, v))) or def end
local SAVE = {
    names = function(v)
        local out, n = {}, 0
        for number, name in pairs(v) do
            local d, label = digits(number), clean(name, 24)
            if d and label ~= '' and n < 60 then out[d] = label; n = n + 1 end
        end
        return out
    end,
    blocked = function(v)
        local out, n = {}, 0
        for number, on in pairs(v) do local d = digits(number) if d and on == true and n < 60 then out[d] = true; n = n + 1 end end
        return out
    end,
    notes = function(v)
        local out = {}
        for i, note in ipairs(v) do
            if i > 30 then break end
            if type(note) == 'table' then out[#out + 1] = { t = clean(note.t, 60), b = tostring(note.b or ''):gsub('[<>]', ' '):sub(1, 1000), at = clampInt(note.at, 0, 4102444800, now()) } end
        end
        return out
    end,
    settings = function(v)
        return { wall = clampInt(v.wall, 0, 20, 0), size = clampInt(v.size, 85, 125, 100), bright = clampInt(v.bright, 25, 100, 100), sound = v.sound ~= false, dnd = v.dnd == true,
            air = v.air == true, h24 = v.h24 == true, lock = v.lock ~= false, best = clampInt(v.best, 0, 100000, 0), best2 = clampInt(v.best2, 0, 10000000, 0) }
    end,
}

lib.callback.register('cs_drugselling:phone:save', function(src, key, value)
    local ph = phoneOf(src)
    if not ph or not SAVE[key] or type(value) ~= 'table' or CSS.limited(src, 'phonesave' .. key, 150) then return false end
    data(ph.sim)[key] = SAVE[key](value)
    store(ph.sim)
    return true
end)

---------------------------------------------------------------------------
-- player to player texts: contact = 'p:<their number>' on both SIMs
---------------------------------------------------------------------------
local function insertText(identifier, sim, other, body, mine)
    MySQL.insert.await('INSERT INTO cs_fence_texts (identifier, sim, contact, from_me, body, time, seen) VALUES (?, ?, ?, ?, ?, ?, ?)',
        { identifier, sim, 'p:' .. other, mine and 1 or 0, body, now(), mine and 1 or 0 })
    CSS.trimTexts(sim, 'p:' .. other)
end

local function sendText(src, number, body)
    local ph = phoneOf(src)
    number = digits(number)
    if not ph then return false, 'Your phone is not open.' end
    if data(ph.sim).settings.air then return false, 'Airplane mode is on.' end
    if not number or number == ph.sim then return false, 'That number does not work.' end
    local owner, burned = CSS.simOwner(number)
    if not owner or burned then return false, 'This number is not in service.' end
    insertText(Bridge.Identifier(src), ph.sim, number, body, true)
    TriggerClientEvent('cs_drugselling:client:text', src, { contact = 'p:' .. number, label = CSS.simNumber(number), body = body, fromMe = true, time = now() })
    if data(number).blocked[ph.sim] then return true end         -- the sender never finds out
    insertText(owner, number, ph.sim, body, false)
    local target = CSS.sourceOf(owner)
    if target and CSS.player(owner).sim == number then
        TriggerClientEvent('cs_drugselling:client:text', target, { contact = 'p:' .. ph.sim, label = data(number).names[ph.sim] or CSS.simNumber(ph.sim), body = body, fromMe = false, time = now() })
    end
    return true
end

lib.callback.register('cs_drugselling:phone:send', function(src, number, body)
    if CSS.limited(src, 'phonesend', 700) then return false, 'Slow down.' end
    body = clean(body, 300)
    if body == '' or body:sub(1, 4) == 'geo:' then return false, 'Write something first.' end
    return sendText(src, number, body)
end)

-- the position comes from the server; the street name is only a label
lib.callback.register('cs_drugselling:phone:sendLocation', function(src, number, street)
    if CSS.limited(src, 'phonesend', 700) then return false, 'Slow down.' end
    local c = CSS.pedCoords(src)
    return sendText(src, number, ('geo:%.1f,%.1f|%s'):format(c.x, c.y, clean(street, 48)))
end)

lib.callback.register('cs_drugselling:phone:clear', function(src, contact)
    local ph = phoneOf(src)
    if not ph or type(contact) ~= 'string' then return false end
    MySQL.update.await('DELETE FROM cs_fence_texts WHERE sim = ? AND contact = ?', { ph.sim, contact })
    return true
end)

---------------------------------------------------------------------------
-- calls between players. Voice goes through Config.Burner.setCall (pma-voice by default).
---------------------------------------------------------------------------
local function voice(src, channel)
    if Config.Burner.setCall then local ok, r = pcall(Config.Burner.setCall, src, channel) return ok and r == true end
    if GetResourceState('pma-voice') ~= 'started' then return false end
    return (pcall(function() exports['pma-voice']:setPlayerCall(src, channel) end))
end

local function logCall(sim, number, dir, dur)
    local list = data(sim).calls
    table.insert(list, 1, { n = number, dir = dir, at = now(), dur = dur })
    while #list > 30 do table.remove(list) end
    store(sim)
end

local function endCall(src, why)
    local c = Calls[src]
    if not c then return end
    local o = Calls[c.peer]
    Calls[src], Calls[c.peer] = nil, nil
    local dur = c.state == 'talking' and now() - c.at or 0
    if c.state == 'talking' then voice(src, 0); voice(c.peer, 0) end
    logCall(c.sim, c.number, c.caller and 'out' or (c.state == 'talking' and 'in' or 'missed'), dur)
    if o then logCall(o.sim, o.number, o.caller and 'out' or (c.state == 'talking' and 'in' or 'missed'), dur) end
    for _, s in ipairs({ src, c.peer }) do
        local e = s == src and c or o
        if GetPlayerName(s) and e then
            TriggerClientEvent('cs_drugselling:client:call', s, { state = 'ended', number = e.number, why = why, missed = not e.caller and c.state == 'ringing' and why ~= 'declined' or nil })
        end
    end
end
CSS.endCall = endCall

lib.callback.register('cs_drugselling:phone:call', function(src, number)
    if CSS.limited(src, 'phonecall', 1500) then return false, 'Slow down.' end
    local ph = phoneOf(src)
    number = digits(number)
    if not ph then return false, 'Your phone is not open.' end
    if Config.Burner.calls == false then return false, 'Calls are turned off.' end
    if data(ph.sim).settings.air then return false, 'Airplane mode is on.' end
    if Calls[src] then return false, 'You are already on a call.' end
    if not number or number == ph.sim then return false, 'That number does not work.' end
    local owner, burned = CSS.simOwner(number)
    if not owner or burned then return false, 'This number is not in service.' end
    local target = CSS.sourceOf(owner)
    local td = data(number)
    if not target or target == src or CSS.player(owner).sim ~= number or td.settings.air or td.blocked[ph.sim] or Bridge.Count(target, Config.Burner.item) < 1 then
        logCall(ph.sim, number, 'out', 0)
        return false, 'No answer. The phone is off.'
    end
    if Calls[target] then logCall(ph.sim, number, 'out', 0) return false, 'The line is busy.' end
    nextCall = nextCall + 1
    local id = nextCall
    Calls[src] = { id = id, peer = target, sim = ph.sim, number = number, state = 'ringing', caller = true, at = now() }
    Calls[target] = { id = id, peer = src, sim = number, number = ph.sim, state = 'ringing', caller = false, at = now() }
    TriggerClientEvent('cs_drugselling:client:call', target, { state = 'incoming', number = ph.sim, label = td.names[ph.sim] or CSS.simNumber(ph.sim) })
    SetTimeout(25000, function() if Calls[src] and Calls[src].id == id and Calls[src].state == 'ringing' then endCall(src, 'noanswer') end end)
    return true
end)

lib.callback.register('cs_drugselling:phone:answer', function(src)
    local c = Calls[src]
    if not c or c.caller or c.state ~= 'ringing' or not phoneOf(src) then return false end
    local o = Calls[c.peer]
    c.state, o.state, c.at, o.at = 'talking', 'talking', now(), now()
    local heard = voice(src, 7000 + c.id) and voice(c.peer, 7000 + c.id)
    for _, s in ipairs({ src, c.peer }) do TriggerClientEvent('cs_drugselling:client:call', s, { state = 'talking', number = Calls[s].number, voice = heard == true }) end
    return true
end)

lib.callback.register('cs_drugselling:phone:hangup', function(src)
    local c = Calls[src]
    if c then endCall(src, c.state == 'ringing' and not c.caller and 'declined' or 'hangup') end
    return true
end)

---------------------------------------------------------------------------
-- calling a dealer: he picks up with one of his own lines (the client plays the voice clip)
---------------------------------------------------------------------------
lib.callback.register('cs_drugselling:phone:dial', function(src, id)
    local ph, f = phoneOf(src), Config.Fences[id]
    if not ph or not f or not f.enabled or CSS.limited(src, 'phonecall', 1500) then return false end
    if data(ph.sim).settings.air then return false, 'Airplane mode is on.' end
    local identifier = Bridge.Identifier(src)
    if CSS.Bans[identifier] or (CSS.Offline[id] and CSS.Offline[id] > now()) then return false, 'No answer. Try him later.' end
    local owes = CSS.refusesYou and CSS.refusesYou(identifier, id)
    local list = f.lines and (owes and f.lines.owe or f.lines.greet) or {}
    return true, { line = #list > 0 and list[math.random(#list)] or 'Yeah?', owes = owes or false }
end)

---------------------------------------------------------------------------
-- Market app: what every dealer you're in good with pays right now (the same words his texts use)
---------------------------------------------------------------------------
lib.callback.register('cs_drugselling:phone:market', function(src)
    if not phoneOf(src) then return {} end
    local identifier, out = Bridge.Identifier(src), {}
    for id, f in pairs(Config.Fences) do
        if f.enabled then
            local idx, t = CSS.repTier(identifier, id)
            local row = { id = id, label = f.label, tier = t.name, known = idx >= 2, dark = CSS.Offline[id] ~= nil and CSS.Offline[id] > now() }
            if row.known then
                row.wants, row.rates = CSS.Wants[id], {}
                for cat, c in pairs(Config.Categories) do row.rates[#row.rates + 1] = { id = cat, label = c.label, icon = c.icon, word = CSS.tier(CSS.rate(id, cat, identifier)), m = math.floor(CSS.rate(id, cat, identifier) * 100 + 0.5) / 100 } end
                table.sort(row.rates, function(a, b) return a.label < b.label end)
            end
            out[#out + 1] = row
        end
    end
    table.sort(out, function(a, b) if a.known ~= b.known then return a.known end return a.label < b.label end)
    return { dealers = out, known = Config.Rep.tiers[2] and Config.Rep.tiers[2].name or 'Known' }
end)

AddEventHandler('playerDropped', function() endCall(source, 'hangup') end)
