-- The same MDT in a normal browser, only while the player is in game.
-- In game: Settings > Browser access gives a one-time code. The browser swaps it for a session that dies
-- when the player leaves, changes character or leaves the department.
if not Config.Remote.enabled then return end

Remote = {}
local codes, sessions, tries = {}, {}, {}
local TYPES = { html = 'text/html; charset=utf-8', css = 'text/css; charset=utf-8', js = 'application/javascript; charset=utf-8', woff2 = 'font/woff2', webp = 'image/webp' }
local ROOT = GetResourcePath(RES) .. '/web/'
local cache = {}

-- bcrypt salts and hashes come from a secure random source, unlike math.random
local function secret(len)
    local out = ''
    while #out < len do out = out .. GetPasswordHash(RandomId(12) .. GetGameTimer()):sub(8):gsub('[^%w]', '') end
    return out:sub(1, len)
end

local function url()
    if Config.Remote.url ~= '' then return Config.Remote.url end
    local base = GetConvar('web_baseUrl', '')
    return base ~= '' and ('https://%s/%s/'):format(base, RES) or nil
end

function Remote.Drop(id)
    for token, s in pairs(sessions) do if s.id == id then sessions[token] = nil end end
    for code, c in pairs(codes) do if c.id == id then codes[code] = nil end end
end

function Remote.Queue(event, payload, service, only)
    for _, s in pairs(sessions) do
        local me = only and StaffById(s.id)
        if (not service or service == 'all' or s.service == service) and (not only or (me and only(me))) then
            s.seq = s.seq + 1
            s.events[#s.events + 1] = { s.seq, event, payload }
            if #s.events > 120 then table.remove(s.events, 1) end
        end
    end
end

Action('remote:code', nil, function(me)
    for code, c in pairs(codes) do if c.id == me.id then codes[code] = nil end end
    if Cooldown('remote:' .. me.id, 5) then return Fail('Wait a moment before the next code.') end
    local code = secret(8):upper()
    codes[code] = { id = me.id, src = me.src, expires = os.time() + Config.Remote.codeMinutes * 60 }
    local open = 0
    for _, s in pairs(sessions) do if s.id == me.id then open = open + 1 end end
    return { code = code:sub(1, 4) .. '-' .. code:sub(5), url = url(), minutes = Config.Remote.codeMinutes, sessions = open }
end, { inGame = true })

Action('remote:revoke', nil, function(me) Remote.Drop(me.id) end)

local function send(res, status, body, kind)
    res.writeHead(status, {
        ['Content-Type'] = kind or 'application/json', ['Cache-Control'] = kind and kind ~= TYPES.html and 'public, max-age=3600' or 'no-store',
        ['X-Content-Type-Options'] = 'nosniff', ['X-Frame-Options'] = 'DENY', ['Referrer-Policy'] = 'no-referrer'
    })
    res.send(kind and body or json.encode(body))
end

local function file(path)
    if cache[path] then return cache[path] end
    -- only plain names inside web/: no "..", no hidden files, no sample data
    if path:find('%.%.') or not path:match('^[%w%-_/%.]+$') or path:find('mock%.js$') or path:find('^sirens/') then return nil end
    local ext = path:match('%.(%w+)$')
    if not TYPES[ext] then return nil end
    local f = io.open(ROOT .. path, 'rb')
    if not f then return nil end
    cache[path] = { body = f:read('a'), kind = TYPES[ext] }
    f:close()
    return cache[path]
end

local function login(req, res, d)
    local ip = tostring(req.address or ''):gsub(':%d+$', '')
    local now = os.time()
    local t = tries[ip]
    if not t or now > t.reset then t = { n = 0, reset = now + 60 } tries[ip] = t end
    t.n = t.n + 1
    if t.n > 20 then return send(res, 429, { ok = false, error = 'Too many tries. Wait a minute.' }) end
    local code = Str(d.code, 20):upper():gsub('[^%w]', '')
    local c = codes[code]
    codes[code] = nil
    local me = c and c.expires > now and Refresh(c.src)
    if not me or me.id ~= c.id then return send(res, 401, { ok = false, error = 'That code is wrong or has expired.' }) end
    local token = secret(48)
    sessions[token] = { id = me.id, src = me.src, service = me.service, seq = 0, events = {}, expires = now + Config.Remote.sessionHours * 3600 }
    Notify(me.src, 'info', 'Browser access', 'Your MDT was opened in a browser. Not you? Sign it out in Settings.')
    Webhook('security', 'Remote sign-in', ('%s opened the MDT in a browser.'):format(me.name))
    send(res, 200, { ok = true, token = token })
end

local function session(req)
    local h = req.headers or {}
    local token = tostring(h['Authorization'] or h['authorization'] or ''):match('^Bearer (%w+)$')
    local s = token and sessions[token]
    if not s then return nil end
    local me = Staff[s.src]
    if s.expires < os.time() or not me or me.id ~= s.id or me.service ~= s.service then sessions[token] = nil return nil end
    return s, token
end

local function body(req, fn)
    req.setDataHandler(function(raw)
        if #raw > 200000 then return fn({}) end
        local ok, d = pcall(json.decode, raw)
        fn(ok and type(d) == 'table' and d or {})
    end)
end

SetHttpHandler(function(req, res)
    local path = (req.path or '/'):gsub('%?.*$', ''):gsub('^/+', '')
    if req.method == 'GET' then
        if path == 'ping' then return send(res, 200, { mdt = true }) end
        if path == 'events' then
            local s = session(req)
            if not s then return send(res, 401, { ok = false }) end
            local since, out = tonumber((req.path or ''):match('since=(%d+)')) or 0, {}
            for _, e in ipairs(s.events) do if e[1] > since then out[#out + 1] = e end end
            return send(res, 200, { ok = true, seq = s.seq, events = out })
        end
        local f = path:match('^item/') and Items.File(path:sub(6)) or file(path == '' and 'index.html' or path)
        if f then return send(res, 200, f.body, f.kind) end
        return send(res, 404, { ok = false })
    end
    if req.method ~= 'POST' then return send(res, 405, { ok = false }) end
    if path == 'login' then return body(req, function(d) login(req, res, d) end) end
    local s, token = session(req)
    if not s then return send(res, 401, { ok = false, error = 'Signed out. Get a new code in game.' }) end
    if path == 'logout' then sessions[token] = nil return send(res, 200, { ok = true }) end
    if path == 'api' then
        return body(req, function(d)
            CreateThread(function() send(res, 200, Handle(s.src, d.action, d.data, true)) end)
        end)
    end
    send(res, 404, { ok = false })
end)

CreateThread(function()
    while true do
        Wait(60000)
        local now = os.time()
        for k, c in pairs(codes) do if c.expires < now then codes[k] = nil end end
        for k, s in pairs(sessions) do if s.expires < now then sessions[k] = nil end end
        for k, t in pairs(tries) do if t.reset < now then tries[k] = nil end end
    end
end)
