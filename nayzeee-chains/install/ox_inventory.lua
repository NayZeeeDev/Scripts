-- ox_inventory/data/items.lua
-- One item for every chain. Which chain it is, its texture, name and picture live in the metadata.

['nz_chain'] = {
    label = 'Chain',
    weight = 150,
    stack = false,          -- required: every chain is its own item
    close = true,
    consume = 0,
    description = 'Jewellery',
    server = { export = 'nayzeee-chains.nz_chain' },
},

-- The diamond tester (the mini game). Copy install/images/nz_diamond_tester.png into ox_inventory/web/images.
['nz_diamond_tester'] = {
    label = 'Diamond Tester',
    weight = 120,
    stack = false,
    close = true,
    consume = 0,
    description = 'Real diamond, moissanite or glass? Put the probe on the stone.',
    server = { export = 'nayzeee-chains.nz_diamond_tester' },
},
