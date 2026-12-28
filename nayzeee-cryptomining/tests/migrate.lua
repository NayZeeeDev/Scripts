--[[ Moves a database of the earlier nz_grid resource on a real MariaDB:
     CRYPTOMINING_DB="socket;empty database;user" lua5.4 tests/migrate.lua <resource dir> ]]
local ROOT = arg[1] or '.'
package.path = ROOT .. '/tests/?.lua;' .. package.path
local S = require('stubs')
assert(S.sql, 'needs CRYPTOMINING_DB')
local pass, fail = 0, 0
local function ok(c, m) if c then pass = pass + 1 else fail = fail + 1 S.print('  FAIL ' .. m) end end
local NEW, OLD, TYPO = 'nayzeee_cryptomining_', 'nz_grid_', 'nayzeee_cryptominig_'
local function n(t) return tonumber(S.sql('SELECT COUNT(*) AS n FROM `' .. t .. '`')[1].n) end
S.sql('SET FOREIGN_KEY_CHECKS = 0')
for _, t in ipairs({ 'facilities', 'crew', 'components', 'equipment', 'orders', 'wallets', 'prices', 'ledger', 'records', 'logs', 'meta' }) do S.sql('DROP TABLE IF EXISTS ' .. NEW .. t) S.sql('DROP TABLE IF EXISTS ' .. OLD .. t) S.sql('DROP TABLE IF EXISTS ' .. TYPO .. t) end
S.sql('SET FOREIGN_KEY_CHECKS = 1')
for sql in io.open(ROOT .. '/tests/fixtures/nz_grid.sql'):read('a'):gsub('%-%-[^\n]*', ''):gmatch('[^;]+') do if sql:find('%S') then S.sql(sql) end end
local lv = '{"power":3,"cooling":2,"workbench":1,"network":1,"storage":3,"security":1,"automation":1}'
for i = 1, 3 do S.sql("INSERT INTO nz_grid_facilities (id, label, shell, price, tier, entrance, owner, owner_name, levels, bill, temp) VALUES (?, ?, 'industrial', 1000, 3, '{\"x\":100,\"y\":200,\"z\":30,\"h\":90}', ?, 'Otto', ?, 123.45, 24.5)", { i * 7, 'Dock ' .. i, 'CID2', lv }) end
S.sql("INSERT INTO nz_grid_crew VALUES (7, 'CID3', 'Cleo', '{\"rigs\":true}', 1)")
for _, r in ipairs({ { 'RCK-AAAAAAAAA', 'nz_rack_10', 'placed', 'RCK-AAAAAAAAA', '' }, { 'GPU-BBBBBBBBB', 'nz_gpu_f140', 'installed', 'RCK-AAAAAAAAA', 'gpu_01' }, { 'GPU-CCCCCCCCC', 'nz_gpu_f140', 'storage', '', '' } }) do
    S.sql("INSERT INTO nz_grid_components (serial, facility_id, item, cond, state, equip_id, slot) VALUES (?, 7, ?, 81.5, ?, NULLIF(?, ''), NULLIF(?, ''))", r) end
