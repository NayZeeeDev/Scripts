--[[
    NAYZEEE RADIO LIST · shared helpers
]]

NZRL = NZRL or {}
NZRL.Resource = GetCurrentResourceName()

local strings = (Locales and (Locales[Config.Locale] or Locales.en)) or {}

function L(key, ...)
    local s = strings[key] or (Locales.en and Locales.en[key]) or key
    if select('#', ...) > 0 then
        local ok, out = pcall(string.format, s, ...)
        return ok and out or s
    end
    return s
end

function NZRL.Debug(...)
    if Config.Debug then print('^5[nayzeee-radiolist]^7', ...) end
end

-- pma-voice channels are numbers that can carry decimals (1, 1.5, 154.25).
-- One stable string per channel so 1, 1.0 and "1" are the same key.
function NZRL.Key(ch)
    ch = tonumber(ch)
    if not ch or ch <= 0 then return nil end
    local s = ('%.3f'):format(ch):gsub('0+$', ''):gsub('%.$', '')
    return s
end

function NZRL.Freq(ch)
    ch = tonumber(ch) or 0
    return ('%.' .. (Config.FreqDecimals or 2) .. 'f'):format(ch) .. (Config.FreqSuffix or '')
end

-- Strip colour codes, markup and control characters from player input.
function NZRL.Clean(text, maxLen)
    if type(text) ~= 'string' then return '' end
    text = text:gsub('%^%d', ''):gsub('~[%a]~', ''):gsub('[<>%c\\`]', ''):gsub('%s+', ' ')
    text = text:match('^%s*(.-)%s*$') or ''
    if maxLen and #text > maxLen * 4 then text = text:sub(1, maxLen * 4) end -- hard cap before utf8 count
    return text
end

function NZRL.Len(text)
    local ok, n = pcall(utf8.len, text)
    return (ok and n) or #text
end

-- ── channel definitions ─────────────────────────────────────────────
local defCache = {}

local function matchDef(ch)
    local list = Config.Channels or {}
    for i = 1, #list do -- exact first
        local d = list[i]
        if d.channel and tonumber(d.channel) == ch then return d end
    end
    for i = 1, #list do
        local d = list[i]
        if d.range then
            if ch >= d.range[1] and ch <= d.range[2] then return d end
        elseif d.channel and d.floor ~= false and math.floor(ch) == tonumber(d.channel) then
            return d
        end
    end
    return nil
end

function NZRL.Def(ch)
    local key = NZRL.Key(ch)
    if not key then return nil end
    local hit = defCache[key]
    if hit == nil then
        hit = matchDef(tonumber(ch)) or false
        defCache[key] = hit
    end
    return hit or nil
end
