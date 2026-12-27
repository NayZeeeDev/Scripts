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
@prop('chair', 45, 'multi', 'furniture')
def _():
    lathe('metal', [(0, 0), (.27, 0), (.28, .008), (.26, .018), (.06, .035), (.035, .05), (.032, .36), (.05, .37), (0, .37)], n=32)
    box('plastic_dark', (.36, .36, .03), (0, 0, .385), bevel=.01); cushion('leather', (.50, .50, .11), (0, .01, .455))
    cushion('leather', (.48, .10, .44), (0, -.25, .72), (-9, 0, 0)); cushion('leather', (.27, .07, .15), (0, -.295, 1.02), (-9, 0, 0))
    for s in (-1, 1): tube('wood', [(s * .27, -.24, .60), (s * .285, -.10, .665), (s * .285, .12, .67), (s * .28, .22, .64), (s * .27, .24, .50), (s * .25, .18, .42)], .021, 12, .7)
    tube('metal', [(-.13, .24, .37), (-.13, .36, .16), (.13, .36, .16), (.13, .24, .37)], .012, 8); box('metal', (.32, .10, .016), (0, .37, .155), (12, 0, 0))
@prop('basin', 45, 'multi', 'furniture')
def _():
    cushion('leather', (.54, 1.05, .13), (0, .35, .47)); cushion('leather', (.54, .13, .5), (0, -.10, .70), (24, 0, 0)); box('plastic_dark', (.42, .9, .38), (0, .3, .2), bevel=.02)
    box('plastic_dark', (.34, .34, .74), (0, -.52, .37), bevel=.02)
    lathe('ceramic', [(0, .74), (.16, .745), (.30, .80), (.345, .90), (.35, .95), (.335, .965), (.315, .95), (.30, .89), (.24, .82), (.08, .785), (.03, .775), (0, .775)], (0, -.50, 0), n=36)
    cyl('metal', .028, .008, (0, -.50, .777)); tube('metal', [(-.14, -.80, .95), (-.14, -.80, 1.07), (-.12, -.74, 1.10), (-.10, -.66, 1.085)], .013, 12); cyl('metal', .02, .05, (.10, -.80, .95)); box('metal', (.012, .07, .012), (.10, -.775, 1.005), bevel=.004)
@prop('nail_desk', 45, 'multi', 'furniture')
def _():
    box('stone', (1.15, .52, .03), (0, 0, .735), bevel=.008); box('wood', (1.09, .46, .09), (0, 0, .675), bevel=.006); box('accent', (1.10, .47, .006), (0, 0, .626), bevel=.001)
    for x in (-.49, .49):
        for y in (-.18, .18): tube('metal', [(x, y, .63), (x * 1.04, y * 1.1, 0)], [.018, .012], 12)
    cushion('leather', (.34, .11, .045), (0, .17, .772)); cyl('plastic_white', .05, .02, (-.46, -.12, .75)); tube('metal', [(-.46, -.12, .765), (-.46, -.12, 1.05), (-.40, -.08, 1.17), (-.26, -.02, 1.19)], .008, 10); box('plastic_white', (.22, .05, .018), (-.18, .01, 1.19), (0, 0, 14)); box('teal_glow', (.20, .035, .004), (-.18, .01, 1.180), (0, 0, 14), 0)
@prop('stool', 40, 'multi', 'furniture')
def _():
    lathe('leather', [(0, .40), (.17, .40), (.19, .42), (.195, .46), (.18, .495), (.10, .51), (0, .512)], n=28); lathe('metal', [(0, .06), (.03, .06), (.028, .40), (0, .40)], n=16); cushion('leather', (.34, .05, .18), (0, -.20, .74)); tube('metal', [(0, -.08, .40), (0, -.24, .43), (0, -.235, .70)], .012, 10)
    for i in range(5):
        a = 2 * pi * i / 5; tube('metal', [(0, 0, .08), (.24 * math.cos(a), .24 * math.sin(a), .055)], [.018, .011], 8); lathe('rubber', [(0, 0), (.018, .003), (.026, .025), (.018, .047), (0, .05)], (.24 * math.cos(a), .24 * math.sin(a), 0), n=12)
@prop('reception', 60, 'multi', 'furniture')
def _():
    box('wood', (1.80, .55, 1.0), (0, 0, .5), bevel=.01); box('stone', (1.92, .66, .04), (0, .02, 1.02), bevel=.01); box('accent', (1.81, .56, .012), (0, 0, .93), bevel=.002); box('plastic_dark', (1.74, .50, .07), (0, 0, .035), bevel=.004)
    for i in range(17): box('wood', (.035, .02, .82), (-.84 + i * .105, .282, .5), bevel=.006)
