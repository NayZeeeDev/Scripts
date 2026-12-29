-- Just enough of the server to run the facility code without a game: natives, database, inventory, players.
local T = { time = 1700000000, ms = 0, players = {}, sent = {}, db = {}, handlers = {}, usable = {}, kvp = {} }

-- json --------------------------------------------------------------------------------------------
json = {}
local function enc(v)
    local t = type(v)
    if t == 'nil' then return 'null' elseif t == 'boolean' then return tostring(v)
    elseif t == 'number' then return v == math.floor(v) and ('%d'):format(v) or ('%.6f'):format(v)
    elseif t == 'string' then return '"' .. v:gsub('[\\"]', '\\%0'):gsub('\n', '\\n') .. '"' end
    assert(t == 'table', 'cannot encode ' .. t)
    local out = {}
    if #v > 0 or next(v) == nil then for i = 1, #v do out[i] = enc(v[i]) end return '[' .. table.concat(out, ',') .. ']' end
    for k, x in pairs(v) do assert(type(k) == 'string', 'mixed or sparse table reached json: ' .. tostring(k)) out[#out + 1] = enc(k) .. ':' .. enc(x) end
    return '{' .. table.concat(out, ',') .. '}'
end
json.encode = enc
function json.decode(s)
    local i = 1
    local function ws() i = s:find('%S', i) or #s + 1 end
    local val
    local function str() local o = '' i = i + 1 while true do local c = s:sub(i, i) if c == '"' then i = i + 1 return o elseif c == '\\' then local n = s:sub(i + 1, i + 1) o = o .. (n == 'n' and '\n' or n) i = i + 2 else o = o .. c i = i + 1 end end end
    function val()
        ws()
        local c = s:sub(i, i)
        if c == '{' or c == '[' then
            local r, close = {}, c == '{' and '}' or ']'
            i = i + 1 ws()
            if s:sub(i, i) == close then i = i + 1 return r end
            while true do
                if c == '{' then ws() local k = str() ws() i = i + 1 r[k] = val() else r[#r + 1] = val() end
                ws()
                local d = s:sub(i, i) i = i + 1
                if d == close then return r end
            end
        elseif c == '"' then return str()
        elseif s:sub(i, i + 3) == 'true' then i = i + 4 return true elseif s:sub(i, i + 4) == 'false' then i = i + 5 return false elseif s:sub(i, i + 3) == 'null' then i = i + 4 return nil end
        local n = s:match('^-?[%d%.eE+-]+', i) i = i + #n return tonumber(n)
    end
    return val()
end

-- vectors -----------------------------------------------------------------------------------------
local V = {}
V.__index = function(v, k) if k == 'xyz' then return vec3(v.x, v.y, v.z) end end
V.__sub = function(a, b) return vec3(a.x - b.x, a.y - b.y, a.z - b.z) end
V.__len = function(a) return (a.x ^ 2 + a.y ^ 2 + a.z ^ 2) ^ 0.5 end
function vec3(x, y, z) return setmetatable({ x = x, y = y, z = z }, V) end
function vec4(x, y, z, w) return setmetatable({ x = x, y = y, z = z, w = w }, V) end
vector3, vector4 = vec3, vec4

-- natives -----------------------------------------------------------------------------------------
os.time = function() return T.time end
function GetGameTimer() return T.ms end
function GetCurrentResourceName() return 'nayzeee-moneywash' end
function GetResourceMetadata() return '1.0.0' end
function GetResourceState(r) return (r == 'qb-core' or r == 'ox_inventory') and 'started' or 'missing' end
function GetPlayers() local o = {} for id in pairs(T.players) do o[#o + 1] = tostring(id) end return o end
function GetPlayerName(s) return T.players[s] and T.players[s].name end
function GetPlayerPed(s) return T.players[s] and s or 0 end
function GetEntityCoords(p) return T.players[p].pos end
function GetPlayerRoutingBucket(s) return T.players[s] and T.players[s].bucket or 0 end
function SetPlayerRoutingBucket(s, b) T.players[s].bucket = b end
function SetRoutingBucketPopulationEnabled() end
function IsPlayerAceAllowed(s) return T.players[s] and T.players[s].admin or false end
function GetResourceKvpInt(k) return T.kvp[k] or 0 end
function SetResourceKvpInt(k, v) T.kvp[k] = v end
function TriggerClientEvent(n, s, ...) T.sent[#T.sent + 1] = { n, s, ... } end
function AddEventHandler(n, fn) T.handlers[n] = T.handlers[n] or {} table.insert(T.handlers[n], fn) end
RegisterNetEvent = function(n, fn) if fn then AddEventHandler(n, fn) end end
function CreateThread() end
function Wait() end
function PerformHttpRequest() end
GlobalState = {}
Player = function() return { state = { set = function() end } } end
lib = { callback = { register = function(n, fn) T.handlers['cb:' .. n] = fn end }, addCommand = function() end }

-- database ----------------------------------------------------------------------------------------
local nextId = 0
MySQL = { query = { await = function(q) return T.db[q:match('FROM (%S+)') or ''] or {} end }, scalar = { await = function() return 1 end },
    insert = setmetatable({ await = function() nextId = nextId + 1 return nextId end }, { __call = function(_, q, p) T.last = { q, p } end }),
    update = function(q, p) T.last = { q, p } if q:find('UPDATE nzmw_ops') then T.saved = T.saved or {} T.saved[p[8]] = p end end, prepare = function() end }

-- framework + inventory -----------------------------------------------------------------------------
local function P(src)
    local p = T.players[src]
    return p and { PlayerData = { source = src, citizenid = p.cid, money = p.money, job = p.job, charinfo = { firstname = p.name, lastname = 'Test' } },
        Functions = { AddMoney = function(a, n) p.money[a] = (p.money[a] or 0) + n return true end, RemoveMoney = function(a, n) if (p.money[a] or 0) < n then return false end p.money[a] = p.money[a] - n return true end } }
end
local QB = { Functions = { GetPlayer = P, GetPlayerByCitizenId = function(c) for s, p in pairs(T.players) do if p.cid == c then return P(s) end end end, HasPermission = function() return false end,
    CreateUseableItem = function(i, fn) T.usable[i] = fn end }, Shared = { Items = {} } }
local ox = {
    Search = function(_, s, how, name)
        local n, slots = 0, {}
        for slot, it in pairs(T.players[s].inv) do if it.name == name then n = n + it.count slots[#slots + 1] = { slot = slot, count = it.count, metadata = it.metadata } end end
        table.sort(slots, function(a, b) return a.slot < b.slot end)
        return how == 'count' and n or slots
    end,
    CanCarryItem = function(_, s, _, c) return (T.players[s].room or 1e9) >= c end,
    AddItem = function(_, s, name, c, meta) local p = T.players[s] if (p.room or 1e9) < 1 and name:find('^nzmw') then return false end if p.room then p.room = p.room - c end p.slot = (p.slot or 0) + 1 p.inv[p.slot] = { name = name, count = c, metadata = meta or {} } return true end,
    RemoveItem = function(_, s, name, c, _, slot)
        for k, it in pairs(T.players[s].inv) do if it.name == name and (not slot or slot == k) and it.count >= c then it.count = it.count - c if it.count == 0 then T.players[s].inv[k] = nil end return true end end
        return false
    end,
}
exports = setmetatable({ ['qb-core'] = { GetCoreObject = function() return QB end }, ox_inventory = ox }, { __call = function() end })
QBCore = nil

function T.player(id, o) T.players[id] = { name = o.name, cid = o.cid, money = { bank = o.bank or 0, cash = 0 }, job = o.job or { name = 'none', grade = { level = 0 }, onduty = true }, inv = {}, pos = o.pos or vec3(0, 0, 0), bucket = 0, admin = o.admin } return T.players[id] end
function T.pass(s) T.time, T.ms = T.time + s, T.ms + s * 1000 end
function T.fire(name, ...) for _, fn in ipairs(T.handlers[name] or {}) do fn(...) end end
return T
