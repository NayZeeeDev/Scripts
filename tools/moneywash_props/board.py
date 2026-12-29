"""The mainboard and everything that goes on it, at real proportions. One table of positions (LAYOUT) feeds the
models, the print on the board and the seats in props.py, so parts, sockets and labels always line up.
Origin of the board = middle of its tray. +Y is the side with the outside connectors."""
import math

T = .01225                                     # top of the printed board
W, D = .305, .245                              # tray; the board itself is 3 mm smaller on every side
CPU = (-.040, .030)
CAV, IHS, LID = .0512, .0410, .0350            # socket opening, lower and upper step of the lid
CPU_Z = T + .0032                              # contact field: here the processor lies
HINGE = .0365                                  # from the socket centre back to the hinge of the load plate
PLATE_Z = CPU_Z + .0038
RAM = (.040, .020)
RAM_DX = .010                                  # the two modules sit left and right of the middle, in every second slot
RAM_Z = T + .0016
CLIP_Y, CLIP_Z = .0702, T + .0062              # pivots of the memory levers
M2 = (-.045, -.045)
M2_Z = T + .0036
SLOT_X = [-.105 + k * .030 for k in range(8)]  # sockets for the cards
SLOT_Y = -.0925
VRM = ((-.048, .0868, .076, .0165), (-.1010, .030, .0225, .080))
HUB = (.106, -.030, .046)
IO = (-.0585, .127)

SEATS = dict(cpu=(*CPU, CPU_Z), ram=(*RAM, RAM_Z), m2=(*M2, M2_Z), cooler=(*CPU, CPU_Z + .0052), latch=(CPU[0], CPU[1] + HINGE, PLATE_Z), lever=(CPU[0], CPU[1] + HINGE, PLATE_Z),
             clips=[(RAM[0], RAM[1] - CLIP_Y, CLIP_Z), (RAM[0], RAM[1] + CLIP_Y, CLIP_Z)])
OPEN = dict(latch=-106, lever=-118, clips=30)  # angles used by client/bench.lua


def up(b, mat, rect, x, y, z, w, h, turn=0):
    """Print on a face that looks up. turn = quarter turns."""
    q = [(-w / 2, -h / 2), (w / 2, -h / 2), (w / 2, h / 2), (-w / 2, h / 2)]
    if turn:
        q = [(-py, px) for px, py in q]
    b.poly(mat, [(x + px, y + py, z) for px, py in q], rect=rect)


def flat(b, mat, x, y, z, w, h, d, r=.002, bev=.0006, seg=4, rect=None):
    """Plate with round corners that faces up; z = its top."""
    with b.at(x, y, z, rx=-90):
        b.rplate(mat, (0, 0, 0), w, h, d, r, bev, seg, rect=rect)


def screw_up(b, x, y, z, r=.0022, mat='nickel'):
    b.screw((x, y, z), r, 'z', 1, mat, 'cross')


# ── mainboard ──────────────────────────────────────────────────────────────
def mobo(b):
    w, d = W - .006, D - .006
    # carrier tray with folded edges, brass stand-offs, the printed board
    b.box('galv', (0, 0, .0012), (W, D, .0024), .0006)
    for s in (-1, 1):
        b.box('galv', (s * (W / 2 - .0007), 0, .0035), (.0014, D, .0046), .0004)
        b.box('galv', (0, s * (D / 2 - .0007), .0035), (W - .003, .0014, .0046), .0004)
    from props import SCREWS
    for x, y in SCREWS:
        b.cyl('brass', (x, y, .0062), .0036, .0082, 'z', 6, caps='')
    b.box('board', (0, 0, T - .0010), (w, d, .0020), skip='ud', faces=None)
    b.poly('board', [(-w / 2, -d / 2, T), (w / 2, -d / 2, T), (w / 2, d / 2, T), (-w / 2, d / 2, T)], rect='full')
    b.poly('abs', [(-w / 2, d / 2, T - .002), (w / 2, d / 2, T - .002), (w / 2, -d / 2, T - .002), (-w / 2, -d / 2, T - .002)])
    for x, y in SCREWS:
        b.ring('gold', (x, y, T + .0003), .0024, .0066, seg=22)
    _socket(b)
    _memory(b)
    _drive(b)
    _cards(b)
    _power(b)
    _outside(b)
    if b.hi:
        _small(b)


