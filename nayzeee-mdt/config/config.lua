Config = {}

Config.Debug     = false
Config.Framework = 'auto'          -- 'auto' | 'esx' | 'qbcore' | 'qbox'
Config.Accent    = {               -- accent colour per tool (hex)
    police = '#08afa2',
    ems    = '#e2483d'             -- '#08afa2' gives EMS the same teal as police
}
Config.Sirens    = true            -- siren and light controller in emergency vehicles, settings in sirens/config. false = off
Config.Currency  = '$'
Config.SpeedUnit = 'mph'           -- 'mph' | 'kmh'

-- ═══════════════════════════════════════════════════════════
--  DEPARTMENTS   job name -> which tool it opens
-- ═══════════════════════════════════════════════════════════
Config.Departments = {
    police    = { service = 'police', label = 'Los Santos Police Department',  short = 'LSPD', prefix = 'L', blip = 38 },
    sheriff   = { service = 'police', label = 'Blaine County Sheriff\'s Office', short = 'BCSO', prefix = 'S', blip = 17 },
    ambulance = { service = 'ems',    label = 'Los Santos Emergency Medical Services', short = 'EMS', prefix = 'MED', blip = 1 }
}

-- ESX off-duty jobs ('offpolice') count as the same department, off duty
Config.OffDutyPrefix = 'off'

-- ═══════════════════════════════════════════════════════════
--  PERMISSIONS   lowest grade that may do it. Checked on the server.
--  A number for everyone, or { default = 2, sheriff = 3 } per job. false = nobody.
--  Bosses can always do everything.
-- ═══════════════════════════════════════════════════════════
Config.Permissions = {
    police = {
        ['dispatch.view']    = 0,
        ['dispatch.create']  = 0,
        ['dispatch.assign']  = 1,   -- put other units on a call
        ['dispatch.close']   = 1,
        ['records.view']     = 0,   -- citizens and vehicles
        ['records.edit']     = 1,   -- notes, tags, mugshots, wanted flag
        ['licences.edit']    = 2,
        ['reports.view']     = 0,
        ['reports.create']   = 0,
        ['reports.manage']   = 3,   -- edit / close reports written by others
        ['reports.delete']   = 4,
        ['charges.apply']    = 0,   -- criminal record entries
        ['fine.issue']       = 0,
        ['jail.issue']       = 1,
        ['warrants.view']    = 0,
        ['warrants.create']  = 1,
        ['warrants.manage']  = 2,   -- serve / cancel
        ['bolos.view']       = 0,
        ['bolos.create']     = 0,
        ['bolos.manage']     = 1,
        ['evidence.view']    = 0,
        ['evidence.create']  = 0,
        ['evidence.manage']  = 3,
        ['cctv.view']        = 0,
        ['cctv.manage']      = 4,   -- add, edit, remove cameras
        ['alpr.use']         = 0,
        ['radio.use']        = 0,
        ['radio.move']       = 2,   -- move officers BELOW your own rank
        ['chat.use']         = 0,
        ['chat.moderate']    = 3,
        ['staff.view']       = 0,
        ['staff.manage']     = 3,   -- callsigns of others
        ['staff.file']       = 3,   -- commendations, warnings, certificates of lower ranks
        ['map.draw']         = 0,   -- perimeters and other zones
        ['pursuit.start']    = 0,
        ['stops.use']        = 0,   -- traffic stops
        ['impound.create']   = 0,
        ['impound.release']  = 1,
        ['cases.view']       = 0,   -- case boards
        ['cases.edit']       = 0,
        ['cases.delete']     = 3,
        ['bulletins.post']   = 3,
        ['stats.view']       = 2
    },
    ems = {
        ['dispatch.view']    = 0,
        ['dispatch.create']  = 0,
        ['dispatch.assign']  = 1,
        ['dispatch.close']   = 1,
        ['patients.view']    = 0,
        ['patients.edit']    = 0,
        ['care.create']      = 0,
        ['care.sign']        = 0,   -- sign your own drafts
        ['care.manage']      = 3,   -- sign or delete drafts of others
        ['hospital.view']    = 0,
        ['hospital.manage']  = 0,   -- beds and waiting room
        ['xray.view']        = 0,
        ['xray.create']      = 1,
        ['pharmacy.dispense']= 1,
        ['protocols.view']   = 0,
        ['protocols.edit']   = 3,
        ['activity.view']    = 2,
        ['radio.use']        = 0,
        ['radio.move']       = 2,
        ['chat.use']         = 0,
        ['chat.moderate']    = 3,
        ['staff.view']       = 0,
        ['staff.manage']     = 3,
        ['staff.file']       = 3,
        ['map.draw']         = 0,
        ['triage.use']       = 0,   -- mass casualty scenes
        ['bulletins.post']   = 3,
        ['stats.view']       = 2
    }
}

