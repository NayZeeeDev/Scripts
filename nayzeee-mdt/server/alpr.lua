-- Patrol plate reader. The car's screen is drawn on the client, but plates and speeds are read again here.
ALPR = {}
local flags = {}      -- [plate] = { at, reason }

function Speed(veh)
    local v = GetEntityVelocity(veh)
    return math.floor(#v * (Config.SpeedUnit == 'kmh' and 3.6 or 2.236936) + 0.5)
end

function ALPR.Forget(plate) if plate then flags[plate] = nil end end

local function flagOf(plate)
    local f = flags[plate]
    if f and os.time() - f.at < 60 then return f.reason end
    local reason = PlateFlag(plate)
    flags[plate] = { at = os.time(), reason = reason }
    return reason
end

CreateThread(function()
    while true do
        Wait(600000)
        local now = os.time()
        for k, f in pairs(flags) do if now - f.at > 60 then flags[k] = nil end end
    end
end)

Action('alpr:read', 'alpr.use', function(me, d)
    if not Config.ALPR.enabled or not me.onDuty then return Fail('The reader is off.') end
    local ped = GetPlayerPed(me.src)
    if GetVehiclePedIsIn(ped, false) == 0 then return Fail('Not in a vehicle.') end
    local ent = NetworkGetEntityFromNetworkId(Int(d.net))
    if not ent or ent == 0 or not DoesEntityExist(ent) or GetEntityType(ent) ~= 2 then return { skip = true } end
    local pos = GetEntityCoords(ent)
    if #(GetEntityCoords(ped) - pos) > Config.ALPR.range + 30.0 then return { skip = true } end
    local plate = Plate(GetVehicleNumberPlateText(ent))
    if plate == '' then return { skip = true } end
    local hit = flagOf(plate)
    local seen
    if not Cooldown(('alpr:%s:%s'):format(me.id, plate), Config.ALPR.relog) then
        local model, speed, street = ModelName(GetEntityModel(ent)), Speed(ent), Str(d.street, 80)
        seen = { plate = plate, model = model, speed = speed, street = street, hit = hit, source = d.side == 'rear' and 'alpr rear' or 'alpr front', officer = me.name, created = os.time() }
        MySQL.insert('INSERT INTO nzm_plates (plate, model, source, speed, street, x, y, hit, officer, created) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)',
            { plate, model, d.side == 'rear' and 'alpr rear' or 'alpr front', speed, street, pos.x, pos.y, hit, me.name, os.time() })
        if hit and not Cooldown('alprhit:' .. plate, 120) then
            Push('alpr:hit', { plate = plate, model = model, reason = hit, street = street, by = me.name, x = pos.x, y = pos.y }, { service = 'police', everyone = true })
            if Config.ALPR.makeCall then
                Dispatch.Create({
                    service = 'police', code = '10-29', title = 'ALPR hit, ' .. plate, message = ('%s. %s read by %s.'):format(hit, model, me.name), priority = 1,
                    x = pos.x, y = pos.y, z = pos.z, street = street, plate = plate, source = 'alpr', caller = me.name
                })
            end
        end
    end
    return { plate = plate, hit = hit, seen = seen }
end, { service = 'police', inGame = true })

Action('alpr:log', 'alpr.use', function(_, d)
    local q = Str(d.q, 12)
    local where, params = {}, {}
    if q ~= '' then where[#where + 1] = 'plate LIKE ?' params[1] = Bridge.Like(q) end
    if d.hits then where[#where + 1] = 'hit IS NOT NULL' end
    return MySQL.query.await('SELECT id, plate, model, source, speed, street, hit, officer, created FROM nzm_plates' .. (#where > 0 and ' WHERE ' .. table.concat(where, ' AND ') or '') .. ' ORDER BY id DESC LIMIT 80', params)
end, { service = 'police' })
