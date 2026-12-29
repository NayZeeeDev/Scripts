-- What the salons sell, how it is graded and what it pays. The page receives the
-- lists below when it loads, in this order, so names, colours and prices only
-- ever need changing here. Keep the number of entries in each list the same.

local function rgb(hex) return { tonumber(hex:sub(1, 2), 16), tonumber(hex:sub(3, 4), 16), tonumber(hex:sub(5, 6), 16) } end

--[[ SHIFT ------------------------------------------------------------------- ]]
Config.Shift = {
    maxClients = 4,                 -- never more than the number of waiting seats
    spawnEvery = { 45, 90 },        -- seconds between walk-ins, before rating and cleanliness
    patienceWaiting = 0.45,         -- points of 100 lost per second in the waiting area
    patienceService = 0.10,         -- and during a service
    walkOutRating = 1.0,            -- stars recorded when someone gives up waiting
    femaleChance = 0.85,
    weights = { nails = 34, cut = 34, dye = 32 },   -- what walk-ins ask for
}
Config.Moods = {                    -- first entry whose min is reached, in the page's order
    { id = 'Excited', min = 80 },
    { id = 'Happy',   min = 60 },
    { id = 'Normal',  min = 40 },
    { id = 'Annoyed', min = 20 },
    { id = 'Angry',   min = 0 },
}
Config.Mess = { perPile = 2.5, maxPiles = 40, cleanGap = 350 }  -- % per pile of hair, ms between piles

--[[ MONEY AND GRADES -------------------------------------------------------- ]]
Config.Pay = {
    minShare = 0.60,                -- score 0 pays 60% of the price, score 100 pays 100%
    tipFrom = 70,                   -- lowest score that earns a tip
    tipMax = 0.35,                  -- of the price at score 100 with full patience
    levelTip = 0.03,                -- extra tip per skill level above 1
    customerTips = { 25, 50, 100 }, -- buttons a real player gets afterwards
}
Config.Grades = { { 'A', 90 }, { 'B', 80 }, { 'C', 70 }, { 'D', 60 }, { 'F', 0 } }

--[[ STAFF ------------------------------------------------------------------- ]]
Config.Staff = {
    minPercent = 10, maxPercent = 90,
    noteLength = 420,
    maxLevel = 10, xpBase = 100,    -- level n needs xpBase * (n-1)^2
    xpPerService = 40,              -- at score 100
    levelSpeed = 0.04,              -- tool speed per level above 1
    portraitMaxBytes = 120000,
}

--[[ STOCK: 13 dyes + 12 polishes, 5 uses each ------------------------------- ]]
Config.Uses = 5
Config.Stock = {
    dyePrice = 45, polishPrice = 25,
    emergencyMultiplier = 2.0,      -- one bottle mid-service, straight onto the shelf
    startRack = 1,                  -- spare bottles of each in a new salon's stock room
    maxOrder = 60,                  -- bottles per delivery
    lowAt = 1,                      -- warn staff at this many uses left when there is no spare
    truck = 'benson', courier = 's_m_m_postal_01', plate = 'VANITY',
    truckSign = true,               -- draws Vanity Salon Supply on the sides of the box
    travelTimeout = 120,            -- the crate is on the kerb after this long, whatever the truck did
}

