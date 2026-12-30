# nayzeee-bridge 1.0.0

One bridge for every NAYZEEE script. ESX, QBCore and Qbox. It finds your framework, inventory, target, keys, fuel, dispatch, society money, housing, phone and clothing by itself, and brings notifications, prompts and a progress bar. Needs only `oxmysql`, which every framework already uses.

## Install

1. Put the folder in `resources`. It must be named `nayzeee-bridge`.
2. In `server.cfg`, after your framework and inventory, before your NAYZEEE scripts:
   ```cfg
   ensure nayzeee-bridge
   ```
3. Type `nzbridge` in the server console, or `/nzbridge` in game as an admin, to see what was found.

The framework may start later, or be restarted while players are on: the bridge connects to it again by itself.

Settings are in `config/config.lua`, Discord webhooks in `config/server.lua`. A system that is not supported can be added in `custom/server.lua` or `custom/client.lua`. Restart the server after updating the bridge.

## Use it in a script

```lua
-- fxmanifest.lua
shared_script '@nayzeee-bridge/import.lua'
dependency 'nayzeee-bridge'
```
```lua
-- server
RegisterNetEvent('myscript:buy', function()
    local src = source
    if not NZBridge.RemoveMoney(src, 'bank', 500, 'Phone') then
        return NZBridge.Notify(src, 'You need $500 in the bank.', 'error', 'Store')
    end
    if not NZBridge.AddItem(src, 'phone', 1) then
        NZBridge.AddMoney(src, 'bank', 500, 'Phone refund')
        return NZBridge.Notify(src, 'You cannot carry this.', 'error', 'Store')
    end
    NZBridge.Notify(src, 'Enjoy your phone.', 'success', 'Store')
end)
```

`NZBridge.Require('1.0.0', 'GetHouses')` at the top of a file stops the script with a clear message when the bridge is too old or has no such function. Name every function the script cannot do without. The version only goes up with a release, the build number in `/nzbridge` with every new zip.

## Server

