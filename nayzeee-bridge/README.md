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
| `GetJob(src)` `GetGang(src)` | `{ name, label, grade, gradeLabel, gradeName, onDuty, isBoss, dutyKnown }`. dutyKnown is false when the framework has no duty |
| `HasJob(src, jobs, onDuty)` | jobs: `'police'`, `{ 'police', 'sheriff' }` or `{ police = 2 }` for the lowest grade |
| `GetPlayersWithJob(jobs, anyDuty)` `GetJobCount(jobs, anyDuty)` | on duty only, unless `anyDuty` is true |
| `SetJob(src, name, grade)` `SetDuty(src, on)` `GetJobs()` `GetGangs()` | only newer versions of ESX have duty. Grades: `{ label, name, salary, isBoss }` |
| `CreateJob(name, { label, type, defaultDuty, offDutyPay, grades })` | grades: `{ [0] = { name, label, payment, isBoss } }`. Makes or updates a job. Call it at every start: QBCore and Qbox forget it when the server stops |
| `GetMoney(src, account)` `AddMoney(src, account, amount, reason, cents)` `RemoveMoney(...)` | account: `cash`, `bank`, `black` (on QBCore and Qbox the item `Config.BlackMoneyItem`), `crypto` (QBCore, Qbox). false when it did not work |
| `GetAccounts(src)` `SetMoney(src, account, amount, reason)` | every account under the framework's own name, and putting a balance back |
| `GetMetadata(src, key)` `SetMetadata(src, key, value)` | |
| `IsAdmin(src)` | `Config.AdminGroups` or the ACE `nayzeee.admin` |
| `GetGroups(src)` | the staff groups as `{ admin = true }`, for scripts with more than one kind of staff |
| `GetItems(src, item)` `GetItem(src, item, metadata)` `GetItemBySlot(src, slot)` | `{ name, label, count, slot, metadata }` |
| `GetItemCount(src, item, metadata)` `HasItem(src, item, count, metadata)` `CanCarry(src, item, count)` | |
| `AddItem(src, item, count, metadata)` | false when the player did not get it: cannot carry it, no such item, or already has that gun on plain ESX |
| `RemoveItem(src, item, count, where)` | where: nothing, a slot, or a metadata table. Takes nothing when there is too little |
| `SetItemMetadata(src, slot, metadata)` | |
| `RegisterStash(id, label, slots, weight)` `OpenStash(src, id)` | weight in grams. false without an inventory script that has stashes |
| `OpenPlayerInventory(src, target)` | searching someone. Same |
| `GetVehicleItems(plate)` | `{ trunk = items, glovebox = items }`. nil when the inventory cannot be asked: ox, qb, ps and lj can |
| `GetItemList()` | every item: `{ [name] = { name, label, image } }`. Kept for ten minutes |
| `GetItemInfo(item)` `GetItemLabel(item)` `GetItemImage(item)` | image: an address for an `<img>`, from the inventory's own folder (`Config.ItemImages`). nil when unknown |
| `RegisterUsableItem(item, function(src, item) end)` | |
| `HasSociety(job)` | true when there is an account money can go to, also when it is empty |
| `GetSocietyMoney(job)` `AddSocietyMoney(job, amount, reason, cents)` `RemoveSocietyMoney(...)` | |
| `CreateSociety(job, label)` | an account for a job that was just made. nayzeee-banking, Renewed-Banking, qb-banking, esx_addonaccount |
| `GetHouses(who)` | `{ { id, system, label, address, coords = { x, y, z }, role } }`. who: see below. role: `owner` or `tenant`. Coords and address can be nil. Kept for 30 seconds |
| `HasHouseKey(who, house)` | true for the owner, a tenant or a key holder. house: the `id` from `GetHouses`. Always checked live |
| `SendDispatch(src, { title, message, code, jobs, priority, coords, blip })` | priority 1 is urgent. Without coords the player's position is used |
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
| `Notify(message, kind, title, duration)` | |
| `GetNotifyArea()` | how far down the bridge's notifications reach: 0 = none, 0.25 = a quarter of the screen height. Second value: the position |
| `ShowPrompt(text, key)` `HidePrompt()` | one per script |
| `Progress({ label, duration, canCancel, disable, anim, prop })` | waits, then true or false. `CancelProgress()`, `IsBusy()` |
| `AddTargetZone(id, coords, radius, options)` `AddTargetBox(id, coords, size, heading, options)` | |
| `AddTargetEntity(id, entity, options)` `AddTargetModel(id, models, options)` | |
| `AddTargetVehicle(id, options)` `AddTargetPlayer(id, options)` `AddTargetPed(id, options)` `RemoveTarget(id)` `HasTarget()` | removed by themselves when the script stops |
| `GiveKeys(vehicle, plate)` `RemoveKeys(...)` `GetFuel(vehicle)` `SetFuel(vehicle, value)` | use the server `GiveKeys` when you can: qbx_vehiclekeys and nayzeee-garages only allow that |
| `GetVehicleProperties(vehicle)` `SetVehicleProperties(vehicle, props)` | the framework's own, so they fit what your garage saved |
| `GetOutfit()` `SetOutfit(outfit)` | remember the clothes and put them back |
| `SaveOutfit(part)` | what the player wears now is what they log in with. part: `'hair'`, `'chain'` and so on, or nothing for everything |
| `GetMetadata(key)` | QBCore and Qbox |

Target option: `{ label, icon, onSelect = function(data) end, canInteract = function(entity, distance) end, distance, jobs, onDuty, item, bones }`.

## Both sides

`OnPlayerLoaded(fn)`, `OnPlayerUnloaded(fn)`, `OnJobChange(fn)`, `GetFramework()` (`esx`, `qbcore`, `qbox`, `standalone`, `none`), `GetSystem('inventory')`, `GetVersion()`, `GetBuild()`, `Supports('GetHouses')`.
`OnPlayerLoaded` also runs for players who are already in, so restarting a script needs nothing extra.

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

`Config.Framework = 'standalone'`. The game license is the identifier, there are no jobs and no bank, and cash is the item `money` of the inventory script. With `'auto'` and no framework running, nobody has a character until one starts: the bridge does not guess, so nobody's data is saved under the wrong name.

## Logs that show which script it was

Money and items reach the framework in the name of the bridge. A script that logs the caller finds the real one with `exports['nayzeee-bridge']:GetCaller()` while the change happens. nayzeee-inventorylogs does.

## Weapons

`weapon_pistol` and `WEAPON_PISTOL` are the same: ox, qb, ps, lj and plain ESX get it the way they write it. On ESX without an inventory script guns are not items. `AddItem`, `RemoveItem`, `HasItem` and `GetItems` use the loadout then: one of each gun, `metadata.ammo` is the ammunition, no serial numbers.

## Dispatch

`nayzeee-mdt` comes first, then `nayzeee-police`, then the others. When the first one fails or does not take calls for these jobs, the next one that runs is asked. If none takes it, everyone on duty in these jobs gets the bridge's own alert.

## Security

- The server side has no event a player can send, except "I am ready" without a framework. Money, items and keys only move when a server script asks.
- Amounts below 1, broken numbers and removals above the balance are refused.
- `OpenStash`, `OpenPlayerInventory` and `CreateJob` do what the script says. The bridge cannot know who may do that.
- Your own script still has to check who asks, where they stand and how often.

## Asset Escrow

`fxmanifest.lua` already lists what stays open: `import.lua`, `config` and `custom`. Keep `import.lua` in that list, other scripts load it.
The bridge does not protect other scripts from being copied. Every paid script has to be uploaded with Asset Escrow itself.
