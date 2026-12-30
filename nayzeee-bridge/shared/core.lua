-- Finding systems, safe calls and exports. Loaded first on both sides.
Core = {
    Name = GetCurrentResourceName(),
    Server = IsDuplicityVersion(),
    Version = GetResourceMetadata(GetCurrentResourceName(), 'version', 0) or '0.0.0',
    Build = tonumber(GetResourceMetadata(GetCurrentResourceName(), 'nayzeee_build', 0)) or 0
}

-- Adapters.<system>[resource name] = functions for that resource
Adapters = {
    inventory = {}, society = {}, dispatch = {}, phone = {}, housing = {}, keys = {}, fuel = {},
    target = {}, clothing = {}, notify = {}, prompt = {}, progress = {}, multijob = {}, voice = {}, medical = {}, police = {}
}

-- 'auto' takes the first one that runs. Resources that pretend to be another one
-- (qbx_core provides qb-core, ps-inventory provides qb-inventory) come first.
local ORDER = {
    inventory = { 'ox_inventory', 'jaksam_inventory', 'qs-inventory-pro', 'qs-inventory', 'codem-inventory', 'tgiann-inventory',
        'origen_inventory', 'core_inventory', 'ps-inventory', 'lj-inventory', 'qb-inventory' },
    society   = { 'nayzeee-banking', 'Renewed-Banking', 'okokBanking', 'fd_banking', 'qb-banking', 'qb-management',
        'jobs_creator', 'wasabi_banking', 'bcs_companymanager', 'esx_addonaccount', 'crm-banking', 'qs-banking' },
    dispatch  = { 'nayzeee-mdt', 'nayzeee-police', 'wasabi_mdt', 'rcore_dispatch', 'cd_dispatch3d', 'cd_dispatch', 'qs-dispatch', 'core_dispatch', 'ps-dispatch' },
    phone     = { 'lb-phone', 'yseries', 'yflip-phone', 'nn_phone', '17mov_Phone', 'qs-smartphone-pro', 'qs-smartphone', 'gksphone', 'okokPhone',
        'npwd', 'roadphone', 'high-phone', 'renewed-phone', 'qb-phone' },
    housing   = { 'qs-housing', 'qb-houses', 'qb-apartments', 'ps-housing', 'qbx_properties', 'esx_property', 'loaf_housing', 'vms_housing', 'rtx_housing',
        'nolag_properties', 'op-housing', 'rcore_housing', 'RxHousing', 'rxscripts_housing', 'tk_housing', 'bcs_housing' },
    keys      = { 'nayzeee-garages', 'qbx_vehiclekeys', 'qb-vehiclekeys', 'wasabi_carlock', 'MrNewbVehicleKeys',
        'qs-vehiclekeys', 'Renewed-Vehiclekeys', 'vehicles_keys', 'cd_garage', 'okokGarage', 't1ger_keys', 'mk_vehiclekeys', 'tgiann-hotwire' },
    fuel      = { 'ox_fuel', 'LegacyFuel', 'cdn-fuel', 'ps-fuel', 'lj-fuel', 'okokGasStation', 'qs-fuelstations', 'Renewed-Fuel', 'ti_fuel',
        'lc_fuel', 'qb-fuel', 'myFuel', 'ND_Fuel', 'BigDaddy-Fuel', 'rcore_fuel', 'esx-sna-fuel' },
    target    = { 'sleepless_interact', 'ox_target', 'qb-target' },
    clothing  = { 'illenium-appearance', 'fivem-appearance', 'qb-clothing', 'esx_skin' },
    notify    = { 'nayzeee-notify' },
    prompt    = { 'nayzeee-notify' },
    progress  = {},
    multijob  = { 'nayzeee-multijob', 'ps-multijob', 'esx_multijob', 'qb-multijob' },
    voice     = { 'pma-voice' },
    medical   = { 'wasabi_ambulance' },
    police    = { 'nayzeee-police', 'wasabi_police' }
}

-- These run in the player's game. The server only knows their names, for GetSystem.
local GAME = { fuel = true, target = true, clothing = true, notify = true, prompt = true, progress = true }
local function known(kind, name)
    if Adapters[kind][name] then return true end
    if not Core.Server or not GAME[kind] then return false end
    for _, n in ipairs(ORDER[kind]) do if n == name then return true end end
    return false
