-- qb-core/shared/items.lua (qb-inventory / qs-inventory)
-- The chain's name and picture come from its info (metadata). Use any default image you like.

nz_chain = { name = 'nz_chain', label = 'Chain', weight = 150, type = 'item', image = 'nz_chain.png', unique = true, useable = true, shouldClose = true, description = 'Jewellery' },

-- The diamond tester (the mini game). Copy install/images/nz_diamond_tester.png into your inventory's images folder.
nz_diamond_tester = { name = 'nz_diamond_tester', label = 'Diamond Tester', weight = 120, type = 'item', image = 'nz_diamond_tester.png', unique = true, useable = true, shouldClose = true, description = 'Real diamond, moissanite or glass? Put the probe on the stone.' },
