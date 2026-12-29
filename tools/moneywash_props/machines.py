"""Generators and air coolers. Sizes come from props.py, so placement and saved positions stay the same."""
import math

from gear import FLOOR, HOLLOW, castor, face, foot, hinge, plate, quad, seam
from props import AIRCON, GENS, one, prop


def door(b, mat, x, y, z, w, h, latch=1, vents=0, hinges=2):
    """Service door on the front: gap, leaf, hinges on one side, flush latch on the other."""
    seam(b, x, y - .001, z, w, h, .010, .003)
    b.rplate(mat, (x, y - .008, z), w, h, .010, .010, .003)
    for k in range(hinges):
        hinge(b, x - latch * (w / 2 + .002), y - .008, z + (k - (hinges - 1) / 2) * h * .70 / max(1, hinges - 1), .055)
    lx = x + latch * (w / 2 - .034)
    b.rplate('stain', (lx, y - .0115, z), .036, .100, .005, .008, .0015)
    b.rplate('dark', (lx, y - .0132, z + .008), .026, .062, .002, .005, .0002)
    with b.at(lx, y - .014, z + .036, rx=-8):
        b.rplate('abs', (0, -.005, -.028), .022, .058, .008, .005, .002)
    b.lathe('nickel', (lx, y - .0115, z - .036), [(.0080, 0), (.0080, .003), (.0065, .005), (0, .005)], 'y', 16, -1)
    if vents:
        b.louvers(mat, (x - latch * .020, y - .008, z), w - .150, vents, min(.030, h * .72 / vents), .010)


def stop_button(b, x, y, z, r=.024):
    b.lathe('pyellow', (x, y, z), [(r * 1.25, 0), (r * 1.25, .003), (r * 1.15, .004)], 'y', 26, -1)
    b.lathe('pred', (x, y - .004, z), [(r * .5, 0), (r * .5, .010), (r * .92, .012), (r, .017), (r * .8, .022), (0, .024)], 'y', 26, -1)


