# nayzeee-sirens 1.0.0

Siren, light stage and traffic advisor controller. Works on every server; ESX, QBCore and Qbox are only used for the optional job check.

## Install

1. Put the folder in `resources`, named exactly `nayzeee-sirens`.
2. `ensure nayzeee-sirens` in `server.cfg`. Remove `lvc` or `lux_vehcontrol` and RageUI if nothing else uses it.
3. For the in-game vehicle editor: `add_ace group.admin nayzeee.sirens allow`

OneSync has to be on. No other dependencies.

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
| O | Mouse on the panel: click buttons, move, resize, settings |

No default key, set them in GTA settings > Key Bindings > FiveM (all start with "Siren"): alley lights, searchlight, scene mode, rumbler, loudspeaker, controller lock.

While you use a controller, GTA's own functions on these keys are off, including the radio wheel on Q.

## Commands

- `/sirensetup` tones, light stages, extras and advisor of the car you sit in. Saved for that model in `data/vehicles.json`.
- `/sirenreset` puts your panel and settings back to the defaults.
- `/sirenframe` shows the grid used by `config/frame.lua`.

## The panel

`config/frame.lua` has two styles: `real` (hardware panel with the sliding switch) and `flat` (a button for every tone).

To use your own picture, put it in `web/img` and set `image` and `ratio` under `real`. Draw it with every light off and without the lever: lights, lever and button presses are added on top. If your picture already has the buttons drawn on it, set `glow = true`. Each part is one line with x, y, width and height.

## Siren packs

A pack that replaces the GTA sirens works right away. For a pack with its own sound names, add them to `config/tones.lua`.

## For developers

```lua
-- server
exports['nayzeee-sirens']:GetState(netId)                           -- { l = stage, s = tone, ... } or nil
exports['nayzeee-sirens']:SetState(netId, { l = 3, s = 'wail' })    -- only the given fields change
AddEventHandler('nayzeee-sirens:changed', function(netId, state, playerId) end)
-- client
exports['nayzeee-sirens']:Run('siren')        -- any action: lights, stage, siren, tone, aux, advisor, takedown, scene ...
exports['nayzeee-sirens']:GetState()
```
