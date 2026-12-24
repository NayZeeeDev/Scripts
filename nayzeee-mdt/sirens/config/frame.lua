local _ENV = Sirens if not ON then return end      -- own space, see sirens/shared/env.lua
-- The control panel on screen. Every part has a place on a 100 x 100 grid: x, y, w, h. A part set to false is not shown.
-- Type /sirenframe in a car to see the grid.
Config.Frame = {
    style = 'real',                 -- 'real' = hardware panel with the sliding switch, 'flat' = NAYZEEE style with a button per tone

    -- Another picture: put it in web/img, set image and ratio (width / height), then move the parts onto it.
    -- Draw it with every light off, an empty screen and no lever. Lights, text and lever are added on top and move.
    real = {
        image = 'sentry.webp',
        ratio = 2.747,
        width = 560,                      -- on a 1080p screen
        led   = '#ff2015',                -- colour of the lights
        night = 'sentry-night.webp',      -- icons only, same size as the image, fades in when the headlights are on. false = none
        lever = { image = 'lever.webp', width = 28.5, step = 23.83 },     -- width and distance between two stops, in % of the switch
        drawn = false,                    -- true = the picture has no buttons, draw them
        parts = {
            screen   = { x = 32.90, y = 11.80, w = 60.10, h = 13.70 },
            switch   = { x = 5.92,  y = 52.73, w = 21.85, h = 29.45 },
            leds     = { { x = 13.12, y = 41.94 }, { x = 19.04, y = 41.94 }, { x = 24.86, y = 41.94 } },      -- stage 1, 2, 3
            siren    = { x = 31.65, y = 39.13, w = 14.80, h = 20.90, led = { x = 38.80, y = 34.78 } },
            horn     = { x = 47.78, y = 39.13, w = 14.55, h = 20.90, led = { x = 54.67, y = 34.78 } },
            manual   = { x = 63.60, y = 39.13, w = 14.75, h = 20.90, led = { x = 70.70, y = 34.78 } },
            aux      = { x = 79.48, y = 39.13, w = 14.70, h = 20.90, led = { x = 86.78, y = 34.78 } },
            takedown = { x = 31.65, y = 69.57, w = 14.80, h = 21.18, led = { x = 39.00, y = 65.22 } },
            advisorL = { x = 47.78, y = 69.57, w = 14.55, h = 21.18, led = { x = 54.82, y = 65.22 } },
            advisorR = { x = 63.60, y = 69.57, w = 14.75, h = 21.18, led = { x = 70.90, y = 65.22 } },
            lock     = { x = 79.48, y = 69.57, w = 14.70, h = 21.18, led = { x = 86.88, y = 65.22 } }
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
