--[[ Writes html/mock.js: runs the real server code for a while and saves what it would send to the page.
     lua5.4 tests/gen_mock.lua <resource dir> ]]
local ROOT = arg[1] or '.'
package.path = ROOT .. '/tests/?.lua;' .. package.path
os.getenv = function() return nil end
local S = require('stubs')
for _, f in ipairs({ 'shared/config', 'shared/catalog', 'shared/props', 'shared/sim', 'shared/placement', 'shared/assembly', 'shared/economy', 'bridge/server', 'server/db', 'server/schema', 'server/core', 'server/facilities', 'server/components', 'server/equipment', 'server/bench', 'server/rigs', 'server/power', 'server/market', 'server/admin', 'server/main' }) do assert(loadfile(ROOT .. '/' .. f .. '.lua'))() end
Config.Limits.burst = 1e9
for _, c in pairs(Core.Callbacks) do c.opts.limit = { 1e9, 1 } end
math.randomseed(4)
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
at(seat.x, seat.y)
f.levels.storage = 5 -- room for the whole order while building the scene
local function order(items) call(2, 'market:order', { items = items }) S.advance(1000000, 10000) end
order({ nz_rack_10 = 2, nz_rack_20 = 1, nz_generator_3kw = 1, nz_storage_crate = 1, nz_mobo_v2 = 2, nz_cpu_c8 = 2, nz_ram_32 = 2, nz_m2_1tb = 2, nz_psu_dual_6k = 1, nz_psu_dual_3k = 2, nz_psu_dual_14k = 1, nz_cooling_bank_pro = 1, nz_cooling_bank = 3, nz_aircon_portable = 2, nz_generator_7kw = 1, nz_mobo_lite = 1, nz_cpu_c4 = 1, nz_ram_16 = 1, nz_m2_512 = 1 })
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
S.players[3].pos, S.players[4].pos = vector3(DOOR.x, DOOR.y, DOOR.z), vector3(DOOR.x, DOOR.y, DOOR.z)
call(2, 'crew:invite', { target = 3, perms = { build = true, rigs = true, storage = true } }) f.crew.CID3.accepted = true
call(2, 'crew:invite', { target = 4, perms = { rigs = true } })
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
Rigs.Refresh(f)
local snap = Facilities.Snapshot(f, 2)
-- the same table client/nui.lua sends
local src = io.open(ROOT .. '/client/nui.lua'):read('a')
function GetResourceMetadata() return '1.1.0' end
local static = assert(load(src:match('(local function static%(%).-\nend)') .. '\nreturn static()'))()
local out = { static = static, snapshot = snap, entrance = entrance, admin = call(1, 'admin:list').list, bench = bench, boot = boot, gear = call(1, 'admin:gear', { id = id }), economy = call(1, 'admin:economy') }
local tpl = io.open(ROOT .. '/tests/mock.template.js'):read('a')
local js = json.encode(out)
local h = io.open(ROOT .. '/html/mock.js', 'w')
h:write((tpl:gsub('/%*DATA%*/', function() return js end)))
h:close()
S.print('html/mock.js written, ' .. #js .. ' bytes of data')
