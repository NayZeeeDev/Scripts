--[[
    nayzeee-cryptomining - request gate

    There is exactly one way for a client to ask the server for something: a named callback.
    Before a handler runs, the gate checks, in this order:
      1. rate limits (all requests together, then the limit of this callback)
      2. the arguments, against a schema: unknown fields are dropped, wrong types are refused
      3. the player is a loaded character
      4. the facility session: which interior the player was let into, and the routing bucket
      5. ownership or crew permission
      6. distance, measured on the server between the ped and the thing being used
    Handlers only see the cleaned arguments and never trust prices, amounts, names or
    positions that a client could make up.
]]

Core = { sessions = {} }

local callbacks = {}
local hits, strikes = {}, {}

function Core.Now() return os.time() end

function Core.Log(level, msg)
    local c = level == 'warn' and '^3' or level == 'error' and '^1' or '^5'
    print(('%s[nayzeee-cryptomining]^0 %s'):format(c, msg))
end

function Core.Notify(src, kind, title, msg, ms)
    if src then TriggerClientEvent('nayzeee-cryptomining:toast', src, { kind = kind, title = title, msg = msg, life = ms }) end
end

-- ── argument schemas ────────────────────────────────────────────────────────
-- A validator returns the cleaned value, or nil when it is not acceptable.
V = {}

function V.int(lo, hi)
    return function(v)
        if type(v) ~= 'number' or v ~= v or v < lo or v > hi or v ~= math.floor(v) then return nil end
        return math.floor(v)
    end
end

function V.num(lo, hi)
    return function(v)
        if type(v) ~= 'number' or v ~= v or v < lo or v > hi then return nil end
        return v + 0.0
    end
end

function V.str(maxLen, pattern, minLen)
    return function(v)
        if type(v) ~= 'string' or #v > maxLen or #v < (minLen or 1) or v:find('[%c<>]') then return nil end
        if pattern and not v:match(pattern) then return nil end
        return v
    end
end

function V.bool(v) if type(v) == 'boolean' then return v end return nil end

function V.key(tbl) return function(v) if type(v) == 'string' and tbl[v] ~= nil then return v end return nil end end

function V.optional(fn)
    return { optional = true, fn = fn }
end

function V.obj(schema)
    return function(v)
        if type(v) ~= 'table' then return nil end
        return (V.clean(schema, v))
    end
end

-- { [key] = value } with at most n entries
function V.map(keyFn, valFn, n)
    return function(v)
        if type(v) ~= 'table' then return nil end
        local out, c = {}, 0
        for k, x in pairs(v) do
            c = c + 1
            local kk, vv = keyFn(k), valFn(x)
            if c > n or kk == nil or vv == nil then return nil end
            out[kk] = vv
        end
        return out
    end
end

V.serial = V.str(24, '^%u[%u%d][%u%d]%-%w+$')
V.slot = function(v) if Catalog.SlotCategory(v) then return v end return nil end

function V.clean(schema, args)
    local out = {}
    for k, rule in pairs(schema) do
        local optional = type(rule) == 'table'
        local fn = optional and rule.fn or rule
        local v = args[k]
        if v == nil then
            if not optional then return nil, k end
        else
            v = fn(v)
            if v == nil then return nil, k end
            out[k] = v
        end
    end
    return out
end

-- ── rate limits ─────────────────────────────────────────────────────────────
local function allowed(src, key, n, window)
    local now = GetGameTimer()
    local mine = hits[src]
    if not mine then mine = {} hits[src] = mine end
    local b = mine[key]
    if not b or now - b.t >= window then mine[key] = { t = now, n = 1 } return true end
    if b.n >= n then return false end
    b.n = b.n + 1
    return true
end

--- Gives a refused request back, so a try that failed on the way in does not eat the next one
local function refund(src, key)
    for _, k in ipairs({ '*', key }) do
        local b = hits[src] and hits[src][k]
        if b and b.n > 0 then b.n = b.n - 1 end
    end
end

--- Somebody left or was put out: old entry limits are gone
function Core.ClearEntry(src)
    for _, k in ipairs({ 'enter', 'entrance', 'access:enter' }) do if hits[src] then hits[src][k] = nil end end
end