-- Each colour is both a bottle on the shelf and a finished look on the menu.
-- `price` is the finished service.
Config.Dyes = {
    { id = 'black',     name = 'Black',     rgb = rgb '171418', price = 340 },
    { id = 'ash',       name = 'Ash',       rgb = rgb 'aaa395', price = 420 },
    { id = 'copper',    name = 'Copper',    rgb = rgb 'c96533', price = 420 },
    { id = 'gold',      name = 'Gold',      rgb = rgb 'e5af47', price = 430 },
    { id = 'lightener', name = 'Lightener', rgb = rgb 'f7eada', price = 460 },
    { id = 'chestnut',  name = 'Chestnut',  rgb = rgb '824631', price = 370 },
    { id = 'honey',     name = 'Honey',     rgb = rgb 'c58b44', price = 400 },
    { id = 'espresso',  name = 'Espresso',  rgb = rgb '482920', price = 350 },
    { id = 'cherry',    name = 'Cherry',    rgb = rgb 'ab2035', price = 420 },
    { id = 'rose',      name = 'Rose',      rgb = rgb 'de7599', price = 460 },
    { id = 'violet',    name = 'Violet',    rgb = rgb '8e5bb8', price = 450 },
    { id = 'indigo',    name = 'Indigo',    rgb = rgb '43438a', price = 440 },
    { id = 'teal',      name = 'Teal',      rgb = rgb '258d86', price = 450 },
}
Config.Polishes = {
    { id = 'classic_red', name = 'Classic Red', rgb = rgb 'be1028' },
    { id = 'burgundy',    name = 'Burgundy',    rgb = rgb '701a33' },
    { id = 'blush',       name = 'Blush',       rgb = rgb 'efb9bc' },
    { id = 'rose',        name = 'Rose',        rgb = rgb 'd25a80' },
    { id = 'nude',        name = 'Nude',        rgb = rgb 'ca926f' },
    { id = 'coral',       name = 'Coral',       rgb = rgb 'ff795d' },
    { id = 'pearl',       name = 'Pearl',       rgb = rgb 'fffaf0' },
    { id = 'midnight',    name = 'Midnight',    rgb = rgb '18151b' },
    { id = 'lavender',    name = 'Lavender',    rgb = rgb 'b194df' },
    { id = 'ocean',       name = 'Ocean',       rgb = rgb '4980ba' },
    { id = 'plum',        name = 'Plum',        rgb = rgb '6b4079' },
    { id = 'mint',        name = 'Mint',        rgb = rgb '86ccaf' },
}

--[[ HAIR COLOUR --------------------------------------------------------------
    How a mix develops on real hair:
      * pigment only darkens, so hair must be lighter than the shade you want.
        Every measure of Lightener lifts it a third of the way to pale blonde.
      * it takes two measures of pigment to cover completely.
    So dark hair going copper needs three Lightener and two Copper, while fair
    hair needs one Lightener or none. The strand test shows the real result.
--------------------------------------------------------------------------- ]]
Config.Dye = {
    maxMeasures = 6, lift = 1 / 3, cover = 2,
    matched = 95,                   -- strand test score that counts as a match
    colourWeight = 0.8,             -- of the grade; the rest is how much hair was covered
    forgiving = 2.0, pointsPerDelta = 2.2,
    washCells = 12,
}

--[[ HAIRCUTS ----------------------------------------------------------------
    Lengths are centimetres down from ear level: { left, middle, right }. f / m are
    the hair drawables on female and male freemode peds once the cut is finished.
    They use base-game hair; point them at your own hair pack for a closer match.
    `size` is the Look Book filter: 0 short, 1 medium, 2 long.
--------------------------------------------------------------------------- ]]
Config.Cuts = {
    { id = 'short_bob',  name = 'Short Bob',             size = 0, price = 220, len = { 12, 12, 12 }, f = 7,  m = 11 },
    { id = 'daphne',     name = 'Daphne',                size = 0, price = 240, len = { 8, 16, 8 },   f = 15, m = 12 },
    { id = 'medium',     name = 'Medium Length',         size = 1, price = 230, len = { 28, 30, 28 }, f = 10, m = 8 },
    { id = 'alana',      name = 'Alana',                 size = 1, price = 245, len = { 34, 34, 34 }, f = 11, m = 14 },
    { id = 'metsi',      name = 'Metsi',                 size = 2, price = 260, len = { 46, 50, 46 }, f = 4,  m = 7 },
    { id = 'fluffy',     name = 'Short Fluffy Ponytail', size = 0, price = 250, len = { 10, 22, 10 }, f = 14, m = 15 },
    { id = 'sienna',     name = 'Sienna',                size = 2, price = 265, len = { 42, 48, 52 }, f = 2,  m = 9 },
}
Config.Hair = {
    startLength = { 58, 66 },       -- walk-ins arrive with uncut hair in this range
    minLength = 4,
    tolerance = 1.0,                -- cm off the target that still scores 100
    pointsPerCm = 3,                -- lost per cm left too long
    tooShort = 50,                  -- best score a section can get once it is cut too short: an F
    base = { f = 12, m = 2 },       -- short hair worn under the drawn sections while cutting
    metresPerCm = 0.0062,           -- 60 cm of hair reaches the shoulder blades
    natural = { { 38, 28, 24 }, { 74, 50, 36 }, { 112, 74, 48 }, { 156, 104, 62 }, { 150, 72, 38 }, { 196, 158, 104 } },
}