def _socket(b):
    cx, cy = CPU
    o = CAV + .0115                                           # outer size of the plastic frame
    flat(b, 'steel2', cx, cy, T + .0011, .0720, .0760, .0011, .005, .0003)         # steel plate under it
    top = T + .0062
    for s in (-1, 1):                                         # frame: four bars with rounded edges, finger gaps left and right
        b.box('abs', (cx, cy + s * (CAV / 2 + .0029), (T + top) / 2 + .0003), (o, .0058, top - T - .0006), .0008)
        for q in (-1, 1):
            b.box('abs', (cx + s * (CAV / 2 + .0029), cy + q * .0178, (T + top) / 2 + .0003), (.0058, .0158, top - T - .0006), .0008)
        b.box('abs', (cx + s * (CAV / 2 + .0029), cy, T + .0021), (.0058, .0200, .0030), .0005)
        b.box('abs', (cx + s * (CAV / 2 - .0008), cy + .0125, T + .0040), (.0016, .0026, .0030))   # keys that fit the notches of the processor
    b.box('abs', (cx, cy, T + .00195), (CAV + .001, CAV + .001, .0018), skip='d')
    up(b, 'atlas3', 'pins', cx, cy, CPU_Z - .00015, CAV - .0010, CAV - .0010)
    b.poly('gold', [(cx - .0290, cy - .0290, top + .0003), (cx - .0252, cy - .0290, top + .0003), (cx - .0290, cy - .0252, top + .0003)])
    for sx in (-1, 1):
        for sy in (-1, 1):
            screw_up(b, cx + sx * .0325, cy + sy * .0352, T + .0011, .0021)
            b.lathe('brass', (cx + sx * .044, cy + sy * .044, T), [(.0042, 0), (.0042, .0008), (.0030, .0010), (.0030, .0062), (.0024, .0068), (.0012, .0068)], seg=14)
    # hinge brackets of the load plate, rest for the lever
    for s in (-1, 1):
        b.box('steel2', (cx + s * .0190, cy + HINGE + .0022, (T + PLATE_Z) / 2), (.0100, .0010, PLATE_Z - T), .0002)
    b.box('steel2', (cx + .0392, cy - .0200, (T + PLATE_Z + .0030) / 2), (.0010, .0060, PLATE_Z + .0030 - T), .0002)


def latch(b):
    """Load plate, origin on its hinge, closed when it lies flat towards -Y. Presses on the lower step of the lid."""
    c, t, op = -HINGE, .0012, LID + .0022
    ow, y0, y1 = .0600, -.0045, -.0680
    sx, fy, by = (ow - op) / 2, c - op / 2, c + op / 2
    for s in (-1, 1):
        b.box('steel2', (s * (op / 2 + sx / 2), (y0 + y1) / 2, 0), (sx, y0 - y1, t))
        b.box('steel2', (s * (op / 2 + sx / 2 + .0008), (y0 + y1) / 2, .0009), (.0022, (y0 - y1) * .72, .0010), .0004)      # pressed ribs
        b.cyl('steel2', (s * .0190, 0, 0), .0017, .0090, 'x', 14)                                                          # hinge knuckles
        b.box('steel2', (s * .0190, -.0026, 0), (.0090, .0050, t), .0002)
    b.box('steel2', (0, (y0 + by) / 2, 0), (op, y0 - by, t))
    b.box('steel2', (0, (y1 + fy) / 2, 0), (op, fy - y1, t))
    b.box('steel2', (.0326, c, .0001), (.0056, .0110, t), .0003)                                                           # tab under the lever
    for s in (-1, 1):                                                                                                     # contact pads towards the lid
        b.box('steel2', (s * (op / 2 + .0008), c, -.0006), (.0018, .0100, .0003))
    up(b, 'atlas3', 'mark', -.0150, y1 + .0065, t / 2 + .0002, .0180, .0060)


def lever(b):
    """Bent wire that holds the plate down. Origin on the same hinge line; closed when it lies towards -Y."""
    z = .0024
    b.tube('nickel', [(.0243, 0, 0), (.0300, 0, 0), (.0345, -.0008, .0006), (.0355, -.0060, z), (.0355, -.0300, z), (.0355, -.0600, z), (.0368, -.0690, z), (.0400, -.0725, z + .0006)], .0011, 8, 3, caps=True)
    b.lathe('pteal', (.0372, -.0700, z + .0001), [(0, 0), (.0021, .0006), (.0024, .0016), (.0024, .0072), (.0018, .0084), (0, .0086)], 'x', 12)


