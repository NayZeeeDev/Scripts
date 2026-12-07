if not NAYZEEE_LOCK_OK then return end

Slots = {}

local discordCache = {}   -- [discordId] = { roles = {}, at = os.time() }

local function discordRoles(src)
    local cfg = Config.Slots.discord
    if not cfg.enabled or cfg.guild == '' then return nil end
    local token = GetConvar(ServerConfig.DiscordTokenConvar, '')
    if token == '' then return nil end
    local did = GetPlayerIdentifierByType(src, 'discord')
    if not did then return nil end
    did = did:gsub('^discord:', '')

    local cached = discordCache[did]
    if cached and os.time() - cached.at < (cfg.cacheMinutes or 10) * 60 then return cached.roles end

    local p = promise.new()
    PerformHttpRequest(('https://discord.com/api/v10/guilds/%s/members/%s'):format(cfg.guild, did), function(code, body)
        if code == 200 then
            local data = NZ.Decode(body)
            p:resolve({ roles = data and data.roles or {}, ok = true })
        elseif code == 404 then
            p:resolve({ roles = {}, ok = true })     -- not in the guild: a real answer
        else
            p:resolve({ roles = {}, ok = false })
        end
    end, 'GET', '', { Authorization = 'Bot ' .. token })
    SetTimeout(5000, function() if p.state == 0 then p:resolve({ roles = {}, ok = false }) end end)
    local r = Citizen.Await(p)
    if r.ok then
        discordCache[did] = { roles = r.roles, at = os.time() }
    elseif cached then
        return cached.roles                         -- Discord hiccup: keep the last known roles
    else
        -- outage / timeout: cache for ~30 s only, so role slots come back as soon as Discord does
        discordCache[did] = { roles = r.roles, at = os.time() - (cfg.cacheMinutes or 10) * 60 + 30 }
    end
    return r.roles
end

-- Slot sources: default < ACE < license < Discord role (highest wins) + granted extra (admin / codes / Tebex)
-- Returns total, info (for Settings > Account, /mc_slotsinfo and the admin panel).
-- src may be nil for an OFFLINE owner: only the license list and the granted extra can be resolved then.
-- info.sources = { ace = n|nil, license = n|nil, discord = n|nil, codes = extra } (best match per source)
function Slots.Get(src, owner)
    local cfg = Config.Slots
    local base, source = cfg.default, 'default'
    local sources = {}

    if src then
        for perm, n in pairs(cfg.ace or {}) do
            if IsPlayerAceAllowed(src, perm) then
                if not sources.ace or n > sources.ace then sources.ace = n end
                if n > base then base, source = n, 'ace:' .. perm end
            end
        end
    end

    local lics = {}
    if src then
        for _, t in ipairs({ 'license', 'license2' }) do lics[#lics + 1] = GetPlayerIdentifierByType(src, t) end
    elseif type(owner) == 'string' then
        local bare = owner:gsub('^license2?:', '')
        lics = { owner, 'license:' .. bare, 'license2:' .. bare }
    end
    for _, lic in ipairs(lics) do
        local n = lic and cfg.licenses[lic]
        if n then
            if not sources.license or n > sources.license then sources.license = n end
            if n > base then base, source = n, 'license' end
        end
    end

    local roles = src and discordRoles(src)
    if roles then
        for i = 1, #roles do
            local n = cfg.discord.roles[roles[i]]
            if n then
                if not sources.discord or n > sources.discord then sources.discord = n end
                if n > base then base, source = n, 'discord' end
            end
        end
    end

    local extra = owner and DB.Extra(owner) or 0
    sources.codes = extra
    local total = math.max(1, math.min(cfg.max, base + extra))
    return total, { base = base, source = source, extra = extra, total = total, max = cfg.max, sources = sources }
end