-- ═══════════════════════════════════════════════════════════
--  OPENING THE MDT
-- ═══════════════════════════════════════════════════════════
Config.Open = {
    command     = 'mdt',
    key         = 'F6',            -- players can rebind it in GTA settings, false = no key
    item        = false,           -- usable item that opens it, e.g. 'mdt_tablet'
    requireDuty = false            -- true = must be on duty to open it
}

Config.Tablet = {
    prop   = true,                 -- hold a real tablet, other players see it
    model  = 'prop_cs_tablet',
    dict   = 'amb@code_human_in_bus_passenger_idles@female@tablet@base',
    anim   = 'base',
    bone   = 60309,
    offset = vector3(0.03, 0.002, 0.0),
    rot    = vector3(10.0, 160.0, 0.0),
    blockWhenDown = true           -- cannot open while dead
}

-- ═══════════════════════════════════════════════════════════
--  DISPATCH
-- ═══════════════════════════════════════════════════════════
Config.Dispatch = {
    autoClose    = 60,             -- minutes until an untouched call closes by itself
    onSceneRange = 45.0,           -- metres: a responding unit is set "on scene" by itself
    unitRefresh  = 4,              -- seconds between unit position updates
    unitBlips    = true,           -- on-duty units on the game map
    callBlipTime = 300,            -- seconds a new call stays on the game map
    cardTime     = 12,             -- seconds the alert card stays on screen
    respondKey   = 'Y',            -- answers the newest alert (rebindable)
    panicCommand = 'panic',
    panicKey     = false,          -- e.g. 'F9'
    backupCooldown = 15,           -- seconds

    -- Civilian call commands. nayzeee-ambulance already has its own /911 for medics.
    commands = {
        ['911pd'] = { service = 'police', code = '911', title = '911 call', priority = 2 },
        ['911ems'] = { service = 'ems',   code = '911', title = 'Medical 911 call', priority = 2 }
    },
    commandCooldown = 45,

    -- Also turn alerts meant for these scripts into calls here.
    -- They are client events, so each player is limited to a few per minute.
    listen = {
        ['cd_dispatch:AddNotification'] = true,
        ['ps-dispatch:server:notify'] = true,
        ['rcore_dispatch:server:sendAlert'] = true,
        ['qs-dispatch:server:CreateDispatchCall'] = true,
        ['SendAlert:police'] = true            -- origen_police
    },

    -- Stand in for dispatch scripts you do NOT run: other scripts can keep calling their exports and the alert lands here.
    -- Does nothing while the real one is started.
    answerFor = {
        ['ps-dispatch'] = true, ['cd_dispatch'] = true, ['cd_dispatch3d'] = true, ['qs-dispatch'] = true, ['rcore_dispatch'] = true, ['core_dispatch'] = true,
        ['tk_dispatch'] = true, ['nn_dispatch'] = true, ['kibra-dispatch'] = true, ['lb-tablet'] = true, ['wasabi_mdt'] = true, ['op-policejob'] = true
    }
}

Config.Statuses = {
    { id = 'available',   label = 'Available',   code = '10-8',  tone = 'green' },
    { id = 'enroute',     label = 'En route',    code = '10-76', tone = 'blue'  },
    { id = 'onscene',     label = 'On scene',    code = '10-23', tone = 'teal'  },
    { id = 'transport',   label = 'Transporting',code = '10-15', tone = 'blue'  },
    { id = 'busy',        label = 'Busy',        code = '10-6',  tone = 'amber' },
    { id = 'unavailable', label = 'Unavailable', code = '10-7',  tone = 'muted' }
}

-- html/img maps. A position lands at x * sx + ox and oy - y * sy (share of the picture).
Config.Map = {
    default = 'tactical',          -- 'tactical' | 'atlas'
    styles  = {
        { id = 'tactical', label = 'Tactical', file = 'img/map-tactical.webp' },
        { id = 'atlas',    label = 'Atlas',    file = 'img/map.webp' }
    },
    sx = 0.02072 / 256, ox = 117.3 / 256, sy = 0.0206 / 256, oy = 172.8 / 256
}

