--[[
    nayzeee-cryptomining - hardware catalogue
    The key is the inventory item name. Swap `model` to use your own props (then add the size
    and, for racks, the seats in shared/props.lua).

    gpu.hash = MH/s per coin at Balanced, 100% condition.
    maxGpus  = the most graphics cards this part can drive.
]]

Catalog = {}

Catalog.Categories = {
    { id = 'rack',      label = 'Rack', what = 'Holds all parts of one rig. You put it on the floor first.',         icon = 'server',         place = true },
    { id = 'generator', label = 'Generator', what = 'Makes your own power. Needs fuel.', icon = 'plug-circle-bolt', place = true },
    { id = 'mobo',      label = 'Motherboard', what = 'The base board. Every other part plugs into it.',        icon = 'microchip' },
    { id = 'cpu',       label = 'Processor', what = 'Runs the rig. Every rig needs one.',                icon = 'microchip' },
    { id = 'ram',       label = 'Memory', what = 'Every rig needs memory to run.',           icon = 'memory' },
    { id = 'm2',        label = 'System Drive', what = 'Holds the mining software. A faster one earns a bit more.',   icon = 'hard-drive' },
    { id = 'psu',       label = 'Power Supply', what = 'Gives the rig its power. It has to be strong enough for all cards.',  icon = 'plug' },
    { id = 'cooling',   label = 'Rack Fans', what = 'Fans on the back of the rack. They blow the heat away.',       icon = 'fan',            place = true },
    { id = 'gpu',       label = 'Graphics Card', what = 'Does the mining. More and better cards earn more coins.',      icon = 'layer-group' },
    { id = 'aircon',    label = 'Air Cooler', what = 'Cools the whole room.',         icon = 'wind',           place = true },
    { id = 'storage',   label = 'Storage Unit', what = 'More space for parts.',       icon = 'box',            place = true },
    { id = 'drycooler', label = 'Tank Cooler', what = 'Cools the fluid of the liquid cooling tanks.',         icon = 'water',          place = true },
    { id = 'exhaust',   label = 'Exhaust Fan', what = 'Blows warm air out, but lets some dust in.',        icon = 'fan',            place = true, wall = true },
    { id = 'thermostat', label = 'Thermostat', what = 'Lets you choose the room temperature.',        icon = 'temperature-half', place = true, wall = true },
    { id = 'ups',       label = 'Battery Bank', what = 'Saves cheap power and gives it back when power is expensive or gone.',       icon = 'car-battery',    place = true },
    { id = 'solar',     label = 'Solar Power', what = 'Free power while the sun shines.',     icon = 'solar-panel',    place = true, wall = true },
    { id = 'suppression', label = 'Fire Extinguisher', what = 'Puts out one fire by itself.', icon = 'fire-extinguisher', place = true, wall = true },
    { id = 'service',   label = 'Repair Bench', what = 'Check, clean and repair parts here.',       icon = 'screwdriver-wrench', place = true },
    { id = 'tools',     label = 'Tool Chest', what = 'All work is faster. Has a camera that shows hot parts.',         icon = 'toolbox',        place = true },
    { id = 'decor',     label = 'Cable Ramp', what = 'Covers cables on the floor. Only for the looks.',         icon = 'road-barrier',   place = true },
}

-- Filter tabs in the market and in storage
Catalog.Tabs = {
    { id = 'rack', label = 'Racks' }, { id = 'generator', label = 'Generators', cats = { 'generator', 'ups', 'solar' } }, { id = 'mobo', label = 'Boards' }, { id = 'cpu', label = 'Processors' }, { id = 'ram', label = 'Memory' },
    { id = 'm2', label = 'Drives' }, { id = 'psu', label = 'Power supplies' }, { id = 'cooling', label = 'Rack fans' }, { id = 'gpu', label = 'Cards' },
    { id = 'aircon', label = 'Cooling', cats = { 'aircon', 'drycooler', 'exhaust', 'thermostat' } }, { id = 'storage', label = 'More', cats = { 'storage', 'service', 'tools', 'suppression', 'decor' } },
}
Catalog.TabOf = {}
for _, t in ipairs(Catalog.Tabs) do for _, c in ipairs(t.cats or { t.id }) do Catalog.TabOf[c] = t.id end end

