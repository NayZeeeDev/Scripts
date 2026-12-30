--[[
    ███╗   ██╗ █████╗ ██╗   ██╗███████╗███████╗███████╗
    ████╗  ██║██╔══██╗╚██╗ ██╔╝╚══███╔╝██╔════╝██╔════╝
    ██╔██╗ ██║███████║ ╚████╔╝   ███╔╝ █████╗  █████╗
    ██║╚██╗██║██╔══██║  ╚██╔╝   ███╔╝  ██╔══╝  ██╔══╝
    ██║ ╚████║██║  ██║   ██║   ███████╗███████╗███████╗
    ╚═╝  ╚═══╝╚═╝  ╚═╝   ╚═╝   ╚══════╝╚══════╝╚══════╝

    NAYZEEE BILLING - 1.0.0
    Discord: discord.gg/nayzeeedev

    Societies live in societies.lua, invoice presets in presets.lua,
    every player-facing text in locales/<lang>.json.
]]

Config = {}

--  ██████╗ ███████╗███╗   ██╗███████╗██████╗  █████╗ ██╗
-- ██╔════╝ ██╔════╝████╗  ██║██╔════╝██╔══██╗██╔══██╗██║
-- ██║  ███╗█████╗  ██╔██╗ ██║█████╗  ██████╔╝███████║██║
-- ██║   ██║██╔══╝  ██║╚██╗██║██╔══╝  ██╔══██╗██╔══██║██║
-- ╚██████╔╝███████╗██║ ╚████║███████╗██║  ██║██║  ██║███████╗
--  ╚═════╝ ╚══════╝╚═╝  ╚═══╝╚══════╝╚═╝  ╚═╝╚═╝  ╚═╝╚══════╝

-- Framework, inventory, target, notifications and society money come from nayzeee-bridge
-- (its config/config.lua; a framework it does not know goes in its custom/server.lua). Type nzbridge in the console to see what it found.
Config.Locale = 'en'           -- locales/<Locale>.json
Config.Currency = '$'
Config.CurrencyPosition = 'before' -- 'before' ($100) or 'after' (100€)
Config.Debug = false

-- Keymapping (players can rebind in Settings > Key Bindings > FiveM)
Config.Keybind = {
    Enabled = true,
    Command = 'billing',
    Key = 'F7',
    Description = 'Open billing',
}

Config.AdminCommand = 'billingadmin'  -- opens billing on the Billing Admin page

-- ██╗███╗   ██╗██╗   ██╗ ██████╗ ██╗ ██████╗███████╗███████╗
-- ██║████╗  ██║██║   ██║██╔═══██╗██║██╔════╝██╔════╝██╔════╝
-- ██║██╔██╗ ██║██║   ██║██║   ██║██║██║     █████╗  ███████╗
-- ██║██║╚██╗██║╚██╗ ██╔╝██║   ██║██║██║     ██╔══╝  ╚════██║
-- ██║██║ ╚████║ ╚████╔╝ ╚██████╔╝██║╚██████╗███████╗███████║
-- ╚═╝╚═╝  ╚═══╝  ╚═══╝   ╚═════╝ ╚═╝ ╚═════╝╚══════╝╚══════╝

Config.Invoices = {
    MaxAmount = 1000000,
    MaxItems = 25,
    MaxQuantity = 100,
    MaxNoteLength = 250,
    MaxDistance = 10.0,           -- recipients must be this close (citizen invoices). false = anywhere
    DueDays = 7,                  -- default; societies can override with dueDays
    AllowCustomDueDays = true,
    MaxDueDays = 30,
    Cooldown = 3,                 -- seconds between invoices per player
    MaxOpenPerRecipient = 15,     -- open invoices one sender (person or society) can have on one recipient

    -- References: <PREFIX>-<8 random characters>, e.g. LSPD-7KQ2MZ4P.
    -- The random part keeps "pay by reference" safe: references can't be guessed.
    PersonalPrefix = 'INV',

    AllowDisputes = true,
    SenderCancelMinutes = 60,     -- senders can cancel their own unpaid invoice within this window (managers/admins always). 0 = always
}

-- ██████╗ ███████╗██████╗ ███████╗ ██████╗ ███╗   ██╗ █████╗ ██╗
-- ██╔══██╗██╔════╝██╔══██╗██╔════╝██╔═══██╗████╗  ██║██╔══██╗██║
-- ██████╔╝█████╗  ██████╔╝███████╗██║   ██║██╔██╗ ██║███████║██║
-- ██╔═══╝ ██╔══╝  ██╔══██╗╚════██║██║   ██║██║╚██╗██║██╔══██║██║
-- ██║     ███████╗██║  ██║███████║╚██████╔╝██║ ╚████║██║  ██║███████╗
-- ╚═╝     ╚══════╝╚═╝  ╚═╝╚══════╝ ╚═════╝ ╚═╝  ╚═══╝╚═╝  ╚═╝╚══════╝

