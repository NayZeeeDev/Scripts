--[[
    NAYZEEE TATTOO - ox_inventory items
    Built from Config.Items in config.lua. If you rename an item there, rename it here too.

    Copy every entry below into ox_inventory/data/items.lua (inside its
    "return { ... }" table), then restart ox_inventory.

    consume = 0 everywhere: nayzeee-tattoo removes supplies itself, server-side,
    when a step STARTS (Config.StepItems), so ox must never take one on use.
    tattoo_stencil is unique (stack = false): every printed stencil carries its
    own design in metadata, and using it presses it onto the customer.

    Images: ox_inventory looks for web/images/<item_name>.png. Drop your own
    icons there with these names, or point client.image at any nui:// path.
]]

return {

    -- ── SKIN PREP ───────────────────────────────────────────────────────────
    ['green_soap'] = {
        label = 'Green Soap',
        weight = 250,
        stack = true,
        close = true,
        consume = 0,
        description = 'Diluted green soap in a spray bottle. Cleans the skin before any work.',
    },
    ['disposable_razor'] = {
        label = 'Disposable Razor',
        weight = 30,
        stack = true,
        close = true,
        consume = 0,
        description = 'Single-use razor to shave the area before the stencil.',
    },

    -- ── THERMAL STENCIL ─────────────────────────────────────────────────────
    ['stencil_gel'] = {
        label = 'Stencil Gel',
        weight = 120,
        stack = true,
        close = true,
        consume = 0,
        description = 'Transfer gel. Makes a thermal stencil hold on the skin.',
    },
    ['tattoo_stencil'] = {
        label = 'Tattoo Stencil',
        weight = 10,
        stack = false,
        close = true,
        consume = 0,
        description = 'Printed thermal stencil. Use it on a customer during a session.',
        client = {
            export = 'nayzeee-tattoo.useStencil',
        },
    },
    ['thermal_paper'] = {
        label = 'Thermal Paper',
        weight = 40,
        stack = true,
        close = true,
        consume = 0,
        description = 'Stencil paper for the thermal printer.',
    },

    -- ── FREEHAND ────────────────────────────────────────────────────────────
    ['skin_marker_light'] = {
        label = 'Skin Marker (Light)',
        weight = 15,
        stack = true,
        close = true,
        consume = 0,
        description = 'Light surgical marker for the rough freehand sketch.',
    },
    ['skin_marker_dark'] = {
        label = 'Skin Marker (Dark)',
        weight = 15,
        stack = true,
        close = true,
        consume = 0,
        description = 'Fine dark marker for the freehand detail pass.',
    },

    -- ── NEEDLE ──────────────────────────────────────────────────────────────
    ['nitrile_gloves'] = {
        label = 'Nitrile Gloves',
        weight = 20,
        stack = true,
        close = true,
        consume = 0,
        description = 'One pair of black nitrile gloves.',
    },
    ['ink_caps'] = {
        label = 'Ink Caps',
        weight = 40,
        stack = true,
        close = true,
        consume = 0,
        description = 'A tray of ink caps, filled and ready.',
    },
    ['tattoo_needle'] = {
        label = 'Tattoo Needle',
        weight = 10,
        stack = true,
        close = true,
        consume = 0,
        description = 'Sterile single-use needle cartridge.',
    },
    ['vaseline'] = {
        label = 'Vaseline',
        weight = 80,
        stack = true,
        close = true,
        consume = 0,
        description = 'Keeps the skin smooth while the needle works.',
    },
}
