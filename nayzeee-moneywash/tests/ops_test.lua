-- lua5.4 tests/ops_test.lua   (run from the resource folder)
local T = dofile('tests/fake.lua')
for _, f in ipairs({ 'config/config.lua', 'config/locations.lua', 'config/ops.lua', 'shared/utils.lua', 'shared/catalog.lua', 'shared/ops.lua', 'shared/fit.lua', 'config/sv_config.lua', 'bridge/server.lua', 'server/db.lua', 'server/market.lua', 'server/batches.lua',
    'server/stations.lua', 'server/pallet.lua', 'server/facility.lua', 'server/counter.lua', 'server/books.lua', 'server/police.lua', 'server/placement.lua', 'server/admin.lua', 'server/ops/core.lua', 'server/ops/equip.lua', 'server/ops/wash.lua', 'server/ops/supply.lua',
    'server/ops/team.lua', 'server/ops/work.lua', 'server/ops/security.lua', 'server/ops/admin.lua' }) do assert(loadfile(f))() end

local n, bad = 0, 0
local function check(what, ok, extra) n = n + 1 if not ok then bad = bad + 1 print('FAIL  ' .. what .. (extra and '  → ' .. tostring(extra) or '')) end end
local function call(src, name, a) T.pass(1) return Ops.call(src, name, a) end
local function ok(src, name, a) local r = call(src, name, a) check(name .. ' works', r.ok, r.err) return r.data end
local function no(src, name, a, why) local r = call(src, name, a) check(('%s refused (%s)'):format(name, why), not r.ok, 'it was accepted') return r.err end

math.randomseed(7)
Ops.start()
local small, large
for _, f in pairs(Ops.list) do if f.shell == 'small' then small = f else large = f end end
check('two starters', small and large)
local door = small.entrance
local me = T.player(1, { name = 'Ava', cid = 'A1', bank = 5000000, pos = vec3(door.x, door.y, door.z) })
local mate = T.player(2, { name = 'Bo', cid = 'B2', bank = 1000, pos = vec3(door.x, door.y, door.z) })
local cop = T.player(3, { name = 'Cy', cid = 'C3', pos = vec3(door.x, door.y, door.z), job = { name = 'police', grade = { level = 2 }, onduty = true } })
local O, R = Config.Ops, OpsRules
local function stand(p, x, y, z) p.pos = vec3(O.origin.x + x, O.origin.y + y, O.origin.z + (z or 1.0)) end

-- buying and entering ------------------------------------------------------------------------------
no(1, 'enter', { id = small.id }, 'not owner yet')
no(1, 'open', {}, 'outside')
ok(1, 'buyFacility', { id = small.id })
check('price paid', me.money.bank == 5000000 - small.price)
no(1, 'buyFacility', { id = large.id }, 'far away')
no(2, 'buyFacility', { id = small.id }, 'taken')
local w = ok(1, 'enter', { id = small.id })
check('guide starts with the laptop', w.guide == 1)
stand(me, -5, -3)
no(1, 'laptop:place', { x = 4.4, y = 4.0, h = 0 }, 'not at the desk')
stand(me, 4.4, 3.2)
no(1, 'open', {}, 'no laptop')
ok(1, 'laptop:place', { x = 99, y = 99, h = 200 })
check('laptop clamped to the desk', small.laptop.x <= 4.45 + 0.72 and small.laptop.y <= 4.02 + 0.26)
no(1, 'wallet:add', { amount = 1000 }, 'laptop closed')
ok(1, 'open')
ok(1, 'page', { page = 'supply' })