-- Consumables. They are counted per facility, not carried: no inventory items are needed for them.
Catalog.Supplies = {
    paste  = { label = 'Thermal paste',       price = 45,  image = 'nz_paste_syringe', desc = 'Keeps one chip cool. Goes dry with time' },
    pads   = { label = 'Thermal pads',        price = 60,  image = 'nz_paste_syringe', desc = 'Needed with paste to refresh a graphics card' },
    air    = { label = 'Compressed air',      price = 35,  image = 'nz_air_can',       desc = 'Cleans the dust out of one rack' },
    spares = { label = 'Spare parts',         price = 180, image = 'nz_parts_crate',   desc = 'Needed to repair broken parts' },
    riser  = { label = 'Card connector kit',  price = 420, image = 'nz_riser_cable',   desc = 'New, stronger card connectors for one rack' },
    cable  = { label = 'Power cable kit', price = 380, image = 'nz_cable_bundle',  desc = 'One power cable per card for one rack' },
    fuel   = { label = 'Fuel can',           price = 90,  image = 'nz_generator_3kw', desc = '20 litres of diesel for a generator' },
    co2    = { label = 'CO2 refill',          price = 650, image = 'nz_co2_canister',  desc = 'Refills a used fire extinguisher' },
}
Catalog.SupplyOrder = { 'paste', 'pads', 'air', 'spares', 'riser', 'cable', 'fuel', 'co2' }

