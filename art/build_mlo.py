"""Redesigns the attached nail studio around one floor plan.

    blender -b -P build_props.py     first: the furniture is placed from nz_salon_props.blend
    blender -b -P build_mlo.py       writes nz_salon_mlo.blend and mlo.json

Origin: middle of the shop door, on the finished floor. The car park is -Y, the
salon +Y. The shopfront opening (x -3.82..3.83, up to 3.65 m) and floor level are
the ones cut into the map by the original MLO; the rest extends into the empty
shell of the same building. mlo.json carries rooms, portals, furniture,
collision, lights and the script's stations, so nothing can drift apart.
"""
import json, math, pathlib, sys
sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
from kit import *

F = (-5.58, 5.87, .30, 4.82)       # front bar: x from/to, y from/to
M = (-5.0, 9.4, 4.97, 14.6)        # main hall
T = (-4.2, 3.05, 14.75, 19.0)      # treatment suite
K = (3.25, 9.4, 14.75, 19.0)       # stock room
HF, HM, HT, HK = 3.90, 3.70, 3.0, 2.9
FRONT = (-3.82, 3.83, 0, 3.65); DOOR = (-1.14, 1.14, 0, 2.60)
SUITE, STOCK = (-.42, .70, 0, 2.25), (3.55, 4.67, 0, 2.25)

# --- stations ---------------------------------------------------------------------------
P = lambda x, y, w, z=0.0: dict(x=x, y=y, z=z, w=float(w % 360))
layout = dict(
    entrance=P(0, .05, 180), door=P(1.95, .40, 180, 1.62), hall=P(3.0, 7.6, 0),
    reception=P(.4, 4.95, 0), retail=P(-5.57, 2.35, 270),
    chairs=[P(-3.3, y, 90) for y in (6.35, 8.55, 10.75)],
    basins=[P(x, 12.85, 180) for x in (-3.75, -1.75)],
    desks=[P(7.2, y, 90) for y in (9.95, 12.25)],
    beds=[P(-2.55, 16.95, 180), P(1.75, 16.95, 180)], suiteDoor=P(.14, 14.67, 0),
    colourShelf=P(2.1, 14.59, 180), polishWall=P(9.39, 11.1, 90), kiosk=P(-4.25, 4.55, 180),
    booth=P(8.45, 6.6, 90), rack=P(6.6, 18.78, 180), bin=P(7.85, 18.6, 180), dock=P(4.6, 18.99, 180),
    waiting=[P(5.32, y, 90) for y in (.98, 1.98, 2.98, 3.98)],
    dropBox=P(3.2, -1.5, 0, .04), clientSpawn=P(-8.7, -13.2, 325), clientExit=P(-9.2, -18.0, 145, -.05),
    truckSpawn=P(14.6, -42, 0, -.15), truckStop=P(13.2, -11.5, 0, -.13), truckExit=P(14.6, -44, 180, -.15),
)
def off(p, r, f, u=0, h=0):
    a = math.radians(p['w']); s, c = math.sin(a), math.cos(a)
    return dict(x=round(p['x'] + r * c - f * s, 4), y=round(p['y'] + r * s + f * c, 4), z=round(p['z'] + u, 4), w=(p['w'] + h) % 360)
