--[[
    NAYZEEE RADIO LIST · Discord webhook logs (server)

    set nzrl_webhook "https://discord.com/api/webhooks/..."   (server.cfg)

    RL.Log(event, title, lines, color)   event = a key of ServerConfig.Webhook.events
    Messages are queued and sent one per 1.2 s (Discord allows ~30 / min per
    webhook); a 429 waits as long as Discord asks.
]]

local W = ServerConfig.Webhook or {}
local url = W.url or ''
local queue, busy = {}, false

local COLORS = { teal = 0x08afa2, red = 0xe5484d, amber = 0xe5a50a, blue = 0x3b82f6, grey = 0x63696d }

-- "Name (id) · discord mention" for a player, safe for embeds
function RL.Who(src)
    src = tonumber(src)
    if not src or not GetPlayerName(src) then return 'console' end
    local m = RL.Info[src]
    local name = (m and m.name) or GetPlayerName(src)
    local discord
    for _, v in ipairs(GetPlayerIdentifiers(src)) do
        if v:sub(1, 8) == 'discord:' then discord = v:sub(9) break end
    end
    name = name:gsub('[`*_~|>]', '')
    return ('%s (%d)%s'):format(name, src, discord and (' · <@' .. discord .. '>') or '')
end

local pump
pump = function()
    if busy then return end
    local body = table.remove(queue, 1)
    if not body then return end
    busy = true
    PerformHttpRequest(url, function(status, resp)
        local wait = 1200
        if status == 429 then
            local ok, info = pcall(json.decode, resp or '')
            wait = math.floor(((ok and type(info) == 'table' and tonumber(info.retry_after)) or 2) * 1000) + 200
            table.insert(queue, 1, body)
        elseif status == 401 or status == 404 then
            print('^1[nayzeee-radiolist] webhook rejected (HTTP ' .. status .. '), logging is off until you fix nzrl_webhook.^7')
            url, queue = '', {}
        end
        busy = false
        SetTimeout(wait, pump)
    end, 'POST', body, { ['Content-Type'] = 'application/json' })
end

function RL.Log(event, title, lines, color)
    if url == '' or not (W.events and W.events[event]) then return end
    if #queue > 50 then return end -- never let a flood pile up
    local desc = type(lines) == 'table' and table.concat(lines, '\n') or tostring(lines or '')
    queue[#queue + 1] = json.encode({
        username = W.name or 'NAYZEEE Radio List',
        embeds = { {
            title = title,
            description = desc:sub(1, 3900),
            color = COLORS[color] or COLORS.teal,
            footer = { text = 'NAYZEEE · nayzeee-radiolist · ' .. (GetConvar('sv_projectName', '') ~= '' and GetConvar('sv_projectName', '') or 'server') },
            timestamp = os.date('!%Y-%m-%dT%H:%M:%SZ'),
        } },
    })
    pump()
end

-- admin actions already go through ServerConfig.LogAdmin; mirror them here
local original = ServerConfig.LogAdmin
ServerConfig.LogAdmin = function(src, action, data)
    if original then pcall(original, src, action, data) end
    local lines = { '**Admin:** ' .. RL.Who(src) }
    for k, v in pairs(data or {}) do
        lines[#lines + 1] = ('**%s:** %s'):format(k, k == 'target' and RL.Who(v) or tostring(v))
    end
    RL.Log('admin', 'Radio admin · ' .. tostring(action), lines, 'amber')
end

RL.On('joined', function(src, key)
    RL.Log('joins', 'Joined ' .. RL.Meta(key).label, { RL.Who(src), '**Channel:** ' .. key }, 'teal')
end)
RL.On('left', function(src, key)
    RL.Log('joins', 'Left channel ' .. key, { RL.Who(src) }, 'grey')
end)
RL.On('renamed', function(src, key, name)
    RL.Log('renames', 'Channel renamed', { RL.Who(src), '**Channel:** ' .. key, '**Name:** ' .. (name ~= '' and name or '(reset)') }, 'blue')
end)

if url == '' then NZRL.Debug('webhook: no nzrl_webhook set, logging off') end
