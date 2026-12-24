# wasabi_mdt + nayzeee-drugselling

Nothing has to be set up. If wasabi_mdt is started, nayzeee-drugselling sends its police calls to the MDT.

## 1. Add the narcotics call type (2 lines)

Open `wasabi_mdt/config/shared/config.lua`. This file is open, not escrowed.

In `dispatchTypeRows`, add this line under the `panic` row:

```lua
    { 'drugs',        'Narcotics Activity', 'cannabis' }, -- nayzeee-drugselling alerts
```

In `Config.PremadeDispatches`, change the `drug_deal` type from `'disturbance'` to `'drugs'`.

The wasabi_mdt zip that came with this update already has both changes. If you skip this step, calls still arrive as Public Disturbance, and the console says so once.

## 2. Start order

```
ensure ox_lib
ensure oxmysql
ensure wasabi_mdt
ensure nayzeee-drugselling
```

## 3. Config (nayzeee-drugselling/config.lua, Config.Police)

| Setting | Default | What it does |
|---|---|---|
| `dispatch` | `'auto'` | Uses wasabi_mdt first when it's running. Set it to `'wasabi_mdt'` to force it. |
| `jobs` | police, sheriff, state, sasp, lssd | Jobs that count as police. Add any extra wasabi departments here so the ox_target "Seize as evidence" option shows for them. |
| `mdtOfficers` | `true` | Also counts anyone wasabi's `IsOfficer` approves: its departments plus staff override. |
| `mdt.type` | `'drugs'` | MDT call type. If wasabi's config doesn't have it, `'disturbance'` is used. |
| `mdt.priority` | `2` | Street-sale priority. Dealer sales send 3, dead drop tips 3, stakeout hits 4. |
| `mdt.sender` | `'Anonymous Caller'` | Name shown as the caller. Stakeout hits say "Stakeout". |

## What shows up in the MDT

| Event | Title | Priority |
|---|---|---|
| Street sale called in | Drug sale | 2 |
| Dealer sale called in | Suspicious hand-off | 3 |
| Washing money with OG Tre called in | Suspicious hand-off | 3 |
| Dead drop tipped off | Tip: dead drop | 3 |
| Bag left inside a `/stakeout` area | Stakeout: dead drop made | 4 |

Every call carries the street name and the coordinates, so the MDT puts a blip on the map.

## Security

The nayzeee-drugselling server makes every call through wasabi's server `CreateDispatch` export. The server decides whether police get called and keeps the title, text and coordinates. It asks only the seller's game for the street name, which gets cleaned and shortened. If there's no answer within 1.5 s, the call goes out as "Reported Area". Players can't trigger calls themselves.

## Duty

Officers who are off duty (ESX `job.onDuty = false`) don't count toward `Street.minCops` and don't get drop tips. They can still seize bags and search drops.
