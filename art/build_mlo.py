"""Builds the salon building around one floor plan.

    blender -b -P build_props.py     first: the furniture is placed from nz_salon_props.blend
    blender -b -P build_mlo.py       writes nz_salon_mlo.blend and mlo.json

Origin: middle of the entrance, on the finished floor. The street is -Y, the salon +Y.
mlo.json carries rooms, portals, furniture, collision, lights and the script's
stations, so everything compile.py writes comes from the numbers in this file.
"""
import json, math, pathlib, sys
sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
from kit import *

W, D, S0, S1 = 5.8, 13.0, 13.15, 17.0        # half width, depth of the salon, stock room from / to
H, HS, T, GROUND = 3.4, 2.8, .2, -.05          # ceiling heights, wall thickness, pavement level
DOOR, WIN_L, WIN_R = (-.9, .9, 0, 2.5), (-5.2, -1.4, .45, 2.9), (1.4, 5.2, .45, 2.9)
STOCK = (2.5, 3.7, 0, 2.2)

# --- stations and furniture ---------------------------------------------------------
P = lambda x, y, w, z=0.0: dict(x=x, y=y, z=z, w=float(w))
layout = dict(
    entrance=P(0, .1, 180), door=P(-1.75, .20, 180, 1.60), hall=P(-1.0, 7.2, 0),
    reception=P(.2, 9.2, 0),
    chairs=[P(-4.1, y, 90) for y in (2.4, 4.6, 6.8)],
    basins=[P(-4.0, y, 270) for y in (9.5, 11.5)],
    desks=[P(4.0, y, 90) for y in (7.2, 9.4)],
    colourShelf=P(-1.9, 12.99, 180), polishWall=P(5.79, 11.5, 90), kiosk=P(.4, 12.72, 180),
    rack=P(-3.0, 16.75, 180), bin=P(.4, 16.7, 180), dock=P(3.1, 16.99, 180),
    waiting=[P(5.2, y, 90) for y in (1.5, 2.6, 3.7, 4.8)],
    dropBox=P(2.4, -1.7, 0, GROUND), clientSpawn=P(-14, -4, 270, GROUND), clientExit=P(14, -4, 270, GROUND),
    truckSpawn=P(-70, -9, 270, GROUND), truckStop=P(0, -8.2, 270, GROUND), truckExit=P(80, -9, 270, GROUND),
)
def off(p, r, f, u=0, h=0):
    a = math.radians(p['w']); s, c = math.sin(a), math.cos(a)
    return dict(x=p['x'] + r * c - f * s, y=p['y'] + r * s + f * c, z=p['z'] + u, w=(p['w'] + h) % 360)
each = lambda k: layout[k] if isinstance(layout[k], list) else [layout[k]]
furniture = []   # the same offsets as FURNITURE in client/world.lua
for key, prop, o in [('chairs', 'chair', (0, 0, 0, 0)), ('basins', 'basin', (0, 0, 0, 0)), ('desks', 'nail_desk', (0, 0, 0, 0)), ('desks', 'stool', (0, .72, 0, 180)), ('desks', 'stool', (0, -.72, 0, 0)),
                     ('reception', 'reception', (0, .75, 0, 180)), ('rack', 'rack', (0, 0, 0, 0)), ('bin', 'bin', (0, 0, 0, 0)), ('kiosk', 'kiosk', (0, 0, 0, 0)), ('waiting', 'lounge', (0, 0, 0, 0)),
                     ('colourShelf', 'shelf', (0, 0, 1.15, 0)), ('polishWall', 'shelf', (0, 0, 1.15, 0)), ('dock', 'vac_dock', (0, 0, 0, 0))]:
    for p in each(key): q = off(p, *o); furniture.append(dict(name='nz_salon_' + prop, room=2 if q['y'] > D else 1, **q))

