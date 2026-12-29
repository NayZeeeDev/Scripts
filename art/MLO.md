# MLO redesign notes

The attached nail studio, reworked in place. World position, shopfront and floor level are unchanged.

## Kept from the original

- Walls, floor, ceiling and shopfront, in their exact positions, except two openings cut in the back wall
- Slat screens, slatted ceiling feature, both counters with their cabinets and shelves, manicure desks, side tables, ceiling lamps, vents, skirting and towels
- The room `v_nailstu`, now `salon_floor`, and its three shopfront portals, corner for corner
- All collision, with the same two openings cut
- The author's couches, till, flowers, candles, plant, hair products and coffee set, where they stood

## Changed

- **Materials:** plaster walls and ceiling, oak and terrazzo floors with brass strips, walnut joinery, marble worktops, dark metal frames. The main surfaces are 1024 or 2048 diffuse with 1024 normal and specular maps; small trims and glowing strips are 512. The specular map's green channel is gloss, the inverse of roughness, which is how the game's shaders read it.
- **Light:** warm cove light around the front ceiling and along the raised ceiling, light under the upper cabinets, thin accent lines on screens and counters
- **Shading:** ambient occlusion baked into vertex colours
- **Removed:** the pink band, wall lettering, framed prints and the fixed chairs, which could not be sat on by clients

## Zones

| Zone | Where |
|---|---|
| Reception and take-home shelf | The original front counter, left of the door |
| Lounge | The author's two couches, right of the door |
| Styling | The original right-hand counter, with backlit mirrors and a tiled splashback |
| Manicure and polish wall | The original two desks, left wall |
| Nail machine | Behind the left slat screen |
| Reveal booth | Behind the right slat screen |
| Colour bar | Back wall |
| Wash area, treatment suite, stock room | Three rooms added behind the back wall, inside the same building |
| Delivery drop point | Kerb outside the shopfront |

## Checked by

`tests/mlo.py` walks every client route and staff position. `tests/mlo_mesh.py` looks for flickering faces and gaps in the walls. `compile.py` loads every file back and compares it with the source.

Preview images show the game's props as grey blocks: their models are inside the game and not in these files.