def _memory(b):
    x0, y0 = RAM
    top = .0072
    for k in range(4):
        x = x0 + (k - 2) * RAM_DX                             # slots 2 and 4 are used: the bright ones
        use = k % 2 == 1
        m = 'pteal' if use else 'abs'
        for s in (-1, 1):                                     # two walls with the groove between them
            b.box(m, (x + s * .0024, y0, T + top / 2), (.0026, .1296, top), .0005)
        b.box('dark', (x, y0, T + .0006), (.0024, .1296, .0012), skip='d')
        if b.hi:                                              # contacts deep in the groove
            for s in (-1, 1):
                b.box('gold', (x + s * .00108, y0, T + .0034), (.0003, .1270, .0040))
        b.box(m, (x, y0 + .0068, T + .0030), (.0030, .0014, .0036))                                                         # key
        for s in (-1, 1):                                     # towers with two cheeks that carry the lever
            y = y0 + s * CLIP_Y
            b.box(m, (x, y0 + s * .0703, T + .0011), (.0076, .0070, .0022), .0003)
            for q in (-1, 1):
                b.box(m, (x + q * .0033, y - s * .0006, T + .0050), (.0010, .0072, .0086), .0003)
            if not use:
                with b.at(x, y, CLIP_Z, rz=0 if s < 0 else 180):
                    _clip(b)


def _clip(b):
    """One memory lever, pivot in the origin, outer side towards -Y. Nothing reaches further below the pivot than 4 mm,
    so it clears the board however far it opens."""
    m = 'absgrey'
    b.cyl(m, (0, 0, 0), .0019, .0052, 'x', 12)
    b.box(m, (0, -.0004, .0075), (.0050, .0030, .0150), .0007)
    b.box(m, (0, .0022, .0140), (.0032, .0040, .0032), .0006)                       # nose that snaps into the notch of the module
    b.box(m, (0, -.0024, .0148), (.0056, .0034, .0024), .0008)                      # thumb rest
    for k in range(3 if b.hi else 0):
        b.box('abs', (0, -.0024 - .0010 + k * .0010, .0162), (.0044, .0004, .0005))
    b.box(m, (0, .0014, -.0022), (.0036, .0030, .0010), .0003)                      # foot that lifts the module out


def clips(b):
    """The levers of both used slots on one side, turned together."""
    for s in (-1, 1):
        with b.at(s * RAM_DX, 0, 0):
            _clip(b)


def _drive(b):
    x, y = M2
    # connector on the left, stand-off with thread on the right, a thermal strip between
    cx = x - .0410
    b.box('abs', (cx - .0023, y, T + .0031), (.0044, .0244, .0062), .0006)                  # back, lower and upper lip: the drive slides between them
    b.box('abs', (cx + .0013, y, T + .0014), (.0038, .0244, .0028), .0003)
    b.box('abs', (cx + .0006, y, T + .0057), (.0024, .0244, .0010), .0003)
    for s in (-1, 1):
        b.box('abs', (cx + .0008, y + s * .0117, T + .0040), (.0028, .0010, .0036))
    if b.hi:
        for k in range(16):
            b.box('gold', (cx + .0018, y - .0090 + k * .0012, T + .0029), (.0026, .0006, .0005))
    b.lathe('brass', (x + .0405, y, T), [(.0040, 0), (.0040, .0010), (.0028, .0012), (.0028, .0034), (.0012, .0036)], seg=14)
    b.box('soft', (x + .002, y, T + .0014), (.0500, .0160, .0024), .0004)


def m2(b):
    """Drive with its gold contacts on the left, half round screw notch on the right."""
    L, w = .080, .022
    z = .0005
    for s in (-1, 1):                                          # board with key slot and notch
        b.box('board2', (0, s * .0068, z), (L, .0084, .0010), faces={'u': ('board2', None)})
    b.box('board2', (-.0008, 0, z), (L - .0056, .0054, .0010))
    for y0, l in ((-.0045, .0110), (.0068, .0066)):
        b.box('gold', (-.0380, y0, z), (.0034, l, .0014))
    for x0, l, m in ((-.0275, .0110, 'atlas3'), (-.0090, .0190, 'atlas3'), (.0140, .0190, 'atlas3')):
        b.box('abs', (x0, 0, .0017), (l, .0150, .0014), .0002)
    # finned cooler with a printed strip
    flat(b, 'pblack', -.0010, 0, .0046, .0620, .0214, .0022, .0014, .0004)
    for k in range(6 if b.mid else 0):
        for s in (-1, 1):
            b.box('pblack', (-.0010, s * (.0056 + k * .0009), .0053), (.0580, .0005, .0014), .0001)
    up(b, 'atlas3', 'm2_lbl', -.0035, 0, .0053, .0500, .0079)
    b.box('pblack', (-.0010, 0, .0048), (.0580, .0094, .0006), skip='d')
    for x0 in (-.0290, .0270):
        b.box('stain', (x0, 0, .0030), (.0030, .0226, .0040), .0004)
    b.box('pteal', (.0245, 0, .0052), (.0016, .0208, .0010), .0002)


