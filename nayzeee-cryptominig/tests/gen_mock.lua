--[[ Writes html/mock.js: runs the real server code for a while and saves what it would send to the page.
     lua5.4 tests/gen_mock.lua <resource dir> ]]
local ROOT = arg[1] or '.'
package.path = ROOT .. '/tests/?.lua;' .. package.path
os.getenv = function() return nil end
local S = require('stubs')
local M = {}
assert(loadfile(ROOT .. '/fxmanifest.lua', 't', setmetatable({}, { __index = function(_, k) return function(v) M[k] = v return function() end end end })))()
for _, l in ipairs({ M.shared_scripts, M.server_scripts }) do for _, f in ipairs(l) do if f:sub(1, 1) ~= '@' then assert(loadfile(ROOT .. '/' .. f))() end end end
Config.Limits.burst = 1e9
for _, c in pairs(Core.Callbacks) do c.opts.limit = { 1e9, 1 } end
math.randomseed(4)
Config.GetHour = function() return 14 end
Config.Care.faults = 0
S.pump()
S.join(1, 'Ada', 0, { admin = true })
S.join(2, 'Mara', 9000000)
S.join(3, 'Devin', 0) S.join(4, 'Rosa', 0)
local O, DOOR = Config.Interior.origin, { x = 1204.3, y = -3117.9, z = 5.5, h = 90.0 }
local function call(src, n, a) local r = S.call(src, n, a) if not r.ok then error(n .. ': ' .. tostring(r.err)) end return r.data end
local lv = { power = 3, cooling = 2, workbench = 2, network = 3, storage = 3, security = 2, automation = 2 }
local function make(label, shell, price, tier, more) local a = { label = label, shell = shell, price = price, tier = tier, maxTier = 5, entrance = DOOR, job = '', gang = '', levels = lv } for k, v in pairs(more or {}) do a[k] = v end return call(1, 'admin:create', a).id end
local id = make('Elysian Dock 7', 'industrial', 185000, 3)
make('Cypress Flats Unit 12', 'compact', 60000, 1)
make('Grand Senora Relay', 'industrial', 240000, 2, { job = 'electrician' })
make('La Mesa Basement', 'compact', 75000, 2)
S.players[2].pos = vector3(DOOR.x, DOOR.y, DOOR.z)
call(2, 'buy', { id = id })
local entrance = call(2, 'entrance', { id = id })
call(2, 'enter', { id = id })
local f, seat = Facilities.Get(id), Config.Shells.industrial.seat
local function at(x, y) S.players[2].pos = vector3(O.x + x, O.y + y, O.z + 1) end
f.levels.storage = 5 -- room for the whole order while building the scene
local pp = Config.Shells.industrial.panels[1]
at(pp[1], pp[2] - 1.2)
local dark = call(2, 'panel:open')
call(2, 'panel:set', { circuit = 'main', on = true })
at(seat.x, seat.y)
local function order(items) call(2, 'market:order', { items = items }) S.advance(1000000, 10000) end
order({ nz_rack_10 = 2, nz_rack_20 = 1, nz_generator_3kw = 1, nz_storage_crate = 1, nz_mobo_v2 = 2, nz_cpu_c8 = 2, nz_ram_32 = 2, nz_m2_1tb = 2, nz_psu_dual_6k = 1, nz_psu_dual_3k = 2, nz_psu_dual_14k = 1, nz_cooling_bank_pro = 1, nz_cooling_bank = 3, nz_repair_bench = 1, nz_thermostat = 1, nz_solar_inverter = 1, nz_co2_canister = 1, nz_aircon_portable = 2, nz_generator_7kw = 1, nz_mobo_lite = 1, nz_cpu_c4 = 1, nz_ram_16 = 1, nz_m2_512 = 1 })
order({ nz_gpu_f140 = 20, nz_gpu_f180 = 8, nz_gpu_f100 = 12 })
local function free(item) local best for s, c in pairs(f.components) do if c.item == item and c.state == 'storage' and (not best or s < best) then best = s end end return assert(best, 'no ' .. item) end
local function place(item, x, y, h) at(x, y - 1.2) local s = free(item) call(2, 'place', { serial = s, pos = { x = x, y = y, z = 0, h = h or 0 } }) return s end
local function build(rack, x, y, parts, cards)
    at(x, y - 1)
    local function put(slot, item) local r = call(2, 'bench:begin', { equip = rack, slot = slot, serial = free(item) }) S.advance(r.ms, 1000) call(2, 'bench:finish', { token = r.token, equip = rack }) end
    for _, s in ipairs(Catalog.Steps) do if parts[s] then put(s, parts[s]) end end
    local n = 0
    for _, c in ipairs(cards or {}) do for _ = 1, c[2] do n = n + 1 put(Catalog.GpuSlot(n), c[1]) end end