| Function | Returns |
| --- | --- |
| `GetPlayer(src)` | `{ source, identifier, name, firstname, lastname, dob, gender, phone, job, gang }` or nil |
| `GetPlayers()` | everyone with a character, same shape |
| `GetIdentifier(src)` `GetName(src)` `GetSource(identifier)` `IsLoaded(src)` | |
| `GetJob(src, number)` `GetGang(src)` | `{ name, label, grade, gradeLabel, gradeName, onDuty, isBoss, dutyKnown }`. dutyKnown is false when the framework has no duty. number 2: the second job (`job2`) of ESX builds that have one |
| `HasJob(src, jobs, onDuty)` | jobs: `'police'`, `{ 'police', 'sheriff' }` or `{ police = 2 }` for the lowest grade |
| `GetPlayersWithJob(jobs, anyDuty)` `GetJobCount(jobs, anyDuty)` | on duty only, unless `anyDuty` is true |
| `SetJob(who, name, grade)` `SetDuty(src, on)` `GetJobs()` `GetGangs()` | `SetJob` also works offline. Only newer versions of ESX have duty. Jobs: `{ label, type, defaultDuty, offDutyPay, grades }`, grades: `{ label, name, salary, isBoss }` |
| `CreateJob(name, { label, type, defaultDuty, offDutyPay, grades })` | grades: `{ [0] = { name, label, payment, isBoss } }`. Makes or updates a job. What you leave out of an existing one stays. Call it at every start: QBCore and Qbox forget it when the server stops |
| `DeleteJob(name)` `ChangeGrades(name, moves)` | see Jobs |
| `GetMoney(src, account)` `AddMoney(src, account, amount, reason, cents)` `RemoveMoney(...)` | account: `cash`, `bank`, `black` (on QBCore and Qbox the item `Config.BlackMoneyItem`), `crypto` (QBCore, Qbox). false when it did not work |
| `GetAccounts(src)` `SetMoney(src, account, amount, reason)` | every account under the framework's own name, and putting a balance back |
| `GetMetadata(src, key)` `SetMetadata(src, key, value)` | |
| `AddStatus(src, name, percent)` | `hunger`, `thirst`, `stress`. A negative number takes away. ESX needs `esx_status` |
| `SetPaycheck(src, on)` | ESX only: stops the framework's wage for one player |
| `GetFrameworkPlayer(src)` | xPlayer or Player, for the few things the bridge has no function for |
| `IsAdmin(src)` | `Config.AdminGroups` or the ACE `nayzeee.admin` |
| `GetGroups(src)` | the staff groups as `{ admin = true }`, for scripts with more than one kind of staff |
| `GetItems(src, item)` `GetItem(src, item, metadata)` `GetItemBySlot(src, slot)` | `{ name, label, count, slot, metadata }` |
| `GetItemCount(src, item, metadata)` `HasItem(src, item, count, metadata)` `CanCarry(src, item, count, metadata)` | `CanCarry` has a second value when it is false: `weight`, `slots` or `unknown_item`. nil when the inventory does not say why |
| `AddItem(src, item, count, metadata, slot)` | false when the player did not get it: cannot carry it, no such item, or already has that gun on plain ESX. When something else is in that slot it goes to a free one. Second value: the item `{ name, count, slot, metadata }`, or the reason like `CanCarry` |
| `RemoveItem(src, item, count, where)` | where: nothing, a slot, or a metadata table. Takes nothing when there is too little |
| `SetItemMetadata(src, slot, metadata)` | |
| `ClearInventory(src, keep)` | takes everything. keep: item names that stay |
| `GetOfflineItems(identifier)` `SetOfflineItems(identifier, items)` | ox, qb, ps and lj. nil when it cannot be read. Setting replaces everything, and is refused for somebody online |
| `GetCurrentWeapon(src)` `GetAmmoItem(weapon)` | the gun in their hands `{ name, label, slot, metadata, serial }`, and the item that is its ammunition. With two of the same gun only ox knows which one it is |
| `OnItemAdded` `OnItemRemoved` `OnItemMove` `OnItemCreate` `OnItemUsed` `OnItemBought` `OnItemCrafted` `OnInventoryOpen` `OnInventoryClosed` | see Item events |
| `IsDead(src)` `IsCuffed(src)` | dead also means: down and waiting for a medic. With esx_policejob only the client knows who is cuffed |
| `OnPlayerDied(fn)` `OnPlayerRevived(fn)` | fn(source), within about a second |
| `RegisterStash(id, label, slots, weight, lock)` `OpenStash(src, id)` | weight in grams. false without an inventory script that has stashes. lock: see Stashes |
| `ResizeStash(id, slots, weight)` | also while it is open |
| `GetStashItems(id)` `GetStashItemCount(id, item, metadata)` | nil when this inventory cannot be asked, which is not the same as empty |
| `AddStashItem(id, item, count, metadata, slot)` `RemoveStashItem(id, item, count, where)` `ClearStash(id, keep)` | false when it does not fit or there is too little. where: a slot, or a metadata table |
| `DropItems(coords, items, { label, model, slots, weight, bucket })` | puts `{ { name, count, metadata } }` on the ground and returns the name of the drop. ox_inventory only, else nil |
| `GetStashes()` | the names of all stashes. ox, qb, ps, lj |
| `OpenPlayerInventory(src, target)` | searching someone. Same |
| `GetVehicleItems(plate)` | `{ trunk = items, glovebox = items }`. nil when the inventory cannot be asked. ox, qb, ps and lj can. origen, tgiann, core and jaksam are asked too, but could not be confirmed |
| `GetItemList()` | every item: `{ [name] = { name, label, image, weight, stack, weapon, description, ammo } }`. Kept for ten minutes |
| `GetItemInfo(item)` `GetItemLabel(item)` `GetItemImage(item)` `GetItemImageFolder()` | the folder as `{ resource, path }`: `{ 'qb-inventory', 'html/images' }`. image: an address for an `<img>`, from the inventory's own folder (`Config.ItemImages`). nil when unknown |
| `RegisterUsableItem(item, function(src, item) end)` | |
| `HasSociety(job)` | true when there is an account money can go to, also when it is empty |
| `GetSocietyMoney(job)` `AddSocietyMoney(job, amount, reason, cents)` `RemoveSocietyMoney(...)` | |
| `CreateSociety(job, label)` | an account for a job that was just made. nayzeee-banking, Renewed-Banking, qb-banking, esx_addonaccount |
| the last argument `system` | all five take the name of a banking script when it has to be that one: `GetSocietyMoney('police', 'qb-banking')`, `AddSocietyMoney(job, amount, reason, cents, 'qb-banking')` |
| `GetCharacter(who)` `SearchCharacters(query, limit)` | like `GetPlayer`, also offline, plus `online` |
| `GetEmployees(job)` | everyone with it, online or not: `{ { identifier, name, grade, gradeLabel, isBoss, active, online, source } }` |
| `GetAllJobs(who)` | all jobs somebody holds, the active one first |
| `AddToJob(who, job, grade)` `RemoveFromJob(who, job)` | gives or takes one job, or changes its grade, without touching the one they work in |
| `GetBankMoney(who)` `AddBankMoney(who, amount, reason, cents)` `RemoveBankMoney(...)` | also offline |
| `GetLicences(who)` `SetLicence(who, kind, on)` | `{ weapon = true }`. The names are those of your server: `drive` on ESX, `driver` on QBCore and Qbox |
| `GetHouses(who)` | `{ { id, system, label, address, coords = { x, y, z }, role } }`. who: see below. role: `owner` or `tenant`. Coords and address can be nil. Kept for 30 seconds |
| `HasHouseKey(who, house)` | true for the owner, a tenant or a key holder. house: the `id` from `GetHouses`. Always checked live |
| `SendDispatch(src, { title, message, code, jobs, priority, coords, street, type, sender, blip })` | priority 1 is urgent. Without coords the player's position is used. type: a short word for the kind of call. sender: the name of who called |
| `IsOfficer(src)` | nayzeee-mdt, nayzeee-police or wasabi_mdt says so. Without them: a job in `Config.Dispatch.jobs` |
| `SetCallChannel(src, channel)` | phone calls: the same number hears each other, 0 = off the call. pma-voice |
| `GiveKeys(src, vehicle, plate)` `RemoveKeys(...)` | vehicle: the entity on the server |
| `GetPhoneNumber(who)` `GetSourceByNumber(number)` | the second one finds online players only |
| `SendMail(who, sender, subject, message)` | true when it is in the mail app. Else false, and it was tried as a phone message, then as a notification. Second value: `mail`, `phone`, `notify`, or nil when it reached nobody |
| `SendPhoneMessage(who, title, message)` | short pop-up on the phone. true when the phone took it, same second value |
| `Notify(src, message, kind, title, duration)` | kind: `success`, `error`, `warning`, `info` |
| `Log(webhook, title, message, color)` | Discord |