local function strike(src, name, why)
    local s = (strikes[src] or 0) + 1
    strikes[src] = s
    if Config.Debug then Core.Log('warn', ('%s refused for %s: %s'):format(name, src, why)) end
    if s == Config.Limits.strikes then
        Core.Log('warn', ('player %s (%s) had %d refused requests, last: %s (%s)'):format(src, GetPlayerName(src) or '?', s, name, why))
        if Config.Limits.kick then DropPlayer(src, 'Too many invalid requests') end
    end
end

-- ── distances ───────────────────────────────────────────────────────────────
function Core.PlayerPos(src)
    local ped = GetPlayerPed(src)
    if not ped or ped == 0 then return nil end
    return GetEntityCoords(ped)
end

--- Position inside the interior, relative to the shell origin. nil when the ped is not in the room.
function Core.LocalPos(src, f, loose)
    local p = Core.PlayerPos(src)
    if not p then return nil end
    local o, s = Config.Interior.origin, Config.Shells[f.shell].size
    local x, y, z = p.x - o.x, p.y - o.y, p.z - o.z
    local m = loose or 1.5
    if math.abs(x) > s.w / 2 + m or math.abs(y) > s.d / 2 + m or z < -m or z > s.h + 2 then return nil end
    return { x = x, y = y, z = z }
end

local function near2d(p, q, d) return ((p.x - q.x) ^ 2 + (p.y - q.y) ^ 2) ^ 0.5 <= d end

local where = {}

function where.inside(src, ctx) return Core.LocalPos(src, ctx.f) ~= nil end

function where.laptop(src, ctx)
    local p = Core.LocalPos(src, ctx.f)
    return p ~= nil and near2d(p, Config.Shells[ctx.f.shell].laptop, Config.Distance.laptop)
end

function where.equipment(src, ctx, args)
    local p = Core.LocalPos(src, ctx.f)
    local e = ctx.f.equipment[args.equip]
    if not p or not e then return false end
    ctx.e = e
    return Placement.Distance(e, p.x, p.y) <= Config.Distance.equipment
end

function where.panel(src, ctx)
    local p = Core.LocalPos(src, ctx.f)
    if not p then return false end
    for _, w in ipairs(Config.Shells[ctx.f.shell].panels) do if near2d(p, { x = w[1], y = w[2] }, Config.Distance.panel) then return true end end
    return false
end

--- Next to a repair bench
function where.service(src, ctx)
    local p = Core.LocalPos(src, ctx.f)
    if not p then return false end
    for _, e in pairs(ctx.f.equipment) do
        if Catalog.Items[e.item].cat == 'service' and Placement.Distance(e, p.x, p.y) <= Config.Distance.equipment then ctx.service = e return true end
    end
    return false
end

function where.exit(src, ctx)
    local p = Core.LocalPos(src, ctx.f)
    -- somebody who fell out of the shell may always leave
    return p == nil or near2d(p, Config.Shells[ctx.f.shell].door, Config.Distance.exit)
end

--- One of our interiors, or any other bucket the server uses for its own purposes?
function Core.OwnBucket(b) return b > Config.Interior.bucketBase and b < Config.Interior.bucketBase + 100000 end

-- The configured door position counts, not the bucket: some servers keep players in buckets of their
-- own. Height is checked separately because the position is taken at the hips or at the floor.
function where.entrance(src, ctx)
    local p, e = Core.PlayerPos(src), ctx.f.entrance
    if not p or not near2d(p, e, e.r or Config.Distance.entrance) or math.abs(p.z - e.z) > Config.Distance.entranceHeight then return false end
    if Core.OwnBucket(GetPlayerRoutingBucket(src)) then
        -- standing at the door outside while still being filed as inside: left over from a crash or a teleport
        local s = Core.sessions[src]
        Core.sessions[src] = nil
        Bench.Drop(src)
        SetPlayerRoutingBucket(src, s and s.bucket or 0)
    end
    return true
end

--- The server learns positions with a delay (teleport, bucket change, bad connection): look again
--- for a moment before saying no.
local function reached(name, src, ctx, args)
    if where[name](src, ctx, args) then return true end
    if name ~= 'entrance' and name ~= 'exit' then return false end
    for _ = 1, Config.Distance.retries do
        Wait(250)
        if not GetPlayerName(src) then return false end
        if where[name](src, ctx, args) then return true end
    end
    return false
