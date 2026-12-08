# nayzeee-multicharacter 2.0

A cinematic, AAA-style lobby for your characters, in the spirit of Call of Duty's operator lobby. It runs on
**ESX Legacy, QBCore and Qbox** with `ox_lib` and `oxmysql`.

Features:
- **21 themed 3D lobbies**: 9 year-round (supercar at dusk, penthouse rooftop, neon studio, Vinewood boutique, Del Perro sunset, private jet, tactical helipad, street-tuner garage, in-flight skydive) plus **12 holiday lobbies, one per month**, that switch on automatically in season (fireworks, real snow, Halloween fog, falling petals / leaves / confetti)
- **Lighting moods**: Golden Hour, Midnight Neon, Clean Studio and Moody Dusk, lit by a 3-point studio light rig
- **Camera**: a cinematic camera with idle sway and drift, plus Squad, Duo, Outfit and Face views
- **Poses**: solo poses with handheld props, and paired couple animations
- **Showcase weapon**: picked from the character's real inventory, or a whitelist you set
- **Companion pets**
- **Squads and couples**: persistent links that both players accept. Linked characters show up in each other's lobby, even when the other player is offline.
- **Departures**: a theme-specific cutscene into the world (drive off, board the jet, lift off in the heli, walk out)
- **Title screen**: "Press ENTER to continue" once loading finishes
- **Wake up at home**: spawn in your own house (11 housing scripts supported) with a first-person wake-up: eyes blink open, you get out of bed (beds found by prop)
- **Interface**: spawn selector, procedural ambient sound and UI sounds with a mute toggle
- **Performance**: 0.00 resmon while playing
- **Deploy together**: invite a linked squadmate who is in the lobby too, ready up and land side by side at the leader's spawn, or join a squadmate who is already in the city
- **Photo mode** (P): free camera, filters, depth of field, poses and moods, an in-game gallery, and Discord posting (needs `screenshot-basic`)
- **Outfit picker**: wear any saved outfit (illenium / fivem-appearance, qb-clothing, esx_property) on deploy
- **Your own car in the lobby**: the character's owned car, with its real mods, stands on the scene's showcase spot
- **Character card** (I): identity, finances, playtime and last-seen location
- **Birthdays**: a banner, confetti and a cheer on the character's birthday
- **Job and favourite spawns**: job spawns first, and a starred favourite spawn per character
- **Restore deleted characters**: deletes are archived for a few days and staff can restore them from the admin panel
- **Languages**: English, Spanish, French, German and Brazilian Portuguese (`Config.Locale`)

## Install
1. Drop the `nayzeee-multicharacter` folder into your resources. **The folder name must stay exactly this.**
2. Remove or stop any other multicharacter (`qb-multicharacter`, `esx_multicharacter`, `qbx` built-in characters, …).
   - **ESX:** set `Config.Multichar = true` in es_extended.
   - **Qbox:** set `characters.useExternalCharacters = true` in `qbx_core/config/client.lua`.
3. Make sure `oxmysql` and `ox_lib` start before this resource:
   ```
   ensure oxmysql
   ensure ox_lib
   ensure nayzeee-multicharacter
   ```
4. Tables are created automatically on first start (`sql/install.sql` is there if you prefer running it yourself).
5. For a seamless loading screen → title transition, add this to **your loading screen's** fxmanifest, so it stays up until
   the lobby is ready (a black cover hides the hand-off either way, but this removes the wait on black):
   ```lua
   loadscreen_manual_shutdown 'yes'
   ```

The UI is prebuilt in `web/dist`. You only need Node if you want to change the interface:
```
cd web && npm install && npm run build
```

