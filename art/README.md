# Props and building

The compiled files are already in `nz-salon/stream/`. You only need this folder to change a prop, change the building or move it.

| File | What it is |
|---|---|
| `build_props.py` | Models every prop, its LODs, collision and textures, and writes `nz_salon_props.blend` |
| `build_mlo.py` | The salon interior: one floor plan that sets walls, rooms, portals, collision, lights, furniture and the script's stations |
| `compile.py` | Converts everything to `.ydr`, `.ytd`, `.ytyp`, `.ybn` and `.ymap` with CodeWalker's library, then loads every file back and checks it |
| `palettes.json` | Colours of the dyes, polishes and hair piles. Keep it in step with `config.lua` |
| `PROPS.md` | Triangle counts, LOD distances and shaders |

```
blender -b -P build_props.py
blender -b -P build_mlo.py
python ../tests/mlo.py          # is the floor plan still walkable?
blender -b -P ../tests/mlo_mesh.py   # flicker, gaps, inside-out models
blender -b -P compile.py        # needs the .NET 8 SDK
```

Coloured props get one model per colour, numbered from `00`: `nz_salon_dye_<level>_<colour>`, `nz_salon_polish_<colour>` and `nz_salon_hair_*_<colour>`. Everything else uses its plain name.

Hand-held props have their origin at the grip, with the tool pointing up Z. Furniture stands on its origin and faces +Y. To replace a prop with your own, keep the name and origin and drop your `.ydr` into `stream/`.

`compile.py` also needs the five map files of the original studio in `art/attached/` (named in the main README). They are not ours to publish, so git ignores that folder.

## Exporting from Sollumz instead

`compile.py` does all of this for you. If you edit a prop by hand in Blender with Sollumz:

1. **Scale and origin.** Apply rotation and scale (1.0). Keep the origin: the grip for tools, floor level for furniture.
2. **Mesh.** Model in quads, then triangulate on export. Shade smooth with sharp edges marked.
3. **Shaders.** `normal_spec.sps` for solids, `normal_spec_alpha.sps` for glass, `emissive.sps` or `emissivestrong.sps` for screens and lights, `normal_spec_tnt.sps` for tinted parts. The exact set per prop is in `PROPS.md`.
4. **Textures.** Diffuse, normal and specular as DXT1, anything with alpha as DXT5. Sizes are powers of two with full mipmaps, 1024 or 2048. Ambient occlusion goes in the red and green vertex colours, and blue marks tinted parts. Keep each `.ytd` under 16 MB.
5. **LODs.** High, medium at about 45% and low at about 15% of the triangles, with the distances in `PROPS.md`.
6. **Collision.** Box bounds only. Furniture uses the map and prop flags; hand props are never solid while held.
7. **Archetype.** Copy an `<Item>` in `nz_salon_props.ytyp.xml`, which is the template, and set the name, bounds, `lodDist` and `textureDictionary`.

## Truck livery

`truck_livery_template.png` is 2048 x 1024 for one side of the box, with the safe area marked. The native `benson` has no livery slot, so add the texture to a replacement or add-on truck, then set `Config.Stock.truck` and `Config.Stock.livery`.
