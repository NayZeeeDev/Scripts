# nz_grid

Mining facilities for FiveM: buy a facility, place and stack racks, assemble rigs part by part with a screwdriver, run them, keep power and heat under control, and sell what you mine for in-game money.

Works with **QBCore, Qbox and ESX**, **ox_inventory** or the framework inventory, **ox_target / qb-target** or `[E]` prompts, and **oxmysql**. OneSync is required.

| Folder | |
|---|---|
| `nz_grid/` | the script, all props (`stream/`), the UI |
| `nz_grid_shells/` | companion map resource with the two interiors. Replace it with your own shells if you like |
| `tools/nz_grid_props/` | generator for every model and texture |

## Install

1. Run `sql/install.sql`.
2. Copy `nz_grid` and `nz_grid_shells` into your resources.
3. Add the items: `install/ox_inventory_items.lua`, or `install/qb_items.lua`, or `install/esx_items.sql`. Copy `html/img/*.png` into the image folder of your inventory.
4. In `server.cfg`, after the framework, inventory, target and oxmysql:

```cfg
add_ace group.admin nz_grid.admin allow
ensure nz_grid_shells
ensure nz_grid
```

5. In game: `/gridadmin`, **New**, stand at the entrance, **Capture my position**, **Create facility**.

## How it plays

1. Buy the facility at its entrance and go in.
2. On the laptop, plan a build and press **Order build** (or send it to the basket), or order the Starter Rig. Deliveries arrive in storage after a few minutes.
3. In **Storage** press **Place** on the rack. Scroll rotates, `Ctrl` places freely, aiming at a rack stacks the new one on top (three high at most).
4. **Open bench** at the rack and install the parts in order. The camera moves in close and every move is made with `E`: mounting screws, socket latch, processor, cooler and its screws, memory clips, M.2 drive, power supplies, fans, cards.
5. **Rig Control**: first boot check, then start. Choose profile and coin; the **Best** badge marks the coin with the highest hashrate.
6. Watch **Power** and **Cooling**: too much load trips the breaker, too much heat shuts rigs down, an unpaid bill cuts the supply. Generators, fans and air coolers can be switched off or returned to storage there. Air coolers only draw what the room needs.
7. Sell coins in the **Wallet**. Money goes to the seller's bank account.

## Server economy panel

`/gridadmin`, **Server economy**: electricity, fees, mining output, wear, heat, delivery time, tier prices and rack limits, coin prices, every hardware price and the upgrade prices. Changes apply right away and survive a restart. They lie on top of the config files in the server's key-value store, so no table is added; **Back to config** removes them. While a saved economy exists, editing the same value in `config.lua` has no effect.

## Updating from 1.0

1. Replace the `nz_grid` folder. The database stays as it is.
2. Add the new items from `install/`: `nz_cpu_c12`, `nz_cpu_c16`, `nz_gpu_f220`, `nz_aircon_portable`, `nz_aircon_industrial`, and their images from `html/img`.
3. If you keep your own `config.lua`: add `Config.TierRacks`, `Config.Balance`, `Config.Sim.warm`, `Config.Sim.historyPoints`, `Config.Bench.actionSeconds`, `Config.Bench.coolerSeconds`, `Config.Wear.aircon` and a `ticker` for each coin. If you keep your own `catalog.lua`: add `Catalog.Tabs` and the `aircon` category.

Players see the tickers CDN, VNT, MRD and AET. The database keeps the old ids (`CDR`, `ATH`), and `GetCoinPrice` takes both.

## Configuration

- `shared/config.lua`: frameworks, distances, request limits, prices of tiers and levels, simulation, coins, pools, deliveries, billing, interiors.
- `shared/catalog.lua`: every part with price, power draw, hashrate and model. New variants only need a new entry (and an item).
- `shared/props.lua`: model sizes and mount seats, generated together with the models.
- `Config.OnInterior(inside)`: pause your weather or time sync inside, if it makes interiors dark.

**Your own interiors:** stream the shell, then set `model`, `size`, `door`, `laptop`, `seat` and `blocked` in `Config.Shells`. All positions are relative to the shell origin, which has to be the centre of the floor.

## Security

Clients have one door to the server: a named callback. Before a handler runs, `server/core.lua` checks

1. rate limits: all requests together, then a separate limit for each callback
2. arguments against a schema: wrong types, NaN, huge numbers, markup and unknown names are refused
3. the facility session and routing bucket the server put the player in
4. ownership, crew permission or admin right
5. distance, measured on the server to the laptop, rack, door or entrance

Prices, payouts, hashrates, delivery times, assembly times and serial numbers only exist on the server. Parts are reserved while somebody works with them, so two players can not use the same one. Players who keep sending refused requests are logged (`Config.Limits.strikes`), and dropped if you enable it.

## Exports

```lua
-- server
exports.nz_grid:GetFacilities()          -- { { id, label, owner, tier, online, load }, ... }
exports.nz_grid:GetPlayerFacility(src)   -- facility id the player is inside, or nil
exports.nz_grid:GetCoinPrice('CDN')      -- shown ticker or stored id
-- client
exports.nz_grid:IsInside()               -- facility id or nil
AddEventHandler('nz_grid:interior', function(inside) end)
```

## Good to know

- **Performance.** Objects are local to the players inside. Outside, and while standing around inside, no per-frame loop runs. The two exceptions are placing something and the assembly steps.
- **Plain ESX inventory** has no item metadata. The database remembers which serial a player took out, so carried parts can only be used by the player who took them.
- **Fans** switch to a powered model with motion-blurred blades instead of being rotated every frame.
- **Spinning down a facility:** racks that run can not be moved, and generators, fans and air coolers can only be moved when they are switched off or every rig is off.

## Preview and tests

Open `html/index.html` in a browser: `mock.js` fills every page with data produced by the real server code. Add `?view=` with `planner`, `picker`, `gpumix`, `market`, `storage`, `rigs`, `power`, `cooling`, `wallet`, `facility`, `infra`, `entrance`, `sale`, `invited`, `admin`, `gear`, `economy`, `coins`, `prices`, `bench`, `benchwork`, `placing`, `prompt` or `toasts`.

```bash
tests/run.sh                                        # syntax, server test, client test in three target modes (lua5.4, lua-dkjson, node)
NZ_GRID_DB="/run/mysqld/mysqld.sock;testdb;root" lua5.4 tests/run.lua .   # same server test on a real, empty MariaDB database
node tests/shots.mjs shots                          # screenshots and overflow check at 1080p and 720p (playwright)
lua5.4 tests/gen_mock.lua . && lua5.4 tests/gen_install.lua .             # after changing the catalogue
```
