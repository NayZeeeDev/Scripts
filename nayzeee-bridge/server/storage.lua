-- Stashes, searching somebody and what lies in a vehicle (server)
--   register(id, stash)   stash(src, id, stash)   player(src, target)      stash = { label, slots, weight }
local S = {}

local function legacy(src, kind, id, data) TriggerClientEvent('nayzeee-bridge:openLegacy', src, kind, id, data) return true end
local function size(s) return { maxweight = s.weight, slots = s.slots, label = s.label } end

S['ox_inventory'] = {
    register = function(id, s) exports.ox_inventory:RegisterStash(id, s.label, s.slots, s.weight) end,
    stash = function(src, id) exports.ox_inventory:forceOpenInventory(src, 'stash', id) return true end,
    player = function(src, target) exports.ox_inventory:forceOpenInventory(src, 'player', target) return true end
}
S['qb-inventory'] = {      -- 2.0 opens from the server, older ones from the player's game
    stash = function(src, id, s)
        if pcall(function() exports['qb-inventory']:OpenInventory(src, id, size(s)) end) then return true end
        return legacy(src, 'stash', id, size(s))
    end,
    player = function(src, target)
        if pcall(function() exports['qb-inventory']:OpenInventoryById(src, target) end) then return true end
        return legacy(src, 'otherplayer', target)
    end
}
S['ps-inventory'] = {
    stash = function(src, id, s)
        if pcall(function() exports['ps-inventory']:OpenInventory('stash', id, size(s), src) end) then return true end
        return legacy(src, 'stash', id, size(s))
    end,
    player = function(src, target) return legacy(src, 'otherplayer', target) end
}
for _, res in ipairs({ 'lj-inventory', 'qs-inventory', 'qs-inventory-pro', 'codem-inventory' }) do
    S[res] = {
        stash = function(src, id, s) return legacy(src, 'stash', id, size(s)) end,
        player = function(src, target) return legacy(src, 'otherplayer', target) end
    }
end
S['core_inventory'] = {
    stash = function(src, id, s) exports.core_inventory:openInventory(src, 'stash-' .. id, 'stash', s.label) return true end,
    player = function(src, target) exports.core_inventory:openOtherPlayerInventory(src, target) return true end
}
S['origen_inventory'] = {
    register = function(id, s) exports.origen_inventory:registerStash(id, { label = s.label, slots = s.slots, weight = s.weight }) end,
    stash = function(src, id) exports.origen_inventory:openInventory(src, 'stash', id) return true end,
    player = function(src, target) exports.origen_inventory:openInventory(src, 'otherplayer', target) return true end
}
S['tgiann-inventory'] = {
    stash = function(src, id, s) exports['tgiann-inventory']:OpenInventory(src, 'stash', id, size(s)) return true end,
    player = function(src, target) exports['tgiann-inventory']:OpenInventory(src, 'otherplayer', target) return true end
}
S['jaksam_inventory'] = {      -- opens in the player's own game only
    register = function(id, s) exports.jaksam_inventory:registerStash({ id = id, label = s.label, maxSlots = s.slots, maxWeight = s.weight }) end,
    stash = function(src, id) return legacy(src, 'jaksam', id) end,
    player = function(src, target) return legacy(src, 'jaksam', target) end
}

-- ═══════════════════════════════════════════════════════════
local stashes = {}

local function pick(action)
    local name, a = Core.Pick('inventory')
    -- your own adapter in custom/server.lua can have these functions too
    return name, S[name] and S[name][action] or a and a[action]
end

local function register(id, s)
    local name, fn = pick('register')
    if fn then Core.Try(name .. ' register stash', fn, id, s) end
end

-- weight in grams. Call it at the start of your script; calling it again changes the size.
Core.Expose('RegisterStash', function(id, label, slots, weight)
    if type(id) ~= 'string' or id == '' then return false end
    stashes[id] = { label = tostring(label or 'Stash'), slots = Core.Amount(slots) or 50, weight = Core.Amount(weight) or 100000 }
    register(id, stashes[id])
    return true
end)

