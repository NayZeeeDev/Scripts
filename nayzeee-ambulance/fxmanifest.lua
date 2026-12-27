fx_version 'cerulean'
game 'gta5'
lua54 'yes'

name 'nayzeee-ambulance'
author 'NAYZEEE'
description 'NAYZEEE Ambulance - wounded state, field care, hospital and hands-on procedures'
version '1.0.0'

shared_scripts {
    '@ox_lib/init.lua',
    'shared/init.lua',
    'config.lua',
    'locales/*.lua',
    'bridge/shared.lua',
}

client_scripts {
    'bridge/client/*.lua',
    -- the order matters here
    'client/core/state.lua',
    'client/core/ui.lua',
    'client/core/props.lua',
    'client/core/cam.lua',
    'client/core/points.lua',
    'client/core/pose.lua',
    'client/core/view.lua',
    'client/core/screens.lua',
    'client/core/treat.lua',
    'client/modules/*.lua',
}

server_scripts {
    '@oxmysql/lib/MySQL.lua',
    'bridge/server/*.lua',
    'server/core/*.lua',
    'server/modules/*.lua',
}

ui_page 'web/index.html'

-- '**' is required for sub folders: FiveM does not match a folder written as a lone '*'
files {
    'web/index.html',
    'web/core/**/*',
    'web/fonts/**/*',
    'web/vendor/**/*',
    'web/views/**/*',
    'web/dui/**/*',
    'web/img/**/*',
    'stream/nz_amb_props.ytyp',
}

data_file 'DLC_ITYP_REQUEST' 'stream/nz_amb_props.ytyp'

dependencies {
    '/onesync',
    'ox_lib',
    'oxmysql',
}

escrow_ignore {
    'config.lua',
    'locales/*.lua',
    'bridge/**/*.lua',
    'sql/*',
}
