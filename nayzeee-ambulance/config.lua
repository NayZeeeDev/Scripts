--[[
    NAYZEEE AMBULANCE - Configuration

    1  Framework, jobs, admin       6  Pharmacy
    2  Items                        7  Blood donation
    3  Wounded state and injuries   8  Procedures (mini-games)
    4  Treatments and payouts       9  Departments and points
    5  Check-in                    10  Props and attachments
]]

Config = {}

Config.Debug = false

-- ═══════════════════════════════════════════════════════════════════════════
-- 1 · FRAMEWORK, JOBS, ADMIN
-- ═══════════════════════════════════════════════════════════════════════════

Config.Framework = 'auto'       -- 'auto' | 'esx' | 'qbcore' | 'qbox' | 'ox' | 'standalone'

Config.Jobs = {
    medic       = { 'ambulance', 'ems' },            -- framework jobs that count as medics
    police      = { 'police', 'sheriff', 'state' },  -- may do CPR and stop bleeding
    requireDuty = true,                              -- medics must be on duty to work
}

Config.Admin = {
    ace    = 'nza.admin',                            -- add_ace group.admin nza.admin allow
    groups = { 'admin', 'god', 'superadmin' },
}

Config.Commands = {
    manager = 'emsmanager',     -- Department Manager (admins and department chiefs)
    revive  = 'revive',         -- /revive [id]                          admin
    heal    = 'heal',           -- /heal [id]                            admin
    injure  = 'injure',         -- /injure [id] [type] [region] [1-4]    admin, for testing
    patient = 'emspatient',     -- /emspatient [type] [region]           admin: practice NPC patient
}

Config.Bridge = {
    framework = 'auto',
    inventory = 'auto',         -- ox_inventory, qb-, qs-, codem-, origen_, tgiann-, core_, ps-, lj-inventory, 'framework'
    target    = 'auto',         -- ox_target, qb-target, qtarget, interact, sleepless_interact, 'builtin' = [E] prompts
    notify    = 'auto',         -- 'auto' = this script's own toasts
    keys      = 'auto',
    fuel      = 'auto',
    clothing  = 'auto',
    society   = 'auto',
    phone     = false,
    dispatch  = false,

    standaloneMedicAce  = 'nza.medic',
    standalonePoliceAce = 'nza.police',
    standaloneGrade     = 1,
    standaloneMaxGrade  = 10,
    standaloneOnDuty    = true,
    standaloneMoneyItem = 'money',
    standaloneFreeBills = true,
    standaloneFreeItems = false,

    offDutyPrefix   = 'off',
    oxOnDuty        = true,
    keysDistance    = 8.0,
    emulateMetadata = true,

    builtinTarget = { key = 38, keyLabel = 'E', distance = 2.0, scan = 250, markers = false },
}

Config.UI = {
    accent      = '#08AFA2',
    renderScale = 1.0,          -- share of the screen resolution the close-up scenes render at (0.5 - 1.0)
    adaptive    = true,         -- lower the close-up quality by itself when the frame rate drops
    sounds      = true,
}

-- ═══════════════════════════════════════════════════════════════════════════
-- 2 · ITEMS   key used by the script = item name in your inventory
-- ═══════════════════════════════════════════════════════════════════════════

Config.Items = {
    bandage         = 'bandage',
    tourniquet      = 'tourniquet',
    gauze           = 'gauze',
    painkillers     = 'painkillers',
    ice_pack        = 'ice_pack',
    medkit          = 'medikit',
    splint          = 'splint',
    cast            = 'plaster_cast',
    dressing        = 'sterile_dressing',
    burn_dressing   = 'burn_dressing',
    suture_kit      = 'suture_kit',
    saline          = 'saline',
    lidocaine       = 'lidocaine',
    surgical_kit    = 'surgical_kit',
    graft_kit       = 'graft_kit',
    angio_kit       = 'angio_kit',
    contrast        = 'contrast_dye',
    coil            = 'embolization_coil',
    defibrillator   = 'defibrillator',
    trauma_kit      = 'trauma_kit',
    iv_kit          = 'iv_kit',
    blood_bag       = 'blood_bag',
    empty_blood_bag = 'empty_blood_bag',
}

