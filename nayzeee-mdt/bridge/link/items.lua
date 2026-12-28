-- Items (server): names, labels and pictures from the inventory script. Nothing is copied: the picture is loaded from the inventory's own folder.
Items = {}
local list, from, at = {}, nil, 0

local function pickInventory()      -- the picture folder and the item list of the inventory that runs
    local a = Kit.Get('inventory')
    if not a then return nil end
    local ok, base = Kit.Run(a, 'pictures')
    return a, ok and base or nil
end

function Items.Base()
    local set = Config.Integrations.itemImages
    if set == false then return nil end
    if type(set) == 'string' and set ~= 'auto' then return (set:gsub('/+$', '')) end
    local _, base = pickInventory()
    return base
end

-- [lower case name] = { name, label, image }, read again every ten minutes and when another inventory starts
function Items.All()
    local a = Kit.Get('inventory')
    local key = a and a.name or 'none'
    if key == from and os.time() - at < (next(list) and 600 or 30) then return list end
    from, at, list = key, os.time(), {}
    local ok, all = Kit.Run(a, 'list')
    for k, v in pairs(ok and type(all) == 'table' and all or {}) do
        if type(v) == 'table' then
            local name = type(v.name) == 'string' and v.name or type(k) == 'string' and k
            if name then list[name:lower()] = { name = name, label = Str(v.label or name, 60), image = type(v.image) == 'string' and v.image ~= '' and v.image or nil } end
        end
    end
    return list
end
function Items.Get(name) return type(name) == 'string' and Items.All()[name:lower()] or nil end

local function plain(s) return (tostring(s):lower():gsub('[^%w]', '')) end
function Items.IsWeapon(name) return type(name) == 'string' and name:lower():sub(1, 7) == 'weapon_' end
-- the weapon somebody typed by hand: "Combat Pistol" -> WEAPON_COMBATPISTOL
function Items.FindWeapon(label)
    local want = plain(label)
    if want == '' then return nil end
    for _, it in pairs(Items.All()) do
        if Items.IsWeapon(it.name) and (plain(it.label) == want or plain(it.name:sub(8)) == want) then return it.name end
    end
end

-- where the picture may be, best first. nil = keep the icon
function Items.Pics(name, first, last)
    if Config.Integrations.itemImages == false or type(name) ~= 'string' or name == '' then return nil end
    local out, base, it = {}, Items.Base(), Items.Get(name)
    local function add(file)
        if type(file) ~= 'string' or file == '' then return end
        if not file:match('^%w+://') then
            if not base then return end
            if not file:match('%.%w+$') then file = file .. '.png' end
            file = base .. '/' .. file
        end
        if (file:match('^nui://') or file:match('^https://')) and not Has(out, file) and #out < 3 then out[#out + 1] = file end
    end
    add(first)
    add(it and it.image)
    add((it and it.name or Items.IsWeapon(name) and name:upper() or name) .. '.png')
    if not it and Items.IsWeapon(name) then add(name:lower() .. '.png') end
    add(last)
    return #out > 0 and out or nil
end

-- item search in the evidence and firearm forms
Action('items:search', nil, function(_, d)
    local q, out = plain(Str(d.q, 40)), {}
    if #q < 2 then return out end
    for _, it in pairs(Items.All()) do
        if (not d.weapons or Items.IsWeapon(it.name)) and (plain(it.label):find(q, 1, true) or plain(it.name):find(q, 1, true)) then out[#out + 1] = it end
    end
    table.sort(out, function(a, b) return #a.label ~= #b.label and #a.label < #b.label or #a.label == #b.label and a.name < b.name end)
    for i, it in ipairs(out) do out[i] = i <= 12 and { name = it.name, label = it.label, pics = Items.Pics(it.name) } or nil end
    return out
end)

-- the browser MDT cannot read nui:// addresses, so it asks this server. Only picture files straight from the inventory's picture folder.
local TYPES, files, count = { png = 'image/png', webp = 'image/webp', jpg = 'image/jpeg', jpeg = 'image/jpeg' }, {}, 0
function Items.File(file)
    local ext = file:match('^[%w_%-]+%.(%a+)$')
    if not ext or not TYPES[ext:lower()] then return nil end
    local res, folder = (Items.Base() or ''):match('^nui://([^/]+)/(.+)$')
    if not res or folder:find('..', 1, true) or not Started(res) then return nil end
    local key = res .. '/' .. file
    if files[key] == nil then
        if count > 600 then files, count = {}, 0 end
        count = count + 1
        local ok, data = pcall(function()
            local f = io.open(('%s/%s/%s'):format(GetResourcePath(res), folder, file), 'rb')
            if not f then return nil end
            local all = f:read('a')
            f:close()
            return all
        end)
        files[key] = ok and data and #data < 2000000 and { body = data, kind = TYPES[ext:lower()] } or false
    end
    return files[key] or nil
end

function Items.Reset() from = nil end
AddEventHandler('onResourceStart', function() from = nil end)
