-----------------------------------------------------------------
-- Admin helpers
--
-- /bagitems   prints an ox_inventory items.lua entry for every bag
--             that isn't registered yet, ready to paste. The bags that
--             ship with the script are already in install/ox_items.lua;
--             this is for bags a server adds itself.
-- /givebag    /givebag [id] [bag] [variant]
-----------------------------------------------------------------


local function entryFor(key)
    local bag = Config.Backpacks[key]
    local storage = Bags.storage(key)
    return ([[
['%s'] = {
    label = '%s',
    weight = %d,
    stack = false,
    close = true,
    description = '%d slots · %.1fkg',
    client = { image = '%s.png' },
    server = { export = '%s.use%s' },
},]]):format(key, (Bags.label(key):gsub("'", "\\'")), bag.category == 'pocketbook' and 500 or 1000,
        storage.slots, storage.weight / 1000, key, GetCurrentResourceName(), key)
end

lib.addCommand('bagitems', {
    help = 'Print ox_inventory item entries for bags that are missing (admin)',
    restricted = false,
}, function(src)
    if src ~= 0 and not Framework.isAdmin(src) then return end
    local missing, out = 0, {}
    for _, key in ipairs(Bags.keys()) do
        if not Bags.def(key).converted and not NZBridge.GetItemInfo(key) then -- clothing bags share one item (below)
            missing = missing + 1
            out[#out + 1] = entryFor(key)
        end
    end
    local cb = Config.ClothingBags
    if cb and cb.enabled and not NZBridge.GetItemInfo(Bags.ITEM) then
        missing = missing + 1
        out[#out + 1] = ("['%s'] = {\n    label = 'Backpack',\n    weight = 1000,\n    stack = false,\n    close = true,\n    description = 'A bag',\n    server = { export = '%s.use%s' },\n},"):format(
            Bags.ITEM, GetCurrentResourceName(), Bags.ITEM)
    end
    local lock = Config.Padlock
    if lock and lock.enabled then
        local extra = {
            { lock.item, 'Bag Padlock', 150, "server = { export = '%s.usePadlock' }," },
            { Config.NameTags and Config.NameTags.enabled and Config.NameTags.item, 'Bag Name Tag', 20, "server = { export = '%s.useNameTag' }," },
            { lock.lockpick and lock.lockpick.item, 'Lockpick', 100, nil },
            { lock.cutter and lock.cutter.item, 'Bolt Cutters', 2500, nil },
        }
        for _, e in ipairs(extra) do
            if e[1] and not NZBridge.GetItemInfo(e[1]) then
                missing = missing + 1
                out[#out + 1] = ("['%s'] = {\n    label = '%s',\n    weight = %d,\n    stack = true,\n    close = true,%s\n},"):format(
                    e[1], e[2], e[3], e[4] and ('\n    ' .. e[4]:format(GetCurrentResourceName())) or '')
            end
        end
    end

    local ob = Config.OutfitBag
    if ob and ob.enabled and not NZBridge.GetItemInfo(ob.item) then
        missing = missing + 1
        out[#out + 1] = ([[
['%s'] = {
    label = 'Outfit Bag',
    weight = 500,
    stack = false,
    close = true,
    description = 'Set it down or quick change',
    client = { image = 'outfit_bag.png', export = '%s.useOutfitBag' },
},]]):format(ob.item, GetCurrentResourceName())
    end
    if missing == 0 then
        Console.log('ok', 'every bag already has an ox_inventory item')
    else
        Console.log('warn', '%d bag(s) have no item yet. Paste into ox_inventory/data/items.lua:', missing)
        print(table.concat(out, '\n'))
    end
    if src ~= 0 then
        TriggerClientEvent('nayzeee-backpack:notify', src,
            missing == 0 and 'All bags have items.' or ('%d missing, printed to the server console.'):format(missing),
            missing == 0 and 'success' or 'inform')
    end
end)

lib.addCommand('givebag', {
    help = 'Give a backpack (admin)',
    params = {
        { name = 'target', type = 'playerId', help = 'Player id' },
        { name = 'bag', type = 'string', help = 'Bag key from Config.Backpacks' },
        { name = 'variant', type = 'number', help = 'Variant id', optional = true },
    },
    restricted = false,
}, function(src, args)
    if src ~= 0 and not Framework.isAdmin(src) then return end
    if not Config.Backpacks[args.bag] then
        if src ~= 0 then TriggerClientEvent('nayzeee-backpack:notify', src, 'Unknown bag.', 'error') end
        return
    end
    local ok
    if Bags.isJobBag(args.bag) then
        ok = IssueJobBag(args.target, args.bag, args.variant)
    else
        ok = exports[GetCurrentResourceName()]:GiveBag(args.target, args.bag, args.variant)
    end
    if src ~= 0 then
        TriggerClientEvent('nayzeee-backpack:notify', src, ok and 'Bag given.' or 'Could not give the bag.', ok and 'success' or 'error')
    end
end)

-- on start: does ox_inventory know every bag?
Console.wait('items')
CreateThread(function()
    Wait(3000)
    local missing = {}
    for _, key in ipairs(Bags.keys()) do
        if not Bags.def(key).converted and not NZBridge.GetItemInfo(key) then missing[#missing + 1] = key end
    end
    local cb = Config.ClothingBags
    if cb and cb.enabled and not NZBridge.GetItemInfo(Bags.ITEM) then missing[#missing + 1] = Bags.ITEM .. ' (clothing bags)' end
    if #missing == 0 then
        Console.check('items', 'ok', 'Items', 'every bag has its ox_inventory item')
    else
        Console.check('items', 'warn', 'Items', ('%d bag(s) have no ox_inventory item: paste install/ox_items.lua, or /bagitems'):format(#missing))
        Console.log('warn', 'no item yet: %s', table.concat(missing, ', '))
    end
    Console.done('items')
end)
