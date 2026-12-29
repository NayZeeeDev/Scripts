--[[ Every NUI request ends up here. The client only sends a name and a payload; who the player is, which
     company they act for, their rank and their permissions are worked out from server state each time. ]]
Security = { sessions = {} }

local ADMIN_RANK = 1000000
local GLOBAL_LIMIT = { max = 40, seconds = 5 }

local endpoints = {}
local hits = {}
local locks = {}

--[[ Rate limits -----------------------------------------------------------]]

local function isLimited(src, name, limit)
    local now = GetGameTimer()
    local bySource = hits[src] or {}
    hits[src] = bySource
    local recent = {}
    for _, stamp in ipairs(bySource[name] or {}) do
        if now - stamp < limit.seconds * 1000 then recent[#recent + 1] = stamp end
    end
    bySource[name] = recent
    if #recent >= limit.max then return true end
    recent[#recent + 1] = now
    return false
end

--- For plain net events that do not go through Security.handle.
function Security.isFlooding(src, name, max, seconds)
    return isLimited(src, name, { max = max, seconds = seconds })
end

--[[ Locks ------------------------------------------------------------------]]

--- Serialises coroutines on a key. SQL awaits yield, so without this two requests could both pass the same check.
function Security.withLock(key, action)
    while locks[key] do Wait(0) end
    locks[key] = true
    local result = table.pack(pcall(action))
    locks[key] = nil
    if not result[1] then error(result[2], 0) end
    return table.unpack(result, 2, result.n)
end

--[[ Access -----------------------------------------------------------------]]

--- What a player may do in the company they currently work for.
function Security.access(player)
    local job = Registry.get(player.job.name)
    local grade = job and job.grades[player.job.grade]
    if not grade then return nil end
    local record = Registry.staffRecord(job.name, player.id)
    local overrides = record and record.permissions
    local isOwner = player.job.grade == job.topGrade
    local hasGrant = false
    for _, value in pairs(overrides or {}) do hasGrant = hasGrant or value == true end
    return {
        job = job,
        grade = player.job.grade,
        isOwner = isOwner,
        permissions = Permissions.resolve(grade.permissions, overrides, isOwner),
        canOpen = isOwner or grade.bossAccess or hasGrant,
    }
end

function Security.distanceTo(src, coords)
    local ped = GetPlayerPed(src)
    if not ped or ped == 0 then return math.huge end
    return Utils.distance(GetEntityCoords(ped), coords)
end

function Security.open(src, session)
    Security.sessions[src] = session
end

function Security.close(src)
    Security.sessions[src] = nil
end

function Security.forget(src)
    Security.sessions[src] = nil
    hits[src] = nil
end

--- Builds the acting context, or nil plus the reason shown to the player.
function Security.context(src)
    local session = Security.sessions[src]
    if not session then return nil, 'Open the menu again to continue.' end
    local player = Bridge.getPlayer(src)
    if not player then return nil, 'Your character is not loaded.' end
    local isAdmin = Bridge.isAdmin(src)
    local base = { src = src, id = player.id, name = player.name, isAdmin = isAdmin }

    if session.admin then
        if not isAdmin then return nil, 'You are not allowed to do that.' end
        base.job = session.job and Registry.get(session.job)
        base.grade, base.isOwner, base.bypassRank = ADMIN_RANK, true, true
        base.permissions = Permissions.all()
        return base
    end

    if player.job.name ~= session.job then return nil, 'You no longer work here.' end
    if session.coords and Security.distanceTo(src, session.coords) > Config.closeDistance then
        return nil, 'You are too far away.'
    end
    local access = Security.access(player)
    if not access then return nil, 'You no longer work here.' end
    if not access.canOpen and not session.wardrobe then return nil, 'Your rank cannot open this menu.' end
    base.job, base.grade, base.isOwner, base.permissions = access.job, access.grade, access.isOwner, access.permissions
    base.wardrobeOnly = session.wardrobe == true
    return base
end

--- Bosses only ever act on ranks strictly below their own. Equal rank covers acting on yourself.
function Security.outranks(ctx, grade)
    if ctx.bypassRank then return true end
    return type(grade) == 'number' and grade < ctx.grade
end

local function isPermitted(ctx, options)
    if options.admin then return ctx.isAdmin end
    if ctx.wardrobeOnly and not options.wardrobe then return false end
    if options.owner then return ctx.isOwner end
    if not options.permission then return true end
    if type(options.permission) == 'string' then return ctx.permissions[options.permission] == true end
    for _, key in ipairs(options.permission) do
        if ctx.permissions[key] then return true end
    end
    return false
end

--[[ options:
       permission = 'key' | { 'any', 'of' }   owner = true   admin = true
       wardrobe = true     also reachable from a wardrobe point
       limit = { max, seconds }
     handler(ctx, data) returns a result, or false plus a message.          ]]
function Security.register(name, options, handler)
    options.limit = options.limit and { max = options.limit[1], seconds = options.limit[2] } or { max = 10, seconds = 5 }
    endpoints[name] = { options = options, handler = handler }
end

function Security.handle(src, name, data)
    local endpoint = endpoints[name]
    if not endpoint then return false, 'Unknown request.' end
    if isLimited(src, '*', GLOBAL_LIMIT) or isLimited(src, name, endpoint.options.limit) then
        return false, 'Slow down a moment and try again.'
    end
    local ctx, reason = Security.context(src)
    if not ctx then return false, reason end
    if not isPermitted(ctx, endpoint.options) then return false, 'Your rank does not allow that.' end
    if not ctx.job and not endpoint.options.admin then return false, 'Pick a company first.' end
    -- background refreshes of an open menu must not keep an idle player clocked in
    if type(data) ~= 'table' or data.auto ~= true then Duty.touch(src) end

    local ok, result, message = pcall(endpoint.handler, ctx, type(data) == 'table' and data or {})
    if not ok then
        print(('^1[bossmenu] %s failed: %s^0'):format(name, result))
        return false, 'Something went wrong. Nothing else was changed.'
    end
    if result == false or result == nil then return false, message or 'That did not work.' end
    return true, result
end

RegisterNetEvent('bossmenu:request', function(requestId, name, data)
    local src = source
    if type(requestId) ~= 'number' or type(name) ~= 'string' then return end
    if not Main.ready then
        TriggerClientEvent('bossmenu:response', src, requestId, false, 'Still starting up, try again in a moment.')
        return
    end
    local ok, result = Security.handle(src, name, data)
    TriggerClientEvent('bossmenu:response', src, requestId, ok, result)
end)
