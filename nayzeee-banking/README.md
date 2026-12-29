# 🏦 NAYZEEE Banking

Immersive banking for **ESX Legacy, QBCore and Qbox** — personal, shared, society and savings accounts, physical cards with PINs and limits, credit-scored loans, bills, and scheduled transfers. Built on the NAYZEEE v5 design language (black · white · teal `#08afa2` · red `#e5484d`, Lexend).

---

## 📦 Dependencies

| Resource | Required | Notes |
|---|---|---|
| A framework | ✅ | `es_extended` (ESX Legacy 1.9+), `qb-core` or `qbx_core` — `Config.Framework = 'auto'` finds it |
| OneSync | ✅ | The server checks where a player is before cash moves |
| `oxmysql` | ✅ | Database layer |
| `ox_lib` | ✅ | Callbacks, notifications, input dialogs |
| `ox_target` | ⭕ | Optional — falls back to a key press |
| `ox_inventory` | ⭕ | Optional — cash moves through the `money` item |

---

## 🔧 Install

1. Nothing to import: the tables are created on first start (`install/install.sql` is there if you would rather run it yourself).
2. Drop the folder in `resources/[nayzeee]/nayzeee-banking`. **The folder must be named exactly `nayzeee-banking`** — every export, event and NUI callback is namespaced to it. Rename it and the resource prints the reason and stops itself rather than half-working.
3. Add to `server.cfg` **after** your framework (`es_extended`, `qb-core` or `qbx_core`) and your inventory:
   ```cfg
   ensure nayzeee-banking
   add_ace group.admin nayzeee.banking allow
   ```
4. Open `config.lua` and set your bank locations and society jobs. For Discord logs put the webhook in `server.cfg`, not config.lua (players download config.lua): `set nzbank_webhook "https://discord.com/api/webhooks/..."`, or paste it in `/bankingmanager`.
5. Restart the server. Personal and society accounts are created automatically.

On start the server console prints one block: the logo, then a **Server** section with a row per check (ox_lib, oxmysql, OneSync, framework, inventory, database, cash, billing, payroll), anything worth knowing under **Notes**, and a closing **Ready** line. A `WARN` or `FAIL` row says what is wrong and what to change. After startup every line from this resource starts with `[NayZeee Banking]` and its level.

{% hint style="warning" %}
**On QBCore or Qbox this replaces the bank UI and ATMs of `qb-banking` / `Renewed-Banking`.** Remove them — or, if other scripts on your server read society money from them, keep them running with their bank and ATM locations turned off. Their society balances (qb-banking on current QBCore, Renewed-Banking on Qbox, qb-management or `management_funds` on older QBCore) are kept in step automatically, through their own exports.

Start this resource **after** your framework: `ensure qb-core` (or `qbx_core`), then your inventory, then `ensure nayzeee-banking`.
{% endhint %}

{% hint style="info" %}
Existing money is not migrated. If you're moving off another banking script, run a one-off query to copy `users.accounts` bank balances into `nz_bank_accounts.balance`.
{% endhint %}

---

## ⚙️ Key settings

| Setting | Default | Description |
|---|---|---|
| `Config.Accounts.startingBalance` | `2500` | Balance a new personal account opens with |
| `Config.Accounts.transferFee` | `0.0` | Fraction taken on player-to-player transfers |
| `Config.Accounts.societyAccess` | table | Job → grades allowed to reach the society account |
| `Config.Cards.maxPerAccount` | `3` | Cards allowed per account |
| `Config.Cards.express` | `{ enabled = true, threshold = 2500 }` | Contactless: payments under `threshold` skip the PIN |
| `Config.ATM.requireCard` | `true` | An active card is needed to use an ATM |
| `Config.ATM.pinAttempts` | `3` | Wrong PINs before the card auto-blocks |
| `Config.Savings.interestRate` | `0.001` | Paid every `payoutMinutes` (0.1%; about 2.4% a day of uptime at 60 minutes) |
| `Config.Loans.tiers` | table | Amount, interest, term and credit gate per tier |
| `Config.Credit.bands` | table | Score → label shown in the UI |
| `Config.Bills.latePenalty` | `0.15` | Added once a bill goes overdue |
| `Config.Bills.autoPayMax` | `25000` | Bills above this always wait for the player, even with auto-pay on |
| `Config.DirectDeposit.enabled` | `true` | Players choose bank or cash for wages |
| `Config.Locale` | `'en'` | Which file in `locales/` the client prompts and notifications come from |

**Translating.** Copy `locales/en.lua` to, say, `locales/de.lua`, change `Locales['en']` to `Locales['de']`, translate the right-hand side and set `Config.Locale = 'de'`. A line you leave out falls back to English, and a key with no English line shows as the key itself rather than breaking anything. So far this covers the branch prompts and target labels, the notifications raised on the client and the phone-store text; messages written by the server scripts are still English in those files. The text inside the bank UI, the ATM screen and the phone app lives in the `web/` files and is edited there.

---

## 💳 What's in it

**Accounts** — personal, savings, shared (up to 8 members with per-member deposit / withdraw / transfer rights) and society accounts gated by job and grade.

**Cards** — four types (debit, secured, unsecured credit, platinum credit) with real credit lines, statements, minimum payments and interest. Four styles, 4-digit PINs, daily spend limits with a live meter, express contactless, freeze / unfreeze, report lost, paid replacements, and an optional physical inventory item. Wrong PINs at an ATM block the card.

**Loans** — four tiers gated by credit score. Instalments pull automatically, missed payments cost credit, three misses default the loan and add a penalty. Early payoff refunds part of the interest.

**Credit score** — 0–850, moved by on-time payments, late payments, cleared loans, card usage, overdraft and defaults. A history chart and a full report show what is raising or lowering it. Defaulted players cannot borrow again until they settle.

**Printed papers** — receipts, statements and credit reports print as items players can keep or hand to each other.

**Savings** — interest on a timer, deposit and withdrawal tracking, optional savings goal with a progress ring.

**Bills** — jobs on the issuer list can invoice a player from their society account. Overdue bills gain a late fee. Players can switch on auto-pay.

**Society payroll** — optional. ESX pays wages by default; switch `Config.Payroll.mode` to `bank` and management sets a wage per grade instead, with direct deposit honoured.

**Investments** — an in-bank market with hoverable price charts, risk ratings, a portfolio allocation view, trade history, live order previews, average entry pricing, and separate realised and unrealised profit. Hands price control to `nayzeee-trading` when it's running.

**Joint cards** — member-specific cards on shared accounts with their own daily limits.

**Billing bridge** — invoices from esx_billing, okokBilling, Quasar, Wasabi, BCS Company Manager, RX, TGG, Bablo, QBCore and lb-phone show in this bank's Bills tab and can be paid there.

**Scheduled transfers** — standing orders on an hourly, daily or weekly rhythm. Pauses itself after three failed runs.

**ATMs** — a cut-down terminal: balance, deposit, withdraw, transfer, bills. Card and PIN gated.

**Physical cash** (optional) — every dollar a real $1–$100 banknote, with smart payment and automatic change, and exports for shops, jobs, robberies and fines.

**Tellers** — cash at a branch goes over the counter: the teller counts it through a money counter and slides it across for you to pick up, or takes your deposit and counts it.

**Account tiers** — Starter, Silver, Gold and Black (rename them in config). Each one sets how much the checking account and the Vault can hold and adds perks (taxi, property and customs discounts, Vault interest). Players move up on their own as their Vault grows.

**The Vault** — savings that are locked away: safe from death, fines and bail. Optionally released with a cooldown and a penalty.

**Pending money** — money that would push checking over its cap waits in Pending until there is room, then the player claims it.

**Pocket cash and digital money** — a cap on cash carried out of the bank, an optional cash wipe on death, and a threshold above which purchases must be paid by bank.

**ATM finder** — one click sets a waypoint to the nearest ATM.

---

## 💳 Card types

Every card is one of four types, set in `Config.CardTypes`. The `kind` field decides how it behaves:

| Type | Kind | Entry | How it spends |
|---|---|---|---|
| Debit Card | `debit` | No credit check | Straight from the linked account |
| Secured Card | `secured` | Deposit, any score | A credit line equal to the deposit you put up |
| Unsecured Card | `credit` | Score 500+ | A credit line with no deposit |
| Platinum Credit | `credit` | Score 700+ | The high line at the lowest rate |

A secured card holds the deposit until the card is closed, then returns it — so a player with a wrecked score can rebuild one by paying their own money back on time. Closing a card with a balance is refused while `closeRequiresZero` is on.

Add, remove or rename types freely. Each entry takes `label`, `price`, `minCredit`, `apr`, `creditLimit` (or a `deposit` block for secured), `dailyLimit`, `item` and `blurb`.

---

## 🧾 Credit lines

Credit and secured cards run a real billing cycle. Charges build a balance, a statement is cut on a timer with a minimum payment, interest is applied to whatever is carried, and missing the minimum adds a late fee and costs credit score. Three misses freeze the card until the balance clears.

| Setting | Default | Description |
|---|---|---|
| `Config.CreditCards.statementMinutes` | `120` | How often a statement is cut |
| `Config.CreditCards.dueMinutes` | `60` | Time to pay after a statement lands |
| `Config.CreditCards.minPaymentPct` | `0.10` | Minimum payment as a share of the balance |
| `Config.CreditCards.minPaymentFloor` | `250` | ...but never less than this |
| `Config.CreditCards.lateFee` | `500` | Added when a statement goes unpaid |
| `Config.CreditCards.missedBeforeFreeze` | `3` | Missed statements before the card freezes |
| `Config.Credit.highUtilisation` | `{ threshold = 0.80, score = -6 }` | Running a line above `threshold` costs `score` at statement time |