-- labels, weights and pictures (web/img/items/<image or item name>.png)
Config.ItemDefs = {
    bandage         = { label = 'Bandage',          weight = 50,   category = 'first_aid',  description = 'Elastic roll for dressing cuts and slowing a bleed.' },
    tourniquet      = { label = 'Tourniquet',       weight = 150,  category = 'first_aid',  description = 'Windlass strap that stops heavy bleeding from a limb.' },
    gauze           = { label = 'Gauze',            weight = 20,   category = 'wound_care', description = 'Sterile gauze for packing wounds and soaking up blood.' },
    painkillers     = { label = 'Painkillers',      weight = 30,   category = 'medication', description = 'Fast-acting pain relief tablets.' },
    ice_pack        = { label = 'Ice Pack',         weight = 200,  category = 'first_aid',  description = 'Instant cold pack for sprains and swelling.' },
    medkit          = { label = 'Medkit',           weight = 600,  category = 'first_aid',  description = 'Complete first-aid kit for minor injuries.' },
    splint          = { label = 'Splint',           weight = 400,  category = 'orthopedic', description = 'Holds a broken arm or leg still.' },
    cast            = { label = 'Plaster Cast',     weight = 500,  category = 'orthopedic', description = 'Hospital cast for a confirmed fracture.' },
    dressing        = { label = 'Sterile Dressing', weight = 40,   category = 'wound_care', description = 'Adhesive sterile dressing for closed wounds.' },
    burn_dressing   = { label = 'Burn Dressing',    weight = 60,   category = 'wound_care', description = 'Hydrogel dressing that cools and covers burns.' },
    suture_kit      = { label = 'Suture Kit',       weight = 120,  category = 'wound_care', description = 'Needle, thread and tools to close a wound.' },
    saline          = { label = 'Saline',           weight = 250,  category = 'fluids',     description = 'Sterile saline for flushing wounds and cooling burns.' },
    lidocaine       = { label = 'Lidocaine 2%',     weight = 30,   category = 'medication', description = 'Local anaesthetic for numbing a wound.' },
    surgical_kit    = { label = 'Surgical Kit',     weight = 900,  category = 'surgery',    description = 'Scalpel, forceps and suction for removing fragments.' },
    graft_kit       = { label = 'Skin Graft Kit',   weight = 1200, category = 'surgery',    description = 'Dermatome, mesher and skin stapler.' },
    angio_kit       = { label = 'Angio Kit',        weight = 400,  category = 'surgery',    description = 'Sheath, guidewire and catheter.' },
    contrast        = { label = 'Contrast Dye',     weight = 200,  category = 'surgery',    description = 'Makes vessels show up on the fluoroscopy screen.' },
    coil            = { label = 'Embolization Coil', weight = 20,  category = 'surgery',    description = 'Seals a bleeding vessel from the inside.' },
    defibrillator   = { label = 'Defibrillator',    weight = 4000, category = 'equipment',  stack = false, description = 'Portable ECG monitor and defibrillator.' },
    trauma_kit      = { label = 'Trauma Kit',       weight = 3500, category = 'equipment',  stack = false, description = 'Field case for stopping bleeds on scene.' },
    iv_kit          = { label = 'IV Kit',           weight = 80,   category = 'fluids',     description = 'Cannula, line and fittings for a transfusion.' },
    blood_bag       = { label = 'Blood Bag',        weight = 550,  category = 'fluids',     stack = false, description = 'A labelled 500 mL unit of donated blood.' },
    empty_blood_bag = { label = 'Empty Blood Bag',  weight = 40,   category = 'fluids',     description = 'Collection bag for a blood donation.' },
}

-- ═══════════════════════════════════════════════════════════════════════════
-- 3 · WOUNDED STATE AND INJURIES
-- ═══════════════════════════════════════════════════════════════════════════

