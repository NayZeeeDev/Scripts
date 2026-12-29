"""Money wash props. Front looks to -Y, origin on the floor in the middle, metres.
The seats used by the script (shared/catalog.lua, Catalog.Seats and Catalog.Table) are repeated in SEATS below."""
import math
import numpy as np
import gear
import machines
import props
from props import CONCRETE, HARD, HOLLOW, P, PLASTIC, one

TXD, STXD = 'nzmw_props_txd', 'nzmw_shells_txd'
SEATS = {  # drum x, y, z, radius | cover x, y, z, w, h | motor | test button
    'mk1': dict(size=(.70, .74, 1.02), drum=(0, -.10, .58, .235), cover=(0, .352, .53, .58, .84), motor=(0, .17, .235), button=(.20, .372, .80), body='stain', trim='pblack', badge='w_mk1'),
    'mk2': dict(size=(.86, .88, 1.26), drum=(0, -.13, .72, .295), cover=(0, .422, .66, .72, 1.04), motor=(0, .22, .265), button=(.26, .442, 1.00), body='charcoal', trim='pblack', badge='w_mk2'),
    'ind': dict(size=(1.40, 1.24, 1.72), drum=(0, -.16, 1.02, .420), cover=(0, .592, .90, 1.08, 1.34), motor=(0, .36, .40), button=(.42, .612, 1.36), body='galv', trim='pblack', badge='w_mk3'),
}


def prop(name, fn, boxes, mat=HARD, lod=60, **k):
    props.prop('nzmw_' + name, fn, boxes, mat, lod, txd=k.pop('txd', TXD), **k)


def lab(b, rect, x, y, z, w, h, d=.002, mat='watlas'):
    """Printed plate that looks to -Y."""
    b.rplate(mat, (x, y - d, z), w, h, d, min(.006, h * .12), .0004, 3, rect='w_' + rect)


def back(b, y):
    """Everything inside looks to +Y; x runs the other way round."""
    return b.at(0, y, 0, rz=180)


# ── shared details ─────────────────────────────────────────────────────────
def rounded(pts, r, n=4):
    """Convex outline with round corners. Returns (points, normals)."""
    P, N, m = [], [], len(pts)
    for k in range(m):
        a, c, d = (np.asarray(pts[q % m], float) for q in (k - 1, k, k + 1))
        u, v = (a - c) / np.linalg.norm(a - c), (d - c) / np.linalg.norm(d - c); half = math.acos(np.clip(u @ v, -1, 1)) / 2
        w = min(r / math.tan(half), np.linalg.norm(a - c) * .45, np.linalg.norm(d - c) * .45); rr = w * math.tan(half)
        o = c + (u + v) / np.linalg.norm(u + v) * (rr / math.sin(half)); n0, n1 = (c + u * w - o) / rr, (c + v * w - o) / rr
        a0 = math.atan2(n0[1], n0[0]); da = (math.atan2(n1[1], n1[0]) - a0 + math.pi) % (2 * math.pi) - math.pi
        for q in range(n + 1):
            t = a0 + da * q / n; e = np.array((math.cos(t), math.sin(t))); P.append(o + e * rr); N.append(e)
    return P, N


def slab(b, mat, pts, x0, x1, r=.006, edge=.003):
    """Moulded side part: outline in (y, z), extruded along x, every edge broken."""
    P, N = rounded(pts, r, 4 if b.hi else 2 if b.mid else 1); m = len(P); e = edge if b.hi else 0
    ring = lambda x, k: [(x, p[0] - q[0] * k, p[1] - q[1] * k) for p, q in zip(P, N)]  # noqa: E731
    A, B, C, D = ring(x0, e), ring(x0 + e, 0), ring(x1 - e, 0), ring(x1, e)
    for k in range(m):
        j = (k + 1) % m; n0, n1 = (0, *N[k]), (0, *N[j])
        b.poly(mat, [B[k], B[j], C[j], C[k]], normals=[n0, n1, n1, n0])
        if e:
            b.poly(mat, [A[k], A[j], B[j], B[k]], normals=[(-1, 0, 0), (-1, 0, 0), n1, n0]); b.poly(mat, [C[k], C[j], D[j], D[k]], normals=[n0, n1, (1, 0, 0), (1, 0, 0)])
    b.poly(mat, A[::-1]); b.poly(mat, D)


def dirty(b, W, D, z0, h, yc=0.0, k=.0016, mat='grime', sides='flbr'):
    """Dirt (or rubbed paint) on the four sides of a box, clear of the surface by k."""
    if not b.mid:
        return
    x, y0, y1, t = W / 2 + k, yc - D / 2 - k, yc + D / 2 + k, 1 / b.mats[mat]['tile']
    Q = dict(f=((-x, y0), (x, y0)), b=((x, y1), (-x, y1)), r=((x, y0), (x, y1)), l=((-x, y1), (-x, y0)))
    for s in sides:
        (ax, ay), (bx, by) = Q[s]; L, o = math.hypot(bx - ax, by - ay) * t, {'f': 0, 'b': .37, 'l': .61, 'r': .83}[s]
        b.poly(mat, [(ax, ay, z0), (bx, by, z0), (bx, by, z0 + h), (ax, ay, z0 + h)], [(o, 1), (o + L, 1), (o + L, 0), (o, 0)])


def rubbed(b, c, w, h, axis='y', sign=-1, k=.0014, mat='wear'):
    """One worn patch on a face."""
    if not b.hi:
        return
    x, y, z = c; t = 1 / b.mats[mat]['tile']; o = (x * 3.7 + z * 2.3) % 1
    if axis == 'y': q = [(x - w / 2, y + sign * k, z - h / 2), (x + w / 2, y + sign * k, z - h / 2), (x + w / 2, y + sign * k, z + h / 2), (x - w / 2, y + sign * k, z + h / 2)]
    elif axis == 'z': q = [(x - w / 2, y - h / 2, z + k), (x + w / 2, y - h / 2, z + k), (x + w / 2, y + h / 2, z + k), (x - w / 2, y + h / 2, z + k)]
    if axis == 'y' and sign > 0: q = q[::-1]
    u = [(o, 1), (o + w * t, 1), (o + w * t, 0), (o, 0)]; b.poly(mat, q, u if not (axis == 'y' and sign > 0) else u[::-1])


def hexbolt(b, c, r=.007, axis='y', sign=-1, mat='nickel', recess=False):
    """Hex head on a washer; recessed ones sit in a pressed cup."""
    if not b.hi:
        return
    U, V, W = b._frame(axis); c = np.asarray(c, float)
    if recess: b.lathe('dark', c, [(r * 1.9, 0), (r * 1.55, .0004), (0, .0005)], axis, 18, sign)
    b.lathe(mat, c, [(r * 1.55, 0), (r * 1.55, r * .16), (r * 1.4, r * .24), (0, r * .24)], axis, 16, sign); b.nut(mat, c + W * sign * r * .56, r, r * .70, axis)


def weld(b, p, q, r=.0035):
    """Bead with ripples between two points."""
    if not b.hi:
        return
    p, q = np.asarray(p, float), np.asarray(q, float); n = max(2, int(np.linalg.norm(q - p) / .009))
    b.tube('steel2', [p + (q - p) * k / n + (0, 0, .0007 * (k % 2)) for k in range(n + 1)], r, 6, 1)


# ── washers ─────────────────────────────────────────────────────────────────
def junction(b, x, z):
    """Electrical cabinet on the side of the big machine: door, hinges, lock, conduit, warning."""
    b.box('pgrey', (x, -.032, z), (.27, .064, .36), .010); b.rplate('pgrey', (x, -.070, z), .245, .335, .008, .010, .003)
    for q in (-.10, .10): b.cyl('nickel', (x - .124, -.070, z + q), .006, .045, 'z', 12)
    b.lathe('nickel', (x + .095, -.070, z), [(.012, 0), (.012, .004), (.008, .006), (0, .006)], 'y', 18, -1); b.box('dark', (x + .095, -.0768, z), (.003, .001, .012))
    lab(b, 'warn3', x - .02, -.070, z + .075, .096, .085); lab(b, 'isolated', x, -.070, z - .085, .200, .0286)
    b.tube('steel2', [(x, -.030, z - .18), (x, -.030, z - .30), (x, .010, z - .34)], .013, 12); b.nut('nickel', (x, -.030, z - .188), .019, .016)


