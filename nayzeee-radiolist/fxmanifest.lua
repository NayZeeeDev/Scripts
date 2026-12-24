fx_version 'cerulean'
game 'gta5'
lua54 'yes'
use_experimental_fxv2_oal 'yes'

name 'nayzeee-radiolist'
author 'NAYZEEE'
description 'NAYZEEE Radio List - live channel bar and roster for pma-voice (ESX, QBCore, Qbox, standalone)'
version '1.5.0'
repository 'https://discord.gg/nayzeeedev'

-- Free and open source (GPL-3.0). A full rewrite of x-radiolist by Project-X, see README.

shared_scripts {
    'config.lua',
    'locales/*.lua',
    'shared/main.lua',
    'shared/weapons.lua',
}

client_scripts {
    'bridge/client.lua',
    'client/main.lua',
    'client/headshots.lua',
    'client/settings.lua',
    'client/activity.lua',
    'client/alerts.lua',
    'client/persist.lua',
}

server_scripts {
    'config_server.lua',
    'bridge/server.lua',
    'server/main.lua',
    'server/webhook.lua',
    'server/commands.lua',
    'server/admin.lua',
    'server/discord.lua',
    'server/activity.lua',
    'server/locks.lua',
    'server/alerts.lua',
    'server/stats.lua',
    'server/tags.lua',
    'server/integrations.lua',
    'server/persist.lua',
}

ui_page 'html/index.html'

files {
    'html/index.html',
    'html/css/*.css',
    'html/js/*.js',
    'html/fonts/*.woff2',
    'html/vendor/fa/css/*.css',
    'html/vendor/fa/webfonts/*',
}

-- pma-voice is not listed as a hard dependency so forks with another resource
-- name still work. Set Config.VoiceResource if yours is renamed.
