-- Start-up, joining and leaving, admin commands.

local function installTables()
    local sql = LoadResourceFile(GetCurrentResourceName(), 'sql/salon.sql'):gsub('%-%-[^\n]*', '')
    for statement in sql:gmatch('([^;]+);') do
        if statement:find('%S') then MySQL.query.await(statement) end
    end
end

--- Two copies of the same building fight over the same map files, and that can
--- take players' games down with them.
local function warnAboutCopies()
    for i = 0, GetNumResources() - 1 do
        local name = GetResourceByFindIndex(i)
        local state = name and GetResourceState(name)
        local old = name and (name == 'nz-salon' or name == 'nz-salon-map' or name:lower():find('nailstu'))   -- earlier names of this resource, and the original studio
        if old and (state == 'started' or state == 'starting') then
            print(('^1[nayzeee-salon] "%s" puts a second building in the same place, which can crash players. Remove it from server.cfg and restart the server.^0'):format(name))
        end
    end
end

function S.start()
    warnAboutCopies()
    if Config.AutoInstallSQL then installTables() end
    for _, id in ipairs(Logic.salonIds) do S.loadSalon(id, Config.Salons[id]) end
    S.refundUnfinished()
    local fit = GetResourceKvpString('nailfit')
    if fit then GlobalState.nzNailFit = json.decode(fit) end
    S.ready = true
    for _, id in ipairs(Logic.salonIds) do
        local sal = S.salons[id]
        print(sal.live and ('[nayzeee-salon] %s is ready.'):format(id) or ('[nayzeee-salon] %s has no %s yet. Stand inside it and run /salonsetup %s.'):format(id, sal.missing, id))
    end
    print(('[nayzeee-salon] Running with %s.'):format(Bridge.kind))
end

-- Joining: the client calls this once a character is loaded, and again after
-- switching character.
RPC.on('sync', { anywhere = true }, function(src)
    local id, name = Bridge.identity(src)
    if not id then return nil, 'Your character is still loading.' end
    if S.ids[src] and S.ids[src] ~= id then S.leave(src) end
    S.ids[src], S.names[src] = id, name
    if not S.looks[id] then
        local r = MySQL.single.await('SELECT hair, nails FROM nzsalon_looks WHERE identifier = ?', { id })
        S.looks[id] = r and { hair = r.hair and json.decode(r.hair) or nil, nails = r.nails and json.decode(r.nails) or nil } or {}
    end
    Player(src).state:set('nzNails', S.looks[id].nails, true)
    S.settle(src)
    return { look = S.looks[id], duty = S.duty[src] and S.duty[src].id or nil }
end)

function S.leave(src)
    local id = S.ids[src]
    if not id then return end
    S.abort(src)
    S.dropCarry(src)
    if S.duty[src] then S.clock(S.duty[src], src, false) end
    S.ids[src] = nil    -- from here on, money waits in the ledger
    local b = S.bookings[src]
    if b and b.status == 'service' then S.stopStylist(b, 'Your customer left.') elseif b then S.refundBooking(src) end
    S.names[src], S.tippable[src], S.looks[id] = nil, nil, nil
    S.rehost(src)
end
AddEventHandler('playerDropped', function() S.leave(source) end)

AddEventHandler('onResourceStop', function(name)
    if name ~= GetCurrentResourceName() then return end   -- open bookings are refunded on the next start
    for _, sal in pairs(S.salons) do
        for _, c in pairs(sal.clients) do
            local e = c.net and NetworkGetEntityFromNetworkId(c.net)
            if e and e ~= 0 and DoesEntityExist(e) then DeleteEntity(e) end
        end
    end
    for src in pairs(S.ids) do
        for _, k in ipairs({ 'nzCarry', 'nzHair', 'nzDuty' }) do Player(src).state:set(k, nil, true) end
    end
end)

-- Admin ----------------------------------------------------------------------
local function reply(src, text) if src == 0 then print('[nayzeee-salon] ' .. text) else S.toast(src, text) end end

--- The salon named in a command, or the one the admin is standing in.
local function named(src, id)
    if id then return S.salons[id] end
    if #Logic.salonIds == 1 then return S.salons[Logic.salonIds[1]] end
    return src ~= 0 and S.salonAt(src) or nil
end

local function admin(command, fn)
    RegisterCommand(command, function(src, args)
        if not S.isAdmin(src) then return reply(src, 'You do not have permission to do that.') end
        fn(src, args)
    end, false)
end