@prop('shelf', 40)
def _():
    box('plastic_dark', (1.10, .02, .78), (0, .012, .10), bevel=.006); box('accent', (1.06, .024, .005), (0, .013, .465), bevel=.001)
    for z in (-.05, .27): box('stone', (1.06, .16, .022), (0, .09, z - .011), bevel=.004); box('metal', (1.06, .008, .02), (0, .165, z + .008), bevel=.002); box('teal_glow', (1.00, .010, .005), (0, .03, z - .026), bevel=0)
@prop('rack', 50, 'multi', 'furniture')
def _():
    for x in (-.58, .58):
        for y in (-.20, .20): box('metal', (.035, .035, 1.85), (x, y, .925), bevel=.004)
    for k, z in enumerate((.18, .70, 1.22, 1.74)):
        box('wood', (1.14, .42, .03), (0, 0, z), bevel=.004)
        for i in range(3 if k < 3 else 0): box('cardboard', (.30, .30, .22 + .05 * ((i + k) % 3)), (-.36 + i * .36, 0, z + .015 + (.22 + .05 * ((i + k) % 3)) / 2), (0, 0, 4 * ((i * 7 + k) % 3 - 1)), .004)
@prop('bin', 40, 'multi', 'furniture')
def _():
    lathe('plastic_dark', [(0, 0), (.15, 0), (.16, .01), (.19, .58), (.20, .60), (.19, .605), (.178, .58), (.15, .03), (0, .03)], n=28); lathe('metal', [(.192, .56), (.198, .565), (.200, .60), (.194, .605)], n=28); box('metal', (.09, .06, .012), (0, .18, .02), bevel=.004)
@prop('vac_dock', 35)
def _():
    box('plastic_dark', (.14, .03, .46), (0, .015, .85), bevel=.012); box('plastic_dark', (.10, .07, .05), (0, .06, .72), bevel=.012); box('teal_glow', (.05, .004, .005), (0, .032, 1.04), bevel=0); box('metal', (.05, .05, .012), (0, .06, .75), bevel=.003); tube('rubber', [(0, .02, .62), (.02, .02, .35), (-.01, .02, .10), (0, .015, .02)], .005, 8)
@prop('kiosk', 60, 'multi', 'furniture')
def _():
    box('plastic_white', (.66, .52, .90), (0, 0, .45), bevel=.03, seg=3); box('plastic_dark', (.60, .47, .06), (0, 0, .03), bevel=.01); box('accent', (.665, .525, .012), (0, 0, .86), bevel=.002)
    box('plastic_dark', (.52, .03, .20), (0, .262, .985), bevel=.006)
    for s in (-1, 1): box('plastic_white', (.05, .50, .24), (s * .305, 0, 1.0), bevel=.015)
    box('plastic_white', (.66, .52, .03), (0, 0, 1.125), bevel=.012); box('plastic_white', (.66, .10, .24), (0, -.21, 1.0), bevel=.012); box('leather', (.54, .36, .02), (0, .04, .912), bevel=.006); box('teal_glow', (.50, .012, .008), (0, .20, 1.103), bevel=0)
    for s in (-1, 1): cushion('leather', (.15, .11, .03), (s * .13, .10, .93))
    box('plastic_white', (.62, .05, .46), (0, -.13, 1.40), (12, 0, 0), .02, 3); box('screen', (.56, .004, .38), (0, -.105, 1.405), (12, 0, 0), 0)
@prop('lounge', 45, 'multi', 'furniture')
def _():
    cushion('leather', (.74, .66, .20), (0, .02, .36)); cushion('leather', (.72, .18, .46), (0, -.29, .62), (-8, 0, 0))
    for s in (-1, 1): cushion('leather', (.13, .68, .32), (s * .40, .0, .44))
    for x in (-.36, .36):
        for y in (-.28, .28): tube('wood', [(x, y, .27), (x * 1.05, y * 1.05, 0)], [.02, .013], 10)

