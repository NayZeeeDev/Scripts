```
███╗   ██╗ █████╗ ██╗   ██╗███████╗███████╗███████╗███████╗
████╗  ██║██╔══██╗╚██╗ ██╔╝╚══███╔╝██╔════╝██╔════╝██╔════╝
██╔██╗ ██║███████║ ╚████╔╝   ███╔╝ █████╗  █████╗  █████╗
██║╚██╗██║██╔══██║  ╚██╔╝   ███╔╝  ██╔══╝  ██╔══╝  ██╔══╝
██║ ╚████║██║  ██║   ██║   ███████╗███████╗███████╗███████╗
╚═╝  ╚═══╝╚═╝  ╚═╝   ╚═╝   ╚══════╝╚══════╝╚══════╝╚══════╝
████████╗ █████╗ ████████╗████████╗ ██████╗  ██████╗
╚══██╔══╝██╔══██╗╚══██╔══╝╚══██╔══╝██╔═══██╗██╔═══██╗
   ██║   ███████║   ██║      ██║   ██║   ██║██║   ██║
   ██║   ██╔══██║   ██║      ██║   ██║   ██║██║   ██║
   ██║   ██║  ██║   ██║      ██║   ╚██████╔╝╚██████╔╝
   ╚═╝   ╚═╝  ╚═╝   ╚═╝      ╚═╝    ╚═════╝  ╚═════╝
```

# NAYZEEE Tattoo

**Version 1.0.0** · Support: [discord.gg/nayzeeedev](https://discord.gg/nayzeeedev)

A tattoo artist job for FiveM in first person. The customer sits in the chair and picks a
pose. The artist preps the skin, then either prints a thermal stencil or sketches freehand
with skin markers, and finally holds the mouse button down to tattoo with a buzzing machine
in hand. The design darkens on the customer's skin as the needle works, and every player
nearby sees and hears it.

- **QBCore · Qbox · ESX**, detected by itself. **ox_target or qb-target**, detected by itself.
- **One catalog** that holds both GTA's native overlays (every tattoo illenium-appearance
  knows, imported automatically) and clothing-pack tattoos (addon drawables).
- **Server-authoritative.** The server runs each session as a state machine: step order,
  items, distance, timing, payment and saving are all checked there.
- **Saved into illenium-appearance**, so the tattoo shows up in the clothing menu, outfits
  and every other script that reads the skin.

---

## Contents