def generator(kind):
    W, D, H = GENS[kind]
    k = {'3kw': .62, '7kw': .82, '12kw': 1.0}[kind]
    big = kind != '3kw'

    def f(b):
        ft, sk = .034 * k + .010, .080 * k + .012
        z0 = ft + sk
        fy = -D / 2 + .034
        # skid: folded channels with fork pockets on rubber mounts
        for s in (-1, 1):
            y = s * (D / 2 - .030)
            b.box('pblack', (0, y, ft + sk / 2), (W, .050, sk), .005)
            for q in (-1, 1):
                b.box('dark', (q * W * .20, s * (D / 2 - .0052), ft + sk * .46), (W * .13, .003, sk * .56), faces={'f': ('dark', None), 'b': ('dark', None)})
                b.rframe('pblack', (q * W * .20, -D / 2 + .001, ft + sk * .46), W * .13, sk * .56, .006, .005, .0015) if s < 0 else None
        for s in (-1, 1):
            b.box('pblack', (s * (W / 2 - .030), 0, ft + sk / 2), (.050, D - .09, sk * .9), .005)
        for sx, sy in quad(4, W / 2 - .070, D / 2 - .034):
            b.lathe('soft', (sx, sy, 0), [(.040 * k + .004, 0), (.040 * k + .004, ft * .3), (.028 * k, ft * .55), (.032 * k, ft)], seg=20)
        hz = .026 * k + .008                                    # stripes keep their shape: several short pieces
        m = max(2, round((W - .060) / (hz * 8)))
        for q in range(m):
            w = (W - .060) / m
            face(b, 'atlas2', 'hazard2', -W / 2 + .030 + (q + .5) * w, -D / 2 - .0042, ft + sk - hz / 2 - .006, w, hz)
        # canopy with rounded edges, frame posts, roof with drip edge
        ch = H - z0 - .022
        b.box('pgrey', (0, .004, z0 + ch / 2), (W - .040, D - .076, ch), .016)
        for sx, sy in quad(4, W / 2 - .030, D / 2 - .032):
            b.box('pblack', (sx, sy, z0 + ch / 2), (.044, .044, ch), .010)
        b.box('pblack', (0, 0, H - .016), (W - .006, D - .010, .032), .011)
        b.box('pgrey', (0, 0, H + .003), (W - .070, D - .074, .014), .006)
        # control cabinet on the right: window, key switch, stop button, outlets
        cw = min(.36, W * .36)
        cx = W / 2 - .062 - cw / 2
        ct, cb = H - .050, z0 + ch * .10
        cz, chh = (ct + cb) / 2, ct - cb
        b.rplate('pblack', (cx, fy - .006, cz), cw, chh, .012, .010, .003)
        lw = cw - .056
        lh = lw * 230 / 420
        lz = ct - .026 - lh / 2
        b.rplate('abs', (cx, fy - .012, lz), lw + .026, lh + .026, .007, .006, .002)
        b.poly('em_lcd', [(cx - lw / 2, fy - .0138, lz - lh / 2), (cx + lw / 2, fy - .0138, lz - lh / 2), (cx + lw / 2, fy - .0138, lz + lh / 2), (cx - lw / 2, fy - .0138, lz + lh / 2)], rect='gen_lcd')
        z = lz - lh / 2 - .013 - .040 * k - .010
        plate(b, 'start', cx - cw * .17, fy - .006, z + .026 * k + .006, cw * .46, cw * .46 * 110 / 260 * .8)
        b.lathe('stain', (cx - cw * .17, fy - .006, z - .012), [(.020 * k + .004, 0), (.020 * k + .004, .003), (.015 * k + .003, .006), (.013 * k + .003, .006)], 'y', 24, -1)
        b.box('pblack', (cx - cw * .17, fy - .022, z - .012), (.010, .022, .034 * k + .004), .003)
        stop_button(b, cx + cw * .28, fy - .006, z, .021 * k + .003)
        # outlets with spring lids
        zo = z - .055 * k - .034
        n = 3 if big else 2
        plate(b, 'outlets', cx, fy - .006, zo + .004, cw * .50, cw * .50 * 60 / 260)
        zo -= .044 * k + .020
        if zo - .040 * k > cb:
            for q in range(n):
                x = cx + (q - (n - 1) / 2) * (cw - .030) / n
                r = .034 * k + .004
                b.rplate('absgrey', (x, fy - .009, zo), r * 2.1, r * 2.3, .004, .006, .0015)
                b.lathe('pteal', (x, fy - .009, zo), [(r * .92, 0), (r * .92, .012), (r * .84, .016), (0, .016)], 'y', 26, -1)
                b.box('pteal', (x, fy - .017, zo + r * 1.0), (r * 1.1, .014, .008), .003)
                b.box('pteal', (x, fy - .0265, zo - r * .55), (r * .7, .006, .006), .002)
        # doors on the left with pressed vents
        x0, x1 = -W / 2 + .062, cx - cw / 2 - .022
        nd = 2 if big else 1
        dw = (x1 - x0 - (nd - 1) * .016) / nd
        for q in range(nd):
            door(b, 'pgrey', x0 + dw / 2 + q * (dw + .016), fy, z0 + ch * .47, dw, ch * .78, 1 if q % 2 == 0 and nd > 1 or nd == 1 else -1, 7 if big else 5)
        lx = x0 + min(.30, dw) / 2
        lbl = {'3kw': 'kw3', '7kw': 'kw7', '12kw': 'kw12'}[kind]
        lw2 = .17 * k + .03
        plate(b, lbl, x0 + lw2 / 2 + .006, fy - .008, z0 + ch * .47 + ch * .39 - lw2 * .22 - .010, lw2, lw2 * 110 / 300)
        plate(b, 'volt2', x1 - .050 * k - .016, fy - .008, z0 + ch * .47 - ch * .39 + .040 * k + .010, .052 * k + .008, .052 * k + .008)
        # big louvred intakes on both ends, framed
        for s in (-1, 1):
            with b.at(s * (W / 2 - .020), 0, 0, rz=90 * s):
                w, h = D * .62, ch * .62
                zc = z0 + ch * .50
                b.rframe('pblack', (0, -.012, zc), w, h, .016, .012, .003)
                b.box('dark', (0, -.0012, zc), (w, .002, h), faces={'f': ('dark', None)})
                m = max(7, int(h / .034))
                if b.lod == 0:
                    for q in range(m):
                        with b.at(0, -.006, zc - h / 2 + (q + .5) * h / m, rx=-38):
                            b.box('pgrey', (0, 0, 0), (w, .0025, h / m * 1.18), .0008)
                else:
                    b.box('pgrey', (0, -.006, zc), (w, .004, h))
                for sx, sz in quad(4, w / 2 + .008, h / 2 + .008):
                    b.screw((sx, -.012, zc + sz), .005)
        # roof: radiator fan, fuel cap, lifting eyes, silencer with rain flap
        if big:
            r = min(D * .27, .20)
            c = (-W * .27, 0, H + .010)
            b.torus('stain', c, r + .010, .008, 'z', 40, 8)
            b.disc('fanoff', (c[0], 0, H + .0118), r + .004, 'z', 1, 36, 'full')
            b.guard((c[0], 0, H + .017), r + .008, 'z', 7, 6, .0024, 'stain', .012, 1)
        fx = .06 if big else -W * .16
        b.lathe('stain', (fx, -D * .22, H + .009), [(.040 * k + .010, 0), (.040 * k + .010, .003), (.030 * k + .006, .006)], seg=26)
        b.lathe('pblack', (fx, -D * .22, H + .014), [(.028 * k + .006, 0), (.030 * k + .006, .003), (.030 * k + .006, .016), (.024 * k + .004, .021), (0, .021)], seg=26)
        b.box('pblack', (fx, -D * .22, H + .038), (.050 * k + .010, .010, .010), .003)
        with b.at(fx + .085 * k + .038, -D * .22, H + .0118, rx=-90):
            plate(b, 'fuel', 0, 0, 0, .080 * k + .010, .044 * k + .0055, .0014)
        for s in (-1, 1):
            b.box('stain', (s * (W / 2 - .085), 0, H + .012), (.060, .040, .006), .002)
            b.torus('stain', (s * (W / 2 - .085), 0, H + .030), .016, .0050, 'y', 20, 8)
        r = .030 + W * .012
        ex, ey = W / 2 - .13, D / 2 - .12
        b.lathe('stain', (ex, ey, H + .004), [(r * 1.7, 0), (r * 1.7, .006), (r * 1.1, .010)], seg=26)
        for q in range(5):
            a = q * 1.2566
            b.nut('nickel', (ex + r * 1.45 * math.cos(a), ey + r * 1.45 * math.sin(a), H + .013), .006, .006)
        b.lathe('stain', (ex, ey, H + .010), [(r, 0), (r, .022), (r * 1.22, .030), (r * 1.22, .100), (r, .108), (r, .134)], seg=28)
        b.lathe('dark', (ex, ey, H + .120), [(r * .9, .010), (0, .010)], seg=20)
        with b.at(ex, ey - r * .95, H + .146, rx=24):
            b.lathe('stain', (0, r * .95, 0), [(0, 0), (r * 1.08, 0), (r * 1.08, .004), (0, .004)], seg=24)
            b.cyl('stain', (0, 0, 0), .005, r * 1.2, 'x', 10)
    return f


