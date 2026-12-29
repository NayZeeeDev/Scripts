"""The three interiors. Every hall is two models: the building itself with dark fixtures, and a
`_lights` overlay with the glowing tubes and the light sources, so the lighting circuit can be
switched. Walls, floor and roof overlap by half a metre at every seam and a second closed skin
surrounds them: no daylight, shadow or portal light finds a gap."""
from props import CONCRETE, prop

DOOR_W, DOOR_H = 1.30, 2.30
BENCH = (1.70, .75, .90)       # length, depth, top height
SHELLS = {
    'compact': dict(w=9.0, d=7.0, h=3.4, tubes=(3, 2), lights=[(-2.2, 0), (2.2, 0)], power=7.5, reach=9.0, bench=(4.08, 0.6, 90), panels=[(-3.0, 3.5)], rows=2, bays=3),
    'industrial': dict(w=18.0, d=13.0, h=5.6, tubes=(4, 4), lights=[(x, y) for x in (-6, 0, 6) for y in (-3.2, 3.2)], power=9.0, reach=11.0, bench=(8.58, 0.0, 90), panels=[(-6.0, 6.5)], rows=3, bays=6),
    'mega': dict(w=36.0, d=24.0, h=8.2, tubes=(6, 6), lights=[(x, y) for x in (-13.5, -4.5, 4.5, 13.5) for y in (-6, 6)], power=15.0, reach=17.0, bench=(17.58, -9.0, 90), panels=[(-9.0, 12.0), (9.0, 12.0)], rows=6, bays=9,
                 booth=(11.4, 18.0, -12.0, -6.2, 3.2)),
}


def _frame(b, x, z, w, h, y, t=.08, dep=.06, mat='s_dark'):
    """Frame around an opening in the front wall (faces +Y)."""
    for s in (-1, 1):
        b.box(mat, (x + s * (w / 2 + t / 2), y, z + h / 2), (t, dep, h), .006)
    b.box(mat, (x, y, z + h + t / 2), (w + 2 * t, dep, t), .006)


def _tray(b, a, c, z, w=.30, n=5):
    """Ladder cable tray along x or y with bundled cables."""
    ax = 0 if a[1] == c[1] else 1
    L, m = abs(c[ax] - a[ax]), [(a[0] + c[0]) / 2, (a[1] + c[1]) / 2]
    S = lambda along, across, h: ((along, across, h) if ax == 0 else (across, along, h))  # noqa: E731
    P = lambda along, across, h: ((m[0] + along, m[1] + across, h) if ax == 0 else (m[0] + across, m[1] + along, h))  # noqa: E731
    for s in (-1, 1):
        b.box('s_steel', P(0, s * w / 2, z), S(L, .012, .08))
    k = int(L / .5)
    for i in range(k):
        b.box('s_steel', P(-L / 2 + (i + .5) * L / k, 0, z - .028), S(.035, w, .012))
    for i in range(n):
        b.cyl('s_cable', P(0, -w / 2 + .05 + i * (w - .10) / max(1, n - 1), z - .006 + (i % 2) * .012), .017, L, 'xy'[ax], 7, caps='')


def _sign(b, rect, x, z, w, y, face, h=None):
    """Plate on a wall. face: which way it looks (f = -Y, b = +Y, l = -X, r = +X); y = wall coordinate."""
    from textures import SREG
    h = h or w * SREG[rect][3] / SREG[rect][2]
    e = .012
    q = {'f': [(x - w / 2, y - e), (x + w / 2, y - e)], 'b': [(x + w / 2, y + e), (x - w / 2, y + e)],
         'r': [(y + e, x - w / 2), (y + e, x + w / 2)], 'l': [(y - e, x + w / 2), (y - e, x - w / 2)]}[face]
    b.poly('s_atlas', [(*q[0], z - h / 2), (*q[1], z - h / 2), (*q[1], z + h / 2), (*q[0], z + h / 2)], rect=rect)


def _paint(b, rect, x, y, w, h, z=.007):
    b.poly('s_atlas', [(x - w / 2, y - h / 2, z), (x + w / 2, y - h / 2, z), (x + w / 2, y + h / 2, z), (x - w / 2, y + h / 2, z)], rect=rect)


