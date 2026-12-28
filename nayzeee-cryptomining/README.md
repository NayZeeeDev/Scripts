# nayzeee-cryptomining

Mining facilities for FiveM: buy a building, bring the power up, place and stack racks, assemble rigs part by part, tune them, keep heat, dust and electricity under control, and trade what you mine for in-game money. All coins, pools and clients are made up.

Works with **QBCore, Qbox and ESX**, **ox_inventory** or the framework inventory, **ox_target / qb-target** or `[E]` prompts, and **oxmysql**. OneSync is required.

| Folder | |
|---|---|
| `nayzeee-cryptomining/` | the script, all props (`stream/`), the pages |
| `nayzeee-cryptomining-shells/` | companion map resource with the three interiors |
| `tools/cryptomining_props/` | generator for every model and texture |

## Install

1. Copy `nayzeee-cryptomining` and `nayzeee-cryptomining-shells` into your resources. The folder names have to stay as they are.
2. Add the items: `install/ox_inventory_items.lua`, or `install/qb_items.lua`, or `install/esx_items.sql`. Copy `html/img/*.png` into the image folder of your inventory.
3. In `server.cfg`, after the framework, inventory, target and oxmysql:

```cfg
add_ace group.admin nayzeee-cryptomining.admin allow
ensure nayzeee-cryptomining-shells
ensure nayzeee-cryptomining
```

The database tables are created on the first start (`sql/install.sql` holds the same tables if you prefer to import them).

4. In game: `/gridadmin`, **New**, **Place with the sphere**, aim at the door, scroll for the size of the zone, click, **Create facility**.

## Updating from nayzeee-cryptominig

The first release of version 2 had a letter missing in its name.

1. Make a backup of your database.
2. Remove `nayzeee-cryptominig` and `nayzeee-cryptominig-shells`, also from `server.cfg`, and install the new folders. Do not run both at once.
3. Start the server. Everything is copied to the new tables once, with the values of the Server economy panel. The old tables stay as a backup.
4. Copy the new pictures from `html/img` into your inventory. Item names did not change. For the new, simpler labels replace the items with those from `install/`.

The old admin right, exports and events still work.

## Updating from nz_grid

1. Make a backup of your database.
2. Remove `nz_grid` and `nz_grid_shells`, also from `server.cfg`, and install the new folders. Do not run both at once.
3. Start the server. The tables `nz_grid_*` are copied to `nayzeee_cryptomining_*` once. The old tables stay untouched as a backup.
4. Add the ten new items and their images: `nz_tank_12`, `nz_dry_cooler`, `nz_exhaust_fan`, `nz_thermostat`, `nz_ups_bank`, `nz_solar_inverter`, `nz_co2_canister`, `nz_repair_bench`, `nz_tool_chest`, `nz_cable_ramp`. The old item names did not change, so parts in inventories keep working.
5. Rename the admin right to `nayzeee-cryptomining.admin`. Server exports and the interior event also still answer to the name `nz_grid`; new scripts should use the new one.

Not carried over: values changed in the **Server economy** panel and the price history of the charts. The old resource kept them in its own key-value store, which a resource with another name can not read. Enter the values again; they are in the database now.

Facilities that already existed get no limit per rack row, so a hall that ran before runs again. The limits start when it moves into a larger building.

## How it plays

New owners are led through the first seven steps, from the power to the first sale: a card on the screen says what to do, the thing to use glows, and the laptop shows the whole list. `/mininghelp` switches this off and on for a player, `Config.Guide` for everybody. Every page of the laptop has a **Help** button with what to do and what the words mean.

1. **First time inside it is dark.** The power panel on the back wall glows. Push the big lever up. The small switches turn lights, rack rows, cooling and security on and off; a green lamp means power, a red one that too much was used.
2. **Laptop.** The camera glides into the screen. Plan a build, order it, or pick it up at the depot with a van for less money.
3. **Place** racks from **Storage**. Scroll rotates, `Ctrl` places freely, aiming at a rack stacks on top (three high at most). Each row has its own breaker.
4. **Open bench** at the rack and install the parts in order. The camera always looks for a free view of the slot; what still stands in the way turns transparent.
5. **Rig Control**: first boot check, then start. **Tuning** sets clocks, voltage and fans, **Care** shows dust, paste, risers and cables. Night mining only runs during the cheap tariff.
6. **Look after it.** Blow dust out with compressed air, repaste dry chips, find faults with the multimeter on the repair bench and repair them. A benchmark shows the grade of a chip (D to S, with rare golden samples).
7. **Electricity** has a price for every hour. Batteries, solar and fuel generators help at peak time and during outages. Overloaded cables and hot racks can catch fire; CO2 canisters put out one fire each.
8. **Cooling**: room air with fans, exhausts, air coolers and a thermostat, or immersion tanks with dry coolers from tier 4.
9. **Money**: sell coins, place limit, stop and automatic orders, mine for contracts, sell used parts and complete rigs to other players, rent out free slots.
10. **Security**: cameras, a PIN for visitors, keycards, passes, and a log of who did what.