def _cards(b):
    for x in SLOT_X:
        for s in (-1, 1):
            b.box('pblack', (x + s * .0024, SLOT_Y, T + .0052), (.0026, .0420, .0104), .0006)
            b.box('stain', (x + s * .0039, SLOT_Y, T + .0060), (.0005, .0380, .0080), .0001)                    # steel jacket
        b.box('dark', (x, SLOT_Y, T + .0008), (.0024, .0420, .0016), skip='d')
        if b.hi:
            for s in (-1, 1):
                b.box('gold', (x + s * .00092, SLOT_Y, T + .0060), (.0003, .0380, .0060))
        b.box('pblack', (x, SLOT_Y + .0060, T + .0045), (.0030, .0018, .0070))
        b.box('pteal', (x, SLOT_Y + .0236, T + .0062), (.0070, .0050, .0124), .0010)                                 # latch at the end
        b.box('pblack', (x, SLOT_Y - .0218, T + .0042), (.0074, .0018, .0084), .0005)


def _pins(b, x, y, n, m, pitch, h, body, wall=.0012, turn=False):
    """Boxed header: wall around n x m gold pins."""
    w, l = (m * pitch + wall * 2, n * pitch + wall * 2)
    if turn:
        w, l = l, w
        n, m = m, n
    for s in (-1, 1):
        b.box(body, (x + s * (w / 2 - wall / 2), y, T + h / 2), (wall, l, h), .0003)
        b.box(body, (x, y + s * (l / 2 - wall / 2), T + h / 2), (w - wall * 2, wall, h), .0003)
    b.box(body, (x, y, T + .0010), (w - wall, l - wall, .0020), skip='d')
    if b.hi:
        for i in range(n):
            for j in range(m):
                b.box('gold', (x + (j - (m - 1) / 2) * pitch, y + (i - (n - 1) / 2) * pitch, T + h * .42), (.0009, .0009, h * .62), skip='d')
    return w, l


def _power(b):
    # finned coolers over the voltage converters, joined by a heat pipe
    for q, (x, y, w, l) in enumerate(VRM):
        h = .0215
        b.box('soft', (x, y, T + .0010), (w - .004, l - .004, .0020))
        b.box('pblack', (x, y, T + .0052), (w, l, .0066), .0010)
        long_x = w > l
        n = int((w if long_x else l) / .0052)
        if b.mid:
            for k in range(n):
                o = (k + .5) / n - .5
                hh = h - .0085 - (.0040 if abs(o) > .36 else 0)
                c = (x + o * w, y, T + .0080 + hh / 2) if long_x else (x, y + o * l, T + .0080 + hh / 2)
                b.box('pblack', c, (.0024, l - .0010, hh) if long_x else (w - .0010, .0024, hh), .0006)
        else:
            b.box('pblack', (x, y, T + .0130), (w * .96, l * .92, .0110))
        if long_x:
            b.box('pblack', (x + .012, y, T + h - .0012), (.0360, l * .62, .0030), .0008)
            up(b, 'atlas3', 'sink_lbl', x + .012, y, T + h + .0006, .0330, .0080)
            b.box('pteal', (x - .0125, y, T + h - .0014), (.0030, l * .62, .0030), .0006)
        else:
            b.box('pteal', (x, y - .020, T + h - .0014), (w * .62, .0030, .0030), .0006)
    (x1, y1, w1, l1), (x2, y2, w2, l2) = VRM
    b.tube('copper', [(x1 - w1 / 2 + .010, y1 - .001, T + .0105), (x1 - w1 / 2 - .004, y1 - .001, T + .0105), (x2 + .003, y1 - .005, T + .0105), (x2, y2 + l2 / 2 + .004, T + .0105), (x2, y2 + l2 / 2 - .012, T + .0105)], .0026, 10, 4)
    # chokes and capacitors in rows behind the left cooler
    for k in range(7):
        y = -.004 + k * .0108
        b.box('absgrey', (-.1178, y, T + .0036), (.0072, .0088, .0072), .0008)
        up(b, 'atlas3', 'choke', -.1178, y, T + .0074, .0058, .0058) if b.mid else None
        _can(b, -.1277, y, .0033, .0088)
    # 24 pin and two 8 pin supplies with their catches
    for x, y, n, m, h in ((.1385, .036, 12, 2, .0128), (-.1385, .066, 4, 2, .0128), (-.1385, .040, 4, 2, .0128)):
        s = 1 if x > 0 else -1
        _pins(b, x, y, n, m, .0042, h, 'abs')
        b.box('abs', (x + s * .0058, y, T + .0080), (.0018, .0050, .0080), .0004)
    # hub under a flat cooler with a printed plate
    x, y, s = HUB
    flat(b, 'pblack', x, y, T + .0100, s, s, .0092, .0050, .0010)
    if b.mid:
        for k in range(5):
            with b.at(x - .0120 + k * .0060, y + .0135, T + .0100):
                b.box('pblack', (0, 0, .0006), (.0032, .0120, .0016), .0005)
    flat(b, 'stain', x, y - .0060, T + .0108, s - .0080, .0210, .0010, .0024, .0002)
    up(b, 'atlas3', 'hub_lbl', x, y - .0060, T + .0111, s - .0100, .0190)
    for sx in (-1, 1):
        screw_up(b, x + sx * .0195, y + .0195, T + .0100, .0017)