Config.Personal = {
    Enabled = true,               -- anyone can send personal invoices
    AllowCustomItems = true,      -- custom reasons / amounts
    AllowSocietyRecipients = true,-- citizens can bill configured societies (e.g. a contractor billing the police)
    VAT = false,                  -- add VAT to personal invoices
    CashRequiresCollection = false, -- cash payments to a personal sender must be collected at a bank teller
}

-- ██████╗  █████╗ ██╗   ██╗███╗   ███╗███████╗███╗   ██╗████████╗
-- ██╔══██╗██╔══██╗╚██╗ ██╔╝████╗ ████║██╔════╝████╗  ██║╚══██╔══╝
-- ██████╔╝███████║ ╚████╔╝ ██╔████╔██║█████╗  ██╔██╗ ██║   ██║
-- ██╔═══╝ ██╔══██║  ╚██╔╝  ██║╚██╔╝██║██╔══╝  ██║╚██╗██║   ██║
-- ██║     ██║  ██║   ██║   ██║ ╚═╝ ██║███████╗██║ ╚████║   ██║
-- ╚═╝     ╚═╝  ╚═╝   ╚═╝   ╚═╝     ╚═╝╚══════╝╚═╝  ╚═══╝   ╚═╝

Config.Payment = {
    Methods = { bank = true, cash = true },
    AllowPartial = true,          -- installments
    MinPartialAmount = 50,
    PayByReference = true,        -- anyone with the reference can pay it from their own cash/bank

    -- Where society invoice money goes: 'society' (bank account) or 'employee' (issuer)
    SocietyDestination = 'society',

    -- Bank tellers where personal cash payments are collected (when CashRequiresCollection)
    BankTellers = {
        vector3(149.56, -1042.09, 29.37),
        vector3(-1212.98, -330.77, 37.79),
        vector3(-2962.58, 482.63, 15.7),
        vector3(313.82, -278.96, 54.16),
        vector3(-351.23, -49.58, 49.04),
        vector3(1175.07, 2706.41, 38.09),
    },
}

-- ██╗   ██╗ █████╗ ████████╗
-- ██║   ██║██╔══██╗╚══██╔══╝
-- ██║   ██║███████║   ██║
-- ╚██╗ ██╔╝██╔══██║   ██║
--  ╚████╔╝ ██║  ██║   ██║
--   ╚═══╝  ╚═╝  ╚═╝   ╚═╝

Config.VAT = {
    Enabled = true,
    Rate = 0.08,                  -- 8%. Societies can override with vat = 0.25 or vat = false
    Society = false,              -- route collected VAT to this society account, e.g. 'government'. false = stays with the issuer
}

-- ██████╗ ███████╗██╗   ██╗███████╗███╗   ██╗██╗   ██╗███████╗    ███████╗██╗  ██╗ █████╗ ██████╗ ███████╗
-- ██╔══██╗██╔════╝██║   ██║██╔════╝████╗  ██║██║   ██║██╔════╝    ██╔════╝██║  ██║██╔══██╗██╔══██╗██╔════╝
-- ██████╔╝█████╗  ██║   ██║█████╗  ██╔██╗ ██║██║   ██║█████╗      ███████╗███████║███████║██████╔╝█████╗
-- ██╔══██╗██╔══╝  ╚██╗ ██╔╝██╔══╝  ██║╚██╗██║██║   ██║██╔══╝      ╚════██║██╔══██║██╔══██║██╔══██╗██╔══╝
-- ██║  ██║███████╗ ╚████╔╝ ███████╗██║ ╚████║╚██████╔╝███████╗    ███████║██║  ██║██║  ██║██║  ██║███████╗
-- ╚═╝  ╚═╝╚══════╝  ╚═══╝  ╚══════╝╚═╝  ╚═══╝ ╚═════╝ ╚══════╝    ╚══════╝╚═╝  ╚═╝╚═╝  ╚═╝╚═╝  ╚═╝╚══════╝

-- Share of society invoice revenue (excluding VAT) paid to the employee who issued it
Config.RevenueShare = {
    Enabled = true,
    Percent = 0.10,               -- societies can override with revenueShare = 0.15
}