@prop('efile', 15)
def _():
    lathe('plastic_white', [(0, -.07), (.009, -.068), (.011, -.05), (.0105, .02), (.008, .045), (0, .047)], n=18); lathe('metal', [(.008, .044), (.0072, .062), (.004, .072), (0, .073)], n=16); lathe('emery', [(0, .07), (.003, .071), (.0034, .088), (.0015, .094), (0, .095)], n=12); lathe('accent', [(.0112, -.012), (.0118, -.010), (.0118, .002), (.0112, .004)], n=18)
    tube('rubber', [(0, 0, -.068), (.004, .01, -.11), (.0, .05, -.16), (.02, .12, -.18)], .0028, 8)
@prop('glue', 15)
def _():
    lathe('tint', [(0, -.03), (.012, -.03), (.0135, -.027), (.0135, .012), (.007, .020), (0, .021)], n=18); lathe('accent', [(.0065, .018), (.0065, .03), (.002, .045), (0, .046)], n=14); box('plastic_white', (.02, .0275, .022), (0, 0, -.008), bevel=.006)
@prop('tip_tray', 15)
def _():
    box('plastic_white', (.15, .09, .006), (0, 0, .003), bevel=.003)
    for x in (-.075, 0, .075): box('plastic_white', (.003, .09, .016), (x, 0, .010), bevel=.001)
    for y in (-.045, 0, .045): box('plastic_white', (.15, .003, .016), (0, y, .010), bevel=.001)
    rnd = random.Random(4)
    for i in range(16): box('tint', (.009, .024, .0016), ((-.06 + (i % 2) * .075) + rnd.uniform(0, .045), rnd.uniform(-.026, .026), .008 + i * .0004), (rnd.uniform(-8, 8), rnd.uniform(-8, 8), rnd.uniform(-50, 50)), .0006, 1)
@prop('uv_lamp', 25)
def _():
    box('plastic_white', (.40, .24, .012), (0, 0, .006), bevel=.004); box('plastic_white', (.40, .24, .022), (0, 0, .118), bevel=.01, seg=3)
    for s in (-1, 1): box('plastic_white', (.022, .24, .11), (s * .189, 0, .062), bevel=.008)
    # Open front and back: the client's wrists pass through as it slides over
    for x in (-.11, 0, .11): box('uv_glow', (.07, .17, .003), (x, 0, .1055), bevel=0)
    for s in (-1, 1): box('uv_glow', (.003, .17, .03), (s * .1765, 0, .06), bevel=0)
    box('plastic_dark', (.09, .05, .004), (0, -.03, .130), bevel=.002); box('teal_glow', (.05, .02, .001), (0, -.03, .1325), bevel=0)
@prop('nail_clipper', 15)
def _():
    for s in (-1, 1): tube('metal', [(s * .012, 0, -.055), (s * .014, 0, -.02), (s * .006, 0, .012), (s * .004, 0, .03)], [.0042, .0045, .004, .003], 10, .7); tube('accent', [(s * .0125, 0, -.056), (s * .0145, 0, -.02)], .0055, 10, .8)
    cyl('metal', .0065, .010, (0, -.005, .012), (-90, 0, 0), 14); box('metal', (.020, .003, .012), (0, 0, .034), (0, 0, 0), .001); box('metal', (.003, .020, .010), (0, .010, .034), bevel=.001)
@prop('polish', 20)
def _():
    lathe('tint', [(0, 0), (.0135, 0), (.0155, .002), (.016, .030), (.0125, .037), (.0065, .040), (.0065, .044), (0, .044)], n=20); lathe('glass', [(.0170, 0), (.0176, .003), (.0176, .032), (.0135, .0395), (.0075, .042)], n=20); lathe('plastic_dark', [(0, .042), (.0085, .042), (.0085, .044), (.007, .082), (.006, .084), (0, .084)], n=18)
@prop('polish_brush', 15)
def _():
    lathe('plastic_dark', [(0, -.012), (.0075, -.012), (.0085, .0), (.0065, .036), (0, .038)], rot=(180, 0, 0), n=16); cyl('plastic_white', .0016, .030, (0, 0, .010), n=8); lathe('tint', [(.0018, .038), (.0030, .044), (.0032, .050), (.0014, .057), (0, .058)], n=12)
@prop('nail_file', 15)
def _():
    o = [(.010 * math.cos(a), -.08 + .010 * math.sin(a)) for a in np.linspace(-pi, 0, 9)] + [(.010 * math.cos(a), .08 + .010 * math.sin(a)) for a in np.linspace(0, pi, 9)]
    sheet('emery', o, .0012, (0, .0004, 0), (90, 0, 0)); sheet('accent', [(x * .99, y * .995) for x, y in o], .0016, (0, .0020, 0), (90, 0, 0)); sheet('emery', o, .0012, (0, .0032, 0), (90, 0, 0))
