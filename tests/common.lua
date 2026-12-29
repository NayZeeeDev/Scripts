-- Shared by every scenario: start the resource, join players, small helpers.
function check(cond, what) if not cond then error('CHECK FAILED: ' .. what, 2) end print('ok  ' .. what) end
function eq(a, b, what) if a ~= b then error(('CHECK FAILED: %s (got %s, wanted %s)'):format(what, tostring(a), tostring(b)), 2) end print('ok  ' .. what) end
function untilTrue(fn, limit, what) if not Sim.untilTrue(fn, limit) then error(('TIMED OUT: %s. %s'):format(what, Sim.errors[1] or ''), 2) end end
-- Custom nail sheets: the start of real files, which is all the server measures.
SHEET = 'data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAyAAAAHgCAIAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA='
SHEET_JPEG = 'data:image/jpeg;base64,/9j/4AAQSkZJRgABAQAAAQABAAD/2wBDAAQDAwMDAgQDAwMEBAQFBgoGBgUFBgwICQcKDgwPDg4MDQ0PERYTDxAVEQ0NExoTFRcYGRkZDxIbHRsYHRYYGRj/2wBDAQQEBAYFBgsGBgsYEA0QGBgYGBgYGBgYGBgYGBgYGBgYGBgYGBgYGBgYGBgYGBgYGBgYGBgYGBgYGBgYGBgYGBj/wAARCAHgAyADASIAAhEBAxEB/8QAHwAAAQUBAQEBAQEAAAAAAAAAAAECAwQFBgcICQoL/8QAtRAAAgEDAwIEAwUFBAQAAAF9AQIDAAQRBRIhMUEGE1FhByJxFDKBkaEII0KxwRVS0fAkM2JyggkKFhcYGRolJicoKSo0NTY3ODk6Q0RFRkdISUpTVFVWV1hZWmNkZWZnaGlqc3R1dnd4eXqDhIWGh4iJipKTlJWWl5iZmqKjpKWmp6ipqrKztLW2t7i5usLDxMXGx8jJytLT1NXW19jZ2uHi4+Tl5ufo6erx8vP09fb3+Pn6/8QAHwEAAwEBAQEBAQEBAQAAAAAAAAECAwQFBgcICQoL/8QAtREAAgECBAQDBAcFBAQAAQJ3AAECAxEEBSExBhJBUQdhcRMiMoEIFEKRobHBCSMzUvAVYnLRChYkNOEl8RcYGRomJygpKjU2Nzg5OkNERUZHSElKU1RVVldYWVpjZGVmZ2hpanN0dXZ3eHl6goOEhYaHiImKkpOUlZaXmJmaoqOkpaanqKmqsrO0tba3uLm6wsPExcbHyMnK0tPU1dbX2Nna4uPk5ebn6Onq8vP09fb3+Pn6/9oADAMBAAIRAxEAPwDJooorwT92CiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAooooAKKKKACiiigAoo'
SHEET_BIG = 'data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAATiAAAE4gCAIAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA='
--- The nail models fixed to someone's fingers: how many, and one of them.
function nailsOn(ped) local n, any = 0, nil; for _, e in pairs(Sim.ents) do if e.on and e.on.ped == ped and tostring(e.model):find('^nz_salon_[sao][erw][tn]_') then n = n + 1; any = e end end return n, any end
function idle(ms) Sim.untilTrue(function() return false end, ms) end

function bankOf(src) return Sim.sql('scalar', 'SELECT bank FROM nzsalon_wallet WHERE identifier = ?', { 'license:' .. src }) end
function count(sql) return Sim.sql('scalar', 'SELECT COUNT(*) FROM ' .. sql) end

--- Starts the server. Returns its environment and the first salon.
function boot(id)
    local sv = Sim.server()
    Sim.load(sv, Sim.files.shared); Sim.load(sv, Sim.files.server)
    sv.CreateThread(sv.S.start)
    untilTrue(function() return sv.S.ready end, 20000, 'server start')
    return sv, sv.S.salons[id or 'davis']
end

function at(sal, key, i) local p = sal.layout[key]; return i and p[i] or p end
local function feet(p) local floor = Sim.floor or 28.3; return p.z > floor + 1.0 and p.z < floor + 3 and p.z or p.z + 1.0 end
function tp(src, p) Sim.ents[Sim.players[src].ped].p = Sim.vec(p.x, p.y, feet(p)) end

