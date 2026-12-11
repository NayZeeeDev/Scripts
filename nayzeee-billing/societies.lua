-- ███████╗ ██████╗  ██████╗██╗███████╗████████╗██╗███████╗███████╗
-- ██╔════╝██╔═══██╗██╔════╝██║██╔════╝╚══██╔══╝██║██╔════╝██╔════╝
-- ███████╗██║   ██║██║     ██║█████╗     ██║   ██║█████╗  ███████╗
-- ╚════██║██║   ██║██║     ██║██╔══╝     ██║   ██║██╔══╝  ╚════██║
-- ███████║╚██████╔╝╚██████╗██║███████╗   ██║   ██║███████╗███████║
-- ╚══════╝ ╚═════╝  ╚═════╝╚═╝╚══════╝   ╚═╝   ╚═╝╚══════╝╚══════╝

--[[
    Societies are detected from your framework's jobs (ESX jobs table, QBCore shared jobs, Qbox jobs):
    every job with a boss grade becomes a society automatically, named after the job's label, with its
    boss grade as the manager grade. Nothing has to be listed here for that to work.

    Config.Societies below is only for OVERRIDES (key = job name). Every field is optional:

    enabled        false to stop a detected job from being a society
    label          Display name (default: the job label)
    short          Short tag for chips and the reference prefix, e.g. LSPD-7KQ2MZ4P (default: initials of the label)
    jobs           Extra jobs that bill as this society
    account        Society bank account name (default: the job name)
    sendGrade      Lowest grade that can send invoices as the society (default 0)
    manageGrade    Lowest grade with full management (default: the boss grade, else the highest grade)
    billable       Other people / societies can send invoices to this society (default true)
    vat            VAT rate override (0.25) or false for VAT-exempt
    revenueShare   Employee share override (0.15) or false
    allowCustom    Custom reasons / amounts (default true)
    allowTips      Tips on this society's invoices (default true)
    dueDays        Default days until due
    color          Accent for chips (hex, default: picked from the label)
    webhook        Discord webhook for this society's logs
    standalone     true to keep this society even though the framework has no job with this name

    A job listed here is a society even if it has no boss grade. Entries for jobs your framework doesn't have
    are ignored (the server console lists them) unless they have standalone = true.

    Permission groups (Permissions page) start from the grades above:
      grade >= manageGrade (or framework boss) -> manager, grade >= sendGrade -> sales, below -> limited.
    Managers then assign employees to any group and change what each group can do, in-game.
]]

Config.SocietyDetection = {
    Enabled = true,
    Mode = 'boss',                  -- 'boss': jobs that have a boss grade / 'all': every job
    Exclude = { 'unemployed', 'unemployed2', 'none', 'civilian' },  -- never societies
    RefreshMinutes = 10,            -- pick up jobs created while the server runs (0 = only at start)
}

Config.Societies = {
    -- Examples: only what differs from the defaults. Remove any you don't need; jobs your framework
    -- doesn't have are ignored. Uncomment label / short to rename a society in billing.
    ['police'] = {
        -- label = 'Los Santos Police Department', short = 'LSPD',
        vat = false,            -- fines carry no VAT
        revenueShare = 0.05,
        allowTips = false,
        dueDays = 7,
        color = '#5b8def',
    },

    ['ambulance'] = {
        vat = false,
        allowTips = false,
        dueDays = 7,
        color = '#e5484d',
    },

    ['mechanic'] = {
        color = '#e5a50a',
    },

    ['cardealer'] = {
        vat = 0.25,
        revenueShare = 0.05,
        dueDays = 3,
        color = '#08afa2',
    },

    ['burgershot'] = {
        dueDays = 1,
    },

    -- Not a job: a treasury account that can receive VAT (Config.VAT.Society) and be billed
    ['government'] = {
        standalone = true,
        label = 'City Treasury',
        short = 'GOV',
        sendGrade = 2,
        manageGrade = 4,
        vat = false,
        revenueShare = false,
    },
}

-- ██████╗ ███████╗██████╗ ███╗   ███╗██╗███████╗███████╗██╗ ██████╗ ███╗   ██╗███████╗
-- ██╔══██╗██╔════╝██╔══██╗████╗ ████║██║██╔════╝██╔════╝██║██╔═══██╗████╗  ██║██╔════╝
-- ██████╔╝█████╗  ██████╔╝██╔████╔██║██║███████╗███████╗██║██║   ██║██╔██╗ ██║███████╗
-- ██╔═══╝ ██╔══╝  ██╔══██╗██║╚██╔╝██║██║╚════██║╚════██║██║██║   ██║██║╚██╗██║╚════██║
-- ██║     ███████╗██║  ██║██║ ╚═╝ ██║██║███████║███████║██║╚██████╔╝██║ ╚████║███████║
-- ╚═╝     ╚══════╝╚═╝  ╚═╝╚═╝     ╚═╝╚═╝╚══════╝╚══════╝╚═╝ ╚═════╝ ╚═╝  ╚═══╝╚══════╝

-- Permission keys, grouped the way the Permissions page shows them
Config.PermissionSections = {
    { id = 'invoices', label = 'Invoices', perms = {
        { key = 'view_received', label = 'View received invoices' },
        { key = 'view_sent', label = 'View sent invoices' },
        { key = 'create', label = 'Create invoices' },
        { key = 'cancel', label = 'Cancel invoices' },
        { key = 'print', label = 'Print invoices' },
        { key = 'refund', label = 'Refund invoices' },
        { key = 'disputes', label = 'Resolve disputes' },
    } },
    { id = 'templates', label = 'Templates', perms = {
        { key = 'templates_view', label = 'View templates' },
        { key = 'templates_create', label = 'Create templates' },
        { key = 'templates_edit', label = 'Edit templates' },
        { key = 'templates_delete', label = 'Delete templates' },
    } },
    { id = 'management', label = 'Management', perms = {
        { key = 'overview', label = 'View overview & balance' },
        { key = 'activity', label = 'View activity logs' },
        { key = 'permissions', label = 'Manage permissions' },
        { key = 'pay', label = 'Pay invoices from the society account' },
        { key = 'inspect', label = 'Inspect players & societies' },
        { key = 'register', label = 'Use cash registers' },
    } },
}

local function all() local t = {} for _, s in ipairs(Config.PermissionSections) do for _, p in ipairs(s.perms) do t[p.key] = true end end return t end

-- Default groups for every society (managers edit them per society in-game)
-- access: full / high / normal / limited (badge colour)
Config.PermissionGroups = {
    { id = 'manager', label = 'Manager', access = 'full', icon = 'shield', color = 'blue', perms = all() },
    { id = 'finance', label = 'Finance', access = 'high', icon = 'chevrons', color = 'cyan', perms = {
        view_received = true, view_sent = true, create = true, cancel = true, print = true, refund = true, disputes = true,
        templates_view = true, overview = true, activity = true, pay = true, inspect = true, register = true } },
    { id = 'sales', label = 'Sales', access = 'normal', icon = 'chevron', color = 'violet', perms = {
        view_sent = true, create = true, print = true, templates_view = true, register = true } },
    { id = 'limited', label = 'Limited', access = 'limited', icon = 'users', color = 'amber', perms = {
        templates_view = true, register = true } },
}

-- Group an employee starts in (until a manager assigns one): grade >= manageGrade -> 'manager',
-- grade >= sendGrade -> 'sales', otherwise 'limited'
Config.DefaultGroups = { manage = 'manager', send = 'sales', other = 'limited' }