# --- modelling -------------------------------------------------------------------------
def plane(mat, axis, at, u, v, side, holes=(), step=.8):
    """A flat wall, floor or ceiling cut into quads (for vertex light), with rectangular holes. side is the normal's sign."""
    cuts = lambda r, k: sorted({*np.linspace(r[0], r[1], max(1, round((r[1] - r[0]) / step)) + 1).round(4), *[min(max(h[i], r[0]), r[1]) for h in holes for i in (k, k + 1)]})
    U, Vv = cuts(u, 0), cuts(v, 2); bm = bmesh.new(); vs = {}
    at3 = {'x': lambda a, b: (at, a, b), 'y': lambda a, b: (a, at, b), 'z': lambda a, b: (a, b, at)}[axis]
    get = lambda a, b: vs.setdefault((a, b), None) or vs.__setitem__((a, b), bm.verts.new(at3(a, b))) or vs[(a, b)]
    for a, b in zip(U, U[1:]):
        for c, d in zip(Vv, Vv[1:]):
            m, n = (a + b) / 2, (c + d) / 2
            if any(h[0] < m < h[1] and h[2] < n < h[3] for h in holes): continue
            f = bm.faces.new([get(a, c), get(b, c), get(b, d), get(a, d)]); f.normal_update()
            if f.normal['xyz'.index(axis)] * side < 0: f.normal_flip()
    add(bm, mat)
def B(mat, a, b, bevel=.006):   # a box from corner to corner
    box(mat, tuple(q - p for p, q in zip(a, b)), tuple((p + q) / 2 for p, q in zip(a, b)), bevel=bevel)
def frame(mat, r, y0, y1, w=.06, sill=True):
    a, b, c, d = r
    B(mat, (a, y0, c), (a + w, y1, d)); B(mat, (b - w, y0, c), (b, y1, d)); B(mat, (a + w, y0, d - w), (b - w, y1, d))
    if sill: B(mat, (a + w, y0, c), (b - w, y1, c + w))
def plant(x, y, h=1.5, seed=1):
    lathe('plastic_dark', [(0, 0), (.15, 0), (.19, .02), (.23, .40), (.21, .41), (.20, .36), (0, .36)], (x, y, 0), n=24); R = random.Random(seed)
    for i in range(16):
        a, l, t = i * 2.4 + R.uniform(-.2, .2), h * R.uniform(.55, 1), R.uniform(.12, .42); bm = bmesh.new(); prev = None
        for k in range(7):
            s = k / 6; r = t * s * s * h * .8; z = .36 + l * (s - .22 * s * s * (1 + t)); w = .055 * math.sin(pi * min(1, s * .92 + .08)) + .004
            c = Vector((x + r * math.cos(a), y + r * math.sin(a), z)); q = Vector((-math.sin(a), math.cos(a), 0)) * w; row = [bm.verts.new(c - q), bm.verts.new(c + Vector((0, 0, -.012))), bm.verts.new(c + q)]
            if prev: [bm.faces.new((prev[j], prev[j + 1], row[j + 1], row[j])) for j in (0, 1)]
            prev = row
        g = bmesh.ops.duplicate(bm, geom=bm.faces[:]); bmesh.ops.reverse_faces(bm, faces=[f for f in g['geom'] if isinstance(f, bmesh.types.BMFace)]); add(bm, 'leaf')

