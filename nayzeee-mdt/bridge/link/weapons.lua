-- Weapons (server): what somebody carries, and the serial number registry.
Weapons = {}
local function add(name, a) Kit.Add('inventory', name, a) end

add('ox_inventory', {
    from = 'source', needs = { 'GetInventoryItems' },
    items = function(src) return exports.ox_inventory:GetInventoryItems(src) end
})
add('qs-inventory', { from = 'yours', needs = { 'GetInventory' }, items = function(src) return exports['qs-inventory']:GetInventory(src) end })
add('codem-inventory', {
    from = 'yours', needs = { 'GetInventory' },
    items = function(src) local p = Bridge.Player(src) return p and exports['codem-inventory']:GetInventory(p.id, src) end
})
add('origen_inventory', {
    from = 'yours', needs = { 'GetInventory' },
    items = function(src) local inv = exports.origen_inventory:GetInventory(src) return type(inv) == 'table' and (inv.inventory or inv) or {} end
})
add('tgiann-inventory', { from = 'yours', needs = { 'GetPlayerItems' }, items = function(src) return exports['tgiann-inventory']:GetPlayerItems(src) end })
add('framework', { always = true, from = 'source', items = function(src) return Bridge.Items(src) end })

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
            out[#out + 1] = { name = name:upper(), label = Str(it.label or nice(name), 60), serial = serial, registered = type(meta.registered) == 'string' and Str(meta.registered, 80) or nil }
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
        return type(w) == 'table' and { label = w.label or w.model, owner = type(w.owner) == 'string' and w.owner or nil, status = w.status } or nil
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

function Weapons.Save(w)            -- { serial, label, identifier, name, status, note, by }
    MySQL.query.await([[INSERT INTO nzm_weapons (serial, label, identifier, name, status, note, author, created, updated) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)
        ON DUPLICATE KEY UPDATE label = VALUES(label), identifier = VALUES(identifier), name = VALUES(name), status = VALUES(status), note = VALUES(note), author = VALUES(author), updated = VALUES(updated)]],
        { w.serial, w.label, w.identifier, w.name, w.status, w.note, w.by, os.time(), os.time() })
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
                Weapons.Save({ serial = serial, label = nice(name), identifier = buyer.id, name = buyer.name, status = 'registered', by = 'Weapon shop' })
            end)
        end)
    end)
    if not ok then print('^3[nayzeee-mdt] ox_inventory did not take the sales hook: ' .. tostring(err) .. '^7') end
end
AddEventHandler('onResourceStart', function(res) if res == 'ox_inventory' then SetTimeout(3000, hook) end end)
CreateThread(function() Wait(3000) hook() end)
