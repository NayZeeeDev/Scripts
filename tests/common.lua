-- Shared by every scenario: start the resource, join players, small helpers.
function check(cond, what) if not cond then error('CHECK FAILED: ' .. what, 2) end print('ok  ' .. what) end
function eq(a, b, what) if a ~= b then error(('CHECK FAILED: %s (got %s, wanted %s)'):format(what, tostring(a), tostring(b)), 2) end print('ok  ' .. what) end

function bankOf(src) return Sim.sql('scalar', 'SELECT bank FROM nz_salon_wallet WHERE identifier = ?', { 'license:' .. src }) end

function boot()
    local sv = Sim.server()
    Sim.load(sv, Sim.files.shared); Sim.load(sv, Sim.files.server)
    Sim.floor = sv.Config.MLO.z
    sv.Config.RetailSale.npcChance = 0   -- scenarios that check exact money switch this on themselves
    sv.CreateThread(sv.S.start)
    assert(Sim.untilTrue(function() return sv.S.ready end, 20000), 'server did not start: ' .. (Sim.errors[1] or ''))
    return sv
end

function at(sv, key, i) local p = sv.S.layout[key]; p = i and p[i] or p; return p end
function tp(src, p) Sim.ents[Sim.players[src].ped].p = Sim.vec(p.x, p.y, p.z + (p.z > Sim.floor + 1.0 and 0 or 1.0)) end

function join(sv, src, name, admin)
    local r = at(sv, 'reception')
    Sim.join(src, name, r.x, r.y, r.z + 1.0, admin)
    local c = Sim.client(src)
    Sim.load(c, Sim.files.shared); Sim.load(c, Sim.files.client)
    Sim.page(src, 'ready')
    assert(Sim.untilTrue(function() return c.C.ready end, 30000), name .. ' did not sync: ' .. (Sim.errors[1] or ''))
    return c
end

--- Call a server request as a player and wait for the answer.
function call(src, name, data)
    local out
    Sim.spawn(function() out = table.pack(Sim.clients[src].Call(name, data, true)) end)
    assert(Sim.untilTrue(function() return out end, 20000), 'no answer to ' .. name)
    return out[1], out[2]
end

--- Refused: no result, with a message.
function refused(src, name, data, what)
    local r, err = call(src, name, data)
    if r ~= nil then error('CHECK FAILED: should be refused: ' .. what, 2) end
    print(('ok  refused: %s (%s)'):format(what, tostring(err)))
end

--- Owner clocked in with the salon open.
function openSalon(sv, src)
    sv.commands.salonowner(0, { tostring(src) })
    tp(src, at(sv, 'reception')); assert(call(src, 'staff:clock'))
    tp(src, at(sv, 'door')); local r, e = call(src, 'shift:toggle'); assert(r, e)
end

--- Walk-in with a fixed request, waiting in the lounge.
function walkIn(sv, kind, req)
    sv.S.shift.nextAt = math.huge
    local c
    Sim.spawn(function() c = sv.S.spawnClient() end)
    assert(Sim.untilTrue(function() return c end, 5000), 'nobody came in')
    req.addons = req.addons or {}
    c.items = { { kind = kind, req = req, price = sv.Logic.price(kind, req) } }
    assert(Sim.untilTrue(function() return c.status == 'waiting' end, 90000), 'client never sat down: ' .. (Sim.errors[1] or c.status))
    return c
end

--- Press the prompt whose title contains text.
function press(src, text, which)
    local c = Sim.clients[src]
    local ok = Sim.untilTrue(function() local p = c.Interact.current; return p and p.title:find(text, 1, true) end, 6000)
    if not ok then error(('prompt "%s" never showed (now: %s)'):format(text, c.Interact.current and c.Interact.current.title or 'none'), 2) end
    c.commands['+nzsalon_' .. (which or 'use')]()
end

--- Point the bot's cursor at a world position.
function aim(c, p)
    local ok, x, y = c.GetScreenCoordFromWorldCoord(p.x, p.y, p.z)
    c.bot.x, c.bot.y = x, y
    return ok
end

function idle(ms) Sim.untilTrue(function() return false end, ms) end

--- Leave the styling pass alone, or pick one.
function finishPass(src, id)
    local c = Sim.clients[src]
    assert(Sim.untilTrue(function() return c.last.finishPick end, 5000), 'no finishing choice: ' .. (Sim.errors[1] or ''))
    Sim.page(src, 'finish:pick', { id = id })
end

--- Sweep the held cursor over world points until fn() is true.
function sweep(c, points, fn, limit, dwell)
    local n, i = 0, 1
    c.bot.held = true
    local ok = Sim.untilTrue(function()
        n = n + 1; if n % (dwell or 30) == 0 then i = i % #points() + 1 end
        local a, b = points()[i], points()[i % #points() + 1]
        local w = Sim.vec(math.cos(n / 6) * 0.004, math.sin(n / 6) * 0.004, 0)
        aim(c, a + w)
        return fn()
    end, limit or 60000)
    c.bot.held = false
    return ok
end