def salon():
    plane('terrazzo', 'z', 0, (-W, W), (0, D), 1); plane('plaster', 'z', H, (-W, W), (T, D), -1)
    plane('plaster', 'y', T, (-W, W), (0, H), 1, [DOOR, WIN_L, WIN_R]); plane('plaster', 'x', -W, (T, D), (0, H), 1); plane('plaster', 'x', W, (T, D), (0, H), -1); plane('plaster', 'y', D, (-W, W), (0, H), -1, [STOCK])
    for r in (WIN_L, WIN_R): frame('charcoal', r, .1, T + .02); B('pane', (r[0] + .06, .105, r[2] + .06), (r[1] - .06, .117, r[3] - .06), 0); B('wood', (r[0] - .05, T, r[2] - .05), (r[1] + .05, T + .16, r[2]))
    for k in (-3.3, 3.3): B('charcoal', (k - .03, .1, .5), (k + .03, T, 2.86))
    frame('charcoal', DOOR, .1, T + .02, sill=False); frame('charcoal', STOCK, D - .03, S0 + .03, sill=False)
    # skirting and a teal shadow line under the ceiling
    for x in (-1, 1): B('charcoal', (x * W - .02 * (x > 0), T, 0), (x * W + .02 * (x < 0), D, .10)); B('accent', (x * W - .015 * (x > 0), T, H - .12), (x * W + .015 * (x < 0), D, H - .10), 0)
    for a, b in ((-W, STOCK[0]), (STOCK[1], W)): B('charcoal', (a, D - .02, 0), (b, D, .10))
    # styling wall: slats, mirrors with light bars, vanity ledges
    y = 1.35
    while y < 7.95: B('wood', (-W, y, .10), (-W + .03, y + .07, 2.9), .004); y += .105
    for c in layout['chairs']:
        y = c['y']; B('charcoal', (-W + .03, y - .50, .95), (-W + .06, y + .50, 2.45)); B('mirror', (-W + .06, y - .46, .99), (-W + .066, y + .46, 2.41), 0)
        for s in (-1, 1): B('warm_glow', (-W + .06, y + s * .56 - .025, 1.0), (-W + .10, y + s * .56 + .025, 2.40), 0)
        B('stone', (-W + .03, y - .62, .82), (-W + .40, y + .62, .86)); B('wood', (-W + .03, y - .58, .64), (-W + .36, y + .58, .82))
        for i, m in enumerate(('accent', 'plastic_white', 'plastic_dark')): lathe(m, [(0, 0), (.026, 0), (.028, .01), (.028, .12), (.012, .15), (.012, .17), (0, .17)], (-W + .20, y - .50 + i * .075, .86), n=16)
        tube('plastic_dark', [(-W + .22, y + .30, .885), (-W + .22, y + .47, .885)], [.035, .042], 14); tube('plastic_dark', [(-W + .22, y + .34, .88), (-W + .33, y + .33, .872)], .014, 10)
    # wash corner: half-height tiled wall behind the basins, towel stack
    B('stone', (-W, 8.35, .10), (-W + .05, 12.6, 1.35)); B('charcoal', (-W, 8.35, 1.35), (-W + .09, 12.6, 1.38))
    B('wood', (-W + .05, 10.15, .80), (-W + .38, 10.85, .84))
    for i in range(4): cushion('accent' if i % 2 else 'plastic_white', (.26, .40, .065), (-W + .21, 10.5, .875 + i * .062))
    # nail side: panel, shelf light
    B('wood', (W - .03, 6.3, .10), (W, 10.35, 2.2)); B('teal_glow', (W - .035, 6.4, 2.2), (W - .01, 10.25, 2.215), 0)
    B('rug', (3.2, .75, .001), (5.75, 5.5, .012), .004)
    for x, y, h, s in ((-5.3, .75, 1.5, 1), (5.3, .68, 1.2, 2), (-.55, 12.55, 1.6, 3), (1.75, 12.55, 1.4, 4), (5.3, 5.85, 1.5, 5)): plant(x, y, h, s)
    # ceiling: light channels and pendants over reception
    for x in (-3.5, 0, 3.5): B('warm_glow', (x - .06, 1.2, H - .012), (x + .06, 11.8, H - .002), 0); B('charcoal', (x - .08, 1.18, H - .006), (x + .08, 11.82, H), 0)
    for x in (-.5, .2, .9): tube('metal', [(x, 9.95, H), (x, 9.95, 2.38)], .005, 6); lathe('charcoal', [(.02, .20), (.05, .18), (.13, .02), (.135, 0), (.125, .0), (.045, .165)], (x, 9.95, 2.2), n=24); lathe('warm_glow', [(0, 0), (.035, .01), (.045, .045), (.03, .08), (0, .09)], (x, 9.95, 2.23), n=16)
