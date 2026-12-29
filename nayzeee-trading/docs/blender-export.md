# Laptop prop

The script ships with its own laptop in `stream/`. It is four models that share one texture file:

| Model | Part |
|---|---|
| `prop_trading_laptop_01` / `_off` | Base with the keyboard lit / unlit |
| `prop_trading_laptop_01_lid` / `_lid_off` | Lid with the screen on / off. Its origin is on the hinge, and it is modelled open |


| | |
|---|---|
| Size | 356 × 248 mm, lid open at 110° |
| Detail | About 21,000 triangles up close, 5,000 from 5 m, 600 from 16 m |
| Textures | 2048 colour, 1024 normal and specular, 2048 × 1024 key legends, 1024 × 640 `screen_display` |
| Collision | One box for the base, one for the lid |

If the model is missing, the script falls back to `prop_laptop_01a`.

## Replacing it with your own model

**Scene**
- [ ] 1 unit = 1 metre, scale applied, rotation applied.
- [ ] Origin at the centre of the base, on the bottom face (z = 0 rests on the desk).
- [ ] Keyboard edge faces **-Y** (toward the player), hinge faces **+Y**.
- [ ] Suggested size: 0.36 m wide, 0.25 m deep, lid open about 110°.

**Mesh and materials**
- [ ] Matte gunmetal chassis, bevelled lid, hinge seam, keyboard deck, trackpad, vent slots.
- [ ] Keyboard backlight on an emissive material.
- [ ] The screen is one flat quad with its own material and a texture named **`screen_display`** (placeholder 1024 × 640, no mipmaps).
- [ ] That quad's UVs fill 0..1 exactly: top-left corner at (0, 0), bottom-right at (1, 1), no rotation or mirroring.

**LODs and collision**
- [ ] High about 6–8k triangles, medium 2k, low 400. LOD distances 15 / 40 / 80 m.
- [ ] Collision: one box for the base and one for the lid, material `PLASTIC` or `METAL_SOLID_SMALL`.

**Export (Sollumz)**
- [ ] `prop_trading_laptop_01.ydr`, with embedded collision and textures, or a separate `prop_trading_laptop_01.ytd`.
- [ ] `prop_trading_laptop_01.ytyp` with one archetype: asset type drawable, flag 32 (static), LOD distance 80.
- [ ] Replace the files in `stream/`.
- [ ] For a moving lid, export the lid separately with its origin on the hinge axis and fill in `lid` and `off` in `Config.LaptopModels`. Without `lid`, the laptop only turns on and off.

**Tell the script where the screen is** — `Config.LaptopModels.prop_trading_laptop_01`

| Field | How to read it in Blender |
|---|---|
| `screenCenterOffset` | Position of the screen quad's centre, relative to the origin |
| `screenNormal` | The quad's face normal (it points at the player) |
| `screenWidth`, `screenHeight` | The quad's size in metres |
| `hingeAngle` | Lid angle in degrees, for reference |

The camera distance, camera angle, terminal frame and live preview all come from these numbers.
