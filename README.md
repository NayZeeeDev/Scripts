# nayzeee-salon

A FiveM salon resource: shifts and walk-in clients, an eight-step manicure, colour mixing, freehand haircuts, player bookings, hiring, stock deliveries and a self-service nail art machine. Run as many salons as you like, each with its own owner, staff, stock, shift and money.

| Folder | Contents |
|---|---|
| `nayzeee-salon/` | The script. Goes on your server |
| `nayzeee-salon-map/` | The interior, shopfront and props. Goes on your server too |
| `art/` | [Sources](art/README.md) for the custom props and the building, which ship compiled in `nayzeee-salon-map/stream/` |
| `tests/`, `tools/` | Simulator, interface tests, texture generator |

```
nayzeee-salon/
  fxmanifest.lua
  sql/salon.sql        tables, created on first start
  config/              main.lua (props, keys)  services.lua (menu, prices, grades)  salons.lua (locations)
  bridge/              ESX, QBCore, Qbox or standalone, detected on start
  shared/logic.lua     colour, grading and pay rules
  server/              one file per area; all scores, prices and stock live here
  client/              world, services, desk, deliveries
  web/                 the interface; see web/INTEGRATION.md
nayzeee-salon-map/
  stream/              building and props
```

## Install

1. Copy `nayzeee-salon` **and** `nayzeee-salon-map` into `resources`. Delete any old `nz-salon` or `nz-salon-map` folder and its `ensure` line first: that is what this resource used to be called, and two copies must not run together.
2. **Remove the original nail studio resource** (`ccnailstu`). This one contains it, reworked, and running both puts two buildings in the same place.
3. Use the zip you were sent, not a plain copy of this repository. Files made from the original studio's own models belong to its author and are left out here: `attached/`, `nz_salon_int_studio.ydr` and `mlo/nz_salon_int.ybn` in `nayzeee-salon-map/stream/`. To rebuild them, see [art](art/README.md).
4. In `server.cfg`, after your framework and oxmysql:
   ```
   ensure nayzeee-salon-map
   ensure nayzeee-salon
   add_ace group.admin nzsalon.admin allow
   ```
5. Start the server. OneSync is required. Tables are created by themselves (or import `sql/salon.sql`).
6. In game, run `/salonowner <player id>`, then clock in at the reception desk and flip the door sign.

### Keeping it crash-free

- **Never restart or stop `nayzeee-salon-map` with players online.** Unloading an interior while someone is inside can crash their game. Change it, then restart the whole server. `nayzeee-salon` itself can be restarted at any time.
- Run only one copy of this building. The console warns you if `nz-salon`, `nz-salon-map` or anything with `nailstu` in its name is running.
- After an update, clear the server's `cache` folder so players get the new files.

### Custom nail designs

**Design your own** on the Nail Art Studio machine lets a player draw each of their ten nails: brush, fine pen, eraser, colour picker, about 130 stickers and letters, 16 patterns, and pictures from a link. Their last design is remembered on their own computer.

`Config.Custom` in `config/services.lua` sets the price, how many people's designs show at once and which sites pictures may come from. **Everyone nearby sees what a player links.** Set `pictureHosts = {}` to allow drawing, stickers and patterns only. Links are saved in `nzsalon_designs`, and `/nailclear` removes a design.

Version 3 uses new tables (`nzsalon_*`). Data from earlier versions (`nz_salon_*`) is left alone and not imported.

## Adding a salon

The first salon is the reworked nail studio near Strawberry (about 220, -1540). For another one, in any interior on your server:

1. Add an entry to `config/salons.lua`, for example `vinewood = { label = 'Vanity Salon', blip = { sprite = 71, colour = 8, scale = 0.8 } }`, and restart the resource.
2. Stand inside it and run `/salonsetup vinewood`. **E** saves the spot you stand on, **G** adds another of the same kind, **F** skips, **Backspace** stops.
3. It opens once all 20 stations are placed. `/salonexport vinewood` prints them if you want them in the config.

