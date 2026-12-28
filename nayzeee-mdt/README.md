# nayzeee-mdt 1.0.0

Police MDT, EMS MDT, in-vehicle CAD and siren controller in one resource. ESX, QBCore and Qbox.

## Install

1. Put the folder in `resources`. It must be named `nayzeee-mdt`.
2. In `server.cfg`, after your framework:
   ```cfg
   ensure oxmysql
   ensure nayzeee-mdt
   ```
3. Open `config/config.lua` and match `Config.Departments` to your job names. `ambulance` opens the EMS MDT, `police` and `sheriff` the police one.
4. Start the server. The tables (`nzm_*`) are created by themselves.

Needs only `oxmysql`. No ox_lib, no screenshot script.

Had the older ESX-only nayzeee-mdt? This replaces it. Remove the old folder. The old tables (`nz_mdt_*`) are left alone, but old records are not carried over.

## Controls

| What | Default |
| --- | --- |
| Open the MDT | `/mdt` or F6 |
| CAD, front seat of a patrol car | `/cad` or F7, then F1 to F7 for the pages |
| Search and all apps | Ctrl K or / inside the MDT and CAD |
| Answer a welfare check | Y |
| Respond to the newest alert | Y |
| Patrol plate reader | `/alpr` or the ALPR page in the CAD |
| Move the plate reader | `/alprmove`, or O in a patrol car: drag to move, scroll to resize, double click for the default spot |
| Panic | `/panic`, or the button in the MDT and CAD |
| Civilian calls | `/911pd message`, `/911ems message` |

Players can rebind the keys in GTA settings > Key Bindings > FiveM.

## How the MDT works

The live city map is the MDT. Calls run along the bottom, the panel on the right holds the call, wanted list, chat, radio and briefing. Records open as sheets beside the map: drag the left edge to resize, use the buttons on top for two sheets or the whole screen, click the map button to go back. Eight apps fit in the dock, pin them in the search box.

- **Map**: turn units, calls, zones, cameras and hot spots on or off. Drawn zones show on every unit's game map for `Config.Zones.minutes`. Open a person or a car to see where its plates were read.
- **Traffic stops**: plate, check, outcome in one flow. After `Config.Stops.welfareMinutes` the officer is asked if all is well. No answer sends backup.
- **Pursuits**: the lead car draws the route on every map. If the lead drops out, the next unit takes over. Ending one can fill in the report.
- **Impound**: `Config.Impound`. The garage script takes the car when one of the supported ones runs, see `INTEGRATIONS.md`. Otherwise the car next to the officer is removed and the MDT keeps the record. `exports['nayzeee-mdt']:IsImpounded(plate)` tells other scripts.
- **Firearms**: serial numbers, owners, status and the history of each gun: sold, new owner, stolen, seized, who carried it, every step in evidence. "Check a person" reads the guns of whoever stands next to you.
- **Case boards**: people, cars, reports, evidence, photos and notes tied together with string.
- **Officer files**: hours, certificates (`Config.Certificates`), commendations and warnings. Warnings are only visible to the officer and command.
- **Bulletins** and **Insights** for command.
- **EMS**: body map and vitals trend in care reports, triage board for mass casualty scenes.

New permissions: `map.draw`, `pursuit.start`, `stops.use`, `impound.create`, `impound.release`, `cases.view`, `cases.edit`, `cases.delete`, `bulletins.post`, `stats.view`, `staff.file`, `triage.use`. If you keep an older `config.lua`, add them or nobody can use these parts.

**Item pictures** come from your inventory script by themselves, see `INTEGRATIONS.md`.

## Permissions

`Config.Permissions` holds the lowest grade for every action, per service. Use a table for one job: `{ default = 1, sheriff = 2 }`. `false` turns an action off. Bosses can do everything. The server checks every request.

## Other scripts

Phones, housing, garages, ambulance and police scripts, dispatch, billing and inventories are found by themselves. The full list, and how sure we are about each one, is in **`INTEGRATIONS.md`**. Settings: `config/integrations.lua`. Type `mdtcheck` in the server console to see what was found.

## Fines, jail and radio

`config/server.lua` (players cannot read it):

- **Fines**: an invoice through `nayzeee-billing`, `okokBilling` or `tgg-billing` when one runs, else straight from the bank account into the department society. Not enough money, or offline: on record as unpaid.
- **Jail**: finds xt-prison, rcore_prison, pickle_prisons, op-policejob, nn_policejob, wasabi_police_v2, qb-prison or esx_jail. Another script goes in `customJail`. Without one, the sentence is recorded and the officer is told nobody was jailed.
- **Radio**: `nayzeee-radio` or `pma-voice`. Channels are in `Config.Radio`.

