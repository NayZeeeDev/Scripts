# nz-salon

A FiveM hair and nail salon: shifts, walk-in clients, an eight-step manicure, dye mixing, freehand haircuts, real player bookings, staff, stock deliveries and a self-service nail art machine.

| Folder | Contents |
|---|---|
| `nz-salon/` | The resource. This is the only folder your server needs |
| `art/` | 36 modelled props with textures, collision and `.ytyp.xml`, plus the [export guide](art/EXPORT.md) |
| `tests/`, `tools/` | Simulator, interface tests, texture generator |

## Install

1. Copy `nz-salon` into `resources`.
2. In `server.cfg`, after your framework and oxmysql:
   ```
   ensure nz-salon
   add_ace group.admin nzsalon.admin allow
   ```
3. Start the server. OneSync is required. Tables are created on first start (or import `nz-salon/sql/install.sql`).
4. In game, run `/salonowner <player id>`.
5. Stand in your interior and run `/salonsetup`. It walks you through 18 stations. **E** saves the spot, **G** adds another of the same kind, **F** skips.

QBCore, Qbox and ESX are detected automatically. With none of them it runs standalone, with its own bank balances.

Until you run `/salonsetup`, the salon stands on open tarmac at LSIA so you can try everything first.

## Running a shift

Clock in at the reception desk, then flip the door sign. The salon closes by itself when the last person clocks out or leaves.

| Command | Who | Does |
|---|---|---|
| `/checknails` | Everyone | Holds your hands up to show your nails |
| `/salonowner <id>` or `none` | Admin | Sets or clears the owner |
| `/salonsetup` | Admin | Places the stations |
| `/salonexport` | Admin | Prints the layout for `config.lua` |
| `/salonprops` | Admin | Shows which model each prop uses |
| `/salonattach <prop>` | Admin | Adjusts how a prop sits in the hand |

## Check these in your own game

- **Hair styles.** `Config.Cuts` maps the seven cuts to base-game hair numbers (`f` and `m`). Point them at your own hair pack for a closer match.
- **Poses.** If a client floats or sinks at a nail table or basin, adjust `Config.Pose` and `Config.SeatHeight`.
- **Grips.** If a tool sits wrong in the hand, use `/salonattach`.
- **Built-in furniture.** If your MLO already has chairs or basins, turn ours off in `Config.Furniture`.

Look-book pictures are illustrations. To use screenshots, put them in `web/img/looks/` and add `photo = 'file.webp'` to the cut.

## How money is handled

The server sets every price, length, colour, grade and payout. The client only reports single actions, such as "snip section 2 here", and the server refuses anything out of order, too fast or too far away. Score 0 pays 60% and score 100 pays 100%. The stylist gets their agreed share plus all tips, and the owner gets the rest. If the owner is offline, their share is held in `nz_salon_pending` and paid when they next log in. A booking's full price is held up front and the unearned part is returned.

## Tests

```
pip install lupa pymysql          # also needs mariadbd on PATH
npm i --ignore-scripts @citizenfx/client @citizenfx/server
python tests/run.py               # plays every service in a simulator against a real database
python tests/natives.py node_modules
python tests/ui_config.py && node tests/ui.mjs <screenshot folder>    # needs playwright
```
