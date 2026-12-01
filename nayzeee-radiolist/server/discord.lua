--[[
    NAYZEEE RADIO LIST · Discord avatars (server)

    Reads a player's Discord avatar (animated GIFs too) with a bot token kept
    in a server convar, so it never sits in a file you might share:

        set nzrl_discord_token "YOUR_BOT_TOKEN"

    The bot only reads public profiles; it does not need to join your guild.
    Lookups are queued (one at a time, Discord rate limits respected), cached
    in memory and in KVP for Config.Avatars.cacheHours, and the list updates
    itself when an avatar arrives. Players without Discord linked keep the ped
    headshot / initials.

      RL.DiscordAvatar(src) → { still, anim } | nil
      RL.DiscordName(src)   → display name | nil
]]

local A = Config.Avatars or {}
local token = GetConvar('nzrl_discord_token', '')
local enabled = A.discord ~= false and token ~= ''

local TTL = math.max(1, tonumber(A.cacheHours) or 6) * 3600
local RETRY = 600            -- failed lookups try again after 10 minutes
local SIZE = tonumber(A.discordSize) or 128

local cache = {}             -- [discordId] = { data = { still, anim } | false, name, t }
local waiting = {}           -- [discordId] = { [src] = true }
local queue, busy = {}, false

if A.discord ~= false and token == '' then
    print('^3[nayzeee-radiolist] Discord avatars are on but no token is set. Add  set nzrl_discord_token "..."  to server.cfg (avatars fall back to headshots).^7')
end

local function discordId(src)
    local id = GetPlayerIdentifierByType and GetPlayerIdentifierByType(src, 'discord')
    if not id then
        for _, v in ipairs(GetPlayerIdentifiers(src)) do
            if v:sub(1, 8) == 'discord:' then id = v break end
        end
    end
    return id and id:gsub('^discord:', '') or nil
end

local function build(id, hash)
    if type(hash) ~= 'string' or hash == '' then return false end
    local base = ('https://cdn.discordapp.com/avatars/%s/%s'):format(id, hash)
    return {
        still = ('%s.png?size=%d'):format(base, SIZE),
        anim = hash:sub(1, 2) == 'a_' and ('%s.gif?size=%d'):format(base, SIZE) or nil,
    }
end

local function store(id, hash, name, t)
    cache[id] = { data = build(id, hash), name = name, t = t or os.time() }
end

local function finish(id)
    local list = waiting[id]
    waiting[id] = nil
    if not list then return end
    for src in pairs(list) do
        if RL.PlayerKey[src] then RL.Refresh(src) end
    end
end

local pump
pump = function()
    if busy then return end
    local id = table.remove(queue, 1)
    if not id then return end
    busy = true
    PerformHttpRequest(('https://discord.com/api/v10/users/%s'):format(id), function(status, body, headers)
        local wait = 200
        if status == 200 then
            local ok, user = pcall(json.decode, body or '')
            if ok and type(user) == 'table' then
                local name = user.global_name ~= json.null and user.global_name or user.username
                local hash = user.avatar ~= json.null and user.avatar or nil
                store(id, hash, type(name) == 'string' and NZRL.Clean(name, 24) or nil)
                SetResourceKvp('dav:' .. id, json.encode({ h = hash or '', n = cache[id].name, t = cache[id].t }))
            end
            finish(id)
        elseif status == 429 then
            local ok, info = pcall(json.decode, body or '')
            wait = math.floor(((ok and type(info) == 'table' and tonumber(info.retry_after)) or 2) * 1000) + 100
            table.insert(queue, 1, id)
        elseif status == 401 or status == 403 then
            print('^1[nayzeee-radiolist] Discord refused the bot token (HTTP ' .. status .. '). Avatars are off until you fix nzrl_discord_token.^7')
            enabled = false
            queue = {}
            finish(id)
        else
            cache[id] = { data = false, t = os.time() - TTL + RETRY }
            finish(id)
        end
        busy = false
        SetTimeout(wait, pump)
    end, 'GET', '', { ['Authorization'] = 'Bot ' .. token, ['User-Agent'] = 'DiscordBot (nayzeee-radiolist, 1.1.0)' })
end

local function lookup(src)
    if not enabled then return nil end
    local id = discordId(src)
    if not id then return nil end

    local c = cache[id]
    if not c then
        local raw = GetResourceKvpString('dav:' .. id)
        if raw and raw ~= '' then
            local ok, saved = pcall(json.decode, raw)
            if ok and type(saved) == 'table' then
                store(id, saved.h ~= '' and saved.h or nil, saved.n, tonumber(saved.t) or 0)
                c = cache[id]
            end
        end
    end

    if not c or os.time() - c.t >= TTL then
        if not waiting[id] then
            waiting[id] = {}
            queue[#queue + 1] = id
            pump()
        end
        waiting[id][src] = true
    end
    return c
end

function RL.DiscordAvatar(src)
    local c = lookup(src)
    return c and c.data or nil
end

function RL.DiscordName(src)
    local c = lookup(src)
    return c and c.name or nil
end

AddEventHandler('playerDropped', function()
    local src = source
    for _, list in pairs(waiting) do list[src] = nil end
end)
