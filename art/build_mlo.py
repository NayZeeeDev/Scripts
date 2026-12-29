"""Redesigns the attached nail studio in place.

    blender -b -P build_props.py     first: the furniture is placed from nz_salon_props.blend
    blender -b -P build_mlo.py       writes nz_salon_mlo.blend and mlo.json

The studio's own walls, floor, ceiling, slat screens, ceiling beams, cabinets,
lamps, collision and portals come from art/attached/studio (see studio.py). They
stay where the author put them and get new materials and lighting. Its loose
furniture, pictures and lettering make way for the salon's own. Behind the back
wall, inside the same building, are three added rooms: wash area, treatment
suite and stock room.

Origin: middle of the shop door, on the finished floor. The car park is -Y, the
salon +Y.
"""
import json, math, pathlib, sys
sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
from kit import *
import studio

F = (-5.58, 5.87, .30, 4.82)       # front of the studio: x from/to, y from/to
H = (-2.63, 5.39, 5.10, 14.22)     # its main room
HF, HM = 4.00, 3.24                # ceiling in front, and lowered from y 7.36
T = (-4.2, .55, 14.40, 19.0)       # added: treatment suite
W = (.75, 4.55, 14.40, 19.0)       # added: wash area
K = (4.75, 9.4, 14.40, 19.0)       # added: stock room
HT, HW, HK = 3.0, 3.0, 2.9
SUITE, WASH, STOCK = (-1.70, -.58, 0, 2.25), (1.40, 3.85, 0, 2.60), (14.75, 15.87, 0, 2.25)   # openings; STOCK is in the wall between wash area and stock room

# --- stations ---------------------------------------------------------------------------
P = lambda x, y, w, z=0.0: dict(x=x, y=y, z=z, w=float(w % 360))
layout = dict(
    entrance=P(0, .05, 180), door=P(1.95, .40, 180, 1.62),
    hall=[P(.3, 4.2, 0), P(.6, 8.9, 0), P(1.5, 12.9, 0)],     # the way in: through the slat screens, then up the middle
    reception=P(-4.45, 4.15, 90), retail=P(-5.0, 3.35, 270),
    chairs=[P(3.35, y, 270) for y in (8.2, 10.2, 12.2)],
    basins=[P(x, 17.25, 180) for x in (1.9, 3.3)],
    desks=[P(-1.605, y, 0) for y in (7.87, 11.475)],
    beds=[P(x, 16.95, 180) for x in (-2.75, -.60)], suiteDoor=P(-1.14, 14.31, 0),
    colourShelf=P(.4, 14.21, 180), polishWall=P(-2.62, 9.65, 270), kiosk=P(-2.34, 6.1, 270),
    booth=P(3.95, 6.25, 90), rack=P(7.0, 18.70, 180), bin=P(8.3, 18.65, 180), dock=P(5.6, 18.99, 180),
    waiting=[P(5.32, 3.79, 90), P(5.32, 3.03, 90), P(4.16, .83, 0), P(3.40, .83, 0)],   # on the author's two couches
    dropBox=P(3.2, -1.5, 0, .04), clientSpawn=P(-8.7, -13.2, 325), clientExit=P(-9.2, -18.0, 145, -.05),
    truckSpawn=P(14.6, -42, 0, -.15), truckStop=P(13.2, -11.5, 0, -.13), truckExit=P(14.6, -44, 180, -.15),
)
def off(p, r, f, u=0, h=0):
    a = math.radians(p['w']); s, c = math.sin(a), math.cos(a)
    return dict(x=round(p['x'] + r * c - f * s, 4), y=round(p['y'] + r * s + f * c, 4), z=round(p['z'] + u, 4), w=(p['w'] + h) % 360)
