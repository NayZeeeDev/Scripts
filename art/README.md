# Props and building

The compiled files are already in `nayzeee-salon-map/stream/`. You only need this folder to change a prop, change the building or move it.

| File | What it is |
|---|---|
| `build_props.py` | Models every prop, its LODs, collision and textures, and writes `nz_salon_props.blend` |
| `props_hd.py` | The detailed bottles, hand tools, fallen hair and supply crate, used by `build_props.py` |
| `labels.mjs`, `labels/` | Draws the printed parts: bottle labels, crate stickers, lamp timer, file grit |
| `render_studio.py` | Studio shots of the props for `preview_props.jpg` |
| `studio.py` | Reads the original studio: models, collision, portals and the author's props |
| `build_mlo.py` | Reworks the studio: new materials and lighting, added rooms, furniture and the script's stations |
| `MLO.md`, `COORDINATES.md` | Redesign notes, and every station in world coordinates |
| `compile.py` | Converts everything to `.ydr`, `.ytd`, `.ytyp`, `.ybn` and `.ymap` with CodeWalker's library, then loads every file back and checks it |
| `palettes.json` | Colours of the dyes, polishes and hair piles. Keep it in step with `config/services.lua` |
| `PROPS.md` | Triangle counts, LOD distances and shaders |

```
blender -b -P build_props.py
blender -b -P build_mlo.py
python ../tests/mlo.py          # is the floor plan still walkable?
blender -b -P ../tests/mlo_mesh.py   # flicker, gaps, inside-out models
blender -b -P compile.py        # needs the .NET 8 SDK
```

Coloured props get one model per colour, numbered from `00`: `nz_salon_dye_<level>_<colour>`, `nz_salon_polish_<colour>`, `nz_salon_polish_brush_<colour>`, `nz_salon_tint_brush_<colour>` and `nz_salon_hair_*_<colour>`. Everything else uses its plain name.

Hand-held props have their origin at the grip, with the tool pointing up Z. Furniture stands on its origin and faces +Y. To replace a prop with your own, keep the name and origin and drop your `.ydr` into `stream/`.

`build_mlo.py` and `compile.py` need the original studio, which is not ours to publish, so git ignores it. From its `stream` folder copy:

- to `art/attached/`: `hi@sc1_13_3.ybn`, `sc1_13_0.ybn`, `lr_sc1_occl_03.ymap`, `sc1_13_sc1_13c.ydr`, `sc1_13_stripsgn.ydr`
- to `art/attached/studio/`: `nailstu.ydr`, `nailstu_detail.ydr`, `nailstu_door.ydr`, `nailstu_mlo.ymap`, `nailstu_ytyp.ytyp`, `v_nailstu.ybn`

## Exporting from Sollumz instead

`compile.py` does all of this for you. If you edit a prop by hand in Blender with Sollumz:

1. **Scale and origin.** Apply rotation and scale (1.0). Keep the origin: the grip for tools, floor level for furniture.
2. **Mesh.** Model in quads, then triangulate on export. Shade smooth with sharp edges marked.
3. **Shaders.** `normal_spec.sps` for solids, `normal_spec_alpha.sps` for glass, `emissive.sps` or `emissivestrong.sps` for screens and lights, `normal_spec_tnt.sps` for tinted parts. The exact set per prop is in `PROPS.md`.
4. **Textures.** Diffuse, normal and specular as DXT1, anything with alpha as DXT5. Sizes are powers of two with full mipmaps, 1024 or 2048. Ambient occlusion goes in the red and green vertex colours, and blue marks tinted parts. Keep each `.ytd` under 16 MB.
5. **LODs.** High, medium at about 45% and low at about 15% of the triangles, with the distances in `PROPS.md`.
6. **Collision.** Box bounds only. Furniture uses the map and prop flags; hand props are never solid while held.
7. **Archetype.** Copy an `<Item>` in `nz_salon_props.ytyp.xml` and set the name, bounds, `lodDist` and `textureDictionary`. The template:

```xml
<Item type="CBaseArchetypeDef">
  <lodDist value="30"/>            <!-- PROPS.md -->
  <flags value="32"/>              <!-- 32 static prop; 131104 also for furniture -->
  <specialAttribute value="0"/>
  <bbMin x="0" y="0" z="0"/>       <!-- real bounds of the high mesh -->
  <bbMax x="0" y="0" z="0"/>
  <bsCentre x="0" y="0" z="0"/>
  <bsRadius value="0"/>
  <hdTextureDist value="15"/>
  <name>nz_salon_example</name>
  <textureDictionary>nz_salon_props</textureDictionary>
  <clipDictionary/>
  <drawableDictionary/>
  <physicsDictionary>nz_salon_example</physicsDictionary>   <!-- empty when it has no collision -->
  <assetType>ASSET_TYPE_DRAWABLE</assetType>
  <assetName>nz_salon_example</assetName>
  <extensions/>
</Item>
```

8. **In the hand.** Bone and offset per tool are in `Config.Attach` (`custom` for these models, `native` for the fallbacks). Tune them in game with `/salonattach <prop>`.