-- ████████╗██╗██████╗ ███████╗
-- ╚══██╔══╝██║██╔══██╗██╔════╝
--    ██║   ██║██████╔╝███████╗
--    ██║   ██║██╔═══╝ ╚════██║
--    ██║   ██║██║     ███████║
--    ╚═╝   ╚═╝╚═╝     ╚══════╝

Config.Tips = {
    Enabled = true,               -- on society invoices (societies can disable with allowTips = false)
    Presets = { 0, 10, 15, 20 },
    MaxPercent = 50,
    Recipient = 'employee',       -- 'employee' or 'society'
}

--  ██████╗ ██╗   ██╗███████╗██████╗ ██████╗ ██╗   ██╗███████╗
-- ██╔═══██╗██║   ██║██╔════╝██╔══██╗██╔══██╗██║   ██║██╔════╝
-- ██║   ██║██║   ██║█████╗  ██████╔╝██║  ██║██║   ██║█████╗
-- ██║   ██║╚██╗ ██╔╝██╔══╝  ██╔══██╗██║  ██║██║   ██║██╔══╝
-- ╚██████╔╝ ╚████╔╝ ███████╗██║  ██║██████╔╝╚██████╔╝███████╗
--  ╚═════╝   ╚═══╝  ╚══════╝╚═╝  ╚═╝╚═════╝  ╚═════╝ ╚══════╝

Config.Overdue = {
    Enabled = true,
    CheckInterval = 5,            -- minutes
    LateFee = 0.10,               -- one-time fee when an invoice expires (0 = off)
    MaxLateFee = 25000,

    -- 'flag'    = mark overdue only
    -- 'collect' = charge the recipient's bank automatically (society recipients: their society account)
    Mode = 'collect',
    CollectAfterDays = 2,         -- days past due before collecting
    IncludeOffline = true,        -- also collect from offline characters (framework bridge / banking)
    AllowNegative = false,        -- false = only collect when they can cover it
}

-- ██████╗  █████╗ ███╗   ██╗██╗  ██╗██╗███╗   ██╗ ██████╗
-- ██╔══██╗██╔══██╗████╗  ██║██║ ██╔╝██║████╗  ██║██╔════╝
-- ██████╔╝███████║██╔██╗ ██║█████╔╝ ██║██╔██╗ ██║██║  ███╗
-- ██╔══██╗██╔══██║██║╚██╗██║██╔═██╗ ██║██║╚██╗██║██║   ██║
-- ██████╔╝██║  ██║██║ ╚████║██║  ██╗██║██║ ╚████║╚██████╔╝
-- ╚═════╝ ╚═╝  ╚═╝╚═╝  ╚═══╝╚═╝  ╚═╝╚═╝╚═╝  ╚═══╝ ╚═════╝

Config.BankingIntegration = 'auto'
--[[
    'auto' uses the society banking nayzeee-bridge found (nayzeee-banking, qb-banking, okokBanking, Renewed-Banking,
    qb-management, esx_addonaccount, wasabi_banking, fd_banking, jobs_creator, bcs_companymanager, ...).
    Or name one of those to use it even when the bridge picked another ('framework' = esx_addonaccount),
    'custom' for Config.Banking.Custom below, or 'none'.

    Personal invoices never need a banking resource. Society invoices need a society backend.
]]

Config.Banking = {
    EsxSocietyPrefix = 'society_',  -- esx_billing compatibility: 'society_police' is the police society
    LogTransactions = true,       -- write statements where the banking script supports it
    CreateSocietyAccounts = true, -- open a bank account for societies that have none (nayzeee-banking, Renewed-Banking, qb-banking, esx_addonaccount)

    -- nayzeee-banking: charge personal bank money through its ledger (labelled "Invoice LSPD-7KQ2MZ4P")
    NayzeeePersonalAccounts = true,

    -- Config.BankingIntegration = 'custom'
    Custom = {
        AddMoney = function(society, amount, reason) return false end,
        RemoveMoney = function(society, amount, reason) return false end,
        GetBalance = function(society) return nil end,
    },
}

-- ██╗████████╗███████╗███╗   ███╗███████╗
-- ██║╚══██╔══╝██╔════╝████╗ ████║██╔════╝
-- ██║   ██║   █████╗  ██╔████╔██║███████╗
-- ██║   ██║   ██╔══╝  ██║╚██╔╝██║╚════██║
-- ██║   ██║   ███████╗██║ ╚═╝ ██║███████║
-- ╚═╝   ╚═╝   ╚══════╝╚═╝     ╚═╝╚══════╝

