--[[ Facilities: the cash counter. The page (web/counting.js) leads through the steps and reports every movement,
     this file moves the real parts: guides, bundles, rollers, notes, hinged cover, pockets, paper band, display. ]]

Count = {}

local C = Catalog
local S -- the running scene

local function at(v) return GetOffsetFromEntityInWorldCoords(S.table, v[1] + 0.0, v[2] + 0.0, v[3] + 0.0) end
--- Counter space -> table space
local function on(v, dx, dy, dz) local c = C.Table.counter return { c[1] + v[1] + (dx or 0), c[2] + v[2] + (dy or 0), c[3] + v[3] + (dz or 0) } end
local function ease(t) return t * t * (3 - 2 * t) end
local function mix(a, b, k) return { a[1] + (b[1] - a[1]) * k, a[2] + (b[2] - a[2]) * k, a[3] + (b[3] - a[3]) * k } end

---------------------------------------------------------------------------------------------------
-- display: a page drawn onto the glass of the counter
---------------------------------------------------------------------------------------------------
local dui
local function lcd(d)
    if d and not dui then
        dui = CreateDui(('nui://%s/web/lcd.html'):format(NZ.Resource), 512, 256)
        local txd = CreateRuntimeTxd('nzmw_lcd')
        CreateRuntimeTextureFromDuiHandle(txd, 'lcd', GetDuiHandle(dui))
        AddReplaceTexture('nzmw_props_txd', 'nzw_lcd_d', 'nzmw_lcd', 'lcd')
    elseif not d and dui then
        RemoveReplaceTexture('nzmw_props_txd', 'nzw_lcd_d')
        DestroyDui(dui)
        dui = nil
    end
    if d and dui then SendDuiMessage(dui, json.encode(d)) end
end

---------------------------------------------------------------------------------------------------
-- moving parts of the machine
---------------------------------------------------------------------------------------------------
local function part(key, v, pitch, roll)
    local e = World.Part(S.id, key)
    if not e or not DoesEntityExist(e) then return end
    local p = at(v)
    SetEntityCoordsNoOffset(e, p.x, p.y, p.z, false, false, false)
    SetEntityRotation(e, (pitch or 0.0) + 0.0, (roll or 0.0) + 0.0, GetEntityHeading(S.table), 2, true)
end
local function guides(p)
    local g = C.Counter.guides
    -- closed means: just touching the bills that are really used
    local travel = math.max(0.0, math.min(g[4], g[1] - (S.bill and S.bill.w / 2 + 0.006 or g[1])))
    for _, s in ipairs({ -1, 1 }) do part(s < 0 and 'guideL' or 'guideR', on({ s * (g[1] - travel * p), g[2], g[3] })) end
end
local function lid(p) part('lid', on(C.Counter.lid), -72.0 * ease(p)) end
local function rollers(deg) part('rollers', on(C.Counter.rollers), deg) end

local function show(e, yes) if e and DoesEntityExist(e) then SetEntityVisible(e, yes, false) end end

--- Every step of the page: p runs from 0 to 1
local STEP = {}
function STEP.guides(p) guides(p) end
--- Thumb through the bundle: it lifts, the notes spread out like a hand of cards and fall back
function STEP.fan(p)
    local k = math.sin(p * math.pi)
    local v = C.Table.bundles[1]
    Money.Set(S.b[1], S.bill, S.table, { v[1], v[2], v[3] + 0.05 * k }, 6.0 * math.sin(p * 40.0) * k)
    for i, e in ipairs(S.fan) do
        show(e, k > 0.04)
        Money.Set(e, S.note, S.table, { v[1] + (i - 3) * 0.010 * k, v[2] + 0.02 * k, v[3] + (S.bill and S.bill.tall or 0.03) + 0.052 * k + i * 0.002 }, (i - 3) * -13.0 * k)
    end
