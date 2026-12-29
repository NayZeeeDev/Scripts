"""The detailed props: bottles, hand tools, fallen hair and the supply crate.

Same size, origin and grip as the simple versions they replaced, so the script
needs nothing changed. Bottles stand on their base with the label facing +Y;
tools point up Z from the grip. Colour that changes per variant uses 'tint'.
"""
from kit import *
rad = math.radians

# --- shapes ---------------------------------------------------------------------------
def rings(mat, R, loc=(0, 0, 0), rot=(0, 0, 0), caps=True):
    """Skins a stack of equal loops of points."""
    bm = bmesh.new(); V = [[bm.verts.new(p) for p in r] for r in R]; n = len(R[0])
    for a, b in zip(V, V[1:]):
        for i in range(n): j = (i + 1) % n; bm.faces.new((a[i], a[j], b[j], b[i]))
    if caps:
        for r in (V[0], V[-1]): bm.faces.new(r)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces); add(bm, mat, loc, rot)
def ribbed(mat, prof, ribs, depth, loc=(0, 0, 0), rot=(0, 0, 0)):
    """A lathe with fine vertical ribs. prof: (radius, z, rib strength 0-1)."""
    n = ribs * 2
    rings(mat, [[((r - depth * k * (i % 2)) * math.cos(2 * pi * i / n), (r - depth * k * (i % 2)) * math.sin(2 * pi * i / n), z) for i in range(n)] for r, z, k in prof], loc, rot)
def squircle(mat, prof, e=4.5, n=32, loc=(0, 0, 0), rot=(0, 0, 0), caps=True):
    """Rounded-square sections: (half width, half depth, z)."""
    s = lambda v: math.copysign(abs(v) ** (2 / e), v)
    rings(mat, [[(a * s(math.cos(2 * pi * (i + .5) / n)), b * s(math.sin(2 * pi * (i + .5) / n)), z) for i in range(n)] for a, b, z in prof], loc, rot, caps)
def shell(mat, prof, a0, a1, n, loc=(0, 0, 0), rot=(0, 0, 0)):
    """Part of a lathe, seen from outside. Angles in radians from the front (+Y) towards +X."""
    bm = bmesh.new(); V = [[bm.verts.new((r * math.sin(a0 + (a1 - a0) * i / n), r * math.cos(a0 + (a1 - a0) * i / n), z)) for i in range(n + 1)] for r, z in prof]
    for p, q in zip(V, V[1:]):
        for i in range(n):
            f = bm.faces.new((p[i], p[i + 1], q[i + 1], q[i])); f.normal_update(); c = f.calc_center_median()
            if f.normal.x * c.x + f.normal.y * c.y < 0: f.normal_flip()
    add(bm, mat, loc, rot)
def helix(mat, r, z0, z1, turns, t, seg=16, n=5, loc=(0, 0, 0), rot=(0, 0, 0), flat=1.0):
    k = int(turns * seg); keep = len(__import__('kit').parts); tube(mat, [(r * math.cos(2 * pi * turns * i / k), r * math.sin(2 * pi * turns * i / k), z0 + (z1 - z0) * i / k) for i in range(k + 1)], [t * min(1, .25 + min(i, k - i) * .25) for i in range(k + 1)], n, flat)
    if loc != (0, 0, 0) or rot != (0, 0, 0): bm, _ = __import__('kit').parts.pop(); add(bm, mat, loc, rot)
