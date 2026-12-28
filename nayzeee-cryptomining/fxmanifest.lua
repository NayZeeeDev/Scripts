fx_version 'cerulean'
game 'gta5'
lua54 'yes'

name 'nayzeee-cryptomining'
description 'Mining facilities: placeable racks, step by step rig assembly, power, cooling, coins and crew'
version '2.2.0'

shared_scripts {
    'shared/config.lua',
    'shared/catalog.lua',
    'shared/props.lua',
    'shared/sim.lua',
    'shared/placement.lua',
    'shared/assembly.lua',
    'shared/view.lua',
    'shared/economy.lua',
    'shared/guide.lua',
}

client_scripts {
    'bridge/client.lua',
    'client/main.lua',
    'client/room.lua',
    'client/guide.lua',
    'client/nui.lua',
    'client/world.lua',
    'client/ghost.lua',
    'client/sphere.lua',
    'client/bench.lua',
    'client/panel.lua',
    'client/service.lua',
    'client/freight.lua',
}

server_scripts {
    '@oxmysql/lib/MySQL.lua',
    'bridge/server.lua',
    'server/db.lua',
    'server/schema.lua',
    'server/core.lua',
    'server/logs.lua',
    'server/silicon.lua',
    'server/facilities.lua',
    'server/guide.lua',
    'server/components.lua',
    'server/equipment.lua',
    'server/bench.lua',
    'server/work.lua',
    'server/power.lua',
    'server/fire.lua',
    'server/rigs.lua',
    'server/chain.lua',
    'server/market.lua',
    'server/trade.lua',
    'server/colo.lua',
    'server/freight.lua',
    'server/access.lua',
    'server/admin.lua',
    'server/main.lua',
}

ui_page 'html/index.html'

files {
    'html/index.html',
    'html/style.css',
    'html/app.js',
    'html/mock.js',
    'html/fluid.html',
    'html/sound/*.wav',
    'html/vendor/fa/css/fontawesome.min.css',
    'html/vendor/fa/css/solid.min.css',
    'html/vendor/fa/webfonts/fa-solid-900.woff2',
    'html/vendor/lexend/lexend-variable.woff2',
    'html/vendor/mono/*.woff2',
    'html/img/*.png',
    'stream/nayzeee_cryptomining_props.ytyp',
}

data_file 'DLC_ITYP_REQUEST' 'stream/nayzeee_cryptomining_props.ytyp'

dependencies {
    '/onesync',
    'oxmysql',
}