# Shelf slots, left to right as you face the shelf, top row first
rows = lambda p, ns, zs, gap, out: [off(p, ((n + 1) / 2 - k - 1) * gap, out, z) for n, z in zip(ns, zs) for k in range(n)]
layout['slots'] = dict(dye=rows(layout['colourShelf'], (7, 6), (1.42, 1.10), .13, .09), polish=rows(layout['polishWall'], (6, 6), (1.42, 1.10), .13, .09), retail=rows(layout['retail'], (3, 3), (1.672, 1.132), .42, -.35))
# Cameras: position, and the point each looks at
cam = lambda a, b: dict(pos=[round(a[k], 4) for k in 'xyz'], look=[round(b[k], 4) for k in 'xyz'])
layout['cameras'] = dict(colour=cam(off(layout['colourShelf'], -.25, 1.45, 1.55), off(layout['colourShelf'], 0, 0, 1.18)), booth=cam(off(layout['booth'], 0, 1.62, 1.52), off(layout['booth'], 0, 0, 1.45)), kiosk=cam(off(layout['kiosk'], .55, .80, 1.60), off(layout['kiosk'], 0, .25, 1.0)))
# Furniture is Grand Theft Auto's own wherever the game has it; its seats face local -Y, so they stand turned round.
# Sizes are estimates (width, depth, height) for the route check and the preview blocks: the models live in the game.
SIZES = {'v_ilev_hd_chair': (.65, .75, 1.05), 'v_ret_ta_stool': (.40, .40, .55), 'apa_mp_h_din_chair_04': (.50, .55, .90), 'prop_couch_lg_02': (1.60, .85, .80), 'v_med_trolley2': (.55, .42, .90), 'v_med_emptybed': (.95, 2.10, .70), 'prop_shelves_02': (1.30, .45, 1.95),
         'prop_cs_bin_02': (.35, .35, .60), 'v_res_tre_laundrybasket': (.45, .45, .60), 'prop_washer_02': (.65, .65, .95), 'prop_plant_int_03a': (.45, .45, 1.30), 'prop_till_02': (.40, .40, .30)}
each = lambda k: layout[k] if isinstance(layout[k], list) else [layout[k]]
furniture = []   # key, prop, offset, room, name used in Config.Furniture
def place(prop, q, room): furniture.append(dict(name='nz_salon_' + prop, room=room, **q))
def game(prop, q, room): furniture.append(dict(name=prop, room=room, **{**q, 'w': q['w'] % 360}))
for key, prop, o, room in [('basins', 'basin', (0, 0, 0, 0), 1 + 3), ('kiosk', 'kiosk', (0, 0, 0, 0), 1), ('colourShelf', 'shelf', (0, 0, 1.15, 0), 1), ('polishWall', 'shelf', (0, 0, 1.15, 0), 1), ('booth', 'ring_light', (0, 1.75, 0, 180), 1), ('dock', 'vac_dock', (0, 0, 0, 0), 3)]:
    for p in each(key): place(prop, off(p, *o), room)
for key, prop, o, room in [('chairs', 'v_ilev_hd_chair', (0, 0, 0, 180), 1), ('desks', 'apa_mp_h_din_chair_04', (0, .74, 0, 0), 1), ('desks', 'v_ret_ta_stool', (0, -.74, 0, 180), 1), ('beds', 'v_med_emptybed', (0, 0, 0, 180), 2), ('beds', 'v_ret_ta_stool', (.25, -1.48, 0, 0), 2), ('beds', 'v_med_trolley2', (.85, -.55, 0, 90), 2),
                           ('rack', 'prop_shelves_02', (0, 0, 0, 180), 3), ('bin', 'prop_cs_bin_02', (0, 0, 0, 180), 3)]:
    for p in each(key): game(prop, off(p, *o), room)
for c in layout['chairs']: game('v_med_trolley2', P(4.33, c['y'] + 1.0, 90), 1)
for y in (16.55, 17.25): game('prop_washer_02', P(5.12, y, 90), 3)
game('prop_shelves_02', P(9.12, 16.7, 270), 3); game('v_res_tre_laundrybasket', P(8.95, 15.0, 0), 3); game('v_res_tre_laundrybasket', P(-3.85, 14.80, 0), 2)
for x, y, r in ((-3.85, 18.45, 2), (1.15, 14.85, 4)): game('prop_plant_int_03a', P(x, y, 40, -.04), r)
for x, y, m, z in [(5.02, c['y'] - .82 + k * .1, m, z) for c in layout['chairs'] for k, (m, z) in enumerate((('v_ret_hd_prod2_', .14), ('v_ret_hd_prod4_', .11), ('v_ret_hd_prod1_', .03)))]: game(m, P(x, y, 90, 1.02 + z), 1)
for x, m, z in [(1.2 + k * .12, m, z) for k, (m, z) in enumerate((('v_ret_hd_prod2_', .14), ('v_ret_hd_prod2_', .14), ('v_ret_hd_prod4_', .11), ('v_ret_hd_prod4_', .11)))]: game(m, P(x, 18.85, 0, 1.31 + z), 4)
# The author's own dressing stays where it was, apart from what stands in a stylist's way
for m, x, y, z, w in studio.props():
    if m in ('prop_cs_nail_file', 'prop_toilet_soap_04', 'apa_mp_h_din_chair_04'): continue
    if m == 'apa_mp_h_lit_lamptable_14': x, y = -2.28, y - .06
    game(m, P(x, y, w, z), 1)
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
def soffit(r, z, top, w=.55, led='warm_glow'):
    """Lowered border round a ceiling with an LED strip hidden on its lip, washing the raised middle."""
    x0, x1, y0, y1 = r
    for a, b in (((x0, y0, z), (x1, y0 + w, top)), ((x0, y1 - w, z), (x1, y1, top)), ((x0, y0 + w, z), (x0 + w, y1 - w, top)), ((x1 - w, y0 + w, z), (x1, y1 - w, top))): B('plaster', a, b, .004)
    i = w - .05
    for a, b in (((x0 + i, y0 + w, z + .10), (x1 - i, y0 + w + .02, z + .14)), ((x0 + i, y1 - w - .02, z + .10), (x1 - i, y1 - w, z + .14)), ((x0 + w, y0 + w, z + .10), (x0 + w + .02, y1 - w, z + .14)), ((x1 - w - .02, y0 + w, z + .10), (x1 - w, y1 - w, z + .14))): B(led, a, b, 0)
