# nayzeee-drugselling: stash bags + fence network

`/selldrug` street selling (baggies and your own drugs) is the low tier. Stolen goods go into a GTA VI style stash bag that only dealers buy, with rep, heat, levels, dealer orders, credit, dead drops, turf (built-in or OP Gangs), laundering and a live drug panel. Everything pays dirty money. Every value, payout, bag content, cooldown and item change happens on the server.

## Version
1.0.0

## Requirements
- `ox_lib`, `oxmysql`, `ox_inventory` and `ox_target`.
- `es_extended` (ESX Legacy) or `qb-core`. Set `Config.Framework`.

## Coming from CS-Drugselling 3.x
1. Delete the `CS-Drugselling` folder and change `ensure CS-Drugselling` to `ensure nayzeee-drugselling`. Don't run both.
2. In `ox_inventory/data/items.lua`, change `CS-Drugselling.useStashBag` and `CS-Drugselling.useBurner` to `nayzeee-drugselling.useStashBag` and `nayzeee-drugselling.useBurner`. The old names still work, but the new ones are safer.
3. Copy your own changes from the old `config.lua`, and your `html/voices` folder if you made voice lines.

The database tables (`cs_*`), events and the `cs_drugselling.admin` ace kept their names, so levels, rep, debts, zones, panel settings and permissions carry over. Two new tables, `cs_drug_bans` and `cs_phone_data`, are made on the first start.

## Install
1. Remove the old `svdden_drugsellingv2` folder and its `ensure` line, then drop in `nayzeee-drugselling`. Trap levels carry over because it uses the same `drug_selling_skills` table.
2. Paste `install/ox_inventory_items.lua` into `ox_inventory/data/items.lua`. Skip any items you already have.
   Copy `install/images/burner_phone.png` into `ox_inventory/web/images`. That is the phone's inventory picture.
3. In `server.cfg`, ensure the dependencies first, then `ensure nayzeee-drugselling`. The tables are created on start, and `sql.sql` is there if you prefer to run it yourself.
4. Move the fences to your map. Stand where a fence should be and run `/fencecoords` (admins only). It copies a `vec4(...)` for you.
5. Match `Config.Contraband` to the item names your robbery scripts give out.

## How loot gets into a bag
- **Any** item on the `Config.Contraband` list that lands in a player's pockets goes straight into the stash bag on their back. That includes robbery scripts, robbing another player, looting a stash, picking items up and admin `/giveitem`.
- With no bag, a new one starts automatically. Set `requireEmptyBag = true` to make players carry an `empty_stash_bag` first.
- **One bag on foot.** It fills until there's no space left (`capacity`, default 20). Loot that doesn't fit stays in the pockets.
- **Full bag → trunk.** Only full bags can be loaded (third eye on the boot). As soon as it's loaded, any leftover loot in the pockets starts the next bag.
- **Street baggies are never stashed.** Items in `Config.DrugList` stay in your pockets for street selling. You get them by skimming a brick (`/stashbag` → Skim).
- The **bag bar** on the right shows how full the bag is, its street value, and each new item as it goes in. It turns white and flashes "FULL" when the bag is full.

For robbery scripts that want to skip the pockets entirely:
```lua
exports['nayzeee-drugselling']:StashLoot(source, 'rolex', 2)     -- server side
local bag = exports['nayzeee-drugselling']:GetCarriedBag(source) -- { units, capacity, value, full, contents }
```

## Fences
Target the fence and pick **Talk to …**. The camera zooms in on their face for a conversation. Pick options with the **1–4** keys or the mouse.

Every deal is **wired to the bank**. Hand a bag to a dealer and a few seconds later a text lands on the burner phone with the amount. There are no map blips: text a dealer *Where you at?* on the burner to get a GPS pin.

| Dealer | Narcotics | Jewelry | Marked | Notes |
|---|---|---|---|---|
| **Tigran** | **1.15** | 0.35 | 0.30 | Best for drugs, worst for everything else. Holds a hazard can. |
| **Dusty** | 1.00 | 0.50 | 0.40 | Drop box. Wired 15–30 s after you leave the bag. Hits a bong. |
| **OG Tre** | 0.60 | 0.70 | **1.10** | Best for marked bills. Holding his phone out. |
| **Kenji** | 0.50 | **0.95** | 1.00 | Best for jewelry. After 5 deals, his driver **Shorty** collects bags from his garage for a 15% cut. Holds a combat shotgun. |
| **Big Purp** | 1.05 / 0.45 | 1.05 / 0.45 | 1.05 / 0.45 | Wants one thing at a time and switches every 20 minutes: 1.05 for what he wants, 0.45 for the rest. Ask him (or text *Rates?*) to find out. Holds a Draco. |

Numbers are multipliers of an item's base value. Everyone except Big Purp also drifts ±10% every 30 minutes.

