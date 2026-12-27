"""Every nayzeee-cryptominig prop. Origin = bottom centre unless noted, working side faces -Y.

The mount offsets further down are the single source for the rack bones, the
component seats used by the scripts (shared/props.lua) and the parts themselves."""
import math

# ── shared dimensions ──────────────────────────────────────────────────────
RACK_W, RACK_D, POST = 1.30, 0.56, 0.04
FOOT, BAY, TIER = 0.035, 0.36, 0.28          # feet height, base bay top, one graphics tier
RACK_TIERS = {10: 1, 20: 2, 30: 3}
SLOTS = 10
SLOT_DX = 0.115
PIN = 0.018


def rack_height(gpus):
    return BAY + RACK_TIERS[gpus] * TIER


MB = (-0.36, -0.02, 0.105)                   # motherboard tray seat inside the rack
MOBO_W, MOBO_D = 0.305, 0.245
SCREWS = [(-0.136, -0.106), (0.136, -0.106), (0.136, 0.106), (-0.136, 0.106)]
SCREW_Z = 0.0145
CPU_AT, RAM_AT, M2_AT = (-0.035, 0.035, 0.0162), (0.062, 0.035, 0.0165), (-0.03, -0.055, 0.0165)
PSU = [(0.10, -0.03, 0.083), (0.33, -0.03, 0.083)]
PSU_SCREWS = [(-0.066, -0.0955, 0.035), (0.066, -0.0955, 0.035)]
COOLER_ARM = 0.044                           # cooler screw posts around the socket centre
COOLER_AT = (-0.035, 0.035, 0.0214)          # on top of the processor
LATCH_AT = (-0.035, 0.071, 0.0188)           # hinge line of the socket load plate
CLIPS_AT = [(0.062, -0.0375, 0.0135), (0.062, 0.1075, 0.0135)]   # pivots of the memory levers, front and back   # flange holes, relative to a PSU
COOL = (0.0, 0.205, BAY + 0.035)
COOL_SCREWS = [(-0.555, -0.031, 0.105), (0.555, -0.031, 0.105)]
RAIL_Z = 0.03                                # riser top above the tier rails


def gpu_slot(i):
    """i = 1..30 -> rack space seat. Slots fill a tier left to right, bottom tier first."""
    t, k = divmod(i - 1, SLOTS)
    return (-SLOT_DX * (SLOTS - 1) / 2 + k * SLOT_DX, -0.045, BAY + t * TIER + RAIL_Z)


def add(a, b):
    return tuple(round(x + y, 5) for x, y in zip(a, b))


def rack_bones(gpus):
    b = {'mb_slot': MB, 'psu_slot_1': PSU[0], 'psu_slot_2': PSU[1], 'cool_slot': COOL}
    for i in range(1, gpus + 1):
        b['gpu_slot_%02d' % i] = gpu_slot(i)
    for i, (x, y) in enumerate(SCREWS, 1):
        b['screw_%02d' % i] = add(MB, (x, y, SCREW_Z))
    b['cpu_slot'], b['ram_slot'], b['m2_slot'] = add(MB, CPU_AT), add(MB, RAM_AT), add(MB, M2_AT)
    b['cooler_slot'], b['latch_slot'] = add(MB, COOLER_AT), add(MB, LATCH_AT)
    b['clip_slot_1'], b['clip_slot_2'] = add(MB, CLIPS_AT[0]), add(MB, CLIPS_AT[1])
    b['stack_top'] = (0.0, 0.0, rack_height(gpus))
    return b


# ── rack ───────────────────────────────────────────────────────────────────
def rack(gpus):
    def f(b):
        H, hx, hy = rack_height(gpus), RACK_W / 2 - POST / 2, RACK_D / 2 - POST / 2
        tiers = RACK_TIERS[gpus]
        A = 'black_alu'
        for sx in (-1, 1):
            for sy in (-1, 1):
                x, y = sx * hx, sy * hy
                b.tslot(A, (x, y, FOOT), (x, y, H), POST)
                b.cyl('rubber', (x, y, .011), .021, .022, seg=14, r2=.018)
                b.cyl('nickel', (x, y, .028), .008, .014, seg=8, caps='')
                b.cyl('nickel', (x, y, H + PIN / 2), .008, PIN, seg=10, r2=.0055)
        ix, iy = hx - POST / 2, hy - POST / 2
        levels = [FOOT + POST / 2 + .005] + [BAY - POST / 2 + t * TIER for t in range(tiers)] + [H - POST / 2]
        for n, z in enumerate(levels):
            for sy in (-1, 1):
                b.tslot(A, (-ix, sy * hy, z), (ix, sy * hy, z), POST)
            for sx in (-1, 1):
                b.tslot(A, (sx * hx, -iy, z), (sx * hx, iy, z), POST)
        # triangular perforated gussets in every side corner + base bay side panels
        for sx in (-1, 1):
            x = sx * (hx + POST / 2 + .0015)
            if b.mid:
                for z0, z1 in zip(levels[:-1], levels[1:]):
                    for sy in (-1, 1):
                        for zz, up in ((z0 + POST / 2, 1), (z1 - POST / 2, -1)):
                            g = .085
                            t = [(x, sy * iy, zz), (x, sy * (iy - g), zz), (x, sy * iy, zz + up * g)]
                            for sg in (1, -1):
                                q = [(p[0] + sg * .0012, p[1], p[2]) for p in t]
                                b._edge('hex', q, (sg, 0, 0))
            z0, z1 = levels[0] + POST / 2, levels[1] - POST / 2
            b.box('hex', (sx * hx, 0, (z0 + z1) / 2), (.003, iy * 2, z1 - z0), skip='fbud')
        # base bay: motherboard tray carrier with stand-offs, power supply shelf
        b.box('dark_alu', (MB[0], MB[1], MB[2] - .010), (.33, .27, .003))
        b.box('dark_alu', ((PSU[0][0] + PSU[1][0]) / 2, PSU[0][1], PSU[0][2] - .002), (.44, .30, .004))
        for y in (-.115, .115):
            b.box(A, (0, y - .02, levels[0] + .0275), (ix * 2, .022, .015))
            for sx in (-1, 1):
                b.box(A, (sx * (ix - .006), y - .02, levels[0] + .02), (.012, .022, .03))
        if b.hi:
            for x, y in SCREWS:
                b.cyl('gold', (MB[0] + x, MB[1] + y, MB[2] - .0045), .0045, .008, seg=6)
        # graphics tiers: two cross rails with a powered riser per slot
        for t in range(tiers):
            z = BAY + t * TIER
            for y in (-.145, .065):
                b.box(A, (0, y, z + .001), (ix * 2, .022, .018), .002)
            b.box('plastic', (0, -.045, z + .001), (ix * 2, .05, .004))
            for k in range(SLOTS):
                sx, sy, sz = gpu_slot(t * SLOTS + k + 1)
                b.box('plastic', (sx, sy, z + .013), (.017, .098, .02), .002, faces={'u': ('atlas', 'riser')} if b.mid else None)
                if b.hi:
                    b.box('pcb', (sx + .012, sy, z + .0045), (.012, .12, .003))
        # status strips: dark glass here, the lit version is the overlay prop
        for sx in (-1, 1):
            b.box('glass_off', (sx * hx, -(hy + POST / 2 + .0012), LED_Z), (.011, .0044, LED_H), .001)
        if b.hi:
            b.box('nickel', (-hx, -(hy + POST / 2 + .001), H - .055), (.026, .002, .02), faces={'f': ('atlas', 'plate')})
            for sx in (-1, 1):
                for sy in (-1, 1):
                    for z in levels:
                        b.bolt((sx * (hx + POST / 2), sy * hy, z), .006, 'x', sx)
    return f


