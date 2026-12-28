Config.Police = {
    reportTypes = { 'Incident', 'Arrest', 'Traffic', 'Investigation', 'Field interview' },
    roles       = { 'Suspect', 'Victim', 'Witness' },
    tags        = { 'Armed & Dangerous', 'Gang Affiliated', 'Repeat Offender', 'Flight Risk', 'Informant', 'Mental Health', 'Narcotics', 'Stolen' },
    evidenceTypes = { 'Physical', 'Weapon', 'Narcotics', 'Digital', 'Biological', 'Document', 'Currency' },
    -- one click fills the report form
    templates = {
        { label = 'Traffic stop', type = 'Traffic', title = 'Traffic stop', body = 'Reason for the stop:\n\nDriver and passengers:\n\nWhat was found:\n\nOutcome:' },
        { label = 'Arrest', type = 'Arrest', title = 'Arrest', body = 'Reason for the arrest:\n\nRights read at:\n\nForce used:\n\nProperty taken:\n\nTransported to:' },
        { label = 'Robbery', type = 'Incident', title = 'Robbery', body = 'Location and time:\n\nSuspects, clothing, weapons:\n\nTaken:\n\nHostages:\n\nDirection of travel:\n\nCameras checked:' },
        { label = 'Shooting', type = 'Investigation', title = 'Shooting', body = 'Victims and condition:\n\nCasings and weapons:\n\nWitnesses:\n\nVehicles seen:\n\nNext steps:' }
    },
    lockers     = { 'Locker A', 'Locker B', 'Locker C', 'Secure Vault', 'Digital Lab', 'Bio Lab' },
    warrantDays = 14,               -- 0 = never expires
    boloHours   = 72,               -- 0 = never expires
    maxReduction = 50,              -- % an officer may take off fines and jail time

    -- Licence switches on a citizen profile: MDT name -> framework licence name
    licences = {
        { id = 'driver', label = 'Driver',   esx = 'drive',  qb = 'driver' },
        { id = 'weapon', label = 'Weapon',   esx = 'weapon', qb = 'weapon' },
        { id = 'business', label = 'Business', esx = 'business', qb = 'business' }
    }
}

