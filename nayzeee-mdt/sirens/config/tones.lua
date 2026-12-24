local _ENV = Sirens if not ON then return end      -- own space, see sirens/shared/env.lua
-- Every tone the controller can play. `short` is shown on the panel button.
-- Own sounds from a siren pack work too: sound = the name, ref = the sound set (0 = none), bank = script audio bank to load (optional).
Config.Tones = {
    horn     = { label = 'Air horn',      short = 'HORN',  sound = 'SIRENS_AIRHORN' },
    wail     = { label = 'Wail',          short = 'WAIL',  sound = 'VEHICLES_HORNS_SIREN_1' },
    yelp     = { label = 'Yelp',          short = 'YELP',  sound = 'VEHICLES_HORNS_SIREN_2' },
    priority = { label = 'Priority',      short = 'PRTY',  sound = 'VEHICLES_HORNS_POLICE_WARNING' },
    wail2    = { label = 'Wail 2',        short = 'WL 2',  sound = 'RESIDENT_VEHICLES_SIREN_WAIL_01' },
    wail3    = { label = 'Wail 3',        short = 'WL 3',  sound = 'RESIDENT_VEHICLES_SIREN_WAIL_02' },
    wail4    = { label = 'Wail 4',        short = 'WL 4',  sound = 'RESIDENT_VEHICLES_SIREN_WAIL_03' },
    yelp2    = { label = 'Yelp 2',        short = 'YP 2',  sound = 'RESIDENT_VEHICLES_SIREN_QUICK_01' },
    yelp3    = { label = 'Yelp 3',        short = 'YP 3',  sound = 'RESIDENT_VEHICLES_SIREN_QUICK_02' },
    yelp4    = { label = 'Yelp 4',        short = 'YP 4',  sound = 'RESIDENT_VEHICLES_SIREN_QUICK_03' },
    power    = { label = 'Power call',    short = 'PWR',   sound = 'VEHICLES_HORNS_AMBULANCE_WARNING' },
    firehorn = { label = 'Fire horn',     short = 'HORN',  sound = 'VEHICLES_HORNS_FIRETRUCK_WARNING' },
    firewail = { label = 'Fire wail',     short = 'F WL',  sound = 'RESIDENT_VEHICLES_SIREN_FIRETRUCK_WAIL_01' },
    fireyelp = { label = 'Fire yelp',     short = 'F YP',  sound = 'RESIDENT_VEHICLES_SIREN_FIRETRUCK_QUICK_01' }
}
