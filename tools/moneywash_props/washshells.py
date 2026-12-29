"""The two interiors. Positions match Config.Shells in config/ops.lua of the script."""
import math
from props import CONCRETE, prop
from shells import DOOR_H, DOOR_W, _frame, _sign, _stripe, _paint, _tray
import textures as T

TXD = 'nzmw_shells_txd'
SMALL = dict(w=12.0, d=9.0, h=3.4, door=-1.5, bays=4)
LARGE = dict(w=22.0, d=16.0, h=7.0, door=0.0, bays=5)


def lamp(b, x, y, z, H, L=1.3, w=.16, axis='x'):
    s = (lambda a, c, h: (a, c, h)) if axis == 'x' else (lambda a, c, h: (c, a, h))
    b.box('s_dark', (x, y, z + .045), s(L, w + .06, .07), .010)
    b.box('s_light', (x, y, z + .002), s(L - .08, w - .02, .012), skip='u')
    for q in (-1, 1):
        o = s(q * L * .36, 0, 0)
        b.cyl('s_steel', (x + o[0], y + o[1], (z + .08 + H) / 2), .004, max(.02, H - z - .08), 'z', 5, caps='')


def room(b, S):
    W, D, H, t, o, dx = S['w'], S['d'], S['h'], .30, .50, S['door']
    b.colour = (140, 255, 255, 255)
    X, Y = W / 2, D / 2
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
        at(-.02, .035, ph, ph / 2, 's_dark')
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
            b.box('s_dark', (x, s * (Y - .015), H / 2), (.16, .03, H))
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
        if kind == 'plan':                                                  # city blocks and a marked route
            for i in range(9):
                for j in range(6):
                    if (i * 5 + j * 3) % 7:
                        sheet(-w * .40 + i * w * .100, -h * .36 + j * h * .145, w * .082, h * .105, 0, 's_line' if (i + j) % 5 == 0 else 's_steel', .0118)
            path = [(-.40, -.30), (-.10, -.30), (-.10, -.02), (.12, -.02), (.12, .22), (.34, .22)]
            for p, q in zip(path, path[1:]):
                line((p[0] * w, p[1] * h), (q[0] * w, q[1] * h), .007, 's_teal')
        else:
            for q, (u, v, sw, sh, a) in enumerate(((-.32, .20, .22, .30, .05), (-.08, .24, .16, .22, -.08), (.16, .16, .26, .20, .03), (.36, .22, .14, .20, -.05), (-.28, -.20, .28, .22, -.04), (.02, -.18, .18, .26, .06), (.30, -.18, .24, .30, -.03))):
                sheet(u * w, v * h, sw, sh, a, 's_white' if q % 3 else 's_wood', .0115 + q * .0002)
                sheet(u * w, v * h + sh * .42, .014, .014, 0, 's_hazard', .0140)
            for p, q in (((-.32, .24), (.16, .18)), ((.16, .18), (.02, -.12)), ((.02, -.12), (.36, .24))):
                line((p[0] * w, p[1] * h), (q[0] * w, q[1] * h), .002, 's_hazard', .0145)


def desk(b, x, y, z0):
    """1.60 x 0.70, top 0.76 above its floor, against the wall behind it."""
    with b.at(x, y - .03, z0):
        b.box('s_wood', (0, 0, .742), (1.60, .70, .036), .005)
        b.box('s_wood', (0, .32, .40), (1.50, .02, .64), .002)
        for s in (-1, 1):
            b.box('s_wood', (s * .775, 0, .362), (.030, .66, .724), .003)
        b.box('s_wood', (.56, -.02, .46), (.38, .60, .50), .003)
        for q in range(3):
            b.box('s_wood', (.56, -.325, .28 + q * .165), (.36, .014, .155), .003)
            b.box('s_steel', (.56, -.337, .28 + q * .165), (.12, .012, .012), .003)
        # tray with files, cup, lamp
        for q in range(3):
            b.box('s_dark', (-.60, .10, .775 + q * .055), (.28, .34, .008), .002)
            b.box(('s_white', 'cork', 's_white')[q], (-.60, .09, .789 + q * .055), (.22, .30, .018))
        b.cyl('s_dark', (.66, .20, .81), .040, .10, 'z', 18)
        for q in range(4):
            b.cyl(('s_steel', 's_hazard', 's_teal', 's_dark')[q], (.65 + q * .011, .19 + (q % 2) * .02, .88), .004, .13, 'z', 6)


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
    lamp(b, (x0 + x1) / 2, (y0 + y1) / 2 - .2, z0 + h - .10, z0 + h, 1.2)
    # cabinets and a water cooler
    return