-- fine in dollars, jail in months
Config.Charges = {
    { id = 'speeding_1',  label = 'Speeding (1-15 over)',        class = 'infraction',  category = 'Traffic',   fine = 250,   jail = 0 },
    { id = 'speeding_2',  label = 'Speeding (16-25 over)',       class = 'infraction',  category = 'Traffic',   fine = 500,   jail = 0 },
    { id = 'speeding_3',  label = 'Speeding (26+ over)',         class = 'misdemeanor', category = 'Traffic',   fine = 1000,  jail = 5 },
    { id = 'no_licence',  label = 'Driving without a licence',   class = 'misdemeanor', category = 'Traffic',   fine = 750,   jail = 5 },
    { id = 'red_light',   label = 'Running a red light',         class = 'infraction',  category = 'Traffic',   fine = 300,   jail = 0 },
    { id = 'reckless',    label = 'Reckless driving',            class = 'misdemeanor', category = 'Traffic',   fine = 1200,  jail = 10 },
    { id = 'street_race', label = 'Street racing',               class = 'misdemeanor', category = 'Traffic',   fine = 2000,  jail = 10 },
    { id = 'hit_run',     label = 'Hit and run',                 class = 'felony',      category = 'Traffic',   fine = 3500,  jail = 25 },
    { id = 'evading',     label = 'Evading police',              class = 'felony',      category = 'Traffic',   fine = 4000,  jail = 30 },
    { id = 'dui',         label = 'Driving under the influence', class = 'misdemeanor', category = 'Traffic',   fine = 2500,  jail = 20 },
    { id = 'parking',     label = 'Illegal parking',             class = 'infraction',  category = 'Traffic',   fine = 150,   jail = 0 },

    { id = 'trespass',    label = 'Criminal trespass',           class = 'misdemeanor', category = 'Property',  fine = 800,   jail = 5 },
    { id = 'vandalism',   label = 'Vandalism',                   class = 'misdemeanor', category = 'Property',  fine = 1000,  jail = 10 },
    { id = 'petty_theft', label = 'Petty theft',                 class = 'misdemeanor', category = 'Property',  fine = 600,   jail = 5 },
    { id = 'burglary',    label = 'Burglary',                    class = 'felony',      category = 'Property',  fine = 5000,  jail = 45 },
    { id = 'gta',         label = 'Grand theft auto',            class = 'felony',      category = 'Property',  fine = 6000,  jail = 50 },
    { id = 'robbery',     label = 'Robbery',                     class = 'felony',      category = 'Property',  fine = 7500,  jail = 55 },
    { id = 'arm_robbery', label = 'Armed robbery',               class = 'felony',      category = 'Property',  fine = 11000, jail = 80 },
    { id = 'arson',       label = 'Arson',                       class = 'felony',      category = 'Property',  fine = 9000,  jail = 70 },

    { id = 'assault',     label = 'Assault',                     class = 'misdemeanor', category = 'Persons',   fine = 2000,  jail = 20 },
    { id = 'agg_assault', label = 'Aggravated assault',          class = 'felony',      category = 'Persons',   fine = 6500,  jail = 55 },
    { id = 'kidnapping',  label = 'Kidnapping',                  class = 'felony',      category = 'Persons',   fine = 12000, jail = 90 },
    { id = 'manslaughter',label = 'Manslaughter',                class = 'felony',      category = 'Persons',   fine = 20000, jail = 140 },
    { id = 'att_murder',  label = 'Attempted murder',            class = 'felony',      category = 'Persons',   fine = 18000, jail = 120 },
    { id = 'murder',      label = 'Murder',                      class = 'felony',      category = 'Persons',   fine = 35000, jail = 240 },

    { id = 'possession',  label = 'Possession of narcotics',     class = 'misdemeanor', category = 'Narcotics', fine = 1500,  jail = 15 },
    { id = 'intent',      label = 'Possession with intent',      class = 'felony',      category = 'Narcotics', fine = 5000,  jail = 45 },
    { id = 'trafficking', label = 'Drug trafficking',            class = 'felony',      category = 'Narcotics', fine = 15000, jail = 100 },
    { id = 'manufacture', label = 'Manufacturing narcotics',     class = 'felony',      category = 'Narcotics', fine = 12000, jail = 90 },

    { id = 'ccw',         label = 'Carrying a concealed weapon', class = 'misdemeanor', category = 'Weapons',   fine = 2000,  jail = 20 },
    { id = 'brandish',    label = 'Brandishing a weapon',        class = 'misdemeanor', category = 'Weapons',   fine = 3000,  jail = 25 },
    { id = 'unreg_gun',   label = 'Unregistered firearm',        class = 'felony',      category = 'Weapons',   fine = 5000,  jail = 40 },
    { id = 'class3',      label = 'Possession of a class 3 weapon', class = 'felony',   category = 'Weapons',   fine = 10000, jail = 80 },
    { id = 'discharge',   label = 'Unlawful discharge of a firearm', class = 'felony',  category = 'Weapons',   fine = 6000,  jail = 35 },

    { id = 'resist',      label = 'Resisting arrest',            class = 'misdemeanor', category = 'Justice',   fine = 1500,  jail = 15 },
    { id = 'obstruct',    label = 'Obstruction of justice',      class = 'misdemeanor', category = 'Justice',   fine = 2000,  jail = 20 },
    { id = 'false_report',label = 'Filing a false report',       class = 'misdemeanor', category = 'Justice',   fine = 2500,  jail = 20 },
    { id = 'bribery',     label = 'Bribery of an official',      class = 'felony',      category = 'Justice',   fine = 8000,  jail = 60 },
    { id = 'accessory',   label = 'Accessory after the fact',    class = 'felony',      category = 'Justice',   fine = 4000,  jail = 35 },
    { id = 'disorderly',  label = 'Disorderly conduct',          class = 'infraction',  category = 'Public',    fine = 400,   jail = 0 },
    { id = 'intox',       label = 'Public intoxication',         class = 'infraction',  category = 'Public',    fine = 500,   jail = 5 },
    { id = 'harassment',  label = 'Harassment',                  class = 'misdemeanor', category = 'Public',    fine = 1200,  jail = 10 }
}

