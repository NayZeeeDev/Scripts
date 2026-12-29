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
    'ind': dict(size=(1.40, 1.24, 1.72), drum=(0, -.16, 1.02, .420), cover=(0, .592, .90, 1.08, 1.34), motor=(0, .36, .40), button=(.42, .612, 1.36), body='pgrey', trim='pblack', badge='w_mk3'),
}


def prop(name, fn, boxes, mat=HARD, lod=60, **k):
    props.prop('nzmw_' + name, fn, boxes, mat, lod, txd=k.pop('txd', TXD), **k)


def lab(b, rect, x, y, z, w, h, d=.002, mat='watlas'):
    """Printed plate that looks to -Y."""
    b.rplate(mat, (x, y - d, z), w, h, d, min(.006, h * .12), .0004, 3, rect='w_' + rect)


def back(b, y):
    """Everything inside looks to +Y; x runs the other way round."""
    return b.at(0, y, 0, rz=180)


# ── banknotes ───────────────────────────────────────────────────────────────
def bundle(b, n=3, w=.156, d=.068, h=.0105, band=True):
    """Banded stacks lying flat, one on top of the other, never quite straight."""
    for k in range(n):
        with b.at(.0015 * (k % 2), -.001 * (k % 3), (k + .5) * h, rz=(1.6, -1.2, .6)[k % 3]):
            b.box('paper', (0, 0, 0), (w, d, h - .0006), 0, faces={'u': ('watlas', 'w_note'), 'd': ('watlas', 'w_note'), 'f': ('watlas', 'w_edge'), 'b': ('watlas', 'w_edge'), 'l': ('watlas', 'w_side'), 'r': ('watlas', 'w_side')})
            if band and b.mid:
                b.box('pyellow', (0, 0, 0), (.026, d + .0012, h + .0004))


def brick(b, w=.33, d=.225, h=.115):
    """Shrink-wrapped block of bundles with a seal."""
    f = {k: ('watlas', 'w_edge') for k in 'fb'} | {k: ('watlas', 'w_side') for k in 'lr'}
    n = 5 if b.mid else 1
    for k in range(n):
        b.box('paper', (0, 0, (k + .5) * h / n), (w - .006, d - .006, h / n - .0012), 0, faces=f)
    b.box('glass', (0, 0, h / 2 + .001), (w, d, h + .002), .008)
    for x in (-w * .27, w * .27):
        b.box('pblack', (x, 0, h / 2 + .001), (.014, d + .003, h + .005), .001)
    if b.hi:
        b.poly('watlas', [(-.045, -.034, h + .0045), (.045, -.034, h + .0045), (.045, .034, h + .0045), (-.045, .034, h + .0045)], rect='w_seal')


def cash_wall(b, x0, x1, y, z, rows, seed, depth=2):
    """Bricks next to each other on a shelf."""
    r = np.random.default_rng(seed)
    n = int((x1 - x0) / .345)
    for q in range(n):
        x = x0 + (q + .5) * (x1 - x0) / n
        for k in range(rows):
            with b.at(x + r.normal(0, .004), y + r.normal(0, .006), z + k * .1195, rz=r.normal(0, 1.4)):
                brick(b, d=.225 * depth / 2 + .0)


