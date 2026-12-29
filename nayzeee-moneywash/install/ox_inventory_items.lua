-- Paste into ox_inventory/data/items.lua
-- Copy install/images/*.png into ox_inventory/web/images/

['nzmw_wet_cash'] = {
    label = 'Wet Cash', weight = 1500, stack = false, close = true,
    description = 'Freshly washed bills. Still damp, still traceable.',
},
['nzmw_cash_sheets'] = {
    label = 'Uncut Sheets', weight = 1200, stack = false, close = true,
    description = 'Re-serialised notes, not cut yet.',
},
['nzmw_cash_stacks'] = {
    label = 'Clean Stacks', weight = 1000, stack = false, close = true,
    description = 'Banded and ready for the books.',
},
['nzmw_paper_roll'] = { label = 'Press Paper Roll', weight = 800, stack = true },
['nzmw_solvent']    = { label = 'Dye Solvent', weight = 300, stack = true, description = 'Lifts dye-pack ink in the wash.' },
['nzmw_repair_kit'] = { label = 'Machine Repair Kit', weight = 1200, stack = true },
['nzmw_uv_scanner'] = { label = 'UV Serial Scanner', weight = 400, stack = false, description = 'LSPD financial crimes.' },

-- Placement kits. consume = 0: the kit is only removed once the machine is bolted down.
-- If using the item does nothing on your setup, add:  server = { export = 'nayzeee-moneywash.nzmw_washer_kit' }
['nzmw_washer_kit']  = { label = 'Industrial Washer (crate)', weight = 25000, stack = false, consume = 0 },
['nzmw_printer_kit'] = { label = 'Print Press (crate)',       weight = 40000, stack = false, consume = 0 },
['nzmw_cutter_kit']  = { label = 'Guillotine (crate)',        weight = 18000, stack = false, consume = 0 },
['nzmw_counter_kit'] = { label = 'Money Counter (crate)',     weight = 9000,  stack = false, consume = 0 },

-- Facilities
['nzmw_eq_washer_mk1'] = {
    label = 'Washer MK1 (crate)', weight = 2500, stack = false, close = true, consume = 0, server = { export = 'nayzeee-moneywash.nzmw_eq_washer_mk1' },
    description = 'Compact brushed-steel front loader. Two can be stacked.',
},
['nzmw_eq_washer_mk2'] = {
    label = 'Washer MK2 (crate)', weight = 2500, stack = false, close = true, consume = 0, server = { export = 'nayzeee-moneywash.nzmw_eq_washer_mk2' },
    description = 'Ribbed gunmetal chassis with brass valves and a slide-out motor.',
},
['nzmw_eq_washer_ind'] = {
    label = 'Industrial Washer (crate)', weight = 2500, stack = false, close = true, consume = 0, server = { export = 'nayzeee-moneywash.nzmw_eq_washer_ind' },
    description = 'Tilt-drum extractor on an I-beam skid with hydraulic dampers.',
},
['nzmw_eq_gen_100'] = {
    label = 'Generator 100 (crate)', weight = 2500, stack = false, close = true, consume = 0, server = { export = 'nayzeee-moneywash.nzmw_eq_gen_100' },
    description = 'Skid-mounted diesel set with ribbed acoustic doors.',
},
['nzmw_eq_gen_240'] = {
    label = 'Generator 240 (crate)', weight = 2500, stack = false, close = true, consume = 0, server = { export = 'nayzeee-moneywash.nzmw_eq_gen_240' },
    description = 'Twin-door diesel set with cam-lock outlets and a load meter.',
},
['nzmw_eq_cooler_port'] = {
    label = 'Portable Cooling Unit (crate)', weight = 2500, stack = false, close = true, consume = 0, server = { export = 'nayzeee-moneywash.nzmw_eq_cooler_port' },
    description = 'Axial fan tower on castors.',
},
['nzmw_eq_cooler_ind'] = {
    label = 'Industrial Cooling Unit (crate)', weight = 2500, stack = false, close = true, consume = 0, server = { export = 'nayzeee-moneywash.nzmw_eq_cooler_ind' },
    description = 'Twin condenser with copper fins and insulated ducting.',
},
['nzmw_eq_storage_rack'] = {
    label = 'Storage Rack (crate)', weight = 2500, stack = false, close = true, consume = 0, server = { export = 'nayzeee-moneywash.nzmw_eq_storage_rack' },
    description = 'Boltless steel rack. Fills up with wrapped cash as you work.',
},
['nzmw_eq_storage_cage'] = {
    label = 'Secure Cage (crate)', weight = 2500, stack = false, close = true, consume = 0, server = { export = 'nayzeee-moneywash.nzmw_eq_storage_cage' },
    description = 'Welded mesh cage with a hasp lock.',
},
['nzmw_eq_storage_safe'] = {
    label = 'Industrial Safe (crate)', weight = 2500, stack = false, close = true, consume = 0, server = { export = 'nayzeee-moneywash.nzmw_eq_storage_safe' },
    description = 'Composite door, three-spoke wheel, floor bolts.',
},
['nzmw_eq_table_pack'] = {
    label = 'Packing Table (crate)', weight = 2500, stack = false, close = true, consume = 0, server = { export = 'nayzeee-moneywash.nzmw_eq_table_pack' },
    description = 'Stainless table with cash counter, bill strapper and check scale.',
},
['nzmw_eq_bench'] = {
    label = 'Maintenance Bench (crate)', weight = 2500, stack = false, close = true, consume = 0, server = { export = 'nayzeee-moneywash.nzmw_eq_bench' },
    description = 'Pegboard, vise, oscilloscope and spare motor cartridges.',
},
['nzmw_laptop'] = {
    label = 'Facility Laptop', weight = 1800, stack = false, close = true, consume = 0, server = { export = 'nayzeee-moneywash.nzmw_laptop' },
    description = 'Set it on the desk of your facility.',
},
['nzmw_ledger'] = {
    label = 'Encrypted Ledger', weight = 200, stack = false, close = true, consume = 0, server = { export = 'nayzeee-moneywash.nzmw_ledger' },
    description = 'Read your facility from anywhere.',
},
['nzmw_cash_brick'] = {
    label = 'Cash Brick', weight = 1000, stack = false, close = true, consume = 0, server = { export = 'nayzeee-moneywash.nzmw_cash_brick' },
    description = 'Wrapped clean cash with a serial number.',
},
['nzmw_parts_kit'] = {
    label = 'Machine Parts Kit', weight = 1500, stack = true, close = true,
    description = 'One repair of a facility machine.',
},
