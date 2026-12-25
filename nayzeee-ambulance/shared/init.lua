--[[ Shared core: namespace, body regions, injury flow, small helpers. ]]

EMS = { Resource = GetCurrentResourceName(), Const = {}, Util = {} }

-- ── body ────────────────────────────────────────────────────────────────────
-- the eight regions of the examination, with the ped bone their label sits on
EMS.Const.Regions = { 'head', 'neck', 'chest', 'abdomen', 'l_arm', 'r_arm', 'l_leg', 'r_leg' }
EMS.Const.RegionBone = {
    head = 31086, neck = 39317, chest = 24818, abdomen = 11816,
    l_arm = 61163, r_arm = 28252, l_leg = 63931, r_leg = 36864,
}
-- damaged ped bone -> region (anything else counts as chest)
EMS.Const.BoneRegion = {
    [31086] = 'head', [12844] = 'head', [65068] = 'head', [39317] = 'neck',
    [24818] = 'chest', [24817] = 'chest', [64729] = 'chest', [10706] = 'chest',
    [24816] = 'abdomen', [57597] = 'abdomen', [23553] = 'abdomen', [11816] = 'abdomen', [0] = 'abdomen',
    [45509] = 'l_arm', [61163] = 'l_arm', [18905] = 'l_arm', [60309] = 'l_arm',
    [40269] = 'r_arm', [28252] = 'r_arm', [57005] = 'r_arm', [28422] = 'r_arm',
    [58271] = 'l_leg', [63931] = 'l_leg', [14201] = 'l_leg', [2108] = 'l_leg',
    [51826] = 'r_leg', [36864] = 'r_leg', [52301] = 'r_leg', [20781] = 'r_leg',
}
EMS.Const.Limb = { l_arm = true, r_arm = true, l_leg = true, r_leg = true }

-- patient states (state bag `ems`.s)
EMS.Const.HEALTHY, EMS.Const.WOUNDED, EMS.Const.ARREST, EMS.Const.DEAD = 'healthy', 'wounded', 'arrest', 'dead'

-- ── injury flow (client and server agree on the next step) ──────────────────

-- the ordered treatments an injury still needs
function EMS.StepsLeft(inj, npc)
    local left = {}
    for _, step in ipairs(Config.Flow[inj.type] or {}) do
        local skip = npc and Config.NpcSkipsImaging and step == 'xray'
        if not skip and not (inj.done and inj.done[step]) then left[#left + 1] = step end
    end
    return left
end

function EMS.NextStep(inj, npc) return EMS.StepsLeft(inj, npc)[1] end

-- an injury that still speeds up the clock: it bleeds and its first step (stop the bleeding) is not done
function EMS.IsBleeding(inj)
    local def, first = Config.Injuries[inj.type], (Config.Flow[inj.type] or {})[1]
    return def ~= nil and def.bleed > 0 and not (inj.done and inj.done[first]) or false
end

-- where a patient lies (`on` from the state bag) against Config.Treatments[x].where
function EMS.WhereOk(on, where)
    if not where then return true end
    if type(on) ~= 'table' then return false end
    if where == 'exam' then
        return on.kind == 'bay' or (on.kind == 'point' and Config.Points[on.type] ~= nil and Config.Points[on.type].bed == true)
    end
    return on.kind == 'point' and on.type == where
end

-- ── helpers ─────────────────────────────────────────────────────────────────

local U = EMS.Util

function U.clamp(v, lo, hi) if v < lo then return lo elseif v > hi then return hi end return v end
function U.round(v, d) local m = 10 ^ (d or 0) return math.floor(v * m + 0.5) / m end
function U.lerp(a, b, t) return a + (b - a) * t end

-- finite number inside a range, or nil (everything a client sends goes through this)
function U.num(v, lo, hi)
    v = tonumber(v)
    if not v or v ~= v or v == math.huge or v == -math.huge then return nil end
    if (lo and v < lo) or (hi and v > hi) then return nil end
    return v
end

function U.str(v, max)
    if type(v) ~= 'string' then return nil end
    v = v:gsub('[%c<>]', ''):match('^%s*(.-)%s*$')
    if v == '' then return nil end
    return v:sub(1, max or 64)
end

function U.has(list, value)
    for _, v in ipairs(list or {}) do if v == value then return true end end
    return false
end

function U.vec(v)
    if type(v) == 'vector3' then return v end
    if v == nil then return nil end
    return vector3((v.x or v[1] or 0.0) + 0.0, (v.y or v[2] or 0.0) + 0.0, (v.z or v[3] or 0.0) + 0.0)
end

function U.copy(t)
    if type(t) ~= 'table' then return t end
    local o = {}
    for k, v in pairs(t) do o[k] = U.copy(v) end
    return o
end

-- ── locale ──────────────────────────────────────────────────────────────────

EMS.Locale = {}
function EMS.AddLocale(strings) for k, v in pairs(strings) do EMS.Locale[k] = v end end

function EMS.L(key, ...)
    local s = EMS.Locale[key]
    if not s then return key end
    if select('#', ...) > 0 then
        local ok, out = pcall(string.format, s, ...)
        return ok and out or s
    end
    return s
end

-- every string whose key starts with one of the prefixes, for a web view: { ['suture.title'] = '...' }
function EMS.LocaleFor(...)
    local out = {}
    for _, prefix in ipairs({ ... }) do
        for k, v in pairs(EMS.Locale) do
            if k:sub(1, #prefix + 1) == prefix .. '.' then out[k] = v end
        end
    end
    return out
end

-- ── local event bus ─────────────────────────────────────────────────────────

local handlers = {}
EMS.Bus = {}
function EMS.Bus.On(name, fn)
    handlers[name] = handlers[name] or {}
    table.insert(handlers[name], fn)
end
function EMS.Bus.Emit(name, ...)
    for _, fn in ipairs(handlers[name] or {}) do
        local ok, err = pcall(fn, ...)
        if not ok then print(('^1[ems]^7 bus %s: %s'):format(name, err)) end
    end
end

function EMS.Debug(...) if Config.Debug then print('^5[ems]^7', ...) end end
function EMS.Warn(...) print('^3[ems]^7', ...) end
