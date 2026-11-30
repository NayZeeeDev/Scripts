-- Electronics shop: shop.buy { shopId, item, amount }.

local SHOP_RANGE = 5.0

local busy = {}

local function shopCfg()
    return Config.Shop or {}
end

local function findShop(id)
    if type(id) ~= 'string' then return nil end
    for _, shop in ipairs(shopCfg().Shops or {}) do
        if type(shop) == 'table' and shop.id == id then return shop end
    end
    return nil
end

local function findEntry(shop, item)
    if type(item) ~= 'string' then return nil end
    for _, entry in ipairs(shop.items or {}) do
        if type(entry) == 'table' and entry.item == item then return entry end
    end
    return nil
end

local function playerPos(src)
    local ped = GetPlayerPed(src)
    if not ped or ped == 0 or not DoesEntityExist(ped) then return nil end
    return GetEntityCoords(ped)
end

local function formatMoney(n)
    local text = tostring(math.floor(tonumber(n) or 0))
    local grouped = text:reverse():gsub('(%d%d%d)', '%1,'):reverse()
    if grouped:sub(1, 1) == ',' then grouped = grouped:sub(2) end
    return ((Config.Economy and Config.Economy.CurrencySymbol) or '$') .. grouped
end

local function buy(src, params)
    local cfg = shopCfg()
    if not cfg.Enabled then return Handlers.Err('shop_closed') end
    local shop = findShop(params.shopId)
    if not shop then return Handlers.Err('shop_closed') end

    local pos = playerPos(src)
    local at = Utils.ToVec3(shop.coords)
    if not pos or not at or #(pos - at) > SHOP_RANGE then return Handlers.Err('too_far') end

    local item = params.item
    local entry = findEntry(shop, item)
    if not entry then return Handlers.Err('invalid_item') end

    local maxAmount = math.max(1, math.floor(tonumber(cfg.MaxAmount) or 1))
    local amount = Utils.PositiveInt(params.amount == nil and 1 or params.amount, maxAmount)
    if not amount then return Handlers.Err('invalid_amount') end

    local unit = math.max(0, math.floor(tonumber(entry.price) or 0))
    local total = unit * amount

    if not Bridge.CanCarry(src, item, amount) then return Handlers.Err('cant_carry') end

    local account = cfg.Account or 'bank'
    if total > 0 and not Bridge.RemoveMoney(src, account, total, 'pulse-shop') then
        return Handlers.Err('no_money')
    end

    if not Bridge.AddItem(src, item, amount) then
        if total > 0 and not Bridge.AddMoney(src, account, total, 'pulse-shop-refund') then
            Utils.Print('error', ('Could not refund %s to player %s after a failed shop delivery.'):format(total, src))
        end
        return Handlers.Err('cant_carry')
    end

    Bridge.Notify(src, L('bought', amount, Utils.ItemLabel(item), formatMoney(total)), 'success')
    DebugPrint('shop buy', src, shop.id, item, amount, total)
    return Handlers.Ok({ item = item, amount = amount, price = total })
end

CreateThread(function()
    while not (Handlers and Handlers.Register) do Wait(0) end

    Handlers.Register('shop.buy', function(src, params)
        params = type(params) == 'table' and params or {}
        if busy[src] then return Handlers.Err('busy') end
        busy[src] = true
        local ok, result = pcall(buy, src, params)
        busy[src] = nil
        if not ok then
            Utils.Print('error', ('Shop handler error: %s'):format(tostring(result)))
            return Handlers.Err('unknown')
        end
        return result
    end)
end)