# Shelf slots, left to right as you face the shelf, top row first
rows = lambda p, ns, zs, gap, out: [off(p, ((n + 1) / 2 - k - 1) * gap, out, z) for n, z in zip(ns, zs) for k in range(n)]
layout['slots'] = dict(dye=rows(layout['colourShelf'], (7, 6), (1.42, 1.10), .13, .09), polish=rows(layout['polishWall'], (6, 6), (1.42, 1.10), .13, .09), retail=rows(layout['retail'], (3, 3), (1.485, 1.065), .42, .16))
# Cameras: position, and the point each looks at
cam = lambda a, b: dict(pos=[round(a[k], 4) for k in 'xyz'], look=[round(b[k], 4) for k in 'xyz'])
layout['cameras'] = dict(colour=cam(off(layout['colourShelf'], -.25, 1.45, 1.55), off(layout['colourShelf'], 0, 0, 1.18)), booth=cam(off(layout['booth'], 0, 1.62, 1.52), off(layout['booth'], 0, 0, 1.45)), kiosk=cam(off(layout['kiosk'], .55, .80, 1.60), off(layout['kiosk'], 0, .25, 1.0)))
each = lambda k: layout[k] if isinstance(layout[k], list) else [layout[k]]
furniture = []   # key, prop, offset, room, name used in Config.Furniture
def place(prop, q, room): furniture.append(dict(name='nz_salon_' + prop, room=room, **q))
for key, prop, o, room in [('chairs', 'chair', (0, 0, 0, 0), 1), ('basins', 'basin', (0, 0, 0, 0), 1), ('desks', 'nail_desk', (0, 0, 0, 0), 1), ('desks', 'stool', (0, .72, 0, 180), 1), ('desks', 'stool', (0, -.72, 0, 0), 1),
                           ('reception', 'reception', (0, .85, 0, 180), 1), ('kiosk', 'kiosk', (0, 0, 0, 0), 1), ('waiting', 'lounge', (0, 0, 0, 0), 1), ('colourShelf', 'shelf', (0, 0, 1.15, 0), 1), ('polishWall', 'shelf', (0, 0, 1.15, 0), 1),
                           ('booth', 'ring_light', (0, 1.75, 0, 180), 1), ('beds', 'bed', (0, 0, 0, 0), 2), ('beds', 'stool', (0, -1.38, 0, 0), 2), ('beds', 'cart', (.78, -.75, 0, 0), 2), ('rack', 'rack', (0, 0, 0, 0), 3), ('bin', 'bin', (0, 0, 0, 0), 3), ('dock', 'vac_dock', (0, 0, 0, 0), 3)]:
    for p in each(key): place(prop, off(p, *o), room)
for c in layout['chairs']: place('cart', P(-4.22, c['y'] - 1.0, 90), 1)
place('hamper', P(8.95, 15.35, 90), 3); place('hamper', P(-3.75, 15.25, 0), 2)
# Two swinging leaves in the shop door, hinged at the outer edges
doors = [P(-1.13, .06, 0, 1.27), P(1.13, .06, 180, 1.27)]
for d in doors: place('door', d, 0)

# --- modelling ----------------------------------------------------------------------------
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


def soffit(r, z, top, w=.55, led='warm_glow'):
    """Lowered border round a ceiling with an LED strip hidden on its lip, washing the raised middle."""
    x0, x1, y0, y1 = r
    for a, b in (((x0, y0, z), (x1, y0 + w, top)), ((x0, y1 - w, z), (x1, y1, top)), ((x0, y0 + w, z), (x0 + w, y1 - w, top)), ((x1 - w, y0 + w, z), (x1, y1 - w, top))): B('plaster', a, b, .004)
    i = w - .05
    for a, b in (((x0 + i, y0 + w, z + .10), (x1 - i, y0 + w + .02, z + .14)), ((x0 + i, y1 - w - .02, z + .10), (x1 - i, y1 - w, z + .14)), ((x0 + w, y0 + w, z + .10), (x0 + w + .02, y1 - w, z + .14)), ((x1 - w - .02, y0 + w, z + .10), (x1 - w, y1 - w, z + .14))): B(led, a, b, 0)
def slats(axis, at, u0, u1, z0, z1, side, gap=.105, w=.07, d=.03, mat='oak'):
    u = u0
    while u + w <= u1 + .001:
        lo, hi = sorted((at, at + side * d)); B(mat, *(((lo, u, z0), (hi, u + w, z1)) if axis == 'x' else ((u, lo, z0), (u + w, hi, z1))), .004); u += gap
