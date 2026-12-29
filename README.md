# nz-salon

A FiveM hair, nail and beauty salon: shifts and walk-in clients, manicures, colour mixing, freehand haircuts, lash and brow, facials, a before-and-after photo booth, player bookings, staff, stock deliveries, a take-home shelf and a self-service nail art machine.

| Folder | Contents |
|---|---|
| `nz-salon/` | The resource. This is the only folder your server needs |
| `art/` | [Sources](art/README.md) for the custom props, which ship compiled in `nz-salon/stream/` |
| `tests/`, `tools/` | Simulator, interface tests, texture generator |

## Install

1. Copy `nz-salon` into `resources`.
2. **Remove the original nail studio resource** (`ccnailstu`). This one contains it, reworked, and running both puts two buildings in the same place.
3. Use the zip you were sent, not a plain copy of this repository. Files made from the original studio's own models belong to its author and are left out here: `stream/attached/`, `stream/nz_salon_int_studio.ydr` and `stream/mlo/nz_salon_int.ybn`. To rebuild them, see [art](art/README.md).
4. In `server.cfg`, after your framework and oxmysql:
   ```
   ensure nz-salon
   add_ace group.admin nzsalon.admin allow
   ```
5. Add the take-home items to your inventory (below).
6. Start the server. OneSync is required. Tables are created on first start (or import `nz-salon/sql/install.sql`).
7. In game, run `/salonowner <player id>`. If you ran an earlier version, run `/salonreset` once so the stations move to the new building.

QBCore, Qbox and ESX are detected automatically. With none of them it runs standalone, with its own bank balances and without take-home purchases.

### Take-home items

Icons are in `art/items/`. For ox_inventory, add to `data/items.lua` and copy the icons to `web/images/`:

```lua
['salon_shampoo']     = { label = 'Gloss Shampoo',  weight = 300 },
['salon_mask']        = { label = 'Repair Mask',    weight = 250 },
['salon_hair_oil']    = { label = 'Argan Hair Oil', weight = 100 },
['salon_cuticle_serum'] = { label = 'Cuticle Serum', weight = 50 },
['salon_lash_serum']  = { label = 'Lash Serum',     weight = 50 },
['salon_file_kit']    = { label = 'Nail File Kit',  weight = 100 },
```

For qb-inventory, add the same six names to `qb-core/shared/items.lua`. For ESX without ox_inventory, add them to the `items` table. If an item is missing, the purchase is refused and the player is not charged.

## The building

The salon is the attached nail studio near Strawberry (about 220, -1540), reworked in place. [MLO notes](art/MLO.md) list what was kept, changed and added.

Furniture is the game's own: the Bob Mulet salon chair, tattoo parlour stools, and the couches, till, chairs and dressing the studio's author chose. The game has no loose wash basin, nail machine, ring light or cordless vacuum, so those are custom, as are the hand tools and bottles.

Every station, shelf slot and camera is in `config.lua` in world coordinates, and listed in [the coordinate map](art/COORDINATES.md). `art/compile.py` writes that block from the floor plan.

To use a different MLO, set `Config.MLO.enabled = false`, delete `stream/mlo` and `stream/attached`, then stand in your interior and run `/salonsetup`. **E** saves the spot, **G** adds another of the same kind, **F** skips.

## Running a shift

Clock in at the reception desk, then flip the door sign. The salon closes by itself when the last person clocks out or leaves.

| Command | Who | Does |
|---|---|---|
| `/checknails` | Everyone | Holds your hands up to show your nails |
| `/salonowner <id>` or `none` | Admin | Sets or clears the owner |
| `/salonsetup` | Admin | Places the stations |
| `/salonreset` | Admin | Puts the stations back to the ones in `config.lua` |
| `/salonexport` | Admin | Prints the layout for `config.lua` |
| `/salonprops` | Admin | Shows which model each prop uses |
| `/salonattach <prop>` | Admin | Adjusts how a prop sits in the hand |

## Check these in your own game

- **The interior.** Check that you can't fall through the floor, that rooms don't vanish from any angle, and that the lighting suits you. Mirrors are lit glass and do not reflect.
- **Furniture.** Trolleys, beds, shelving, washers and plants were placed from estimated sizes. Move any that touch in `art/build_mlo.py`.
- **Poses.** Seat and bed heights are measured from the model in game. If a client still floats or sinks, adjust `Config.Pose` and `Config.SeatHeight`.
- **Grips.** If a tool sits wrong in the hand, use `/salonattach`.
- **Hair styles.** `Config.Cuts` maps the seven cuts to base-game hair numbers (`f` and `m`). Point them at your own hair pack for a closer match.
- **Brows.** `Config.BrowOverlay` picks the eyebrow overlay a player leaves with.

Look-book pictures are illustrations. To use screenshots, put them in `web/img/looks/` and add `photo = 'file.webp'` to the cut.

## The interface

Open `nz-salon/web/index.html` in Chrome to see it without the game. A toolbar along the top switches between all 31 screens with sample data, and everything can be clicked. **Next step** moves an in-service screen on. The toolbar does not exist inside FiveM.

| File in `web/` | Holds |
|---|---|
| `styles/tokens.css` | Every colour, radius, shadow and duration |
| `styles/components.css`, `styles/kiosk.css` | The dark interface, and the bright nail machine |
| `js/nui.js` | The contract with the game: messages in, JSON callbacks out |
| `js/ui.js`, `js/art.js` | Shared components, and the drawn hands, hair and nails |
| `js/screens/` | One file per area: HUD, service, mixing, consultation, results, desk, owner, booth, kiosk |
| `js/mock.js` | Sample data and the toolbar |

After changing prices or names in `config.lua`, run `python tests/ui_config.py` to bring the sample data up to date.

## How money is handled

The server sets every price, length, colour, grade and payout. The client only reports single actions, such as "snip section 2 here", and the server refuses anything out of order, too fast or too far away. Score 0 pays 60% and score 100 pays 100%. The stylist gets their agreed share plus all tips, and the owner gets the rest. If the owner is offline, their share is held in `nz_salon_pending` and paid when they next log in. A booking's full price is held up front and the unearned part is returned.

## Tests

```
pip install lupa pymysql          # also needs mariadbd on PATH
npm i --ignore-scripts @citizenfx/client @citizenfx/server
python tests/run.py               # plays every service in a simulator against a real database
python tests/natives.py node_modules
python tests/mlo.py               # walking routes, floor and portals of the building
blender -b -P tests/mlo_mesh.py   # flickering faces, gaps in walls, inside-out models
python tests/contract.py          # page and game agree on every message and callback
python tests/ui_config.py && node tests/ui.mjs <screenshot folder>    # needs playwright
```
