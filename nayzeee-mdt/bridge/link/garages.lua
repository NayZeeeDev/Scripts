-- Garages (server). The MDT keeps the record, the garage script keeps the car.
--   impound(d) -> true when it took the car, 'form' when the officer has to finish the garage script's own form
--   release(d) -> true     held(plate) -> true / false / nil when it cannot tell
-- d = { plate, ent, net, src, lot, fee, hours, reason, officer }
Garages = {}
local function add(name, a) Kit.Add('garage', name, a) end
local function lot(name, d)
    local map = Config.Integrations.lots and Config.Integrations.lots[name] or {}
    if d.lot and map[d.lot] ~= nil then return map[d.lot] end
    return map['*']
end

add('nayzeee-garages', {
    from = 'yours', needs = { 'ImpoundVehicle', 'GetVehicle', 'SetVehicleGarage', 'GetLocations' },
    impound = function(d)
        local ok, why = exports['nayzeee-garages']:ImpoundVehicle(d.plate, { locationId = lot('nayzeee-garages', d), reason = d.reason, fee = d.fee, hours = d.hours, retrievable = true, netId = d.net, byName = d.officer })
        if not ok then Debug('nayzeee-garages', why) end
        return ok == true
    end,
    release = function(d)
        local v = exports['nayzeee-garages']:GetVehicle(d.plate)
        if not v or v.state ~= 'impounded' then return false end
        if v.garageKey and exports['nayzeee-garages']:SetVehicleGarage(d.plate, v.garageKey) == true then return true end
        for _, g in ipairs(exports['nayzeee-garages']:GetLocations('garage') or {}) do         -- its old garage is gone: any public one
            if g.enabled and exports['nayzeee-garages']:SetVehicleGarage(d.plate, 'L' .. g.id) == true then return true end
        end
        return false
    end,
    held = function(plate)
        local v = exports['nayzeee-garages']:GetVehicle(plate)
        if v then return v.state == 'impounded' end
    end
})

add('qs-advancedgarages', {
    from = 'docs', needs = { 'impound' },
    impound = function(d) return exports['qs-advancedgarages']:impound(d.plate) ~= false end
})

add('vms_garagesv2', {
    from = 'docs', needs = { 'towVehicle' },
    impound = function(d)
        if not d.net then return false end          -- it needs the real car
        exports['vms_garagesv2']:towVehicle(d.net, d.plate, lot('vms_garagesv2', d) or 'ImpoundPolice', d.reason, d.fee, d.officer)
        return true
    end
})

-- JG only impounds through its own form (reason, fee and waiting time are asked there again)
add('jg-advancedgarages', {
    from = 'docs',
    impound = function(d)
        if not d.net or not d.src then return false end
        TriggerClientEvent('jg-advancedgarages:client:show-impound-form', d.src)
        return 'form'
    end
})

-- 0 = out, 1 = in the garage, 2 = in the impound
add('cd_garage', {
    from = 'docs',
    impound = function(d) TriggerEvent('cd_garage:SetGarageState', d.plate, 2) return true end,
    release = function(d) TriggerEvent('cd_garage:SetGarageState', d.plate, 1) return true end,
    held = function(plate)
        local ok, r = pcall(function() return exports.cd_garage:IsVehicleImpounded(plate) end)
        if not ok then ok, r = pcall(function() return exports.cd_garage:IsVehicleInImpound(plate) end) end
        if ok then return r == true end
    end
})

add('esx_garage', {
    from = 'source', needs = { 'impoundVehicle' },
    impound = function(d) return exports.esx_garage:impoundVehicle(d.plate, lot('esx_garage', d)) == true end,
    release = function(d) return (MySQL.update.await('UPDATE owned_vehicles SET stored = 1, pound = NULL, parking = NULL WHERE TRIM(plate) = ? AND pound IS NOT NULL', { d.plate }) or 0) > 0 end,
    held = function(plate)
        local r = MySQL.single.await('SELECT pound FROM owned_vehicles WHERE TRIM(plate) = ?', { plate })
        if r then return r.pound ~= nil and r.pound ~= '' end
    end
})

-- QBCore and Qbox keep it on the vehicle row: state 0 = out, 1 = stored, 2 = police impound
for _, res in ipairs({ 'qbx_garages', 'qb-garages' }) do
    add(res, {
        from = 'source',
        impound = function(d) return (MySQL.update.await('UPDATE player_vehicles SET state = 2, depotprice = ? WHERE TRIM(plate) = ?', { d.fee, d.plate }) or 0) > 0 end,
        -- a car that never saw a garage goes to the depot, free of charge
        release = function(d) return (MySQL.update.await("UPDATE player_vehicles SET state = IF(garage IS NULL OR garage = '', 0, 1), depotprice = 0 WHERE TRIM(plate) = ? AND state = 2", { d.plate }) or 0) > 0 end,
        held = function(plate)
            local r = MySQL.single.await('SELECT state FROM player_vehicles WHERE TRIM(plate) = ?', { plate })
            if r then return tonumber(r.state) == 2 end
        end
    })
end

-- ═══════════════════════════════════════════════════════════
local function custom(fn, d)
    local ok, done = pcall(Config.Integrations[fn] or function() end, d)
    if not ok then print(('^1[nayzeee-mdt] %s: %s^7'):format(fn, tostring(done))) end
    return ok and done == true
end

-- true | 'form' | false, name of the script
function Garages.Impound(d)
    if custom('customImpound', d) then return true, 'custom' end
    local a = Kit.Get('garage')
    local ok, done = Kit.Run(a, 'impound', d)
    return ok and done or false, a and a.name
end
function Garages.Release(d)
    if custom('customRelease', d) then return true end
    local ok, done = Kit.Run(Kit.Get('garage'), 'release', d)
    return ok and done == true
end

-- the owner paid at the garage script's own impound: close the MDT record too
CreateThread(function()
    while true do
        Wait(120000)
        local a = DB.ready and Kit.Get('garage')
        if a and a.held then
            for _, r in ipairs(MySQL.query.await('SELECT id, plate FROM nzm_impounds WHERE status = "held" AND by_script = ? AND created < ? ORDER BY id DESC LIMIT 60', { a.name, os.time() - 90 }) or {}) do
                local ok, held = Kit.Run(a, 'held', r.plate)
                if ok and held == false then
                    MySQL.update.await('UPDATE nzm_impounds SET status = "released", released_by = "the impound lot", released = ? WHERE id = ?', { os.time(), r.id })
                    TriggerEvent('nayzeee-mdt:released', { id = r.id, plate = r.plate, payment = 'lot' })
                    Push('refresh', 'impound', { service = 'police' })
                end
                Wait(50)
            end
        end
    end
end)