Config.Downed = {
    clock        = 300,         -- seconds until you bleed out
    minClock     = 60,          -- going down again never starts below this
    severityCost = 25,          -- seconds taken off the clock per severity point above 1
    arrest       = 240,         -- seconds in cardiac arrest before death (CPR pauses it)
    arrestOnEmpty = true,       -- true: an empty clock means cardiac arrest, then death; false: death right away
    crawlSpeed   = 0.75,        -- animation speed of the crawl
    crawlTurn    = 70.0,        -- degrees per second while turning
    callEms      = { key = 'G', cooldown = 60 },
    giveUp       = { key = 'E', hold = 3000, after = 60 },   -- hold time (ms); only after this many seconds down
    helpUpMax    = 2,           -- a stabilised patient can be helped up on scene when nothing is worse than this severity;
                                -- anything worse has to be treated first
    respawnAfter = 120,         -- seconds dead before you can respawn at the hospital
    respawnFee   = 500,
    respawns     = {            -- used when no department has a recovery bed placed
        vector4(298.5, -584.5, 43.26, 70.0),
        vector4(1839.0, 3672.0, 34.28, 210.0),
        vector4(-247.0, 6331.0, 32.43, 225.0),
    },
    healOnRespawn = true,
}

-- GTA weapon group / cause -> injury type
Config.Damage = {
    enabled      = true,
    minDamage    = 5,                       -- health points; smaller hits make no injury
    severityAt   = { 15, 35, 60 },          -- damage for severity 2, 3, 4
    maxInjuries  = 6,
    groups = {
        GROUP_PISTOL = 'gunshot', GROUP_SMG = 'gunshot', GROUP_RIFLE = 'gunshot', GROUP_MG = 'gunshot',
        GROUP_SHOTGUN = 'shrapnel', GROUP_SNIPER = 'gunshot', GROUP_HEAVY = 'shrapnel',
        GROUP_THROWN = 'shrapnel', GROUP_MELEE = 'laceration', GROUP_UNARMED = 'contusion',
    },
    weapons = {
        WEAPON_KNIFE = 'laceration', WEAPON_SWITCHBLADE = 'laceration', WEAPON_BOTTLE = 'laceration',
        WEAPON_MACHETE = 'laceration', WEAPON_HATCHET = 'laceration', WEAPON_DAGGER = 'laceration',
        WEAPON_BAT = 'fracture', WEAPON_CROWBAR = 'fracture', WEAPON_HAMMER = 'fracture',
        WEAPON_GOLFCLUB = 'fracture', WEAPON_NIGHTSTICK = 'contusion', WEAPON_POOLCUE = 'contusion',
        WEAPON_MOLOTOV = 'burn', WEAPON_FIRE = 'burn', WEAPON_PETROLCAN = 'burn', WEAPON_EXPLOSION = 'shrapnel',
        WEAPON_GRENADE = 'shrapnel', WEAPON_STICKYBOMB = 'shrapnel', WEAPON_PIPEBOMB = 'shrapnel',
        WEAPON_RUN_OVER_BY_CAR = 'fracture', WEAPON_RAMMED_BY_CAR = 'fracture', WEAPON_FALL = 'fracture',
    },
    internalChance = 0.35,                  -- chance that a hard fall or a car also starts internal bleeding
}

-- bleed = share of the clock speed one untreated injury adds per severity point
Config.Injuries = {
    laceration = { bleed = 0.20 },
    gunshot    = { bleed = 0.30 },
    shrapnel   = { bleed = 0.22 },
    burn       = { bleed = 0.00 },
    fracture   = { bleed = 0.00 },
    internal   = { bleed = 0.25 },
    contusion  = { bleed = 0.00 },
}

-- using an item on yourself (from the inventory)
Config.SelfCare = {
    bandage     = 'bleed',      -- item = the treatment it does; works on yourself without being a medic
    tourniquet  = 'bleed',      -- arms and legs only
    ice_pack    = 'ice',
    splint      = 'splint',
    medkit      = { heal = 1, time = 8000 },         -- heals every injury up to this severity
    painkillers = { noLimp = 300, time = 3000 },     -- seconds without limping
}

Config.Death = {
    disableControls = { 24, 25, 37, 44, 45, 140, 141, 142, 143, 257, 263, 264, 21, 22, 23, 75 },
}

-- ═══════════════════════════════════════════════════════════════════════════
-- 4 · TREATMENTS AND PAYOUTS
-- ═══════════════════════════════════════════════════════════════════════════

--[[ What each injury needs, in order. The steps run from the examination screen.
     where = false        anywhere
     where = 'exam'       on an exam bed, the X-ray table, the procedure table or in the ambulance bay
     where = 'xray' ...   on that kind of point (Config.Points)
     Practice patients and players follow the same rules; Config.NpcSkipsImaging lets NPC fractures go straight
     to the cast. ]]
