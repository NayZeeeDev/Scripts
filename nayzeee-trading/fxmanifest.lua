fx_version 'cerulean'
game 'gta5'
lua54 'yes'

description 'Day trading terminal on a placeable laptop or handheld tablet'
version '5.0.0'

shared_scripts {
    '@ox_lib/init.lua',
    'shared/config.lua',
    'shared/math.lua',
}

client_scripts {
    'bridge/client.lua',
    'client/nui.lua',
    'client/dui.lua',
    'client/prop_cam.lua',
    'client/tablet.lua',
}

server_scripts {
    '@oxmysql/lib/MySQL.lua',
    'bridge/server.lua',
    'server/database.lua',
    'server/market_engine.lua',
    'server/broker.lua',
    'server/security.lua',
    'server/alerts.lua',
    'server/props.lua',
    'server/api.lua',
}

ui_page 'html/index.html'

files {
    'html/index.html',
    'html/dui.html',
    'html/css/*.css',
    'html/js/*.js',
    'html/fonts/*.woff2',
    'sql/migrations/*.sql',
}

-- Custom laptop asset: drop prop_trading_laptop_01.ydr/.ytd/.ytyp into stream/ and uncomment.
-- files { 'stream/prop_trading_laptop_01.ytyp' }
-- data_file 'DLC_ITYP_REQUEST' 'stream/prop_trading_laptop_01.ytyp'

dependencies { 'oxmysql', 'ox_lib' }
