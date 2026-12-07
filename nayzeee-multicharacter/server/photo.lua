if not NAYZEEE_LOCK_OK then return end

--[[
    Photo mode: post a lobby photo to Discord (CONTRACT §24). The webhook lives in a convar so it never reaches
    clients:  set nzm_photo_webhook "https://discord.com/api/webhooks/..."
]]

local T = NZ.T
local last = {}

local B64 = 'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/'
local DEC = {}
for i = 1, #B64 do DEC[B64:byte(i)] = i - 1 end

local function b64decode(s)
    s = s:gsub('[^%w%+/=]', '')
    local out, n = {}, 0
    for i = 1, #s, 4 do
        local a, b, c, d = DEC[s:byte(i)], DEC[s:byte(i + 1)], DEC[s:byte(i + 2) or 61], DEC[s:byte(i + 3) or 61]
        if not a or not b then break end
        local v = (a << 18) | (b << 12) | ((c or 0) << 6) | (d or 0)
        n = n + 1; out[n] = string.char((v >> 16) & 255)
        if c then n = n + 1; out[n] = string.char((v >> 8) & 255) end
        if d then n = n + 1; out[n] = string.char(v & 255) end
    end
    return table.concat(out)
end

local function webhook()
    local c = Config.Photo or {}
    local url = GetConvar(c.convar or 'nzm_photo_webhook', '')
    return url:match('^https://[%w%.]*discord%.com/api/webhooks/') and url or nil
end

RegisterNetEvent('nzm:server:photo', function(img)
    local src = source
    local c = Config.Photo or {}
    local s = Sessions[src]
    local function reply(ok, msg) TriggerClientEvent('nzm:client:photoPosted', src, ok, msg) end
    if c.enabled == false or c.discord == false then return reply(false, T('t_photo_off')) end
    if not s or s.stage ~= 'select' then return reply(false, T('t_error')) end
    local url = webhook()
    if not url then return reply(false, T('t_photo_off')) end
    local now = os.time()
    local wait = (tonumber(c.cooldown) or 60) - (now - (last[src] or 0))
    if wait > 0 then return reply(false, T('t_photo_wait', wait)) end
    if type(img) ~= 'string' or #img > (c.maxBytes or 3000000) then return reply(false, T('t_invalid')) end
    local b64 = img:match('^data:image/jpe?g;base64,(.+)$')
    if not b64 then return reply(false, T('t_invalid')) end
    local bin = b64decode(b64)
    if #bin < 1000 or bin:sub(1, 2) ~= '\255\216' then return reply(false, T('t_invalid')) end   -- JPEG SOI marker
    last[src] = now

    -- who: the selected character's name when the lobby has one, else the player's name
    local who = GetPlayerName(src) or 'Player'
    local boundary = ('----nzm%d%d'):format(now, math.random(100000, 999999))
    local payload = json.encode({
        username = c.name or 'Lobby Photos',
        embeds = { {
            title = T('photo_by', who),
            color = 0x08afa2,
            image = { url = 'attachment://photo.jpg' },
            footer = { text = 'nayzeee-multicharacter ' .. NZ.Version },
            timestamp = os.date('!%Y-%m-%dT%H:%M:%SZ'),
        } },
    })
    local body = table.concat({
        '--', boundary, '\r\n',
        'Content-Disposition: form-data; name="payload_json"\r\n',
        'Content-Type: application/json\r\n\r\n', payload, '\r\n',
        '--', boundary, '\r\n',
        'Content-Disposition: form-data; name="files[0]"; filename="photo.jpg"\r\n',
        'Content-Type: image/jpeg\r\n\r\n', bin, '\r\n',
        '--', boundary, '--\r\n',
    })
    PerformHttpRequest(url, function(code)
        local ok = code and code >= 200 and code < 300
        if not ok then
            print(('^3[nzm] photo upload failed (HTTP %s)^0'):format(tostring(code)))
            last[src] = nil
        end
        reply(ok, ok and T('t_photo_posted') or T('t_photo_failed'))
    end, 'POST', body, { ['Content-Type'] = 'multipart/form-data; boundary=' .. boundary })
end)

AddEventHandler('playerDropped', function() last[source] = nil end)
