--[[
    nayzeee-cryptomining - who gets in: keycards of the crew, the PIN of the door, visitor passes, alerts
]]

Access = { tries = {} }
local GUEST = { view = true }

function Access.Load()
    DB.EachRecord('pass', function(f, id, d)
        if d.stop > Core.Now() then d.id = id f.guests[d.identifier] = d else DB.DeleteRecord('pass', id) end
    end)
end

--- A visitor who may be inside right now
function Access.Guest(f, identifier)
    local g = f.guests[identifier]
    if not g then return nil end
    if g.stop <= Core.Now() then
        f.guests[identifier] = nil
        if g.id then DB.DeleteRecord('pass', g.id) end
        return nil
    end
    return { guest = true, perms = GUEST }
end

function Access.View(f)
    local a, list = f.s.access, {}
    for _, g in pairs(f.guests) do if g.id and g.stop > Core.Now() then list[#list + 1] = { id = g.id, name = g.name, stop = g.stop } end end
    table.sort(list, function(x, y) return x.stop < y.stop end)
    return { pin = a.pin or '', card = a.card == true, motion = a.motion == true, passes = list }
end

function Access.Clear(f)
    for _, g in pairs(f.guests) do if g.id then DB.DeleteRecord('pass', g.id) end end
    f.guests = {}
end

--- Phone and screen message for the owner
function Access.Alert(f, title, msg)
    local src = f.owner and FW.Source(f.owner)
    if not src then return end
    local ok, err = pcall(Config.Phone, src, title, f.label .. ': ' .. msg)
    if not ok then Core.Log('warn', 'Config.Phone failed: ' .. tostring(err)) end
end

--- Asked at the door after the role is known. Crew without a card need the PIN.
function Access.Pass(ctx, f)
    local r = ctx.role
    if type(r) == 'table' and not r.guest and f.s.access.card and r.perms.card == false and not (f.guests[ctx.id] and f.guests[ctx.id].stop > Core.Now()) then
        Access.Alert(f, 'Door', FW.Name(ctx.src) .. ' tried a blocked keycard')
        return false, 'Your keycard is blocked'
    end
    if type(r) == 'table' and r.guest then
        Log.Add(f, FW.Name(ctx.src), 'door', 'Came in as a visitor')
        if f.s.access.motion then
            Rigs.Tell(f, 'info', 'Motion', FW.Name(ctx.src) .. ' is inside')
            Access.Alert(f, 'Motion', FW.Name(ctx.src) .. ' is inside')
        end
    end
    return true
end

local PIN = V.str(6, '^%d+$', 4)

Core.Register('access:enter', { facility = 'arg', args = { id = V.int(1, 1e9), pin = PIN }, where = 'entrance', limit = { 5, 10000 } }, function(ctx, a)
    local f, now = ctx.f, Core.Now()
    if not f.s.access.pin then return false, 'This door has no keypad' end
    local pass, why = Facilities.Gate(f, ctx.src)
    if not pass then return false, why end
    local key = f.id .. ':' .. ctx.id
    local t = Access.tries[key]
    if t and t.lock and t.lock > now then return false, ('Keypad locked for %d minutes'):format(math.ceil((t.lock - now) / 60)) end
    if a.pin ~= f.s.access.pin then
        t = t and not t.lock and t or { n = 0 }
        t.n = t.n + 1
        Access.tries[key] = t
        if t.n >= Config.Access.tries then
            t.lock = now + Config.Access.lockMinutes * 60
            Log.Add(f, FW.Name(ctx.src), 'door', 'Entered a wrong PIN several times')
            Rigs.Tell(f, 'warning', 'Door', 'Somebody entered a wrong PIN several times')
            Access.Alert(f, 'Break-in attempt', 'A wrong PIN was entered several times')
        end
        return false, 'Wrong PIN'
    end
    Access.tries[key] = nil
    local role = Core.Role(f, ctx.id)
    if not role or role ~= 'owner' then
        local g = f.guests[ctx.id]
        if not g or not g.id then f.guests[ctx.id] = { name = FW.Name(ctx.src), stop = now + Config.Access.visitMinutes * 60 } end
    end
    return true -- the page asks to enter next, which checks everything again
end)

Core.Register('access:set', { args = { pin = V.optional(V.str(6, '^%d*$', 0)), card = V.optional(V.bool), motion = V.optional(V.bool) }, where = 'laptop', perm = 'security', limit = { 6, 5000 } }, function(ctx, a)
    local f, s = ctx.f, ctx.f.s.access
    if a.pin then
        if a.pin ~= '' and #a.pin < 4 then return false, 'Use 4 to 6 digits' end
        s.pin = a.pin ~= '' and a.pin or nil
        for id, g in pairs(f.guests) do if not g.id then f.guests[id] = nil end end -- who came in with the old one needs the new one
        for src, v in pairs(Core.sessions) do if v.id == f.id and not Core.Role(f, FW.Identifier(src)) and not FW.IsAdmin(src) then Facilities.Eject(src) end end
        Log.Add(f, ctx, 'door', s.pin and 'Changed the PIN' or 'Switched the keypad off')
    end
    if a.card ~= nil then s.card = a.card or nil Log.Add(f, ctx, 'door', a.card and 'Keycards are checked' or 'Keycards are not checked') end
    if a.motion ~= nil then s.motion = a.motion or nil end
    DB.SaveFacility(f)
    Facilities.Sync(f, false)
    return true
end)

Core.Register('access:pass', { args = { target = V.int(1, 65535), hours = V.int(1, 72) }, where = 'laptop', perm = 'security', limit = { 4, 10000 } }, function(ctx, a)
    local f, id, n = ctx.f, FW.Identifier(a.target), 0
    -- like crew invitations: only for somebody who is really there
    local s, p, e = Core.sessions[a.target], Core.PlayerPos(a.target), f.entrance
    local close = s and s.id == f.id or p and not Core.OwnBucket(GetPlayerRoutingBucket(a.target)) and #(p - vector3(e.x, e.y, e.z)) <= Config.Distance.invite
    if not id or not close then return false, 'This player is not at the entrance' end
    if Core.Role(f, id) and not f.guests[id] then return false, 'This player already has access' end
    for _, g in pairs(f.guests) do if g.id then n = n + 1 end end
    if n >= Config.Access.maxPasses then return false, ('%d passes at most'):format(Config.Access.maxPasses) end
    local old = f.guests[id]
    if old and old.id then DB.DeleteRecord('pass', old.id) end
    local g = { id = Core.Serial('pass'), identifier = id, name = FW.Name(a.target), stop = Core.Now() + a.hours * 3600 }
    f.guests[id] = g
    DB.SaveRecord('pass', g.id, f.id, g)
    Log.Add(f, ctx, 'door', ('Visitor pass for %s, %d hours'):format(g.name, a.hours))
    Core.Notify(a.target, 'info', 'Visitor pass', ('You may enter %s for %d hours'):format(f.label, a.hours), 8000)
    Facilities.Sync(f, false)
    return true
end)

Core.Register('access:revoke', { args = { id = V.serial }, where = 'laptop', perm = 'security', limit = { 6, 5000 } }, function(ctx, a)
    local f = ctx.f
    for id, g in pairs(f.guests) do
        if g.id == a.id then
            f.guests[id] = nil
            DB.DeleteRecord('pass', a.id)
            Log.Add(f, ctx, 'door', 'Took back the pass of ' .. g.name)
            local src = FW.Source(id)
            if src and Core.sessions[src] and Core.sessions[src].id == f.id then Facilities.Eject(src) end
            Facilities.Sync(f, false)
            return true
        end
    end
    return false, 'Not found'
end)