def slats(axis, at, u0, u1, z0, z1, side, gap=.105, w=.07, d=.03, mat='walnut'):
    u = u0
    while u + w <= u1 + .001:
        lo, hi = sorted((at, at + side * d)); B(mat, *(((lo, u, z0), (hi, u + w, z1)) if axis == 'x' else ((u, lo, z0), (u + w, hi, z1))), .004); u += gap
def panelling(axis, at, u0, u1, side, n, z0=.20, z1=1.05):
    """Walnut wainscot on a wall: raised fields, a fine gold line and a cap rail."""
    def b(mat, a, c, lo, hi, d, bevel=0): p, q = sorted((at, at + side * d)); B(mat, *(((p, a, lo), (q, c, hi)) if axis == 'x' else ((a, p, lo), (c, q, hi))), bevel)
    b('walnut', u0, u1, z0, z1, .014); b('walnut', u0, u1, z1, z1 + .035, .036, .004); b('gold', u0, u1, z1 - .022, z1 - .014, .018)
    w = (u1 - u0) / n
    for i in range(n): b('walnut', u0 + i * w + .07, u0 + (i + 1) * w - .07, z0 + .07, z1 - .085, .026, .006)
def arch(x, y, w, z0, z1, side):
    """A tall mirror with a round top on a wall facing +/-X, and a glowing halo behind it."""
    r = w / 2; o = [(-r, z0), (r, z0)] + [(r * math.cos(a), z1 - r + r * math.sin(a)) for a in np.linspace(0, pi, 21)]
    for mat, grow, d0, d1 in (('warm_glow', .035, .012, .030), ('gold', .022, .030, .050), ('mirror', 0, .048, .053)):
        k = 1 + grow / r; bm = bmesh.new(); f = [[bm.verts.new((x + side * d, y + a * k, (z - (z0 + z1) / 2) * (1 + grow * 2 / (z1 - z0)) + (z0 + z1) / 2)) for a, z in o] for d in (d0, d1)]
        bm.faces.new(f[1]); bm.faces.new(f[0][::-1])
        for i in range(len(o)): j = (i + 1) % len(o); bm.faces.new((f[0][i], f[0][j], f[1][j], f[1][i]))
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces); add(bm, mat)
def door_trim(r, y0, y1): frame('charcoal', r, y0, y1, .05, False)

def cut(bm, y, holes, deep=.06):
    """Opens holes (x0, x1, z0, z1) in whatever lies on the plane at y."""
    for x0, x1, z0, z1 in holes:
        for co, no in (((x0, 0, 0), (1, 0, 0)), ((x1, 0, 0), (1, 0, 0)), ((0, 0, z1), (0, 0, 1))):
            near = [f for f in bm.faces if all(abs(v.co.y - y) < deep for v in f.verts)]
            bmesh.ops.bisect_plane(bm, geom=near + list({e for f in near for e in f.edges}) + list({v for f in near for v in f.verts}), plane_co=co, plane_no=no, dist=1e-4)
        gone = [f for f in bm.faces if all(abs(v.co.y - y) < deep for v in f.verts) and x0 < f.calc_center_median().x < x1 and f.calc_center_median().z < z1]
        bmesh.ops.delete(bm, geom=gone, context='FACES')
