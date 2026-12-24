-- Live config overrides (Boss Panel). A path like 'Fences.vonny.rates.narcotics' addresses a value inside Config.
-- The server owns them (database); clients get the same values through GlobalState.csOverrides.
CSO = {}
CSO.DELETED = '__cs_deleted__'      -- an override with this value removes the entry (an item taken out in the Boss Panel)

-- positions are saved as { x, y, z, w, vec = 4 } (JSON has no vec4) and turned back into a vec4 here
function CSO.hydrate(value)
    if type(value) == 'table' and value.vec == 4 then return vec4(value.x + 0.0, value.y + 0.0, value.z + 0.0, (value.w or 0) + 0.0) end
    return value
end

local function split(path)
    local out = {}
    for part in path:gmatch('[^%.]+') do out[#out + 1] = tonumber(part) or part end
    return out
end

function CSO.get(path)
    local node = Config
    for _, k in ipairs(split(path)) do
        if type(node) ~= 'table' then return nil end
        node = node[k]
    end
    return node
end

function CSO.set(path, value)
    local keys = split(path)
    local node = Config
    for i = 1, #keys - 1 do
        if type(node[keys[i]]) ~= 'table' then return false end
        node = node[keys[i]]
    end
    if value == CSO.DELETED then value = nil end
    value = CSO.hydrate(value)
    node[keys[#keys]] = value
    return true
end

-- clients: apply whatever the server has stored, now and whenever it changes
if not IsDuplicityVersion() then
    local applied = {}
    local function applyAll(list)
        list = list or {}
        local changed = {}
        for path, value in pairs(list) do
            if applied[path] == nil then applied[path] = { CSO.get(path) } end   -- remember the file default
            if CSO.get(path) ~= CSO.hydrate(value) then changed[#changed + 1] = path end
            CSO.set(path, value)
        end
        for path, orig in pairs(applied) do
            if list[path] == nil then
                if CSO.get(path) ~= orig[1] then changed[#changed + 1] = path end
                CSO.set(path, orig[1]); applied[path] = nil
            end
        end
        -- features that set themselves up once (peds, blips, target options) refresh on this
        if #changed > 0 then TriggerEvent('cs_drugselling:client:overridesChanged', changed) end
    end
    CreateThread(function() applyAll(GlobalState.csOverrides) end)
    AddStateBagChangeHandler('csOverrides', 'global', function(_, _, value) applyAll(value) end)
end