Catalog.Items = {
    -- racks
    nz_rack_10 = { cat = 'rack', label = 'Rack 10', model = 'nz_rack_10', price = 1400, tier = 1, weight = 9000, slots = 10 },
    nz_rack_20 = { cat = 'rack', label = 'Rack 20', model = 'nz_rack_20', price = 2600, tier = 2, weight = 13000, slots = 20 },
    nz_rack_30 = { cat = 'rack', label = 'Rack 30', model = 'nz_rack_30', price = 3900, tier = 3, weight = 17000, slots = 30 },
    -- immersion: works like a rack with its own seats. The heat goes into the fluid and to the dry coolers, not into the room
    nz_tank_12 = { cat = 'rack', label = 'Liquid Cooling Tank', model = 'nz_tank_12', price = 38000, tier = 4, weight = 180000, slots = 12, immersion = true },
    -- generators: extra breaker capacity in kW. litres = tank
    nz_generator_3kw  = { cat = 'generator', label = 'Generator 3 kW',  model = 'nz_generator_3kw',  price = 6500,  tier = 1, weight = 60000, litres = 30, kw = 3.0 },
    nz_generator_7kw  = { cat = 'generator', label = 'Generator 7 kW',  model = 'nz_generator_7kw',  price = 14500, tier = 2, weight = 90000, litres = 60, kw = 7.0 },
    nz_generator_12kw = { cat = 'generator', label = 'Generator 12 kW', model = 'nz_generator_12kw', price = 26000, tier = 3, weight = 140000, litres = 110, kw = 12.0 },
    -- boards
    nz_mobo_lite = { cat = 'mobo', label = 'Motherboard M10', model = 'nz_mobo_v2', price = 520,  tier = 1, weight = 1500, watts = 35, maxGpus = 10 },
    nz_mobo_v2   = { cat = 'mobo', label = 'Motherboard V2',  model = 'nz_mobo_v2', price = 1250, tier = 1, weight = 1800, watts = 50, maxGpus = 30 },
    -- processors: the cooler is in the box. sync = hashrate multiplier
    nz_cpu_c4 = { cat = 'cpu', label = 'C4 Processor', model = 'nz_cpu_chip', price = 240, tier = 1, weight = 60, watts = 45, maxGpus = 10 },
    nz_cpu_c8 = { cat = 'cpu', label = 'C8 Processor', model = 'nz_cpu_chip', price = 680, tier = 1, weight = 60, watts = 80, maxGpus = 30 },
    nz_cpu_c12 = { cat = 'cpu', label = 'C12 Processor', model = 'nz_cpu_chip', price = 1650, tier = 3, weight = 60, watts = 95, maxGpus = 30, sync = 1.02 },
    nz_cpu_c16 = { cat = 'cpu', label = 'C16 Processor', model = 'nz_cpu_chip', price = 3900, tier = 5, weight = 60, watts = 120, maxGpus = 30, sync = 1.045 },
    -- memory
    nz_ram_16 = { cat = 'ram', label = 'Memory 16 GB', model = 'nz_ram_pair', price = 160, tier = 1, weight = 120, watts = 8,  maxGpus = 10 },
    nz_ram_32 = { cat = 'ram', label = 'Memory 32 GB', model = 'nz_ram_pair', price = 340, tier = 1, weight = 120, watts = 12, maxGpus = 30 },
    -- system drives: a faster drive keeps the miner in sync (hashrate multiplier)
    nz_m2_512 = { cat = 'm2', label = 'System Drive 512 GB', model = 'nz_m2_drive', price = 130, tier = 1, weight = 40, watts = 5, sync = 1.0 },
    nz_m2_1tb = { cat = 'm2', label = 'System Drive 1 TB',   model = 'nz_m2_drive', price = 290, tier = 1, weight = 40, watts = 7, sync = 1.015 },
    -- power supplies (sold and fitted as a pair)
    nz_psu_dual_3k  = { cat = 'psu', label = 'Power Supply 3.2 kW', model = 'nz_psu_unit', price = 620,  tier = 1, weight = 5000, supply = 3200 },
    nz_psu_dual_6k  = { cat = 'psu', label = 'Power Supply 6.4 kW', model = 'nz_psu_unit', price = 1350, tier = 2, weight = 6000, supply = 6400 },
    nz_psu_dual_14k = { cat = 'psu', label = 'Power Supply 14 kW',  model = 'nz_psu_unit', price = 2900, tier = 3, weight = 7500, supply = 14000 },
    -- cooling: kW of heat removed. Fits a rack or stands on the floor
    nz_cooling_bank     = { cat = 'cooling', label = 'Rack Fans 3 kW', model = 'nz_cooling_bank', onModel = 'nz_cooling_bank_on', price = 900,  tier = 1, weight = 6000, watts = 110, cool = 3.0 },
    nz_cooling_bank_pro = { cat = 'cooling', label = 'Rack Fans 7 kW', model = 'nz_cooling_bank', onModel = 'nz_cooling_bank_on', price = 2300, tier = 2, weight = 7000, watts = 210, cool = 7.0 },
    -- graphics cards
    nz_gpu_f100 = { cat = 'gpu', label = 'F100 Graphics Card', model = 'nz_gpu_f100', onModel = 'nz_gpu_f100_on', price = 950,  tier = 1, weight = 900,  watts = 180, hash = { CDR = 38, VNT = 30, MRD = 25, ATH = 20 } },
    nz_gpu_f140 = { cat = 'gpu', label = 'F140 Graphics Card', model = 'nz_gpu_f140', onModel = 'nz_gpu_f140_on', price = 2100, tier = 1, weight = 1300, watts = 260, hash = { CDR = 57, VNT = 66, MRD = 54, ATH = 47 } },
    nz_gpu_f180 = { cat = 'gpu', label = 'F180 Graphics Card', model = 'nz_gpu_f180', onModel = 'nz_gpu_f180_on', price = 4600, tier = 2, weight = 1700, watts = 340, hash = { CDR = 78, VNT = 90, MRD = 101, ATH = 108 } },
    nz_gpu_f220 = { cat = 'gpu', label = 'F220 Graphics Card', model = 'nz_gpu_f180', onModel = 'nz_gpu_f180_on', price = 9400, tier = 4, weight = 1900, watts = 430, hash = { CDR = 121, VNT = 136, MRD = 158, ATH = 163 } },
    -- air coolers: stand on the floor and only draw what the room needs right now
    nz_aircon_portable   = { cat = 'aircon', label = 'Portable Air Cooler',   model = 'nz_aircon_portable',   onModel = 'nz_aircon_portable_on',   price = 1900, tier = 1, weight = 28000, watts = 650,  cool = 4.5 },
    nz_aircon_industrial = { cat = 'aircon', label = 'Industrial Air Cooler', model = 'nz_aircon_industrial', onModel = 'nz_aircon_industrial_on', price = 9800, tier = 3, weight = 95000, watts = 2400, cool = 18.0 },
    -- dry coolers take the heat of the immersion tanks outside, exhaust fans the heat of the room (and pull dust in)
    nz_dry_cooler  = { cat = 'drycooler', label = 'Tank Cooler 25 kW', model = 'nz_dry_cooler', onModel = 'nz_dry_cooler_on', price = 16500, tier = 4, weight = 160000, watts = 900, dry = 25.0 },
    nz_exhaust_fan = { cat = 'exhaust', label = 'Exhaust Fan', model = 'nz_exhaust_fan', onModel = 'nz_exhaust_fan_on', price = 1450, tier = 1, weight = 18000, watts = 160, cool = 2.6, dust = 1.25 },
    nz_thermostat  = { cat = 'thermostat', label = 'Thermostat', model = 'nz_thermostat', price = 850, tier = 2, weight = 600 },
    -- stored and own power: kw = what it can deliver, kwh = what it holds
    nz_ups_bank       = { cat = 'ups', label = 'Battery Bank', model = 'nz_ups_bank', onModel = 'nz_ups_bank_on', price = 13500, tier = 3, weight = 190000, kw = 8.0, kwh = 6.0 },
    nz_solar_inverter = { cat = 'solar', label = 'Solar Power 3.2 kW', model = 'nz_solar_inverter', onModel = 'nz_solar_inverter_on', price = 11800, tier = 2, weight = 26000, kw = 3.2 },
    -- service and safety
    nz_co2_canister = { cat = 'suppression', label = 'CO2 Fire Extinguisher', model = 'nz_co2_canister', price = 5200, tier = 2, weight = 60000 },
    nz_repair_bench = { cat = 'service', label = 'Repair Bench', model = 'nz_repair_bench', price = 3600, tier = 1, weight = 70000 },
    nz_tool_chest   = { cat = 'tools', label = 'Tool Chest', model = 'nz_tool_chest', price = 1900, tier = 1, weight = 55000, faster = 0.80 },
    nz_cable_ramp   = { cat = 'decor', label = 'Cable Ramp', model = 'nz_cable_ramp', price = 120, tier = 1, weight = 6000 },
    -- storage units: extra component space
    nz_storage_crate = { cat = 'storage', label = 'Storage Crate', model = 'nz_storage_crate', price = 750, tier = 1, weight = 25000, space = 25 },
}

