# Compiling the props

The resource runs without any of this: every prop falls back to a native model or is drawn in code. Compile these to replace the fallbacks. No Lua changes are needed, because `Config.Props` picks a custom model up as soon as it exists.

`nz_salon_props.blend` holds 36 props. Each is an empty named after the prop, with children `_high`, `_med`, `_low` and `_col0..2` (hidden). Transforms are applied, scale is 1.0, and the front faces +Y.

| Kind | Origin | Used by |
|---|---|---|
| Hand-held tools | The grip point | `Config.Attach`, `custom` column |
| Furniture | On the floor, centre | `Config.Layout` stations |
| Bottles | Centre of the base | Shelf slots and hands |
| `nz_salon_sign` | Centre of the panel, on the vertical hinge line | Flip rotation about Z |
| `nz_salon_shelf` | Centre back | Boards at -0.05 m and +0.27 m |

## 1. Textures

`textures/` has finished DDS files with full mip chains. Build one dictionary, `nz_salon_props.ytd`, from all of them (OpenIV or CodeWalker). Every archetype points at it, so nothing is embedded twice.

| Suffix | Contents | Format | Size |
|---|---|---|---|
| none | Diffuse | DXT1 (`nz_glass` is DXT5 for alpha) | 1024 for wood, leather, stone, cardboard and screen, 512 for the rest |
| `_n` | Normal | DXT1 | Same |
| `_s` | Specular: red intensity, green gloss | DXT1 | Same |
| `nz_pal_*` | Tint palettes, one row per variant | A8R8G8B8, no mips | 256 x 16 |

Keep the palettes uncompressed. DXT compression blends neighbouring rows and shifts the colours.

## 2. Shaders

Each material has a `shader` custom property with the name to choose in Sollumz.

| Material | Shader | Notes |
|---|---|---|
| `nz_plastic_*`, `nz_accent`, `nz_metal`, `nz_wood`, `nz_leather`, `nz_stone`, `nz_ceramic`, `nz_rubber`, `nz_cardboard`, `nz_emery` | `normal_spec.sps` | Diffuse, `_n`, `_s` |
| `nz_tint`, `nz_hair` | `normal_spec_tnt.sps` | Set `TintPaletteSampler` as below |
| `nz_glass` | `normal_spec_alpha.sps` | Bottles and the vacuum bin |
| `nz_screen` | `emissive.sps` | Kiosk display |
| `nz_uv_glow`, `nz_teal_glow` | `emissivestrong.sps` | Lamp strips, kiosk print bar |

Tint palettes: `nz_pal_dye` on `nz_salon_dye_0..5` (13 rows, order of `Config.Dyes`), `nz_pal_polish` on `nz_salon_polish` (12 rows, order of `Config.Polishes`), `nz_pal_hair` on `nz_salon_hair_*` (6 rows, order of `Config.Hair.natural`). Use `nz_pal_polish` on the remaining tinted props. The script selects a row with `SetObjectTextureVariation`.

The vertex colour layer `Color 1` holds ambient occlusion in red and green, and the tint mask in blue (0 untinted, 1 tinted). After you change a colour in `config.lua`, update `palettes.json` and run the build script again.

## 3. Drawables

Menu names can differ slightly between Sollumz versions.

1. Unhide everything (Alt+H) and convert each material to the Sollumz shader above.
2. For each prop, select `_high` and use **Convert to Drawable**. Put the `_med` and `_low` meshes in its medium and low LOD slots.
3. LOD distances: high is half of the `lod` custom property on the empty, medium is all of it, low is twice that. The archetype `lodDist` is already set to `lod`.
4. Vertex layout needs position, normal, `Color 1`, `UVMap 0` and tangents.

## 4. Collision

1. Convert the `_col` boxes of each prop to **Bound Box** under one **Bound Composite** and embed it in the drawable. The hair piles have none on purpose.
2. Type flags: `MAP_WEAPON`, `MAP_DYNAMIC`, `MAP_ANIMAL`, `MAP_COVER`, `MAP_VEHICLE` for furniture. `OBJECT` only for hand-held props.
3. Include flags: `PED`, `RAGDOLL`, `VEHICLE`, `OBJECT`, `PROJECTILE`, `WEAPON_TEST`, `CAMERA_TEST`.
4. Collision materials: `METAL_SOLID_SMALL`, `WOOD_SOLID_SMALL`, `PLASTIC`, `LEATHER`, `CARDBOARD_BOX`, whichever fits.

## 5. Archetypes

`nz_salon_props.ytyp.xml` is complete. Its bounds, spheres and distances were measured from the meshes. Import it in CodeWalker's RPF Explorer to get `nz_salon_props.ytyp`. If you edit a mesh, run the build script again, because wrong bounds make a prop vanish at some angles.

## 6. Install

Put the `.ydr` files, `nz_salon_props.ytd` and `nz_salon_props.ytyp` in `nz-salon/stream/`. The manifest already registers the archetypes with `data_file 'DLC_ITYP_REQUEST' 'stream/*.ytyp'`. Restart the server, then check:

1. `/salonprops` lists each compiled prop as `custom`.
2. `/salonattach scissors` (and each other tool) lets you adjust the grip and prints the line for `Config.Attach`.

## Truck livery

`truck_livery_template.png` is 2048 x 1024 for one side of the box, with the safe area marked. The native `benson` has no livery slot, so add the texture to a replacement or add-on truck, then set `Config.Stock.truck` and `Config.Stock.livery`.
