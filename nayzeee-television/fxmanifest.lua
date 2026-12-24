fx_version 'cerulean'
game 'gta5'
lua54 'yes'

name 'nayzeee-television'
author 'NAYZEEE'
description 'NAYZEEE Television — synced smart TVs, cinema screens, wall displays, remotes and phone control'
version '1.0.0'

shared_scripts {
    'config.lua',
    'shared/config_defaults.lua',
    'data/props.lua',
    'locales/*.lua',
    'shared/utils.lua',
}

server_scripts {
    'config_server.lua',
    'bridge/server.lua',
    'server/logs.lua',
    'server/storage.lua',
    'server/permissions.lua',
    'server/main.lua',
    'server/media.lua',
    'server/channels.lua',
    'server/admin.lua',
    'server/items.lua',
}

client_scripts {
    'bridge/client.lua',
    'client/main.lua',
    'client/render.lua',
    'client/interact.lua',
    'client/placement.lua',
    'client/remote.lua',
    'client/nui.lua',
    'client/admin.lua',
    'client/phone.lua',
}

ui_page 'html/ui/index.html'

files {
    'html/ui/*',
    'html/tv/*',
    'html/tv/vendor/*',
    'html/brand/*',
    'html/phone/*',
    'html/media/*',
    'html/vendor/fonts/*',
    'html/vendor/fa/css/*',
    'html/vendor/fa/webfonts/*',
}

dependencies {
    '/onesync',
}