Config.Items = {
    -- Physical invoice handed to online citizen recipients. Using it opens the paper invoice (pay from there)
    Invoice = { Enabled = true, Name = 'billing_invoice', RemoveWhenPaid = true },
    -- Receipt handed to whoever pays
    Receipt = { Enabled = true, Name = 'billing_receipt' },
    -- "Print invoice" from the row menu gives the viewer a copy of the invoice item
    AllowPrint = true,
}

-- ██████╗ ███████╗ ██████╗ ██╗███████╗████████╗███████╗██████╗ ███████╗
-- ██╔══██╗██╔════╝██╔════╝ ██║██╔════╝╚══██╔══╝██╔════╝██╔══██╗██╔════╝
-- ██████╔╝█████╗  ██║  ███╗██║███████╗   ██║   █████╗  ██████╔╝███████╗
-- ██╔══██╗██╔══╝  ██║   ██║██║╚════██║   ██║   ██╔══╝  ██╔══██╗╚════██║
-- ██║  ██║███████╗╚██████╔╝██║███████║   ██║   ███████╗██║  ██║███████║
-- ╚═╝  ╚═╝╚══════╝ ╚═════╝ ╚═╝╚══════╝   ╚═╝   ╚══════╝╚═╝  ╚═╝╚══════╝

Config.Registers = {
    Enabled = true,
    InteractionMethod = 'target', -- 'target' (any target script nayzeee-bridge finds) or 'textui' (key prompt)
    MaxCustomerDistance = 5.0,
    DeclineCancelsInvoice = true,
    LeaveKey = 'BACK',            -- customer key to leave the counter (rebindable)
    TextUI = { EmployeeText = '[E] Use register', CustomerText = '[E] View order', Key = 38 },
    Target = {
        EmployeeIcon = 'fa-solid fa-cash-register', EmployeeLabel = 'Use register',
        CustomerIcon = 'fa-solid fa-receipt', CustomerLabel = 'View order',
    },
    Blip = { Enabled = false, Sprite = 52, Color = 2, Scale = 0.6 },
    Debug = false,                -- placement ray info in F8

    -- In-game placement (Billing Admin page, /billingadmin)
    --   Spawn prop: a till prop follows your crosshair (raycast); rotate it and place it on the counter
    --   Existing register: aim a line + ball at the till that's already in the map; the cylinder shows the third-eye radius
    Placement = {
        Distance = 12.0,          -- how far the placement ray reaches (m)
        DefaultRadius = 1.0,      -- third-eye / interaction radius for new registers (scroll to change while marking)
        PropDistance = 60.0,      -- spawned till props are created when a player is this close
        Props = {
            { model = 'prop_till_01', label = 'Till (classic)' },
            { model = 'prop_till_02', label = 'Till (modern)' },
            { model = 'prop_till_03', label = 'Till (compact)' },
        },
    },

    -- Registers from config (admins can also add them in-game on the Billing Admin page)
    -- Optional: model = 'prop_till_01', heading = 90.0 to spawn a till prop at the spot
    List = {
        { id = 'burgershot_counter1', label = 'Burgershot Counter', society = 'burgershot', coords = vector3(197.42, -850.75, 30.96), radius = 2.0 },
    },
}

--  █████╗ ██████╗ ███╗   ███╗██╗███╗   ██╗
-- ██╔══██╗██╔══██╗████╗ ████║██║████╗  ██║
-- ███████║██║  ██║██╔████╔██║██║██╔██╗ ██║
-- ██╔══██║██║  ██║██║╚██╔╝██║██║██║╚██╗██║
-- ██║  ██║██████╔╝██║ ╚═╝ ██║██║██║ ╚████║
-- ╚═╝  ╚═╝╚═════╝ ╚═╝     ╚═╝╚═╝╚═╝  ╚═══╝

Config.Admin = {
    Ace = 'nayzeee.billing.admin',      -- add_ace group.admin nayzeee.billing.admin allow
    Groups = { 'god', 'admin', 'superadmin', 'owner', 'dev', 'developer' },
    AllowDelete = true,                 -- delete single invoice records
    AllowClearIdentifier = true,        -- delete every record involving an identifier
}

-- ███╗   ██╗ ██████╗ ████████╗██╗███████╗██╗   ██╗
-- ████╗  ██║██╔═══██╗╚══██╔══╝██║██╔════╝╚██╗ ██╔╝
-- ██╔██╗ ██║██║   ██║   ██║   ██║█████╗   ╚████╔╝
-- ██║╚██╗██║██║   ██║   ██║   ██║██╔══╝    ╚██╔╝
-- ██║ ╚████║╚██████╔╝   ██║   ██║██║        ██║
-- ╚═╝  ╚═══╝ ╚═════╝    ╚═╝   ╚═╝╚═╝        ╚═╝