LED_Z, LED_H = 0.30, 0.44


def rack_led(mat):
    def f(b):
        hx, hy = RACK_W / 2 - POST / 2, RACK_D / 2
        for sx in (-1, 1):
            b.box(mat, (sx * hx, -(hy + .0024), LED_Z), (.0125, .005, LED_H + .002))
    return f


# ── motherboard ────────────────────────────────────────────────────────────
def mobo(b):
    w, d = MOBO_W, MOBO_D
    b.box('steel', (0, 0, .002), (w, d, .004), .001)
    b.box('pcb', (0, 0, .010), (w - .006, d - .006, .0045), skip='u')
    x, y, z = (w - .006) / 2, (d - .006) / 2, .01225
    b.poly('pcb', [(-x, -y, z), (x, -y, z), (x, y, z), (-x, y, z)], rect='full')
    T = z
    for sx, sy in SCREWS:
        b.ring('nickel', (sx, sy, T + .0010), .0028, .0075, seg=14)
        b.disc('black_alu', (sx, sy, T + .0008), .003, seg=8)
    # CPU socket and bracket
    cx, cy = CPU_AT[0], CPU_AT[1]
    b.box('plastic', (cx, cy, T + .002), (.062, .062, .004), faces={'u': ('atlas', 'socket')})
    for k, (dx, dy, sx, sy) in enumerate(((0, -.036, .080, .010), (0, .036, .080, .010), (-.036, 0, .010, .062), (.036, 0, .010, .062))):
        b.box('nickel', (cx + dx, cy + dy, T + .0032), (sx, sy, .0064), .0012)
    if b.hi:
        for sx in (-1, 1):
            for sy in (-1, 1):
                b.bolt((cx + sx * .036, cy + sy * .036, T + .0064), .003)
                b.cyl('gold', (cx + sx * COOLER_ARM, cy + sy * COOLER_ARM, T + .003), .003, .006, seg=8)
    # VRM heatsinks with fins
    for x0, y0, sx, sy in ((cx, cy + .062, .092, .022), (cx - .064, cy + .005, .022, .092)):
        b.box('dark_alu', (x0, y0, T + .005), (sx, sy, .010), .001)
        n = 9
        if b.mid:
            for k in range(n):
                o = -.5 + (k + .5) / n
                if sx > sy:
                    b.box('dark_alu', (x0 + o * sx * .96, y0, T + .015), (.0045, sy * .92, .012), .0006)
                else:
                    b.box('dark_alu', (x0, y0 + o * sy * .96, T + .015), (sx * .92, .0045, .012), .0006)
        else:
            b.box('fins', (x0, y0, T + .015), (sx * .95, sy * .95, .012))
    # dual DIMM slots
    for k in range(2):
        x0 = RAM_AT[0] + (-.0065 + k * .013)
        b.box('plastic', (x0, RAM_AT[1], T + .0022), (.007, .142, .0044), .0006)
    # M.2 slot and stand-off
    b.box('plastic', (M2_AT[0] - .044, M2_AT[1], T + .0022), (.008, .024, .0044), .0006)
    b.cyl('gold', (M2_AT[0] + .0395, M2_AT[1], T + .002), .0028, .004, seg=8)
    # riser headers along the front edge
    for k in range(6):
        b.box('plastic', (-.115 + k * .039, -.097, T + .004), (.030, .013, .008), .001, faces={'u': ('atlas', 'riser')} if b.mid else None)
    # chipset sink, power header, rear I/O
    b.box('dark_alu', (.052, -.058, T + .005), (.044, .044, .010), .0015, faces={'u': ('atlas', 'chip')})
    b.box('plastic', (.128, .03, T + .006), (.012, .056, .012), .001)
    b.poly('atlas', [(.122, .058, T + .0123), (.122, .002, T + .0123), (.134, .002, T + .0123), (.134, .058, T + .0123)], rect='pin24')
    b.box('nickel', (-.055, d / 2 - .014, T + .018), (.165, .026, .036), .001, faces={'b': ('atlas', 'io')})
    b.box('dark_alu', (-.055, d / 2 - .03, T + .012), (.165, .010, .024), .002)
    if b.hi:
        for k in range(7):
            b.cyl('plastic', (.09 + (k % 2) * .012, .092 - (k // 2) * .012 + .012, T + .0045), .004, .009, seg=10, capmat='nickel')
        b.cyl('nickel', (.09, -.03, T + .0015), .0095, .003, seg=16)


def mobo_bones():
    b = {'cpu_slot': CPU_AT, 'ram_slot': RAM_AT, 'm2_slot': M2_AT}
    for i, (x, y) in enumerate(SCREWS, 1):
        b['screw_%02d' % i] = (x, y, SCREW_Z)
    return b


def latch(b):
    """Socket load plate, origin on its hinge (back edge), closed when lying flat towards -Y."""
    c = -.036                                                  # socket centre from the hinge
    b.cyl('nickel', (0, 0, 0), .0016, .060, 'x', 8)
    for sx in (-1, 1):
        b.box('nickel', (sx * .0275, c, .0006), (.011, .070, .0014), .0004)
    b.box('nickel', (0, c + .0290, .0006), (.044, .012, .0014), .0004)
    b.box('nickel', (0, c - .0290, .0006), (.044, .012, .0014), .0004)
    b.box('nickel', (0, c - .0375, .0004), (.014, .007, .0014), .0004)
    b.cyl('nickel', (.0375, c + .002, .0014), .0012, .074, 'y', 8)
    b.box('nickel', (.0405, c - .036, .0014), (.008, .004, .0016), .0004)


def clips(b):
    """The two memory levers of one side, origin on the pivot, outer side -Y. Closed when upright."""
    for k in (-1, 1):
        x = k * .0065
        b.box('nickel', (x, 0, .0045), (.0056, .0042, .012), .0008)
        b.box('nickel', (x, -.0022, .0108), (.0056, .0066, .0022), .0006)
        b.box('teal', (x, -.0050, .0116), (.0056, .0016, .0030), .0004)


def cooler(on=False):
    def f(b):
        """Low profile downdraft cooler, origin on the processor lid."""
        W = .078
        b.box('copper', (0, 0, .0020), (.040, .040, .0040), .0006)
        b.box('fins', (0, 0, .0170), (W - .004, W - .004, .0240), skip='ud')
        b.box('dark_alu', (0, 0, .0052), (W, W, .0020), .0005)
        b.box('dark_alu', (0, 0, .0292), (W, W, .0020), .0005)
        for s in (-1, 1):
            for k in range(3):
                _tube(b, 'copper', (s * .040, -.020 + k * .020, .006), (s * .040, -.020 + k * .020, .026), .0028, 10)
        # fan frame with a round opening
        z, h, r = .0305, .0140, W / 2 * .92
        for s in (-1, 1):
            b.box('black_alu', (s * W / 2, 0, z + h / 2), (.002, W, h))
            b.box('black_alu', (0, s * W / 2, z + h / 2), (W, .002, h))
        with b.at(0, 0, z + h):
            b.plate_holes('black_alu', 0, 0, 0, [(0, 0, r, W + .002, W + .002)], seg=24)
        b.fan((0, 0, z + h), r, 'z', 1, on, depth=.012, blades=9)
        # spring screws on the four mounting arms
        for sx in (-1, 1):
            for sy in (-1, 1):
                x, y = sx * COOLER_ARM, sy * COOLER_ARM
                with b.at(sx * .036, sy * .036, .0052, rz=math.degrees(math.atan2(sy, sx))):
                    b.box('nickel', (.006, 0, 0), (.022, .008, .0020), .0004)
                if b.hi:
                    b.cyl('steel', (x, y, -.001), .0030, .010, seg=8, caps='')
        if b.mid:
            b.box('em_teal' if on else 'glass_off', (0, -W / 2 - .0016, z + h - .003), (W * .5, .0014, .0020))
    return f


# ── room air coolers ───────────────────────────────────────────────────────
AIRCON = {'portable': (.48, .44, .98), 'industrial': (1.24, .76, 1.62)}


def aircon(kind, on=False):
    W, D, H = AIRCON[kind]
    big = kind == 'industrial'

    def f(b):
        z0, body = .07, 'charcoal' if big else 'dark_alu'
        zc, bh = z0 + (H - z0) / 2, H - z0
        inset = .056 if big else .016                          # the big unit carries its fans in front of the body
        fy = -D / 2 + inset
        for sx in (-1, 1):
            for sy in (-1, 1):
                x, y = sx * (W / 2 - .07), sy * (D / 2 - .07)
                if big:
                    b.cyl('rubber', (x, y, .034), .040, .066, seg=14, r2=.030)
                else:
                    b.cyl('rubber', (x, y, .028), .028, .022, 'x', 14)
                    b.box('nickel', (x, y, .056), (.030, .040, .026), .003)
        b.box(body, (0, (inset - .016) / 2, zc), (W - .030, D - .016 - inset, bh), .016)
        b.box('black_alu', (0, 0, z0 + .012), (W - .010, D - .012, .034), .006)
        b.box('black_alu', (0, 0, H - .010), (W - .010, D - .012, .026), .006)
        # cold air outlet: real slats under a dark opening
        ow, oh = W * .74, bh * (.20 if big else .17)
        oz = H - .075 - oh / 2
        b.box('plastic', (0, fy - .002, oz), (ow + .020, .010, oh + .020), .003)
        n = 7 if big else 5
        if b.mid:
            for k in range(n):
                with b.at(0, fy - .010, oz - oh / 2 + (k + .5) * oh / n, rx=32):
                    b.box('dark_alu', (0, 0, 0), (ow, .003, oh / n * 1.02))
        # intake: fan(s) behind a perforated front, or a filter grille on the small unit
        iz, ih = z0 + .05 + bh * (.24 if big else .22), bh * (.40 if big else .38)
        if big:
            cw = W * .84 / 2
            r = min(cw, ih) / 2 * .90
            front = fy - .046
            with b.at(0, front, iz, rx=90):
                b.plate_holes('black_alu', 0, 0, 0, [(sx * cw / 2, 0, r, cw, ih) for sx in (-1, 1)], seg=26)
            for sx in (-1, 1):
                b.box('black_alu', (sx * cw, fy - .0225, iz), (.008, .049, ih + .008), .002)
                b.box('black_alu', (0, fy - .0225, iz + sx * ih / 2), (cw * 2, .049, .008), .002)
                b.fan((sx * cw / 2, front, iz), r, 'y', -1, on, depth=.042, blades=11)
                if b.hi:
                    for q in (.45, .72, .98):
                        b.ring('nickel', (sx * cw / 2, front - .003, iz), r * q - .0025, r * q + .0025, 'y', -1, 30)
        else:
            b.box('hex', (0, fy - .002, iz), (W * .74, .010, ih), .002)
        # control panel with a temperature readout, status bar, handles, rear exhaust
        pz = (oz - oh / 2 + iz + ih / 2) / 2
        b.box('black_alu', (0, fy - .003, pz), (W * .40, .010, .062), .003)
        b.poly('atlas', [(-W * .17, fy - .0095, pz - .020), (-W * .02, fy - .0095, pz - .020), (-W * .02, fy - .0095, pz + .020), (-W * .17, fy - .0095, pz + .020)], rect='pin24')
        b.box('em_teal' if on else 'glass_off', (W * .09, fy - .0085, pz), (W * .14, .003, .008))
        b.box('em_teal' if on else 'glass_off', (0, fy - .0012, z0 + .040), (W * .74, .004, .005))
        for sx in (-1, 1):
            b.box('plastic', (sx * (W / 2 - .014), 0, H * .72), (.006, .16, .05), .002)
            if b.mid:
                q = [(sx * (W / 2 - .0128), -sx * D * .28, zc - bh * .24), (sx * (W / 2 - .0128), sx * D * .28, zc - bh * .24), (sx * (W / 2 - .0128), sx * D * .28, zc + bh * .02), (sx * (W / 2 - .0128), -sx * D * .28, zc + bh * .02)]
                b.poly('atlas', q, rect='louver')
        b.cyl('dark_alu', (0, D / 2 - .010, H * .66), .075 if not big else .12, .028, 'y', 20)
        b.cyl('mesh', (0, D / 2 + .0035, H * .66), .066 if not big else .11, .002, 'y', 20)
        if big:
            b.poly('atlas', [(W * .20, fy - .0014, z0 + .052), (W * .20 + .10, fy - .0014, z0 + .052), (W * .20 + .10, fy - .0014, z0 + .083), (W * .20, fy - .0014, z0 + .083)], rect='plate')
    return f


# ── small parts ────────────────────────────────────────────────────────────
def cpu(b):
    w = .046
    b.box('pcb', (0, 0, .0010), (w, w, .0016), faces={'d': ('atlas', 'cpu_pads')})
    b.box('nickel', (0, 0, .0022), (w * .84, w * .84, .0010), .0003)
    for sx in (-1, 1):
        b.box('nickel', (sx * w * .44, 0, .0022), (w * .07, w * .28, .0010), .0002)
    h, t, e = w * .36, .0052, .0008
    b.box('nickel', (0, 0, .0036), (h * 2, h * 2, .0020), skip='u')
    for q in range(4):
        with b.at(rz=q * 90):
            b.poly('nickel', [(-h, -h, .0046), (h, -h, .0046), (h - e, -h + e, t), (-h + e, -h + e, t)])
    i = h - e
    b.poly('atlas', [(-i, -i, t), (i, -i, t), (i, i, t), (-i, i, t)], rect='cpu_top')
    if b.hi:
        for sy in (-1, 1):
            for k in range(8):
                b.box('copper', (-.0132 + k * .0038, sy * w * .455, .0022), (.0020, .0012, .0009))
            b.box('gold', (-w * .46, -w * .46, .00185), (.0018, .0018, .0002))


def ram(b):
    for k in (-1, 1):
        x = k * .0065
        b.box('pcb', (x, 0, .017), (.0014, .133, .030), skip='d')
        for s in (-1, 1):
            q = [(x + s * .0012, -s * .062, .0004), (x + s * .0012, s * .062, .0004), (x + s * .0012, s * .062, .005), (x + s * .0012, -s * .062, .005)]
            b.poly('atlas', q, rect='fingers')
        # chamfered heat spreader
        prof = [(-.0040, .006), (.0040, .006), (.0040, .034), (.0026, .0385), (-.0026, .0385), (-.0040, .034)]
        y0, y1 = -.0665, .0665
        for i in range(6):
            a, c = prof[i], prof[(i + 1) % 6]
            m = 'teal' if i == 3 else 'dark_alu'
            b._edge(m, [(x + a[0], y0, a[1]), (x + a[0], y1, a[1]), (x + c[0], y1, c[1]), (x + c[0], y0, c[1])], (a[0] + c[0], 0, a[1] + c[1] - .044))
        b.poly('dark_alu', [(x + p[0], y0, p[1]) for p in prof])
        b.poly('dark_alu', [(x + p[0], y1, p[1]) for p in reversed(prof)])
        if b.hi:
            for s in (-1, 1):
                for j in range(5):
                    b.box('black_alu', (x + s * .0041, -.045 + j * .0225, .021), (.0006, .013, .018), .0002)
                b.poly('atlas', [(x + s * .0051, -s * .032, .0285), (x + s * .0051, s * .032, .0285), (x + s * .0051, s * .032, .0335), (x + s * .0051, -s * .032, .0335)], rect='dimm_label')
            b.box('em_teal', (x, 0, .0386), (.0022, .120, .0006), skip='d')


def m2(b):
    L, W = .080, .022
    b.box('pcb', (0, 0, .0009), (L, W, .0010), faces={'u': ('atlas', 'm2_top')})
    if b.mid:
        for x0, l in ((-.029, .015), (-.006, .016), (.0155, .016)):
            b.box('plastic', (x0, 0, .0020), (l, .014, .0012), .0003)
    # ribbed low profile heatsink over the packages
    b.box('dark_alu', (-.004, 0, .0034), (.064, W - .001, .0016), .0003)
    n = 7
    if b.mid:
        for k in range(n):
            b.box('dark_alu', (-.004, -W / 2 + .0018 + k * (W - .0036) / (n - 1), .0052), (.062, .0014, .0022), .0002)
    else:
        b.box('fins', (-.004, 0, .0052), (.062, W - .002, .0020))
    b.box('gold', (.0375, 0, .0009), (.004, W - .003, .0014))


def psu(b):
    w, d, h = .150, .170, .086
    b.box('charcoal', (0, 0, h / 2), (w, d, h), .003, faces={'b': ('hex', None)})
    # honeycomb exhaust grille with fan on the top, recessed AC inlet, rocker switch, port bank
    y = -d / 2 - .0014
    b.poly('atlas', [(-.066, y, .012), (.004, y, .012), (.004, y, .046), (-.066, y, .046)], rect='psu_ports')
    b.box('atlas', (.042, -d / 2 + .001, .030), (.050, .008, .036), skip='b', faces={k: ('plastic', None) for k in 'lrud'} | {'f': ('atlas', 'ac_in')})
    b.box('plastic', (.042, -d / 2 - .002, .064), (.018, .006, .022), .001, faces={'f': ('atlas', 'switch')})
    b.box('hex', (-.031, -d / 2 + .0005, .064), (.070, .003, .030), skip='b')
    with b.at(0, .008, h + .0005):
        b.box('black_alu', (0, 0, .001), (.136, .136, .002), .0005)
        if b.hi:
            for r in (.058, .047, .036, .025):
                b.ring('nickel', (0, 0, .0034), r - .0012, r + .0012, seg=28)
            for q in range(4):
                with b.at(rz=q * 45):
                    b.box('nickel', (0, 0, .0030), (.118, .0022, .0010))
            b.disc('atlas', (0, 0, .0029), .060, seg=26, rect='fan_off')
            b.disc('atlas', (0, 0, .0048), .014, seg=14, rect='hub')
        else:
            b.disc('atlas', (0, 0, .0029), .060, seg=26, rect='fan_off')
    for s in (-1, 1):
        x = s * (w / 2 + .0012)
        b.poly('atlas', [(x, -s * .058, .020), (x, s * .058, .020), (x, s * .058, .068), (x, -s * .058, .068)], rect='spec_psu')
        # mounting flange tabs
        b.box('charcoal', (s * .066, -d / 2 - .0075, h / 2 + 0), (.018, .015, .003), .0005)
        b.box('charcoal', (s * .066, -d / 2 - .0085, h / 2 - .008), (.018, .0025, .016), .0005)
        if b.hi:
            b.ring('nickel', (s * .066, -d / 2 - .0098, h / 2 - .008), .0022, .0042, 'y', -1, 12)
            b.cyl('rubber', (s * .058, .06, -.0005), .006, .004, seg=8)
    # modular braided leads curling out of the port bank
    if b.hi:
        for k in range(4):
            x0 = -.056 + k * .016
            pts = [(x0, y, .034), (x0, y - .016, .030), (x0 + .002, y - .024, .014), (x0 + .003, y - .018, .004)]
            for p, q in zip(pts[:-1], pts[1:]):
                _tube(b, 'rubber', p, q, .0042, 7)


def _tube(b, mat, p, q, r, seg=8):
    """Round bar between two arbitrary points."""
    dx, dy, dz = (q[i] - p[i] for i in range(3))
    ln = math.sqrt(dx * dx + dy * dy + dz * dz)
    pitch = math.degrees(math.acos(max(-1, min(1, dz / ln))))
    yaw = math.degrees(math.atan2(dy, dx))
    with b.at(*p, rz=yaw):
        with b.at(ry=pitch):
            b.cyl(mat, (0, 0, ln / 2), r, ln * 1.03, seg=seg)


def cooling(on=False):
    W, D, H, n = 1.14, .055, .21, 6

    def f(b):
        A = 'black_alu'
        z = H / 2
        cw = (W - .05) / n
        r = min(cw, H - .02) / 2 * .93
        # rigid shroud: back, ends, top and bottom, front plate with round openings
        b.box(A, (0, -D / 2 + .004 - .0005, .006), (W, .008, .012), .001)
        b.box(A, (0, 0, .003), (W, D, .006), .001)
        b.box(A, (0, 0, H - .003), (W, D, .006), .001)
        for s in (-1, 1):
            b.box('copper', (s * (W / 2 - .0125), .002, z), (.025, D - .006, H - .012), .003)
            if b.mid:
                for k in range(3):
                    zz = .045 + k * .06
                    b.cyl('copper', (s * (W / 2 + .003), .004, zz), .009, .012, 'x', 12, r2=.009)
                    b.cyl('copper', (s * (W / 2 - .002), .004, zz + .03), .0055, .008, 'x', 10)
        holes = [(-W / 2 + .025 + cw * (k + .5), 0, r, cw, H - .012) for k in range(n)]
        with b.at(0, -D / 2, z, rx=90):
            b.plate_holes(A, 0, 0, 0, holes, seg=24)
        for k in range(n):
            x = holes[k][0]
            b.fan((x, -D / 2, z), r, 'y', -1, on, depth=.024)
            if b.hi:
                for sx in (-1, 1):
                    for sz in (-1, 1):
                        b.bolt((x + sx * cw * .43, -D / 2, z + sz * H * .43), .004, 'y', -1)
        # fin stack core and mesh intake filter behind the fans
        b.box('fins', (0, .006, z), (W - .05, .030, H - .012), skip='lrud')
        b.box('mesh', (0, D / 2 - .003, z), (W - .05, .004, H - .012), skip='lrudf')
        for s in (-1, 1):
            b.box(A, (s * (W / 2 - .012), -D / 2 - .0015, z), (.028, .003, .05), .0005)
            b.box('rubber', (s * (W / 2 - .10), 0, -.003), (.05, D * .9, .006))
        b.box('em_teal' if on else 'glass_off', (0, -D / 2 - .0012, H - .0075), (W * .30, .003, .0035))
    return f


GPUS = {   # length (Y), thickness (X), height (Z), fans
    'f100': (.215, .040, .112, 2), 'f140': (.285, .048, .122, 3), 'f180': (.310, .058, .132, 3)}


def gpu(kind, on=False):
    L, T, H, n = GPUS[kind]

    def f(b):
        # seat (origin) = bottom of the card in the riser; fans look towards -X, bracket at -Y
        lift = .010
        z0, zc = lift, lift + H / 2
        sh, frame = 'dark_alu', 'nickel' if kind == 'f180' else 'black_alu'
        b.box('pcb', (T / 2 - .010, 0, .006), (.0018, .086, .012))
        for s in (-1, 1):
            q = [(T / 2 - .010 + s * .0015, -s * .042, .0002), (T / 2 - .010 + s * .0015, s * .042, .0002),
                 (T / 2 - .010 + s * .0015, s * .042, .008), (T / 2 - .010 + s * .0015, -s * .042, .008)]
            b.poly('atlas', q, rect='fingers')
        # fin stack, shroud face with openings, chamfered top and bottom rails
        b.box('fins', (.002, 0, zc), (T - .016, L - .012, H - .016), skip='lr')
        cw = L / n
        r = min(cw, H) / 2 * .90
        fx = -T / 2
        holes = [(-L / 2 + cw * (k + .5), 0, r, cw, H) for k in range(n)]
        with b.at(fx, 0, zc, rz=-90):
            with b.at(rx=90):
                b.plate_holes(sh, 0, 0, 0, holes, seg=24)
        for k in range(n):
            b.fan((fx, holes[k][0], zc), r, 'x', -1, on, depth=.013, blades=9 if k % 2 else 11)
        for s, zz in ((1, z0 + H), (-1, z0)):
            b.box(sh, (fx + .008, 0, zz - s * .005), (.016, L, .010), .003)
            if b.hi:
                for k in range(n * 3 + 1):
                    b.box(frame, (fx + .0165, -L / 2 + .012 + k * (L - .024) / (n * 3), zz - s * .004), (.010, .006, .010), .001)
        b.box(sh, (fx + .010, L / 2 - .003, zc), (.020, .006, H), .001)
        b.box(sh, (fx + .010, -L / 2 + .003, zc), (.020, .006, H), .001)
        # nickel backplate with cut-out vents
        bx = T / 2 - .0015
        b.box('nickel', (bx, 0, zc), (.003, L, H), .0008)
        if b.mid:
            for y0 in ((L / 2 - .058,) if n == 2 else (L / 2 - .058, -.012)):
                q = [(bx + .0026, y0 - .030, zc - .034), (bx + .0026, y0 + .030, zc - .034), (bx + .0026, y0 + .030, zc + .034), (bx + .0026, y0 - .030, zc + .034)]
                b.poly('atlas', q, rect='vent')
            q = [(bx + .0026, -L / 2 + .014, zc + .018), (bx + .0026, -L / 2 + .078, zc + .018), (bx + .0026, -L / 2 + .078, zc + .034), (bx + .0026, -L / 2 + .014, zc + .034)]
            b.poly('atlas', q, rect='tag_' + kind)
        if b.hi:
            for sy in (-1, 1):
                for sz in (-1, 1):
                    b.bolt((bx + .0015, sy * (L / 2 - .010), zc + sz * (H / 2 - .010)), .003, 'x', 1, 'black_alu')
        # I/O bracket, dual 8 pin headers, side status bar on the top edge
        b.box('nickel', (0, -L / 2 - .0035, zc + .004), (T, .0015, H + .012), faces={'f': ('atlas', 'bracket')})
        for k in range(2 if kind != 'f100' else 1):
            b.box('plastic', (.006, L / 2 - .050 - k * .024, z0 + H + .001), (.013, .021, .009), .001, faces={'u': ('atlas', 'pin8')})
        b.box('em_teal' if on else 'glass_off', (fx + .008, -L * .12, z0 + H + .0006), (.0035, L * .46, .0016))
        b.box('em_teal' if on else 'glass_off', (fx + .006, -L / 2 - .0008, zc + H * .22), (.0030, .0016, .030))
    return f


# ── generators ─────────────────────────────────────────────────────────────
GENS = {'3kw': (.78, .50, .60), '7kw': (1.20, .64, .82), '12kw': (1.70, .84, 1.08)}


def generator(kind):
    W, D, H = GENS[kind]

    def f(b):
        skid, foot = .055, .030
        bz, bh = foot + skid, H - foot - skid
        zc = bz + bh / 2
        fy = -D / 2 + .018
        for sy in (-1, 1):                                    # skid + vibration isolation feet
            y = sy * (D / 2 - .035)
            b.box('black_alu', (0, y, foot + skid / 2), (W, .05, skid), .004)
            for sx in (-1, 1):
                x = sx * (W / 2 - .09)
                b.cyl('rubber', (x, y, foot / 2 + .003), .030, foot - .006, seg=14, r2=.022)
                b.cyl('nickel', (x, y, .002), .034, .004, seg=14)
        for sx in (-1, 1):
            b.box('black_alu', (sx * (W / 2 - .03), 0, foot + skid / 2), (.05, D - .1, skid * .8), .004)
        b.box('charcoal', (0, 0, zc), (W - .036, D - .036, bh), .010)
        b.box('dark_alu', (0, 0, H - .008), (W - .014, D - .014, .022), .006)
        for sx in (-1, 1):                                    # corner posts
            for sy in (-1, 1):
                b.box('black_alu', (sx * (W / 2 - .025), sy * (D / 2 - .025), zc), (.040, .040, bh), .006)
        # louvred intakes left and right, real slats up close
        lw, lh = D * .62, bh * .52
        for sx in (-1, 1):
            x = sx * (W / 2 - .018)
            b.box('black_alu', (x, 0, zc), (.012, lw + .03, lh + .03), .002)
            if b.hi:
                n = max(6, int(lh / .034))
                b.box('plastic', (x + sx * .0065, 0, zc), (.001, lw, lh), skip='fbud')
                for k in range(n):
                    with b.at(x + sx * .013, 0, zc - lh / 2 + (k + .5) * lh / n, ry=sx * 38):
                        b.box('charcoal', (0, 0, 0), (.003, lw, lh / n * 1.12))
            else:
                s = sx
                q = [(x + s * .0068, -s * lw / 2, zc - lh / 2), (x + s * .0068, s * lw / 2, zc - lh / 2), (x + s * .0068, s * lw / 2, zc + lh / 2), (x + s * .0068, -s * lw / 2, zc + lh / 2)]
                b.poly('atlas', q, rect='louver')
        # front: bolted access panel, readout, rating plate, hazard stripe
        pw, ph = W * .46, bh * .66
        px = -W / 2 + .07 + pw / 2
        b.box('dark_alu', (px, fy - .004, zc - bh * .04), (pw, .010, ph), .003)
        if b.hi:
            for sx in (-1, 0, 1):
                for sz in (-1, 1):
                    b.bolt((px + sx * (pw / 2 - .018), fy - .009, zc - bh * .04 + sz * (ph / 2 - .018)), .007, 'y', -1)
            b.box('black_alu', (px + pw / 2 - .035, fy - .014, zc - bh * .04), (.018, .012, .09), .004)
        rw = min(.30, W * .30)
        rx, rz = W / 2 - .07 - rw / 2, H - .055 - rw * .5625 / 2 - .01
        b.box('black_alu', (rx, fy - .006, rz), (rw + .024, .016, rw * .5625 + .024), .004)
        y = fy - .0158
        def decal(cx, cz, w, h, r, yy=y):  # noqa: E306
            b.poly('atlas', [(cx - w / 2, yy, cz - h / 2), (cx + w / 2, yy, cz - h / 2), (cx + w / 2, yy, cz + h / 2), (cx - w / 2, yy, cz + h / 2)], rect=r)
        decal(rx, rz, rw, rw * .5625, 'gen_readout')
        y2 = fy - .0022
        z2 = rz - rw * .28 - .02
        sw = min(rw, .26)
        decal(rx, z2 - sw * .4 / 2 - .005, sw, sw * .4, 'stencil' + kind[:-2], y2)
        if b.mid:
            z3 = z2 - sw * .4 - .02
            decal(rx - rw * .28, z3 - .035, .07, .07, 'warn', y2)
            decal(rx + rw * .16, z3 - .035, .147, .07, 'spec_gen', y2)
        b.box('atlas', (0, fy - .0015, bz + .020), (W - .10, .003, .024), skip='lrudb', faces={'f': ('atlas', 'hazard')})
        # exhaust stack and lifting eyes
        r = .030 + W * .012
        ex, ey = W / 2 - .13, D / 2 - .12
        b.cyl('steel', (ex, ey, H + .010), r * 1.35, .016, seg=18)
        b.cyl('dark_alu', (ex, ey, H + .075), r, .14, seg=18, caps='')
        b.cyl('hex', (ex, ey, H + .060), r * 1.12, .07, seg=18, caps='')
        b.cyl('dark_alu', (ex, ey, H + .150), r * 1.3, .018, seg=18, r2=r * .4)
        if b.hi:
            for sx in (-1, 1):
                b.box('nickel', (sx * W * .28, 0, H + .008), (.05, .018, .012), .002)
                for s in (-1, 1):
                    b.cyl('nickel', (sx * W * .28 + s * .014, 0, H + .022), .004, .03, seg=8)
                b.cyl('nickel', (sx * W * .28, 0, H + .037), .004, .034, 'x', 8)
        # armoured conduit outlet, down the right side of the front
        cx, cz = W / 2 - .085, bz + .085
        b.cyl('nickel', (cx, fy - .012, cz), .030, .024, 'y', 16)
        pts = [(cx, fy - .010, cz), (cx, fy - .021, cz - .012), (cx, fy - .025, cz - .034), (cx, fy - .025, .006)]
        if b.mid:
            for p, q in zip(pts[:-1], pts[1:]):
                _tube(b, 'rubber', p, q, .019, 12)
            if b.hi:
                for t in range(7):
                    k = t / 6 * 2.999
                    i, u = int(k), k % 1
                    c = [pts[i][j] + (pts[i + 1][j] - pts[i][j]) * u for j in range(3)]
                    d = [pts[i + 1][j] - pts[i][j] for j in range(3)]
                    ln = math.sqrt(sum(v * v for v in d))
                    _tube(b, 'steel', c, [c[j] + d[j] / ln * .006 for j in range(3)], .0215, 12)
    return f


# ── storage crate ──────────────────────────────────────────────────────────
def crate(b):
    W, D, H, lid = .92, .60, .56, .17
    z0 = .035
    for s in (-1, 1):                                          # pallet runners
        b.box('crate', (s * W * .33, 0, z0 / 2), (.10, D * .92, z0), .004)
    zs = H - lid
    b.box('crate', (0, 0, (z0 + zs) / 2 - .002), (W - .02, D - .02, zs - z0 - .004), .006)
    b.box('crate', (0, 0, zs + lid / 2 + .002), (W - .02, D - .02, lid - .004), .012)
    b.box('dark_alu', (0, 0, zs), (W - .004, D - .004, .022), .003)      # tongue and groove extrusion
    # moulded ribs
    n = 7
    for k in range(n):
        x = -W / 2 + .11 + k * (W - .22) / (n - 1)
        for sy in (-1, 1):
            y = sy * (D / 2 - .008)
            if not (sy < 0 and 2 <= k <= 4):
                b.box('crate', (x, y, (z0 + zs) / 2), (.034, .012, zs - z0 - .07), .005)
            if b.mid:
                b.box('crate', (x, y, zs + lid * .56), (.034, .012, lid * .50), .005)
        b.box('crate', (x, 0, H - .002), (.034, D - .14, .010), .004)
    for k in range(3):
        for sx in (-1, 1):
            b.box('crate', (sx * (W / 2 - .008), -.19 + k * .19, zs + lid * .56), (.012, .034, lid * .5), .005)
    # reinforced corner bumpers
    for sx in (-1, 1):
        for sy in (-1, 1):
            for z in (z0 + .035, H - .035):
                b.box('steel', (sx * (W / 2 - .030), sy * (D / 2 - .030), z), (.066, .066, .075), .012)
                if b.hi:
                    b.bolt((sx * (W / 2 - .020), sy * (D / 2 + .003), z), .005, 'y', sy)
                    b.bolt((sx * (W / 2 + .003), sy * (D / 2 - .020), z), .005, 'x', sx)
            b.box('dark_alu', (sx * (W / 2 - .012), sy * (D / 2 - .012), H / 2 + .01), (.026, .026, H - .15), .004)
    # recessed steel butterfly latches
    fy = -D / 2 + .009
    for x in (-.27, .27):
        b.box('steel', (x, fy - .003, zs), (.105, .008, .115), .003)
        b.box('plastic', (x, fy - .0068, zs), (.088, .001, .098), skip='b')
        b.cyl('nickel', (x, fy - .009, zs - .004), .024, .006, 'y', 18)
        if b.mid:
            b.box('nickel', (x, fy - .0135, zs - .004), (.060, .005, .012), .002)
            for s in (-1, 1):
                b.cyl('nickel', (x + s * .024, fy - .0135, zs - .004), .010, .005, 'y', 12)
            b.box('nickel', (x, fy - .010, zs + .032), (.030, .006, .020), .002)
    # stencilled serial area
    b.poly('atlas', [(-.15, fy - .0004, z0 + .095), (.15, fy - .0004, z0 + .095), (.15, fy - .0004, z0 + .095 + .1154), (-.15, fy - .0004, z0 + .095 + .1154)], rect='crate_label')
    # side grab handles
    for sx in (-1, 1):
        x = sx * (W / 2 - .008)
        b.box('steel', (x, 0, zs - .105), (.010, .20, .11), .003)
        b.box('plastic', (x + sx * .0045, 0, zs - .105), (.002, .175, .085), skip='fbud')
        b.cyl('rubber', (x + sx * .020, 0, zs - .085), .010, .115, 'y', 12)
        for s in (-1, 1):
            b.box('steel', (x + sx * .011, s * .062, zs - .085), (.022, .010, .018), .002)


# ── laptop, screwdriver, screw ─────────────────────────────────────────────
def laptop(b):
    W, D, T = .360, .245, .016
    b.box('dark_alu', (0, 0, T / 2 + .002), (W, D, T), .003)
    for sx in (-1, 1):
        for sy in (-1, 1):
            b.box('rubber', (sx * (W / 2 - .04), sy * (D / 2 - .025), .001), (.04, .010, .002))
    z = T + .0030
    b.poly('atlas', [(-.150, -.022, z), (.150, -.022, z), (.150, .100, z), (-.150, .100, z)], rect='keyboard')
    b.poly('atlas', [(-.060, -.108, z), (.060, -.108, z), (.060, -.032, z), (-.060, -.032, z)], rect='touch')
    if b.hi:
        for sx in (-1, 1):
            b.box('hex', (sx * .165, .04, z - .0004), (.016, .118, .001), skip='d')
            b.box('plastic', (sx * (W / 2 + .0001), -.02, T / 2 + .003), (.0006, .060, .006))
    b.cyl('black_alu', (0, D / 2 - .004, T + .003), .0065, W * .84, 'x', 14)
    with b.at(0, D / 2 - .004, T + .004, rx=-18):              # lid leaning back
        h = .232
        b.box('dark_alu', (0, .0035, h / 2), (W, .007, h), .003)
        b.box('black_alu', (0, -.0004, h / 2), (W - .006, .0012, h - .006))
        b.poly('em_screen', [(-W / 2 + .010, -.0020, .018), (W / 2 - .010, -.0020, .018), (W / 2 - .010, -.0020, h - .010), (-W / 2 + .010, -.0020, h - .010)], rect='screen')
        b.box('em_teal', (0, .0072, h * .55), (.060, .0008, .0025), skip='f')


def screwdriver(b):
    """Origin in the middle of the grip, shaft along +Z."""
    G = .098
    b.cyl('plastic', (0, 0, -G / 2 - .004), .0125, .010, seg=16, r2=.0138)
    b.cyl('plastic', (0, 0, -G / 2 - .012), .006, .006, seg=16, r2=.0125)
    b.cyl('knurl', (0, 0, -.008), .0138, G - .030, seg=20, caps='')
    b.cyl('teal', (0, 0, -G / 2 + .003), .0145, .006, seg=20)
    b.cyl('teal', (0, 0, G / 2 - .020), .0145, .008, seg=20)
    b.cyl('plastic', (0, 0, G / 2 - .010), .0138, .012, seg=20, r2=.0095)
    b.cyl('plastic', (0, 0, G / 2), .0095, .008, seg=16, r2=.0070)
    L = .110
    b.cyl('nickel', (0, 0, G / 2 + .004 + L / 2), .0032, L, seg=12)
    z = G / 2 + .004 + L
    b.cyl('steel', (0, 0, z + .001), .0032, .008, seg=12, r2=.0026)
    if b.hi:                                                   # cross tip
        for a in (0, 90):
            with b.at(0, 0, z + .005, rz=a):
                for s in (-1, 1):
                    q = [(0, s * .0005, 0), (.0025, s * .0005, 0), (.0008, s * .0003, .0075), (0, s * .0003, .0075)]
                    b._edge('steel', q, (0, s, 0))
                    q = [(-.0025, s * .0005, 0), (0, s * .0005, 0), (0, s * .0003, .0075), (-.0008, s * .0003, .0075)]
                    b._edge('steel', q, (0, s, 0))
    b.cyl('steel', (0, 0, z + .0085), .0014, .008, seg=8, r2=.0006)


def screw(b):
    """Pan head rack screw, origin under the head."""
    b.cyl('nickel', (0, 0, .0012), .0052, .0024, seg=14, r2=.0042)
    b.cyl('nickel', (0, 0, -.004), .0020, .008, seg=8)
    if b.hi:
        for a in (0, 90):
            with b.at(0, 0, .00245, rz=a):
                b.box('plastic', (0, 0, 0), (.0052, .0011, .0003), skip='d')


# ── companion shells ───────────────────────────────────────────────────────
SHELLS = {
    'compact': dict(w=9.0, d=7.0, h=3.4, lights=(3, 2), bench=(4.08, 0.6, 90), panel=(-3.0, 3.44)),
    'industrial': dict(w=18.0, d=13.0, h=5.6, lights=(4, 4), bench=(8.58, 0.0, 90), panel=(-6.0, 6.44)),
}
DOOR_W, DOOR_H = 1.30, 2.30
BENCH = (1.70, .75, .90)       # length, depth, top height


def shell(kind):
    S = SHELLS[kind]

    def f(b):
        W, D, H = S['w'], S['d'], S['h']
        b.colour = (140, 255, 255, 255)
        t = .20
        b.box('epoxy', (0, 0, -t / 2), (W + 2 * t, D + 2 * t, t))
        b.box('ceiling', (0, 0, H + t / 2), (W + 2 * t, D + 2 * t, t))
        for s in (-1, 1):
            b.box('wall', (s * (W / 2 + t / 2), 0, H / 2), (t, D, H), skip='ud')
        b.box('wall', (0, D / 2 + t / 2, H / 2), (W + 2 * t, t, H), skip='ud')
        side = (W + 2 * t - DOOR_W) / 2                          # front wall with the door opening
        for s in (-1, 1):
            b.box('wall', (s * (DOOR_W / 2 + side / 2), -D / 2 - t / 2, H / 2), (side, t, H), skip='ud')
        b.box('wall', (0, -D / 2 - t / 2, (H + DOOR_H) / 2), (DOOR_W, t, H - DOOR_H), skip='u')
        # service door
        b.box('s_door', (0, -D / 2 - .10, DOOR_H / 2), (DOOR_W, .06, DOOR_H), .006)
        for s in (-1, 1):
            b.box('s_dark', (s * (DOOR_W / 2 + .04), -D / 2 + .01, DOOR_H / 2 + .02), (.08, .06, DOOR_H + .04), .006)
        b.box('s_dark', (0, -D / 2 + .01, DOOR_H + .04), (DOOR_W + .16, .06, .08), .006)
        b.box('s_steel', (DOOR_W / 2 - .16, -D / 2 - .05, 1.05), (.04, .05, .22), .006)
        b.box('s_teal', (0, -D / 2 + .042, DOOR_H + .04), (.42, .004, .014))
        # wall wainscot, skirting, cable trays, beams
        ph = 1.22
        for s in (-1, 1):
            b.box('panel', (s * (W / 2 - .015), 0, ph / 2), (.03, D, ph))
            b.box('s_steel', (s * (W / 2 - .02), 0, ph + .02), (.04, D, .04), .006)
        b.box('panel', (0, D / 2 - .015, ph / 2), (W, .03, ph))
        b.box('s_steel', (0, D / 2 - .02, ph + .02), (W, .04, .04), .006)
        for s in (-1, 1):
            w2 = (W - DOOR_W - .16) / 2
            b.box('panel', (s * (W / 2 - w2 / 2), -D / 2 + .015, ph / 2), (w2, .03, ph))
            b.box('s_steel', (s * (W / 2 - w2 / 2), -D / 2 + .02, ph + .02), (w2, .04, .04), .006)
        nb = 3 if kind == 'compact' else 5
        for k in range(nb):
            x = -W / 2 + (k + .5) * W / nb
            b.box('s_dark', (x, 0, H - .11), (.14, D, .22), .01)
        for y in (-D * .30, D * .30):
            b.box('s_steel', (0, y, H - .36), (W, .26, .012))
            for s in (-1, 1):
                b.box('s_steel', (0, y + s * .13, H - .33), (W, .006, .07))
            if b.hi:
                for k in range(3):
                    b.cyl('s_dark', (0, y - .06 + k * .06, H - .335), .018, W, 'x', 8, caps='')
        # ventilation trunk
        b.cyl('s_steel', (0, 0, H - .42), .17 if kind == 'compact' else .27, W, 'x', 20, caps='')
        # luminaires
        nx, ny = S['lights']
        for i in range(nx):
            for j in range(ny):
                x, y = -W / 2 + (i + .5) * W / nx, -D / 2 + (j + .5) * D / ny
                b.box('s_dark', (x, y, H - .26), (1.3, .16, .05), .008)
                b.box('s_light', (x, y, H - .287), (1.22, .11, .006), skip='u')
        # marked aisle, breaker panel, bench
        for s in (-1, 1):
            b.box('s_line', (s * .85, -D / 2 + .9, .0015), (.07, 1.8, .003), skip='d')
        b.box('s_line', (0, -D / 2 + 1.80, .0015), (1.77, .07, .003), skip='d')
        px, py = S['panel']
        b.box('s_steel', (px, py - .05, 1.55), (.62, .14, .90), .01)
        b.box('s_dark', (px, py - .125, 1.55), (.54, .012, .82), .004)
        b.box('s_teal', (px + .20, py - .133, 1.88), (.05, .004, .012))
        for k in range(3):
            b.cyl('s_steel', (px - .18 + k * .18, py - .02, 2.0 + (H - 2.0) / 2), .022, H - 2.0, 'z', 10, caps='')
        x, y, rz = S['bench']
        with b.at(x, y, 0, rz=-rz):
            L, Q, Z = BENCH
            b.box('s_dark', (0, 0, Z - .025), (L, Q, .05), .008)
            for sx in (-1, 1):
                for sy in (-1, 1):
                    b.box('s_steel', (sx * (L / 2 - .05), sy * (Q / 2 - .05), (Z - .05) / 2), (.05, .05, Z - .05), .005)
                b.box('s_steel', (sx * (L / 2 - .05), 0, .16), (.04, Q - .12, .04))
            b.box('s_steel', (0, .06, .18), (L - .1, Q - .22, .02))
            b.box('panel', (0, Q / 2 - .015, Z + .32), (L, .03, .62), .004)
            b.box('s_teal', (0, Q / 2 - .034, Z + .60), (L * .8, .006, .010))
    return f


# ── registry: name -> builder, collision boxes, material, lod distance, bones ─────
def _rack_boxes(g):
    H, hx, hy, p = rack_height(g), RACK_W / 2 - POST / 2, RACK_D / 2 - POST / 2, POST
    out = [((sx * hx, sy * hy, H / 2), (p, p, H)) for sx in (-1, 1) for sy in (-1, 1)]
    out.append(((0, 0, .085), (RACK_W - .02, RACK_D - .02, .06)))
    for t in range(RACK_TIERS[g]):
        out.append(((0, 0, BAY - .01 + t * TIER), (RACK_W - .02, RACK_D - .02, .05)))
    out += [((0, sy * hy, H - p / 2), (RACK_W, p, p)) for sy in (-1, 1)]
    return out


def _shell_boxes(kind):
    S = SHELLS[kind]
    W, D, H, t = S['w'], S['d'], S['h'], .4
    x, y, rz = S['bench']
    L, Q, Z = BENCH
    if rz % 180 == 90:
        L, Q = Q, L
    return [((0, 0, -t / 2), (W + 1, D + 1, t)), ((0, 0, H + t / 2), (W + 1, D + 1, t)),
            ((-W / 2 - t / 2, 0, H / 2), (t, D + 1, H)), ((W / 2 + t / 2, 0, H / 2), (t, D + 1, H)),
            ((0, D / 2 + t / 2, H / 2), (W + 1, t, H)), ((0, -D / 2 - t / 2, H / 2), (W + 1, t, H)),
            ((x, y, Z / 2), (L, Q, Z))]


def _shell_lights(kind):
    S = SHELLS[kind]
    nx, ny = S['lights']
    return [(-S['w'] / 2 + (i + .5) * S['w'] / nx, -S['d'] / 2 + (j + .5) * S['d'] / ny, S['h'] - .45) for i in range(nx) for j in range(ny)]


HARD, HOLLOW, PLASTIC, CONCRETE = 55, 59, 86, 1
one = lambda c, s: [(c, s)]  # noqa: E731
P = {}


def prop(name, fn, boxes, mat=HARD, lod=60, bones=None, txd='nayzeee_cryptominig_txd', lights=None, solid=True):
    P[name] = dict(fn=fn, boxes=boxes, mat=mat, lod=lod, bones=bones or {}, txd=txd, lights=lights or [], solid=solid)


for g in (10, 20, 30):
    prop('nz_rack_%d' % g, rack(g), _rack_boxes(g), HOLLOW, 90, rack_bones(g))
for st, m in (('on', 'em_teal'), ('warn', 'em_amber'), ('fault', 'em_red')):
    prop('nz_rack_led_' + st, rack_led(m), None, lod=90)
prop('nz_mobo_v2', mobo, one((0, 0, .02), (MOBO_W, MOBO_D, .04)), PLASTIC, 30, mobo_bones())
prop('nz_cpu_chip', cpu, one((0, 0, .003), (.046, .046, .006)), PLASTIC, 20)
prop('nz_ram_pair', ram, one((0, 0, .02), (.022, .134, .04)), PLASTIC, 20)
prop('nz_m2_drive', m2, one((0, 0, .004), (.081, .022, .008)), PLASTIC, 20)
prop('nz_psu_unit', psu, one((0, 0, .043), (.15, .17, .086)), HOLLOW, 40)
prop('nz_cooling_bank', cooling(False), one((0, 0, .105), (1.14, .06, .21)), HOLLOW, 60)
prop('nz_cooling_bank_on', cooling(True), one((0, 0, .105), (1.14, .06, .21)), HOLLOW, 60)
for k, (L_, T_, H_, _n) in GPUS.items():
    for on in (False, True):
        prop('nz_gpu_%s%s' % (k, '_on' if on else ''), gpu(k, on), one((0, 0, H_ / 2 + .008), (T_, L_, H_ + .012)), PLASTIC, 40)
for k, (W_, D_, H_) in GENS.items():
    prop('nz_generator_' + k, generator(k), [((0, 0, H_ / 2), (W_, D_, H_)), ((W_ / 2 - .13, D_ / 2 - .12, H_ + .08), (.1, .1, .16))], HOLLOW, 90)
prop('nz_storage_crate', crate, one((0, 0, .28), (.92, .60, .56)), PLASTIC, 90)
prop('nz_control_laptop', laptop, [((0, 0, .010), (.36, .245, .020)), ((0, .155, .13), (.36, .07, .23))], PLASTIC, 40)
prop('nz_prop_screwdriver', screwdriver, one((0, 0, .03), (.03, .03, .22)), PLASTIC, 25)
prop('nz_rack_screw', screw, None, lod=12)
prop('nz_cpu_latch', latch, None, lod=15)
prop('nz_ram_clips', clips, None, lod=12)
for on in (False, True):
    prop('nz_cpu_cooler' + ('_on' if on else ''), cooler(on), one((0, 0, .022), (.090, .090, .046)), HOLLOW, 25)
    for k, (W_, D_, H_) in AIRCON.items():
        prop('nz_aircon_%s%s' % (k, '_on' if on else ''), aircon(k, on), one((0, 0, H_ / 2), (W_, D_, H_)), HOLLOW, 80)
SHELL_PROPS = {}
for k in SHELLS:
    prop('nz_shell_' + k, shell(k), _shell_boxes(k), CONCRETE, 300, txd='nayzeee_cryptominig_shells_txd', lights=_shell_lights(k))