@prop('sprayer', 20)
def _():
    lathe('metal', [(0, -.10), (.011, -.10), (.013, -.08), (.012, .02), (.015, .05), (.028, .075), (.031, .085), (.029, .092), (0, .092)], n=24); lathe('plastic_dark', [(0, .0925), (.026, .0925), (.026, .094), (0, .094)], n=24); box('accent', (.012, .008, .02), (0, .014, 0), bevel=.003)
    for i in range(12): a = 2 * pi * i / 12; cyl('plastic_white', .0015, .002, (.018 * math.cos(a), .018 * math.sin(a), .0935), n=6)
    tube('metal', [(0, 0, -.098), (0, -.01, -.15), (0, -.05, -.22), (.02, -.12, -.27), (.05, -.20, -.27)], .0065, 10)
def dye(level):
    def f():
        lathe('glass', [(0, 0), (.029, 0), (.032, .003), (.032, .115), (.026, .130), (.013, .137), (.013, .142)], n=24)
        if level: h = .006 + .021 * level; lathe('tint', [(0, .003), (.0275, .003), (.0295, .006), (.0295, h), (0, h + .0005)], n=24)
        box('plastic_white', (.040, .003, .050), (0, .0312, .055), bevel=.001); box('tint', (.034, .0034, .012), (0, .0317, .070), bevel=.0008)
        lathe('plastic_dark', [(0, .138), (.015, .138), (.015, .154), (.008, .160), (.0035, .182), (.002, .184), (0, .184)], n=18)
    return f
for lv in range(6): prop(f'dye_{lv}', 25)(dye(lv))
@prop('bowl', 20)
def _():
    lathe('accent', [(0, -.012), (.035, -.012), (.045, -.006), (.065, .035), (.068, .040), (.066, .042), (.062, .037), (.044, .0), (0, -.006)], n=28); lathe('tint', [(.0, .016), (.0535, .016)], n=28); box('accent', (.03, .025, .006), (0, -.075, .038), bevel=.002)
@prop('whisk', 15)
def _():
    cyl('plastic_dark', .0085, .11, (0, 0, -.055), n=16, bev=.003); lathe('metal', [(.0085, .054), (.006, .062), (0, .064)], n=14)
    for i in range(4):
        c, s = math.cos(pi * i / 4), math.sin(pi * i / 4); prof = [(.003, .06), (.013, .085), (.021, .115), (.018, .138), (.008, .150), (0, .152)]
        tube('metal', [(r * c, r * s, z) for r, z in prof] + [(-r * c, -r * s, z) for r, z in prof[-2::-1]], .0011, 6)
@prop('tint_brush', 15)
def _():
    tube('plastic_dark', [(0, 0, -.10), (0, 0, -.02), (0, 0, .04)], [.004, .0065, .008], 12, .6); box('plastic_dark', (.05, .010, .022), (0, 0, .050), bevel=.003); box('rubber', (.044, .007, .034), (0, 0, .077), bevel=.002); box('tint', (.045, .0075, .012), (0, 0, .090), bevel=.002)
@prop('scissors', 20)
def _():
    for s in (-1, 1):
        sheet('metal', [(-.0045, -.005), (.0045, -.005), (.0040, .045), (.0008, .088), (-.0012, .088), (-.0045, .045)], .0018, (0, s * .0011 + .0009, .03), (90, s * 7, 0)); tube('metal', [(0, s * .001, .028), (-s * .006, s * .001, .0), (-s * .014, s * .001, -.028)], [.0042, .0036, .0034], 10, .7)
        ring = arc((-s * .020, s * .001, -.048), .013, 0, 360, 19, 'xz'); tube('accent', ring, .0032, 8)
    cyl('accent', .0045, .008, (0, -.004, .030), (-90, 0, 0), 14); tube('metal', [(-.030, -.001, -.056), (-.038, -.001, -.066), (-.040, -.001, -.076)], [.0028, .002, .0012], 8)