end

-- used when nothing runs. These need no resource.
local BUILTIN = {
    inventory = 'framework', dispatch = 'internal', fuel = 'native', clothing = 'native',
    notify = 'nayzeee', prompt = 'nayzeee', progress = 'nayzeee'
}

function Core.Started(name)
    local state = GetResourceState(name)
    return state == 'started' or state == 'starting'
end

function Core.Print(color, text) print(('^%d[%s] %s^7'):format(color, Core.Name, text)) end
function Core.Debug(text) if Config.Debug then Core.Print(5, text) end end

local warned = {}
function Core.WarnOnce(key, text)
    if warned[key] then return end
    warned[key] = true
    Core.Print(3, text)
end

-- Calls another resource. A broken or outdated one prints a warning once and never
-- stops the script that asked. Returns ok, results...
function Core.Try(label, fn, ...)
    if not fn then return false end
    local r = table.pack(pcall(fn, ...))
    if r[1] then return true, table.unpack(r, 2, r.n) end
    Core.WarnOnce('try:' .. label, ('%s failed: %s'):format(label, tostring(r[2])))
    return false
end

-- true when a resource says in its manifest that it takes the place of another one (provide 'ox_target')
function Core.Provides(res, name)
    for i = 0, (GetNumResourceMetadata(res, 'provide') or 0) - 1 do
        if GetResourceMetadata(res, 'provide', i) == name then return true end
    end
    return false
end

local picked = {}
local function find(kind)
    local want = Config.Systems[kind]
    if want == 'none' or want == false then return nil end
    if type(want) == 'string' and want ~= 'auto' and want ~= '' then
        if want == BUILTIN[kind] then return want end
        if not known(kind, want) and Core.Started(want) then      -- a stand-in, called by the name it answers to
            for _, name in ipairs(ORDER[kind]) do if known(kind, name) and Core.Provides(want, name) then return name end end
            if Core.Server and GAME[kind] then return want end
        end
        if not known(kind, want) and not (Core.Server and GAME[kind]) then
            Core.WarnOnce('unknown:' .. kind .. want, ('Config.Systems.%s: "%s" is not supported, using auto.'):format(kind, want))
        elseif known(kind, want) and Core.Started(want) then
            return want
        else
            Core.WarnOnce('down:' .. kind .. want, ('Config.Systems.%s: %s is not running, using auto.'):format(kind, want))
        end
    end
    for _, name in ipairs(ORDER[kind]) do
        if known(kind, name) and Core.Started(name) then return name end
    end
    return BUILTIN[kind]
end

-- the system in use right now: name, adapter. nil when there is none.
function Core.Pick(kind)
    local p = picked[kind]
    if not p then
        local name = find(kind)
        p = { name = name, adapter = name and Adapters[kind][name] or nil }
        picked[kind] = p
    end
    return p.name, p.adapter
end

-- the same for one system by name, whatever is set in the config. Without a name the one in use.
function Core.Use(kind, name)
    if name == nil then return Core.Pick(kind) end
    if not Adapters[kind][name] or not Core.Started(name) then return nil end
    return name, Adapters[kind][name]
end

