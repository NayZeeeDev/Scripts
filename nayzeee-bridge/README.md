# nayzeee-bridge 1.0.0

One bridge for every NAYZEEE script. ESX, QBCore and Qbox. It finds your framework, inventory, target, keys, fuel, dispatch, society money, housing, phone and clothing by itself, and brings notifications, prompts and a progress bar. Needs only `oxmysql`, which every framework already uses.

## Install

1. Put the folder in `resources`. It must be named `nayzeee-bridge`.
2. In `server.cfg`, after your framework and inventory, before your NAYZEEE scripts:
   ```cfg
   ensure nayzeee-bridge
   ```
3. Type `nzbridge` in the server console, or `/nzbridge` in game as an admin, to see what was found.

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

`NZBridge.Require('1.0.0')` at the top of a file stops the script with a clear message when the bridge is too old.

## Server

| Function | Returns |
| --- | --- |
| `GetPlayer(src)` | `{ source, identifier, name, firstname, lastname, dob, gender, phone, job, gang }` or nil |
| `GetPlayers()` | everyone with a character, same shape |
| `GetIdentifier(src)` `GetName(src)` `GetSource(identifier)` `IsLoaded(src)` | |
| `GetJob(src)` `GetGang(src)` | `{ name, label, grade, gradeLabel, onDuty, isBoss }` |
| `HasJob(src, jobs, onDuty)` | jobs: `'police'`, `{ 'police', 'sheriff' }` or `{ police = 2 }` for the lowest grade |
| `GetPlayersWithJob(jobs, anyDuty)` `GetJobCount(jobs, anyDuty)` | on duty only, unless `anyDuty` is true |
| `SetJob(src, name, grade)` `SetDuty(src, on)` `GetJobs()` `GetGangs()` | ESX has no duty |
| `GetMoney(src, account)` `AddMoney(src, account, amount, reason)` `RemoveMoney(...)` | account: `cash`, `bank`, `black` (ESX), `crypto` (QBCore, Qbox). false when it did not work |
| `GetMetadata(src, key)` `SetMetadata(src, key, value)` | |
| `IsAdmin(src)` | `Config.AdminGroups` or the ACE `nayzeee.admin` |
| `GetItems(src)` `GetItem(src, item, metadata)` `GetItemBySlot(src, slot)` | `{ name, label, count, slot, metadata }` |
| `GetItemCount(src, item, metadata)` `HasItem(src, item, count, metadata)` `CanCarry(src, item, count)` | |
| `AddItem(src, item, count, metadata)` | false when the player cannot carry it |
| `RemoveItem(src, item, count, where)` | where: nothing, a slot, or a metadata table. Takes nothing when there is too little |
| `SetItemMetadata(src, slot, metadata)` `GetItemLabel(item)` | |
| `RegisterUsableItem(item, function(src, item) end)` | |
| `GetSocietyMoney(job)` `AddSocietyMoney(job, amount, reason)` `RemoveSocietyMoney(...)` | |
| `GetHouses(who)` | `{ { id, system, label, address, coords = { x, y, z }, role } }`. who: a source, or an identifier for someone offline. role: `owner` or `tenant`. Coords and address can be nil. Kept for 30 seconds |
| `HasHouseKey(who, house)` | true for the owner, a tenant or a key holder. house: the `id` from `GetHouses`. Always checked live |
| `SendDispatch(src, { title, message, code, jobs, priority, coords, blip })` | priority 1 is urgent. Without coords the player's position is used |
| `GiveKeys(src, vehicle, plate)` `RemoveKeys(...)` | vehicle: the entity on the server |
| `GetPhoneNumber(src)` `SendMail(src, sender, subject, message)` | false when there is no phone: the player gets a notification |
| `Notify(src, message, kind, title, duration)` | kind: `success`, `error`, `warning`, `info` |
| `Log(webhook, title, message, color)` | Discord |

## Client

| Function | Notes |
| --- | --- |
| `IsLoaded()` `GetPlayer()` `GetIdentifier()` `GetJob()` `GetGang()` `HasJob(jobs, onDuty)` | |
| `GetItemCount(item)` `HasItem(item, count)` | to show or hide things. Check again on the server |
| `Notify(message, kind, title, duration)` | |
| `ShowPrompt(text, key)` `HidePrompt()` | one per script |
| `Progress({ label, duration, canCancel, disable, anim, prop })` | waits, then true or false. `CancelProgress()`, `IsBusy()` |
| `AddTargetZone(id, coords, radius, options)` `AddTargetBox(id, coords, size, heading, options)` | |
| `AddTargetEntity(id, entity, options)` `AddTargetModel(id, models, options)` | |
| `AddTargetVehicle(id, options)` `AddTargetPlayer(id, options)` `RemoveTarget(id)` `HasTarget()` | removed by themselves when the script stops |
| `GiveKeys(vehicle, plate)` `RemoveKeys(...)` `GetFuel(vehicle)` `SetFuel(vehicle, value)` | use the server `GiveKeys` when you can: qbx_vehiclekeys and nayzeee-garages only allow that |
| `GetOutfit()` `SetOutfit(outfit)` | remember the clothes and put them back |

Target option: `{ label, icon, onSelect = function(data) end, canInteract = function(entity, distance) end, distance, jobs, onDuty, item }`.

## Both sides

`OnPlayerLoaded(fn)`, `OnPlayerUnloaded(fn)`, `OnJobChange(fn)`, `GetFramework()` (`esx`, `qbcore`, `qbox`, `none`), `GetSystem('inventory')`, `GetVersion()`.
`OnPlayerLoaded` also runs for players who are already in, so restarting a script needs nothing extra.

## Housing

qb-houses, qb-apartments, qbx_properties, ps-housing, esx_property, qs-housing, loaf_housing, vms_housing, rtx_housing, nolag_properties, op-housing, rcore_housing, RxHousing, tk_housing and bcs_housing. Several can run at once.

- `GetHouses` lists homes someone owns or rents. Homes they only have a key for are not in it, `HasHouseKey` does count those.
- op-housing, rcore_housing and qb-apartments: only owners and tenants are known, no key holders.
- Garage points inside houses are not part of this. nayzeee-garages reads those itself.

## Security

- The server side has no event a player can send. Money, items and keys only move when a server script asks.
- Amounts below 1, broken numbers and removals above the balance are refused.
- Your own script still has to check who asks, where they stand and how often.

## Asset Escrow

`fxmanifest.lua` already lists what stays open: `import.lua`, `config` and `custom`. Keep `import.lua` in that list, other scripts load it.
The bridge does not protect other scripts from being copied. Every paid script has to be uploaded with Asset Escrow itself.