# ── washers ─────────────────────────────────────────────────────────────────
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
                    b.nut('nickel', (s * (W / 2 - .13) + .035, y, .030), .014, .014)
                    b.box('rubber', (s * (W / 2 - .13), y, .002), (.15, .12, .008))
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
            with b.at(s * (W / 2 - .001 + (.004 if mid else 0)), 0, 0, rz=90 * s):
                b.louvers(body, (0 if mid else .10, 0, z0 + .20 * H), .16 if not mid else .20, 9 if not big else 14, .018, .007)
                if big:
                    b.louvers(body, (-.22, 0, z0 + .20 * H), .20, 14, .018, .007)
                    b.rplate('pblack', (.30, -.008, H * .60), .26, .34, .010, .012, .003)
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
        b.lathe('rubber', (dx, yd, dz), [(R - .010, .008), (R - .024, .002), (R - .024, -.050)], 'y', 40, -1)
        b.lathe('glass', (dx, yd, dz), [(R - .014, .010), (R * .80, .020), (R * .45, .028), (0, .031)], 'y', 40, -1)
        b.bore('dark', (dx, (fy + dy + R * .75 + .05) / 2, dz), R + .024, abs(dy + R * .75 + .05 - fy), 'y', 40)        # outer tub around the drum
        hx = -(R + .058)
        for q in ((-.10, .10) if not big else (-.20, .20)):
            b.box('stain', (hx, yd - .012, dz + q), (.060, .024, .052), .006)
            b.cyl('nickel', (hx - .026, yd - .014, dz + q), .012, .062, 'z', 14)
        kx = R + .060
        b.box('pblack', (kx, yd - .012, dz), (.044, .026, .150 if not big else .22), .008)
        b.tube('stain', [(kx, yd - .020, dz - .055), (kx, yd - .052, dz - .048), (kx, yd - .052, dz + .048), (kx, yd - .020, dz + .055)], .008, 10)
        if big:                                                            # safety cage in front of the glass
            b.guard((dx, yd - .034, dz), R * .98, 'y', 5, 8, .004, 'nickel', .020)
        elif b.hi:
            for q in range(12):
                a = 2 * math.pi * q / 12 + .13
                b.screw((dx + math.cos(a) * (R + .042), yd - .020, dz + math.sin(a) * (R + .042)), .0055)
        # control band
        pz, ph = H - .044 - pb / 2, pb - .020
        b.rplate(trim, (0, fy - .008, pz), W - .050, ph, .010, .012, .003)
        k = ph / .118
        lx = -W / 2 + .050
        b.rplate('stain', (lx + .062 * k, fy - .012, pz), .118 * k, ph - .024, .006, .008, .002)       # detergent drawer
        b.rplate('dark', (lx + .062 * k, fy - .0155, pz - ph * .22), .060 * k, .014 * k, .003, .004, .001)
        g = lx + .170 * k
        b.lathe('stain', (g, fy - .008, pz), [(.036 * k, 0), (.036 * k, .010), (.031 * k, .013), (.031 * k, .008)], 'y', 28, -1)
        b.disc('watlas', (g, fy - .0165, pz), .031 * k, 'y', -1, 28, 'w_dial')
        b.poly('watlas', [(g + .052 * k, fy - .0085, pz - .024 * k), (g + .160 * k, fy - .0085, pz - .024 * k), (g + .160 * k, fy - .0085, pz + .020 * k), (g + .052 * k, fy - .0085, pz + .020 * k)], rect='w_wlcd')
        bx = g + .186 * k
        for q in range(3 if not big else 5):
            b.lathe(('absgrey', 'absgrey', 'pteal', 'absgrey', 'pred')[q], (bx + q * .030 * k, fy - .008, pz), [(.0105 * k, 0), (.0105 * k, .004), (.0085 * k, .006), (0, .006)], 'y', 18, -1)
        lab(b, {'mk1': 'mk1', 'mk2': 'mk2', 'ind': 'mk3'}[kind], W / 2 - .025 - .085 * k, fy - .008, pz - (0 if big else ph * .0), .130 * k, .038 * k) if (bx + .09 * k + .15 * k < W / 2) else None
        # service hatch below the drum
        hz = (z0 + cb) / 2 + .004
        hh = cb - z0 - .030
        if hh > .05:
            b.rplate(body, (-W * .20, fy - .005, hz), W * .42, hh, .006, .010, .002)
            for sx in (-1, 1):
                for sz in (-1, 1):
                    b.screw((-W * .20 + sx * (W * .21 - .016), fy - .005, hz + sz * (hh / 2 - .016)), .006)
            lab(b, {'mk1': 'mk1', 'mk2': 'mk2', 'ind': 'mk3'}[kind], W * .27, fy, hz, min(.20, W * .30), min(.20, W * .30) * 96 / 330)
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
        b.ring('rubber', (dx, ty + .068, dz), Rt * .80, Rt * .86, 'y', 1, 40)
        mx, my, mz = S['motor']
        for s in (-1, 1):                                                  # belt runs down to the motor
            b.tube('rubber', [(dx + s * Rt * .83, ty + .064, dz - .05), (mx + s * .040, ty + .064, mz + .02)], .007, 6)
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
            for q, c in enumerate(('c_red', 'c_blue', 'c_yellow')):
                x = -cw / 2 + .055 + q * .010
                b.tube('atlas2', [(x, my + .06, mz + .02), (x, my + .09, dz - .1), (x + .02, my + .08, cz + ch / 2 - .10), (x + .10, ty + .05, cz + ch / 2 - .08)], .0035, 6, rect=c)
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
                    b.box(m, (x, -.030, z), (.026 * k2, .020, .026 * k2), .004)
                    b.box('pred', (x, -.041, z + .012 * k2), (.044 * k2, .004, .010), .001)
        hx = W / 2 - .045
        b.tube('hose' if not big else 'stain', [(hx, D / 2 - .030, H * .72), (hx, D / 2 - .012, H * .70), (hx, D / 2 - .012, z0 + .10), (hx - .03, D / 2 - .020, z0 + .03)], .013 if not big else .020, 10)
        # a drum of detergent on the industrial machine
        if big:
            b.box('abs', (W / 2 - .10, -D / 2 + .035, .30), (.13, .10, .20), .012)
            with b.at(0, 0, 0):
                lab(b, 'soap', W / 2 - .10, -D / 2 - .015, .30, .10, .125)
    return f


