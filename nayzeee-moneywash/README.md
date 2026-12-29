# `nayzeee-moneywash`

Version 1.0.0

Money laundering for FiveM in two parts:

- **Facilities**: buy a private workshop or a two-floor complex, order washers and generators, collect the crates at the dock, set them up, wash, count and cash out. Run it alone or with a team from a laptop on the desk.
- **The street pipeline**: washer, re-serial press, guillotine and the books at a front business.

**Frameworks:** ESX, QBCore, Qbox. **Inventories:** ox_inventory, qb-inventory and forks (ESX needs ox_inventory). **Targets:** ox_target, qb-target, built-in fallback.

## Install

1. Start order in `server.cfg`:
   ```
   ensure ox_lib
   ensure oxmysql
   ensure bzzz_money          # props of the street machines, its own resource
   ensure lev_laundromat      # only if you use the laundromat operation
   ensure nayzeee-moneywash
   ```
2. OneSync has to be on (every facility is its own routing bucket).
3. Items: `install/ox_inventory_items.lua` or `install/qb_items.lua`. Pictures: `install/images/`.
4. Tables are created on the first start. `sql/install.sql` is there if you prefer to do it by hand.
5. Admin rights: `add_ace group.admin command.mwadmin allow` (framework admins count as well).

On the first start two facilities are created for sale: **Canal Workshop** (small) and **Foundry Complex** (large). Their entrances are only a starting point. Move them with `/mwadmin`, pick one, *Move entrance*.

## How a facility works

1. Buy it at the door. You get the **laptop** as an item: use it inside and set it on the desk.
2. **Supply**: put clean money in the wallet, order equipment, wait until it is packed, collect it at the dock (or let a Runner do it).
3. Use each **crate** inside to place it. Two MK1 washers can be stacked.
4. **Deposit** dirty cash at the storage. Part of it is dyed or torn: screen it at the packing table for a better yield.
5. **Load a washer** standing in front of it, pick a method and an amount, wait, empty the drum.
6. **Count** the wash with the cash counter on the packing table, then **collect** it at the storage. Or wrap it into bricks, or deliver a contract for a fee.

| Method | Time | Base yield | Drum used |
|---|---|---|---|
| Small Batch | 3 min | 78% | 30% |
| Standard Cycle | 6 min | 82% | 60% |
| Bulk Load | 10 min | 86% | 100% |
| Priority Batch | 15 min | 90% | 100% |

Skills, detergent and clean bills raise the yield up to 98%. Heat above 55 °C, worn machines and dyed bills lower it.

- **Power:** if the washers draw more than the generators give, everything goes on hold until you fix it.
- **Heat:** washers and generators warm the room, cooling units bring it down. 75 °C breaks machines.
- **Wear:** below 20% a machine refuses to start. A repair takes a parts kit and eleven steps by hand: +35%, +45% with a maintenance bench.
- **Noise:** above 66 dB somebody outside may call the police. Baffles and mufflers help. The purge clears heat and evidence and destroys 35% of the dirty cash.
- **Police** can force the door and seize dirty cash. The door camera warns the crew.

### Skills

89 upgrades in eight branches, paid from the facility wallet and unlocked one after the other. With a whole branch you have:

| Branch | Upgrades | Price of all | What it adds up to |
|---|---|---|---|
| Machine Capacity | 15 | $380,000 | +150% load per washer, +3 cycles per drum of detergent, -16% power use of washers |
| Throughput | 12 | $307,000 | -40% time to count, screen and wrap, -50% packing time of shipments, -40% cycle time |
| Yield | 12 | $357,000 | -25% bad notes after a wash, -30% wear and faults from torn bills, -35% yield lost to dyed bills, -50% bills lost while screening, +8% yield |
| Reliability | 12 | $228,500 | -40% chance of a fault, +15% condition from a repair, -40% wear per cycle |
| Stability | 10 | $193,000 | +20% cooling power, -30% heat of a cycle, +40% heat that leaves on its own, -4 dB noise of the room |
| Automation | 8 | $278,000 | +4 shift presets, +6 °C room limit for queued loads, +12 queued loads per washer, Finished drums empty themselves |
| Packing | 12 | $225,500 | Damp cash no longer jams the counter, +1% contract fee, -30% jams of the cash counter, +$450,000 cash handled at a time, +25% storage space |
| Facility | 8 | $500,000 | -25% chance of a noise complaint, -30% evidence from washing, +100% speed at which evidence fades, -2 dB noise of the room, +2 open shipments, +10% price when you sell a machine, +2 equipment tier |

