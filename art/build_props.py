"""Builds every nz_salon_* prop: high/med/low meshes, collision, vertex AO,
tileable PBR textures (DDS with mipmaps) and the .ytyp.xml with real bounds.

    blender -b -P build_props.py            (Blender 4.2 or newer)
    blender -b -P render_previews.py -- furniture   (or tools, fixtures)

Units are metres, Z up, front faces +Y, transforms applied. Hand-held props have
their origin at the grip, furniture on the floor, bottles at the base.
compile.py turns the result into .ydr/.ytd/.ytyp.
"""
import json, math, pathlib, random, sys
sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
from kit import *

# --- props -------------------------------------------------------------------------
PROPS = {}
def prop(name, lod=30, col='box', flags='object'):
    return lambda fn: PROPS.setdefault(name, dict(fn=fn, lod=lod, col=col, flags=flags)) and fn

@prop('sign', 40)
def _():
    box('plastic_dark', (.42, .014, .24), bevel=.005); box('accent', (.40, .018, .004), (0, 0, .108)); box('accent', (.40, .018, .004), (0, 0, -.108))
    for s in (-1, 1): tube('metal', [(s * .17, 0, .115), (s * .085, 0, .165), (0, 0, .215)], .0022, 6)
    cyl('metal', .012, .012, (0, -.006, .215), (-90, 0, 0), 12)
    box('plastic_white', (.30, .0165, .075), (0, 0, -.015), bevel=.003)
@prop('basin', 45, 'multi', 'furniture')
def _():
    cushion('leather', (.54, 1.05, .13), (0, .35, .47)); cushion('leather', (.54, .13, .5), (0, -.10, .70), (24, 0, 0)); box('plastic_dark', (.42, .9, .38), (0, .3, .2), bevel=.02)
    box('plastic_dark', (.34, .34, .74), (0, -.52, .37), bevel=.02)
    lathe('ceramic', [(0, .74), (.16, .745), (.30, .80), (.345, .90), (.35, .95), (.335, .965), (.315, .95), (.30, .89), (.24, .82), (.08, .785), (.03, .775), (0, .775)], (0, -.50, 0), n=36)
    cyl('metal', .028, .008, (0, -.50, .777)); tube('metal', [(-.14, -.80, .95), (-.14, -.80, 1.07), (-.12, -.74, 1.10), (-.10, -.66, 1.085)], .013, 12); cyl('metal', .02, .05, (.10, -.80, .95)); box('metal', (.012, .07, .012), (.10, -.775, 1.005), bevel=.004)
@prop('shelf', 40)
def _():
    box('plastic_dark', (1.10, .02, .78), (0, .012, .10), bevel=.006); box('accent', (1.06, .024, .005), (0, .013, .465), bevel=.001)
    for z in (-.05, .27): box('stone', (1.06, .16, .022), (0, .09, z - .011), bevel=.004); box('metal', (1.06, .008, .02), (0, .165, z + .008), bevel=.002); box('gold_glow', (1.00, .010, .005), (0, .03, z - .026), bevel=0)
@prop('vac_dock', 35)
def _():
    box('plastic_dark', (.14, .03, .46), (0, .015, .85), bevel=.012); box('plastic_dark', (.10, .07, .05), (0, .06, .72), bevel=.012); box('gold_glow', (.05, .004, .005), (0, .032, 1.04), bevel=0); box('metal', (.05, .05, .012), (0, .06, .75), bevel=.003); tube('rubber', [(0, .02, .62), (.02, .02, .35), (-.01, .02, .10), (0, .015, .02)], .005, 8)
@prop('kiosk', 60, 'multi', 'furniture')
def _():
    box('plastic_white', (.66, .52, .90), (0, 0, .45), bevel=.03, seg=3); box('plastic_dark', (.60, .47, .06), (0, 0, .03), bevel=.01); box('accent', (.665, .525, .012), (0, 0, .86), bevel=.002)
    box('plastic_dark', (.52, .03, .20), (0, .262, .985), bevel=.006)
    for s in (-1, 1): box('plastic_white', (.05, .50, .24), (s * .305, 0, 1.0), bevel=.015)
    box('plastic_white', (.66, .52, .03), (0, 0, 1.125), bevel=.012); box('plastic_white', (.66, .10, .24), (0, -.21, 1.0), bevel=.012); box('leather', (.54, .36, .02), (0, .04, .912), bevel=.006); box('gold_glow', (.50, .012, .008), (0, .20, 1.103), bevel=0)
    for s in (-1, 1): cushion('leather', (.15, .11, .03), (s * .13, .10, .93))
    box('plastic_white', (.62, .05, .46), (0, -.13, 1.40), (12, 0, 0), .02, 3); box('screen', (.56, .004, .38), (0, -.105, 1.405), (12, 0, 0), 0)
