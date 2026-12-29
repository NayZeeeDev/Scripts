fx_version 'cerulean'
game 'gta5'
lua54 'yes'

name 'nz-salon'
author 'NayZeeeDev'
description 'Hair and nail salons: shifts, walk-ins, hands-on services, bookings, staff, stock and nail art'
version '3.0.0'

this_is_a_map 'yes'

ui_page 'web/index.html'

shared_scripts {
    'config/main.lua',
    'config/services.lua',
    'config/salons.lua',
    'shared/logic.lua',
}

client_scripts {
    'bridge/client.lua',
    'client/core.lua',
    'client/ui.lua',
    'client/stage.lua',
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
    'client/customer.lua',
    'client/desk.lua',
    'client/kiosk.lua',
    'client/vacuum.lua',
    'client/delivery.lua',
    'client/doors.lua',
    'client/setup.lua',
}

server_scripts {
    '@oxmysql/lib/MySQL.lua',
    'bridge/server.lua',
    'server/core.lua',
    'server/salons.lua',
    'server/stock.lua',
    'server/staff.lua',
    'server/shift.lua',
    'server/service.lua',
    'server/bookings.lua',
    'server/kiosk.lua',
    'server/vacuum.lua',
    'server/main.lua',
}

files {
    'web/index.html',
    'web/*.css',
    'web/*.js',
    'web/img/**/*',
    'stream/*.ytyp',
}

-- If a prop is removed from stream/, Config.Props falls back to a native model.
data_file 'DLC_ITYP_REQUEST' 'stream/*.ytyp'

dependencies {
    '/onesync',
    'oxmysql',
}
