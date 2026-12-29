-- Runs the facility client against the real server code. lua5.4 tests/client_test.lua [file for the page data]
local T = dofile('tests/fake.lua')
local SHARED = { 'config/config.lua', 'config/locations.lua', 'config/ops.lua', 'shared/config.lua', 'shared/utils.lua', 'shared/catalog.lua', 'shared/ops.lua', 'shared/fit.lua', 'shared/cash.lua' }
for _, l in ipairs({ SHARED, { 'config/sv_config.lua', 'bridge/server.lua', 'server/db.lua', 'server/market.lua', 'server/batches.lua', 'server/stations.lua', 'server/pallet.lua', 'server/facility.lua', 'server/counter.lua', 'server/books.lua', 'server/police.lua', 'server/placement.lua', 'server/admin.lua',
    'server/ops/core.lua', 'server/ops/equip.lua', 'server/ops/wash.lua', 'server/ops/supply.lua', 'server/ops/team.lua', 'server/ops/work.lua', 'server/ops/security.lua', 'server/ops/admin.lua' } }) do for _, f in ipairs(l) do assert(loadfile(f))() end end
local n, bad = 0, 0
local function check(what, ok, extra) n = n + 1 if not ok then bad = bad + 1 print('FAIL  ' .. what .. (extra and '  → ' .. tostring(extra) or '')) end end

