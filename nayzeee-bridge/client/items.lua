-- What the player carries, and names and pictures of items (client)
-- For showing or hiding things only. The server has to check again before it takes an item.
local kept, keptAt = nil, 0      -- target options ask this many times a second, so the answer is kept for half a second
local function forget() kept = nil end
for _, name in ipairs({ 'esx:addInventoryItem', 'esx:removeInventoryItem', 'esx:playerLoaded', 'esx:onPlayerLogout', 'QBCore:Player:SetPlayerData', 'QBCore:Client:OnPlayerUnload' }) do
    RegisterNetEvent(name, forget)
end

local function carried(name)      -- { [item] = how many }
    local now = GetGameTimer()
    if kept and now - keptAt < 500 then return kept end
    local list
    if name == 'qs-inventory' or name == 'qs-inventory-pro' then list = exports[name]:getUserInventory()
    elseif name == 'codem-inventory' then list = exports['codem-inventory']:GetClientPlayerInventory()
    else list = Core.PlayerItems() end
    local out = {}
    for _, i in ipairs(Core.Items(list)) do out[i.name] = (out[i.name] or 0) + i.count end
    kept, keptAt = out, now
    return out
end

Core.Expose('GetItemCount', function(item)
    local name = Core.Pick('inventory')
    if type(item) ~= 'string' or Core.Alone and name == 'framework' then return 0 end
    local ok, n = Core.Try((name or 'framework') .. ' item count', function()
        if name == 'ox_inventory' then return exports.ox_inventory:Search('count', item) end
        if name == 'tgiann-inventory' then return exports['tgiann-inventory']:GetItemCount(item) end
        if name == 'origen_inventory' then return exports.origen_inventory:Search('count', item) end
        if name == 'core_inventory' then return exports.core_inventory:getItemCount(item) end
        return carried(name)[item] or 0
    end)
    return ok and math.floor(tonumber(n) or 0) or 0
end)
Core.Expose('HasItem', function(item, n) return API.GetItemCount(item) >= (tonumber(n) or 1) end)

-- ═══════════════════════════════════════════════════════════
--  NAMES AND PICTURES   complete with ox_inventory, QBCore and Qbox. On plain ESX the game knows no item list: nil.
-- ═══════════════════════════════════════════════════════════
local list, lower, listAt = nil, {}, 0
local function all()
    local now = GetGameTimer()
    if list and now - listAt < (next(list) and 600000 or 30000) then return list end
    local ox = Core.Pick('inventory') == 'ox_inventory'
    local ok, raw = Core.Try('item list', function() if ox then return exports.ox_inventory:Items() end return Core.SharedItems() end)
    local base = (GlobalState.nayzeee_bridge or {}).images
    list, lower, listAt = {}, {}, now
    for k, v in pairs(ok and type(raw) == 'table' and raw or {}) do
        local id = type(v) == 'table' and (type(v.name) == 'string' and v.name or type(k) == 'string' and k)
        if id then
            local file = type(v.client) == 'table' and v.client.image or v.image
            local stack = v.stack
            if stack == nil then stack = not v.unique end
            list[id] = { name = id, label = tostring(v.label or id), image = Core.Picture(base, type(file) == 'string' and file ~= '' and file or id), weight = tonumber(v.weight) or 0,
                stack = stack ~= false, weapon = v.weapon == true or v.type == 'weapon' or id:lower():sub(1, 7) == 'weapon_', description = type(v.description) == 'string' and v.description or nil }
            lower[id:lower()] = list[id]
        end
    end
    return list
end
AddEventHandler('onClientResourceStart', function() list = nil end)

local function info(item) return type(item) == 'string' and (all()[item] or lower[item:lower()]) or nil end
Core.Expose('GetItemList', all)
Core.Expose('GetItemInfo', info)
-- { resource, folder }, like { 'qb-inventory', 'html/images' }
Core.Expose('GetItemImageFolder', function() return Core.SplitFolder((GlobalState.nayzeee_bridge or {}).images) end)
Core.Expose('GetItemLabel', function(item) local i = info(item) return i and i.label or item end)
Core.Expose('GetItemImage', function(item) local i = info(item) return i and i.image or nil end)
