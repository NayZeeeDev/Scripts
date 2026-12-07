if not NAYZEEE_LOCK_OK then return end

--[[
    Seasonal / holiday lobbies (CONTRACT §11). Everything runs on the SERVER clock.

    Seasons.Now()          -> { month, day, active = themeId|nil, available = { [themeId] = true } }  (cached per day)
    Seasons.Available(id)  -> bool   (non-holiday themes are always available)
    Seasons.IsHoliday(id)  -> bool
    Seasons.Payload()      -> { month, day, active, available = { themeId... } }   (BootData.season)
    Seasons.Override() / Seasons.SetOverride(id|nil)   admin-forced holiday (KVP 'nzm:seasonOverride')

    A holiday theme carries `holiday = { month = 1..12, from = 'MM-DD'|nil, to = 'MM-DD'|nil }`.
    Default window = the whole month; from > to wraps the year end. Availability ('season') widens the
    window by Config.Seasonal.graceDays on both sides; 'always' makes every holiday pickable.
]]

Seasons = {}

-- Day-of-year on a fixed 366-day calendar (Feb always has 29 days) so a window never depends on leap years
local DIM = { 31, 29, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31 }
local START = {}
do
    local acc = 0
    for m = 1, 12 do START[m] = acc; acc = acc + DIM[m] end
end
local YEAR = 366

local function doy(m, d)
    m = math.floor(tonumber(m) or 0)
    d = math.floor(tonumber(d) or 0)
    if m < 1 or m > 12 then return nil end
    if d < 1 then d = 1 elseif d > DIM[m] then d = DIM[m] end
    return START[m] + d                       -- 1..366
end

-- 'MM-DD' / 'M-D' / 'MM/DD' -> day of year
local function parse(s)
    if type(s) ~= 'string' then return nil end
    local m, d = s:match('^%s*(%d%d?)%D(%d%d?)%s*$')
    if not m then return nil end
    return doy(m, d)
end

-- (y - x) mod YEAR: days walked forward from x to y
local function fwd(x, y) return (y - x) % YEAR end

-- Window of a theme: from, to (day of year) or nil when the theme is not a holiday / is malformed
local function window(th)
    local h = th and th.holiday
    if type(h) ~= 'table' then return nil end
    local month = tonumber(h.month)
    local from, to = parse(h.from), parse(h.to)
    if month and month >= 1 and month <= 12 then
        from = from or doy(month, 1)
        to = to or doy(month, DIM[month])
    end
    if not from or not to then return nil end
    return from, to
end

local function inWindow(d, from, to, grace)
    local len = fwd(from, to)                 -- window length - 1
    grace = math.max(0, math.floor(tonumber(grace) or 0))
    if len + 2 * grace >= YEAR - 1 then return true end
    return fwd(from - grace, d) <= len + 2 * grace
end

local function cfg() return Config.Seasonal or {} end

local function sortedIds()
    local ids = {}
    for id in pairs(Config.LobbyThemes or {}) do ids[#ids + 1] = id end
    table.sort(ids, function(a, b)
        local oa, ob = Config.LobbyThemes[a].order or 99, Config.LobbyThemes[b].order or 99
        if oa ~= ob then return oa < ob end
        return a < b
    end)
    return ids
end

function Seasons.IsHoliday(id)
    local th = id and Config.LobbyThemes and Config.LobbyThemes[id]
    return th ~= nil and th.holiday ~= nil
end

-- Pure computation for a given date (exposed for tests / admin tooling)
function Seasons.Compute(month, day)
    local c = cfg()
    local enabled = c.enabled == true
    local always = c.availability == 'always'
    local today = doy(month, day)
    local out = { month = month, day = day, active = nil, available = {}, order = {} }

    for _, id in ipairs(sortedIds()) do
        local th = Config.LobbyThemes[id]
        if th.holiday == nil then
            out.available[id] = true
        else
            local from, to = window(th)
            local avail
            if always then
                avail = true
            elseif not enabled or not from or not today then
                avail = false
            else
                avail = inWindow(today, from, to, c.graceDays)
            end
            if enabled and from and today and not out.active and inWindow(today, from, to, 0) then
                out.active = id
            end
            if avail then out.available[id] = true end
        end
        if out.available[id] then out.order[#out.order + 1] = id end
    end
    return out
end

-- ── admin override (CONTRACT §17): one holiday forced active + available for everyone, persisted in KVP ──
local KVP = 'nzm:seasonOverride'
local override = GetResourceKvpString(KVP)
if override == '' then override = nil end

local cache, cacheKey

-- Override theme id, only while that theme still exists in config
function Seasons.Override()
    return override and Config.LobbyThemes and Config.LobbyThemes[override] and override or nil
end

-- id = holiday theme id, nil clears
function Seasons.SetOverride(id)
    if id == nil then
        DeleteResourceKvp(KVP)
        override = nil
    else
        SetResourceKvp(KVP, id)
        override = id
    end
    cache, cacheKey = nil, nil
end

local function applyOverride(res)
    local id = Seasons.Override()
    if not id then return res end
    res.active = id
    res.available[id] = true
    res.override = id
    local order = {}
    for _, tid in ipairs(sortedIds()) do
        if res.available[tid] then order[#order + 1] = tid end
    end
    res.order = order
    return res
end

function Seasons.Now()
    local t = os.date('*t')
    local key = t.year * 1000 + t.yday
    if cache and cacheKey == key then return cache end
    local ok, res = pcall(Seasons.Compute, t.month, t.day)
    if not ok then
        print(('^1[nzm] seasons: %s^0'):format(res))
        res = { month = t.month, day = t.day, available = {}, order = {} }
        for id, th in pairs(Config.LobbyThemes or {}) do
            if th.holiday == nil then res.available[id] = true; res.order[#res.order + 1] = id end
        end
    end
    local okO, withOverride = pcall(applyOverride, res)
    cache, cacheKey = okO and withOverride or res, key
    return cache
end

-- Drop the cache (config hot-reload / tests)
function Seasons.Reset() cache, cacheKey = nil, nil end

function Seasons.Available(id)
    if type(id) ~= 'string' or not (Config.LobbyThemes and Config.LobbyThemes[id]) then return false end
    return Seasons.Now().available[id] == true
end

function Seasons.Active() return Seasons.Now().active end

function Seasons.Payload()
    local n = Seasons.Now()
    local list = {}
    for i = 1, #n.order do list[i] = n.order[i] end
    return { month = n.month, day = n.day, active = n.active, available = list }
end