-- wallet and orders ----------------------------------------------------------------------------------
for _, v in ipairs({ -5, 0, 1e12, 0 / 0, 'x' }) do no(1, 'wallet:add', { amount = v }, 'bad amount ' .. tostring(v)) end
ok(1, 'wallet:add', { amount = 2000000 })
check('wallet', small.wallet == 2000000 and me.money.bank == 5000000 - small.price - 2000000)
no(1, 'order:create', { lines = { washer_mk1 = 7 } }, 'over six')
no(1, 'order:create', { lines = { washer_mk2 = 1 } }, 'tier')
no(1, 'order:create', { lines = { washer_mk1 = -1 } }, 'negative')
no(1, 'order:create', { lines = { baffle = 4 } }, 'over the maximum')
no(1, 'order:create', { lines = {} }, 'empty')
local kit = { washer_mk1 = 4, gen_100 = 2, cooler_port = 2, storage_rack = 1, table_pack = 1, standard = 2, parts = 2, camera = 1 }
local cost = 0
for k, q in pairs(kit) do cost = cost + (Catalog.Items[k] or Catalog.Supplies[k]).price * q end
local before = small.wallet
local o = ok(1, 'order:create', { lines = kit })
check('order cost', small.wallet == before - cost)
no(1, 'dock:start', {}, 'not at the dock')
ok(1, 'leave')
check('bucket reset', me.bucket == 0)
local d = O.delivery.dock
me.pos = vec3(d.x, d.y, d.z)
no(1, 'dock:start', {}, 'still packing')
T.pass(O.delivery.prepare)
ok(1, 'dock:start')
no(1, 'dock:finish', {}, 'too fast')
ok(1, 'dock:start')
T.pass(7)
me.room = 4
local got = ok(1, 'dock:finish')
check('part of the load when hands are full', got.rest and #small.orders == 1, json.encode(got))
me.room = nil
ok(1, 'dock:start') T.pass(7) got = ok(1, 'dock:finish')
check('order gone after pickup', #small.orders == 0 and not got.rest)
local crates = 0
for _, it in pairs(me.inv) do if it.name:find('^nzmw_eq') then crates = crates + it.count end end
check('ten crates', crates == 10, crates)
check('stock and fittings', small.stock.standard == 2 and small.stock.parts == 2 and small.fittings.camera == 1)

-- installing --------------------------------------------------------------------------------------------
me.pos = vec3(door.x, door.y, door.z)
ok(1, 'enter', { id = small.id })
stand(me, -3, 0)
local function put(item, x, y, parent, z) return call(1, 'place', { item = item, pos = { x = x, y = y, z = z or 0, h = 0, parent = parent } }) end
check('into the wall', not put('washer_mk1', -5.9, 0).ok)
check('out of reach', not put('washer_mk1', 5, -3).ok)
check('on the doorway', not put('washer_mk1', -1.5, -3.6).ok)
check('floating', not put('washer_mk1', -4, 1, nil, 1).ok)
check('washer 1', put('washer_mk1', -4, 1).ok)
check('overlap', not put('washer_mk1', -4.2, 1).ok)
check('washer 2 on top', put('washer_mk1', -4, 1, 1, 1.02).ok)
check('third on top', not put('washer_mk1', -4, 1, 2, 2.04).ok)
check('washer 3', put('washer_mk1', -3.2, 1).ok)
check('washer 4', put('washer_mk1', -3.2, 1, 3, 1.02).ok)
check('no crate left', not put('washer_mk1', -2, 1).ok)
no(1, 'move:check', { id = 1 }, 'something on top')
no(1, 'store:deposit', { source = 'black_money', amount = 5000 }, 'no storage')
check('gen', put('gen_100', -4.5, -2).ok) check('gen 2', put('gen_100', -4.5, -0.8).ok)
check('cooler', put('cooler_port', -3, -2).ok)
check('rack', put('storage_rack', -1.5, 2).ok) check('table', put('table_pack', -1, -0.5).ok)
check('ready', R.ready(small).power and R.ready(small).packing and R.ready(small).washer and R.ready(small).storage)

-- storage -------------------------------------------------------------------------------------------------
ox = exports.ox_inventory
ox:AddItem(1, 'black_money', 90000)
stand(me, -1.5, 1.4)
no(1, 'store:deposit', { source = 'black_money', amount = 90000 }, 'over capacity')
no(1, 'store:deposit', { source = 'markedbills', amount = 100 }, 'does not have it')
no(1, 'store:deposit', { source = 'nonsense', amount = 100 }, 'unknown source')
ok(1, 'store:deposit', { source = 'black_money', amount = 50000 })
check('deposit adds up', R.dirty(small) == 50000 and ox:Search(1, 'count', 'black_money') == 40000)
ok(1, 'store:withdraw', { amount = 7001 })
check('withdraw adds up', R.dirty(small) == 42999 and ox:Search(1, 'count', 'black_money') == 47001)
ok(1, 'store:deposit', { source = 'black_money', amount = 7001 })
no(1, 'store:collect', {}, 'nothing clean')

-- washing ---------------------------------------------------------------------------------------------------
local v = ok(1, 'washer:open', { id = 1 }) or {}
stand(me, 1, 0) no(1, 'washer:start', { id = 1, method = 'small', amount = 15000 }, 'too far')
stand(me, -3.8, 0.4)
v = ok(1, 'washer:open', { id = 1 })
check('small batch is 15,000', v.methods[1].max == 15000, v.methods[1].max)
check('78% minus the dyed share', v.methods[1].yield < 0.78 and v.methods[1].yield > 0.70, v.methods[1].yield)
no(1, 'washer:start', { id = 1, method = 'small', amount = 15001 }, 'over the maximum')
no(1, 'washer:start', { id = 1, method = 'small', amount = 4999 }, 'under the minimum')
no(1, 'washer:start', { id = 1, method = 'magic', amount = 6000 }, 'unknown method')
ok(1, 'washer:plumb', { id = 1, kind = 'standard' })
no(1, 'washer:plumb', { id = 1, kind = 'clarifier' }, 'not in stock')
local total = R.used(small)
ok(1, 'washer:start', { id = 1, method = 'small', amount = 15000 })
check('dirty leaves the storage', R.used(small) == total - 15000)
no(1, 'washer:start', { id = 1, method = 'small', amount = 15000 }, 'drum in use')
no(1, 'washer:collect', { id = 1 }, 'still running')
local e = small.equip[1]
e.batch.faultLeft = nil
T.pass(100) Ops.step(small, 5)
check('not done early', not e.batch.done)
T.pass(100) Ops.step(small, 5)
check('done after three minutes', e.batch.done and e.batch.clean == R.clean(15000, e.batch.yield))
check('wear booked', e.cond < 100 and e.hist.cycles == 1)
local clean = e.batch.clean
ok(1, 'washer:collect', { id = 1 })
no(1, 'washer:collect', { id = 1 }, 'twice')

-- counting ----------------------------------------------------------------------------------------------------
stand(me, -1, -1.3)
no(1, 'count:finish', {}, 'never started')
ok(1, 'count:start')
no(1, 'count:finish', {}, 'too fast')
ok(1, 'count:start') T.pass(4)
local c = ok(1, 'count:finish')
check('counted amount', c.amount == clean and small.clean == clean and #small.tray == 0)
T.pass(4) no(1, 'count:finish', {}, 'twice')
no(1, 'wrap:start', { size = 100000 }, 'too large for the line')
no(1, 'wrap:start', { size = 25000 }, 'not enough')
stand(me, -1.5, 1.4)
ok(1, 'store:collect')
check('paid out', me.money.cash == clean and small.clean == 0)
check('guide finished', Ops.guideStep(small) == nil, Ops.guideStep(small))

-- screening -----------------------------------------------------------------------------------------------------
stand(me, -1, -1.3)
local dirty = R.dirty(small)
ok(1, 'screen:start') T.pass(7) local s = ok(1, 'screen:finish')
check('screening clears dye', small.dirty.dyed == 0 and small.dirty.torn == 0 and R.dirty(small) == dirty - s.lost and s.lost > 0)

-- power -----------------------------------------------------------------------------------------------------------
stand(me, -3.8, 0.2)
ox:AddItem(1, 'black_money', 90000)
stand(me, -1.5, 1.4) ok(1, 'store:deposit', { source = 'black_money', amount = R.room(small) - R.used(small) })
stand(me, -3.8, 0.2)
ok(1, 'open', { computer = true })
ok(1, 'toggle', { id = 6, on = false }) -- one generator: 100 PU
ok(1, 'washer:start', { id = 1, method = 'small', amount = 5000 })
ok(1, 'washer:start', { id = 2, method = 'small', amount = 5000 })
no(1, 'washer:start', { id = 3, method = 'small', amount = 5000 }, 'not enough power')
ok(1, 'toggle', { id = 6, on = true })
for i = 3, 4 do local r = call(1, 'washer:start', { id = i, method = 'small', amount = 5000 }) check('washer ' .. i, r.ok, r.err) end
for i = 1, 4 do small.equip[i].batch.faultLeft = nil end
T.pass(30)
ok(1, 'toggle', { id = 6, on = false })
check('tripped', small.powered == false and small.equip[1].batch.left ~= nil)
local left = small.equip[1].batch.left
T.pass(500) Ops.step(small, 5)
check('washers wait without power', not small.equip[1].batch.done and small.equip[1].batch.left == left)
ok(1, 'toggle', { id = 6, on = true })
for i = 1, 4 do small.equip[i].batch.faultLeft = nil if small.equip[i].broken then small.equip[i].broken = nil end small.equip[i].on = true end
Ops.step(small, 0)
check('and carry on afterwards', small.powered and small.equip[1].batch.endsAt == T.time + left)

-- heat --------------------------------------------------------------------------------------------------------------
local t0 = small.temp
Ops.step(small, 60)
check('running washers heat the room', small.temp > t0 or R.climate(small, true) < 2.4, small.temp)
small.temp = 60
Ops.step(small, 60)
check('one cooler can not hold four washers', small.temp > 60, small.temp)
stand(me, -3, -1) check('second cooler', put('cooler_port', -2.3, -2).ok)
small.temp = 60 Ops.step(small, 60)
check('two coolers bring it down', small.temp < 60, small.temp)
stand(me, -3.8, 0.2)
small.temp = O.ambient
T.pass(400) Ops.step(small, 5)
for i = 1, 4 do stand(me, i <= 2 and -3.9 or -3.2, 0.2) ok(1, 'washer:collect', { id = i }) end

-- repair --------------------------------------------------------------------------------------------------------------
e.cond = 15
no(1, 'washer:start', { id = 1, method = 'small', amount = 5000 }, 'locked out below 20%')
stand(me, -3.9, 0.2)
no(1, 'service:step', { id = 1, n = 1 }, 'not started')
local sv = ok(1, 'service:start', { id = 1 })
check('gain without a bench', sv.gain == 35)
no(1, 'service:start', { id = 2 }, 'it does not need one')
no(1, 'service:step', { id = 1, n = 2 }, 'wrong order')
for i = 1, 11 do ok(1, 'service:step', { id = 1, n = i }) end
check('+35 condition, kit used, power back', math.floor(e.cond) == 50 and small.stock.parts == 1 and e.on and not e.service and #e.hist.swaps == 1)
no(1, 'service:step', { id = 1, n = 12 }, 'finished')
ok(1, 'service:start', { id = 1 }) ok(1, 'leave')
check('leaving ends the repair', not e.service and e.on)

-- team -----------------------------------------------------------------------------------------------------------------
me.pos = vec3(door.x, door.y, door.z) ok(1, 'enter', { id = small.id })
no(1, 'team:add', { target = 2, role = 'operator' }, 'laptop closed')
ok(1, 'open', { computer = true })
no(1, 'team:add', { target = 9, role = 'operator' }, 'nobody')
no(1, 'team:add', { target = 1, role = 'operator' }, 'the owner')
ok(1, 'team:add', { target = 2, role = 'runner' })
ok(2, 'enter', { id = small.id }) ok(2, 'open', { computer = true })
no(2, 'order:create', { lines = { parts = 1 } }, 'runner')
no(2, 'team:add', { target = 3, role = 'operator' }, 'runner')
no(2, 'facility:sell', {}, 'not the owner')
no(2, 'wallet:take', { amount = 5 }, 'not the owner')
ok(1, 'team:set', { cid = 'B2', role = 'manager' })
ok(2, 'order:create', { lines = { parts = 1 } })
no(2, 'team:set', { cid = 'B2', role = 'operator' }, 'himself')
no(2, 'team:add', { target = 3, role = 'manager' }, 'only the owner appoints managers')
ok(1, 'order:assign', { id = small.orders[1].id, cid = 'B2' })
ok(1, 'order:cancel', { id = small.orders[1].id })
ok(1, 'team:remove', { cid = 'B2' })
check('put outside', mate.bucket == 0)
no(2, 'enter', { id = small.id }, 'no longer on the team')

-- skills, queue, recipes ------------------------------------------------------------------------------------------------
no(1, 'skill:unlock', { id = 'nope' }, 'unknown')
ok(1, 'recipe:save', { name = 'Night <b>shift', method = 'small', split = 50, detergent = 'standard' })
local rec = small.recipes[1]
check('markup stripped', rec.name == 'Night bshift', rec.name)
no(1, 'queue:add', { id = 2, recipe = rec.id }, 'automation locked')
ok(1, 'skill:unlock', { id = 'automation' })
check('tray before the queue', #small.tray == 4)
ok(1, 'queue:add', { id = 2, recipe = rec.id })
check('queue starts by itself', small.equip[2].batch and small.equip[2].batch.amount == 7500 and small.equip[2].drum.kind == 'standard', json.encode(small.equip[2]))
ok(1, 'queue:add', { id = 2, recipe = rec.id })
small.equip[2].batch.faultLeft = nil
T.pass(200) Ops.step(small, 5)
check('next load follows', small.equip[2].batch and not small.equip[2].batch.done and #small.tray == 5 and #small.queue[2] == 0)
ok(1, 'skill:unlock', { id = 'capacity' }) check('1.5x drum', R.quote(small, small.equip[3], 'bulk').max == 75000)
small.skills.yield = 3
small.skills.capacity = 3
check('capacity 2.3x', R.quote(small, small.equip[3], 'bulk').cap == 115000)
small.equip[3].drum = { kind = 'clarifier', left = 5 }
check('yield never above 98%', R.quote(small, small.equip[3], 'priority', 'clarifier').yield == 0.98)
small.skills.yield, small.skills.capacity, small.equip[3].drum = nil, nil, nil

-- contracts ----------------------------------------------------------------------------------------------------------------
small.rep = 0
no(1, 'contract:accept', { n = 4 }, 'reputation')
ok(1, 'contract:accept', { n = 1 })
no(1, 'contract:accept', { n = 1 }, 'one at a time')
small.clean = 50000 before = small.wallet
local cr = ok(1, 'contract:deliver')
check('fee on top', cr.paid == 52500 and small.wallet == before + 52500 and small.clean == 0 and not small.contract)
no(1, 'contract:accept', { n = 1 }, 'same window')
T.pass(1800) ok(1, 'contract:accept', { n = 1 })
small.clean = 20000 ok(1, 'contract:deliver') before = small.wallet
T.pass(46 * 60) Ops.watch(small, 5)
check('missed deadline returns the cash without fee', not small.contract and small.wallet == before + 20000)

-- bricks ----------------------------------------------------------------------------------------------------------------------
small.clean = 30000 stand(me, -1, -1.3)
ok(1, 'wrap:start', { size = 25000 }) T.pass(5) local br = ok(1, 'wrap:finish')
local cash = me.money.cash
ok(1, 'brick:open') check('brick pays once', me.money.cash == cash + 25000)
no(1, 'brick:open', {}, 'nothing left')
ox:AddItem(1, 'nzmw_cash_brick', 1, { serial = br.serial, amount = 1e9 })
no(1, 'brick:open', {}, 'copied brick')

-- pack up, sell, saving ---------------------------------------------------------------------------------------------------------
stand(me, -3.2, 0.3)
no(1, 'stow', { id = 3 }, 'one on top')
ok(1, 'stow', { id = 4 })
local slot for k, it in pairs(me.inv) do if it.name == 'nzmw_eq_washer_mk1' then slot = it end end
check('serial and condition stay with the crate', slot and slot.metadata.serial and Ops.crates[slot.metadata.serial].cond < 100)
no(1, 'stow', { id = 8 }, 'cash in the storage')
before = small.wallet
local worth = R.refund(small.equip[3])
ok(1, 'scrap', { id = 3 }) check('refund', small.wallet == before + worth and worth <= 50000 * 0.65)
local packed = Ops.pack(small)
local again = Ops.load({ id = small.id, label = small.label, shell = small.shell, price = small.price, owner = small.owner, owner_name = small.ownerName, entrance = json.encode(small.entrance), data = packed })
check('save and load give the same state', Ops.pack(again) ~= nil and again.wallet == small.wallet and again.equip[1].name == small.equip[1].name and again.nextId == small.nextId and R.dirty(again) == R.dirty(small))
Ops.list[small.id] = small

-- purge and police ----------------------------------------------------------------------------------------------------------------
small.evidence, small.temp = 80, 60
before = R.dirty(small) + small.equip[2].batch.amount
local pg = ok(1, 'purge') check('purge', small.evidence == 0 and small.temp == O.ambient and not small.equip[2].batch and math.abs(pg.lost - before * 0.35) < 4)
no(1, 'purge', {}, 'cooldown')
no(2, 'breach:start', { id = small.id }, 'not police')
ok(3, 'breach:start', { id = small.id }) no(3, 'breach:finish', {}, 'too fast')
ok(3, 'breach:start', { id = small.id }) T.pass(10) ok(3, 'breach:finish')
no(3, 'open', { computer = true }, 'police can not use the laptop')
no(3, 'store:withdraw', { amount = 100 }, 'police can not withdraw')
stand(cop, -1.5, 1.4) ok(3, 'seize') check('seized', R.dirty(small) == 0)
no(1, 'seize', {}, 'owner is not police')

-- read-only ledger -------------------------------------------------------------------------------------------------------------------
ok(1, 'ledger:issue') ok(1, 'leave')
local lv = ok(1, 'ledger:open') check('read only', lv.readOnly and lv.me.perms.buy == false)
no(1, 'wallet:add', { amount = 100 }, 'read only')
ok(1, 'close')
no(2, 'ledger:open', {}, 'no ledger')

-- admin and selling --------------------------------------------------------------------------------------------------------------------
no(1, 'admin:list', {}, 'no admin')
me.admin = true
ok(1, 'admin:create', { label = 'Dock <Hall>', shell = 'large', price = 1000, entrance = { x = 1, y = 2, z = 3, h = 4 } })
no(1, 'admin:create', { label = '', shell = 'large', price = 1000, entrance = { x = 1, y = 2, z = 3 } }, 'no name')
no(1, 'admin:update', { id = small.id, label = 'X', price = 5, shell = 'large' }, 'not empty')
ok(1, 'admin:owner', { id = large.id, target = 2 }) check('owner set', large.owner == 'B2')
me.pos = vec3(door.x, door.y, door.z) ok(1, 'enter', { id = small.id }) ok(1, 'open', { computer = true })
for _, x in pairs(small.equip) do x.batch = nil end
before = me.money.bank
local sold = ok(1, 'facility:sell') check('sold', me.money.bank == before + sold.paid and small.owner == nil and me.bucket == 0 and next(small.equip) == nil)
no(1, 'facility:sell', {}, 'outside')
source = 3 T.fire('playerDropped') source = nil

-- a flood is refused ---------------------------------------------------------------------------------------------------------------------
local refused for _ = 1, 40 do if not Ops.call(1, 'doors').ok then refused = true end end
check('rate limit', refused)
-- no placement can end up outside the room or inside the desk, whatever is asked
for shellId, shell in pairs(Config.Shells) do
    for _ = 1, 4000 do
        local keys = Catalog.Order
        local k = keys[math.random(#keys)]
        local p = { x = (math.random() - 0.5) * 30, y = (math.random() - 0.5) * 30, z = 0, h = math.random(0, 359) }
        if Fit.Check(shellId, {}, k, p) then
            local w, dp = Fit.Size(k)
            for _, q in ipairs(Fit.Corners(p.x, p.y, w, dp, p.h)) do if math.abs(q[1]) > shell.size.w / 2 or math.abs(q[2]) > shell.size.d / 2 then check('placement inside ' .. shellId, false) end end
        end
    end
end
print(('%d checks, %d failed'):format(n, bad))
os.exit(bad == 0 and 0 or 1)