-- ═══════════════════════════════════════════════════════════
--  RADIO   nayzeee-radio or pma-voice
-- ═══════════════════════════════════════════════════════════
Config.Radio = {
    provider = 'auto',             -- 'auto' | 'nayzeee-radio' | 'pma-voice' | 'none'
    channels = {
        police = {
            { freq = 100.0, label = 'PRIMARY' },
            { freq = 101.0, label = 'TAC-1' },
            { freq = 102.0, label = 'TAC-2' }
        },
        ems = {
            { freq = 5.0, label = 'EMS Primary' },
            { freq = 6.0, label = 'EMS Operations' },
            { freq = 7.0, label = 'Hospital' },
            { freq = 8.0, label = 'EMS Tactical' }
        }
    }
}

-- ═══════════════════════════════════════════════════════════
--  TEAM CHAT   'main' is the one on the home screen, keep it.
--  grade = lowest rank that can read and write there, bosses always can
-- ═══════════════════════════════════════════════════════════
Config.Chat = {
    channels = {
        police = {
            { id = 'main',       label = 'Department', icon = 'building-shield' },
            { id = 'patrol',     label = 'Patrol',     icon = 'car-side' },
            { id = 'detectives', label = 'Detectives', icon = 'magnifying-glass' },
            { id = 'command',    label = 'Command',    icon = 'star', grade = 3 }
        },
        ems = {
            { id = 'main',     label = 'Department', icon = 'star-of-life' },
            { id = 'field',    label = 'Field crews', icon = 'truck-medical' },
            { id = 'hospital', label = 'Hospital',   icon = 'hospital' },
            { id = 'command',  label = 'Command',    icon = 'star', grade = 3 }
        }
    }
}

-- ═══════════════════════════════════════════════════════════
--  PHOTOS   taken with the tablet's rear camera, stored in your database
-- ═══════════════════════════════════════════════════════════
Config.Photos = {
    enabled   = true,
    width     = 1280,
    quality   = 0.82,              -- 0..1 JPEG quality
    perMinute = 8,                 -- per player
    keepDays  = 0,                 -- delete photos older than this, 0 = keep forever
    allowLinks = true              -- also allow pasting https image links
}

-- ═══════════════════════════════════════════════════════════
--  REMOTE MDT   same MDT in a normal browser while the player is in game
-- ═══════════════════════════════════════════════════════════
Config.Remote = {
    enabled     = true,
    url         = '',              -- '' = work it out. Or e.g. 'https://mdt.myserver.com/nayzeee-mdt/'
    codeMinutes = 5,               -- a login code works once, for this long
    sessionHours = 8               -- signs out sooner if the player leaves or changes job
}

-- ═══════════════════════════════════════════════════════════
--  IN-VEHICLE CAD
-- ═══════════════════════════════════════════════════════════
Config.CAD = {
    enabled  = true,
    command  = 'cad',
    key      = 'F7',               -- in a patrol car, front seats
    classes  = { [18] = true },    -- 18 = emergency vehicles
    models   = {},                 -- add any model: { 'buffalo', 'mycustomcar' }
    services = { police = true },  -- police only; add ems = true for medics
    prop = {
        enabled = true,
        model   = 'prop_laptop_01a',
        bone    = 'seat_pside_f',  -- the laptop hangs off the passenger seat
        offset  = vector3(-0.36, 0.52, 0.18),
        rot     = vector3(0.0, 0.0, 25.0),
        -- every car interior is different: sit in it, run /cadadjust, move the laptop, copy the printed line here
        perModel = {
            -- ['police3'] = { offset = vector3(-0.36, 0.52, 0.18), rot = vector3(0.0, 0.0, 25.0) },
        }
    }
}

-- ═══════════════════════════════════════════════════════════
--  PATROL ALPR
-- ═══════════════════════════════════════════════════════════
Config.ALPR = {
    enabled   = true,
    command   = 'alpr',
    key       = false,             -- e.g. 'F8'
    lockKey   = false,             -- freeze the current reads
    range     = 32.0,              -- metres in front of and behind the car
    width     = 7.0,               -- how wide it looks
    interval  = 250,               -- ms between scans (only while the reader is on)
    lockHits  = 20,                -- seconds a wanted plate stays locked in its slot, 0 = never
    relog     = 45,                -- seconds before the same plate is logged again
    keepDays  = 14,                -- plate log
    makeCall  = true,              -- a BOLO hit also creates a dispatch call
    position  = 'siren',           -- 'siren' = on top of the siren controller, 'right' | 'left' = bottom corner
    limits = {                     -- speed limits by street, in SpeedUnit
        default = 40,
        ['Los Santos Freeway'] = 80, ['Del Perro Fwy'] = 80, ['Olympic Fwy'] = 80, ['La Puerta Fwy'] = 70,
        ['Palomino Fwy'] = 80, ['Senora Fwy'] = 80, ['Elysian Fields Fwy'] = 70, ['Great Ocean Hwy'] = 70,
        ['Route 68'] = 65, ['Senora Rd'] = 55, ['Vinewood Blvd'] = 40, ['Grove St'] = 30
    }
}