@prop('file_kit', 20)
def _():   # zip case standing open enough to see two files and a buffer
    box('accent', (.085, .030, .12), (0, 0, .060), bevel=.006); box('plastic_white', (.055, .002, .040), (0, .0155, .058), bevel=.001); tube('gold', [(-.040, .0, .1205), (.040, .0, .1205)], .0016, 6)
    for x, m in ((-.022, 'emery'), (-.004, 'emery'), (.018, 'plastic_white')): box(m, (.013, .003, .045), (x, .004, .138), bevel=.001)
@prop('vac_ext', 30)
def _():
    tube('metal', [(0, .30, .055), (0, .34, .02), (0, .52, -.62)], .0165, 16); lathe('accent', [(.018, 0), (.021, .004), (.021, .035), (.018, .04)], (0, .335, .03), (15, 0, 0), 18); tube('plastic_dark', [(0, .515, -.60), (0, .545, -.70), (0, .56, -.735)], [.020, .024, .022], 14)
    box('plastic_dark', (.27, .10, .045), (0, .58, -.755), bevel=.016, seg=3); lathe('tint', [(0, -.12), (.017, -.12), (.017, .12), (0, .12)], (0, .612, -.757), (0, 90, 0), 16); box('gold_glow', (.16, .004, .006), (0, .632, -.745), bevel=0)
# Styling, treatment, retail and photo pieces
@prop('blow_dryer', 20)
def _():
    lathe('plastic_dark', [(0, -.075), (.030, -.075), (.037, -.06), (.038, .0), (.034, .05), (.026, .075), (.024, .10), (.020, .10), (0, .09)], (0, .03, .085), (-90, 0, 0), 24); lathe('accent', [(.0385, -.03), (.0395, -.027), (.0395, -.02), (.0385, -.017)], (0, .03, .085), (-90, 0, 0), 24)
    tube('plastic_dark', [(0, .0, .06), (0, -.004, .0), (0, -.012, -.075)], [.019, .0165, .0155], 14, .8); box('metal', (.007, .006, .03), (0, .013, .01), bevel=.002); tube('rubber', [(0, -.012, -.073), (0, -.02, -.12), (.03, -.05, -.17), (.08, -.07, -.18)], .0035, 8)
    for i in range(6): lathe('metal', [(.005 + i * .0045, 0), (.0062 + i * .0045, .001), (.005 + i * .0045, .002)], (0, -.046, .085), (90, 0, 0), 18)
@prop('round_brush', 15)
def _():
    lathe('plastic_dark', [(0, -.10), (.009, -.098), (.011, -.05), (.008, .01), (.010, .03), (0, .032)], n=16); lathe('metal', [(0, .03), (.017, .031), (.017, .125), (0, .127)], n=20)
    for r in range(8):
        for i in range(14): a = 2 * pi * (i + r % 2 * .5) / 14; tube('rubber', [(.016 * math.cos(a), .016 * math.sin(a), .038 + r * .0115), (.028 * math.cos(a), .028 * math.sin(a), .038 + r * .0115)], .0007, 3)
@prop('flat_iron', 15)
def _():
    for s in (-1, 1): box('plastic_dark', (.024, .012, .20), (0, s * .011, -.02), (s * -2, 0, 0), .005, 3); box('metal', (.026, .003, .085), (0, s * .0065, .085), (s * -2, 0, 0), .001); box('accent', (.0245, .0126, .006), (0, s * .0105, .034), (s * -2, 0, 0), .001)
    cyl('metal', .006, .03, (-.015, 0, -.115), (0, 90, 0), 12); tube('rubber', [(0, 0, -.12), (0, .01, -.16), (.03, .03, -.20)], .003, 8)
@prop('curl_wand', 15)
def _():
    lathe('plastic_dark', [(0, -.09), (.012, -.088), (.014, -.04), (.013, .02), (.010, .03), (0, .03)], n=18); lathe('metal', [(0, .03), (.0125, .031), (.012, .06), (.008, .155), (.004, .162), (0, .163)], n=20); lathe('accent', [(.0142, -.004), (.0150, -.002), (.0150, .004), (.0142, .006)], n=18); tube('rubber', [(0, 0, -.088), (0, .01, -.13), (.02, .03, -.17)], .003, 8)
