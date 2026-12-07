if not NAYZEEE_LOCK_OK then return end

--[[
    Deploy together (CONTRACT §25).
      * A player invites a linked squadmate / partner who is in the lobby too. Accepting forms a group.
      * Everyone readies up with the character they want to play; once all are ready, every client deploys.
      * The leader picks the spawn; the others skip the selector and land next to the leader.
      * Joining a squadmate who is already in the city is a spawn option (server/main.lua spawnOptions).
    Groups live in memory only: group = { id, leader = src, members = { src = { charId, ready } }, spawn, state }
]]

Together = { groups = {}, of = {}, invites = {} }

local T = NZ.T
local seq = 0

local function cfg() return Config.Together or {} end
function Together.Enabled() return cfg().enabled ~= false and Config.Squad.enabled ~= false end

-- src of the lobby session that has charId in its character list (owner is on the character screen)
function Together.LobbyOf(charId)
    if not charId then return nil end
    for src, s in pairs(Sessions) do
        if s.stage == 'select' and s.byId and s.byId[charId] then return src end
    end
end

local function charName(s, charId)
    local c = s and s.byId and s.byId[charId]
    return c and c.name or '?'
end

local function size(g) local n = 0 for _ in pairs(g.members) do n = n + 1 end return n end

-- Push the group state to every member (nil group = left / disbanded for `only`)
local function push(g, only)
    if not g then
        if only then TriggerClientEvent('nzm:client:together', only, nil) end
        return
    end
    local list = {}
    for src, m in pairs(g.members) do
        local s = Sessions[src]
        list[#list + 1] = { src = src, name = charName(s, m.charId), ready = m.ready == true, leader = src == g.leader,
                            avatar = s and Profiles.Avatar(s.owner) or nil }
    end
    table.sort(list, function(a, b) return (a.leader and 0 or 1) < (b.leader and 0 or 1) end)
    for src, m in pairs(g.members) do
        local mine = {}
        for i, e in ipairs(list) do mine[i] = { name = e.name, ready = e.ready, leader = e.leader, me = e.src == src, avatar = e.avatar } end
        TriggerClientEvent('nzm:client:together', src, { id = g.id, state = g.state, members = mine, charId = m.charId, leader = src == g.leader })
    end
end

