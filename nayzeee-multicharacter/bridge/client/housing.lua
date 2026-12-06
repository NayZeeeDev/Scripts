if not NAYZEEE_LOCK_OK then return end

--[[
    Housing hooks (client). Edit freely - this file is not escrowed.
    Gets the player INSIDE their home after the ground-safe teleport to the door (contract §13 / §13.1).

      HousingBridge.Custom(house)   your own enter logic: return true when you handled entering
                                    (we still wait for the player to be moved inside)
      HousingBridge.Enter(house)    -> true once the player was moved inside, false otherwise

    house = { system, ref, extra, label, bed = vec4|nil, interior = vec4|nil } (from the server's nzm:spawn reply)
    Order: house.interior (direct teleport) > HousingBridge.Custom > Config.Housing.enter[house.system]:
        side 'client'       TriggerEvent(event, args...)
        side 'server'       TriggerServerEvent(event, args...)
        side 'export'       exports[resource][fn](args...)  (client export)
        side 'serverExport' TriggerServerEvent('nzm:server:enterHouse') - our server resolves the approved house
                            and calls the server export itself (no args from the client)
    args mini-language (config/housing.lua): 'ref' / 'extra' / 'label' = that field of the house,
    '=text' = the literal string "text", non-strings (true / false / numbers) = literally that,
    a table = a table built the same way (keys kept, values resolved).
]]

HousingBridge = {}

-- Your own housing script. Return true when you started entering (teleport / shell / event).
function HousingBridge.Custom(house)
    return false
end

-- ── args mini-language ───────────────────────────────────────────────────
local function resolve(arg, house)
    local t = type(arg)
    if t == 'string' then
        if arg:sub(1, 1) == '=' then return arg:sub(2) end
        return house[arg]                         -- 'ref' / 'extra' / 'label' (any other field name works too)
    elseif t == 'table' then
        local out = {}
        for k, v in pairs(arg) do out[k] = resolve(v, house) end
        return out
    end
    return arg                                    -- true / false / numbers: literally that
end

-- Positional args (nils kept in place: table.pack / unpack with n)
local function buildArgs(list, house)
    local out = { n = 0 }
    if type(list) ~= 'table' then return out end
    out.n = #list
    for i = 1, #list do out[i] = resolve(list[i], house) end
    return out
end

-- ── enter ────────────────────────────────────────────────────────────────
-- True once the player was moved inside: > 3 m from the door or a different interior
local function waitMoved(from, fromInterior)
    local deadline = GetGameTimer() + (Config.Housing.enterTimeout or 8000)
    while GetGameTimer() < deadline do
        Wait(100)
        local ped = PlayerPedId()
        if #(GetEntityCoords(ped) - from) > 3.0 or GetInteriorFromEntity(ped) ~= fromInterior then
            Wait(400)                              -- let the housing script finish placing the player / its shell
            return true
        end
    end
    return false
end

local function fire(def, house)
    local args = buildArgs(def.args, house)
    local side = def.side or 'client'
    if side == 'client' then
        TriggerEvent(def.event, table.unpack(args, 1, args.n))
    elseif side == 'server' then
        TriggerServerEvent(def.event, table.unpack(args, 1, args.n))
    elseif side == 'serverExport' then
        TriggerServerEvent('nzm:server:enterHouse')
    elseif side == 'export' then
        if not def.resource or not def.fn or GetResourceState(def.resource) ~= 'started' then return false end
        local ex = exports[def.resource]
        -- FiveM export proxies take a self argument first (same as exports.res:fn(...))
        ex[def.fn](ex, table.unpack(args, 1, args.n))
    else
        return false
    end
    return true
end

function HousingBridge.Enter(house)
    if type(house) ~= 'table' or (Config.Housing and Config.Housing.enabled == false) then return false end
    local ped = PlayerPedId()
    local from, fromInterior = GetEntityCoords(ped), GetInteriorFromEntity(ped)

    -- Server gave the exact inside position: teleport straight there
    local inside = house.interior
    if inside and inside.x then
        Spawn.Teleport(vec4(inside.x, inside.y, inside.z, inside.w or GetEntityHeading(ped)))
        return true
    end

    local okCustom, handled = pcall(HousingBridge.Custom, house)
    if not okCustom then print(('^1[nzm] HousingBridge.Custom failed: %s^0'):format(handled)) end
    if okCustom and handled then return waitMoved(from, fromInterior) end

    local system = house.system
    local systems = Config.Housing.systems
    if not system or (systems and systems[system] == false) then return false end
    local def = Config.Housing.enter and Config.Housing.enter[system]
    if not def then return false end

    local ok, res = pcall(fire, def, house)
    if not ok then
        print(('^1[nzm] housing enter (%s) failed: %s^0'):format(system, res))
        return false
    end
    if not res then return false end
    return waitMoved(from, fromInterior)
end