**who** is a source when it is a number, and an identifier when it is a text: `GetHouses(3)` is the player with server ID 3, `GetHouses('3')` the character with the identifier 3. The identifier also works for someone offline.

## Client

| Function | Notes |
| --- | --- |
| `IsLoaded()` `GetPlayer()` `GetIdentifier()` `GetJob()` `GetGang()` `HasJob(jobs, onDuty)` | |
| `GetItemCount(item)` `HasItem(item, count)` | to show or hide things. Check again on the server |
| `GetItemList()` `GetItemInfo(item)` `GetItemLabel(item)` `GetItemImage(item)` `GetItemImageFolder()` | like on the server. On ESX only with ox_inventory |
| `Notify(message, kind, title, duration)` | |
| `GetNotifyArea()` | how far down the bridge's notifications reach: 0 = none, 0.25 = a quarter of the screen height. Second value: the position |
| `SetNotifyArea(bottom, position)` | for nayzeee-notify, so it can report its height the same way |
| `ShowPrompt(text, key)` `HidePrompt()` | one per script |
| `Progress({ label, duration, canCancel, disable, anim, prop })` | waits, then true or false. `CancelProgress()`, `IsBusy()` |
| `AddTargetZone(id, coords, radius, options)` `AddTargetBox(id, coords, size, heading, options)` | |
| `AddTargetEntity(id, entity, options)` `AddTargetModel(id, models, options)` | |
| `AddTargetVehicle(id, options)` `AddTargetPlayer(id, options)` `AddTargetPed(id, options)` `RemoveTarget(id)` `HasTarget()` | removed by themselves when the script stops |
| `GiveKeys(vehicle, plate)` `RemoveKeys(...)` `GetFuel(vehicle)` `SetFuel(vehicle, value)` | use the server `GiveKeys` when you can: qbx_vehiclekeys and nayzeee-garages only allow that |
| `GetVehicleProperties(vehicle)` `SetVehicleProperties(vehicle, props)` | the framework's own, so they fit what your garage saved |
| `GetOutfit()` `SetOutfit(outfit)` | remember the clothes and put them back |
| `SetClothes({ components, props })` | uniforms: face, hair and tattoos stay. Pieces: `{ 11, 5, 0 }` = number, style, texture. Style -1 takes a prop off |
| `SaveOutfit(part)` | what the player wears now is what they log in with. part: `'hair'`, `'chain'` and so on, or nothing for everything |
| `GetMetadata(key)` | QBCore and Qbox |
| `IsDead()` `IsCuffed()` | the player themself, on every framework |

