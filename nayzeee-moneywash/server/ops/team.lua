--[[ Facilities: team, roles and skills ]]

local R, C = OpsRules, Catalog

local function clean(ctx, list)
    local out, seen = {}, {}
    for _, p in ipairs(type(list) == 'table' and list or {}) do
        for _, known in ipairs(C.Perms) do
            -- nobody hands out what they do not have
            if known.id == p and not seen[p] and Ops.can(ctx.f, ctx.cid, p) then seen[p] = true out[#out + 1] = p end
        end
    end
    return out
end

Ops.on('team:add', { where = 'laptop', perm = 'team' }, function(ctx, a)
    local f, target = ctx.f, tonumber(a.target)
    if not C.Roles[a.role] then return false, 'Pick a role.' end
    if not target or not GetPlayerName(target) then return false, 'No player with that ID.' end
    if a.role == 'manager' and ctx.role ~= 'owner' then return false, 'Only the owner appoints managers.' end
    local cid = Bridge.getIdentifier(target)
    if not cid then return false, 'That player is not loaded in.' end
    if cid == f.owner or f.members[cid] then return false, 'Already on the team.' end
    local n = 0
    for _ in pairs(f.members) do n = n + 1 end
    if n >= 20 then return false, 'The team is full.' end
    f.members[cid] = { name = Bridge.getName(target), role = a.role, perms = clean(ctx, a.perms or C.Roles[a.role].perms) }
    Ops.toast(target, 'New job', ('%s added you to %s as %s.'):format(ctx.name, f.label, C.Roles[a.role].label), 'success', 8000)
    Ops.log(f, 'team', 'Joined the team', ('%s · %s'):format(f.members[cid].name, C.Roles[a.role].label), nil, ctx.name)
    Ops.sync(f)
    return true
end)

local function member(ctx, cid)
    local m = ctx.f.members[cid]
    if not m then return nil, 'Not on the team.' end
    if ctx.role ~= 'owner' and (m.role == 'manager' or cid == ctx.cid) then return nil, 'Only the owner can change that.' end
    return m
end

Ops.on('team:set', { where = 'laptop', perm = 'team' }, function(ctx, a)
    local m, why = member(ctx, a.cid)
    if not m then return false, why end
    if not C.Roles[a.role] or a.role == 'manager' and ctx.role ~= 'owner' then return false, 'Pick a role.' end
    m.role, m.perms = a.role, clean(ctx, a.perms or C.Roles[a.role].perms)
    Ops.sync(ctx.f)
    return true
end)

Ops.on('team:remove', { where = 'laptop', perm = 'team' }, function(ctx, a)
    local m, why = member(ctx, a.cid)
    if not m then return false, why end
    local f = ctx.f
    f.members[a.cid] = nil
    for _, o in ipairs(f.orders) do if o.runner == a.cid then o.runner, o.runnerName = nil, nil end end
    Ops.log(f, 'team', 'Left the team', m.name, nil, ctx.name)
    local s = Bridge.getSourceByIdentifier(a.cid)
    if s then
        if Ops.inside(s) == f then Ops.exit(s, true) end
        if Ops.sessions[s] and Ops.sessions[s].remote == f.id then Ops.sessions[s].remote = nil TriggerClientEvent('nzmw:ops:closed', s) end
        Ops.toast(s, f.label, 'You are no longer on the team.', 'warning')
    end
    Ops.sync(f)
    return true
end)

Ops.on('skill:unlock', { where = 'laptop', perm = 'funds' }, function(ctx, a)
    local f, s = ctx.f, C.SkillById[a.id]
    if not s then return false, 'Unknown upgrade.' end
    local nextTier = (f.skills[s.id] or 1) + 1
    local t = s.tiers[nextTier]
    if not t then return false, 'Already at the highest tier.' end
    if not Ops.pay(f, t.cost) then return false, ('The wallet needs %s more.'):format(NZ.money(t.cost - f.wallet)) end
    f.skills[s.id] = nextTier
    Ops.log(f, 'money', 'Upgrade unlocked', ('%s · %s'):format(s.label, t.name), -t.cost, ctx.name)
    Ops.sync(f)
    return { tier = nextTier, name = t.name }
end)
