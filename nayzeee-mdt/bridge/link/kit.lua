-- Finds the scripts a server runs and calls them safely. One adapter per script, sorted by kind.
--   Kit.Add('housing', 'my_housing', { needs = { 'GetHomes' }, homes = function(id, src) return {...} end })
-- from:  'docs'   = the maker's own documentation      'source' = read in the open source code
--        'yours'  = same calls as the other NAYZEEE scripts use
--        'unsure' = could not be confirmed. Run mdtcheck, and tell the maker's docs apart from this file if it fails.
Kit = { kinds = {} }
local order = { 'phone', 'garage', 'housing', 'ambulance', 'inventory', 'police' }
local found = {}            -- [kind] = running adapters, forgotten when a resource starts or stops

function Kit.Add(kind, name, a)
    a.name, a.kind = name, kind
    local k = Kit.kinds[kind] or {}
    Kit.kinds[kind] = k
    for i, old in ipairs(k) do if old.name == name then k[i] = a found = {} return end end      -- your own replaces ours
    k[#k + 1] = a
    found = {}
end

local function resource(a)
    if a.always then return a.name end
    for _, r in ipairs(a.resources or { a.name }) do if Started(r) then return r end end
end

function Kit.All(kind)
    if found[kind] then return found[kind] end
    local want, out = Config.Integrations[kind], {}
    if want ~= false and want ~= 'none' then
        for _, a in ipairs(Kit.kinds[kind] or {}) do
            a.resource = resource(a)
            if a.resource and (want == nil or want == 'auto' or want == a.name) then out[#out + 1] = a end
        end
    end
    found[kind] = out
    return out
end
function Kit.Get(kind) return Kit.All(kind)[1] end
function Kit.Forget() found = {} end

-- run one function of an adapter. false when it is missing or failed; the reason is printed once.
function Kit.Run(a, fn, ...)
    if not a or not a[fn] then return false end
    local res = table.pack(pcall(a[fn], ...))
    if not res[1] then
        a.errors = a.errors or {}
        if not a.errors[fn] then print(('^3[nayzeee-mdt] %s (%s) did not answer: %s^7'):format(a.name, fn, tostring(res[2]))) end
        a.errors[fn] = tostring(res[2])
        return false
    end
    if a.errors then a.errors[fn] = nil end
    return true, table.unpack(res, 2, res.n)
end

local function reset(name)
    if name == RES then return end
    found = {}
end
AddEventHandler('onResourceStart', reset)
AddEventHandler('onResourceStop', reset)

-- which of the exports an adapter needs are not there
function Kit.Missing(a)
    local gone = {}
    for _, name in ipairs(a.needs or {}) do
        local ok, fn = pcall(function() return exports[a.resource][name] end)
        if not ok or not fn then gone[#gone + 1] = name end
    end
    return gone
end

local LABEL = { phone = 'Phone', garage = 'Garage', housing = 'Housing', ambulance = 'Ambulance', inventory = 'Inventory', police = 'Police' }
local FROM = { docs = 'official docs', source = 'read in its source', yours = 'as in your other scripts', unsure = 'not confirmed, please test' }
function Kit.Report()
    local out = {}
    for _, kind in ipairs(order) do
        local list = Kit.All(kind)
        if #list == 0 then out[#out + 1] = { kind = LABEL[kind], name = 'none', ok = true, text = 'nothing found' } end
        for _, a in ipairs(list) do
            local gone, err = Kit.Missing(a), a.errors and next(a.errors) and select(2, next(a.errors))
            out[#out + 1] = {
                kind = LABEL[kind], name = a.name, ok = #gone == 0 and not err,
                text = #gone > 0 and 'missing export: ' .. table.concat(gone, ', ') or err and 'last error: ' .. err or 'ready, ' .. (FROM[a.from] or 'ready')
            }
        end
    end
    return out
end

RegisterCommand('mdtcheck', function(src)
    if src ~= 0 and not IsPlayerAceAllowed(src, 'command.mdtcheck') then return end
    local lines = { 'Scripts the MDT works with:' }
    for _, r in ipairs(Kit.Report()) do lines[#lines + 1] = ('  %s %-10s %-22s %s^7'):format(r.ok and '^2ok  ' or '^1fix ', r.kind, r.name, r.text) end
    for _, x in ipairs({ { 'Fines', Services.FinesName and Services.FinesName() or Config.Server.fines }, { 'Jail', Services.JailName() }, { 'Radio', Services.RadioName() } }) do
        lines[#lines + 1] = ('  ^2ok   %-10s %-22s^7'):format(x[1], tostring(x[2]))
    end
    print(table.concat(lines, '\n'))
    if src ~= 0 then Notify(src, 'info', 'MDT', 'The list is in the server console.') end
end, true)

-- ═══════════════════════════════════════════════════════════
--  SMALL HELPERS FOR ADAPTERS
-- ═══════════════════════════════════════════════════════════
function Kit.Table(v)
    if type(v) == 'table' then return v end
    if type(v) ~= 'string' or not v:match('^%s*[%[{]') then return nil end
    local ok, t = pcall(json.decode, v)
    return ok and type(t) == 'table' and t or nil
end

-- a point hidden in whatever shape a script keeps it: vector, {x,y,z}, {1,2,3}, JSON, or one of those under a known name
local SPOTS = { 'enter', 'entrance', 'Entrance', 'coords', 'entry', 'door', 'front', 'menu', 'position', 'pos' }
function Kit.Point(v, deep)
    local kind = type(v)
    if kind == 'vector3' or kind == 'vector4' then return v.x, v.y, v.z end
    v = Kit.Table(v)
    if not v then return nil end
    local x, y, z = tonumber(v.x or v[1]), tonumber(v.y or v[2]), tonumber(v.z or v[3])
    if x and y then return x + 0.0, y + 0.0, (z or 0) + 0.0 end
    if (deep or 0) > 2 then return nil end
    for _, k in ipairs(SPOTS) do
        if v[k] ~= nil then
            local a, b, c = Kit.Point(v[k], (deep or 0) + 1)
            if a then return a, b, c end
        end
    end
end

-- tables that exist, looked up once
local tables = {}
function Kit.HasTable(name)
    if tables[name] == nil then
        tables[name] = (MySQL.scalar.await('SELECT COUNT(*) FROM information_schema.TABLES WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = ?', { name }) or 0) > 0
    end
    return tables[name]
end