Target option: `{ label, icon, onSelect = function(data) end, canInteract = function(entity, distance) end, distance, jobs, onDuty, item, bones }`.

## Both sides

`OnPlayerLoaded(fn)`, `OnPlayerUnloaded(fn)`, `OnJobChange(fn)`, `OnMoneyChange(fn)` (server: source, account, balance, reason), `OnTargetChange(fn)` (client: the target script that started, or nil), `GetFramework()` (`esx`, `qbcore`, `qbox`, `standalone`, `none`), `GetSystem('inventory')`, `GetVersion()`, `GetBuild()`, `Supports('GetHouses')`.
`OnPlayerLoaded` also runs for players who are already in, so restarting a script needs nothing extra.

## Jobs

- `SetJob` makes it the job they work in. `AddToJob` and `RemoveFromJob` are for a second one: Qbox has several jobs itself, QBCore with `ps-multijob`. Other multijob scripts can only be read.
- `DeleteJob(name)` makes everyone who has it unemployed, online or not. Money in the job account stays. QBCore and Qbox read their job files again at the next start, so take it out there too.
- `ChangeGrades('police', { [3] = 4, [2] = false })` gives grade 3 the number 4 and removes grade 2. Everyone moves along; who had a removed grade gets the next lower one.
- With jaksam's jobs_creator these two do nothing: it is the owner of its jobs.

## Stashes

`RegisterStash('evidence', 'Evidence', 50, 100000, { jobs = { police = 2 }, coords = vector3(1.0, 2.0, 3.0), owner = identifier })`

The last part decides who may open it through ox_inventory itself. **Use it with ox_inventory:** without it, a modified game can ask ox for the stash by its name. `OpenStash` does not look at it, there your script decides.

`AddStashItem` counts afterwards, so an inventory that did nothing is noticed. ox and qb are confirmed. qs, tgiann, origen, core and jaksam are asked the way their documentation or other bridges do it: test them. ps, lj and codem can only be read. On plain ESX it uses `esx_addoninventory`.

## Item events

```lua
local id = NZBridge.OnItemAdded({ 'coke', 'weed' }, function(e) end)     -- without a list: every item
NZBridge.OnItemMove('stash_bag', function(e)
    if e.to.type == 'player' then return false end                      -- false: it stays where it is
end)
```

| | e |
| --- | --- |
| `OnItemAdded` | `{ source, item, count, how, by, from }`. how: `created`, `moved` or `changed`. by: the script that gave it |
| `OnItemRemoved` | `{ source, item, count, how, by, to }`. With ox_inventory only what the player moves away, not what a script takes |
| `OnItemCreate` | `{ item, count, to, by }`, before an item is made. Return a table and it becomes the metadata |
| `OnItemMove` | `{ source, item, count, from, to, swap, action }`. action: `move`, `swap`, `stack` or `give`. from and to: `{ type, id }`, type is `player`, `stash`, `trunk`, `glovebox`, `drop` and so on |
| `OnItemUsed` | `{ source, item }` |
| `OnItemBought` | `{ source, item, count, price, currency, shop, shopId }` |
| `OnItemCrafted` | `{ source, item, count, bench }`. Only newer versions of ox_inventory |
| `OnInventoryOpen(fn)` | `{ source, inventory = { type, id } }`, before a stash, a boot or somebody else is opened. false: it stays closed |
| `OnInventoryClosed(fn)` | `{ source, inventory = { id } }`. The inventory only with ox_inventory. Also works with ps and lj |

- They work with `ox_inventory` and `qb-inventory` 2.2 or newer. `OnItemAdded` and `OnItemRemoved` also work with older qb, ps, lj and without an inventory script: how is `changed` there, and nothing can be refused. When it cannot work the answer is false. Else it is a number: `RemoveItemWatch(id)` stops it. A script that stops is removed by itself.
- `OnItemMove` is about moves between two places, not inside one. It has to answer at once: do not wait in it.
- `OnItemAdded` comes a moment later, when the item is really there. Look at what the player has instead of adding up the events.

