-- Paste into ox_inventory/data/items.lua (skip any item you already have).

['stash_bag'] = {
    label = 'Stash Bag',
    weight = 1000,          -- real weight comes from the bag contents (metadata)
    stack = false,
    close = true,
    description = 'Whatever you steal goes in here until it is full.',
    client = { export = 'nayzeee-drugselling.useStashBag' },
},
['empty_stash_bag'] = { label = 'Empty Duffel Bag', weight = 500, stack = true },   -- only needed with Config.Bags.requireEmptyBag
['dyepack_jammer']  = { label = 'Dye Pack Jammer',  weight = 300, stack = true, description = 'Lets a fence take marked bills.' },
-- picture: copy install/images/burner_phone.png into ox_inventory/web/images
['burner_phone'] = {
    label = 'Burner Phone', weight = 150, stack = false, close = true,
    client = { export = 'nayzeee-drugselling.useBurner' },
},

-- stolen contraband (names must match Config.Contraband - skip any your robbery scripts already have)
['coke_brick']       = { label = 'Cocaine Brick',    weight = 1000 },
['weed_brick']       = { label = 'Weed Brick',       weight = 1000 },
['meth_brick']       = { label = 'Meth Brick',       weight = 1000 },
['weed_jar']         = { label = 'Jar of Weed',      weight = 400 },
['lean_jar']         = { label = 'Jar of Lean',      weight = 400 },
['rolex']            = { label = 'Stolen Watch',     weight = 100 },
['gold_chain']       = { label = 'Gold Chain',       weight = 100 },
['diamond_ring']     = { label = 'Diamond Ring',     weight = 50 },
['diamond']          = { label = 'Loose Diamond',    weight = 25 },
['marked_bills']     = { label = 'Marked Bills',     weight = 200 },
['vault_cash_stack'] = { label = 'Vault Cash Stack', weight = 400 },

-- street baggies (sold on foot, on a corner or from the car; made by skimming bricks; names must match Config.DrugList)
['cokebaggy']  = { label = 'Coke Baggy', weight = 25 },
['weed_baggy'] = { label = 'Weed Baggy', weight = 25 },
['meth_baggy'] = { label = 'Meth Baggy', weight = 25 },