end
place('nz_repair_bench', 5, -3) place('nz_thermostat', 6, 6) place('nz_solar_inverter', 4, 6) place('nz_co2_canister', 2, 6)
place('nz_generator_3kw', -7, 5) place('nz_storage_crate', -5, 5.5) place('nz_cooling_bank', -3, 6) place('nz_aircon_portable', 4, 5.5)
local a, b, c = place('nz_rack_10', -5, 1), place('nz_rack_20', -2, 1), place('nz_rack_10', 1, 1)
build(a, -5, 1, { mobo = 'nz_mobo_v2', cpu = 'nz_cpu_c8', ram = 'nz_ram_32', m2 = 'nz_m2_1tb', psu = 'nz_psu_dual_3k', cooling = 'nz_cooling_bank' }, { { 'nz_gpu_f140', 9 } })
build(b, -2, 1, { mobo = 'nz_mobo_v2', cpu = 'nz_cpu_c8', ram = 'nz_ram_32', m2 = 'nz_m2_1tb', psu = 'nz_psu_dual_14k', cooling = 'nz_cooling_bank_pro' }, { { 'nz_gpu_f180', 8 }, { 'nz_gpu_f100', 7 } })
at(seat.x, seat.y)
for r, coin in pairs({ [a] = 'VNT', [b] = 'ATH' }) do call(2, 'rig:boot', { rig = r }) call(2, 'rig:set', { rig = r, coin = coin }) call(2, 'rig:power', { rig = r, on = true }) end
for step = 1, 5 do
    S.advance(3600000, 60000)
    -- a warm hour in the middle, so the charts have something to show
    local ac for k, e in pairs(f.equipment) do if e.item == 'nz_aircon_portable' then ac = k end end
    if step == 3 or step == 4 then call(2, 'equip:toggle', { equip = ac, on = step == 4 }) end
    if step == 4 then call(2, 'rig:set', { rig = a, profile = 'eco' }) end
end
call(2, 'rig:set', { rig = a, profile = 'balanced' })
S.advance(1200000, 60000)
for _, x in pairs(f.components) do if x.state ~= 'storage' and Config.Wear[Catalog.Items[x.item].cat] then x.cond = math.max(4, x.cond - math.random() ^ 3 * 70) end end
f.wallet.CDR, f.wallet.MRD = 214.5071, 3.4218
call(2, 'market:order', { items = {}, supplies = { paste = 6, pads = 4, air = 3, spares = 8, riser = 1, cable = 1, fuel = 2 } }) S.advance(200000, 10000)
call(2, 'access:set', { pin = '4711', motion = true })
call(2, 'rig:tune', { rig = a, core = 4, mem = 6, volt = 96, fan = 0, curve = { 40, 65, 100 } })
f.equipment[b].rig.dust = 64 f.equipment[b].rig.cable, f.equipment[b].rig.ch = 'daisy', 38
do local n = 0 for _, x in pairs(f.components) do local k = Catalog.Items[x.item].cat if (k == 'gpu' or k == 'cpu') and x.state == 'storage' then n = n + 1 x.d.t = n % 2 == 0 or nil x.d.h = 40 + n * 17 x.d.p = math.max(12, 100 - n * 9) if n == 3 then x.d.f = 'vrm' x.cond = 44 elseif n == 5 then x.d.f, x.d.k = 'fan', true x.cond = 52 end elseif x.state == 'installed' and k == 'gpu' then x.d.t = true x.d.h = 210 end end end
f.s.trip.row3 = true
for i = 1, 5 do Chain.Event() S.advance(700000, 60000) end
for _ = 1, 260 do Market.Move() end
local off = Contracts.offers local first for k in pairs(off) do if not first or k < first then first = k end end call(2, 'contract:accept', { id = first }) for _, c in pairs(Contracts.of[f.id]) do c.have = c.need * 0.62 end
call(2, 'trade:create', { coin = 'CDR', type = 'limit', amount = 80, price = Market.prices.CDR.price * 1.12 }) call(2, 'trade:create', { coin = 'CDR', type = 'stop', amount = 100, price = Market.prices.CDR.price * 0.9 }) call(2, 'trade:create', { coin = 'VNT', type = 'auto', amount = 50, price = 12 })
call(2, 'plan:save', { name = 'Frame 10 starter', build = { rack = 'nz_rack_10', gpus = { nz_gpu_f100 = 6 } } }) call(2, 'plan:save', { name = 'Hall 20', build = { rack = 'nz_rack_20', gpus = { nz_gpu_f180 = 20 } } })
f.s.cash = 18420
do  -- a neighbour with a tier 3 hall: sells, rents slots
    local nid = make('Harmony Hash Hall', 'mega', 900000, 4) S.join(5, 'Theo', 9000000) S.players[5].pos = vector3(DOOR.x, DOOR.y, DOOR.z) call(5, 'buy', { id = nid }) local h = Facilities.Get(nid) h.levels.storage = 4 h.s.main, h.s.started = true, true h.levels.power = 4
    for _, it in ipairs({ 'nz_gpu_f180', 'nz_gpu_f140', 'nz_gpu_f180', 'nz_psu_dual_6k' }) do local c = Components.Create(h, it) c.cond = 62 + math.random() * 36 c.d.h = math.random(20, 400) c.d.t = it:find('gpu') and true or nil call(5, 'enter', { id = nid }) S.players[5].pos = vector3(O.x + 16.7, O.y - 9, O.z + 1) call(5, 'list:create', { serial = c.serial, price = math.floor(Catalog.Items[it].price * (0.5 + math.random() * 0.4)) }) Facilities.Eject(5, true) S.players[5].pos = vector3(DOOR.x, DOOR.y, DOOR.z) end
    local rk = Components.Create(h, 'nz_rack_20') Components.Put(h, rk, 'placed', rk.serial) h.equipment[rk.serial] = { id = rk.serial, item = 'nz_rack_20', x = 0, y = 0, z = 0, h = 0, level = 1, rig = { name = 'Rig 01', booted = true, running = true, profile = 'balanced', coin = 'ATH', dust = 0, rh = 100, ch = 100, riser = 'shielded', cable = 'dedicated' } }
    for sl, it in pairs({ mobo = 'nz_mobo_v2', cpu = 'nz_cpu_c8', ram = 'nz_ram_32', m2 = 'nz_m2_1tb', psu = 'nz_psu_dual_14k', cooling = 'nz_cooling_bank_pro', gpu_01 = 'nz_gpu_f180', gpu_02 = 'nz_gpu_f180' }) do Components.Put(h, Components.Create(h, it), 'installed', rk.serial, sl) end
    Rigs.Refresh(h) h.s.colo = { open = true, slots = 12, fee = 48, cut = 0.12 }
    local mine for _, x in pairs(f.components) do if x.item == 'nz_gpu_f140' and x.state == 'storage' and not x.d.f then mine = x end end if mine then at(seat.x, seat.y) call(2, 'colo:rent', { host = nid, serial = mine.serial, fee = 48, cut = 0.12 }) mine.d.te = 1240 end