--[[ NAILS --------------------------------------------------------------------- ]]
Config.Shapes = {                   -- angle is what the file is held at for each shape
    { id = 'square',   name = 'Square',   angle = 0,  price = 210 },
    { id = 'round',    name = 'Round',    angle = 18, price = 215 },
    { id = 'almond',   name = 'Almond',   angle = 36, price = 230 },
    { id = 'coffin',   name = 'Coffin',   angle = 54, price = 240 },
    { id = 'stiletto', name = 'Stiletto', angle = 72, price = 250 },
}
Config.Nails = {
    lengths = { 12, 17, 22 },       -- mm from the cuticle for Short, Medium and Long
    tip = { 26, 30 },               -- mm of a fresh, uncut tip
    minLength = 8,
    lengthTolerance = 1.0, pointsPerMm = 14,
    angleTolerance = 4.0, pointsPerDegree = 4,
    wrongShade = 0.6,               -- multiplies the final score
    holdPrep = 0.8, holdGlue = 0.6, holdPaint = 1.0, holdFile = 1.0, cure = 5.0,  -- seconds
    -- Where each nail sits on its fingertip bone, thumb to little finger: millimetres
    -- along the finger, millimetres out of its back, millimetres across, degrees of
    -- tilt. /nailfit adjusts this in game for everyone, and its values win over these.
    fit = {
        f = { { 15.8, 7.3, 0, 8 }, { 12.5, 5.9, 0, 8 }, { 13.4, 6.2, 0, 8 }, { 13.4, 5.9, 0, 8 }, { 11.5, 5.1, 0, 8 } },
        m = { { 15.8, 8.2, 0, 8 }, { 12.5, 6.8, 0, 8 }, { 13.4, 7.1, 0, 8 }, { 13.4, 6.8, 0, 8 }, { 11.5, 5.8, 0, 8 } },
    },
    drawDistance = 7.0, maxDrawn = 6,   -- metres, and how many people's nails are shown at once
}

--[[ NAIL ART STUDIO ------------------------------------------------------------ ]]
Config.Designs = {
    { id = 'french',       name = 'French Tip' },
    { id = 'glitter',      name = 'Gold Glitter' },
    { id = 'hearts',       name = 'Love Hearts' },
    { id = 'starry',       name = 'Starry' },
    { id = 'daisies',      name = 'Daisies' },
    { id = 'butterfly',    name = 'Butterfly' },
    { id = 'cherries',     name = 'Cherries' },
    { id = 'smiley',       name = 'Smiley' },
    { id = 'polka',        name = 'Polka Dots' },
    { id = 'leopard',      name = 'Leopard' },
    { id = 'checkerboard', name = 'Checkerboard' },
    { id = 'swirl',        name = 'Swirl' },
}
-- "Design your own" on the Nail Art Studio machine. Players draw each nail, and
-- everyone nearby sees the result.
Config.Custom = {
    enabled = true,
    price = 400,
    -- Sites that pictures may be linked from. Everyone nearby will see what a player
    -- links, so use {} to allow only drawing, stickers and patterns. A site also has
    -- to let other pages read its pictures, or the link will not open.
    pictureHosts = { 'i.imgur.com', 'cdn.discordapp.com', 'media.discordapp.net', 'r2.fivemanage.com' },
    maxKB = 420,      -- largest finished design a player can send
    shown = 4,        -- people whose custom nails are shown at once, 4 at most. Others show their polish
}
Config.Kiosk = { plain = 150, design = 250, ownerShare = 0.5, length = 17, secondsPerNail = 0.8 }

-- Shortest believable time per stage, in seconds. Faster submissions are refused.
Config.MinTime = {
    nails = { 4, 6, 4, 4, 1, 5, 5, 1 },
    cut = 4, wash = 3, whisk = 1, paint = 4,
}