-- ═══════════════════════════════════════════════════════════
--  ZONES, PURSUITS, STOPS, IMPOUND
-- ═══════════════════════════════════════════════════════════
Config.Zones = {
    minutes = 60,                  -- a zone goes away by itself
    blips   = true,                -- also on the game map of every unit on duty
    kinds = {                      -- tone = colour in the MDT, colour = game blip colour, radius in metres
        { id = 'perimeter', label = 'Perimeter',   tone = 'teal',  colour = 25, radius = 180, icon = 'draw-polygon' },
        { id = 'danger',    label = 'Danger zone', tone = 'amber', colour = 47, radius = 90,  icon = 'triangle-exclamation' },
        { id = 'staging',   label = 'Staging',     tone = 'blue',  colour = 38, radius = 40,  icon = 'flag' },
        { id = 'roadblock', label = 'Roadblock',   tone = 'amber', colour = 47, radius = 30,  icon = 'road-barrier' },
        { id = 'landing',   label = 'Landing zone',tone = 'green', colour = 25, radius = 30,  icon = 'helicopter' }
    }
}
Config.Pursuit = {
    refresh  = 3,                  -- seconds between route points, only while a pursuit runs
    reasons  = { 'Failed to stop', 'Stolen vehicle', 'Wanted driver', 'Reckless driving', 'Armed robbery' },
    outcomes = { 'Suspect in custody', 'Suspect fled', 'Crashed', 'Called off', 'Lost' }
}
Config.Stops = {
    welfareMinutes = 6,            -- the officer is asked if all is well after this long, 0 = never
    answerSeconds  = 45,           -- no answer in this time sends backup to them
    reasons  = { 'Speeding', 'Reckless driving', 'Plate hit', 'Equipment', 'Suspicious', 'Other' },
    outcomes = { 'Warning', 'Fined', 'Arrested', 'Vehicle impounded', 'Released', 'Fled' }
}
Config.Impound = {
    removeVehicle = true,          -- delete the car when the officer stands next to it
    lots    = { 'Mission Row', 'Davis', 'Sandy Shores', 'Paleto Bay' },
    maxFee  = 10000,
    maxDays = 14
}
-- Certificates command can hand out in an officer's file
Config.Certificates = {
    police = { 'Field training', 'Pursuit driving', 'Air support', 'K9', 'Tactical', 'Detective', 'Negotiator', 'Marine' },
    ems    = { 'Field training', 'Paramedic', 'Flight medic', 'Surgery', 'Hazmat', 'Instructor' }
}

-- ═══════════════════════════════════════════════════════════
--  RADIO CODES
-- ═══════════════════════════════════════════════════════════
Config.Codes = {
    { '10-0', 'Use caution' },             { '10-1', 'Signal weak' },            { '10-3', 'Stop transmitting' },
    { '10-4', 'Acknowledged' },            { '10-6', 'Busy' },                   { '10-7', 'Out of service' },
    { '10-8', 'In service' },              { '10-9', 'Repeat last message' },    { '10-10', 'Fight in progress' },
    { '10-11', 'Traffic stop' },           { '10-15', 'Prisoner in custody' },   { '10-16', 'Domestic dispute' },
    { '10-17', 'Shots fired' },            { '10-19', 'Return to station' },     { '10-20', 'Location' },
    { '10-22', 'Disregard' },              { '10-23', 'Arrived at scene' },      { '10-27', 'Licence check' },
    { '10-28', 'Registration check' },     { '10-29', 'Check for warrants' },    { '10-31', 'Crime in progress' },
    { '10-32', 'Person with a gun' },      { '10-38', 'Suspicious vehicle' },    { '10-41', 'Beginning shift' },
    { '10-42', 'Ending shift' },           { '10-50', 'Vehicle accident' },      { '10-52', 'Ambulance needed' },
    { '10-55', 'Intoxicated driver' },     { '10-57', 'Hit and run' },           { '10-66', 'Suspicious person' },
    { '10-72', 'Stabbing' },               { '10-76', 'En route' },              { '10-78', 'Officer needs help' },
    { '10-80', 'Pursuit in progress' },    { '10-90', 'Robbery / alarm' },       { '10-97', 'Welfare check' },
    { '10-99', 'Officer down / panic' },   { 'Code 1', 'No lights, no siren' },  { 'Code 2', 'Lights, no siren' },
    { 'Code 3', 'Lights and siren' },      { 'Code 4', 'No further assistance' },{ 'Code 5', 'Stakeout, stay clear' }
}
