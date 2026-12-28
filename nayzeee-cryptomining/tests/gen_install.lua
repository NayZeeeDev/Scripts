--[[ Writes install/* from shared/catalog.lua: lua5.4 tests/gen_install.lua <resource dir> ]]
local ROOT = arg[1] or '.'
Config = {} Bridge = {}
assert(loadfile(ROOT .. '/shared/config.lua'))()
assert(loadfile(ROOT .. '/shared/catalog.lua'))()
local function desc(d) return Catalog.Cat[d.cat].label .. ' for a mining facility' end
local ox, qb, esx = { '-- ox_inventory/data/items.lua\n' }, { '-- qb-core/shared/items.lua (not needed with ox_inventory)\n' }, { '-- plain ESX inventory (not needed with ox_inventory)\nINSERT IGNORE INTO `items` (`name`, `label`, `weight`) VALUES' }
local rows = {}
for _, id in ipairs(Catalog.Order) do
    local d = Catalog.Items[id]
    local place = Catalog.Cat[d.cat].place
    ox[#ox + 1] = ("['%s'] = {\n    label = '%s',\n    weight = %d,\n    stack = false,\n    close = true,\n    description = '%s',%s\n},"):format(id, d.label, d.weight, desc(d), place and "\n    client = { export = 'nayzeee-cryptomining.useItem' }," or '')
    qb[#qb + 1] = ("%s = { name = '%s', label = '%s', weight = %d, type = 'item', image = '%s.png', unique = true, useable = %s, shouldClose = true, description = '%s' },"):format(id, id, d.label, d.weight, id, tostring(place == true), desc(d))
    rows[#rows + 1] = ("('%s', '%s', %d)"):format(id, d.label, math.max(1, math.floor(d.weight / 1000)))
end
esx[#esx + 1] = table.concat(rows, ',\n') .. ';'
for name, t in pairs({ ['ox_inventory_items.lua'] = ox, ['qb_items.lua'] = qb, ['esx_items.sql'] = esx }) do
    local h = io.open(ROOT .. '/install/' .. name, 'w') h:write(table.concat(t, '\n') .. '\n') h:close()
end
DB = {}
assert(loadfile(ROOT .. '/server/schema.lua'))()
local h = io.open(ROOT .. '/sql/install.sql', 'w')
h:write('-- nayzeee-cryptomining. GENERATED from server/schema.lua by tests/gen_install.lua.\n-- The script creates these tables by itself on the first start. This file is only for servers whose\n-- database user may not create tables.\n\n' .. table.concat(Schema.Create(), ';\n\n') .. ';\n')
h:close()
