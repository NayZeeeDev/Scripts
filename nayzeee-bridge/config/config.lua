Config = {}

-- ═══════════════════════════════════════════════════════════
--  SYSTEMS
--  'auto' finds what is running. Or type the resource name.
--  'none' turns a system off.
-- ═══════════════════════════════════════════════════════════
Config.Framework = 'auto'   -- 'qbx_core' | 'qb-core' | 'es_extended' | 'standalone' (no framework at all)

Config.Systems = {
    inventory = 'auto',     -- ox_inventory, jaksam, qs-inventory(-pro), codem, tgiann, origen, core, ps, lj, qb
    society   = 'auto',     -- nayzeee-banking, Renewed-Banking, okokBanking, fd_banking, qb-banking, qb-management, esx_addonaccount and more
    dispatch  = 'auto',     -- nayzeee-mdt, nayzeee-police, wasabi_mdt, rcore, cd, qs, core, ps. 'internal' = the bridge's own alert
    phone     = 'auto',     -- lb-phone, yseries, yflip, nn_phone, 17mov_Phone, qs-smartphone(-pro), gksphone, okokPhone,
                            -- npwd, roadphone, high-phone, renewed-phone, qb-phone
    housing   = 'auto',     -- qb-houses, qb-apartments, qbx_properties, ps, esx_property, qs, loaf, vms, rtx, nolag, op, rcore, Rx, tk, bcs
                            -- 'auto' reads all that run, a name reads only that one
    keys      = 'auto',     -- nayzeee-garages, qbx, qb, wasabi_carlock, MrNewb, qs, Renewed, vehicles_keys and more
    fuel      = 'auto',     -- ox_fuel, LegacyFuel, cdn-fuel, ps-fuel, lj-fuel and more. 'native' = GTA fuel
    target    = 'auto',     -- sleepless_interact, ox_target, qb-target, and every script that takes the place of one of the last two
    clothing  = 'auto',     -- illenium-appearance, fivem-appearance, qb-clothing, esx_skin, 'native'
    multijob  = 'auto',     -- ps-multijob, nayzeee-multijob, esx_multijob, qb-multijob. Qbox has several jobs itself
    voice     = 'auto',     -- pma-voice, for phone calls
    medical   = 'auto',     -- wasabi_ambulance. Others are recognised by what they set on the player
    police    = 'auto',     -- nayzeee-police, wasabi_police: who is cuffed. Others the same way
    notify    = 'auto',     -- 'auto' = nayzeee-notify if you own it, else the bridge's own. Or ox_lib, okokNotify, ...
    prompt    = 'auto',     -- 'auto' = nayzeee-notify if you own it, else the bridge's own. Or ox_lib, okokTextUI
    progress  = 'auto'      -- 'auto' = the bridge's own. Or ox_lib
}

-- ═══════════════════════════════════════════════════════════
--  ADMINS
--  Anyone in these framework groups, or with this ACE:
--  add_ace group.admin nayzeee.admin allow
-- ═══════════════════════════════════════════════════════════
Config.AdminGroups = { 'god', 'superadmin', 'admin' }
Config.AdminAce = 'nayzeee.admin'

Config.Command = 'nzbridge' -- status panel in game, status list in the server console

-- ═══════════════════════════════════════════════════════════
--  INTERFACE
-- ═══════════════════════════════════════════════════════════
Config.UI = {
    notifyPosition = 'top',     -- 'top' | 'top-right' | 'top-left'
    notifyDuration = 5000,      -- ms
    cancelKey = 73,             -- X, stops a progress bar that can be cancelled
    cancelLabel = 'X'           -- how that key is shown
}

-- QBCore and Qbox have no account for dirty money: there it is this item. false = none. ESX uses its own account.
Config.BlackMoneyItem = 'black_money'

-- Used by the bridge's own police alert ('internal')
Config.Dispatch = {
    jobs = { 'police', 'sheriff' },
    blip = { sprite = 161, color = 1, scale = 1.0, seconds = 90, radius = 0.0 },
    sound = true
}

-- Item pictures. 'auto' uses the folder of your inventory. Or type a folder: 'nui://my_inventory/images'. false = none
Config.ItemImages = 'auto'

Config.Debug = false