def arch(x, y, w, z0, z1, side):
    """A tall mirror with a round top on a wall facing +/-X, and a glowing halo behind it."""
    r = w / 2; o = [(-r, z0), (r, z0)] + [(r * math.cos(a), z1 - r + r * math.sin(a)) for a in np.linspace(0, pi, 21)]
    for mat, grow, d0, d1 in (('warm_glow', .035, .012, .030), ('charcoal', .018, .030, .048), ('mirror', 0, .048, .053)):
        k = 1 + grow / r; bm = bmesh.new(); f = [[bm.verts.new((x + side * d, y + a * k, (z - (z0 + z1) / 2) * (1 + grow * 2 / (z1 - z0)) + (z0 + z1) / 2)) for a, z in o] for d in (d0, d1)]
        bm.faces.new(f[1]); bm.faces.new(f[0][::-1])
        for i in range(len(o)): j = (i + 1) % len(o); bm.faces.new((f[0][i], f[0][j], f[1][j], f[1][i]))
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces); add(bm, mat)
def door_trim(r, y0, y1): frame('charcoal', r, y0, y1, .05, False)

def floors():
    plane('terrazzo', 'z', 0, (F[0], F[1]), (0, M[2]), 1); plane('terrazzo', 'z', 0, (M[0], M[1]), (M[2], 14.675), 1)
def shell():
    # front bar
    plane('plaster', 'z', HF, (F[0], F[1]), (0, 4.9), -1); plane('plaster', 'y', F[2], (F[0], F[1]), (0, HF), 1, [FRONT]); plane('clay', 'x', F[0], (0, 4.83), (0, HF), 1); plane('clay', 'x', F[1], (0, 4.83), (0, HF), -1)
    B('plaster', (F[0], 4.82, 0), (-2.9, M[2], HF), .01); B('plaster', (-2.9, 4.80, 3.30), (F[1], 5.0, HF), .01); B('plaster', (F[1], 4.82, 0), (F[1] + .12, M[2], HF), .01)
    for x in FRONT[:2]: B('charcoal', (x - .02, .0, 0), (x + .02, F[2] + .01, 3.67), .004)
    B('charcoal', (FRONT[0], 0, 3.63), (FRONT[1], F[2] + .01, 3.67), .004)
    # main hall
    plane('plaster', 'z', HM, (M[0], M[1]), (4.9, M[3]), -1); plane('plaster', 'x', M[0], (4.9, M[3]), (0, HM), 1); plane('plaster', 'x', M[1], (4.9, M[3]), (0, HM), -1)
    plane('plaster', 'y', M[2], (F[1] + .11, M[1]), (0, HM), 1); plane('plaster', 'y', M[3], (M[0], M[1]), (0, HM), -1, [SUITE, STOCK])
    soffit((M[0], M[1], M[2], M[3]), 3.35, HM); soffit((F[0], F[1], F[2], 4.80), 3.55, HF, .45)
    door_trim(SUITE, M[3] - .03, T[2] + .03); door_trim(STOCK, M[3] - .03, K[2] + .03)
    for a, b in (((M[0], M[2], 0), (M[0] + .015, M[3], .09)), ((M[1] - .015, M[2], 0), (M[1], M[3], .09)), ((M[0], M[3] - .015, 0), (SUITE[0], M[3], .09)), ((SUITE[1], M[3] - .015, 0), (STOCK[0], M[3], .09)), ((STOCK[1], M[3] - .015, 0), (M[1], M[3], .09)), ((F[0], F[2], 0), (F[0] + .015, 4.82, .09)), ((F[1] - .015, F[2], 0), (F[1], 4.82, .09))): B('charcoal', a, b, .003)
    # shopfront: posts, transom and glass either side of the doors
    for x in (-3.80, -1.18, 1.18, 3.81): B('charcoal', (x - .03, .02, 0), (x + .03, .12, 3.64), .005)
    for a, b in ((-3.80, -1.18), (1.18, 3.81)):
        B('charcoal', (a, .02, 0), (b, .12, .10), .005); B('charcoal', (a, .03, 2.58), (b, .11, 2.65), .005); B('pane', (a + .03, .062, .10), (b - .03, .074, 2.58), 0); B('pane', (a + .03, .062, 2.65), (b - .03, .074, 3.62), 0)
    B('charcoal', (-1.18, .02, 2.55), (1.18, .12, 2.65), .005); B('pane', (-1.15, .062, 2.65), (1.15, .074, 3.62), 0)
