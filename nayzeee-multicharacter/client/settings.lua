if not NAYZEEE_LOCK_OK then return end

-- Per-player lobby settings stored in client KVP (contract §7 Settings)
Settings = {}

local KEY = 'nzm:settings:v2'

local function defaults()
    local vol = Config.Audio.volume or {}
    return {
        scale         = Config.UI.scale or 1.0,
        muted         = false,
        uiVolume      = vol.ui or 0.6,
        ambientVolume = vol.ambience or 0.35,
        sway          = true,
        dof           = true,
        plates        = Config.UI.nameplates ~= false,
        perf          = false,
        bars          = true,
        overlay       = true,                 -- seasonal UI overlay (snow, petals ...) when the theme has decor
        -- personal colours (§15) + holiday skin (§14). The merge only keeps keys whose default is non-nil, so
        -- "no value" is the empty string: the UI sends accentPreset = '' / accentHex = '' to clear them.
        accentMode          = 'server',       -- 'server' | 'preset' | 'custom'
        accentPreset        = '',             -- Config.UI.personalColors.presets key ('' = none)
        accentHex           = '',             -- '#rrggbb' ('' = none)
        personalOverHoliday = false,          -- keep my colour while a holiday skin is active
        holidaySkin         = true,           -- holiday button skin + hover ornaments (§14)
    }
end

-- Only known keys with the same type survive (old / tampered KVP can't break anything)
local function merge(base, over)
    local out = NZ.Copy(base)
    if type(over) ~= 'table' then return out end
    for k, v in pairs(over) do
        if out[k] ~= nil and type(v) == type(out[k]) then out[k] = v end
    end
    out.scale = math.min(math.max(tonumber(out.scale) or 1.0, 0.7), 1.4)
    out.uiVolume = math.min(math.max(tonumber(out.uiVolume) or 0.6, 0.0), 1.0)
    out.ambientVolume = math.min(math.max(tonumber(out.ambientVolume) or 0.35, 0.0), 1.0)
    -- personal colours: unknown / malformed values fall back to the server colour
    local pc = Config.UI.personalColors or {}
    local presets = type(pc.presets) == 'table' and pc.presets or {}
    if out.accentPreset ~= '' and not presets[out.accentPreset] then out.accentPreset = '' end
    local hex = out.accentHex:lower()
    if hex:match('^#%x%x%x$') then hex = '#' .. hex:sub(2, 2):rep(2) .. hex:sub(3, 3):rep(2) .. hex:sub(4, 4):rep(2) end
    out.accentHex = hex:match('^#%x%x%x%x%x%x$') and hex or ''
    local mode = out.accentMode
    if mode == 'preset' then
        if out.accentPreset == '' then mode = 'server' end
    elseif mode == 'custom' then
        if out.accentHex == '' then mode = 'server' end
    else
        mode = 'server'
    end
    out.accentMode = mode
    return out
end

function Settings.Load()
    local raw = GetResourceKvpString(KEY)
    Settings.data = merge(defaults(), raw and NZ.Decode(raw))
    return Settings.data
end

-- Partial updates are fine: missing keys keep their current value
function Settings.Save(data)
    local cur = Settings.data or Settings.Load()
    local nextData = NZ.Copy(cur)
    if type(data) == 'table' then
        for k, v in pairs(data) do nextData[k] = v end
    end
    Settings.data = merge(defaults(), nextData)
    SetResourceKvp(KEY, json.encode(Settings.data))
    return Settings.data
end

function Settings.Reset()
    DeleteResourceKvp(KEY)
    return Settings.Load()
end

function Settings.Get(k)
    if not Settings.data then Settings.Load() end
    return Settings.data[k]
end

Settings.Load()
