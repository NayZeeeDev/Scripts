-- Work in the field: map zones, plate trails, heat map, pursuits, traffic stops with a welfare check, impound.
Field = { zones = {}, pursuits = {}, stops = {} }
local zones, pursuits, stops = Field.zones, Field.pursuits, Field.stops
local nextId = 0
local function newId() nextId = nextId + 1 return nextId end

local function values(t) local out = {} for _, v in pairs(t) do out[#out + 1] = v end return out end
local function posOf(s) local p = GetEntityCoords(GetPlayerPed(s.src)) return p end
local function num(v) v = tonumber(v) if v and v == v and v > -20000 and v < 20000 then return math.floor(v * 10) / 10 end end

-- ═══════════════════════════════════════════════════════════
--  ZONES   drawn on the MDT map, shown on every unit's game map
-- ═══════════════════════════════════════════════════════════
local kinds = {}
for _, k in ipairs(Config.Zones.kinds) do kinds[k.id] = k end
local function zonesChanged() Push('zones', values(zones), { service = 'all', everyone = true }) end

Action('map:zones', 'dispatch.view', function() return values(zones) end)
Action('map:zone', 'map.draw', function(me, d)
    local k, x, y = kinds[d.kind], num(d.x), num(d.y)
    if not k or not x or not y then return Fail('Click the map where the zone goes.') end
    local n = 0
    for _ in pairs(zones) do n = n + 1 end
    if n >= 25 then return Fail('Remove an old zone first.') end
    if Cooldown('zone:' .. me.id, 1) then return Fail('Wait a moment.') end
    local id = newId()
    zones[id] = { id = id, kind = k.id, label = Str(d.label, 40) ~= '' and Str(d.label, 40) or k.label, tone = k.tone, colour = k.colour, x = x, y = y, r = Int(d.r or k.radius, 20, 1500), by = me.name, till = os.time() + Config.Zones.minutes * 60 }
    Log(me, 'Zone drawn', zones[id].label)
    zonesChanged()
    return { id = id }
end)
Action('map:unzone', 'map.draw', function(me, d)
    local z = zones[Int(d.id)]
    if not z then return Fail('That zone is gone.') end
    zones[z.id] = nil
    zonesChanged()
end)

-- where calls came from lately
Action('map:heat', 'dispatch.view', function(me, d)
    local out = {}
    for _, r in ipairs(MySQL.query.await('SELECT data FROM nzm_calls WHERE service IN (?, "all") AND created > ? ORDER BY id DESC LIMIT 600', { me.service, os.time() - Int(d.days or 7, 1, 30) * 86400 }) or {}) do
        local c = Decode(r.data)
        if c.x and c.y then out[#out + 1] = { c.x, c.y, c.priority == 1 and 2 or 1 } end
    end
    return out
end)

-- where plates were read, newest first
Action('map:trail', 'records.view', function(_, d)
    local plates = {}
    for _, p in ipairs(StrList(d.plates, 5, 12)) do plates[#plates + 1] = Plate(p) end
    if #plates == 0 then return {} end
    return MySQL.query.await('SELECT plate, x, y, street, source, created FROM nzm_plates WHERE plate IN (' .. Marks(plates) .. ') AND x IS NOT NULL ORDER BY created DESC, id DESC LIMIT 40', plates) or {}
end, { service = 'police' })

-- ═══════════════════════════════════════════════════════════
--  PURSUITS   the lead car draws the route, everyone sees it live
-- ═══════════════════════════════════════════════════════════
local U = Config.SpeedUnit == 'kmh' and 3.6 or 2.236936
local function publicPursuit(p, full)
    local c, trail = Dispatch.calls[p.call], p.trail
    if not full and #trail > 40 then trail = {} for i = #p.trail - 39, #p.trail do trail[#trail + 1] = p.trail[i] end end
    local units = {}
    for id, u in pairs(c and c.units or {}) do units[#units + 1] = { id = id, name = u.name, callsign = u.callsign } end
    return {
        id = p.id, plate = p.plate, model = p.model, reason = p.reason, call = p.call, lead = p.lead, leadName = p.leadName, speed = p.speed, top = p.top, unit = Config.SpeedUnit,
        distance = math.floor(p.distance), started = p.started, seconds = os.time() - p.started, x = p.x, y = p.y, street = p.street, units = units, trail = trail
    }
end
function Field.Pursuits(full) local out = {} for _, p in pairs(pursuits) do out[#out + 1] = publicPursuit(p, full) end return out end

local function finish(p, outcome, by, note)
    if pursuits[p.id] == nil then return end
    pursuits[p.id] = nil
    local secs, out = os.time() - p.started, publicPursuit(p, true)
    local names = {}
    for _, u in ipairs(out.units) do names[#names + 1] = u.name end
    out.outcome, out.officers = outcome, names
    out.log = MySQL.insert.await('INSERT INTO nzm_pursuits (plate, model, reason, outcome, note, lead_name, units, top_speed, distance, seconds, trail, started, ended) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)',
        { p.plate, p.model, p.reason, outcome, Str(note, 400), p.leadName, json.encode(names), p.top, math.floor(p.distance), secs, json.encode(p.trail), p.started, os.time() })
    Push('pursuit:end', { id = p.id, plate = p.plate, outcome = outcome, by = by }, { service = 'police', everyone = true })
    if Dispatch.calls[p.call] then Dispatch.Close(p.call, by) end
    return out
end

local running = false
local function follow()
    if running then return end
    running = true
    CreateThread(function()
        local n = 0
        while next(pursuits) do
            Wait(Config.Pursuit.refresh * 1000)
            n = n + 1
            for _, p in pairs(values(pursuits)) do
                local lead, c = StaffById(p.lead), Dispatch.calls[p.call]
                if not c then finish(p, 'Called off', 'Dispatch')
                else
                    if not lead or not lead.onDuty or not c.units[p.lead] then       -- the lead left: the next unit takes over
                        lead = nil
                        for id in pairs(c.units) do local s = StaffById(id) if s and s.onDuty then lead = s break end end
                        if lead then p.lead, p.leadName = lead.id, lead.name end
                    end
                    if not lead then finish(p, 'Lost', 'Dispatch')
                    else
                        local pos = posOf(lead)
                        local veh = GetVehiclePedIsIn(GetPlayerPed(lead.src), false)
                        local step = #(vector2(pos.x, pos.y) - vector2(p.x, p.y))
                        p.speed = veh ~= 0 and math.floor(#GetEntityVelocity(veh) * U + 0.5) or 0
                        p.top = math.max(p.top, p.speed)
                        if step > 12.0 then
                            if step < 1500 then p.distance = p.distance + step end
                            p.x, p.y = math.floor(pos.x), math.floor(pos.y)
                            p.trail[#p.trail + 1] = { p.x, p.y }
                            if #p.trail > 500 then local thin = {} for i = 1, #p.trail, 2 do thin[#thin + 1] = p.trail[i] end p.trail = thin end
                            c.x, c.y, c.z = pos.x, pos.y, pos.z
                        end
                        c.touched = os.time()
                        Push('pursuit', publicPursuit(p), { service = 'police', everyone = true })
                        if n % 6 == 0 then Dispatch.Changed(c) end
                    end
                end
            end
        end
        running = false
    end)
end

Action('pursuit:start', 'pursuit.start', function(me, d)
    if not me.onDuty then return Fail('Go on duty first.') end
    if GetVehiclePedIsIn(GetPlayerPed(me.src), false) == 0 then return Fail('Get into a vehicle first.') end
    for _, p in pairs(pursuits) do if p.lead == me.id then return Fail('You are already leading a pursuit.') end end
    if Cooldown('pursuit:' .. me.id, 5) then return Fail('Wait a moment.') end
    local plate = Plate(d.plate)
    local v = plate ~= '' and Bridge.VehicleByPlate(plate)
    local model = v and ModelName(v.model) or Str(d.model, 40)
    local pos, reason = posOf(me), Str(d.reason, 120) ~= '' and Str(d.reason, 120) or 'Failed to stop'
    local call = Dispatch.Create({
        service = 'police', code = '10-80', title = 'Pursuit' .. (plate ~= '' and ', ' .. plate or ''), message = reason .. (model ~= '' and '. ' .. model or ''), priority = 1,
        x = pos.x, y = pos.y, z = pos.z, street = d.street, plate = plate ~= '' and plate or nil, caller = me.name, source = 'pursuit'
    })
    if not call then return Fail('The pursuit could not be started.') end
    local id = newId()
    local p = { id = id, plate = plate, model = model, reason = reason, call = call, lead = me.id, leadName = me.name, speed = 0, top = 0, distance = 0, started = os.time(), x = math.floor(pos.x), y = math.floor(pos.y), trail = { { math.floor(pos.x), math.floor(pos.y) } } }
    pursuits[id] = p
    Dispatch.Attach(Dispatch.calls[call], me, 'enroute')
    Log(me, 'Pursuit started', plate ~= '' and plate or reason, plate)
    Push('pursuit', publicPursuit(p), { service = 'police', everyone = true })
    follow()
    return { id = id, call = call }
end, { service = 'police', inGame = true })

Action('pursuit:lead', 'pursuit.start', function(me, d)
    local p = pursuits[Int(d.id)]
    local c = p and Dispatch.calls[p.call]
    if not c then return Fail('That pursuit is over.') end
    if not c.units[me.id] then return Fail('Join the pursuit first.') end
    p.lead, p.leadName = me.id, me.name
    Push('pursuit', publicPursuit(p), { service = 'police', everyone = true })
end, { service = 'police' })

Action('pursuit:end', 'pursuit.start', function(me, d)
    local p = pursuits[Int(d.id)]
    if not p then return Fail('That pursuit is over.') end
    if p.lead ~= me.id and not Can(me, 'dispatch.close') then return Fail('The lead unit or a supervisor ends it.') end
    local out = finish(p, OneOf(d.outcome, Config.Pursuit.outcomes, Config.Pursuit.outcomes[1]), me.name, d.note)
    Log(me, 'Pursuit ended', ('%s, %s'):format(p.plate ~= '' and p.plate or p.reason, out.outcome), p.plate)
    return out
end, { service = 'police' })

Action('pursuit:list', 'dispatch.view', function()
    return MySQL.query.await('SELECT id, plate, model, reason, outcome, lead_name, top_speed, distance, seconds, started FROM nzm_pursuits ORDER BY id DESC LIMIT 40') or {}
end, { service = 'police' })
Action('pursuit:get', 'dispatch.view', function(_, d)
    local r = MySQL.single.await('SELECT * FROM nzm_pursuits WHERE id = ?', { Int(d.id) })
    if not r then return Fail('That pursuit does not exist.') end
    r.units, r.trail = Decode(r.units), Decode(r.trail)
    return r
end, { service = 'police' })

-- ═══════════════════════════════════════════════════════════
--  TRAFFIC STOPS   one per officer. No sign of life = backup is sent
-- ═══════════════════════════════════════════════════════════
local W = Config.Stops
function Field.StopOf(id) return stops[id] end

local watching = false
local function watch()
    if watching then return end
    watching = true
    CreateThread(function()
        while next(stops) do
            Wait(5000)
            local now = os.time()
            local ids = {}
            for id in pairs(stops) do ids[#ids + 1] = id end
            for _, id in ipairs(ids) do
                local s, me = stops[id], StaffById(id)
                if not s then -- finished while we waited
                elseif not me or not me.onDuty then
                    stops[id] = nil
                    MySQL.update('UPDATE nzm_stops SET ended = ?, outcome = ? WHERE id = ?', { now, 'Not finished', s.id })
                elseif W.welfareMinutes > 0 and not s.alarm then
                    if s.asked and now - s.asked >= W.answerSeconds then
                        s.alarm, s.asked = true, nil
                        local pos = posOf(me)
                        Dispatch.Create({
                            service = 'police', code = '10-78', title = ('No answer from %s'):format(Tag(me)), message = ('%s did not answer the welfare check on a traffic stop with %s.'):format(me.name, s.plate), priority = 1,
                            x = pos.x, y = pos.y, z = pos.z, street = s.street, plate = s.plate, caller = 'Dispatch', source = 'welfare'
                        })
                    elseif not s.asked and now - s.check >= W.welfareMinutes * 60 then
                        s.asked = now
                        TriggerClientEvent('nzm:welfare', me.src, W.answerSeconds)
                    end
                end
            end
        end
        watching = false
    end)
end

Action('stops:start', 'stops.use', function(me, d)
    if not me.onDuty then return Fail('Go on duty first.') end
    if stops[me.id] then return Fail('Finish your current stop first.') end
    local plate = Plate(d.plate)
    if plate == '' then return Fail('Enter the plate.') end
    if Cooldown('stop:' .. me.id, 3) then return Fail('Wait a moment.') end
    local pos, v, now = posOf(me), Bridge.VehicleByPlate(plate), os.time()
    local s = { plate = plate, model = v and ModelName(v.model) or 'Not registered', ownerId = v and v.ownerId, owner = v and v.ownerName, flag = PlateFlag(plate), reason = Str(d.reason, 80), street = Str(d.street, 80), started = now, check = now }
    s.id = MySQL.insert.await('INSERT INTO nzm_stops (plate, model, reason, street, x, y, officer, officer_id, identifier, name, started) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)',
        { plate, s.model, s.reason, s.street, pos.x, pos.y, me.name, me.id, s.ownerId, s.owner, now })
    stops[me.id] = s
    if not me.call then Actions['dispatch:status'].fn(me, { status = 'busy' }) end
    Log(me, 'Traffic stop', plate, plate)
    Push('stops', { officer = me.name, tag = Tag(me), plate = plate, x = pos.x, y = pos.y, id = s.id }, { service = 'police' })
    watch()
    return s
end, { service = 'police', inGame = true })

Action('stops:mine', 'stops.use', function(me) return stops[me.id] or false end, { service = 'police' })
Action('stops:ok', 'stops.use', function(me)
    local s = stops[me.id]
    if s then s.check, s.asked, s.alarm = os.time(), nil, nil end
end, { service = 'police' })
Action('stops:end', 'stops.use', function(me, d)
    local s = stops[me.id]
    if not s then return Fail('You are not on a stop.') end
    stops[me.id] = nil
    local outcome = OneOf(d.outcome, W.outcomes, W.outcomes[1])
    MySQL.update.await('UPDATE nzm_stops SET outcome = ?, note = ?, ended = ? WHERE id = ?', { outcome, Str(d.note, 400), os.time(), s.id })
    if me.status == 'busy' then Actions['dispatch:status'].fn(me, { status = me.call and 'onscene' or 'available' }) end
    Log(me, 'Stop finished', s.plate .. ', ' .. outcome, s.plate)
    Push('refresh', 'stops', { service = 'police' })
    return { plate = s.plate, outcome = outcome, ownerId = s.ownerId, owner = s.owner }
end, { service = 'police' })
Action('stops:list', 'stops.use', function(me, d)
    local where, p = 'ended IS NOT NULL', {}
    if d.mine then where = where .. ' AND officer_id = ?' p[1] = me.id end
    local q = Str(d.q, 40)
    if q ~= '' then where = where .. ' AND (plate LIKE ? OR name LIKE ? OR officer LIKE ?)' for _ = 1, 3 do p[#p + 1] = Bridge.Like(q) end end
    return MySQL.query.await('SELECT id, plate, model, reason, outcome, note, street, officer, name, started, ended FROM nzm_stops WHERE ' .. where .. ' ORDER BY id DESC LIMIT 60', p) or {}
end, { service = 'police' })

-- ═══════════════════════════════════════════════════════════
--  IMPOUND
-- ═══════════════════════════════════════════════════════════
local function hook(name, ...)
    local f = Config.Server[name]
    if type(f) == 'function' then local ok, err = pcall(f, ...) if not ok then print('^1[nayzeee-mdt] ' .. name .. ': ' .. tostring(err) .. '^7') end end
end
local ACTIVE = 'SELECT id FROM nzm_impounds WHERE plate = ? AND status = "held"'

Action('impound:create', 'impound.create', function(me, d)
    local plate = Plate(d.plate)
    if plate == '' then return Fail('Enter the plate.') end
    if MySQL.scalar.await(ACTIVE, { plate }) then return Fail(plate .. ' is already impounded.') end
    local v = Bridge.VehicleByPlate(plate)
    local fee, days = Int(d.fee, 0, Config.Impound.maxFee), Int(d.days, 0, Config.Impound.maxDays)
    local now, removed, model = os.time(), false, v and ModelName(v.model) or 'Not registered'
    local ent
    if me.src then
        local here = posOf(me)
        for _, e in ipairs(GetAllVehicles()) do
            if Plate(GetVehicleNumberPlateText(e)) == plate and #(GetEntityCoords(e) - here) < 25.0 then ent, model = e, ModelName(GetEntityModel(e)) break end
        end
    end
    local data = { plate = plate, owner = v and v.ownerId, reason = Str(d.reason, 160), fee = fee, holdUntil = days > 0 and now + days * 86400 or 0, lot = OneOf(d.lot, Config.Impound.lots, Config.Impound.lots[1]), officer = me.name }
    -- the garage script takes the car if there is one, otherwise the MDT only removes it
    local took, script = false, nil
    if v or ent then
        took, script = Garages.Impound({ plate = v and v.plate or plate, ent = ent, net = ent and NetworkGetNetworkIdFromEntity(ent) or nil, src = me.src, lot = data.lot, fee = fee, hours = days * 24, reason = data.reason, officer = me.name })
    end
    if ent and took ~= 'form' and Config.Impound.removeVehicle then
        if DoesEntityExist(ent) then DeleteEntity(ent) end
        removed = true
    end
    data.id = MySQL.insert.await('INSERT INTO nzm_impounds (plate, model, owner_id, owner, reason, lot, fee, hold_until, officer, officer_id, created, by_script) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)',
        { plate, model, v and v.ownerId, v and v.ownerName, data.reason, data.lot, fee, data.holdUntil, me.name, me.id, now, took and script or nil })
    data.script = took and script or nil
    TriggerEvent('nayzeee-mdt:impounded', data)
    hook('onImpound', data)
    Notice.Impound(data)
    Log(me, 'Vehicle impounded', plate, plate)
    Push('refresh', 'impound', { service = 'police' })
    return { id = data.id, removed = removed, form = took == 'form' or nil, script = data.script }
end, { service = 'police', inGame = true })

Action('impound:release', 'impound.release', function(me, d)
    local r = MySQL.single.await('SELECT * FROM nzm_impounds WHERE id = ?', { Int(d.id) })
    if not r or r.status ~= 'held' then return Fail('That vehicle is not held.') end
    if r.hold_until > os.time() and not me.boss and not d.early then return Fail('The hold is not over. Release it early if you have to.') end
    if MySQL.update.await('UPDATE nzm_impounds SET status = "released", released_by = ?, released = ? WHERE id = ? AND status = "held"', { me.name, os.time(), r.id }) == 0 then return Fail('Somebody just released it.') end
    local payment = 'none'
    if d.charge and r.fee > 0 and r.owner_id then payment = Services.Charge({ target = r.owner_id, officer = me.src, job = me.job, amount = r.fee, reason = 'Impound fee ' .. r.plate }) end
    local data = { id = r.id, plate = r.plate, owner = r.owner_id, lot = r.lot, officer = me.name, payment = payment }
    if r.by_script then data.returned = Garages.Release({ plate = r.plate, src = me.src, lot = r.lot }) end
    TriggerEvent('nayzeee-mdt:released', data)
    hook('onRelease', data)
    Notice.Release(data)
    Log(me, 'Vehicle released', r.plate, r.plate)
    Push('refresh', 'impound', { service = 'police' })
    return { payment = payment, returned = data.returned, script = r.by_script }
end, { service = 'police' })

Action('impound:list', 'records.view', function(_, d)
    local q, where, p = Str(d.q, 40), d.filter == 'released' and 'status = "released"' or 'status = "held"', {}
    if q ~= '' then where = where .. ' AND (plate LIKE ? OR owner LIKE ? OR model LIKE ?)' for _ = 1, 3 do p[#p + 1] = Bridge.Like(q) end end
    return MySQL.query.await('SELECT * FROM nzm_impounds WHERE ' .. where .. ' ORDER BY id DESC LIMIT 80', p) or {}
end, { service = 'police' })
exports('IsImpounded', function(plate) return DB.ready and MySQL.scalar.await(ACTIVE, { Plate(plate) }) ~= nil end)
exports('GetPursuits', function() return Field.Pursuits() end)

-- old zones go away by themselves
CreateThread(function()
    while true do
        Wait(20000)
        local now, gone = os.time(), false
        for id, z in pairs(zones) do if z.till < now then zones[id] = nil gone = true end end
        if gone then zonesChanged() end
    end
end)
