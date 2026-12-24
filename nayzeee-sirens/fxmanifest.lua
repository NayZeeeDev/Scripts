fx_version 'cerulean'
game 'gta5'
lua54 'yes'

name 'nayzeee-sirens'
author 'NAYZEEE Development'
description 'Siren, emergency light and traffic advisor controller'
version '1.0.0'

shared_scripts { 'config/config.lua', 'config/tones.lua', 'config/vehicles.lua', 'config/frame.lua', 'shared/state.lua' }
client_scripts { 'client/fleet.lua', 'client/lights.lua', 'client/control.lua', 'client/auto.lua', 'client/keys.lua', 'client/ui.lua' }
server_scripts { 'server/main.lua' }

ui_page 'web/index.html'
files { 'web/index.html', 'web/css/*.css', 'web/js/*.js', 'web/fonts/*.woff2', 'web/img/*' }