Names, prices and effects are in `Catalog.Skills` (`shared/catalog.lua`). Add, remove or change lines there: the text and the layout on the laptop follow by themselves. The effects a line can use are listed in `Catalog.Effects`.

### The laptop

*Use laptop* glides the camera onto the screen. The idle laptop already shows the desktop with live numbers, so the page opens exactly where the picture was. Every page is an app: desktop icons, taskbar and alerts lead to them, *Close* goes back to the desktop, the power button or `Esc` leaves the laptop. *Help* explains each app, and *Getting started* on the desktop shows the next step of the tutorial. The ledger item opens the same desktop read-only.

### The cash counter

1. **Mode** on the keypad: `MIX` (1,000 notes a minute, catches most bad notes), `CNT` (1,200, checks nothing), `SORT` (800, rejects every bad note). A **batch stop** of 25, 50 or 100 is optional: the counter stops once for you to strap the first batch, the rest is strapped as it runs. A batched count gives one point of reputation.
2. Slide the **guides** in, 3. **fan** the bundle, 4. **seat** the bundles in the hopper, 5. **Start**.
6. Worn rollers (condition of the packing table) and cash that left the drum less than a minute ago can **jam**: lift the cover, pull the bill, shut it. The count goes on where it stopped.
7. **Pull** the stack, **strap** it, then empty the **reject pocket**: screen the notes again (they return to the dirty cash) or throw them away. The money goes straight into the storage.

Everything can be dragged by hand. `Space` does the current step for you. Bad notes that slip through leave evidence. All numbers are in `Config.Ops.counter`.

### Cash models

All cash is shown with props that are already in GTA V. The names are in `shared/config.lua` (`Config.MoneyProps`): `loose`, `note`, `bundle` and `bulk`. The script measures every model in game, sets it flush on its shelf and leaves out models that do not fit. A name that is not available is skipped. To use a money pack, set `useBzzStacks = true` and put its exact model names into the `bzz` lists.

## Commands

| Command | Who | What |
|---|---|---|
| `/mwtutorial` | everyone | step by step card on or off (Backspace does the same inside) |
| `/mwcomputer` | team | open the laptop pages from anywhere inside |
| `/mwadmin` | admins | all facilities: edit, move, owner, money, finish timers, reset, delete |
| `/mwcreator` | admins | create a facility |
| `/nzmw` | admins | market event, audit, rate (street pipeline) |

## Settings

- `config/ops.lua`: prices of the starters, dock, delivery mode (`pickup` or `instant`), heat, noise, police, contracts.
- `shared/config.lua`: cash models.
- `shared/catalog.lua`: equipment, detergents, wash methods, skills, roles.
- `config/config.lua`: colours (`Config.UI.accent`, `Config.UI.danger`), street pipeline, police jobs.
- `Config.Facility.enabled` turns the older wash units back on. They are off because the facilities replace them.

## Preview and tests

- Open `web/index.html` in a browser to see every page with sample data. The box in the lower left corner switches screens. It does nothing in the game.
- `lua5.4 tests/ops_test.lua` and `lua5.4 tests/client_test.lua`, run from this folder.

## For developers

- **NUI callbacks:** `ready`, `result`, `request` (street panels), `ops:call`, `ops:close`, `ops:local` (facilities).
- **Message actions:** `init`, `open`, `close`, `toast`, `progress`, `progressEnd`, `hint` (street panels), `ops`, `opsPush`, `opsClose`, `guide`, `repair`, `counter`, `room`, `timer`, `zones`, `keys`, `keysState`, `sound`, `hum` (facilities).
- **Server callback:** `nzmw:ops`, one entry point. The requests behind it are in `server/ops/`, every one is checked there.
- **Client events:** `nzmw:ops:doors`, `nzmw:ops:world`, `nzmw:ops:view`, `nzmw:ops:out`, `nzmw:ops:use`, `nzmw:ops:dock`, `nzmw:ops:closed`. `nayzeee-moneywash:interior` fires on this client when somebody goes in (true) or out (false).
- **Tables:** `nzmw_ops`, `nzmw_crates`, `nzmw_bricks`, and the ones of the street pipeline in `sql/install.sql`.
- **Fonts:** Lexend, JetBrains Mono (SIL Open Font License) and Font Awesome Free, all local.

---

# The street pipeline

### What it does

