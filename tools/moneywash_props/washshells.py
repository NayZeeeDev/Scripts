"""The two interiors. Positions match Config.Shells in config/ops.lua of the script."""
import math
from props import CONCRETE, prop
from shells import DOOR_H, DOOR_W, _frame, _sign, _stripe, _paint, _tray
import textures as T
import numpy as np

TXD = 'nzmw_shells_txd'
SMALL = dict(w=12.0, d=9.0, h=3.4, door=-1.5, bays=4)
LARGE = dict(w=22.0, d=16.0, h=7.0, door=0.0, bays=5)


def lamp(b, x, y, z, H, L=1.3, w=.16, axis='x', haze=1.5):
    """Linear LED high bay: finned housing, two light bars behind ribbed covers, steel cables, a breath of dust below."""
    s = (lambda a, c, h: (a, c, h)) if axis == 'x' else (lambda a, c, h: (c, a, h))
    at = lambda a, c, h: (x + s(a, c, 0)[0], y + s(a, c, 0)[1], z + h)  # noqa: E731
    b.box('s_steel', at(0, 0, .030), s(L, w + .04, .030), .006); b.box('s_dark', at(0, 0, .075), s(L * .34, w * .66, .060), .008)
    for q in range(int(L / .045)): b.box('s_steel', at(-L / 2 + .03 + q * .045, 0, .054), s(.004, w + .02, .022))
    for e in (-1, 1):
        b.box('s_light', at(0, e * w * .24, .010), s(L - .07, w * .34, .014), skip='u'); b.box('s_dark', at(e * (L / 2 - .008), 0, .022), s(.020, w + .05, .052), .004)
        b.cyl('s_steel', at(e * L * .36, 0, (.04 + H - z) / 2), .0028, max(.02, H - z - .04), 'z', 6, caps=''); b.cyl('s_steel', at(e * L * .36, 0, .052), .010, .016, 'z', 10)
    b.box('s_dark', at(0, 0, .012), s(L - .06, .012, .022), .002)
    if haze:                                                               # soft cards that cross each other
        for c, k in ((0, 0), (0, 1)):
            hw, d = (L / 2, w * .5), min(haze, z * .55)
            for sg in (1, -1):
                if k == 0: q = [at(-hw[0] - .35, 0, -d), at(hw[0] + .35, 0, -d), at(hw[0], 0, 0), at(-hw[0], 0, 0)]
                else: q = [at(0, -.55, -d), at(0, .55, -d), at(0, hw[1], 0), at(0, -hw[1], 0)]
                u = [(0, 1), (1, 1), (1, 0), (0, 0)]; b.poly('s_haze', q[::sg], u[::sg])


def flat(b, mat, x, y, w, d, z=.004, turn=0, uv=None):
    """Something that lies on the floor. turn = where the dirty edge (v = 1) points: 0 -Y, 90 +X, 180 +Y, 270 -X"""
    c = {0: 0, 90: 1, 180: 2, 270: 3}[turn]; P = [(x - w / 2, y - d / 2, z), (x + w / 2, y - d / 2, z), (x + w / 2, y + d / 2, z), (x - w / 2, y + d / 2, z)]
    L = (w if turn in (0, 180) else d) / b.mats[mat]['tile']; b.poly(mat, P[c:] + P[:c], uv or [(0, 1), (L, 1), (L, 0), (0, 0)])


def bay(b, x, y, w, d, mat='s_hazard', t=.085):
    """Painted frame around a machine bay, worn where people walk."""
    for s in (-1, 1): _stripe(b, mat, x, y + s * d / 2, w + t, t, .0045); _stripe(b, mat, x + s * w / 2, y, t, d - t, .0045)


def conduit(b, pts, r=.0125, boxes=(), out=(0, 0, 0)):
    """Steel conduit with couplings, straps and junction boxes."""
    b.tube('s_steel', pts, r, 10)
    for p, q in zip(pts, pts[1:]):
        p, q = np.asarray(p, float), np.asarray(q, float); L = np.linalg.norm(q - p); ax = 'xyz'[int(np.argmax(np.abs(q - p)))]
        for k in range(1, int(L / 1.5) + 1):
            c = p + (q - p) * k * 1.5 / L
            if k * 1.5 < L - .1: b.cyl('s_steel', c, r * 1.35, .045, ax, 10)
    for c in boxes: b.box('s_steel', c, tuple(.05 if v else .11 for v in out), .006); b.box('s_steel', tuple(np.add(c, np.multiply(out, .028))), tuple(.006 if v else .100 for v in out), .003); b.box('s_dark', tuple(np.add(c, np.multiply(out, .0315))), tuple(.002 if v else .008 for v in out))


