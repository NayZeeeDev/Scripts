fx_version 'cerulean'
game 'gta5'
lua54 'yes'

name 'nz-salon'
author 'NayZeeeDev'
description 'Single-location hair and nail salon: shifts, services, bookings, staff, stock and nail art'
version '1.0.0'

ui_page 'web/index.html'

shared_scripts {
    'config.lua',
    'shared/logic.lua',
}

client_scripts {
    'bridge/client.lua',
    'client/core.lua',
    'client/props.lua',
    'client/looks.lua',
    'client/nails.lua',
    'client/interact.lua',
    'client/world.lua',
    'client/npc.lua',
    'client/service.lua',
    'client/manicure.lua',
    'client/haircut.lua',
    'client/dye.lua',
    'client/vacuum.lua',
    'client/delivery.lua',
    'client/desk.lua',
    'client/kiosk.lua',
    'client/setup.lua',
}

server_scripts {
    '@oxmysql/lib/MySQL.lua',
    'bridge/server.lua',
    'server/core.lua',
    'server/stock.lua',
    'server/staff.lua',
    'server/shift.lua',
    'server/service.lua',
    'server/bookings.lua',
    'server/kiosk.lua',
    'server/main.lua',
}

files {
    'web/index.html',
    'web/css/*.css',
    'web/js/*.js',
    'web/fonts/*.woff2',
    'web/img/**/*',
    'stream/*.ytyp',
}

-- Picks up the compiled archetype file once it is in stream/. Until then the
-- glob matches nothing and Config.Props falls back to native models.
data_file 'DLC_ITYP_REQUEST' 'stream/*.ytyp'

dependencies {
    '/onesync',
    'oxmysql',
}