def aircon(kind, on):
    W, D, H = AIRCON[kind]
    lit = lambda m: m if on else 'glass_off'  # noqa: E731

    def small(b):
        fy = -D / 2 + .022
        for sx, sy in quad(4, W / 2 - .062, D / 2 - .060):
            castor(b, sx, sy, .030, 14)
        z0 = .078
        b.box('pblack', (0, 0, z0 + .020), (W - .004, D - .012, .040), .012)
        zc = z0 + .036 + (H - z0 - .036 - .030) / 2
        b.box('pwhite', (0, .004, zc), (W - .014, D - .044, H - z0 - .066), .026)
        b.box('pblack', (0, 0, H - .018), (W - .006, D - .014, .034), .014)
        # outlet with moving slats
        ow, oh, oz = W - .120, .130, H - .125
        b.rframe('pblack', (0, fy - .010, oz), ow, oh, .014, .012, .004)
        b.box('dark', (0, fy - .0005, oz), (ow, .003, oh), faces={'f': ('dark', None)})
        for q in range(6 if b.mid else 0):
            with b.at(0, fy - .006, oz - oh / 2 + (q + .5) * oh / 6, rx=28):
                b.box('absgrey', (0, 0, 0), (ow, .018, .0030), .001)
        for q in range(3 if b.hi else 0):
            b.box('absgrey', (-ow / 3 + q * ow / 3, fy - .003, oz), (.003, .006, oh), .001)
        # screen and buttons
        pz = oz - oh / 2 - .072
        b.rplate('pblack', (0, fy - .005, pz), ow + .028, .088, .010, .012, .003)
        q = [(-.142, fy - .0068, pz - .031), (-.004, fy - .0068, pz - .031), (-.004, fy - .0068, pz + .031), (-.142, fy - .0068, pz + .031)]
        b.poly('em_lcd' if on else 'glass_off', q, rect='ac_lcd')
        for k in range(3):
            b.lathe('absgrey', (.040 + k * .038, fy - .005, pz + .012), [(.0130, 0), (.0130, .003), (.0105, .005), (0, .005)], 'y', 20, -1)
        b.box(lit('em_teal'), (.078, fy - .0056, pz - .022), (.100, .002, .005))
        # filter door with a fine grille
        gz0, gz1 = z0 + .062, pz - .062
        gz, gh = (gz0 + gz1) / 2, gz1 - gz0
        seam(b, 0, fy - .001, gz, ow + .028, gh, .014, .003)
        b.rplate('pwhite', (0, fy - .008, gz), ow + .028, gh, .010, .014, .004)
        b.rframe('pblack', (0, fy - .0125, gz + .018), ow - .034, gh - .090, .008, .006, .002)
        b.box('hex', (0, fy - .0085, gz + .018), (ow - .034, .003, gh - .090))
        plate(b, 'filter', -.062, fy - .008, gz - gh / 2 + .026, .118, .0315)
        b.rplate('stain', (.118, fy - .010, gz - gh / 2 + .026), .060, .020, .004, .006, .0015)
        # recessed handles and vents on the sides, exhaust hose behind
        for s in (-1, 1):
            with b.at(s * (W / 2 - .007), .004, 0, rz=90 * s):
                b.rframe('pblack', (0, -.004, H - .190), .130, .040, .008, .005, .002)
                b.box('dark', (0, -.0008, H - .190), (.130, .003, .040), faces={'f': ('dark', None)})
                b.louvers('pwhite', (0, 0, .430), .210, 9, .024, .008)
        with b.at(0, D / 2 - .018, 0, rz=180):
            b.lathe('pblack', (0, -.002, .640), [(.092, 0), (.092, .010), (.080, .016), (.080, .010), (0, .010)], 'y', 32, -1)
            b.louvers('pwhite', (0, 0, .300), .300, 9, .024, .008)

    def large(b):
        fy = -D / 2 + .050
        for sx, sy in quad(4, W / 2 - .080, D / 2 - .080):
            foot(b, sx, sy, .070, .044)
        z0 = .064
        b.box('pblack', (0, 0, z0 + .030), (W - .006, D - .012, .060), .010)
        zc, h = (z0 + .060 + H - .044) / 2, H - z0 - .104
        b.box('pgrey', (0, .018, zc), (W - .044, D - .080, h), .014)
        for sx, sy in quad(4, W / 2 - .030, D / 2 - .034):
            b.box('pblack', (sx, sy, zc), (.050, .050, h), .012)
        b.box('pblack', (0, 0, H - .024), (W - .004, D - .010, .044), .014)
        # cold air outlet along the top
        ow, oh, oz = W - .200, .200, H - .185
        b.rframe('pblack', (0, fy - .016, oz), ow, oh, .020, .020, .005)
        b.box('dark', (0, fy - .0005, oz), (ow, .003, oh), faces={'f': ('dark', None)})
        for q in range(7 if b.mid else 0):
            with b.at(0, fy - .008, oz - oh / 2 + (q + .5) * oh / 7, rx=30):
                b.box('stain', (0, 0, 0), (ow, .026, .0036), .0014)
        for q in range(5 if b.hi else 0):
            b.box('stain', (-ow / 2 + (q + .5) * ow / 5, fy - .004, oz), (.004, .008, oh), .001)
        # middle: door with screen, labels and stop button
        pz = oz - oh / 2 - .150
        b.rplate('pblack', (0, fy - .008, pz), W - .160, .190, .012, .012, .003)
        b.rplate('abs', (-.270, fy - .013, pz), .340, .160, .006, .010, .002)
        q = [(-.426, fy - .0148, pz - .070), (-.114, fy - .0148, pz - .070), (-.114, fy - .0148, pz + .070), (-.426, fy - .0148, pz + .070)]
        b.poly('em_lcd' if on else 'glass_off', q, rect='ac_lcd')
        for k in range(4):
            b.lathe('absgrey', (-.045 + k * .052, fy - .008, pz + .036), [(.0175, 0), (.0175, .004), (.0145, .007), (0, .007)], 'y', 22, -1)
            b.lathe(lit(('em_green', 'em_teal', 'em_teal', 'em_amber')[k]), (-.045 + k * .052, fy - .008, pz + .066), [(.0050, 0), (.0050, .001), (0, .003)], 'y', 12, -1)
        plate(b, 'cold', .035, fy - .008, pz - .040, .190, .0507)
        stop_button(b, .230, fy - .008, pz + .010, .028)
        plate(b, 'volt2', .345, fy - .008, pz + .030, .080, .080)
        plate(b, 'rating', .345, fy - .008, pz - .052, .110, .063)
        # two fans behind bell mouths
        ih = .560
        iz = z0 + .110 + ih / 2
        cw = (W - .160) / 2
        with b.at(0, fy - .040, iz, rx=90):
            b.plate_holes('pgrey', 0, 0, 0, [(s * cw / 2, 0, .232, cw, ih) for s in (-1, 1)], seg=40)
        for s in (-1, 1):
            b.box('pgrey', (s * (cw - .006), fy - .019, iz), (.012, .040, ih), .003)
            b.box('pgrey', (0, fy - .019, iz + s * (ih / 2 - .006)), (cw * 2, .040, .012), .003)
            x = s * cw / 2
            b.lathe('stain', (x, fy - .040, iz), [(.224, -.030), (.224, -.002), (.228, .005), (.238, .008), (.246, .004), (.246, 0)], 'y', 40, -1)
            b.rotor((x, fy - .038, iz), .224, 'y', -1, on, .044, 7)
            b.guard((x, fy - .046, iz), .234, 'y', 7, 6, .0022, 'stain', .010)
            for q in range(4):
                a = math.pi / 2 * q + math.pi / 4
                b.screw((x + .318 * math.cos(a) * .80, fy - .040, iz + .318 * math.sin(a) * .80), .008)
        plate(b, 'caution', 0, fy - .040, iz - ih / 2 + .040, .080, .0507)
        # side doors with vents, pipes on the back
        for s in (-1, 1):
            with b.at(s * (W / 2 - .022), .018, 0, rz=90 * s):
                door(b, 'pgrey', 0, 0, zc, D - .200, h - .100, s, 0, 3)
                for zz in (zc + h * .26, zc - h * .26):
                    b.louvers('pgrey', (-s * .020, -.008, zz), D - .360, 9, .030, .011)
        for s, m in ((-1, 'stain'), (1, 'copper')):
            b.lathe(m, (s * .10, D / 2 - .022, .300), [(.034, 0), (.034, .010), (.022, .012), (.022, .022)], 'y', 22)
    return large if kind == 'industrial' else small


for k_, (W_, D_, H_) in GENS.items():
    prop('nz_generator_' + k_, generator(k_), [((0, 0, H_ / 2), (W_, D_, H_)), ((W_ / 2 - .13, D_ / 2 - .12, H_ + .08), (.1, .1, .16))], HOLLOW, 90, **FLOOR)
for k_, (W_, D_, H_) in AIRCON.items():
    for on_ in (False, True):
        prop('nz_aircon_%s%s' % (k_, '_on' if on_ else ''), aircon(k_, on_), one((0, 0, H_ / 2), (W_, D_, H_)), HOLLOW, 80, **FLOOR)