S.sql("INSERT INTO nz_grid_equipment VALUES ('RCK-AAAAAAAAA', 7, 'nz_rack_10', 1, 2, 0, 90, NULL, '{\"name\":\"Rig 01\",\"booted\":true,\"running\":true,\"profile\":\"eco\",\"coin\":\"VNT\"}')")
S.sql("INSERT INTO nz_grid_orders VALUES ('ORD-DDDDDDDDD', 7, '{\"nz_gpu_f180\":2}', 9200, 'CID2', 1760000000, 1760009999)")
S.sql("INSERT INTO nz_grid_wallets VALUES (7, 'VNT', 12.5)") S.sql("INSERT INTO nz_grid_prices VALUES ('VNT', 91.5, '[90,91.5]', 1760000000)")
local M = {}
do local e = setmetatable({}, { __index = function(_, k) return function(v) M[k] = v return function() end end end }) assert(loadfile(ROOT .. '/fxmanifest.lua', 't', e))() end
local function boot() S.net, S.threads, S.client = {}, {}, {} for _, l in ipairs({ M.shared_scripts, M.server_scripts }) do for _, f in ipairs(l) do if f:sub(1, 1) ~= '@' then assert(loadfile(ROOT .. '/' .. f))() end end end S.pump() S.advance(2000) end
boot()
ok(Schema.migrated == OLD, 'the old tables were found')
for _, t in ipairs({ 'facilities', 'crew', 'components', 'equipment', 'orders', 'wallets', 'prices' }) do ok(n(NEW .. t) >= n(OLD .. t) and n(OLD .. t) > 0, t .. ' moved, old rows kept') end
local f = Facilities.Get(7)
ok(f and f.owner == 'CID2' and f.levels.power == 3 and math.abs(f.bill - 123.45) < .01 and f.crew.CID3 and f.crew.CID3.accepted, 'facility, owner, levels, bill and crew')
ok(f.equipment['RCK-AAAAAAAAA'].rig.name == 'Rig 01' and f.equipment['RCK-AAAAAAAAA'].rig.profile == 'eco' and Equipment.Parts(f, 'RCK-AAAAAAAAA').gpu_01.cond == 81.5, 'rack, rig settings and mounted card')
ok(f.equipment['RCK-AAAAAAAAA'].rig.running, 'a running rig keeps running')
ok(f.wallet.VNT == 12.5 and Market.prices.VNT.price == 91.5 and #f.orders == 1, 'wallet, prices and open order')
S.sql("UPDATE nayzeee_cryptomining_facilities SET label = 'Renamed' WHERE id = 7") S.sql("DELETE FROM nayzeee_cryptomining_facilities WHERE id = 21")
boot()
ok(Facilities.Get(7).label == 'Renamed' and not Facilities.Get(21) and Facilities.Get(14), 'the next start does not copy again')
-- the first release of version 2 had a letter missing in its name. Its data is newer than nz_grid
S.sql('SET FOREIGN_KEY_CHECKS = 0') for _, t in ipairs({ 'facilities', 'crew', 'components', 'equipment', 'orders', 'wallets', 'prices', 'ledger', 'records', 'logs', 'meta' }) do S.sql('DROP TABLE IF EXISTS ' .. NEW .. t) end S.sql('SET FOREIGN_KEY_CHECKS = 1')
for _, sql in ipairs(Schema.Create()) do S.sql((sql:gsub('cryptomining', 'cryptominig'))) end
S.sql("INSERT INTO nayzeee_cryptominig_facilities (id, label, shell, price, tier, entrance, owner, owner_name, levels, state) VALUES (3, 'Newer hall', 'mega', 1000, 4, '{\"x\":1,\"y\":2,\"z\":3,\"h\":0,\"r\":5}', 'CID9', 'Nora', ?, '{\"started\":true,\"main\":true,\"cash\":777,\"supplies\":{\"air\":4}}')", { lv })
S.sql("INSERT INTO nayzeee_cryptominig_components (serial, facility_id, item, cond, state) VALUES ('GPU-ZZZZZZZZZ', 3, 'nz_gpu_f180', 66, 'storage')")
S.sql("INSERT INTO nayzeee_cryptominig_logs (facility_id, at, who, kind, text) VALUES (3, 1760000000, 'Nora', 'door', 'Hello')")
S.sql("INSERT INTO nayzeee_cryptominig_meta (k, v) VALUES ('economy', ?), ('migrated', 'nz_grid_ at then')", { json.encode((function() local e = Economy.Get() e.general.rate = 77 return e end)()) })
boot()
local h = Facilities.Get(3)
ok(Schema.migrated == TYPO and h and not Facilities.Get(7), 'the misspelled tables are preferred over the oldest ones')
ok(h and h.s.cash == 777 and h.s.supplies.air == 4 and h.s.main and h.components['GPU-ZZZZZZZZZ'].cond == 66 and h.entrance.r == 5, 'state, account, supplies, parts and entrance zone')
ok(Config.Billing.rate == 77 and n(NEW .. 'logs') >= 1 and n(TYPO .. 'facilities') == 1, 'economy panel and log moved, old rows kept')
S.print(('migration: %d passed, %d failed'):format(pass, fail)) os.exit(fail == 0 and 0 or 1)
