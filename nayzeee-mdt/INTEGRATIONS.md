# Scripts the MDT works with

Nothing to install or edit in the other script unless this page says so. The MDT looks at what is running and uses it. Settings: `config/integrations.lua`.

**Type `mdtcheck` in the server console** after you add or update one of these scripts. It lists what was found, and says so when an export is missing or gave an error. In game it needs the ace `command.mdtcheck`.

How sure we are about each one:

- **Docs**: export names come from the maker's own documentation.
- **Source**: read in the open source code.
- **Same**: the same calls as the other NAYZEEE scripts use.
- **Test**: could not be confirmed. Check it before you rely on it.

A script that gives an error is skipped, and the MDT carries on without it.

## Phones

Mail for fines, sentences and impounded cars, a message when a car is free, and answers to 911 calls. Phones without a mail app get a notification.

| Script | Basis | Notes |
| --- | --- | --- |
| lb-phone | Docs | Messages to a department in the Services app become calls. More messages land on the same call, and officers can answer. |
| yseries (YPhone, YSeries, YFlip) | Docs | Also reaches people who are offline |
| yflip-phone (old folder name) | Test | |
| nn_phone (Nano Phone) | Docs | Mail also reaches people who are offline |
| 17mov_Phone | Docs | |
| npwd | Source | 911 and 912 can be called and texted, see `numbers`. No mail app |
| qb-phone, renewed-phone | Source | |
| qs-smartphone, qs-smartphone-pro | Same | Job alerts become calls |
| gksphone, okokPhone, roadphone, high-phone | Same | |

Another phone can create a call itself: `exports['nayzeee-mdt']:PhoneCall(source, 'police', message)`. For mail use `customMail`.

## Housing

Addresses show on the citizen file, the patient file and warrants. Click one to set a route. Several housing scripts can run at once.

| Script | Basis | Notes |
| --- | --- | --- |
| rtx_housing, vms_housing, nolag_properties, rcore_housing | Docs | |
| op-housing (Other Planet) | Docs | House alarms become police calls |
| esx_property, ps-housing, qbx_properties, qb-houses, qb-apartments | Source | qb-apartments has no position, so no route |
| qs-housing, loaf_housing | Same | |
| RxHousing, tk_housing, bcs_housing | Test | |

Another one: fill in `customHomes`.

## Garages and impound

Impounding in the MDT hands the car to the garage script. Releasing gives it back. Without a garage script the MDT only keeps the record.

| Script | Basis | Impound | Release |
| --- | --- | --- | --- |
| nayzeee-garages | Same | Yes, with fee, hold and reason | Back to its garage |
| esx_garage | Source | Yes, the lot is set in `lots` | Yes |
| qb-garages, qbx_garages | Source | Yes, with the fee | Yes |
| cd_garage | Docs | Yes, without the fee | Yes |
| qs-advancedgarages | Docs | Yes, without the fee | At its own lot |
| vms_garagesv2 | Docs | Yes, only when the car is next to the officer | At its own lot |
| jg-advancedgarages | Docs | Opens JG's own form for the officer. JG has no export for it | At its own lot |

When the owner gets the car at the garage script's lot, the MDT record closes by itself for nayzeee-garages, cd_garage, esx_garage, qb-garages and qbx_garages. The hold in days is only enforced by nayzeee-garages. op-garages has no documented impound export: use `customImpound`.

## Ambulance

A player on the ground for ten seconds becomes an EMS call. An on-duty officer or medic becomes "Officer down" for both services. The call closes when they are up and no unit was on it. Settings: `downed`.

| Script | Basis |
| --- | --- |
| op-ambulancejob (Other Planet), wasabi_ambulance_v2, wasabi_ambulance | Docs |
| esx_death, and QBCore and Qbox medical scripts | Source |
| nn_ambulancejob (Nano) | Test. It documents no exports, so the MDT reads the state the framework keeps |
| nayzeee-ambulance | Sends its own calls, see `install/nayzeee-ambulance.md` |

If your ambulance script already sends an alert for every downed player, set `everyone = false`.

## Police scripts and jail