def joinery():
    # styling wall: oak slats, backlit arched mirrors, floating ledges with an accent line
    slats('x', M[0], 5.05, 11.95, .09, 3.0, 1)
    for i, c in enumerate(layout['chairs']):
        y = c['y']; arch(M[0] + .03, y, .92, .98, 2.62, 1)
        B('stone', (M[0] + .03, y - .66, .80), (M[0] + .42, y + .66, .835), .006); B('oak', (M[0] + .03, y - .62, .62), (M[0] + .38, y + .62, .80), .006); B('teal_glow', (M[0] + .37, y - .60, .608), (M[0] + .378, y + .60, .616), 0)
        for k, m in enumerate(('accent', 'plastic_white', 'gold')): lathe(m, [(0, 0), (.026, 0), (.028, .01), (.028, .12), (.012, .15), (.012, .17), (0, .17)], (M[0] + .20, y - .55 + k * .075, .835), n=16)
        for s in (-1, 1): lathe('gold', [(0, 0), (.035, .004), (.035, .02), (0, .02)], (M[0] + .03, y + s * .70, 2.02), (0, 90, 0), 18); lathe('warm_glow', [(0, -.11), (.030, -.11), (.030, .11), (0, .11)], (M[0] + .085, y + s * .70, 2.02), n=16)
    # wash corner: glazed tile up to a brass line, towel ledge
    B('tile', (M[0], M[3] - .04, .09), (SUITE[0] - .10, M[3], 2.10), 0); B('gold', (M[0], M[3] - .045, 2.10), (SUITE[0] - .10, M[3], 2.115), 0); B('tile', (M[0], 12.10, .09), (M[0] + .04, M[3], 2.10), 0); B('gold', (M[0], 12.10, 2.10), (M[0] + .045, M[3], 2.115), 0)
    B('oak', (-4.75, M[3] - .26, 1.28), (-1.0, M[3] - .04, 1.31), .004); B('warm_glow', (-4.70, M[3] - .06, 1.262), (-1.05, M[3] - .045, 1.276), 0)
    for k in range(5): cushion('plastic_white' if k % 2 else 'accent', (.34, .19, .062), (-2.75, M[3] - .15, 1.342 + k * .058))
    for x, m in ((-4.4, 'gold'), (-4.27, 'accent'), (-1.35, 'plastic_white'), (-1.22, 'gold')): lathe(m, [(0, 0), (.032, 0), (.034, .01), (.034, .15), (.013, .175), (.013, .205), (0, .205)], (x, M[3] - .15, 1.31), n=18)
    # colour bar: counter below the pigment shelf, backlit clay panel around it
    B('clay', (.86, M[3] - .03, .09), (3.36, M[3], 2.75), .004); B('oak', (.92, 14.14, 0), (3.30, M[3] - .03, .80), .008); B('stone', (.88, 14.10, .80), (3.34, M[3] - .03, .84), .006); B('teal_glow', (.94, 14.118, .786), (3.28, 14.13, .794), 0)
    for x in (.90, 3.31): B('warm_glow', (x - .01, M[3] - .038, .95), (x + .01, M[3] - .03, 2.70), 0)
    lathe('metal', [(0, 0), (.12, 0), (.13, .012), (.125, .012), (.11, -.0), (0, .004)], (3.02, 14.34, .841), n=26)
    # nail zone: panelled wall behind the polish shelf, low screen towards the booth
    slats('x', M[1], 8.75, 13.45, .09, 2.55, -1); B('teal_glow', (M[1] - .035, 8.75, 2.55), (M[1] - .02, 13.42, 2.562), 0)
    B('oak', (7.35, 8.36, 0), (M[1], 8.44, 1.30), .008); B('stone', (7.32, 8.34, 1.30), (M[1], 8.46, 1.33), .005)
    # reveal booth: curved velvet backdrop between two glowing edges, round stage
    n = 14; pts = [(9.36 - .42 * math.sin(pi * i / n) * 0 - .30 * abs(math.cos(pi * i / n)) ** 3, 5.35 + 2.5 * i / n) for i in range(n + 1)]
    for (x0, y0), (x1, y1) in zip(pts, pts[1:]): bm = bmesh.new(); bm.faces.new([bm.verts.new(p) for p in ((x0, y0, .05), (x0, y0, 2.9), (x1, y1, 2.9), (x1, y1, .05))]); bmesh.ops.subdivide_edges(bm, edges=bm.edges[:], cuts=2, use_grid_fill=True); bm.normal_update(); [f.normal_flip() for f in bm.faces if f.normal.x > 0]; add(bm, 'velvet')
    for y in (5.33, 7.87): B('warm_glow', (9.03, y - .012, .10), (9.06, y + .012, 2.85), 0)
    lathe('oak', [(0, .04), (.78, .04), (.80, .035), (.80, 0)], (8.45, 6.6, 0), n=44); lathe('teal_glow', [(.802, .010), (.806, .012), (.806, .018), (.802, .020)], (8.45, 6.6, 0), n=44)
    # retail wall: lit shelves in an oak frame
    x = F[0]
    B('oak', (x, 1.05, .09), (x + .03, 3.65, 2.35), .004); [B('oak', (x, y, .09), (x + .34, y + .035, 2.35), .004) for y in (1.02, 3.65)]; B('oak', (x, 1.02, 2.35), (x + .34, 3.685, 2.385), .004); B('oak', (x, 1.055, .09), (x + .36, 3.65, .60), .006)
    for z in (1.04, 1.46, 1.88): B('stone', (x + .03, 1.055, z), (x + .32, 3.65, z + .022), .003); B('warm_glow', (x + .04, 1.08, z - .012), (x + .055, 3.62, z - .002), 0)
    for k in range(5): cushion(('plastic_white', 'accent', 'velvet')[k % 3], (.24, .30, .065), (x + .18, 1.42 + (k > 2) * 1.55, .635 + (k % 3) * .062))
    for k, (y, m) in enumerate(((2.0, 'gold'), (2.13, 'accent'), (2.6, 'plastic_white'), (2.72, 'gold'))): lathe(m, [(0, 0), (.034, 0), (.036, .01), (.036, .13), (.014, .155), (.014, .19), (0, .19)], (x + .18, y, 1.902), n=18)
    # kiosk alcove and lounge
    slats('y', 4.82, -5.10, -3.38, .09, 2.75, -1); B('teal_glow', (-5.12, 4.785, 2.75), (-3.36, 4.80, 2.762), 0)
    B('rug', (3.35, .55, .001), (5.8, 4.45, .012), .004)
    for x, y, h, sd in ((-5.15, .75, 1.6, 1), (6.35, 5.35, 1.7, 3), (8.95, 14.15, 1.5, 4)):
        plant(x, y, h, sd)
    for x in (-.35, .4, 1.15): tube('metal', [(x, 5.75, 3.35), (x, 5.75, 2.42)], .004, 6); lathe('gold', [(.012, .17), (.02, .16), (.02, .13), (.012, .12)], (x, 5.75, 2.28), n=14); lathe('warm_glow', [(0, 0), (.05, .012), (.072, .06), (.05, .11), (.014, .13), (0, .13)], (x, 5.75, 2.27), n=20)
    # soft round lamps over the floor, slim track along the styling chairs
    for x, y in ((2.2, 8.2), (2.2, 11.3), (5.0, 9.8)): tube('metal', [(x, y, HM), (x, y, 3.22)], .004, 6); lathe('charcoal', [(0, .05), (.44, .05), (.45, .04), (.45, 0), (.43, 0), (.43, .03)], (x, y, 3.17), n=40); lathe('warm_glow', [(0, .002), (.44, .002), (.44, .012), (0, .012)], (x, y, 3.17), n=40)
    B('charcoal', (-2.72, 5.7, 3.30), (-2.68, 11.5, 3.34), .003)
    for y in np.arange(6.0, 11.4, .74): lathe('charcoal', [(0, .12), (.028, .12), (.030, .11), (.030, 0), (.026, 0), (.026, .03)], (-2.7, y, 3.17), n=14); lathe('warm_glow', [(0, .002), (.028, .002), (.028, .008), (0, .008)], (-2.7, y, 3.17), n=14)
