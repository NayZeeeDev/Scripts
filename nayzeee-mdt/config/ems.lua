Config.EMS = {
    dispositions = { 'Treated on scene', 'Transported to hospital', 'Admitted', 'Refused care', 'Deceased' },
    allowSelfPatients = false,      -- medics writing reports about themselves

    -- Hospitals on the bed board. ambulanceId = the hospital's id in nayzeee-ambulance (/nzadmin),
    -- then its waiting tickets show up in the waiting room too.
    hospitals = {
        { id = 'pillbox', label = 'Pillbox Hill',         sub = 'Emergency department', beds = 8, coords = vector3(298.6, -584.5, 43.3),   ambulanceId = false },
        { id = 'davis',   label = 'Davis Medical Center', sub = 'Reception',            beds = 6, coords = vector3(306.0, -1433.0, 29.8),  ambulanceId = false },
        { id = 'sandy',   label = 'Sandy Shores',         sub = 'Medical clinic',       beds = 4, coords = vector3(1839.6, 3672.9, 34.3),  ambulanceId = false }
    },

    xray = {
        regions  = { 'Skull', 'Cervical spine', 'Chest / ribs', 'Pelvis', 'Upper arm', 'Forearm', 'Hand', 'Upper leg', 'Lower leg', 'Foot' },
        findings = { 'No abnormality', 'Fracture', 'Displaced fracture', 'Foreign object', 'Dislocation' }
    },

    -- Health plans. Policies are read from nayzeee-ambulance (nza_insurance); keep these numbers the same as there.
    plans = {
        basic   = { label = 'Basic Insurance',   cover = 0.40, pharmacy = 0.10 },
        plus    = { label = 'Plus Insurance',    cover = 0.65, pharmacy = 0.20 },
        premium = { label = 'Premium Insurance', cover = 0.90, pharmacy = 0.35 }
    },
    serviceFee = 500,               -- starting value of the benefit calculator

    -- Medics hand these to a patient standing next to them. The patient pays, their plan takes its share off.
    pharmacyRange = 8.0,
    pharmacy = {
        { item = 'bandage',     label = 'Bandage',      category = 'Wound care',  price = 40,  icon = 'bandage' },
        { item = 'medikit',     label = 'Medical kit',  category = 'First aid',   price = 150, icon = 'kit-medical' },
        { item = 'painkillers', label = 'Painkillers',  category = 'Medication',  price = 60,  icon = 'pills' },
        { item = 'crutches',    label = 'Crutches',     category = 'Mobility',    price = 120, icon = 'crutch' }
    },

    -- Added to the Protocols app on the first start; edit them in game after that.
    protocols = {
        { 'Primary survey (ABCDE)', 'Airway: open and clear.\nBreathing: rate, effort, both sides of the chest.\nCirculation: stop heavy bleeding first, check pulse.\nDisability: alert, voice, pain, unresponsive.\nExposure: look for hidden wounds, keep the patient warm.' },
        { 'Cardiac arrest', 'Confirm no pulse and call it on the radio.\nStart compressions, swap every two minutes.\nAttach the defibrillator, follow the prompts.\nTransport after pulse returns, or call time of death with a doctor.' },
        { 'Gunshot and stab wounds', 'Wait for police to call the scene safe.\nDirect pressure or tourniquet, note the time.\nCheck for an exit wound.\nPriority transport, radio ahead to the hospital.' },
        { 'Scene safety', 'Never enter an active scene.\nStage out of sight, wait for Code 4.\nKeep the ambulance facing out.\nUse panic if a medic is in danger.' }
    }
}