| Script | Basis | What it does |
| --- | --- | --- |
| nayzeee-police | Own link | See the README |
| op-policejob (Other Planet) | Docs | Jail, department account, weapon registry both ways |
| nn_policejob (Nano) | Docs | Jail, department account, armory serials. Its radar and plate reader feed the plate log and BOLO alarms |
| wasabi_police_v2 | Docs | Jail. It counts in seconds, see `monthSeconds` |
| rcore_prison | Docs | Jail |
| xt-prison, pickle_prisons, qb-prison, esx_jail | Test | Jail |

wasabi_police (the first version), rcore_police and frkn-prison have no jail export that works without their own menu. Use `customJail` in `config/server.lua`.

## Fines

`fines` in `config/server.lua`. Automatic: nayzeee-billing, okokBilling (Docs, online people only), tgg-billing (Docs), else straight from the bank. esx_billing (Source) works when you set it.

## Dispatch

**The dispatch script runs on your server:** its alerts are copied to the MDT board. ps-dispatch (Source), cd_dispatch and rcore_dispatch (Docs), qs-dispatch and origen_police (Same). Players then see both alert cards. Turn one of them off, or set the line to `false` in `Config.Dispatch.listen`.

**It does not run:** the MDT answers its exports, so robbery and shop scripts made for it work without edits. ps-dispatch (every alert), cd_dispatch, cd_dispatch3d, qs-dispatch, rcore_dispatch, core_dispatch, tk_dispatch, nn_dispatch, kibra-dispatch, lb-tablet, wasabi_mdt and op-policejob. List: `Config.Dispatch.answerFor`.

Some scripts first check if the dispatch resource is started. Pick the dispatch by name in their config instead of `auto`, or add `provide 'ps-dispatch'` to our `fxmanifest.lua`.

The same alert again within 90 seconds and 80 metres counts up on the open call. Alerts for jobs without a department here are ignored.

## Weapons

The Firearms app holds serial numbers, owners, and the reports and evidence that name them. "Check a person" reads the guns of whoever stands next to the officer.

ox_inventory (Source): a gun bought in a shop with `registered` metadata is put on the buyer's name. qs-inventory, codem-inventory, origen_inventory, tgiann-inventory, core_inventory (Same) and the QBCore inventory: checking a person.

```lua
exports['nayzeee-mdt']:RegisterWeapon({ serial = 'ABC123', label = 'Combat Pistol', model = 'WEAPON_COMBATPISTOL', identifier = identifier })
exports['nayzeee-mdt']:GetWeapon('ABC123')      -- { serial, label, identifier, name, status, ... } or nil
exports['nayzeee-mdt']:GetHomes(identifier)     -- { { label, address, x, y, z, role } }
```

## Item pictures

Guns, pharmacy products and evidence show the picture from your inventory. The MDT loads it from the inventory's own folder, nothing is copied. No picture there: the icon stays.

| Inventory | Folder |
| --- | --- |
| ox_inventory | `web/images`, or your `inventory:imagepath` setting |
| qb-inventory, ps-inventory, lj-inventory, qs-inventory | `html/images` |
| codem-inventory | `html/itemimages` |
| origen_inventory | `html/images` |
| tgiann-inventory | `inventory_images/images` |
| core_inventory | `html/img` |

- Another folder: set `itemImages` in `config/integrations.lua`, for example `'nui://my_images/items'`. `false` turns pictures off.
- One pharmacy product: add `image = 'nui://...'` to its line in `config/ems.lua`.
- A gun that was typed in by hand gets its picture when the name matches the inventory, "Combat Pistol" for example. Picking it from the list always works.
- ox_inventory: a custom `client.image` on an item is not visible to other scripts on the server. Name the file like the item, or use `itemImages`.
- The browser MDT gets the pictures through your server, so it needs no extra setup.

## Your own adapter

Every adapter is a few lines in `bridge/link`. Copy the closest one, or add yours in a new file listed after them in `fxmanifest.lua`:

```lua
Kit.Add('housing', 'my_housing', {
    needs = { 'GetHomes' },
    homes = function(identifier)
        return { { label = 'Grove Street 1', address = 'Davis', x = 0.0, y = 0.0, z = 0.0, role = 'Owner' } }
    end
})
```
