if not NAYZEEE_LOCK_OK then return end

--[[
    The character's own car in the lobby (CONTRACT §23). Owned vehicles are read from
      player_vehicles (citizenid, vehicle, hash, mods, plate)   QBCore / Qbox
      owned_vehicles  (owner, plate, vehicle = props, type)      ESX
    and can replace a theme's showcase car (theme vehicle with showcase = true). Pref `vehicle` = plate.
]]

Vehicles = {}

local function cfg() return Config.LobbyVehicle or {} end
function Vehicles.Enabled() return cfg().enabled ~= false end

local function push(map, id, v, max)
    local list = map[id]
    if not list then list = {} map[id] = list end
    if #list < max then list[#list + 1] = v end
end

local function trimPlate(p) return type(p) == 'string' and p:gsub('^%s+', ''):gsub('%s+$', '') or nil end

-- map[charId] = { { plate, model, props } }
function Vehicles.For(ids)
    local map = {}
    if not Vehicles.Enabled() or type(ids) ~= 'table' or #ids == 0 then return map end
    local max = math.max(1, tonumber(cfg().max) or 10)
    local marks = Bridge.Marks(#ids)

    if Bridge.TableExists('player_vehicles', 'citizenid') and Bridge.TableExists('player_vehicles', 'mods') then
        local rows = MySQL.query.await(('SELECT citizenid, vehicle, hash, mods, plate FROM `player_vehicles` WHERE citizenid IN (%s) ORDER BY id'):format(marks), ids) or {}
        for i = 1, #rows do
            local r = rows[i]
            local plate = trimPlate(r.plate)
            local props = NZ.Decode(r.mods)
            local model = tonumber(r.hash) or r.vehicle
            if plate and plate ~= '' and model then
                push(map, r.citizenid, { plate = plate, model = model, name = r.vehicle, props = type(props) == 'table' and props or {} }, max)
            end
        end
    elseif Bridge.TableExists('owned_vehicles', 'owner') and Bridge.TableExists('owned_vehicles', 'vehicle') then
        local typed = Bridge.TableExists('owned_vehicles', 'type')
        local sql = ('SELECT owner, plate, vehicle%s FROM `owned_vehicles` WHERE owner IN (%s)'):format(typed and ', type' or '', marks)
        local rows = MySQL.query.await(sql, ids) or {}
        for i = 1, #rows do
            local r = rows[i]
            local props = NZ.Decode(r.vehicle)
            local plate = trimPlate(r.plate)
            if type(props) == 'table' and props.model and plate and plate ~= '' and (not typed or r.type == nil or r.type == 'car') then
                push(map, r.owner, { plate = plate, model = props.model, props = props }, max)
            end
        end
    end
    return map
end

function Vehicles.Find(list, plate)
    for _, v in ipairs(list or {}) do if v.plate == plate then return v end end
end