Config.Flow = {
    laceration = { 'bleed', 'suture' },
    gunshot    = { 'bleed', 'extract', 'suture' },
    shrapnel   = { 'bleed', 'extract', 'suture' },
    burn       = { 'burn' },
    fracture   = { 'splint', 'xray', 'cast' },
    internal   = { 'bind', 'carm' },
    contusion  = { 'ice' },
}

Config.NpcSkipsImaging = true

--[[ kind = 'quick'  progress bar with an animation, 'game' = hands-on procedure
     time    quick: ms · game: shortest believable time in seconds (server side)
     items   checked at the start, taken at the end (take = false: only has to be carried)
     pay     to the medic, scaled by the score (60 - 100 %) ]]
Config.Treatments = {
    bleed   = { kind = 'quick', time = 6000, perm = 'firstaid',  where = false,       items = { bandage = 1 },                          pay = 40 },
    bind    = { kind = 'quick', time = 9000, perm = 'firstaid',  where = false,       items = { trauma_kit = 1 },                       pay = 80, take = { trauma_kit = false } },
    ice     = { kind = 'quick', time = 5000, perm = 'firstaid',  where = false,       items = { ice_pack = 1 },                         pay = 30 },
    splint  = { kind = 'quick', time = 8000, perm = 'firstaid',  where = false,       items = { splint = 1 },                           pay = 60 },
    cast    = { kind = 'quick', time = 12000, perm = 'procedure', where = 'exam',     items = { cast = 1 },                             pay = 120 },
    suture  = { kind = 'game',  time = 15,   perm = 'procedure', where = 'exam',      items = { suture_kit = 1, saline = 1, lidocaine = 1, dressing = 1 }, pay = 200 },
    burn    = { kind = 'game',  time = 25,   perm = 'procedure', where = 'exam',      items = { graft_kit = 1, saline = 1, burn_dressing = 1 },            pay = 320, take = { graft_kit = false } },
    extract = { kind = 'game',  time = 20,   perm = 'procedure', where = 'procedure', items = { surgical_kit = 1, gauze = 1 },          pay = 350, take = { surgical_kit = false } },
    xray    = { kind = 'game',  time = 12,   perm = 'procedure', where = 'xray',      items = {},                                       pay = 180 },
    carm    = { kind = 'game',  time = 25,   perm = 'procedure', where = 'procedure', items = { angio_kit = 1, contrast = 1, coil = 1 },                   pay = 450 },
}

Config.Pay = {
    enabled     = true,
    account     = 'bank',
    society     = 0.25,         -- share that goes to the department account on top of the medic's pay
    revive      = 150,
    transfusion = 120,
    npc         = 0.5,          -- NPC patients pay this share
    cooldown    = 20,           -- seconds between two payouts for the same medic + patient + treatment
    selfTreat   = false,        -- no pay for treating yourself
}

Config.Cpr = {
    distance      = 2.0,
    bpm           = 110,                -- target compression rate
    window        = 0.12,               -- seconds around the beat that count as good
    cycle         = 30,                 -- compressions per cycle
    minCycles     = 1,                  -- cycles before a pulse can come back
    roscBase      = 0.25,               -- chance per good cycle without a shock
    shockBonus    = 0.45,               -- added after a well-timed shock on a shockable rhythm
    shockable     = 0.65,               -- chance that the arrest starts in a shockable rhythm
    energy        = { 150, 200, 300 },  -- joules
    chargeTime    = 4000,               -- ms
    needDefib     = 'defibrillator',    -- item key for the monitor; without it CPR has no shock
    clockAfter    = 120,                -- seconds on the bleed-out clock after a pulse comes back
}

Config.Stretcher = {
    perVehicle = 1,             -- stretchers one ambulance can have out
    reach      = 2.6,           -- metres from the back doors
    find       = 5.0,           -- 'Lift onto the stretcher' finds a free one this close
    abandon    = 1200,          -- an empty stretcher nobody touched for this many seconds is removed
    slideMs    = 1400,
}

Config.Dispatch = {
    respondKey = 'J',           -- medics: accept the newest call
    showFor    = 25,            -- seconds the call card stays
    blip       = { sprite = 153, colour = 1, scale = 1.0 },
}

