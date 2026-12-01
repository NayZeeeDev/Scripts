--[[
    NAYZEEE RADIO LIST · weapons
    name, label, class. The class picks the built-in silhouette when no
    inventory image exists: pistol, smg, rifle, shotgun, sniper, mg, heavy,
    throw, melee, misc. Add-on weapons go in Config.CustomWeapons.
]]

local list = {
    -- pistols
    { 'WEAPON_PISTOL', 'Pistol', 'pistol' }, { 'WEAPON_PISTOL_MK2', 'Pistol Mk II', 'pistol' },
    { 'WEAPON_COMBATPISTOL', 'Combat Pistol', 'pistol' }, { 'WEAPON_APPISTOL', 'AP Pistol', 'pistol' },
    { 'WEAPON_STUNGUN', 'Taser', 'pistol' }, { 'WEAPON_STUNGUN_MP', 'Taser', 'pistol' },
    { 'WEAPON_PISTOL50', 'Pistol .50', 'pistol' }, { 'WEAPON_SNSPISTOL', 'SNS Pistol', 'pistol' },
    { 'WEAPON_SNSPISTOL_MK2', 'SNS Pistol Mk II', 'pistol' }, { 'WEAPON_HEAVYPISTOL', 'Heavy Pistol', 'pistol' },
    { 'WEAPON_VINTAGEPISTOL', 'Vintage Pistol', 'pistol' }, { 'WEAPON_FLAREGUN', 'Flare Gun', 'pistol' },
    { 'WEAPON_MARKSMANPISTOL', 'Marksman Pistol', 'pistol' }, { 'WEAPON_REVOLVER', 'Heavy Revolver', 'pistol' },
    { 'WEAPON_REVOLVER_MK2', 'Revolver Mk II', 'pistol' }, { 'WEAPON_DOUBLEACTION', 'Double-Action Revolver', 'pistol' },
    { 'WEAPON_RAYPISTOL', 'Up-n-Atomizer', 'pistol' }, { 'WEAPON_CERAMICPISTOL', 'Ceramic Pistol', 'pistol' },
    { 'WEAPON_NAVYREVOLVER', 'Navy Revolver', 'pistol' }, { 'WEAPON_GADGETPISTOL', 'Perico Pistol', 'pistol' },
    { 'WEAPON_PISTOLXM3', 'WM 29 Pistol', 'pistol' },
    -- SMGs
    { 'WEAPON_MICROSMG', 'Micro SMG', 'smg' }, { 'WEAPON_SMG', 'SMG', 'smg' }, { 'WEAPON_SMG_MK2', 'SMG Mk II', 'smg' },
    { 'WEAPON_ASSAULTSMG', 'Assault SMG', 'smg' }, { 'WEAPON_COMBATPDW', 'Combat PDW', 'smg' },
    { 'WEAPON_MACHINEPISTOL', 'Machine Pistol', 'smg' }, { 'WEAPON_MINISMG', 'Mini SMG', 'smg' },
    { 'WEAPON_RAYCARBINE', 'Unholy Hellbringer', 'smg' }, { 'WEAPON_TECPISTOL', 'Tactical SMG', 'smg' },
    -- shotguns
    { 'WEAPON_PUMPSHOTGUN', 'Pump Shotgun', 'shotgun' }, { 'WEAPON_PUMPSHOTGUN_MK2', 'Pump Shotgun Mk II', 'shotgun' },
    { 'WEAPON_SAWNOFFSHOTGUN', 'Sawed-Off Shotgun', 'shotgun' }, { 'WEAPON_ASSAULTSHOTGUN', 'Assault Shotgun', 'shotgun' },
    { 'WEAPON_BULLPUPSHOTGUN', 'Bullpup Shotgun', 'shotgun' }, { 'WEAPON_MUSKET', 'Musket', 'shotgun' },
    { 'WEAPON_HEAVYSHOTGUN', 'Heavy Shotgun', 'shotgun' }, { 'WEAPON_DBSHOTGUN', 'Double Barrel Shotgun', 'shotgun' },
    { 'WEAPON_AUTOSHOTGUN', 'Sweeper Shotgun', 'shotgun' }, { 'WEAPON_COMBATSHOTGUN', 'Combat Shotgun', 'shotgun' },
    -- rifles
    { 'WEAPON_ASSAULTRIFLE', 'Assault Rifle', 'rifle' }, { 'WEAPON_ASSAULTRIFLE_MK2', 'Assault Rifle Mk II', 'rifle' },
    { 'WEAPON_CARBINERIFLE', 'Carbine Rifle', 'rifle' }, { 'WEAPON_CARBINERIFLE_MK2', 'Carbine Rifle Mk II', 'rifle' },
    { 'WEAPON_ADVANCEDRIFLE', 'Advanced Rifle', 'rifle' }, { 'WEAPON_SPECIALCARBINE', 'Special Carbine', 'rifle' },
    { 'WEAPON_SPECIALCARBINE_MK2', 'Special Carbine Mk II', 'rifle' }, { 'WEAPON_BULLPUPRIFLE', 'Bullpup Rifle', 'rifle' },
    { 'WEAPON_BULLPUPRIFLE_MK2', 'Bullpup Rifle Mk II', 'rifle' }, { 'WEAPON_COMPACTRIFLE', 'Compact Rifle', 'rifle' },
    { 'WEAPON_MILITARYRIFLE', 'Military Rifle', 'rifle' }, { 'WEAPON_HEAVYRIFLE', 'Heavy Rifle', 'rifle' },
    { 'WEAPON_TACTICALRIFLE', 'Service Carbine', 'rifle' }, { 'WEAPON_BATTLERIFLE', 'Battle Rifle', 'rifle' },
    -- machine guns
    { 'WEAPON_MG', 'MG', 'mg' }, { 'WEAPON_COMBATMG', 'Combat MG', 'mg' }, { 'WEAPON_COMBATMG_MK2', 'Combat MG Mk II', 'mg' },
    { 'WEAPON_GUSENBERG', 'Gusenberg Sweeper', 'mg' },
    -- snipers
    { 'WEAPON_SNIPERRIFLE', 'Sniper Rifle', 'sniper' }, { 'WEAPON_HEAVYSNIPER', 'Heavy Sniper', 'sniper' },
    { 'WEAPON_HEAVYSNIPER_MK2', 'Heavy Sniper Mk II', 'sniper' }, { 'WEAPON_MARKSMANRIFLE', 'Marksman Rifle', 'sniper' },
    { 'WEAPON_MARKSMANRIFLE_MK2', 'Marksman Rifle Mk II', 'sniper' }, { 'WEAPON_PRECISIONRIFLE', 'Precision Rifle', 'sniper' },
    -- heavy
    { 'WEAPON_RPG', 'RPG', 'heavy' }, { 'WEAPON_GRENADELAUNCHER', 'Grenade Launcher', 'heavy' },
    { 'WEAPON_GRENADELAUNCHER_SMOKE', 'Smoke Launcher', 'heavy' }, { 'WEAPON_MINIGUN', 'Minigun', 'heavy' },
    { 'WEAPON_FIREWORK', 'Firework Launcher', 'heavy' }, { 'WEAPON_RAILGUN', 'Railgun', 'heavy' },
    { 'WEAPON_HOMINGLAUNCHER', 'Homing Launcher', 'heavy' }, { 'WEAPON_COMPACTLAUNCHER', 'Compact Launcher', 'heavy' },
    { 'WEAPON_RAYMINIGUN', 'Widowmaker', 'heavy' }, { 'WEAPON_EMPLAUNCHER', 'EMP Launcher', 'heavy' },
    { 'WEAPON_RAILGUNXM3', 'Railgun', 'heavy' },
    -- throwables
    { 'WEAPON_GRENADE', 'Grenade', 'throw' }, { 'WEAPON_BZGAS', 'BZ Gas', 'throw' }, { 'WEAPON_MOLOTOV', 'Molotov', 'throw' },
    { 'WEAPON_STICKYBOMB', 'Sticky Bomb', 'throw' }, { 'WEAPON_PROXMINE', 'Proximity Mine', 'throw' },
    { 'WEAPON_SNOWBALL', 'Snowball', 'throw' }, { 'WEAPON_PIPEBOMB', 'Pipe Bomb', 'throw' }, { 'WEAPON_BALL', 'Ball', 'throw' },
    { 'WEAPON_SMOKEGRENADE', 'Tear Gas', 'throw' }, { 'WEAPON_FLARE', 'Flare', 'throw' }, { 'WEAPON_ACIDPACKAGE', 'Acid Package', 'throw' },
    -- melee
    { 'WEAPON_KNIFE', 'Knife', 'melee' }, { 'WEAPON_NIGHTSTICK', 'Nightstick', 'melee' }, { 'WEAPON_HAMMER', 'Hammer', 'melee' },
    { 'WEAPON_BAT', 'Baseball Bat', 'melee' }, { 'WEAPON_GOLFCLUB', 'Golf Club', 'melee' }, { 'WEAPON_CROWBAR', 'Crowbar', 'melee' },
    { 'WEAPON_BOTTLE', 'Broken Bottle', 'melee' }, { 'WEAPON_DAGGER', 'Antique Dagger', 'melee' }, { 'WEAPON_HATCHET', 'Hatchet', 'melee' },
    { 'WEAPON_KNUCKLE', 'Knuckle Duster', 'melee' }, { 'WEAPON_MACHETE', 'Machete', 'melee' }, { 'WEAPON_FLASHLIGHT', 'Flashlight', 'melee' },
    { 'WEAPON_SWITCHBLADE', 'Switchblade', 'melee' }, { 'WEAPON_POOLCUE', 'Pool Cue', 'melee' }, { 'WEAPON_WRENCH', 'Pipe Wrench', 'melee' },
    { 'WEAPON_BATTLEAXE', 'Battle Axe', 'melee' }, { 'WEAPON_STONE_HATCHET', 'Stone Hatchet', 'melee' }, { 'WEAPON_CANDYCANE', 'Candy Cane', 'melee' },
    -- misc
    { 'WEAPON_PETROLCAN', 'Jerry Can', 'misc' }, { 'WEAPON_HAZARDCAN', 'Hazardous Jerry Can', 'misc' },
    { 'WEAPON_FIREEXTINGUISHER', 'Fire Extinguisher', 'misc' },
}

