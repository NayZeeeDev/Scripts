-- The control panel on screen. Every part has a place on a 100 x 100 grid: x, y, w, h. A part set to false is not shown.
-- Type /sirenframe in a car to see the grid.
Config.Frame = {
    style = 'real',                 -- 'real' = hardware panel with the sliding switch, 'flat' = NAYZEEE style with a button per tone

    -- Your own picture: put it in web/img, set image and ratio (width / height of the picture), then move the parts onto it.
    -- Draw it with every light off and without the lever, those are added on top and move.
    real = {
        image = 'sentry.webp',
        ratio = 2.703,
        width = 520,                -- on a 1080p screen
        led   = '#ff2b1f',          -- colour of the small lights
        glow  = false,              -- true = the picture already has buttons drawn on it, only light them up
        lever = false,              -- own picture for the lever, e.g. 'lever.png'. false = drawn
        parts = {
            screen   = { x = 31.6, y = 11.2, w = 62.3, h = 15.6 },
            stageLed = { x = 5.0,  y = 38.5, w = 22.0, h = 9.0 },      -- the three lights over the switch
            switch   = { x = 5.4,  y = 54.0, w = 21.2, h = 28.4 },
            siren    = { x = 31.2, y = 34.0, w = 14.6, h = 27.0 },     -- each button has its own light on top
            horn     = { x = 47.4, y = 34.0, w = 14.6, h = 27.0 },
            manual   = { x = 63.6, y = 34.0, w = 14.6, h = 27.0 },
            aux      = { x = 79.8, y = 34.0, w = 14.6, h = 27.0 },
            takedown = { x = 31.2, y = 64.0, w = 14.6, h = 27.0 },
            advisorL = { x = 47.4, y = 64.0, w = 14.6, h = 27.0 },
            advisorR = { x = 63.6, y = 64.0, w = 14.6, h = 27.0 },
            lock     = { x = 79.8, y = 64.0, w = 14.6, h = 27.0 }
            -- also possible: advisorC, alleyL, alleyR, spotlight, rumbler
        }
    },

    flat = {
        image = false, ratio = 3.1, width = 560, glow = false,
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
}