def _can(b, x, y, r, h):
    if not b.mid:
        return b.box('stain', (x, y, T + h / 2), (r * 1.7, r * 1.7, h))
    b.box('abs', (x, y, T + .0006), (r * 2.2, r * 2.2, .0012), .0002)
    b.lathe('stain', (x, y, T + .0010), [(r, 0), (r, h * .10), (r * .93, h * .14), (r, h * .19), (r, h - .0014), (r * .86, h - .0010), (0, h - .0010)], seg=14)
    b.poly('dark', [(x - r * .80, y - r * .30, T + h + .0003), (x - r * .30, y - r * .80, T + h + .0003), (x + r * .30, y - r * .80, T + h + .0003), (x + r * .80, y - r * .30, T + h + .0003)])


def _outside(b):
    cx, w = IO
    y1 = D / 2 - .0005
    y0 = .0965
    b.box('stain', (cx, (y0 + y1) / 2 + .004, T + .0170), (w - .004, y1 - y0 - .008, .0340), .0004, faces={'b': ('atlas3', 'io_face')})
    # painted shroud with a sloped front edge
    h = .0372
    prof = [(y0, T), (y0, T + .0230), (y0 + .0100, T + h), (y1 - .0016, T + h), (y1 - .0016, T + h - .0016)]
    for (ya, za), (yb, zb) in zip(prof, prof[1:]):
        b.poly('pblack', [(cx - w / 2, ya, za), (cx + w / 2, ya, za), (cx + w / 2, yb, zb), (cx - w / 2, yb, zb)][::1 if za <= zb else -1])
    for s in (-1, 1):
        x = cx + s * w / 2
        q = [(x, y0, T), (x, y1 - .0016, T), (x, y1 - .0016, T + h), (x, y0 + .0100, T + h), (x, y0, T + .0230)]
        b._edge('pblack', q, (s, 0, 0))
    n = (0, -.82, .57)
    b.poly('atlas3', [(cx - .046, y0 + .0008, T + .0240), (cx + .030, y0 + .0008, T + .0240), (cx + .030, y0 + .0092, T + .0360), (cx - .046, y0 + .0092, T + .0360)], rect='shroud')
    g = b.geo['atlas3']
    for k in range(-4, 0):
        g.p[k] = g.p[k] + .0006 * _v(n)
    for k in range(6 if b.mid else 0):
        b.box('dark', (cx - .046 + k * .0184, (y0 + y1) / 2 + .0040, T + h + .0001), (.0130, .0022, .0012), skip='d')


def _v(n):
    import numpy as np
    return np.asarray(n, float)