def drum(kind, cash):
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
                b.box('stain', (0, L / 2 + .02, -R + R * .09), (R * .16, L - .03, R * .20), R * .05)
                b.box('stain', (0, L + .008, -R * .45), (R * .14, .012, R * .72), .004)
        b.lathe('stain', (0, L + .016, 0), [(R * .20, 0), (R * .18, .016), (0, .020)], 'y', 24, -1)
        if cash:
            r = np.random.default_rng(11)
            n = {'mk1': 22, 'mk2': 34, 'ind': 60}[kind]
            if b.lod:
                n = n // 2
            for q in range(n):
                a, d = r.uniform(0, 2 * math.pi), R * math.sqrt(r.uniform(.0, .62))
                y = r.uniform(.05, L - .02)
                with b.at(math.cos(a) * d, y, math.sin(a) * d, rx=r.uniform(-75, 75), ry=r.uniform(-180, 180), rz=r.uniform(-60, 60)):
                    if q % 4 == 0:
                        bundle(b, 1, .150, .066, .012)
                    else:                                                  # loose wet notes, slightly curled
                        w, h, c = .075, .033, r.uniform(.006, .016)
                        for s in (-1, 1):
                            p = [(-w, -h * s, -c), (0, -h * s, c * .4), (0, h * s, c * .4), (-w, h * s, -c)]
                            t = [(0, -h * s, c * .4), (w, -h * s, -c * .6), (w, h * s, -c * .6), (0, h * s, c * .4)]
                            u0, v0, u1, v1 = b.atlas['w_note']
                            um = (u0 + u1) / 2
                            va, vb = (v1, v0) if s > 0 else (v0, v1)
                            b.poly('watlas', p, [(u0, va), (um, va), (um, vb), (u0, vb)])
                            b.poly('watlas', t, [(um, va), (u1, va), (u1, vb), (um, vb)])
    return f


