if not NAYZEEE_LOCK_OK then return end

--[[
    Discord avatars (CONTRACT §18, Config.UI.discordAvatars).

    Profiles.Get(owner, src)      -> { avatar, name } | nil   (memory -> DB -> Discord default for src's account; never blocks on HTTP)
    Profiles.Avatar(owner)        -> url | nil                (memory -> DB)
    Profiles.Preload(owners)      one DB query for every owner not cached yet (squads, lists)
    Profiles.Refresh(src, owner)  async re-fetch from Discord when the cached entry is older than cacheMinutes
    Profiles.Fetch(discordId, cb) async GET /users/<id>; cb({ avatar, name } | nil). One request in flight per id,
                                  backs off on 429 using retry_after.

    Keyed by the framework owner (Bridge.Owner / multichar_characters.owner) and persisted in multichar_profiles.
]]

Profiles = {}

local API = 'https://discord.com/api/v10/users/%s'
local CDN = 'https://cdn.discordapp.com/avatars/%s/%s.%s?size=%d'
local DEFAULT = 'https://cdn.discordapp.com/embed/avatars/%d.png'
local MAX_TRIES = 3

local mem = {}                 -- [owner] = { avatar, name, discord, at, none }
local inflight = {}            -- [discordId] = { cb... }
local blockedUntil = 0         -- GetGameTimer() until which Discord asked us to wait (429)

local function cfg() return (Config.UI and Config.UI.discordAvatars) or {} end
function Profiles.Enabled() return cfg().enabled ~= false end

local function ttl() return math.max(1, tonumber(cfg().cacheMinutes) or 60) * 60 end

local function size()
    local s = math.tointeger(tonumber(cfg().size) or 128) or 128
    for _, v in ipairs({ 16, 32, 64, 128, 256, 512, 1024 }) do if s <= v then return v end end
    return 1024
end

local function validId(id) return type(id) == 'string' and #id >= 15 and #id <= 25 and id:match('^%d+$') ~= nil end

-- Discord id of an online player (nil when Discord isn't linked)
local function discordOf(src)
    local id = src and GetPlayerIdentifierByType(src, 'discord')
    id = id and id:gsub('^discord:', '') or nil
    return validId(id) and id or nil
end

-- Default embed avatar of an account: (id >> 22) % 6
function Profiles.Default(id)
    local n = validId(id) and math.tointeger(tonumber(id)) or nil
    return DEFAULT:format(n and ((n >> 22) % 6) or 0)
end

local function avatarUrl(id, hash)
    if type(hash) ~= 'string' or hash == '' or not hash:match('^[%w_]+$') then return Profiles.Default(id) end
    local ext = (hash:sub(1, 2) == 'a_' and cfg().animated ~= false) and 'gif' or 'png'
    return CDN:format(id, hash, ext, size())
end

local function token() return GetConvar(ServerConfig.DiscordTokenConvar, '') end

-- ── memory / DB ───────────────────────────────────────────────────────────
local function remember(owner, row)
    mem[owner] = {
        avatar = row and row.avatar or nil, name = row and row.name or nil, discord = row and row.discord or nil,
        at = row and tonumber(row.updated_at) or 0, none = row == nil, cachedAt = os.time(),
    }
    return mem[owner]
end

-- memory entry (DB on miss); negative results are cached for one ttl too
local function entry(owner)
    if type(owner) ~= 'string' or owner == '' then return nil end
    local e = mem[owner]
    if e and (not e.none or os.time() - e.cachedAt < ttl()) then return e end
    local ok, row = pcall(MySQL.single.await, 'SELECT owner, discord, avatar, name, updated_at FROM `multichar_profiles` WHERE owner = ?', { owner })
    return remember(owner, ok and row or nil)
end

function Profiles.Preload(owners)
    if not Profiles.Enabled() then return end
    local need, seen = {}, {}
    for _, o in ipairs(owners or {}) do
        if type(o) == 'string' and o ~= '' and not seen[o] and not mem[o] then seen[o] = true need[#need + 1] = o end
    end
    if #need == 0 then return end
    local ok, rows = pcall(MySQL.query.await, ('SELECT owner, discord, avatar, name, updated_at FROM `multichar_profiles` WHERE owner IN (%s)'):format(Bridge.Marks(#need)), need)
    local found = {}
    for _, r in ipairs(ok and rows or {}) do found[r.owner] = r end
    for _, o in ipairs(need) do remember(o, found[o]) end
end

function Profiles.Avatar(owner)
    if not Profiles.Enabled() then return nil end
    local e = entry(owner)
    return e and e.avatar or nil
end

-- Own profile for BootData: stored value, else Discord's default avatar for the linked account
function Profiles.Get(owner, src)
    if not Profiles.Enabled() then return nil end
    local e = entry(owner)
    local name = e and e.name or (src and GetPlayerName(src)) or nil
    if e and e.avatar then return { avatar = e.avatar, name = name } end
    local did = discordOf(src)
    if did then return { avatar = Profiles.Default(did), name = name } end
    return nil
end

local function save(owner, did, p)
    mem[owner] = { avatar = p.avatar, name = p.name, discord = did, at = os.time(), cachedAt = os.time() }
    MySQL.insert([[INSERT INTO `multichar_profiles` (owner, discord, avatar, name, updated_at) VALUES (?, ?, ?, ?, ?)
        ON DUPLICATE KEY UPDATE discord = VALUES(discord), avatar = VALUES(avatar), name = VALUES(name), updated_at = VALUES(updated_at)]],
        { owner, did, p.avatar, p.name, os.time() })
end

-- ── Discord ───────────────────────────────────────────────────────────────
local function finish(id, res)
    local cbs = inflight[id]
    inflight[id] = nil
    for _, cb in ipairs(cbs or {}) do pcall(cb, res) end
end

local function request(id, tries)
    local wait = blockedUntil - GetGameTimer()
    if wait > 0 then
        SetTimeout(wait + 50, function() request(id, tries) end)
        return
    end
    PerformHttpRequest(API:format(id), function(status, body, headers, err)
        if status == 200 then
            local data = NZ.Decode(body) or {}
            local name = data.global_name or data.username
            -- cut by characters, never mid-way through a multi-byte one (emoji names)
            if type(name) ~= 'string' or not utf8.len(name) then name = nil
            else local cut = utf8.offset(name, 65); if cut then name = name:sub(1, cut - 1) end end
            finish(id, { avatar = avatarUrl(id, data.avatar), name = name })
        elseif status == 429 and tries < MAX_TRIES then
            -- non-2xx: FiveM passes the body as the 4th argument (error data), not `body`
            local raw = body or (type(err) == 'string' and err:match('{.*}')) or nil
            local data = (raw and NZ.Decode(raw)) or {}
            local h
            if type(headers) == 'table' then
                for k, v in pairs(headers) do if type(k) == 'string' and k:lower() == 'retry-after' then h = v end end
            end
            local after = tonumber(data.retry_after) or tonumber(h) or 2
            after = math.min(math.max(after, 0.5), 60)
            blockedUntil = math.max(blockedUntil, GetGameTimer() + math.floor(after * 1000))
            SetTimeout(math.floor(after * 1000) + 50, function() request(id, tries + 1) end)
        elseif status == 404 then
            finish(id, { avatar = Profiles.Default(id) })              -- unknown account: default avatar
        else
            finish(id, nil)                                             -- bad token / outage: keep what we have
        end
    end, 'GET', '', { Authorization = 'Bot ' .. token() })
end

-- cb({ avatar, name } | nil). No token -> default avatar straight away.
function Profiles.Fetch(id, cb)
    cb = cb or function() end
    if not validId(id) then return cb(nil) end
    if token() == '' then return cb({ avatar = Profiles.Default(id) }) end
    if inflight[id] then
        table.insert(inflight[id], cb)
        return
    end
    inflight[id] = { cb }
    request(id, 1)
end

-- Async: never blocks the caller
function Profiles.Refresh(src, owner)
    if not Profiles.Enabled() or not owner then return end
    local did = discordOf(src)
    if not did then return end
    CreateThread(function()
        local e = entry(owner)
        if e and not e.none and e.discord == did and os.time() - (e.at or 0) < ttl() then return end
        Profiles.Fetch(did, function(p)
            if not p then return end
            -- without a token we only know the default avatar: never overwrite a real stored one with it
            if token() == '' and e and e.avatar and e.discord == did then return end
            if not p.name and e and e.discord == did then p.name = e.name end
            save(owner, did, p)
        end)
    end)
end

AddEventHandler('playerJoining', function()
    local src = source
    if not Profiles.Enabled() then return end
    CreateThread(function()
        DB.Wait()
        local ok, owner = pcall(Bridge.Owner, src)
        if ok and owner then Profiles.Refresh(src, owner) end
    end)
end)
