Config.EMS = {
    dispositions = { 'Treated on scene', 'Transported to hospital', 'Admitted', 'Refused care', 'Deceased' },
    injuries = { 'Gunshot', 'Stab wound', 'Cut', 'Bruise', 'Burn', 'Fracture', 'Pain' },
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
    -- Services a medic can tick in the calculator. It only works out the bill, nobody is charged.
    fees = {
        { label = 'Treatment on scene',   price = 250 },
        { label = 'Ambulance transport',  price = 400 },
        { label = 'Emergency room visit', price = 500 },
        { label = 'X-ray study',          price = 300 },
        { label = 'Overnight bed',        price = 750 }
    },

    -- Medics hand these to a patient standing next to them. The patient pays, their plan takes its share off.
    pharmacyRange = 8.0,
    -- needs = only offered while that script runs, its items do not exist without it
    pharmacy = {
        { item = 'bandage',     label = 'Bandage',      category = 'Wound care',  price = 40,  icon = 'bandage' },
        { item = 'medikit',     label = 'Medical kit',  category = 'First aid',   price = 150, icon = 'kit-medical' },
        { item = 'painkillers', label = 'Painkillers',  category = 'Medication',  price = 60,  icon = 'pills' },
        { item = 'crutches',    label = 'Crutches',     category = 'First aid',   price = 120, icon = 'crutch' },
        { item = 'tourniquet',    label = 'Tourniquet',    category = 'First aid',   price = 80,  icon = 'ribbon',           needs = 'nayzeee-ambulance' },
        { item = 'gauze',         label = 'Gauze',         category = 'Wound care',  price = 25,  icon = 'layer-group',      needs = 'nayzeee-ambulance' },
        { item = 'burn_dressing', label = 'Burn dressing', category = 'Wound care',  price = 55,  icon = 'fire',             needs = 'nayzeee-ambulance' },
        { item = 'saline',        label = 'Saline',        category = 'Fluids & IV', price = 70,  icon = 'droplet',          needs = 'nayzeee-ambulance' },
        { item = 'iv_kit',        label = 'IV kit',        category = 'Fluids & IV', price = 90,  icon = 'syringe',          needs = 'nayzeee-ambulance' }
    },

    -- Added to the Protocols app on the first start; edit them in game after that.
    protocols = {
        { 'Primary survey (ABCDE)', 'Airway: open and clear.\nBreathing: rate, effort, both sides of the chest.\nCirculation: stop heavy bleeding first, check pulse.\nDisability: alert, voice, pain, unresponsive.\nExposure: look for hidden wounds, keep the patient warm.' },
        { 'Cardiac arrest', 'Confirm no pulse and call it on the radio.\nStart compressions, swap every two minutes.\nAttach the defibrillator, follow the prompts.\nTransport after pulse returns, or call time of death with a doctor.' },
        { 'Gunshot and stab wounds', 'Wait for police to call the scene safe.\nDirect pressure or tourniquet, note the time.\nCheck for an exit wound.\nPriority transport, radio ahead to the hospital.' },
        { 'Scene safety', 'Never enter an active scene.\nStage out of sight, wait for Code 4.\nKeep the ambulance facing out.\nUse panic if a medic is in danger.' }
    }
}