@prop('scale', 15)
def _(): box('plastic_dark', (.13, .17, .018), (0, 0, .009), bevel=.005); box('metal', (.115, .115, .003), (0, .02, .0195), bevel=.001); box('screen', (.05, .02, .001), (0, -.062, .0185), bevel=0); box('gold_glow', (.012, .006, .001), (.045, -.062, .0185), bevel=0)
@prop('cuticle_oil', 15)
def _(): lathe('glass', [(0, -.03), (.010, -.03), (.0115, -.027), (.0115, .004), (.006, .012)], n=18); lathe('gold', [(0, -.029), (.0100, -.028), (.0100, -.004), (0, -.0038)], n=18); lathe('plastic_white', [(.0065, .010), (.0068, .022), (.005, .024), (.0052, .040), (.003, .046), (0, .047)], n=14); lathe('glass', [(.0014, .012), (.0014, -.022)], n=8)
@prop('foil', 15, None)
def _(): box('metal', (.055, .0014, .16), (0, 0, -.08), bevel=.0004, seg=1); box('metal', (.057, .0030, .012), (0, .001, -.006), bevel=.0008, seg=1)
@prop('ring_light', 45, 'multi', 'furniture')
def _():
    ring = [(.22 * math.cos(2 * pi * i / 40), 0, 1.50 + .22 * math.sin(2 * pi * i / 40)) for i in range(41)]; tube('plastic_dark', ring, .021, 10, .8); tube('ring_glow', [(x, y + .012, z) for x, y, z in ring], .014, 8, .7)
    box('plastic_dark', (.07, .09, .055), (0, .0, 1.50), bevel=.01); lathe('plastic_dark', [(0, 0), (.022, 0), (.024, .003), (.024, .045), (.019, .048), (.017, .02), (0, .02)], (0, .045, 1.50), (-90, 0, 0), 22); lathe('mirror', [(0, .021), (.0165, .021)], (0, .045, 1.50), (-90, 0, 0), 20); tube('metal', [(0, 0, 1.28), (0, 0, 1.47)], .008, 10); tube('metal', [(0, 0, .30), (0, 0, 1.28)], [.013, .010], 12)
    for i in range(3): a = 2 * pi * i / 3 + pi / 2; tube('plastic_dark', [(0, 0, .62), (.34 * math.cos(a), .34 * math.sin(a), .015)], .009, 8); tube('metal', [(0, 0, .32), (.17 * math.cos(a), .17 * math.sin(a), .32)], .005, 6)
@prop('steamer', 20)
def _():
    lathe('plastic_white', [(0, -.09), (.017, -.088), (.020, -.03), (.017, .02), (.022, .06), (.030, .085), (.024, .10), (0, .10)], n=22); lathe('metal', [(0, .10), (.017, .10), (.012, .112), (0, .112)], n=18); lathe('gold_glow', [(.0302, .083), (.0310, .085), (.0302, .087)], n=22); box('accent', (.012, .005, .02), (0, .0185, .005), bevel=.002); tube('rubber', [(0, 0, -.088), (0, -.01, -.14), (.03, -.06, -.18)], .005, 8)
@prop('mask_brush', 15)
def _(): tube('wood', [(0, 0, -.09), (0, 0, -.02), (0, 0, .03)], [.004, .0062, .0052], 12); lathe('metal', [(.0055, .028), (.0065, .032), (.0065, .046), (.0060, .048)], n=14); tube('tint', [(0, 0, .046), (0, 0, .060), (0, 0, .076), (0, 0, .083)], [.0062, .0105, .0085, .002], 14, .45)
@prop('retail', 20)
def _(): lathe('tint', [(0, 0), (.026, 0), (.028, .003), (.028, .105), (.024, .114), (.011, .118), (0, .118)], n=22); lathe('gold', [(0, .118), (.012, .118), (.012, .140), (.010, .142), (0, .142)], n=16); box('plastic_white', (.032, .003, .050), (0, .0272, .055), bevel=.001); box('tint', (.022, .0034, .004), (0, .0276, .066), bevel=0); box('plastic_dark', (.016, .0034, .0025), (0, .0276, .052), bevel=0)
@prop('door', 60, 'door', 'door')
def _():
    w, h, x0 = 1.09, 2.50, .03
    for a, b in ((x0, x0 + .075), (w - .045, w + .03)): box('charcoal', (b - a, .046, h), ((a + b) / 2, 0, 0), bevel=.005)
    box('charcoal', (w - .06, .044, .10), (w / 2 + .03, 0, h / 2 - .05), bevel=.005); box('charcoal', (w - .06, .044, .22), (w / 2 + .03, 0, -h / 2 + .11), bevel=.005); box('pane', (w - .13, .010, h - .30), (w / 2 + .03, 0, .06), bevel=0)
    for s in (-1, 1): tube('gold', [(w - .02, s * .024, -.38), (w - .02, s * .068, -.38), (w - .02, s * .068, .42), (w - .02, s * .024, .42)], .011, 12)