Shops, fuel pumps, rentals — anything can take a card:

```lua
local ok, msg = exports['nayzeee-banking']:chargeCard(cardId, 4200, 'Premium Deluxe Motorsport')
local ok, msg = exports['nayzeee-banking']:chargeCardByNumber('4417 0921 5530 8812', 860, 'Ammu-Nation')
```

Debit cards route the charge to the account, credit cards to the line. The caller doesn't need to know which.

---

## 🎒 Inventory items

Set `Config.Cards.physicalItem = true` and each card type hands out its own item, carrying the card id, holder, account and last four digits in metadata. `install/items.md` has the block for ox_inventory, qb-inventory, qs-inventory and ESX.

`install/images/` has a 3D icon per card type. On ox_inventory each card shows the style the player picked, and changes when they restyle it (`Config.Cards.skinImages`): those pictures are served straight from the resource (`web/images/cards/`), so there is nothing extra to copy. Other inventories show the per-type image.

The same renders are in the bank itself (`web/images/cards/`): every card in your wallet list shows as its own card, ordering or restyling a card shows a big preview and the four styles to click, the phone's card chips show the card, and the ATM screen shows the card you put in. The live card on the Cards page is drawn to match — gold chip, contactless mark, type badge — and leans toward the mouse.

Every entry must be non-stackable — the `cardId` in the metadata is what ties an item to a specific card, and two cards sharing a stack would share an identity. The default ESX inventory keeps no metadata, so leave `physicalItem = false` there.

Using the item shows the card's details. It also means cards can be stolen, planted or handed over in RP — pair it with `markCardStolen`.

**At an ATM the card you carry is the card that goes in.** With more than one on you, the player picks which. No card on you, no ATM. A card that isn't yours still works — on its own account only, with its PIN, inside its daily limit — so a stolen card is worth something, and the owner should report it. Three wrong PINs block it. Replacing a card swaps the holder's item for the new one; old plastic stops working.

---

## 💼 Society payroll

Bosses set a wage per job grade from the **Society** tab. Grades come straight from ESX, so nothing needs listing twice. Wages are drawn from the society account on the interval the boss picks and land in each employee's personal account — or their pocket, if they turned direct deposit off.

| Setting | Default | Description |
|---|---|---|
| `Config.Payroll.maxWage` | `25000` | Highest wage a boss can set per grade |
| `Config.Payroll.minDuty` | `false` | Require a duty flag before paying |

If the society account cannot cover a run, the payment stops and every manager online gets told.

---

## 📈 Investments

A market lives inside the bank. Prices walk on a timer with a pull back toward their starting value, capped by a floor and ceiling per asset. Buying and selling both charge a fee, positions are tracked with an average entry price, and realised profit is banked separately from unrealised.

| Setting | Default | Description |
|---|---|---|
| `Config.Market.tickMinutes` | `5` | How often prices move |
| `Config.Market.tradeFee` | `0.01` | Charged on both sides of a trade |
| `Config.Market.minTrade` | `100` | Smallest order |
| `Config.Market.maxHolding` | `5000000` | Cap on one player's position per asset |
| `Config.Market.assets` | table | Ticker, label, starting price, volatility, floor, ceiling |

The Investments page fits on one screen (the asset and its chart on the left, the market and your portfolio or recent trades on the right) and explains itself: a short *How it works* popup, a detail view per asset with a 1h / 6h / 24h chart you can hover for the price at any point, its day's high, low and change, a risk rating and what kind of asset it is, your position and its profit, and a live preview of every order (units, fee, total, break-even price) before you confirm. Your portfolio shows as an allocation bar with each holding's share and return, and the last trades are listed under it.

{% hint style="info" %}
If `nayzeee-trading` is running it becomes the price feed on its own and the internal walk stands down; when it stops, prices tick here again. Staff can set a price by hand in the Banking Manager's Market page.
{% endhint %}

---

## 👥 Joint cards

A shared-account owner can issue a card to one specific member from the **Shared** tab. The card carries its own daily limit, so a crew boss can hand out spending power without granting withdrawal rights on the account itself.

| Setting | Default | Description |
|---|---|---|
| `Config.Cards.member.maxPerMember` | `1` | Cards one member may hold on one account |
| `Config.Cards.member.limit` | `2500` | Starting daily limit on a member card |

The owner always sees and can freeze the member cards on their account.

Members see and can change the PIN on their own card. Everything else — limit, style, freezing, destroying — stays with the owner.

---

## 🔌 Billing bridge

Invoices raised by other creators' resources land in this bank instead of their own tables, so players only ever look in one place. Handlers are always registered and simply never fire if that resource isn't installed.

When the billing resource is **not** installed, its events are caught and the bill is raised here instead:

| Resource | Event caught |
|---|---|
| esx_billing | `esx_billing:sendBill` |
| okokBilling | `okokBilling:createInvoiceSociety`, `okokBilling:createInvoicePlayer` |
| lb-phone | `lb-phone:invoice:create` |
| Anything else | `nz_bank:bridgeBill` |

### Keeping your billing script

When one of these **is** running, it keeps its own invoices, and they show in the Bills tab and on the phone beside this bank's, tagged with where they came from. Players pay them here.

| Script | Invoices read from | Paid by |
|---|---|---|
| esx_billing | `billing` table | This bank, from any account; society bills go to the company account, private bills to the sender. Fires `esx_billing:paidBill` as esx_billing does |
| okokBilling V3 | `getInvoices` export | Its `payReference` export, from the personal account, so okok's VAT, author cut and society payout apply. Late fees are included. Older okokBilling: read from the `okokbilling` table and paid by this bank from any account |
| Quasar Billing (`qs-billing`) | `GetPlayerInvoices` export; part-paid invoices show what is left | Its `PayInvoice` export from the bank, so Quasar's VAT and society payout apply. Older Quasar: read from the `qs_billing` table and paid by this bank |
| BCS Company Manager | `billings` table | Its `PayBill` export, from the personal account, so the company balance and employee cut are BCS's own; checked against the bill's status afterwards |
| RX Billing | `GetPlayerInvoices` export (incoming) | Its `PayInvoice` export, from the personal account; checked with `GetInvoiceById` afterwards |
| Wasabi Billing | `GetInvoicesByIdentifier` export (only invoices addressed to the player) | Its `PayInvoiceByReference` export from the bank, so Wasabi's VAT and society payout apply. The total shown includes VAT |
| TGG Billing | its invoice table, found on start (read only); invoices still awaiting acceptance are left out | Its `PayInvoice` export, from the personal account; the total includes the company's tax |
| Bablo Billing | its invoice table, found on start (read only) | Its `payInvoice` export, from the personal account |

New invoices from these scripts are noticed while the player is in the city (`Config.Bridge.watch`, every 30 seconds by default):

- an open bank or phone updates by itself, and so does one when an invoice is paid inside the billing script
- the player gets a **New bill** alert, unless they turned notifications off in Settings
- players who switched on **auto-pay** in Settings have it paid straight away when their personal account covers it (needs `Config.Bills.autoPay`). Only a **company's** invoice is ever auto-paid, never one another player sent, and never above `watch.autoPayMax` (default 10 000)

If your billing script already sends its own alert, set `watch.notify = false` so players are not told twice. Late fees and due dates stay the billing script's own; this bank adds none of its own on top.

Turn any of them off, or point one at a renamed table, in `Config.Bridge.external`. On start each one checks that the tables, columns or exports it uses are there; if a version has changed its layout, that adapter switches itself off and the console says what it looked for, rather than reading the wrong thing. The adapters live in `server/sv_invoices.lua`, which is left open so you can adjust one to your version.

{% hint style="info" %}
TGG and Bablo have no export that lists a player's invoices, so their invoice table is found in the database and only read; paying still goes through their own export. The console names the table it found on start. If it picks the wrong one, set `table` for that script in `Config.Bridge.external`.
{% endhint %}

{% hint style="warning" %}
Event names drift between forks and versions. If a billing resource isn't coming through, check its actual event name and set it in `Config.Bridge`.
{% endhint %}

Other creators can bill without touching events at all:

```lua
exports['nayzeee-banking']:sendBill(playerId, 'mechanic', 2500, 'Engine rebuild', 'T. Kane')
```

---

## 🏅 Tiers, the Vault and Pending money

Switch it all off with `Config.Tiers.enabled = false`: the bank then works as before, with ordinary savings.

```lua
Config.Tiers = {
    enabled    = true,
    stackPerks = true,   -- a tier keeps the perks of the ones below it
    pendingDays = 0,     -- days Pending money waits before it lands over the cap anyway (0 = never)
    levels = {
        { id = 'starter', label = 'Starter', unlockAt = 0,      checkingCap = 15000,   savingsCap = 5000 },
        { id = 'silver',  label = 'Silver',  unlockAt = 5000,   checkingCap = 100000,  savingsCap = 10000,   perks = { taxi = 0.20 } },
        { id = 'gold',    label = 'Gold',    unlockAt = 10000,  checkingCap = 500000,  savingsCap = 100000,  perks = { property = 0.20 } },
        { id = 'black',   label = 'Black',   unlockAt = 100000, checkingCap = 2000000, savingsCap = 2000000, perks = { customs = 0.10, interest = true } },
    },
}
```

**Moving up.** A tier is reached when the Vault balance hits its `unlockAt`. Tiers never go down, so spending doesn't cost a player their card. Keep each `unlockAt` at or under the Vault cap of the tier before it, or nobody can reach it; the startup block warns you if one can't be reached. New players are placed by the savings they already hold. Staff can set a tier with the `SetTier` export.

