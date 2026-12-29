fx_version 'cerulean'
game 'gta5'
lua54 'yes'

name 'nayzeee-banking'
author 'NayZeee Development'
description 'Immersive banking — a site for every bank, bankers who talk, personal, shared, society and savings accounts, cards, loans, bills, scheduled transfers'
version '1.4.0'

shared_scripts {
    'lock.lua',
    '@ox_lib/init.lua',
    'config.lua',
    'locales/*.lua',
    'shared/locale.lua',
    'shared/sh_sites.lua',        -- which bank a branch belongs to
    'shared/sh_manager.lua'       -- what the Banking Manager changed, laid over config.lua
}

client_scripts {
    'client/cl_main.lua',
    'client/cl_banker.lua',       -- bank sites, and the bankers who talk
    'client/cl_atm.lua',
    'client/cl_atm_dui.lua',
    'client/cl_atm_props.lua',
    'client/cl_teller.lua',
    'client/cl_phone.lua',
    'client/cl_manager.lua'
}

server_scripts {
    '@oxmysql/lib/MySQL.lua',
    'server/console.lua',          -- the startup block and every console line
    'server/sv_framework.lua',     -- ESX / QBCore / Qbox, before anything else
    'server/sv_core.lua',
    'server/sv_cash.lua',          -- physical banknotes (Config.Cash), after the plain cash helpers
    'server/sv_multijob.lua',
    'server/sv_accounts.lua',
    'server/sv_teller.lua',
    'server/sv_cards.lua',
    'server/sv_session.lua',
    'server/sv_paper.lua',
    'server/sv_credit.lua',
    'server/sv_loans.lua',
    'server/sv_savings.lua',
    'server/sv_overdraft.lua',
    'server/sv_tiers.lua',         -- account tiers, the Vault lock, Pending money, pocket cash
    'server/sv_statements.lua',
    'server/sv_bills.lua',
    'server/sv_invoices.lua',      -- other billing scripts' invoices in the Bills tab
    'server/sv_payroll.lua',
    'server/sv_market.lua',
    'server/sv_phone.lua',
    'server/sv_bridge.lua',
    'server/sv_esx.lua',
    'server/sv_manager.lua'        -- /bankingmanager
}

ui_page 'web/index.html'

files {
    'web/index.html',
    'web/css/style.css',
    'web/js/app.js',
    'web/js/vault.js',            -- tiers, the Vault, Pending, the dashboard
    'web/css/manager.css',
    'web/css/theme.css',          -- the template look, over style.css and manager.css
    'web/css/sites.css',          -- the bank sites: window, sign-in, dark and light, the banker
    'web/mock.js',                -- browser preview only: does nothing in game
    'web/js/manager.js',
    'web/js/marks.js',            -- each bank's logo mark and artwork
    'web/js/sites.js',            -- colours, dark / light, address bar, sign-in
    'web/js/banker.js',           -- the conversation: voice, subtitles, choices

    'web/atm.html',
    'web/css/atm.css',
    'web/js/atm.js',

    'web/phone/index.html',
    'web/phone/app.js',
    'web/phone/style.css',
    'web/phone/icon.png',

    'web/assets/fonts/*.woff2',   -- Lexend (variable), bundled: no CDN
    'web/assets/fa/css/*.css',    -- Font Awesome 6 Free, solid only, bundled
    'web/assets/fa/webfonts/*.woff2',

    'web/images/*.png',
    'web/images/banks/*.png',     -- bank logos you drop in: fleeca.png, pacific.png...
    'web/images/cards/*.png',     -- the rendered cards the bank, phone and ATM show

    'web/sounds/voice/**/*.ogg',  -- the bankers' lines, by language and voice
    'web/sounds/*.ogg'            -- your own sounds dropped in here are served too (Config.Sounds.files)
}

dependencies {
    '/onesync',     -- the server checks where players are before cash moves
    'ox_lib',
    'oxmysql',
    -- and one of es_extended, qb-core or qbx_core (Config.Framework)
}

-- Left open so server owners can configure, translate and wire this into
-- their own resources. Everything else is protected.
escrow_ignore {
    'config.lua',
    'lock.lua',
    'locales/*.lua',
    'install/*',
    'server/sv_bridge.lua',     -- billing integrations
    'server/sv_invoices.lua',   -- other billing scripts' invoices
    'server/sv_esx.lua',        -- framework mirror
    'server/sv_multijob.lua',   -- multi-job adapters
    'server/sv_phone.lua',      -- phone contacts lookup
    'client/cl_phone.lua',      -- phone app registration
    'web/images/**/*',          -- so server owners can drop their own logo in
    'web/sounds/**/*'           -- and record their own lines and sounds
}