import props_hd   # bottles, tools, hair and the crate
props_hd.register(prop, PROPS)
import nails          # the finished nails people wear
nails.register(prop, PROPS)

info = []; x = y = row = 0.0
order = sorted(PROPS, key=lambda n: (PROPS[n]['flags'] != 'furniture', n))
for n in order:
    r = build(n, PROPS[n], (0, 0, 0)); r['dict'] = PROPS[n].get('dict', 'nz_salon_props'); w = r['hi'][0] - r['lo'][0]; furn = r['furn']; info.append(r)

def vec(t, v): return f'<{t} x="{v[0]:.5f}" y="{v[1]:.5f}" z="{v[2]:.5f}"/>'
items = ''
for r in info:
    # 32 = static, plus 131072 on furniture so the engine keeps its bounds for navigation
    items += f'''    <Item type="CBaseArchetypeDef">
      <lodDist value="{r['lod']}"/>
      <flags value="{604110848 if r['name'].endswith('_door') else 131072 + 32 if r['furn'] else 32}"/>
      <specialAttribute value="{7 if r['name'].endswith('_door') else 0}"/>
      {vec('bbMin', r['lo'])}
      {vec('bbMax', r['hi'])}
      {vec('bsCentre', r['ctr'])}
      <bsRadius value="{r['r']:.5f}"/>
      <hdTextureDist value="{min(15, r['lod'] / 2):.1f}"/>
      <name>{r['name']}</name>
      <textureDictionary>{r['dict']}</textureDictionary>
      <clipDictionary/>
      <drawableDictionary/>
      <physicsDictionary>{r['name'] if r['col'] else ''}</physicsDictionary>
      <assetType>ASSET_TYPE_DRAWABLE</assetType>
      <assetName>{r['name']}</assetName>
      <extensions/>
    </Item>
'''
(HERE / 'nz_salon_props.ytyp.xml').write_text(f'''<?xml version="1.0" encoding="UTF-8"?>
<CMapTypes>
  <extensions/>
  <archetypes>
{items}  </archetypes>
  <name>nz_salon_props</name>
  <dependencies/>
  <compositeEntityTypes itemType="CCompositeEntityType"/>
</CMapTypes>
''')

lines = ['| Prop | Tris high / med / low | LOD distance | Collision boxes | Shaders |', '|---|---|---|---|---|']
for r in info:
    if r['dict'] == 'nz_salon_tex_n' and r['name'] not in ('nz_salon_set_m21', 'nz_salon_art_m1_french'): continue      # 45 nail shapes and 180 pieces of nail art: one of each will do
    lines.append(f"| `{r['name']}` | {' / '.join(str(r['tris'][k]) for k in ('high', 'med', 'low') if k in r['tris'])} | {r['lod']} m | {r['col'] or 'none'} | {', '.join(sorted({m[:-4] for m in r['mats']}))} |")
(HERE / 'PROPS.md').write_text('# Props\n\nWritten by `build_props.py`.\n\n' + '\n'.join(lines) + '\n')

def lay_out(names, width, gap, z=0):
    x = y = 0; tall = 0
    for r in [i for i in info if i['name'] in names]:
        w, d = r['hi'][0] - r['lo'][0], r['hi'][1] - r['lo'][1]
        if x + w > width: x = 0; y += tall + gap; tall = 0
        bpy.data.objects[r['name']].location = (x - r['lo'][0], y - r['lo'][1], z - r['lo'][2]); x += w + gap; tall = max(tall, d)
    return y + tall
big, small = [r['name'] for r in info if r['furn']], [r['name'] for r in info if not r['furn']]
lay_out(big, 6, .5); lay_out(small, 6, .12, 5)
bpy.ops.wm.save_as_mainfile(filepath=str(HERE / 'nz_salon_props.blend'), compress=True)
print('built', len(info), 'props;', sum(r['tris']['high'] for r in info), 'tris')