def stock():
    plane('charcoal', 'z', 0, (-W, W), (D, S1), 1); plane('plaster', 'z', HS, (-W, W), (S0, S1), -1)
    plane('plaster', 'y', S0, (-W, W), (0, HS), 1, [STOCK]); plane('plaster', 'y', S1, (-W, W), (0, HS), -1); plane('plaster', 'x', -W, (S0, S1), (0, HS), 1); plane('plaster', 'x', W, (S0, S1), (0, HS), -1)
    B('warm_glow', (-2.5, 15.0, HS - .03), (2.5, 15.12, HS - .002), 0)
    for z in (.5, 1.0, 1.5, 2.0):   # built-in shelving along the left wall
        B('wood', (-W, 13.4, z), (-W + .45, 16.3, z + .03))
        for i in range(5):
            if (i * 7 + int(z * 2)) % 4: B('cardboard', (-W + .06, 13.5 + i * .56, z + .03), (-W + .40, 13.92 + i * .56, z + .27 + .05 * (i % 3)))
    for y in (13.4, 14.85, 16.27): B('metal', (-W + .41, y, 0), (-W + .45, y + .03, 2.05))
    B('wood', (3.9, 15.9, .86), (5.75, 16.95, .90)); B('plastic_white', (3.95, 15.95, .10), (5.75, 16.95, .86))
def shell():
    X, Y, top = W + T, S1 + T, 4.3
    plane('charcoal', 'y', 0, (-X, X), (GROUND - .6, top), -1, [(*DOOR[:2], -9, DOOR[3]), WIN_L, WIN_R]); plane('plaster', 'y', Y, (-X, X), (GROUND - .6, top), 1); plane('plaster', 'x', -X, (0, Y), (GROUND - .6, top), -1); plane('plaster', 'x', X, (0, Y), (GROUND - .6, top), 1)
    plane('charcoal', 'z', 4.0, (-X + .2, X - .2), (.2, Y - .2), 1, step=2.5)
    for a, b in (((-X, 0, 4.0), (X, .2, top)), ((-X, Y - .2, 4.0), (X, Y, top)), ((-X, .2, 4.0), (-X + .2, Y - .2, top)), ((X - .2, .2, 4.0), (X, Y - .2, top))): B('charcoal', a, b, .01)
    for r in (WIN_L, WIN_R): frame('metal', r, -.05, .1)
    for k in (-3.3, 3.3): B('metal', (k - .03, -.03, .5), (k + .03, .1, 2.86))
    frame('metal', DOOR, -.05, .1, sill=False)
    B('stone', (-X, -.45, GROUND - .6), (X, 0, GROUND + .012)); B('stone', (DOOR[0], -.45, GROUND), (DOOR[1], .02, -.004), .02)
    B('wood', (-X, -.10, 3.05), (X, 0, 3.95), .01); B('accent', (-X, -.13, 3.0), (X, 0, 3.05), .004)
    B('charcoal', (-X, -1.0, 2.96), (X, 0, 3.02), .01)                       # canopy over the pavement
    for x in (-4.0, -1.4, 1.4, 4.0): B('warm_glow', (x - .1, -.62, 2.95), (x + .1, -.42, 2.962), 0)
    plane('fascia', 'y', -.115, (-1.9, 1.9), (3.1, 3.9), -1, step=9)
    for x in (-5.6, 5.6): B('plastic_dark', (x - .3, -.40, GROUND), (x + .3, -.02, .45), .02)

# --- collision: solid boxes. m = material index, r = room -------------------------------
boxes = []
def C(a, b, r, m=1): boxes.append(dict(a=a, b=b, r=r, m=m))
C((-W, 0, -.3), (W, D, 0), 1, 14); C((-W, D, -.3), (W, S1, 0), 2, 1); C((-W, 0, H), (W, D, H + .2), 1, 101); C((-W, S0, HS), (W, S1, HS + .2), 2, 101)
def wall_y(y0, y1, h, holes, r, m):   # a wall with full-height gaps, plus what is above and below each hole
    x = -W
    for a, b, c, d in sorted(holes):
        C((x, y0, 0), (a, y1, h), r, m); C((a, y0, d), (b, y1, h), r, m); x = b
        if c > 0: C((a, y0, 0), (b, y1, c), r, m)
    C((x, y0, 0), (W, y1, h), r, m)
