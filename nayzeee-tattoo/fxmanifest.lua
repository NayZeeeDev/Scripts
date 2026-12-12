fx_version 'cerulean'
game 'gta5'
lua54 'yes'

name 'nayzeee-tattoo'
author 'NAYZEEE'
description 'NAYZEEE Tattoo - first-person tattoo artist job: skin prep, thermal stencils, freehand sketching and needle work, synced to illenium-appearance'
version '1.0.0'

--[[
    LOAD ORDER
      shared  : ox_lib → config → shared helpers / catalog → bridge (shared)
      client  : bridge → core modules (ui, audio, props, camera, appearance) → gameplay modules
      server  : oxmysql → bridge → core → gameplay
    Every gameplay file depends on the NZT namespace created in shared/init.lua.
]]

shared_scripts {
    '@ox_lib/init.lua',
    'config.lua',
    'shared/init.lua',
    'shared/catalog.lua',
    'bridge/shared.lua',
}

client_scripts {
    'bridge/client.lua',
    'client/ui.lua',
    'client/audio.lua',
    'client/props.lua',
    'client/camera.lua',
    'client/appearance.lua',
    'client/chair.lua',
    'client/station.lua',
    'client/customer.lua',
    'client/artist.lua',
    'client/main.lua',
}

server_scripts {
    '@oxmysql/lib/MySQL.lua',
    'bridge/server.lua',
    'server/sound.lua',
    'server/appearance.lua',
    'server/items.lua',
    'server/main.lua',
}

ui_page 'nui/index.html'

-- FiveM cannot match a lone '*' folder, so every sub folder is listed with '**'.
files {
    'nui/index.html',
    'nui/core/**/*',
    'nui/app/**/*',
    'nui/sounds/**/*',
}

dependencies {
    '/onesync',
    'ox_lib',
    'oxmysql',
    'ox_inventory',
    'illenium-appearance',
}

escrow_ignore {
    'config.lua',
    'bridge/*.lua',
    'install/*',
}
