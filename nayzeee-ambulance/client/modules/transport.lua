--[[ Stretchers, beds and the hanging blood bag. The server side is server/modules/transport.lua. ]]

EMS.Stretcher, EMS.Beds = {}, {}
local St, Beds = EMS.Stretcher, EMS.Beds
local A, cfg = Config.Attach, Config.Stretcher
local HIGH, LOW = joaat(Config.Props.stretcher), joaat(Config.Props.stretcher_low)
local pushing = nil       -- { ent, net }

local function call(action, net, arg)
    local r = lib.callback.await('ems:str', false, action, net, arg)
    if type(r) ~= 'table' then r = { ok = false, err = 'err.request' } end
    if not r.ok then EMS.UI.Toast({ type = 'error', message = EMS.L(r.err, table.unpack(r.args or {})) }) end
    return r
end

local function control(e, ms)
    local stop = GetGameTimer() + (ms or 1200)
    while not NetworkHasControlOfEntity(e) and GetGameTimer() < stop do NetworkRequestControlOfEntity(e) Wait(20) end
    return NetworkHasControlOfEntity(e)
end

local function strOf(e) return DoesEntityExist(e) and Entity(e).state.str or nil end

-- every stretcher in scope; looked up at most twice a second however often it is asked
local cots, cotsAt = {}, -1000
local function all()
    if GetGameTimer() - cotsAt > 500 then
        cots, cotsAt = {}, GetGameTimer()
        for _, o in ipairs(GetGamePool('CObject')) do if strOf(o) then cots[#cots + 1] = o end end
    end
    return cots
end

local function nearest(pos, range, filter)
    local best, bestD
    for _, e in ipairs(all()) do
        if DoesEntityExist(e) and (not filter or filter(strOf(e) or {})) then
            local d = #(GetEntityCoords(e) - pos)
            if d < range and (not bestD or d < bestD) then best, bestD = e, d end
        end
    end
    return best
end

function St.Free(ped) return nearest(GetEntityCoords(ped), cfg.find, function(s) return not s.patient and not s.veh end) end

local function inVehicle(veh)
    local net = VehToNet(veh)
    return nearest(GetEntityCoords(veh), 8.0, function(s) return s.veh == net end)
end

local function defOf(veh)
    local m = GetEntityModel(veh)
    for name, d in pairs(A.vehicles) do if joaat(name) == m then return d end end
end

local function rearOf(veh)
    local mn = GetModelDimensions(GetEntityModel(veh))
    return GetOffsetFromEntityInWorldCoords(veh, 0.0, mn.y - 0.4, 0.0)
end

local function atRear(veh) return #(GetEntityCoords(PlayerPedId()).xy - rearOf(veh).xy) < cfg.reach end

local function ambulanceNear(pos)
    local best, bestD
    for _, v in ipairs(GetGamePool('CVehicle')) do
        if defOf(v) then
            local d = #(rearOf(v).xy - pos.xy)
            if d < cfg.reach + 0.8 and (not bestD or d < bestD) then best, bestD = v, d end
        end
    end
    return best
end

local function doors(veh, open)
    if not control(veh, 600) then return end
    for _, d in ipairs(defOf(veh).doors) do if open then SetVehicleDoorOpen(veh, d, false, false) else SetVehicleDoorShut(veh, d, false) end end
end

local function hold(e)
    local p = A.stretcherPush
    FreezeEntityPosition(e, false)
    AttachEntityToEntity(e, PlayerPedId(), 0, p.pos.x, p.pos.y, p.pos.z, p.rot.x, p.rot.y, p.rot.z, false, false, false, false, 2, true)
end

local function slide(e, veh, from, to)
    local t0 = GetGameTimer()
    while true do
        local t = math.min(1.0, (GetGameTimer() - t0) / cfg.slideMs)
        local k = t < 0.5 and 2 * t * t or 1 - (-2 * t + 2) ^ 2 / 2
        local p = from + (to - from) * k
        AttachEntityToEntity(e, veh, 0, p.x, p.y, p.z, 0.0, 0.0, defOf(veh).heading, false, false, false, false, 2, true)
        if t >= 1.0 then return end
        Wait(0)
    end
end

-- ── folding legs: inside an ambulance every client shows the folded model in place of the cot ────────────────

local folded = {}       -- [cot] = local folded model
AddStateBagChangeHandler('str', nil, function(name, _, value)
    CreateThread(function()
        local e = 0
        for _ = 1, 20 do
            e = GetEntityFromStateBagName(name)
            if e ~= 0 then break end
            Wait(100)
        end
        if e == 0 then return end
        local inside = type(value) == 'table' and value.veh ~= nil
        if inside and not folded[e] and GetEntityModel(e) == HIGH then
            folded[e] = EMS.Props.Spawn('stretcher_low', { attach = { entity = e, bone = 0, pos = vector3(0.0, 0.0, 0.0), rot = vector3(0.0, 0.0, 0.0) } }, { group = 'folded', collision = false })
            if folded[e] == 0 then folded[e] = nil return end
            SetEntityAlpha(e, 0, false)
            while folded[e] do          -- the cot can leave the scope or be deleted with the vehicle
                Wait(1500)
                if not DoesEntityExist(e) and folded[e] then EMS.Props.Delete(folded[e]) folded[e] = nil end
            end
        elseif not inside and folded[e] then
            EMS.Props.Delete(folded[e])
            folded[e] = nil
            ResetEntityAlpha(e)
        end
    end)
end)

-- ── pushing ─────────────────────────────────────────────────────────────────

local PUSH = { dict = 'anim@heists@box_carry@', clip = 'idle' }

local function letGo()
    local p = pushing
    pushing = nil
    if not p then return end
    ClearPedSecondaryTask(PlayerPedId())
    EMS.UI.Dock(nil)
    if DoesEntityExist(p.ent) and GetEntityAttachedTo(p.ent) == PlayerPedId() then
        DetachEntity(p.ent, true, false)
        local c = GetEntityCoords(p.ent)
        local ok, gz = GetGroundZFor_3dCoord(c.x, c.y, c.z + 0.8, false)
        SetEntityCoordsNoOffset(p.ent, c.x, c.y, ok and gz or c.z, false, false, false)
        SetEntityRotation(p.ent, 0.0, 0.0, GetEntityHeading(p.ent), 2, true)
        FreezeEntityPosition(p.ent, true)
    end
    lib.callback.await('ems:str', false, 'release', p.net)
end

local function load(veh)
    local p = pushing
    doors(veh, true)
    local r = call('load', p.net, VehToNet(veh))
    if not r.ok then return end
    pushing = nil
    ClearPedSecondaryTask(PlayerPedId())
    EMS.UI.Dock(nil)
    if r.stored then return doors(veh, false) end
    local d, mn = defOf(veh), GetModelDimensions(GetEntityModel(veh))
    slide(p.ent, veh, vector3(d.cot.x, mn.y - 1.1, d.cot.z), d.cot)
    Wait(300)
    doors(veh, false)
end

local function push(ent)
    pushing = { ent = ent, net = ObjToNet(ent) }
    local mine = pushing
    lib.requestAnimDict(PUSH.dict, 4000)
    hold(ent)
    CreateThread(function()
        local label, context, at = nil, nil, 0
        while pushing == mine do
            local ped = PlayerPedId()
            if not DoesEntityExist(ent) or EMS.Me().s ~= EMS.Const.HEALTHY or IsPedInAnyVehicle(ped, true) then letGo() break end
            if not IsEntityPlayingAnim(ped, PUSH.dict, PUSH.clip, 3) then TaskPlayAnim(ped, PUSH.dict, PUSH.clip, 4.0, -4.0, -1, 51, 0.0, false, false, false) end
            for _, c in ipairs({ 21, 22, 24, 25, 23, 37, 44, 140, 141, 142 }) do DisableControlAction(0, c, true) end
            local now = GetGameTimer()
            if now - at > 300 then
                at = now
                local s, pos = strOf(ent) or {}, GetEntityCoords(ent)
                local bed = s.patient and Beds.At(pos)
                local veh = not bed and ambulanceNear(pos)
                context = bed and { bed = bed } or veh and { veh = veh } or s.patient and { lower = true } or nil
                local text = bed and EMS.L('stretcher.to_bed', EMS.L('point.' .. bed.type)) or veh and EMS.L(s.patient and 'stretcher.load' or 'stretcher.store')
                    or s.patient and EMS.L('stretcher.lower') or ''
                if text ~= label then
                    label = text
                    local hints = { { keys = { 'G' }, label = EMS.L('stretcher.let_go') } }
                    if text ~= '' then table.insert(hints, 1, { keys = { 'E' }, label = text }) end
                    EMS.UI.Dock({ title = EMS.L('stretcher.title'), text = EMS.L(s.patient and 'stretcher.with_patient' or 'stretcher.empty'), hints = hints })
                end
            end
            if not IsNuiFocused() then
                if IsControlJustPressed(0, 47) then letGo() break end
                if IsControlJustPressed(0, 38) and context then
                    if context.veh then load(context.veh)
                    elseif context.bed then call('toBed', mine.net, context.bed.id)
                    elseif context.lower then call('lower', mine.net) end
                    at, label = 0, nil
                end
            end
            Wait(0)
        end
    end)
end

local function take(veh)
    local r = call('take', nil, VehToNet(veh))
    if not r.ok then return end
    doors(veh, true)
    Wait(500)
    local at = rearOf(veh)
    local e, net = EMS.Props.Spawn('stretcher', at, { network = true, group = 'stretcher', heading = GetEntityHeading(veh) })
    if e == 0 then return end
    net = net or ObjToNet(e)
    SetNetworkIdCanMigrate(net, true)
    local d, mn = defOf(veh), GetModelDimensions(GetEntityModel(veh))
    slide(e, veh, d.cot, vector3(d.cot.x, mn.y - 1.1, d.cot.z))
    DetachEntity(e, false, false)
    if not call('register', net, r.token).ok then EMS.Props.Delete(e) return end
    push(e)
    SetTimeout(1200, function() if DoesEntityExist(veh) then doors(veh, false) end end)
end

local function unload(veh, e)
    if not control(e) then return end
    doors(veh, true)
    Wait(400)
    if not call('unload', ObjToNet(e)).ok then return end
    local d, mn = defOf(veh), GetModelDimensions(GetEntityModel(veh))
    slide(e, veh, d.cot, vector3(d.cot.x, mn.y - 1.1, d.cot.z))
    DetachEntity(e, false, false)
    push(e)
    SetTimeout(1200, function() if DoesEntityExist(veh) then doors(veh, false) end end)
end

function St.Lift(ped, id)
    local e = St.Free(ped)
    if not e then return end
    EMS.Anim.Play(PlayerPedId(), 'anim@heists@narcotics@trash', 'pickup', { flag = 1 })
    if EMS.UI.Progress(EMS.L('stretcher.lift'), 1600) then call('lift', ObjToNet(e), id) end
    EMS.Anim.Stop(PlayerPedId())
end

local function up() return EMS.IsUp() and not pushing and not EMS.Treat.Active() and EMS.Can('transport') end

local names = {}
for name in pairs(A.vehicles) do names[#names + 1] = name end
Bridge.Target.Model(names, {
    { name = 'ems_str_take', label = EMS.L('stretcher.take'), icon = 'bed', distance = 4.0, order = 1,
        canInteract = function(v) return up() and atRear(v) and not inVehicle(v) end, onSelect = function(v) take(v) end },
    { name = 'ems_str_unload', label = EMS.L('stretcher.unload'), icon = 'bed', distance = 4.0, order = 2,
        canInteract = function(v) return up() and atRear(v) and inVehicle(v) ~= nil end, onSelect = function(v) unload(v, inVehicle(v)) end },
    { name = 'ems_bay_exam', label = EMS.L('exam.examine'), icon = 'heart', distance = 4.0, order = 3,
        canInteract = function(v) return EMS.IsUp() and EMS.Can('firstaid') and atRear(v) and St.PatientIn(v) ~= nil end, onSelect = function(v) EMS.Examine(St.PatientIn(v)) end },
})
Bridge.Target.Model({ HIGH, LOW, joaat(Config.PropFallbacks.stretcher) }, {
    { name = 'ems_str_push', label = EMS.L('stretcher.push'), icon = 'move', distance = 2.4, order = 1,
        canInteract = function(e) local s = strOf(e) return up() and s ~= nil and not s.veh and (not s.by or GetPlayerFromServerId(s.by) == -1) end,
        onSelect = function(e) if call('grab', ObjToNet(e)).ok and control(e) then push(e) end end },
})

function St.PatientIn(veh)
    local e = inVehicle(veh)
    local s = e and strOf(e)
    local ped = s and s.patient and EMS.PedOf(s.patient) or 0
    return ped ~= 0 and ped or nil
end

-- riding in the back: E examines the patient (a third eye does not work inside a vehicle)
lib.onCache('vehicle', function(veh)
    if not veh or not defOf(veh) then return end
    CreateThread(function()
        local shown = false
        while cache.vehicle == veh do
            local can = cache.seat and cache.seat >= 0 and EMS.IsUp() and EMS.Can('firstaid') and not IsNuiFocused() and not EMS.Treat.Active() and St.PatientIn(veh) ~= nil
            if can ~= shown then
                shown = can
                if can then EMS.UI.Prompt('bay', { key = 'E', label = EMS.L('exam.examine') }) else EMS.UI.HidePrompt('bay') end
            end
            if can and IsControlJustPressed(0, 38) then EMS.Examine(St.PatientIn(veh)) end
            Wait(can and 0 or 500)
        end
        EMS.UI.HidePrompt('bay')
    end)
end)

-- ── beds ────────────────────────────────────────────────────────────────────

local function taken(pt)
    for _, ped in ipairs(GetGamePool('CPed')) do
        local on = #(GetEntityCoords(ped) - pt.coords) < 3.0 and EMS.Bag(ped).on
        if type(on) == 'table' and on.point == pt.id then return true end
    end
    return false
end

function Beds.At(pos, range)
    local best, bestD
    for _, pt in pairs(EMS.Points.All()) do
        if Config.Points[pt.type].bed then
            local d = #(pt.coords - pos)
            if d < (range or 3.0) and (not bestD or d < bestD) and not taken(pt) then best, bestD = pt, d end
        end
    end
    return best
end

function Beds.Near(ped) return Beds.At(GetEntityCoords(ped), 3.5) end

function Beds.Lay(ped, id)
    local pt = Beds.Near(ped)
    if not pt then return end
    if EMS.UI.Progress(EMS.L('bed.lay'), 1800) then
        local r = lib.callback.await('ems:bed', false, 'lay', id, pt.id)
        if not r.ok then EMS.UI.Toast({ type = 'error', message = EMS.L(r.err) }) end
    end
end

for kind, def in pairs(Config.Points) do
    if def.bed then
        EMS.Points.On(kind, { options = function(pt)
            return { { name = 'ems_bed_' .. pt.id, label = EMS.L('bed.lie_down'), icon = 'bed', distance = 2.2,
                canInteract = function() return EMS.IsUp() and not pushing and not EMS.Treat.Active() and not taken(pt) end,
                onSelect = function()
                    local r = lib.callback.await('ems:bed', false, 'lay', nil, pt.id)
                    if not r.ok then EMS.UI.Toast({ type = 'error', message = EMS.L(r.err) }) end
                end } }
        end })
    end
end

-- ── the hanging bag: every client nearby builds the same pole and bag from the state bag `iv` ───────────────

local drips = {}        -- [ped] = { stand, bag, level, t, n, at }
local LEVELS = { 0, 25, 50, 75, 100 }

local function clear(ped)
    local d = drips[ped]
    if not d then return end
    drips[ped] = nil
    if d.stand then EMS.Props.Delete(d.stand) end
    if d.bag then EMS.Props.Delete(d.bag) end
end

local function stand(ped)
    local on = EMS.Bag(ped).on
    local e = type(on) == 'table' and on.net and NetworkDoesNetworkIdExist(on.net) and NetworkGetEntityFromNetworkId(on.net) or 0
    if e ~= 0 and on.kind == 'bay' then
        local veh = NetworkDoesNetworkIdExist(on.veh) and NetworkGetEntityFromNetworkId(on.veh) or 0
        if veh ~= 0 and defOf(veh) then return { attach = { entity = veh, bone = 0, pos = defOf(veh).stand, rot = vector3(0.0, 0.0, 0.0) } } end
    elseif e ~= 0 then
        return { attach = { entity = e, bone = 0, pos = vector3(0.46, -0.55, 0.0), rot = vector3(0.0, 0.0, 0.0) } }
    end
    local at = EMS.View.At(ped, 'chest', 0.35, 0.75, 0.0)
    local ok, gz = GetGroundZFor_3dCoord(at.x, at.y, at.z, false)
    return vector3(at.x, at.y, ok and gz or at.z - 0.9)
end

local function level(d) return 100 - 100 * math.min(1.0, (d.t + (GetGameTimer() - d.at) / 1000) / d.n) end

local dripping = false
local function dripLoop()
    if dripping then return end
    dripping = true
    CreateThread(function()
        while next(drips) do
            for ped, d in pairs(drips) do
                if not DoesEntityExist(ped) then clear(ped) else
                    local on = EMS.Bag(ped).on
                    local key = type(on) == 'table' and (on.kind .. tostring(on.net or on.point)) or 'none'
                    if d.key ~= key then
                        if d.stand then EMS.Props.Delete(d.stand) end
                        d.key, d.level = key, nil
                        d.stand = EMS.Props.Spawn('ivstand', stand(ped), { group = 'iv', collision = false })
                    end
                    local want = LEVELS[math.floor(level(d) / 25 + 0.5) + 1]
                    if d.level ~= want and d.stand and d.stand ~= 0 then
                        d.level = want
                        local old = d.bag
                        d.bag = EMS.Props.Spawn('bloodbag_' .. want, { attach = { entity = d.stand, bone = 0, pos = A.ivBag.pos, rot = A.ivBag.rot } }, { group = 'iv', collision = false })
                        if old then EMS.Props.Delete(old) end
                    end
                end
            end
            Wait(1000)
        end
        dripping = false
    end)
end

AddStateBagChangeHandler('iv', nil, function(name, _, value)
    CreateThread(function()
        local src = tonumber(name:match('^player:(%d+)$'))
        local pl = src and GetPlayerFromServerId(src) or -1
        local ped = pl ~= -1 and GetPlayerPed(pl) or not src and GetEntityFromStateBagName(name) or 0
        if ped == 0 then return end
        if type(value) ~= 'table' then return clear(ped) end
        local d = drips[ped] or {}
        d.t, d.n, d.at = value.t, value.n, GetGameTimer()
        drips[ped] = d
        dripLoop()
    end)
end)

AddEventHandler('onResourceStop', function(res)
    if res == EMS.Resource and pushing then ClearPedTasks(PlayerPedId()) end
end)
