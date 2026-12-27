# nayzeee-ambulance 1.0.0

## Install

1. Needs `ox_lib`, `oxmysql` and OneSync. Works with ESX, QBCore, Qbox, ox_core or without a framework.
2. Put the folder in `resources` as `nayzeee-ambulance`. Remove your old ambulance job / death script.
3. Add the items: `install/ox_inventory.lua`, `install/qb-core.lua` or `install/esx.sql`, and copy the pictures from
   `web/img/items` to your inventory.
4. `server.cfg`:

   ```
   ensure ox_lib
   ensure oxmysql
   ensure nayzeee-ambulance
   add_ace group.admin nza.admin allow
   ```

   The database tables are created on the first start (or run `sql/install.sql` yourself).
5. In game: `/emsmanager`, create a department, pick a point type and place it.

Everything else is in `config.lua`; every text is in `locales/en.lua`.

## Commands

| Command | Who | What |
|---|---|---|
| `/emsmanager` | admins, ranks with *Manage department* | departments, ranks, points |
| `/revive [id]` `/heal [id]` | admins | |
| `/injure [id] [type] [region] [1-4]` | admins | types: laceration gunshot shrapnel burn fracture internal contusion, or `down` `arrest` `dead` |
| `/emspatient [type] [region] [1-4]` | admins | practice patient in front of you; `arrest` = no pulse; `clear` removes them |

Regions: `head neck chest abdomen l_arm r_arm l_leg r_leg`

## For other scripts (server)

```lua
exports['nayzeee-ambulance']:Revive(source)
exports['nayzeee-ambulance']:Heal(source)
exports['nayzeee-ambulance']:State(source)     -- 'healthy' 'wounded' 'arrest' 'dead'
exports['nayzeee-ambulance']:Injure(source, 'laceration', 'l_arm', 2)
```

## Models

`stream/` holds every compiled prop. `tools/props/SPEC.md` documents each one (size, origin, attachment, LODs, textures,
collision) with the Blender / Sollumz steps, and `tools/props/nz_amb_props.ytyp.xml` is the `.ytyp` template.
The `tools` folder is not needed on the server.