def cover(kind):
    S = SEATS[kind]
    x, y, z, w, h = S['cover']
    bx, by, bz = S['button']

    def f(b):
        with b.at(0, 0, 0, rz=180):                                        # looks to +Y
            b.rplate(S['body'] if kind != 'mk1' else 'pgrey', (0, -.010, 0), w, h, .020, .014, .004)
            b.box('galv', (0, .012, 0), (w - .06, .004, h - .06))
            for s in (-1, 1):
                b.louvers('pgrey' if kind != 'mk2' else 'charcoal', (s * w * .23, -.010, -h * .30), w * .36, 8, .018, .008)
                for t in (-1, 1):
                    b.lathe('dark', (s * (w / 2 - .035), -.0102, t * (h / 2 - .035)), [(.013, 0), (.013, .0006), (0, .0006)], 'y', 18, -1)
            lab(b, 'service', w * .16, -.010, h * .30, w * .56, w * .20)
            lab(b, 'isolated', -w * .06, -.010, h * .02, w * .64, w * .64 * 104 / 420)
            b.box('pblack', (0, -.019, -h * .10), (w * .22, .018, .022), .006)
            q = (-(bx - x), bz - z)                                          # the test button, mirrored because we look from behind
            b.lathe('stain', (q[0], -.010, q[1]), [(.024, 0), (.024, .006), (.018, .009), (.018, .004)], 'y', 26, -1)
            b.lathe('pred', (q[0], -.012, q[1]), [(.0165, 0), (.0165, .010), (.012, .014), (0, .015)], 'y', 24, -1)
    return f


def motor(worn):
    def f(b):
        hot = 'copper' if not worn else 'rubber'
        shell = 'pgrey' if not worn else 'steel2'
        with b.at(0, 0, 0, rz=180):
            L, r = .20, .088
            b.lathe(shell, (0, L / 2, 0), [(0, 0), (r * .94, .006), (r, .020), (r, L - .045), (r * .94, L - .032)], 'y', 32, -1)
            for q in range(18 if b.mid else 0):                           # cooling ribs
                with b.at(0, 0, 0, ry=20 * q):
                    b.box(shell, (0, .010, r + .005), (.0045, L - .080, .014), .001)
            fy = -L / 2 + .032
            for q in range(12):                                             # copper windings behind the open front
                with b.at(0, 0, 0, ry=30 * q):
                    b.box(hot, (0, fy + .006, r * .66), (.030, .030, .030), .010)
            b.ring('stain', (0, fy - .010, 0), r * .86, r * 1.0, 'y', -1, 32)
            b.lathe('nickel', (0, fy + .010, 0), [(r * .38, 0), (r * .38, .030), (r * .30, .036), (.013, .036), (.013, .070), (0, .070)], 'y', 24, -1)
            b.lathe('pblack', (0, fy - .034, 0), [(.036, 0), (.036, .006), (.026, .009), (.026, .017), (.036, .020), (.036, .026), (0, .026)], 'y', 26, -1)
            b.box('galv', (0, 0, -r - .022), (.29, .17, .010), .002)
            for s in (-1, 1):
                b.box('galv', (s * .052, 0, -r - .004), (.026, .12, .034), .003)
            b.box('pblack', (.052, -.02, r + .012), (.060, .070, .036), .005)
            b.tube('cable', [(.052, .02, r + .012), (.060, .055, r + .030), (.080, .075, r - .010)], .006, 8)
            with b.at(0, 0, 0, rx=0):
                lab(b, 'used' if worn else 'new', .052, -.0555, r + .013, .052, .0273)
            lab(b, 'motor', -.085, -.0855, -r - .004, .060, .031)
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
    prop(n_ + '_drum', drum(k_, False), None, lod=50)
    prop(n_ + '_drum_cash', drum(k_, True), None, lod=50)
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
    W, D, H = 1.20, .52, 1.90
    for sx in (-1, 1):
        for sy in (-1, 1):
            x, y = sx * (W / 2 - .020), sy * (D / 2 - .020)
            b.box('pgrey', (x, sy * (D / 2 - .002), H / 2 + .005), (.040, .004, H - .01), .001)
            b.box('pgrey', (sx * (W / 2 - .002), y, H / 2 + .005), (.004, .040, H - .01), .001)
            b.box('plastic', (x, y, .006), (.052, .052, .012), .003)
            if b.hi:
                for q in range(22):                                         # keyholes in the posts
                    b.box('dark', (x, sy * (D / 2 - .0002), .10 + q * .080), (.010, .0012, .020))
        for z in (.50, 1.42):
            b.box('pgrey', (sx * (W / 2 - .004), 0, z), (.004, D - .05, .030), .001)
    for z in SHELF:
        for s in (-1, 1):
            b.box('safety', (0, s * (D / 2 - .010), z - .022), (W - .045, .016, .044), .002)
            b.box('safety', (s * (W / 2 - .012), 0, z - .022), (.014, D - .050, .044), .002)
        b.box('beech', (0, 0, z - .006), (W - .050, D - .040, .012))