-- Order in the shop and planner
Catalog.Order = {
    'nz_rack_10', 'nz_rack_20', 'nz_rack_30', 'nz_tank_12', 'nz_generator_3kw', 'nz_generator_7kw', 'nz_generator_12kw', 'nz_ups_bank', 'nz_solar_inverter',
    'nz_mobo_lite', 'nz_mobo_v2', 'nz_cpu_c4', 'nz_cpu_c8', 'nz_cpu_c12', 'nz_cpu_c16', 'nz_ram_16', 'nz_ram_32', 'nz_m2_512', 'nz_m2_1tb',
    'nz_psu_dual_3k', 'nz_psu_dual_6k', 'nz_psu_dual_14k', 'nz_cooling_bank', 'nz_cooling_bank_pro',
    'nz_gpu_f100', 'nz_gpu_f140', 'nz_gpu_f180', 'nz_gpu_f220', 'nz_aircon_portable', 'nz_aircon_industrial', 'nz_exhaust_fan', 'nz_thermostat', 'nz_dry_cooler',
    'nz_storage_crate', 'nz_repair_bench', 'nz_tool_chest', 'nz_co2_canister', 'nz_cable_ramp',
}

-- Ready-made bundles in the market (price = sum of the parts minus the discount)
Catalog.Kits = {
    { id = 'starter', label = 'Starter Rig', desc = 'Everything for your first rig: a rack, all parts and 4 graphics cards', discount = 0.08, tier = 1, items = {
        nz_rack_10 = 1, nz_mobo_lite = 1, nz_cpu_c4 = 1, nz_ram_16 = 1, nz_m2_512 = 1, nz_psu_dual_3k = 1, nz_cooling_bank = 1, nz_gpu_f100 = 4 } },
    { id = 'grower', label = 'Full Rig 10', desc = 'A full rig with 10 better graphics cards', discount = 0.06, tier = 1, items = {
        nz_rack_10 = 1, nz_mobo_lite = 1, nz_cpu_c4 = 1, nz_ram_16 = 1, nz_m2_1tb = 1, nz_psu_dual_3k = 1, nz_cooling_bank = 1, nz_gpu_f140 = 10 } },
    { id = 'hall', label = 'Full Rig 20', desc = 'A full rig with 20 strong graphics cards', discount = 0.05, tier = 3, items = {
        nz_rack_20 = 1, nz_mobo_v2 = 1, nz_cpu_c8 = 1, nz_ram_32 = 1, nz_m2_1tb = 1, nz_psu_dual_14k = 1, nz_cooling_bank_pro = 1, nz_gpu_f180 = 20 } },
}