## Housing

qb-houses, qb-apartments, qbx_properties, ps-housing, esx_property, qs-housing, loaf_housing, vms_housing, rtx_housing, nolag_properties, op-housing, rcore_housing, RxHousing, tk_housing and bcs_housing. Several can run at once.

- `GetHouses` lists homes someone owns or rents. Homes they only have a key for are not in it, `HasHouseKey` does count those.
- op-housing, rcore_housing and qb-apartments: only owners and tenants are known, no key holders.
- Garage points inside houses are not part of this. nayzeee-garages reads those itself.

## Phones

| | Mail offline | Notes |
| --- | --- | --- |
| lb-phone, yseries, yflip-phone, nn_phone, renewed-phone, qb-phone | yes | |
| 17mov_Phone | yes, when the number is known | |
| qs-smartphone, qs-smartphone-pro, gksphone, okokPhone, roadphone | no | |
| npwd, high-phone | | no mail, it becomes a phone message |

`SendPhoneMessage` and `SendMail` can wait for the phone or the database. Use `CreateThread` when your script must go on at once.

yflip-phone is not confirmed by its maker's documentation. Test it.

## Cards in the same place as the notifications

The bridge shows its notifications at the top of the screen. A script with its own cards there can move them:

```lua
AddEventHandler('nayzeee-bridge:notifyArea', function(bottom, position)     -- bottom: 0 to 1 of the screen height, 0 = nothing on screen
    SendNUIMessage({ action = 'cardsTop', bottom = position == 'top' and bottom or 0 })
end)
```

This counts messages from every script that uses `NZBridge.Notify`. It stays 0 when `Config.Systems.notify` is another notification script.

## Target scripts

`ox_target`, `qb-target` and `sleepless_interact` are called directly. Others that take the place of ox_target or qb-target work too, as long as their `fxmanifest.lua` has `provide 'ox_target'` or `provide 'qb-target'`. Run only one of them.

## Cents

Amounts are whole: 12.70 becomes 12. A script that charges cents passes `true` as the last argument of `AddMoney`, `RemoveMoney`, `AddSocietyMoney` or `RemoveSocietyMoney`. The balance then depends on the framework and the banking script keeping decimals.

## Without a framework

`Config.Framework = 'standalone'`. The game license is the identifier, there are no jobs and no bank, and cash is the item `money` of the inventory script. `RegisterUsableItem` does nothing: give the item an export in ox_inventory. With `'auto'` and no framework running, nobody has a character until one starts: the bridge does not guess, so nobody's data is saved under the wrong name.

## Logs that show which script it was

Money and items reach the framework in the name of the bridge. A script that logs the caller finds the real one with `exports['nayzeee-bridge']:GetCaller()` while the change happens. nayzeee-inventorylogs does. Society money is not part of it: those functions get a reason instead.

## Weapons

`weapon_pistol` and `WEAPON_PISTOL` are the same: ox, qb, ps, lj and plain ESX get it the way they write it. On ESX without an inventory script guns are not items. `AddItem`, `RemoveItem`, `HasItem` and `GetItems` use the loadout then: one of each gun, `metadata.ammo` is the ammunition, no serial numbers.

## Dispatch

`nayzeee-mdt` comes first, then `nayzeee-police`, then the others. When the first one fails or does not take calls for these jobs, the next one that runs is asked. If none takes it, everyone on duty in these jobs gets the bridge's own alert.

## Security

- The server side has two events a player can send: "I am ready" without a framework, and saving their own clothes with qb-clothing. Money, items and keys only move when a server script asks.
- Amounts below 1, broken numbers and removals above the balance are refused.
- `OpenStash`, `OpenPlayerInventory`, `CreateJob`, `DeleteJob` and everything for offline characters do what the script says. The bridge cannot know who may do that.
- Your own script still has to check who asks, where they stand and how often.

## Asset Escrow

`fxmanifest.lua` already lists what stays open: `import.lua`, `config` and `custom`. Keep `import.lua` in that list, other scripts load it.
The bridge does not protect other scripts from being copied. Every paid script has to be uploaded with Asset Escrow itself.