def washer(kind):
    S = SEATS[kind]
    W, D, H = S['size']
    dx, dy, dz, R = S['drum']
    big, mid = kind == 'ind', kind == 'mk2'
    body, trim = S['body'], S['trim']

    def f(b):
        fy, by = -D / 2 + (.030 if not big else .07), D / 2 - .036
        z0 = .05 if not big else .17
        # feet or skid
        if big:
            for s in (-1, 1):                                             # I-beams
                for z, w, h in ((.012, .12, .018), (.080, .014, .125), (.150, .12, .018)):
                    b.box('safety', (s * (W / 2 - .13), 0, z), (w, D - .04, h), .002)
                for y in (-D * .30, D * .30):
                    for q in (-.038, .038):
                        hexbolt(b, (s * (W / 2 - .13) + q, y, .021), .010, 'z', 1)
                    b.box('rubber', (s * (W / 2 - .13), y, .002), (.15, .12, .008))
                for e in (-1, 1):                                          # welded gussets and beads along the web
                    weld(b, (s * (W / 2 - .13) + e * .008, -D * .46, .023), (s * (W / 2 - .13) + e * .008, D * .46, .023)); weld(b, (s * (W / 2 - .13) + e * .008, -D * .46, .140), (s * (W / 2 - .13) + e * .008, D * .46, .140))
                    b.box('safety', (s * (W / 2 - .13) + e * .032, -D * .40, .080), (.050, .008, .118), .002)
                rubbed(b, (s * (W / 2 - .13), 0, .159), .11, D * .9, 'z')
            for y in (-D * .28, D * .28):
                b.box('safety', (0, y, .09), (W - .26, .08, .10), .004)
        else:
            for sx in (-1, 1):
                for sy in (-1, 1):
                    gear.foot(b, sx * (W / 2 - .07), sy * (D / 2 - .09), z0 + .012, .030)
        # chassis: sides, floor, roof. The middle stays open for the drum and the service bay
        zs, hs = (z0 + H - .03) / 2, H - z0 - .03
        for s in (-1, 1):
            b.box(body, (s * (W / 2 - .014), (fy + by) / 2, zs), (.028, by - fy, hs), .006)
            if mid:                                                        # twin ribs along the sides
                for q in (-.16, .16):
                    b.box(body, (s * (W / 2 - .003), q, zs), (.014, .060, hs - .06), .006)
            if not mid:                                                    # ribs pressed into the sheet
                for q in ((-.02, .15) if not big else (-.36, -.12, .12, .36)):
                    b.box(body, (s * (W / 2 - .0005), q * (1 if big else .9), z0 + hs * .66), (.008, .030, hs * .46), .0078)
            for zz in (z0 + .035, z0 + hs - .030):                          # folded hems with recessed hex bolts
                b.box(body, (s * (W / 2 + .0008), (fy + by) / 2, zz), (.004, by - fy - .02, .034), .002)
                for q in range(5 if big else 4):
                    hexbolt(b, (s * (W / 2 + .0028), fy + .06 + q * (by - fy - .12) / (4 if big else 3), zz), .0058 if not big else .0085, 'x', s, 'nickel', True)
            with b.at(s * (W / 2 - .001 + (.004 if mid else 0)), 0, 0, rz=90 * s):
                b.louvers(body, (0 if mid else .10, 0, z0 + .20 * H), .16 if not mid else .20, 9 if not big else 14, .018, .007)
                if big:
                    b.louvers(body, (-.22, 0, z0 + .20 * H), .20, 14, .018, .007)
                    junction(b, .24 * s, H * .60)
        b.box('galv', (0, (fy + by) / 2, z0 + .012), (W - .03, by - fy, .024))
        b.box(body, (0, 0, H - .020), (W, D - .012, .040), .010)
        b.box('dark', (0, dy + R * .75 + .055, dz), (W - .06, .006, 2 * R + .06))
        # front: panel band, plate with the porthole, lower hatch
        pb = .135 * H if not big else .20
        cellh = min(2 * R + .150, H - .04 - pb - z0 - .04)
        ct, cb = dz + cellh / 2, dz - cellh / 2
        with b.at(0, fy, dz, rx=90):
            b.plate_holes(body, 0, 0, 0, [(dx, 0, R + .030, W - .012, cellh)], seg=48)
        for z1, z2 in ((ct, H - .040), (z0, cb)):
            if z2 - z1 > .004:
                b.box(body, (0, fy + .010, (z1 + z2) / 2), (W - .012, .020, z2 - z1), .002)
        # door: rolled steel ring, rubber seal, domed glass, hinge and cam lock
        yd = fy - .004
        b.lathe('stain', (dx, yd, dz), [(R + .056, 0), (R + .056, .006), (R + .050, .020), (R + .030, .026), (R - .002, .020), (R - .012, .008), (R - .012, -.030)], 'y', 48, -1)
        b.lathe('rubber', (dx, yd, dz), [(R - .008, .010), (R - .016, .013), (R - .024, .010), (R - .026, .002), (R - .018, -.006), (R - .026, -.014), (R - .016, -.022), (R - .024, -.030), (R - .012, -.044), (R + .020, -.050)], 'y', 48, -1, 80)
        b.lathe('clear', (dx, yd, dz), [(R - .018, .008), (R * .80, .018), (R * .45, .026), (0, .029)], 'y', 40, -1)      # two panes with a steel spacer
        b.disc('clear', (dx, yd + .012, dz), R - .030, 'y', -1, 40)
        b.lathe('stain', (dx, yd + .012, dz), [(R - .030, 0), (R - .030, .004), (R - .038, .004), (R - .038, 0)], 'y', 48, -1)
        b.bore('dark', (dx, (fy + dy + R * .75 + .05) / 2, dz), R + .024, abs(dy + R * .75 + .05 - fy), 'y', 40)        # outer tub around the drum
        hx = -(R + .058)
        for q in ((-.10, .10) if not big else (-.20, .20)):
            b.box('stain', (hx, yd - .012, dz + q), (.060, .024, .052), .006)
            b.cyl('nickel', (hx - .026, yd - .014, dz + q), .012, .062, 'z', 14)
        kx = R + .060
        g2 = 1.35 if big else 1.0                                          # cam lock with a knurled grip
        b.box('stain', (kx, yd - .010, dz), (.040 * g2, .022, .150 * g2), .006)
        for q in (-.056, .056): hexbolt(b, (kx, yd - .021, dz + q * g2), .0052 * g2)
        for q in (-.034, .034): b.cyl('stain', (kx, yd - .036, dz + q * g2), .0065 * g2, .036, 'y', 14)
        b.lathe('stain', (kx, yd - .054, dz - .050 * g2), [(0, 0), (.007, .001), (.0095, .005), (.0095, .012), (.0085, .014)], 'z', 20, 1); b.cyl('knurl', (kx, yd - .054, dz), .0092 * g2, .072 * g2, 'z', 22); b.lathe('stain', (kx, yd - .054, dz + .036 * g2), [(.0085, 0), (.0095, .002), (.0095, .009), (.007, .013), (0, .014)], 'z', 20, 1)
        rubbed(b, (kx, yd - .0205, dz), .036 * g2, .13 * g2)
        if big:                                                            # safety cage in front of the glass
            b.guard((dx, yd - .034, dz), R * .98, 'y', 5, 8, .004, 'nickel', .020)
        elif b.hi:
            for q in range(12):
                a = 2 * math.pi * q / 12 + .13
                b.screw((dx + math.cos(a) * (R + .042), yd - .020, dz + math.sin(a) * (R + .042)), .0055)
        # control band
        pz, ph = H - .044 - pb / 2, pb - .020
        b.rframe('stain', (0, fy - .007, pz), W - .056, ph - .006, .005, .008, .002); b.rplate(trim, (0, fy - .008, pz), W - .050, ph, .010, .012, .003)
        k = ph / .118
        lx = -W / 2 + .050
        b.rplate('stain', (lx + .062 * k, fy - .012, pz), .118 * k, ph - .024, .006, .008, .002)       # detergent drawer
        b.rplate('dark', (lx + .062 * k, fy - .0155, pz - ph * .22), .060 * k, .014 * k, .003, .004, .001)
        g = lx + .170 * k
        b.lathe('stain', (g, fy - .008, pz), [(.036 * k, 0), (.036 * k, .010), (.031 * k, .013), (.031 * k, .008)], 'y', 28, -1)
        b.disc('watlas', (g, fy - .0165, pz), .031 * k, 'y', -1, 28, 'w_dial')
        b.poly('watlas', [(g + .052 * k, fy - .0085, pz - .024 * k), (g + .160 * k, fy - .0085, pz - .024 * k), (g + .160 * k, fy - .0085, pz + .020 * k), (g + .052 * k, fy - .0085, pz + .020 * k)], rect='w_wlcd')
        b.rframe('pblack', (g + .106 * k, fy - .0105, pz - .002 * k), .112 * k, .048 * k, .004 * k, .004, .001)
        bx = g + .188 * k                                                  # membrane keys, each with its own tiny lamp
        for q in range(3 if not big else 5):
            b.rplate(('silicone', 'silicone', 'pteal', 'silicone', 'pred')[q], (bx + q * .031 * k, fy - .0105, pz - .008 * k), .024 * k, .024 * k, .003, .005, .001)
            b.lathe(('em_green', 'em_amber', 'em_teal', 'em_teal', 'em_red')[q], (bx + q * .031 * k, fy - .008, pz + .020 * k), [(.0030, 0), (.0026, .0014), (0, .002)], 'y', 12, -1)
        bw = min(.140 * k, W / 2 - .034 - (bx + (3 if not big else 5) * .031 * k - .012 * k))
        lab(b, {'mk1': 'mk1', 'mk2': 'mk2', 'ind': 'mk3'}[kind], W / 2 - .034 - bw / 2, fy - .008, pz, bw, bw * 84 / 300, .003)
        for sx in (-1, 1): b.screw((sx * (W / 2 - .034), fy - .008, pz + ph * .36), .0035)
        # service hatch below the drum
        hz = (z0 + cb) / 2 + .004
        hh = cb - z0 - .030
        if hh > .05:
            b.rplate(body, (-W * .20, fy - .005, hz), W * .42, hh, .006, .010, .002)
            for sx in (-1, 1):
                for sz in (-1, 1):
                    b.screw((-W * .20 + sx * (W * .21 - .016), fy - .005, hz + sz * (hh / 2 - .016)), .006)
            lab(b, 'use', W * .27, fy, hz, min(.17, W * .22), min(.17, W * .22) * 90 / 230)
        # ── rear: frame around the service bay
        cx, cy, cz, cw, ch = S['cover']
        with back(b, by):
            b.rframe(body, (0, -.012, cz), cw - .050, ch - .050, .075 if not big else .16, .030, .003)
            for zz in ((z0 + cz - ch / 2) / 2, (cz + ch / 2 + H - .04) / 2):
                b.box(body, (0, .004, zz), (W - .03, .018, max(.02, abs((z0 if zz < cz else H - .04) - (cz - ch / 2 if zz < cz else cz + ch / 2)) + .02)))
        # tub, spokes, pulley and belt inside the bay
        ty = dy + R * .75 + .065
        Rt = min(R * .96, cw / 2 - .035)
        b.lathe('stain', (dx, ty, dz), [(Rt, 0), (Rt, .030), (Rt * .92, .050), (Rt * .60, .056), (Rt * .56, .044), (Rt * .24, .044), (Rt * .22, .060), (0, .060)], 'y', 44, 1)
        for q in range(6):
            a = math.pi / 3 * q
            with b.at(dx, ty + .058, dz, ry=math.degrees(a)):
                b.box('galv', (0, 0, Rt * .56), (.034 * (1 + big), .016, Rt * .66), .003)
        b.lathe('ribbed', (dx, ty + .056, dz), [(Rt * .80, 0), (Rt * .87, 0), (Rt * .87, .016), (Rt * .80, .016)], 'y', 48, 1); b.nut('nickel', (dx, ty + .066, dz), .016 * (1 + big), .014, 'y')
        mx, my, mz = S['motor']
        for s in (-1, 1):                                                  # belt runs down to the motor
            p0, p1 = np.array((dx + s * Rt * .835, ty + .064, dz - Rt * .10)), np.array((mx + s * .032, ty + .064, mz + .012)); u = (p1 - p0) / np.linalg.norm(p1 - p0)
            with b.at(*((p0 + p1) / 2), ry=math.degrees(math.atan2(-u[0], -u[2]))):                 # flat ribbed V-belt
                b.box('ribbed', (0, 0, 0), (.009, .016, float(np.linalg.norm(p1 - p0))), .001)
            top = (dx + s * Rt * .88, ty + .012, dz - Rt * .52)
            foot = (dx + s * (cw / 2 - .06), ty + .012, z0 + .05)
            if big:                                                        # hydraulic dampers
                m = [(a * .45 + c * .55) for a, c in zip(top, foot)]
                b.tube('nickel', [top, m], .011, 10)
                b.tube('pblack', [m, foot], .022, 12)
            elif b.mid:                                                    # coil springs
                n = 40
                b.tube('nickel', [tuple(a + (c - a) * q / n + e for a, c, e in zip(top, foot, (.018 * math.cos(q * 1.26), .018 * math.sin(q * 1.26), 0))) for q in range(n + 1)], .0032, 5)
        b.box('galv', (0, my, z0 + .040), (cw - .04, .30 if not big else .36, .010), .002)       # shelf for the motor
        if b.mid:
            loom = ('c_red', 'c_blue', 'c_yellow', 'c_red', 'c_yellow', 'c_blue') if b.hi else ('c_red', 'c_blue', 'c_yellow')
            for q, c in enumerate(loom):
                x, yy = -cw / 2 + .055 + (q % 3) * .008, (q // 3) * .008
                b.tube('atlas2', [(x + q * .012, my + .03 + yy, mz + .03), (x, my + .09 + yy, mz + .09), (x, my + .09 + yy, dz), (x + .012, my + .085 + yy, cz + ch / 2 - .10), (x + .10 + q * .012, ty + .05, cz + ch / 2 - .075)], .0036, 6, rect=c)
            for q in range(4 if b.hi else 0):                               # zip ties hold the bundle
                zz = mz + .12 + q * (cz + ch / 2 - .16 - mz - .12) / 3
                b.rframe('pblack', (-cw / 2 + .063, my + .076, zz), .026, .0045, .002, .034, .0006); b.box('pblack', (-cw / 2 + .047, my + .080, zz), (.008, .008, .007), .001); b.box('pblack', (-cw / 2 + .041, my + .068, zz + .001), (.003, .020, .001))
        # valves and hoses on the outside
        with back(b, D / 2 - .036):
            if mid or big:
                k2 = 1.5 if big else 1.0
                for q, m in enumerate(('brass', 'brass') if mid else ('stain', 'stain', 'copper')):
                    x = -W / 2 + .050 * k2 + q * .062 * k2
                    z = H - .11 * k2
                    if x > -cw / 2 - .01 and not big:
                        z = H - .060
                    b.cyl(m, (x, -.014, z), .014 * k2, .036, 'y', 14)
                    b.nut(m, (x, -.006, z), .020 * k2, .010, 'y'); b.box(m, (x, -.030, z), (.026 * k2, .020, .026 * k2), .004)
                    b.box('pred', (x, -.041, z + .012 * k2), (.044 * k2, .004, .010), .001)
        for q in range(2):                                                  # braided water and chemical hoses with brass unions
            r2 = .0085 if not (mid or big) else .010 if mid else .015; hx = W / 2 - .008 - r2 * 1.55 - q * r2 * 3.0
            top, low = (hx, D / 2 - .020, H * (.74 - q * .05)), (hx - .012, D / 2 - .022, z0 + .07 + q * .03)
            b.tube('braid', [top, (hx, D / 2 - .012, top[2] - .09), (hx + .004, D / 2 - .013, (top[2] + low[2]) / 2), (hx - .004, D / 2 - .012, low[2] + .08), low], r2, 12)
            for p, e in ((top, 1), (low, -1)): b.nut('brass', (p[0], p[1], p[2] + e * .010), r2 * 1.55, .020, 'z'); b.lathe('brass', p, [(r2 * 1.18, -.016), (r2 * 1.30, -.008), (r2 * 1.18, .0)], 'z', 16, 1); b.cyl('brass', (p[0], p[1], p[2] + e * .026), r2 * .95, .016, 'z', 12)
        # a drum of detergent on the industrial machine
        if big:
            b.box('abs', (W / 2 - .10, -D / 2 + .035, .30), (.13, .10, .20), .012)
            with b.at(0, 0, 0):
                lab(b, 'soap', W / 2 - .10, -D / 2 - .015, .30, .10, .125)
        dirty(b, W + .006, D - .012 - (.10 if big else .054), z0, H * .34, yc=(fy + by) / 2 - .0)
        dirty(b, W + (.022 if mid else .010), by - fy + .002, z0, H * .36, (fy + by) / 2, sides='flr')
        rubbed(b, (0, 0, H), W * .92, D * .88, 'z')
    return f


def drum(kind):
    S = SEATS[kind]
    R = S['drum'][3] * .955
    L = R * .75

    def f(b):
        # perforated shell seen from the front, back plate with a pressed star, three lifters
        b.bore('perf', (0, L / 2 + .02, 0), R, L, 'y', 44)
        b.disc('perf', (0, L + .018, 0), R, 'y', -1, 44)
        b.lathe('stain', (0, .02, 0), [(R, 0), (R, .010), (R - .016, .012), (R - .018, 0)], 'y', 44, -1)
        for q in range(3):
            with b.at(0, 0, 0, ry=120 * q):
                nq, y0, y1 = 12 if b.hi else 6, .030, L - .004            # curved lifter: grows out of the wall, slightly twisted
                hump = [((v / nq - .5) * .46, R * (.996 - .26 * max(0.0, math.cos(math.pi * (v / nq - .5))) ** 1.4)) for v in range(nq + 1)]
                at = lambda v, y: (-math.sin(hump[v][0] + .16 * (y - y0) / (y1 - y0)) * hump[v][1], y, -math.cos(hump[v][0] + .16 * (y - y0) / (y1 - y0)) * hump[v][1])  # noqa: E731,B023
                def nrm(v): p, q = np.subtract(at(max(v - 1, 0), y0), 0), np.subtract(at(min(v + 1, nq), y0), 0); d = q - p; return (d[2], 0, -d[0])  # noqa: E301,E702,E704
                for v in range(nq):
                    q = [at(v, y0), at(v + 1, y0), at(v + 1, y1), at(v, y1)]; nn = [nrm(v), nrm(v + 1), nrm(v + 1), nrm(v)]
                    if np.dot(np.cross(np.subtract(q[1], q[0]), np.subtract(q[2], q[0])), (0, 0, 1)) < 0: q, nn = q[::-1], nn[::-1]
                    sg = 1 if np.dot(nn[0], (0, 0, 1)) > 0 else -1; b.poly('stain', q, normals=[tuple(sg * c for c in e) for e in nn])
                cap = [at(v, y0) for v in range(nq + 1)]; b.poly('stain', cap if np.cross(np.subtract(cap[nq // 2], cap[0]), np.subtract(cap[-1], cap[0]))[1] < 0 else cap[::-1])
                b.box('stain', (0, L + .008, -R * .45), (R * .14, .012, R * .72), .004)
        b.lathe('stain', (0, L + .016, 0), [(R * .20, 0), (R * .18, .016), (0, .020)], 'y', 24, -1)
    return f


def dirty_plate(b, w, h, y):
    if b.mid: b.poly('grime', [(-w / 2, y, -h / 2 + .012), (w / 2, y, -h / 2 + .012), (w / 2, y, -h * .12), (-w / 2, y, -h * .12)], [(0, 1), (w / .8, 1), (w / .8, 0), (0, 0)])


def cover(kind):
    S = SEATS[kind]
    x, y, z, w, h = S['cover']
    bx, by, bz = S['button']

    def f(b):
        with b.at(0, 0, 0, rz=180):                                        # looks to +Y
            skin = {'mk1': 'stain', 'mk2': 'charcoal', 'ind': 'galv'}[kind]
            b.rplate(skin, (0, -.010, 0), w, h, .020, .014, .004)
            b.rplate('rubber', (0, .008, 0), w - .012, h - .012, .008, .010, .001); b.box('galv', (0, .014, 0), (w - .06, .004, h - .06))       # seal, liner
            b.rframe(skin, (0, -.0125, 0), w - .070, h - .070, .010, .004, .0018)                                   # stiffening bead around the edge
            for s in (-1, 1):
                b.louvers(skin, (s * w * .23, -.010, -h * .30), w * .36, 9, .018, .009)
                for t in (-1, 1):
                    b.lathe('dark', (s * (w / 2 - .035), -.0102, t * (h / 2 - .035)), [(.013, 0), (.013, .0006), (0, .0006)], 'y', 18, -1)
                p = (s * (w / 2 - .017), -.010, 0); b.lathe('nickel', p, [(.0105, 0), (.0105, .003), (.008, .005), (0, .005)], 'y', 18, -1); b.box('dark', (p[0], -.0152, 0), (.013, .0008, .0026))    # captive quarter turn
            lab(b, 'service', w * .10, -.010, h * .285, w * .62, w * .62 * 176 / 460, .0012); lab(b, 'isolated', w * .0, -.010, h * .085, w * .46, w * .46 / 7, .0010)
            b.rplate('dark', (0, -.0104, -h * .085), w * .24, .034, .004, .012, .0006); b.tube('stain', [(-w * .10, -.012, -h * .085), (-w * .085, -.028, -h * .085), (w * .085, -.028, -h * .085), (w * .10, -.012, -h * .085)], .0055, 10)
            rubbed(b, (0, -.010, -h * .085), w * .5, h * .16); dirty_plate(b, w - .03, h, -.0115)
            q = (-(bx - x), bz - z)                                          # the test button, mirrored because we look from behind
            b.lathe('stain', (q[0], -.010, q[1]), [(.024, 0), (.024, .006), (.018, .009), (.018, .004)], 'y', 26, -1)
            b.lathe('pred', (q[0], -.012, q[1]), [(.0165, 0), (.0165, .010), (.012, .014), (0, .015)], 'y', 24, -1)
    return f


def motor(worn):
    """Finned induction motor on a slotted plate. Same seat, plate and pulley position as ever."""
    def f(b):
        coil, shell, plate = ('copper', 'pgrey', 'galv') if not worn else ('blued', 'blued', 'steel2')
        with b.at(0, 0, 0, rz=180):
            L, r = .20, .080; fy = -L / 2 + .032
            b.lathe(shell, (0, L / 2 - .048, 0), [(r, .0), (r, L - .092), (r * .97, L - .088)], 'y', 40, -1)
            for q in range(30 if b.hi else 15 if b.mid else 0):                                       # cast ribs along the body
                with b.at(0, 0, 0, ry=12 * q * (1 if b.hi else 2)): b.box(shell, (0, .004, r + .0065), (.0034, L - .100, .016), .0008)
            # fan shroud with a wire grille at the far end
            b.lathe('pblack', (0, L / 2 - .050, 0), [(r + .013, 0), (r + .015, -.004), (r + .015, -.040), (r + .008, -.050), (r * .74, -.050)], 'y', 40, -1); b.disc('hex', (0, L / 2 - .0005, 0), r * .75, 'y', 1, 32)
            for q in range(3): a = math.radians(30 + 120 * q); b.screw((math.cos(a) * (r + .015), L / 2 - .025, math.sin(a) * (r + .015)), .003, 'y', -1)
            # drive end: bell with vent slots, windings glow through
            b.lathe(shell, (0, fy, 0), [(r + .010, -.012), (r + .010, .002), (r + .004, .008), (r * .92, .010)], 'y', 40, -1); b.disc('dark', (0, fy + .016, 0), r * .95, 'y', -1, 32)
            for q in range(16 if b.mid else 8):
                a = 2 * math.pi * q / 16 * (1 if b.mid else 2)
                with b.at(math.sin(a) * r * .70, fy + .004, math.cos(a) * r * .70, ry=math.degrees(a)): b.box(coil, (0, 0, 0), (.020, .024, .026), .009); b.torus(coil, (0, -.010, 0), .0105, .0032, 'y', 12, 6) if b.hi else None
            for q in range(6):
                with b.at(0, 0, 0, ry=60 * q): b.box(shell, (0, fy - .008, r * .68), (.015, .008, r * .58), .003)
            b.lathe(shell, (0, fy, 0), [(r * .44, -.010), (r * .44, .012), (r * .38, .018), (r * .24, .019), (r * .24, .014), (0, .014)], 'y', 32, -1); b.cyl('nickel', (0, fy - .035, 0), .0095, .055, 'y', 18)
            b.lathe('stain' if not worn else 'steel2', (0, fy - .028, 0), [(.012, 0), (.036, 0), (.036, .004), (.027, .009), (.027, .013), (.036, .018), (.036, .022), (.012, .022)], 'y', 36, -1); b.lathe('ribbed', (0, fy - .028, 0), [(.0285, .0065), (.0315, .0075), (.0315, .0145), (.0285, .0155)], 'y', 32, -1); b.box('dark', (0, fy - .0565, .0065), (.004, .012, .004))
            # slotted base, feet, bolts
            b.box(plate, (0, 0, -.110), (.29, .17, .010), .002)
            for s in (-1, 1):
                b.box(shell, (s * .052, 0, -.092), (.030, .125, .028), .005); b.box(shell, (s * .060, 0, -.1025), (.058, .125, .007), .002)
                for t in (-1, 1): hexbolt(b, (s * .078, t * .048, -.099), .0065, 'z', 1)
                for t in (-1, 1): b.box('dark', (s * .122, t * .050, -.1049), (.012, .036, .0004)); b.cyl('dark', (s * .122, t * .068, -.1049), .006, .0004, 'z', 14); b.cyl('dark', (s * .122, t * .032, -.1049), .006, .0004, 'z', 14)
            # terminal box with lid, brass gland, cable
            b.box('pblack', (.046, .005, r + .022), (.066, .074, .036), .006); b.box('pblack', (.046, .005, r + .042), (.070, .078, .007), .003)
            for sx in (-1, 1):
                for sy in (-1, 1): b.screw((.046 + sx * .028, .005 + sy * .032, r + .0455), .003, 'z', 1)
            b.gland((.080, .010, r + .022), .0085, 'x', 1, 'brass'); b.tube('cable', [(.092, .010, r + .022), (.112, .016, r + .014), (.122, .034, r - .020), (.118, .050, r - .055)], .0052, 10, caps=True)

            with b.at(-.030, -.004, r * .985 + .0155, ry=-20): b.box('stain', (0, 0, 0), (.062, .036, .0014), 0, faces={'u': ('watlas', 'w_motor')})
            # condition tag on a wire, readable from the service side
            b.tube('nickel', [(.046, -.034, r + .034), (.036, -.070, r + .040), (.026, -.0905, r + .026)], .0009, 5)
            with b.at(.026, -.0905, r - .004, rx=-4, ry=5): lab(b, 'used' if worn else 'new', 0, 0, 0, .040, .040 * 180 / 130, .0012); b.lathe('brass', (0, -.0012, .0222), [(.0040, 0), (.0040, .0008), (.0024, .0010), (.0024, 0)], 'y', 14, -1)
            if worn:                                                                    # carbon dust and an oil run
                dirty(b, .292, .172, -.115, .010, 0, .0008); rubbed(b, (0, 0, -.105), .27, .15, 'z', mat='grime'); b.disc('grime', (0, fy - .0125, 0), r * .9, 'y', -1, 24)
    return f


def led(kind, mat):
    S = SEATS[kind]
    W, D, H = S['size']
    x, y, z, R = S['drum']
    fy = -D / 2 + (.030 if kind != 'ind' else .07)

    def f(b):
        b.lathe(mat, (x, fy - .004, z), [(R + .0720, 0), (R + .0720, .006), (R + .0590, .006), (R + .0590, 0)], 'y', 56, -1)
        pb = .135 * H if kind != 'ind' else .20
        b.box(mat, (0, fy - .0085, H - .044 - pb + .006), (W - .09, .004, .005))
    return f


for k_, S_ in SEATS.items():
    W_, D_, H_ = S_['size']
    n_ = 'washer_' + k_
    prop(n_, washer(k_), one((0, 0, H_ / 2), (W_, D_ - .02, H_)), HOLLOW, 80, ground=True)
    prop(n_ + '_drum', drum(k_), None, lod=50)
    prop(n_ + '_cover', cover(k_), None, lod=50)
    for st_, m_ in (('off', 'dark'), ('on', 'em_teal'), ('run', 'em_blue'), ('done', 'em_green'), ('fault', 'em_amber')):
        prop(n_ + '_led_' + st_, led(k_, m_), None, lod=60)
prop('motor', motor(False), None, lod=30)
prop('motor_worn', motor(True), None, lod=30)
prop('screw', lambda b: (b.lathe('nickel', (0, -.004, 0), [(.0115, 0), (.0115, .003), (.0085, .0065), (0, .0072)], 'y', 24, 1), b.box('dark', (0, .0030, 0), (.0135, .0012, .0026)), b.box('dark', (0, .0030, 0), (.0026, .0012, .0135)), b.cyl('nickel', (0, -.016, 0), .0040, .024, 'y', 10)), None, lod=20)
prop('bolt', lambda b: (b.cyl('nickel', (0, .004, 0), .0125, .011, 'y', 6), b.cyl('nickel', (0, -.003, 0), .0165, .003, 'y', 20), b.cyl('nickel', (0, -.018, 0), .0060, .030, 'y', 10)), None, lod=20)


# ── storage ─────────────────────────────────────────────────────────────────
SHELF = [.16, .62, 1.08, 1.54]


def rack(b):
    """Boltless rack: punched posts, galvanised beams with hooks, OSB decks that splinter at the edge."""
    W, D, H = 1.20, .52, 1.90
    for sx in (-1, 1):
        for sy in (-1, 1):
            x, y = sx * (W / 2 - .020), sy * (D / 2 - .020)
            b.box('pblack', (x, sy * (D / 2 - .002), H / 2 + .005), (.040, .004, H - .01), .0012); b.box('pblack', (sx * (W / 2 - .002), y, H / 2 + .005), (.004, .040, H - .01), .0012)
            b.box('pblack', (sx * (W / 2 - .038), sy * (D / 2 - .007), H / 2 + .005), (.003, .012, H - .01), .0008)
            b.box('plastic', (x, y, .006), (.052, .052, .012), .003); b.box('plastic', (x, y, H - .001), (.046, .046, .006), .002)
            for q in range(22 if b.hi else 0):                              # keyholes on both faces
                z = .10 + q * .080
                b.cyl('dark', (x, sy * (D / 2 + .0002), z + .007), .0058, .0008, 'y', 12); b.box('dark', (x, sy * (D / 2 + .0002), z - .004), (.0055, .0008, .020))
                b.cyl('dark', (sx * (W / 2 + .0002), y, z + .007), .0058, .0008, 'x', 12); b.box('dark', (sx * (W / 2 + .0002), y, z - .004), (.0008, .0055, .020))
        for z in (.50, 1.42):
            b.box('pblack', (sx * (W / 2 - .004), 0, z), (.004, D - .05, .030), .001)
            for t in (-1, 1): b.tube('pblack', [(sx * (W / 2 - .010), -t * (D / 2 - .05), z - .20), (sx * (W / 2 - .010), t * (D / 2 - .05), z + .20)], .004, 6, 1) if z < 1 else None
    for i, z in enumerate(SHELF):
        for s in (-1, 1):
            b.box('galv', (0, s * (D / 2 - .010), z - .022), (W - .045, .012, .044), .002); b.box('galv', (0, s * (D / 2 - .018), z - .042), (W - .045, .022, .004), .001); b.box('galv', (s * (W / 2 - .012), 0, z - .022), (.010, D - .050, .044), .002)
            for t in (-1, 1):                                               # hook plates with a safety pin
                b.box('galv', (t * (W / 2 - .030), s * (D / 2 + .0012), z - .022), (.044, .003, .052), .001)
                hexbolt(b, (t * (W / 2 - .030), s * (D / 2 + .0027), z - .010), .0045, 'y', s)
        b.box('osb', (0, 0, z - .006), (W - .050, D - .040, .012), 0, faces={k: ('osbedge', None) for k in 'fblr'})
        if b.hi:
            r = np.random.default_rng(60 + i)
            for q in range(16):                                             # splinters
                x, s, L = r.uniform(-.52, .52), r.choice((-1, 1)), r.uniform(.012, .034)
                b.poly('osbedge', [(x, s * (D / 2 - .0195), z - .001), (x + L, s * (D / 2 - .0195), z - .003), (x + L * .8, s * (D / 2 - .0165), z + .001)][::s]); b.poly('osbedge', [(x, s * (D / 2 - .0195), z - .001), (x + L, s * (D / 2 - .0195), z - .003), (x + L * .8, s * (D / 2 - .0165), z + .001)][::-s])
            rubbed(b, (r.uniform(-.1, .1), 0, z), .8, .4, 'z', k=.0006, mat='wear')
    dirty(b, W, D, .012, .30)


def cage(b):
    W, D, H = 1.30, .84, 1.94
    for sx in (-1, 1):
        for sy in (-1, 1):                                                  # angle iron corners on foot plates
            x, y = sx * W / 2, sy * D / 2
            b.box('charcoal', (x - sx * .025, y - sy * .003, H / 2), (.050, .006, H), .0015); b.box('charcoal', (x - sx * .003, y - sy * .025, H / 2), (.006, .050, H), .0015)
            b.box('charcoal', (x - sx * .030, y - sy * .030, .004), (.060, .060, .008), .002); hexbolt(b, (x - sx * .034, y - sy * .034, .008), .008, 'z', 1)
            for z in (.060, H - .045): weld(b, (x - sx * .010, y - sy * .0075, z), (x - sx * .045, y - sy * .0075, z))
    for z in (.045, H - .025):
        for s in (-1, 1):
            b.box('charcoal', (0, s * (D / 2 - .020), z), (W - .1, .040, .050), .004); b.box('charcoal', (s * (W / 2 - .020), 0, z), (.040, D - .1, .050), .004)
    b.box('galv', (0, 0, .076), (W - .06, D - .06, .012)); b.box('galv', (0, 0, H - .012), (W - .06, D - .06, .008))
    for z in (.70, 1.30):
        b.box('galv', (0, .02, z), (W - .10, D - .16, .014), .002)
        for s in (-1, 1): b.box('galv', (0, .02 + s * (D / 2 - .083), z - .010), (W - .10, .006, .030), .001); b.box('charcoal', (s * (W / 2 - .046), .02, z - .016), (.020, D - .16, .018), .002)
        rubbed(b, (0, .02, z + .007), W - .2, D - .22, 'z')
    b.box('pblack', (0, -D / 2 + .070, H - .040), (W - .14, .030, .016), .003); b.box('em_lamp', (0, -D / 2 + .070, H - .049), (W - .17, .014, .003), skip='u')
    b.tube('cable', [(W / 2 - .09, -D / 2 + .075, H - .045), (W / 2 - .055, -D / 2 + .075, H - .07), (W / 2 - .052, -D / 2 + .068, H * .5), (W / 2 - .052, -D / 2 + .068, .10)], .004, 6)
    st = .050 if b.hi else .10 if b.mid else .25
    th = .0040 if b.hi else .0055
    def mesh(w, h, zc):  # noqa: E301
        for q in range(round(w / st) + 1): b.box('nickel', (-w / 2 + q * w / round(w / st), 0, zc), (th, th, h), skip='ud')
        for q in range(round(h / st) + 1): b.box('nickel', (0, .0038, zc - h / 2 + q * h / round(h / st)), (w, th, th), skip='lr')
    for s in (-1, 1):
        with b.at(s * (W / 2 - .020), 0, 0, rz=90): mesh(D - .10, H - .12, H / 2 + .01)
    with b.at(0, D / 2 - .020, 0): mesh(W - .10, H - .12, H / 2 + .01)
    for s in (-1, 1):                                                       # double door on piano hinges
        dw = (W - .11) / 2
        with b.at(s * (dw / 2 + .003), -D / 2 + .022, 0):
            for x in (-dw / 2 + .015, dw / 2 - .015): b.box('charcoal', (x, 0, H / 2 + .01), (.030, .030, H - .12), .003)
            for z in (.090, H - .070, 1.0): b.box('charcoal', (0, 0, z), (dw - .06, .030, .034), .003)
            mesh(dw - .06, H - .20, H / 2 + .01)
            for z in (.108, 1.018, .982, H - .088):
                for x in (-1, 1): weld(b, (x * (dw / 2 - .033), -.0145, z), (x * (dw / 2 - .055), -.0145, z), .0028)
        n = 24 if b.hi else 1
        for q in range(n): b.cyl('nickel', (s * (W / 2 - .050), -D / 2 + .004, .11 + (q + .5) * (H - .20) / n), .0068, (H - .20) / n - .003, 'z', 10)
        for z in (.35, 1.0, 1.60): hexbolt(b, (s * (W / 2 - .035), -D / 2 + .0002, z), .006)
    b.box('nickel', (-.045, -D / 2 + .003, 1.0), (.090, .010, .052), .003); b.box('nickel', (.052, -D / 2 + .001, 1.0), (.105, .006, .040), .002); b.box('dark', (.030, -D / 2 - .0025, 1.0), (.010, .001, .026))
    for x in (-.075, -.052, .080, .096): hexbolt(b, (x, -D / 2 - .002, 1.0), .0048)
    b.torus('nickel', (.030, -D / 2 - .010, 1.0), .012, .0035, 'x', 20, 8)
    b.box('brass', (.030, -D / 2 - .014, .950), (.052, .024, .048), .007); b.lathe('nickel', (.030, -D / 2 - .014, .926), [(.007, 0), (.007, .002), (0, .002)], 'z', 14, -1)
    b.tube('stain', [(.014, -D / 2 - .014, .972), (.014, -D / 2 - .014, 1.000), (.030, -D / 2 - .014, 1.014), (.046, -D / 2 - .014, 1.000), (.046, -D / 2 - .014, .972)], .0042, 10)
    dirty(b, W, D, .004, .34, sides='flbr'); dirty(b, W, D, .010, .16, mat='wear', k=.0022)


def safe(b):
    """The box of the safe. The door is a model of its own that swings open."""
    W, D, H = .94, .86, 1.70
    y0, y1, t = -.380, .420, .075
    b.box('charcoal', (0, y1 - t / 2, H / 2 + .01), (W, t, H - .02), .014)
    for s in (-1, 1): b.box('charcoal', (s * (W / 2 - t / 2), (y0 + y1 - t) / 2 + .004, H / 2 + .01), (t, y1 - y0 - t + .008, H - .02), .014)
    b.box('charcoal', (0, (y0 + y1 - t) / 2 + .004, H - .0375), (W - .02, y1 - y0 - t + .008, .075), .010); b.box('charcoal', (0, (y0 + y1 - t) / 2 + .004, .064), (W - .02, y1 - y0 - t + .008, .108), .010)
    b.box('pblack', (0, .02, .030), (W - .04, D - .10, .06), .006)
    iw, id_ = W - 2 * t, y1 - t - y0
    b.rframe('stain', (0, y0 + .004, .8655), iw - .012, 1.505, .014, .030, .003)                               # machined door seat
    b.box('soft', (0, y1 - t - .004, .87), (iw, .006, 1.50))
    for s in (-1, 1): b.box('soft', (s * (iw / 2 - .003), y0 + id_ / 2 + .02, .87), (.006, id_ - .05, 1.50))
    for z in (.120, .600, 1.080):
        b.box('galv', (0, .035, z - .006), (iw - .010, .56, .012), .002); b.box('galv', (0, -.244, z - .014), (iw - .010, .004, .028), .001)
    b.box('pblack', (0, -.30, 1.606), (.50, .022, .012), .003); b.box('em_lamp', (0, -.30, 1.599), (.46, .012, .002), skip='u')
    for z in (.36, 1.36):                                                    # barrels of the hinges, lower half
        b.lathe('stain', (-.425, -.405, z - .085), [(0, 0), (.018, .002), (.021, .006), (.021, .080)], 'z', 22, 1); b.box('stain', (-.440, -.386, z - .045), (.034, .030, .070), .005)
    b.box('pblack', (.27, y0 - .0045, 1.667), (.20, .010, .030), .004)
    for q in range(4): b.lathe('dark', (.205 + q * .043, y0 - .0095, 1.667), [(.0065, 0), (.0065, .001), (.005, .001)], 'y', 16, -1)
    dirty(b, W, y1 - y0, .02, .36, (y0 + y1) / 2, sides='flbr'); rubbed(b, (0, .02, H), W * .8, .6, 'z')


def safe_door(b):
    """Origin on the hinge line, closed position. Looks to -Y."""
    H = 1.70; ox, oy = .425, .405
    with b.at(ox, oy, 0):
        fy = -.38; z = .868
        b.rplate('charcoal', (0, fy - .026, z), .836, 1.528, .024, .018, .005); b.rplate('pblack', (0, fy - .003, z), .800, 1.492, .010, .016, .002)
        b.box('stain', (0, fy + .034, z), (.752, .054, 1.470), .008); b.box('pgrey', (0, fy + .064, z), (.66, .010, 1.36), .004)
        for q in range(5):                                                   # bolts of the lock on the free edge
            b.cyl('nickel', (.385, fy + .040, .32 + q * .275), .017, .040, 'x', 20)
        if b.hi:
            for sx in (-1, 1):
                for q in range(6): hexbolt(b, (sx * .31, fy + .069, .24 + q * .25), .006, 'y', 1)
        b.rframe('pblack', (0, fy - .0268, z), .690, 1.370, .006, .002, .0008); b.rframe('stain', (0, fy - .0272, z), .660, 1.340, .005, .0022, .0008)
        for zz in (.36, 1.36): b.lathe('stain', (-ox, -oy, zz), [(.021, .002), (.021, .078), (.018, .083), (0, .085)], 'z', 22, 1); b.box('stain', (-.402, fy - .030, zz + .040), (.052, .012, .070), .004); [hexbolt(b, (-.390, fy - .036, zz + .022 + q * .036), .006) for q in range(2)]
        x, zc, y = .04, .88, fy - .026                                      # three spoke wheel
        b.lathe('stain', (x, y, zc), [(.078, 0), (.078, .004), (.070, .010), (.034, .014), (.030, .046), (.026, .052), (.012, .055), (0, .055)], 'y', 40, -1)
        for q in range(6): a = 2 * math.pi * q / 6 + .3; hexbolt(b, (x + math.cos(a) * .058, y - .0105, zc + math.sin(a) * .058), .0045)
        for q in range(3):
            a = math.radians(90 + 120 * q); u = np.array((math.cos(a), 0, math.sin(a))); c = np.array((x, y - .034, zc))
            b.tube('nickel', [c + u * .018, c + u * .075 + (0, -.004, 0), c + u * .150 + (0, -.018, 0)], .0088, 14)
            with b.at(*(c + u * .166 + (0, -.021, 0)), ry=90 - math.degrees(a)): b.lathe('stain', (0, 0, -.026), [(0, 0), (.011, .002), (.0165, .012), (.0175, .026), (.0150, .040), (.009, .049), (0, .051)], 'z', 22, 1)
        zd = zc + .33                                                      # combination dial and keypad
        b.lathe('stain', (x, y, zd), [(.066, 0), (.066, .003), (.060, .010), (.050, .013), (.050, .008)], 'y', 44, -1); b.disc('watlas', (x, y - .0085, zd), .050, 'y', -1, 44, 'w_vdial')
        b.lathe('knurl', (x, y - .008, zd), [(.024, 0), (.024, .018)], 'y', 28, -1); b.lathe('stain', (x, y - .026, zd), [(.024, 0), (.021, .004), (0, .005)], 'y', 28, -1); b.box('pred', (x, y - .0125, zd + .0600), (.003, .002, .008), .0005)
        b.rplate('pblack', (x + .185, y - .010, zd), .100, .150, .010, .010, .003); b.box('em_teal', (x + .185, y - .0106, zd + .055), (.066, .001, .016))
        for q in range(12): b.rplate('silicone', (x + .157 + (q % 3) * .028, y - .0135, zd + .026 - (q // 3) * .026), .020, .018, .0036, .004, .001)
        rubbed(b, (x, y, zc), .36, .38); rubbed(b, (x + .02, y, zd), .20, .18); gear.plate(b, 'rating', -.23, y, .30, .15, .086)


def lamps(n):
    def f(b):
        for q in range(n): b.lathe('em_teal', (.205 + q * .043, -.3895, 1.667), [(.0052, 0), (.0046, .0016), (0, .0024)], 'y', 16, -1)
    return f


for k_, fn_, s_ in (('rack', rack, (1.20, .52, 1.90)), ('cage', cage, (1.30, .84, 1.94)), ('safe', safe, (.94, .86, 1.70))):
    prop('storage_' + k_, fn_, one((0, 0, s_[2] / 2), s_), HOLLOW, 80, ground=True)
prop('storage_safe_door', safe_door, None, lod=80)
for q_ in (1, 2, 3, 4):
    prop('storage_safe_lamps_%d' % q_, lamps(q_), None, lod=40)


# ── packing table ───────────────────────────────────────────────────────────
def carton(b, w, d, h, label=True):
    """Weathered records box with a lid, hand holes and packing tape."""
    b.box('carton', (0, 0, h / 2), (w, d, h), .003); b.box('carton', (0, 0, h + .004), (w + .012, d + .012, .044), .003)
    b.box('carton', (0, 0, h - .018), (w + .010, d + .010, .002))
    for s in (-1, 1):
        with b.at(0, 0, 0, rz=0 if s < 0 else 180):
            if label: b.poly('watlas', [(-.115, -d / 2 - .0008, .030), (.115, -d / 2 - .0008, .030), (.115, -d / 2 - .0008, .168), (-.115, -d / 2 - .0008, .168)], rect='w_box')
            b.rplate('dark', (0, -d / 2 - .0006, h - .048), .080, .022, .001, .010, .0001)
    b.box('clear', (0, 0, h + .0268), (.050, d + .014, .0008)); b.box('beech', (0, -d / 2 - .0066, h + .002), (.050, .0006, .036)); b.box('beech', (0, 0, h + .0264), (.050, d + .013, .0006))
    dirty(b, w, d, .001, h * .5, k=.0010)


def table(b):
    W, D, T = 1.80, .86, .90
    b.box('stain', (0, 0, T - .0025), (W, D, .005), .002)
    for s in (-1, 1):                                                       # folded edge of the 304 sheet
        b.box('stain', (0, s * (D / 2 - .003), T - .022), (W, .006, .040), .0025); b.box('stain', (s * (W / 2 - .003), 0, T - .022), (.006, D - .008, .040), .0025)
    b.box('galv', (0, 0, T - .012), (W - .02, D - .02, .012))
    for sx in (-1, 1):
        for sy in (-1, 1):
            x, y = sx * (W / 2 - .050), sy * (D / 2 - .060)
            b.cyl('stain', (x, y, .485), .0205, .76, 'z', 24, caps=''); b.lathe('stain', (x, y, T - .040), [(.0205, 0), (.030, .002), (.032, .010), (.032, .022)], 'z', 24, 1)
            b.lathe('stain', (x, y, .010), [(.012, 0), (.017, .012), (.020, .035), (.020, .070), (.0225, .072), (.0225, .092), (.0205, .096)], 'z', 24, 1); b.lathe('soft', (x, y, 0), [(.016, 0), (.018, .003), (.018, .009), (.012, .012)], 'z', 20, 1); b.nut('stain', (x, y, .070), .024, .012)
            b.lathe('stain', (x, y, .205), [(.0205, 0), (.031, .003), (.031, .044), (.0205, .047)], 'z', 24, 1); hexbolt(b, (x, y + sy * .031, .228), .005, 'y', sy)
    b.box('stain', (0, 0, .230), (W - .09, D - .11, .020), .004)
    for s in (-1, 1):
        b.box('stain', (0, s * (D / 2 - .060), T - .056), (W - .14, .026, .030), .004); b.cyl('stain', (s * (W / 2 - .05), D / 2 - .035, T + .20), .014, .40, 'z', 20); b.lathe('stain', (s * (W / 2 - .05), D / 2 - .035, T), [(.026, 0), (.026, .004), (.016, .008)], 'z', 20, 1)
    b.box('stain', (0, D / 2 - .110, 1.290), (W - .06, .200, .012), .003); b.box('stain', (0, D / 2 - .209, 1.302), (W - .06, .003, .026), .001); b.box('stain', (0, D / 2 - .010, 1.310), (W - .06, .003, .044), .001)
    b.box('pblack', (0, D / 2 - .020, 1.12), (W - .13, .008, .30), .002)
    for q in range(5):                                                      # spools of banding tape on a steel rod
        x = -.66 + q * .098; m_ = ('pyellow', 'pteal', 'pred', 'pwhite', 'pyellow')[q]; y, z, ro = D / 2 - .095, 1.15, (.060, .052, .062, .046, .056)[q]
        b.lathe(m_, (x, y, z), [(.024, -.034), (ro - .002, -.034), (ro, -.032), (ro, .032), (ro - .002, .034), (.024, .034)], 'x', 36, 1); b.lathe('carton', (x, y, z), [(.017, .035), (.024, .035), (.024, -.035), (.017, -.035)], 'x', 28, 1); b.bore('carton', (x, y, z), .018, .070, 'x', 24)
        if b.hi: b.poly(m_, [(x - .032, y - ro + .0005, z), (x + .032, y - ro + .0005, z), (x + .032, y - ro + .004, z + .001), (x - .032, y - ro + .004, z + .001)][::-1]); b.box(m_, (x, y - ro, z - .022), (.064, .0008, .044))
    b.cyl('nickel', (-.455, D / 2 - .095, 1.15), .010, .56, 'x', 16)
    for x in (-.735, -.175): b.box('stain', (x, D / 2 - .058, 1.15), (.006, .080, .040), .002); b.lathe('pblack', (x, D / 2 - .095, 1.15), [(.016, 0), (.018, .006), (.012, .014), (0, .015)], 'x', 20, 1 if x > -.4 else -1)
    with b.at(-.66, .10, T):                                                # heat-seal strapper
        for sx in (-1, 1):
            for sy in (-1, 1): b.cyl('rubber', (sx * .105, sy * .095, .003), .012, .006, 'z', 14)
        slab(b, 'slate', [(-.12, .006), (.12, .006), (.12, .130), (.02, .152), (-.080, .152), (-.12, .110)], -.13, .13, .012, .004); b.box('stain', (0, -.012, .1545), (.230, .130, .005), .002)
        b.box('stain', (0, -.012, .1585), (.200, .018, .004), .001); b.box('copper', (0, -.012, .1610), (.190, .005, .002), .0005)
        for s in (-1, 1): b.box('pblack', (s * .098, -.012, .188), (.018, .036, .062), .004)
        b.box('pblack', (0, -.012, .226), (.220, .044, .022), .007); b.box('pred', (0, -.040, .226), (.080, .016, .014), .005)
        with b.at(0, -.1005, .132, rx=-46):
            b.rplate('pblack', (0, -.001, 0), .20, .046, .004, .006, .001); b.box('em_teal', (.066, -.0016, .006), (.030, .001, .012))
            for q in range(3): b.rplate('silicone', (-.066 + q * .034, -.003, 0), .024, .022, .003, .005, .001)
        rubbed(b, (0, -.012, .157), .22, .12, 'z', k=.0004)
    with b.at(.66, .02, T):                                                 # check scale
        for sx in (-1, 1):
            for sy in (-1, 1): b.cyl('rubber', (sx * .12, sy * .12, .003), .013, .006, 'z', 14)
        b.box('slate', (0, 0, .024), (.30, .30, .036), .010); b.cyl('pblack', (0, .012, .046), .050, .012, 'z', 24); b.box('stain', (0, .012, .056), (.28, .25, .008), .003); rubbed(b, (0, .012, .060), .25, .22, 'z', k=.0006)
        with b.at(0, -.154, .036, rx=-28):
            b.rplate('slate', (0, 0, 0), .24, .064, .014, .008, .002); b.rframe('pblack', (-.040, -.0008, .002), .124, .044, .004, .002, .0006); b.poly('watlas', [(-.102, -.0006, -.020), (.022, -.0006, -.020), (.022, -.0006, .024), (-.102, -.0006, .024)], rect='w_scale')
            for q in range(2): b.rplate('silicone', (.056 + q * .034, -.003, .002), .026, .022, .003, .005, .001)
    for q, (x, r) in enumerate(((-.60, -3), (-.17, 4))):
        with b.at(x, .02, .240, rz=r): carton(b, .36, .40, .24)
    with b.at(-.38, .05, .500, rz=9): carton(b, .34, .38, .20)
    b.lathe('glass', (.44, .05, .305), [(.022, -.22), (.064, -.22), (.064, .22), (.022, .22)], 'x', 32, 1); b.lathe('clear', (.44, .05, .305), [(.052, -.215), (.056, -.215), (.056, .215), (.052, .215)], 'x', 28, 1); b.lathe('carton', (.44, .05, .305), [(.018, .235), (.023, .235), (.023, -.235), (.018, -.235)], 'x', 24, 1)
    b.box('pblack', (.62, .32, 1.316), (.16, .10, .040), .006); b.box('stain', (.62, .268, 1.318), (.10, .004, .006), .001)             # tape gun case, folded cloth
    b.box('foam', (-.70, .33, 1.306), (.15, .12, .020), .006)
    rubbed(b, (.10, -.16, T), 1.1, .44, 'z', k=.0005); rubbed(b, (.4, 0, .240), .8, .6, 'z', k=.0005); dirty(b, W - .09, D - .11, .222, .018, k=.0006)


# ── cash counter: body, cover, rollers and guides are separate so they can move ─────────────────────────────
def counter(b):
    """Dual pocket discriminator. Key, feed and pocket positions are Catalog.Counter in the script."""
    iw = .117
    side = [(-.108, .006), (.118, .006), (.122, .020), (.122, .214), (.106, .228), (.010, .213), (-.060, .200), (-.112, .136)]
    for s in (-1, 1): slab(b, 'slate', side, *sorted((s * iw, s * .145)), .010, .004); b.box('pblack', (s * .1452, .040, .120), (.0012, .100, .060), .0004)
    if b.mid:
        for s in (-1, 1):
            with b.at(s * .1454, .042, 0, rz=90 * s): b.louvers('slate', (0, 0, .090), .110, 6, .014, .004)
        for sx in (-1, 1):
            for sy in (-.085, .100): b.lathe('rubber', (sx * .120, sy, 0), [(.013, 0), (.014, .002), (.012, .008)], 'z', 18, 1)
    b.box('abs', (0, .005, .010), (2 * iw + .004, .230, .008), .001)
    # rear wall with the exhaust fan
    with b.at(0, .122, 0, rz=180):
        b.rplate('slate', (0, 0, .110), 2 * iw + .004, .204, .010, .004, .002); b.lathe('pblack', (-.045, 0, .105), [(.046, 0), (.046, .003), (.040, .005), (.040, 0)], 'y', 30, -1); b.disc('dark', (-.045, -.0004, .105), .040, 'y', -1, 30); b.guard((-.045, -.003, .105), .040, 'y', 5, 4, .0010, 'nickel', .002); b.louvers('slate', (.055, 0, .105), .070, 9, .012, .004)
        b.box('dark', (.055, -.0008, .035), (.028, .002, .020)); b.box('pred', (.018, -.002, .035), (.012, .004, .018), .001)
    # lower stacker: floor, back wall, paddle, tray that sticks out
    b.box('abs', (0, -.010, .092), (2 * iw + .002, .170, .008), .001); b.box('abs', (0, -.030, .055), (2 * iw + .002, .008, .078)); b.box('stain', (0, -.125, .0175), (.196, .180, .0035), .0014)
    b.box('stain', (0, -.2135, .024), (.196, .003, .016), .001); b.rframe('pblack', (0, -.111, .053), .226, .066, .004, .008, .002)
    for s in (-1, 1): b.box('stain', (s * .099, -.150, .026), (.003, .125, .020), .001)
    with b.at(0, -.050, .084, rx=24):                                         # spring paddle
        b.box('pteal', (0, 0, -.026), (.120, .004, .050), .0018); b.cyl('nickel', (0, .002, 0), .0035, .150, 'x', 12)
        for s in (-1, 1): b.torus('nickel', (s * .066, .002, 0), .0055, .0012, 'x', 14, 6)
    for q in (-.055, .055): b.lathe('rubber', (q, -.062, .062), [(.018, -.006), (.021, -.004), (.021, .004), (.018, .006)], 'x', 22, 1)
    # upper reject pocket
    b.box('stain', (0, -.080, .1055), (.206, .064, .0035), .0012); b.box('abs', (0, -.046, .120), (2 * iw, .006, .030)); b.box('stain', (0, -.1125, .110), (.206, .003, .012), .001); b.box('pred', (-.090, -.1145, .1115), (.018, .002, .007), .0008)
    lab(b, 'sens', .030, -.1140, .1100, .062, .0098, .0006)
    # sloped front: display and silicone keys
    n = np.array((0, .044, .056)); L = float(np.linalg.norm(n)); ang = math.degrees(math.atan2(.044, .056))
    with b.at(0, -.088, .165, rx=-ang):
        b.rplate('slate', (0, 0, 0), 2 * iw + .002, L + .006, .010, .003, .0018)
        b.rplate('pblack', (-.058, -.0022, .001), .110, .060, .003, .005, .001); b.poly('lcd', [(-.110, -.0026, -.025), (-.006, -.0026, -.025), (-.006, -.0026, .027), (-.110, -.0026, .027)], rect='lcdfull')
        u0, v0, u1, v1 = b.atlas['w_pad']
        for q, (x, z) in enumerate(((.030, .0085), (.065, .0085), (.100, .0085), (.030, -.0205), (.065, -.0205), (.100, -.0205))):
            o = (0, 1, 2, 3, 5, 4)[q]; b.atlas['pad_t'] = (u0 + (u1 - u0) * ((o % 3) / 3 + .006), v0 + (v1 - v0) * ((o // 3) / 2 + .01), u0 + (u1 - u0) * ((o % 3 + 1) / 3 - .006), v0 + (v1 - v0) * ((o // 3 + 1) / 2 - .01))
            b.rplate('watlas', (x, -.0042, z), .031, .0165, .005, .0045, .0014, 4, rect='pad_t')
        b.lathe('em_teal', (.100, -.001, .0275), [(.0024, 0), (.002, .001), (0, .0014)], 'y', 12, -1)
    # hopper: brushed feed throat with slots for the rollers, angled back plate, scale for the guides
    z = .2025
    for x0, x1 in ((-iw, -.067), (-.023, .023), (.067, iw)): b.box('stain', ((x0 + x1) / 2, .020, z), (x1 - x0, .044, .003))
    b.box('stain', (0, -.026, z), (2 * iw, .048, .003), .0008); b.box('stain', (0, .076, z), (2 * iw, .068, .003), .0008); b.box('dark', (0, .02, .150), (2 * iw, .10, .004))
    for q in range(9 if b.hi else 0): b.box('dark', (.060 + q * .006, -.044, z + .0016), (.0008, .008 if q % 2 else .012, .0003))
    with b.at(0, .113, z, rx=-14):
        b.box('slate', (0, .004, .052), (.196, .008, .104), .003); b.box('stain', (0, -.0010, .050), (.150, .0016, .088), .0006)
        for q in range(3): b.box('dark', (-.05 + q * .05, -.0020, .070), (.006, .0004, .030))
    rubbed(b, (0, -.02, z + .0015), .20, .05, 'z', k=.0004)
    b.tube('cable', [(-.055, .124, .035), (-.056, .150, .030), (-.075, .185, .006), (-.13, .24, .006)], .0038, 10)


def counter_lid(b):
    """Hinged jam access cover: two arms and a bridge over the throat. Origin on the hinge."""
    for s in (-1, 1): slab(b, 'slate', [(.010, -.010), (.008, .008), (-.150, -.006), (-.178, -.022), (-.178, -.032), (-.140, -.026)], *sorted((s * .1175, s * .1440)), .004, .0025); b.cyl('nickel', (s * .131, 0, 0), .0055, .034, 'x', 16)
    with b.at(0, -.163, -.0215, rx=16):
        b.box('slate', (0, .004, 0), (.238, .036, .012), .004); b.poly('watlas', [(.020, -.006, .0062), (.098, -.006, .0062), (.098, .0139, .0062), (.020, .0139, .0062)], rect='w_jam'); b.box('pteal', (-.060, -.0145, 0), (.060, .006, .008), .003)
    b.box('clear', (0, -.140, -.0255), (.232, .018, .002), .0008)


def counter_rollers(b):
    b.cyl('nickel', (0, 0, 0), .005, .230, 'x', 16)
    for s in (-1, 1):
        b.lathe('rubber', (s * .045, 0, 0), [(.006, -.018), (.0150, -.018), (.0160, -.016), (.0160, .016), (.0150, .018), (.006, .018)], 'x', 32, 1)
        for q in range(16 if b.hi else 0):
            with b.at(s * .045, 0, 0, rx=22.5 * q): b.box('rubber', (0, 0, .0162), (.031, .0030, .0016), .0006)
        b.lathe('stain', (s * .066, 0, 0), [(.005, -.002), (.010, -.002), (.010, .002), (.005, .002)], 'x', 20, 1)


def counter_guide(b):
    b.box('stain', (0, 0, .024), (.0026, .110, .046), .0010); b.box('stain', (0, 0, .0012), (.012, .100, .0020), .0008)
    for q in (-.036, .036): b.cyl('knurl', (0, q, .0065), .0052, .015, 'x', 16)
    b.cyl('stain', (0, -.055, .024), .0030, .046, 'z', 12)


def band(d, h):
    """Paper currency strap. Origin under the stack."""
    def f(b):
        w, t = .034, .0012; hx = w / 2
        for z, s in ((h + t, 1), (-.0002, -1)): q = [(-hx, -d / 2 - t, z), (hx, -d / 2 - t, z), (hx, d / 2 + t, z), (-hx, d / 2 + t, z)]; b.poly('watlas', q if s > 0 else q[::-1], rect='bandv')
        for s in (-1, 1): q = [(-hx, s * (d / 2 + t), 0), (hx, s * (d / 2 + t), 0), (hx, s * (d / 2 + t), h + t), (-hx, s * (d / 2 + t), h + t)]; b.poly('watlas', q if s < 0 else q[::-1], rect='bandv')
    return f


u0_, v0_, u1_, v1_ = props.textures.ATLAS['w_band'] if hasattr(props, 'textures') else __import__('textures').ATLAS['w_band']
__import__('textures').ATLAS['bandv'] = (u0_ + .002, v0_ + .001, u0_ + (u1_ - u0_) * .14, v1_ - .001)
BANDS = [(.070, .020), (.078, .040), (.100, .060), (.132, .090)]
prop('table_pack', table, [((0, 0, .45), (1.80, .86, .90)), ((0, .32, 1.10), (1.74, .20, .40))], HOLLOW, 80, ground=True)
prop('counter', counter, None, lod=50)
prop('counter_lid', counter_lid, None, lod=50)
prop('counter_rollers', counter_rollers, None, lod=40)
prop('counter_guide', counter_guide, None, lod=40)
for q_, (d_, h_) in enumerate(BANDS):
    prop('band_%d' % (q_ + 1), band(d_, h_), None, lod=25)


# ── crate and tools ─────────────────────────────────────────────────────────
def crate(b):
    """Rough sawn pine: planks, battens, clinched nails, steel straps."""
    W, D, H = .60, .42, .34; r = np.random.default_rng(8)
    for s in (-1, 1):
        for q in range(3):
            z, h = .020 + (q + .5) * (H - .04) / 3, (H - .04) / 3 - .005
            with b.at(0, 0, 0): b.box('sawn', (0, s * (D / 2 - .013 + r.uniform(-.001, .001)), z), (W - .004, .018, h), .0022); b.box('sawn', (s * (W / 2 - .013), 0, z), (.018, D - .044, h), .0022)
        for q in (-1, 1):                                                   # corner battens
            b.box('sawn', (q * (W / 2 - .026), s * (D / 2 - .0035 + .0035), H / 2 - .002), (.050, .008, H - .022), .002) if False else b.box('sawn', (q * (W / 2 - .028), s * (D / 2 - .002), H / 2 - .002), (.052, .006, H - .022), .0018)
            for z in (.045, .075, .150, .185, .260, .290): b.cyl('steel2', (q * (W / 2 - .028) + r.uniform(-.010, .010), s * (D / 2 + .0012), z), .0030, .0008, 'y', 10) if b.hi else None
        b.box('sawn', (s * W * .32, 0, .010), (.07, D - .01, .020), .002)
    for q in range(4):
        b.box('sawn', (0, -D / 2 + (q + .5) * D / 4, H - .008), (W, D / 4 - .004, .016), .0022)
        for s in (-1, 1): [b.cyl('steel2', (s * (W / 2 - .028) + r.uniform(-.006, .006), -D / 2 + (q + .5) * D / 4 + o, H + .0002), .0032, .0008, 'z', 10) for o in (-.028, .028)] if b.hi else None
    for x in (-.155, .155):                                                 # steel straps with crimped seals
        b.box('steel2', (x, 0, H / 2 + .006), (.016, D + .0052, H - .005), .0006, skip='d'); b.box('galv', (x, -D * .22, H + .0046), (.020, .034, .0030), .0008)
        for q in (-1, 1): b.box('dark', (x, -D * .22 + q * .009, H + .0063), (.018, .0016, .0004))
    b.poly('watlas', [(-.140, -D / 2 - .0002 + .0030, .108), (.140, -D / 2 + .0028, .108), (.140, -D / 2 + .0028, .2298), (-.140, -D / 2 + .0028, .2298)], rect='w_dock')
    dirty(b, W - .010, D - .010, .030, .13, k=.0062); rubbed(b, (0, -D / 2 + .004, .055), .28, .06); rubbed(b, (0, 0, H), .5, .36, 'z')


def kit(b):
    """Blow moulded tool box: double wall look, ribs, overmoulded handle, draw latches."""
    W, D, H = .42, .24, .19
    P = [(-D / 2 + .010, .004), (D / 2 - .010, .004), (D / 2, .020), (D / 2 - .003, .112), (-D / 2 + .003, .112), (-D / 2, .020)]
    slab(b, 'pred', P, -W / 2, W / 2, .012, .009); slab(b, 'pred', [(-D / 2 + .003, .120), (D / 2 - .003, .120), (D / 2 - .004, .164), (D / 2 - .030, H - .004), (-D / 2 + .030, H - .004), (-D / 2 + .004, .164)], -W / 2, W / 2, .014, .010)
    b.box('pblack', (0, 0, .116), (W + .004, D + .002, .008), .003)
    for q in range(7):                                                      # ribs over the lid and down the back
        x = -W / 2 + .036 + q * .058
        slab(b, 'pred', [(-D / 2 + .034, H - .006), (D / 2 - .034, H - .006), (D / 2 - .036, H + .0015), (-D / 2 + .036, H + .0015)], x - .010, x + .010, .003, .003) if q not in (2, 3, 4) else None
        b.box('pred', (x, D / 2 - .001, .062), (.020, .008, .078), .0035)
        if abs(x) > .125: b.box('pred', (x, -D / 2 + .001, .062), (.020, .008, .078), .0035)
    for s in (-1, 1):
        for q in range(3): b.box('pred', (s * (W / 2 + .0005), -.06 + q * .06, .062), (.006, .024, .078), .0028)
    for s in (-1, 1):                                                       # draw latches
        x = s * .150
        b.box('stain', (x, -D / 2 - .0030, .094), (.036, .004, .030), .0014); b.box('stain', (x, -D / 2 - .0070, .108), (.030, .006, .046), .0020); b.box('stain', (x, -D / 2 - .0020, .140), (.034, .004, .022), .0014); b.tube('nickel', [(x - .011, -D / 2 - .0095, .116), (x - .011, -D / 2 - .006, .143), (x + .011, -D / 2 - .006, .143), (x + .011, -D / 2 - .0095, .116)], .0016, 8)
        for q in (-.012, .012): b.lathe('nickel', (x + q, -D / 2 - .0050, .087), [(.0028, 0), (.002, .0012), (0, .0014)], 'y', 12, -1)
        b.box('pblack', (s * .082, 0, H + .003), (.024, .036, .014), .004); b.cyl('nickel', (s * .082, 0, H + .010), .0036, .030, 'x', 12)
    b.tube('pblack', [(-.082, 0, H + .008), (-.080, 0, H + .038), (-.060, 0, H + .048), (.060, 0, H + .048), (.080, 0, H + .038), (.082, 0, H + .008)], .0085, 16); b.lathe('soft', (0, 0, H + .048), [(.0085, -.056), (.0125, -.052), (.0135, -.030), (.0125, -.010), (.0135, .010), (.0125, .030), (.0135, .046), (.0125, .052), (.0085, .056)], 'x', 22, 1)
    b.rplate('pblack', (0, -D / 2 - .0020, .061), .196, .062, .006, .006, .0015); lab(b, 'kit', 0, -D / 2 - .0020, .061, .186, .0521, .0010)
    rubbed(b, (0, 0, H - .004), .36, .16, 'z'); dirty(b, W - .030, D, .022, .060, k=.0014, sides='fb')


def laptop(b):
    """Clamshell in anodised aluminium. The screen plane, its hinge and its texture layout must stay where they are."""
    W, D, T_ = .360, .245, .016
    with b.at(0, 0, .010): b._rounded('dark_alu', (0, 0, 0), (W / 2, D / 2, T_ / 2), .0055, 3) if b.hi else b.box('dark_alu', (0, 0, 0), (W, D, T_), .003)
    for sx in (-1, 1): b.box('rubber', (sx * (W / 2 - .045), 0, .0012), (.012, D - .05, .0024), .001)
    z = .018
    b.box('dark', (0, .044, z + .0001), (.300, .110, .0004), skip='d')                                       # sunken key bed

    for r, x0, x1, rect, _ in __import__('washtex').KEYFIELD if b.mid else ():
        x, w, h = (x0 + x1) / 2 * .296 - .148, (x1 - x0) * .296 - .0026, (.0105 if r == 0 else .0150); y = .0935 - (0 if r == 0 else .0008) - r * .0179 + (0 if r else 0)
        b.box('watlas', (x, y, z + .0008), (w, h, .0016), .0005, faces=None) if False else b.box('abs', (x, y, z + .0008), (w, h, .0018), .0005)
        b.poly('watlas', [(x - w / 2 + .0007, y - h / 2 + .0007, z + .00175), (x + w / 2 - .0007, y - h / 2 + .0007, z + .00175), (x + w / 2 - .0007, y + h / 2 - .0007, z + .00175), (x - w / 2 + .0007, y + h / 2 - .0007, z + .00175)], rect=rect)
    for s in (-1, 1):
        b.box('hex', (s * .1655, .044, z + .0002), (.016, .108, .0004), skip='d')                                # speakers
    b.box('dark', (0, -.066, z + .0001), (.1226, .0786, .0002), skip='d'); b.box('glass_off', (0, -.066, z + .0003), (.1212, .0772, .0003), skip='d')     # glass trackpad in its groove
    if b.hi:
        for s in (-1, 1):                                                   # ports and vents at the sides
            for q, (w, h) in enumerate(((.009, .0032), (.009, .0032), (.0135, .0055))): b.box('dark', (s * (W / 2 + .0001), .070 - q * .024, .0105), (.0004, w, h)); b.box('nickel', (s * (W / 2 - .0002), .070 - q * .024, .0105), (.0004, w + .0014, h + .0014))
            for q in range(9): b.box('dark', (s * (W / 2 + .0001), -.004 - q * .0052, .0105), (.0004, .0026, .0060))
        b.box('dark', (0, -D / 2 - .0001, .0162), (.050, .0006, .0030), .0002); b.lathe('em_teal', (.150, .1005, z + .0002), [(.0011, 0), (.0009, .0003), (0, .0004)], 'z', 10, 1)
        for q in range(26): b.box('dark', (-.130 + q * .0104, D / 2 - .0135, z + .0002), (.0066, .0022, .0003))
    b.cyl('black_alu', (0, D / 2 - .004, T_ + .003), .0062, W * .62, 'x', 22)
    for s in (-1, 1): b.lathe('dark_alu', (s * W * .375, D / 2 - .004, T_ + .003), [(.0062, -.030), (.0070, -.029), (.0070, .029), (.0062, .030)], 'x', 22, 1); b.lathe('teal', (s * W * .375, D / 2 - .004, T_ + .003), [(.0071, -.0012), (.0073, 0), (.0071, .0012)], 'x', 22, 1)
    with b.at(0, D / 2 - .004, T_ + .004, rx=-18):                          # lid leaning back
        h = .232
        with b.at(0, .0035, h / 2): b._rounded('dark_alu', (0, 0, 0), (W / 2, .0035, h / 2), .0034, 2) if b.hi else b.box('dark_alu', (0, 0, 0), (W, .007, h), .002)
        b.rplate('black_alu', (0, -.0008, h / 2), W - .007, h - .007, .0030, .005, .0004)
        b.poly('em_screen', [(-W / 2 + .010, -.0020, .018), (W / 2 - .010, -.0020, .018), (W / 2 - .010, -.0020, h - .010), (-W / 2 + .010, -.0020, h - .010)], rect='screen')
        b.disc('dark', (0, -.0011, h - .0048), .0014, 'y', -1, 14); b.box('em_teal', (0, .0072, h * .55), (.060, .0008, .0025), skip='f')


def puller(b):
    b.lathe('knurl', (0, 0, 0), [(.015, -.055), (.018, -.048), (.018, .048), (.015, .055)], 'z', 24, 1)
    b.cyl('nickel', (0, 0, .085), .007, .070, 'z', 16)
    b.box('steel', (0, 0, .124), (.120, .022, .018), .004)
    for s in (-1, 1):
        b.box('steel', (s * .054, 0, .165), (.014, .018, .080), .003)
        b.box('steel', (s * .046, 0, .202), (.028, .018, .010), .002)


prop('crate', crate, one((0, 0, .17), (.60, .42, .34)), PLASTIC, 60, ground=True)
prop('parts_kit', kit, one((0, 0, .10), (.42, .24, .20)), PLASTIC, 40)
prop('tool_grip', puller, None, lod=25)
prop('tool_driver', props.screwdriver, None, lod=25)
prop('tool_tester', gear.meter, None, lod=25)
prop('laptop', laptop, P['nz_control_laptop']['boxes'], PLASTIC, 40)
prop('bench', gear.repair_bench, P['nz_repair_bench']['boxes'], HOLLOW, 80, ground=True)
for a_, k_ in (('generator_100', '7kw'), ('generator_240', '12kw')):
    prop(a_, machines.generator(k_), P['nz_generator_' + k_]['boxes'], HOLLOW, 90, ground=True)


class Cooler:
    """Cooling units: the big one leaves its fans out (they are models of their own and turn), shows the coil behind the louvre
    and has an insulated drain line."""
    def __init__(self, k, on): self.fn, self.k = machines.aircon(k, on), k
    def __call__(self, b):
        keep, plain = b.rotor, b.box
        W, D, H = props.AIRCON[self.k]; big = self.k == 'industrial'; fy = -D / 2 + (.050 if big else .022)
        ow, oh, oz = (W - .200, .200, H - .185) if big else (W - .120, .130, H - .125)
        b.rotor = lambda *a, **k: None if big else keep
        def box(mat, c, s_, *a, **k):                                        # the dark sheet behind the louvre becomes the finned coil
            if mat == 'dark' and abs(c[2] - oz) < 1e-6 and abs(s_[2] - oh) < 1e-6: mat, k = 'fins', {}
            return plain(mat, c, s_, *a, **k)
        b.box = box
        try: self.fn(b)
        finally:
            b.rotor = keep; del b.box
        for q in range((5 if big else 3) if b.mid else 0): b.tube('copper', [(-ow / 2, fy - .0030, oz - oh / 2 + (q + .5) * oh / (5 if big else 3)), (ow / 2, fy - .0030, oz - oh / 2 + (q + .5) * oh / (5 if big else 3))], .0045, 8, 1)
        x, y = W / 2 - .10, D / 2 - .036
        b.tube('foam', [(x, D / 2 - .050, H * .34), (x, y + .006, H * .33), (x, y + .008, H * .20), (x - .02, y + .006, .10), (x - .10, y, .040), (x - .20, y - .04, .034)], .017 if big else .012, 12, caps=True)
        for z in (.30, .20): b.torus('pblack', (x, y + .007, H * z), .018 if big else .013, .0014, 'z', 16, 6)
        dirty(b, W - .004, D - .010, .066 if big else .080, H * .26, k=.0020)


for a_, k_ in (('cooler_portable', 'portable'), ('cooler_industrial', 'industrial')):
    for on_ in (False, True):
        prop(a_ + ('_on' if on_ else ''), Cooler(k_, on_), P['nz_aircon_' + k_]['boxes'], HOLLOW, 80, ground=True)
prop('fan_rotor', lambda b: b.rotor((0, 0, 0), .224, 'y', -1, False, .044, 7), None, lod=40)
import washshells  # noqa: E402,F401