Config.Transfusion = {
    seconds      = 45,          -- one bag
    clockPerBag  = 180,         -- seconds added to the bleed-out clock
    distance     = 3.0,
    needClock    = 0.95,        -- only offered while the clock is under this share of Config.Downed.clock
}

-- ═══════════════════════════════════════════════════════════════════════════
-- 5 · CHECK-IN
-- ═══════════════════════════════════════════════════════════════════════════

Config.Checkin = {
    prefix      = 'A',              -- A-001
    fee         = 250,              -- treated by the desk when no medic is on duty
    account     = 'bank',
    aiWhenAlone = true,             -- nobody on duty: the desk treats you for the fee
    aiSeconds   = 30,
    cooldown    = 30,
    noShow      = 90,               -- seconds a called ticket stays called before it goes back in the queue
    expire      = 1800,
    priority    = { 'critical', 'urgent', 'standard' },
}

-- ═══════════════════════════════════════════════════════════════════════════
-- 6 · PHARMACY
-- ═══════════════════════════════════════════════════════════════════════════

Config.Pharmacy = {
    maxPerItem  = 10,
    maxLines    = 12,
    accounts    = { 'cash', 'bank' },
    categories  = { 'first_aid', 'medication', 'wound_care', 'fluids', 'orthopedic', 'surgery', 'equipment' },
    -- medic = true: only on-duty medics see and buy it
    products = {
        { item = 'bandage',       price = 18 },
        { item = 'gauze',         price = 12 },
        { item = 'tourniquet',    price = 45 },
        { item = 'ice_pack',      price = 15 },
        { item = 'medkit',        price = 112 },
        { item = 'painkillers',   price = 38 },
        { item = 'splint',        price = 90 },
        { item = 'dressing',      price = 24, medic = true },
        { item = 'burn_dressing', price = 45, medic = true },
        { item = 'suture_kit',    price = 67, medic = true },
        { item = 'saline',        price = 26, medic = true },
        { item = 'lidocaine',     price = 40, medic = true },
        { item = 'cast',          price = 55, medic = true },
        { item = 'iv_kit',        price = 98, medic = true },
        { item = 'empty_blood_bag', price = 20, medic = true },
        { item = 'surgical_kit',  price = 480, medic = true },
        { item = 'graft_kit',     price = 620, medic = true },
        { item = 'angio_kit',     price = 540, medic = true },
        { item = 'contrast',      price = 130, medic = true },
        { item = 'coil',          price = 210, medic = true },
        { item = 'defibrillator', price = 1900, medic = true },
        { item = 'trauma_kit',    price = 650, medic = true },
    },
}

-- ═══════════════════════════════════════════════════════════════════════════
-- 7 · BLOOD DONATION
-- ═══════════════════════════════════════════════════════════════════════════

Config.Donation = {
    volume    = 500,            -- mL
    seconds   = 40,             -- a perfect donation; squeezing off the beat is slower
    minSeconds = 25,            -- server side: anything faster is refused
    bpm       = 72,
    pay       = 150,
    account   = 'cash',
    items     = {},             -- extra rewards, e.g. { bandage = 1 }
    giveBag   = 'medic',        -- 'medic' = blood bag to the nearest on-duty medic (else the department stash), 'donor', false
    cooldown  = 60 * 60,        -- seconds between two donations, saved in the database
    needMedic = false,          -- true: a medic has to start it and the donor accepts
}

-- ═══════════════════════════════════════════════════════════════════════════
-- 8 · PROCEDURES (mini-game tuning)
-- ═══════════════════════════════════════════════════════════════════════════

Config.Procedures = {
    maxSeconds = 600,           -- a session older than this is dropped
    distance   = 4.0,
    keepPaused = 600,           -- "Step away": seconds the progress is kept
    passScore  = 40,            -- below this the treatment failed and has to be redone

    suture  = { contamination = { 40, 75 }, cleanAt = 5, injections = 3, stitches = { 5, 6, 7, 8 } },   -- stitches per severity
    burn    = { coolTo = 31.0, startTemp = { 38, 44 }, meshes = { 1.5, 3.0 }, staples = 10 },
    extract = { fragments = { 1, 1, 2, 3 }, bpm = 88 },
    xray    = { tolerance = 0.06, views = { 'AP', 'LAT' } },
    carm    = { heightTol = 1.5, angleTol = 3.0 },
}