| System | What happens |
|---|---|
| **Living machines** | Every prop is driven by server state, so everyone nearby sees the same thing: the door swings, money tumbles in the drum, the press runs, the blade drops, and the sheet goes from `moneycut_a` → `b` → `c`. A live status read-out floats above each machine. |
| **Read the bills** | Loads come in *Speckled*, *Ink bleed* or *Dye-pack burst*. Pick the wrong temperature and you ruin notes. Spin speed trades cycle time against noise (more 911 calls) and jam risk. Dye solvent halves the dye. |
| **Serial trace** | Every batch has a serial range and a heat value. Police with a **UV Serial Scanner** can scan a player or a machine and see where the money came from and the initials of whoever loaded it. The **re-serial press** reprints the serials and breaks that chain. |
| **Dynamic wash market** | One rate for the whole city. The more money everyone launders in the last hour, the lower it goes. Random street events (Treasury crackdown, Casino weekend…) push it up or down. |
| **Cook the Books** | Washed stacks are declared at a front as revenue split across that business's real lines (bar sales, private dances…). Drift from the usual mix or exceed the daily cap and suspicion rises, and an audit can follow. Every entry is signed. |
| **Clearing house** | Take full value to your bank after a delay, or cash out now at a fee. A Treasury audit on a front freezes part of anything still clearing there. |
| **Treasury audits** | Police and government roles can inspect a front's ledger. Flagged entries show the full name of whoever signed them. They can also order an audit by hand. |
| **Mid-cycle heists** | Anyone without keys can pry open someone else's running or finished machine with a crowbar. The owner gets a break-in alert. Cash ripped out mid-cycle comes out half-washed. |
| **Wear & jams** | Machines wear down. Jams stall the cycle and smoke until someone clears them in a timing minigame; a miss shreds bills. A repair kit resets wear. |
| **Crew line bonus** | When different people run consecutive stations within 45 minutes, the batch pays up to +15%. |
| **Private wash units** | Lease a unit through the laundromat's back door: GTA's counterfeit cash factory with all of its own equipment switched off. Each unit is its own routing bucket, so crews only ever see their own floor. Build it out with machine crates, manage it from the unit terminal (machines, crew keys, supplies, upgrades). |
| **Money counter** | A counting machine with a live screen everyone nearby can read, heist cash-counter sounds and banknotes flicking out. Counted & strapped stacks pay **+3% at the books**; it can also count your cash and dirty money just for show. |
| **Money pallet** | Finished loads nobody comes back for move onto a pallet that visibly fills with cash. Load them into a duffel, or risk someone grabbing a stack. |
| **Police raids** | 911 calls from inside a unit point to the door with the unit number. Police can breach any unit, scan and seize what they find. A door alarm upgrade warns the crew. |

---

### The laundromat (default setup)

Out of the box the operation lives in the **lev_laundromat MLO** (La Mesa, building origin `898.05, -1038.16, 34.25`):

- **Basement → wash room:** 2 washers on the north wall, the guillotine in the middle, the re-serial press along the south wall. Nine pieces of MLO clutter that sat where the machines go are hidden while the resource runs (`hide` in `config/locations.lua`).
- **Shop floor → 6 working coin washers:** the laundromat's own row of washers is hidden and the script's washers stand in their exact spots. They look like normal machines until someone loads one with dirty cash, and anyone in the shop can see the drum full of money. Delete entries from the `laundromat_shop` operation to keep some originals as decoration.
- **Money pallet (basement):** if a finished load sits in a machine for 3 minutes and whoever ran it isn't within 15 m, it gets moved onto the pallet so the machine frees up. The pallet shows stacks of money while it holds anything. **Load into duffel bag** to take your loads (bank-heist cash-grab animation, a duffel on the floor fills up). Others can **Grab a stack** (slow, alerts the owner, may call police); police can **Seize the cash**. The shop washers send their unclaimed loads down to the same pallet.
- **Back office → front business:** "Cook the books" at the office desk, with revenue lines for self-service machines, wash & fold, dry cleaning and vending.

The positions were worked out from the MLO's own `.ymap`/`.ytyp`, not tested in game. If anything sits a little off, fix it in game:

- **Move machine (admin):** target any idle machine, place it with the see-through preview (scroll to rotate, Shift for fine steps, E to confirm). The new spot is saved and survives restarts, and the server console prints the config line if you want to make it permanent.
- **Reset to config spot (admin):** undoes a move.

Admin means the `command.nzmw` ace (`group.admin` by default).

### Wash units (off by default)

