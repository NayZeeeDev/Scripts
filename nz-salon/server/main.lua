-- Start-up, joining and leaving, admin commands.

local function installTables()
    local sql = LoadResourceFile(GetCurrentResourceName(), 'sql/install.sql')
    sql = sql:gsub('%-%-[^\n]*', '')
    for statement in sql:gmatch('([^;]+);') do
        if statement:find('%S') then MySQL.query.await(statement) end
    end
end

--- Columns added after the first release, for databases that already exist.
local function addColumn(tbl, column, definition)
    local have = MySQL.scalar.await('SELECT COUNT(*) FROM information_schema.columns WHERE table_schema = DATABASE() AND table_name = ? AND column_name = ?', { tbl, column })
    if have == 0 then MySQL.query.await(('ALTER TABLE `%s` ADD COLUMN `%s` %s'):format(tbl, column, definition)) end
end

function S.start()
    if Config.AutoInstallSQL then
        installTables()
        addColumn('nz_salon_staff', 'esthetics', 'INT UNSIGNED NOT NULL DEFAULT 0 AFTER `manicure`')
        addColumn('nz_salon_pending', 'settled', 'INT UNSIGNED NOT NULL DEFAULT 0')
        addColumn('nz_salon_pending', 'settled_at', 'TIMESTAMP NULL DEFAULT NULL')
    end
    MySQL.insert.await('INSERT IGNORE INTO nz_salon (id) VALUES (1)')
    local row = MySQL.single.await('SELECT * FROM nz_salon WHERE id = 1')
    S.owner, S.ownerName, S.ratingSum, S.ratingCount = row.owner, row.owner_name, row.rating_sum + 0.0, row.rating_count
    if row.layout then
        local saved = json.decode(row.layout)
        S.layout = {}
        for k, v in pairs(Config.Layout) do S.layout[k] = v end
        for k, v in pairs(saved or {}) do if S.layout[k] then S.layout[k] = v end end
    else
        print('[nz-salon] Using the layout from config.lua.')
    end
    for _, p in ipairs(Logic.productList) do
        MySQL.insert.await('INSERT IGNORE INTO nz_salon_stock (product, uses, present, rack) VALUES (?, ?, 1, ?)', { p.id, Config.Uses, Config.Stock.startRack })
    end
    for _, r in ipairs(MySQL.query.await('SELECT * FROM nz_salon_stock')) do
        if Logic.products[r.product] then
            S.stock[r.product] = { uses = r.uses, present = r.present == true or r.present == 1, rack = r.rack }
        end
    end
    for _, r in ipairs(MySQL.query.await('SELECT * FROM nz_salon_staff')) do S.staff[r.identifier] = r end
    for _, r in ipairs(MySQL.query.await('SELECT * FROM nz_salon_applications')) do S.apps[r.identifier] = r end
    S.loadOrders(MySQL.query.await('SELECT * FROM nz_salon_orders'))
    GlobalState.nzLayout = S.layout
    GlobalState.nzPiles = S.piles
    S.pushStock(); S.pushShift(); S.pushClients(); S.pushVac(); S.pushBoxes()
    S.ready = true
    print(('[nz-salon] Ready (%s).'):format(Bridge.kind))
end

-- Joining: the client calls this once a character is loaded, and again after
-- switching character.
RPC.on('sync', function(src)
    local id, name = Bridge.identity(src)
    if not id then return nil, 'Your character is still loading.' end
    if S.ids[src] and S.ids[src] ~= id then S.leave(src) end
    S.ids[src], S.names[src] = id, name
    if not S.looks[id] then
        local r = MySQL.single.await('SELECT hair, nails FROM nz_salon_looks WHERE identifier = ?', { id })
        S.looks[id] = r and { hair = r.hair and json.decode(r.hair) or nil, nails = r.nails and json.decode(r.nails) or nil } or {}
    end
    Player(src).state:set('nzNails', S.looks[id].nails, true)
    S.settlePending(src)
    return { elapsed = S.shift and os.time() - S.shift.started or 0, look = S.looks[id], duty = S.duty[src] == true }
end)

RPC.on('elapsed', {}, function() return S.shift and os.time() - S.shift.started or 0 end)