def cabinet(b, x, y, z0, rz):
    with b.at(x, y, z0, rz=rz):
        b.box('s_dark', (0, 0, .67), (.46, .60, 1.32), .006)
        for q in range(4):
            b.box('s_door', (0, -.306, .20 + q * .32), (.43, .016, .30), .004)
            b.box('s_steel', (0, -.322, .26 + q * .32), (.14, .018, .016), .003)


def cooler(b, x, y, z0, rz):
    with b.at(x, y, z0, rz=rz):
        b.box('s_white', (0, 0, .50), (.32, .32, 1.0), .012)
        b.box('s_dark', (0, -.162, .72), (.20, .012, .22), .004)
        b.cyl('s_glass', (0, 0, 1.20), .125, .36, 'z', 24)
        b.cyl('s_teal', (0, 0, 1.03), .10, .02, 'z', 24)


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
    b.box('s_hazard', ((x0 + x1) / 2, y0 - .006, D - .03), (x1 - x0, .012, .06))
    for x in (-3.9, 1.0, 6.0, 10.85):
        b.box('s_dark', (x, 3.6, (D - .27) / 2), (.16, .16, D - .27), .006)
        b.box('s_steel', (x, 3.6, .012), (.30, .30, .024), .004)
        b.box('s_hazard', (x, 3.6, .55), (.166, .166, .30), .002)
    # stairs
    run, rise = (SX1 - SX0) / STEPS, D / STEPS
    for k in range(STEPS):
        x, z = SX0 + (k + .5) * run, (k + 1) * rise
        b.box('s_steel', (x, (SY0 + SY1) / 2, z - .018), (run + .02, SY1 - SY0 - .06, .036), .004)
        b.box('s_hazard', (x - run / 2 - .006, (SY0 + SY1) / 2, z - .016), (.012, SY1 - SY0 - .08, .030))
    for y in (SY0, SY1):
        b.tube('s_dark', [(SX0 - .05, y, .06), (SX1, y, D - .06)], .07, 6)
        rail(b, (SX0 + .15, y), (SX1, y), .16, D)
    rail(b, (x0, y0 + .05), (x1 - .15, y0 + .05), D)
    rail(b, (x0, SY1 + .05), (x0, y1 - .1), D)
    # office on the deck, solid floor inside
    b.box('s_wood', (8.1, 6.3, D + .006), (5.8, 3.4, .012))
    office(b, 5.2, 11.0, 4.6, 8.0, D, 2.55, (5.1, 6.1), 'w')
    desk(b, 8.4, 7.65, D)
    board(b, 10.985, 6.2, D + 1.62, 1.9, 1.15, 'l', 'plan')
    board(b, 6.55, 7.985, D + 1.62, 1.5, 1.05, 'b', 'cork')
    for k in range(3):
        cabinet(b, 9.65 + k * .48, 7.67, D, 0)
    cooler(b, 5.52, 7.70, D, 90)
    # closed gate in the west wall, lamps, teal lines
    b.box('s_door', (-10.96, -2.0, 1.9), (.10, 4.0, 3.8), .01)
    for s in (-1, 1):
        b.box('s_hazard', (-10.94, -2.0 + s * 2.08, 1.9), (.16, .16, 3.8), .01)
    b.box('s_dark', (-10.80, -2.0, 4.0), (.42, 4.4, .42), .02)
    for x in (-8.2, -2.8, 2.8, 8.2):
        lamp(b, x, -4.6, H - 1.15, H, 1.7, .30)
        lamp(b, x, -.6, H - 1.15, H, 1.7, .30)
    for x in (-1.6, 3.4, 8.4):
        lamp(b, x, 5.8, D - .36, D - .1, 1.5, .18)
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
