# nayzeee-bossmenu

Company menu, society finances and an in-game job creator for ESX, QBCore and Qbox.

## Install

1. Put the folder in your resources and start it **after** the framework, `oxmysql`, inventory, banking, target and clothing resources.
2. Give your admins access:
   ```
   ensure nayzeee-bossmenu
   add_ace group.admin bossmenu.admin allow
   ```
   Framework groups listed in `Config.admin.groups` also count.
3. Start the server. Tables are created automatically (`sql/install.sql` is there if your database user cannot create tables).
4. In game, run `/bosscreator`, pick a company, open **Placement** and add a boss menu point.

Existing jobs, ranks and salaries are imported on the first start. Ranks the framework marks as boss, and the highest rank, get full access.

OneSync is required: distance checks and the AFK guard run on the server.

## Good to know

- **Paychecks.** While `Config.paycheck.enabled` is on, the framework's own salaries are set to 0 for managed jobs so nobody is paid twice. Your real salaries live in `bossmenu_grades`. To hand pay back before removing the resource, run `bossmenu_restorepay` in the **server console**.
- **Rank rules.** The highest rank of a company is the owner and holds every permission. Everyone, owners included, can only act on ranks strictly below their own. Changing the owner rank itself is an admin job, through `/bosscreator`.
- **Internal banking.** With no banking resource running, balances are kept in `bossmenu_accounts`, and money and ledger entries commit in one transaction. With an external banking resource the balance lives there; a failed step is undone automatically.
- **Audit log.** Two database triggers block edits and deletes. If your database user has no `TRIGGER` right they are skipped, and nothing in this resource edits the log either way.
- **Deleting a company** keeps its ledger and audit rows in SQL.

## Supported resources

Detected automatically, or forced in `shared/config.lua`.

| | |
|---|---|
| Framework | es_extended, qb-core, qbx_core |
| Banking | Renewed-Banking, okokBanking, qb-banking, esx_addonaccount, qb-management, built-in |
| Inventory | ox_inventory, qs-inventory, ps-inventory and qb-inventory (2.x exports), esx_addoninventory (deliveries only, it has no stash screen) |
| Clothing | illenium-appearance, fivem-appearance, qb-clothing, skinchanger / esx_skin, natives |
| Target | ox_target, qb-target, or a key prompt when neither runs |
| Multijob | Qbox built in, ps-multijob |

### Item pictures

Pictures come straight from the running inventory: first the image an item's own definition names, then `<item>.png` in the inventory's image folder (`inventory:imagepath` is respected for ox_inventory). Items without a picture show an icon. For any other folder set `Config.itemImages = 'nui://my_inventory/html/images'`.

A different resource only needs a new entry in the matching file under `adapters/`.

## Exports (server)

```lua
exports['nayzeee-bossmenu']:AddSocietyMoney('police', 500, 'Speeding fine')    -- true / false, shows in the ledger
exports['nayzeee-bossmenu']:RemoveSocietyMoney('police', 500, 'Fuel card')     -- false when the safe is too low
exports['nayzeee-bossmenu']:GetSocietyBalance('police')
exports['nayzeee-bossmenu']:IsOnDuty(source)
```

## Previewing the UI

Open `html/index.html` in a browser. `html/mock.js` loads sample data and opens the menu; the buttons at the top left switch between the boss, wardrobe and creator views and trigger every notification. The file is not in the manifest, so the game never downloads it.
