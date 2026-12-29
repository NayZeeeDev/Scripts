--[[ Facility catalogue: equipment, detergents, wash methods, skills, roles. Shared by server and client. ]]

Catalog = {}

-- size = width, depth, height of the model in metres. item = inventory item of the crate.
Catalog.Items = {
    washer_mk1   = { cat = 'washer', label = 'Washer MK1', item = 'nzmw_eq_washer_mk1', model = 'nzmw_washer_mk1', price = 50000, tier = 1,
        size = { 0.70, 0.74, 1.02 }, stack = true, cap = 50000, power = 35, heat = 1.0, noise = 58, spec = '50,000 load · 35 PU',
        desc = 'Compact brushed-steel front loader. Two can be stacked.' },
    washer_mk2   = { cat = 'washer', label = 'Washer MK2', item = 'nzmw_eq_washer_mk2', model = 'nzmw_washer_mk2', price = 150000, tier = 2,
        size = { 0.86, 0.88, 1.26 }, cap = 120000, power = 55, heat = 1.7, noise = 63, spec = '120,000 load · 55 PU',
        desc = 'Ribbed gunmetal chassis with brass valves and a slide-out motor.' },
    washer_ind   = { cat = 'washer', label = 'Industrial Washer', item = 'nzmw_eq_washer_ind', model = 'nzmw_washer_ind', price = 500000, tier = 3,
        size = { 1.40, 1.24, 1.72 }, cap = 250000, power = 95, heat = 3.0, noise = 69, spec = '250,000 load · 95 PU',
        desc = 'Tilt-drum extractor on an I-beam skid with hydraulic dampers.' },
    gen_100      = { cat = 'generator', label = 'Generator 100', item = 'nzmw_eq_gen_100', model = 'nzmw_generator_100', price = 24000, tier = 1,
        size = { 1.20, 0.64, 0.84 }, supply = 100, heat = 0.4, noise = 64, spec = '100 PU output', desc = 'Skid-mounted diesel set with ribbed acoustic doors.' },
    gen_240      = { cat = 'generator', label = 'Generator 240', item = 'nzmw_eq_gen_240', model = 'nzmw_generator_240', price = 70000, tier = 2,
        size = { 1.70, 0.84, 1.10 }, supply = 240, heat = 0.7, noise = 69, spec = '240 PU output', desc = 'Twin-door diesel set with cam-lock outlets and a load meter.' },
    cooler_port  = { cat = 'cooling', label = 'Portable Cooling Unit', item = 'nzmw_eq_cooler_port', model = 'nzmw_cooler_portable', price = 14000, tier = 1,
        size = { 0.48, 0.44, 0.98 }, cooling = 2.4, power = 10, noise = 46, spec = '2.4 °C/min · 10 PU', desc = 'Axial fan tower on castors.' },
    cooler_ind   = { cat = 'cooling', label = 'Industrial Cooling Unit', item = 'nzmw_eq_cooler_ind', model = 'nzmw_cooler_industrial', price = 52000, tier = 2,
        size = { 1.24, 0.76, 1.62 }, cooling = 6.0, power = 22, noise = 53, spec = '6.0 °C/min · 22 PU', desc = 'Twin condenser with copper fins and insulated ducting.' },
    storage_rack = { cat = 'storage', label = 'Storage Rack', item = 'nzmw_eq_storage_rack', model = 'nzmw_storage_rack', price = 10000, tier = 1,
        size = { 1.20, 0.52, 1.90 }, room = 50000, spec = '50,000 storage', desc = 'Boltless steel rack. Fills up with wrapped cash as you work.' },
    storage_cage = { cat = 'storage', label = 'Secure Cage', item = 'nzmw_eq_storage_cage', model = 'nzmw_storage_cage', price = 35000, tier = 1,
        size = { 1.30, 0.84, 1.94 }, room = 150000, spec = '150,000 storage', desc = 'Welded mesh cage with a hasp lock.' },
    storage_safe = { cat = 'storage', label = 'Industrial Safe', item = 'nzmw_eq_storage_safe', model = 'nzmw_storage_safe', price = 90000, tier = 2,
        size = { 0.94, 0.86, 1.70 }, room = 500000, spec = '500,000 storage', desc = 'Composite door, three-spoke wheel, floor bolts.' },
    table_pack   = { cat = 'packing', label = 'Packing Table', item = 'nzmw_eq_table_pack', model = 'nzmw_table_pack', price = 8000, tier = 1,
        size = { 1.80, 0.86, 1.30 }, spec = 'Count, screen and wrap', desc = 'Stainless table with cash counter, bill strapper and check scale.' },
    bench        = { cat = 'maintenance', label = 'Maintenance Bench', item = 'nzmw_eq_bench', model = 'nzmw_bench', price = 18000, tier = 1,
        size = { 1.60, 0.76, 1.50 }, spec = '+10% repair', desc = 'Pegboard, vise, oscilloscope and spare motor cartridges.' },
}
Catalog.Order = { 'washer_mk1', 'washer_mk2', 'washer_ind', 'gen_100', 'gen_240', 'cooler_port', 'cooler_ind', 'storage_rack', 'storage_cage', 'storage_safe', 'table_pack', 'bench' }
Catalog.Categories = {
    { id = 'washer', label = 'Washers', icon = 'soap' }, { id = 'generator', label = 'Generators', icon = 'bolt' }, { id = 'cooling', label = 'Cooling', icon = 'snowflake' },
    { id = 'storage', label = 'Storage', icon = 'vault' }, { id = 'packing', label = 'Packing', icon = 'box-open' }, { id = 'maintenance', label = 'Maintenance', icon = 'wrench' },
}