Furniture appears where you place the stations. If the interior already has some, switch pieces off in `Config.Furniture`.

## Commands

| Command | Who | Does |
|---|---|---|
| `/checknails` | Everyone | Holds your hands up to show your nails |
| `/salonowner <player id or none> [salon]` | Admin | Sets or clears the owner |
| `/salonsetup [salon]` | Admin | Places the stations |
| `/salonreset [salon]` | Admin | Puts the stations back to `config/salons.lua` |
| `/salonexport [salon]` | Admin | Prints the layout to the F8 console |
| `/salonprops` | Admin | Shows which model each prop uses |
| `/nailclear <player id>` | Admin | Takes a player's nails off and deletes their design |
| `/salonattach <prop>` | Admin | Adjusts how a prop sits in the hand |
| `/nailfit` | Admin | Adjusts how nails sit on the fingers and saves it for everyone. Do it once per character model. `/nailfit reset` undoes it |

Without a salon key they use the one you are standing in.

## Mixing colour

Pigment only darkens, so hair has to be lighter than the shade you want. Each Lightener lifts it a third of the way to pale blonde, and two measures of pigment cover completely. Copper on very dark hair is three Lightener and two Copper; on fair hair it needs less Lightener. The strand test shows the result on that client's hair before you commit. The numbers are in `Config.Dye`.

## Money

The server sets every price, length, colour, grade and payout. The client only reports single actions, such as "snip section 2 here", and the server refuses anything out of order, too fast or too far away.

A score of 0 pays 60% of the price and 100 pays all of it. The stylist gets their agreed commission plus every tip, and the owner gets the rest. Every payout is a row in `nzsalon_ledger`; if someone is offline, their row waits there and goes into their bank when they next log in. A booking is paid up front, and the part the grade did not earn is returned. Bookings that were open when the server stopped are refunded on the next start.

## Check these in your own game

- **The interior.** Check that you can't fall through the floor, that rooms don't vanish from any angle, and that the lighting suits you. Mirrors are lit glass and do not reflect.
- **Poses.** If a client floats or sinks in a seat, adjust `Config.Pose` and `Config.SeatHeight`.
- **Grips.** If a tool sits wrong in the hand, use `/salonattach`.
- **Nails.** Their position comes from the real finger bones, but how thick the fingertips are is estimated. Check them with `/checknails` and correct them with `/nailfit`, once as a woman and once as a man. Nail art always shows at medium length.
- **Shop sign.** Beyond about 200 metres the game shows its own simple version of the building, old sign included.
- **Truck sign.** Vanity Salon Supply is drawn on the sides of the box, where the script measures the panels to be. `truckSign = false` turns it off.
- **Hair styles.** `Config.Cuts` maps the seven cuts to base-game hair numbers (`f` and `m`), which only roughly match the photos. Point them at your own hair pack for a closer match.

## The interface

Open `nayzeee-salon/web/index.html` in Chrome to see it without the game. **Preview** in the lower right, or keys 1 to 9, changes the screen. [INTEGRATION.md](nayzeee-salon/web/INTEGRATION.md) lists every message and callback. Names, colours and prices come from `config/services.lua` when the game starts.

## Tests

```
pip install lupa pymysql          # also needs mariadbd on PATH
npm i --ignore-scripts @citizenfx/client @citizenfx/server
python tests/run.py               # plays every service in a simulator against a real database
python tests/natives.py node_modules
python tests/contract.py          # page, client and server agree on every message
python tests/ui_config.py && node tests/ui.mjs <screenshot folder>    # needs playwright
python tests/map.py               # crash audit of every streamed file (needs the .NET 8 SDK)
python tests/mlo.py               # walking routes, floor and portals of the building
blender -b -P tests/mlo_mesh.py   # flickering faces, gaps in walls, inside-out models
```
