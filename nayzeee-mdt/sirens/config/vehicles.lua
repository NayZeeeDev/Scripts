local _ENV = Sirens if not ON then return end      -- own space, see sirens/shared/env.lua
-- What each model has. Easier in game: sit in the car and type /sirensetup. Setups made there win over this file.
--
--   tones    siren tones in button order, the first one starts        horn / manual / aux   single tones
--   fast     tone for intersection mode
--   stages   extras per light stage: on = {..}, off = {..}. Leave a stage out and it only switches the normal lights
--   advisor  extras for left, right, center. Leave it out for the drawn arrow board, or advisor = false for none
--   takedown / alleyL / alleyR   extras that go with the floodlights (optional)
Config.Vehicles = {
    default  = { horn = 'horn', manual = 'yelp', aux = 'priority', fast = 'yelp', tones = { 'wail', 'yelp', 'priority' } },

    ambulance = { horn = 'horn', manual = 'yelp', aux = 'power', fast = 'yelp', tones = { 'wail', 'yelp', 'priority', 'power' } },
    lguard    = { horn = 'horn', manual = 'yelp', aux = 'power', fast = 'yelp', tones = { 'wail', 'yelp', 'priority', 'power' } },
    firetruk  = { horn = 'firehorn', manual = 'fireyelp', aux = 'power', fast = 'fireyelp', tones = { 'firewail', 'fireyelp', 'power' } }

    -- mycustomcar = {
    --     horn = 'horn', manual = 'yelp', aux = 'power', fast = 'yelp', tones = { 'wail', 'yelp', 'priority', 'wail2' },
    --     stages  = { [1] = { on = { 1 }, off = { 2, 3 } }, [2] = { on = { 1, 2 }, off = { 3 } }, [3] = { on = { 1, 2, 3 } } },
    --     advisor = { left = { 7 }, right = { 8 }, center = { 9 } },
    --     takedown = { 11 }
    -- }
}