def room(b, S):
    W, D, H, t, o, dx = S['w'], S['d'], S['h'], .30, .50, S['door']
    b.colour = (140, 255, 255, 255)
    X, Y = W / 2, D / 2
    b.sub = .55
    b.box('epoxy', (0, 0, -t / 2), (W + 2 * o + 1, D + 2 * o + 1, t), skip='d')
    b.box('ceiling', (0, 0, H + t / 2), (W + 2 * o + 1, D + 2 * o + 1, t), skip='u')
    zc, zh = H / 2, H + .4
    for s in (-1, 1):
        b.box('brick', (s * (X + t / 2), 0, zc), (t, D + 2 * o, zh), skip='ud')
    b.box('brick', (0, Y + t / 2, zc), (W + 2 * o, t, zh), skip='ud')
    l0, l1 = -X - o, dx - DOOR_W / 2
    r0, r1 = dx + DOOR_W / 2, X + o
    for a, e in ((l0, l1), (r0, r1)):
        b.box('brick', ((a + e) / 2, -Y - t / 2, zc), (e - a, t, zh), skip='ud')
    b.box('brick', (dx, -Y - t / 2, (H + .2 + DOOR_H) / 2), (DOOR_W + .02, t, H + .2 - DOOR_H), skip='u')
    b.sub = 0
    g = o + .35                                                             # second skin: no daylight through a seam
    for (x0, y0), (x1, y1) in ([(-X - g, -Y - g), (X + g, -Y - g)], [(X + g, -Y - g), (X + g, Y + g)], [(X + g, Y + g), (-X - g, Y + g)], [(-X - g, Y + g), (-X - g, -Y - g)]):
        b.poly('s_dark', [(x1, y1, -.6), (x0, y0, -.6), (x0, y0, H + .6), (x1, y1, H + .6)])
    b.poly('s_dark', [(-X - g, -Y - g, -.6), (X + g, -Y - g, -.6), (X + g, Y + g, -.6), (-X - g, Y + g, -.6)])
    b.poly('s_dark', [(-X - g, Y + g, H + .6), (X + g, Y + g, H + .6), (X + g, -Y - g, H + .6), (-X - g, -Y - g, H + .6)])
    # door
    b.box('s_door', (dx, -Y - .12, DOOR_H / 2), (DOOR_W + .04, .08, DOOR_H + .02), .006)
    _frame(b, dx, 0, DOOR_W, DOOR_H, -Y + .02)
    b.box('s_steel', (dx, -Y - .055, 1.02), (DOOR_W - .22, .035, .06), .008)
    b.box('s_steel', (dx + DOOR_W / 2 - .13, -Y - .05, 1.02), (.10, .06, .14), .01)
    b.box('s_dark', (dx, -Y + .045, DOOR_H + .30), (.52, .07, .27), .008)
    b.poly('s_exit', [(dx + .24, -Y + .082, DOOR_H + .18), (dx - .24, -Y + .082, DOOR_H + .18), (dx - .24, -Y + .082, DOOR_H + .42), (dx + .24, -Y + .082, DOOR_H + .42)], [(0, 1), (1, 1), (1, 0), (0, 0)])
    # dark dado, rail and skirting
    ph = 1.1
    runs = [('x', s, 0, D) for s in (-1, 1)] + [('y', 1, 0, W), ('y', -1, (-X + dx - DOOR_W / 2 - .08) / 2, dx - DOOR_W / 2 - .08 + X), ('y', -1, (X + dx + DOOR_W / 2 + .08) / 2, X - dx - DOOR_W / 2 - .08)]
    for ax, s, mid, L in runs:
        def at(depth, thick, h, z, mat, bev=0.0):
            off = s * ((X if ax == 'x' else Y) - depth - thick / 2)
            b.box(mat, (off, mid, z) if ax == 'x' else (mid, off, z), (thick, L, h) if ax == 'x' else (L, thick, h), bev)
        b.sub = .5; at(-.02, .035, ph, ph / 2, 's_dark'); b.sub = 0
        nrm = -s; n = max(1, round(L / 1.25))                                  # sheet joints with bolted cover strips
        for k in range(n + 1):
            v = mid - L / 2 + .06 + k * (L - .12) / n; off = s * ((X if ax == 'x' else Y) - .0185)
            b.box('s_steel', (off, v, ph / 2 + .02) if ax == 'x' else (v, off, ph / 2 + .02), (.007, .055, ph - .16) if ax == 'x' else (.055, .007, ph - .16), .0025)
            for z in (.16, .40, .64, .88, 1.03): b.nut('s_steel', (off + nrm * .006, v, z) if ax == 'x' else (v, off + nrm * .006, z), .0095, .008, 'x' if ax == 'x' else 'y')
        # salt out of the damp brick above, dirt on the sheet and on the floor in front of it
        q = lambda d, z0, z1, a0, a1: ([(s * (X - d), a0, z0), (s * (X - d), a1, z0), (s * (X - d), a1, z1), (s * (X - d), a0, z1)] if ax == 'x' else [(a0, s * (Y - d), z0), (a1, s * (Y - d), z0), (a1, s * (Y - d), z1), (a0, s * (Y - d), z1)])  # noqa: E731,B023
        def put(mat, d, z0, z1, m0):  # noqa: E301
            P, l0 = q(d, z0, z1, mid - L / 2, mid + L / 2), L / b.mats[mat]['tile']; U = [(m0, 1), (m0 + l0, 1), (m0 + l0, 0), (m0, 0)]
            if (ax == 'x') == (s > 0): P, U = P[::-1], U[::-1]
            b.poly(mat, P, U)
        put('s_salt', .0030, ph + .05, min(H - .4, ph + 1.25), .3 * s + (.2 if ax == 'x' else 0)); put('s_dirt', .0170, .10, .62, .45 * s)
        if ax == 'x': flat(b, 's_dirt', s * (X - .32), mid, .62, L, .0035, 90 if s > 0 else 270)
        else: flat(b, 's_dirt', mid, s * (Y - .32), L, .62, .0035, 180 if s > 0 else 0)
        at(-.02, .055, .05, ph + .025, 's_steel', .006)
        at(-.02, .060, .10, .05, 's_dark', .008)
    # columns and roof beams
    nb, big = S['bays'], S is LARGE
    hb = .40 if big else .24
    for k in range(nb + 1):
        x = min(max(-X + k * W / nb, -X + .11), X - .11)
        b.box('s_dark', (x, 0, H - hb / 2), (.022, D, hb))
        for z in (H - .012, H - hb + .012):
            b.box('s_dark', (x, 0, z), (.16, D, .024))
        for s in (-1, 1):
            if s < 0 and abs(x - dx) < 1.1:
                continue
            b.box('s_dark', (x, s * (Y - .012), H / 2), (.16, .024, H), .004); b.box('s_dark', (x, s * (Y - .060), H / 2), (.014, .080, H)); b.box('s_dark', (x, s * (Y - .105), H / 2), (.16, .014, H), .004)
            b.box('s_dark', (x, s * (Y - .10), .010), (.30, .24, .020), .004)
            for q in (-1, 1): b.nut('s_steel', (x + q * .115, s * (Y - .17), .028), .015, .016)
            z0, d0 = H - hb, s * (Y - .112)                                  # gusset between column and beam
            b.poly('s_dark', [(x, d0, z0), (x, d0 - s * .34, z0), (x, d0, z0 - .34)]); b.poly('s_dark', [(x, d0, z0 - .34), (x, d0 - s * .34, z0), (x, d0, z0)])
            for q in range(3): b.nut('s_steel', (x + .010, d0 - s * (.05 + q * .09), z0 - .045), .012, .012, 'x'); b.nut('s_steel', (x - .010, d0 - s * (.05 + q * .09), z0 - .045), .012, .012, 'x'); [b.nut('s_steel', (x + e * .055, s * (Y - .118), z0 - .05 - q * .10), .012, .012, 'y') for e in (-1, 1)]
    # pipes and trays
    _tray(b, (-X, -Y * .55), (X, -Y * .55), H - hb - .10, .30)
    for q, (y, r) in enumerate(((-Y + .16, .055), (-Y + .32, .035))):
        b.cyl('duct' if q == 0 else 's_steel', (0, y, H - hb - .16 - q * .02), r, W, 'x', 14, caps='')
    b.box('duct', (0, 0, H - hb - .22), (W, .50, .34))
    n = int(W / 1.6)
    for k in range(1, n):
        b.box('s_steel', (-X + k * W / n, 0, H - hb - .22), (.03, .56, .40))
    # floor: door zone, a drain with a dark grid, worn corners
    for s in (-1, 1):
        _stripe(b, 's_line', dx + s * .85, -Y + .80, .08, 1.5)
    _stripe(b, 's_line', dx, -Y + 1.55, 1.78, .08)
    _stripe(b, 's_hazard', dx, -Y + .20, DOOR_W, .30, .006)
    r = T.rng(12)
    for px, py, pw in (((-3.7, 1.2, 1.5), (-1.4, 2.4, 1.1), (1.3, -1.3, .8)) if not big else ((-6.5, 1.0, 1.9), (-2.8, -4.2, 1.5), (3.9, .4, 1.3), (7.2, -5.2, 1.6), (.6, 5.0, 1.2))): flat(b, 's_puddle', px, py, pw * 1.25, pw, .0052, (0, 90, 180, 270)[int(r.integers(4))], [(0, 1), (1, 1), (1, 0), (0, 0)])
    gx = X - 1.0 if not big else X - 1.6
    _stripe(b, 's_dark', gx if not big else -gx, -Y * .35, .16, D * .45, .006)
    for sx in (-1, 1):
        for sy in (-1, 1):
            _paint(b, 'grime', sx * (X - .75), sy * (Y - .40), 1.5, .8, .004)
    _sign(b, 'fire', dx + 1.35, 1.75, .24, -Y + .045, 'b')
    _sign(b, 'ear', dx - 1.15, 1.75, .24, -Y + .045, 'b')


