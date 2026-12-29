fx_version 'cerulean'
game 'gta5'
lua54 'yes'

author 'NayZeee Development (based on svdden_drugsellingv2 by Svdden.)'
name 'nayzeee-drugselling'
description '/selldrug street selling, GTA VI style stash bags, dealer network (credit, dead drops), turf, burner phone and Boss Panel'
version '1.0.0'

shared_scripts {
    '@ox_lib/init.lua',
    'config.lua',
    'shared/overrides.lua',
}

client_scripts {
    'client/utils.lua',
    'client/dispatch.lua',
    'client/street.lua',
    'client/level.lua',
    'client/bags.lua',
    'client/fences.lua',
    'client/drops.lua',
    'client/admin.lua',
}

server_scripts {
    '@oxmysql/lib/MySQL.lua',
    'server/bridge.lua',
    'server/core.lua',
    'server/level.lua',
    'server/main.lua',
    'server/phone.lua',
    'server/dealers.lua',
    'server/street.lua',
    'server/turf.lua',
    'server/credit.lua',
    'server/drops.lua',
    'server/admin.lua',
    'server/panel.lua',
}

ui_page 'html/index.html'

files {
    'html/index.html',
    'html/style.css',
    'html/css/*.css',
    'html/app.js',
    'html/phone.js',
    'html/phone-apps.js',
    'html/admin-hints.js',
    'html/map.js',
    'html/admin.js',      -- mock.js and mock-data.js are for the browser preview only, players never download them
    'html/img/*.webp',
    'html/fonts/*.woff2',
    'html/voices/index.json',   -- Fish Audio voice lines (tools/fish-voices.js)
    'html/voices/**/*.mp3',
}

-- Tebex escrow: buyers can open and edit these
escrow_ignore {
    'config.lua',
    'install/*',
    'install/**/*',
    'tools/*',
    'html/voices/index.json',
    'html/voices/**/*.mp3',
}

dependencies {
    'ox_lib',
    'oxmysql',
    'ox_inventory',
    'ox_target',
}