**Checking caps and Pending.** Money that would push the checking account over its cap (pay, transfers, deposits, refunds) isn't lost: the part that doesn't fit goes to **Pending**, and the player gets a notice. The Pending page and the phone show it, and **Claim** moves as much as fits, oldest first. Money staff add in the Banking Manager and loan payouts skip the cap.

**The Vault.** With `Config.Vault.lock = true` money moved into the Vault stays there. Nothing can take it: not withdrawals, transfers, fines, bills, overdraft or death. Only staff in the Banking Manager can.

```lua
Config.Vault = {
    lock = true,              -- false lets players release money...
    release = {
        cooldownHours = 24,   -- ...once every 24 hours
        penalty = 0.10,       -- 10% of what is released is kept by the bank
        min = 100,
    },
    minDeposit = 1,
}
```

Interest on the Vault is a perk: with tiers on, only tiers whose perks include `interest = true` earn it.

**Pocket cash.** `Config.Pocket.cap` (default $20,000) is the most cash a player can carry out of an ATM or teller. With `Config.Pocket.autoWipe = true` cash on hand is lost on death (checked against the ped on the server). Most servers leave that off and call `WipePocketCash` from their own death or hospital script instead.

**Digital money.** Purchases at or over `Config.Digital.threshold` (default $1,000) should be paid from the bank. The bank can't stop another script taking cash, so shops ask with `MustPayDigital` / `CanPayCash` and charge with `RemoveDigitalMoney`, below.

**Cash only goes in at a counter.** Cash deposits are made at an ATM or a branch teller; the phone and the bank menu away from a branch can move money but not take cash.

**ATM finder.** The **Find ATM** button in the sidebar, on the dashboard and in the phone sets a waypoint to the nearest ATM. It uses the machines streamed around the player first and then the list in `Config.ATMFinder.locations`, so add your own map's ATMs there.

### Using it from other resources

```lua
local B = exports['nayzeee-banking']

-- a $1,500 car part: bank only
if B:MustPayDigital(1500) then
    if not B:CanAffordDigital(src, 1500) then return notify(src, 'Not enough in the bank') end
    local ok, why = B:RemoveDigitalMoney(src, 1500, 'Customs: turbo')
end

-- a taxi fare with the player's tier discount
local price, off = B:ApplyDiscount(src, 'taxi', 120)    -- 96, 24 on Silver

B:GetDiscount(src, 'property')   -- 0.2 on Gold
B:GetTier(src)                   -- { index, id, label, perks, checkingCap, savingsCap }
B:GetCheckingCap(src)
B:GetPendingTotal(src)
B:WipePocketCash(src, 'death')   -- returns the amount taken
B:SetTier(src or identifier, 3)  -- staff tools
```

Perk names are free-form: add `perks = { gym = 0.5 }` to a tier and `GetDiscount(src, 'gym')` returns it.

---

## 🏦 Each bank has its own site

The bank opens as a browser window on the site of the bank you are standing in:

| Bank | Where | Voice |
|---|---|---|
| **Fleeca** | The seven Fleeca branches and Fleeca's own ATMs | Marcus |
| **Pacific Standard** | The Pacific Standard branch downtown | George |
| **Blaine County Savings** | Paleto Bay | Walt |
| **Maze Bank** | Every street ATM | Marcus |
| **Union Depository** | Not placed: give a branch `site = 'union'` | Claire |
| **Lombank** | Not placed: give a branch `site = 'lombank'` | George |

Each one has its own logo, colours, lettering, artwork, address and corners. Players choose **dark or light** with the button beside the address bar and their choice is remembered. Back, forward, reload and home work.

The pages are on the left. The **arrow** beside the logo folds them into a floating strip of icons, with each name on hover; press it again to bring the names back. That is remembered too.

The account behind every site is the same one. Money, cards and loans do not differ from bank to bank.

```lua
Config.Sites.fleeca = {
    name = 'Fleeca', style = 'fleeca', domain = 'www.fleeca-online.ls', voice = 'marcus', blip = 2, match = { 'fleeca' },
    accent = '#2fbf71', accentLight = '#4fdc8f', accentDark = '#10733f',
    tagline = { en = 'Banking that keeps up with you', fr = 'La banque qui suit votre rythme' },
    points  = { en = { 'Personal and shared accounts', ... }, fr = { ... } },
    -- logo = 'https://...',     -- instead of its files in web/images/banks/
}
```

**Logos.** Each bank uses the first of these it finds:

1. `logo` in its `Config.Sites` block: a file in `web/images/`, or a URL (`logoLight` and `icon` go with it).
2. Its files in `web/images/banks/`, named after its id. All six banks have theirs.
3. `gameLogo`: a picture out of the player's own GTA files, set for Fleeca and Maze Bank.
4. The mark drawn for this script.

| File | Used for |
|---|---|
| `fleeca.png` | The logo on dark pages, and on the ATM |
| `fleeca-light.png` | The logo on light pages |
| `fleeca-icon.png` | The badge: browser tab, icon strip, ATM start screen |
| `fleeca-icon-light.png` | The badge on light pages |

Only the first is needed. A broad logo takes the place of the bank's name; a tall or round one shows as its badge beside the name. Restart the resource after a change.

{% hint style="warning" %}
The logos in `web/images/banks/` belong to Rockstar Games and are not covered by this script's licence. Delete a bank's files to go back to the game's picture or the drawn mark.
{% endhint %}

**Add a bank:** copy a block in `Config.Sites`, change the name and colours, pick a `style` (`fleeca`, `pacific`, `blaine`, `maze`, `union`, `lombank`) and put its id in a branch's `site`. The same can be picked per branch in `/bankingmanager` → Branches.

**ATMs:** `Config.ATMSites` says which bank runs which machine model. The screen on the machine wears that bank's name and colours too.

**Sign-in page:** each site signs the player in before it opens. It types itself; nothing is asked for. A click or any key skips it, and `Config.SignIn.enabled = false` removes it.

**Blips** carry each bank's name and colour. `Config.Blip.perBank = false` puts them back to one name and colour.

---

## 🗣️ Bankers who talk

Target a teller and pick **Talk to the banker**. The camera turns to them, they greet the player out loud for the time of day, and the player picks what they came for: their account, a card, a loan, savings or a bill. The banker answers while the bank opens on that page, and says goodbye when it closes. They also speak while counting cash, and when the bank is closed.

- **English and French**, with subtitles. `Config.Banker.language = 'auto'` follows `Config.Locale`; each player can switch in the conversation and it is remembered.
- **Four voices:** Marcus, George, Walt and Claire. A branch can name its own: `voice = 'walt', banker = 'Mr. Hayes'`.
- **Open banking** stays on the teller for players in a hurry (`Config.Banker.quickOpen = false` removes it).
- **Keys:** `1` to `5` pick, `ESC` leaves.

| Setting | |
|---|---|
| `Config.Banker.enabled` | Off opens the bank straight from the teller |
| `Config.Banker.options` | What they offer, and in which order |
| `Config.Banker.camera` | Where the camera stands, if a counter in your map gets in the way |
| `Config.Banker.volume` | How loud they are |

Everything they say is in `locales/bankers.lua`; the recordings are in `web/sounds/voice/<language>/<voice>/<line>.ogg`. Record over any of them with the same name. A line with no recording is shown as a subtitle only, so a new language works before it is recorded.

`exports['nayzeee-banking']:talkToBanker()` starts the conversation with the banker nearest the player.

`locales/fr.lua` translates notifications and prompts. The pages of the bank site itself are in English.

{% hint style="info" %}
The voices are computer generated with Kokoro-82M (Apache 2.0). Credits are in `web/sounds/voice/CREDITS.txt`; keep that file with the recordings.
{% endhint %}

---

## 🎨 The interface

- **Overview:** the balance and how it moved this week, a chart of the balance or of money in and out by day, week or month, the player's card, recent activity, and how full checking, the Vault and the next tier are.
- **Sidebar:** the pages, as names or as icons only. Cash and balance are always at the top right.
- **Transfers:** send money now, scheduled transfers and saved payees on one page.
- **Colour:** the bank's own colour marks the main action and the selected thing, green is money in, amber is a warning, and red is Close and destructive actions.
- **The Banking Manager, the phone app and papers** keep the house colours from `Config.UI`.

The window is built on a 1920×1080 grid and scales as one piece. The everyday pages fit without scrolling; only Loans scrolls.

| File | What it is |
|---|---|
| `web/css/sites.css`, `web/js/sites.js` | The bank sites: window, colours, dark and light, sign-in |
| `web/js/marks.js` | The drawn marks and artwork |
| `web/js/banker.js`, `client/cl_banker.lua` | The conversation |
| `web/css/theme.css` | The house look, under the sites and in the Banking Manager |
| `web/assets/` | Fonts (OFL) and Font Awesome 6 Free, with their licences |
| `web/mock.js` | Browser preview, below. Does nothing in game |

### Previewing in a browser

Open `web/index.html` straight from disk in Chrome or Edge. Outside FiveM, `mock.js` loads, fills every page with sample data, answers every NUI callback and opens the bank. Deposits, transfers, Vault locks and trades all change the sample balances, so you can click through every feature. Add one of these to the address:

| Add | Opens |
|---|---|
| `?talk` | The banker at the counter |
| `?site=pacific` | Another bank: `fleeca`, `pacific`, `blaine`, `maze`, `union`, `lombank` |
| `?light` | The light site |
| `?rail` | The sidebar as icons only |
| `?lang=fr` | The banker in French |
| `?nosignin` | Straight past the sign-in page |
| `?manager` | The Banking Manager |
| `?atm` | The bank as reached from an ATM (card verified, short menu) |
| `?pin` | The ATM PIN pad |
| `?intro` | The intro, to see it while it is switched on |
| `?page=loans` | A given page: `dashboard`, `transactions`, `savings`, `pending`, `tiers`, `shared`, `cards`, `society`, `loans`, `bills`, `scheduled`, `invest`, `statements`, `settings` |

