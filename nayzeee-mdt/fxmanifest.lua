fx_version 'cerulean'
game 'gta5'
lua54 'yes'

name 'nayzeee-mdt'
author 'NAYZEEE Development'
description 'Police MDT, EMS MDT and in-vehicle CAD'
version '3.1.1'

shared_scripts {
    'config/config.lua',
    'config/police.lua',
    'config/ems.lua',
    'shared/util.lua'
}

client_scripts {
    'bridge/client.lua',
    'client/main.lua',
    'client/dispatch.lua',
    'client/cctv.lua',
    'client/photo.lua',
    'client/alpr.lua',
    'client/cad.lua'
}

server_scripts {
    '@oxmysql/lib/MySQL.lua',
    'config/server.lua',
    'bridge/framework.lua',
    'bridge/services.lua',
    'server/db.lua',
    'server/core.lua',
    'server/dispatch.lua',
    'server/radio.lua',
    'server/records.lua',
    'server/reports.lua',
    'server/justice.lua',
    'server/cctv.lua',
    'server/alpr.lua',
    'server/ems.lua',
    'server/hospital.lua',
    'server/chat.lua',
    'server/remote.lua'
}

ui_page 'web/index.html'

files {
    'web/index.html',
    'web/css/*.css',
    'web/js/*.js',
    'web/fonts/*.woff2',
    'web/img/*.webp'
}

dependency 'oxmysql'

-- Scripts that only know how to alert wasabi_mdt can use this MDT instead.
-- Uncomment ONLY if wasabi_mdt is not on your server (see README > Dispatch from other scripts).
-- provide 'wasabi_mdt'