-- every one that runs, for systems that work side by side
function Core.All(kind)
    local want, first = Config.Systems[kind], Core.Pick(kind)
    if not first then return {} end
    if want == first or first == BUILTIN[kind] then return { first } end
    local out = {}
    for _, name in ipairs(ORDER[kind]) do
        -- qs-housing uses the tables of qb-houses: reading both would list a house twice
        local twice = name == 'qb-houses' and out[1] == 'qs-housing'
        if Adapters[kind][name] and Core.Started(name) and not twice then out[#out + 1] = name end
    end
    return out
end

local function forget() picked = {} end
AddEventHandler(Core.Server and 'onResourceStart' or 'onClientResourceStart', forget)
AddEventHandler(Core.Server and 'onResourceStop' or 'onClientResourceStop', forget)

-- ═══════════════════════════════════════════════════════════
--  FRAMEWORK
-- ═══════════════════════════════════════════════════════════
local FRAMEWORKS = { 'qbx_core', 'qb-core', 'es_extended' }
local SHORT = { ['qbx_core'] = 'qbox', ['qb-core'] = 'qbcore', ['es_extended'] = 'esx' }

local function framework()
    local want = Config.Framework
    if want == 'standalone' then return 'standalone' end
    for name, short in pairs(SHORT) do if want == name or want == short then return short end end
    for _, name in ipairs(FRAMEWORKS) do if Core.Started(name) then return SHORT[name] end end
    return 'none'
end

-- The framework can start after the bridge, or be restarted while players are on. fn runs now and every time
-- one is found again: a copy of its functions made before that no longer works.
local hooks = {}
local function connect()
    Core.Framework = framework()
    Core.ESX = Core.Framework == 'esx'
    Core.QBX = Core.Framework == 'qbox'
    Core.Alone = Core.Framework == 'standalone'      -- no framework, on purpose
    for _, fn in ipairs(hooks) do Core.Try('connect', fn) end
end
connect()
function Core.OnFramework(fn)
    hooks[#hooks + 1] = fn
    fn()
end
AddEventHandler(Core.Server and 'onResourceStart' or 'onClientResourceStart', function(res)
    if not SHORT[res] then return end
    connect()
    SetTimeout(1000, connect)      -- its exports can need a moment
end)

-- ═══════════════════════════════════════════════════════════
--  SMALL HELPERS
-- ═══════════════════════════════════════════════════════════
function Core.Trim(s) return (tostring(s or ''):gsub('^%s+', ''):gsub('%s+$', '')) end
function Core.Plate(p)
    p = Core.Trim(p):upper()
    return p ~= '' and p or nil
end

-- a whole number above zero, or nil. Stops negative, NaN and endless amounts.
function Core.Amount(n)
    n = tonumber(n)
    if not n or n ~= n or n < 1 or n > 2147483647 then return nil end
    return math.floor(n)
end

-- the same with two decimals, for scripts that charge cents and say so
function Core.Money(n, cents)
    if not cents then return Core.Amount(n) end
    n = tonumber(n)
    if not n or n ~= n or n < 0.01 or n > 2147483647 then return nil end
    return math.floor(n * 100 + 0.5) / 100
end

function Core.Src(src)
    src = tonumber(src)
    if not src or src < 1 then return nil end
    return math.floor(src)
end

-- every framework's job or gang as { name, label, grade, gradeLabel, gradeName, onDuty, isBoss, dutyKnown }
-- dutyKnown = false: this framework has no duty for it, so onDuty is only assumed
function Core.Job(j)
    if type(j) ~= 'table' or type(j.name) ~= 'string' then return nil end
    local g = j.grade
    if type(g) == 'table' then
        return { name = j.name, label = j.label or j.name, grade = math.floor(tonumber(g.level) or 0), gradeLabel = g.name or '', gradeName = tostring(g.name or g.level or 0),
            onDuty = j.onduty ~= false, dutyKnown = j.onduty ~= nil, isBoss = j.isboss == true or g.isboss == true }
    end
    return { name = j.name, label = j.label or j.name, grade = math.floor(tonumber(g) or 0), gradeLabel = j.grade_label or j.grade_name or '', gradeName = tostring(j.grade_name or g or 0),
        onDuty = j.onDuty ~= false and j.onduty ~= false, dutyKnown = j.onDuty ~= nil or j.onduty ~= nil, isBoss = j.grade_name == 'boss' }
end

function Core.Json(v)
    if type(v) == 'table' then return v end
    local ok, t = pcall(json.decode, v or '')
    return ok and type(t) == 'table' and t or {}
end

-- a function from another script arrives as a table that can be called
function Core.IsFunction(f) return type(f) == 'function' or type(f) == 'table' and rawget(f, '__cfx_functionReference') ~= nil end

-- the address of an item picture. base = the folder of the inventory
function Core.Picture(base, file)
    if Config.ItemImages == false then return nil end
    if not file:match('^%w+://') then
        if not base then return nil end
        file = base .. '/' .. (file:match('%.%w+$') and file or file .. '.png')
    end
    return (file:match('^nui://') or file:match('^https://')) and file or nil
end

function Core.SplitFolder(base)
    local res, path = tostring(base or ''):match('^nui://([^/]+)/(.+)$')
    return res and { res, path } or nil
end

-- the ammunition item of a gun: ox says it, QBCore names a kind (AMMO_SNIPER) whose item is snp_ammo
local SHORT_AMMO = { sniper = 'snp', sniper_remote = 'snp', emplauncher = 'emp' }
function Core.Ammo(def)
    if type(def.ammoname) == 'string' then return def.ammoname end
    local kind = type(def.ammotype) == 'string' and def.ammotype:lower():match('^ammo_(.+)$')
    return kind and (SHORT_AMMO[kind] or kind) .. '_ammo' or nil
end

-- jobs = 'police' | { 'police', 'sheriff' } | { police = 2, sheriff = 0 } (lowest grade)
function Core.JobMatches(job, jobs)
    if not job then return false end
    if type(jobs) == 'string' then return job.name == jobs end
    if type(jobs) ~= 'table' then return false end
    if type(jobs[job.name]) == 'number' then return job.grade >= jobs[job.name] end
    for _, name in ipairs(jobs) do if name == job.name then return true end end
    return false
end

-- one item entry as { name, label, count, slot, metadata }
function Core.Item(v, slot)
    if type(v) ~= 'table' or type(v.name) ~= 'string' then return nil end
    local meta = type(v.metadata) == 'table' and v.metadata or type(v.info) == 'table' and v.info or {}
    return { name = v.name, label = v.label or v.name, count = tonumber(v.count) or tonumber(v.amount) or 1, slot = tonumber(v.slot) or slot, metadata = meta }
end
function Core.Items(raw)
    local out = {}
    for k, v in pairs(type(raw) == 'table' and raw or {}) do
        local item = Core.Item(v, tonumber(k))
        if item and item.count > 0 then out[#out + 1] = item end
    end
    table.sort(out, function(a, b) return (a.slot or 0) < (b.slot or 0) end)
    return out
end

-- ═══════════════════════════════════════════════════════════
--  EXPORTS
-- ═══════════════════════════════════════════════════════════
API = {}
function Core.Expose(name, fn)
    API[name] = fn
    exports(name, fn)
end

-- Money and items reach the framework and the inventory in the name of the bridge. A script that logs who gave
-- them asks GetCaller() at that moment: the script that really called, or nil.
local calls = {}      -- running calls, newest last. Each one removes only itself, so overlapping calls cannot leave a name behind
function Core.ExposeFor(name, fn)
    Core.Expose(name, function(...)
        local mine = { name = GetInvokingResource() or (calls[#calls] and calls[#calls].name) }
        calls[#calls + 1] = mine
        local r = table.pack(pcall(fn, ...))
        for i = #calls, 1, -1 do if calls[i] == mine then table.remove(calls, i) break end end
        if not r[1] then error(r[2], 0) end
        return table.unpack(r, 2, r.n)
    end)
end
Core.Expose('GetCaller', function() return calls[#calls] and calls[#calls].name end)

function Core.Newer(have, need)       -- is version `have` at least `need`
    local a, b = {}, {}
    for n in tostring(have):gmatch('%d+') do a[#a + 1] = tonumber(n) end
    for n in tostring(need):gmatch('%d+') do b[#b + 1] = tonumber(n) end
    for i = 1, 3 do
        local x, y = a[i] or 0, b[i] or 0
        if x ~= y then return x > y end
    end
    return true
end

Core.Expose('GetFramework', function() return Core.Framework end)
local SERVER_SIDE = { society = true, dispatch = true, phone = true, housing = true, multijob = true, voice = true }
Core.Expose('GetSystem', function(kind)
    if not Adapters[kind] then return nil end
    if not Core.Server and SERVER_SIDE[kind] then return (GlobalState.nayzeee_bridge or {})[kind] end      -- set in server/main.lua
    return (Core.Pick(kind)) or nil
end)
Core.Expose('GetVersion', function() return Core.Version end)
Core.Expose('GetBuild', function() return Core.Build end)
Core.Expose('Supports', function(name) return API[name] ~= nil end)
Core.Expose('HasVersion', function(need) return Core.Newer(Core.Version, need) end)

if Core.Name ~= 'nayzeee-bridge' then
    Core.Print(1, 'This folder has to be named nayzeee-bridge. Your scripts cannot find it under another name.')
end