def _small(b):
    """The many little parts that make a board look like a board."""
    # battery in its holder
    x, y = .0800, .0040
    b.lathe('abs', (x, y, T), [(.0118, 0), (.0118, .0026), (.0106, .0030)], seg=26)
    b.lathe('stain', (x, y, T + .0010), [(.0100, 0), (.0100, .0026), (.0094, .0031), (0, .0031)], seg=26)
    up(b, 'atlas3', 'battery', x, y, T + .0044, .0150, .0150)
    b.box('stain', (x + .0100, y, T + .0032), (.0060, .0050, .0008), .0002)
    # start and reset buttons with a little number display
    for k, m in enumerate(('pred', 'pteal')):
        bx = .0760 + k * .0130
        b.box('abs', (bx, .0300, T + .0020), (.0092, .0092, .0040), .0006)
        b.lathe(m, (bx, .0300, T + .0040), [(.0031, 0), (.0031, .0014), (.0026, .0019), (0, .0019)], seg=16)
    b.box('abs', (.1080, .0300, T + .0032), (.0170, .0110, .0064), .0005)
    up(b, 'em_code', 'code', .1080, .0300, T + .0067, .0140, .0084)
    # chips with printed names
    for x, y, w, l, r in ((.0830, .0560, .0170, .0170, 'chip_a'), (.1090, .0560, .0140, .0140, 'chip_b'), (.0830, .0800, .0120, .0120, 'chip_c'), (-.1080, -.0300, .0100, .0100, 'chip_b'), (.0720, .0800, .0050, .0076, 'chip_c')):
        b.box('abs', (x, y, T + .0008), (w, l, .0014), .0002)
        up(b, 'atlas3', r, x, y, T + .0017, w * .92, l * .92)
        for k in range(int(l / .0014)):
            for s in (-1, 1):
                b.box('stain', (x + s * (w / 2 + .0005), y - l / 2 + .0011 + k * .0014, T + .0004), (.0012, .0006, .0007), skip='d')
    # fan and front panel headers, sata sockets
    for x, y in ((.0560, .1100), (.0720, .1100), (.0880, .1100), (-.1390, .0050), (.1390, -.0040)):
        _pins(b, x, y, 1, 4, .0025, .0060, 'absgrey' if x > .06 else 'abs', .0008)
    _pins(b, .1160, .1040, 5, 2, .0025, .0072, 'abs')
    _pins(b, .1160, .0830, 5, 2, .0025, .0072, 'pteal')
    for k in range(2):
        y = -.0230 - k * .0190
        b.box('abs', (.1420, y, T + .0052), (.0170, .0165, .0100), .0006)
        for q in (-1, 1):
            b.box('dark', (.1508, y, T + .0052 + q * .0024), (.0006, .0125, .0026))
    # cans, coils, resistors: placed by a fixed list of areas, never over a seat
    for x, y in [(.0650, .0540 + k * .0100) for k in range(5)] + [(-.0880 + k * .0100, -.0215) for k in range(4)] + [(-.1335 + k * .0092, -.0560) for k in range(4)]:
        _can(b, x, y, .0030, .0076)
    import random
    r = random.Random(7)
    zones = [(-.0060, .0120, -.0050, .0700, 26), (.0640, .1250, .0150, .0220, 14), (.0620, .1260, .0380, .0460, 16), (-.1450, -.0900, -.0600, -.0100, 26), (-.0900, .0050, -.0670, -.0580, 24), (.0700, .1260, .0660, .0720, 12), (.0700, .0840, -.0600, -.0120, 14), (-.0750, -.0050, -.0285, -.0240, 14), (.0600, .1280, .0900, .1000, 12)]
    for x0, x1, y0, y1, n in zones:
        for _ in range(n):
            x, y = r.uniform(x0, x1), r.uniform(y0, y1)
            l, w = r.choice(((.0016, .0008), (.0020, .0012), (.0030, .0016)))
            if r.random() < .5:
                l, w = w, l
            hz = r.choice((.0006, .0009, .0012))
            m = r.choice(('abs', 'abs', 'copper', 'absgrey'))
            b.box('nickel', (x, y, T + hz * .35), (l, w * .55, hz * .7) if l > w else (l * .55, w, hz * .7), skip='d')
            b.box(m, (x, y, T + hz / 2), (l * .56, w * 1.04, hz) if l > w else (l * 1.04, w * .56, hz), skip='d')