def suite():
    plane('oak', 'z', 0, (T[0], T[1]), (14.675, T[3]), 1); plane('plaster', 'z', HT, (T[0], T[1]), (T[2], T[3]), -1); plane('clay', 'y', T[2], (T[0], T[1]), (0, HT), 1, [SUITE]); plane('plaster', 'y', T[3], (T[0], T[1]), (0, HT), -1); plane('plaster', 'x', T[0], (T[2], T[3]), (0, HT), 1); plane('clay', 'x', T[1], (T[2], T[3]), (0, HT), -1)
    soffit(T, 2.72, HT, .42); slats('y', T[3], T[0] + .1, T[1] - .1, .09, 1.45, -1); B('oak', (T[0] + .1, T[3] - .16, 1.45), (T[1] - .1, T[3], 1.48), .004); B('warm_glow', (T[0] + .15, T[3] - .035, 1.484), (T[1] - .15, T[3] - .02, 1.496), 0)
    for i, x in enumerate((-3.6, -3.45, -1.2, -1.05, .55, .72, 2.55)): lathe(('gold', 'plastic_white', 'accent')[i % 3], [(0, 0), (.028, 0), (.030, .01), (.030, .10), (.012, .125), (.012, .15), (0, .15)], (x, T[3] - .08, 1.48), n=16)
    for b in layout['beds']: x = b['x']; lathe('oak', [(0, .02), (.36, .02), (.37, .012), (.37, 0), (.355, 0), (.355, .015)], (x, 17.7, 2.93), n=36); lathe('warm_glow', [(0, .002), (.36, .002), (.36, .010), (0, .010)], (x, 17.7, 2.93), n=36)
    B('teal_glow', (T[0] + .003, 15.2, .11), (T[0] + .012, 18.8, .12), 0); plant(-3.75, 18.45, 1.3, 7)
    B('stone', (2.55, 14.80, .82), (3.05, 15.9, .85), .005); B('oak', (2.60, 14.80, .09), (3.05, 15.86, .82), .006); lathe('ceramic', [(0, .85), (.13, .851), (.17, .90), (.175, .95), (.165, .95), (.12, .875), (0, .87)], (2.80, 15.35, 0), n=28); tube('gold', [(2.99, 15.35, .85), (2.99, 15.35, 1.10), (2.94, 15.35, 1.13), (2.87, 15.35, 1.10)], .009, 10)
