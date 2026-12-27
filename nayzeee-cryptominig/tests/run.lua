--[[ Headless server test. lua5.4 tests/run.lua <resource dir>
     CRYPTOMINIG_DB="socket;database;user" also runs every statement on a real MariaDB and restarts the server half way. ]]
local ROOT = arg[1] or '.'
package.path = ROOT .. '/tests/?.lua;' .. package.path
local S = require('stubs')
local pass, fail = 0, 0
local function ok(c, msg) if c then pass = pass + 1 else fail = fail + 1 S.print('  FAIL ' .. msg) end end
local function eq(a, b, msg) ok(a == b, ('%s (got %s, want %s)'):format(msg, tostring(a), tostring(b))) end
local function section(t) S.print('== ' .. t) end

local FILES = { 'shared/config.lua', 'shared/catalog.lua', 'shared/props.lua', 'shared/sim.lua', 'shared/placement.lua', 'shared/assembly.lua', 'shared/economy.lua', 'bridge/server.lua', 'server/db.lua', 'server/schema.lua', 'server/core.lua',
    'server/facilities.lua', 'server/components.lua', 'server/equipment.lua', 'server/bench.lua', 'server/rigs.lua', 'server/power.lua', 'server/market.lua', 'server/admin.lua', 'server/main.lua' }
local function boot()
    S.net, S.threads, S.client = {}, {}, {}
    for _, f in ipairs(FILES) do assert(loadfile(ROOT .. '/' .. f))() end
    Config.Limits.burst = 1e9 -- the play-through is faster than a person; limits have their own section
    S.pump()
    for _, c in pairs(Core.Callbacks) do c.opts.realLimit = c.opts.limit c.opts.limit = { 1e9, 1 } end