In game `window.invokeNative` exists, so `mock.js` returns on its first line.

---

## 🎨 Appearance

These are the house colours, used by the phone app, printed papers and the Banking Manager. The bank sites and ATMs take theirs from `Config.Sites`.

```lua
Config.UI = {
    accent      = '#08afa2',   -- Main buttons, highlights, charts, card faces
    accentLight = '#0fd4c4',   -- Hover
    accentDark  = '#067d74',   -- Pressed and shadow
    danger      = '#e5484d',   -- Only the Close button and destructive actions
    background  = '#07080A',   -- Behind the window
    panel       = '#0C0C0F',   -- The window itself
}
```

Warnings are always amber and money in is always green, whatever `danger` is set to, so red keeps meaning "this can't be undone".

### Your logo

```lua
Config.UI.logo = 'logo.png'           -- a file in web/images/
Config.UI.logo = 'nui://my-assets/images/logo.png'
```

This logo shows in the phone app and on papers. Each bank site and its ATMs show that bank's logo: set `logo` in its `Config.Sites` block to use your own. If an image fails to load, the drawn mark comes back on its own.

### Intro

Off by default: the sign-in page has taken its place. If you turn it on, it shows instead of the sign-in.

```lua
Config.Intro = {
    enabled  = false,              -- off by default: the bank opens straight away
    duration = 1600,               -- how long it holds before the UI arrives
    tagline  = 'Secure Banking',   -- line under the title
}
```

Turned on, a short loading screen shows the steps (connecting, loading accounts, ready) before the window scales in. With it off, the window opens at once with the same .3s scale-in.

---

## 🔌 Turning features off

Each of these removes its tab from the UI and closes the server callbacks behind it:

| Setting | Removes |
|---|---|
| `Config.Cards.enabled` | Cards tab, card ordering, ATM card checks |
| `Config.Savings.enabled` | Savings tab and interest payouts |
| `Config.Loans.enabled` | Loans tab and lending |
| `Config.Bills.enabled` | Bills tab and the billing bridge |
| `Config.Market.enabled` | Investments tab and the price ticker |

---

## 🏧 The machine

The page becomes the prop's screen texture, and **the buttons you press are the ones modelled on the machine** — the four down each side of the glass and the number pad below it.

You look around with the mouse inside a set of limits. A button lights up when it falls under the middle of your view — on the plastic *and* on the screen at the same time — and left click pushes it. The number pad types digits and PINs; the side buttons mean whatever the screen beside them says.

One player per machine at a time; a second is told someone is already using it. The card stays in the machine while you use it and always comes back: if your pockets are full the machine keeps it and says so until you make room, and a card left in when you disconnect is handed back when you next load in.