def cage(b):
    W, D, H = 1.30, .84, 1.94
    for sx in (-1, 1):
        for sy in (-1, 1):
            b.box('charcoal', (sx * (W / 2 - .025), sy * (D / 2 - .025), H / 2), (.050, .050, H), .004)
            b.box('rubber', (sx * (W / 2 - .025), sy * (D / 2 - .025), .003), (.056, .056, .006))
    for z in (.045, H - .025):
        for s in (-1, 1):
            b.box('charcoal', (0, s * (D / 2 - .025), z), (W - .1, .050, .050), .004)
            b.box('charcoal', (s * (W / 2 - .025), 0, z), (.050, D - .1, .050), .004)
    b.box('galv', (0, 0, .076), (W - .06, D - .06, .012))
    b.box('galv', (0, 0, H - .012), (W - .06, D - .06, .008))
    for z in (.70, 1.30):
        b.box('galv', (0, .02, z), (W - .10, D - .16, .014), .002)
    # welded mesh: thin bars, fewer of them with distance
    st = .075 if b.hi else .15 if b.mid else .30
    th = .0045 if b.hi else .006
    def mesh(w, h, zc):  # noqa: E301
        for q in range(int(w / st) + 1):
            b.box('nickel', (-w / 2 + q * w / int(w / st), 0, zc), (th, th, h), skip='ud')
        for q in range(int(h / st) + 1):
            b.box('nickel', (0, .0045, zc - h / 2 + q * h / int(h / st)), (w, th, th), skip='lr')
    for s in (-1, 1):
        with b.at(s * (W / 2 - .025), 0, 0, rz=90):
            mesh(D - .10, H - .12, H / 2 + .01)
    with b.at(0, D / 2 - .025, 0):
        mesh(W - .10, H - .12, H / 2 + .01)
    for s in (-1, 1):                                                       # double door with a hasp
        dw = (W - .11) / 2
        with b.at(s * (dw / 2 + .003), -D / 2 + .022, 0):
            for x in (-dw / 2 + .015, dw / 2 - .015):
                b.box('pblack', (x, 0, H / 2 + .01), (.030, .030, H - .12), .003)
            for z in (.090, H - .070, 1.0):
                b.box('pblack', (0, 0, z), (dw - .06, .030, .034), .003)
            mesh(dw - .06, H - .20, H / 2 + .01)
        for z in (.35, 1.60):
            b.cyl('nickel', (s * (W / 2 - .050), -D / 2 + .004, z), .010, .10, 'z', 12)
    b.box('nickel', (0, -D / 2 + .002, 1.0), (.17, .010, .044), .002)
    b.box('brass', (.03, -D / 2 - .012, .965), (.050, .022, .044), .005)
    b.tube('nickel', [(.012, -D / 2 - .012, .985), (.012, -D / 2 - .012, 1.018), (.048, -D / 2 - .012, 1.018), (.048, -D / 2 - .012, .985)], .0045, 8)