-- Consumables go straight into the stock of the facility; fittings are built in for good.
Catalog.Supplies = {
    standard = { kind = 'detergent', label = 'Standard Detergent', price = 1500, icon = 'droplet', yield = 0.01, heat = 1.0, desc = 'One drum lasts 5 cycles. +1% yield.' },
    coolwash = { kind = 'detergent', label = 'Low-Foam Cool Wash', price = 3200, icon = 'snowflake', yield = 0.0, heat = 0.6, desc = 'One drum lasts 5 cycles. 40% less cycle heat.' },
    clarifier = { kind = 'detergent', label = 'High-Yield Clarifier', price = 6500, icon = 'flask', yield = 0.03, heat = 1.15, desc = 'One drum lasts 5 cycles. +3% yield, runs 15% hotter.' },
    parts    = { kind = 'parts', label = 'Machine Parts Kit', price = 4500, icon = 'toolbox', desc = 'One repair. Restores 35% condition.' },
    baffle   = { kind = 'fitting', label = 'Acoustic Wall Baffles', price = 32000, max = 3, icon = 'volume-low', desc = 'Each set takes 4 dB off the whole room.' },
    muffler  = { kind = 'fitting', label = 'Generator Mufflers', price = 28000, max = 1, icon = 'volume-xmark', desc = 'Generators run 9 dB quieter.' },
    camera   = { kind = 'fitting', label = 'Door Camera & Motion Sensor', price = 22000, max = 1, icon = 'video', desc = 'Watch the door on the laptop. Warns the crew about forced entry.' },
}
Catalog.SupplyOrder = { 'standard', 'coolwash', 'clarifier', 'parts', 'baffle', 'muffler', 'camera' }

-- time in seconds, share = how much of the drum may be used, heat = °C over the whole cycle
Catalog.Methods = {
    small    = { label = 'Small Batch',    time = 180, yield = 0.78, share = 0.30, heat = 3,  wear = 1.0 },
    standard = { label = 'Standard Cycle', time = 360, yield = 0.82, share = 0.60, heat = 5,  wear = 1.5 },
    bulk     = { label = 'Bulk Load',      time = 600, yield = 0.86, share = 1.00, heat = 9,  wear = 2.2 },
    priority = { label = 'Priority Batch', time = 900, yield = 0.90, share = 1.00, heat = 14, wear = 3.0 },
}
Catalog.MethodOrder = { 'small', 'standard', 'bulk', 'priority' }