end
function STEP.load(p, n)
    n = tonumber(n) or 1
    local e = S.b[n]
    if not e or S.used[n] then return end
    local k, a, b = ease(p), C.Table.bundles[n], on(C.Counter.feed, 0, 0, S.loaded * math.min(0.03, S.bill.tall * 0.5))
    local v = mix(a, b, k)
    v[3] = v[3] + math.sin(p * math.pi) * 0.12
    Money.Set(e, S.bill, S.table, v)
    if p >= 1 then S.used[n] = true S.loaded = S.loaded + 1 end
end
function STEP.lidOpen(p) lid(p) end
function STEP.jam(p) -- the crumpled bill comes out of the feed throat
    show(S.jam, true)
    local a = on(C.Counter.rollers, 0, 0, 0.012)
    Money.Set(S.jam, S.note, S.table, { a[1] + 0.02 * p, a[2] - 0.16 * ease(p), a[3] + 0.10 * math.sin(p * math.pi * 0.7) }, 14.0 - 20.0 * p, 28.0 * (1 - p))
    if p >= 1 then show(S.jam, false) end
end
function STEP.lidShut(p) lid(1 - p) end
function STEP.pull(p)
    local v = mix(on(C.Counter.out), C.Table.strap, ease(p))
    v[3] = v[3] + math.sin(p * math.pi) * 0.05
    show(S.pile, false) show(S.stack, true)
    Money.Set(S.stack, S.bill, S.table, v)
end
function STEP.strap(p) -- the band slides over the stack from the right
    show(S.band, p > 0.01)
    local v = C.Table.strap
    local q = at({ v[1] + 0.16 * (1 - ease(p)), v[2], v[3] })
    if S.band and DoesEntityExist(S.band) then SetEntityCoordsNoOffset(S.band, q.x, q.y, q.z, false, false, false) SetEntityHeading(S.band, GetEntityHeading(S.table)) end
end
function STEP.reject(p)
    show(S.bad, p < 1)
    local v = mix(on(C.Counter.reject), { C.Table.strap[1] + 0.20, C.Table.strap[2] + 0.02, C.Table.strap[3] }, ease(p))
    Money.Set(S.bad, S.note, S.table, v, 12.0)
end

---------------------------------------------------------------------------------------------------
-- begin and end
---------------------------------------------------------------------------------------------------
function Count.Table() return S and S.id end

function Count.Stop()
    if not S then return end
    for _, l in ipairs({ S.b, S.fan, S.fly, { S.jam, S.stack, S.pile, S.band, S.bad } }) do for _, e in pairs(l) do Site.Del(e) end end
    S.bill = nil
    guides(0) lid(0) rollers(0)
    World.HideCash(S.id, false)
    lcd(nil)
    S = nil
end