def stock():
    plane('charcoal', 'z', 0, (K[0], K[1]), (14.675, K[3]), 1); plane('plaster', 'z', HK, (K[0], K[1]), (K[2], K[3]), -1); plane('plaster', 'y', K[2], (K[0], K[1]), (0, HK), 1, [STOCK]); plane('plaster', 'y', K[3], (K[0], K[1]), (0, HK), -1); plane('plaster', 'x', K[0], (K[2], K[3]), (0, HK), 1); plane('plaster', 'x', K[1], (K[2], K[3]), (0, HK), -1)
    for x in (5.0, 7.6): B('charcoal', (x - .06, 15.4, HK - .06), (x + .06, 18.2, HK), .004); B('warm_glow', (x - .045, 15.42, HK - .064), (x + .045, 18.18, HK - .059), 0)
    for z in (.45, .95, 1.45, 1.95):
        B('oak', (8.95, 16.0, z), (K[1], 18.1, z + .03), .004)
        for i in range(4):
            if (i * 5 + int(z * 2)) % 4: B('cardboard', (9.0, 16.08 + i * .52, z + .03), (9.34, 16.48 + i * .52, z + .26 + .05 * (i % 3)), .004)
    for y in (16.0, 17.03, 18.07): B('metal', (8.95, y, 0), (8.985, y + .03, 2.0), .002)
    B('stone', (K[0], 15.9, .86), (K[0] + .58, 17.9, .90), .005); B('oak', (K[0], 15.93, .09), (K[0] + .54, 17.87, .86), .006)
    for y in (16.42, 17.38): lathe('plastic_dark', [(0, 0), (.20, 0), (.21, .004), (.21, .012), (.17, .016), (0, .016)], (K[0] + .543, y, .47), (0, 90, 0), 28); lathe('mirror', [(0, .0165), (.165, .0165)], (K[0] + .543, y, .47), (0, 90, 0), 28)