function join(sal, src, name, admin)
    local r = at(sal, 'reception')
    Sim.join(src, name, r.x, r.y, r.z + 1.0, admin)
    local c = Sim.client(src)
    Sim.load(c, Sim.files.shared); Sim.load(c, Sim.files.client)
    Sim.page(src, 'ready')
    untilTrue(function() return c.C.ready and c.C.id end, 30000, name .. ' did not sync')
    return c
end

--- Call a server request as a player and wait for the answer.
function call(src, name, data)
    local out
    Sim.spawn(function() out = table.pack(Sim.clients[src].Call(name, data, true)) end)
    untilTrue(function() return out end, 20000, 'no answer to ' .. name)
    return out[1], out[2]
end
--- Refused: no result, with a message.
function refused(src, name, data, what)
    local r, err = call(src, name, data)
    if r ~= nil then error('CHECK FAILED: should be refused: ' .. what, 2) end
    print(('ok  refused: %s (%s)'):format(what, tostring(err)))
end
--- Press something on the page; it must work.
function page(src, name, data) local r = Sim.page(src, name, data); if not r.ok then error(('page action %s failed: %s'):format(name, tostring(r.error)), 2) end return r.data or {} end
function pageRefuses(src, name, data, what) local r = Sim.page(src, name, data); if r.ok then error('CHECK FAILED: page should be refused: ' .. what, 2) end print(('ok  refused: %s (%s)'):format(what, r.error)) end

--- Owner clocked in with the salon open.
function openSalon(sv, sal, src)
    sv.commands.salonowner(0, { tostring(src), sal.id })
    tp(src, at(sal, 'reception')); assert(call(src, 'staff:clock'))
    tp(src, at(sal, 'door')); assert(call(src, 'shift:toggle'))
    sal.shift.nextAt = math.huge
end

--- Walk-in with a fixed request, waiting in a seat.
function walkIn(sv, sal, kind, req)
    sal.shift.nextAt = math.huge
    local c
    Sim.spawn(function() c = sv.S.spawnClient(sal) end)
    untilTrue(function() return c end, 5000, 'nobody came in')
    c.kind, c.req = kind, req
    untilTrue(function() return c.status == 'waiting' end, 90000, 'client never sat down')
    return c
end

--- Press the prompt whose title contains text.
function press(src, text, which)
    local c = Sim.clients[src]
    local ok = Sim.untilTrue(function() local p = c.Interact.current; return p and p.title:find(text, 1, true) end, 6000)
    if not ok then error(('prompt "%s" never showed (now: %s). %s'):format(text, c.Interact.current and c.Interact.current.title or 'none', Sim.errors[1] or ''), 2) end
    c.commands['+nzsalon_' .. (which or 'use')]()
end

--- Talk to a walk-in and take them on, through the prompt and the page.
function consult(src, sal, cl)
    local c = Sim.clients[src]
    tp(src, at(sal, 'waiting', cl.seat)); press(src, 'Start the consultation')
    untilTrue(function() return c.page.screen == 'consult' end, 5000, 'no consultation')
    local seen = c.page.data
    page(src, 'accept')
    return seen
end

--- Point the bot's cursor at a world position.
function aim(c, p)
    local ok, x, y = c.GetScreenCoordFromWorldCoord(p.x, p.y, p.z)
    c.bot.x, c.bot.y = x, y
    return ok
end
function click(c) c.bot.click = true; Sim.untilTrue(function() return not c.bot.click end, 500) end

--- Sweep the held cursor over world points until fn() is true.
function sweep(c, points, fn, limit, dwell)
    local n, i = 0, 1
    c.bot.held = true
    local ok = Sim.untilTrue(function()
        n = n + 1
        local list = points()
        if n % (dwell or 30) == 0 then i = i % #list + 1 end
        if c.cam then aim(c, list[math.min(i, #list)] + Sim.vec(math.cos(n / 6) * 0.004, math.sin(n / 6) * 0.004, 0)) end
        return fn()
    end, limit or 60000)
    c.bot.held = false
    if not ok then error('TIMED OUT sweeping. ' .. (Sim.errors[1] or ''), 2) end
end
function results(c) untilTrue(function() return c.page.screen == 'results' end, 30000, 'no results'); return c.page.data.result end