end
if S.sql then for _, t in ipairs(#S.sql("SHOW TABLES LIKE 'nayzeee_cryptominig_meta'") == 0 and {} or { 'logs', 'records', 'meta', 'ledger', 'prices', 'wallets', 'orders', 'equipment', 'components', 'crew', 'facilities' }) do S.sql('DELETE FROM nayzeee_cryptominig_' .. t) end end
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
bad(S.call(ADMIN, 'admin:create', spec({ label = '<img src=x>' })), 'args', 'markup in a label is refused')

section('buying and entering')
S.players[OWNER].pos = vector3(130, 200, 30)
bad(S.call(OWNER, 'buy', { id = id }), 'distance', 'buying from 30 m away')
S.players[OWNER].pos = vector3(101, 200, 30)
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
bad(mount(OWNER, 'mobo', serials.nz_mobo_lite[1], true), 'too quick', 'finishing instantly')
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

section('running')
laptop(OWNER)
bad(S.call(OWNER, 'rig:power', { rig = rack, on = true }), 'first boot', 'no start before the boot check')
local boot_ = good(S.call(OWNER, 'rig:boot', { rig = rack }), 'boot check')
ok(boot_.pass and #boot_.checks == 9, 'all nine checks pass')
good(S.call(OWNER, 'rig:power', { rig = rack, on = true }), 'start')
ok(math.abs(f.live.load - (0.72 + 0.035 + 0.045 + 0.008 + 0.005 + 0.11 + 0.15)) < 0.002, 'load adds up: ' .. f.live.load)
at(OWNER, -2, 1)
bad(S.call(OWNER, 'move', { equip = rack, pos = pos(-2, 1.5) }), 'Stop the rig', 'powered rigs stay put')
bad(S.call(OWNER, 'bench:remove', { equip = rack, slot = 'gpu_01' }), 'Stop the rig', 'no parts out of a running rig')
local w0, c0 = f.wallet.CDR, f.components[gpuS].cond
S.advance(3600000, 60000)
local mined = f.wallet.CDR - w0
local expect = Sim.CoinsPerHour('CDR', 4 * 38) * (1 - Config.Pools.harbor.fee)
ok(math.abs(mined - expect) / expect < 0.03, ('one hour of coins: %.3f, expected %.3f'):format(mined, expect))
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
bad(S.call(OWNER, 'rig:power', { rig = rack, on = true }), 'tripped', 'overload trips the breaker')
ok(f.tripped and not f.equipment[rack].rig.running, 'everything is off')
bad(S.call(OWNER, 'rig:power', { rig = rack, on = true }), 'Reset the breaker', 'no start on a tripped breaker')
Config.Levels.power[1], gd.kw = cap, gkw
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
local seen for _, c in ipairs(S.client) do if c.n == 'nayzeee-cryptominig:world' then for _, e in ipairs(c.a[1]) do if e.id == rack then seen = e.state end end end end
eq(seen, 'off', 'the room is told when the breaker trips by itself')
Config.Levels.power[1], gd.kw = cap, gkw
good(S.call(OWNER, 'power:reset'), 'reset') good(S.call(OWNER, 'rig:power', { rig = rack, on = true }), 'on again')

section('billing')
f.bill, f.billNext = 6000, os.time() + 30
S.advance(120000, 60000)
ok(f.disconnected and not f.equipment[rack].rig.running, 'unpaid bill above the floor cuts the supply')
bad(S.call(OWNER, 'rig:power', { rig = rack, on = true }), 'disconnected', 'no start without supply')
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
bad(S.call(OWNER, 'infra:upgrade', { key = 'network' }), 'tier first', 'level is capped by the tier')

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
CreateThread(function() _G.source = OWNER S.net['nayzeee-cryptominig:call'][1](777001, 'storage:take', { serial = extra[1] }) end) S.pump()
sold = S.call(OWNER, 'storage:resell', { serial = extra[1] })
S.advance(200, 50)
Inv.Add = realAdd
ok(not sold.ok and Components.carried[extra[1]], 'a part can not be sold while it is being handed over')
good(S.call(OWNER, 'storage:store', { serial = extra[1] }), 'store it back')

section('updates are collected')
S.call(OWNER, 'laptop:open') S.advance(1000) S.client = {}
for _ = 1, 40 do S.call(OWNER, 'rig:set', { rig = rack, coin = f.equipment[rack].rig.coin }) end
S.advance(1000)
local pushes = 0 for _, c in ipairs(S.client) do if c.n == 'nayzeee-cryptominig:push' then pushes = pushes + 1 end end
eq(pushes, 0, 'nothing changed, nothing sent')
for i = 1, 40 do S.call(OWNER, 'rig:set', { rig = rack, coin = i % 2 == 0 and 'CDR' or 'VNT' }) end
S.advance(1000)
pushes = 0 for _, c in ipairs(S.client) do if c.n == 'nayzeee-cryptominig:push' then pushes = pushes + 1 end end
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
        r = S.call(THIEF, nme, { serial = gpuS, equip = rack, rig = rack, slot = 'gpu_05', coin = 'CDR', amount = 1, token = 1234, on = true, key = 'power', pool = 'harbor', item = 'nz_rack_10', target = 3, items = { nz_rack_10 = 1 }, perms = { sell = true }, id = 'MBR-ABCDEFGHJ', pos = pos(1, 1) })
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
    ok(o.admin or o.where or o.facility == nil and (nme == 'laptop:close' or nme == 'bench:cancel'), nme .. ' has a distance check, is admin only, or only ends something')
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
    bad(S.call(CREW, 'equip:toggle', { equip = gen2, on = false }), 'need this supply', 'a generator under load stays on')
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
good(save(function(d) d.items.nz_rack_10 = 1111 d.general.rate = 50 d.coins.CDR.max = 9 d.coins.CDR.price = 8 d.coins.CDR.min = 6 d.items.bogus = 5 end), 'valid values are saved')
ok(Catalog.Items.nz_rack_10.price == 1111 and Config.Billing.rate == 50 and Market.prices.CDR.price <= 9 and Catalog.Items.bogus == nil, 'and used right away')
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

if S.sql then
    section('restart on the real database')
    S.advance(6000)
    laptop(OWNER)
    S.call(OWNER, 'market:order', { items = { nz_gpu_f180 = 2 } })
    S.call(OWNER, 'rig:boot', { rig = rack }) S.call(OWNER, 'rig:power', { rig = rack, on = true })
    good(S.call(OWNER, 'storage:take', { serial = extra[2] }), 'carry a card over the restart')
    S.advance(60000)
    local snap = { bill = f.bill, bank = f.wallet.ATH, orders = #f.orders, cond = f.components[gpuS].cond, run = f.equipment[rack].rig.running, x = f.equipment[rack].x, price = Market.prices.ATH.price, used = Components.Used(f) }
    S.fire(nil, 'onResourceStop', 'nayzeee-cryptominig') S.pump()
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
    ok(Facilities.Get(id2).equipment[offId].off == true and not Facilities.Get(id2).equipment[racks[1]].off, 'a disabled unit is still disabled')
    ok(Components.carried[extra[2]] and Components.carried[extra[2]].holder == 'CID2', 'carried part survives')
    S.pump()
    eq(tonumber(S.sql('SELECT COUNT(*) AS n FROM nayzeee_cryptominig_ledger')[1].n) > 5, true, 'ledger is written')
    Config.Limits.burst = 1e9
end

section('admin clean-up')
good(S.call(ADMIN, 'admin:reset', { id = id }), 'computer reset')
ok(not f.equipment[rack].rig.booted, 'rigs need a first boot again')
good(S.call(ADMIN, 'admin:owner', { id = id, target = 0 }), 'remove the owner')
ok(f.owner == nil and next(f.crew) == nil, 'owner and crew are gone')
good(S.call(ADMIN, 'admin:delete', { id = id }), 'delete')
ok(Facilities.Get(id) == nil, 'facility is gone')
good(S.call(ADMIN, 'admin:delete', { id = id2 }), 'delete the second one')
ok(S.kvp['history:' .. id2] == nil, 'its history goes with it')
S.pump()
if S.sql then for _, t in ipairs({ 'components', 'equipment', 'orders', 'wallets', 'crew' }) do eq(tonumber(S.sql('SELECT COUNT(*) AS n FROM nayzeee_cryptominig_' .. t .. ' WHERE facility_id IS NOT NULL')[1].n), 0, t .. ' rows are gone too') end end
for _, l in ipairs(S.printed) do if l:find('^%^1') then ok(false, 'console error: ' .. l) end end
S.print(('\n%d passed, %d failed, %d statements'):format(pass, fail, S.writes))
os.exit(fail == 0 and 0 or 1)
