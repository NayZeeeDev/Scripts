# Siren controller

Part of nayzeee-mdt, it starts with it. Turn it off with `Config.Sirens = false` in `config/config.lua`. Its own settings are in `sirens/config`.

Remove `lvc` or `lux_vehcontrol` from your server, they use the same keys and sounds. OneSync has to be on.

For the in-game vehicle editor: `add_ace group.admin nayzeee.sirens allow`

## Keys

| Key | What it does |
| --- | --- |
| Q | Lights on and off |
| J | Next light stage (1, 2, 3) |
| Left ALT | Siren on and off |
| R | Siren on: next tone. Siren off: plays while held |
| E | Air horn. A short tap switches the tone for 5 seconds |
| E + R | Fast tone while held |
| 1 to 9 | Pick a tone while the lights are on |
| Arrow up | Second siren |
| Arrow left, right, down | Traffic advisor |
| K | Takedown lights |
| - and = | Turn signals |
| Hold Backspace | Hazards |
| O | Mouse on the panel: click buttons, move, resize, settings. The plate reader can be moved the same way |

No default key, set them in GTA settings > Key Bindings > FiveM (all start with "Siren"): alley lights, searchlight, scene mode, rumbler, loudspeaker, controller lock.

While you use a controller, GTA's own functions on these keys are off, including the radio wheel on Q.

## Commands

- `/sirensetup` tones, light stages, extras and advisor of the car you sit in. Saved for that model in `sirens/data/vehicles.json`.
- `/sirenreset` puts your panel and settings back to the defaults.
- `/sirenframe` shows the grid used by `sirens/config/frame.lua`.

## The panel

`sirens/config/frame.lua` has two styles: `real` (hardware panel with the sliding switch) and `flat` (a button for every tone).

To use another picture, put it in `web/sirens/img` and set `image` and `ratio` under `real`. Draw it with every light off, an empty screen and no lever, those are added on top. Each part is one line with x, y, width and height, and `led` is where its light sits. The lever is its own picture.

## Siren packs

A pack that replaces the GTA sirens works right away. For a pack with its own sound names, add them to `sirens/config/tones.lua`.

## For developers

```lua
-- server
exports['nayzeee-mdt']:GetSirenState(netId)                         -- { l = stage, s = tone, ... } or nil
exports['nayzeee-mdt']:SetSirenState(netId, { l = 3, s = 'wail' })    -- only the given fields change
AddEventHandler('nayzeee-mdt:sirenChanged', function(netId, state, playerId) end)
-- client
exports['nayzeee-mdt']:RunSiren('siren')        -- any action: lights, stage, siren, tone, aux, advisor, takedown, scene ...
exports['nayzeee-mdt']:GetSirenState()
```