def safe(b):
    W, D, H = .94, .86, 1.70
    b.box('charcoal', (0, .02, H / 2 + .01), (W, D - .06, H - .02), .018)
    b.box('pblack', (0, .02, .030), (W - .04, D - .10, .06), .006)
    fy = -D / 2 + .050
    b.rplate('pblack', (0, fy + .004, H / 2 + .02), W - .060, H - .130, .010, .020, .004)
    b.rplate('charcoal', (0, fy - .022, H / 2 + .02), W - .100, H - .170, .028, .018, .006)
    b.rframe('stain', (0, fy - .0235, H / 2 + .02), W - .250, H - .330, .010, .003, .001)
    for z in (.36, 1.36):
        b.cyl('stain', (-W / 2 + .038, fy - .014, z), .020, .17, 'z', 20)
    # three-spoke wheel, combination dial, keypad
    x, z = .04, H / 2 + .03
    b.lathe('stain', (x, fy - .022, z), [(.060, 0), (.056, .012), (.026, .016), (.022, .050), (0, .054)], 'y', 32, -1)
    for q in range(3):
        a = math.radians(90 + 120 * q)
        p = (x + math.cos(a) * .150, fy - .080, z + math.sin(a) * .150)
        b.tube('nickel', [(x, fy - .062, z), p], .010, 12)
        b.lathe('pblack', p, [(.0, -.018), (.017, -.012), (.020, .0), (.017, .012), (0, .018)], 'y', 18, -1)
    b.lathe('nickel', (x, fy - .022, z + .33), [(.058, 0), (.056, .016), (.044, .020), (.044, .012)], 'y', 40, -1)
    b.disc('watlas', (x, fy - .0375, z + .33), .044, 'y', -1, 40, 'w_vdial')
    b.lathe('nickel', (x, fy - .036, z + .33), [(.018, 0), (.016, .020), (0, .022)], 'y', 24, -1)
    gear.plate(b, 'rating', -.23, fy - .022, .28, .15, .086)


def fill(kind, n):
    def f(b):
        if kind == 'rack':
            for q in range(n):
                cash_wall(b, -.54, .54, -.02, SHELF[q], 2, q + 3)
        elif kind == 'cage':
            levels = [(.083, 4), (.708, 3), (1.308, 2), (.083, 4)]
            for q in range(min(n, 3)):
                cash_wall(b, -.56, .56, .06, levels[q][0], levels[q][1], q + 21)
            if n == 4:
                cash_wall(b, -.56, .56, .06, 1.308 + .239, 2, 40)
        else:                                                               # the safe is closed: four lamps tell how full it is
            for q in range(4):
                b.box('em_teal' if q < n else 'dark', (.30, -.4120, 1.28 + q * .035), (.050, .006, .016), .002)
    return f


for k_, fn_, s_ in (('rack', rack, (1.20, .52, 1.90)), ('cage', cage, (1.30, .84, 1.94)), ('safe', safe, (.94, .86, 1.70))):
    prop('storage_' + k_, fn_, one((0, 0, s_[2] / 2), s_), HOLLOW, 80, ground=True)
    for q_ in (1, 2, 3, 4):
        prop('storage_%s_cash_%d' % (k_, q_), fill(k_, q_), None, lod=50)


