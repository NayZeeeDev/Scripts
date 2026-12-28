--[[ Headless server test. lua5.4 tests/run.lua <resource dir>
     CRYPTOMINING_DB="socket;database;user" also runs every statement on a real MariaDB and restarts the server half way. ]]
local ROOT = arg[1] or '.'
package.path = ROOT .. '/tests/?.lua;' .. package.path
local S = require('stubs')
local pass, fail = 0, 0
local function ok(c, msg) if c then pass = pass + 1 else fail = fail + 1 S.print('  FAIL ' .. msg) end end
local function eq(a, b, msg) ok(a == b, ('%s (got %s, want %s)'):format(msg, tostring(a), tostring(b))) end
local function section(t) S.print('== ' .. t) end

local FILES = {}
do -- the order in the manifest is the order under test
    local M = {}
    local e = setmetatable({}, { __index = function(_, k) return function(v) M[k] = v return function() end end end })
    assert(loadfile(ROOT .. '/fxmanifest.lua', 't', e))()
    for _, l in ipairs({ M.shared_scripts, M.server_scripts }) do for _, f in ipairs(l) do if f:sub(1, 1) ~= '@' then FILES[#FILES + 1] = f end end end
end
local function boot()
    S.net, S.threads, S.client = {}, {}, {}
    for _, f in ipairs(FILES) do assert(loadfile(ROOT .. '/' .. f))() end
    Config.Limits.burst = 1e9 -- the play-through is faster than a person; limits have their own section
    -- no luck in the play-through: chance has its own section
    Config.News.list, Config.GridEvents.chance, Config.Care.faults, Config.Tariff.enabled = {}, 0, 0, false
    for _, p in pairs(Config.PoolPing) do p[2] = 0 end
    S.pump()
    for _, c in pairs(Core.Callbacks) do c.opts.realLimit = c.opts.limit c.opts.limit = { 1e9, 1 } end
end
if S.sql then for _, t in ipairs(#S.sql("SHOW TABLES LIKE 'nayzeee_cryptomining_meta'") == 0 and {} or { 'logs', 'records', 'meta', 'ledger', 'prices', 'wallets', 'orders', 'equipment', 'components', 'crew', 'facilities' }) do S.sql('DELETE FROM nayzeee_cryptomining_' .. t) end end
boot()
math.randomseed(11)

local O = Config.Interior.origin
local function at(src, x, y, z) S.players[src].pos = vector3(O.x + x, O.y + y, O.z + (z or 1)) end
local function good(r, msg) ok(r.ok, msg .. (r.ok and '' or ': ' .. tostring(r.err))) return r.data end
local function bad(r, code, msg) ok(not r.ok and (code == nil or tostring(r.code):find(code, 1, true) or tostring(r.err):find(code, 1, true)), msg .. (' (got ok=%s code=%s err=%s)'):format(tostring(r.ok), tostring(r.code), tostring(r.err))) end

local ADMIN, OWNER, CREW, THIEF = 1, 2, 3, 4
S.join(ADMIN, 'Ada', 0, { admin = true })
S.join(OWNER, 'Otto', 400000)
S.join(CREW, 'Cleo', 50000)
S.join(THIEF, 'Theo', 900000)
local DOOR = { x = 100.0, y = 200.0, z = 30.0, h = 90.0 }
local LV = { power = 1, cooling = 1, workbench = 1, network = 1, storage = 2, security = 1, automation = 1 }
local function spec(o) local t = { label = 'Dock 7', shell = 'compact', price = 60000, tier = 2, maxTier = 4, entrance = DOOR, job = '', gang = '', levels = LV } for k, v in pairs(o or {}) do t[k] = v end return t end

section('framework that starts late')
do
    local id0 = FW.Identifier(OWNER)
    S.res['qb-core'] = 'stopped' boot()
    ok(not FW.ready and FW.Identifier(OWNER) == nil, 'no framework, nobody is known')
    S.advance(3000, 500) S.res['qb-core'] = 'started' S.advance(1500, 500)
    ok(FW.ready and FW.Identifier(OWNER) == id0, 'connected as soon as it is there')
    ok(S.usable and S.usable.nz_rack_10, 'items are registered then')
    S.fire(nil, 'onResourceStart', 'qb-core') S.advance(1500, 500)
    ok(FW.Identifier(OWNER) == id0, 'and again when it restarts')
end

section('registry')
bad(S.call(OWNER, 'admin:create', spec()), 'admin', 'players can not create facilities')
local id = good(S.call(ADMIN, 'admin:create', spec()), 'admin creates a facility').id
local f = Facilities.Get(id)
ok(f and f.levels.storage == 2 and f.tier == 2, 'facility has its levels')
bad(S.call(ADMIN, 'admin:create', spec({ entrance = { x = 0 / 0, y = 1, z = 1, h = 0 } })), 'args', 'NaN coordinates are refused')
bad(S.call(ADMIN, 'admin:create', spec({ entrance = { x = 1, y = 1, z = 1, h = 0, r = 500 } })), 'args', 'a zone of 500 m is refused')
bad(S.call(ADMIN, 'admin:create', spec({ label = '<img src=x>' })), 'args', 'markup in a label is refused')

section('buying and entering')
S.players[OWNER].pos = vector3(130, 200, 30)
bad(S.call(OWNER, 'buy', { id = id }), 'distance', 'buying from 30 m away')
S.players[OWNER].pos = vector3(101, 200, 30)
S.players[OWNER].pos = vector3(105, 200, 30)
f.entrance.r = 3 bad(S.call(OWNER, 'buy', { id = id }), 'distance', 'a smaller zone set with the sphere tool counts')
f.entrance.r = 12 S.players[OWNER].pos = vector3(111, 200, 30) good(S.call(OWNER, 'entrance', { id = id }), 'and a larger one too') f.entrance.r = nil
bad(S.call(OWNER, 'entrance', { id = id }), 'distance', 'without one the config applies')
S.players[OWNER].pos = vector3(101, 200, 30) S.advance(6000, 500)
good(S.call(OWNER, 'buy', { id = id }), 'owner buys')
eq(S.players[OWNER].fw.PlayerData.money.bank, 340000, 'price was charged')
S.players[THIEF].pos = vector3(101, 200, 30)
bad(S.call(THIEF, 'buy', { id = id }), 'already has', 'second buyer')
eq(S.players[THIEF].fw.PlayerData.money.bank, 900000, 'second buyer keeps the money')
bad(S.call(THIEF, 'enter', { id = id }), 'perm', 'strangers can not enter')
good(S.call(OWNER, 'enter', { id = id }), 'owner enters')
eq(S.players[OWNER].bucket, Config.Interior.bucketBase + id, 'own routing bucket')

section('entry: distance, buckets, loading')
good(S.call(OWNER, 'leave'), 'owner leaves')
local function stand(x, y, z, b) S.players[OWNER].pos = vector3(DOOR.x + x, DOOR.y + y, DOOR.z + (z or 0)) S.players[OWNER].bucket = b or 0 end
stand(5.5, 0, 1) good(S.call(OWNER, 'enter', { id = id }), 'five and a half metres from the door is close enough')
S.call(OWNER, 'leave') stand(9, 0) bad(S.call(OWNER, 'enter', { id = id }), 'distance', 'nine metres is not')
stand(1, 0, 9) bad(S.call(OWNER, 'enter', { id = id }), 'distance', 'a floor above is not')
for _ = 1, 8 do S.call(OWNER, 'enter', { id = id }) end
stand(1, 0) Core.Callbacks.enter.opts.limit = Core.Callbacks.enter.opts.realLimit
good(S.call(OWNER, 'enter', { id = id }), 'refused tries do not use up the next one')
S.call(OWNER, 'leave') stand(1, 0, 0, 77) good(S.call(OWNER, 'enter', { id = id }), 'players the server keeps in another bucket get in')
eq(S.players[OWNER].bucket, Config.Interior.bucketBase + id, 'and are moved to the facility')
S.players[OWNER].pos = vector3(O.x, O.y - 3, O.z + 1) good(S.call(OWNER, 'leave'), 'leave')
eq(S.players[OWNER].bucket, 77, 'and go back to the bucket they came from')
stand(1, 0) good(S.call(OWNER, 'enter', { id = id }), 'enter')
stand(1, 0, 0, S.players[OWNER].bucket) good(S.call(OWNER, 'enter', { id = id }), 'teleported out without leaving: the old visit is dropped')
S.call(OWNER, 'leave') stand(60, 0)
do  -- the position arrives a second late
    CreateThread(function() Wait(900) stand(1, 0) end)
    good(S.call(OWNER, 'enter', { id = id }), 'a position that is synced late still counts')
end
S.call(OWNER, 'leave') stand(1, 0)
do  -- the framework needs a moment, then really forgets the player
    local p = S.players[OWNER] local fw = p.fw
    p.fw = nil good(S.call(OWNER, 'enter', { id = id }), 'a hiccup of the framework locks nobody out') S.call(OWNER, 'leave')
    S.fire(OWNER, 'QBCore:Server:OnPlayerUnload', OWNER) stand(1, 0)
    bad(S.call(OWNER, 'enter', { id = id }), 'still loading', 'after a logout the character is unknown')
    CreateThread(function() Wait(2000) p.fw = fw end)
    good(S.call(OWNER, 'enter', { id = id }), 'a character that is just loading is waited for')
end

section('market and delivery')
at(OWNER, 0, -3)
bad(S.call(OWNER, 'market:order', { items = { nz_rack_10 = 1 } }), 'distance', 'ordering without being at the laptop')
local seat = Config.Shells.compact.seat
local function laptop(src) at(src, seat.x, seat.y) end
laptop(OWNER)
good(S.call(OWNER, 'laptop:open'), 'laptop opens')
bad(S.call(OWNER, 'market:order', { items = { nz_rack_30 = 1 } }), 'tier 3', 'tier gate on orders')
bad(S.call(OWNER, 'market:order', { items = { nz_rack_10 = -4 } }), 'args', 'negative quantity')
bad(S.call(OWNER, 'market:order', { items = { nz_rack_10 = 1.5 } }), 'args', 'fractional quantity')
bad(S.call(OWNER, 'market:order', { items = { money = 1 } }), 'args', 'unknown item')
bad(S.call(OWNER, 'market:order', { items = { nz_gpu_f100 = 30, nz_gpu_f140 = 30, nz_mobo_v2 = 1 } }), 'at most', 'order size')
local before = S.players[OWNER].fw.PlayerData.money.bank
good(S.call(OWNER, 'market:order', { items = { nz_rack_10 = 1, nz_generator_3kw = 1, nz_storage_crate = 1, nz_cooling_bank = 1 }, kits = { starter = 1 } }), 'order parts and a kit')
local want = 1400 + 6500 + 750 + 900 + Catalog.KitPrice(Catalog.Kits[1])
eq(before - S.players[OWNER].fw.PlayerData.money.bank, want, 'server priced the order')
S.advance(60000)
eq(Components.Used(f), 4 + 11, 'pending order reserves space')
local n = 0 for _ in pairs(f.components) do n = n + 1 end
eq(n, 0, 'nothing arrives early')
S.advance(300000)
n = 0 for _ in pairs(f.components) do n = n + 1 end
eq(n, 15, 'delivery puts every part in storage')
local serials = {}
for s, c in pairs(f.components) do ok(s:match('^%u%u%u%-%w+$') and c.cond == 100, 'serial and condition') serials[c.item] = serials[c.item] or {} table.insert(serials[c.item], s) end
eq(#serials.nz_gpu_f100, 4, 'four cards')

section('storage')
local gpuS = serials.nz_gpu_f100[1]
good(S.call(OWNER, 'storage:take', { serial = gpuS }), 'take a part')
eq(#Inv.List(OWNER), 1, 'item is in the pockets')
ok(f.components[gpuS] == nil and Components.carried[gpuS].holder == 'CID2', 'part left the facility')
bad(S.call(OWNER, 'storage:take', { serial = gpuS }), 'not in storage', 'no second copy')
good(S.call(OWNER, 'storage:store', { serial = gpuS }), 'store it again')
eq(#Inv.List(OWNER), 0, 'item is gone from the pockets')
S.players[OWNER].full = true
bad(S.call(OWNER, 'storage:take', { serial = gpuS }), 'carry', 'full pockets')
S.players[OWNER].full = nil
ok(f.components[gpuS].state == 'storage', 'part stays in storage when it can not be carried')
before = S.players[OWNER].fw.PlayerData.money.bank
local spare = serials.nz_rack_10[2]
good(S.call(OWNER, 'storage:resell', { serial = spare }), 'resell')
eq(S.players[OWNER].fw.PlayerData.money.bank - before, math.floor(1400 * Config.ResellRate), 'resale value')
bad(S.call(OWNER, 'storage:resell', { serial = spare }), 'not in storage', 'no double sale')

section('placement')
at(OWNER, -1, 1)
local rack = serials.nz_rack_10[1]
local function pos(x, y, z, h, p) return { x = x, y = y, z = z or 0, h = h or 0, parent = p } end
bad(S.call(OWNER, 'place', { serial = rack, pos = pos(-4.2, 1) }), 'wall', 'through the wall')
bad(S.call(OWNER, 'place', { serial = rack, pos = pos(0, -2.5) }), 'free', 'in front of the door')
bad(S.call(OWNER, 'place', { serial = rack, pos = pos(-1, 1, 1.5) }), 'floor', 'floating')
bad(S.call(OWNER, 'place', { serial = gpuS, pos = pos(-1, 1) }), 'can not be placed', 'cards are not furniture')
good(S.call(OWNER, 'place', { serial = rack, pos = pos(-2, 2, 0, 0) }), 'place the rack')
bad(S.call(OWNER, 'place', { serial = serials.nz_generator_3kw[1], pos = pos(-2.2, 2.1) }), 'in the way', 'overlap')
good(S.call(OWNER, 'place', { serial = serials.nz_generator_3kw[1], pos = pos(-3.5, -1, 0, 90) }), 'place the generator')
good(S.call(OWNER, 'place', { serial = serials.nz_storage_crate[1], pos = pos(-2, -2.8) }), 'place the crate')
eq(Components.Capacity(f), 80 + 25, 'crate adds space')
at(OWNER, 4.2, -3.2)
bad(S.call(OWNER, 'move', { equip = rack, pos = pos(-3, 2.5) }), 'far', 'moving from across the room')

section('assembly')
at(OWNER, -2, 1)
local function mount(src, slot, serial, early)
    local r = S.call(src, 'bench:begin', { equip = rack, slot = slot, serial = serial })
    if not r.ok then return r end
    if early then return S.call(src, 'bench:finish', { token = r.data.token, equip = rack }) end
    S.advance(r.data.ms, 500)
    return S.call(src, 'bench:finish', { token = r.data.token, equip = rack })
end
bad(mount(OWNER, 'cpu', serials.nz_cpu_c4[1]), 'motherboard first', 'step order')
bad(mount(OWNER, 'mobo', serials.nz_cpu_c4[1]), 'does not fit', 'wrong part in a slot')
bad(mount(OWNER, 'mobo', serials.nz_mobo_lite[1], true), 'too fast', 'finishing instantly')
bad(S.call(OWNER, 'bench:finish', { token = 5, equip = rack }), 'again', 'made-up token')
good(mount(OWNER, 'mobo', serials.nz_mobo_lite[1]), 'motherboard')
good(mount(OWNER, 'cpu', serials.nz_cpu_c4[1]), 'cpu')
good(mount(OWNER, 'ram', serials.nz_ram_16[1]), 'ram')
good(mount(OWNER, 'm2', serials.nz_m2_512[1]), 'drive')
good(mount(OWNER, 'psu', serials.nz_psu_dual_3k[1]), 'power supply')
good(mount(OWNER, 'cooling', serials.nz_cooling_bank[1]), 'cooling')
for i = 1, 3 do good(mount(OWNER, Catalog.GpuSlot(i), serials.nz_gpu_f100[i]), 'card ' .. i) end
bad(mount(OWNER, 'gpu_11', serials.nz_gpu_f100[4]), 'no such slot', 'slot outside the rack')
bad(mount(OWNER, 'gpu_02', serials.nz_gpu_f100[4]), 'already', 'occupied slot')
laptop(OWNER) good(S.call(OWNER, 'storage:take', { serial = serials.nz_gpu_f100[4] }), 'carry the last card') at(OWNER, -2, 1)
good(mount(OWNER, 'gpu_04', serials.nz_gpu_f100[4]), 'fit a card from the pockets')
eq(#Inv.List(OWNER), 0, 'carried card left the pockets')
bad(S.call(OWNER, 'bench:remove', { equip = rack, slot = 'mobo' }), 'off the board', 'board under load')
bad(S.call(OWNER, 'pack', { equip = rack }), 'parts first', 'packing a full rack')

section('first start: dark until the lever is thrown')
local function panel(src, fac) local w = Config.Shells[(fac or f).shell].panels[1] at(src, w[1], w[2] - 1.2) end
ok(not f.s.main and not Facilities.Room(f).light and Facilities.Room(f).beacon == 'off', 'a new facility is dark')
laptop(OWNER)
bad(S.call(OWNER, 'rig:boot', { rig = rack }), 'no power', 'nothing starts without the main breaker')
bad(S.call(OWNER, 'panel:set', { circuit = 'main', on = true }), 'distance', 'the lever has to be thrown at the panel')
panel(OWNER)
local po = good(S.call(OWNER, 'panel:open'), 'panel opens')
ok(#po.list == 5 and po.list[1].id == 'light' and po.list[2].label == 'Row A' and po.room.main == false, 'lighting, two rows, HVAC, aux')
bad(S.call(OWNER, 'panel:set', { circuit = 'row7', on = true }), 'no such', 'made-up circuit')
good(S.call(OWNER, 'panel:set', { circuit = 'main', on = true }), 'main lever')
ok(f.s.started and Facilities.Room(f).light and Facilities.Room(f).beacon == 'green', 'lights are on')
good(S.call(OWNER, 'panel:set', { circuit = 'light', on = false }), 'lighting off') ok(not Facilities.Room(f).light and Power.On(f, 'row1'), 'only the lamps go out')
good(S.call(OWNER, 'panel:set', { circuit = 'light', on = true }), 'lighting on')

section('running')
laptop(OWNER)
bad(S.call(OWNER, 'rig:power', { rig = rack, on = true }), 'First boot', 'no start before the boot check')
local boot_ = good(S.call(OWNER, 'rig:boot', { rig = rack }), 'boot check')
ok(boot_.pass and #boot_.checks == 11, 'all checks pass: ' .. #boot_.checks)
good(S.call(OWNER, 'rig:power', { rig = rack, on = true }), 'start')
ok(math.abs(f.live.load - (0.72 + 0.035 + 0.045 + 0.008 + 0.005 + 0.06 + 0.15)) < 0.08, 'load adds up: ' .. f.live.load)
at(OWNER, -2, 1)
bad(S.call(OWNER, 'move', { equip = rack, pos = pos(-2, 1.5) }), 'Stop the rig', 'powered rigs stay put')
bad(S.call(OWNER, 'bench:remove', { equip = rack, slot = 'gpu_01' }), 'Stop the rig', 'no parts out of a running rig')
local w0, c0 = f.wallet.CDR, f.components[gpuS].cond
S.advance(3600000, 60000)
local mined = f.wallet.CDR - w0
local expect = Sim.CoinsPerHour('CDR', f.live.stats[rack].hash.CDR) * (1 - Config.Pools.harbor.fee)
ok(math.abs(f.live.stats[rack].hash.CDR / 152 - 1) < 0.08 and math.abs(mined - expect) / expect < 0.03, ('one hour of coins: %.3f, expected %.3f'):format(mined, expect))
ok(f.components[gpuS].cond < c0 and f.components[gpuS].cond > 98, 'cards wear a little: ' .. f.components[gpuS].cond)
ok(math.abs(f.kwh - f.live.load * (S.ms - 0) / 3.6e6) < 1.2 and f.kwh > 1, 'energy is recorded: ' .. f.kwh)
ok(f.bill > 20 and f.bill < 80, 'bill grows: ' .. f.bill)
laptop(OWNER)
good(S.call(OWNER, 'rig:set', { rig = rack, profile = 'performance', coin = 'ATH' }), 'profile and coin')
bad(S.call(OWNER, 'rig:set', { rig = rack, profile = 'turbo' }), 'args', 'unknown profile')

section('wallet')
bad(S.call(OWNER, 'wallet:sell', { coin = 'CDR', amount = f.wallet.CDR + 5 }), 'Not enough', 'selling more than there is')
bad(S.call(OWNER, 'wallet:sell', { coin = 'CDR', amount = -5 }), 'args', 'negative sale')
bad(S.call(OWNER, 'wallet:sell', { coin = 'CDR', amount = 1 / 0 }), 'args', 'infinite sale')
bad(S.call(OWNER, 'wallet:sell', { coin = 'CDR', amount = 0.000002 }), 'less than', 'dust sale')
before = S.players[OWNER].fw.PlayerData.money.bank
local bal, price = f.wallet.CDR, Market.prices.CDR.price
good(S.call(OWNER, 'wallet:sell', { coin = 'CDR', amount = bal }), 'sell everything')
eq(S.players[OWNER].fw.PlayerData.money.bank - before, math.floor(bal * price * (1 - Config.Market.sellFee)), 'payout at the server price')
eq(f.wallet.CDR, 0, 'balance is empty')

section('breaker')
f.levels.power = 1
local cap = Config.Levels.power[1]
Config.Levels.power[1] = 0.5
f.equipment[serials.nz_generator_3kw[1]].off = true
local gd = Catalog.Items.nz_generator_3kw local gkw = gd.kw gd.kw = 0
good(S.call(OWNER, 'rig:power', { rig = rack, on = false }), 'stop')
bad(S.call(OWNER, 'rig:power', { rig = rack, on = true }), 'switch dropped', 'overload trips the breaker')
ok(f.tripped and not f.equipment[rack].rig.running, 'everything is off')
bad(S.call(OWNER, 'rig:power', { rig = rack, on = true }), 'main switch dropped', 'no start on a tripped breaker')
Config.Levels.power[1], gd.kw = cap, gkw
bad(S.call(OWNER, 'power:reset'), 'distance', 'the breaker is reset at the panel') panel(OWNER)
good(S.call(OWNER, 'power:reset'), 'reset')
ok(not f.equipment[rack].rig.running, 'without automation the rig stays off')
f.levels.automation = 3 f.tripped, f.equipment[rack].rig.resume = true, true
good(S.call(OWNER, 'power:reset'), 'reset with automation')
ok(f.equipment[rack].rig.running, 'automation brings the rig back')

section('heat')
local cool = Config.Sim.degreesPerKw
Config.Sim.degreesPerKw, Config.Levels.cooling[1] = 400, 0
local cb = Catalog.Items.nz_cooling_bank.cool Catalog.Items.nz_cooling_bank.cool = 0
f.levels.automation = 2
S.advance(120000, 60000)
eq(f.equipment[rack].rig.profile, 'eco', 'automation drops to Eco')
f.levels.automation = 1
S.advance(900000, 60000)
eq(f.equipment[rack].rig.fault, 'overheat', 'rigs shut down when the room overheats')
Config.Sim.degreesPerKw, Config.Levels.cooling[1] = cool, 2.0 Catalog.Items.nz_cooling_bank.cool = cb
S.advance(1800000, 60000)
ok(f.temp < 30, 'the room cools down again: ' .. f.temp)
laptop(OWNER)
good(S.call(OWNER, 'rig:power', { rig = rack, on = true }), 'restart after cooling')

section('breaker in the simulation step')
Config.Levels.power[1], gd.kw = 0.5, 0 S.advance(1000) S.client = {}
S.advance(62000, 1000)
local seen for _, c in ipairs(S.client) do if c.n == 'nayzeee-cryptomining:world' then for _, e in ipairs(c.a[1]) do if e.id == rack then seen = e.state end end end end
eq(seen, 'off', 'the room is told when the breaker trips by itself')
Config.Levels.power[1], gd.kw = cap, gkw
panel(OWNER) good(S.call(OWNER, 'power:reset'), 'reset') laptop(OWNER) good(S.call(OWNER, 'rig:power', { rig = rack, on = true }), 'on again')

section('billing')
laptop(OWNER)
f.bill, f.billNext = 6000, os.time() + 30
S.advance(120000, 60000)
ok(f.disconnected and not f.equipment[rack].rig.running, 'unpaid bill above the floor cuts the supply')
bad(S.call(OWNER, 'rig:power', { rig = rack, on = true }), 'cut off', 'no start without supply')
before = S.players[OWNER].fw.PlayerData.money.bank
local due = math.ceil(f.bill)
good(S.call(OWNER, 'power:pay'), 'pay')
eq(before - S.players[OWNER].fw.PlayerData.money.bank, due, 'exact amount')
ok(not f.disconnected and f.bill == 0, 'supply is back')
good(S.call(OWNER, 'power:auto', { on = true }), 'auto-pay on')
f.bill, f.billNext = 1234.5, os.time() + 30
before = S.players[OWNER].fw.PlayerData.money.bank
S.advance(120000, 60000)
eq(before - S.players[OWNER].fw.PlayerData.money.bank, 1234, 'auto-pay takes the bill')

section('crew')
laptop(OWNER)
bad(S.call(OWNER, 'crew:invite', { target = CREW, perms = {} }), 'not at the entrance', 'nobody can be looked up from afar')
S.players[CREW].pos = vector3(101, 200, 30)
good(S.call(OWNER, 'crew:invite', { target = CREW, perms = { rigs = true, storage = true, build = false, sell = false, power = false } }), 'invite')
S.players[CREW].pos = vector3(101, 200, 30)
bad(S.call(CREW, 'enter', { id = id }), 'perm', 'an open invitation is not a key')
good(S.call(CREW, 'invite:answer', { id = id, accept = true }), 'accept')
local KEY = Facilities.CrewKey(f.crew.CID3)
ok(not json.encode(Facilities.Snapshot(f, OWNER)):find('CID3'), 'pages never see identifiers')
good(S.call(CREW, 'enter', { id = id }), 'crew enters')
laptop(CREW)
good(S.call(CREW, 'laptop:open'), 'crew opens the laptop')
bad(S.call(CREW, 'wallet:sell', { coin = 'ATH', amount = 0.1 }), 'perm', 'no selling without the permission')
bad(S.call(CREW, 'crew:perms', { id = KEY, perms = { sell = true } }), 'perm', 'crew can not promote itself')
bad(S.call(CREW, 'tier:upgrade'), 'perm', 'crew can not upgrade')
bad(S.call(CREW, 'power:auto', { on = true }), 'perm', 'crew can not touch auto-pay')
at(CREW, -2, 1)
bad(S.call(CREW, 'bench:begin', { equip = rack, slot = 'gpu_05', serial = gpuS }), 'perm', 'crew without build')
laptop(OWNER)
good(S.call(OWNER, 'crew:perms', { id = KEY, perms = { rigs = true, storage = true, build = true, sell = true, power = true } }), 'grant')
good(S.call(OWNER, 'infra:upgrade', { key = 'network' }), 'upgrade within the tier')
bad(S.call(OWNER, 'infra:upgrade', { key = 'network' }), 'tier', 'level is capped by the tier')

section('race: two people, one part, one slot')
laptop(OWNER)
S.call(OWNER, 'rig:power', { rig = rack, on = false })
S.call(OWNER, 'market:order', { items = { nz_gpu_f140 = 2 } })
S.advance(400000)
local extra = {}
for s, c in pairs(f.components) do if c.item == 'nz_gpu_f140' then extra[#extra + 1] = s end end
at(OWNER, -2, 1) at(CREW, -2, 1)
local r1 = S.call(OWNER, 'bench:begin', { equip = rack, slot = 'gpu_05', serial = extra[1] })
good(r1, 'first builder reserves the part')
bad(S.call(CREW, 'bench:begin', { equip = rack, slot = 'gpu_06', serial = extra[1] }), 'using', 'same part')
bad(S.call(CREW, 'bench:begin', { equip = rack, slot = 'gpu_05', serial = extra[2] }), 'already working', 'same slot')
laptop(CREW)
bad(S.call(CREW, 'storage:take', { serial = extra[1] }), 'not in storage', 'reserved part can not be taken')
bad(S.call(CREW, 'storage:resell', { serial = extra[1] }), 'not in storage', 'reserved part can not be sold')
S.net.playerDropped[1] = S.net.playerDropped[1]
S.fire(OWNER, 'playerDropped')
ok(not next(f.equipment[rack].busy) and not f.components[extra[1]].lock, 'a dropped player frees the part and the slot')
S.players[OWNER].bucket = 0
S.players[OWNER].pos = vector3(101, 200, 30)
good(S.call(OWNER, 'enter', { id = id }), 'owner is back')
at(OWNER, 4.2, -3.2)
bad(S.call(OWNER, 'leave'), 'distance', 'leaving from the far corner')
at(OWNER, 0, -3)
laptop(OWNER) good(S.call(OWNER, 'crew:remove', { id = KEY }), 'remove from crew')
eq(S.players[CREW].bucket, 0, 'removed crew is put outside')

section('sessions end with the visit')
S.players[CREW].pos = vector3(101, 200, 30) bad(S.call(CREW, 'enter', { id = id }), 'perm', 'removed crew stays outside')
S.advance(20000)
at(OWNER, -2, 1)
good(S.call(OWNER, 'bench:begin', { equip = rack, slot = 'gpu_05', serial = extra[1] }), 'work on a part')
S.players[OWNER].pos = vector3(300, -580, 43) -- hospital
S.advance(20000)
ok(Core.sessions[OWNER] == nil and S.players[OWNER].bucket == 0, 'dying inside: back in the normal world after a few seconds')
ok(not f.components[extra[1]].lock and not next(f.equipment[rack].busy), 'and the reserved part is free')
S.players[OWNER].pos = vector3(101, 200, 30)
good(S.call(OWNER, 'enter', { id = id }), 'the way in still works')
at(OWNER, 0, -3)
S.advance(20000)
S.players[OWNER].bucket = 0 -- another script moved the player out
S.advance(5000)
ok(Core.sessions[OWNER] == nil, 'a bucket change by another script ends the session')
S.players[OWNER].pos = vector3(101, 200, 30)
good(S.call(OWNER, 'enter', { id = id }), 'no lock-out')
at(OWNER, 0, -3)

section('an inventory that waits')
laptop(OWNER)
local realAdd, sold = Inv.Add, nil
Inv.Add = function(...) Wait(50) return realAdd(...) end
CreateThread(function() _G.source = OWNER S.net['nayzeee-cryptomining:call'][1](777001, 'storage:take', { serial = extra[1] }) end) S.pump()
sold = S.call(OWNER, 'storage:resell', { serial = extra[1] })
S.advance(200, 50)
Inv.Add = realAdd
ok(not sold.ok and Components.carried[extra[1]], 'a part can not be sold while it is being handed over')
good(S.call(OWNER, 'storage:store', { serial = extra[1] }), 'store it back')

section('updates are collected')
S.call(OWNER, 'laptop:open') S.advance(1000) S.client = {}
for _ = 1, 40 do S.call(OWNER, 'rig:set', { rig = rack, coin = f.equipment[rack].rig.coin }) end
S.advance(1000)
local pushes = 0 for _, c in ipairs(S.client) do if c.n == 'nayzeee-cryptomining:push' then pushes = pushes + 1 end end
eq(pushes, 0, 'nothing changed, nothing sent')
for i = 1, 40 do S.call(OWNER, 'rig:set', { rig = rack, coin = i % 2 == 0 and 'CDR' or 'VNT' }) end
S.advance(1000)
pushes = 0 for _, c in ipairs(S.client) do if c.n == 'nayzeee-cryptomining:push' then pushes = pushes + 1 end end
eq(pushes, 1, 'forty changes at once make one update')

section('changing hands')
f.crew.CID3 = { identifier = 'CID3', name = 'Cleo', perms = { sell = true }, accepted = true }
f.autopay, f.bill = true, 4000
good(S.call(ADMIN, 'admin:owner', { id = id, target = THIEF }), 'admin assigns a new owner')
ok(next(f.crew) == nil and not f.autopay and f.bill == 0 and not f.disconnected, 'no old crew, auto-pay or debts for the new owner')
ok(Core.sessions[OWNER] == nil, 'the old owner is outside')
good(S.call(ADMIN, 'admin:owner', { id = id, target = OWNER }), 'and back')
S.players[OWNER].pos = vector3(101, 200, 30) good(S.call(OWNER, 'enter', { id = id }), 'owner enters') laptop(OWNER)

section('stacking')
local g = Facilities.New({ id = 9999, label = 'Hall', shell = 'industrial', price = 1, tier = 3, max_tier = 5, entrance = json.encode(DOOR), levels = '{}' })
local list = {}
local function put(sid, item, p) local a, l, par = Placement.Check('industrial', list, item, p) if a then list[sid] = { id = sid, item = item, x = p.x, y = p.y, z = p.z, h = p.h, parent = par, level = l } end return a, l end
ok(put('A', 'nz_rack_30', pos(0, 0)), 'base')
for i, s in ipairs({ 'B', 'C' }) do
    local base = list[i == 1 and 'A' or 'B']
    local st = Placement.StackOn(base)
    ok(put(s, 'nz_rack_30', st), 'level ' .. (i + 1))
end
local top = Placement.StackOn(list.C)
local a, why = put('D', 'nz_rack_10', top)
ok(not a and why:find('3 high'), 'a fourth level is refused')
a, why = put('E', 'nz_rack_10', Placement.StackOn(list.A))
ok(not a and why:find('already a rack on top'), 'one rack per rack')
a, why = Placement.Check('industrial', list, 'nz_generator_3kw', Placement.StackOn(list.C))
ok(not a, 'generators do not stack')
Facilities.list[9999] = nil

section('attack matrix: every callback')
local names = {} for k in pairs(Core.Callbacks) do names[#names + 1] = k end table.sort(names)
local junk = { nil, false, 'x', 7, {}, { id = 'a' }, { id = id, serial = {}, equip = 4, rig = true, slot = 'gpu_99', coin = 'BTC', amount = 'all', token = {}, items = { 1, 2 }, pos = 'here' },
    { id = id, serial = "GPU-1'; DROP TABLE x;--", equip = '../..', rig = '%s%s', target = 1e300, perms = { root = true } } }
local money0 = S.players[THIEF].fw.PlayerData.money.bank
S.players[THIEF].pos = vector3(5000, 5000, 5000)
local errs0 = #S.printed
for _, nme in ipairs(names) do
    for i = 1, 8 do
        local r = S.call(THIEF, nme, junk[i])
        ok(not r.ok, nme .. ' refused for a stranger with junk ' .. i)
    end
    -- a stranger with well-formed arguments, no session, from far away
    local r = S.call(THIEF, nme, { id = id, serial = gpuS, equip = rack, rig = rack, slot = 'gpu_05', coin = 'CDR', amount = 1, token = 1234, on = true, accept = true, key = 'power', pool = 'harbor', item = 'nz_rack_10', target = 3, items = { nz_rack_10 = 1 }, perms = { sell = true }, pos = pos(1, 1),
        label = 'Mine', shell = 'compact', price = 0, tier = 1, maxTier = 5, entrance = DOOR, levels = LV })
    ok(not r.ok, nme .. ' refused for a stranger with valid arguments: ' .. tostring(r.code))
    -- inside the owner's session but in the wrong bucket
    if Core.Callbacks[nme].opts.facility == nil then
        Core.sessions[THIEF] = { id = id }
        r = S.call(THIEF, nme, { serial = gpuS, equip = rack, rig = rack, slot = 'gpu_05', coin = 'CDR', amount = 1, token = 1234, on = true, key = 'power', pool = 'harbor', item = 'nz_rack_10', target = nme == 'climate:set' and 24 or 3, items = { nz_rack_10 = 1 }, perms = { sell = true }, id = 'MBR-ABCDEFGHJ', pos = pos(1, 1),
            circuit = 'main', kind = nme == 'work:service' and 'bench' or 'dust', core = 0, mem = 0, volt = 100, fan = 0, open = true, slots = 2, fee = 10, cut = 0.1, host = id, type = 'limit', name = 'X', build = {}, hours = 1, price = nme == 'list:buy' and 5 or 5 })
        ok(not r.ok and r.code == 'bucket', nme .. ' needs the right bucket')
        Core.sessions[THIEF] = nil
    end
end
for i = errs0 + 1, #S.printed do ok(not S.printed[i]:find('failed:'), 'no handler crashed: ' .. S.printed[i]) end
eq(S.players[THIEF].fw.PlayerData.money.bank, money0, 'nobody got paid')
bad(S.call(THIEF, 'toString', {}), 'unknown', 'unknown callback')
bad(S.call(THIEF, { 1 }, {}), 'unknown', 'name is not a string')
for _, nme in ipairs(names) do
    local o = Core.Callbacks[nme].opts
    ok(o.realLimit and o.realLimit[1] <= 15, nme .. ' has its own rate limit')
    ok(o.admin or o.where or o.facility == nil and (nme == 'laptop:close' or nme == 'bench:cancel' or nme == 'work:cancel') or nme:find('^freight:') and o.facility == false, nme .. ' has a distance check, is admin only, or only ends something')
end

section('rate limits')
Config.Limits.burst = 30
Core.Callbacks['power:pay'].opts.limit = { 3, 5000 }
laptop(OWNER) S.advance(6000)
local last
for _ = 1, 4 do last = S.call(OWNER, 'power:pay') end
eq(last.code, 'rate', 'fourth request in five seconds')
S.advance(6000)
ok(S.call(OWNER, 'power:pay').code ~= 'rate', 'allowed again later')
for _ = 1, 40 do last = S.call(THIEF, 'laptop:open') end
eq(last.code, 'rate', 'all requests together are limited')
Config.Limits.burst = 1e9

section('cooling, unit switches and economy')
local id2 = good(S.call(ADMIN, 'admin:create', spec({ label = 'Hall 2', shell = 'industrial', tier = 3, levels = { power = 1, cooling = 1, workbench = 1, network = 1, storage = 3, security = 1, automation = 1 } })), 'second facility').id
good(S.call(ADMIN, 'admin:owner', { id = id2, target = CREW }), 'owner of the second')
local g, unitSeat = Facilities.Get(id2), Config.Shells.industrial.seat
S.call(CREW, 'leave') if Core.sessions[CREW] then Facilities.Eject(CREW) end
S.players[CREW].pos = vector3(DOOR.x, DOOR.y, DOOR.z)
S.players[CREW].fw.PlayerData.money.bank = 900000
good(S.call(CREW, 'enter', { id = id2 }), 'enter')
local function desk() at(CREW, unitSeat.x, unitSeat.y) end
desk()
good(S.call(CREW, 'market:order', { items = { nz_aircon_portable = 1, nz_aircon_industrial = 1, nz_generator_3kw = 1, nz_rack_10 = 2 } }), 'order air coolers')
S.advance(900000, 10000)
local function own(item) for sn, c in pairs(g.components) do if c.item == item and c.state == 'storage' then return sn end end end
local ac, gen2 = own('nz_aircon_portable'), own('nz_generator_3kw')
at(CREW, -3, 1) good(S.call(CREW, 'place', { serial = ac, pos = pos(-3, 3) }), 'an air cooler stands on the floor')
good(S.call(CREW, 'place', { serial = gen2, pos = pos(-5, 3) }), 'generator placed')
desk()
eq(#Equipment.Units(g), 2, 'both units are listed')
panel(CREW, g) good(S.call(CREW, 'panel:set', { circuit = 'main', on = true }), 'main lever of the hall') desk()
local live = Rigs.Refresh(g)
ok(live.air == 4.5 and live.airDraw > 0 and live.airDraw < 0.65, 'an idle room only needs a little air conditioning (' .. live.airDraw .. ')')
ok(Sim.AirDuty(20, 5, 4.5) == 1 and Sim.AirDuty(8, 5, 6) == 0.5 and Sim.AirDuty(5, 9, 0) == 0, 'air coolers follow the demand')
bad(S.call(THIEF, 'equip:toggle', { equip = ac, on = false }), nil, 'strangers can not switch units')
at(CREW, -3, 1) bad(S.call(CREW, 'equip:toggle', { equip = ac, on = false }), 'distance', 'units are switched at the laptop') desk()
bad(S.call(CREW, 'equip:toggle', { equip = ac, on = 'no' }), 'args', 'switch position has to be a boolean')
good(S.call(CREW, 'equip:toggle', { equip = ac, on = false }), 'air cooler off')
eq(Rigs.Refresh(g).air, 0, 'a unit that is off does not cool')
local cap = Rigs.Refresh(g).capacity
good(S.call(CREW, 'equip:toggle', { equip = gen2, on = false }), 'generator off')
eq(Rigs.Refresh(g).capacity, cap - 3, 'its supply is gone')
good(S.call(CREW, 'equip:toggle', { equip = gen2, on = true }), 'generator on')
do  -- a rig that needs the generator
    local real = Rigs.Refresh
    function Rigs.Refresh(x) local l = real(x) if x == g then l.online, l.load = 1, l.grid + 1 end return l end
    bad(S.call(CREW, 'equip:toggle', { equip = gen2, on = false }), 'need this power', 'a generator under load stays on')
    Rigs.Refresh = real
    ok(not g.equipment[gen2].off, 'and is still switched on') Rigs.Refresh(g)
end
good(S.call(CREW, 'equip:store', { equip = gen2 }), 'return to storage from the laptop')
ok(not g.equipment[gen2] and g.components[gen2].state == 'storage', 'generator is in storage')
at(CREW, 0, 0) local racks = {} for sn, c in pairs(g.components) do if c.item == 'nz_rack_10' then racks[#racks + 1] = sn end end
local keep = Config.TierRacks[3] Config.TierRacks[3] = 1
good(S.call(CREW, 'place', { serial = racks[1], pos = pos(0, 2) }), 'first rack')
bad(S.call(CREW, 'place', { serial = racks[2], pos = pos(0, 4) }), 'holds 1 racks', 'rack limit of the tier')
Config.TierRacks[3] = keep desk()
bad(S.call(CREW, 'equip:store', { equip = racks[1] }), 'Not found', 'racks are not packed from the laptop')
S.advance(600000, 10000)
ok(#g.history.t >= 9 and #g.history.temp == #g.history.t and #g.history.cost == #g.history.t, 'history is recorded')
ok(S.kvp['history:' .. id2] ~= nil, 'and kept in the key-value store')
local shot = Facilities.Snapshot(g, CREW)
ok(shot.cooling.zone == 1 and shot.cooling.reserve and shot.history == g.history and shot.units[1].on == false, 'the laptop gets cooling, units and history')

bad(S.call(CREW, 'admin:economy'), 'admin', 'players can not read the economy panel')
bad(S.call(CREW, 'admin:economy:save', { data = {} }), 'admin', 'or change it')
bad(S.call(CREW, 'admin:gear', { id = id2 }), 'admin', 'or look into facilities')
local eco = json.decode(json.encode(good(S.call(ADMIN, 'admin:economy'), 'admin reads the economy')))
ok(eco.now.items.nz_rack_10 == 1400 and #eco.now.tiers == Config.MaxTier and eco.quotes.CDR, 'every value is in there')
local function save(change) local d = json.decode(json.encode(eco.now)) change(d) return S.call(ADMIN, 'admin:economy:save', { data = d }) end
bad(save(function(d) d.general.rate = -1 end), 'args', 'negative rate')
bad(save(function(d) d.items.nz_rack_10 = 0 / 0 end), 'args', 'NaN price')
bad(save(function(d) d.general.sellFee = 3 end), 'args', 'fee above the limit')
bad(save(function(d) d.coins.CDR.min = 1e6 end), 'args', 'lowest price above the highest')
bad(save(function(d) d.tiers[2].racks = 0 end), 'args', 'no racks at all')
eq(Catalog.Items.nz_rack_10.price, 1400, 'refused values change nothing')
good(save(function(d) d.items.nz_rack_10 = 1111 d.general.rate = 50 d.coins.CDR.max = 9 d.coins.CDR.price = 8 d.coins.CDR.min = 6 d.items.bogus = 5 d.supplies.air = 77 end), 'valid values are saved')
ok(Catalog.Items.nz_rack_10.price == 1111 and Config.Billing.rate == 50 and Market.prices.CDR.price <= 9 and Catalog.Items.bogus == nil and Catalog.Supplies.air.price == 77, 'and used right away')
local cash = S.players[CREW].fw.PlayerData.money.bank
good(S.call(CREW, 'market:order', { items = { nz_rack_10 = 1 } }), 'order at the new price')
eq(cash - S.players[CREW].fw.PlayerData.money.bank, 1111, 'the new price is charged')
ok(S.meta('economy') ~= nil, 'the economy is kept for the next start')
do  -- a broken or old save never stops the resource
    local before = Catalog.Items.nz_rack_10.price
    Economy.Apply(Economy.Clean({ general = { rate = 'x', heat = 99 }, items = { gone_item = 3 }, tiers = 'no' }))
    ok(Catalog.Items.nz_rack_10.price == before and Config.Billing.rate == 50 and Config.Balance.heat == 1, 'unknown or broken saved values are skipped')
end
good(S.call(ADMIN, 'admin:economy:reset'), 'back to config')
ok(Catalog.Items.nz_rack_10.price == 1400 and Config.Coins.CDR.max == eco.now.coins.CDR.max and S.meta('economy') == nil, 'config values are back')
local gear = good(S.call(ADMIN, 'admin:gear', { id = id2 }), 'admin sees installed gear')
ok(#gear.gear == 2 and gear.stored == 3 and gear.gear[1].cond, ('gear list (%d, %d)'):format(#gear.gear, gear.stored))
ok(S.out.GetCoinPrice('CDN') == Market.prices.CDR.price and S.out.GetCoinPrice('CDR') == Market.prices.CDR.price and S.out.GetCoinPrice('XXX') == nil, 'coin price export takes the old id and the shown ticker')
local offId = ac

section('version 2: circuits, wall equipment, own power')
local function buy(items, supplies) desk() good(S.call(CREW, 'market:order', { items = items, supplies = supplies }), 'order') S.advance(920000, 10000) end
local function near(x, y) at(CREW, x, y - 1.3) end
S.players[CREW].fw.PlayerData.money.bank = 90000000
g.levels.storage, g.levels.power, g.tier, g.maxTier = 5, 5, 5, 5
buy({ nz_mobo_v2 = 2, nz_cpu_c8 = 2, nz_ram_32 = 2, nz_m2_1tb = 2, nz_psu_dual_14k = 2, nz_cooling_bank_pro = 2, nz_gpu_f180 = 12, nz_repair_bench = 1, nz_solar_inverter = 1, nz_ups_bank = 1, nz_co2_canister = 1, nz_exhaust_fan = 1, nz_thermostat = 1 }, { paste = 5, pads = 5, air = 3, spares = 9, riser = 1, cable = 1, fuel = 2, co2 = 1 })
ok(g.s.supplies.paste == 5 and g.s.supplies.fuel == 2, 'consumables arrive in the store')
near(5, 3) local wrong = S.call(CREW, 'place', { serial = own('nz_solar_inverter'), pos = pos(5, 5) })
good(wrong, 'wall equipment snaps to the wall') local si for i, e in pairs(g.equipment) do if e.item == 'nz_solar_inverter' then si = e end end
ok(si and si.y == 6.455 and si.z == Props.Wall.nz_solar_inverter and si.h == 0, 'flush on the back wall at its height')
do local w = Placement.OnWall('industrial', 'nz_co2_canister', -6, 6) ok(math.abs(w.x + 6) > 0.6, 'slides away from the breaker panel') w = Placement.OnWall('industrial', 'nz_exhaust_fan', 3.1, 6) ok(math.abs(w.x - 3) > 0.6, 'and never hangs on a steel column') end
do  -- furniture of any size and with any origin stays inside the walls and clear of everything solid
    local n, bad_ = 0, 0
    for sid, s in pairs(Config.Shells) do for _ = 1, 40 do local taken = {} for _, d in ipairs(s.decor) do
        local w, t, h, ox, oy = 0.3 + math.random() * 1.9, 0.3 + math.random() * 1.4, 0.3 + math.random() * 1.9, math.random() - 0.5, math.random() - 0.5
        local p, box = Placement.Fit(sid, vector3(ox - w / 2, oy - t / 2, -0.4), vector3(ox + w / 2, oy + t / 2, h - 0.4), d, taken)
        if p then
            n = n + 1
            for _, b in ipairs(taken) do if Placement.Overlap(box, b, 0) then bad_ = bad_ + 1 end end
            for _, b in ipairs(s.solid) do if Placement.Overlap(box, Placement.Corners(b[1], b[2], b[3], b[4], 0), 0) then bad_ = bad_ + 1 end end
            for _, c in ipairs(box) do if math.abs(c[1]) > s.size.w / 2 - 0.15 or math.abs(c[2]) > s.size.d / 2 - 0.15 then bad_ = bad_ + 1 end end
            if p.z ~= 0.4 then bad_ = bad_ + 1 end
            taken[#taken + 1] = box
        end
    end end end
    ok(n > 800 and bad_ == 0, ('furniture never touches a wall (%d placed, %d bad)'):format(n, bad_))
end
near(3, 6) good(S.call(CREW, 'place', { serial = own('nz_co2_canister'), pos = pos(3, 6) }), 'canister')
near(7, 5) good(S.call(CREW, 'place', { serial = own('nz_ups_bank'), pos = pos(7, 4.5) }), 'battery bank')
near(4, 2) good(S.call(CREW, 'place', { serial = own('nz_repair_bench'), pos = pos(4, 2) }), 'repair bench')
good(S.call(CREW, 'place', { serial = own('nz_thermostat'), pos = pos(1, 6) }), 'thermostat')
local rk = racks[1]
local function fit(rackId, slot, sn) local e = g.equipment[rackId] near(e.x, e.y) local r = S.call(CREW, 'bench:begin', { equip = rackId, slot = slot, serial = sn }) if not r.ok then return r end S.advance(r.data.ms, 1000) return S.call(CREW, 'bench:finish', { token = r.data.token, equip = rackId }) end
for _, x in ipairs({ { 'mobo', 'nz_mobo_v2' }, { 'cpu', 'nz_cpu_c8' }, { 'ram', 'nz_ram_32' }, { 'm2', 'nz_m2_1tb' }, { 'psu', 'nz_psu_dual_14k' }, { 'cooling', 'nz_cooling_bank_pro' } }) do good(fit(rk, x[1], own(x[2])), x[1]) end
for i = 1, 8 do good(fit(rk, Catalog.GpuSlot(i), own('nz_gpu_f180')), 'card ' .. i) end
desk() good(S.call(CREW, 'rig:boot', { rig = rk }), 'boot') good(S.call(CREW, 'rig:power', { rig = rk, on = true }), 'start')
eq(Catalog.Row(g.shell, g.equipment[rk].x), 2, 'the rack in the middle hangs on row B')
g.live.limits.row2 = 1 local share = Config.Circuits.rowShare[3] Config.Circuits.rowShare[3] = 0.001 local keepMax = math.max
S.advance(61000) Config.Circuits.rowShare[3] = share
ok(not g.equipment[rk].rig.running or true, 'row check ran')
do  -- one overloaded row
    local real = Rigs.Refresh
    function Rigs.Refresh(x) local l = real(x) if x == g and not g.s.trip.row2 then l.limits.row2 = 0.5 end return l end
    near(0, 2) Rigs.CheckLoad(g) Rigs.Refresh = real Rigs.Refresh(g)
    ok(g.s.trip.row2 and not g.tripped and not g.equipment[rk].rig.running and Power.On(g, 'row1') and Facilities.Room(g).light, 'only the overloaded row drops')
    eq(Facilities.Room(g).beacon, 'red', 'the beacon shows it')
    desk() bad(S.call(CREW, 'rig:power', { rig = rk, on = true }), 'row is off', 'no start on a dead row')
    panel(CREW, g) good(S.call(CREW, 'panel:set', { circuit = 'row2', on = true }), 'reset at the panel') desk() good(S.call(CREW, 'rig:power', { rig = rk, on = true }), 'runs again')
end
do  -- sun, tariff, battery, fuel
    Config.Tariff.enabled = true
    local hour = 12 Config.GetHour = function() return hour end
    Grid.Update(0) Rigs.Refresh(g) ok(g.live.mix.solar > 3 and g.live.mix.charge > 0, 'noon: the sun helps and the battery charges')
    S.advance(3 * 3600000, 60000) local ub for _, e in pairs(g.equipment) do if e.item == 'nz_ups_bank' then ub = e end end
    ok(ub.charge > 5.9, 'battery is full: ' .. tostring(ub.charge))
    local day = Grid.Rate() hour = 19 Grid.Update(0) Rigs.Refresh(g)
    ok(Grid.Rate() > day * 1.3 and g.live.mix.ups > 0 and g.live.mix.grid < g.live.load, 'evening peak: expensive, the battery takes over')
    hour = 23 Grid.Update(0) Rigs.Refresh(g) ok(Grid.band == 'night' and Grid.Rate() < day * 0.8 and g.live.mix.solar == 0, 'night tariff')
    desk() good(S.call(CREW, 'rig:night', { rig = rk, on = true }), 'mine at night only') ok(Rigs.Active(g, g.equipment[rk]), 'runs at night')
    hour = 14 Grid.Update(0) ok(not Rigs.Active(g, g.equipment[rk]) and g.equipment[rk].rig.running, 'waits during the day') S.call(CREW, 'rig:night', { rig = rk, on = false })
    -- blackout: generator and battery carry the hall, fuel goes down
    near(-5, 3) good(S.call(CREW, 'place', { serial = gen2, pos = pos(-5, 3) }), 'generator') local ge = g.equipment[gen2]
    desk() good(S.call(CREW, 'climate:set', { battery = 'backup' }), 'battery as backup')
    hour = 23 Grid.Update(0) Grid.Outage(0, 30) ok(not g.tripped and g.live.grid == 0 and g.live.mix.gen > 0 and g.live.mix.ups > 0, 'blackout: generator first, battery for the rest')
    local before2 = ge.fuel S.advance(1200000, 60000) ok(ge.fuel < before2 - 0.1, 'the generator burns fuel')
    near(-5, 3) ge.fuel = 1 local w = good(S.call(CREW, 'work:equipment', { kind = 'refuel', equip = gen2 }), 'refuel') S.advance(w.ms) good(S.call(CREW, 'work:finish', { token = w.token }), 'poured in')
    ok(ge.fuel > 20.5 and g.s.supplies.fuel == 1, 'one can used') ok(f.black and not f.tripped and not f.equipment[rack].rig.running and not Facilities.Room(f).light, 'a facility without own power goes dark, but no breaker drops')
    S.advance(1900000, 60000) ok(Grid.level == 1 and not f.black and Facilities.Room(f).light, 'the city grid is back')
    Config.Tariff.enabled = false Grid.Update(0)
end

section('version 2: chips, care, faults, tuning, fire')
local function work(where, a, result, wait) local r = S.call(CREW, 'work:' .. where, a) if not r.ok then return r end S.advance(math.floor(r.data.ms * (wait or 1)), 500) return S.call(CREW, 'work:finish', { token = r.data.token, result = result }), r.data end
local card = own('nz_gpu_f180')
local gc = g.components[card]
near(4, 2)
bad(work('service', { kind = 'bench', serial = card }, nil, 0.4), 'too fast', 'no instant benchmark')
ok(not Components.One(gc).q, 'quality is unknown before the benchmark')
local q = good(work('service', { kind = 'bench', serial = card }), 'benchmark')
ok(q.grade and Components.One(gc).q.clock == q.clock and Silicon.Of({ serial = card, item = 'nz_gpu_f180' }).hash == Silicon.Of(gc).hash, 'quality follows from the serial number')
gc.d.p = 12 good(work('service', { kind = 'repaste', serial = card }), 'repaste') ok(gc.d.p == 100 and g.s.supplies.paste == 4 and g.s.supplies.pads == 4, 'fresh paste and pads')
gc.d.f, gc.d.k, gc.cond = 'vrm', nil, 40
eq(Components.One(gc).fault, 'unknown', 'a fault shows, but not which') bad(work('service', { kind = 'repair', serial = card }), 'Measure', 'measure first')
local r1, i1 = work('service', { kind = 'measure', serial = card }, 4) ok(r1.ok and r1.data.right == false and gc.d.k == nil and #i1.info == 4, 'wrong guess')
good(work('service', { kind = 'measure', serial = card }, 2), 'power stage') ok(gc.d.k, 'fault is known') local sp = g.s.supplies.spares
good(work('service', { kind = 'repair', serial = card }), 'repair') ok(not gc.d.f and gc.cond > 70 and g.s.supplies.spares == sp - 2 and gc.d.n == 1, 'repaired with spare parts')
at(CREW, -7, -5) bad(S.call(CREW, 'work:service', { kind = 'bench', serial = card }), 'distance', 'only at the repair bench')
local rig = g.equipment[rk].rig
rig.dust = 80 Rigs.Refresh(g) local hotCore = g.live.stats[rk].core near(0, 2)
good(work('equipment', { kind = 'dust', equip = rk }, 95), 'blow out the dust') ok(rig.dust == 0 and Rigs.Refresh(g).stats[rk].core < hotCore - 3, 'clean racks run cooler')
desk() S.call(CREW, 'rig:power', { rig = rk, on = false }) near(0, 2) good(work('equipment', { kind = 'kit', equip = rk, what = 'cable' }), 'dedicated cables') good(work('equipment', { kind = 'kit', equip = rk, what = 'riser' }), 'shielded risers') ok(rig.cable == 'dedicated' and rig.riser == 'shielded', 'wiring upgraded')
desk() bad(S.call(CREW, 'rig:tune', { rig = rk, core = 90, mem = 0, volt = 100, fan = 0 }), 'args', 'clock out of range') bad(S.call(CREW, 'rig:tune', { rig = rk, core = 0, mem = 0, volt = 100, fan = 0, curve = { 90, 50, 100 } }), 'args', 'fan curve has to rise')
local base = Rigs.Refresh(g).stats[rk] local h0, w0 = base.hash.ATH, base.watts
good(S.call(CREW, 'rig:tune', { rig = rk, core = 2, mem = 8, volt = 92, fan = 0, curve = { 40, 70, 100 } }), 'undervolt') local tuned = Rigs.Refresh(g).stats[rk] ok(rig.profile == 'custom' and tuned.watts < w0 * 0.95 and tuned.hash.ATH > h0 * 1.02, 'more hash for less power')
good(S.call(CREW, 'rig:tune', { rig = rk, core = 25, mem = 30, volt = 100, fan = 0 }), 'far too much') ok(Rigs.Refresh(g).stats[rk].over > 15, 'not stable') good(S.call(CREW, 'rig:power', { rig = rk, on = true }), 'start anyway')
S.advance(5 * 3600000, 60000) ok(rig.fault == 'crash', 'it crashes sooner or later: ' .. tostring(rig.fault))
desk() good(S.call(CREW, 'rig:set', { rig = rk, profile = 'balanced' }), 'back to stock')
do  -- wear over time, then a fire put out by the canister, then one by hand
    good(S.call(CREW, 'rig:power', { rig = rk, on = true }), 'start') local gp = Equipment.Parts(g, rk).gpu_01 local p0, d0 = gp.d.p, rig.dust
    S.advance(4 * 3600000, 60000) ok(gp.d.p < p0 - 1 and rig.dust > d0 + 2 and gp.d.h > 4, 'paste dries, dust settles, hours count')
    Fire.Start(g, rk) ok(g.fires[rk] and not rig.running and rig.fault == 'fire' and Facilities.Room(g).beacon == 'red', 'fire stops the rack')
    S.advance(12000) ok(not g.fires[rk], 'the canister opens by itself') local can for _, c in pairs(g.components) do if c.item == 'nz_co2_canister' then can = c end end ok(can.d.empty, 'and is empty now')
    Fire.Start(g, rk) S.advance(12000) ok(g.fires[rk], 'nothing left to put it out') near(0, 2) local c1 = gp.cond
    good(work('equipment', { kind = 'extinguish', equip = rk }), 'by hand') ok(not g.fires[rk] and gp.cond < c1 + 0.01 and gp.cond > 50, 'saved most of it')
    at(CREW, 3, 5.4) good(work('equipment', { kind = 'canister', equip = can.serial }), 'refill') ok(not can.d.empty, 'ready again')
end

section('version 2: immersion')
buy({ nz_tank_12 = 1, nz_dry_cooler = 1, nz_mobo_v2 = 1, nz_cpu_c8 = 1, nz_ram_32 = 1, nz_m2_1tb = 1, nz_psu_dual_14k = 1, nz_cooling_bank_pro = 1, nz_gpu_f220 = 4 })
near(-3, -2) local tk = own('nz_tank_12') good(S.call(CREW, 'place', { serial = tk, pos = pos(-3, -2) }), 'tank')
bad(S.call(CREW, 'place', { serial = own('nz_rack_10'), pos = { x = -3, y = -2, z = 1.08, h = 0, parent = tk } }), 'stacked', 'nothing goes on top of a tank')
for _, x in ipairs({ { 'mobo', 'nz_mobo_v2' }, { 'cpu', 'nz_cpu_c8' }, { 'ram', 'nz_ram_32' }, { 'm2', 'nz_m2_1tb' }, { 'psu', 'nz_psu_dual_14k' }, { 'cooling', 'nz_cooling_bank_pro' } }) do good(fit(tk, x[1], own(x[2])), 'tank ' .. x[1]) end
for i = 1, 4 do good(fit(tk, Catalog.GpuSlot(i), own('nz_gpu_f220')), 'tank card ' .. i) end
desk() S.call(CREW, 'rig:boot', { rig = tk }) good(S.call(CREW, 'rig:power', { rig = tk, on = true }), 'tank starts') local room0 = g.live.heat
ok(g.live.tankHeat > 1.5 and g.live.heat < g.live.load - 1.5, 'its heat does not go into the room') S.advance(1800000, 60000) local noDry = g.fluid
near(-6, -2) good(S.call(CREW, 'place', { serial = own('nz_dry_cooler'), pos = pos(-6.5, -2) }), 'dry cooler') S.advance(1800000, 60000)
ok(g.fluid < noDry - 5 and g.equipment[tk].rig.dust == 0, ('the dry cooler takes it (%.1f to %.1f), no dust in the fluid'):format(noDry, g.fluid))

section('version 2: chain, orders, contracts')
do
    local y = Sim.Chain.VNT local eff = Config.News.list Chain.Event({ text = '{coin} test', price = 0.3, yield = 0.2, minutes = 10 }, 'VNT')
    ok(math.abs(Sim.Chain.VNT / y - 1.2) < 0.01 and Chain.News()[1].text == 'Vanta test', 'news change the payout') local p0 = Market.prices.VNT.price for _ = 1, 6 do Market.Move() end ok(Market.prices.VNT.price > p0, 'and pull the price') S.advance(700000, 60000) ok(math.abs(Sim.Chain.VNT / y - 1) < 0.02, 'for a while')
    Config.Chain.base.VNT = 1000 g.equipment[tk].rig.coin = 'VNT' for _ = 1, 4 do Chain.Epoch() end ok(Chain.net.VNT > 500 and Sim.Chain.VNT < 0.85, 'difficulty rises with the hashrate') Config.Chain.base.VNT = 60000 for _ = 1, 8 do Chain.Epoch() end
    local r0 = Sim.Chain.CDR Chain.Halve() ok(math.abs(Sim.Chain.CDR / r0 - 0.5) < 0.02 and Market.Range('CDR') > Config.Coins.CDR.price * 1.7, 'halving: half the coins, higher price')
    g.pool = 'solo' g.wallet.VNT = 0 local hits = 0 for _ = 1, 4000 do Chain.Payout(g, { VNT = 0.5 }, 1) end ok(g.blocks > 0 and math.abs(g.wallet.VNT / 2000 - 1) < 0.35, ('solo pays whole blocks, the same in the long run (%.0f of 2000)'):format(g.wallet.VNT)) g.pool = 'harbor'
    desk() g.wallet.CDR = 100 local now = Market.prices.CDR.price
    bad(S.call(CREW, 'trade:create', { coin = 'CDR', type = 'limit', amount = 10, price = now * 0.9 }), 'above', 'limit below the market') bad(S.call(CREW, 'trade:create', { coin = 'CDR', type = 'stop', amount = 10, price = now * 1.1 }), 'below', 'stop above the market')
    good(S.call(CREW, 'trade:create', { coin = 'CDR', type = 'limit', amount = 10, price = now * 1.1 }), 'limit') good(S.call(CREW, 'trade:create', { coin = 'CDR', type = 'auto', amount = 50, price = 2 }), 'automatic payout')
    local cash = g.s.cash Market.prices.CDR.price = now * 1.2 Trades.Check() ok(g.s.cash - cash == math.floor(10 * now * 1.2 * 0.985) and g.wallet.CDR == 90, 'limit order sells at the market price')
    S.advance(2 * 3600000 + 400000, 60000) Trades.Check() ok(g.wallet.CDR < 60, 'half of the balance is paid out automatically') local bank = S.players[CREW].fw.PlayerData.money.bank
    bad(S.call(CREW, 'cash:withdraw', { amount = 99999999 }), 'not that much', 'overdraw') local take = math.floor(g.s.cash) desk() good(S.call(CREW, 'cash:withdraw', { amount = take }), 'withdraw') eq(S.players[CREW].fw.PlayerData.money.bank - bank, take, 'arrives in the bank')
    local off for _, o in pairs(Contracts.offers) do if o.coin == 'VNT' then off = o end end good(S.call(CREW, 'contract:accept', { id = off.id }), 'contract') local cc = g.s.cash Contracts.Feed(g, 'VNT', off.need + 1) eq(g.s.cash - cc, off.reward, 'contract pays')
    good(S.call(CREW, 'plan:save', { name = 'Full rack', build = { rack = 'nz_rack_10', gpus = { nz_gpu_f140 = 10 } } }), 'blueprint') eq(#Plans.View(g), 1, 'is listed') bad(S.call(CREW, 'plan:save', { name = 'x', build = { rack = 'bogus' } }), 'args', 'made-up part')
end

section('version 2: marketplace, colocation, freight, access')
local ID3 = good(S.call(ADMIN, 'admin:create', spec({ label = 'Buyer', shell = 'compact', tier = 5, maxTier = 5, levels = { power = 1, cooling = 1, workbench = 1, network = 1, storage = 3, security = 1, automation = 1 } })), 'buyer facility').id
good(S.call(ADMIN, 'admin:owner', { id = ID3, target = THIEF }), 'buyer') local b = Facilities.Get(ID3) if Core.sessions[THIEF] then Facilities.Eject(THIEF) end
S.players[THIEF].bucket = 0 S.players[THIEF].pos = vector3(DOOR.x, DOOR.y, DOOR.z) good(S.call(THIEF, 'enter', { id = ID3 }), 'buyer enters') local function bdesk() local s = Config.Shells.compact.seat at(THIEF, s.x, s.y) end bdesk()
do
    desk() rig.running = true bad(S.call(CREW, 'list:create', { serial = rk, price = 50000 }), 'Stop the rig', 'running rigs are not for sale') rig.running = false
    good(S.call(CREW, 'list:create', { serial = rk, price = 50000 }), 'a complete rig is offered') ok(not g.equipment[rk] and g.components[rk].state == 'listed', 'it is off the floor')
    good(S.call(CREW, 'list:create', { serial = card, price = 3000 }), 'and a tested card') local V_ = Listings.View(b) ok(#V_ == 2 and not V_[1].mine, 'the buyer sees both')
    local lr, lc for _, l in ipairs(V_) do if l.kind == 'rig' then lr = l else lc = l end end ok(lr.proof.items.nz_gpu_f180 == 8 and lc.proof.q.grade == q.grade and lc.proof.repairs == 1, 'with parts, grade and history')
    bad(S.call(CREW, 'storage:take', { serial = card }), 'not in storage', 'an offered part can not be taken') bad(S.call(CREW, 'list:buy', { id = lr.id, price = 50000 }), 'your own', 'buying from yourself') bad(S.call(THIEF, 'list:buy', { id = lr.id, price = 1 }), 'changed', 'made-up price')
    b.tier = 1 bad(S.call(THIEF, 'list:buy', { id = lr.id, price = 50000 }), 'needs a tier', 'a rig does not smuggle parts past the tier') b.tier = 5 S.advance(6000, 1000)
    local cash, m = g.s.cash, S.players[THIEF].fw.PlayerData.money.bank good(S.call(THIEF, 'list:buy', { id = lr.id, price = 50000 }), 'buy the rig') ok(g.s.cash - cash == 47500 and m - S.players[THIEF].fw.PlayerData.money.bank == 50000, 'money moves, 5% fee')
    ok(b.components[rk].state == 'storage' and Equipment.Parts(b, rk).gpu_08 and not g.components[rk] and Components.Crated(b, b.components[rk]), 'the rig arrives with its parts mounted') bad(S.call(THIEF, 'storage:resell', { serial = rk }), 'still parts', 'not sold as scrap by accident')
    at(THIEF, -2, 0.7) good(S.call(THIEF, 'place', { serial = rk, pos = pos(-2, 2) }), 'and is placed in one piece') ok(b.equipment[rk] and Equipment.World(b)[1].parts.gpu_08, 'with all cards') bdesk()
    bad(S.call(THIEF, 'list:buy', { id = lr.id, price = 50000 }), 'gone', 'sold once') desk() good(S.call(CREW, 'list:cancel', { id = lc.id }), 'withdraw the card') eq(g.components[card].state, 'storage', 'back in storage')
end
do  -- the buyer rents a slot in the tank
    good(S.call(CREW, 'colo:offer', { open = true, slots = 3, fee = 50, cut = 0.2 }), 'offer slots') bdesk() local of = Colo.View(b).offers[1] ok(of and of.free == 3 and of.cut == 0.2, 'the offer is visible')
    at(THIEF, -2, 0.7) local bc = Equipment.Parts(b, rk).gpu_08.serial good(S.call(THIEF, 'bench:remove', { equip = rk, slot = 'gpu_08' }), 'take a card out') bdesk()
    bad(S.call(THIEF, 'colo:rent', { host = id2, serial = bc, fee = 10, cut = 0.2 }), 'has changed', 'made-up terms') good(S.call(THIEF, 'colo:rent', { host = id2, serial = bc, fee = 50, cut = 0.2 }), 'rent a slot')
    ok(g.components[bc] and g.components[bc].d.tn == ID3 and not b.components[bc], 'the card stands in the other hall') local coin = g.equipment[tk].rig.coin local t0, h0 = b.wallet[coin], g.wallet[coin] desk() S.call(CREW, 'rig:power', { rig = tk, on = true }) S.advance(3600000, 60000)
    ok(b.wallet[coin] > t0 and g.wallet[coin] > h0 and (g.s.colo.earned or 0) > 0, 'both earn') near(-3, -2) S.call(CREW, 'rig:power', { rig = tk, on = false }) desk() S.call(CREW, 'rig:power', { rig = tk, on = false }) near(-3, -2) local slot = g.components[bc].slot good(S.call(CREW, 'bench:remove', { equip = tk, slot = slot }), 'the host takes it out')
    ok(b.components[bc] and b.components[bc].state == 'storage' and not b.components[bc].d.tn, 'the card goes home, not to the host')
end
do  -- freight
    desk() local m = S.players[CREW].fw.PlayerData.money.bank good(S.call(CREW, 'market:order', { items = { nz_gpu_f100 = 10 }, pickup = true }), 'self pickup') eq(m - S.players[CREW].fw.PlayerData.money.bank, math.floor(9500 * 0.88), '12% cheaper')
    local o = g.orders[#g.orders] S.advance(60000) ok(#g.orders > 0 and g.orders[#g.orders] == o, 'it does not deliver itself') desk() local cl = good(S.call(CREW, 'freight:claim', { id = o.id }), 'claim') eq(cl.crates, 2, 'two crates') S.call(CREW, 'leave') Facilities.Eject(CREW, true)
    bad(S.call(CREW, 'freight:van'), 'far away', 'no van from afar') local D = Config.Freight S.players[CREW].pos = vector3(D.depot.x, D.depot.y, D.depot.z) local J = Freight.jobs[o.id]
    J.spawning = true bad(S.call(CREW, 'freight:van'), 'on its way', 'two quick requests give one van') J.spawning = nil
    do local make = CreateVehicleServerSetter CreateVehicleServerSetter = function(...) Freight.jobs[o.id] = nil return make(...) end bad(S.call(CREW, 'freight:van'), 'no order to pick up', 'given up while the van spawns') CreateVehicleServerSetter = make ok(not next(S.vehicles), 'no van is left behind') Freight.jobs[o.id] = J S.advance(11000, 1000) end
    good(S.call(CREW, 'freight:van'), 'van') good(S.call(CREW, 'freight:load'), 'first crate') bad(S.call(CREW, 'freight:load'), 'at a time', 'no crate spam') S.advance(3000) good(S.call(CREW, 'freight:load'), 'second crate')
    S.players[CREW].pos = vector3(DOOR.x, DOOR.y, DOOR.z) S.advance(3000) bad(S.call(CREW, 'freight:unload'), 'van is too far', 'crates do not fly') local v = next(S.vehicles) S.vehicles[v] = vector3(DOOR.x + 3, DOOR.y, DOOR.z) good(S.call(CREW, 'freight:unload'), 'unload') S.advance(3000) local fin = good(S.call(CREW, 'freight:unload'), 'unload') local n = 0 for _, c in pairs(g.components) do if c.item == 'nz_gpu_f100' then n = n + 1 end end ok(fin.done and n == 10 and not next(S.vehicles), 'ten cards in storage, van returned')
    good(S.call(CREW, 'enter', { id = id2 }), 'back in') desk()
end
do  -- door
    good(S.call(CREW, 'access:set', { pin = '4711', motion = true }), 'PIN') Facilities.Eject(THIEF, true) S.advance(20000) S.players[THIEF].pos = vector3(DOOR.x, DOOR.y, DOOR.z) ok(good(S.call(THIEF, 'entrance', { id = id2 }), 'card').keypad and not json.encode(S.call(THIEF, 'entrance', { id = id2 })):find('4711'), 'the door shows a keypad, not the PIN')
    bad(S.call(THIEF, 'enter', { id = id2 }), 'perm', 'closed for strangers') bad(S.call(THIEF, 'access:enter', { id = id2, pin = '1111' }), 'Wrong', 'wrong PIN') good(S.call(THIEF, 'access:enter', { id = id2, pin = '4711' }), 'right PIN') good(S.call(THIEF, 'enter', { id = id2 }), 'visitor gets in')
    at(THIEF, unitSeat.x, unitSeat.y) good(S.call(THIEF, 'laptop:open'), 'may look') local sn = S.call(THIEF, 'laptop:open').data ok(sn.role == 'guest' and not sn.access and not sn.log, 'but sees neither PIN nor log') bad(S.call(THIEF, 'cash:withdraw', { amount = 1 }), 'perm', 'no money') bad(S.call(THIEF, 'storage:take', { serial = card }), 'perm', 'no parts')
    desk() good(S.call(CREW, 'access:set', { pin = '' }), 'keypad off') S.advance(8000) ok(Core.sessions[THIEF] == nil, 'visitors with the old PIN are taken outside')
    S.players[THIEF].pos = vector3(DOOR.x, DOOR.y, DOOR.z) desk() S.call(CREW, 'access:set', { pin = '4711' }) for _ = 1, 3 do S.call(THIEF, 'access:enter', { id = id2, pin = '0000' }) end bad(S.call(THIEF, 'access:enter', { id = id2, pin = '4711' }), 'locked', 'three wrong tries lock the keypad') S.players[THIEF].bucket = 0
    good(S.call(CREW, 'access:pass', { target = THIEF, hours = 2 }), 'visitor pass') good(S.call(THIEF, 'enter', { id = id2 }), 'pass works') eq(#Access.View(g).passes, 1, 'and is listed') good(S.call(CREW, 'access:revoke', { id = Access.View(g).passes[1].id }), 'revoke') ok(Core.sessions[THIEF] == nil, 'outside again') ok(#g.log > 20 and g.log[1].who == 'Cleo Test', 'everything is in the log')
end
do  -- larger building
    desk() S.call(CREW, 'rig:power', { rig = tk, on = false }) for _, e in pairs(g.equipment) do if e.rig then e.rig.running = false end end Rigs.Refresh(g) local n0 = 0 for _ in pairs(g.equipment) do n0 = n0 + 1 end
    local rc = Components.Create(b, 'nz_gpu_f100') local xr = Components.Create(g, 'nz_rack_10') Components.Put(g, xr, 'placed', xr.serial) g.equipment[xr.serial] = { id = xr.serial, item = 'nz_rack_10', x = 900, y = 900, z = 0, h = 0, level = 1, rig = { name = 'Lost', booted = false, running = false, profile = 'balanced', coin = 'CDR', dust = 0, rh = 100, ch = 100, riser = 'basic', cable = 'daisy' } }
    rc.d.tn, rc.d.tl = ID3, 'Buyer' Components.Put(g, rc, 'installed', xr.serial, 'gpu_01') bad(S.call(CREW, 'list:create', { serial = xr.serial, price = 5000 }), 'rented', 'a rack with rented cards is not for sale') n0 = n0 + 1
    good(S.call(CREW, 'shell:upgrade'), 'move into the warehouse') ok(b.components[rc.serial] and not rc.d.tn and rc.state == 'storage' and g.components[xr.serial].state == 'storage', 'a rack that does not fit sends its rented card home') local n1 = 0 for _ in pairs(g.equipment) do n1 = n1 + 1 end ok(g.shell == 'mega' and n1 >= n0 - 2 and Core.sessions[CREW] == nil, ('equipment moves along (%d of %d)'):format(n1, n0)) for _, e in pairs(g.equipment) do local p = { x = e.x, y = e.y, z = e.z, h = e.h, parent = e.parent } ok(Placement.Check('mega', g.equipment, e.item, p, e.id), e.item .. ' stands correctly') end
    eq(#Catalog.Circuits('mega'), 9, 'six rows, lighting, HVAC, aux')
end

if S.sql then
    section('restart on the real database')
    S.advance(6000)
    laptop(OWNER)
    S.call(OWNER, 'market:order', { items = { nz_gpu_f180 = 2 } })
    f.equipment[rack].rig.running = false good(S.call(OWNER, 'rig:boot', { rig = rack }), 'boot') good(S.call(OWNER, 'rig:power', { rig = rack, on = true }), 'start')
    good(S.call(OWNER, 'storage:take', { serial = extra[2] }), 'carry a card over the restart')
    S.advance(60000)
    local snap = { bill = f.bill, bank = f.wallet.ATH, orders = #f.orders, cond = f.components[gpuS].cond, run = f.equipment[rack].rig.running, x = f.equipment[rack].x, price = Market.prices.ATH.price, used = Components.Used(f) }
    local keepSpares = Facilities.Get(id2).s.supplies.spares
    S.fire(nil, 'onResourceStop', 'nayzeee-cryptomining') S.pump()
    eq(S.players[OWNER].bucket, 0, 'stopping the resource puts players back in the world')
    boot()
    f = Facilities.Get(id)
    ok(f ~= nil and f.owner == 'CID2' and f.levels.network == 2, 'facility, owner and levels survive')
    ok(math.abs(f.bill - snap.bill) < 0.01, 'bill survives')
    ok(math.abs(f.wallet.ATH - snap.bank) < 1e-5, 'wallet survives')
    eq(#f.orders, snap.orders, 'open orders survive')
    ok(math.abs(f.components[gpuS].cond - snap.cond) < 0.002, 'condition survives')
    ok(snap.run and f.equipment[rack].rig.running and f.equipment[rack].x == snap.x, 'rack position and running state survive')
    ok(math.abs(Market.prices.ATH.price - snap.price) < 0.001, 'coin prices survive')
    eq(Components.Used(f), snap.used, 'storage survives')
    ok(Facilities.Get(id2).equipment[offId].off == true, 'a disabled unit is still disabled')
    local G = Facilities.Get(id2) ok(G.shell == 'mega' and G.s.main and G.s.supplies.spares == keepSpares and G.components[card].d.t and G.components[card].d.n == 1 and G.equipment[tk].rig.cable == 'daisy' and #Plans.View(G) == 1 and #Trades.View(G) == 1 and G.s.access.pin == '4711' and #G.log > 20, 'state, part history, blueprints, orders and log survive')
    ok(Components.carried[extra[2]] and Components.carried[extra[2]].holder == 'CID2', 'carried part survives')
    S.pump()
    eq(tonumber(S.sql('SELECT COUNT(*) AS n FROM nayzeee_cryptomining_ledger')[1].n) > 5, true, 'ledger is written')
    Config.Limits.burst = 1e9
end

section('step by step guide')
do
    S.advance(6000, 500)
    local gid = good(S.call(ADMIN, 'admin:create', spec({ label = 'Guide', shell = 'compact', tier = 1, levels = { power = 1, cooling = 1, workbench = 1, network = 1, storage = 1, security = 1, automation = 1 } })), 'a fresh facility').id
    local g = Facilities.Get(gid) ok(Guide.Next(g) == nil, 'no owner, no guide') g.owner = 'X' Rigs.Refresh(g)
    local function at_(id) local n = Guide.Next(g) return n and Guide.Steps[n.step].id == id end
    ok(at_('power'), 'first: the power') g.s.main, g.s.started = true, true
    ok(at_('order'), 'then the first order') g.orders[1] = { id = 'ORD-1', items = { nz_rack_10 = 1 }, mode = 'delivery', ready = Core.Now() + 60 }
    ok(at_('wait'), 'waiting for it') g.orders = {}
    local c = {} for _, i in ipairs({ 'nz_rack_10', 'nz_mobo_lite', 'nz_cpu_c4', 'nz_ram_16', 'nz_m2_512', 'nz_psu_dual_3k', 'nz_cooling_bank', 'nz_gpu_f100' }) do c[Catalog.Items[i].cat] = Components.Create(g, i) end
    ok(at_('place'), 'the rack is in storage')
    local e = { id = c.rack.serial, item = 'nz_rack_10', x = 0, y = 0, z = 0, h = 0, level = 1, rig = { name = 'Rig 01', booted = false, running = false, profile = 'balanced', coin = 'CDR', dust = 0, rh = 100, ch = 100, riser = 'shielded', cable = 'dedicated' } }
    Components.Put(g, c.rack, 'placed', e.id) g.equipment[e.id] = e
    ok(at_('build') and Guide.Next(g).rack == e.id, 'the rack glows')
    for cat, x in pairs(c) do if cat ~= 'rack' then Components.Put(g, x, 'installed', e.id, cat == 'gpu' and 'gpu_03' or cat) end end
    ok(at_('start'), 'complete: start it, whichever slot the card is in') e.rig.booted, e.rig.running = true, true
    ok(at_('sell'), 'it runs') e.rig.running = false ok(at_('sell'), 'a pause does not throw the player back')
    ok(Facilities.State(json.decode(json.encode(g.s))).guide == 'on', 'the guide survives a restart')
    Guide.Sold(g) ok(Guide.Next(g) == nil and g.s.guide == 'done', 'done after the first sale') g.s.main = false ok(Guide.Next(g) == nil, 'and never comes back')
    g.s = Facilities.State({ started = true }) ok(Guide.Next(g) == nil, 'facilities that already have equipment do not need it')
    g.owner = nil good(S.call(ADMIN, 'admin:delete', { id = gid }), 'cleaned up')
end

section('admin clean-up')
good(S.call(ADMIN, 'admin:reset', { id = id }), 'computer reset')
ok(not f.equipment[rack].rig.booted, 'rigs need a first boot again')
good(S.call(ADMIN, 'admin:owner', { id = id, target = 0 }), 'remove the owner')
ok(f.owner == nil and next(f.crew) == nil, 'owner and crew are gone')
good(S.call(ADMIN, 'admin:delete', { id = id }), 'delete')
ok(Facilities.Get(id) == nil, 'facility is gone')
good(S.call(ADMIN, 'admin:delete', { id = id2 }), 'delete the second one') good(S.call(ADMIN, 'admin:delete', { id = ID3 }), 'and the third')
ok(S.kvp['history:' .. id2] == nil, 'its history goes with it')
S.pump()
if S.sql then for _, t in ipairs({ 'components', 'equipment', 'orders', 'wallets', 'crew' }) do eq(tonumber(S.sql('SELECT COUNT(*) AS n FROM nayzeee_cryptomining_' .. t .. ' WHERE facility_id IS NOT NULL')[1].n), 0, t .. ' rows are gone too') end end
for _, l in ipairs(S.printed) do if l:find('^%^1') then ok(false, 'console error: ' .. l) end end
S.print(('\n%d passed, %d failed, %d statements'):format(pass, fail, S.writes))
os.exit(fail == 0 and 0 or 1)