def torus(mat, r, t, loc=(0, 0, 0), rot=(0, 0, 0), n=28, m=8, sx=1.0):
    bm = bmesh.new(); V = [[bm.verts.new(((r + t * math.cos(2 * pi * j / m)) * math.cos(2 * pi * i / n) * sx, (r + t * math.cos(2 * pi * j / m)) * math.sin(2 * pi * i / n), t * math.sin(2 * pi * j / m))) for j in range(m)] for i in range(n)]
    for i in range(n):
        for j in range(m): bm.faces.new((V[i][j], V[(i + 1) % n][j], V[(i + 1) % n][(j + 1) % m], V[i][(j + 1) % m]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces); add(bm, mat, loc, rot)
def blob(mat, loc, size, rot=(0, 0, 0), n=8, m=5):
    lathe(mat, [(math.sin(pi * k / m) if 0 < k < m else 0, -math.cos(pi * k / m)) for k in range(m + 1)], n=n); K = __import__('kit').parts; bm, _ = K.pop(); bm.transform(Matrix.Diagonal((*size, 1))); add(bm, mat, loc, rot)
def screw(loc, rot, r=.0035, mat='steel'):   # a domed head with a coin slot
    lathe(mat, [(0, 0), (r, 0), (r, r * .30), (r * .72, r * .52), (0, r * .58)], loc, rot, 18)
    __import__('kit').box('gloss_dark', (r * 1.5, r * .24, r * .1), (0, 0, r * .565), bevel=0); K = __import__('kit').parts; bm, _ = K.pop(); add(bm, 'gloss_dark', loc, rot)

def register(prop, PROPS):
    known = set(PROPS)

    # --- bottles ---------------------------------------------------------------------
    def dye(level):
        def f():
            rnd = random.Random(20 + level); top = .006 + .021 * level
            # squeeze bottle: pinched foot, slightly drawn-in waist, soft shoulder, mould line round the base
            lathe('frost', [(0, .0025), (.024, .0015), (.0285, 0), (.0312, .0012), (.032, .004), (.0318, .0075), (.0320, .0082), (.0318, .030), (.0316, .060), (.0318, .095), (.0320, .112), (.0310, .1185), (.0280, .1245), (.0225, .1295), (.0165, .1330), (.0132, .1345), (.0132, .1415)], n=36)
            if level: lathe('tint', [(0, .0032), (.0270, .0032), (.0296, .0060), (.0298, .010), (.0298, top - .0012), (.0302, top), (.0290, top - .0006), (0, top - .0007)], n=36)   # climbs the wall a little, like real liquid
            else: lathe('tint', [(0, .0032), (.0262, .0032), (.0285, .0048), (.0262, .0042), (0, .0040)], n=30)
            for _ in range((5 - level) * 5):      # what clings to the wall as the level drops
                a, z = rnd.uniform(-pi, pi), rnd.uniform(top + .004, .110); w = rnd.uniform(.0011, .0026)
                blob('tint', (.0299 * math.sin(a), .0299 * math.cos(a), z), (w, .0006, w * rnd.uniform(1.0, 1.5)), (0, 0, -math.degrees(a)), 7, 4)
                if rnd.random() < .55: L = min(z - top, rnd.uniform(.010, .038)); blob('tint', (.0300 * math.sin(a), .0300 * math.cos(a), z - L / 2), (w * .42, .0004, L / 2), (0, 0, -math.degrees(a)), 6, 4)
            shell('dye_label', [(.0322, .024), (.0324, .0245), (.0324, .0775), (.0322, .078)], rad(-88), rad(40), 22); shell('tint', [(.03245, .0625), (.0327, .0629), (.0327, .0722), (.03245, .0726)], rad(-80), rad(32), 20)
            for k in range(13):                   # moulded scale beside the label
                long = k % 3 == 0; shell('soft_cream', [(.0321, .012 + k * .0078), (.0325, .0122 + k * .0078), (.0325, .0128 + k * .0078), (.0321, .0130 + k * .0078)], rad(48), rad(48 + (17 if long else 10)), 3)
            helix('frost', .0137, .1350, .1395, 1.5, .0008, 18, 4)
            ribbed('soft_espresso', [(.0140, .1385, 0), (.0156, .1390, .2), (.0158, .1405, 1), (.0158, .1515, 1), (.0152, .1532, .3), (.0120, .1548, 0)], 26, .0011)
            lathe('soft_espresso', [(.0125, .1545), (.0095, .1570), (.0080, .1600), (.0060, .1690), (.0040, .1790), (.0034, .1812), (.0036, .1820), (.0030, .1838), (.0016, .1840), (.0014, .1815), (0, .1812)], n=22)
            for z, r in ((.1625, .0079), (.1665, .0070), (.1705, .0061)): torus('soft_espresso', r - .0004, .0005, (0, 0, z), n=20, m=5)
            blob('tint', (.0012, .0022, .1836), (.0013, .0010, .0009), n=7, m=4)      # a bead left on the nozzle
        return f
    for lv in range(6): prop(f'dye_{lv}', 25)(dye(lv))

    @prop('polish', 20)
    def _():
        # thick square glass over a heavy base; the polish sits well inside it
        squircle('glass', [(.0145, .0145, 0), (.0168, .0168, .0008), (.0176, .0176, .0026), (.0176, .0176, .0305), (.0170, .0170, .0335), (.0140, .0140, .0358), (.0095, .0095, .0368), (.0078, .0078, .0376), (.0076, .0076, .0415)], 5, 32)
        squircle('tint', [(.0095, .0095, .0062), (.0125, .0125, .0066), (.0138, .0138, .0082), (.0140, .0140, .0290), (.0128, .0128, .0320), (.0095, .0095, .0338), (.0060, .0060, .0348), (.0058, .0058, .0410)], 4, 28)
        squircle('glass', [(.0120, .0120, .0022), (.0132, .0132, .0030), (.0120, .0120, .0040)], 4, 24)      # the lens of glass under the colour
        lathe('steel', [(.0082, .0412), (.0088, .0414), (.0088, .0424), (.0082, .0426)], n=24)
        ribbed('soft_espresso', [(.0080, .0424, 0), (.0089, .0428, .2), (.0090, .0440, 1), (.0084, .0640, 1), (.0077, .0815, 1), (.0072, .0835, .3), (.0058, .0842, 0)], 24, .0008)
    @prop('polish_brush', 15)
    def _():
        ribbed('soft_espresso', [(.0058, -.0410, 0), (.0070, -.0404, .3), (.0076, -.0385, 1), (.0084, -.0180, 1), (.0090, .0070, 1), (.0089, .0082, .2), (.0062, .0086, 0)], 24, .0008)
        lathe('gloss_dark', [(.0062, .0084), (.0060, .0100), (.0030, .0108), (.0019, .0120), (.0018, .0300), (.0024, .0312), (.0025, .0400), (.0021, .0404), (0, .0404)], n=16)
        rnd = random.Random(5)
        for i in range(34):                       # flat, fanned, rounded at the end
            u, v = rnd.uniform(-1, 1), rnd.uniform(-1, 1); end = .0580 - .0022 * u * u
            tube('bristle', [(u * .0017, v * .0010, .0396), (u * .0026, v * .0011, .0475), (u * .0038, v * .0008, end)], [.00022, .00022, .00012], 3)
        squircle('tint', [(.0010, .0006, .0452), (.0029, .0015, .0462), (.0036, .0019, .0500), (.0042, .0020, .0540), (.0040, .0016, .0572), (.0026, .0009, .0592), (.0010, .0004, .0598)], 2.4, 16)
        blob('tint', (.0012, .0004, .0600), (.0013, .0010, .0014), n=8)
    # --- nail tools -------------------------------------------------------------------
    @prop('efile', 15)
    def _():
        lathe('alu', [(0, -.0705), (.0070, -.0700), (.0088, -.0680), (.0100, -.0620), (.0108, -.0500), (.0110, -.0420), (.0106, -.0415)], n=28)
        ribbed('soft_cream', [(.0104, -.0416, 0), (.0110, -.0408, .3), (.0110, -.0060, 1), (.0104, .0140, 1), (.0096, .0260, 1), (.0092, .0268, 0)], 22, .0006)
        lathe('ring_glow', [(.0092, .0266), (.0097, .0270), (.0096, .0284), (.0091, .0288)], n=24); lathe('alu', [(.0091, .0286), (.0088, .0330), (.0080, .0395), (.0074, .0405)], n=28)
        ribbed('steel', [(.0070, .0402, 0), (.0080, .0406, .4), (.0081, .0430, 1), (.0079, .0520, 1), (.0074, .0532, .3), (.0060, .0540, 0)], 18, .0007); lathe('steel', [(.0060, .0538), (.0052, .0600), (.0036, .0640), (.0024, .0648), (0, .0648)], n=20)
        for k in range(3): box('gloss_dark', (.0060, .0008, .0006), (0, .0050 * math.cos(2 * pi * k / 3), .0600), (0, 0, 120 * k), 0)
        lathe('steel', [(.0012, .0640), (.0012, .0745), (.0017, .0755)], n=12); lathe('diamond', [(.0016, .0752), (.0026, .0775), (.0030, .0805), (.0026, .0855), (.0014, .0915), (0, .0950)], n=16)
        for k in range(10): a = 2 * pi * k / 10; box('gloss_dark', (.0011, .0012, .0090), (.0105 * math.cos(a), .0105 * math.sin(a), -.0550), (0, 0, math.degrees(a) + 90), .0004, 1)
        box('gloss_dark', (.0050, .0014, .0085), (0, .0108, -.0300), bevel=.0006, seg=2); blob('gold_glow', (0, .0113, -.0205), (.0007, .0004, .0007))
        lathe('rubber', [(.0062, -.0700), (.0048, -.0730), (.0042, -.0800), (.0030, -.0850), (0, -.0852)], n=16)
        helix('rubber', .0066, -.0860, -.1500, 11, .0017, 13, 5); tube('rubber', [(.0066, 0, -.1495), (.0060, .008, -.158), (.002, .040, -.170), (.014, .090, -.180), (.020, .120, -.180)], .0017, 7)
    @prop('glue', 15)
    def _():
        lathe('frost', [(0, -.0295), (.0100, -.0300), (.0128, -.0296), (.0136, -.0280), (.0136, .0080), (.0128, .0112), (.0100, .0138), (.0074, .0150), (.0070, .0154), (.0070, .0205)], n=32)
        lathe('tip_nat', [(0, -.0282), (.0112, -.0282), (.0124, -.0268), (.0124, .0010), (.0126, .0016), (.0116, .0011), (0, .0010)], n=28)
        shell('glue_label', [(.0137, -.0225), (.01385, -.0222), (.01385, .0048), (.0137, .0051)], -pi, pi, 36)
        helix('frost', .0074, .0160, .0200, 1.6, .0007, 16, 5); torus('acrylic', .0076, .0010, (0, 0, .0156), n=22, m=6); blob('acrylic', (.0060, .0052, .0150), (.0020, .0014, .0022))
        ribbed('soft_cream', [(.0074, .0196, 0), (.0083, .0200, .3), (.0084, .0212, 1), (.0082, .0262, 1), (.0074, .0274, 0)], 20, .0006)
        lathe('soft_cream', [(.0074, .0272), (.0052, .0290), (.0036, .0330), (.0022, .0400), (.0011, .0462), (.0009, .0468), (.0005, .0468), (0, .0455)], n=18); blob('acrylic', (.0004, .0002, .0472), (.0010, .0010, .0012))
    def nail_tip(x, y, z, w, h, tilt=0, yaw=0):
        bm = bmesh.new(); top, low = [], []
        for d, out in ((0, top), (-.0005, low)):
            for j in range(8):
                v = (0, .2, .4, .6, .75, .87, .95, 1)[j]; hw = w / 2 * (.90 + .10 * math.sin(pi * min(v * 1.25, 1))) * (1 if v < .72 else math.sqrt(max(0, 1 - ((v - .72) / .285) ** 2)))
                out.append([bm.verts.new((hw * math.sin(t) / math.sin(1.05), (v - .5) * h, d + w * .42 * (math.cos(t) - math.cos(1.05)) * (hw * 2 / w) + .0012 * math.sin(pi * v))) for t in np.linspace(-1.05, 1.05, 6)])
        for g, s in ((top, 1), (low, -1)):
            for a, b in zip(g, g[1:]):
                for i in range(5): q = (a[i], a[i + 1], b[i + 1], b[i]); bm.faces.new(q if s > 0 else q[::-1])
        e = lambda g: g[0] + [r[-1] for r in g[1:]] + g[-1][-2::-1] + [r[0] for r in g[-2:0:-1]]; A, B2 = e(top), e(low)
        for i in range(len(A)): j = (i + 1) % len(A); bm.faces.new((A[i], B2[i], B2[j], A[j]))
        bm.normal_update(); add(bm, 'tip_nat', (x, y, z), (tilt, 0, yaw))
    @prop('tip_tray', 15)
    def _():
        W, D = .150, .090
        squircle('acrylic', [(W / 2 - .002, D / 2 - .002, 0), (W / 2, D / 2, .0012), (W / 2, D / 2, .0030), (W / 2 - .001, D / 2 - .001, .0036)], 14, 40)
        for y in (-D / 2 + .001, 0, D / 2 - .001): box('acrylic', (W - .003, .0016, .0145), (0, y, .0104), bevel=.0006)
        for i in range(6): box('acrylic', (.0016, D - .003, .0145), (-W / 2 + .001 + i * (W - .002) / 5, 0, .0104), bevel=.0006)
        rnd = random.Random(4); sizes = [.0145, .0135, .0128, .0120, .0113, .0106, .0100, .0094, .0088, .0082]
        for k, w in enumerate(sizes):
            c, r = k % 5, k // 5; x = (c - 2) * .0296; y = (.0215 if r == 0 else -.0215)
            for s in range(3): nail_tip(x + rnd.uniform(-.0008, .0008), y + rnd.uniform(-.001, .001) - .005, .0042 + s * .0021, w, w * 2.05, 0, rnd.uniform(-5, 5))
        for r, y in ((0, .0405), (1, -.0045)):    # one number at the head of each well
            for c in range(5):
                x = (2 - c) * .0296; bm = bmesh.new(); bm.faces.new([bm.verts.new(p) for p in ((x - .0100, y - .0030, .00375), (x + .0100, y - .0030, .00375), (x + .0100, y + .0030, .00375), (x - .0100, y + .0030, .00375))]); bm.normal_update(); add(bm, 'tray_numbers')
    @prop('uv_lamp', 25)
    def _():
        def arch(w, h, n=26, e=3.4, z0=.012): return [(w * math.copysign(abs(math.cos(pi * i / n)) ** (2 / e), math.cos(pi * i / n)), z0 + h * abs(math.sin(pi * i / n)) ** (2 / e)) for i in range(n + 1)]
        def skin(mat, loops, flip=False):         # loops of (y, [(x, z)]) from front to back
            bm = bmesh.new(); V = [[bm.verts.new((x, y, z)) for x, z in o] for y, o in loops]
            for a, b in zip(V, V[1:]):
                for i in range(len(a) - 1): q = (a[i], a[i + 1], b[i + 1], b[i]); bm.faces.new(q if flip else q[::-1])
            bm.normal_update(); add(bm, mat)
        O, I = lambda k: arch(.200 - k, .118 - k), lambda k=0: arch(.178 + k, .092 + k)
        skin('soft_cream', [(-.114, I(.004)), (-.120, I(.010)), (-.1205, O(.008)), (-.117, O(.002)), (-.110, O(0)), (.110, O(0)), (.117, O(.002)), (.1205, O(.008)), (.120, I(.010)), (.114, I(.004))])
        skin('gloss_dark', [(-.114, I(.004)), (-.108, I()), (.108, I()), (.114, I(.004))], True)
        for s in (-1, 1): box('soft_cream', (.022, .236, .004), (s * .189, 0, .0128), bevel=.001)
        squircle('plastic_dark', [(.196, .116, .0098), (.196, .116, .0112)], 12, 48); squircle('soft_cream', [(.194, .114, 0), (.200, .120, .0016), (.200, .120, .0085), (.197, .117, .0098)], 12, 48)      # the seam where the magnetic base lifts off
        a = arch(.176, .090, 60); L = [0]
        for p, q in zip(a, a[1:]): L.append(L[-1] + math.dist(p, q))
        for y in (-.075, -.025, .025, .075):
            for k in range(8):
                t = L[-1] * (.13 + .74 * k / 7); i = max(j for j in range(60) if L[j] <= t); (x0, z0), (x1, z1) = a[i], a[i + 1]; g = math.degrees(math.atan2(z1 - z0, x1 - x0))
                lathe('steel', [(0, 0), (.0055, 0), (.0050, .0012), (.0032, .0014)], (x0, y, z0), (0, -g, 0), 12); lathe('uv_glow', [(.0040, .0012), (.0036, .0028), (.0021, .0042), (0, .0047)], (x0, y, z0), (0, -g, 0), 10)
        box('gloss_dark', (.078, .040, .0022), (0, -.030, .1305), bevel=.0010, seg=2); bm = bmesh.new(); bm.faces.new([bm.verts.new(p) for p in ((-.030, -.044, .13175), (.030, -.044, .13175), (.030, -.016, .13175), (-.030, -.016, .13175))]); bm.normal_update(); add(bm, 'uv_timer')
        lathe('soft_cream', [(.0112, 0), (.0112, .0010), (.0100, .0014), (.0060, .0012), (0, .0011)], (0, .020, .1299), n=26); torus('gloss_dark', .0118, .0007, (0, .020, .1302), n=26, m=5); torus('gold_glow', .0042, .0004, (0, .020, .1312), n=18, m=5)
    @prop('nail_clipper', 15)
    def _():
        for s in (-1, 1):
            P = [(s * .0095, 0, -.0560), (s * .0125, 0, -.0450), (s * .0150, 0, -.0280), (s * .0140, 0, -.0100), (s * .0085, 0, .0040), (s * .0045, 0, .0130), (s * .0050, 0, .0220), (s * .0064, 0, .0290)]
            tube('steel', P, [.0030, .0034, .0036, .0036, .0040, .0046, .0044, .0036], 12, .72); tube('sil_rose', P[:4] + [(s * .0132, 0, -.0080)], [.0042, .0050, .0053, .0050, .0044], 14, .80); torus('sil_rose', .0040, .0008, (s * .0129, 0, -.0074), (0, s * -22, 0), 16, 5)
            tube('steel', [(s * .0060, 0, -.0060), (s * .0100, 0, -.0170), (s * .0064, 0, -.0300), (s * .0004, 0, -.0360)], .0013, 6, 2.0)       # leaf spring
        cyl('steel', .0062, .0100, (0, -.0050, .0130), (-90, 0, 0), 24, .0008); screw((0, .0049, .0130), (-90, 0, 0), .0040); screw((0, -.0049, .0130), (90, 0, 0), .0040)
        # the head: a hoop the tip slides into, with a curved blade dropping through it
        box('steel', (.0210, .0070, .0050), (0, .0010, .0300), bevel=.0010); box('steel', (.0040, .0210, .0050), (-.0085, .0110, .0330), bevel=.0010); box('steel', (.0040, .0210, .0050), (.0085, .0110, .0330), bevel=.0010); box('steel', (.0210, .0036, .0050), (0, .0205, .0330), bevel=.0010)
        for a, b, y in ((-1, 1, .0030),): rings('chrome', [[(.0066 * u, y + (.0022 - .0022 * u * u) + d, .0345 + z) for u, d, z in [(u, 0, 0) for u in np.linspace(-1, 1, 9)] + [(u, .0007, .0026) for u in np.linspace(1, -1, 9)]], [(.0066 * u, y + .0120 + (.0022 - .0022 * u * u) + d, .0345 + z) for u, d, z in [(u, 0, .0012) for u in np.linspace(-1, 1, 9)] + [(u, .0007, .0020) for u in np.linspace(1, -1, 9)]]])
        for x in (-.0085, .0085): cyl('steel', .0011, .0008, (x, .0150, .0355), n=10, bev=.0003)
    @prop('nail_file', 15)
    def _():
        o = [(-.0095, -.0840)] + [(-.0095 + .0060 * (1 - math.cos(a)), -.0840 - .0060 * math.sin(a)) for a in np.linspace(0, pi / 2, 6)[1:]] + [(-.0035 + .0180 * math.sin(pi * t) ** .55 * 1.0, -.0900 + .1800 * t) for t in np.linspace(.004, .996, 30)] + [(-.0095 + .0060 * (1 - math.cos(a)), .0840 + .0060 * math.sin(a)) for a in np.linspace(pi / 2, 0, 6)]
        grow = lambda k: [(x + (-k if x < -.005 else k), y * (1 + k / .09)) for x, y in o]
        face = lambda y, k: [(x, y, z) for x, z in grow(k)]
        rings('foam', [face(-.0006, -.0002), face(-.0002, .0002), face(.0026, .0002), face(.0030, -.0002)]); rings('emery', [face(-.0010, -.0005), face(-.0005, -.0001)]); rings('emery', [face(.0029, -.0001), face(.0034, -.0005)])
        for y, s in ((-.00103, -1), (.00343, 1)): bm = bmesh.new(); f = bm.faces.new([bm.verts.new(p) for p in face(y, -.0006)]); f.normal_update(); (f.normal.y * s < 0) and f.normal_flip(); add(bm, 'file_grit')

    # --- hair tools -------------------------------------------------------------------
    def shears(insert, comb):
        for s in (-1, 1):
            y0 = s * .0012
            # hollow-ground blade: flat inside, convex outside, drawn to a point
            R = []
            for t in np.linspace(0, 1, 14):
                z = .0240 + .0940 * t; e = .0052 * (1 - t) ** .55 * (1 + .12 * math.sin(pi * t)) + .0002; back = -.0046 * (1 - t) ** .8 - .0002; th = .0019 * (1 - .72 * t); m = back * .35
                R.append([(s * back, y0 - s * .0010, z), (s * e, y0 - s * .0010, z), (s * (e * .55), y0 - s * .0010 + s * th * .75, z), (s * m, y0 - s * .0010 + s * th, z), (s * back, y0 - s * .0010 + s * th * .5, z)])
            if comb and s > 0:                    # notched edge: teeth with gaps between them
                for r in R: r[1] = (r[1][0] * .30, *r[1][1:]); r[2] = (r[2][0] * .25, *r[2][1:])
            rings('steel', R)
            if comb and s > 0:
                for k in range(26): t = .08 + .84 * k / 25; z = .0240 + .0940 * t; e = .0052 * (1 - t) ** .55 * (1 + .12 * math.sin(pi * t)); box('steel', (e * .92, .0011, .0017), (e * .50, y0 - .0004, z), bevel=.0002, seg=1); box('steel', (.0007, .0012, .0008), (e * .95, y0 - .0004, z), (0, 45, 0), 0)
            tube('steel', [(s * -.0004, y0, .0300), (s * -.0010, y0, .0200), (s * -.0042, y0, .0060), (s * -.0082, y0, -.0100), (s * -.0120, y0, -.0240), (s * -.0150, y0, -.0345)], [.0050, .0049, .0042, .0035, .0031, .0030], 14, .62)
            torus('steel', .0128, .0024, (s * -.0205, y0, -.0480), (90, 0, 0), 32, 10); torus(insert, .0110, .0024, (s * -.0205, y0, -.0480), (90, 0, 0), 30, 8)
        ribbed('steel', [(.0044, 0, 0), (.0050, .0003, .4), (.0050, .0018, 1), (.0046, .0023, .3), (.0030, .0024, 0)], 16, .0005, (0, .0024, .0290), (-90, 0, 0)); lathe('gold', [(.0032, .0023), (.0030, .0028), (0, .0029)], (0, .0024, .0290), (-90, 0, 0), 20); box('gloss_dark', (.0044, .0003, .0007), (0, .0054, .0290), bevel=0)
        lathe('steel', [(0, 0), (.0042, 0), (.0040, .0009), (0, .0012)], (0, -.0024, .0290), (90, 0, 0), 20)
        tube('steel', [(.0290, -.0012, -.0570), (.0325, -.0012, -.0635), (.0350, -.0010, -.0710), (.0345, -.0006, -.0790), (.0310, .0, -.0850)], [.0026, .0024, .0021, .0018, .0014], 12, .75); blob(insert, (.0118, 0, -.0370), (.0016, .0022, .0022))
    prop('scissors', 20)(lambda: shears('sil_terracotta', False)); prop('thinning_shears', 20)(lambda: shears('sil_olive', True))

    @prop('sprayer', 20)
    def _():
        lathe('steel', [(.0100, -.0960), (.0118, -.0950), (.0124, -.0880), (.0122, -.0500), (.0128, -.0100), (.0134, .0150), (.0132, .0320), (.0145, .0450), (.0190, .0580), (.0255, .0700), (.0300, .0790), (.0318, .0850), (.0318, .0885), (.0308, .0905)], n=36)
        lathe('chrome', [(.0308, .0900), (.0314, .0912), (.0308, .0928), (.0290, .0930)], n=36); lathe('soft_espresso', [(.0292, .0926), (.0280, .0934), (0, .0940)], n=32)
        for r, k in ((0, 1), (.0068, 6), (.0135, 12), (.0205, 18)):
            for i in range(k): a = 2 * pi * i / k; lathe('sil_rose', [(.0015, 0), (.0012, .0014), (.0006, .0022), (0, .0020)], (r * math.cos(a), r * math.sin(a), .0934), n=7)
        for z in (-.036, -.030, -.024, -.018, -.012): torus('soft_espresso', .0122, .0012, (0, 0, z), n=30, m=6)
        squircle('soft_espresso', [(.0060, .0100, 0), (.0064, .0104, .0012), (.0058, .0096, .0026), (.0040, .0070, .0030)], 3, 24, (0, .0128, .0060), (-90, 0, 0)); box('chrome', (.0066, .0008, .0010), (0, .0160, .0060), bevel=.0003, seg=1)
        ribbed('chrome', [(.0104, -.1060, 0), (.0124, -.1055, .4), (.0126, -.1040, 1), (.0126, -.0975, 1), (.0118, -.0960, 0)], 20, .0009); lathe('steel', [(.0090, -.1110), (.0096, -.1105), (.0096, -.1058)], n=24)
        path = [(0, 0, -.108), (0, -.004, -.135), (0, -.016, -.170), (.002, -.040, -.205), (.010, -.080, -.235), (.024, -.125, -.252), (.040, -.165, -.258)]; Q = []
        for k in range(97):                       # ribbed hose: smooth curve, alternating radius
            t = k / 96 * (len(path) - 1); i = min(int(t), len(path) - 2); f = t - i; p0, p1, p2, p3 = (np.array(path[max(0, min(len(path) - 1, j))]) for j in (i - 1, i, i + 1, i + 2)); Q.append(tuple(.5 * (2 * p1 + (p2 - p0) * f + (2 * p0 - 5 * p1 + 4 * p2 - p3) * f * f + (3 * p1 - p0 - 3 * p2 + p3) * f ** 3)))
        tube('chrome', Q, [.0080 if k % 2 else .0066 for k in range(97)], 10)
    @prop('bowl', 20)
    def _():
        n = 48; spout = lambda a: math.exp(-(((a - pi / 2 + pi) % (2 * pi) - pi) / .26) ** 2)
        def ring(r, z, k): return [((r + .012 * k * spout(2 * pi * i / n)) * math.cos(2 * pi * i / n), (r + .012 * k * spout(2 * pi * i / n)) * math.sin(2 * pi * i / n), z - .0015 * k * spout(2 * pi * i / n)) for i in range(n)]
        rings('sil_rose', [ring(.0420, -.0100, 0), ring(.0440, -.0080, 0), ring(.0500, .0040, 0), ring(.0570, .0180, 0), ring(.0632, .0310, .3), ring(.0664, .0385, 1), ring(.0680, .0404, 1), ring(.0682, .0418, 1), ring(.0668, .0424, 1), ring(.0650, .0412, 1), ring(.0612, .0320, .4), ring(.0560, .0200, 0), ring(.0505, .0080, 0), ring(.0440, -.0010, 0), ring(.0350, -.0050, 0)])
        for r, z in ((.0597, .0290), (.0577, .0240)): torus('soft_cream', r - .0003, .0005, (0, 0, z), n=44, m=4)
        ribbed('rubber', [(.0400, -.0120, 0), (.0446, -.0118, .4), (.0452, -.0100, 1), (.0444, -.0072, .5), (.0420, -.0070, 0)], 40, .0010)
        bm = bmesh.new(); V = []                  # cream pooled in the bowl, with the marks of the whisk still in it
        for j in range(15):
            q = j / 14; r = .0548 * q; V.append([bm.verts.new((r * math.cos(2 * pi * i / n), r * math.sin(2 * pi * i / n), .0168 + .0011 * math.sin(2 * (2 * pi * i / n) + q * 17) * math.sin(pi * min(1, q * 1.05)) ** .7 + .0012 * q ** 8)) for i in range(n)] if j else [bm.verts.new((0, 0, .0172))])
        for a, c in zip(V, V[1:]):
            for i in range(n): k = (i + 1) % n; bm.faces.new((a[0], c[i], c[k]) if len(a) == 1 else (a[i], c[i], c[k], a[k]))
        bm.normal_update(); add(bm, 'dye_cream'); rnd = random.Random(9)
        for _ in range(7): a, z = rnd.uniform(0, 2 * pi), rnd.uniform(.0195, .0300); r = .0550 + (z - .0190) * .44; blob('dye_cream', (r * math.cos(a), r * math.sin(a), z), (.0009, rnd.uniform(.0015, .0040), rnd.uniform(.0010, .0024)), (0, 0, math.degrees(a)), 7, 4)
    @prop('whisk', 15)
    def _():
        lathe('soft_espresso', [(0, -.0560), (.0052, -.0556), (.0074, -.0535), (.0086, -.0480), (.0090, -.0380), (.0082, -.0180), (.0076, .0050), (.0080, .0250), (.0086, .0400), (.0082, .0480), (.0070, .0498)], n=28); torus('steel', .0036, .0009, (0, 0, -.0590), (90, 0, 0), 20, 6)
        for z in (.030, .034, .038): torus('gloss_dark', .0083, .0004, (0, 0, z), n=26, m=4)
        lathe('steel', [(.0070, .0492), (.0083, .0496), (.0083, .0590), (.0074, .0616), (.0050, .0640), (0, .0642)], n=28); lathe('chrome', [(.0084, .0530), (.0087, .0534), (.0087, .0546), (.0084, .0550)], n=28)
        prof = [(.0030, .0600), (.0046, .0700), (.0092, .0840), (.0152, .1000), (.0196, .1150), (.0208, .1280), (.0184, .1400), (.0124, .1486), (.0060, .1518), (0, .1526)]
        for i in range(8): a = pi * i / 8; c, s, d = math.cos(a), math.sin(a), .0007 * (i - 3.5) / 3.5; tube('steel', [(r * c, r * s, z + d) for r, z in prof] + [(-r * c, -r * s, z + d) for r, z in prof[-2::-1]], .00075, 6)
    @prop('tint_brush', 15)
    def _():
        tube('soft_espresso', [(0, 0, -.1180), (0, 0, -.1120), (0, 0, -.0800), (0, 0, -.0400), (0, 0, .0000), (0, 0, .0220), (0, 0, .0330)], [.0008, .0016, .0028, .0042, .0060, .0074, .0090], 20, .68)
        squircle('soft_espresso', [(.0090, .0046, .0300), (.0170, .0052, .0372), (.0240, .0056, .0440), (.0250, .0056, .0480), (.0250, .0056, .0500)], 4, 32); squircle('steel', [(.0252, .0058, .0490), (.0256, .0062, .0496), (.0256, .0062, .0590), (.0250, .0056, .0598)], 5, 36); 
        for x in (-.018, 0, .018): cyl('steel', .0011, .0006, (x, .0061, .0543), (-90, 0, 0), 10, .0002)
        rnd = random.Random(2)
        for j in range(4):
            for i in range(34):
                x, y = -.0235 + .047 * (i + rnd.uniform(0, .8)) / 34, (-1.5 + j) * .0024; top = .0930 + rnd.uniform(-.0014, .0012); lean = rnd.uniform(-.0009, .0009); w = [.00085, .0008, .0003]
                tube('bristle', [(x, y, .0585), (x + lean * .5, y * .85, .0800), (x + lean, y * .45, top)], w, 3)
                if j in (0, 3) or i % 2: tube('tint', [(x + lean * .6, y * .80, .0835 + rnd.uniform(-.003, .003)), (x + lean * .8, y * .68, .0880), (x + lean, y * .45, top + .0004)], [.0005, .00098, .0005], 4)
    @prop('vac_body', 30)
    def _():
        A = lambda y: ((0, y, .055), (-90, 0, 0))
        lathe('soft_espresso', [(0, 0), (.030, 0), (.0395, .003), (.0440, .010), (.0450, .022), (.0450, .092), (.0438, .104), (.0405, .110)], *A(.012), 40)
        lathe('gunmetal', [(.0405, .0), (.0445, .001), (.0452, .004), (.0452, .012), (.0445, .015), (.0400, .016)], *A(.121), 40); lathe('sil_rose', [(.0451, 0), (.0457, .0008), (.0457, .0040), (.0451, .0048)], *A(.092), 40)
        lathe('acrylic', [(.0410, 0), (.0422, .002), (.0418, .040), (.0395, .066), (.0330, .082), (.0240, .090)], *A(.136), 36); ribbed('soft_cream', [(.0150, 0, 0), (.0260, .001, 1), (.0225, .042, 1), (.0120, .046, 0)], 22, .0050, *A(.137)); lathe('gunmetal', [(.0120, .045), (.0105, .050), (0, .052)], *A(.137), 20)
        rnd = random.Random(6)
        for _ in range(26):                       # what it has picked up
            a, y, r = rnd.uniform(-2.6, -.5), rnd.uniform(.150, .195), rnd.uniform(.030, .037); P = []
            for k in range(6): P.append((r * math.cos(a), y + .004 * math.sin(k), .055 + r * math.sin(a))); a += rnd.uniform(.08, .22); r = min(.0375, max(.027, r + rnd.uniform(-.002, .002)))
            tube('hair_dark', P, [.0003, .0005, .0005, .0005, .0004, .0002], 3)
        for k in range(18): a = 2 * pi * k / 18; box('gloss_dark', (.0024, .0100, .0010), (.0300 * math.cos(a), .0135, .055 + .0300 * math.sin(a)), (0, -math.degrees(a) + 90, 0), .0004, 1)
        for k in range(14): a = pi * (k + .5) / 14; box('gloss_dark', (.0012, .0300, .0030), (.0449 * math.cos(a), .060, .055 + .0449 * math.sin(a)), (0, -math.degrees(a) + 90, 0), .0004, 1)
        rings('gunmetal', [[(x, y, .055 + z + dz) for x, z in [(a * math.copysign(abs(math.cos(2 * pi * i / 28)) ** (2 / e), math.cos(2 * pi * i / 28)), b * math.copysign(abs(math.sin(2 * pi * i / 28)) ** (2 / e), math.sin(2 * pi * i / 28))) for i in range(28)]] for y, a, b, e, dz in ((.222, .0250, .0250, 2, 0), (.230, .0252, .0252, 2, 0), (.238, .0225, .0225, 2, 0), (.262, .0215, .0200, 2.4, -.001), (.290, .0250, .0175, 3.5, -.003))])
        rings('soft_espresso', [[(a * math.copysign(abs(math.cos(2 * pi * i / 28)) ** .5, math.cos(2 * pi * i / 28)), y + sl * math.copysign(abs(math.sin(2 * pi * i / 28)) ** .5, math.sin(2 * pi * i / 28)), .052 + b * math.copysign(abs(math.sin(2 * pi * i / 28)) ** .5, math.sin(2 * pi * i / 28))) for i in range(28)] for y, a, b, sl in ((.286, .0256, .0182, 0), (.290, .0264, .0190, 0), (.315, .0290, .0170, .006), (.330, .0300, .0165, .013), (.330, .0275, .0140, .013), (.312, .0262, .0130, .010))], caps=False)
        tube('soft_espresso', [(0, .046, .036), (0, .026, .024), (0, .006, .004), (0, -.004, -.022), (0, -.004, -.050), (0, .008, -.074)], [.0200, .0175, .0158, .0152, .0158, .0190], 22, .84)
        for z in (-.050, -.042, -.034, -.026, -.018): torus('sil_rose', .0150, .0010, (0, -.0045 + (.0006 if z < -.045 else 0), z), n=28, m=5, sx=.86)
        squircle('soft_espresso', [(.0240, .0480, -.112), (.0275, .0540, -.108), (.0280, .0550, -.090), (.0270, .0530, -.076), (.0230, .0470, -.071)], 5, 40, (0, .034, 0)); squircle('gunmetal', [(.0282, .0552, -.0955), (.0286, .0556, -.0948), (.0286, .0556, -.0918), (.0282, .0552, -.0911)], 5, 40, (0, .034, 0))
        for k in range(3): box('gold_glow', (.0040, .0008, .0016), (-.007 + k * .007, .0898, -.084), bevel=0)
        squircle('gunmetal', [(.0042, .0100, 0), (.0046, .0106, .0020), (.0038, .0092, .0044)], 3, 20, (0, .0195, .0010), (-68, 0, 0))

    # --- hair and crate ----------------------------------------------------------------
    def clump(seed, r, locks, per, loose):
        def f():
            rnd = random.Random(seed)
            def path(x, y, h, L, bend, wave, ph, n=9):      # centre line and sideways direction, starting in the middle
                P, k0 = [], (n - 1) / 2; g = lambda t: h + bend * (t - .5) + wave * math.sin(t * 5.2 + ph); d = L / (n - 1)
                for k in range(n): P.append((sum(math.cos(g((j + .5) / (n - 1))) for j in range(k)) * d, sum(math.sin(g((j + .5) / (n - 1))) for j in range(k)) * d, g(k / (n - 1))))
                mx, my = P[n // 2][:2]; return [(x + a - mx, y + b - my, q) for a, b, q in P]
            thin = (.6, .95, 1, 1, 1, .95, .85, .6, .15)
            for i in range(locks):                # a snipped lock: strands that run together, pinch at the cut and fan out at the tips
                a, d = 2 * pi * i / locks + rnd.uniform(-.5, .5), r * rnd.uniform(.05, .42); L, w, bend = rnd.uniform(.080, .150), rnd.uniform(.0035, .0085), rnd.choice((-1, 1)) * rnd.uniform(.7, 2.7)
                C = path(d * math.cos(a), d * math.sin(a), rnd.uniform(0, 2 * pi), L, bend, rnd.uniform(.05, .35), rnd.uniform(0, 6)); z0 = .001 + .0016 * i
                for _ in range(per):
                    o, s, e, q = rnd.uniform(-1, 1), rnd.uniform(-.07, .07), rnd.gauss(0, .35), rnd.uniform(0, 6); th = rnd.uniform(.00035, .00062); P = []
                    for k, (x, y, g) in enumerate(C):
                        t = k / 8; m = w * o * (.35 + .9 * math.sin(pi * min(1, t * .8 + .1))) + w * e * max(0, t - .55) * 2.6 + .0006 * math.sin(k * 1.7 + q)
                        P.append((x - m * math.sin(g) + s * L * math.cos(g), y + m * math.cos(g) + s * L * math.sin(g), max(.0006, z0 + (1 - o * o) * .0035 * math.sin(pi * t) + .0012 * math.sin(k + q))))
                    tube('hair', P, [th * v for v in thin], 3)
            for _ in range(loose):
                a, d = rnd.uniform(0, 2 * pi), r * rnd.uniform(.15, .80); C = path(d * math.cos(a), d * math.sin(a), rnd.uniform(0, 6.3), rnd.uniform(.030, .085), rnd.uniform(-3.2, 3.2), rnd.uniform(.1, .5), rnd.uniform(0, 6)); tube('hair', [(x, y, .0008 + .002 * abs(math.sin(k * .7 + a))) for k, (x, y, g) in enumerate(C)], [.00038 * v for v in thin], 3)
        return f
    prop('hair_floor', 20, None)(clump(3, .11, 6, 17, 16)); prop('hair_seat', 20, None)(clump(8, .08, 4, 15, 9))

    @prop('box', 40)
    def _():
        W, D, H = .23, .17, .15; rnd = random.Random(12); bm = bmesh.new(); bmesh.ops.create_cube(bm, size=2); bm.transform(Matrix.Diagonal((W, D, H - .004, 1))); bmesh.ops.bevel(bm, geom=bm.edges[:], offset=.005, segments=2, affect='EDGES', profile=.6); bmesh.ops.subdivide_edges(bm, edges=[e for e in bm.edges if e.calc_length() > .1], cuts=5, use_grid_fill=True)
        dents = [(Vector((sx * W, sy * D, sz * H)), rnd.uniform(.012, .026), rnd.uniform(.004, .009)) for sx in (-1, 1) for sy in (-1, 1) for sz in (-1, 1)]
        for v in bm.verts:                        # knocked corners, and sides that bow out a little
            for c, rr, d in dents: k = max(0, 1 - (v.co - c).length / (rr * 1.6)); v.co -= c.normalized() * d * k
            if abs(abs(v.co.y) - D) < .003: v.co.y += math.copysign(.0025, v.co.y) * math.cos(v.co.x / W * pi / 2) * math.cos(v.co.z / H * pi / 2)
            if abs(abs(v.co.x) - W) < .003: v.co.x += math.copysign(.0020, v.co.x) * math.cos(v.co.y / D * pi / 2) * math.cos(v.co.z / H * pi / 2)
        bm.normal_update(); add(bm, 'kraft')
        for s in (-1, 1):                         # top flaps with their cut edges showing, meeting at the seam
            box('kraft', (2 * W - .006, D - .0045, .0030), (0, s * (D / 2 + .0005), H - .0010), (s * -.35, 0, 0), .0008, 1); box('flute', (2 * W - .010, .0006, .0038), (0, s * .0024, H - .0014), bevel=0)
            for e in (-1, 1): box('flute', (.0006, D - .010, .0038), (e * (W - .0025), s * (D / 2 + .0005), H - .0014), bevel=0)
        n = 26; bm = bmesh.new(); V = []          # tape over the seam and down both ends, creased where the flaps meet
        path = [(-W - .0032, .062)] + [(-W - .0030, z) for z in np.linspace(.062, H - .006, 5)[1:]] + [(x, H + .0016) for x in np.linspace(-W + .001, W - .001, n)] + [(W + .0030, z) for z in np.linspace(H - .006, .062, 5)]
        for i, (x, z) in enumerate(path): j = rnd.uniform(-.0004, .0004); V.append([bm.verts.new((x, y, z + (j if abs(x) < W else 0) - (.0011 if abs(y) < .002 and abs(x) < W else 0) + (.0003 * math.sin(i * 1.9 + y * 200) if abs(x) < W else 0))) for y in (-.0260, -.0120, -.0015, .0015, .0120, .0260)])
        for a, b in zip(V, V[1:]):
            for i in range(5): bm.faces.new((a[i], b[i], b[i + 1], a[i + 1]))
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces); up = [f for f in bm.faces if abs(f.normal.z) > .8]; (up and up[0].normal.z < 0) and bmesh.ops.reverse_faces(bm, faces=bm.faces); add(bm, 'tape')
        def sticker(mat, x, z, w, h, s): y = s * (D + .0036); bm = bmesh.new(); f = bm.faces.new([bm.verts.new(p) for p in ((x - w / 2, y, z - h / 2), (x + w / 2, y, z - h / 2), (x + w / 2, y, z + h / 2), (x - w / 2, y, z + h / 2))]); f.normal_update(); (f.normal.y * s < 0) and f.normal_flip(); add(bm, mat)
        sticker('crate_icons', .118, -.030, .150, .075, 1); sticker('crate_label', -.098, .012, .165, .110, 1)
    for n in set(PROPS) - known: PROPS[n]['dict'] = 'nz_salon_tex_p'