-- false when there is no inventory script that has stashes (plain ESX).
-- Your script has to check first whether this player may open it: the bridge cannot know.
Core.Expose('OpenStash', function(src, id)
    src = Core.Src(src)
    if not src or type(id) ~= 'string' or id == '' then return false end
    if not stashes[id] then API.RegisterStash(id) end
    local name, fn = pick('stash')
    if not fn then return false end
    local ok, opened = Core.Try(name .. ' open stash', fn, src, id, stashes[id])
    return ok and opened ~= false
end)

-- Opens the pockets of target for src. Check the distance and the job before you call it.
Core.Expose('OpenPlayerInventory', function(src, target)
    src, target = Core.Src(src), Core.Src(target)
    if not src or not target or src == target or not API.IsLoaded(target) then return false end
    local name, fn = pick('player')
    if not fn then return false end
    local ok, opened = Core.Try(name .. ' search', fn, src, target)
    return ok and opened ~= false
end)

AddEventHandler('onResourceStart', function(res)      -- the inventory was restarted and forgot them
    if not S[res] or not next(stashes) then return end
    SetTimeout(2000, function() for id, s in pairs(stashes) do register(id, s) end end)
end)

-- ═══════════════════════════════════════════════════════════
--  VEHICLE CONTENTS   ox, qb, ps and lj. Open ones first, else as they were saved last.
-- ═══════════════════════════════════════════════════════════
local function dec(v)
    if type(v) == 'table' then return v end
    local ok, t = pcall(json.decode, v or '')
    return ok and type(t) == 'table' and t or {}
end
local function rows(sql, params) return MySQL.query.await(sql, params) or {} end

local V = {}
V['ox_inventory'] = function(plate, raw)
    local out = { trunk = nil, glovebox = nil }
    for kind, prefix in pairs({ trunk = 'trunk', glovebox = 'glove' }) do
        for _, p in ipairs(plate == raw and { plate } or { plate, raw }) do
            local ok, list = pcall(function() return exports.ox_inventory:GetInventoryItems(prefix .. p) end)
            if ok and type(list) == 'table' and next(list) then out[kind] = list break end
        end
    end
    if not out.trunk or not out.glovebox then
        local r = rows(('SELECT trunk, glovebox FROM %s WHERE TRIM(plate) = ? LIMIT 1'):format(Core.ESX and 'owned_vehicles' or 'player_vehicles'), { plate })[1]
        out.trunk, out.glovebox = out.trunk or r and dec(r.trunk), out.glovebox or r and dec(r.glovebox)
    end
    return out
end

local tables = {}
local function has(name)
    if tables[name] == nil then
        tables[name] = #rows('SELECT TABLE_NAME FROM information_schema.TABLES WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = ?', { name }) > 0
    end
    return tables[name]
end
local function qb(res)
    return function(plate)
        local out = {}
        for kind, old in pairs({ trunk = 'trunkitems', glovebox = 'gloveboxitems' }) do
            local id = kind .. '-' .. plate
            local ok, live = pcall(function() return exports[res]:GetInventory(id) end)
            if ok and type(live) == 'table' then out[kind] = live.items
            else
                local r = has('inventories') and rows('SELECT items FROM inventories WHERE identifier = ? LIMIT 1', { id })[1]
                    or has(old) and rows(('SELECT items FROM %s WHERE TRIM(plate) = ? LIMIT 1'):format(old), { plate })[1]
                out[kind] = r and dec(r.items) or nil
            end
        end
        return out
    end
end
for _, res in ipairs({ 'qb-inventory', 'ps-inventory', 'lj-inventory' }) do V[res] = qb(res) end

-- { trunk = { item, ... }, glovebox = { item, ... } }, items like GetItems. nil when this inventory cannot be asked.
Core.Expose('GetVehicleItems', function(plate)
    local name, a = Core.Pick('inventory')
    local fn = V[name] or a and a.vehicle
    if not fn or type(plate) ~= 'string' or Core.Trim(plate) == '' then return nil end
    local ok, out = Core.Try(name .. ' vehicle items', fn, Core.Trim(plate), plate)
    if not ok or type(out) ~= 'table' then return nil end
    return { trunk = Core.Items(out.trunk), glovebox = Core.Items(out.glovebox) }
end)
