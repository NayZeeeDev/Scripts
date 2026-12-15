-----------------------------------------------------------------
-- Builds the chain registry (see shared/chains.lua) and keeps
-- every client's copy current.
--
-- Studio edits are saved in data/overrides.json and win over the
-- converter output and config.lua. Keep that file when you update.
-----------------------------------------------------------------

Registry = { overrides = {}, owners = {}, stones = {} }   -- stones stay on the server too (only a tester tells)   -- owners stay on the server: [key] = { { license, name }, ... }

local RES = GetCurrentResourceName()
local FILE = 'data/overrides.json'

--- chainkit's tester data: up, toward the pendant, floor, middle, length and stone spots (or nil)
local function layOf(l)
    if type(l) ~= 'table' or tonumber(l.b) == nil then return nil end
    local function v(t)
        if type(t) ~= 'table' or not tonumber(t[1]) or not tonumber(t[2]) or not tonumber(t[3]) then return nil end
        return { x = tonumber(t[1]), y = tonumber(t[2]), z = tonumber(t[3]) }
    end
    local out = { n = v(l.n), d = v(l.d), c = v(l.c), b = tonumber(l.b), l = tonumber(l.l) or 0.0, s = {} }
    if not out.n or not out.d or not out.c then return nil end
    for _, p in ipairs(type(l.s) == 'table' and l.s or {}) do
        if #out.s >= 8 then break end
        out.s[#out.s + 1] = v(p)
    end
    return out
end

local function vec(t)
    if type(t) ~= 'table' then return nil end
    local x, y, z = tonumber(t.x or t[1]), tonumber(t.y or t[2]), tonumber(t.z or t[3])
    if not x or not y or not z then return nil end
    return { x = x, y = y, z = z }
end

local function fit(f)
    if type(f) ~= 'table' then return nil end
    local pos, rot = vec(f.pos), vec(f.rot)
    if not pos or not rot then return nil end
    return { bone = math.floor(tonumber(f.bone) or 39317), pos = pos, rot = rot }
end

function Registry.loadOverrides()
    local raw = LoadResourceFile(RES, FILE)
    local ok, data = pcall(json.decode, raw or '{}')
    Registry.overrides = (ok and type(data) == 'table') and data or {}
end

function Registry.saveOverrides()
    local ok = SaveResourceFile(RES, FILE, json.encode(Registry.overrides, { indent = true }), -1)
    if not ok then Console.log('error', 'could not write %s: studio changes are not saved (check the folder permissions)', FILE) end
    return ok
end

local function chainmap()
    if GetResourceState(Config.PropsResource) == 'missing' then return {} end
    local raw = LoadResourceFile(Config.PropsResource, 'chainmap.json')
    local ok, data = pcall(json.decode, raw or '{}')
    return ok and type(data) == 'table' and type(data.chains) == 'table' and data.chains or {}
end

function Registry.build()
    local list = {}

    for key, e in pairs(chainmap()) do
        if type(e) == 'table' and type(e.variants) == 'table' and #e.variants > 0 then
            local vars = {}
            for _, v in ipairs(e.variants) do
                if type(v.prop) == 'string' then vars[#vars + 1] = { letter = tostring(v.letter or 'a'), prop = v.prop } end
            end
            -- no usable texture: not a chain anyone can buy or wear
            list[key] = #vars > 0 and {
                key = key, label = e.label or key, origin = e.origin or 'drop',
                gender = e.gender, collection = e.collection, ['local'] = e['local'],
                centre = vec(e.centre), min = vec(e.min), max = vec(e.max),
                bone = tonumber(e.bone), -- the ped skeleton bone the clothing was skinned to (the automatic fit uses it)
                lay = layOf(e.lay),      -- how it lies on the tester pad and where its stones are (chainkit)
                variants = vars, fit = {},
            } or nil
        end
    end

    for key, c in pairs(Config.Chains or {}) do
        local vars = {}
        for i, v in ipairs(c.variants or {}) do
            if v.prop then vars[#vars + 1] = { letter = string.char(96 + i), prop = v.prop, label = v.label } end
        end
        if #vars > 0 then
            list[key] = {
                key = key, label = c.label or key, origin = 'config', variants = vars,
                fit = { worn = fit(c.worn), hold = fit(c.hold) }, price = tonumber(c.price or c.value),
            }
        end
    end

    for key, o in pairs(Registry.overrides) do
        local d = list[key]
        if d and type(o) == 'table' then
            if type(o.label) == 'string' and o.label ~= '' then d.label = o.label end
            if tonumber(o.value) then d.value = math.floor(tonumber(o.value)) end
            for mode, f in pairs(type(o.fit) == 'table' and o.fit or {}) do
                d.fit[mode] = fit(f) or d.fit[mode]
            end
            for _, v in ipairs(d.variants) do
                local l = type(o.vlabels) == 'table' and o.vlabels[v.letter]
                if type(l) == 'string' and l ~= '' then v.label = l end
            end
            if o.forSale ~= nil then d.forSale = o.forSale == true end
            if tonumber(o.price) then d.price = math.floor(tonumber(o.price)) end
            if o.craftable ~= nil then d.craftable = o.craftable == true end
        end
    end

    -- exclusive chains: the licenses stay here; clients only learn that a chain is exclusive and who it's made for (names)
    Registry.owners = {}
    Registry.stones = {}
    for key, d in pairs(list) do
        local so = Registry.overrides[key]
        if type(so) == 'table' and type(so.stones) == 'string' then Registry.stones[key] = so.stones end
        if d.forSale == nil then d.forSale = Config.Store.SellAll ~= false end
        if d.craftable == nil then d.craftable = true end
        local o = Registry.overrides[key]
        local owners = type(o) == 'table' and type(o.owners) == 'table' and o.owners or {}
        if #owners > 0 then
            Registry.owners[key] = owners
            d.exclusive = true
            local names = {}
            for _, w in ipairs(owners) do names[#names + 1] = w.name end
            d.madeFor = table.concat(names, ' & ')
        end
    end

    Chains.set(list)
    return list
end

function Registry.publish(target)
    TriggerLatentClientEvent('nzc:c:registry', target or -1, 200000, Chains.list)
end

function Registry.reload()
    Registry.build()
    Registry.publish()
    TriggerEvent('nzc:registryChanged')
end

RegisterNetEvent('nzc:s:registry', function()
    if Logs.throttle(source, 'registry', 5000) then return end
    Registry.publish(source)
end)

Registry.loadOverrides()
Registry.build()

AddEventHandler('onResourceStart', function(res)
    if res == Config.PropsResource then SetTimeout(500, Registry.reload) end
end)


--- May this player buy this chain? (exclusive chains: only their licenses)
function Registry.canBuy(src, key)
    local owners = Registry.owners[key]
    if not owners then return true end
    local lic = Bridge.GetLicense(src)
    for _, w in ipairs(owners) do
        if w.license == lic then return true end
    end
    return false
end
