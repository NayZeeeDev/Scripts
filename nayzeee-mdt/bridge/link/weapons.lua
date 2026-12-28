-- Weapons (server): what somebody carries, and the serial number registry.
Weapons = {}
local function add(name, a) Kit.Add('inventory', name, a) end

add('ox_inventory', {
    from = 'source', needs = { 'GetInventoryItems' },
    items = function(src) return exports.ox_inventory:GetInventoryItems(src) end,
    list = function() return exports.ox_inventory:Items() end,
    pictures = function() return GetConvar('inventory:imagepath', 'nui://ox_inventory/web/images') end
})
add('qs-inventory', {
    from = 'yours', needs = { 'GetInventory', 'GetItemList' }, items = function(src) return exports['qs-inventory']:GetInventory(src) end,
    list = function() return exports['qs-inventory']:GetItemList() end, pictures = function() return 'nui://qs-inventory/html/images' end
})
add('codem-inventory', {
    from = 'yours', needs = { 'GetInventory', 'GetItemList' },
    list = function() return exports['codem-inventory']:GetItemList() end, pictures = function() return 'nui://codem-inventory/html/itemimages' end,
    items = function(src) local p = Bridge.Player(src) return p and exports['codem-inventory']:GetInventory(p.id, src) end
})
add('origen_inventory', {
    from = 'yours', needs = { 'GetInventory' },
    list = function() return exports.origen_inventory:Items() end, pictures = function() return 'nui://origen_inventory/html/images' end,
    items = function(src) local inv = exports.origen_inventory:GetInventory(src) return type(inv) == 'table' and (inv.inventory or inv) or {} end
})
add('tgiann-inventory', {
    from = 'yours', needs = { 'GetPlayerItems', 'GetItemList' }, items = function(src) return exports['tgiann-inventory']:GetPlayerItems(src) end,
    list = function() return exports['tgiann-inventory']:GetItemList() end, pictures = function() return 'nui://inventory_images/images' end       -- it keeps them in a resource of their own
})
add('core_inventory', {
    from = 'yours', needs = { 'getInventory', 'getItemsList' }, items = function(src) return exports.core_inventory:getInventory(src) end,
    list = function() return exports.core_inventory:getItemsList() end, pictures = function() return 'nui://core_inventory/html/img' end
})
add('framework', {
    always = true, from = 'source', items = function(src) return Bridge.Items(src) end, list = function() return Bridge.ItemList() end,
    pictures = function() for _, r in ipairs({ 'ps-inventory', 'lj-inventory', 'qb-inventory' }) do if Started(r) then return ('nui://%s/html/images'):format(r) end end end
})

local function serialOf(meta)
    meta = Kit.Table(meta) or {}
    local s = meta.serial or meta.serie or meta.serialnumber or meta.series
    return s and Weapons.Clean(s) or nil, meta
end
function Weapons.Clean(v) return (Str(v, 32):upper():gsub('[^%w%-]', '')) end

local function nice(name)           -- WEAPON_COMBATPISTOL -> Combatpistol, when the inventory has no label
    name = tostring(name):lower():gsub('^weapon_', ''):gsub('_', ' ')
    return (name:gsub('^%l', string.upper))
end