# --- collision: solid boxes. m = material index, r = room -------------------------------------
boxes = []
def C(a, b, r, m=1): boxes.append(dict(a=a, b=b, r=r, m=m))
def wall_y(x0, x1, y0, y1, h, holes, r, m=101):
    x = x0
    for a, b, c, d in sorted(holes):
        if a > x: C((x, y0, 0), (a, y1, h), r, m)
        C((a, y0, d), (b, y1, h), r, m); x = b
    if x < x1: C((x, y0, 0), (x1, y1, h), r, m)
C((F[0], -.02, -.3), (F[1], M[2], 0), 1, 14); C((M[0], M[2], -.3), (M[1], 14.675, 0), 1, 14); C((T[0], 14.675, -.3), (3.15, T[3], 0), 2, 70); C((3.15, 14.675, -.3), (K[1], K[3], 0), 3, 1)
C((F[0], 0, HF), (F[1], 4.9, HF + .2), 1, 101); C((M[0], 4.9, HM), (M[1], M[3], HM + .2), 1, 101); C((T[0], T[2], HT), (T[1], T[3], HT + .2), 2, 101); C((K[0], K[2], HK), (K[1], K[3], HK + .2), 3, 101)
wall_y(F[0], F[1], 0, F[2], HF, [FRONT], 1, 1); C((F[0] - .15, 0, 0), (F[0], M[2], HF), 1); C((F[1], 0, 0), (F[1] + .12, M[2], HF), 1); C((F[0], 4.82, 0), (-2.9, M[2], HF), 1); C((F[1], 4.82, 0), (M[1] + .15, M[2], HM), 1); C((-2.9, 4.80, 3.3), (F[1], 5.0, HF), 1)
C((M[0] - .15, M[2], 0), (M[0], M[3], HM), 1); C((M[1], M[2], 0), (M[1] + .15, K[3], HM), 1); wall_y(M[0], M[1], M[3], T[2], HM, [SUITE, STOCK], 1)
C((T[0] - .15, T[2], 0), (T[0], T[3], HT), 2); C((3.05, T[2], 0), (3.25, T[3], HT), 2); C((T[0], T[3], 0), (3.15, T[3] + .15, HT), 2); C((3.15, K[3], 0), (K[1], K[3] + .15, HK), 3)
for a, b in ((-3.80, -1.18), (1.18, 3.81)): C((a, .04, 0), (b, .10, 3.63), 1, 113)
C((-1.18, .04, 2.55), (1.18, .10, 3.63), 1, 113)
for x in (-1.18, 1.18): C((x - .03, .02, 0), (x + .03, .12, 2.6), 1, 58)
for c in layout['chairs']: C((M[0], c['y'] - .66, .60), (M[0] + .42, c['y'] + .66, .835), 1, 70)
C((.88, 14.10, 0), (3.34, M[3], .84), 1, 70); C((7.32, 8.34, 0), (M[1], 8.46, 1.33), 1, 70); C((F[0], 1.02, 0), (F[0] + .35, 3.685, 2.385), 1, 70)
for x, y in ((-5.15, .75), (6.35, 5.35), (8.95, 14.15)): C((x - .2, y - .2, 0), (x + .2, y + .2, .9), 1, 88)
C((9.03, 5.33, 0), (M[1], 7.87, 2.9), 1, 100); C((2.55, 14.80, 0), (3.05, 15.9, .85), 2, 70); C((-3.95, 18.25, 0), (-3.55, 18.65, .9), 2, 88); C((8.95, 16.0, 0), (K[1], 18.1, 2.0), 3, 70); C((K[0], 15.9, 0), (K[0] + .58, 17.9, .90), 3, 70)

