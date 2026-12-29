Bridge = {}

local function started(resource) return GetResourceState(resource) == 'started' end

local framework = Config.Framework
if framework == 'auto' then
    framework = started('qbx_core') and 'qbx' or started('es_extended') and 'esx' or started('qb-core') and 'qb' or 'standalone'
end
local inventory = Config.Inventory
if inventory == 'auto' then
    inventory = started('ox_inventory') and 'ox' or started('qb-inventory') and 'qb' or 'framework'
end
Bridge.framework, Bridge.inventory = framework, inventory

local isQb = framework == 'qb' or framework == 'qbx'
local esx, qb
if framework == 'esx' then esx = exports.es_extended:getSharedObject() end
if framework == 'qb' then qb = exports['qb-core']:GetCoreObject() end

local function player(src)
    if framework == 'esx' then return esx.GetPlayerFromId(src) end
    if framework == 'qb' then return qb.Functions.GetPlayer(src) end
    if framework == 'qbx' then return exports.qbx_core:GetPlayer(src) end
end

function Bridge.getIdentifier(src)
    if framework == 'standalone' then return GetPlayerIdentifierByType(src, 'license') end
    local p = player(src)
    if not p then return nil end
    return isQb and p.PlayerData.citizenid or p.identifier
end

function Bridge.getName(src)
    local p = player(src)
    if not p then return GetPlayerName(src) end
    if not isQb then return p.getName() end
    local info = p.PlayerData.charinfo
    return ('%s %s'):format(info.firstname, info.lastname)
end

-- ── money ───────────────────────────────────────────────────────

function Bridge.getMoney(src, account)
    local p = player(src)
    if not p then return 0 end
    if isQb then return p.PlayerData.money[account] or 0 end
    local found = p.getAccount(account)
    return found and found.money or 0
end

function Bridge.removeMoney(src, account, amount, reason)
    local p = player(src)
    if not p or Bridge.getMoney(src, account) < amount then return false end
    if isQb then return p.Functions.RemoveMoney(account, amount, reason) ~= false end
    p.removeAccountMoney(account, amount, reason)
    return true
end

function Bridge.addMoney(src, account, amount, reason)
    local p = player(src)
    if not p then return false end
    if isQb then return p.Functions.AddMoney(account, amount, reason) ~= false end
    p.addAccountMoney(account, amount, reason)
    return true
end

-- ── items ───────────────────────────────────────────────────────

function Bridge.hasItem(src, item)
    if inventory == 'ox' then return (exports.ox_inventory:Search(src, 'count', item) or 0) > 0 end
    if inventory == 'qb' then return exports['qb-inventory']:HasItem(src, item, 1) == true end
    local p = player(src)
    if not p then return framework == 'standalone' end
    if isQb then return p.Functions.GetItemByName(item) ~= nil end
    local found = p.getInventoryItem(item)
    return found ~= nil and found.count > 0
end

function Bridge.removeItem(src, item)
    if inventory == 'ox' then return exports.ox_inventory:RemoveItem(src, item, 1) == true end
    if not Bridge.hasItem(src, item) then return false end
    local p = player(src)
    if not p then return framework == 'standalone' end
    if isQb then return p.Functions.RemoveItem(item, 1) ~= false end
    p.removeInventoryItem(item, 1)
    return true
end

function Bridge.addItem(src, item)
    if inventory == 'ox' then return exports.ox_inventory:AddItem(src, item, 1) == true end
    local p = player(src)
    if not p then return framework == 'standalone' end
    if isQb then return p.Functions.AddItem(item, 1) ~= false end
    if p.canCarryItem and not p.canCarryItem(item, 1) then return false end
    p.addInventoryItem(item, 1)
    return true
end

function Bridge.registerUsable(item, handler)
    if framework == 'esx' then return esx.RegisterUsableItem(item, handler) end
    if framework == 'qb' then return qb.Functions.CreateUseableItem(item, handler) end
    if framework == 'qbx' then return exports.qbx_core:CreateUseableItem(item, handler) end
end