1. **Lease:** at the laundromat's back room (`Config.Facility.entrance`), open **Wash units** and lease one ($250,000 from the bank by default). You're taken straight inside.
2. **Build:** at the **unit terminal** by the door, order machine crates under *Supplies* (washer, press, guillotine, counter, plus paper, solvent and repair kits). Use a crate inside the unit to place it with the see-through preview. The unit holds 6 machines, 10 with both expansion upgrades.
3. **Crew:** the leaseholder hands out keys by server ID under *Crew*. Key holders can enter, build and run machines; only the leaseholder renovates and takes keys back.
4. **Upgrades:**
   - **Soundproofing** cuts 911 calls from machines by 35% per level.
   - **Floor expansion** adds 2 machine slots per level.
   - **Door alarm** warns the crew when police breach.
5. **Police:** a 911 call from a unit lists it at the door. Police open **Wash units → Breach a unit**, force the door (10 s) and land inside that unit, where they can scan and seize.

Requirements:
- **The interior must be loaded.** That's GTA's biker counterfeit factory, which `bob74_ipl` loads.
- **Entity sets get switched off** each time someone enters, so the floor is always empty.
- **Kits only work inside a unit** by default. Set `Config.Placement.mode = 'world'` or `'both'` to allow building anywhere indoors.
- **Check the spawn point.** The point inside (`Config.Facility.interior.inside`) is the factory's usual door spot; nudge it if your build differs.

### Money counter

Target the counter:
- **Count & strap stacks:** feeds every uncounted Clean Stack you carry. The screen ticks up with the heist cash-counter sounds, and the stacks come out strapped (+3% at the books, shown as *strapped* in Cook the Books).
- **Count my cash:** shows your clean cash and dirty money on the screen. Roleplay only.

The screen is a DUI page (`web/counter.html`) drawn in the world, so everyone within 8 m can read it. The model, table, timings, bonus, sounds and particle effect are all in `Config.Counter`.

### Configure

| File | What's in it |
|---|---|
| `config/config.lua` | Frameworks, UI colours, props & offsets, dirty money sources, stage timings, wash program, wear, heat, theft, crew, market, books, audits, placement |
| `config/locations.lua` | Fixed operations (machines + decor + optional teleport entrance) and **front businesses** (categories, typical shares, daily cap) |
| `config/sv_config.lua` | Discord webhook + a dispatch hook (ps-dispatch / cd_dispatch / anything) |

**UI colours:** `Config.UI.accent` and `Config.UI.danger`.

**Dirty money:** QBCore `markedbills` (metadata `worth`), ox `black_money` items and the ESX `black_money` account all work out of the box. Add your own in `Config.DirtySources`.

**Shorter loop:** set `Config.Stages.printer.enabled = false` and/or `Config.Stages.cutter.enabled = false`. Items re-route automatically.

**Printer offsets:** the prop author didn't publish ped offsets for the press, so `Config.Offsets.printer` is a starting point. Set `Config.Debug = true` and run `/nzmw_offsets` to draw every offset in-game while you tune.

### Commands

| Command | Who | What |
|---|---|---|
| `/nzmw event` | admin | Force a market event |
| `/nzmw audit <frontId>` | admin | Force a Treasury audit on a front |
| `/nzmw rate` | admin | Print the current rate & saturation |
| `/uvscan` | police | Scan the nearest player (only when no target resource is running) |
| `/nzmw_offsets` | debug | Toggle offset markers |
| Move machine / Reset (target) | admin | Reposition any machine in game |

### Flow cheat-sheet

```
Dirty money ─▶ WASHER  open · load · close · program (temp / spin / solvent) · [jam?] · unload
           ─▶ Wet Cash ─▶ PRESS  + paper rolls · re-serialise · [jam?] · collect
           ─▶ Uncut Sheets ─▶ GUILLOTINE  feed · 3 timing cuts · bundle
           ─▶ Clean Stacks ─▶ FRONT  Cook the Books · clearing (bank) or instant (cash)
```

Payout = `amount × market rate × quality × (1 + crew) × (1 − heat penalty)`, minus the instant fee if you cash out now.

### Security notes

- The server owns every state change. Items only carry a batch id; value, heat, dye and quality never leave the server, so metadata can't be spoofed.
- Every callback checks distance, access, machine state and the session lock. The cutter enforces a minimum interval between cuts.
- The NUI can only reach a whitelisted set of server callbacks.

### Credits

Props & animations: **BzZz** — https://bzzz.tebex.io/ (props must stay unescrowed; point customers to the original pack for updates).