def clump(seed, r, n):
    def f():
        rnd = random.Random(seed)
        for _ in range(n):
            a, d, h, q = rnd.uniform(0, 2 * pi), r * math.sqrt(rnd.random()), rnd.uniform(0, 2 * pi), rnd.uniform(-2.6, 2.6); x, y, z = d * math.cos(a), d * math.sin(a), rnd.uniform(.002, .016) * (1.4 - d / r); L = rnd.uniform(.05, .10); P = []
            for k in range(6): P.append((x, y, max(.0015, z + .004 * math.sin(k * 1.3 + h)))); x += L / 5 * math.cos(h); y += L / 5 * math.sin(h); h += q / 5
            tube('hair', P, [.0014, .0032, .0040, .0038, .0026, .0008], 5, .35)
    return f
prop('hair_floor', 20, None)(clump(3, .11, 60)); prop('hair_seat', 20, None)(clump(8, .08, 40))
@prop('vac_body', 30)
def _():
    lathe('plastic_dark', [(0, -.10), (.040, -.10), (.045, -.09), (.045, .02), (.040, .03), (0, .03)], (0, .115, .055), (-90, 0, 0), 26); lathe('glass', [(.0, 0), (.034, 0), (.036, .004), (.036, .10), (0, .10)], (0, .135, .055), (-90, 0, 0), 24); lathe('metal', [(0, .0), (.013, .0), (.016, .075), (0, .08)], (0, .15, .055), (-90, 0, 0), 18); lathe('accent', [(.0455, -.055), (.0468, -.05), (.0468, -.040), (.0455, -.035)], (0, .115, .055), (-90, 0, 0), 26)
    tube('plastic_dark', [(0, .03, .05), (0, .0, .045), (0, -.012, .0), (0, -.002, -.055), (0, .03, -.075)], [.017, .016, .0145, .015, .018], 14, .85); box('plastic_dark', (.055, .11, .038), (0, .035, -.09), bevel=.01, seg=3); box('accent', (.008, .012, .024), (0, .010, .012), bevel=.003); tube('plastic_dark', [(0, .26, .055), (0, .30, .055)], [.018, .022], 16)
@prop('vac_ext', 30)
def _():
    tube('metal', [(0, .30, .055), (0, .34, .02), (0, .52, -.62)], .0165, 16); lathe('accent', [(.018, 0), (.021, .004), (.021, .035), (.018, .04)], (0, .335, .03), (15, 0, 0), 18); tube('plastic_dark', [(0, .515, -.60), (0, .545, -.70), (0, .56, -.735)], [.020, .024, .022], 14)
    box('plastic_dark', (.27, .10, .045), (0, .58, -.755), bevel=.016, seg=3); lathe('tint', [(0, -.12), (.017, -.12), (.017, .12), (0, .12)], (0, .612, -.757), (0, 90, 0), 16); box('teal_glow', (.16, .004, .006), (0, .632, -.745), bevel=0)
@prop('box', 40)
def _():
    box('cardboard', (.46, .34, .30), (0, 0, 0), bevel=.004); box('plastic_white', (.055, .343, .303), (0, 0, 0), bevel=.001); box('accent', (.18, .002, .10), (.12, .171, .02), bevel=0); box('plastic_white', (.12, .002, .07), (-.13, .171, -.04), bevel=0)

info = []; x = y = row = 0.0
order = sorted(PROPS, key=lambda n: (PROPS[n]['flags'] != 'furniture', n))
for n in order:
    r = build(n, PROPS[n], (0, 0, 0)); w = r['hi'][0] - r['lo'][0]; furn = r['furn']; info.append(r)

def vec(t, v): return f'<{t} x="{v[0]:.5f}" y="{v[1]:.5f}" z="{v[2]:.5f}"/>'
items = ''
for r in info:
    # 32 = static, plus 131072 on furniture so the engine keeps its bounds for navigation
    items += f'''    <Item type="CBaseArchetypeDef">
      <lodDist value="{r['lod']}"/>
      <flags value="{131072 + 32 if r['furn'] else 32}"/>
      <specialAttribute value="0"/>
      {vec('bbMin', r['lo'])}
      {vec('bbMax', r['hi'])}
      {vec('bsCentre', r['ctr'])}
      <bsRadius value="{r['r']:.5f}"/>
      <hdTextureDist value="{min(15, r['lod'] / 2):.1f}"/>
      <name>{r['name']}</name>
      <textureDictionary>nz_salon_props</textureDictionary>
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
for r in info: lines.append(f"| `{r['name']}` | {r['tris']['high']} / {r['tris']['med']} / {r['tris']['low']} | {r['lod']} m | {r['col'] or 'none'} | {', '.join(sorted({m[:-4] for m in r['mats']}))} |")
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
