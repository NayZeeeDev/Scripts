--[[ Blood donation: chair sessions, cooldown in the database, pay and the blood bag. ]]

local cfg = Config.Donation
local sessions, offers = {}, {}      -- sessions[src] = { point, at }

local function no(err, ...) return { ok = false, err = err or 'err.request', args = { ... } } end

local function waitLeft(id)
    local row = MySQL.single.await('SELECT last_at FROM ems_donations WHERE identifier = ?', { id })
    return row and math.max(0, row.last_at + cfg.cooldown - os.time()) or 0
end

local function eligible(src, pointId)
    local pt = EMS.Points.Check(src, pointId, 'donation', 5.0)
    local p = EMS.Patients.OfSource(src)
    if not pt or not p then return nil, no('err.too_far') end
    if p.state ~= EMS.Const.HEALTHY then return nil, no('err.you_are_down') end
    if #p.injuries > 0 then return nil, no('donation.injured') end
    for s, v in pairs(sessions) do if v.point == pt.id and s ~= src then return nil, no('donation.taken') end end
    local left = waitLeft(Bridge.GetIdentifier(src))
    if left > 0 then return nil, no('donation.cooldown', math.ceil(left / 60)) end
    return pt
end

local function begin(src, pt)
    if sessions[src] then return no() end
    sessions[src] = { point = pt.id, at = GetGameTimer() }
    EMS.Patients.SetPlace(EMS.Patients.OfSource(src), { kind = 'point', type = 'donation', point = pt.id })
    TriggerClientEvent('ems:donation:scene', -1, pt.id, src, true)
    return { ok = true, volume = cfg.volume, seconds = cfg.seconds, bpm = cfg.bpm, pay = cfg.pay }
end

lib.callback.register('ems:donation:start', function(src, pointId)
    if cfg.needMedic then return no('donation.need_medic') end
    local pt, err = eligible(src, pointId)
    if not pt then return err end
    return begin(src, pt)
end)

-- needMedic: a medic asks the player next to the chair, the player accepts
lib.callback.register('ems:donation:offer', function(src, target, pointId)
    target = tonumber(target)
    if not EMS.IsMedic(src) or not target or not GetPlayerName(target) then return no('err.not_allowed') end
    local pt, err = eligible(target, pointId)
    if not pt then return err end
    offers[target] = { point = pt.id, by = src, at = os.time() }
    TriggerClientEvent('ems:donation:ask', target, pt.id, cfg.pay)
    return { ok = true }
end)

lib.callback.register('ems:donation:accept', function(src)
    local o = offers[src]
    offers[src] = nil
    if not o or os.time() - o.at > 30 then return no() end
    local pt, err = eligible(src, o.point)
    if not pt then return err end
    return begin(src, pt)
end)

local function stop(src)
    local s = sessions[src]
    if not s then return end
    sessions[src] = nil
    TriggerClientEvent('ems:donation:scene', -1, s.point, src, false)
    local p = EMS.Patients.OfSource(src)
    if p and p.on and p.on.type == 'donation' then EMS.Patients.SetPlace(p, nil) end
end

local function giveBag(src)
    local name = Config.Items.blood_bag
    if cfg.giveBag == 'donor' then return Bridge.Inv.AddItem(src, name, 1) end
    if cfg.giveBag ~= 'medic' then return end
    local at, best, bestD = GetEntityCoords(GetPlayerPed(src)), nil, 40.0
    for _, m in ipairs(EMS.Medics()) do
        local d = #(GetEntityCoords(GetPlayerPed(m)) - at)
        if m ~= src and d < bestD and Bridge.Inv.CanCarry(m, name, 1) then best, bestD = m, d end
    end
    if best and Bridge.Inv.AddItem(best, name, 1) then EMS.Notify(best, 'donation.bag_for_you', 'info') end
end

lib.callback.register('ems:donation:finish', function(src)
    local s = sessions[src]
    if not s then return no('err.session') end
    if GetGameTimer() - s.at < cfg.minSeconds * 1000 then stop(src) return no('err.too_fast') end
    if not EMS.Points.Check(src, s.point, 'donation', 5.0) then stop(src) return no('err.too_far') end
    local id = Bridge.GetIdentifier(src)
    if waitLeft(id) > 0 then stop(src) return no('err.request') end
    MySQL.query.await('INSERT INTO ems_donations (identifier, last_at, total_ml, count) VALUES (?, ?, ?, 1) ON DUPLICATE KEY UPDATE last_at = VALUES(last_at), total_ml = total_ml + VALUES(total_ml), count = count + 1',
        { id, os.time(), cfg.volume })
    stop(src)
    if cfg.pay > 0 then Bridge.AddMoney(src, cfg.account, cfg.pay, 'ems-donation') end
    for key, n in pairs(cfg.items) do Bridge.Inv.AddItem(src, Config.Items[key] or key, n) end
    giveBag(src)
    return { ok = true, pay = cfg.pay }
end)

RegisterNetEvent('ems:donation:stop', function() stop(source) end)
AddEventHandler('playerDropped', function() stop(source) offers[source] = nil end)
EMS.Bus.On('patient:state', function(p, _, new) if p.src and new ~= EMS.Const.HEALTHY then stop(p.src) end end)