end

-- ── sessions and permissions ────────────────────────────────────────────────
Core.Perms = {
    view = 'View stats', rigs = 'Toggle rigs', build = 'Build and repair', storage = 'Order stock', sell = 'Sell coins', power = 'Pay power', colo = 'Manage colocation', security = 'Edit security',
}
Core.PermOrder = { 'view', 'rigs', 'build', 'storage', 'sell', 'power', 'colo', 'security' }

--- 'owner', the crew entry, or nil
function Core.Role(f, identifier)
    if not identifier then return nil end
    if f.owner == identifier then return 'owner' end
    local m = f.crew[identifier]
    if m and m.accepted then return m end
    return Access and Access.Guest(f, identifier) or nil -- visitors with a pass or the PIN: may look around, nothing else
end

function Core.Can(f, identifier, perm)
    local r = Core.Role(f, identifier)
    if r == 'owner' then return true end
    if r == nil or perm == 'owner' then return false end
    if perm == 'view' then return r.perms.view ~= false end -- members from before version 2 keep their view
    return r.perms[perm] == true
end

function Core.Session(src) return Core.sessions[src] end

--- opts = {
---   args = schema, limit = { n, ms }, where = one of the checks above,
---   facility = 'session' (default) | 'arg' (args.id) | false, perm = permission or 'owner' or 'member', admin = bool }
function Core.Register(name, opts, handler)
    assert(not callbacks[name], 'duplicate callback ' .. name)
    opts.args = opts.args or {}
    opts.limit = opts.limit or { 10, 5000 }
    callbacks[name] = { opts = opts, handler = handler }
end

Core.Callbacks = callbacks

local function refuse(src, name, why, text, quiet)
    if not quiet then strike(src, name, why) end
    return { ok = false, err = text, code = why }
end

--- Runs the gate and the handler. Returns the reply table.
function Core.Call(src, name, args)
    if not allowed(src, '*', Config.Limits.burst, Config.Limits.window) then return refuse(src, tostring(name):sub(1, 40), 'rate', 'Too many clicks. Wait a moment') end
    local cb = type(name) == 'string' and callbacks[name]
    if not cb then return refuse(src, tostring(name):sub(1, 40), 'unknown', 'Unknown request') end
    local o = cb.opts
    if not allowed(src, name, o.limit[1], o.limit[2]) then return refuse(src, name, 'rate', 'Too many clicks. Wait a moment') end
    if args == nil then args = {} end
    if type(args) ~= 'table' then return refuse(src, name, 'args', 'Invalid request') end
    local clean, bad = V.clean(o.args, args)
    if not clean then return refuse(src, name, 'args:' .. tostring(bad), 'Invalid input') end

    local ctx = { src = src, id = FW.Identifier(src) or FW.Await(src, Config.LoadWait) }
    if not ctx.id then
        refund(src, name)
        return refuse(src, name, 'player', FW.ready and 'Your character is still loading. Try again in a moment' or 'The server is still starting. Try again in a moment', true)
    end
    if not Facilities.ready then
        local stop = GetGameTimer() + Config.LoadWait
        while not Facilities.ready and GetGameTimer() < stop do Wait(250) end
        if not Facilities.ready then refund(src, name) return refuse(src, name, 'starting', 'The facilities are still loading', true) end
    end

    if o.admin and not FW.IsAdmin(src) then return refuse(src, name, 'admin', 'Admins only') end

    if o.facility ~= false then
        if o.facility == 'arg' then
            ctx.f = Facilities.Get(clean.id)
        else
            local s = Core.sessions[src]
            ctx.f = s and Facilities.Get(s.id)
            if ctx.f and GetPlayerRoutingBucket(src) ~= Config.Interior.bucketBase + ctx.f.id then return refuse(src, name, 'bucket', 'You are not inside this facility') end
        end
        if not ctx.f then return refuse(src, name, 'session', 'You are not inside a facility') end
    end

    if o.perm then
        ctx.role = Core.Role(ctx.f, ctx.id)
        local pass = o.perm == 'member' and ctx.role ~= nil or Core.Can(ctx.f, ctx.id, o.perm)
        if not pass and not (o.adminBypass and FW.IsAdmin(src)) then
            return refuse(src, name, 'perm', o.perm == 'owner' and 'Only the owner can do this' or 'You are not allowed to do this')
        end
    end

    if o.where and not reached(o.where, src, ctx, clean) then
        if o.where == 'entrance' then refund(src, name) return refuse(src, name, 'distance', 'You are too far away from the entrance', true) end
        return refuse(src, name, 'distance', 'You are too far away')
    end

    local ok, a, b = pcall(cb.handler, ctx, clean)
    if not ok then
        Core.Log('error', ('%s failed: %s'):format(name, a))
        return { ok = false, err = 'Something went wrong' }
    end
    if a == false or a == nil then return { ok = false, err = b or 'Not possible right now' } end
    return { ok = true, data = a ~= true and a or nil }