wall_y(0, T, H, [DOOR, WIN_L, WIN_R], 1, 1); wall_y(D, S0, H, [STOCK], 1, 101)
for r in (WIN_L, WIN_R): C((r[0], .09, r[2]), (r[1], .13, r[3]), 1, 113)
C((-W - T, 0, 0), (-W, D, H), 1, 101); C((W, 0, 0), (W + T, D, H), 1, 101); C((-W - T, D, 0), (-W, S1, HS), 2, 1); C((W, D, 0), (W + T, S1, HS), 2, 1); C((-W, S1, 0), (W, S1 + T, HS), 2, 1)
for c in layout['chairs']: C((-W, c['y'] - .62, .64), (-W + .40, c['y'] + .62, .86), 1, 70)
for x, y in ((-5.3, .75), (5.3, .68), (-.55, 12.55), (1.75, 12.55), (5.3, 5.85)): C((x - .2, y - .2, 0), (x + .2, y + .2, .9), 1, 88)
C((-W, 13.4, 0), (-W + .45, 16.3, 2.05), 2, 70); C((3.9, 15.9, 0), (5.75, 16.95, .90), 2, 70)

# --- rooms and portals. A portal's corners wind so (c1-c0) x (c2-c0) points from `a` to `b` ------
def portal(r, y, a, b):
    x0, x1, z0, z1 = r; c = [(x0, y, z0), (x1, y, z0), (x1, y, z1), (x0, y, z1)]     # normal -Y
    return dict(a=a, b=b, c=c if a == 1 and b == 0 else c[::-1])
rooms = [dict(name='limbo', lo=(-W - T, -1, -1), hi=(W + T, S1 + T, 4.3), tc='', flags=0), dict(name='nz_salon_main', lo=(-W, 0, 0), hi=(W, D, H), tc='int_barber1', flags=96), dict(name='nz_salon_stock', lo=(-W, D, 0), hi=(W, S1, HS), tc='int_barber1', flags=96 | 4 | 8)]
portals = [portal(DOOR, .1, 1, 0), portal(WIN_L, .1, 1, 0), portal(WIN_R, .1, 1, 0), portal(STOCK, D + .075, 1, 2)]
lights = {'int_main': [(x, y, 3.1, 4.5, 6.0) for x in (-3.5, 0, 3.5) for y in (2.4, 6.5, 10.6)], 'int_stock': [(-2, 15.1, 2.5, 3.5, 5.5), (3, 15.1, 2.5, 3.5, 5.5)]}

if __name__ == '__main__':
    out = {}
    for name, fn in (('int_main', salon), ('int_stock', stock), ('ext', shell)):
        r = build(name, dict(fn=fn, lod=150, col=None, flags='mlo'), (0, 0, 0), reach=1.1, mlo=True); out[name] = r['tris']['high']
    ext = [((-W - T, 0, GROUND - .6), (W + T, S1 + T, -.03)), ((-W - T, 0, 3.6), (W + T, S1 + T, 4.0)), ((-W - T, 0, 4.0), (W + T, .2, 4.3)), ((-W - T, -1.0, 2.96), (W + T, 0, 3.02)), ((DOOR[0], -.45, GROUND - .3), (DOOR[1], 0, -.004))]
    ext += [((x - .3, -.40, GROUND), (x + .3, -.02, .45)) for x in (-5.6, 5.6)]
    (HERE / 'mlo.json').write_text(json.dumps(dict(layout=layout, furniture=furniture, boxes=boxes, ext=ext, rooms=rooms, portals=portals, lights=lights), indent=0))
    bpy.ops.wm.save_as_mainfile(filepath=str(HERE / 'nz_salon_mlo.blend'), compress=True); print('built', out)