local function run(s)
    CreateThread(function()
        local turn, last = 0.0, GetGameTimer()
        while S == s do
            local now = GetGameTimer()
            local dt = (now - last) / 1000
            last = now
            if s.running then
                turn = (turn + dt * s.speed * 1.1) % 360.0
                rollers(-turn)
                for i, e in ipairs(s.fly) do
                    -- half of the notes leave the hopper, the other half shoots into the stacker
                    local k = (now / 1000 * s.speed / 260 + i / #s.fly) % 1
                    show(e, true)
                    if i % 2 == 0 then
                        local f = on(C.Counter.feed)
                        Money.Set(e, s.note, s.table, { f[1], f[2] - 0.045 * k, f[3] + 0.012 - 0.030 * k }, (i - 3) * 1.5, -34.0 * k)
                    else
                        local o = on(C.Counter.out)
                        Money.Set(e, s.note, s.table, { o[1], o[2] + 0.055 * (1 - k), o[3] + 0.060 * (1 - k) * (1 - k) + 0.012 }, (i - 3) * 2.0, 40.0 * (1 - k))
                    end
                end
                Wait(0)
            else
                for _, e in ipairs(s.fly) do show(e, false) end
                Wait(60)
            end
        end
    end)
end

--- d = answer of table:open
function Count.Start(id, d)
    local ent, T, K = World.Entity(id), C.Table, C.Counter
    if not ent then return end
    if d.tray < 1 then return UI.toast(nil, 'There is nothing to count.', 'error') end
    local amount = math.min(d.tray, d.limit)
    if d.used + amount > d.room then return UI.toast(nil, 'Storage is full. Make room first.', 'error') end
    Work.active = 'count'
    local s = { id = id, table = ent, b = {}, used = {}, fan = {}, fly = {}, loaded = 0, speed = 1000, n = amount > 100000 and 3 or 2 }
    S = s
    TaskTurnPedToFaceEntity(PlayerPedId(), ent, 500)
    Site.Camera(at({ 0.05, -0.80, 1.62 }), at({ 0.08, -0.04, 1.015 }), 42.0, 700)
    World.HideCash(id, true)
    s.bill = Money.Pick('bundle', 0.215, 0.13, 0.11)
    s.note = Money.Pick('note', 0.30, 0.20, 0.10) or s.bill
    if S ~= s then return end
    if not s.bill or not s.note then Work.Stop() return UI.toast(nil, 'No cash model is streamed. Check Config.MoneyProps.', 'error') end
    local far = { 0.0, 0.0, -0.4 }
    local function add(list, key, m, v, hide)
        if S ~= s then return end
        local e = Money.Put(m, ent, v)
        if S ~= s then return Site.Del(e) end
        list[key] = e
        if hide then show(e, false) end
    end
    for i = 1, s.n do add(s.b, i, s.bill, T.bundles[i]) end
    for i = 1, 5 do add(s.fan, i, s.note, far, true) end
    for i = 1, 6 do add(s.fly, i, s.note, far, true) end
    add(s, 'jam', s.note, far, true) add(s, 'bad', s.note, on(K.reject), true)
    add(s, 'stack', s.bill, on(K.out), true) add(s, 'pile', Money.Pick('loose', 0.215, 0.13, 0.06, 1) or s.note, on(K.out), true)
    if S ~= s then return end
    s.pileModel = Money.Pick('loose', 0.215, 0.13, 0.06, 1) or s.note
    local size = #K.bands -- the smallest paper band that goes around the bundle
    for i = #K.bands, 1, -1 do if K.bands[i][1] >= s.bill.d - 0.002 and K.bands[i][2] >= s.bill.tall - 0.002 then size = i end end
    local band = Site.Put('nzmw_band_' .. size, at(far), GetEntityHeading(ent), false)
    if S ~= s then return Site.Del(band) end
    s.band = band
    show(s.band, false)
    guides(0) lid(0)
    lcd({ mode = 'MIX', pcs = 0, total = 0, rej = 0, batch = 0, state = 'READY' })
    SetEntityAlpha(PlayerPedId(), 0, false)
    Wait(720)
    if S ~= s then return end
    run(s)
    SetNuiFocus(true, true)
    local g, o, st = K.guides, on(K.out), T.strap
    local pts = {
        mode = at(on(K.keys.mode)), batch = at(on(K.keys.batch)), start = at(on(K.keys.start)), guide = at(on({ g[1], g[2] - 0.03, g[3] + 0.02 })), guideTo = at(on({ g[1] - 0.075, g[2] - 0.03, g[3] + 0.02 })),
        feed = at(on(K.feed, 0, 0, 0.02)), lid = at(on(K.lid, 0, -0.10, 0.03)), lidUp = at(on(K.lid, 0, -0.03, 0.12)), jam = at(on(K.rollers, 0, -0.01, 0.02)), jamTo = at(on(K.rollers, 0.02, -0.17, 0.05)),
        out = at({ o[1], o[2] - 0.01, o[3] + 0.02 }), strap = at({ st[1], st[2], st[3] + 0.02 }), band = at({ st[1] + 0.17, st[2], st[3] + 0.02 }), bandTo = at({ st[1], st[2], st[3] + 0.03 }), reject = at(on(K.reject)),
    }
    for i = 1, s.n do pts['b' .. i] = at({ T.bundles[i][1], T.bundles[i][2], T.bundles[i][3] + 0.02 }) end
    SendNUIMessage({ action = 'counter', data = { amount = amount, bundles = s.n, cond = d.cond, points = Work.Project(pts), modes = K.modes, order = K.order, batches = K.batches } })
end

---------------------------------------------------------------------------------------------------
-- what the page reports
---------------------------------------------------------------------------------------------------
local L = Laptop.Local
L['count:step'] = function(d)
    local fn = S and STEP[d.s]
    if not fn then return false end
    fn(math.max(0.0, math.min(1.0, tonumber(d.p) or 0.0)), d.n)
    return true
end
L['count:keys'] = function(d)
    local m = C.Counter.modes[d.mode]
    if not S or not m then return false end
    lcd({ mode = m.label, pcs = 0, total = 0, rej = 0, batch = tonumber(d.batch) or 0, state = 'READY' })
    return true
end
--- START: from here on the server knows about it and works out what is rejected
L['count:start'] = function(d)
    local s = S
    if not s or s.loaded < s.n or s.plan then return false end
    local r = Site.Try('count:start', { mode = d.mode, batch = d.batch })
    if S ~= s then return false end
    if not r then Work.Stop() return false end
    s.plan, s.speed, s.running, s.label = r, r.speed, true, C.Counter.modes[r.mode or d.mode].label
    for i = 1, 5 do show(s.fan[i], false) end
    return r
end
--- Ten times a second while it counts: heights of the stacks, display, stops
L['count:tick'] = function(d)
    local s = S
    if not s or not s.plan then return false end
    local p = math.max(0.0, math.min(1.0, tonumber(d.p) or 0.0))
    s.running = d.state == 'COUNT'
    for i = 1, s.n do -- the stacks in the hopper sink into the throat, the last one first
        local gone = math.max(0.0, math.min(1.0, p * s.n - (s.n - i)))
        show(s.b[i], gone < 0.97)
        Money.Set(s.b[i], s.bill, s.table, on(C.Counter.feed, 0, 0, (i - 1) * math.min(0.03, s.bill.tall * 0.5) - math.min(0.05, s.bill.tall) * gone))
    end
    if not d.pulled then
        show(s.pile, p > 0.06 and p < 0.55) show(s.stack, p >= 0.55)
        Money.Set(s.pile, s.pileModel, s.table, on(C.Counter.out)) Money.Set(s.stack, s.bill, s.table, on(C.Counter.out))
    else -- the first batch is strapped already, the rest piles up again
        show(s.pile, true)
        Money.Set(s.pile, s.pileModel, s.table, on(C.Counter.out))
    end
    show(s.bad, (tonumber(d.rej) or 0) > 0)
    if (tonumber(d.rej) or 0) > 0 then STEP.reject(0) end
    lcd({ mode = s.label, pcs = tonumber(d.pcs) or 0, total = tonumber(d.total) or 0, rej = tonumber(d.rej) or 0, batch = s.plan.batch, state = d.state })
    return true
end
--- Straight on to the storage, with nothing of the counter left on the screen
L['count:finish'] = function(d)
    if not S or not S.plan then return false end
    local r = Site.Try('count:finish', { reject = d.reject == 'discard' and 'discard' or 'screen' })
    Work.Stop(r ~= nil)
    if not r then return false end
    Site.Sound('done', 0.5)
    UI.toast('Counted', r.rejected > 0 and ('%s moved into the storage, %s %s.'):format(NZ.money(r.amount), NZ.money(r.rejected), r.kept and 'back to screening' or 'discarded') or ('%s moved into the storage.'):format(NZ.money(r.amount)), 'success')
    CreateThread(function() Wait(300) if World.Near('storage') then Work.Storage('collect') end end)
    return true
end
