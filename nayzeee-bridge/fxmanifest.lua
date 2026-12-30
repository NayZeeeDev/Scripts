fx_version 'cerulean'
game 'gta5'
lua54 'yes'

name 'nayzeee-bridge'
author 'NAYZEEE Development'
description 'One bridge for every NAYZEEE script: framework, inventory, target, keys, fuel, dispatch, society, housing, phone and UI'
version '1.0.0'
nayzeee_build '10' -- goes up with every new zip, the version only with a release

shared_scripts {
    'config/config.lua',
    'shared/core.lua'
}

server_scripts {
    '@oxmysql/lib/MySQL.lua',
    'config/server.lua',
    'server/framework.lua',
    'server/people.lua',
    'server/inventory.lua',
    'server/items.lua',
    'server/state.lua',
    'server/storage.lua',
    'server/society.lua',
    'server/dispatch.lua',
    'server/services.lua',
    'server/phone.lua',
    'server/housing.lua',
    'custom/server.lua',
    'server/main.lua'
}

client_scripts {
    'client/framework.lua',
    'client/items.lua',
    'client/state.lua',
    'client/ui.lua',
    'client/target.lua',
    'client/vehicle.lua',
    'client/clothing.lua',
    'custom/client.lua',
    'client/main.lua'
}

dependency 'oxmysql'

ui_page 'web/index.html'

files {
    'import.lua',
    'web/index.html',
    'web/style.css',
    'web/app.js',
    'web/fonts/*.woff2'
}

-- Files buyers may read and edit when the bridge is uploaded with Asset Escrow.
-- import.lua has to stay in this list: other scripts load it from their own manifest.
escrow_ignore {
    'import.lua',
    'config/*.lua',
    'custom/*.lua'
}
