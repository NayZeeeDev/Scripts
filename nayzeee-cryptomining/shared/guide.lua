--[[
    nayzeee-cryptomining - the first steps, in the order a new owner does them. The server works out which one is
    next, the room shows it, the laptop shows the whole list.
    app = page of the laptop the step happens on, target = what glows in the room
]]

Guide = {}

Guide.Steps = {
    { id = 'power', title = 'Turn on the power',   text = 'Go to the glowing power panel on the back wall. Push the big lever up.', target = 'panel' },
    { id = 'order', title = 'Buy your first rig',  text = 'Use the laptop. Open Hardware Store and buy the Starter Rig. It has every part you need.', target = 'laptop', app = 'market' },
    { id = 'wait',  title = 'Wait for the delivery', text = 'Your parts are on the way. The laptop shows how long it takes.', target = 'laptop', app = 'market' },
    { id = 'place', title = 'Put the rack down',   text = 'On the laptop, open Storage and press Place next to the rack. Aim at the floor and click.', target = 'laptop', app = 'storage' },
    { id = 'build', title = 'Put the rig together', text = 'Go to the glowing rack and choose Open bench. The screen shows each part. Follow the keys.', target = 'rack' },
    { id = 'start', title = 'Start the rig',       text = 'On the laptop, open Rig Control. Press First boot, then Start.', target = 'laptop', app = 'rigs' },
    { id = 'sell',  title = 'Sell your coins',     text = 'The rig now earns coins by itself. Wait a little, then open Wallet & Exchange and press Sell.', target = 'laptop', app = 'wallet' },
}
Guide.Index = {}
for i, s in ipairs(Guide.Steps) do Guide.Index[s.id] = i end