function Together.Leave(src, quiet)
    Together.invites[src] = nil
    local gid = Together.of[src]
    if not gid then return end
    Together.of[src] = nil
    local g = Together.groups[gid]
    if not g then return end
    g.members[src] = nil
    if not quiet then push(nil, src) end
    if size(g) < 2 then
        -- group of one: dissolve (a member waiting on the leader's spawn falls back to their own options)
        for other in pairs(g.members) do
            Together.of[other] = nil
            if g.state == 'deploying' then TriggerClientEvent('nzm:client:togetherSpawn', other, true) end
            push(nil, other)
            TriggerClientEvent('nzm:client:notify', other, T('t_tg_disbanded'), 'info')
        end
        Together.groups[gid] = nil
        return
    end
    if g.leader == src then
        g.leader = next(g.members)
        if g.state == 'deploying' then
            for other in pairs(g.members) do TriggerClientEvent('nzm:client:togetherSpawn', other, true) end
            Together.groups[gid] = nil
            for other in pairs(g.members) do Together.of[other] = nil end
            return
        end
    end
    push(g)
end

-- Invite: src (playing charId in the lobby) asks the owner of targetCharId
function Together.Invite(src, charId, targetCharId)
    if not Together.Enabled() then return { ok = false, msg = T('t_tg_off') } end
    local s = Sessions[src]
    if not s or s.stage ~= 'select' or not s.byId or not s.byId[charId] then return { ok = false, msg = T('t_error') } end
    if not Squads.Linked(charId, targetCharId) then return { ok = false, msg = T('t_tg_not_linked') } end
    local tsrc = Together.LobbyOf(targetCharId)
    if not tsrc or tsrc == src then return { ok = false, msg = T('t_tg_not_lobby') } end
    if Together.of[tsrc] and Together.of[tsrc] == Together.of[src] then return { ok = false, msg = T('t_tg_already') } end
    if Together.of[tsrc] then return { ok = false, msg = T('t_tg_busy') } end
    local gid = Together.of[src]
    local g = gid and Together.groups[gid]
    if g and g.state ~= 'forming' then return { ok = false, msg = T('t_error') } end
    if g and size(g) >= (cfg().maxSize or 4) then return { ok = false, msg = T('t_tg_full') } end
    Together.invites[tsrc] = { from = src, charId = charId, target = targetCharId, at = os.time() }
    TriggerClientEvent('nzm:client:togetherInvite', tsrc, { from = charName(s, charId), target = targetCharId })
    return { ok = true, msg = T('t_tg_sent') }
end

function Together.Respond(src, accept)
    local inv = Together.invites[src]
    Together.invites[src] = nil
    if not inv or os.time() - inv.at > (cfg().inviteTimeout or 60) then return { ok = false, msg = T('t_tg_expired') } end
    local from = Sessions[inv.from]
    local s = Sessions[src]
    if not accept then
        if from then TriggerClientEvent('nzm:client:notify', inv.from, T('t_tg_declined', charName(s, inv.target)), 'info') end
        return { ok = true }
    end
    if not from or from.stage ~= 'select' or not s or s.stage ~= 'select' or not s.byId[inv.target] then return { ok = false, msg = T('t_tg_expired') } end
    if Together.of[src] then Together.Leave(src, true) end
    local gid = Together.of[inv.from]
    local g = gid and Together.groups[gid]
    if not g then
        seq = seq + 1
        g = { id = seq, leader = inv.from, members = { [inv.from] = { charId = inv.charId, ready = false } }, state = 'forming' }
        Together.groups[seq] = g
        Together.of[inv.from] = seq
    end
    if g.state ~= 'forming' then return { ok = false, msg = T('t_tg_expired') } end
    g.members[src] = { charId = inv.target, ready = false }
    Together.of[src] = g.id
    push(g)
    return { ok = true, select = inv.target }
end

-- Ready with the character the player will deploy (the one selected in their lobby)
function Together.Ready(src, charId, on)
    local g = Together.groups[Together.of[src] or -1]
    if not g or g.state ~= 'forming' then return { ok = false } end
    local s = Sessions[src]
    if not s or s.stage ~= 'select' or not s.byId or not s.byId[charId] then return { ok = false, msg = T('t_error') } end
    local c = s.byId[charId]
    if on and (c.disabled or c.locked or Sessions.Playing(charId)) then return { ok = false, msg = T('t_disabled') } end
    g.members[src].charId, g.members[src].ready = charId, on == true
    local all = size(g) >= 2
    for _, m in pairs(g.members) do if not m.ready then all = false end end
    if all then
        g.state = 'deploying'
        g.started = os.time()
        push(g)
        for msrc, m in pairs(g.members) do TriggerClientEvent('nzm:client:togetherDeploy', msrc, m.charId) end
        -- whoever never gets to the spawn falls back to their own options
        local gid = g.id
        SetTimeout((cfg().spawnTimeout or 120) * 1000, function()
            local cur = Together.groups[gid]
            if cur and not cur.spawn then
                for msrc in pairs(cur.members) do
                    Together.of[msrc] = nil
                    TriggerClientEvent('nzm:client:togetherSpawn', msrc, true)
                end
                Together.groups[gid] = nil
            end
        end)
    else
        push(g)
    end
    return { ok = true }
end

-- nzm:play: a non-leader of a deploying group waits for the leader's spawn
function Together.Waits(src, charId)
    local g = Together.groups[Together.of[src] or -1]
    return g ~= nil and g.state == 'deploying' and g.leader ~= src and g.members[src] ~= nil and g.members[src].charId == charId
end

-- nzm:spawn by the leader: remember where and send everyone else there
function Together.LeaderSpawned(src, coords)
    local g = Together.groups[Together.of[src] or -1]
    if not g or g.leader ~= src or g.state ~= 'deploying' or not coords then return end
    g.spawn = vec4(coords.x + 0.0, coords.y + 0.0, coords.z + 0.0, (coords.w or 0.0) + 0.0)
    g.order = {}
    for msrc in pairs(g.members) do if msrc ~= src then g.order[#g.order + 1] = msrc end end
    for _, msrc in ipairs(g.order) do TriggerClientEvent('nzm:client:togetherSpawn', msrc, false) end
    Together.of[src] = nil
    g.members[src] = nil
end

-- nzm:spawn('together') by a member: the leader's point, side by side (nil = fall back)
function Together.SpawnFor(src)
    local gid = Together.of[src]
    local g = gid and Together.groups[gid]
    if not g or not g.spawn then return nil end
    local idx = 1
    for i, msrc in ipairs(g.order or {}) do if msrc == src then idx = i end end
    Together.of[src] = nil
    g.members[src] = nil
    if not next(g.members) then Together.groups[gid] = nil end
    local p, gap = g.spawn, cfg().spacing or 1.2
    local right = NZ.Right(p.w)
    local side = (idx % 2 == 1) and 1 or -1
    local step = math.ceil(idx / 2) * gap * side
    return vec4(p.x + right.x * step, p.y + right.y * step, p.z, p.w)
end

AddEventHandler('playerDropped', function() Together.Leave(source, true) end)

-- ── callbacks ────────────────────────────────────────────────────────────
lib.callback.register('nzm:tgInvite', function(src, charId, targetId)
    if Validate.Limited(src, 'tgInvite', 2000) then return { ok = false, msg = T('t_rate') } end
    if not Validate.Id(charId) or not Validate.Id(targetId) then return { ok = false, msg = T('t_invalid') } end
    return Together.Invite(src, charId, targetId)
end)

lib.callback.register('nzm:tgRespond', function(src, accept)
    return Together.Respond(src, accept == true)
end)

lib.callback.register('nzm:tgReady', function(src, charId, on)
    if Validate.Limited(src, 'tgReady', 400) then return { ok = false } end
    if not Validate.Id(charId) then return { ok = false } end
    return Together.Ready(src, charId, on == true)
end)

lib.callback.register('nzm:tgLeave', function(src)
    Together.Leave(src)
    return { ok = true }
end)