## Configure
| File | What's in it |
|---|---|
| `config/config.lua` | Branding/accent, language, title screen, slots, archive, registration, character card, outfits, lobby car, photo mode, deploy together, birthdays, camera, lighting rig, audio, squads, spawn, relog |
| `config/holidays.lua` | The 12 holiday lobbies (January → December) |
| `config/housing.lua` | Housing integrations (qb-houses, qs, ps, qbx, qb-apartments, vms, rtx, bcs, ak47, nolag) and the wake-up at home (bed props) |
| `config/themes.lua` | The 9 year-round lobby scenes. Everything is placed **relative to the main character**, so you can move a whole scene by changing `main`. |
| `config/moods.lua` | Lighting / mood presets |
| `config/poses.lua` | Solo poses + props, `Config.CoupleAnimations` (with an empty template for your own paired anims) |
| `config/weapons.lua` | Showcase weapon modes (`inventory` / `whitelist` / `both`), per-class hold animations |
| `config/pets.lua` | Pets, access mode, idle animations |
| `config/spawns.lua` | Spawn selector points |
| `config/server.lua` | Webhooks, Tebex, admin ace, delete tables, rate limits |

### Tuning a scene in game
Every server's map mods differ, so walk each theme once:
- `/mc_lobby <themeId>` (admin) previews a theme.
- `/mc_coords` copies your position and camera, both absolute and relative to the theme's main mark, ready to paste into `themes.lua`.
- Peds are snapped to the floor automatically. If feet float or clip, nudge `Config.Scene.footHeight`.

### Departure cutscenes
Each theme has a `departure` timeline: camera points plus timed steps such as `enterVehicle`, `drive`, `fly`,
`taxi`, `walkTo`, `anim`, `ptfx` and `sound`. See `docs/CONTRACT.md` §8 for every step.

Helicopters and jets spawn crew in the front seats. Characters also enter by exact seat index with
`CPED_CONFIG_FLAG_PreventAutoShuffleToDriversSeat`, so they always sit in the cabin.

### Photo mode → Discord
Taking photos needs [screenshot-basic](https://github.com/citizenfx/screenshot-basic). To let players post them,
add a webhook to your server.cfg (it is never sent to clients):
```
set nzm_photo_webhook "https://discord.com/api/webhooks/..."
```

### Languages
Set `Config.Locale` to `en`, `es`, `fr`, `de` or `pt-BR`. The UI and the server messages switch together.
To change a single UI string, add it to the `ui = {}` table in `locales/<code>.lua` (keys are in
`web/src/i18n/en.ts`). There is no rebuild needed. The admin panel and commands stay in English.

## Commands
| Command | Who | |
|---|---|---|
| `/relog` | everyone | Back to the lobby (cooldown) |
| `/mc_admin` | admin | Admin panel: players, characters (with the deleted-character archive), slots, codes, beds, seasons, tools |
| `/mc_lobby <theme>` | admin | Preview a lobby theme |
| `/mc_coords` | admin | Copy position + camera |
| `/mc_bed` | admin | Lie on a bed: copies a tuned wake-up bed entry |
| `/mc_addslots <id> <n>`, `/mc_setslots <id> <n>`, `/mc_slotsinfo <id>` | admin | Slot management |
| `/mc_delchar <charid>`, `/mc_disable <charid>`, `/mc_enable <charid>`, `/mc_forcerelog <id>` | admin | Character management |

## Upgrading from 1.x
The new tables use the `multichar_` prefix. To keep poses, favourites and backstories from 1.x, run the
optional `INSERT … SELECT` at the bottom of `sql/install.sql`.

## Housing
Owned homes show up in the spawn selector as **Wake up at home**. Built in: qb-houses, qs-housing, ps-housing,
qbx_properties, qb-apartments, vms_housing, rtx_housing, bcs_housing, ak47_housing / ak47_qb_housing,
nolag_properties. Anything else: `Housing.Custom` in `bridge/server/housing.lua`.

**Turn off your housing script's own "teleport to last property on join"** so the selector is in charge:
vms `Config.TeleportToLastPropertyOnJoin = false`, rtx `Config.LastPropertyTeleport = false`,
bcs `Config.EnableLastProperty = false`.