1. [Features](#1-features)
2. [Requirements](#2-requirements)
3. [Installation](#3-installation)
4. [Configuration](#4-configuration)
5. [How a session works](#5-how-a-session-works)
6. [Keys and commands](#6-keys-and-commands)
7. [For developers](#7-for-developers)
8. [FAQ and troubleshooting](#8-faq-and-troubleshooting)

---

## 1. Features

### The chair
- Seats are **chairs** (Sit Upright, Lean Forward, Arm Out Left / Right) or **beds** (Lie
  on Stomach, Lie on Back). Each pose exposes only the body zones it makes sense for.
  You can't tattoo a back from the front.
- The customer can **change pose (G)** at any time, and **stand up (X)**, which ends the
  session.
- A seat can **spawn its own furniture** (the vanilla `m25_2_int_01_tattoo_chair` in the
  example) or use what your MLO already has.

### First-person artist camera
- On every step, the camera moves into the artist's eyes and **aims at the bone of the body
  zone** (`GetPedBoneCoords`), then follows it smoothly as the customer breathes or shifts.
- **Mouse look** within a small cone that springs back to centre, and **wheel zoom** (FOV).
- While the needle is on the skin: **micro hand shake**, light pad rumble, and the
  customer's view flinches now and then.

### Shared step: skin prep
- `green_soap`: the artist sprays the area (spray bottle prop, `spray.ogg`).
- `disposable_razor`: the artist shaves it (razor on the hand bone 57005, `shave.ogg`).

### Workflow 1: thermal stencil
1. **Printer.** A NAYZEEE panel lists the whole catalog with search, a zone rail, and a
   native/pack filter, plus a live thermal print preview. Printing feeds paper out of the
   card and gives a **`tattoo_stencil`** item whose metadata holds the design
   (`label, type, collection, hash, drawable, texture, zone`).
2. **Stencil gel.** `stencil_gel` is spread on the zone.
3. **Press & peel.** Use the stencil item, or pick it from the session menu. The artist
   presses the paper on and peels it off, and a **faint copy of the design** appears on the
   customer's skin.
4. **Customer approval.** The customer's camera swings out to a mirror view of the zone and
   a docked panel asks **Looks good / Redo**. Redo clears the stencil.

### Workflow 2: freehand
1. **Light marker** (`skin_marker_light`): a rough sketch. You can choose between:
   - **Trace mode**: hold LMB and follow a guide along the design. Ink only lands while you
     stay on the line, and the marker sound loops while you hold.
   - **Skill check mode**: an ox_lib skill check sequence.
2. **Dark marker** (`skin_marker_dark`): the detail pass. Then the customer approves, just
   like the stencil.
3. Freehand costs more (`Config.Billing.freehandMultiplier`) and can be limited to a job
   grade.

### Needle work
- Takes **`nitrile_gloves`, `ink_caps`, `tattoo_needle` and `vaseline`** when it starts
  (once; a paused session continues without taking them again).
- **The machine is in the artist's hand** with a glowing LED (optional particle FX) and an
  ink tray set down next to the chair.
- **Full pieces** (back + both sleeves, for example) move the camera, and the artist, from area to
  area as the needle progresses.
- **Progress only moves while LMB is held.** Hovering plays the idle buzz and touching the
  skin crossfades to the heavier skin buzz.
- **The tattoo darkens live.** The overlay is laid on in stacks, from the faint stencil up to
  the final opacity, so everyone nearby watches it fill in.
- **Automatic wipes** every 25 %: a towel wipe with fresh vaseline.
- **X pauses** and keeps the progress, so the artist can resume from the session menu.
- At 100 %: the camera returns, a completion chime plays, the tattoo is **saved into
  illenium-appearance**, and both players get a NAYZEEE notification.

### Sound
- **3D positional audio** through NUI WebAudio. The server sends each sound to the players
  in range. Every client then works out the volume by distance and the stereo pan from its
  own camera, and the loops are gapless.
- Or set `Config.Audio.backend = 'xsound'` to use xSound instead.
- All 11 sounds are included in `nui/sounds/`, generated by `tools/gen_sounds.py`. Replace
  any of them with your own recording of the same name.

### Payment
- When the needle starts, the customer gets a **pay prompt** with the price. The money goes
  to the **society account**, and the artist gets a **cut** (`Config.Billing.artistCut`).
- Supports esx_addonaccount, Renewed-Banking, qb-banking, qb-management and okokBanking.

### Look and feel
- Every panel uses the **NAYZEEE UI** from the multicharacter: Barlow Condensed headings,
  JetBrains Mono labels, dark glass panels with a chamfered corner, a striped teal accent
  block and keycap hints. All fonts ship with the resource (SIL OFL, see `nui/app/fonts`).
- The artist HUD shows the design in line art (it inks in as you work), Zone / Tone / Ink /
  Role stats and the step list. The customer's HUD is purple so the two are easy to tell apart.
- The needle bar sits at the bottom: it lights up teal while the needle is on skin and shows
  the area you are on for full pieces (`Left arm (2/3)`).
- Menus (arrow keys + Enter), the pay / placement confirm, the stencil printer with its paper
  feed, and the freehand trace screen all share the same style.
- Toasts and the progress bar can use ox_lib instead (`Config.UI.notify / progress = 'ox'`).

---

## 2. Requirements

| Resource | Why |
|---|---|
| [ox_lib](https://github.com/overextended/ox_lib) | callbacks, skill check, text UI, clipboard |
| [oxmysql](https://github.com/overextended/oxmysql) | saving skins and the tattoo history |
| [ox_inventory](https://github.com/overextended/ox_inventory) | items and stencil metadata |
| [illenium-appearance](https://github.com/iLLeniumStudios/illenium-appearance) | tattoo catalog, applying and saving |
| ox_target **or** qb-target | interactions |
| qbx_core, qb-core **or** es_extended | job, money, society |
| OneSync | entity state bags |
| xsound *(optional)* | only if `Config.Audio.backend = 'xsound'` |

Every prop and animation is **vanilla GTA V**, so there is nothing to stream.

---

## 3. Installation

1. Drop `nayzeee-tattoo` into your resources folder.
2. **Items:** copy everything in `install/ox_inventory_items.lua` into
   `ox_inventory/data/items.lua`. See `install/README.md`.
3. **Job:** make sure a job named `tattoo` exists in your framework, or change
   `Config.Job.names`. The default society account is also `tattoo`.
4. **Database:** nothing to do. The `nayzeee_tattoos` table creates itself. If your SQL user
   can't create tables, run `install/nayzeee_tattoos.sql`.
5. **server.cfg** (order matters):
   ```cfg
   ensure ox_lib
   ensure oxmysql
   ensure qbx_core          # or qb-core / es_extended
   ensure ox_inventory
   ensure ox_target         # or qb-target
   ensure illenium-appearance
   ensure nayzeee-tattoo
   ```
6. **Your shop:** edit `Config.Stations` with your parlour's seats and printer. Turn on
   `Config.Debug` and stand on a spot to get coordinates with `/nzt_coords`.

---

## 4. Configuration

Everything is in `config.lua`, split into numbered sections:

| Section | What it controls |
|---|---|
| 1. General | framework / target override, debug, toasts and progress (`nui` or `ox`) |
| 2. Job and billing | job names, on-duty check, grade for the printer and for freehand, payment account, society, artist cut |
| 3. Items | item names and what each step needs and consumes (`Config.StepItems`) |
| 4. Stations | blip, seats (chair/bed, optional spawned furniture), printer position, dressing props |
| 5. Poses | seat poses: animation, seat offset, which zones are reachable |
| 6. Zones | each body zone: GTA zone, bone, focus offset, where the artist stands, camera FOV, addon component |
| 7. Camera | first-person cam: eye bone, follow speed, mouse look, zoom, shake, mirror view |
| 8. Props | every hand prop: model, bone, offset, rotation, and the machine's LED / ptfx |
| 9. Animations | artist animations per step |
| 10. Audio | backend (`nui` / `xsound`), range, volume, file per sound |
| 11. Workflow | timings for every step, stencil opacity, freehand mode, needle length, wipes, final opacity |
| 12. Appearance | where tattoos are saved (`database` / `client`), the addon-lock guard |
| 13. Catalog | illenium import on/off, default prices, curated native designs, **clothing-pack designs** |

### Adding clothing-pack (addon) tattoos
Tattoo packs that ship as clothing (usually on component 8, the undershirt, or another free
slot) go in `Config.Catalog.addon`:

```lua
{
    id = 'nz_koi_sleeve_l',            -- unique, never change it once players own it
    label = 'Koi Sleeve',
    collection = 'NAYZEEE Ink Pack',
    zone = 'ZONE_LEFT_ARM',
    component = 8,                     -- the component slot your pack uses
    male   = { drawable = 200, texture = 0 },
    female = { drawable = 240, texture = 0 },
    stencil = { male = 1, female = 1 },-- texture used for the faint stencil/sketch preview
    lock = true,                       -- keep the slot on this drawable (players can't strip it)
    price = 1200,
    freehand = true,
}
```

### Full pieces, skin tones and gradual darkening
Three optional fields on a catalog entry:

| Field | What it does |
|---|---|
| `areas = { 'back', 'left_arm', 'right_arm' }` | **Multi-area piece** (any type). It's offered on each of those zones. During the needle stage the progress is split between them, and the artist walks round the chair from one area to the next, starting with the zone the session picked. If the customer's pose doesn't expose the next area, the needle pauses and the customer is asked to change pose (G). |
| `tones = { { label = 'Light', male = 0, female = 0 }, ... }` | **Skin tones** (clothing packs). The customer picks theirs as soon as the design is chosen. Each tone sets the finished texture, and can also set its own `stencil` and `steps`. The chosen tone is saved, and the lock guard keeps it. |
| `steps = { 2, 3 }` | **Gradual darkening** (clothing packs). Texture indices from lightest to darkest, shown in turn while the needle works, before the finished texture. |

A full body suit with all three (see `nz_city_suit` in `config.lua`):

```lua
{ id = 'nz_city_suit', label = 'City Suit', collection = 'NAYZEEE Ink Pack', zone = 'ZONE_TORSO', component = 8,
  areas = { 'back', 'left_arm', 'right_arm' },
  male = { drawable = 202, texture = 0 }, female = { drawable = 242, texture = 0 },
  tones = {
      { label = 'Light',  male = { texture = 0, stencil = 1, steps = { 2, 3 } },   female = { texture = 0, stencil = 1, steps = { 2, 3 } } },
      { label = 'Medium', male = { texture = 4, stencil = 5, steps = { 6, 7 } },   female = { texture = 4, stencil = 5, steps = { 6, 7 } } },
      { label = 'Dark',   male = { texture = 8, stencil = 9, steps = { 10, 11 } }, female = { texture = 8, stencil = 9, steps = { 10, 11 } } },
  },
  price = 6500, lock = true },
```

So that pack needs 12 textures per gender: for each tone, the finished ink, a faint purple stencil, and two
in-between passes.

> **Skin-replacement packs** (`mp_fm_skin_*_up_*.ytd` and similar) are not tattoos. They replace
> the base skin texture for **every** character that uses it, so no script can give one to a
> single player. Ask for the art as a clothing drawable or as native tattoo overlays instead.

### Curated native designs
Every tattoo illenium-appearance knows is imported automatically (about 740 of them). To
rename one, give it a price, mark it freehand-capable or set its icon, add it to
`Config.Catalog.native` using its `name`. That entry replaces the imported one field by
field.

---

## 5. How a session works

```
Customer                         Artist                              Server
────────                         ──────                              ──────
Sit in chair → pick pose
                                 Target customer → "Start consultation"
                                 pick zone → stencil / freehand
Consent prompt  ───────────────────────────────────────────────────▶ session created
                                 Session menu (target customer again)
                                 ① Sanitize & shave       ────────▶ items + order + distance
                                 ② Stencil gel / Light sketch
                                 ③ Press & peel / Dark detail
Mirror view → Looks good / Redo ◀──────────────────────────────────  approval
Pay prompt                       ④ Needle work            ────────▶ charge → society + cut
Tattoo darkens live              hold LMB, X to pause     ────────▶ progress capped by time
Chime · saved                    camera returns           ────────▶ saved to illenium + history
```

- **Anti-cheat:** each step has a minimum duration on the server. Needle progress can never
  run faster than `elapsed / minSeconds`, and the artist must stay within
  `Config.Workflow.interactDistance`.
- **Disconnects:** if either player drops, the session ends and the preview is cleared on
  the customer's side.

---

## 6. Keys and commands

| Who | Key | What |
|---|---|---|
| Customer | **G** | change pose |
| Customer | **X** | stand up (ends the session) |
| Artist | **Mouse** | look around the work area |
| Artist | **Wheel** | zoom |
| Artist | **LMB (hold)** | tattoo / trace the sketch |
| Artist | **X** | pause the needle, or cancel a timed step |
| Menus | **↑ ↓ · Enter · Esc** | move, select, back |

| Command | When |
|---|---|
| `/nzt_coords` | `Config.Debug` only: copies your position as a `vec4` |
| `/nzt_prop <key>` | `Config.Debug` only: holds a prop and lets you nudge its offset with the arrow keys / PgUp / PgDn (Shift rotates), Enter prints the values |

---

## 7. For developers

### Client export
```lua
-- ox_inventory item: client = { export = 'nayzeee-tattoo.useStencil' }
exports['nayzeee-tattoo']:useStencil(itemData, slot)
```

### State bags (read-only)
| Bag | On | Value |
|---|---|---|
| `nztJob` | player | `{ name, grade, onDuty }`, the artist job as nayzeee-tattoo sees it |
| `nztSeat` | player | `{ station, seat, pose }` while seated |
| `nztSession` | player | `{ id, role = 'artist' \| 'customer' }` while in a session |

### History table
`nayzeee_tattoos` has one row per finished tattoo: `owner, design, label, type, zone,
body_zone, workflow, artist, data, created_at`.

### Sounds
`python3 tools/gen_sounds.py` regenerates every file in `nui/sounds/` (needs `numpy` and an
`ffmpeg` with libvorbis). The four looping sounds are built to repeat with no gap.

### NUI preview
Serve `nui/` with any static server and open `index.html?view=all` (or `hud`, `printer`,
`menu`, `confirm`, `trace`, `toast`) to see every panel with demo data in a browser.

---

## 8. FAQ and troubleshooting

**The tattoo disappears after relog.**
Check that `Config.Appearance.persist = 'database'`, and that your skin is stored where
illenium-appearance expects it (`playerskins` on QB/Qbox, `users.skin` on ESX). When the server
can't find an active skin row it prints a warning and lets the customer's own client save it
instead.

**The artist's target options don't show up.**
The artist must have the job from `Config.Job.names` (and be on duty if
`Config.Job.requireDuty`). The customer must be seated in a station seat.

**I hear nothing.**
With the NUI backend, sounds stop at `Config.Audio.range` metres. Make sure the `.ogg`
files are in `nui/sounds/`. With xsound, make sure the resource is started before this one.

**My MLO already has a tattoo chair.**
Remove `spawn` from that seat in `Config.Stations` and line up the seat coordinates with
`/nzt_coords` (x/y = seat centre, z = floor, w = the direction the customer faces).

**Can I use my own props?**
Yes. Every model in `Config.Props` can be swapped for a streamed one. A missing model falls
back to the default, so a typo never breaks a step.

---

<p align="center"><b>NAYZEEE</b> · made for roleplay</p>