{% hint style="warning" %}
**Two things to know.** The game swaps a screen texture for every prop of that model at once, so while you use a machine, other machines of the same model in view show your screen too (most noticeable at a Fleeca bank's row of wall units). And the server knows where you stand but has no list of where every ATM in the map is, so it checks you are by the machine your client names: a modded client could claim a machine that is not there.
{% endhint %}

{% hint style="info" %}
The screen itself has no cursor and no way to reach Lua. The client works out which physical button is being looked at and tells the page which one to light, and **the PIN never exists in the browser at all**, only the number of dots to draw. Whether a PIN is right, and whether cash may move, is decided on the server.
{% endhint %}

| Setting | Default | Description |
|---|---|---|
| `Config.ATM.screen.island` | per model | Where the page lands on the texture |
| `Config.ATM.screen.outside` | `'#000000'` | The rest of the sheet |
| `Config.ATM.screen.aim` | vec3 | The middle of the screen, from the prop's origin |
| `Config.ATM.screen.camera` | table | `back`, `up`, `side`, `tilt`, `fov`. Close in by default (`back = 0.70`); the player's own body is hidden from them during the session |
| `Config.ATM.screen.camera.sensitivity` | `4.0` | Mouse speed |
| `Config.ATM.screen.camera.lookUp` / `lookDown` / `lookSide` | `20` / `46` / `26` | Degrees of travel from the starting angle |
| `Config.ATM.buttons.proximity` | `0.034` | How close to the middle of your view a button must be |

The starting angle is **worked out from where the camera stands**, not set by hand — point it at the machine's face, a little below the glass so the keypad is in frame from the start. Move `back`, `up` or `side` and the angle follows; a hand-set one would be wrong the moment anything else changed.

Looking down travels further than looking up, because reaching the keypad takes more than reaching the top of the screen. Horizontal distance is scaled by the aspect ratio, so what you have to hit is a circle rather than an ellipse that changes shape on an ultrawide.

### Where the page lands on the texture

These prop textures are **atlases** — the screen face is only a patch of the sheet, and the rest of it is other parts of the prop. Drawing the page across the whole sheet is what makes it come out squashed and off to one side. `island` is that patch, as a fraction of the texture: `x` and `y` are its top-left corner, `w` and `h` its size. The page is scaled into it, so no part of the layout has to know.

{% hint style="warning" %}
`AddReplaceTexture` keys on a texture **name**, not on an object — so while you are at a machine, every other ATM sharing that texture shows the same screen, and any other surface using it takes the colour in `outside`. On the Fleeca wall unit that is the lit sign above the machine. The swap only lasts for the session. This is the trade every DUI ATM makes; the only way out is a streamed model whose screen has a texture name nothing else uses, at which point `island` goes back to full-page.
{% endhint %}

### Calibration

Three commands, all needing `Config.Debug = true`:

| Command | For |
|---|---|
| `/atmbuttons` | Look at each button in turn and press `ENTER`. It traces where you are actually aiming, records it against the prop, and prints a block to paste into `Config.ATM.buttons`. `BACKSPACE` goes back, `ESC` prints what you have. |
| `/atmuv` | Nudge the screen patch live. Arrows move, `TAB` swaps between position and size, `[` `]` change the step, `ENTER` prints it. |
| `/atmkeys` | Press a key and it prints its control ID for `Config.ATM.keypad`. |

The side-button positions shipped for the Fleeca machine were derived by projecting them back out of a screenshot at a known camera — the glass centre came back within a millimetre of where it was aimed, so those are right. The number pad sits at a steep angle at the bottom of frame and is harder to measure that way, so **run `/atmbuttons` once per model** and paste the result. It takes about a minute, and it is also how you support an ATM model of your own.

### The keyboard

The number row, `ENTER` and `BACKSPACE` are bound **by key name** through FiveM's own keybind system, so they work on any build and appear in the game's settings under "ATM keypad" if a player wants to rebind them. `Config.ATM.keypad` keeps control IDs as a second route for anyone who prefers them; both end up in the same place and a duplicate press is dropped.

That indirection exists because the number row's control IDs are **not** consistent between builds — the zero key in particular. Binding by name sidesteps it.

| Setting | Default | Description |
|---|---|---|
| `Config.ATM.allowControls` | `{ 37 }` | Controls that stay live at the machine — 37 is TAB, the inventory on most setups |

Everything else is disabled while the camera is locked, so nobody wanders off mid-transaction. If your server binds a phone or anything else you want reachable at an ATM, add its control ID here; `/atmkeys` finds it.

While another resource holds the screen — an inventory, say — the machine keeps its picture but stops listening, so a click meant for an inventory slot cannot also push a button on the ATM behind it.

{% hint style="info" %}
With the in-world screen on, it **is** the interface: if a session cannot start, the player is told the machine is busy rather than being dropped onto the fullscreen keypad. That pad is only for servers running with `Config.ATM.screen.enabled = false`.
{% endhint %}


---

### Transfers at the machine

The keypad has no letters, so a machine transfer goes to a **saved payee**: the side buttons show up to six names (`More` pages through the rest), or press the payee's number on the keypad, then type the amount. Players save payees from the transfer window in the bank or on the phone ("Save as payee"), and manage them in Settings. Up to 12 each; the table (`nz_bank_payees`) is created on start.

### Where cash can move

Deposits and withdrawals only go through **at a branch the player is standing in, or at an ATM the server watched them start a session at** — checked on every request, so a bank menu opened anywhere else can still transfer and pay bills, but can't move cash. The ATM fee, the ATM cap and the PIN come from that session, never from the client.

| Setting | Default | Description |
|---|---|---|
| `Config.Security.branchRange` | `12.0` | Metres from a teller in `Config.Banks` that still count as inside |
| `Config.Security.atmRange` | `3.5` | Metres from the machine a session can start |

{% hint style="warning" %}
ATMs are props in the game world, which the server cannot see, so the machine's position comes from the player's game and the server checks the player is standing at it. A modded client could start an ATM session where there is no machine (with its own card and PIN). Branches have no such gap: their positions are in `Config.Banks` on the server.
{% endhint %}

---

## 💁 The teller's counter

Cash at a branch changes hands over the counter, not by magic:

- **Withdrawing**: the teller runs the notes through a money counter on the counter beside them (you hear it count), turns back and slides them to the middle of the counter. Third-eye the notes (or press **E** without a target system) to pick them up. **The money only leaves the account when you pick it up**, so walking off or leaving it there costs nothing: after `collectSeconds` the teller puts it away.
- **Depositing**: you put the notes down on the counter, the teller takes them and counts them through the machine. The money is in the account straight away; you are told when the count finishes.

The bank window steps aside while it happens so you can see the counter.

| Setting | Default | Description |
|---|---|---|
| `Config.Teller.enabled` | `true` | `false` hands cash over instantly, as before |
| `Config.Teller.machineProp` | `bkr_prop_money_counter` | The counting machine |
| `Config.Teller.cashProp` | `prop_anim_cash_pile_01` | The notes |
| `Config.Teller.machine` | `vec3(0.50, 0.40, 0.05)` | Where the machine sits, from the teller |
| `Config.Teller.counter` | `vec3(0.00, 0.95, 0.05)` | The middle of the counter, where cash changes hands |
| `Config.Teller.machineHeading` | `0.0` | Which way the machine faces, from the teller (`180` turns it round) |
| `Config.Teller.notesHeading` | `90.0` | How the notes lie on top of the machine |
| `Config.Teller.countSeconds` | `4.1` | How long the machine runs |
| `Config.Teller.collectSeconds` | `60` | How long the cash waits before the teller puts it away |
| `Config.Teller.banks` | `{}` | Per-branch overrides of `machine` / `counter`, by position in `Config.Banks` |
| `Config.Teller.anims` | table | The counting, handing over and picking up animations |

Positions are in metres from the teller: `x` to their right, `y` toward the customer. Each point is dropped onto the surface under it, so the counter's height takes care of itself. Needs `Config.SpawnPeds`; with no teller standing there the cash is handed over at once.

---

## 💴 Physical cash (optional)

Switch on `Config.Cash.enabled` and every dollar is a real banknote in the inventory: **$1, $5, $10, $20, $50 and $100** notes (`install/items.md`).

- **Smart payment.** Paying hands over the exact notes when the player has them, using the fewest notes (it finds that three $20s pay $60 even with a $50 in the pocket). When no exact set exists it pays the smallest overpay, largest notes first.
- **Automatic change.** The change comes straight back in the fewest notes, and the player is told what they paid and got back.
- **All or nothing.** Notes are taken, then change is given; if the change will not fit, the notes go back and nothing is paid.
- **Everywhere in the bank.** ATMs, tellers, deposits, wages, investments and every other cash move use notes on their own, with no other setting.
- **Switching it on later.** Loose cash (`Config.MoneyItem`) a player carries is changed into notes when they load in (`convertOnJoin`).

| Setting | Default | Description |
|---|---|---|
| `Config.Cash.enabled` | `false` | Every dollar is a banknote |
| `Config.Cash.notes` | six notes | Item names and values; add, remove or rename freely |
| `Config.Cash.mirror` | `true` | Keep the framework's cash figure equal to the notes, so every shop and script works |
| `Config.Cash.syncSeconds` | `2` | How often notes moved by hand are re-counted |
| `Config.Cash.convertOnJoin` | `true` | Turn loose cash into notes when a player loads in |
| `Config.Cash.exactUpTo` | `5000` | Payments up to this look for an exact set of notes first |

### Using it from other resources

Shops, jobs, robberies and fines take and hand out cash through these server exports. They work whether physical cash is on or off, so a resource written against them works on either kind of server.

```lua
-- take $45 from a player, choosing the notes and giving change
local ok, info = exports['nayzeee-banking']:payCash(source, 45)
if not ok then
    -- info is 'not_enough', 'no_room' (no space for the change) or 'inventory'
    return
end
-- info.paid = { cash_50 = 1 }, info.change = 5, info.given = { cash_5 = 1 }

-- pay a player $1 250 (wages, a robbery haul, a refund)
exports['nayzeee-banking']:addCash(source, 1250)

-- what they carry
local total, notes = exports['nayzeee-banking']:getCash(source)

-- how an amount breaks into notes, without moving anything
local set = exports['nayzeee-banking']:cashNotes(380)   -- { cash_100 = 3, cash_50 = 1, cash_20 = 1, cash_10 = 1 }

-- is physical cash on here?
local physical = exports['nayzeee-banking']:physicalCash()
```

### Shops and every other script

With `Config.Cash.mirror` (on by default) the framework's cash figure is kept equal to the notes the player carries, so **shops, garages, fines and job scripts work with no changes**:

- something takes framework cash (`xPlayer.removeMoney`, `Player.Functions.RemoveMoney('cash')`, qb-inventory shops…) → those notes are taken, with change
- something adds framework cash (wages, job pay, a robbery script) → it is handed out in notes
- notes given, dropped, picked up or robbed → the figure follows within a couple of seconds
- **ox_inventory shops** charge the `money` item: while a shop is open the player's notes become `money`, and what is left becomes notes again when it closes

Change that does not fit in the player's pockets is owed and handed over as soon as there is room, even after a relog. A server switching notes on part way gives each player notes for the framework cash they had, once.

| Framework | Inventory | server.cfg |
|---|---|---|
| QBCore | qb-inventory | nothing |
| QBCore | ox_inventory | `setr inventory:accounts []` |
| Qbox | ox_inventory | `setr inventory:accounts []` |
| ESX | ox_inventory | `setr inventory:accounts ["black_money"]` |
| QBCore / ESX | qs-inventory | nothing, as long as qs-inventory is not set to keep cash as an item |

{% hint style="warning" %}
On ox_inventory, cash must not also be an ox account item, or the framework's figure would be the `money` item and every dollar would exist twice. The resource checks this on start and, if `money` is still listed, leaves the mirror off and says what to add. ox_inventory shops take notes either way; it is the HUD cash figure and the scripts that charge framework cash (garages, job menus…) that need the line. Scripts that remove the `money` **item** directly (rather than framework cash) are the one thing it cannot follow; point those at `payCash` / `addCash` above.
{% endhint %}

---

## 💵 What comes out of the machine

Cash pushes out of the dispenser on a withdrawal and gets drawn back in on a deposit. There is only ever one card: it leaves the hand as it reaches the slot and carries on into the reader, and on the way out it slides back to the mouth of the slot and the hand takes it. A statement feeds out of the receipt slot.

| Setting | Default | Description |
|---|---|---|
| `Config.ATM.slots.enabled` | `true` | All of it |
| `Config.ATM.slots.cashProp` | `prop_anim_cash_pile_01` | What comes out of the dispenser |
| `Config.ATM.slots.receiptProp` | `prop_fib_letter` | The statement |
| `Config.ATM.slots.default` | table | `cash`, `card` and `receipt` slots |
| `Config.ATM.slots.models` | table | Per-model overrides |

Each slot is a point on the prop — `x` left and right, `z` up and down — plus `inner` and `outer`, how deep the item sits at each end of its trip. Props ease out rather than sliding at a constant speed, so they decelerate into the slot. `outer` is always taken as the end on the player's side, so a slot written the wrong way round still moves the right way.

Place them against a real machine with `/atmslot` (`Config.Debug = true`): a grey marker shows the inner end and a teal one the outer. Arrows move, `TAB` switches axis, `]` cycles slot, `G` switches which end you are moving, `ENTER` prints a block.
{% endhint %}

---

## 📱 Phone app

`Config.Phone.enabled` registers a banking app on the player's phone. The supported phones are detected and registered on their own — when this script starts, when the phone starts after it, and again after a phone restart. If no supported phone is running the app simply is not added and nothing else changes. When the app cannot be added, the F8 console says which phone refused it and why.

| Phone | Resource | How it is registered | Live refresh |
|---|---|---|---|
| lb-phone | `lb-phone` | `AddCustomApp` / `RemoveCustomApp` ([docs](https://docs.lbscripts.com/phone/custom-apps/), [template](https://github.com/lbphone/lb-phone-app-template)) | Yes, `SendCustomAppMessage` |
| Quasar Smartphone PRO | `qs-smartphone-pro` | `addCustomApp` / `removeCustomApp` ([docs](https://docs.quasar-store.com/player-systems/smartphone-pro/create-custom-apps), [template](https://github.com/quasar-store-organizations/custom-app-template)) | Each time the app is opened |
| okokPhone | `okokPhone` | `loadApp` ([custom app template](https://github.com/luxu-gg/okokphone_custom_app)) | No push — catches up when the page is shown again |
| YSeries (YPhone / YFlip) | `yseries`, `yphone`, `yflip-phone` | `AddCustomApp` / `RemoveCustomApp` ([docs](https://docs.teamsgg.dev/paid-scripts/phone/custom-apps), [template](https://github.com/TeamsGG-Development/yseries-custom-app-templates)) | No push — catches up when the page is shown again |

Every phone loads the same page, `web/phone/index.html?phone=lb|qs|okok|ys`; the query tells the page which bridge it is sitting in. Only lb-phone documents a way to push a message into an open app, so on the others a balance that moves while the app is already on screen shows up the next time it is opened.

Not supported, on purpose:

- **The original qs-smartphone** (not PRO) — its custom apps are files copied into the phone's own `html/apps` and `client/apps` folders, not a page another resource can hand it.
- **NPWD** — external apps are React modules built against its own toolkit and loaded into its bundle, not an iframe page, so this UI cannot be dropped in as-is.
- **okokPhone removal** — the template documents no export for taking an app back off, so on okokPhone the icon stays until the phone restarts.

| Setting | Default | Description |
|---|---|---|
| `Config.Phone.enabled` | `true` | Register the app at all |
| `Config.Phone.resource` | `'auto'` | `'auto'` uses the first supported phone that is running; name one (e.g. `'qs-smartphone-pro'`) to pin it |
| `Config.Phone.appName` | `Banking` | Name on the home screen |
| `Config.Phone.preinstalled` | `true` | `false` puts it in the phone's app store (lb-phone, YSeries) |
| `Config.Phone.price` | `0` | Store price when it is not preinstalled (lb-phone) |
| `Config.Phone.nearbyRadius` | `12.0` | How far "nearby" reaches, in metres |
| `Config.Phone.maxRequest` | `25000` | Most one player can ask another for |
| `Config.Phone.maxOpenRequests` | `3` | Requests you can have waiting with one person |
| `Config.Phone.requestMinutes` | `120` | Before a request goes overdue |

Three tabs along the bottom:

- **Money** — balance with a hide toggle, card chips, then stacked blocks for savings, investing, borrowing and bills. Each one opens its own screen.
- **Pay** — a full-screen keypad in the accent colour, then **Send** or **Request**
- **Activity** — unpaid bills, money other people have asked you for and the next loan instalment under *Upcoming*, each with its own Pay button, then recent transactions

{% hint style="info" %}
**Cash never moves on the phone.** There is no Add money and no Withdraw — putting notes in and taking them out needs an ATM or a teller, which is what keeps machines and branches worth walking to. Everything that is just numbers moving works from the phone.
{% endhint %}

### Business

Anyone whose job and grade can use a society account at a branch also gets it on the phone (`Config.Phone.business`): a **Business** card on the home screen, and a page with the balance, **Add money** and **Take out** between the business and their own account, **Send from** the business, the payroll and the latest activity. Every move goes through the same server checks as the bank, so a rank that can't touch society money at a branch can't on the phone either. Works on every supported phone, YSeries included.

### Sending and requesting

Tapping Send or Request opens a picker with these ways to find somebody:

| Tab | Where it comes from | Needs |
|---|---|---|
| **Nearby** | Players within `nearbyRadius`, closest first | Nothing |
| **Recent** | People you have sent money to before | Nothing |
| **Contacts** | The player's own phone contacts | `Config.Phone.contacts` |
| **Saved** | Payees saved from the bank's Send money window | A server that sends `payees` |

An account number can always be typed in instead. A **request** creates a bill the other player pays from their own phone, so it runs through the bills system already in place — limits, overdue penalties and auto-pay all apply to it.

Contacts are the one part that reaches outside this resource. The phone keeps them in its own tables keyed by phone number, so the number has to be walked back to an owner before it means anything to a bank. `Config.Phone.contacts` holds those table and column names because they belong to the phone, not to this script, and they move between versions. The defaults are lb-phone's. If the lookup fails, the console says so once, Contacts comes back empty, and Nearby and Recent carry on working.

### Investing

The Investing screen shows the portfolio total and what it has made or lost, your own positions, and then the whole market. **Tapping any asset opens its own page** — the price, a full chart, and your position in that one asset: units held, average price paid, current value and profit or loss. Buy and Sell sit at the bottom. Holding two assets means two separate positions, each with its own page and its own numbers.

### Borrowing

Loans can be taken out from the phone. With no loan it lists the tiers, greying out the ones your credit score cannot reach yet; with a loan open it shows what is still owed, how far through you are, and **a countdown to the next instalment** — turning red as it gets close. Pay the instalment or clear the balance from the same screen.

Cards, accounts, bills and settings open as sheets over the top. It calls the same server callbacks as the bank UI, so a limit or permission set in config applies on the phone without being configured twice. An open app refreshes itself whenever a balance moves.

The UI lives in `web/phone/` and is deliberately phone-shaped rather than a shrunk desktop layout, so porting it to another phone resource means adding one adapter to `client/cl_phone.lua` — that file is left out of escrow for exactly that reason.

---

## 🔊 Sounds

Eight sound files live in `web/sounds/`: a keypad press, the card going into the reader, notes being counted, the dispenser, an approval, a decline, a statement printing, and the teller's money counter (`counter.ogg`).

| Setting | Default | Description |
|---|---|---|
| `Config.Sounds.enabled` | `true` | `false` silences everything |
| `Config.Sounds.volume` | `0.6` | Overall, `0.0` to `1.0` |
| `Config.Sounds.files` | table | Point any name at your own `.ogg` in `web/sounds/` |

They all play through the bank's own NUI page, which stays loaded even while hidden — so the ATM screen and the phone both go through it and there is one volume to set. Another resource can borrow it:

```lua
exports['nayzeee-banking']:playSound('approved', 0.5)
```

---

## 💳 Overdraft protection

When a payment would take a personal account below zero, two things can save it, in this order.

**Savings first.** The shortfall moves out of the player's own savings, so nothing is borrowed and nothing is charged. If that covers it, the payment goes through and no line is drawn on at all.

**Then the line.** The account goes negative up to a limit for a fee, with interest once the grace period is up. Paying money back in closes it automatically.

| Setting | Default | Description |
|---|---|---|
| `Config.Overdraft.enabled` | `true` | The whole feature |
| `Config.Overdraft.optIn` | `true` | Players switch it on themselves; `false` makes it always on |
| `Config.Overdraft.savingsFirst` | `true` | Cover from savings before borrowing |
| `Config.Overdraft.savingsFee` | `0.00` | On what gets swept across |
| `Config.Overdraft.limit` | `2500` | How far below zero |
| `Config.Overdraft.scaleWithCredit` | `true` | Better credit earns a wider line |
| `Config.Overdraft.minLimit` | `500` | The line at the bottom of the credit range |
| `Config.Overdraft.fee` | `35` | Charged when the account goes overdrawn |
| `Config.Overdraft.feePerUse` | `false` | `true` charges on every payment while overdrawn |
| `Config.Overdraft.graceMinutes` | `60` | Before interest starts |
| `Config.Overdraft.interestRate` | `0.05` | On what is owed, per tick |
| `Config.Overdraft.interestMinutes` | `60` | How often interest is charged |
| `Config.Overdraft.creditPenalty` | `-8` | Credit hit when it first happens |
| `Config.Overdraft.creditReward` | `3` | Credit back when it clears |

{% hint style="warning" %}
Overdraft cover is worked out **before** the account is locked, because covering may move money out of savings and that is a second account — holding two at once is how a deadlock starts. The final decision is then re-made inside the lock against the real balance, so two payments racing each other cannot both slip through on the same headroom.
{% endhint %}

It is opt-in on purpose. An account quietly going negative is the kind of surprise players open tickets about. A player cannot switch it off while still overdrawn.

---

## 📄 Bank statements

What the account opened at, what came in and went out broken down by category, and every line behind it with its running balance.

| Setting | Default | Description |
|---|---|---|
| `Config.Statements.enabled` | `true` | The Statements page, the phone screen and the ATM option |
| `Config.Statements.fee` | `0` | Charged per statement |
| `Config.Statements.maxRows` | `250` | Lines on one statement |
| `Config.Statements.atmPeriod` | `'week'` | What the ATM prints |

Available in three places: the **Statements** page in the bank UI, a **Statement** screen on the phone, and out of the **receipt slot** at an ATM, with the paper feeding out of the machine.

{% hint style="info" %}
The opening balance is read off the running balance of the last transaction *before* the period, not worked backwards from today. A statement of an old month stays correct no matter what has happened to the account since.
{% endhint %}

```lua
local statement = exports['nayzeee-banking']:getStatement(accountId, 'month')
```

---

## 🧾 Printed papers

Receipts, statements and credit reports print as **inventory items**. The whole document rides in the item's metadata, so a player can hand a receipt to a shop owner, show a statement to a landlord or a credit report to a car dealer, and it reads the same whoever opens it, long after the account has moved on.

- **Receipt**: tap any transaction → *Print receipt*. A thermal slip with the amount, account, balance after and reference.
- **Statement**: Statements → *Print a copy*, or *Print statement* at an ATM. A full page with the summary and the latest lines.
- **Credit report**: Loans → *Full report* → *Print report*. The score, its band, what is helping or hurting it, and the recent changes.

Printing works at a branch or an ATM (where there would be a printer). Using the item opens the sheet on screen; ESC puts it away.

| Setting | Default | Description |
|---|---|---|
| `Config.Paper.enabled` | `true` | Turn printing on or off |
| `Config.Paper.price` | `0` | Charged from the personal account per print |
| `Config.Paper.items` | table | The item names for each kind |

Items and images are in `install/items.md` and `install/images/`. The default ESX inventory cannot carry metadata, so printing switches itself off there.

---

## 📊 Credit score history

Every change to a player's score is logged with its reason (*Loan instalment on time*, *Credit card used near its limit*, *Went into overdraft* …). The Loans page shows the score with a chart of its history and the factors affecting it most; **Full report** opens all of them:

| Factor | Reads |
|---|---|
| Payment history | On-time against late payments |
| Credit use | Credit card balances against their limits |
| Defaults | Loans that went to default |
| Borrowing | How many loans are running and what is owed |
| Overdraft | Whether an account sits below zero |
| Credit history | How long the score has been building |

Each factor is marked *Helping*, *Okay*, *Hurting* or *No effect yet*, so a player can see exactly what to do to raise it.

---

## 🗄️ Database

Two files: `install/install.sql` creates every table, `install/uninstall.sql` drops them all. The resource runs `install.sql` itself on every start; each statement is `CREATE TABLE IF NOT EXISTS`, so nothing that is already there is touched, and the **Database** row in the startup block says how many tables are ready.

The resource also checks the columns it relies on when it starts. If a table was created by hand or from an older copy and is missing one, the Database row names it and that feature switches itself off rather than erroring:

| Missing | What stops working | Everything else |
|---|---|---|
| `nz_bank_transactions.counterparty` | The phone's **Recent** list | Keeps working |
| `nz_bank_accounts.od_since` / `od_fees`, `nz_bank_settings.overdraft` | **Overdraft protection** | Keeps working |
| `nz_bank_loans.paid_count` / `started_at` / `last_credit` / `closed_at` | **Loan anti-churn** and credit from repayments | Keeps working |
| `nz_bank_tiers` / `nz_bank_pending` | **Tiers, the Vault lock and Pending money** | Keeps working, with ordinary savings |

No missing column can take the bank down. Each optional part of the account payload is read behind its own guard, so a feature that fails is simply left out rather than leaving players looking at an error.

---

## 🧯 When something goes wrong

Every server callback in this resource is registered through one wrapper. ox_lib does not reply when a callback throws — it logs and stops — which leaves the client in `lib.callback.await` forever. On screen that is a spinner that never finishes, with no error anywhere to read.

So a callback that errors **returns a failure instead**, and prints what went wrong:

```
[nayzeee-banking] nz_bank:accountStatement errored and returned a failure instead of hanging:
[nayzeee-banking]   Unknown column 'counterparty_name' in field list
```

The ATM screen has the matching half: any request it makes gives up after `Config.ATM.timeoutSeconds` and shows a decline rather than waiting forever. Between the two, a broken feature is something you can read and report, not something that strands the player.

---

## 🏦 Fleeca Bank branding

Out of the box the bank is **Fleeca Bank**: a white badge with a teal **F**, the name in bold capitals and a small line of print, in the same style as the Sneaker Co. boxes.

| File | Where it shows |
|---|---|
| `web/images/mark.png` (`Config.UI.mark`) | The badge: title bar, intro, PIN pad, ATM boot, phone header |
| `web/images/logo.png` (`Config.UI.logo`) | Badge + name: ATM header and statements, phone splash |
| `web/phone/icon.png` | The phone app icon |

`Config.UI.name` is the name in the title bar, the intro and on the ATM. To rebrand, drop your own PNGs into `web/images/` with the same names, or point `Config.UI.mark` / `Config.UI.logo` at yours.

### Using a card at a machine

With physical cards on, **using the card item while stood at an ATM puts that card in the machine** — no menu, no notification. Anywhere else, using it shows whose card it is. On ox_inventory this goes through the item's client export (`install/items.md`); on qs-inventory and the ESX route the items are registered as usable on start.

---

## 🖼️ Your logo

Drop a PNG into **`web/images/`** and name it in `Config.UI.logo`:

```lua
Config.UI.logo = 'logo.png'
```

That is the whole job. It appears in the phone app and on papers. For a bank's site and its ATMs, name the file in that bank's `Config.Sites` block instead. If the file is not there the built-in mark is used instead, so leaving it alone breaks nothing.

| | |
|---|---|
| Format | PNG with a transparent background |
| Shape | Roughly 3:1, around 600 x 200 |
| Colour | Light artwork — every surface it lands on is dark |

A full URL works too, if you would rather host it elsewhere — `https://...` or `nui://my-assets/images/logo.png` are both left as they are.

{% hint style="info" %}
`web/images/` is **left out of escrow**, so the file can be replaced whenever you like without touching anything else.

The bank UI, the ATM screen and the phone app sit at three different depths in the resource, so no single relative path could work for all of them. A bare filename is turned into a full URL once, server-side, and anything that already looks like a URL is passed through untouched.
{% endhint %}

---

## 🧩 Compatibility

| Setting | Default | Options |
|---|---|---|
| `Config.Inventory` | `ox_inventory` | `ox_inventory`, `qs-inventory`, `qb-inventory`, `framework` (the framework's own cash) |
| `Config.Target` | `ox_target` | `ox_target`, `qb-target`, `none` (key press + marker) |
| `Config.Society` | auto-detect | `addon_account_data`, `management_funds`, `bank_accounts`, or your own table and columns |
| `Config.CurrencyRight` | `false` | `true` renders `1 500$` |

Branches always have a way in. The target option goes on the teller, or on a small zone where the marker stands when `Config.SpawnPeds = false`. If the configured target resource is not actually running, the key press takes over until it starts, and its options are put back if it restarts.

A wrong `Config.Inventory` value falls back to ESX money rather than eating someone's cash. The society table is probed on first sync and the detected one is printed with `Debug = true`.

### Branch opening hours

```lua
Config.WorkingHours = { enabled = false, openHour = 6, closeHour = 22 }
```

Branches close overnight, ATMs keep working. That's the point — night-time players get pushed onto cards and ATM limits instead of full banking. Windows crossing midnight work (`openHour = 22, closeHour = 6`). The hours follow the in-game clock, which only the player's game has, so they shape roleplay rather than enforce security.

### Housekeeping

| Setting | Default | Description |
|---|---|---|
| `Config.MaxSavedTransactions` | `250` | Rows kept per account; older ones are trimmed. `0` keeps everything |
| `Config.Accounts.numberChangeCost` | `250` | Reissue your own account number |
| `Config.Cards.pinChangePrice` | `0` | Charge for a PIN change |
| `Config.Cards.limitResetHours` | `24` | Rolling window the card limit resets on |
| `Config.Cards.member` | `1` / `2500` | Cards per member on a shared account, and their limit |
| `Config.Loans.chargeOffline` | `true` | `false` pauses instalments while the borrower is offline |
| `Config.Loans.cooldownMinutes` | `120` | Wait after settling before borrowing again |
| `Config.Loans.minHoldMinutes` | `60` | Clear it sooner and it does nothing for your credit |
| `Config.Loans.minPaymentsForCredit` | `2` | Instalments needed before clearing improves your score |
| `Config.Loans.originationFee` | `0.02` | Taken off the top when the loan lands |

{% hint style="warning" %}
Those four exist because without them a player takes a loan, clears it on the spot, and farms credit score for nothing. Credit is now awarded once per payment cycle, only for payments that cover the instalment, and only on clearing a loan that was actually carried.
{% endhint %}

{% hint style="info" %}
The card limit is a rolling window, not a calendar day. A card maxed at 23:55 is not free again five minutes later.
{% endhint %}

---

## 🔗 Framework integration (ESX · QBCore · Qbox)

`server/sv_framework.lua` is the only file that knows which framework is running. Everything else works on one player shape — identifier (the ESX identifier, or the QBCore/Qbox `citizenid`), job and grade, cash and the framework's `bank` money — so every feature behaves the same on all three.

| | ESX | QBCore | Qbox |
|---|---|---|---|
| Player bank money mirrored | `bank` account | `PlayerData.money.bank` | `PlayerData.money.bank` |
| Society money mirrored | `esx_addonaccount` / `addon_account_data` | `qb-banking` (or older `qb-management` / `management_funds`) | `Renewed-Banking` (or `management_funds`) |
| Offline job (scheduled transfers, society rights) | `users.job` | `players.job` | `players.job` + `player_groups` |
| Multi-job | a multi-job resource | `qb-multijob` | built in (`PlayerData.jobs`) |
| Card items usable | ox export / `RegisterUsableItem` | ox export / `CreateUseableItem` | ox export |
| Admins | ESX group or ACE | ACE (`group.admin`) or QB permission | ACE (`group.admin`) |

QBCore grade names are labels ("Chief"), so `Config.Accounts.societyAccess` is matched without caring about case — `police = { 'chief' }` matches QBCore's "Chief" — and `'boss'` in a list also covers any grade marked `isboss`. The same list works on every framework.

Overdrawn accounts show **0** in the framework's own `bank` money (QBCore and Qbox refuse a negative figure); the overdraft itself lives in this bank. On QBCore, cash is money rather than an item, so set `Config.Inventory = 'framework'` unless your inventory turns cash into an item.

### ESX details


Our tables are the source of truth, so ESX's own `bank` account and the `esx_addonaccount` society balances are mirrored against them — in both directions. Our balance is pushed out the moment it changes, and anything that moves ESX's figure behind our back is folded into our ledger on the next sync. Nothing on the server has to be patched.

That includes wages. ESX already pays them out of `society_<job>` every `Config.PaycheckInterval`, so by default it keeps doing exactly that and the money simply lands in this bank.

| Setting | Default | Description |
|---|---|---|
### Who pays wages

One switch:

```lua
Config.Payroll.mode = 'esx'   -- ESX pays, nothing to set up  (default)
Config.Payroll.mode = 'bank'  -- this resource pays instead
```

On `esx`, the Payroll panel in the Society tab just says so, and everything else in `Config.Payroll` is ignored.

On `bank`, each player's ESX paycheck is switched off with `xPlayer.togglePaycheck(false)` so nobody is paid twice, bosses set a wage per grade from the Society tab, and direct deposit is honoured.

On **QBCore and Qbox** `esx` mode means "the framework pays": its own salary loop keeps paying into the `bank` money and it lands in this bank through the mirror. Those frameworks pay everyone from one loop with no per-player switch, so for `bank` mode **turn the framework's paycheck off in its own config** — the resource prints a reminder on start.

{% hint style="warning" %}
`togglePaycheck` is ESX Legacy 1.9+. On an older build the resource prints a warning — either stay on `esx` mode, or patch the pay line in `es_extended/server/paycheck.lua`:

```lua
TriggerEvent('nz_bank:paycheck', xPlayer.source, salary, xPlayer.job.label)
```
{% endhint %}

---

## 📁 What is where

```
nayzeee-banking/
├─ config.lua            open — every setting
├─ lock.lua              open — folder name check
├─ locales/              open — Lua-side strings
├─ install/
│  ├─ install.sql        every table (run for you on start)
│  ├─ uninstall.sql      drops every table
│  ├─ items.md           card items for every inventory
│  ├─ images/            item images: the four cards and the three printed papers
│  └─ REPLACE_paycheck.lua   optional, pre-1.9 ESX only
├─ server/
│  ├─ sv_bridge.lua      open — billing integrations
│  ├─ sv_manager.lua     /bankingmanager, the staff panel
│  ├─ sv_esx.lua         open — framework mirror
│  ├─ sv_multijob.lua    open — multi-job adapters
│  └─ …                  protected
├─ client/
│  ├─ cl_phone.lua       open — phone app registration
│  ├─ cl_atm_dui.lua     the in-world ATM screen
│  └─ …
└─ web/
   ├─ atm.html           the ATM display
   └─ phone/             the phone app
```

The three integration files are left out of escrow on purpose — event names and export signatures drift between forks, and you shouldn't need a re-release to fix one.

---

## 🧰 Exports

```lua
exports['nayzeee-banking']:getBalance(identifier)
exports['nayzeee-banking']:addMoney(identifier, amount, label, category)
exports['nayzeee-banking']:removeMoney(identifier, amount, label, category)

exports['nayzeee-banking']:getSocietyBalance(job)
exports['nayzeee-banking']:addSocietyMoney(job, amount, label)
exports['nayzeee-banking']:removeSocietyMoney(job, amount, label)

exports['nayzeee-banking']:createBill(identifier, issuerJob, amount, reason, senderName)
exports['nayzeee-banking']:markCardStolen(cardId, thiefSource)

-- integration
exports['nayzeee-banking']:sendBill(target, issuerJob, amount, reason, sender)
exports['nayzeee-banking']:getAccountByNumber(accountNumber)
exports['nayzeee-banking']:transferBetween(fromNumber, toNumber, amount, label)
exports['nayzeee-banking']:getSummary(identifier)   -- for phones, MDTs, dashboards

-- payroll
exports['nayzeee-banking']:setWage(job, grade, amount, minutes)

-- multi-job
exports['nayzeee-banking']:refreshJobs(identifier)
exports['nayzeee-banking']:getPlayerSocieties(identifier)

-- market
exports['nayzeee-banking']:getMarketPrice(assetId)
exports['nayzeee-banking']:setMarketPrice(assetId, price)
exports['nayzeee-banking']:getHoldings(identifier)

-- tiers, Vault and digital money (see "Tiers, the Vault and Pending money")
exports['nayzeee-banking']:MustPayDigital(amount)
exports['nayzeee-banking']:CanPayCash(source, amount)
exports['nayzeee-banking']:CanAffordDigital(source, amount)
exports['nayzeee-banking']:RemoveDigitalMoney(source, amount, reason)
exports['nayzeee-banking']:WipePocketCash(source, reason)
exports['nayzeee-banking']:GetTier(source)
exports['nayzeee-banking']:GetDiscount(source, kind)
exports['nayzeee-banking']:ApplyDiscount(source, kind, price)
exports['nayzeee-banking']:GetCheckingCap(source)
exports['nayzeee-banking']:GetPendingTotal(source)
exports['nayzeee-banking']:SetTier(sourceOrIdentifier, index)

-- cards
exports['nayzeee-banking']:chargeCard(cardId, amount, label)
exports['nayzeee-banking']:chargeCardByNumber(cardNumber, amount, label)
exports['nayzeee-banking']:getCardInfo(cardId)
exports['nayzeee-banking']:markCardStolen(cardId, thiefSource)
```

Route a paycheck through the player's direct-deposit choice:

```lua
TriggerEvent('nz_bank:paycheck', source, amount, 'Police')
```

---

## 🗑️ Uninstalling

`install/uninstall.sql` drops every table this resource created. There's no undo — take a backup first.

---

## 🛠️ Commands

| Command | Description |
|---|---|
| `/bankingmanager` | Opens the Banking Manager (staff only, see below) |
| `bankingmanager give\|take <playerId\|account> <amount>` | From the server console or txAdmin: add or remove money |
| `bankingmanager check <playerId\|account>` | From the console: a balance |
| `/paysociety <amount>` | Boss payout from society to personal |

---

## 🧑‍💼 Banking Manager

`/bankingmanager` opens one panel for staff to run the bank from in game, with no config editing or restarts for almost everything. Who gets in: anyone with the `nayzeee.banking` ace (`add_ace group.admin nayzeee.banking allow`) or a framework group in `Config.Admin.allowGroups`. Every request is checked on the server again, and every change is written to **Staff activity** (and the Discord log when `Config.Logs` is on) with who made it.

| Page | What you can do |
|---|---|
| **Overview** | Money held, accounts by kind, players online, loans owed and defaulted, unpaid and overdue bills, cards, a week of money in and out, the largest accounts, the latest staff changes |
| **Players** | Everyone online, or search anyone who has banked by name, server ID, identifier or account number. Add, remove or set a balance with a reason, freeze an account, read its history, give or take cash, go to them, set a credit score, block or unblock cards, write off a loan or clear missed payments, cancel a bill |
| **Societies** | Every job's account: top up, take, freeze, rename, history |
| **All accounts** | Search every account in the bank |
| **Branches & tellers** | Every branch on a map of the city (scroll to zoom, drag to move, click anywhere to teleport there). Per branch: rename it, change the teller model, go there, **move the teller** by hand, put the teller where you stand, **place the money counter** and the spot where cash changes hands, or remove the branch. Add a new branch where you stand |
| **Market** | Prices, today's move and holders; set a price by hand for an event or a crash |
| **Settings** | 167 settings in 13 groups (general, branches, teller counter, physical cash, ATMs, accounts, cards and credit, loans, savings and overdraft, tiers and the Vault, bills and payroll, investments, phone, papers and sound) as switches, numbers, lists and colour pickers, with search. Each one saves the moment it changes and reaches every player at once. **Reset** brings back the value in config.lua, **Copy to config.lua** gives you the changes as Lua lines to paste in |
| **Staff activity** | Every change made in the panel, newest first |

**Moving things in the world.** The panel steps aside and a small guide shows the keys. **Moving a teller:** arrows to move (relative to the camera), PAGE UP/DOWN for height, Q/E to turn, G to snap to where you stand. SHIFT moves faster and ALT finer, ENTER saves for everyone and BACKSPACE cancels. **Placing the money counter:** the machine follows where you look (move the mouse), the scroll wheel turns it (hold SHIFT for fine steps) and **E** puts it down and saves it for everyone. To move the spot where the cash slides to as well, press TAB instead of E: the machine stays put and you are holding the cash, then E. **Cash pickup spot** opens the same tool already holding the cash, for when only the place players collect their notes from needs moving. The branch panel draws the counter from above (teller, money counter and pickup spot) so the layout can be checked at a glance. It stays on the teller's side of the counter (the marker turns red when it is too far) and BACKSPACE cancels. The teller has to be spawned near you to place a counter, so go to the branch first.

**Where changes are kept.** config.lua is never edited. Changes are kept as overrides in the resource's KVP, so they survive restarts and replacing the folder with a new version, and players get them through a state bag. Settings marked **RESTART** in the panel (banknotes on or off, the third-eye resource, payroll mode, the phone app, the market tick, the billing watcher, the language file) take hold after `restart nayzeee-banking`. Everything else is live.

---

## 🧭 UI shortcuts

| Key | Action |
|---|---|
| `ESC` | Close |
| `D` | Deposit |
| `W` | Withdraw |
| `T` | Transfer |

The same keys are shown in the hint pill at the bottom of the screen while the bank is open. In the Banking Manager, `ESC` closes it.

---

## 🚑 Troubleshooting

| Issue | Solution |
|---|---|
| A modal hangs on confirm | A server callback errored. Check the console: if it mentions a missing column, add it from `install/install.sql` |
| The ATM screen sits off the prop | The offsets do not match your model — `Config.Debug = true`, then `/atmtune` |
| ATM keys do nothing when clicked | Same cause: the keypad origin is off. Tune it, or set `Config.ATM.screen.enabled = false` to use the pad |
| Phone app never appears | lb-phone was not running when the resource started — restart this resource, or check the console for the reason it was rejected |
| An ATM circle glows with no "Use ATM" label | You are outside `Config.ATM.targetDistance` but inside ox_target's own scan range — usually the wall unit behind a Fleeca counter. Raise that value, or remove `prop_fleeca_atm` from `Config.ATMModels` |
| A target eye floats where a ped used to be | Restart the resource once — target options are now cleared on stop and stray peds swept on start |
| "WRONG FOLDER NAME" in console | The folder is not named `nayzeee-banking`. Rename it and restart |
| UI opens empty | The player has no personal account yet — rejoin, or check `esx:playerLoaded` is firing |
| "The bank did not respond" | A server callback errored; check the server console for the SQL error above it |
| Society tab missing | The job isn't in `Config.Accounts.societyAccess`, or the grade isn't listed |
| ATM says you need a card | `Config.ATM.requireCard` is on and the personal account has no active card |
| Cash doesn't move | Set `Config.Inventory` to match your setup and check `Config.MoneyItem` |
| Wages paid twice | `Config.Payroll.mode` is `bank` and the `paycheck.lua` patch was applied on top of it — use one or the other |
| Society balance climbs back after wages | `Config.Society` points at the wrong table or columns (set `autoDetect` or name them) |
| Balance differs between scripts | The other script writes straight to the database instead of using the framework's bank money |
| Interest never pays | `Config.Savings.requireOnline` is `true` and the owner is offline |
| Wages never run | No amount is set on that grade, or the society account is empty |
| Payroll shows "No access" | Your grade isn't listed in `Config.Accounts.societyAccess` |
| Society tab vanishes on job switch | Expected with `allowInactiveJobs` off — turn it on to keep every department reachable |
| Multi-job roster not detected | Set `Config.MultiJob.resource` and `export` by hand, or point the SQL fallback at your table |
| Prices never move | `Config.Market.enabled` is off (prices hold while it is), or `nayzeee-trading` is running and not moving its prices |
| Bills from another script don't arrive | Its event name differs — set it in `Config.Bridge` |
| Credit card won't issue | The account isn't personal, the score is under `minCredit`, or a loan is in default |
| Card won't close | It's carrying a balance and `closeRequiresZero` is on |
| No card items appear | `Config.Cards.physicalItem` is off, or the items aren't in `ox_inventory/data/items.lua` |
| Statements never cut | The card is `debit` — only credit and secured cards bill |