-- ═══════════════════════════════════════════════════════════════════════════
-- 9 · DEPARTMENTS AND POINTS
-- ═══════════════════════════════════════════════════════════════════════════

-- everything a rank can be allowed to do (Department Manager > Ranks)
Config.Permissions = { 'firstaid', 'procedure', 'transport', 'garage', 'helipad', 'stash', 'queue', 'manage' }

Config.DefaultRanks = {
    { grade = 0, name = 'Trainee',    perms = { 'firstaid', 'transport' } },
    { grade = 1, name = 'EMT',        perms = { 'firstaid', 'transport', 'garage', 'queue' } },
    { grade = 2, name = 'Paramedic',  perms = { 'firstaid', 'transport', 'garage', 'queue', 'procedure', 'stash' } },
    { grade = 3, name = 'Doctor',     perms = { 'firstaid', 'transport', 'garage', 'queue', 'procedure', 'stash', 'helipad' } },
    { grade = 4, name = 'Chief',      perms = { 'firstaid', 'transport', 'garage', 'queue', 'procedure', 'stash', 'helipad', 'manage' } },
}

Config.PolicePerms = { 'firstaid' }     -- police on the street

--[[ Point types. kind = how the builder previews it:
       marker   see-through sphere            npc  see-through person (ped)
       prop     the model itself              vehicle  the vehicle
     bed = true  patients can be laid on it; it counts as `where` in Config.Treatments ]]
Config.Points = {
    duty      = { icon = 'clock',    kind = 'marker', radius = 1.2 },
    stash     = { icon = 'box',      kind = 'marker', radius = 1.2, slots = 60, weight = 150000 },
    garage    = { icon = 'ambulance', kind = 'vehicle', vehicles = { 'ambulance' } },
    helipad   = { icon = 'heli',     kind = 'vehicle', vehicles = { 'polmav' } },
    pharmacy  = { icon = 'pill',     kind = 'npc',    ped = 's_m_m_doctor_01' },
    checkin   = { icon = 'ticket',   kind = 'prop',   prop = 'kiosk' },
    board     = { icon = 'screen',   kind = 'prop',   prop = 'tv_board' },
    exam      = { icon = 'bed',      kind = 'prop',   prop = 'exam_bed', bed = true },
    xray      = { icon = 'bone',     kind = 'prop',   prop = 'xray_table', bed = true },
    procedure = { icon = 'scan',     kind = 'prop',   prop = 'procedure_table', bed = true },
    donation  = { icon = 'drop',     kind = 'prop',   prop = 'donation_chair' },
    recovery  = { icon = 'heart',    kind = 'marker', radius = 1.0 },
}

-- ═══════════════════════════════════════════════════════════════════════════
-- 10 · PROPS AND ATTACHMENTS   (tools/props/SPEC.md documents every model)
-- ═══════════════════════════════════════════════════════════════════════════

Config.Props = {
    -- field response and transport
    kitcase_open   = 'nz_amb_kitcase_open',
    kitcase_closed = 'nz_amb_kitcase_closed',
    defib          = 'nz_amb_defib',
    stretcher      = 'nz_amb_stretcher',
    stretcher_low  = 'nz_amb_stretcher_low',
    ivstand        = 'nz_amb_ivstand',
    bloodbag_0     = 'nz_amb_bloodbag_0',
    bloodbag_25    = 'nz_amb_bloodbag_25',
    bloodbag_50    = 'nz_amb_bloodbag_50',
    bloodbag_75    = 'nz_amb_bloodbag_75',
    bloodbag_100   = 'nz_amb_bloodbag_100',
    -- hospital equipment
    kiosk          = 'nz_amb_kiosk',
    tv_board       = 'nz_amb_tv_board',
    donation_chair = 'nz_amb_donation_chair',
    blood_mixer    = 'nz_amb_blood_mixer',
    exam_bed       = 'nz_amb_exam_bed',
    xray_table     = 'nz_amb_xray_table',
    xray_tube      = 'nz_amb_xray_tube',
    lightbox       = 'nz_amb_lightbox',
    procedure_table = 'nz_amb_procedure_table',
    carm           = 'nz_amb_carm',
    carm_arc       = 'nz_amb_carm_arc',
    angio_monitor  = 'nz_amb_angio_monitor',
    contrast_button = 'nz_amb_contrast_button',
    us_cart        = 'nz_amb_us_cart',
    us_probe       = 'nz_amb_us_probe',
    surgery_tray   = 'nz_amb_surgery_tray',
    -- close-up tools
    irrigation     = 'nz_amb_irrigation',
    syringe        = 'nz_amb_syringe',
    forceps        = 'nz_amb_forceps',
    needle_driver  = 'nz_amb_needle_driver',
    suture_thread  = 'nz_amb_suture_thread',
    gauze_pad      = 'nz_amb_gauze_pad',
    burn_sprayer   = 'nz_amb_burn_sprayer',
    debrider       = 'nz_amb_debrider',
    dermatome      = 'nz_amb_dermatome',
    mesher         = 'nz_amb_mesher',
    guidewire      = 'nz_amb_guidewire',
}