def _stripe(b, mat, x, y, w, d, z=.005):
    b.poly(mat, [(x - w / 2, y - d / 2, z), (x + w / 2, y - d / 2, z), (x + w / 2, y + d / 2, z), (x - w / 2, y + d / 2, z)])


def tubes(kind):
    S = SHELLS[kind]
    nx, ny = S['tubes']
    booth = S.get('booth')
    out = [(-S['w'] / 2 + (i + .5) * S['w'] / nx, -S['d'] / 2 + (j + .5) * S['d'] / ny, S['h'] - (.62 if kind != 'mega' else 1.25)) for i in range(nx) for j in range(ny)]
    if booth:
        out = [p for p in out if not (booth[0] < p[0] < booth[1] and booth[2] < p[1] < booth[3])]
    return out


def shell(kind):
    S = SHELLS[kind]
    big = kind == 'mega'

    def f(b):
        W, D, H, t, o = S['w'], S['d'], S['h'], .30, .50
        b.colour = (140, 255, 255, 255)
        X, Y = W / 2, D / 2
        # floor and roof reach past the walls, walls reach below the floor and above the roof
        b.box('epoxy', (0, 0, -t / 2), (W + 2 * o + 1, D + 2 * o + 1, t), skip='d')
        b.box('ceiling', (0, 0, H + t / 2), (W + 2 * o + 1, D + 2 * o + 1, t), skip='u')
        zc, zh = H / 2, H + 2 * .2
        for s in (-1, 1):
            b.box('wall', (s * (X + t / 2), 0, zc), (t, D + 2 * o, zh), skip='ud')
        b.box('wall', (0, Y + t / 2, zc), (W + 2 * o, t, zh), skip='ud')
        side = (W + 2 * o - DOOR_W) / 2
        for s in (-1, 1):
            b.box('wall', (s * (DOOR_W / 2 + side / 2), -Y - t / 2, zc), (side, t, zh), skip='ud')
        b.box('wall', (0, -Y - t / 2, (H + .2 + DOOR_H) / 2), (DOOR_W + .02, t, H + .2 - DOOR_H), skip='u')
        # second skin, seen from inside only: closes whatever a seam could let through
        g = o + .35
        for q in ([(-X - g, -Y - g), (X + g, -Y - g)], [(X + g, -Y - g), (X + g, Y + g)], [(X + g, Y + g), (-X - g, Y + g)], [(-X - g, Y + g), (-X - g, -Y - g)]):
            (x0, y0), (x1, y1) = q
            b.poly('s_dark', [(x1, y1, -.6), (x0, y0, -.6), (x0, y0, H + .6), (x1, y1, H + .6)])
        b.poly('s_dark', [(-X - g, -Y - g, -.6), (X + g, -Y - g, -.6), (X + g, Y + g, -.6), (-X - g, Y + g, -.6)])
        b.poly('s_dark', [(-X - g, Y + g, H + .6), (X + g, Y + g, H + .6), (X + g, -Y - g, H + .6), (-X - g, -Y - g, H + .6)])
        # ── service door with frame, push bar, exit sign that always glows
        b.box('s_door', (0, -Y - .12, DOOR_H / 2), (DOOR_W + .04, .08, DOOR_H + .02), .006)
        _frame(b, 0, 0, DOOR_W, DOOR_H, -Y + .02)
        b.box('s_steel', (0, -Y - .055, 1.02), (DOOR_W - .22, .035, .06), .008)
        b.box('s_steel', (DOOR_W / 2 - .13, -Y - .05, 1.02), (.10, .06, .14), .01)
        for z in (.35, 1.95):
            b.cyl('s_steel', (-DOOR_W / 2 + .03, -Y - .07, z), .014, .13, 'z', 10)
        b.box('s_dark', (0, -Y + .045, DOOR_H + .30), (.52, .07, .27), .008)
        b.poly('s_exit', [(.24, -Y + .082, DOOR_H + .18), (-.24, -Y + .082, DOOR_H + .18), (-.24, -Y + .082, DOOR_H + .42), (.24, -Y + .082, DOOR_H + .42)], [(0, 1), (1, 1), (1, 0), (0, 0)])
        # ── cladding, rail, skirting on all four walls
        ph = 1.22 if not big else 2.44
        runs = [('x', s, 0, D) for s in (-1, 1)] + [('y', 1, 0, W)]
        w2 = (W - DOOR_W - .16) / 2
        runs += [('y', -1, s * (X - w2 / 2), w2) for s in (-1, 1)]
        for ax, s, mid, L in runs:
            def at(depth, thick, h, z, mat, bev=0.0):
                off = s * ((X if ax == 'x' else Y) - depth - thick / 2)
                c = (off, mid, z) if ax == 'x' else (mid, off, z)
                e = (thick, L, h) if ax == 'x' else (L, thick, h)
                b.box(mat, c, e, bev)
            at(-.02, .05, ph, ph / 2, 'panel')
            at(-.02, .065, .05, ph + .025, 's_steel', .006)
            at(-.02, .075, .10, .05, 's_dark', .008)
        # ── steel frame: pilasters with base plates, roof beams with flanges
        nb = S['bays']
        for k in range(nb + 1):
            x = -X + k * W / nb
            x = min(max(x, -X + .11), X - .11)
            hb = .22 if kind == 'compact' else .34 if not big else .60
            b.box('s_dark', (x, 0, H - hb / 2), (.022, D, hb))
            for z in (H - .012, H - hb + .012):
                b.box('s_dark', (x, 0, z), (.16, D, .024))
            for s in (-1, 1):
                if abs(x) < 1.2 and s < 0:
                    continue
                if kind == 'compact' and 0 < k < nb:
                    continue
                y = s * (Y - .075)
                b.box('s_dark', (x, y, H / 2), (.16, .03, H))
                b.box('s_dark', (x, s * (Y - .045), H / 2), (.03, .09, H))
                b.box('s_steel', (x, s * (Y - .07), .012), (.26, .15, .024), .004)
        if big:                                                    # roof trusses across the beams
            for y in (-Y * .66, -Y * .22, Y * .22, Y * .66):
                for z in (H - .16, H - .56):
                    b.box('s_steel', (0, y, z), (W, .07, .07))
                n = 24
                for k in range(n):
                    x0, x1 = -X + k * W / n, -X + (k + 1) * W / n
                    z0, z1 = (H - .54, H - .18) if k % 2 else (H - .18, H - .54)
                    q = [(x0, y - .02, z0 - .02), (x1, y - .02, z1 - .02), (x1, y - .02, z1 + .02), (x0, y - .02, z0 + .02)]
                    b.poly('s_steel', q)
                    b.poly('s_steel', [(p[0], y + .02, p[2]) for p in q[::-1]])
        # ── services under the roof: trays, ducts with flanges and grilles, sprinkler line
        zt = H - (.40 if kind == 'compact' else .55 if not big else 1.05)
        for y in (-D * .30, D * .30):
            _tray(b, (-X, y), (X, y), zt, .26 if kind == 'compact' else .36)
        for px, py in S['panels']:                                  # drops into the breaker panels
            _tray(b, (px + .55, py - .30), (px + .55, D * .30 - .2), zt + .06, .20, 3)
            for k in range(4):
                b.cyl('s_steel', (px + (-.24, -.16, .16, .24)[k], py - .115, 2.06 + (zt - 2.06) / 2), .020, zt - 2.06 + .1, 'z', 10, caps='')
            b.box('s_steel', (px, py - .115, zt), (.70, .14, .07), .006)
        dh, dw = (.26, .42) if kind == 'compact' else (.46, .70) if not big else (.70, 1.0)
        for y in ((0,) if kind != 'mega' else (-6.0, 6.0)):
            zd = H - (.42 if kind == 'compact' else .72 if not big else 1.15)
            b.box('duct', (0, y, zd), (W, dw, dh))
            n = int(W / 1.5)
            for k in range(1, n):
                b.box('s_steel', (-X + k * W / n, y, zd), (.03, dw + .06, dh + .06))
            for k in range(max(2, n // 3)):
                x = -X + (k + .5) * W / max(2, n // 3)
                b.box('s_dark', (x, y, zd - dh / 2 - .010), (.62, dw * .55, .03), .004)
                if b.mid:
                    for q in range(7):
                        with b.at(x, y - dw * .22 + q * dw * .073, zd - dh / 2 - .026, rx=35):
                            b.box('s_steel', (0, 0, 0), (.58, .035, .003))
        ys = D * .12
        b.cyl('s_door' if False else 's_steel', (0, ys, H - .16), .024, W, 'x', 10, caps='')
        for k in range(nb):
            x = -X + (k + .5) * W / nb
            b.cyl('s_steel', (x, ys, H - .20), .010, .09, 'z', 8)
            b.cyl('s_steel', (x, ys, H - .25), .020, .006, 'z', 10)
        # ── fixtures of the lamps, dark until the overlay is switched on
        for x, y, z in tubes(kind):
            L = 1.30 if not big else 1.6
            b.box('s_dark', (x, y, z + .045), (L, .20 if not big else .42, .07), .010)
            b.box('s_tube', (x, y, z + .004), (L - .08, .13 if not big else .34, .012), skip='u')
            for s in (-1, 1):
                b.cyl('s_steel', (x + s * L * .36, y, (z + .08 + H) / 2), .004, H - z - .08, 'z', 5, caps='')
        # ── floor markings, all lifted clear of the slab so nothing fights for the same depth
        for s in (-1, 1):
            _stripe(b, 's_line', s * .85, -Y + .95, .08, 1.9)
        _stripe(b, 's_line', 0, -Y + 1.90, 1.78, .08)
        _stripe(b, 's_hazard', 0, -Y + .20, DOOR_W, .30, .006)
        for px, py in S['panels']:
            _stripe(b, 's_hazard', px, py - .72, 1.1, .10, .006)
            for s in (-1, 1):
                _stripe(b, 's_hazard', px + s * .52, py - .36, .08, .66, .006)
            _sign(b, 'volt', px - .62, 1.72, .26, py - .035, 'f')
        rw = W / S['rows']
        for k in range(S['rows']):
            x = -X + (k + .5) * rw
            _paint(b, 's' + 'ABCDEF'[k], x if abs(x) > 1.2 else x - 1.3, -Y + (.55 if kind == 'compact' else 1.1), .56, .70)
            if k and kind != 'compact':
                for q in range(int(D / 2.4)):                       # broken lane line between the rows
                    y = -Y + 1.6 + q * 2.4
                    if y < Y - 1.4 and not (S.get('booth') and k * rw - X > S['booth'][0] - .2 and y < S['booth'][3] + .6):
                        _stripe(b, 's_line', -X + k * rw, y, .08, 1.1)
        _sign(b, 'fire', X - .55 if kind != 'mega' else -X + 3.2, 1.95, .24, Y - .035, 'f')
        _sign(b, 'ear', -.98, 1.62, .24, -Y + .035, 'b')
        _sign(b, 'noentry', .92, 1.70, .20, -Y + .035, 'b')
        for sx in (-1, 1):
            for sy in (-1, 1):
                _paint(b, 'grime', sx * (X - .75), sy * (Y - .40), 1.5, .8, .004)
        # wall boxes and conduits
        for k in range(2 if kind == 'compact' else 4 if not big else 8):
            y = -Y * .75 + k * (D * .75) / (1 if kind == 'compact' else 3 if not big else 7)
            b.box('s_steel', (-X + .055, y, ph + .42), (.09, .20, .28), .008)
            b.cyl('s_steel', (-X + .035, y, (ph + .56 + zt) / 2), .014, zt - ph - .56, 'z', 8, caps='')
        # ── desk for the laptop
        x, y, rz = S['bench']
        with b.at(x, y, 0, rz=-rz):
            L, Q, Z = BENCH
            b.box('s_dark', (0, 0, Z - .025), (L, Q, .05), .008)
            for sx in (-1, 1):
                for sy in (-1, 1):
                    b.box('s_steel', (sx * (L / 2 - .05), sy * (Q / 2 - .05), (Z - .05) / 2), (.05, .05, Z - .05), .005)
                b.box('s_steel', (sx * (L / 2 - .05), 0, .16), (.04, Q - .12, .04))
            b.box('s_steel', (0, .06, .18), (L - .1, Q - .22, .02))
            b.box('s_dark', (0, Q / 2 - .015, Z + .32), (L, .03, .62), .004)
            b.box('s_teal', (0, Q / 2 - .034, Z + .60), (L * .8, .006, .010))
        if big:
            _mega(b, S)
    return f


def _mega(b, S):
    X, Y, H = S['w'] / 2, S['d'] / 2, S['h']
    # closed loading gate in the back wall
    b.box('s_door', (0, Y - .03, 2.1), (4.6, .10, 4.2), .01)
    for s in (-1, 1):
        b.box('s_hazard', (s * 2.40, Y - .06, 2.1), (.16, .16, 4.2), .01)
        b.cyl('s_hazard', (s * 2.75, Y - .55, .5), .07, 1.0, 'z', 14)
    b.box('s_dark', (0, Y - .20, 4.42), (5.0, .42, .44), .02)
    # generator bays along the left wall, cooling pads along the back
    for k in range(4):
        y = -7.6 + k * 4.0
        for s in (-1, 1):
            _stripe(b, 's_hazard', -X + 1.6, y + s * 1.6, 2.9, .10, .006)
        _stripe(b, 's_hazard', -X + 3.05, y, .10, 3.3, .006)
        b.box('s_steel', (-X + .16, y, 3.0), (.30, .9, .9), .02)                 # exhaust collector
        b.cyl('duct', (-X + .42, y, 3.45 + (H - 4.6) / 2), .16, H - 4.6, 'z', 16)
    _paint(b, 'z_gen', -X + 5.0, -9.9, 3.2, .42)
    for s in (-1, 1):
        for k in range(3):
            x = s * (5.2 + k * 1.0) + (0 if s > 0 else 0)
            _stripe(b, 's_line', x, Y - 1.0, .07, 1.7)
        _paint(b, 'z_cool', s * 6.2, Y - 2.2, 2.6, .34)
        for z in (3.4, 4.0):                                                         # high mounts for dry coolers and pipes
            b.box('s_steel', (s * 6.2, Y - .12, z), (3.4, .08, .08), .004)
            b.cyl('duct', (s * 6.2, Y - .30, z + .14), .055, 3.4, 'x', 14)
    # ── control room: steel sill, glass walls, roof, door gap towards the hall
    x0, x1, y0, y1, h = S['booth']
    t, sill = .08, .95
    gx0, gx1 = 12.6, 13.9                                         # doorway in the wall that faces the hall
    walls = [('y', x0, y0, y1)] + [('x', y1, x0, gx0), ('x', y1, gx1, x1)]
    for ax, c, a, e in walls:
        L, m = e - a, (a + e) / 2
        P = lambda along, z: ((c, along, z) if ax == 'y' else (along, c, z))  # noqa: E731,B023
        Z = lambda along, th, hh: ((th, along, hh) if ax == 'y' else (along, th, hh))  # noqa: E731,B023
        b.box('panel', P(m, sill / 2), Z(L, t, sill))
        b.box('s_steel', P(m, sill + .02), Z(L, t + .04, .04), .004)
        b.box('s_dark', P(m, h - .06), Z(L, t + .03, .12), .004)
        n = max(1, round(L / 1.45))
        for k in range(n + 1):
            b.box('s_dark', P(a + k * L / n, h / 2), Z(.06, t + .03, h), .004)
        for s in (1, -1):                                        # both faces of the panes
            d = .006 * s
            q = [(a, sill + .04), (e, sill + .04), (e, h - .12), (a, h - .12)]
            q = q if s > 0 else q[::-1]
            pts = [(c + d, u, v) if ax == 'y' else (u, c + d, v) for u, v in q]
            if ax == 'x':
                pts = pts[::-1]
            b.poly('s_glass', pts, [(0, 1), (1, 1), (1, 0), (0, 0)])
    b.box('s_dark', ((gx0 + gx1) / 2, y1, h - .20), (gx1 - gx0, t + .03, .40), .004)
    b.box('ceiling', ((x0 + x1) / 2, (y0 + y1) / 2, h + .06), (x1 - x0 + .1, y1 - y0 + .1, .12))
    _sign(b, 'noentry', gx0 - .55, 1.55, .20, y1 + .045, 'b')
    _paint(b, 'z_ctrl', (gx0 + gx1) / 2, y1 + .9, 2.4, .31)
    b.box('s_steel', ((x0 + x1) / 2, (y0 + y1) / 2, h - .045), (1.3, .20, .05), .006)
    b.box('s_tube', ((x0 + x1) / 2, (y0 + y1) / 2, h - .074), (1.22, .13, .008), skip='u')
    # two server cabinets against the front wall of the booth
    for k in range(3):
        x = 14.9 + k * .66
        b.box('s_dark', (x, y0 + .52, 1.02), (.62, .92, 2.02), .012)
        b.box('panel', (x, y0 + .985, 1.02), (.54, .02, 1.90), .004)
        b.box('s_teal', (x + .20, y0 + .999, 1.86), (.05, .006, .012))


def lights(kind):
    S = SHELLS[kind]

    def f(b):
        big = kind == 'mega'
        for x, y, z in tubes(kind):
            L = 1.30 if not big else 1.6
            b.box('s_light', (x, y, z - .004), (L - .09, .12 if not big else .33, .010), skip='u')
        if big:
            x0, x1, y0, y1, h = S['booth']
            b.box('s_light', ((x0 + x1) / 2, (y0 + y1) / 2, h - .080), (1.21, .12, .008), skip='u')
    return f


def boxes(kind):
    S = SHELLS[kind]
    W, D, H, t = S['w'], S['d'], S['h'], .6
    x, y, rz = S['bench']
    L, Q, Z = BENCH
    if rz % 180 == 90:
        L, Q = Q, L
    out = [((0, 0, -t / 2), (W + 2, D + 2, t)), ((0, 0, H + t / 2), (W + 2, D + 2, t)),
           ((-W / 2 - t / 2, 0, H / 2), (t, D + 2, H + 1)), ((W / 2 + t / 2, 0, H / 2), (t, D + 2, H + 1)),
           ((0, D / 2 + t / 2, H / 2), (W + 2, t, H + 1)), ((0, -D / 2 - t / 2, H / 2), (W + 2, t, H + 1)),
           ((x, y, Z / 2), (L, Q, Z))]
    if 'booth' in S:
        x0, x1, y0, y1, h = S['booth']
        out += [((x0, (y0 + y1) / 2, h / 2), (.10, y1 - y0, h)), (((x0 + 12.6) / 2, y1, h / 2), (12.6 - x0, .10, h)), (((13.9 + x1) / 2, y1, h / 2), (x1 - 13.9, .10, h)),
                (((x0 + x1) / 2, (y0 + y1) / 2, h + .06), (x1 - x0, y1 - y0, .12)), ((15.56, y0 + .52, 1.02), (1.96, .94, 2.04))]
        out += [((s * 2.75, D / 2 - .55, .5), (.16, .16, 1.0)) for s in (-1, 1)]
    return out


def sources(kind):
    """Few wide lights without shadow maps: nothing competes for the shadow budget, so nothing pops."""
    S = SHELLS[kind]
    z = S['h'] - (.80 if kind == 'compact' else 1.1 if kind == 'industrial' else 1.7)
    out = [dict(p=(x, y, z), i=S['power'], r=S['reach']) for x, y in S['lights']]
    if 'booth' in S:
        out.append(dict(p=(14.7, -9.1, 2.8), i=5.0, r=5.5))
    return out


for k in SHELLS:
    S_ = SHELLS[k]
    # one faint green glow at the exit sign: the only light while the main breaker is off
    glow = [dict(p=(0, -S_['d'] / 2 + .45, DOOR_H + .25), i=1.2, r=3.2, c=(90, 255, 170))]
    prop('nz_shell_' + k, shell(k), boxes(k), CONCRETE, 300, txd='nayzeee_cryptomining_shells_txd', lights=glow)
    prop('nz_shell_%s_lights' % k, lights(k), None, CONCRETE, 300, txd='nayzeee_cryptomining_shells_txd', lights=sources(k))