OPEN = [SUITE, WASH]
def resurface(f, tex, glow, lo, hi, k):
    """New material for a piece of the studio, or None when it makes way."""
    c, size = (lo + hi) / 2, hi - lo
    if tex in ('nails1', 'nails2', 'nails3', 'nails4', 'tl_V_Hairdresser_chair', 'tl_v_hairdresser_lampshade'): return None
    if f == 'nailstu_detail' and tex in ('wall2', 'beams'): return None                                         # raised lettering
    if tex == 'tl_V_Hairdresser_wood_beams':
        if size[2] > .8 and lo[2] > 1.5 and (hi[0] < -2.5 and lo[1] > 5 or lo[1] > 4.7 and hi[1] < 4.83): return None   # picture frames
        return 'walnut'
    if tex == 'tl_V_Hairdresser_wood_floor': return 'gold' if hi[2] < .1 else 'walnut'         # strips where the wood floor meets the tiles
    if tex == 'Prop_bath_towels': return None if c[1] < 7.45 else ('plastic_white', 'accent', 'plastic_white')[k % 3]
    if tex == 'tl_V_Michael_spotlamps': return None if hi[2] < 3 else 'warm_glow' if glow else 'charcoal'
    if tex == 'wall1' and hi[2] < .3: return 'charcoal'                                                          # skirting
    if tex == 'desk': return 'stone' if size[2] < .1 else 'walnut'
    return {'floor': 'oak', 'granite': 'terrazzo', 'glass': 'pane', 'beams': 'charcoal', 'tl_V_Hairdresser_wood_black': 'charcoal', 'tl_V_Hairdresser_wood_cabinets': 'walnut', 'tl_V_Jewel2_aircon': 'charcoal', 'metal_chrome_01b_dm': 'gold', 'Plastic_Black_01_DM': 'charcoal', 'tl_V_Hairdresser_magazines': 'plastic_white'}.get(tex, 'plaster')
KEPT = []
def original():
    """The studio itself, resurfaced, and cut finely enough to carry soft shading in its corners."""
    for k, (_f, tex, glow, v, ix) in enumerate(studio.pieces()):
        lo, hi = v.min(0), v.max(0); mat = resurface(_f, tex, glow, lo, hi, k)
        KEPT.append((tex, mat, len(ix)))
        if not mat: continue
        if mat == 'gold' and hi[2] < .1: v = v + (0, 0, .002)       # on the floor, not in it
        bm = bmesh.new(); vs = [bm.verts.new(p) for p in v]
        for t in ix:
            try: bm.faces.new([vs[i] for i in t])
            except ValueError: pass                 # the same face twice
        if tex == 'tl_V_Hairdresser_wood_beams' and hi[2] < .75:     # the side tables were modelled without an inside
            g = bmesh.ops.duplicate(bm, geom=bm.faces[:]); bmesh.ops.reverse_faces(bm, faces=[f for f in g['geom'] if isinstance(f, bmesh.types.BMFace)])
        bm.normal_update()
        if hi[1] > 14.15: cut(bm, 14.22, OPEN)
        if (hi - lo).max() > 1.6 and mat in ('plaster', 'terrazzo', 'oak'):
            for a in range(3):
                for q in np.arange(math.ceil(lo[a] / .8) * .8, hi[a], .8): bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=[q if i == a else 0 for i in range(3)], plane_no=[float(i == a) for i in range(3)], dist=1e-4)
        if len(bm.faces): add(bm, mat)
        else: bm.free()
def bottles(at, seq, step, axis=1):
    for i, m in enumerate(seq): p = list(at); p[axis] += i * step; lathe(m, [(0, 0), (.028, 0), (.030, .01), (.030, .12), (.012, .15), (.012, .17), (0, .17)], p, n=16)
