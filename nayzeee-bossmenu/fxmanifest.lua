fx_version 'cerulean'
game 'gta5'
lua54 'yes'

name 'nayzeee-bossmenu'
description 'Company, society and in-game job creator suite for ESX, QBCore and Qbox'
version '1.0.0'

dependencies {
    '/server:5848',
    '/onesync',
    'oxmysql',
}

shared_scripts {
    'shared/config.lua',
    'shared/permissions.lua',
    'shared/utils.lua',
}

client_scripts {
    'adapters/client/target.lua',
    'adapters/client/clothing.lua',
    'adapters/client/images.lua',
    'client/nui.lua',
    'client/main.lua',
    'client/creator.lua',
}

server_scripts {
    '@oxmysql/lib/MySQL.lua',
    'server/db.lua',
    'bridge/server/bridge.lua',
    'bridge/server/esx.lua',
    'bridge/server/qb.lua',
    'bridge/server/qbx.lua',
    'adapters/server/banking.lua',
    'adapters/server/inventory.lua',
    'adapters/server/multijob.lua',
    'server/security.lua',
    'server/audit.lua',
    'server/main.lua',
    'server/duty.lua',
    'server/finance.lua',
    'server/store.lua',
    'server/wardrobe.lua',
    'server/paycheck.lua',
    'server/creator.lua',
    'server/boot.lua',
}

ui_page 'html/index.html'

-- html/mock.js is left out on purpose: it only exists for previewing the UI in a normal browser.
files {
    'html/index.html',
    'html/css/*.css',
    'html/fonts/*.woff2',
    'html/js/*.js',
}