Config.Notify = {
    -- 'auto': the notification script nayzeee-bridge uses (its Config.Systems.notify: ox_lib, ESX, QBCore, Qbox, okok, ...)
    -- 'custom': Config.Notify.Custom below. All billing notifications use this, including the ones from inside the billing window
    System = 'auto',
    Duration = 5000,
    Sounds = true,
    Custom = function(title, message, kind) end,   -- kind: 'success' | 'error' | 'warning' | 'info'
}

-- ██╗      ██████╗  ██████╗ ███████╗
-- ██║     ██╔═══██╗██╔════╝ ██╔════╝
-- ██║     ██║   ██║██║  ███╗███████╗
-- ██║     ██║   ██║██║   ██║╚════██║
-- ███████╗╚██████╔╝╚██████╔╝███████║
-- ╚══════╝ ╚═════╝  ╚═════╝ ╚══════╝

Config.Logs = {
    Enabled = true,
    System = 'discord',           -- 'discord' (webhooks below) / 'bridge' (nayzeee-bridge config/server.lua, channel 'billing') / 'ox_lib' / 'custom' / 'none'
    Webhook = '',                 -- default webhook
    Webhooks = {                  -- per event, falls back to Webhook
        invoice_created = '', invoice_paid = '', invoice_cancelled = '', invoice_refunded = '',
        invoice_disputed = '', invoice_collected = '', admin = '',
    },
    Name = 'NAYZEEE Billing',
    Color = 571298,
    Custom = function(event, source, data) end,
}

-- ██╗   ██╗██╗
-- ██║   ██║██║
-- ██║   ██║██║
-- ██║   ██║██║
-- ╚██████╔╝██║
--  ╚═════╝ ╚═╝

Config.UI = {
    -- Every colour in the interface comes from here (hex)
    Colors = {
        accent = '#08afa2',       -- teal (the UI uses it as an "R G B" triplet, any hex works)
        accentHi = '#0fd4c4',
        accentLo = '#067d74',
        chartReceived = '#08afa2',-- weekly summary: money in
        chartPaid = '#58a6ff',    -- weekly summary: money out
        danger = '#e5484d',       -- destructive actions only (delete, cancel, refund)
        warning = '#f0b43c',      -- overdue, alerts
        success = '#3dd68c',
        background = '#07080a',
    },
    Title = 'Billing',
    Brand = 'NAYZEEE',
    PageSize = 8,                 -- rows per table page
    ShowClock = true,
}

--  ██████╗ ██████╗ ███╗   ███╗██████╗  █████╗ ████████╗
-- ██╔════╝██╔═══██╗████╗ ████║██╔══██╗██╔══██╗╚══██╔══╝
-- ██║     ██║   ██║██╔████╔██║██████╔╝███████║   ██║
-- ██║     ██║   ██║██║╚██╔╝██║██╔═══╝ ██╔══██║   ██║
-- ╚██████╗╚██████╔╝██║ ╚═╝ ██║██║     ██║  ██║   ██║
--  ╚═════╝ ╚═════╝ ╚═╝     ╚═╝╚═╝     ╚═╝  ╚═╝   ╚═╝

Config.Compat = {
    -- Accept esx_billing:sendBill and the esx_billing:getBills / payBill callbacks (when esx_billing isn't running).
    -- If nayzeee-banking is installed, remove 'esx_billing:sendBill' from its Config.Bridge.events.
    EsxBilling = true,
}

-- ██╗███╗   ███╗██████╗  ██████╗ ██████╗ ████████╗
-- ██║████╗ ████║██╔══██╗██╔═══██╗██╔══██╗╚══██╔══╝
-- ██║██╔████╔██║██████╔╝██║   ██║██████╔╝   ██║
-- ██║██║╚██╔╝██║██╔═══╝ ██║   ██║██╔══██╗   ██║
-- ██║██║ ╚═╝ ██║██║     ╚██████╔╝██║  ██║   ██║
-- ╚═╝╚═╝     ╚═╝╚═╝      ╚═════╝ ╚═╝  ╚═╝   ╚═╝

-- One-off imports: run `billingimport <system>` in the server console.
-- Systems: esx_billing, okokBilling, qb-phone. Already imported rows are skipped.
Config.Import = {
    Enabled = true,
}