-- Assembly order inside a rack. A step needs every step before it.
Catalog.Steps = { 'mobo', 'cpu', 'ram', 'm2', 'psu', 'cooling', 'gpu' }

Catalog.Cat = {}
for i, c in ipairs(Catalog.Categories) do c.order = i Catalog.Cat[c.id] = c end

function Catalog.Get(item) return Catalog.Items[item] end

function Catalog.IsPlaceable(item)
    local d = Catalog.Items[item]
    return d ~= nil and Catalog.Cat[d.cat].place == true
end

-- slot name -> category ('gpu_07' -> 'gpu', 7)
function Catalog.SlotCategory(slot)
    if type(slot) ~= 'string' then return nil end
    local n = slot:match('^gpu_(%d%d)$')
    if n then return 'gpu', tonumber(n) end
    for _, s in ipairs(Catalog.Steps) do if s == slot and s ~= 'gpu' then return s end end
    return nil
end

function Catalog.GpuSlot(n) return ('gpu_%02d'):format(n) end

function Catalog.KitPrice(kit)
    local sum = 0
    for item, n in pairs(kit.items) do sum = sum + Catalog.Items[item].price * n end
    return math.floor(sum * (1 - (kit.discount or 0)))
end

--- Rack circuit a spot belongs to: 1 = row A
function Catalog.Row(shell, x)
    local s = Config.Shells[shell]
    return math.max(1, math.min(s.rows, math.floor((x + s.size.w / 2) / (s.size.w / s.rows)) + 1))
end

--- Circuits of a building in the order of the panel
function Catalog.Circuits(shell)
    local out = { 'light' }
    for i = 1, Config.Shells[shell].rows do out[#out + 1] = 'row' .. i end
    out[#out + 1] = 'hvac'
    out[#out + 1] = 'aux'
    return out
end

function Catalog.CircuitLabel(k)
    local n = k:match('^row(%d)$')
    return n and 'Row ' .. ('ABCDEF'):sub(tonumber(n), tonumber(n)) or ({ light = 'Lights', hvac = 'Cooling', aux = 'Security' })[k]
end
