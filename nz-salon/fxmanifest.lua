fx_version 'cerulean'
game 'gta5'
lua54 'yes'

name 'nz-salon'
author 'NayZeeeDev'
description 'Hair, nail and beauty salon in one location: shifts, services, bookings, staff, stock and nail art'
version '2.0.0'

this_is_a_map 'yes'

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
    'client/beauty.lua',
    'client/booth.lua',
    'client/doors.lua',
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
    'web/styles/*.css',
    'web/js/**/*.js',
    'web/fonts/*.woff2',
    'web/img/**/*',
    'stream/*.ytyp',
}

-- If a prop is removed from stream/, Config.Props falls back to a native model.
data_file 'DLC_ITYP_REQUEST' 'stream/*.ytyp'

dependencies {
    '/onesync',
    'oxmysql',
}