def board(b, x, y, z, w, h, face, kind):
    """Wall board. face: 'l' looks to -X, 'b' looks to -Y, 'f' looks to +Y."""
    rz = {'b': 0, 'l': -90, 'f': 180, 'r': 90}[face]
    with b.at(x, y, z, rz=rz):
        for s in (-1, 1):
            b.box('s_steel' if kind == 'plan' else 's_wood', (0, -.012, s * h / 2), (w + .04, .026, .04), .004)
            b.box('s_steel' if kind == 'plan' else 's_wood', (s * w / 2, -.012, 0), (.04, .026, h), .004)
        b.box('s_white' if kind == 'plan' else 'cork', (0, -.004, 0), (w, .010, h))
        P = lambda pts, mat, k=.0112: b.poly(mat, [(p[0], -k, p[1]) for p in pts])  # noqa: E731
        def sheet(cx, cz, sw, sh, a, mat='s_white', k=.0125):  # noqa: E301
            c, s_ = math.cos(a), math.sin(a)
            P([(cx + u * c - v * s_, cz + u * s_ + v * c) for u, v in ((-sw / 2, -sh / 2), (sw / 2, -sh / 2), (sw / 2, sh / 2), (-sw / 2, sh / 2))], mat, k)
        def line(p, q, r=.004, mat='s_door', k=.0136):  # noqa: E301
            dx, dz = q[0] - p[0], q[1] - p[1]
            L = math.hypot(dx, dz) or 1
            nx, nz = -dz / L * r, dx / L * r
            P([(p[0] - nx, p[1] - nz), (q[0] - nx, q[1] - nz), (q[0] + nx, q[1] + nz), (p[0] + nx, p[1] + nz)], mat, k)
        if kind == 'plan':                                                  # printed route map under a dry-erase sheet, pen tray with markers
            b.poly('s_map', [(-w * .485, -.0112, -h * .475), (w * .485, -.0112, -h * .475), (w * .485, -.0112, h * .475), (-w * .485, -.0112, h * .475)], [(0, 1), (1, 1), (1, 0), (0, 0)])
            b.box('s_steel', (0, -.045, -h / 2 - .012), (w * .55, .060, .010), .003); b.box('s_steel', (0, -.074, -h / 2 + .002), (w * .55, .004, .026), .001)
            for q, m in enumerate(('s_dark', 's_red', 's_teal')): b.cyl(m if m != 's_teal' else 's_door', (-w * .12 + q * .15, -.046, -h / 2 + .003), .0085, .125, 'x', 12)
            b.box('s_dark', (w * .20, -.046, -h / 2 + .010), (.11, .045, .030), .005)
            for sx in (-1, 1):
                for sz in (-1, 1): b.box('s_dark', (sx * w / 2, -.027, sz * h / 2), (.052, .006, .052), .003)
        else:
            for q, (u, v, sw, a, c) in enumerate(((-.33, .19, .25, .05, 0), (-.09, .25, .19, -.08, 1), (.15, .16, .27, .03, 2), (.37, .24, .16, -.10, 3), (-.29, -.21, .24, -.05, 4), (.01, -.19, .22, .07, 5), (.27, -.21, .25, -.03, 7), (.42, -.10, .13, .12, 6))):
                c_, s_ = math.cos(a), math.sin(a); cx, cz, k = u * w, v * h, .0113 + q * .0003; P4 = [(-sw / 2, -sw / 2), (sw / 2, -sw / 2), (sw / 2, sw / 2), (-sw / 2, sw / 2)]
                b.poly('s_notes', [(cx + e * c_ - f * s_, -k - (.006 if f < 0 else 0), cz + e * s_ + f * c_) for e, f in P4], [((c % 4 + e_) / 4, (c // 4 + f_) / 2) for e_, f_ in ((.01, .99), (.99, .99), (.99, .01), (.01, .01))])
                tx_, tz_ = cx - (sw * .42) * s_, cz + sw * .42 * c_; b.cyl('s_red' if q % 2 else 's_steel', (tx_, -.018, tz_), .0055, .014, 'y', 10); b.cyl('s_red' if q % 2 else 's_steel', (tx_, -.026, tz_), .0085, .004, 'y', 12)
            for p, q in (((-.33, .30), (.15, .27)), ((.15, .27), (.01, -.10)), ((.01, -.10), (.37, .31))): b.tube('s_red', [(p[0] * w, -.027, p[1] * h), (q[0] * w, -.027, q[1] * h)], .0014, 5, 1)


def desk(b, x, y, z0):
    """Manager desk, walnut laminate on a steel frame. 1.60 x 0.70, top 0.76 above its floor, back against the wall."""
    with b.at(x, y - .03, z0):
        b.box('s_walnut', (0, 0, .742), (1.596, .696, .036), .003)
        for s in (-1, 1): b.box('s_dark', (0, s * .349, .742), (1.60, .004, .034), .001); b.box('s_dark', (s * .799, 0, .742), (.004, .70, .034), .001)     # ABS edge band
        for s in (-1, 1):                                                   # welded square tube legs with levelling feet
            for t in (-1, 1): b.box('s_dark', (s * .765, t * .315, .372), (.045, .045, .704), .004); b.cyl('s_steel', (s * .765, t * .315, .010), .020, .020, 'z', 14)
            b.box('s_dark', (s * .765, 0, .700), (.040, .590, .040), .004); b.box('s_dark', (s * .765, 0, .110), (.030, .590, .030), .004)
        b.box('s_dark', (0, .315, .700), (1.49, .040, .040), .004); b.box('s_walnut', (-.10, .300, .52), (1.24, .016, .30), .002)
        for q in (-.40, .30): b.cyl('s_dark', (q, .245, .7606), .036, .0030, 'z', 28); b.cyl('s_steel', (q, .245, .7612), .030, .0024, 'z', 28); b.box('s_dark', (q, .262, .7628), (.030, .018, .0012))      # cable grommets
        b.tube('s_dark', [(-.40, .245, .74), (-.40, .262, .60), (-.36, .285, .30), (-.30, .330, .06)], .006, 8)
        b.box('s_dark', (.545, -.010, .455), (.400, .620, .500), .005)
        for q, (z, h) in enumerate(((.625, .140), (.475, .140), (.300, .190))):
            b.box('s_door' if False else 's_steel', (.545, -.324, z), (.384, .016, h - .008), .004); b.tube('s_steel', [(.485, -.332, z + .012), (.485, -.356, z + .012), (.605, -.356, z + .012), (.605, -.332, z + .012)], .0055, 10, 3); b.box('s_white', (.545, -.3335, z - .030), (.060, .0020, .022), .0008)
        b.cyl('s_steel', (.710, -.333, .668), .008, .006, 'y', 16)
        flat(b, 's_dirt', -.10, -.26, 1.0, .16, .7604, 0)
        for q in range(3):                                                  # letter trays with files
            z = .772 + q * .058; b.box('s_dark', (-.60, .10, z), (.27, .34, .004), .001); b.box('s_dark', (-.60, .268, z + .020), (.27, .004, .040), .001)
            for s in (-1, 1): b.box('s_dark', (-.60 + s * .133, .10, z + .015), (.004, .34, .030), .001)
            for e in range(3 - q): b.box(('s_white', 's_plastic', 's_white')[e], (-.60 + .004 * e, .085 - .006 * e, z + .005 + e * .005), (.215, .295, .0044))
        b.cyl('s_dark', (.66, .20, .810), .036, .100, 'z', 24, caps='b'); b.bore('s_dark', (.66, .20, .812), .033, .096, 'z', 24); b.ring('s_dark', (.66, .20, .860), .033, .036, 'z', 1, 24)
        for q, (dx, dy, m) in enumerate(((-.014, .008, 's_dark'), (.012, .014, 's_red'), (.010, -.013, 's_steel'), (-.010, -.015, 's_dark'))): b.tube(m, [(.66 + dx * .6, .20 + dy * .6, .768), (.66 + dx * 1.7, .20 + dy * 1.7, .905 + q * .006)], .0040, 8, 1, caps=True)


def office(b, x0, x1, y0, y1, z0, h, gap, side):
    """Brick office in the corner. gap = doorway (from, to); side 's': in the wall towards -Y, 'w': towards -X."""
    t = .16
    def seg(ax, c, a, e, z1, z2, mat='brick'):  # noqa: E301
        m, L = (a + e) / 2, e - a
        b.box(mat, (m, c, (z1 + z2) / 2) if ax == 'x' else (c, m, (z1 + z2) / 2), (L, t, z2 - z1) if ax == 'x' else (t, L, z2 - z1))
    for ax, c, a, e, has in (('x', y0, x0, x1, side == 's'), ('y', x0, y0, y1, side == 'w')):
        if has:
            seg(ax, c, a, gap[0], z0, z0 + h)
            seg(ax, c, gap[1], e, z0, z0 + h)
            seg(ax, c, gap[0], gap[1], z0 + 2.15, z0 + h)
            for q in gap:
                b.box('s_dark', (q, c, z0 + 1.08) if ax == 'x' else (c, q, z0 + 1.08), (.05, t + .05, 2.16) if ax == 'x' else (t + .05, .05, 2.16), .004)
        else:
            L = e - a
            w0, w1 = a + L * .22, a + L * .80                               # window to the hall
            seg(ax, c, a, w0, z0, z0 + h); seg(ax, c, w1, e, z0, z0 + h)
            seg(ax, c, w0, w1, z0, z0 + 1.0); seg(ax, c, w0, w1, z0 + 2.05, z0 + h)
            m = (w0 + w1) / 2
            for zz in (1.0, 2.05):
                b.box('s_dark', (m, c, z0 + zz) if ax == 'x' else (c, m, z0 + zz), (w1 - w0 + .06, t + .06, .05) if ax == 'x' else (t + .06, w1 - w0 + .06, .05), .004)
            for q in (w0, m, w1):
                b.box('s_dark', (q, c, z0 + 1.52) if ax == 'x' else (c, q, z0 + 1.52), (.045, t + .04, 1.05) if ax == 'x' else (t + .04, .045, 1.05), .004)
            for d in (-.004, .004):
                q = [(w0, 1.02), (w1, 1.02), (w1, 2.03), (w0, 2.03)]
                pts = [(u, c + d, z0 + v) if ax == 'x' else (c + d, u, z0 + v) for u, v in (q if (d < 0) == (ax == 'x') else q[::-1])]
                b.poly('s_glass', pts, [(0, 1), (1, 1), (1, 0), (0, 0)])
    # cap and lamp
    b.box('ceiling', ((x0 + x1) / 2, (y0 + y1) / 2, z0 + h + .05), (x1 - x0 + t, y1 - y0 + t, .10))
    lamp(b, (x0 + x1) / 2, (y0 + y1) / 2 - .2, z0 + h - .10, z0 + h, 1.2, haze=.8)
    # cabinets and a water cooler
    return


def cabinet(b, x, y, z0, rz):
    """Four drawer steel cabinet: recessed fronts, bar handles, label holders, lock, dented corner."""
    with b.at(x, y, z0, rz=rz):
        b.box('s_dark', (0, .006, .695), (.458, .588, 1.290), .006); b.box('s_dark', (0, .02, .025), (.430, .540, .050), .004)
        for q in range(4):
            z = .205 + q * .315
            b.box('s_door' if False else 's_steel', (0, -.297, z), (.426, .018, .300), .005); b.box('s_dark', (0, -.3065, z), (.380, .002, .254), .001); b.box('s_steel', (0, -.3070, z), (.372, .003, .246), .001)
            b.tube('s_steel', [(-.075, -.306, z + .020), (-.072, -.332, z + .020), (.072, -.332, z + .020), (.075, -.306, z + .020)], .0062, 10, 3)
            b.box('s_steel', (0, -.3100, z + .072), (.092, .004, .044), .001); b.box('s_white', (0, -.3124, z + .072), (.078, .0010, .032)); b.box('s_dark', (-.006, -.3131, z + .076), (.044, .0004, .005)); b.box('s_dark', (-.012, -.3131, z + .066), (.032, .0004, .003))
        b.cyl('s_steel', (.180, -.308, 1.290), .009, .010, 'y', 18); b.box('s_dark', (.180, -.3135, 1.290), (.002, .001, .010))


def cooler(b, x, y, z0, rz):
    """Bottle dispenser: 19 litre jug with ribs, hot and cold taps, drip tray."""
    with b.at(x, y, z0, rz=rz):
        b.box('s_plastic', (0, .004, .470), (.312, .312, .880), .020); b.box('s_dark', (0, 0, .018), (.296, .296, .036), .006); b.box('s_plastic', (0, 0, .945), (.318, .318, .090), .022)
        b.box('s_dark', (0, -.1535, .760), (.236, .006, .230), .004); b.box('s_plastic', (0, -.1530, .905), (.236, .012, .040), .005)
        for s, m in ((-1, 's_red'), (1, 's_map')):                           # taps
            c = 's_red' if s < 0 else 's_door'
            b.box('s_white', (s * .055, -.166, .815), (.034, .028, .040), .006); b.cyl('s_white', (s * .055, -.180, .784), .0085, .034, 'z', 14); b.box(c, (s * .055, -.186, .842), (.030, .044, .009), .003)
        b.box('s_plastic', (0, -.175, .652), (.200, .056, .022), .006)
        for q in range(9): b.box('s_dark', (-.080 + q * .020, -.176, .6635), (.010, .044, .0012))
        b.box('s_teal', (.080, -.1590, .905), (.010, .002, .005)); b.box('s_plastic', (0, -.1545, .330), (.250, .006, .440), .004); b.box('s_dark', (.095, -.1585, .420), (.012, .003, .060), .001)
        b.lathe('s_dark', (0, 0, .985), [(.095, 0), (.095, .012), (.060, .020), (.040, .022)], 'z', 28, 1)
        prof = [(.028, .990), (.034, 1.020), (.075, 1.045), (.122, 1.075)] + [v for q in range(5) for v in ((.132, 1.090 + q * .055), (.132, 1.112 + q * .055), (.124, 1.120 + q * .055), (.124, 1.137 + q * .055))] + [(.132, 1.365), (.126, 1.385), (.090, 1.396), (0, 1.396)]
        b.lathe('s_jug', (0, 0, 0), prof, 'z', 36, 1, 60); b.lathe('s_jug', (0, 0, 0), [(.027, .995), (.070, 1.050), (.118, 1.080), (.118, 1.300), (0, 1.301)], 'z', 28, 1)


def small(b):
    room(b, SMALL)
    H = SMALL['h']
    office(b, 2.70, 6.0, 1.40, 4.5, 0, 2.75, (2.80, 3.80), 's')
    b.box('brick', (4.35, 1.40, (2.85 + H) / 2), (3.3, .16, H - 2.85)); b.box('brick', (2.70, 2.95, (2.85 + H) / 2), (.16, 3.1, H - 2.85))
    desk(b, 4.45, 4.15, 0)
    board(b, 5.985, 2.75, 1.62, 1.55, 1.05, 'l', 'plan')
    board(b, 5.02, 1.495, 1.62, 1.35, .95, 'f', 'cork')
    cabinet(b, 3.05, 4.17, 0, 0)
    cooler(b, 5.78, 3.80, 0, -90)
    for x in (-4.4, -1.4, 1.4):
        lamp(b, x, 1.6, H - .52, H, 1.4)
        lamp(b, x, -2.9, H - .52, H, 1.4)
    bay(b, -2.8, 2.75, 5.6, 2.3); bay(b, -4.5, -2.4, 2.1, 2.6, 's_line', .06); bay(b, 3.9, -3.0, 3.6, 1.9, 's_line', .06)
    conduit(b, [(-5.975, -4.2, 2.25), (-5.975, 4.40, 2.25)], .0125, [(-5.972, -2.0, 2.25), (-5.972, 1.6, 2.25)], (1, 0, 0)); conduit(b, [(-5.975, 1.6, 2.20), (-5.975, 1.6, 1.32)], .0125, [(-5.972, 1.6, 1.28)], (1, 0, 0))
    conduit(b, [(-5.90, 4.475, 2.25), (2.55, 4.475, 2.25)], .0125, [(-3.6, 4.472, 2.25), (.4, 4.472, 2.25)], (0, -1, 0)); conduit(b, [(-3.6, 4.475, 2.20), (-3.6, 4.475, 1.32)], .0125, [(-3.6, 4.472, 1.28)], (0, -1, 0)); conduit(b, [(.4, 4.475, 2.20), (.4, 4.475, 1.32)], .0125, [(.4, 4.472, 1.28)], (0, -1, 0))
    b.box('s_teal', (-5.955, 0, 2.55), (.012, 6.6, .030))
    b.box('s_teal', (-1.7, 4.455, 2.55), (8.4, .012, .030))


STEPS, SX0, SX1, SY0, SY1, DECK = 18, -10.0, -3.9, 3.62, 5.0, 3.3


def rail(b, p, q, z0, z1=None):
    """Handrail with posts from p to q (x, y); z1 = height at the end when it climbs."""
    z1 = z0 if z1 is None else z1
    L = math.hypot(q[0] - p[0], q[1] - p[1])
    n = max(1, round(L / 1.2))
    at = lambda k, h: (p[0] + (q[0] - p[0]) * k, p[1] + (q[1] - p[1]) * k, z0 + (z1 - z0) * k + h)  # noqa: E731
    for k in range(n + 1):
        c = at(k / n, .5)
        b.cyl('s_dark', c, .021, 1.0, 'z', 8)
    for h, r in ((1.0, .024), (.66, .012), (.33, .012)):
        b.tube('s_dark', [at(0, h), at(1, h)], r, 8)


def large(b):
    room(b, LARGE)
    H, D = LARGE['h'], DECK
    x0, x1, y0, y1 = -3.9, 11.0, 3.5, 8.0
    # mezzanine: beams, joists, steel grate
    for y in (y0 + .06, (y0 + y1) / 2, y1 - .10):
        b.box('s_dark', ((x0 + x1) / 2, y, D - .16), (x1 - x0, .10, .22), .004)
    for k in range(13):
        b.box('s_dark', (x0 + .06 + k * (x1 - x0 - .12) / 12, (y0 + y1) / 2, D - .09), (.05, y1 - y0, .12))
    for z, s in ((D, 1), (D - .012, -1)):
        q = [(x0, y0, z), (x1, y0, z), (x1, y1, z), (x0, y1, z)]
        b.poly('s_grate', q if s > 0 else q[::-1], [(p[0] / .32, p[1] / .32) for p in (q if s > 0 else q[::-1])])
    b.box('s_hazard', ((x0 + x1) / 2, y0 - .006, D - .03), (x1 - x0, .012, .06)); b.box('s_dark', ((x0 + x1) / 2, y0 + .012, D + .055), (x1 - x0, .006, .110), .001)      # toe board
    b.box('s_dark', (x0 + .006, (SY1 + y1) / 2, D + .055), (.006, y1 - SY1, .110), .001)
    for k in range(13):                                                     # joist brackets, bolted
        xx = x0 + .06 + k * (x1 - x0 - .12) / 12; b.box('s_steel', (xx + .032, y0 + .115, D - .100), (.012, .010, .100), .002)
        for q in (-1, 1): b.nut('s_steel', (xx + .045, y0 + .112, D - .100 + q * .030), .009, .010, 'x')
    for x in (-3.9, 1.0, 6.0, 10.85):
        b.box('s_dark', (x, 3.6, (D - .27) / 2), (.16, .16, D - .27), .006)
        b.box('s_steel', (x, 3.6, .012), (.30, .30, .024), .004); [b.nut('s_steel', (x + q * .115, 3.6 + e * .115, .033), .014, .018) for q in (-1, 1) for e in (-1, 1)]
        b.box('s_hazard', (x, 3.6, .55), (.166, .166, .30), .002)
    # stairs
    run, rise = (SX1 - SX0) / STEPS, D / STEPS
    for k in range(STEPS):
        x, z = SX0 + (k + .5) * run, (k + 1) * rise
        b.box('s_tread', (x, (SY0 + SY1) / 2, z - .003), (run + .02, SY1 - SY0 - .10, .006)); b.box('s_tread', (x - run / 2 - .007, (SY0 + SY1) / 2, z - .022), (.006, SY1 - SY0 - .10, .040)); b.box('s_steel', (x + run / 2, (SY0 + SY1) / 2, z - .018), (.006, SY1 - SY0 - .10, .030))
        b.box('s_nose', (x - run / 2 + .010, (SY0 + SY1) / 2, z + .0015), (.044, SY1 - SY0 - .10, .005), .001); b.box('s_nose', (x - run / 2 - .0115, (SY0 + SY1) / 2, z - .012), (.004, SY1 - SY0 - .10, .030))
    for y in (SY0, SY1):
        u = np.array((SX1 - SX0, 0, D - .10)); L = float(np.linalg.norm(u)); e = 1 if y == SY1 else -1                  # channel stringers
        with b.at((SX0 + SX1) / 2, y + e * -.004, D / 2 - .02, ry=-math.degrees(math.atan2(u[2], u[0]))):
            b.box('s_dark', (0, 0, 0), (L + .16, .010, .230), .003)
            for q in (-1, 1): b.box('s_dark', (0, e * .026, q * .110), (L + .16, .050, .010), .003)
        for k in range(STEPS): b.nut('s_steel', (SX0 + (k + .5) * run, y + e * .004, (k + 1) * rise - .055), .011, .012, 'y')
        rail(b, (SX0 + .15, y), (SX1, y), .16, D)
    rail(b, (x0, y0 + .05), (x1 - .15, y0 + .05), D)
    rail(b, (x0, SY1 + .05), (x0, y1 - .1), D)
    # office on the deck, solid floor inside
    b.sub = .6; b.box('s_wood', (8.1, 6.3, D + .006), (5.8, 3.4, .012)); b.sub = 0
    office(b, 5.2, 11.0, 4.6, 8.0, D, 2.55, (5.1, 6.1), 'w')
    desk(b, 8.4, 7.65, D)
    board(b, 10.985, 6.2, D + 1.62, 1.9, 1.15, 'l', 'plan')
    board(b, 6.55, 7.985, D + 1.62, 1.5, 1.05, 'b', 'cork')
    for k in range(3):
        cabinet(b, 9.65 + k * .48, 7.67, D, 0)
    cooler(b, 5.52, 7.70, D, 90)
    # closed gate in the west wall, lamps, teal lines
    b.box('s_door', (-10.96, -2.0, 1.9), (.10, 4.0, 3.8), .01)
    for k in range(19): b.box('s_steel', (-10.905, -2.0, .16 + k * .200), (.014, 3.98, .012), .004)                 # slats of the roller door
    b.box('s_dark', (-10.90, -2.0, .035), (.05, 4.0, .070), .010); b.box('s_steel', (-10.885, -2.0, .42), (.030, .34, .030), .008); b.tube('s_steel', [(-10.86, .22, 3.9), (-10.86, .22, 1.15), (-10.86, .30, 1.10), (-10.86, .30, 3.9)], .005, 6, 2)
    bay(b, -9.35, -2.0, 2.7, 4.6, t=.12); bay(b, -4.6, 1.4, 5.0, 3.2); bay(b, 4.9, .6, 6.6, 3.4); bay(b, 6.0, -5.4, 7.0, 3.0, 's_line', .07)
    for q in range(5): _stripe(b, 's_line', -9.35, -3.7 + q * .85, 1.7, .10, .0044)
    conduit(b, [(-10.6, 7.975, 2.72), (10.85, 7.975, 2.72)], .015, [(-7.5, 7.972, 2.72), (-2.0, 7.972, 2.72), (3.4, 7.972, 2.72)], (0, -1, 0))
    for x in (-7.5, -2.0, 3.4): conduit(b, [(x, 7.975, 2.66), (x, 7.975, 1.36)], .0125, [(x, 7.972, 1.32)], (0, -1, 0))
    conduit(b, [(10.975, -7.6, 2.72), (10.975, 3.2, 2.72)], .015, [(10.972, -5.0, 2.72), (10.972, .4, 2.72)], (-1, 0, 0)); conduit(b, [(10.975, .4, 2.66), (10.975, .4, 1.36)], .0125, [(10.972, .4, 1.32)], (-1, 0, 0)); conduit(b, [(10.975, -5.0, 2.66), (10.975, -5.0, 1.36)], .0125, [(10.972, -5.0, 1.32)], (-1, 0, 0))
    for s in (-1, 1):
        b.box('s_hazard', (-10.94, -2.0 + s * 2.08, 1.9), (.16, .16, 3.8), .01)
    b.box('s_dark', (-10.80, -2.0, 4.0), (.42, 4.4, .42), .02)
    for x in (-8.2, -2.8, 2.8, 8.2):
        lamp(b, x, -4.6, H - 1.15, H, 1.7, .30)
        lamp(b, x, -.6, H - 1.15, H, 1.7, .30)
    for x in (-1.6, 3.4, 8.4):
        lamp(b, x, 5.8, D - .36, D - .1, 1.5, .18, haze=1.1)
    lamp(b, .6, 5.8, H - 1.15, H, 1.7, .30); lamp(b, -7.2, 5.8, H - 1.15, H, 1.7, .30)
    b.box('s_teal', (0, 7.965, 3.05), (21.6, .012, .035)); b.box('s_teal', (10.965, -2.2, 3.05), (.012, 11.0, .035))


def walls(S):
    W, D, H, t = S['w'], S['d'], S['h'], .6
    return [((0, 0, -t / 2), (W + 2, D + 2, t)), ((0, 0, H + t / 2), (W + 2, D + 2, t)), ((-W / 2 - t / 2, 0, H / 2), (t, D + 2, H + 1)), ((W / 2 + t / 2, 0, H / 2), (t, D + 2, H + 1)),
            ((0, D / 2 + t / 2, H / 2), (W + 2, t, H + 1)), ((0, -D / 2 - t / 2, H / 2), (W + 2, t, H + 1))]


def part(ax, c, a, e, z0, z1, t=.16):
    return (((a + e) / 2, c, (z0 + z1) / 2), (e - a, t, z1 - z0)) if ax == 'x' else ((c, (a + e) / 2, (z0 + z1) / 2), (t, e - a, z1 - z0))


B_SMALL = walls(SMALL) + [part('y', 2.70, 1.32, 4.5, 0, 3.4), part('x', 1.40, 2.62, 2.80, 0, 3.4), part('x', 1.40, 3.80, 6.0, 0, 3.4), part('x', 1.40, 2.80, 3.80, 2.15, 3.4),
                          ((4.45, 4.12, .38), (1.60, .70, .76)), ((3.05, 4.17, .67), (.46, .60, 1.34)), ((5.78, 3.80, .7), (.32, .32, 1.4))]
_run, _rise = (SX1 - SX0) / STEPS, DECK / STEPS
B_LARGE = walls(LARGE) + [((3.55, 5.75, DECK - .05), (14.9, 4.5, .10)), ((8.4, 7.62, DECK + .38), (1.60, .70, .76)), ((10.13, 7.67, DECK + .67), (1.42, .60, 1.34)), ((5.52, 7.70, DECK + .7), (.32, .32, 1.4)),
                          part('y', 5.2, 4.52, 5.1, DECK, DECK + 2.6), part('y', 5.2, 6.1, 8.0, DECK, DECK + 2.6), part('y', 5.2, 5.1, 6.1, DECK + 2.15, DECK + 2.6), part('x', 4.6, 5.12, 11.0, DECK, DECK + 2.6), ((8.1, 6.3, DECK + 2.62), (5.9, 3.5, .10)),
                          ((3.4, 3.55, DECK + .5), (14.6, .06, 1.0)), ((-3.9, 6.5, DECK + .5), (.06, 2.9, 1.0))]
B_LARGE += [((x, 3.6, 1.5), (.18, .18, 3.0)) for x in (-3.9, 1.0, 6.0, 10.85)]
B_LARGE += [((SX0 + (k + .5) * _run, (SY0 + SY1) / 2, (k + 1) * _rise - .06), (_run + .04, SY1 - SY0, .12)) for k in range(STEPS)]
for k in range(6):                                                          # sides of the stairs, in steps
    z = (k + .5) * DECK / 6
    B_LARGE += [((SX0 + (k + .5) * (SX1 - SX0) / 6, y, z + .55), (1.03, .05, 1.1)) for y in (SY0, SY1)]

TINT = (214, 240, 240)
L_SMALL = [dict(p=(x, y, 2.6), i=6.5, r=8.0, c=TINT) for x, y in ((-3.8, 1.4), (.4, 1.4), (-3.4, -2.6), (2.6, -2.6))] + [dict(p=(4.3, 2.7, 2.35), i=3.6, r=4.5, c=(255, 240, 220)), dict(p=(-1.5, -4.0, 2.5), i=1.0, r=3.0, c=(90, 255, 170))]
L_LARGE = [dict(p=(x, y, 5.4), i=12.0, r=13.0, c=TINT) for x, y in ((-7.0, -3.0), (0, -3.0), (7.0, -3.0))] + [dict(p=(x, 5.8, 2.6), i=5.0, r=6.5, c=TINT) for x in (-.6, 5.0, 9.4)] + [dict(p=(-6.8, 5.8, 5.2), i=8.0, r=9.0, c=TINT), dict(p=(1.0, 5.8, 5.4), i=6.0, r=7.5, c=TINT), dict(p=(8.2, 6.0, 5.55), i=4.0, r=5.0, c=(255, 240, 220)), dict(p=(0, -7.5, 2.5), i=1.0, r=3.0, c=(90, 255, 170))]
prop('nzmw_shell_small', small, B_SMALL, CONCRETE, 300, txd=TXD, lights=L_SMALL)
prop('nzmw_shell_large', large, B_LARGE, CONCRETE, 300, txd=TXD, lights=L_LARGE)