def fittings():
    # cove light around the front ceiling, and along the raised ceiling in the main room
    soffit((F[0], F[1], F[2], 4.80), 3.72, HF, .45)
    B('warm_glow', (1.748, 7.45, 3.29), (1.768, 12.95, 3.33), 0)
    # retail: the studio's own counter and shelf, lit, with a slatted back
    slats('x', F[0], .42, 4.0, 1.70, 2.75, 1); B('gold_glow', (F[0] + .032, .42, 2.75), (F[0] + .045, 4.0, 2.762), 0); B('warm_glow', (F[0] + .02, .45, 1.60), (F[0] + .04, 4.0, 1.612), 0)
    for y in (1.3, 2.4, 3.5): tube('metal', [(-4.7, y, 3.72), (-4.7, y, 2.42)], .004, 6); lathe('gold', [(.012, .17), (.02, .16), (.02, .13), (.012, .12)], (-4.7, y, 2.28), n=14); lathe('warm_glow', [(0, 0), (.05, .012), (.072, .06), (.05, .11), (.014, .13), (0, .13)], (-4.7, y, 2.27), n=20)
    # nail machine corner and lounge
    slats('x', H[0], 5.45, 6.75, .20, 2.55, 1); B('gold_glow', (H[0] + .02, 5.45, 2.55), (H[0] + .035, 6.75, 2.562), 0)
    B('rug', (3.35, .55, .001), (5.8, 4.45, .012), .004); B('gold_glow', (1.80, 4.808, 3.36), (4.63, 4.818, 3.372), 0); B('gold_glow', (-2.49, 4.808, 3.36), (-1.17, 4.818, 3.372), 0)
    panelling('x', F[1], .45, 4.40, -1, 4); panelling('x', H[0], 12.25, 14.10, 1, 2)
    # styling counter: the studio's cabinets, with backlit mirrors, a tiled splashback and light under the uppers
    B('tile', (5.375, 7.50, 1.025), (5.388, 13.03, 2.165), 0); B('warm_glow', (4.80, 7.52, 2.155), (4.82, 13.0, 2.167), 0); B('gold_glow', (4.700, 7.46, .902), (4.708, 13.02, .912), 0)
    for i, c in enumerate(layout['chairs']): arch(5.373, c['y'], .94, 1.07, 2.10, -1)
    # reveal booth: curved velvet backdrop between two glowing edges, round stage
    n = 14; pts = [(4.665 - .28 * abs(math.cos(pi * i / n)) ** 3, 5.22 + 2.06 * i / n) for i in range(n + 1)]
    for (x0, y0), (x1, y1) in zip(pts, pts[1:]): bm = bmesh.new(); bm.faces.new([bm.verts.new(p) for p in ((x0, y0, .02), (x0, y0, 2.9), (x1, y1, 2.9), (x1, y1, .02))]); bmesh.ops.subdivide_edges(bm, edges=bm.edges[:], cuts=2, use_grid_fill=True); bm.normal_update(); [f.normal_flip() for f in bm.faces if f.normal.x > 0]; add(bm, 'velvet')
    for y in (5.205, 7.295): B('warm_glow', (4.36, y - .012, .06), (4.39, y + .012, 2.85), 0)
    for y, s in ((5.22, 1), (7.28, -1)): B('charcoal', *sorted_box((4.40, y - s * .025, 0), (4.71, y, 2.9)), .003)
    lathe('oak', [(0, .04), (.70, .04), (.72, .035), (.72, 0)], (3.80, 6.25, 0), n=44); lathe('gold_glow', [(.722, .010), (.726, .012), (.726, .018), (.722, .020)], (3.80, 6.25, 0), n=44)
    # manicure side: slats behind the polish shelf
    slats('x', H[0], 7.3, 12.1, .20, 2.55, 1); B('gold_glow', (H[0] + .02, 7.3, 2.55), (H[0] + .035, 12.07, 2.562), 0)
    # colour bar: counter below the pigment shelf, backlit clay panel around it
    y = H[3]; B('clay', (-.46, y - .03, .20), (1.26, y, 2.75), .004); B('walnut', (-.40, y - .46, 0), (1.20, y - .03, .80), .008); B('stone', (-.43, y - .50, .80), (1.23, y - .03, .84), .006); B('gold_glow', (-.38, y - .482, .786), (1.18, y - .47, .794), 0)
    for x in (-.44, 1.24): B('warm_glow', (x - .01, y - .038, .95), (x + .01, y - .03, 2.70), 0)
    lathe('metal', [(0, 0), (.12, 0), (.13, .012), (.125, .012), (.11, 0), (0, .004)], (.98, y - .27, .841), n=26)
    for r in (SUITE, WASH):   # lined openings in the back wall
        frame('charcoal', r, y - .02, T[2] + .02, .05, False)
def sorted_box(a, b): return tuple(map(min, a, b)), tuple(map(max, a, b))
def room(r, h, floor, walls, holes_front=(), holes_x0=(), holes_x1=()):
    """An added room, seen from inside. walls: materials of front, back, left and right."""
    plane(floor, 'z', 0, (r[0], r[1]), (r[2], r[3]), 1); plane('plaster', 'z', h, (r[0], r[1]), (r[2], r[3]), -1)
    plane(walls[0], 'y', r[2], (r[0], r[1]), (0, h), 1, holes_front); plane(walls[1], 'y', r[3], (r[0], r[1]), (0, h), -1)
    plane(walls[2], 'x', r[0], (r[2], r[3]), (0, h), 1, holes_x0); plane(walls[3], 'x', r[1], (r[2], r[3]), (0, h), -1, holes_x1)
