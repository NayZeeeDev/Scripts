-- The control panel on screen. Every part has a place on a 100 x 100 grid: x, y, w, h.
--
-- Using your own picture as the frame:
--   1. put it in web/img, for example web/img/frame.png (transparent background, about 1400 pixels wide)
--   2. image = 'frame.png' and ratio = width / height of the picture
--   3. move the parts below onto the buttons of your picture. `glow = true` hides the drawn buttons and only lights them up
-- Type /sirenframe in a car to see the grid while you place them. A part set to false is not shown.
Config.Frame = {
    image = false,
    ratio = 3.1,
    width = 560,                    -- on a 1080p screen
    glow  = false,
    parts = {
        display  = { x = 3.0,  y = 9,  w = 30.0, h = 48 },
        stage    = { x = 3.0,  y = 65, w = 30.0, h = 26 },
        tones    = { x = 35.5, y = 9,  w = 38.5, h = 48 },
        siren    = { x = 35.5, y = 65, w = 9.0,  h = 26 },
        aux      = { x = 45.3, y = 65, w = 9.0,  h = 26 },
        manual   = { x = 55.1, y = 65, w = 9.0,  h = 26 },
        horn     = { x = 64.9, y = 65, w = 9.0,  h = 26 },
        takedown = { x = 76.5, y = 9,  w = 6.6,  h = 22 },
        alleyL   = { x = 83.7, y = 9,  w = 6.6,  h = 22 },
        alleyR   = { x = 90.9, y = 9,  w = 6.6,  h = 22 },
        spotlight = { x = 76.5, y = 35, w = 6.6, h = 22 },
        rumbler  = { x = 83.7, y = 35, w = 6.6,  h = 22 },
        lock     = { x = 90.9, y = 35, w = 6.6,  h = 22 },
        advisor  = { x = 76.5, y = 65, w = 21.0, h = 26 }
    }
}
