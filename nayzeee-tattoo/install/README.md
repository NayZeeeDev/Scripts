# NAYZEEE Tattoo - item install

nayzeee-tattoo uses 11 items (`Config.Items` in `config.lua`), all in ox_inventory.

| File | For |
|---|---|
| `ox_inventory_items.lua` | paste into `ox_inventory/data/items.lua` |
| `nayzeee_tattoos.sql` | optional; the table creates itself on start |

| Item | Step | Used up |
|---|---|---|
| `green_soap` | Skin prep: spray | 1 per session |
| `disposable_razor` | Skin prep: shave | 1 per session |
| `stencil_gel` | Stencil: gel | 1 per session |
| `tattoo_stencil` | Stencil: press & peel. **Printed at the station printer**, carries the design in metadata | the one you press |
| `thermal_paper` | Printer, only when `Config.Printer.requirePaper = true` | 1 per print |
| `skin_marker_light` | Freehand: rough sketch | never (must be carried) |
| `skin_marker_dark` | Freehand: detail pass | never (must be carried) |
| `nitrile_gloves` | Needle | 1 per session |
| `ink_caps` | Needle | 1 per session |
| `tattoo_needle` | Needle | 1 per session |
| `vaseline` | Needle | 1 per session |

Change what each step needs, and how many it takes, in `Config.StepItems`. Items are
taken **on the server when a step starts**, so every item has `consume = 0` in ox.

**Selling the supplies:** add the items to an ox_inventory shop (`ox_inventory/data/shops.lua`)
limited to the `tattoo` job, or hand them out from your framework's job stash.

**Renaming items:** change the name in `Config.Items` and the matching key in
`ox_inventory/data/items.lua`. For `tattoo_stencil`, keep the
`client.export = 'nayzeee-tattoo.useStencil'` line on the renamed item.