NZRL.Weapons = {}       -- [NAME] = { name, label, class }
NZRL.WeaponByHash = {}  -- [hash] = entry

local function add(row)
    local name = tostring(row[1]):upper()
    local entry = { name = name, label = row[2] or name, class = row[3] or 'pistol' }
    NZRL.Weapons[name] = entry
    NZRL.WeaponByHash[joaat(name)] = entry
end

for i = 1, #list do add(list[i]) end
for _, row in ipairs(Config.CustomWeapons or {}) do add(row) end

-- Activity codes the server accepts from clients (anything else is dropped).
NZRL.Activities = {
    idle = true, walk = true, run = true, sprint = true, sneak = true, chill = true, afk = true,
    swim = true, dive = true, climb = true, fall = true, parachute = true, skydive = true, ragdoll = true,
    down = true, cuffed = true, aim = true, reload = true, melee = true, cover = true,
    phone = true, eat = true, drink = true, smoke = true,
    car = true, emerg = true, truck = true, moto = true, cycle = true, boat = true, heli = true, plane = true, train = true,
}

-- Which Config.Activities switch each code belongs to.
NZRL.ActivityGroup = {
    idle = 'movement', walk = 'movement', run = 'movement', sprint = 'movement', sneak = 'movement', chill = 'movement', afk = 'movement',
    swim = 'movement', dive = 'movement', climb = 'movement', fall = 'movement', parachute = 'movement', skydive = 'movement', ragdoll = 'movement',
    down = 'status', cuffed = 'status',
    aim = 'combat', reload = 'combat', melee = 'combat', cover = 'combat',
    phone = 'needs', eat = 'needs', drink = 'needs', smoke = 'needs',
    car = 'vehicles', emerg = 'vehicles', truck = 'vehicles', moto = 'vehicles', cycle = 'vehicles',
    boat = 'vehicles', heli = 'vehicles', plane = 'vehicles', train = 'vehicles',
}