-- Tier 1 is always owned. value = what the rules read.
Catalog.Skills = {
    { id = 'capacity', label = 'Machine Capacity', title = 'Drum Capacity', icon = 'weight-hanging', art = 'washer_ind', tiers = {
        { name = 'Factory Drum', text = 'Standard load per washer', value = 1.0 }, { name = 'Deep Drum', text = '1.5x load per washer', value = 1.5, cost = 40000 }, { name = 'Overbuilt Drum', text = '2.3x load per washer', value = 2.3, cost = 160000 } } },
    { id = 'speed', label = 'Throughput', title = 'Line Speed', icon = 'gauge-high', art = 'washer_mk2', tiers = {
        { name = 'Hand Fed', text = 'Standard cycle time', value = 1.0 }, { name = 'Belt Fed', text = '15% faster cycles', value = 0.85, cost = 35000 }, { name = 'Continuous Line', text = '40% faster cycles', value = 0.60, cost = 180000 } } },
    { id = 'yield', label = 'Yield', title = 'Wash Chemistry', icon = 'chart-line', art = 'table_pack', tiers = {
        { name = 'By Eye', text = 'Standard yield', value = 0.0 }, { name = 'Dosed Mix', text = '+3% yield', value = 0.03, cost = 45000 }, { name = 'Lab Grade', text = '+8% yield', value = 0.08, cost = 220000 } } },
    { id = 'reliability', label = 'Reliability', title = 'Machine Care', icon = 'screwdriver-wrench', art = 'bench', tiers = {
        { name = 'Run to Failure', text = 'Standard wear and faults', value = 1.0 }, { name = 'Service Plan', text = '15% less wear and fewer faults', value = 0.85, cost = 30000 }, { name = 'Predictive Care', text = '40% less wear and fewer faults', value = 0.60, cost = 120000 } } },
    { id = 'stability', label = 'Stability', title = 'Airflow', icon = 'wind', art = 'cooler_ind', tiers = {
        { name = 'Open Vents', text = 'Standard cycle heat', value = 1.0 }, { name = 'Ducted Air', text = '12% less cycle heat', value = 0.88, cost = 28000 }, { name = 'Sealed Loop', text = '30% less cycle heat', value = 0.70, cost = 110000 } } },
    { id = 'automation', label = 'Automation', title = 'Batch Control', icon = 'robot', art = 'gen_240', tiers = {
        { name = 'Hand Loaded', text = 'No batch queue', value = 0 }, { name = 'Queued Loads', text = 'Queue 2 loads per washer', value = 2, cost = 60000 }, { name = 'Shift Control', text = 'Queue 6 loads per washer', value = 6, cost = 200000 } } },
    { id = 'packing', label = 'Packing', title = 'Packing Line', icon = 'boxes-stacked', art = 'storage_cage', tiers = {
        { name = 'Hand Counted', text = 'Handle 50,000 at a time', value = 50000 }, { name = 'Strapped Stacks', text = 'Handle 175,000 at a time', value = 175000, cost = 30000 }, { name = 'Pallet Line', text = 'Handle 500,000 at a time', value = 500000, cost = 130000 } } },
    { id = 'facility', label = 'Facility', title = 'Operation Size', icon = 'warehouse', art = 'storage_safe', tiers = {
        { name = 'Side Room', text = 'Tier 1 equipment', value = 1 }, { name = 'Workshop', text = 'Unlocks tier 2 equipment', value = 2, cost = 75000 }, { name = 'Complex', text = 'Unlocks tier 3 equipment', value = 3, cost = 300000 } } },
}

Catalog.Perms = {
    { id = 'buy', label = 'Order supplies' }, { id = 'funds', label = 'Use the wallet' }, { id = 'wash', label = 'Run washers' }, { id = 'storage', label = 'Use storage' },
    { id = 'install', label = 'Install equipment' }, { id = 'service', label = 'Repair machines' }, { id = 'pickup', label = 'Collect orders' }, { id = 'team', label = 'Manage the team' },
}
Catalog.Roles = {
    manager    = { label = 'Manager',    icon = 'user-tie',        text = 'Orders, wallet and team', perms = { 'buy', 'funds', 'wash', 'storage', 'install', 'service', 'pickup', 'team' } },
    operator   = { label = 'Operator',   icon = 'soap',            text = 'Wash cycles and storage',  perms = { 'wash', 'storage' } },
    technician = { label = 'Technician', icon = 'screwdriver-wrench', text = 'Installing and repairs', perms = { 'install', 'service' } },
    runner     = { label = 'Runner',     icon = 'truck',           text = 'Collects orders at the dock', perms = { 'pickup' } },
}
Catalog.RoleOrder = { 'manager', 'operator', 'technician', 'runner' }

