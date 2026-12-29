fx_version 'cerulean'
game 'gta5'
lua54 'yes'

name 'nayzeee-salon'
author 'NayZeeeDev'
description 'Hair and nail salons: shifts, walk-ins, hands-on services, bookings, staff, stock and nail art'
version '3.0.0'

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
    'client/nailfit.lua',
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
    'server/designs.lua',
    'server/kiosk.lua',
    'server/vacuum.lua',
    'server/main.lua',
}

files {
    'web/index.html',
    'web/*.css',
    'web/*.js',
    'web/img/**/*',
}

dependencies {
    '/onesync',
    'oxmysql',
    'nayzeee-salon-map',   -- the interior and props
}