# ── processor ──────────────────────────────────────────────────────────────
def cpu(b):
    """Fills its socket: 50.6 mm in an opening of 51.2 mm. Notches left and right fit the keys of the socket."""
    w, t = .0506, .0016
    n, y = .0036, .0125                                        # notch height and place
    g = ('atlas3', 'green')
    rim = dict(l=g, r=g, f=g, b=g, u=g)
    b.box('atlas3', (0, 0, t / 2), (w - .0040, w, t), skip='ud', faces=rim)
    for s in (-1, 1):
        x = s * (w / 2 - .0010)
        lo, hi = y - n / 2, y + n / 2
        b.box('atlas3', (x, (-w / 2 + lo) / 2, t / 2), (.0020, lo + w / 2, t), faces=dict(rim, d=g))
        b.box('atlas3', (x, (w / 2 + hi) / 2, t / 2), (.0020, w / 2 - hi, t), faces=dict(rim, d=g))
    up(b, 'atlas3', 'cpu_top2', 0, 0, t, w - .0040, w)
    b.poly('atlas3', [(-(w - .004) / 2, w / 2, 0), ((w - .004) / 2, w / 2, 0), ((w - .004) / 2, -w / 2, 0), (-(w - .004) / 2, -w / 2, 0)], rect='cpu_pads2')
    # lid in two steps with round corners and side ears
    flat(b, 'stain', 0, 0, t + .0014, IHS, IHS, .0014, .0030, .0003)
    for s in (-1, 1):
        flat(b, 'stain', s * (IHS / 2 - .0005), -.0040, t + .00135, .0050, .0130, .0013, .0010, .0003)
    flat(b, 'stain', 0, 0, .0050, LID, LID, .0020, .0024, .0005, 5)
    up(b, 'atlas3', 'lid', 0, 0, .00518, LID - .0030, LID - .0030)
    if b.hi:
        for s in (-1, 1):                                      # little parts on the green rim
            for k in range(9):
                b.box('copper' if k % 3 else 'absgrey', (-.0160 + k * .0040, s * .0231, t + .0003), (.0018, .0010, .0007), skip='d')
        b.poly('gold', [(-.0225, -.0245, t + .0002), (-.0195, -.0245, t + .0002), (-.0225, -.0215, t + .0002)])


# ── memory ─────────────────────────────────────────────────────────────────
def stick(b):
    """One module, origin in the middle of its lower edge."""
    L = .1330
    for y, l in ((-.0301, .0718), (.0369, .0582)):           # contact edge with the key notch
        b.box('board2', (0, y, .0024), (.0014, l, .0048))
        for s in (-1, 1):
            q = [(s * .0009, y - s * (l / 2 - .001), .0003), (s * .0009, y + s * (l / 2 - .001), .0003), (s * .0009, y + s * (l / 2 - .001), .0042), (s * .0009, y - s * (l / 2 - .001), .0042)]
            b.poly('atlas3', q, rect='fingers3')
    b.box('board2', (0, 0, .0098), (.0014, L, .0100))
    b.box('board2', (0, 0, .0187), (.0014, L - .0074, .0080))                  # notches for the levers
    b.box('board2', (0, 0, .0258), (.0014, L, .0064))
    # heat spreader: two shells with a stepped top and slanted cuts
    prof = [(.0036, .0078), (.0039, .0086), (.0039, .0290), (.0028, .0345), (.0028, .0380), (-.0028, .0380), (-.0028, .0345), (-.0039, .0290), (-.0039, .0086), (-.0036, .0078)]
    y0, y1 = -.0610, .0610
    for (xa, za), (xb, zb) in zip(prof, prof[1:] + prof[:1]):
        b._edge('pblack', [(xa, y0, za), (xa, y1, za), (xb, y1, zb), (xb, y0, zb)], (xa + xb, 0, (za + zb) / 2 - .022))
    for y, q in ((y0, prof), (y1, prof[::-1])):
        c = (0, .022)
        for (xa, za), (xb, zb) in zip(q, q[1:] + q[:1]):
            b.poly('pblack', [(c[0], y, c[1]), (xb, y, zb), (xa, y, za)])
    for s in (-1, 1):
        if b.mid:
            for k in range(6):                                                # raised slanted ribs
                y = -s * (.0200 + k * .0072)                           # on the half without the label
                with b.at(s * .0040, y, .0188, rx=-24 * s):
                    b.box('pblack', (0, 0, 0), (.0010, .0030, .0170), .0003)
        f = [(s * .0044, -s * .010, .0120), (s * .0044, s * .050, .0120), (s * .0044, s * .050, .0265), (s * .0044, -s * .010, .0265)]
        b.box('pblack', (s * .0038, s * .020, .0192), (.0008, .0620, .0160), .0003)
        b.poly('atlas3', f, rect='ram_lbl')
        b.box('pteal', (s * .0036, 0, .0312), (.0012, .1160, .0012), .0003)
    for k in range(12 if b.mid else 0):
        b.box('pblack', (0, -.0550 + k * .0100, .0386), (.0052, .0064, .0016), .0005)
    b.box('em_teal', (0, 0, .0383), (.0016, .1180, .0009), skip='d')


def ram(b):
    for s in (-1, 1):
        with b.at(s * RAM_DX, 0, 0):
            stick(b)