-- native GTA V models used while a custom one is missing (or fails to load)
Config.PropFallbacks = {
    kitcase_open = 'xm_prop_x17_bag_med_01a', kitcase_closed = 'xm_prop_x17_bag_med_01a',
    defib = 'prop_ld_case_01', stretcher = 'v_med_emptybed', stretcher_low = 'v_med_emptybed',
    ivstand = 'prop_cs_walking_stick', bloodbag_0 = 'p_bloodsplat_s', bloodbag_25 = 'p_bloodsplat_s',
    bloodbag_50 = 'p_bloodsplat_s', bloodbag_75 = 'p_bloodsplat_s', bloodbag_100 = 'p_bloodsplat_s',
    kiosk = 'prop_atm_01', tv_board = 'prop_tv_flat_01', donation_chair = 'v_med_emptybed',
    blood_mixer = 'prop_ld_case_01', exam_bed = 'v_med_bed1', xray_table = 'v_med_emptybed',
    xray_tube = 'prop_worklight_03b', lightbox = 'prop_tv_flat_01', procedure_table = 'v_med_emptybed',
    carm = 'prop_worklight_03b', carm_arc = 'prop_worklight_03b', angio_monitor = 'prop_tv_flat_01',
    contrast_button = 'prop_ld_case_01', us_cart = 'prop_laptop_01a', us_probe = 'prop_cs_hand_radio',
    surgery_tray = 'v_med_cor_emblmtable', irrigation = 'prop_cs_script_bottle', syringe = 'prop_syringe_01',
    forceps = 'prop_cs_scissors', needle_driver = 'prop_cs_scissors', suture_thread = 'prop_cs_scissors',
    gauze_pad = 'prop_paper_bag_small', burn_sprayer = 'prop_cs_spray_can', debrider = 'prop_knife',
    dermatome = 'prop_cs_hand_radio', mesher = 'prop_ld_case_01', guidewire = 'prop_syringe_01',
}

-- texture a live screen (DUI) replaces: { txd (= model name), texture }
Config.PropScreens = {
    tv_board      = { txd = 'nz_amb_tv_board',      tex = 'nz_amb_screen' },
    kiosk         = { txd = 'nz_amb_kiosk',         tex = 'nz_amb_screen' },
    defib         = { txd = 'nz_amb_defib',         tex = 'nz_amb_screen' },
    lightbox      = { txd = 'nz_amb_lightbox',      tex = 'nz_amb_screen' },
    angio_monitor = { txd = 'nz_amb_angio_monitor', tex = 'nz_amb_screen' },
    us_cart       = { txd = 'nz_amb_us_cart',       tex = 'nz_amb_screen' },
    blood_mixer   = { txd = 'nz_amb_blood_mixer',   tex = 'nz_amb_screen' },
}