function S.leave(src)
    if not S.ids[src] then return end
    S.abort(src)
    if S.duty[src] then S.clock(src, false) end
    S.dropCarry(src)
    local b = S.bookings[src]
    local id = S.ids[src]
    S.ids[src] = nil    -- from here on, money goes to the pending table
    if b and b.status == 'service' then
        local stylist = b.stylist
        S.abort(stylist)
        TriggerClientEvent('nz_salon:svc:stop', stylist, 'Your customer left.')
    elseif b then
        S.refundBooking(src)
    end
    S.names[src], S.tippable[src], S.reveal[src], S.looks[id] = nil, nil, nil, nil
    S.rehost(src)
end
AddEventHandler('playerDropped', function() S.leave(source) end)

AddEventHandler('onResourceStop', function(name)
    if name ~= GetCurrentResourceName() then return end
    for cust, b in pairs(S.bookings) do
        if b.identifier and S.ids[cust] then Bridge.add(cust, b.held, 'salon-refund') end
    end
    for _, c in pairs(S.clients) do
        local e = c.net and NetworkGetEntityFromNetworkId(c.net)
        if e and e ~= 0 and DoesEntityExist(e) then DeleteEntity(e) end
    end
    for src in pairs(S.ids) do
        for _, k in ipairs({ 'nzCarry', 'nzHair', 'nzDuty' }) do Player(src).state:set(k, nil, true) end
    end
end)

-- Admin ----------------------------------------------------------------------
local function reply(src, text) if src == 0 then print('[nz-salon] ' .. text) else S.toast(src, text) end end

RegisterCommand('salonowner', function(src, args)
    if not S.isAdmin(src) then return reply(src, 'You do not have permission to do that.') end
    if args[1] == 'none' then
        S.owner, S.ownerName = nil, nil
        MySQL.update('UPDATE nz_salon SET owner = NULL, owner_name = NULL WHERE id = 1')
        return reply(src, 'The salon has no owner now.')
    end
    local target = tonumber(args[1])
    if not target or not S.ids[target] then return reply(src, 'Use /salonowner <player id>, or /salonowner none.') end
    S.owner, S.ownerName = S.ids[target], S.names[target]
    MySQL.update('UPDATE nz_salon SET owner = ?, owner_name = ? WHERE id = 1', { S.owner, S.ownerName })
    S.toast(target, 'You own the salon. Clock in at the reception desk to open it.', 'good')
    reply(src, ('%s owns the salon.'):format(S.ownerName))
end, false)

RegisterCommand('salonreset', function(src)
    if not S.isAdmin(src) then return reply(src, 'You do not have permission to do that.') end
    if S.shift or next(S.sessions) then return reply(src, 'Close the salon before you move stations.') end
    MySQL.update('UPDATE nz_salon SET layout = NULL WHERE id = 1')
    S.layout = {}
    for k, v in pairs(Config.Layout) do S.layout[k] = v end
    GlobalState.nzLayout = S.layout
    reply(src, 'Stations are back to the layout in config.lua.')
end, false)

for _, cmd in ipairs({ 'salonsetup', 'salonexport', 'salonprops', 'salonattach' }) do
    RegisterCommand(cmd, function(src, args)
        if src == 0 then return print('[nz-salon] Run this in game.') end
        if not S.isAdmin(src) then return reply(src, 'You do not have permission to do that.') end
        TriggerClientEvent('nz_salon:admin', src, cmd, args[1])
    end, false)
end

local function validPoint(p)
    return type(p) == 'table' and Logic.num(p.x) and Logic.num(p.y) and Logic.num(p.z) and Logic.num(p.w)
end

RPC.on('setup:save', {}, function(src, d)
    if not S.isAdmin(src) then return nil, 'You do not have permission to do that.' end
    if S.shift or next(S.sessions) then return nil, 'Close the salon before you move stations.' end
    local default = Config.Layout[d.key]
    if not default then return nil, 'Unknown station.' end
    if default.x then
        if not validPoint(d.value) then return nil, 'That position is not valid.' end
    else
        if type(d.value) ~= 'table' or #d.value < 1 or #d.value > 12 then return nil, 'Place at least one.' end
        for _, p in ipairs(d.value) do if not validPoint(p) then return nil, 'That position is not valid.' end end
    end
    S.layout[d.key] = d.value
    MySQL.update('UPDATE nz_salon SET layout = ? WHERE id = 1', { json.encode(S.layout) })
    GlobalState.nzLayout = S.layout
    return true
end)

if MySQL and MySQL.ready then MySQL.ready(S.start) end
