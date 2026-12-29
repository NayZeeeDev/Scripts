fx_version 'cerulean'
game 'gta5'
lua54 'yes'

name 'nayzeee-moneywash'
author 'nayzeee'
version '2.1.0'
description 'Money laundering: private facilities with washers, power, heat and crew, plus the street pipeline'

shared_scripts {
    '@ox_lib/init.lua',
    'config/config.lua',
    'config/locations.lua',
    'config/ops.lua',
    'shared/config.lua',
    'shared/utils.lua',
    'shared/catalog.lua',
    'shared/ops.lua',
    'shared/fit.lua',
    'shared/cash.lua',
}

server_scripts {
    '@oxmysql/lib/MySQL.lua',
    'config/sv_config.lua',
    'bridge/server.lua',
    'server/db.lua',
    'server/market.lua',
    'server/batches.lua',
    'server/stations.lua',
    'server/pallet.lua',
    'server/facility.lua',
    'server/counter.lua',
    'server/books.lua',
    'server/police.lua',
    'server/placement.lua',
    'server/admin.lua',
    'server/ops/core.lua',
    'server/ops/equip.lua',
    'server/ops/wash.lua',
    'server/ops/supply.lua',
    'server/ops/team.lua',
    'server/ops/work.lua',
    'server/ops/security.lua',
    'server/ops/admin.lua',
    'server/main.lua',
}

client_scripts {
    'bridge/client.lua',
    'client/nui.lua',
    'client/util.lua',
    'client/render.lua',
    'client/washer.lua',
    'client/printer.lua',
    'client/cutter.lua',
    'client/pallet.lua',
    'client/counter.lua',
    'client/facility.lua',
    'client/common.lua',
    'client/books.lua',
    'client/police.lua',
    'client/placement.lua',
    'client/ops/core.lua',
    'client/ops/money.lua',
    'client/ops/world.lua',
    'client/ops/ghost.lua',
    'client/ops/laptop.lua',
    'client/ops/table.lua',
    'client/ops/count.lua',
    'client/ops/repair.lua',
    'client/ops/street.lua',
    'client/main.lua',
}

ui_page 'web/index.html'

files {
    'web/index.html',
    'web/*.js',
    'web/*.css',
    'web/screen.html',
    'web/lcd.html',
    'web/counter.html',
    'web/fonts/*.woff2',
    'web/img/*.png',
    'web/sound/*.wav',
    'stream/nzmw_props.ytyp',
    'stream/nzmw_shells.ytyp',
}

data_file 'DLC_ITYP_REQUEST' 'stream/nzmw_props.ytyp'
data_file 'DLC_ITYP_REQUEST' 'stream/nzmw_shells.ytyp'

dependencies {
    '/onesync',
    'ox_lib',
    'oxmysql',
    'bzzz_money', -- props of the street machines: keep the pack as its own resource and start it first
}