-- ═══════════════════════════════════════════════════════════
--  CCTV
--  Add more in game: stand where the camera should be, look where it should look,
--  then CCTV > + in the MDT. rot = pitch, roll, heading.
--  Optional per camera: jobs = { 'police' }, grade = 2, above = 6.0 (metres over the ground, fixes z by itself)
-- ═══════════════════════════════════════════════════════════
Config.CCTV = {
    scanRange = 70.0,             -- metres a plate scan reaches from the camera
    pan       = 60.0,             -- degrees left/right of the mount
    fov       = { min = 12.0, max = 60.0 },
    cameras = {
        { id = 'S-001', label = 'Legion Square',          area = 'Downtown',    coords = vector3(215.0, -810.0, 38.0),    rot = vector3(-18.0, 0.0, 160.0), above = 8.0 },
        { id = 'S-002', label = 'Mission Row PD, Sinner St', area = 'Downtown', coords = vector3(408.0, -985.0, 37.0),    rot = vector3(-18.0, 0.0, 270.0), above = 8.0 },
        { id = 'S-003', label = 'Grove Street',           area = 'South LS',    coords = vector3(80.0, -1930.0, 28.0),    rot = vector3(-18.0, 0.0, 200.0), above = 8.0 },
        { id = 'S-004', label = 'Vinewood Blvd',          area = 'Vinewood',    coords = vector3(300.0, 180.0, 112.0),    rot = vector3(-18.0, 0.0, 70.0),  above = 8.0 },
        { id = 'S-005', label = 'Del Perro Pier entrance',area = 'Westside',    coords = vector3(-1605.0, -1010.0, 21.0), rot = vector3(-18.0, 0.0, 140.0), above = 8.0 },
        { id = 'S-006', label = 'Pillbox Hill Medical',   area = 'Downtown',    coords = vector3(290.0, -600.0, 51.0),    rot = vector3(-18.0, 0.0, 250.0), above = 8.0 },
        { id = 'S-007', label = 'Sandy Shores Main',      area = 'Blaine County', coords = vector3(1855.0, 3690.0, 42.0), rot = vector3(-18.0, 0.0, 210.0), above = 8.0 },
        { id = 'S-008', label = 'Paleto Blvd',            area = 'Blaine County', coords = vector3(-430.0, 6030.0, 39.0), rot = vector3(-18.0, 0.0, 45.0),  above = 8.0 },
        { id = 'B-001', label = 'Pacific Standard, lobby',area = 'Banks', coords = vector3(257.45, 210.07, 109.08),   rot = vector3(-25.0, 0.0, 28.05) },
        { id = 'B-002', label = 'Pacific Standard, vault',area = 'Banks', coords = vector3(252.27, 225.52, 103.99),   rot = vector3(-35.0, 0.0, -74.87) },
        { id = 'B-003', label = 'Fleeca, Hawick Ave',     area = 'Banks', coords = vector3(309.34, -281.44, 55.88),   rot = vector3(-35.0, 0.0, -146.16) },
        { id = 'B-004', label = 'Fleeca, Legion Square',  area = 'Banks', coords = vector3(144.87, -1043.04, 31.02),  rot = vector3(-35.0, 0.0, -143.98) },
        { id = 'B-005', label = 'Fleeca, Burton',         area = 'Banks', coords = vector3(-355.76, -52.51, 50.75),   rot = vector3(-35.0, 0.0, -143.87) },
        { id = 'B-006', label = 'Fleeca, Del Perro Blvd', area = 'Banks', coords = vector3(-1214.23, -335.86, 39.52), rot = vector3(-35.0, 0.0, -97.86) },
        { id = 'B-007', label = 'Fleeca, Great Ocean Hwy',area = 'Banks', coords = vector3(-2958.89, 478.98, 17.41),  rot = vector3(-35.0, 0.0, -34.70) },
        { id = 'B-008', label = 'Blaine County Savings',  area = 'Banks', coords = vector3(-102.94, 6467.67, 33.42),  rot = vector3(-35.0, 0.0, 24.66) },
        { id = 'M-001', label = 'LTD, Grove Street',      area = 'Stores', coords = vector3(-53.14, -1746.71, 31.55), rot = vector3(-35.0, 0.0, -168.92) },
        { id = 'M-002', label = 'LTD, Ginseng Ave',       area = 'Stores', coords = vector3(-718.15, -909.21, 21.49), rot = vector3(-35.0, 0.0, -137.14) },
        { id = 'M-003', label = '24/7, Innocence Blvd',   area = 'Stores', coords = vector3(23.89, -1342.44, 31.67),  rot = vector3(-35.0, 0.0, -142.92) },
        { id = 'M-004', label = '24/7, Clinton Ave',      area = 'Stores', coords = vector3(383.40, 328.92, 105.54),  rot = vector3(-35.0, 0.0, 118.59) },
        { id = 'M-005', label = 'Rob\'s Liquor, Prosperity St', area = 'Stores', coords = vector3(-1482.90, -380.46, 42.36), rot = vector3(-35.0, 0.0, 79.53) },
        { id = 'M-006', label = 'Rob\'s Liquor, El Rancho', area = 'Stores', coords = vector3(1133.02, -978.71, 48.52), rot = vector3(-35.0, 0.0, -137.30) },
        { id = 'M-007', label = '24/7, Senora Fwy',       area = 'Stores', coords = vector3(2673.58, 3281.27, 57.54), rot = vector3(-35.0, 0.0, -80.24) },
        { id = 'M-008', label = '24/7, Alhambra Dr',      area = 'Stores', coords = vector3(1966.24, 3749.55, 34.14), rot = vector3(-35.0, 0.0, 163.07) }
    }
}
