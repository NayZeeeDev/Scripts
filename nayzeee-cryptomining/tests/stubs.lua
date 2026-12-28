--[[ Headless FiveM stubs (Lua 5.4): time, threads, vectors, json, players, framework, inventory, MySQL ]]
local S = { ms = 0, epoch = 1760000000, threads = {}, net = {}, client = {}, players = {}, res = {}, exports = {}, writes = 0, printed = {} }
_G.S = S

local realTime = os.time
os.time = function() return S.epoch + math.floor(S.ms / 1000) end
S.realTime = realTime
function GetGameTimer() return S.ms end

local V3 = {}
V3.__index = V3
function vector3(x, y, z) return setmetatable({ x = x, y = y, z = z }, V3) end
V3.__sub = function(a, b) return vector3(a.x - b.x, a.y - b.y, a.z - b.z) end
V3.__len = function(a) return (a.x ^ 2 + a.y ^ 2 + a.z ^ 2) ^ 0.5 end

json = require('dkjson')
do local d = json.decode json.decode = function(s) local v, _, err = d(s) if err then error(err) end return v end end

-- threads: Wait(ms) yields until the clock reaches the wake-up time
function CreateThread(fn)
    local t = { co = coroutine.create(fn), at = S.ms }
    S.threads[#S.threads + 1] = t
end
function Wait(ms) coroutine.yield(ms) end
function S.pump()
    local again = true
    while again do
        again = false
        for i = 1, #S.threads do
            local t = S.threads[i]
            if t and not t.dead and t.at <= S.ms then
                local ok, w = coroutine.resume(t.co)
                if not ok then error('thread: ' .. tostring(w)) end
                if coroutine.status(t.co) == 'dead' then t.dead = true else t.at = S.ms + (w or 0) end
                if (w or 0) == 0 then again = true end
            end
        end
        for i = #S.threads, 1, -1 do if S.threads[i].dead then table.remove(S.threads, i) end end
    end
end
function S.advance(ms, step)
    step = step or 1000
    local left = ms
    while left > 0 do
        local d = math.min(step, left)
        S.ms, left = S.ms + d, left - d
        S.pump()
    end
end

-- runtime
function GetCurrentResourceName() return 'nayzeee-cryptomining' end
function GetResourceState(r) return S.res[r] or 'missing' end
function RegisterNetEvent(n, fn) if fn then S.net[n] = S.net[n] or {} table.insert(S.net[n], fn) end end
AddEventHandler = RegisterNetEvent
function TriggerEvent(n, ...) for _, fn in ipairs(S.net[n] or {}) do fn(...) end end
function TriggerClientEvent(n, src, ...) S.client[#S.client + 1] = { n = n, src = src, a = { ... } } end
function S.fire(src, n, ...) for _, fn in ipairs(S.net[n] or {}) do _G.source = src fn(...) end _G.source = nil end
function IsPlayerAceAllowed(src, ace) return S.players[src] and S.players[src].admin == true and ace == (S.players[src].ace or 'nayzeee-cryptomining.admin') or false end
function GetPlayerName(src) return S.players[src] and S.players[src].name end
function DropPlayer(src) S.players[src].dropped = true end
function GetPlayerPed(src) return S.players[src] and src or 0 end
function GetEntityCoords(ped) return S.vehicles[ped] or S.players[ped].pos end
function GetPlayerRoutingBucket(src) return S.players[src].bucket end
function SetPlayerRoutingBucket(src, b) S.players[src].bucket = b end
S.vehicles = {}
function joaat(s) return s end
function CreateVehicleServerSetter(_, _, x, y, z) local id = 9000 + #S.client S.vehicles[id] = vector3(x, y, z) return id end
function DoesEntityExist(e) return S.vehicles[e] ~= nil end
function DeleteEntity(e) S.vehicles[e] = nil end
function NetworkGetNetworkIdFromEntity(e) return e end
function SetVehicleNumberPlateText() end
S.kvp = {}
function GetResourceKvpString(k) return S.kvp[k] end
function SetResourceKvp(k, v) S.kvp[k] = v end
function DeleteResourceKvp(k) S.kvp[k] = nil end
local realPrint = print
S.print = realPrint
function print(...) S.printed[#S.printed + 1] = table.concat({ ... }, ' ') end
S.out = {} -- what the resource exports
exports = setmetatable({}, { __index = function(_, k) return S.exports[k] end, __call = function(_, n, fn) S.out[n] = fn end })

-- framework: a small QBCore with item metadata
S.res['qb-core'] = 'started'
local core = { Functions = {} }
function core.Functions.GetPlayer(src) return S.players[src] and S.players[src].fw end
function core.Functions.GetPlayerByCitizenId(id) for _, p in pairs(S.players) do if p.fw and p.fw.PlayerData.citizenid == id then return p.fw end end end
function core.Functions.HasPermission() return false end
function core.Functions.CreateUseableItem(item, fn) S.usable = S.usable or {} S.usable[item] = fn end
S.exports['qb-core'] = { GetCoreObject = function() return core end }

function S.join(src, name, bank, opts)
    local p = { name = name, pos = vector3(0, 0, 0), bucket = 0, admin = opts and opts.admin, inv = {} }
    local slot = 0
    p.fw = { PlayerData = { citizenid = 'CID' .. src, source = src, charinfo = { firstname = name, lastname = 'Test' }, money = { bank = bank or 0, cash = 0 }, job = { name = opts and opts.job or 'unemployed' }, gang = { name = 'none' } }, Functions = {} }
    local f, m = p.fw.Functions, p.fw.PlayerData.money
    function f.AddMoney(a, n) m[a] = m[a] + n return true end
    function f.RemoveMoney(a, n) m[a] = m[a] - n return true end
    function f.AddItem(item, n, _, info) if p.full then return false end slot = slot + 1 p.inv[slot] = { name = item, amount = n, slot = slot, info = info } return true end
    function f.RemoveItem(item, _, s) if p.inv[s] and p.inv[s].name == item then p.inv[s] = nil return true end return false end
    function f.GetItemsByName(item) local o = {} for _, i in pairs(p.inv) do if i.name == item then o[#o + 1] = i end end return o end
    S.players[src] = p
    return p
end

-- MySQL: a real server when CRYPTOMINING_DB is set ("socket;db;user"), otherwise writes are only counted
MySQL = {}
local target = os.getenv('CRYPTOMINING_DB')
if target then
    local sock, db, user = target:match('^(.-);(.-);(.-)$')
    local env = require('luasql.mysql').mysql()
    local con = assert(env:connect(db, user, '', nil, nil, sock))
    con:execute('SET SESSION sql_mode = "STRICT_ALL_TABLES"')
    local function bind(sql, params)
        local i = 0
        return (sql:gsub('%?', function()
            i = i + 1
            local v = params[i]
            assert(v ~= nil, 'nil parameter ' .. i .. ' in ' .. sql)
            if type(v) == 'number' then return ('%.10g'):format(v) end
            if type(v) == 'boolean' then return v and '1' or '0' end
            return "'" .. con:escape(tostring(v)) .. "'"
        end))
    end
    local function run(sql, params)
        S.writes = S.writes + 1
        local cur, err = con:execute(bind(sql, params or {}))
        if not cur then error(err .. '\n' .. sql) end
        if type(cur) == 'number' then return cur end
        local types, names, out = cur:getcoltypes(), cur:getcolnames(), {}
        local row = cur:fetch({}, 'a')
        while row do
            local r = {}
            for k, n in ipairs(names) do
                local v = row[n]
                if v ~= nil and types[k]:find('number') and not types[k]:find('decimal') then v = tonumber(v) end
                if v ~= nil and types[k]:find('^number') then v = math.tointeger(tonumber(v)) or tonumber(v) end
                r[n] = v
            end
            out[#out + 1] = r
            row = cur:fetch({}, 'a')
        end
        cur:close()
        return out
    end
    S.sql = run
    MySQL.query = setmetatable({ await = run }, { __call = function(_, ...) return run(...) end })
    MySQL.prepare = setmetatable({ await = function(sql, rows) for _, r in ipairs(rows) do run(sql, r) end end }, { __call = function(_, sql, rows) for _, r in ipairs(rows) do run(sql, r) end end })
    MySQL.insert = { await = function(sql, p) run(sql, p) return con:getlastautoid() end }
    MySQL.update = { await = run }
    MySQL.transaction = { await = function(list) for _, q in ipairs(list) do run(q.query, q.values) end return true end }
    MySQL.scalar = { await = function(sql, p) local r = run(sql, p)[1] if r then local _, v = next(r) return v end end }
    MySQL.single = { await = function(sql, p) return run(sql, p)[1] end }
else
    local id = 0
    S.rows = {} -- the key-value table is the only one that remembers without a database
    local function count(sql, p)
        S.writes = S.writes + 1
        if type(sql) == 'string' and sql:find('nayzeee_cryptomining_meta', 1, true) then
            if sql:find('^INSERT') then S.rows[p[1]] = p[2] elseif sql:find('^DELETE') then S.rows[p[1]] = nil elseif sql:find('^SELECT v') then return S.rows[p[1]] and { { v = S.rows[p[1]] } } or {} end
        end
        return {}
    end
    MySQL.query = setmetatable({ await = count }, { __call = function(_, ...) return count(...) end })
    MySQL.prepare = setmetatable({ await = count }, { __call = count })
    MySQL.insert = { await = function() id = id + 1 return id end }
    MySQL.update = { await = function() return 0 end }
    MySQL.transaction = { await = function() return true end }
    MySQL.scalar = { await = function() end }
    MySQL.single = { await = function() end }
end

function S.meta(k)
    if S.rows then return S.rows[k] end
    local r = S.sql('SELECT v FROM nayzeee_cryptomining_meta WHERE k = ?', { k })[1]
    return r and r.v
end

-- a scripted player request: goes through the same event the client uses and waits for the reply
local seq = 0
function S.call(src, name, args)
    seq = seq + 1
    local id, reply = seq, nil
    CreateThread(function() _G.source = src for _, fn in ipairs(S.net['nayzeee-cryptomining:call']) do fn(id, name, args) end end)
    S.pump()
    for _ = 1, 60 do -- some requests wait before they say no
        for i = #S.client, 1, -1 do
            local c = S.client[i]
            if c.n == 'nayzeee-cryptomining:reply' and c.src == src and c.a[1] == id then reply = c.a[2] break end
        end
        if reply then break end
        S.advance(250, 250)
    end
    return reply or { ok = false, err = 'no reply' }
end
return S
