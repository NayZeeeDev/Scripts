-- Nails players designed themselves. A design is one small picture holding all ten
-- nails. It is kept once here, players carry only its number, and each client asks
-- for a picture the first time it sees that number.
local cache, held = {}, 0     -- id -> picture
local C64 = {}
for i = 1, 64 do C64[('ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/'):byte(i)] = i - 1 end

--- The first n bytes of a base64 text, as numbers.
local function bytes(text, n)
    local out = {}
    for i = 1, #text - 3, 4 do
        local a, b, c, d = text:byte(i, i + 3)
        a, b, c, d = C64[a], C64[b], C64[c] or 0, C64[d] or 0
        if not a or not b then return out end
        local v = a << 18 | b << 12 | c << 6 | d
        out[#out + 1] = v >> 16 & 255; out[#out + 1] = v >> 8 & 255; out[#out + 1] = v & 255
        if #out >= n then return out end
    end
    return out
end

--- Width and height, read from the picture itself rather than believed.
local function measure(kind, b)
    if kind == 'png' then
        for i, v in ipairs({ 137, 80, 78, 71, 13, 10, 26, 10 }) do if b[i] ~= v then return end end
        if not b[24] then return end
        return b[17] << 24 | b[18] << 16 | b[19] << 8 | b[20], b[21] << 24 | b[22] << 16 | b[23] << 8 | b[24]
    end
    if b[1] ~= 255 or b[2] ~= 216 then return end
    local i = 3
    while b[i + 8] do
        if b[i] ~= 255 then return end
        local m = b[i + 1]
        if m >= 192 and m <= 194 then return b[i + 7] << 8 | b[i + 8], b[i + 5] << 8 | b[i + 6] end
        i = i + 2 + (b[i + 2] << 8 | b[i + 3])
    end
end

--- Is this a picture the page could have made? Returns true, or nil and why not.
function S.checkDesign(image)
    local X = Config.Custom
    if not X.enabled then return nil, 'Custom designs are switched off here.' end
    if type(image) ~= 'string' then return nil, 'That design did not arrive.' end
    if #image > X.maxKB * 1024 then return nil, 'That design is too detailed to print. Use fewer pictures.' end
    local kind, data = image:match('^data:image/(%a+);base64,([%w+/]+=?=?)$')
    if kind ~= 'png' and kind ~= 'jpeg' then return nil, 'That is not a nail design.' end
    local w, h = measure(kind, bytes(data, 6000))
    if w ~= 800 or h ~= 480 then return nil, 'That is not a nail design.' end
    return true
end

local function remember(id, image)
    if held >= 64 then cache, held = {}, 0 end
    if not cache[id] then held = held + 1 end
    cache[id] = image
end

--- Keep a checked design. links are the addresses of pictures used in it, for staff to look up.
function S.keepDesign(identifier, image, links)
    local clean = {}
    for _, l in ipairs(type(links) == 'table' and links or {}) do
        if type(l) == 'string' and #l <= 300 and #clean < 10 then clean[#clean + 1] = l end
    end
    local id = MySQL.insert.await('INSERT INTO nzsalon_designs (identifier, image, links) VALUES (?, ?, ?)', { identifier, image, json.encode(clean) })
    remember(id, image)
    return id
end

--- Someone changed or removed their nails: only the design they wear now is kept.
function S.dropDesigns(identifier, except)
    MySQL.update('DELETE FROM nzsalon_designs WHERE identifier = ? AND id <> ?', { identifier, except or 0 })
end

local asked = {}
RPC.on('nails:design', { anywhere = true }, function(src, d)
    local now, a = GetGameTimer(), asked[src]
    if not a or now - a.at > 10000 then a = { at = now, n = 0 }; asked[src] = a end
    a.n = a.n + 1
    if a.n > 15 then return nil, 'Slow down a little.' end
    if not Logic.num(d.id) then return nil, 'Unknown design.' end
    if not cache[d.id] then
        local image = MySQL.scalar.await('SELECT image FROM nzsalon_designs WHERE id = ?', { d.id })
        if not image then return nil, 'Unknown design.' end
        remember(d.id, image)
    end
    return cache[d.id]
end)
AddEventHandler('playerDropped', function() asked[source] = nil end)
