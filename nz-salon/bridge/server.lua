-- Framework bridge. Four functions per framework; nothing else in the resource
-- knows which one is running.
Bridge = {}

local function running(name) local s = GetResourceState(name); return s == 'started' or s == 'starting' end

local kind = Config.Framework
if kind == 'auto' then
    kind = running('qbx_core') and 'qbx' or running('qb-core') and 'qb' or running('es_extended') and 'esx' or 'standalone'
end
Bridge.kind = kind

--- Put an item in a player's inventory. False if there is nowhere to put it or
--- the item does not exist, so the caller can give the money back.
function Bridge.giveItem(src, item)
    if running('ox_inventory') then
        return exports.ox_inventory:CanCarryItem(src, item, 1) and exports.ox_inventory:AddItem(src, item, 1) and true or false
    elseif kind == 'qb' or kind == 'qbx' then
        if running('qb-inventory') then return exports['qb-inventory']:AddItem(src, item, 1) == true end
    elseif kind == 'esx' then
        local p = exports.es_extended:getSharedObject().GetPlayerFromId(src)
        if p and p.canCarryItem(item, 1) then p.addInventoryItem(item, 1); return true end
    end
    return false
end

if kind == 'qbx' or kind == 'qb' then
    local QB = kind == 'qb' and exports['qb-core']:GetCoreObject() or nil
    local function player(src)
        if QB then return QB.Functions.GetPlayer(src) end
        return exports.qbx_core:GetPlayer(src)
    end
    function Bridge.identity(src)
        local p = player(src)
        if not p then return end
        local c = p.PlayerData.charinfo or {}
        return p.PlayerData.citizenid, ('%s %s'):format(c.firstname or '', c.lastname or '')
    end
    function Bridge.bank(src) local p = player(src); return p and p.PlayerData.money.bank or 0 end
    function Bridge.add(src, amount, reason)
        local p = player(src)
        return p ~= nil and p.Functions.AddMoney('bank', amount, reason) ~= false
    end
    function Bridge.remove(src, amount, reason)
        local p = player(src)
        if not p or (p.PlayerData.money.bank or 0) < amount then return false end
        return p.Functions.RemoveMoney('bank', amount, reason) == true
    end
elseif kind == 'esx' then
    local ESX = exports.es_extended:getSharedObject()
    function Bridge.identity(src)
        local p = ESX.GetPlayerFromId(src)
        if p then return p.identifier, p.getName() end
    end
    function Bridge.bank(src) local p = ESX.GetPlayerFromId(src); return p and p.getAccount('bank').money or 0 end
    function Bridge.add(src, amount, reason)
        local p = ESX.GetPlayerFromId(src)
        if not p then return false end
        p.addAccountMoney('bank', amount, reason)
        return true
    end
    function Bridge.remove(src, amount, reason)
        local p = ESX.GetPlayerFromId(src)
        if not p or p.getAccount('bank').money < amount then return false end
        p.removeAccountMoney('bank', amount, reason)
        return true
    end
else
    local function license(src) return GetPlayerIdentifierByType(src, 'license') end
    function Bridge.identity(src) local id = license(src); if id then return id, GetPlayerName(src) end end
    function Bridge.bank(src)
        local id = license(src)
        MySQL.insert.await('INSERT IGNORE INTO nz_salon_wallet (identifier) VALUES (?)', { id })
        return MySQL.scalar.await('SELECT bank FROM nz_salon_wallet WHERE identifier = ?', { id }) or 0
    end
    function Bridge.add(src, amount)
        local id = license(src)
        MySQL.insert.await('INSERT IGNORE INTO nz_salon_wallet (identifier) VALUES (?)', { id })
        return MySQL.update.await('UPDATE nz_salon_wallet SET bank = bank + ? WHERE identifier = ?', { amount, id }) > 0
    end
    function Bridge.remove(src, amount)
        return MySQL.update.await('UPDATE nz_salon_wallet SET bank = bank - ? WHERE identifier = ? AND bank >= ?',
            { amount, license(src), amount }) > 0
    end
end