The adapters are in `bridge/services.lua`.

## Siren controller

Opens by itself in the front seats of an emergency vehicle. Q lights, left ALT siren, E horn, O to use it with the mouse. Everything else: `sirens/README.md`. Remove `lvc` before you use it, or set `Config.Sirens = false`.

## CCTV

24 cameras are included. To add one, stand where the camera should be, look where it should look, then CCTV > +. "Edit access" sets the departments and lowest rank for each camera.

The eight street cameras (S-001 to S-008) have approximate positions. Check them once and move the ones you do not like.

## CAD laptop

Every car interior is different. Sit in the car, run `/cadadjust`, move the laptop, press ENTER and copy the line from F8 into `Config.CAD.prop.perModel`. Add non-emergency models in `Config.CAD.models`.

## Browser access

MDT > Settings > Browser access gives a one-time code. The browser session ends when the player leaves, changes character or leaves the department. Set `Config.Remote.url` if the shown address is wrong. Use the https address your players normally get (cfx.re or your own proxy), not plain http, because codes and records go over that connection.

Not available in the browser: camera feeds, taking photos, panic, backup and pharmacy.

## Dispatch from other scripts

```lua
-- server side
exports['nayzeee-mdt']:CreateCall({
    service = 'police',            -- 'police' | 'ems' | 'all', or departments = { 'police' }
    title = 'Store robbery', message = 'Silent alarm', code = '10-90',
    priority = 1,                  -- 1 high, 2 normal, 3 low
    coords = vector3(24.0, -1345.0, 29.5), plate = '82KLM221'
})
```

Also: `CloseCall(id)`, `GetCalls(service)`, `GetUnits(service)`, `OnDutyCount(service)`, `IsOfficer(src)`, `IsMedic(src)`, `IsOnDuty(src)`, `GetPursuits()`, `IsImpounded(plate)`.

Scripts made for ps-dispatch, cd_dispatch, qs-dispatch, rcore_dispatch and others work as they are, see `INTEGRATIONS.md`. nayzeee-garages and nayzeee-drugselling look for `wasabi_mdt`: if you do not run that script, uncomment `provide 'wasabi_mdt'` at the end of `fxmanifest.lua` and they send their alerts here.

EMS calls: see `install/nayzeee-ambulance.md`.

## With nayzeee-police

Start both and they link by themselves. There is nothing to set.

- Calls, units and statuses are the same on both sides, and notes written in the MDT land in the call timeline. nayzeee-police shows the alert card and the map blips to its officers, the MDT keeps the board. EMS is unchanged.
- Officers go on duty at their station. The MDT follows.
- Warrants, BOLOs, stolen vehicles and tags show on nayzeee-police plate checks and its fingerprint scanner.
- Jail sentences use the nayzeee-police prison. Paid fines go to the department account, unpaid ones wait at its front desk.
- Mugshots, lab evidence and docked bodycam clips land in the MDT.
- F6 is the nayzeee-police radial menu, so the MDT opens with F5 by default.

The job names in `Config.Departments` must match the jobs of your nayzeee-police departments.

## Good to know

- **Radio:** police channels are 100.0, 101.0 and 102.0 in `Config.Radio`. Any other script that puts officers on a channel must use the same numbers, or they show as off air.
- **Team chat channels:** `Config.Chat`. `grade` limits a channel to that rank and up, checked on the server.
- **Database:** `nzm_chat` gets one new column, `channel`. It is added by itself on start and old messages stay in Department.
- **Tablet camera:** left click takes the photo, E flips to selfie, Q switches Photo, Flash and Night, left Alt frees the mouse for the on-screen buttons.
- **Plate reader:** a wanted plate stays locked in its slot for `Config.ALPR.lockHits` seconds and marks the small map for five minutes.
- **Bill calculator:** services and prices in `Config.EMS.fees`. It only works out the amount.
- **Pharmacy:** products with `needs` only show while that script runs.
- **Speed in km/h:** set `Config.SpeedUnit = 'kmh'` and change `Config.ALPR.limits` to km/h too.
- Numbers use JetBrains Mono (SIL Open Font License, `web/fonts/OFL-JetBrainsMono.txt`).

## Look

Police is teal, EMS is red. Change either in `Config.Accent`; every card, button and glow follows that colour. `Config.Accent.ems = '#08afa2'` makes both teal.

The map opens in the dark Tactical style; players switch to the colour Atlas with the layers button, or set `Config.Map.default = 'atlas'`.

Preview without a server: open `web/index.html` in a browser. Add `?ems`, `?cad` or `?hud` to the address.

## Photos

Photos are stored in the database (`nzm_photos`, roughly 100 to 250 KB each). `Config.Photos.keepDays` deletes old ones on start, including photos still used in reports.
