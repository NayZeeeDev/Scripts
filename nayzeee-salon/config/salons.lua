--[[ SALONS -------------------------------------------------------------------
    One entry per salon. Each has its own owner, staff, stock, shift, door sign,
    rating and money. The key is saved in the database, so do not rename it later.

    label   : name of the map blip
    blip    : { sprite, colour, scale }, or false for none
    mlo     : only for the interior that ships with this resource. x, y, z is the
              middle of its shop door at floor level, w the heading of its Y axis.
              The shopfront is cut into the map there, so these stay put.
    layout  : world position and heading of every station. Leave it out for any
              other interior: stand inside it, run /salonsetup <key> and place
              everything in game. The salon opens once all of it is placed.

    Anything saved with /salonsetup replaces `layout`; /salonreset <key> goes back.
--------------------------------------------------------------------------- ]]
Config.Salons = {
    davis = {
        label = 'Vanity Salon',
        blip = { sprite = 71, colour = 8, scale = 0.8 },
        mlo = { x = 225.0167, y = -1539.9755, z = 28.2885, w = 127.98322631 },
    },

    -- A second salon, in an interior of your own:
    -- vinewood = { label = 'Vanity Salon', blip = { sprite = 71, colour = 8, scale = 0.8 } },
}

-- >>> written by art/compile.py
Config.Salons.davis.layout = {
    entrance = { x = 224.977, y = -1540.006, z = 28.288, w = 307.98 },
    door = { x = 223.501, y = -1538.685, z = 29.909, w = 307.98 },
    hall = {
        { x = 221.522, y = -1542.324, z = 28.288, w = 127.98 },
        { x = 217.633, y = -1544.980, z = 28.288, w = 127.98 },
        { x = 213.926, y = -1546.732, z = 28.288, w = 127.98 },
    },
    reception = { x = 224.484, y = -1546.037, z = 28.288, w = 217.98 },
    chairs = {
        { x = 216.492, y = -1542.382, z = 28.288, w = 37.98 },
        { x = 214.915, y = -1543.612, z = 28.288, w = 37.98 },
        { x = 213.339, y = -1544.843, z = 28.288, w = 37.98 },
    },
    basins = {
        { x = 210.251, y = -1549.094, z = 28.288, w = 307.98 },
        { x = 209.389, y = -1547.991, z = 28.288, w = 307.98 },
    },
    desks = {
        { x = 219.801, y = -1546.084, z = 28.288, w = 127.98 },
        { x = 216.960, y = -1548.303, z = 28.288, w = 127.98 },
    },
    colourShelf = { x = 213.570, y = -1548.405, z = 28.288, w = 307.98 },
    polishWall = { x = 219.023, y = -1547.979, z = 28.288, w = 37.98 },
    kiosk = { x = 221.649, y = -1545.574, z = 28.288, w = 37.98 },
    rack = { x = 205.970, y = -1545.967, z = 28.288, w = 307.98 },
    bin = { x = 205.209, y = -1544.911, z = 28.288, w = 307.98 },
    dock = { x = 206.603, y = -1547.249, z = 28.288, w = 307.98 },
    waiting = {
        { x = 218.755, y = -1538.115, z = 28.288, w = 217.98 },
        { x = 219.354, y = -1537.647, z = 28.288, w = 217.98 },
        { x = 221.802, y = -1537.207, z = 28.288, w = 127.98 },
        { x = 222.270, y = -1537.806, z = 28.288, w = 127.98 },
    },
    dropBox = { x = 224.230, y = -1536.530, z = 28.328, w = 127.98 },
    clientSpawn = { x = 240.775, y = -1538.709, z = 28.288, w = 92.98 },
    clientExit = { x = 244.866, y = -1536.149, z = 28.238, w = 272.98 },
    truckSpawn = { x = 249.135, y = -1502.620, z = 28.139, w = 127.98 },
    truckStop = { x = 225.957, y = -1522.494, z = 28.159, w = 127.98 },
    truckExit = { x = 250.712, y = -1501.389, z = 28.139, w = 307.98 },
    -- where each bottle stands, in the order of Config.Dyes and Config.Polishes
    slots = {
        dye = {
            { x = 213.881, y = -1548.658, z = 29.709, w = 307.98 },
            { x = 213.801, y = -1548.555, z = 29.709, w = 307.98 },
            { x = 213.721, y = -1548.453, z = 29.709, w = 307.98 },
            { x = 213.641, y = -1548.350, z = 29.709, w = 307.98 },
            { x = 213.561, y = -1548.248, z = 29.709, w = 307.98 },
            { x = 213.481, y = -1548.145, z = 29.709, w = 307.98 },
            { x = 213.401, y = -1548.043, z = 29.709, w = 307.98 },
            { x = 213.841, y = -1548.606, z = 29.389, w = 307.98 },
            { x = 213.761, y = -1548.504, z = 29.389, w = 307.98 },
            { x = 213.681, y = -1548.401, z = 29.389, w = 307.98 },
            { x = 213.601, y = -1548.299, z = 29.389, w = 307.98 },
            { x = 213.521, y = -1548.196, z = 29.389, w = 307.98 },
            { x = 213.441, y = -1548.094, z = 29.389, w = 307.98 },
        },
        polish = {
            { x = 219.224, y = -1547.709, z = 29.709, w = 37.98 },
            { x = 219.121, y = -1547.789, z = 29.709, w = 37.98 },
            { x = 219.019, y = -1547.869, z = 29.709, w = 37.98 },
            { x = 218.916, y = -1547.949, z = 29.709, w = 37.98 },
            { x = 218.814, y = -1548.029, z = 29.709, w = 37.98 },
            { x = 218.712, y = -1548.109, z = 29.709, w = 37.98 },
            { x = 219.224, y = -1547.709, z = 29.389, w = 37.98 },
            { x = 219.121, y = -1547.789, z = 29.389, w = 37.98 },
            { x = 219.019, y = -1547.869, z = 29.389, w = 37.98 },
            { x = 218.916, y = -1547.949, z = 29.389, w = 37.98 },
            { x = 218.814, y = -1548.029, z = 29.389, w = 37.98 },
            { x = 218.712, y = -1548.109, z = 29.389, w = 37.98 },
        },
    },
    cameras = {
        colour = { pos = { x = 214.559, y = -1547.316, z = 29.838 }, look = { x = 213.570, y = -1548.405, z = 29.468 } },
        kiosk = { pos = { x = 221.590, y = -1544.605, z = 29.889 }, look = { x = 221.495, y = -1545.377, z = 29.288 } },
    },
    -- display pieces that are never used up
    decor = {
        { model = 'nz_salon_retail_00', at = { x = 226.000, y = -1545.996, z = 29.960, w = 37.98 } },
        { model = 'nz_salon_retail_01', at = { x = 225.669, y = -1546.254, z = 29.960, w = 37.98 } },
        { model = 'nz_salon_retail_02', at = { x = 225.338, y = -1546.512, z = 29.960, w = 37.98 } },
        { model = 'nz_salon_retail_03', at = { x = 226.000, y = -1545.996, z = 29.421, w = 37.98 } },
        { model = 'nz_salon_retail_04', at = { x = 225.669, y = -1546.254, z = 29.421, w = 37.98 } },
        { model = 'nz_salon_retail_05', at = { x = 225.338, y = -1546.512, z = 29.421, w = 37.98 } },
    },
}
-- Rooms of the interior, measured from the door
Config.Salons.davis.mlo.rooms = {
    { name = 'salon_wash', x0 = 0.65, y0 = 14.31, x1 = 4.65, y1 = 19 },
    { name = 'salon_stock', x0 = 4.65, y0 = 14.31, x1 = 9.4, y1 = 19 },
    { name = 'salon_suite', x0 = -4.2, y0 = 14.31, x1 = 0.65, y1 = 19 },
    { name = 'salon_floor', x0 = -5.58, y0 = 0, x1 = 5.87, y1 = 14.31 },
}
-- <<< end of generated layout
