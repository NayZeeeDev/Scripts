--[[ Item pictures, taken from the running inventory.
     Each item gets a short list of links in order of trust: the picture its own definition names, then the usual
     file names. The page tries them one by one and falls back to an icon when none exists. ]]
Images = {}

local FOLDERS = {
    ox = 'nui://ox_inventory/web/images',
    qb = 'nui://qb-inventory/html/images',
    ps = 'nui://ps-inventory/html/images',
    qs = 'nui://qs-inventory/html/images',
    esx_addoninventory = 'nui://esx_inventoryhud/html/img/items',
}

local function safeCall(action)
    local ok, result = pcall(action)
    return ok and result or nil
end

-- Each returns a function(name) giving the picture an item definition asks for, or nil.
local DEFINITIONS = {
    ox = function()
        return function(name)
            local item = safeCall(function() return exports.ox_inventory:Items(name) end)
            return item and ((item.client and item.client.image) or item.image)
        end
    end,
    qb = function()
        local core = safeCall(function() return exports['qb-core']:GetCoreObject() end)
        local items = core and core.Shared and core.Shared.Items or {}
        return function(name) return items[name] and items[name].image end
    end,
    qs = function()
        local items = safeCall(function() return exports['qs-inventory']:GetItemList() end) or {}
        return function(name) return items[name] and items[name].image end
    end,
}
DEFINITIONS.ps = DEFINITIONS.qb

local function getFolder(inventory)
    if Config.itemImages ~= 'auto' then return (Config.itemImages:gsub('/+$', '')) end
    -- ox_inventory lets server owners move the folder with this convar
    if inventory == 'ox' then return (GetConvar('inventory:imagepath', FOLDERS.ox):gsub('/+$', '')) end
    return FOLDERS[inventory]
end

--- Accepts a file name, a full link, or the url(...) form some inventories store.
local function toLink(image, folder)
    if type(image) ~= 'string' or image == '' then return nil end
    local clean = image:match('^url%(["\']?(.-)["\']?%)$') or image
    if clean:find('^%a+://') or clean:find('^data:image/') then return clean end
    if not folder then return nil end
    return folder .. '/' .. clean:gsub('^/+', '')
end

function Images.resolve(names)
    local inventory = Config.detect('inventory')
    local folder = getFolder(inventory)
    local getDefined = DEFINITIONS[inventory] and DEFINITIONS[inventory]() or function() end
    local result = {}
    for _, name in ipairs(names) do
        if type(name) == 'string' and name:match('^[%w_%-%.]+$') then
            local links, seen = {}, {}
            local function add(image)
                local link = toLink(image, folder)
                if not link or seen[link] then return end
                seen[link] = true
                links[#links + 1] = link
            end
            add(getDefined(name))
            -- weapon files are uppercase in some inventories and lowercase in others
            for _, base in ipairs({ name, name:upper(), name:lower() }) do add(base .. '.png') end
            add(name .. '.webp')
            result[name] = links
        end
    end
    return result
end