def wash():
    room(W, HW, 'terrazzo', ('plaster', 'plaster', 'plaster', 'plaster'), [WASH], (), [STOCK]); plane('terrazzo', 'z', -.001, (WASH[0], WASH[1]), (H[3] - .02, W[2] + .02), 1); soffit(W, 2.72, HW, .40)
    B('tile', (W[0], W[3] - .04, 0), (W[1], W[3], 2.10), 0); B('gold', (W[0], W[3] - .045, 2.10), (W[1], W[3], 2.115), 0)
    for x, s in ((W[0], 1), (W[1], -1)): B('tile', *sorted_box((x, 16.4, 0), (x + s * .04, W[3] - .04, 2.10)), 0); B('gold', *sorted_box((x, 16.4, 2.10), (x + s * .045, W[3] - .045, 2.115)), 0)
    B('walnut', (1.0, W[3] - .26, 1.28), (4.3, W[3] - .04, 1.31), .004); B('warm_glow', (1.05, W[3] - .06, 1.262), (4.25, W[3] - .045, 1.276), 0)
    for k in range(5): cushion('plastic_white' if k % 2 else 'accent', (.34, .19, .062), (2.6, W[3] - .15, 1.342 + k * .058))
    for x in (1.9, 3.3): lamp(x, 16.6, 2.93)
    x0, x1 = W[1] - .02, K[0] + .02; a, b, _z, t = STOCK
    B('charcoal', (x0, a, 0), (x1, a + .05, t)); B('charcoal', (x0, b - .05, 0), (x1, b, t)); B('charcoal', (x0, a + .05, t - .05), (x1, b - .05, t)); plane('charcoal', 'z', .001, (W[1], K[0]), (a, b), 1)
def lamp(x, y, z): lathe('walnut', [(0, .02), (.36, .02), (.37, .012), (.37, 0), (.355, 0), (.355, .015)], (x, y, z), n=36); lathe('warm_glow', [(0, .002), (.36, .002), (.36, .010), (0, .010)], (x, y, z), n=36)
def suite():
    room(T, HT, 'oak', ('clay', 'plaster', 'plaster', 'clay'), [SUITE]); plane('oak', 'z', -.001, (SUITE[0], SUITE[1]), (H[3] - .02, T[2] + .02), 1)
    soffit(T, 2.72, HT, .42); slats('y', T[3], T[0] + .1, T[1] - .1, .09, 1.45, -1); B('walnut', (T[0] + .1, T[3] - .16, 1.45), (T[1] - .1, T[3], 1.48), .004); B('warm_glow', (T[0] + .15, T[3] - .035, 1.484), (T[1] - .15, T[3] - .02, 1.496), 0)
    bottles((-3.6, T[3] - .08, 1.48), ('gold', 'plastic_white', 'accent'), .14, 0); bottles((-1.8, T[3] - .08, 1.48), ('accent', 'gold'), .14, 0); bottles((.1, T[3] - .08, 1.48), ('plastic_white', 'gold'), .14, 0)
    for b in layout['beds']: lamp(b['x'], 17.7, 2.93)
    panelling('x', T[0], 14.45, 18.80, 1, 4, 0)
    B('stone', (T[1] - .50, 14.45, .82), (T[1], 15.55, .85), .005); B('walnut', (T[1] - .45, 14.45, .09), (T[1], 15.51, .82), .006); lathe('ceramic', [(0, .85), (.13, .851), (.17, .90), (.175, .95), (.165, .95), (.12, .875), (0, .87)], (T[1] - .25, 15.0, 0), n=28); tube('gold', [(T[1] - .06, 15.0, .85), (T[1] - .06, 15.0, 1.10), (T[1] - .11, 15.0, 1.13), (T[1] - .18, 15.0, 1.10)], .009, 10)
def stock():
    room(K, HK, 'charcoal', ('plaster',) * 4, (), [STOCK])
    for x in (6.0, 8.1): B('charcoal', (x - .06, 15.4, HK - .06), (x + .06, 18.2, HK), .004); B('warm_glow', (x - .045, 15.42, HK - .064), (x + .045, 18.18, HK - .059), 0)

def picture(mat, x0, x1, z0, z1, wall, face, rail, side):
    """A framed picture facing the street, closed all round so that it hides what hangs behind it.
    wall and face are its back and front; rail is the frame's width at the sides and at top and bottom."""
    a, b = rail
    B('charcoal', (x0 + .01, face + .012, z0 + .01), (x1 - .01, wall, z1 - .01), 0)
    plane(mat, 'y', face, (x0 + a, x1 - a), (z0 + b, z1 - b), -1, step=9)
    for p, q in (((x0, z0), (x0 + a, z1)), ((x1 - a, z0), (x1, z1)), ((x0 + a, z0), (x1 - a, z0 + b)), ((x0 + a, z1 - b), (x1 - a, z1))): B('gold', (p[0], face - side, p[1]), (q[0], face + .03, q[1]), .008)