end
S.players[3].pos, S.players[4].pos = vector3(DOOR.x, DOOR.y, DOOR.z), vector3(DOOR.x, DOOR.y, DOOR.z)
call(2, 'crew:invite', { target = 3, perms = { build = true, rigs = true, storage = true } }) f.crew.CID3.accepted = true
call(2, 'crew:invite', { target = 4, perms = { rigs = true } })
S.players[3].pos = vector3(DOOR.x, DOOR.y, DOOR.z)
at(seat.x, seat.y)
local boot = { pass = true, checks = (Rigs.Integrity(f, f.equipment[a])) }
build(c, 1, 1, { mobo = 'nz_mobo_lite', cpu = 'nz_cpu_c4' })
at(1, 0)
local bench = call(2, 'bench:open', { equip = c })
at(seat.x, seat.y)
f.levels.storage = 3
call(2, 'storage:take', { serial = free('nz_gpu_f140') })
f.equipment[c].rig.name = 'Rig 03'
S.advance(6000)
call(2, 'market:order', { items = { nz_gpu_f180 = 4, nz_cooling_bank = 1 } })
call(2, 'market:order', { items = { nz_gpu_f100 = 10 }, pickup = true })
at(pp[1], pp[2] - 1.2)
local panelData = call(2, 'panel:open')
at(5, -4)
local serviceData = call(2, 'service:open')
at(seat.x, seat.y)
Rigs.Refresh(f)
local snap = Facilities.Snapshot(f, 2)
-- the same table client/nui.lua sends
local src = io.open(ROOT .. '/client/nui.lua'):read('a')
function GetResourceMetadata() return '2.0.0' end
local static = assert(load(src:match('(local function static%(%).-\nend)') .. '\nreturn static()'))()
local out = { static = static, snapshot = snap, entrance = entrance, admin = call(1, 'admin:list').list, bench = bench, boot = boot, panel = panelData, dark = dark, service = serviceData, gear = call(1, 'admin:gear', { id = id }), economy = call(1, 'admin:economy') }
local tpl = io.open(ROOT .. '/tests/mock.template.js'):read('a')
local js = json.encode(out)
local h = io.open(ROOT .. '/html/mock.js', 'w')
h:write((tpl:gsub('/%*DATA%*/', function() return js end)))
h:close()
S.print('html/mock.js written, ' .. #js .. ' bytes of data')
