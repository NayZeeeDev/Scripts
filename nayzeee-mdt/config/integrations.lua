-- Other scripts the MDT works with. Server only.
-- 'auto' = use what is running. A folder name = always that one. false = off.
-- Type mdtcheck in the server console to see what was found and whether it answers.
Config.Integrations = {
    phone     = 'auto',     -- lb-phone, yseries, nn_phone, 17mov_Phone, qs-smartphone(-pro), gksphone, okokPhone, npwd, roadphone, high-phone, renewed-phone, qb-phone
    garage    = 'auto',     -- nayzeee-garages, qs-advancedgarages, vms_garagesv2, jg-advancedgarages, cd_garage, esx_garage, qbx_garages, qb-garages
    housing   = 'auto',     -- every housing script that runs is read, see bridge/link/housing.lua
    ambulance = 'auto',     -- op-ambulancejob, wasabi_ambulance(_v2), esx_death, or what the framework itself knows
    inventory = 'auto',     -- ox_inventory, qs-inventory, codem-inventory, origen_inventory, tgiann-inventory, core_inventory, or the framework

    -- ── Phones ──────────────────────────────────────────────
    -- What people get on their phone. The in-game notification always comes too.
    phoneNotices = {
        fines   = true,     -- mail with the charges and the amount
        impound = true,     -- mail when their car is taken, a message when it is free again
        replies = true      -- answers to a 911 call
    },
    mailSender = { police = 'Police Department', ems = 'Medical Department' },

    -- Messages to these companies in the phone's services app become calls (lb-phone).
    -- Your department jobs are always included.
    companies = { police = 'police', ambulance = 'ems' },
    -- Numbers people can call or text (npwd)
    numbers = { ['911'] = 'police', ['912'] = 'ems' },
    followUp = 10,          -- minutes: another message from the same person is added to their open call

    -- ── People who go down ──────────────────────────────────
    -- nayzeee-ambulance sends its own calls, so it is left out here.
    downed = {
        everyone = true,    -- an EMS call for every downed player. false = only on-duty staff
        officers = true,    -- on-duty police and medics: "Officer down", to both services
        wait     = 10       -- seconds on the ground before the call is made
    },

    -- ── Impound ─────────────────────────────────────────────
    -- MDT lot -> lot id in your garage script. '*' is used for every lot that is not listed.
    lots = {
        ['vms_garagesv2'] = { ['*'] = 'ImpoundPolice' },
        ['esx_garage']    = { ['*'] = 'los_santos', ['Sandy Shores'] = 'sandy_shores', ['Paleto Bay'] = 'paleto_bay' },
        ['nayzeee-garages'] = {}        -- impound id from its admin panel, e.g. { ['Davis'] = 3 }. Empty = nearest
    },

    -- ── Weapons ─────────────────────────────────────────────
    registerSales = true,   -- ox_inventory: a gun bought in a shop with registered serials is put on the buyer's name

    -- Pictures of guns, medicine and evidence. 'auto' = from your inventory's own folder. false = only icons.
    -- Another folder: 'nui://my_images/items' (file name = item name, .png)
    itemImages = 'auto',

    monthSeconds = 60,      -- jail scripts that count in seconds: how long one month is

    -- ── Your own scripts ────────────────────────────────────
    -- Return a list: { label = 'Grove Street 1', address = 'Grove Street', x = 0.0, y = 0.0, z = 0.0, role = 'Owner' }
    customHomes = function(identifier) return {} end,
    -- to = { src = number or nil, id = identifier, number = phone number or nil }. Return true when it was sent.
    customMail = function(to, subject, text) return false end,
    -- Return true when your garage script took the car
    customImpound = function(data) return false end,
    customRelease = function(data) return false end
}