## Laptop

| App | |
|---|---|
| Overview | alerts, income, rigs, news, upgrades and larger buildings |
| Build Planner | compatibility, load, temperature, best coin, blueprints |
| Hardware Store | new hardware, supplies, self pickup, used parts of other players |
| Storage | serial numbers, condition, hours, grade; place, take, sell |
| Rig Control | start, profile, coin, tuning, care |
| Repair Bench | what needs work and which supplies are left |
| Power & Breakers | circuits, tariff, sources, battery, fuel, bill |
| Cooling & Immersion | temperature, thermostat, units, fluid |
| Wallet & Exchange | balances, candles, orders, facility account |
| Pools & Contracts | pools with ping, solo mining, contracts, colocation |
| Security & CCTV | cameras, PIN, keycards, passes, suppression |
| Crew & Logs | rights for each member, activity log |

## Admin

`/gridadmin` opens the registry (create, edit, assign, teleport, reset) and the **Server economy** panel: electricity, fees, output, wear, heat, delivery time, tier prices, rack limits, coins, hardware, supplies and upgrades. Changes apply right away and survive a restart. **Back to config** removes them. While a saved economy exists, editing the same value in the files has no effect.

The warehouse needs a facility of tier 3 or higher.

## Configuration

- `shared/config.lua`: frameworks, distances, request limits, shells, circuits, tariff, outages, fire, coins, pools, halvings, news, trade, colocation, contracts, pickup, access.
- `shared/catalog.lua`: every part and supply with price and figures. New variants only need a new entry (and an item).
- `shared/props.lua`: sizes and mount seats, generated together with the models.
- `Config.GetHour()`: in-game hour for the tariff. Reads qb-weathersync and `GlobalState.currentTime`, otherwise the clock of the server.
- `Config.OnInterior(inside)`: pause your weather or time sync inside.
- `Config.Phone(src, title, msg)`: messages to the owner. lb-phone and qb-phone are prepared.
- `Config.OnVehicle(vehicle, plate)`: keys for the freight van.
- `Config.Shells[...].decor`: furniture of the game. The script measures every model and keeps it clear of walls, columns and your equipment, so any model can be used.
- `Config.Fallback`: native models for the case that a prop is missing.

**Your own interiors:** stream the shell, then fill in an entry of `Config.Shells`. All positions are relative to the shell origin, the centre of the floor.

## Security

Clients have one door to the server: a named callback. Before a handler runs, `server/core.lua` checks

1. rate limits: all requests together, then a separate limit for each callback
2. arguments against a schema: wrong types, NaN, huge numbers, markup and unknown names are refused
3. that the character has finished loading (it waits a moment instead of refusing)
4. the facility session and routing bucket the server put the player in
5. ownership, crew right or admin right
6. distance, measured on the server to the laptop, panel, rack, bench, door or entrance

Prices, payouts, hashrates, faults, chip grades, work times and serial numbers only exist on the server. Parts are reserved while somebody works with them. Players who keep sending refused requests are logged (`Config.Limits.strikes`), and dropped if you enable it.

## Exports

```lua
-- server
exports['nayzeee-cryptomining']:GetFacilities()          -- { { id, label, owner, tier, online, load }, ... }
exports['nayzeee-cryptomining']:GetPlayerFacility(src)   -- facility id the player is inside, or nil
exports['nayzeee-cryptomining']:GetCoinPrice('CDN')      -- shown ticker or stored id
-- client
exports['nayzeee-cryptomining']:IsInside()               -- facility id or nil
AddEventHandler('nayzeee-cryptomining:interior', function(inside) end)
```

## Good to know

- **Performance.** Objects are local to the players inside. No per-frame loop runs outside or while standing around inside, only while placing, assembling, during a fire or with the thermal camera.
- **Plain ESX inventory** has no item metadata. The database remembers which serial a player took out, so carried parts can only be used by the player who took them.
- **Racks** can only be moved while they are stopped.

## Preview and tests

Open `html/index.html` in a browser: `mock.js` fills every page with data produced by the real server code. Add `?view=` with a page name, see `tests/shots.mjs`.

```bash
tests/run.sh                                   # syntax, server test, client test in three target modes (lua5.4, lua-dkjson, node)
CRYPTOMINING_DB="/run/mysqld/mysqld.sock;testdb;root" lua5.4 tests/run.lua .      # server test on a real, EMPTY MariaDB database
CRYPTOMINING_DB="/run/mysqld/mysqld.sock;testdb;root" lua5.4 tests/migrate.lua .  # the move from nz_grid. Deletes these tables first
node tests/shots.mjs shots                     # screenshots and overflow check at 1080p and 720p (playwright)
node tests/clicks.mjs requests.json            # presses every button
lua5.4 tests/requests.lua . requests.json      # checks the recorded requests against the rules of the server
lua5.4 tests/gen_mock.lua . && lua5.4 tests/gen_install.lua .                    # after changing the catalogue
```
