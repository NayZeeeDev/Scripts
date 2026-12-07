if not NAYZEEE_LOCK_OK then return end

--[[
    Outfit picker (CONTRACT §22). Saved outfits are read from whichever of these the server has:
      player_outfits (components, props)   illenium-appearance / fivem-appearance (QB + ESX)
      player_outfits (skin)                qb-clothing
      datastore_data name='property'       esx_property / esx_datastore "dressing"
    The chosen outfit is shown on the lobby ped and saved as pref `outfit`. On deploy it's merged into the
    character's skin, written back to the framework (so clothing scripts agree) and the pref is cleared.
]]

Outfits = {}
local T = NZ.T

local function cfg() return Config.Outfits or {} end
function Outfits.Enabled() return cfg().enabled ~= false end

local function hashOf(m)
    if m == nil or m == '' then return nil end
    local n = tonumber(m) or GetHashKey(tostring(m))
    return math.tointeger(n) and (math.tointeger(n) & 0xFFFFFFFF) or nil
end

local function push(map, id, o, max)
    local list = map[id]
    if not list then list = {} map[id] = list end
    if #list < max then list[#list + 1] = o end
end

-- map[charId] = { { id, label, kind = 'illenium'|'qb'|'esx', model, skin } }
function Outfits.For(ids)
    local map = {}
    if not Outfits.Enabled() or type(ids) ~= 'table' or #ids == 0 then return map end
    local max = math.max(1, tonumber(cfg().max) or 20)
    local marks = Bridge.Marks(#ids)

    if Bridge.TableExists('player_outfits', 'components') and Bridge.TableExists('player_outfits', 'citizenid') then
        local rows = MySQL.query.await(('SELECT id, citizenid, outfitname, model, props, components FROM `player_outfits` WHERE citizenid IN (%s) ORDER BY id'):format(marks), ids) or {}
        for i = 1, #rows do
            local r = rows[i]
            local comps, props = NZ.Decode(r.components), NZ.Decode(r.props)
            if type(comps) == 'table' or type(props) == 'table' then
                push(map, r.citizenid, { id = 'po:' .. r.id, label = r.outfitname, kind = 'illenium', model = r.model,
                    skin = { components = type(comps) == 'table' and comps or nil, props = type(props) == 'table' and props or nil } }, max)
            end
        end
    elseif Bridge.TableExists('player_outfits', 'skin') and Bridge.TableExists('player_outfits', 'citizenid') then
        local rows = MySQL.query.await(('SELECT id, citizenid, outfitname, model, skin FROM `player_outfits` WHERE citizenid IN (%s) ORDER BY id'):format(marks), ids) or {}
        for i = 1, #rows do
            local r = rows[i]
            local skin = NZ.Decode(r.skin)
            if type(skin) == 'table' then
                push(map, r.citizenid, { id = 'po:' .. r.id, label = r.outfitname, kind = 'qb', model = r.model, skin = skin }, max)
            end
        end
    end

    if Bridge.TableExists('datastore_data', 'owner') and Bridge.TableExists('datastore_data', 'data') then
        local rows = MySQL.query.await(("SELECT owner, data FROM `datastore_data` WHERE name = 'property' AND owner IN (%s)"):format(marks), ids) or {}
        for i = 1, #rows do
            local d = NZ.Decode(rows[i].data)
            for n, o in ipairs(type(d) == 'table' and type(d.dressing) == 'table' and d.dressing or {}) do
                if type(o) == 'table' and type(o.skin) == 'table' then
                    push(map, rows[i].owner, { id = 'ds:' .. n, label = o.label, kind = 'esx', skin = o.skin }, max)
                end
            end
        end
    end

    for _, list in pairs(map) do
        for n, o in ipairs(list) do
            o.label = (type(o.label) == 'string' and o.label ~= '') and o.label:sub(1, 48) or T('outfit_n', n)
        end
    end
    return map
end

-- Outfits a character can wear (an outfit saved on a different ped model is left out)
function Outfits.Usable(list, model)
    if type(list) ~= 'table' then return nil end
    local want = hashOf(model)
    local out = {}
    for _, o in ipairs(list) do
        local h = hashOf(o.model)
        if not h or not want or h == want then out[#out + 1] = o end
    end
    return #out > 0 and out or nil
end

function Outfits.Find(list, id)
    for _, o in ipairs(list or {}) do if o.id == id then return o end end
end

-- Write the merged skin back to the framework so the clothing resource loads it
function Outfits.Save(charId, skin)
    local data = json.encode(skin)
    if Bridge.TableExists('playerskins', 'citizenid') then
        local n = MySQL.update.await('UPDATE `playerskins` SET `skin` = ? WHERE `citizenid` = ? AND `active` = 1', { data, charId })
        if (n or 0) > 0 then return true end
    end
    if Bridge.TableExists('users', 'skin') and Bridge.TableExists('users', 'identifier') then
        local n = MySQL.update.await('UPDATE `users` SET `skin` = ? WHERE `identifier` = ?', { data, charId })
        if (n or 0) > 0 then return true end
    end
    return false
end

-- Deploy: wear the picked outfit. Returns the skin to dress the player with.
function Outfits.Commit(s, c)
    local id = c.prefs and c.prefs.outfit
    if not (Outfits.Enabled() and id) then return c.skin end
    local raw = s.raw and s.raw[c.id]
    local o = Outfits.Find(raw and raw.outfits, id)
    DB.Set(c.id, 'outfit', nil)
    c.prefs.outfit = nil
    if not o or type(c.skin) ~= 'table' then return c.skin end
    local merged = NZ.MergeOutfit(c.skin, o)
    local ok, saved = pcall(Outfits.Save, c.id, merged)
    if not ok then print(('^1[nzm] outfit save failed: %s^0'):format(saved)) end
    c.skin = merged
    if raw then raw.skin = merged end
    return merged
end