def front():
    """The shop's own sign and posters, over the ones that are part of the game's building.
    Measured there: board and lettering x -3.279 to 3.142, z 4.168 to 6.870, out to y -3.327;
    posters x -6.077 to -4.570 and 4.367 to 5.875, z .908 to 3.191, out to y -.647."""
    picture('front_sign', -3.38, 3.24, 4.035, 7.005, -3.10, -3.42, (.09, .0745), .035)
    for a, b in (((-3.41, -3.135, 4.005), (3.27, -3.105, 7.035)),): B('front_glow', a, b, 0)      # a warm line round the sign, against the wall
    for mat, x in (('front_hair', -5.3235), ('front_nails', 5.121)): picture(mat, x - .785, x + .785, .885, 3.215, -.39, -.70, (.05, .0625), .02)

# --- collision: solid boxes. m = material index, r = room -------------------------------------
boxes = []
def C(a, b, r, m=1): boxes.append(dict(a=a, b=b, r=r, m=m))
def wall_y(x0, x1, y0, y1, h, holes, r, m=101):
    x = x0
    for a, b, c, d in sorted(holes):
        if a > x: C((x, y0, 0), (a, y1, h), r, m)
        C((a, y0, d), (b, y1, h), r, m); x = b
    if x < x1: C((x, y0, 0), (x1, y1, h), r, m)
def wall_x(x0, x1, y0, y1, h, hole, r):
    a, b, _, t = hole; C((x0, y0, 0), (x1, a, h), r); C((x0, a, t), (x1, b, h), r); C((x0, b, 0), (x1, y1, h), r)
# The studio's own collision stays as it is, apart from the two openings in its back wall
shell_tris = []
bm = bmesh.new(); kind = bm.faces.layers.int.new('m')
for m, t in studio.collision(): f = bm.faces.new([bm.verts.new(p) for p in t]); f[kind] = m
cut(bm, H[3], OPEN, .03); bmesh.ops.triangulate(bm, faces=bm.faces[:])
for f in bm.faces: shell_tris.append(dict(m=f[kind], r=1, v=[[round(c, 4) for c in v.co] for v in f.verts]))
bm.free()
# Solid things it did not have: screens, counters, booth
C((1.77, 4.82, 0), (4.66, 5.11, 3.39), 1, 70); C((-2.52, 4.82, 0), (-1.14, 5.10, 3.39), 1, 70)
C((4.71, 7.45, 0), (H[1], 13.03, 1.02), 1, 70); C((4.75, 7.45, 2.17), (H[1], 13.03, 3.18), 1, 70); C((4.71, 5.10, 0), (H[1], 7.45, 3.18), 1, 70); C((4.71, 13.03, 0), (H[1], H[3], 3.18), 1, 70)
C((F[0], .30, 0), (-4.82, 4.82, 1.13), 1, 70); C((F[0], .30, 1.62), (-5.19, 4.82, 1.67), 1, 70)
C((4.38, 5.19, 0), (4.71, 7.31, 2.9), 1, 100); C((-.43, H[3] - .50, 0), (1.23, H[3], .84), 1, 70)
for d in layout['desks']: C((-2.48, d['y'] - .31, .74), (-.72, d['y'] + .31, .80), 1, 70); [C((x, d['y'] - .28, 0), (x + .34, d['y'] + .27, .76), 1, 70) for x in (-2.45, -1.10)]
# The rooms behind
C((T[0], H[3], -.3), (.65, T[3], 0), 2, 70); C((.65, H[3], -.3), (4.65, W[3], 0), 4, 14); C((4.65, H[3], -.3), (K[1], K[3], 0), 3, 1)
C((T[0], T[2], HT), (T[1], T[3], HT + .2), 2, 101); C((W[0], W[2], HW), (W[1], W[3], HW + .2), 4, 101); C((K[0], K[2], HK), (K[1], K[3], HK + .2), 3, 101)
wall_y(T[0], .65, H[3], T[2], HT, [SUITE], 2, 1); wall_y(.65, W[1], H[3], W[2], HW, [WASH], 4, 1); C((W[1], H[3], 0), (K[1], K[2], HK), 3)
C((T[0] - .15, T[2], 0), (T[0], T[3], HT), 2); C((T[1], T[2], 0), (W[0], T[3], HT), 2); wall_x(W[1], K[0], W[2], W[3], HW, STOCK, 4); C((K[1], K[2], 0), (K[1] + .15, K[3], HK), 3)
for r, h, i in ((T, HT, 2), (W, HW, 4), (K, HK, 3)): C((r[0], r[3], 0), (r[1], r[3] + .15, h), i)
C((T[1] - .50, 14.45, 0), (T[1], 15.55, .85), 2, 70)

# --- rooms and portals. A portal's corners wind so (c1-c0) x (c2-c0) points from `a` to `b` -------
def portal(r, y, a, b, attach=()):
    x0, x1, z0, z1 = r; c = [(x0, y, z0), (x1, y, z0), (x1, y, z1), (x0, y, z1)]     # normal -Y
    return dict(a=a, b=b, attach=list(attach), c=c if b == 0 else c[::-1])