admin('salonowner', function(src, args)
    local sal = named(src, args[2])
    if not sal then return reply(src, 'Which salon? Use one of: ' .. table.concat(Logic.salonIds, ', ')) end
    if args[1] == 'none' then
        sal.owner, sal.ownerName = nil, nil
        MySQL.update('UPDATE nzsalon_salons SET owner = NULL, owner_name = NULL WHERE id = ?', { sal.id })
        return reply(src, ('%s has no owner now.'):format(sal.id))
    end
    local target = tonumber(args[1])
    if not target or not S.ids[target] then return reply(src, 'Use /salonowner <player id or none> [salon].') end
    sal.owner, sal.ownerName = S.ids[target], S.names[target]
    MySQL.update('UPDATE nzsalon_salons SET owner = ?, owner_name = ? WHERE id = ?', { sal.owner, sal.ownerName, sal.id })
    S.toast(target, 'You own the salon. Clock in at the reception desk to open it.')
    reply(src, ('%s owns %s.'):format(sal.ownerName, sal.id))
end)

local function inUse(sal)
    if sal.shift then return true end
    for _, s in pairs(S.sessions) do if s.sal == sal then return true end end
    return false
end

admin('salonreset', function(src, args)
    local sal = named(src, args[1])
    if not sal then return reply(src, 'Which salon? Use one of: ' .. table.concat(Logic.salonIds, ', ')) end
    if inUse(sal) then return reply(src, 'Close the salon before you move stations.') end
    MySQL.update('UPDATE nzsalon_salons SET layout = NULL WHERE id = ?', { sal.id })
    sal.saved = {}
    S.applyLayout(sal)
    reply(src, 'Stations are back to config/salons.lua.')
end)

admin('nailclear', function(src, args)
    local target = tonumber(args[1])
    local id = target and S.ids[target]
    if not id then return reply(src, 'Use /nailclear <player id>.') end
    S.saveLook(id, { nails = false })
    Player(target).state:set('nzNails', nil, true)
    reply(src, ('%s no longer has any nails on.'):format(S.names[target]))
end)

for _, cmd in ipairs({ 'salonsetup', 'salonexport', 'salonprops', 'salonattach', 'nailfit' }) do
    admin(cmd, function(src, args)
        if src == 0 then return print('[nayzeee-salon] Run this in game.') end
        local arg = args[1]
        if cmd == 'nailfit' and arg == 'reset' then
            DeleteResourceKvp('nailfit')
            GlobalState.nzNailFit = nil
            return reply(src, 'Nails are back to the fit in config/services.lua.')
        end
        if cmd == 'salonsetup' or cmd == 'salonexport' then
            local sal = named(src, arg)
            if not sal then return reply(src, 'Which salon? Use one of: ' .. table.concat(Logic.salonIds, ', ')) end
            arg = sal.id
        end
        TriggerClientEvent('nz_salon:admin', src, cmd, arg)
    end)
end

local function validPoint(p)
    return type(p) == 'table' and Logic.num(p.x) and Logic.num(p.y) and Logic.num(p.z) and Logic.num(p.w)
end

RPC.on('setup:save', { anywhere = true }, function(src, d)
    if not S.isAdmin(src) then return nil, 'You do not have permission to do that.' end
    local sal, station = S.salons[d.salon], nil
    for _, st in ipairs(Logic.stations) do if st.key == d.key then station = st end end
    if not sal or not station then return nil, 'Unknown station.' end
    if inUse(sal) then return nil, 'Close the salon before you move stations.' end
    if station.many then
        if type(d.value) ~= 'table' or #d.value < 1 or #d.value > 12 then return nil, 'Place at least one.' end
        for _, p in ipairs(d.value) do if not validPoint(p) then return nil, 'That position is not valid.' end end
    elseif not validPoint(d.value) then return nil, 'That position is not valid.' end
    sal.saved[d.key] = d.value
    MySQL.update('UPDATE nzsalon_salons SET layout = ? WHERE id = ?', { json.encode(sal.saved), sal.id })
    S.applyLayout(sal)
    return { live = sal.live, missing = sal.missing }
end)

--- The nail fit found with /nailfit, kept for every restart.
RPC.on('nails:fit', { anywhere = true }, function(src, d)
    if not S.isAdmin(src) then return nil, 'You do not have permission to do that.' end
    local clean = {}
    for _, sex in ipairs({ 'f', 'm' }) do
        clean[sex] = {}
        for i = 1, 5 do
            local v = type(d.fit) == 'table' and type(d.fit[sex]) == 'table' and d.fit[sex][i]
            if type(v) ~= 'table' then return nil, 'That fit is not complete.' end
            clean[sex][i] = {}
            for k = 1, 4 do
                if not Logic.num(v[k]) or math.abs(v[k]) > 60 then return nil, 'That is too far off the finger.' end
                clean[sex][i][k] = Logic.round(v[k] * 100) / 100
            end
        end
    end
    SetResourceKvp('nailfit', json.encode(clean))
    GlobalState.nzNailFit = clean
    return true
end)

if MySQL and MySQL.ready then MySQL.ready(S.start) end