# ── processor cooler ───────────────────────────────────────────────────────
def _roundframe(b, mat, z0, z1, w, rc, r, n=48):
    """Square fan frame with round corners and a round opening, standing on z0."""
    n = max(16, b.seg(n) // 4 * 4)

    def rim(a):
        ca, sa = math.cos(a), math.sin(a)
        h = w / 2
        k = min(h / abs(ca) if abs(ca) > 1e-9 else 9, h / abs(sa) if abs(sa) > 1e-9 else 9)
        x, y = ca * k, sa * k
        i = h - rc
        if abs(x) > i and abs(y) > i:                         # on the corner arc
            cx, cy = math.copysign(i, x), math.copysign(i, y)
            p = ca * cx + sa * cy
            q = p + math.sqrt(max(0, p * p - (cx * cx + cy * cy - rc * rc)))
            x, y = ca * q, sa * q
        return x, y
    for k in range(n):
        a0, a1 = 2 * math.pi * k / n, 2 * math.pi * (k + 1) / n
        (x0, y0), (x1, y1) = rim(a0), rim(a1)
        i0, i1 = (math.cos(a0) * r, math.sin(a0) * r), (math.cos(a1) * r, math.sin(a1) * r)
        b.poly(mat, [(*i0, z1), (x0, y0, z1), (x1, y1, z1), (*i1, z1)])
        b.poly(mat, [(*i1, z0), (x1, y1, z0), (x0, y0, z0), (*i0, z0)])
        b._edge(mat, [(x0, y0, z0), (x1, y1, z0), (x1, y1, z1), (x0, y0, z1)], (x0 + x1, y0 + y1, 0))


def cooler(on=False):
    def f(b):
        """Downdraft cooler, origin on the lid of the processor: copper base, heat pipes, fins, fan."""
        w = .0840
        flat(b, 'copper', 0, 0, .0052, LID - .0010, LID - .0010, .0052, .0020, .0003)
        flat(b, 'stain', 0, 0, .0076, .0480, .0480, .0032, .0030, .0005)
        # spring screws on four arms
        for sx in (-1, 1):
            for sy in (-1, 1):
                x, y = sx * .044, sy * .044
                a = math.degrees(math.atan2(sy, sx))
                with b.at(sx * .0320, sy * .0320, .0061, rz=a):
                    b.box('stain', (.0040, 0, 0), (.0290, .0090, .0014), .0004)
                b.lathe('stain', (x, y, -.0010), [(.0026, 0), (.0026, .0062), (.0044, .0066), (.0044, .0082), (.0034, .0086)], seg=14)
                for k in range(3 if b.hi else 0):
                    b.torus('nickel', (x, y, .0016 + k * .0016), .0036, .0005, 'z', 12, 5)
        # four pipes bend up on both sides into the fins
        for k in range(4):
            y = (-.0165, -.0045, .0045, .0165)[k]              # between two fins
            b.tube('copper', [(-.0310, y, .0300), (-.0310, y, .0180), (-.0290, y, .0115), (-.0220, y, .0094), (.0220, y, .0094), (.0290, y, .0115), (.0310, y, .0180), (.0310, y, .0300)], .0030, 10, 3)
        z0, z1 = .0140, .0370
        if b.lod == 0:
            for k in range(27):
                b.box('stain', (0, -.0390 + k * .0030, (z0 + z1) / 2), (.0800, .0005, z1 - z0))
        else:
            b.box('fins', (0, 0, (z0 + z1) / 2), (.0800, .0790, z1 - z0))
        for s in (-1, 1):                                       # side clips hold the fan
            b.tube('nickel', [(s * .0432, -.030, .0520), (s * .0432, -.030, .0300), (s * .0432, .030, .0300), (s * .0432, .030, .0520)], .0009, 6, 3)
        f0, f1, r = .0376, .0520, .0385
        _roundframe(b, 'abs', f0, f1, w, .0145, r)
        b.rotor((0, 0, f1), r, 'z', 1, on, .0130, 9)
        for k in range(4 if b.mid else 0):
            a = math.pi / 2 * k + math.pi / 4
            b.torus('soft', (math.cos(a) * .0478, math.sin(a) * .0478, f1 - .0002), .0030, .0009, 'z', 14, 6)
        b.torus('em_teal' if on else 'glass_off', (0, 0, f1 + .0002), r + .0010, .0008, 'z', 44, 6)
        b.tube('atlas3', [(.0200, .0415, .0450), (.0205, .0455, .0380), (.0230, .0470, .0220), (.0280, .0480, .0100), (.0320, .0490, -.0060)], .0012, 6, 3, rect='wire')
    return f