-- The first payout, step by step. The server decides which one is next.
Catalog.Guide = {
    { id = 'laptop',   tag = 'Setup',  title = 'Place the laptop',      text = 'Use the laptop from your inventory and set it on the desk.' },
    { id = 'open',     tag = 'Setup',  title = 'Open the laptop',       text = 'Sit down at the desk and use the laptop.' },
    { id = 'supply',   tag = 'Build',  title = 'Open Supply',           text = 'Open the Supply app. The room starts without machines.' },
    { id = 'fund',     tag = 'Build',  title = 'Fund the wallet',       text = 'Move clean money into the facility wallet.' },
    { id = 'order',    tag = 'Build',  title = 'Create a shipment',     text = 'Order a washer, a generator, storage and a packing table.' },
    { id = 'collect',  tag = 'Build',  title = 'Collect the crates',    text = 'Drive to the dock once the order is packed.' },
    { id = 'power',    tag = 'Install', title = 'Set up power',         text = 'Use the generator crate inside the facility.' },
    { id = 'washer',   tag = 'Install', title = 'Set up a washer',      text = 'Use the washer crate inside the facility.' },
    { id = 'storage',  tag = 'Install', title = 'Set up storage',       text = 'Use the storage crate inside the facility.' },
    { id = 'packing',  tag = 'Install', title = 'Set up the packing table', text = 'Use the packing table crate inside the facility.' },
    { id = 'deposit',  tag = 'Wash',   title = 'Deposit dirty cash',    text = 'Put your dirty cash into the storage.' },
    { id = 'wash',     tag = 'Wash',   title = 'Run a washer',          text = 'Load a washer and wait for the cycle to finish.' },
    { id = 'payout',   tag = 'Payout', title = 'Count and collect',     text = 'Count the wash at the packing table, then collect it at the storage.' },
}

-- The hands-on repair. tool = what has to be in the hand, kind = how it is worked.
Catalog.Repair = {
    { id = 'screw1', title = 'Release the upper left screw',  text = 'Hold and turn until it comes loose.', tool = 'driver', kind = 'turn', part = 'Service cover' },
    { id = 'screw2', title = 'Release the upper right screw', text = 'Hold and turn until it comes loose.', tool = 'driver', kind = 'turn', part = 'Service cover' },
    { id = 'screw3', title = 'Release the lower left screw',  text = 'Hold and turn until it comes loose.', tool = 'driver', kind = 'turn', part = 'Service cover' },
    { id = 'screw4', title = 'Release the lower right screw', text = 'Hold and turn until it comes loose.', tool = 'driver', kind = 'turn', part = 'Service cover' },
    { id = 'coverOff', title = 'Slide the rear cover aside',  text = 'Drag it to the right.', tool = 'grip', kind = 'drag', part = 'Service cover' },
    { id = 'motorOut', title = 'Pull out the worn motor cartridge', text = 'Drag it to the right.', tool = 'grip', kind = 'drag', part = 'Motor cartridge' },
    { id = 'motorIn',  title = 'Seat the replacement cartridge', text = 'Drag it back to the left.', tool = 'grip', kind = 'drag', part = 'Motor cartridge' },
    { id = 'fitLeft',  title = 'Secure the left motor fitting', text = 'Hold and turn until it is tight.', tool = 'driver', kind = 'turn', part = 'Motor cartridge' },
    { id = 'fitRight', title = 'Secure the right motor fitting', text = 'Hold and turn until it is tight.', tool = 'driver', kind = 'turn', part = 'Motor cartridge' },
    { id = 'coverOn',  title = 'Close and latch the rear cover', text = 'Drag it back to the left.', tool = 'grip', kind = 'drag', part = 'Service cover' },
    { id = 'test',     title = 'Hold the rear service test', text = 'Hold the test button until the drive reads good.', tool = 'tester', kind = 'hold', part = 'Seal and test' },
}