# ── packing table ───────────────────────────────────────────────────────────
def table(b):
    W, D, T = 1.80, .86, .90
    b.box('stain', (0, 0, T - .020), (W, D, .040), .006)
    for sx in (-1, 1):
        for sy in (-1, 1):
            x, y = sx * (W / 2 - .050), sy * (D / 2 - .060)
            b.box('stain', (x, y, (T - .04) / 2 + .02), (.042, .042, T - .080), .005)
            gear.foot(b, x, y, .040, .026)
    b.box('stain', (0, 0, .230), (W - .09, D - .11, .020), .004)
    for s in (-1, 1):
        b.box('stain', (0, s * (D / 2 - .060), T - .070), (W - .14, .030, .060), .003)
        b.box('stain', (s * (W / 2 - .05), D / 2 - .035, T + .20), (.030, .030, .40), .003)      # posts of the top shelf
    b.box('stain', (0, D / 2 - .110, 1.290), (W - .06, .200, .020), .004)
    b.box('pblack', (0, D / 2 - .020, 1.12), (W - .13, .008, .30), .002)
    for q in range(4):                                                      # rolls of heat-shrink band on a rod
        x = -.62 + q * .11
        b.lathe(('pyellow', 'pteal', 'absgrey', 'pyellow')[q], (x, D / 2 - .085, 1.15), [(.022, -.040), (.062, -.040), (.062, .040), (.022, .040)], 'x', 28, 1)
    b.cyl('nickel', (-.455, D / 2 - .085, 1.15), .010, .52, 'x', 12)
    # bill strapper
    with b.at(-.66, .10, T):
        b.box('pgrey', (0, 0, .075), (.26, .24, .15), .014)
        b.box('stain', (0, -.035, .154), (.22, .12, .008), .002)
        b.rframe('pblack', (0, -.036, .200), .150, .070, .018, .040, .004)
        b.box('em_teal', (.09, -.1205, .11), (.030, .002, .006))
        for q in range(3):
            b.lathe('absgrey', (-.08 + q * .034, -.120, .10), [(.011, 0), (.011, .004), (0, .005)], 'y', 16, -1)
    # check scale
    with b.at(.66, .02, T):
        b.box('pblack', (0, 0, .024), (.30, .30, .036), .008)
        b.box('stain', (0, .010, .052), (.28, .25, .012), .004)
        with b.at(0, -.150, .040, rx=-28):
            b.rplate('pblack', (0, 0, 0), .16, .060, .012, .006, .002)
            b.poly('watlas', [(-.060, -.0004, -.018), (.060, -.0004, -.018), (.060, -.0004, .020), (-.060, -.0004, .020)], rect='w_scale')
        with b.at(0, .02, .058):
            brick(b)
    # banker boxes and a box of wrap below
    for q, x in enumerate((-.60, -.16)):
        with b.at(x, .02, .240, rz=(-3, 4)[q]):
            b.box('watlas', (0, 0, .125), (.36, .40, .25), .003, faces={k: ('watlas', 'w_box') for k in 'fblrud'})
            b.box('watlas', (0, 0, .262), (.372, .412, .040), .003, faces={k: ('pine', None) for k in 'fblrud'})
    b.lathe('glass', (.42, .05, .30), [(.022, -.22), (.058, -.22), (.058, .22), (.022, .22)], 'x', 24, 1)
    for q in range(3):
        with b.at(.62 + q * .02, .24, 1.302 + q * .032, rz=4 - q * 5):
            bundle(b)
    with b.at(-.05, .30, 1.301, rz=8):
        bundle(b, 5)


def counter(b):
    W, D = .29, .25
    b.box('absgrey', (0, .01, .062), (W, D - .02, .116), .014)
    for sx in (-1, 1):
        for sy in (-1, 1):
            b.cyl('rubber', (sx * .11, sy * .09, .003), .012, .006, 'z', 12)
        b.box('pwhite', (sx * (W / 2 - .014), .050, .165), (.028, .130, .110), .010)       # cheeks of the hopper
        b.box('nickel', (sx * .070, .020, .205), (.010, .080, .010), .002)
    b.box('pblack', (0, .062, .150), (W - .056, .110, .070), .004)
    with b.at(0, .070, .200, rx=-24):
        b.box('pwhite', (0, .050, .020), (W - .060, .010, .120), .004)
        for s in (-1, 1):
            b.box('nickel', (s * .085, .036, .000), (.008, .020, .090), .002)
    for q in (-.06, .06):                                                   # feed rollers
        b.cyl('rubber', (q, .020, .188), .015, .050, 'x', 18)
    with b.at(0, -.050, .148, rx=-34):                                      # sloped front with display and keys
        b.rplate('pwhite', (0, -.002, 0), W - .010, .100, .030, .010, .004)
        b.poly('watlas', [(-.128, -.0026, -.022), (-.020, -.0026, -.022), (-.020, -.0026, .028), (-.128, -.0026, .028)], rect='w_clcd')
        b.poly('watlas', [(.018, -.0026, -.040), (.130, -.0026, -.040), (.130, -.0026, .040), (.018, -.0026, .040)], rect='w_keypad')
    b.rframe('pblack', (0, -.112, .062), W - .080, .070, .020, .012, .003)     # stacker pocket
    b.box('dark', (0, -.106, .062), (W - .080, .004, .070))
    b.box('nickel', (0, -.150, .014), (W - .100, .085, .004), .001)
    for q in (-.05, .05):
        b.lathe('rubber', (q, -.110, .070), [(.026, -.006), (.030, 0), (.026, .006)], 'x', 20, 1)
    b.tube('cable', [(.10, .125, .03), (.12, .17, .012), (.06, .24, .006)], .004, 8)


