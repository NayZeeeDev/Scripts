# Props

The compiled files are already in `nz-salon/stream/`: 129 models, one texture dictionary and one archetype file. You only need this folder to change a prop.

| File | What it is |
|---|---|
| `build_props.py` | Models every prop, its LODs, collision and textures, and writes `nz_salon_props.blend` |
| `compile.py` | Converts the `.blend` to `.ydr`, `.ytd` and `.ytyp` with CodeWalker's library, then loads every file back and checks it |
| `palettes.json` | Colours of the dyes, polishes and hair piles. Keep it in step with `config.lua` |
| `PROPS.md` | Triangle counts, LOD distances and shaders |

```
blender -b -P build_props.py
blender -b -P compile.py        # needs the .NET 8 SDK
```

Coloured props get one model per colour, numbered from `00`: `nz_salon_dye_<level>_<colour>`, `nz_salon_polish_<colour>` and `nz_salon_hair_*_<colour>`. Everything else uses its plain name.

Hand-held props have their origin at the grip, with the tool pointing up Z. Furniture stands on its origin and faces +Y. To replace a prop with your own, keep the name and origin and drop your `.ydr` into `stream/`.

## Truck livery

`truck_livery_template.png` is 2048 x 1024 for one side of the box, with the safe area marked. The native `benson` has no livery slot, so add the texture to a replacement or add-on truck, then set `Config.Stock.truck` and `Config.Stock.livery`.