# --- rooms and portals. A portal's corners wind so (c1-c0) x (c2-c0) points from `a` to `b` -------
def portal(r, y, a, b, attach=()):
    x0, x1, z0, z1 = r; c = [(x0, y, z0), (x1, y, z0), (x1, y, z1), (x0, y, z1)]     # normal -Y
    return dict(a=a, b=b, attach=list(attach), c=c if b == 0 else c[::-1])
rooms = [dict(name='limbo', lo=(-6.0, -.5, -.5), hi=(9.8, 19.4, 4.3), tc='', flags=0), dict(name='salon_floor', lo=(F[0], 0, 0), hi=(M[1], 14.675, HF), tc='int_barber1', flags=96),
         dict(name='salon_suite', lo=(T[0], 14.675, 0), hi=(3.15, T[3], HT), tc='int_barber1', flags=96 | 4 | 8), dict(name='salon_stock', lo=(3.15, 14.675, 0), hi=(K[1], K[3], HK), tc='int_barber1', flags=96 | 4 | 8)]
portals = [portal((-3.80, -1.18, 0, 3.64), .06, 1, 0), portal((-1.18, 1.18, 0, 3.64), .06, 1, 0, ('door',)), portal((1.18, 3.81, 0, 3.64), .06, 1, 0), portal(SUITE, 14.675, 1, 2), portal(STOCK, 14.675, 1, 3)]
# x, y, z, strength, reach, colour
WARM, COOL, TEAL = (255, 226, 194), (255, 244, 232), (40, 190, 176)
lights = {'int_shell': [(x, y, 3.0, 4.2, 5.5, WARM) for x, y in ((2.2, 8.2), (2.2, 11.3), (5.0, 9.8), (-2.7, 7.4), (-2.7, 9.8), (-3.4, 2.4), (.3, 2.4), (4.2, 2.4), (.4, 5.9), (7.4, 11.1), (-2.7, 13.0))]
          + [(-4.6, c['y'], 2.0, 2.6, 2.2, COOL) for c in layout['chairs']] + [(2.1, 14.0, 1.9, 2.2, 2.0, COOL), (6.75, 6.6, 1.6, 3.4, 3.2, COOL), (8.9, 11.1, 1.9, 2.0, 2.2, COOL), (-4.25, 4.2, 2.3, 1.6, 2.2, TEAL), (-5.0, 2.35, 1.6, 1.8, 2.2, WARM)],
          'int_suite': [(x, 17.4, 2.5, 3.0, 4.0, WARM) for x in (-2.55, 1.75)] + [(-3.9, 17.0, .4, .8, 1.8, TEAL)], 'int_stock': [(5.0, 16.8, 2.5, 3.4, 4.5, COOL), (7.6, 16.8, 2.5, 3.4, 4.5, COOL)]}
PARTS = [('int_floor', floors, 1), ('int_shell', shell, 1), ('int_joinery', joinery, 1), ('int_suite', suite, 2), ('int_stock', stock, 3)]

if __name__ == '__main__':
    out = {}
    for name, fn, _ in PARTS:
        r = build(name, dict(fn=fn, lod=120, col=None, flags='mlo'), (0, 0, 0), reach=1.0, mlo=True); out[name] = r['tris']['high']
    (HERE / 'mlo.json').write_text(json.dumps(dict(layout=layout, furniture=furniture, boxes=boxes, rooms=rooms, portals=portals, lights=lights, parts=[[n, r] for n, _, r in PARTS]), indent=0))
    bpy.ops.wm.save_as_mainfile(filepath=str(HERE / 'nz_salon_mlo.blend'), compress=True); print('built', out)
