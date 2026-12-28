fx_version 'cerulean'
game 'gta5'
lua54 'yes'

name 'nayzeee-mdt'
author 'NAYZEEE Development'
description 'Police MDT, EMS MDT, in-vehicle CAD and siren controller'
version '1.0.0'

shared_scripts {
    'config/config.lua',
    'config/police.lua',
    'config/ems.lua',
    'shared/util.lua',
    'sirens/shared/env.lua',
    'sirens/config/config.lua',
    'sirens/config/tones.lua',
    'sirens/config/vehicles.lua',
    'sirens/config/frame.lua',
    'sirens/shared/state.lua'
}

client_scripts {
    'bridge/client.lua',
    'client/main.lua',
    'client/dispatch.lua',
    'client/alerts.lua',
    'client/cctv.lua',
    'client/photo.lua',
    'client/alpr.lua',
    'client/cad.lua',
    'client/field.lua',
    'client/link.lua',
    'sirens/client/fleet.lua',
    'sirens/client/lights.lua',
    'sirens/client/control.lua',
    'sirens/client/auto.lua',
    'sirens/client/keys.lua',
    'sirens/client/ui.lua'
}

server_scripts {
    '@oxmysql/lib/MySQL.lua',
    'config/server.lua',
    'config/integrations.lua',
    'bridge/framework.lua',
    'bridge/services.lua',
    'bridge/link/kit.lua',
    'bridge/link/phones.lua',
    'bridge/link/garages.lua',
    'bridge/link/housing.lua',
    'bridge/link/ambulance.lua',
    'bridge/link/weapons.lua',
    'bridge/link/alerts.lua',
    'server/db.lua',
    'server/core.lua',
    'bridge/link/items.lua',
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
    'server/field.lua',
    'server/command.lua',
    'server/connect.lua',
    'server/triage.lua',
    'server/remote.lua',
    'server/link.lua',
    'sirens/server/main.lua'
}

ui_page 'web/index.html'

files {
    'web/index.html',
    'web/css/*.css',
    'web/js/*.js',
    'web/fonts/*.woff2',
    'web/img/*.webp',
    'web/sirens/index.html',
    'web/sirens/css/*.css',
    'web/sirens/js/*.js',
    'web/sirens/img/*'
}

dependency 'oxmysql'

-- Scripts that only know how to alert wasabi_mdt can use this MDT instead.
-- Uncomment ONLY if wasabi_mdt is not on your server (see README > Dispatch from other scripts).
-- provide 'wasabi_mdt'