-- the game as the client sees it --------------------------------------------------------------------------------
local ents, nextEnt, nui, cb, events, cmds, threads, used, unknown, kvp = {}, 100, {}, {}, {}, {}, {}, {}, {}, {}
local E = {}
local function V(x, y, z) return vec3(x, y, z) end
local ME = 1
local function spawn(fn) local co = coroutine.create(fn) threads[#threads + 1] = { co = co, at = T.ms } end
local missing = {}
local streamed = {}
for f in io.popen('ls stream'):lines() do local m = f:match('^(.+)%.ydr$') if m then streamed[m] = true end end
local G = {
    CreateThread = spawn, Wait = function(ms) coroutine.yield(ms or 0) end, SetTimeout = function(ms, fn) threads[#threads + 1] = { co = coroutine.create(fn), at = T.ms + ms } end,
    PlayerPedId = function() return ME end, PlayerId = function() return 1 end, GetPlayerServerId = function() return 1 end, GetGameTimer = function() return T.ms end, GetNetworkTime = function() return T.ms end, GetCloudTimeAsInt = function() return T.time end, GetFrameTime = function() return 0.016 end,
    joaat = function(m) return m end, IsModelInCdimage = function(m) if type(m) == 'string' and m:find('^nzmw_') and not streamed[m] then missing[m] = true return false end return true end, HasModelLoaded = function() return true end, HasAnimDictLoaded = function() return true end, HasNamedPtfxAssetLoaded = function() return true end,
    GetModelDimensions = function(m) -- made up sizes with the origin somewhere else than the middle
        if m:find('note') then return V(-0.07, -0.03, 0.0), V(0.08, 0.035, 0.004) elseif m:find('anim_cash_pile') then return V(-0.08, -0.04, -0.01), V(0.08, 0.04, 0.03) elseif m:find('prop_cash_pile') then return V(-0.05, -0.09, -0.02), V(0.03, 0.08, 0.05) elseif m:find('bkr_prop_bkr_cashpile') then return V(-1.0, -1.0, 0.0), V(1.0, 1.0, 0.5) end
        return V(-0.2, -0.14, -0.05), V(0.2, 0.14, 0.12)
    end,
    CreateObjectNoOffset = function(m, x, y, z) nextEnt = nextEnt + 1 ents[nextEnt] = { model = m, x = x, y = y, z = z, h = 0, visible = true } return nextEnt end,
    DoesEntityExist = function(e) return ents[e] ~= nil end, DeleteEntity = function(e) ents[e] = nil end,
    SetEntityHeading = function(e, h) if ents[e] then ents[e].h = h end end, GetEntityHeading = function(e) return ents[e] and ents[e].h or 0.0 end, SetEntityVisible = function(e, v) if ents[e] then ents[e].visible = v end end,
    SetEntityCoordsNoOffset = function(e, x, y, z) if e == ME then T.players[1].pos = V(x, y, z) elseif ents[e] then ents[e].x, ents[e].y, ents[e].z = x, y, z else error('moved a deleted entity') end end,
    SetEntityCoords = function(e, x, y, z) if e == ME then T.players[1].pos = V(x, y, z) end end,
    SetEntityRotation = function(e, p, r, y) if not ents[e] then error('turned a deleted entity') end ents[e].rot = { p, r, y } end,
    GetEntityCoords = function(e) if e == ME then return T.players[1].pos end local o = ents[e] or { x = 0, y = 0, z = 0 } return V(o.x, o.y, o.z) end,
    GetOffsetFromEntityInWorldCoords = function(e, x, y, z) local o = assert(ents[e], 'offset of a deleted entity') local h = math.rad(o.h) return V(o.x + x * math.cos(h) - y * math.sin(h), o.y + x * math.sin(h) + y * math.cos(h), o.z + z) end,
    GetScreenCoordFromWorldCoord = function(x, y, z) assert(type(x) == 'number') return true, 0.5, 0.5 end, GetGameplayCamCoord = function() return V(0, 0, 0) end, GetGameplayCamRot = function() return V(0, 0, 0) end, GetAspectRatio = function() return 16 / 9 end,
    IsScreenFadedOut = function() return true end, HasCollisionLoadedAroundEntity = function() return true end, IsPauseMenuActive = function() return false end, IsEntityDead = function() return false end, IsDisabledControlJustPressed = function() return false end, IsDisabledControlPressed = function() return false end, IsControlJustPressed = function() return false end,
    SendNUIMessage = function(m) json.encode(m) nui[#nui + 1] = m end, RegisterNUICallback = function(k, fn) cb[k] = fn end, RegisterNetEvent = function(k, fn) if fn then events[k] = fn end end, AddEventHandler = function(k, fn) events[k] = fn end, TriggerEvent = function(k, ...) if events[k] then events[k](...) end end,
    RegisterCommand = function(k, fn) cmds[k] = fn end, GetResourceKvpString = function(k) return kvp[k] end, SetResourceKvp = function(k, v) kvp[k] = v end, DeleteResourceKvp = function(k) kvp[k] = nil end, AddBlipForCoord = function() return 5 end, CreateDui = function() return 7 end, GetDuiHandle = function() return 'h' end, SendDuiMessage = function(_, s) json.decode(s) end, CreateRuntimeTxd = function() return 8 end,
    CreateCamWithParams = function() return 9 end, GetInteriorAtCoords = function() return 0 end, StartParticleFxLoopedOnEntity = function() return 11 end, CreatePed = function() return 12 end, NetworkIsPlayerActive = function() return true end, GetPedBoneIndex = function() return 0 end, World3dToScreen2d = function() return false end,
    LocalPlayer = { state = {} }, Citizen = { Await = function(p) while not p.done do coroutine.yield(0) end return p.value end }, promise = { new = function() return { resolve = function(p, v) p.done, p.value = true, v end } end },
    lib = { callback = { await = function(name, _, ...) coroutine.yield(5) local fn = T.handlers['cb:' .. name] return fn and fn(1, ...) end }, requestModel = function() end, requestAnimDict = function() end, notify = function() end },
}
local zones = {}
local TG = { addBoxZone = function(_, z) zones[#zones + 1] = z return #zones end, addSphereZone = function(_, z) zones[#zones + 1] = z return #zones end, removeZone = function(_, i) zones[i] = nil end, addGlobalPlayer = function() end }
G.exports = setmetatable({ ['qb-core'] = exports['qb-core'], ox_target = TG, ox_inventory = { Search = function(_, how, i) return exports.ox_inventory:Search(1, how, i) end } }, { __call = function() end })
G.GetResourceState = function(r) return (r == 'qb-core' or r == 'ox_inventory' or r == 'ox_target') and 'started' or 'missing' end
setmetatable(E, { __index = function(_, k) if G[k] ~= nil then return G[k] end local std = _G[k] if ({ string = 1, table = 1, math = 1, os = 1, json = 1, pairs = 1, ipairs = 1, tostring = 1, tonumber = 1, type = 1, print = 1, pcall = 1, error = 1, next = 1, select = 1, setmetatable = 1, assert = 1, vec3 = 1, vec4 = 1, GetCurrentResourceName = 1, coroutine = 1 })[k] then return std end if type(k) == 'string' and k:match('^%u%l') and k:match('%u.*%u') then unknown[k] = true return function() end end end })
G.QBCorePlayer = nil
exports['qb-core'].GetCoreObject().Functions.GetPlayerData = function() return { citizenid = 'A1', job = { name = 'none', grade = { level = 0 } }, items = {} } end
for _, f in ipairs(SHARED) do assert(loadfile(f, 't', E))() end
for _, f in ipairs({ 'bridge/client.lua', 'client/nui.lua', 'client/util.lua', 'client/ops/core.lua', 'client/ops/money.lua', 'client/ops/world.lua', 'client/ops/ghost.lua', 'client/ops/laptop.lua', 'client/ops/table.lua', 'client/ops/count.lua', 'client/ops/repair.lua', 'client/ops/street.lua' }) do assert(loadfile(f, 't', E))() end

-- server events reach the client the way the network would deliver them
local old = TriggerClientEvent
function TriggerClientEvent(name, src, ...) old(name, src, ...) local a = { ... } if (src == 1 or src == -1) and events[name] then spawn(function() events[name](table.unpack(a)) end) end end
local function run(ms)
    local stop = T.ms + ms
    while T.ms < stop do
        for i = #threads, 1, -1 do
            local t = threads[i]
            if coroutine.status(t.co) == 'dead' then table.remove(threads, i)
            elseif t.at <= T.ms then local ok, w = coroutine.resume(t.co) if not ok then check('no error in a thread', false, w .. debug.traceback(t.co)) table.remove(threads, i) else t.at = T.ms + (w or 0) end end
        end
        T.ms = T.ms + 16
        T.time = 1700000000 + T.ms // 1000
    end
end
local function async(fn, ms) local out spawn(function() out = fn() end) run(ms or 3000) return out end
local function loc(what, d) d = d or {} d.what = what local r spawn(function() cb['ops:local'](d, function(x) r = x end) end) run(900) return r and r.data end
local function count(model) local k = 0 for _, e in pairs(ents) do if e.model == model then k = k + 1 end end return k end
local function last(action) for i = #nui, 1, -1 do if nui[i].action == action then return nui[i] end end end

-- a furnished facility ---------------------------------------------------------------------------------------------
Ops.start()
local f for _, x in pairs(Ops.list) do if x.shell == 'small' then f = x end end
T.player(1, { name = 'Ava', cid = 'A1', bank = 9e6, pos = V(f.entrance.x, f.entrance.y, f.entrance.z) })
f.owner, f.ownerName = 'A1', 'Ava Test'
f.wallet, f.laptop, f.fittings, f.stock = 500000, Fit.Desk('small', 4.4, 4.0, 0), { camera = 1 }, { parts = 5, standard = 2 }
local function eq(item, x, y, z, parent) local id = f.nextId f.nextId = id + 1 f.equip[id] = { id = id, item = item, n = id, name = Catalog.Items[item].label .. ' · ' .. id, serial = 'S' .. id, cond = 90, x = x, y = y, z = z or 0, h = 0, parent = parent, on = true, hist = { cycles = 3, money = 9000, faults = 0, wear = 4, swaps = {} } } return id end
local w1, w2 = eq('washer_mk1', -4, 2), nil w2 = eq('washer_mk1', -4, 2, 1.02, w1)
eq('washer_mk2', -2.8, 2) eq('washer_ind', -1, 2) eq('gen_100', -4.5, -2.5) eq('gen_240', -4.5, -1.3) eq('cooler_port', -3, -2.6) eq('cooler_ind', 0.5, -2.8) eq('storage_rack', 2.4, -3.6) local tab = eq('table_pack', 1.4, -1.2) eq('storage_cage', 4, -3.6) eq('storage_safe', 5.2, -3.4) eq('bench', 4.6, -1)
f.clean, f.dirty = 60000, { good = 90000, dyed = 4000, torn = 500 }

spawn(function() E.Site.Init() end) run(200)
check('door zone', next(zones) ~= nil and next(E.Site.doors) ~= nil)
async(function() E.Street.Enter(f.id) end, 6000)
check('inside', E.Site.inside and E.Site.inside.id == f.id and not E.Site.moving)
check('room and every machine drawn', count('nzmw_shell_small') == 1 and count('nzmw_washer_mk1') == 2 and count('nzmw_washer_ind') == 1 and count('nzmw_cooler_industrial_on') == 1 and count('nzmw_fan_rotor') == 2 and count('nzmw_laptop') == 1)
local function cashCount() local k = 0 for _, e in pairs(ents) do if tostring(e.model):find('cash') or tostring(e.model):find('money') then k = k + 1 end end return k end
check('storage shows native cash', count('bkr_prop_moneypack_01') > 0 and count('bkr_prop_bkr_cashpile_01') == 0, cashCount())
check('safe has a door and a lamp', count('nzmw_storage_safe_door') == 1 and count('nzmw_storage_safe_lamps_1') == 1)
check('counter has its moving parts', count('nzmw_counter_lid') == 1 and count('nzmw_counter_rollers') == 1 and count('nzmw_counter_guide') == 2)
for _, e in pairs(ents) do -- every stack rests on a shelf of something
    if e.model == 'bkr_prop_moneypack_01' then
        local held = false
        for _, sh in pairs({ Catalog.Shelves.storage_rack, Catalog.Shelves.storage_cage, Catalog.Shelves.storage_safe }) do for _, a in ipairs(sh) do for layer = 0, 4 do if math.abs(e.z - 0.05 - (E.Config.Ops.origin.z + a[5] + layer * 0.172)) < 0.001 then held = true end end end end
        check('stack stands on a shelf', held, e.z)
    end
end

local function stand(x, y) T.players[1].pos = E.Site.World(x, y, 1.0) end
-- washer ------------------------------------------------------------------------------------------------------------
stand(-4, 1.3)
async(function() E.Work.Washer(w1) end) check('washer page', last('ops').kind == 'washer' and E.Site.open == 'washer')
local washerPage = last('ops').data
check('start', Ops.call(1, 'washer:start', { id = w1, method = 'small', amount = 9000 }).ok) run(300)
check('drum turns with cash', count('nzmw_washer_mk1_drum') == 2 and count('prop_anim_cash_note') >= 4 and count('nzmw_washer_mk1_led_run') == 1, count('prop_anim_cash_note'))
local axis = E.Site.World(-4, 2 - 0.10, 0.58)
for _ = 1, 40 do run(90) for _, e in pairs(ents) do if e.model == 'prop_anim_cash_note' and ((e.x + 0.005 - axis.x) ^ 2 + (e.z - axis.z) ^ 2) ^ 0.5 > 0.225 then check('bill inside the drum', false, e.x - axis.x) end end end
E.Laptop.Close() run(200) check('closed', E.Site.open == nil)
f.equip[w1].batch.faultLeft = nil
T.ms = T.ms + 181000 run(20) Ops.step(f, 5) Ops.sync(f) run(400)
check('green light when done', count('nzmw_washer_mk1_led_done') == 1)
async(function() E.Work.Empty(w1) end, 5000) check('emptied', #f.tray == 1 and count('prop_anim_cash_note') == 0 and count('bkr_prop_money_wrapped_01') + count('prop_cash_pile_01') >= 1)

-- repair ----------------------------------------------------------------------------------------------------------------
for _, id in ipairs({ w1, 3, 4 }) do
    f.equip[id].cond = 30 Ops.sync(f) run(300)
    local e = f.equip[id]
    stand(e.x, e.y - 1.0)
    local before = 0 for _ in pairs(ents) do before = before + 1 end
    async(function() E.Repair.Start(id) end, 2500)
    check('repair opens for ' .. e.name, E.Repair.active == id and last('repair').data ~= nil)
    for i, s in ipairs(Catalog.Repair) do
        for _, p in ipairs({ 0.2, 0.6, 1.0 }) do loc('repair:move', { step = s.id, p = p }) end
        local r = loc('repair:step', { n = i })
        check(('step %d'):format(i), type(r) == 'table' and (i < 11 or r.done), json.encode(r or 'nil'))
    end
    check('repaired', e.cond >= 65 and not e.service, e.cond)
    E.Repair.Stop() run(700)
    local after = 0 for _ in pairs(ents) do after = after + 1 end
    check('no parts left behind', after == before, before .. ' → ' .. after)
end
-- walking away in the middle
f.equip[w1].cond = 30 stand(-4, 1.0) async(function() E.Repair.Start(w1) end, 2500) loc('repair:step', { n = 1 })
E.Repair.Stop() run(600) check('cancel frees the washer', not f.equip[w1].service and count('nzmw_screw') == 0 and count('nzmw_tool_driver') == 0)
-- a generator has no open back
stand(-4.5, -3.3) f.equip[5].cond = 40 async(function() E.Repair.Start(5) end, 20000) check('generator serviced', f.equip[5].cond > 70, f.equip[5].cond)

-- counting ------------------------------------------------------------------------------------------------------------------
stand(1.4, -2.0)
async(function() E.Work.Table(tab) end) check('table page', last('ops').kind == 'table')
local tablePage = last('ops').data
local before = 0 for _ in pairs(ents) do before = before + 1 end
f.tray[1].bad = 700
loc('count', { id = tab }) run(1500)
local cd = last('counter').data
check('counter opens', E.Work.active == 'count' and cd and cd.bundles == 2 and cd.points.lidUp and cd.points.b2 and cd.modes.sort)
check('keys', loc('count:keys', { mode = 'sort', batch = 25 }) == true)
check('start needs notes', loc('count:start', { mode = 'sort' }) == false)
local function step(s, n) for _, p in ipairs({ 0.3, 0.7, 1.0 }) do check('step ' .. s, loc('count:step', { s = s, p = p, n = n }) == true) end end
step('guides') step('fan') step('load', 1) step('load', 2)
local guide for _, e in pairs(ents) do if e.model == 'nzmw_counter_guide' then guide = math.max(guide or -1e9, e.x) end end
check('guides touch the bill', math.abs(guide - (E.Site.World(1.4, 0, 0).x + Catalog.Table.counter[1] + 0.085 + 0.006)) < 0.001, guide)
local plan = loc('count:start', { mode = 'sort', batch = 25 })
check('counting', type(plan) == 'table' and plan.rejected == 700 and plan.batch == 25 and plan.pieces == math.ceil(plan.amount / 100), json.encode(plan or 'nil'))
loc('count:tick', { p = 0.3, pcs = 30, total = 3000, rej = 2, state = 'COUNT' }) run(300)
loc('count:tick', { p = 0.3, pcs = 30, total = 3000, rej = 2, state = 'JAM' })
step('lidOpen') step('jam') step('lidShut')
loc('count:tick', { p = 0.6, pcs = 60, total = 6000, rej = 4, state = 'BATCH' }) step('pull') step('strap')
loc('count:tick', { p = 0.8, pcs = 80, total = 8000, rej = 5, state = 'COUNT', pulled = true })
run(plan.ms) loc('count:tick', { p = 1, pcs = 90, total = 9000, rej = 7, state = 'DONE', pulled = true }) step('reject')
local clean, dyed = f.clean, f.dirty.dyed
check('counted', loc('count:finish', { reject = 'screen' }) == true and f.clean > clean and f.dirty.dyed == dyed + 700) run(1500)
check('straight to the storage', last('ops').kind == 'storage' and E.Site.open == 'storage' and E.Work.active == nil)
local storePage = last('ops').data
E.Laptop.Close() run(300)
local after = 0 for _ in pairs(ents) do after = after + 1 end
check('no notes left behind', after <= before and count('prop_anim_cash_note') == 0 and count('nzmw_band_1') + count('nzmw_band_2') + count('nzmw_band_3') + count('nzmw_band_4') == 0, before .. ' → ' .. after)

-- laptop, camera, police -----------------------------------------------------------------------------------------------------
stand(4.4, 3.2)
async(function() E.Laptop.Open() end) check('laptop', last('ops').kind == 'laptop' and last('ops').data.seated)
for _, s in ipairs({ 'capacity', 'automation' }) do f.skills[s] = 2 end
Ops.call(1, 'recipe:save', { name = 'Night shift', method = 'small', split = 80 }) Ops.call(1, 'order:create', { lines = { parts = 2, cooler_port = 1 } }) Ops.call(1, 'contract:accept', { n = 1 })
run(300) local view = last('opsPush').data
check('camera on and off', loc('camera', { on = true }) == true and Ops.sessions[1].camera and loc('camera', { on = false }) == true and not Ops.sessions[1].camera)
E.Laptop.Close() run(300) check('session closed', not (Ops.sessions[1] or {}).open)
async(function() E.Site.Leave() end, 4000)
local left = 0 for _ in pairs(ents) do left = left + 1 end
check('nothing left after leaving', E.Site.inside == nil and left == 0, left .. ' objects')
check('no missing models', next(missing) == nil, next(missing))
for c in pairs(Config.Ops.commands) do check('command ' .. c, cmds[Config.Ops.commands[c]] ~= nil) end
if arg[1] then local h = io.open(arg[1], 'w') h:write(json.encode({ laptop = view, washer = washerPage, storage = storePage, table = tablePage, door = Ops.call(1, 'door', { id = f.id }).data, admin = nil })) h:close() end
print(('%d checks, %d failed'):format(n, bad))
os.exit(bad == 0 and 0 or 1)
