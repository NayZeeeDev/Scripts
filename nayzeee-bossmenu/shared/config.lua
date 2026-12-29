Config = {}

Config.debug = false
Config.version = '1.0.0'

--[[ Auto-detect ------------------------------------------------------------
     Leave a value on 'auto' to use the first running resource from the list.
     Set it to one of the keys to force that adapter.                       ]]
Config.framework = 'auto' -- auto | esx | qb | qbx
Config.banking   = 'auto' -- auto | internal | renewed | qb-banking | okok | esx_addonaccount | qb-management
Config.inventory = 'auto' -- auto | ox | qb | ps | qs | esx_addoninventory | none
Config.clothing  = 'auto' -- auto | illenium | fivem | qb | skinchanger | native
Config.target    = 'auto' -- auto | ox | qb | none
Config.multijob  = 'auto' -- auto | ps | none   (Qbox multijob is handled by its bridge)

--[[ Look -------------------------------------------------------------------]]
Config.theme = {
    accent = '#08afa2', -- default accent, any hex works
    danger = '#e5484d', -- Close button and destructive actions only
}
Config.accentPresets = { '#08afa2', '#3b82f6', '#8b5cf6', '#f0b43c', '#3dd68c', '#94a3b8' }
Config.currency = '$'

--[[ Access -----------------------------------------------------------------]]
Config.admin = {
    command = 'bosscreator',
    ace = 'bossmenu.admin',                          -- add_ace group.admin bossmenu.admin allow
    groups = { 'admin', 'superadmin', 'god' },       -- framework groups that also count as admin
}
Config.menuCommand = false          -- e.g. 'bossmenu' lets bosses open the menu without a point
Config.interactDistance = 3.0       -- metres, checked on the server as well
Config.closeDistance = 12.0         -- walk further than this from the point and the session ends

--[[ Jobs -------------------------------------------------------------------]]
Config.importFrameworkJobs = true   -- existing jobs show up in the creator on first start
Config.unemployed = { job = 'unemployed', grade = 0 }
Config.ignoredJobs = { unemployed = true }
Config.maxGrade = 50
Config.societyPrefix = 'auto'       -- auto: 'society_' on ESX, plain job name on QBCore/Qbox

--[[ Money ------------------------------------------------------------------]]
Config.playerAccount = 'bank'       -- account used for deposits, withdrawals and pay
Config.quickAmounts = { 1000, 5000, 10000, 25000, 50000 }
Config.maxTransaction = 10000000    -- largest single deposit / withdrawal / transfer

Config.salary = {
    max = 5000,                     -- hard cap per paycheck, enforced on the server
}
Config.bonus = {
    maxPerEmployee = 50000,
}

Config.paycheck = {
    enabled = true,                 -- replaces the framework paycheck for every managed job
    intervalMinutes = 30,
    prorate = true,                 -- true: pay for the share of the interval worked. false: full pay once minActiveMinutes is met
    minActiveMinutes = 5,
    offDutyRate = 0.0,              -- 0.5 would accrue half pay while off duty
    societyFunded = true,           -- default for new jobs, switchable per job
}

--[[ Duty and AFK guard -----------------------------------------------------]]
Config.duty = {
    defaultOnDuty = true,           -- only used when the framework has no duty state
    tickSeconds = 15,
    idleMinutes = 10,               -- no movement and no camera change for this long pauses hours and pay
    flushMinutes = 5,               -- how often hours are written to SQL
}

--[[ Hiring -----------------------------------------------------------------]]
Config.hire = {
    distance = 10.0,
    promptSeconds = 30,
    offlineInviteDays = 7,          -- queued invites wait this long for the player to log in
    acceptKey = 'Y',                -- default binds, players can change them in GTA settings
    declineKey = 'BACK',
}

--[[ Alerts -----------------------------------------------------------------]]
Config.alerts = {
    singleWithdrawal = 50000,
    singleOrder = 50000,
    windowMinutes = 10,             -- several smaller moves that add up inside this window also alert
    windowTotal = 100000,
}

--[[ Store and deliveries ---------------------------------------------------]]
Config.store = {
    deliveryMinutes = 120,          -- default ETA for new jobs
    maxLineQuantity = 500,
    maxCartLines = 40,
    checkSeconds = 10,
    retryMinutes = 5,               -- a full stash is retried after this
    lowStockMinutes = 10,           -- how often low-stock templates look at their stash
}
Config.stash = { slots = 50, weight = 100000 }

--[[ Points -----------------------------------------------------------------]]
Config.points = {
    spawnDistance = 50.0,
    markerDistance = 15.0,
    interactKey = 38,               -- E
    markerType = 21,
    npcModel = 's_m_m_highsec_01',
    npcScenario = 'WORLD_HUMAN_CLIPBOARD',
    propModel = 'prop_laptop_01a',
}

-- 'auto' reads item pictures from the running inventory. For another folder: 'nui://my_inventory/html/images'
Config.itemImages = 'auto'

Config.logoHosts = {}               -- e.g. { 'i.imgur.com', 'r2.fivemanage.com' }; empty allows any https image

--[[ Detection --------------------------------------------------------------]]
local ORDER = {
    framework = { { 'qbx', 'qbx_core' }, { 'qb', 'qb-core' }, { 'esx', 'es_extended' } },
    banking = {
        { 'renewed', 'Renewed-Banking' }, { 'okok', 'okokBanking' }, { 'qb-banking', 'qb-banking' },
        { 'esx_addonaccount', 'esx_addonaccount' }, { 'qb-management', 'qb-management' },
    },
    inventory = {
        { 'ox', 'ox_inventory' }, { 'qs', 'qs-inventory' }, { 'ps', 'ps-inventory' },
        { 'qb', 'qb-inventory' }, { 'esx_addoninventory', 'esx_addoninventory' },
    },
    clothing = {
        { 'illenium', 'illenium-appearance' }, { 'fivem', 'fivem-appearance' },
        { 'qb', 'qb-clothing' }, { 'skinchanger', 'skinchanger' },
    },
    target = { { 'ox', 'ox_target' }, { 'qb', 'qb-target' } },
    multijob = { { 'ps', 'ps-multijob' } },
}
local FALLBACK = { framework = 'none', banking = 'internal', inventory = 'none', clothing = 'native', target = 'none', multijob = 'none' }

--- Resolves an adapter key. Server and client both call this once their dependencies are up.
function Config.detect(kind)
    local forced = Config[kind]
    if forced and forced ~= 'auto' then return forced end
    for _, entry in ipairs(ORDER[kind]) do
        local state = GetResourceState(entry[2])
        if state == 'started' or state == 'starting' then return entry[1] end
    end
    return FALLBACK[kind]
end

--- '#08afa2' -> '8 175 162', the form the stylesheet uses. Returns nil for anything that is not a hex colour.
function Config.hexToTriplet(hex)
    if type(hex) ~= 'string' then return nil end
    local clean = hex:gsub('#', '')
    if #clean == 3 then clean = clean:gsub('(%x)', '%1%1') end
    if #clean ~= 6 or not clean:match('^%x+$') then return nil end
    return ('%d %d %d'):format(tonumber(clean:sub(1, 2), 16), tonumber(clean:sub(3, 4), 16), tonumber(clean:sub(5, 6), 16))
end

Config.theme.accentTriplet = Config.hexToTriplet(Config.theme.accent) or '8 175 162'
Config.theme.dangerTriplet = Config.hexToTriplet(Config.theme.danger) or '229 72 77'