prop('table_pack', table, [((0, 0, .45), (1.80, .86, .90)), ((0, .32, 1.10), (1.74, .20, .40))], HOLLOW, 80, ground=True)
prop('counter', counter, None, lod=50)
prop('bundle', lambda b: bundle(b, 4), None, lod=40)
prop('brick', brick, one((0, 0, .058), (.33, .225, .116)), PLASTIC, 40)


# ── crate and tools ─────────────────────────────────────────────────────────
def crate(b):
    W, D, H = .60, .42, .34
    for s in (-1, 1):
        for q in range(3):
            z = .020 + (q + .5) * (H - .04) / 3
            b.box('pine', (0, s * (D / 2 - .009), z), (W - .004, .018, (H - .04) / 3 - .004), .002)
            b.box('pine', (s * (W / 2 - .009), 0, z), (.018, D - .036, (H - .04) / 3 - .004), .002)
        for q in (-1, 1):                                                   # steel corners
            b.box('galv', (s * (W / 2 - .020), q * (D / 2 + .0006), H / 2), (.044, .0016, H - .004), .0004)
            b.box('galv', (s * (W / 2 + .0006), q * (D / 2 - .020), H / 2), (.0016, .044, H - .004), .0004)
            for z in (.05, H / 2, H - .05):
                b.screw((s * (W / 2 - .020), q * (D / 2 + .0014), z), .004, 'y', q)
        b.box('pine', (s * W * .32, 0, .010), (.07, D - .01, .020), .002)
    for q in range(4):
        b.box('pine', (0, -D / 2 + (q + .5) * D / 4, H - .008), (W, D / 4 - .003, .016), .002)
    b.poly('watlas', [(-.16, -D / 2 - .0008, .105), (.16, -D / 2 - .0008, .105), (.16, -D / 2 - .0008, .238), (-.16, -D / 2 - .0008, .238)], rect='w_dock')


def kit(b):
    W, D, H = .42, .24, .19
    b.box('pred', (0, 0, H / 2), (W, D, H), .018)
    for q in range(7):
        for s in (-1, 1):
            b.box('pred', (-W / 2 + .045 + q * .055, s * (D / 2 + .001), .060), (.022, .012, .080), .005)
    b.box('pblack', (0, 0, .122), (W + .006, D + .006, .010), .003)
    for s in (-1, 1):
        b.box('nickel', (s * .13, -D / 2 - .006, .122), (.034, .008, .044), .002)
    b.tube('pblack', [(-.075, 0, H - .004), (-.070, 0, H + .036), (.070, 0, H + .036), (.075, 0, H - .004)], .010, 12)
    lab(b, 'service', 0, -D / 2 - .009, .062, .15, .0535)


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
prop('laptop', props.laptop, P['nz_control_laptop']['boxes'], PLASTIC, 40)
prop('bench', gear.repair_bench, P['nz_repair_bench']['boxes'], HOLLOW, 80, ground=True)
for a_, k_ in (('generator_100', '7kw'), ('generator_240', '12kw')):
    prop(a_, machines.generator(k_), P['nz_generator_' + k_]['boxes'], HOLLOW, 90, ground=True)


class NoFan:
    """Leaves the two fans of the big cooler out: they are models of their own and really turn."""
    def __init__(self, fn): self.fn = fn
    def __call__(self, b):
        keep = b.rotor
        b.rotor = lambda *a, **k: None
        try: self.fn(b)
        finally: b.rotor = keep


for a_, k_ in (('cooler_portable', 'portable'), ('cooler_industrial', 'industrial')):
    for on_ in (False, True):
        prop(a_ + ('_on' if on_ else ''), NoFan(machines.aircon(k_, on_)), P['nz_aircon_' + k_]['boxes'], HOLLOW, 80, ground=True)
prop('fan_rotor', lambda b: b.rotor((0, 0, 0), .224, 'y', -1, False, .044, 7), None, lod=40)
import washshells  # noqa: E402,F401