-- Seats on the washers, in the space of the model (front = -Y): drum and its radius, service cover, motor, test button
Catalog.Seats = {
    washer_mk1 = { drum = { 0.0, -0.10, 0.58, 0.235 }, cover = { 0.0, 0.352, 0.53, 0.58, 0.84 }, motor = { 0.0, 0.17, 0.235 }, button = { 0.20, 0.372, 0.80 } },
    washer_mk2 = { drum = { 0.0, -0.13, 0.72, 0.295 }, cover = { 0.0, 0.422, 0.66, 0.72, 1.04 }, motor = { 0.0, 0.22, 0.265 }, button = { 0.26, 0.442, 1.00 } },
    washer_ind = { drum = { 0.0, -0.16, 1.02, 0.420 }, cover = { 0.0, 0.592, 0.90, 1.08, 1.34 }, motor = { 0.0, 0.36, 0.40 }, button = { 0.42, 0.612, 1.36 } },
}
-- Where cash may lie: x from, x to, y from, y to, height of the surface, free height above it
Catalog.Shelves = {
    storage_rack = { { -0.52, 0.52, -0.20, 0.20, 0.160, 0.40 }, { -0.52, 0.52, -0.20, 0.20, 0.620, 0.40 }, { -0.52, 0.52, -0.20, 0.20, 1.080, 0.40 }, { -0.52, 0.52, -0.20, 0.20, 1.540, 0.36 } },
    storage_cage = { { -0.54, 0.54, -0.28, 0.30, 0.082, 0.56 }, { -0.54, 0.54, -0.28, 0.30, 0.707, 0.54 }, { -0.54, 0.54, -0.28, 0.30, 1.307, 0.52 } },
    storage_safe = { { -0.34, 0.34, -0.20, 0.28, 0.120, 0.42 }, { -0.34, 0.34, -0.20, 0.28, 0.600, 0.42 }, { -0.34, 0.34, -0.20, 0.28, 1.080, 0.42 } },
    table_pack   = { { -0.62, -0.18, -0.34, -0.02, 0.900, 0.30 } },
}
-- Door of the safe: hinge, and how far it opens
Catalog.SafeDoor = { at = { -0.425, -0.405, 0.0 }, open = -105.0 }
-- Cash counter: moving parts and keys, in the space of the counter. Speeds in notes per minute.
Catalog.Counter = {
    lid = { 0.0, 0.118, 0.236 }, rollers = { 0.0, 0.020, 0.188 }, guides = { 0.112, 0.045, 0.2045, 0.045 }, -- guides: x open, y, z, how far they slide in
    feed = { 0.0, 0.045, 0.206 }, out = { 0.0, -0.140, 0.020 }, reject = { 0.0, -0.082, 0.109 },
    keys = { mode = { 0.030, -0.083, 0.173 }, batch = { 0.065, -0.083, 0.173 }, start = { 0.100, -0.101, 0.149 } },
    bands = { { 0.070, 0.020 }, { 0.078, 0.040 }, { 0.100, 0.060 }, { 0.132, 0.090 } }, -- depth and height of nzmw_band_1 .. 4
    modes = { mix = { label = 'MIX', speed = 1000, finds = 0.6, text = 'Counts everything, catches most bad notes' }, cnt = { label = 'CNT', speed = 1200, finds = 0.0, text = 'Fastest, checks nothing' }, sort = { label = 'SORT', speed = 800, finds = 1.0, text = 'Slowest, rejects every bad note' } },
    order = { 'mix', 'cnt', 'sort' }, batches = { 0, 25, 50, 100 },
}
-- Packing table: cash counter, where the loose bundles lie, the feed on top of the counter, its start key
Catalog.Table = { top = 0.90, counter = { 0.18, 0.08, 0.90 }, bundles = { { -0.12, -0.12, 0.90 }, { -0.12, -0.27, 0.90 }, { -0.31, -0.20, 0.90 } }, strap = { 0.20, -0.26, 0.90 } }
-- The two fans of the industrial cooler
Catalog.Fans = { { -0.27, -0.368, 0.454 }, { 0.27, -0.368, 0.454 } }
-- Laptop screen in the space of the model: centre, the way it looks, width, height
Catalog.Laptop = { model = 'nzmw_laptop', at = { 0.0, 0.15368, 0.134745 }, normal = { 0.0, -0.951057, 0.309017 }, w = 0.34, h = 0.204, txd = 'nzmw_props_txd', txn = 'nzw_screen_d' }

Catalog.ByItem = {}
for key, d in pairs(Catalog.Items) do Catalog.ByItem[d.item] = key end
Catalog.SkillById = {}
for _, s in ipairs(Catalog.Skills) do Catalog.SkillById[s.id] = s end
function Catalog.RoleHas(role, perm)
    for _, p in ipairs(Catalog.Roles[role] and Catalog.Roles[role].perms or {}) do if p == perm then return true end end
    return false
end