end

RegisterNetEvent('nayzeee-cryptomining:call', function(id, name, args)
    local src = source
    if type(id) ~= 'number' or id ~= id then return end
    TriggerClientEvent('nayzeee-cryptomining:reply', src, id, Core.Call(src, name, args))
end)

--- The one event outside the gate (a client asking for the public entrance list) is limited too
function Core.Hello(src) return allowed(src, 'hello', 3, 10000) end

function Core.Forget(src)
    hits[src], strikes[src] = nil, nil
end

-- ── session watchdog ────────────────────────────────────────────────────────
-- Death and hospital, jail, /bring, a teleport: whoever is no longer in the room loses the session,
-- the private routing bucket and any part they had reserved.
function Core.Watch()
    local now, list = GetGameTimer(), {}
    for src, s in pairs(Core.sessions) do list[#list + 1] = { src, s } end
    for _, x in ipairs(list) do
        local src, s = x[1], x[2]
        local f, bucket = Facilities.Get(s.id), GetPlayerRoutingBucket(src)
        local mine = Config.Interior.bucketBase + s.id
        local gone = not f or bucket ~= mine
        if not gone and now - s.at > 15000 then
            local p = Core.LocalPos(src, f, 10.0)
            s.misses = p and 0 or (s.misses or 0) + 1
            gone = s.misses >= 2
            local who = FW.Identifier(src)
            if not gone and who and not Core.Role(f, who) and not FW.IsAdmin(src) then Facilities.Eject(src) return end -- a visit ran out
            local l = Config.Shells[f.shell].laptop
            if p and s.ui and not near2d(p, l, Config.Distance.laptop + 1.5) then s.ui = false end
        end
        if gone and Core.sessions[src] == s then
            Core.sessions[src] = nil
            Bench.Drop(src)
            Work.Drop(src)
            if bucket == mine then SetPlayerRoutingBucket(src, s.bucket or 0) end
            Core.ClearEntry(src)
            TriggerClientEvent('nayzeee-cryptomining:leave', src) -- clears the room, no teleport
        end
    end
    for src, job in pairs(Bench.jobs) do if now > job.stop then Bench.Drop(src) end end
    for src, job in pairs(Work.jobs) do if now > job.stop then Work.Drop(src) end end
end

-- ── ids ─────────────────────────────────────────────────────────────────────
local CHARS = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789'
local PREFIX = { rack = 'RCK', generator = 'GEN', mobo = 'MBD', cpu = 'CPU', ram = 'RAM', m2 = 'SSD', psu = 'PSU', cooling = 'CLB', aircon = 'AIR', gpu = 'GPU', storage = 'STU', order = 'ORD', crew = 'MBR', drycooler = 'DRY', exhaust = 'EXH', thermostat = 'THM', ups = 'UPS', solar = 'SOL', suppression = 'CO2', service = 'RPB', tools = 'TLC', decor = 'RMP', trade = 'TRD', listing = 'LST', contract = 'CTR', plan = 'BLP', pass = 'PAS' }

function Core.Serial(kind)
    local out = {}
    for i = 1, 9 do
        local n = math.random(#CHARS)
        out[i] = CHARS:sub(n, n)
    end
    return (PREFIX[kind] or 'PRT') .. '-' .. table.concat(out)
end
