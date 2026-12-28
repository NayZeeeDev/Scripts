--[[ End-to-end test: real client code talking to the real server code, with stubbed natives.
     lua5.4 tests/client.lua <resource dir> [ox|qb|none] ]]
local ROOT, MODE = arg[1] or '.', arg[2] or 'none'
package.path = ROOT .. '/tests/?.lua;' .. package.path
local PATHFILE = os.getenv('CRYPTOMINING_PATH')
os.getenv = function() return nil end
local S = require('stubs')
if MODE == 'ox' then S.res.ox_target = 'started' elseif MODE == 'qb' then S.res['qb-target'] = 'started' end
local pass, fail = 0, 0
local function ok(c, msg) if c then pass = pass + 1 else fail = fail + 1 S.print('  FAIL ' .. msg) end end

-- load order comes from the manifest, so a wrong order there fails here
local M = {}
do
    local e = setmetatable({}, { __index = function(_, k) return function(v) M[k] = v return function() end end end })
    assert(loadfile(ROOT .. '/fxmanifest.lua', 't', e))()
end
local function files(...) local o = {} for _, l in ipairs({ ... }) do for _, f in ipairs(l) do if f:sub(1, 1) ~= '@' then o[#o + 1] = f end end end return o end
for _, f in ipairs(files(M.shared_scripts, M.server_scripts)) do assert(loadfile(ROOT .. '/' .. f))() end
S.pump()
S.join(1, 'Otto', 900000, { admin = true })
local P = S.players[1]
P.pos = vector3(100, 200, 30)

-- ── client environment ──────────────────────────────────────────────────────
local C = { entities = {}, next = 10, keys = {}, nui = {}, nuicb = {}, handlers = {}, commands = {}, unknown = {}, frames = 0, zones = {}, kvp = {}, focus = false, loaded = {}, pedAttached = 0 }
local env = {}
env.LocalPlayer = { state = { isLoggedIn = MODE ~= 'qb' } } -- 'qb' run: a restart where only the framework knows that somebody is playing
local natives = setmetatable({}, { __index = function(_, k) return nil end })
local V = getmetatable(vector3(0, 0, 0))
V.__add = function(a, b) return vector3(a.x + b.x, a.y + b.y, a.z + b.z) end
local function ent(e) return assert(C.entities[e], 'native used on a deleted entity ' .. tostring(e)) end
local function basis(o, x, y, z) local r = math.rad(o.h or 0) return vector3(o.pos.x + x * math.cos(r) - y * math.sin(r), o.pos.y + x * math.sin(r) + y * math.cos(r), o.pos.z + z) end
local N = natives
function N.PlayerPedId() return 1 end
C.entities[1] = setmetatable({ h = 0 }, { __index = function(_, k) if k == 'pos' then return P.pos end end })
function N.GetEntityCoords(e) return e == 1 and P.pos or ent(e).pos end
function N.GetEntityHeading(e) return ent(e).h end
function N.SetEntityHeading(e, h) assert(type(h) == 'number') ent(e).h = h end
function N.SetEntityCoordsNoOffset(e, x, y, z) assert(z, 'coords') if e == 1 then P.pos = vector3(x, y, z) else ent(e).pos = vector3(x, y, z) end end
N.SetEntityCoords = N.SetEntityCoordsNoOffset
function N.CreateObjectNoOffset(m, x, y, z) if type(x) == 'table' then x, y, z = x.x, x.y, x.z end assert(C.loaded[m], 'model not loaded') C.next = C.next + 1 C.entities[C.next] = { pos = vector3(x, y, z), h = 0, model = m } return C.next end
function N.DoesEntityExist(e) return C.entities[e] ~= nil end
function N.DeleteEntity(e) assert(e ~= 1 and C.entities[e], 'delete of missing entity') C.entities[e] = nil end
function N.AttachEntityToEntity(e, to, bone, x, y, z, rx, ry, rz, a, b, c, d, v, fixed) ent(e) ent(to) for _, n in ipairs({ bone, x, y, z, rx, ry, rz, v }) do assert(type(n) == 'number', 'attach arguments') end assert(fixed ~= nil, 'attach needs 15 arguments') C.entities[e].to, C.entities[e].at, C.entities[e].rot = to, { x, y, z }, { rx, ry, rz } if C.path then C.path[#C.path + 1] = { C.entities[e].model, e, x, y, z, rx, ry, rz } end end
function N.GetOffsetFromEntityInWorldCoords(e, x, y, z) return basis(ent(e), x, y, z) end
function N.GetEntityModel(e) return e == 1 and 7 or ent(e).model end
function N.IsModelInCdimage() return true end
function N.HasModelLoaded(m) return C.loaded[m] == true end
function N.RequestModel(m) assert(type(m) == 'string' or type(m) == 'number') C.loaded[m] = true end
function N.SetModelAsNoLongerNeeded(m) C.loaded[m] = nil end
function N.joaat(s) return 'h_' .. s end
function N.HasAnimDictLoaded() return true end
function N.IsScreenFadedOut() return true end
function N.HasCollisionLoadedAroundEntity() return true end
function N.IsPauseMenuActive() return false end
function N.IsEntityDead() return false end
function N.NetworkIsPlayerActive() return true end
function N.PlayerId() return 0 end
function N.GetPedBoneIndex(_, b) assert(b == 57005 or b == 60309) return 5 end
function N.GetModelDimensions() return vector3(-.4, -.3, 0), vector3(.4, .3, 1) end
function N.GetAspectRatio() return 16 / 9 end
function N.HasNamedPtfxAssetLoaded() return true end
function N.StartParticleFxLoopedOnEntity(_, e) ent(e) return 77 end
function N.CreateDui(u) C.dui = u return 5 end
function N.CreateRuntimeTxd() return 6 end
function N.GetDuiHandle() return 'h' end
function N.StartExpensiveSynchronousShapeTestLosProbe(...) C.probes = (C.probes or 0) + 1 return 1 end
function N.GetShapeTestResult() if C.ground then return 2, 1, C.ground, vector3(0, 0, 1), 0 end if C.block then local e = C.block C.block = nil return 2, 1, 0, 0, e end return 2, 0, 0, 0, 0 end
function N.GetScreenCoordFromWorldCoord() return true, .5, .5 end
function N.IsControlJustPressed(_, k) return N.IsDisabledControlJustPressed(_, k) end
function N.NetworkDoesNetworkIdExist() return true end
function N.NetworkGetEntityFromNetworkId(i) return i end
function N.GetGameTimer() return S.ms end
function N.IsDisabledControlPressed(_, k) return C.keys[k] == 'hold' end
function N.IsDisabledControlJustPressed(_, k) if C.keys[k] == 'tap' then C.keys[k] = nil return true end return false end
function N.DrawMarker(...) assert(select('#', ...) == 24, 'marker arguments') C.markers = (C.markers or 0) + 1 end
function N.GetGameplayCamCoord() return C.cam.pos end
function N.GetGameplayCamRot() return C.cam.rot end
function N.CreateCamWithParams() return 99 end
function N.GetResourceKvpString(k) return C.kvp[k] end
function N.SetResourceKvp(k, v) C.kvp[k] = v end
function N.DeleteResourceKvp(k) C.kvp[k] = nil end
function N.GetResourceMetadata() return '1.0.0' end
function N.AddBlipForCoord() return 1 end
function N.SetNuiFocus(a) C.focus = a end
function N.SendNUIMessage(m) assert(type(m.action) == 'string') json.encode(m) C.nui[#C.nui + 1] = m end
function N.RegisterNUICallback(n, fn) C.nuicb[n] = fn end
function N.RegisterCommand(n, fn) C.commands[n] = fn end
function N.SetTimeout(ms, fn) CreateThread(function() Wait(ms) fn() end) end
for _, n in ipairs({ 'FreezeEntityPosition', 'SetEntityCollision', 'SetEntityVisible', 'SetEntityLocallyInvisible', 'SetEntityAlpha', 'ResetEntityAlpha', 'SetEntityDrawOutline', 'SetEntityDrawOutlineColor', 'DisableControlAction', 'TaskPlayAnim', 'StopAnimTask', 'TaskTurnPedToFaceEntity', 'ClearPedTasks', 'RequestAnimDict',
    'DoScreenFadeOut', 'DoScreenFadeIn', 'SetGameplayCamRelativeHeading', 'RequestCollisionAtCoord', 'RenderScriptCams', 'DestroyCam', 'PointCamAtCoord', 'SetCamActive', 'SetCamActiveWithInterp', 'PlaySoundFrontend', 'SetBlipSprite', 'SetBlipColour', 'SetBlipScale', 'SetBlipAsShortRange',
    'SetTimecycleModifier', 'SetTimecycleModifierStrength', 'ClearTimecycleModifier', 'SetRainLevel', 'SetEntityRotation', 'PlaceObjectOnGroundProperly', 'SetCamNearClip', 'TaskTurnPedToFaceCoord', 'RequestNamedPtfxAsset', 'UseParticleFxAsset', 'StartParticleFxNonLoopedAtCoord', 'StopParticleFxLooped',
    'CreateRuntimeTextureFromDuiHandle', 'AddReplaceTexture', 'RemoveReplaceTexture', 'DestroyDui', 'SetTextFont', 'SetTextScale', 'SetTextColour', 'SetTextCentre', 'SetTextOutline', 'BeginTextCommandDisplayText', 'EndTextCommandDisplayText', 'SetBlipRoute', 'BeginTextCommandSetBlipName', 'AddTextComponentSubstringPlayerName', 'EndTextCommandSetBlipName', 'RemoveBlip', 'RegisterKeyMapping' }) do N[n] = function() end end
function N.DrawPoly(...) assert(select('#', ...) == 13) C.lines = (C.lines or 0) + 1 end
function N.DrawLine(...) assert(select('#', ...) == 10) C.lines = (C.lines or 0) + 1 end
function N.Wait(ms) if (ms or 0) == 0 then C.frames = C.frames + 1 coroutine.yield(16) else coroutine.yield(ms) end end
N.Citizen = { Await = function(p) while not p.done do coroutine.yield(16) end return p.value end }
N.promise = { new = function() return { resolve = function(self, v) self.done, self.value = true, v end } end }
local function on(n, fn) if fn then C.handlers[n] = C.handlers[n] or {} table.insert(C.handlers[n], fn) end end
N.RegisterNetEvent, N.AddEventHandler = on, on
function N.TriggerEvent(n, ...) for _, fn in ipairs(C.handlers[n] or {}) do fn(...) end end
function N.TriggerServerEvent(n, ...) local a = table.pack(...) CreateThread(function() Wait(30) _G.source = 1 for _, fn in ipairs(S.net[n] or {}) do fn(table.unpack(a, 1, a.n)) end end) end
-- json round trip: only what survives the network reaches the other side
local function net(v) return type(v) == 'table' and json.decode(json.encode(v)) or v end
local realTCE = TriggerClientEvent
function TriggerClientEvent(n, src, ...) realTCE(n, src, ...) if src == 1 or src == -1 then local a = table.pack(...) for i = 1, a.n do a[i] = net(a[i]) end CreateThread(function() Wait(20) for _, fn in ipairs(C.handlers[n] or {}) do fn(table.unpack(a, 1, a.n)) end end) end end
local texports = { ['qb-core'] = { GetCoreObject = function() return { Functions = { GetPlayerData = function() return { citizenid = 'CID1' } end } } end }, ox_target = { addBoxZone = function(_, z) assert(z.coords and z.size and z.options) C.next = C.next + 1 C.zones[C.next] = z.options return C.next end, removeZone = function(_, id) assert(C.zones[id], 'zone') C.zones[id] = nil end },
    ['qb-target'] = { AddBoxZone = function(_, name, c, l, w, o, t) assert(c.x and l and w and o.minZ and t.options) for _, x in ipairs(t.options) do x.onSelect = x.action end C.zones[name] = t.options end, RemoveZone = function(_, n) assert(C.zones[n], 'zone') C.zones[n] = nil end } }
N.exports = setmetatable({}, { __index = function(_, k) return texports[k] end, __call = function() end })
setmetatable(env, { __index = function(_, k)
    if natives[k] ~= nil then return natives[k] end
    local shared = ({ string = 1, table = 1, math = 1, os = 1, ipairs = 1, pairs = 1, type = 1, tostring = 1, tonumber = 1, select = 1, next = 1, pcall = 1, error = 1, assert = 1, print = 1, json = 1, vector3 = 1, setmetatable = 1, getmetatable = 1, CreateThread = 1, GetResourceState = 1, GetCurrentResourceName = 1, coroutine = 1 })[k]
    if shared then return _G[k] end
    if type(k) == 'string' and k:match('^%u%l+%u') then error('native without a stub: ' .. k) end
end })
for _, f in ipairs(files(M.shared_scripts, M.client_scripts)) do assert(loadfile(ROOT .. '/' .. f, 't', env))() end

C.cam = { pos = vector3(0, 0, 0), rot = vector3(0, 0, 0) }
local function run(ms) S.advance(ms, 16) end
local function ui(name, data) local r CreateThread(function() C.nuicb[name](net(data or {}), function(x) r = x or {} end) end) for _ = 1, 40 do if r then break end run(100) end return r end
local function req(name, args) local r = ui('request', { name = name, args = args }) return r end
local function lastNui(action) for i = #C.nui, 1, -1 do if C.nui[i].action == action then return C.nui[i] end end end
local function zone(label) for id, o in pairs(C.zones) do for _, x in ipairs(o) do if x.label == label and (not x.canInteract or x.canInteract()) then return x, id end end end end
-- choose an interaction like a player: through the target zone or the key prompt
local function use(label)
    if MODE == 'none' then
        run(1700)
        local m = lastNui('prompt')
        for i, l in ipairs(m and m.labels or {}) do if l == label then CreateThread(function() C.commands['nayzeee_cryptomining_use' .. i]() end) run(500) return true end end
        return false
    end
    local z = zone(label)
    if not z then return false end
    CreateThread(z.onSelect) run(500)
    return true
end
local function count() local n = 0 for _ in pairs(C.entities) do n = n + 1 end return n - 1 end

-- ── the play-through ────────────────────────────────────────────────────────
ui('ready')
S.call(1, 'admin:create', { label = 'Dock', shell = 'industrial', price = 1000, tier = 5, maxTier = 5, entrance = { x = 100.0, y = 200.0, z = 30.0, h = 0.0 }, job = '', gang = '', levels = { power = 5, cooling = 5, workbench = 1, network = 1, storage = 5, security = 1, automation = 1 } })
run(3000)
ok(use('Mining facility'), 'entrance can be used')
ok(lastNui('open') and lastNui('open').page == 'entrance' and C.focus, 'entrance card opens')
ok(req('buy', { id = 1 }).ok, 'buy')
ui('enter', { id = 1 }) run(3000)
local O = Config.Interior.origin
ok(env.Grid.inside and P.bucket == Config.Interior.bucketBase + 1 and math.abs(P.pos.x - O.x) < 1, 'inside, in the own bucket')
ok(C.kvp['nayzeee-cryptomining:back'] ~= nil, 'way back is remembered')
local seat = Config.Shells.industrial.seat
local function pose(m) local n = 0 for _, e in pairs(C.entities) do if e.model == 'h_' .. m then n = n + 1 end end return n end
local function at(x, y) P.pos = vector3(O.x + x, O.y + y, O.z + 1) end
ok(pose('nz_shell_industrial') == 1 and pose('nz_shell_industrial_lights') == 0 and pose('nz_breaker_box') == 1 and pose('nz_breaker_toggle') == 6 and pose('nz_beacon_off') == 1, 'a new hall is dark: panel, six small breakers, no lamps')
ok(pose('prop_pallettruck_01') == 1, 'furniture of the game stands around')
ok(lastNui('guide').title == 'Turn on the power' and lastNui('guide').n == 1, 'the first step is on the screen')
at(-6, 5.2) ok(use('Power panel'), 'panel can be used') run(1200)
ok(lastNui('panel').data and #lastNui('panel').data.list == 6 and C.focus, 'panel opens')
do local r CreateThread(function() C.nuicb['panel:set']({ circuit = 'main', on = true }, function(x) r = x end) end) run(3500) ok(r and r.ok and pose('nz_shell_industrial_lights') == 1 and pose('nz_beacon_green') == 1 and pose('nz_beacon_off') == 0, 'the lever brings the lamps on, the beacon turns green') local snd for _, m in ipairs(C.nui) do if m.action == 'sound' and m.name == 'lever_on' then snd = true end end ok(snd, 'with a clunk') end
do -- the lamp and the switch of a circuit sit next to its printed label
    local seat_ = {} for _, e in pairs(C.entities) do if e.model == 'h_nz_breaker_toggle' then seat_[#seat_ + 1] = math.floor((e.pos.z - O.z - Props.Breaker.z) * 1000 + .5) end end table.sort(seat_, function(a, b) return a > b end)
    local T = Props.Breaker.toggles local want = {} for _, i in ipairs({ 1, 2, 3, 4, 8, 9 }) do want[#want + 1] = math.floor(T[i][3] * 1000 + .5) end
    local off_ = #seat_ ~= #want for i, v in ipairs(want) do if math.abs((seat_[i] or 0) - v) > 1 then off_ = true end end ok(not off_, 'every switch hangs at its own label') ok(pose('nz_breaker_led_green') == 6, 'six green lamps') ok(lastNui('guide').title == 'Buy your first rig', 'the guide moves on')
end
ui('close') run(1000) ok(not C.focus and not env.Panel.open, 'panel closes')
at(seat.x, seat.y)
ok(use('Use laptop'), 'laptop can be used') run(1200)
ok(lastNui('open').page == 'laptop', 'laptop opens')
ok(ui('project', { build = { rack = 'nz_rack_10', gpus = { nz_gpu_f140 = 4 }, profile = 'balanced' }, now = { load = 1, capacity = 10, cooling = 5, network = 1, shell = 'compact' }, prices = {} }).best == 'VNT', 'planner figures')
ok(not ui('request', { name = 'admin:open' }).ok and not ui('request', { name = 'enter', args = { id = 1 } }).ok, 'the page can only pass on listed requests')
ok(req('market:order', { items = { nz_rack_10 = 2, nz_generator_3kw = 1 }, kits = { starter = 1 } }).ok, 'order')
run(330000)
local f = Facilities.Get(1)
local function part(item) local best for s, c in pairs(f.components) do if c.item == item and c.state == 'storage' and (not best or s < best) then best = s end end return best end
local function aim(x, y, z) local from = vector3(P.pos.x, P.pos.y, P.pos.z + .8) local d = vector3(O.x + x - from.x, O.y + y - from.y, O.z + (z or 0) - from.z) C.cam = { pos = from, rot = vector3(math.deg(math.atan(d.z, (d.x ^ 2 + d.y ^ 2) ^ .5)), 0, math.deg(math.atan(-d.x, d.y))) } end

local function place(item, x, y, z, rotate)
    at(x, y - 2.2) aim(x, y, z)
    ui('place', { item = item, serial = part(item) }) run(300)
    ok(env.Ghost.active, 'ghost is shown')
    ok((C.lines or 0) > 0, 'alignment guides are drawn') C.lines = 0
    for _ = 1, rotate or 0 do C.keys[241] = 'tap' run(50) end
    C.keys[24] = 'tap' run(800)
    ok(not env.Ghost.active, 'ghost is gone')
end
place('nz_rack_10', -3.04, 1.03)
local rack for id, e in pairs(f.equipment) do if e.rig then rack = id end end
ok(rack and math.abs(f.equipment[rack].x + 3.0) < 1e-6 and math.abs(f.equipment[rack].y - 1.0) < 1e-6, 'snapped to the grid and stored')
place('nz_rack_10', -3, 1, 0.5)
local top for id, e in pairs(f.equipment) do if e.rig and id ~= rack then top = id end end
ok(top and f.equipment[top].parent == rack and f.equipment[top].level == 2, 'aiming at a rack stacks the next one on top')
place('nz_generator_3kw', 2, 4, 0, 6)
local gen for id, e in pairs(f.equipment) do if not e.rig then gen = id end end
ok(gen and f.equipment[gen].h == 90, 'scroll wheel rotates in steps')
ok(env.World.Entity(rack) and env.World.Entity(top) and env.World.Entity(gen), 'everything is drawn')
at(-3, -0.2)
local box = P.pos
aim(-3, 1) ui('place', { item = 'nz_rack_10', serial = part('nz_rack_10') }) run(300) C.keys[25] = 'tap' run(300)
ok(not env.Ghost.active and part('nz_rack_10') ~= nil, 'right click cancels')

-- assembly
at(-3, 0) run(700)
CreateThread(function() env.Bench.Open(rack) end) run(600)
ok(env.Bench.active == rack and C.focus and lastNui('bench').data.slots == 10, 'bench panel opens')
local function install(slot, item, screws)
    local r CreateThread(function() C.nuicb['bench:install']({ slot = slot, serial = part(item), item = item }, function(x) r = x end) end)
    run(400) ok(not C.focus, 'hands are free during ' .. slot)
    for _ = 1, 2600 do if r then break end if C.keys[38] == nil then C.keys[38] = 'tap' end run(16) end
    C.keys[38] = nil
    ok(r and r.ok, slot .. ' installed') run(900)
    local cat, seen = Catalog.SlotCategory(slot), {}
    for _, m in ipairs(C.nui) do if m.action == 'benchStep' and m.cat == cat and m.ms then seen[m.i] = true end end
    ok(#seen == #Assembly.Steps(cat), ('%s: every move was played (%d)'):format(slot, #seen))
end
local before = count()
install('mobo', 'nz_mobo_lite')
-- every move of the small parts is recorded; tools/cryptomining_props/fit_board.py checks the file for contact between the models
local path = {}
for _, p in ipairs({ { 'cpu', 'nz_cpu_c4' }, { 'ram', 'nz_ram_16' }, { 'm2', 'nz_m2_512' } }) do C.path = {} install(p[1], p[2]) path[p[1]], C.path = C.path, nil end
local seen = {}
for slot, list in pairs(path) do for _, m in ipairs(list) do seen[slot .. m[1]] = (seen[slot .. m[1]] or 0) + 1 end end
for _, k in ipairs({ 'cpuh_nz_cpu_lever', 'cpuh_nz_cpu_latch', 'cpuh_nz_cpu_chip', 'ramh_nz_ram_clips', 'ramh_nz_ram_stick', 'm2h_nz_m2_drive' }) do ok((seen[k] or 0) > 20, k .. ' moves') end
if PATHFILE then path.seat = Props.Mounts.nz_rack_10.mb_slot local h = io.open(PATHFILE, 'w') h:write(json.encode(path)) h:close() end
 install('psu', 'nz_psu_dual_3k') install('cooling', 'nz_cooling_bank') install('gpu_01', 'nz_gpu_f100') install('gpu_02', 'nz_gpu_f100')
run(1500)
ok(count() - before == 14, ('nine parts, the clips, the socket lever and plate and the cooler are drawn, no leftovers (%d)'):format(count() - before))
local bad = 0
local seats = Props.Mounts.nz_rack_10
for _, e in pairs(C.entities) do if e.to == env.World.Entity(rack) then local hit for _, m in pairs(seats) do if math.abs(m[1] - e.at[1]) + math.abs(m[2] - e.at[2]) + math.abs(m[3] - e.at[3]) < 1e-6 then hit = true end end if not hit then bad = bad + 1 end end end
ok(bad == 0, 'every part is on a seat of the rack')
-- cancel in the middle of a step
local r CreateThread(function() C.nuicb['bench:install']({ slot = 'gpu_03', serial = part('nz_gpu_f100'), item = 'nz_gpu_f100' }, function(x) r = x end) end) run(600) C.keys[177] = 'tap' run(1500)
ok(r and not r.ok and not f.equipment[rack].busy.gpu_03 and part('nz_gpu_f100'), 'cancelling frees the slot and the part')
ok((C.probes or 0) > 20, 'the sight lines were probed')
ui('close') run(400)
ok(not env.Bench.active and not C.focus, 'bench closes')

-- running, visuals, idle cost
at(seat.x, seat.y) run(700)
ok(use('Use laptop'), 'back at the laptop') run(1000)
ok(req('rig:boot', { rig = rack }).data.pass, 'first boot')
ok(req('rig:power', { rig = rack, on = true }).ok, 'start') run(1500)
local lit = 0 for _, e in pairs(C.entities) do if e.model == 'h_nz_rack_led_on' or e.model == 'h_nz_gpu_f100_on' or e.model == 'h_nz_cooling_bank_on' then lit = lit + 1 end end
ok(lit == 4, 'status strip, cards and fans switch to the powered look (' .. lit .. ')')
ui('close') run(300)
at(-3, -0.1) run(2000)
aim(-3, 1, 0.3)
if MODE == 'none' then run(700) ok(#(lastNui('prompt').labels or {}) == 0, 'looking at the powered rack offers nothing') aim(-3, 1, 1.4) run(700) ok((lastNui('prompt').labels or {})[1] == 'Open bench', 'looking up selects the rack on top')
else local n = 0 for _, o in pairs(C.zones) do for _, x in ipairs(o) do if x.label == 'Relocate' and x.canInteract() then n = n + 1 end end end ok(n == 2, 'a powered rack offers no relocation (' .. n .. ')') end
-- care: repair bench, dust, fire, thermal camera, fading
do
    local real = f.levels.storage
    P.fw.PlayerData.money.bank = 9e6 at(seat.x, seat.y) S.call(1, 'market:order', { items = { nz_repair_bench = 1, nz_tool_chest = 1, nz_tank_12 = 1, nz_exhaust_fan = 1 }, supplies = { air = 2, paste = 2, pads = 2, spares = 4, co2 = 1 } }) run(330000)
    place('nz_repair_bench', 4, 1) place('nz_tool_chest', 6, 3)
    place('nz_exhaust_fan', 3, 6.4) local fan for _, e in pairs(f.equipment) do if e.item == 'nz_exhaust_fan' then fan = e end end ok(fan and fan.y == 6.5 and fan.h == 0, 'wall equipment snaps to the wall')
    at(4, -0.2) run(700) CreateThread(function() for id, e in pairs(env.World.list) do if e.item == 'nz_repair_bench' then env.Service.Open(id) end end end) run(1000)
    local sv = lastNui('service').data ok(sv and #sv.parts > 0 and C.focus, 'repair bench opens') local card = part('nz_gpu_f100')
    ui('service:show', { item = 'nz_gpu_f100' }) run(100) local r CreateThread(function() C.nuicb['service:do']({ kind = 'bench', serial = card }, function(x) r = x end) end) run(12000) ok(r and r.ok and r.data.grade, 'benchmark shows a grade')
    r = nil CreateThread(function() C.nuicb['service:do']({ kind = 'measure', serial = card }, function(x) r = x end) end) run(4500) ok(#lastNui('meter').points == 4, 'four test points') ui('service:answer', { point = 0 }) run(2500) ok(r and r.ok and r.data.right, 'measured: nothing wrong')
    ui('close') run(900) ok(not C.focus and not env.Service.Busy(), 'bench closed')
    f.equipment[rack].rig.dust = 60 Facilities.Sync(f) run(1200) ok(pose('nz_dust_10') == 1, 'dust can be seen')
    at(-3, -0.2) CreateThread(function() env.Service.Dust(rack) end) run(1200) ok(lastNui('dust').level == 60 and C.focus, 'compressed air game') ui('dust:puff', { x = 0.3, y = 0.4 }) run(5000) ui('dust:done', { clean = 95 }) run(3000) ok(f.equipment[rack].rig.dust == 0 and pose('nz_dust_10') == 0 and not C.focus, 'the rack is clean')
    Fire.Start(f, rack) run(1500) ok(env.World.list[rack].fire, 'the fire is drawn') CreateThread(function() env.Service.Extinguish(rack) end) run(7000) ok(not f.fires[rack] and not env.World.list[rack].fire, 'put out by hand')
    CreateThread(function() env.Service.Thermal() end) run(600) C.lines = 0 run(300) ok(C.lines > 0, 'thermal picture') C.keys[177] = 'tap' run(300) C.lines = 0 run(300) ok(C.lines == 0 and not env.Service.Busy(), 'and it is put away')
    f.equipment[rack].rig.fault, f.equipment[rack].rig.booted = nil, true f.equipment[rack].rig.running = true Facilities.Sync(f) run(800)
end
-- put out by the server while placing
at(0, -1) aim(0, 0) ui('place', { item = 'nz_rack_10', serial = part('nz_rack_10') }) run(300) ok(env.Ghost.active, 'placing')
Facilities.Eject(1) run(3000)
ok(not env.Ghost.active and not env.Grid.inside and count() == 0, 'put out while placing: everything is cleaned up')
CreateThread(function() env.Grid.Enter(1) end) run(3000)
-- put out with the bench panel open: the mouse has to come back
f.equipment[rack].rig.running = false at(-3, 0) CreateThread(function() env.Bench.Open(rack) end) run(600) ok(env.Bench.active and C.focus, 'bench open')
Facilities.Eject(1) run(3000) ok(not env.Bench.active and not C.focus, 'put out at the bench: focus is released')
CreateThread(function() env.Grid.Enter(1) end) run(3000)
-- dies inside and wakes up in the hospital
run(16000) P.pos = vector3(300, -580, 43) run(12000)
ok(not env.Grid.inside and P.bucket == 0 and count() == 0 and P.pos.x == 300, 'hospital: room is cleared, player stays where they are')
P.pos = vector3(100, 200, 30) CreateThread(function() env.Grid.Enter(1) end) run(3000) f.equipment[rack].rig.running = true Facilities.Sync(f) run(1000)
-- a long relocation in the hall
at(2, 1) CreateThread(function() env.Ghost.Move(gen) end) run(300) at(-7, -1) aim(-7.5, -4) run(100) C.keys[24] = 'tap' run(600)
ok(f.equipment[gen].x > 0, 'generators stay while rigs run')
at(0, -3) run(3000)
C.frames = 0 run(10000)
ok(C.frames == 0, 'no per-frame loop while idle inside: ' .. C.frames)
at(seat.x, seat.y) use('Use laptop') C.frames = 0 run(5000) ok(C.frames == 0, 'no per-frame loop with the laptop open: ' .. C.frames) ui('close') run(300)

-- CCTV, then a self pickup
at(seat.x, seat.y) use('Use laptop') run(1200) ui('cctv', { index = 2 }) ok(env.Nui.cctv, 'camera picture') ui('cctv', { index = 0 }) ok(not env.Nui.cctv, 'and back') ui('close') run(900)
-- leaving
local door = Config.Shells.industrial.door
at(door.x, door.y) run(500)
ok(use('Leave'), 'exit can be used') run(3000)
ok(not env.Grid.inside and P.bucket == 0 and math.abs(P.pos.x - 100) < 1, 'back at the entrance')
ok(count() == 0, 'nothing is left behind (' .. count() .. ')')
ok(C.kvp['nayzeee-cryptomining:back'] == nil, 'way back is forgotten')
run(5000) C.frames = 0 run(20000)
ok(C.frames == 0, 'no per-frame loop outside: ' .. C.frames)

do
    CreateThread(function() env.Freight.Start({ crates = 2, depot = Config.Freight.depot, entrance = { x = 100.0, y = 200.0, z = 30.0, h = 0 }, label = 'Dock' }) end) run(300) ok(env.Freight.job and lastNui('freight').data.crates == 2, 'freight job') env.Freight.Stop() run(100) ok(not env.Freight.job and count() == 0, 'freight cleared')
end

-- registry
CreateThread(function() C.commands.gridadmin() end) run(500)
ok(lastNui('open').page == 'admin', 'registry opens')
do -- sphere tool: aim, resize, set; the registry comes back with the position
    for k in pairs(C.keys) do C.keys[k] = nil end local got C.ground = vector3(210.5, 300.25, 40.0) C.markers = 0
    local function sphere(d) got = nil CreateThread(function() C.nuicb.sphere(d, function(x) got = x end) end) run(400) end
    sphere({ h = 90, r = 5 })
    ok(env.Sphere.active and C.markers > 0, 'the sphere is drawn')
    C.keys[241] = 'tap' run(50) C.keys[241] = 'tap' run(50) C.keys[24] = 'tap' run(300)
    ok(got and got.x == 210.5 and got.z == 41.0 and got.r == 5.5 and got.h == 90 and not env.Sphere.active, 'aimed position with the new size')
    sphere({ h = 0, r = 5 }) C.keys[25] = 'tap' run(300)
    ok(got and got.x == nil and not env.Sphere.active and env.Nui.open == 'admin', 'right click cancels, the registry stays open')
    C.markers = 0 run(500) ok(C.markers == 0, 'nothing is drawn afterwards') C.ground = nil
end
ui('close') run(300)
-- a crash inside: the next login starts at the entrance
C.kvp['nayzeee-cryptomining:back'] = json.encode({ x = 100.0, y = 200.0, z = 30.0, h = 0.0 })
P.pos = vector3(O.x, O.y, O.z)
for _, fn in ipairs(C.handlers['QBCore:Client:OnPlayerUnload']) do fn() end
CreateThread(function() for _, fn in ipairs(C.handlers['QBCore:Client:OnPlayerLoaded']) do fn() end end) run(1000)
ok(math.abs(P.pos.x - 100) < 1, 'login after a crash inside')
C.kvp['nayzeee-cryptomining:back'] = json.encode({ x = 100.0, y = 200.0, z = 30.0, h = 0.0 })
P.pos = vector3(-1035, -2730, 20) -- character selection; the framework moves the ped 20 seconds later
for _, fn in ipairs(C.handlers['QBCore:Client:OnPlayerLoaded']) do fn() end
run(20000) P.pos = vector3(O.x, O.y, O.z) run(1500)
ok(math.abs(P.pos.x - 100) < 1 and not C.kvp['nayzeee-cryptomining:back'], 'and when the framework spawns the character late')
for _, l in ipairs(S.printed) do if l:find('%^1') then ok(false, l) end end
S.print(('%s: %d passed, %d failed'):format(MODE, pass, fail))
os.exit(fail == 0 and 0 or 1)