- **Marked bills** need a `dyepack_jammer` (one is used per sale) or a risky manual disarm in the conversation. Without either, the fence refuses that bag (`noJammer = 'reject'`) or the bills get ruined (`'ruin'`).
- Each dealer's lines live in `lines` in the config: `greet, noBag, done, hot, rates, bye, cooldown, cancel` (plus `want_narcotics/jewelry/marked` for Big Purp and `pickup, garage` for Kenji). The burner text when the money is sent is `texts.paid`.
- Hand props and weapons: `prop = { model, bone, pos, rot }`, `weapon = 'WEAPON_X'`, `actionMode = true` for a ready stance.

## Voices (Fish Audio)
Dealers speak their lines from MP3 files in `html/voices`. The files are made once and ship with the resource, so nothing contacts Fish Audio while people play and buyers don't need an account or a key.

**Make the voices**
1. Install [Node.js](https://nodejs.org) 18 or newer.
2. Pick a voice for each dealer on [fish.audio](https://fish.audio). Copy the id from its link (`fish.audio/m/<id>`) into that dealer's `voice = { id = '...' }` in `config.lua`. `style` holds emotion tags that only Fish sees.
3. On Windows, double-click `tools/make-voices.bat` and paste your API key. It is used for that run only and is not saved.
   On Linux or macOS: `FISH_API_KEY=your-key node tools/fish-voices.js`
4. Restart the resource.

**Good to know**
- After you change a line, run it again. It makes the missing clips and deletes the old ones. An edited line is silent until then.
- `node tools/fish-voices.js --check` says READY or lists what is missing. `--dry` shows the text it would send, `--only=vonny` does one dealer, `--force` remakes everything.
- After changing a voice id, remake that dealer: `node tools/fish-voices.js --only=vonny --force`
- Never put the API key in `config.lua` or any other file in this folder.

## NaySung burner phone
Use the `burner_phone` item, or `/burner` with the item in your inventory. Each phone gets its own SIM number on first use.

It works like a normal phone: lock screen with notifications, home screen with widgets, a quick panel (click the top bar), recent apps, and home and back buttons. **ESC** or **Backspace** goes back.

| App | What it does |
|---|---|
| Messages | Dealers and other players. Dealers have quick replies: *Rates?*, *Where you at?* (sets GPS), *We square?*, *Got a drop spot?* (Known+), and *Send your driver* for Kenji. Players get normal texts and a share-location button |
| Phone | Keypad, call log and contacts. Call any burner number, or call a dealer. Save, edit and block numbers |
| Maps | You, the hood zones, your open drop, and every dealer you asked for a location. Tap to set GPS |
| Wallet | Dirty money, the last 7 days, every payout, and what you owe |
| Street | What you can sell where you stand, whose turf it is, and start or stop selling |
| Jobs | Dealer orders, debts and your dead drop with timers |
| Market | What each dealer pays right now. A dealer shows up once you're Known with him |
| Rep, Levels | Rep with every dealer, street and stash bag levels, heat, and your crew's turf money |
| Notes, Clock, Calculator | Notes stay on the SIM. The clock has a stopwatch and a timer |
| Snake, 2048 | With high scores |
| Settings | Sound, do not disturb, airplane mode, brightness, size, wallpaper, lock screen, blocked numbers, burn SIM |

- **Voice on player calls** needs `pma-voice`. For another voice script, set `Config.Burner.setCall`. Turn calls off with `Config.Burner.calls = false`.
- **Burn SIM** destroys the phone with every text, contact and note on it. The next burner gets a new number.
- **Evidence:** whoever opens someone else's burner can read its texts, contacts, call log and notes. They can't send, call or change anything.

## Street selling (/selldrug)
The original street hustle, kept the way it was with three upgrades: you pick what you sell, buyers keep coming, and they come faster as you level up.
1. Stand in a hood zone and type `/selldrug` (or `/selldrugs`).
2. Pick a drug from the menu (or *Sell whatever they want*). It shows your price range for your level and whose turf you're on.
3. You take the call, then buyers walk up one after another and buy with the hand-off animation. You get **dirty money**.
4. It stops when you run out, walk more than 30 m off your spot, get in a car, or type the command again.
- **Walk-up:** third eye on any local → *Sell drugs* → pick the drug → he buys. Each local only buys once per 15 minutes.
- **Street level** (trap points, `Config.levels`): every level pays more per sale and makes buyers come quicker (`speed`).
- Only `Config.DrugList` items sell on the street. Stolen goods (`Config.Contraband`) never do: they go in the stash bag for the dealers. Both lists can be edited live in the drug panel.
- Every sale can get called in (more with heat and people watching).

## Stash bag level
Separate from the street level. Every dollar a dealer pays you adds bag points (`Config.BagLevels`): Runner → Mover → Connect → Supplier → Cartel. Each level adds a % to every dealer deal and makes dealer cooldowns and payouts quicker.

## Territory
Hood zones can be owned by a crew. Draw them on the map in the drug panel (Turf page):
1. Press **New zone** and click around the area. 3 to 40 points.
2. Drag a point to move it, drag a small dot between two points to add one, right click a point to remove it. **Add where I stand** uses your position.
3. Give it a name, an owner and a cut, then **Save** (Ctrl S).

**Change shape** edits a zone later, and turns an old circle into a drawn zone. **Show in game** puts walls along the edge for a minute, only for you. The server checks every sale against the shape. If your marker on the map is a little off, adjust `Config.Map`. The in-game map has no polygon blips, so drawn zones are filled with thin strips and slanted sides can look slightly stepped.

 Outsiders selling there pay the owners a cut (default 10%) and get extra heat, and the owners get a text with a map ping. Owners selling at home get +5%.
- **Built-in:** set owners in the drug panel (Turf tab). A crew is a job, a QB gang, an ESX job2 or an OP Gangs org (`Config.Territory.group`). Owners collect the turf money from the burner's Levels tab.
- **OP Gangs (op-crime):** with `provider = 'auto'` it takes over as soon as op-crime is running. Owners come from OP's turf zones and loyalty (51%+). Every /selldrug sale inside an OP turf zone is reported with `op-crime:drugSold`, which counts for loyalty and gang EXP like OP's other drug script integrations. The owners' cut goes into the gang's dirty money (`op-crime:addOrganisationMoney`). Zones in a rivalry take no cut. /selldrug also works anywhere inside an OP turf zone (`sellInTurfZones`).

## Credit (fronting)
Trusted+ with a dealer that has `front` in his config (Dusty, Big Purp, Tigran, OG Tre by default): ask him in person to front you product. You owe the amount by the deadline (60 min), paid in dirty money in person. Anything that dealer pays you while you owe him goes to the debt first.
- Late: you lose rep with him, and he only talks about the money (no deals, no orders, and he won't answer texts) until you pay.
- Owe more than `bigFront` and stay late: he sends armed people after you, again every 30 minutes until it's paid.

## Dead drops
Known+ can text a dealer *Got a drop spot?* He marks a spot (a street 250-700 m away, or one of your fixed spots from the drug panel). Leave the stash bag there (third eye on the bin bag) and the money comes a few minutes later, a little under his normal price.
- No hand-off means no witnesses.
- Police: every drop can be tipped off (`tipChance`), and `/stakeout` (police) reports every drop made in that area for 30 min. Tipped police get a pin and can *Search the drop*. If they get there before the money moves, the bag is seized and no money comes.

## Dealers, heat and the economy
- **Payouts:** dealer money is dirty money (`black_money`) and lands 3-8 s after the handoff, with a burner text.
- **Quality:** product you skimmed from a brick gets cut. Cut and Trash pay less, and Tigran won't touch anything under Pure (`minQuality = 90`).
- **Market saturation:** flooding one dealer with one category drops what he pays (down to 60 %). It recovers over time.
- **Dealer heat:** every sale and police call heats a dealer up. Past the limit, he texts his regulars "block's hot" and goes dark for 8-15 min. His ped is gone and he won't answer.
- **Laundering:** OG Tre (Known+) washes your dirty money into the bank for a 25% cut (less with better rep), paid back in 5 pieces, 2 minutes apart.
- **Police alerts:** go out through `Config.Police.dispatch`. `'auto'` picks the first one running from wasabi_mdt, cd_dispatch, rcore_dispatch, ps-dispatch, qs-dispatch and core_dispatch. Anything else uses `Config.Police.custom`, where you call your own export. wasabi_mdt has its own section below.

## wasabi_mdt

When wasabi_mdt is running, nayzeee-drugselling uses it with no setup. Full notes are in `install/wasabi_mdt.md`.

- **Calls go into the MDT.** Street sales, dealer sales and money washing that get called in show up on the MDT dispatch board, HUD and map. The server makes these calls through wasabi's server `CreateDispatch` export, so players can't fake or spam them. The seller's game only sends back the street name.
- **Dead drops** that get tipped off, or that a `/stakeout` catches, are also logged as MDT calls with the drop's street. Officers can search the drop before the dealer picks it up.
- **Priorities:** street sale 2, dealer sale 3, dead drop tip 3, stakeout hit 4. The street-sale priority and the caller name can be changed in `Config.Police.mdt`.
- **Who counts as police:** the jobs in `Config.Police.jobs` (police, sheriff, state, sasp and lssd), plus anyone wasabi_mdt says is an officer (`Config.Police.mdtOfficers`). Only on-duty officers count toward `Street.minCops` and get drop tips. Seizing bags, searching drops and `/stakeout` work for any officer.
- **Call type:** add the `drugs` type to wasabi_mdt's config so calls show as Narcotics Activity with a cannabis icon. Without it, they show as Public Disturbance.

## Drug panel (`/drugpanel`)
Staff with the `cs_drugselling.admin` ace or an ESX/QB admin group (`Config.Admin.groups`). The server checks permission on every action, and every change is logged with who did it.

Keys: **Ctrl K** finds any page, player, dealer or setting. **Ctrl S** saves edits on Items and Turf. **R** refreshes. **Right Shift** hides the panel so you can walk around, and brings it back. **ESC** goes back or closes.

| Page | What it does |
|---|---|
| Overview | Today against yesterday, payouts by hour, where the money came from, top earners, and a list of things that need a look |
| Analytics | 7, 14, 30 or 90 days: money per day and per hour, by source, dealers, street products, top earners |
| Players | Online players, or search everyone who ever sold. Levels, rep, heat, stash bag, orders, debts and earnings. Text, teleport, give orders, stop selling, take the bag, wipe progress, or block a player |
| Police & Heat | Who is on duty, hottest players and dealers, stakeouts, clear heat for one or all |
| Dealers | What each one pays and why. Send dark, set heat, pick what he wants, reset flooding, text his customers, and move him to where you stand |
| Orders | Every open dealer order. Add your own, extend or cancel |
| Fronts, Dead Drops, Payouts | Every debt, drop and payment on its way, with actions |
| Stash Bags | Every bag on the server: where it is, what is inside, what it is worth |
| Items | Prices, amounts, XP, bag space, add from ox_inventory, and change a whole list by a percentage |
| Turf | Draw zones on the map or use circles. Owners, cuts, hot spots and turf money. With OP Gangs it also lists its zones |
| Events & Switches | Timed events (double money, double XP, police crackdown or your own numbers) and on/off switches for each part of the script |
| Deal Simulator | Works out a deal step by step with your current settings |
| Logs | Payouts and panel changes, with search and CSV copy |
| Changes & Backup | Everything that differs from `config.lua`, with export and import |
| Health Check | Missing items, stopped resources, no zones, no dispatch |
| Settings | Every setting with an explanation, its range and its `config.lua` value |

Settings apply right away for everyone, are saved in `cs_overrides` and survive restarts. Events are not saved: a restart ends them.

To give the panel to a group: `add_ace group.admin cs_drugselling.admin allow`

## Garage pickup (Kenji + Shorty)
1. Get 5 deals with Kenji, then ask him in person or text *Send your driver*.
2. At his garage (third eye in the garage zone), leave the bag from your back or the bags in your trunk.
3. Text *Bags are in*. Shorty drives up in his Burrito, loads the bags, and the money is wired minus his cut. The payout happens even if you leave.

## Risk
If you're downed or cuffed while carrying a bag, it drops on the ground. Anyone can grab it, and police jobs can seize it as evidence. Dropped bags vanish after 60 minutes.

## Hooks (config.lua)
- `Config.IsDowned` / `Config.IsRestrained`: point these at your death and cuff scripts.
- `Config.Bags.clothing`: MP characters wear GTA's heist duffel (bag slot 5, drawable 45) while carrying, and get their own bag or backpack back afterwards. If your appearance menu saves outfits while someone is carrying, the duffel can end up in that saved outfit. Set `clothing = false` to use the prop instead.
- `Config.Bags.prop`: the back bag prop for non-MP ped models.

## Dealer peds
Every dealer uses a base-game GTA ped (no streamed add-on peds), picked for the role:
- Dusty: `a_m_y_methhead_01`, trailer park meth cook (White American)
- Big Purp: `g_m_y_ballaorig_01`, Ballas OG hood dealer on Grove Street (Black American)
- Kenji: `g_m_m_chiboss_01`, jewelry and hot cash fence. Speaks Japanese (voice), English subtitles
- Tigran: `g_m_m_armboss_01`, Armenian mob boss, product supplier (Armenian)
- OG Tre: `g_m_y_famdnf_01`, Families OG at Forum Drive, launders money (Black American)
- Don Miguel: `g_m_m_mexboss_01`, cartel boss in a Vinewood Hills mansion, best price for cocaine (Mexican)
- Shorty (Kenji's driver): `g_m_y_famca_01`, Families (Black American)

To change a dealer's ped, set his `model` in config.lua. You can also pick a fixed outfit with `components = { { slot, drawable, texture }, ... }`; without it the ped uses its default look.

## Preview without the game
Open `html/index.html` in a browser. It loads sample data from `mock.js`. Add `#phone`, `#ring`, `#dialog`, `#hud` or `#toasts` to the address for the other screens. In game none of this is loaded.
