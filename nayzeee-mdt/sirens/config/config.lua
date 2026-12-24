local _ENV = Sirens if not ON then return end      -- own space, see sirens/shared/env.lua
Config = {}

Config.Accent    = _G.Config.Accent.police      -- same colour and speed unit as the MDT
Config.SpeedUnit = _G.Config.SpeedUnit

-- ═══════════════════════════════════════════════════════════
--  WHO AND WHAT
-- ═══════════════════════════════════════════════════════════
Config.Access = {
    classes   = { [18] = true },    -- vehicle classes that get a controller, 18 = emergency
    models    = {},                 -- extra models: { 'buffalo', 'mycustomcar' }
    exclude   = { 'polmav', 'predator' },
    passenger = true,               -- the front passenger can work the controller too
    jobs      = false,              -- false = anyone in the car. Or { 'police', 'ambulance' } (ESX, QBCore, Qbox), checked on the server
    admin     = 'nayzeee.sirens'    -- ace permission for /sirensetup. In server.cfg: add_ace group.admin nayzeee.sirens allow
}

-- ═══════════════════════════════════════════════════════════
--  KEYS   defaults only. Players rebind them in GTA settings > Key Bindings > FiveM. '' = no default key
-- ═══════════════════════════════════════════════════════════
Config.Keys = {
    lights    = 'Q',                -- lights on and off, goes back to the last stage
    stage     = 'J',                -- next light stage: 1, 2, 3
    siren     = 'LMENU',            -- siren on and off (left ALT)
    manual    = 'R',                -- siren on: next tone. Siren off: plays while held
    horn      = 'E',                -- air horn while held
    aux       = 'UP',               -- second siren on top of the first
    advisorL  = 'LEFT',             -- traffic advisor
    advisorR  = 'RIGHT',
    advisorC  = 'DOWN',
    takedown  = 'K',                -- front floodlights
    alleyL    = '',
    alleyR    = '',
    spotlight = '',                 -- searchlight that follows your camera
    scene     = '',                 -- scene mode: siren off, all floodlights on
    signalL   = 'MINUS',
    signalR   = 'EQUALS',
    hazards   = 'BACK',             -- hold
    rumbler   = '',
    pa        = '',                 -- speak through the car's loudspeaker while held (pma-voice)
    lock      = '',                 -- lock the controller
    panel     = 'O'                 -- mouse on the panel: click buttons, move it, open settings
}
Config.ToneKeys     = true          -- number row 1 to 9 picks a tone while the lights are on
Config.HazardHold   = 500           -- ms

-- ═══════════════════════════════════════════════════════════
--  BEHAVIOUR   what players start with. `true` in Config.Locked = players cannot change it
-- ═══════════════════════════════════════════════════════════
Config.Defaults = {
    hornInterrupt = true,           -- the air horn mutes the siren while held
    parkKill      = true,           -- siren stops when you get out, lights stay on
    remember      = false,          -- siren comes back on the last tone, false = first tone
    autoCycle     = false,          -- changes tone by itself
    autoCycleTime = 7,              -- seconds
    hornTap       = true,           -- a short tap on the horn switches to the next tone for a few seconds
    intersection  = false,          -- fast tone when you come up to a junction
    antiClash     = true,           -- picks another tone when a unit next to you already uses yours
    signalCancel  = true,           -- turn signals switch off after the turn
    clicks        = 'soft',         -- 'soft' | 'heavy' | 'digital' | 'classic' | 'off'
    volume        = 0.5,
    reminder      = true,           -- quiet beep when the lights have been on for a while
    hud           = true, scale = 1.0, opacity = 1.0, compact = false
}
Config.Locked = {}                  -- e.g. { parkKill = true }

Config.HornTapSeconds = 5
Config.ReminderMinutes = 5

-- ═══════════════════════════════════════════════════════════
--  FEATURES
-- ═══════════════════════════════════════════════════════════
Config.Siren = {
    needsLights = true,             -- no siren without lights
    clashRange  = 45.0              -- metres for antiClash
}
Config.Floodlights = {
    range     = 160.0,              -- metres other players see floodlights and drawn advisors from
    takedown  = { distance = 45.0, brightness = 9.0, radius = 38.0 },
    alley     = { distance = 28.0, brightness = 7.0, radius = 45.0 },
    spotlight = { distance = 90.0, brightness = 16.0, radius = 11.0 }
}
Config.Advisor = {
    drawn     = true,               -- cars without advisor extras get a drawn arrow board on the back
    bulbs     = 8,
    speed     = 110                 -- ms per step
}
Config.Rumbler   = { enabled = true, range = 22.0, strength = 0.10 }   -- shakes the camera of drivers close to you
Config.GreenWave = { enabled = false, range = 55.0, seconds = 6 }      -- traffic lights ahead turn green on stage 3 (only on your own screen)
Config.Battery   = { enabled = true, minutes = 20 }                    -- lights switch off after this long with the engine off, 0 = never
Config.PA        = { range = 55.0 }                                    -- metres

-- controls GTA uses on the same keys, blocked only while you work a controller
Config.Block = { 86, 80, 85, 19, 27, 81, 82 }