--[[ Attachment offsets. bone = ped bone id (0 = root), pos in metres, rot in degrees (order 2).
     Every model's origin and axes are in tools/props/SPEC.md. ]]
Config.Attach = {
    hand = {
        us_probe     = { bone = 57005, pos = vector3(0.12, 0.04, -0.03), rot = vector3(-80.0, 0.0, 10.0) },
        syringe      = { bone = 57005, pos = vector3(0.13, 0.04, -0.03), rot = vector3(-85.0, 0.0, 15.0) },
        irrigation   = { bone = 57005, pos = vector3(0.13, 0.05, -0.02), rot = vector3(-90.0, 0.0, 10.0) },
        forceps      = { bone = 57005, pos = vector3(0.12, 0.03, -0.02), rot = vector3(-85.0, 0.0, 20.0) },
        needle_driver = { bone = 57005, pos = vector3(0.12, 0.03, -0.02), rot = vector3(-85.0, 0.0, 20.0) },
        burn_sprayer = { bone = 57005, pos = vector3(0.13, 0.05, -0.03), rot = vector3(-80.0, 0.0, 0.0) },
        gauze_pad    = { bone = 57005, pos = vector3(0.12, 0.03, -0.05), rot = vector3(-90.0, 0.0, 0.0) },
        guidewire    = { bone = 57005, pos = vector3(0.12, 0.03, -0.02), rot = vector3(-85.0, 0.0, 20.0) },
        kitcase_closed = { bone = 57005, pos = vector3(0.38, 0.0, 0.0), rot = vector3(0.0, -90.0, 90.0) },
        defib        = { bone = 57005, pos = vector3(0.32, 0.0, 0.0), rot = vector3(0.0, -90.0, 90.0) },
    },
    -- the medic pushing: the cot sits in front, the foot-end bar in the hands
    stretcherPush = { bone = 0, pos = vector3(0.0, 1.42, -0.97), rot = vector3(0.0, 0.0, 0.0) },
    -- where a patient lies: pos = middle of the mattress / table TOP from the prop's origin, heading relative to
    -- the prop. The script measures the body once per animation and lifts it so the back rests on that surface.
    lie = {
        stretcher       = { pos = vector3(0.0, 0.05, 0.885), heading = 180.0 },
        stretcher_low   = { pos = vector3(0.0, 0.05, 0.465), heading = 180.0 },
        exam            = { pos = vector3(0.0, 0.0, 0.720), heading = 180.0 },
        xray            = { pos = vector3(0.0, 0.0, 0.825), heading = 180.0 },
        procedure       = { pos = vector3(0.0, 0.0, 0.900), heading = 180.0 },
        donation        = { pos = vector3(0.0, -0.12, 0.580), heading = 0.0, sit = true },       -- sitting: the ped's root itself
    },
    -- vehicles that carry a stretcher (key = spawn name), offsets from the vehicle's origin.
    -- cot = the stretcher inside · doors = rear door ids · stand = the IV pole · cam = the medic's view of the patient
    vehicles = {
        ambulance = { cot = vector3(-0.18, -1.62, -0.36), heading = 0.0, doors = { 2, 3 },
                      stand = vector3(0.42, -0.95, -0.36), cam = vector3(0.75, -3.0, 1.15) },
    },
    lieLift  = 0.95,            -- first guess of the body height before it has been measured
    lieBack  = 0.11,            -- how far the pelvis bone sits above the mattress
    -- equipment that comes with a room: spawned around its point, offsets from the point (the table runs along Y, head end +Y)
    room = {
        xray = {
            { key = 'xray_tube', prop = 'xray_tube', pos = vector3(-0.68, 0.35, 0.0), heading = 0.0 },     -- rides on the table's floor rail
            { key = 'lightbox',  prop = 'lightbox',  pos = vector3(1.55, 0.60, 0.0),  heading = 90.0 },
        },
        procedure = {
            { key = 'carm',      prop = 'carm',          pos = vector3(1.32, 0.45, 0.0),  heading = 90.0 },    -- parked at the right side
            { key = 'monitor',   prop = 'angio_monitor', pos = vector3(-1.35, 0.75, 0.0), heading = -90.0 },
            { key = 'us_cart',   prop = 'us_cart',       pos = vector3(-1.10, -0.55, 0.0), heading = -90.0 },
            { key = 'tray',      prop = 'surgery_tray',  pos = vector3(0.95, -0.75, 0.0), heading = 0.0 },
        },
    },
    carmArc = { pos = vector3(0.0, 0.62, 1.10), reach = 0.70 },     -- arc axis on nz_amb_carm, beam centre in front of it
    ivBag = { pos = vector3(0.073, 0.0, 1.766), rot = vector3(0.0, 0.0, 0.0) },   -- bag hook on nz_amb_ivstand
    kneel = { cpr = vector3(0.62, 0.08, 0.0) },                                   -- the medic beside the chest
}