-- { { name, label, serial, registered } }
function Weapons.On(src)
    local ok, items = Kit.Run(Kit.Get('inventory'), 'items', src)
    local out = {}
    for _, it in pairs(ok and type(items) == 'table' and items or {}) do
        local name = type(it) == 'table' and tostring(it.name or '') or ''
        if name:lower():sub(1, 7) == 'weapon_' and #out < 20 then
            local serial, meta = serialOf(it.metadata or it.info)
            out[#out + 1] = { name = name:upper(), image = meta.imageurl or meta.image, label = Str(it.label or nice(name), 60), serial = serial, registered = type(meta.registered) == 'string' and Str(meta.registered, 80) or nil }
        end
    end
    return out
end

-- ═══════════════════════════════════════════════════════════
--  POLICE SCRIPTS WITH THEIR OWN WEAPON LIST
-- ═══════════════════════════════════════════════════════════
Kit.Add('police', 'op-policejob', {
    from = 'docs', needs = { 'Jail', 'GetWeaponBySerial', 'SetWeaponStatus', 'CreditSocietyIncome' },
    weapon = function(serial)
        local w = exports['op-policejob']:GetWeaponBySerial(serial)
        return type(w) == 'table' and { label = w.label or w.model, model = type(w.model) == 'string' and w.model or nil, owner = type(w.owner) == 'string' and w.owner or nil, status = w.status } or nil
    end,
    mark = function(serial, status) return exports['op-policejob']:SetWeaponStatus(serial, status) end
})
Kit.Add('police', 'nn_policejob', {
    from = 'docs', needs = { 'JailPlayer', 'GetArmoryUnit', 'FinanceCredit' },
    weapon = function(serial)
        local w = exports['nn_policejob']:GetArmoryUnit(serial)
        return type(w) == 'table' and { label = type(w.label) == 'string' and w.label or nil, department = true } or nil
    end
})
Kit.Add('police', 'wasabi_police_v2', { from = 'docs', needs = { 'JailPlayer' } })

-- what the police script says about a serial number
function Weapons.Outside(serial)
    for _, a in ipairs(Kit.All('police')) do
        local ok, w = Kit.Run(a, 'weapon', serial)
        if ok and w then w.script = a.name return w end
    end
end
function Weapons.Tell(serial, status)
    for _, a in ipairs(Kit.All('police')) do Kit.Run(a, 'mark', serial, status) end
end

-- ═══════════════════════════════════════════════════════════
--  REGISTRY
-- ═══════════════════════════════════════════════════════════
Weapons.Status = { 'registered', 'stolen', 'seized', 'destroyed' }

function Weapons.Pictured(rows)
    for _, w in ipairs(rows or {}) do w.pics = Items.Pics(w.model or Items.FindWeapon(w.label or '')) end
    return rows or {}
end

-- one line in the history of a gun
function Weapons.Note(serial, kind, text, by)
    MySQL.insert.await('INSERT INTO nzm_weapon_log (serial, kind, text, author, created) VALUES (?, ?, ?, ?, ?)', { serial, kind, Str(text, 160), Str(by, 80), os.time() })
end

local CHANGED = { registered = 'Cleared, registered again', stolen = 'Reported stolen', seized = 'Seized', destroyed = 'Destroyed' }
function Weapons.Save(w)            -- { serial, label, model, identifier, name, status, note, by, sold }
    local old = MySQL.single.await('SELECT identifier, status, note FROM nzm_weapons WHERE serial = ?', { w.serial })
    MySQL.query.await([[INSERT INTO nzm_weapons (serial, label, model, identifier, name, status, note, author, created, updated) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
        ON DUPLICATE KEY UPDATE label = VALUES(label), model = VALUES(model), identifier = VALUES(identifier), name = VALUES(name), status = VALUES(status), note = VALUES(note), author = VALUES(author), updated = VALUES(updated)]],
        { w.serial, w.label, w.model, w.identifier, w.name, w.status, w.note, w.by, os.time(), os.time() })
    if not old then
        if w.sold then Weapons.Note(w.serial, 'sold', w.name and 'Sold to ' .. w.name or 'Sold', w.by)
        else Weapons.Note(w.serial, 'registered', w.name and 'Registered to ' .. w.name or 'Put on file without an owner', w.by) end
    elseif old.identifier ~= w.identifier then Weapons.Note(w.serial, 'owner', w.name and 'Now registered to ' .. w.name or 'Owner removed', w.by) end
    if w.status ~= (old and old.status or 'registered') then Weapons.Note(w.serial, w.status, CHANGED[w.status], w.by) end
    if old and w.note and w.note ~= '' and w.note ~= old.note then Weapons.Note(w.serial, 'note', 'Note: ' .. w.note, w.by) end
end

-- a gun bought over the counter goes on the buyer's name. Shops that sell without papers have registered = false.
local function hook()
    if not Config.Integrations.registerSales or not Started('ox_inventory') then return end
    local ok, err = pcall(function()
        exports.ox_inventory:registerHook('buyItem', function(o)
            local serial, meta = serialOf(o.metadata)
            if not serial or not meta.registered or tostring(o.itemName):sub(1, 7):upper() ~= 'WEAPON_' or not DB.ready then return end
            local buyer = Bridge.Player(o.source)
            if not buyer then return end
            local name = tostring(o.itemName)
            CreateThread(function()
                if MySQL.scalar.await('SELECT serial FROM nzm_weapons WHERE serial = ?', { serial }) then return end
                local it = Items.Get(name)
                Weapons.Save({ serial = serial, label = it and it.label or nice(name), model = name, identifier = buyer.id, name = buyer.name, status = 'registered', by = 'Weapon shop', sold = true })
            end)
        end)
    end)
    if not ok then print('^3[nayzeee-mdt] ox_inventory did not take the sales hook: ' .. tostring(err) .. '^7') end
end
AddEventHandler('onResourceStart', function(res) if res == 'ox_inventory' then SetTimeout(3000, hook) end end)
CreateThread(function() Wait(3000) hook() end)