MID = (H[3] + T[2]) / 2
rooms = [dict(name='limbo', lo=(-6.0, -.5, -.5), hi=(9.8, 19.4, 4.3), tc='', flags=0), dict(name='salon_floor', lo=(F[0], 0, 0), hi=(F[1], MID, HF), tc='int_barber1', flags=96),
         dict(name='salon_suite', lo=(T[0], MID, 0), hi=(.65, T[3], HT), tc='int_barber1', flags=96 | 4 | 8), dict(name='salon_stock', lo=(4.65, MID, 0), hi=(K[1], K[3], HK), tc='int_barber1', flags=96 | 4 | 8), dict(name='salon_wash', lo=(.65, MID, 0), hi=(4.65, W[3], HW), tc='int_barber1', flags=96 | 4 | 8)]
# The three shopfront portals are the studio's own, corner for corner; the rest lead into the added rooms
door, *panes = studio.portals()
sx, (y0, y1, z0, z1) = 4.65, STOCK
portals = [dict(a=1, b=0, attach=['door'], c=door)] + [dict(a=1, b=0, attach=[], c=c) for c in panes] + [portal(SUITE, MID, 1, 2), portal(WASH, MID, 1, 4), dict(a=4, b=3, attach=[], c=[(sx, y0, z0), (sx, y1, z0), (sx, y1, z1), (sx, y0, z1)])]
# x, y, z, strength, reach, colour
WARM, SOFT, GLOW = (255, 214, 170), (255, 232, 206), (255, 178, 104)   # room light, light on hands and faces, accents
lights = {'int_studio': [(x, y, 3.3, 3.8, 5.0, WARM) for x, y in ((-3.6, 1.7), (-3.6, 3.6), (0, 2.6), (3.6, 1.7), (3.6, 3.6), (.7, 6.0), (.7, 8.6), (.7, 11.4))] + [(x, y, 2.9, 3.0, 4.0, WARM) for x in (-1.6, 3.4) for y in (8.2, 10.2, 12.4)],
          'int_fittings': [(5.0, c['y'], 1.75, 2.0, 2.0, SOFT) for c in layout['chairs']] + [(.4, 13.7, 1.9, 2.0, 2.0, SOFT), (2.6, 6.25, 1.7, 3.0, 3.0, SOFT), (-2.2, 9.65, 1.9, 1.8, 2.2, SOFT), (-2.1, 6.1, 2.3, 1.6, 2.2, GLOW), (-4.7, 2.4, 2.2, 2.2, 2.8, WARM)],
          'int_wash': [(x, 16.6, 2.5, 2.8, 3.6, WARM) for x in (1.9, 3.3)] + [(2.6, 18.6, 1.5, 1.2, 2.2, WARM)],
          'int_suite': [(b['x'], 17.4, 2.5, 2.6, 3.6, WARM) for b in layout['beds']] + [(-3.9, 17.0, .4, .8, 1.8, GLOW)], 'int_stock': [(6.0, 16.8, 2.5, 3.2, 4.2, SOFT), (8.1, 16.8, 2.5, 3.2, 4.2, SOFT)]}
PARTS = [('int_studio', original, 1), ('int_fittings', fittings, 1), ('int_suite', suite, 2), ('int_stock', stock, 3), ('int_wash', wash, 4)]

if __name__ == '__main__':
    out = {}
    for name, fn, _ in PARTS:
        r = build(name, dict(fn=fn, lod=120, col=None, flags='mlo'), (0, 0, 0), reach=1.0, mlo=True); out[name] = r['tris']['high']
    build('front', dict(fn=front, lod=200, col=None, flags='map'), (0, 0, 0), reach=1.0, mlo=True)   # on the building, not in the interior
    (HERE / 'mlo.json').write_text(json.dumps(dict(layout=layout, furniture=furniture, boxes=boxes, sizes=SIZES, floors=[(F[0], 0, F[1], 5.0), (H[0], 4.9, H[1], H[3])], rooms=rooms, portals=portals, lights=lights, parts=[[n, r] for n, _, r in PARTS], outside=['front']), indent=0))
    bpy.ops.wm.save_as_mainfile(filepath=str(HERE / 'nz_salon_mlo.blend'), compress=True); (HERE / 'attached/collision.json').write_text(json.dumps(shell_tris))
    kept, gone = sum(n for _, m, n in KEPT if m), sum(n for _, m, n in KEPT if not m); print('built', out, f'| studio triangles kept {kept}, replaced {gone}')
