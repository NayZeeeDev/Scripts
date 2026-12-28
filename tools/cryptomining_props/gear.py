"""Version 2 equipment: breaker panel, service tools, repair bench, power storage, immersion cooling.
Floor pieces have their origin at the bottom centre. Wall pieces have it at the bottom centre of the
back, so they sit flush when the origin lies on the wall. The working side faces -Y."""
import math

import numpy as np

from props import (BAY, CLIPS_AT, COOLER_AT, CPU_AT, HOLLOW, LATCH_AT, M2_AT, PLASTIC, RACK_D, RACK_TIERS, RACK_W, RAM_AT, SCREW_Z, SCREWS, TIER, one, prop)

GEAR = {  # name -> footprint and height used by the placement rules
    'nz_breaker_box': (.64, .20, .96), 'nz_cable_ramp': (1.0, .32, .065), 'nz_cable_bundle': (1.2, .20, .08), 'nz_exhaust_fan': (.96, .26, .96),
    'nz_thermostat': (.13, .035, .13), 'nz_co2_canister': (.36, .36, 1.46), 'nz_repair_bench': (1.60, .76, 1.50), 'nz_parts_crate': (.60, .42, .34),
    'nz_tool_chest': (.76, .50, 1.0), 'nz_ups_bank': (.62, .84, 1.64), 'nz_solar_inverter': (.50, .24, .70), 'nz_tank_12': (1.72, .82, 1.08),
    'nz_dry_cooler': (1.96, .98, 1.24),
}
WALL = {'nz_exhaust_fan': 2.05, 'nz_thermostat': 1.45, 'nz_co2_canister': .35, 'nz_solar_inverter': 1.25}     # mounting height
PITCH, TOP = .0815, .795
# moving parts of the panel. The lever stands at 8 degrees when on and hangs at 172 when off: clear of the closed door
BREAKER = dict(door=(-.30, -.187, .02), lever=(-.175, -.130, .55), toggles=[(.236, -.1290, TOP - k * PITCH) for k in range(9)], z=1.10)

# immersion tank: the same seats as on a rack, so the assembly steps work unchanged
T_MB = (-.52, -.10, .115)
T_PSU = [(.20, -.12, .100), (.44, -.12, .100)]
T_GPU = (.115, -.02, .455)                                    # spacing, depth, height
FLUID_Z = .90


def tank_bones(n=12):
    add = lambda a, c: tuple(p + q for p, q in zip(a, c))  # noqa: E731
    b = {'mb_slot': T_MB, 'psu_slot_1': T_PSU[0], 'psu_slot_2': T_PSU[1], 'cool_slot': (0, .285, .115)}
    for i in range(n):
        b['gpu_slot_%02d' % (i + 1)] = (-T_GPU[0] * (n - 1) / 2 + i * T_GPU[0], T_GPU[1], T_GPU[2])
    for k, (x, y) in enumerate(SCREWS):
        b['screw_%02d' % (k + 1)] = add(T_MB, (x, y, SCREW_Z))
    b['cpu_slot'], b['ram_slot'], b['m2_slot'] = add(T_MB, CPU_AT), add(T_MB, RAM_AT), add(T_MB, M2_AT)
    b['cooler_slot'], b['latch_slot'] = add(T_MB, COOLER_AT), add(T_MB, LATCH_AT)
    b['clip_slot_1'], b['clip_slot_2'] = add(T_MB, CLIPS_AT[0]), add(T_MB, CLIPS_AT[1])
    return b


# ── small helpers ──────────────────────────────────────────────────────────
def face(b, mat, rect, x, y, z, w, h):
    """Decal on a side that looks to -Y."""
    b.poly(mat, [(x - w / 2, y, z - h / 2), (x + w / 2, y, z - h / 2), (x + w / 2, y, z + h / 2), (x - w / 2, y, z + h / 2)], rect=rect)


def side(b, mat, rect, x, y, z, w, h, s):
    """Decal on a side that looks to +X (s = 1) or -X."""
    b.poly(mat, [(x, y - s * w / 2, z - h / 2), (x, y + s * w / 2, z - h / 2), (x, y + s * w / 2, z + h / 2), (x, y - s * w / 2, z + h / 2)], rect=rect)


def plate(b, rect, x, y, z, w, h, d=.0020, r=.004, mat='atlas2'):
    """Printed label with thickness and round corners."""
    b.rplate(mat, (x, y - d, z), w, h, d, r, .0003, 3, rect=rect)


def quad(n, x, y):
    return [(sx * x, sy * y) for sx in (-1, 1) for sy in (-1, 1)][:n]


def foot(b, x, y, h=.05, r=.030):
    """Levelling foot: rubber pad, steel cup, threaded rod, nut."""
    b.lathe('soft', (x, y, 0), [(r * .95, 0), (r, .004), (r, .010), (r * .8, .014)], seg=20)
    b.lathe('stain', (x, y, .012), [(r * .86, 0), (r * .60, .008), (r * .30, .011)], seg=18)
    b.cyl('stain', (x, y, h / 2 + .008), r * .27, h - .012, 'z', 10, caps='')
    b.nut('nickel', (x, y, h - .006), r * .52, .010)


def castor(b, x, y, r=.046, turn=0):
    with b.at(x, y, 0, rz=turn):
        b.lathe('soft', (0, .018, r), [(r * .62, -.015), (r * .93, -.015), (r, -.010), (r, .010), (r * .93, .015), (r * .62, .015)], 'x', 26)
        b.lathe('absgrey', (0, .018, r), [(0, -.016), (r * .20, -.016), (r * .24, -.012), (r * .62, -.010), (r * .62, .010), (r * .24, .012), (r * .20, .016), (0, .016)], 'x', 20)
        for s in (-1, 1):
            b.box('stain', (s * .021, .010, r * 1.28), (.004, .042, r * 1.42), .001)
            b.screw((s * .023, .018, r), .006, 'x', s)
        b.box('stain', (0, .002, r * 2.02), (.056, .062, .005), .002)
        b.cyl('nickel', (0, 0, r * 2.02 + .007), .018, .012, 'z', 16)
        b.box('stain', (0, 0, r * 2.02 + .014), (.075, .075, .004), .002)
        if b.hi:
            for sx, sy in quad(4, .029, .029):
                b.screw((sx, sy, r * 2.02 + .012), .004, 'z', -1)


def bar_handle(b, x, y, z, w, out=.028, r=.006, mat='stain'):
    """Bent bar handle that sticks out towards -Y."""
    b.tube(mat, [(x - w / 2, y, z), (x - w / 2, y - out * .72, z), (x - w / 2 + out * .42, y - out, z), (x, y - out, z), (x + w / 2 - out * .42, y - out, z), (x + w / 2, y - out * .72, z), (x + w / 2, y, z)], r, 10, 3)
    for s in (-1, 1):
        b.lathe(mat, (x + s * w / 2, y, z), [(r * 2, 0), (r * 2, .003), (r * 1.4, .005)], 'y', 14, -1)


def hinge(b, x, y, z, h, mat='stain'):
    n = 5
    for k in range(n):
        b.cyl(mat, (x, y, z + (k - (n - 1) / 2) * h / n), .0062, h / n - .0012, 'z', 12)
    b.lathe(mat, (x, y, z + h / 2), [(.0052, 0), (.0052, .004), (.002, .006)], seg=10)


def seam(b, x, y, z, w, h, r=.006, t=.0016):
    """Fine dark gap around a cover that lies flush."""
    b.rplate('glass_off', (x, y - .0004, z), w + t * 2, h + t * 2, .0004, r + t, 0, 4)


# ── breaker panel ──────────────────────────────────────────────────────────
DF, BX, BD = -.0968, -.045, .140          # dead front, back of the box, its depth


def breaker_box(b):
    W, H, T = .62, .94, .010
    y0, y1, zc = BX, BX - BD, H / 2 + .01
    # mounting channels on the wall: the box hangs on them, clear of the wall cladding
    for z in (.13, .81):
        for s in (-1, 1):
            b.box('galv', (0, -.0225, z + s * .017), (.60, .045, .005), .001)
        b.box('galv', (0, -.003, z), (.60, .006, .036))
        b.box('dark', (0, -.008, z), (.60, .002, .026), faces={'f': ('dark', None)})
        for x in (-.27, -.09, .09, .27):
            b.nut('nickel', (x, -.0400, z), .009, .006, 'y')
    # folded steel box with a rolled lip
    b.box('pgrey', (0, y0 - .001, zc), (W, .002, H))
    for s in (-1, 1):
        b.box('pgrey', (s * (W / 2 - T / 2), (y0 + y1) / 2, zc), (T, BD, H), .003)
        b.box('pgrey', (0, (y0 + y1) / 2, zc + s * (H / 2 - T / 2)), (W - 2 * T + .002, BD - .001, T), .002)
        b.box('pgrey', (s * (W / 2 - .017), y1 + .003, zc), (.024, .006, H - .012), .002)
        b.box('pgrey', (0, y1 + .003, zc + s * (H / 2 - .017)), (W - .058, .006, .024), .002)
    for s in (-1, 1):                                          # door gasket
        b.box('soft', (s * (W / 2 - .023), y1 - .001, zc), (.007, .005, H - .04), .002)
        b.box('soft', (0, y1 - .001, zc + s * (H / 2 - .023)), (W - .06, .005, .007), .002)
    # dead front: a dark cover with a raised rim, held by captive screws
    b.box('pblack', (0, DF + .006, zc), (W - .022, .012, H - .022), .001)
    b.rframe('pblack', (0, DF - .004, zc), W - .078, H - .078, .012, .004, .0015)
    for sx, sz in quad(4, W / 2 - .050, H / 2 - .050):
        b.lathe('nickel', (sx, DF - .001, zc + sz), [(.011, 0), (.011, .003), (.009, .005)], 'y', 16, -1)
        b.screw((sx, DF - .005, zc + sz), .006, drive='cross')
    # head line: name plate and energy meter
    plate(b, 'main_lbl', -.165, DF, .862, .180, .0387)
    plate(b, 'hint', -.165, DF, .815, .180, .0246)
    b.rplate('abs', (.115, DF - .020, .880), .250, .076, .020, .006, .002)
    b.rplate('pblack', (.075, DF - .0215, .880), .150, .062, .002, .004, .0005)
    b.poly('em_lcd', [(.005, DF - .0235, .8535), (.145, DF - .0235, .8535), (.145, DF - .0235, .9065), (.005, DF - .0235, .9065)], rect='energy')
    for k in range(3):
        b.lathe('absgrey', (.180 + k * .019, DF - .020, .880), [(.0065, 0), (.0065, .0022), (.0050, .0035), (0, .0035)], 'y', 14, -1)
    # ── main switch: moulded case, terminals, yoke for the lever
    lx, lz = BREAKER['lever'][0], BREAKER['lever'][2]
    b.rplate('abs', (lx, DF - .014, lz), .180, .430, .014, .010, .003)
    for s in (-1, 1):                                          # terminal covers with fins, ON / OFF windows
        zt = lz + s * .188
        b.rplate('absgrey', (lx, DF - .024, zt), .168, .046, .011, .005, .002)
        for k in range(3):
            x = lx - .052 + k * .052
            b.box('abs', (x, DF - .0243, zt), (.030, .003, .030), .001)
            b.lathe('brass', (x, DF - .0245, zt), [(.0092, 0), (.0092, .002), (.0070, .004), (.0066, .0025), (0, .0025)], 'y', 14, -1)
            b.box('dark', (x, DF - .0275, zt), (.013, .0030, .0026), faces={'f': ('dark', None)})
        for k in range(4) if b.hi else ():
            b.box('abs', (lx - .078 + k * .052, DF - .026, zt), (.004, .008, .046), .0008)
    b.box('dark', (lx, DF - .0150, lz), (.030, .002, .250), faces={'f': ('dark', None)})
    plate(b, 'on_lbl', lx - .062, DF - .014, lz + .110, .044, .033)
    plate(b, 'off_lbl', lx - .062, DF - .014, lz - .110, .044, .033)
    for s in (-1, 1):                                          # steel cheeks around the lever
        x = lx + s * .0215
        b.box('stain', (x, DF - .027, lz), (.004, .026, .270), .001)
        b.box('stain', (x + s * .012, DF - .0155, lz), (.024, .003, .270), .001)
        for z in (-.115, .115):
            b.screw((x + s * .015, DF - .017, lz + z), .005)
        b.lathe('stain', (x + s * .002, BREAKER['lever'][1], lz), [(.016, 0), (.016, .003), (.012, .005)], 'x', 18, s)
        b.box('stain', (x, (DF + BREAKER['lever'][1]) / 2 - .005, lz), (.004, .044, .044), .001)
    for s, m in ((1, 'em_green'), (-1, 'pred')):               # stops
        b.box('soft', (lx, DF - .018, lz + s * .148), (.036, .010, .010), .003)
        b.box('stain', (lx, DF - .0145, lz + s * .148), (.044, .003, .016), .001)
        b.lathe(m, (lx + .072, DF - .0140, lz + s * .118), [(.0050, 0), (.0050, .002), (.0034, .0036), (0, .0042)], 'y', 14, -1)
        b.torus('nickel', (lx + .072, DF - .0145, lz + s * .118), .0060, .0010, 'y', 16, 6)
    # ── nine breakers on a rail, each with its label
    zm = (TOP + TOP - 8 * PITCH) / 2
    b.box('galv', (.2195, DF - .002, zm), (.119, .004, 9 * PITCH + .006), .001)
    for s in (-1, 1):
        b.box('galv', (.2195 + s * .0578, DF - .006, zm), (.004, .010, 9 * PITCH + .006), .001)
    for k, (tx, ty, z) in enumerate(BREAKER['toggles']):
        b.box('absgrey', (.216, DF - .012, z), (.116, .020, PITCH - .0035), .0025)
        b.box('abs', (.216, DF - .0235, z), (.112, .005, .052), .0015)             # stepped nose
        b.box('absgrey', (tx - .000, DF - .0275, z), (.046, .005, .040), .0015)
        b.box('dark', (tx, DF - .0302, z), (.026, .0030, .030), faces={'f': ('dark', None)})   # slot of the switch
        face(b, 'atlas2', 'bface', .186, DF - .0280, z, .043, .034)
        for s in (-1, 1):
            b.lathe('brass', (.166, DF - .0222, z + s * .0325), [(.0044, 0), (.0044, .0008), (.0032, .0016), (0, .0016)], 'y', 10, -1)
            b.lathe('brass', (.258, DF - .0222, z + s * .0325), [(.0044, 0), (.0044, .0008), (.0032, .0016), (0, .0016)], 'y', 10, -1)
        b.rplate('stain', (.050, DF - .0014, z), .186, .046, .0014, .003, .0005)
        plate(b, 'row%d' % (k + 1), .052, DF - .0014, z, .172, .0310, .0018, .002)
        b.lathe('glass_off', LED(k), [(.0062, -.004), (.0062, .0008), (.0044, .0026), (0, .0032)], 'y', 14, -1)
        b.torus('nickel', (LED(k)[0], DF - .0016, z), .0072, .0012, 'y', 16, 6)
    # ── lower left: warning and rating plates, earth bar with its wires
    plate(b, 'volt2', -.240, DF, .270, .052, .052)
    plate(b, 'rating', -.140, DF, .270, .098, .056)
    b.box('dark', (-.175, DF - .0002, .132), (.200, .0036, .150), faces={'f': ('dark', None)})
    b.rframe('pblack', (-.175, DF - .006, .132), .200, .150, .008, .006, .002)
    b.box('brass', (-.175, DF - .006, .165), (.180, .008, .016), .001)
    for k in range(9):
        x = -.175 - .076 + k * .019
        b.screw((x, DF - .010, .165), .0045, drive='cross')
        w = ('c_green', 'c_yellow', 'c_green', 'c_blue', 'c_blue', 'c_brown', 'c_black', 'c_red', 'c_white')[k]
        b.tube('atlas2', [(x, DF - .006, .156), (x, DF - .012, .140), (x + (4 - k) * .004, DF - .013, .105), (x + (4 - k) * .011, DF - .006, .058)], .0038, 6, 3, rect=w)
    plate(b, 'ground', -.098, DF - .010, .192, .016, .016, .0018, .002)
    # ── outside: conduit hubs, side vents, knock-outs, door contact
    for x in (-.24, -.16, .16, .24):
        b.nut('galv', (x, -.115, H + .0165), .033, .012)
        b.lathe('galv', (x, -.115, H + .020), [(.0285, 0), (.0285, .014), (.0255, .018), (.0205, .018)], seg=20)
    for s in (-1, 1):
        x = s * W / 2
        with b.at(x, (y0 + y1) / 2, 0, rz=90 * s):
            b.louvers('pgrey', (0, 0, .22), .080, 6, .016)
            b.louvers('pgrey', (0, 0, .74), .080, 6, .016)
            for z in (.42, .54):
                b.ring('soft', (0, -.0003, z), .0185, .0200, 'y', -1, 24)
    for z in (.12, .48, .84):
        b.box('pgrey', (-W / 2 - .004, y1 + .012, z), (.010, .026, .070), .002)
    b.lathe('brass', (.262, y1 + .006, .068), [(.007, 0), (.007, .004), (.004, .006), (.004, .010)], 'y', 12, -1)


def LED(k):
    """Seat of the status lamp of breaker k."""
    return (.1475, DF, TOP - k * PITCH)


def breaker_led(m):
    def f(b):
        b.lathe(m, (0, 0, 0), [(.0063, -.002), (.0063, .0010), (.0046, .0030), (0, .0037)], 'y', 14, -1)
    return f


def breaker_door(b):
    """Origin on the hinge, closed when it lies along +X."""
    W, H = .605, .925
    b.rplate('pgrey', (W / 2, -.012, H / 2), W, H, .012, .008, .0025, back=True)
    b.rplate('pgrey', (W / 2, -.0145, H / 2), W - .075, H - .075, .004, .012, .0025)       # pressed field
    # inside: stiffener, card pocket with the list of circuits
    b.rframe('pgrey', (W / 2, .000, H / 2), W - .100, H - .100, .014, .005, .0015)
    with b.at(W / 2, .0004, H / 2 + .05, rz=180):
        b.rframe('absgrey', (0, -.004, 0), .300, .400, .007, .004, .001)
        face(b, 'atlas2', 'directory', 0, -.0024, 0, .296, .396)
        plate(b, 'inspect', .215, -.0008, -.12, .055, .077, .0018)
        plate(b, 'arc', 0, -.0004, -.290, .140, .087, .0018)
    # outside
    plate(b, 'panelname', W / 2, -.0145, H - .105, .240, .063)
    plate(b, 'danger', W / 2 - .02, -.0145, H * .565, .160, .204)
    plate(b, 'qr', .100, -.0145, .115, .044, .044, .0018)
    plate(b, 'barcode', .180, -.0145, .115, .080, .033, .0018)
    b.louvers('pgrey', (W - .150, -.0145, .125), .150, 5, .016)
    # paddle latch with cylinder, hasp
    x, z = W - .052, H * .52
    b.rplate('stain', (x, -.0170, z), .050, .150, .005, .010, .0015)
    b.rplate('dark', (x, -.0190, z + .012), .036, .092, .0020, .006, .0002)
    with b.at(x, -.020, z + .056, rx=-9):
        b.rplate('abs', (0, -.006, -.044), .032, .086, .010, .007, .0025)
        b.box('abs', (0, -.013, -.082), (.030, .010, .008), .003)
    b.lathe('nickel', (x, -.0170, z - .054), [(.0135, 0), (.0135, .003), (.0115, .006), (.0105, .006), (.0100, .004), (0, .004)], 'y', 22, -1)
    b.box('dark', (x, -.0212, z - .054), (.0022, .0030, .011), faces={'f': ('dark', None)})
    for q in (-.070, .070):
        b.screw((x + .018, -.0170, z + q), .0032)
        b.screw((x - .018, -.0170, z + q), .0032)
    for z in (.100, H / 2, H - .100):
        hinge(b, 0, -.004, z, .075)
    b.tube('atlas2', [(.03, .004, .06), (.06, .012, .08), (.09, .012, .05), (.11, .004, .07)], .003, 6, 3, rect='c_green')


def breaker_lever(b):
    """Origin on the pivot, arm along +Z. Two forged arms and a ribbed grip."""
    b.lathe('stain', (0, 0, 0), [(.0165, -.018), (.0165, .018)], 'x', 22)
    for s in (-1, 1):
        for z0, z1, w0, w1 in ((-.014, .050, .030, .022), (.050, .118, .022, .017)):
            b.poly('stain', [(s * .0175, q * w / 2, z) for q, w, z in ((-1, w0, z0), (1, w0, z0), (1, w1, z1), (-1, w1, z1))][::s])
            b.poly('stain', [(s * .0115, q * w / 2, z) for q, w, z in ((-1, w0, z0), (1, w0, z0), (1, w1, z1), (-1, w1, z1))][::-s])
            for q in (-1, 1):
                b._edge('stain', [(s * .0115, q * w0 / 2, z0), (s * .0175, q * w0 / 2, z0), (s * .0175, q * w1 / 2, z1), (s * .0115, q * w1 / 2, z1)], (0, q, 0))
        b.lathe('nickel', (s * .0175, 0, 0), [(.0105, 0), (.0105, .004), (.008, .006), (0, .006)], 'x', 16, s)
    rib = [(.0135, -.047), (.0165, -.045)]
    for k in range(9):
        x = -.042 + k * .0105
        rib += [(.0172, x - .003), (.0180, x), (.0172, x + .003), (.0160, x + .00525)]
    rib += [(.0165, .046), (.0135, .048)]
    b.lathe('pred', (0, 0, .125), [(0, -.047)] + rib + [(0, .048)], 'x', 26)
    for s in (-1, 1):
        b.lathe('stain', (s * .047, 0, .125), [(.0150, 0), (.0150, .003), (.0120, .0055), (0, .0055)], 'x', 20, s)


def breaker_toggle(b):
    """Switch of one breaker. Origin on its axis, sticks out to -Y."""
    b.lathe('abs', (0, .003, 0), [(.0110, -.0115), (.0110, .0115)], 'x', 18)
    b.box('abs', (0, -.013, .001), (.021, .022, .0105), .003)
    b.box('atlas2', (0, -.0245, .001), (.0205, .004, .0100), .0015, faces={k: ('atlas2', 'c_orange') for k in 'frlud'})
    for k in range(3):
        b.box('abs', (0, -.0268, -.0018 + k * .0028), (.016, .0008, .0010))


# ── cables on the floor ────────────────────────────────────────────────────
def cable_ramp(b):
    W, D, H = GEAR['nz_cable_ramp']
    y1, y2 = .092, D / 2
    slope = lambda s, u: (s * (y1 + (y2 - y1) * u), H - .006 - (H - .012) * u)  # noqa: E731
    for s in (-1, 1):
        a, e = slope(s, 0), slope(s, 1)
        n = (0, s * .5, .87)
        b._edge('soft', [(-W / 2, *a), (W / 2, *a), (W / 2, *e), (-W / 2, *e)], n)
        b._edge('soft', [(-W / 2, *e), (W / 2, *e), (W / 2, e[0], 0), (-W / 2, e[0], 0)], (0, s, 0))
        for q in (-1, 1):
            b._edge('soft', [(q * W / 2, *a), (q * W / 2, *e), (q * W / 2, e[0], 0), (q * W / 2, a[0], 0)], (q, 0, 0))
        # anti slip bars on the slope, printed arrow
        if b.mid:
            for r in range(3):
                y, z = slope(s, .22 + r * .27)
                for k in range(12):
                    with b.at(-W / 2 + (k + .5) * W / 12 + (.02 if r % 2 else -.0), y, z, rx=-s * 36):
                        b.box('soft', (0, 0, .001), (.050, .010, .005), .002)
        for x in (-.36, .36):
            with b.at(x, 0, 0, rz=0 if s < 0 else 180):
                (ya, za), (yb, zb) = slope(-1, .16), slope(-1, .84)
                b.poly('atlas2', [(-.028, yb, zb + .0055), (.028, yb, zb + .0055), (.028, ya, za + .0055), (-.028, ya, za + .0055)], rect='arrow2')
    # hinged lid in two halves
    for s in (-1, 1):
        x = s * W / 4
        b.box('pyellow', (x, 0, H - .005), (W / 2 - .004, y1 * 2 - .004, .010), .003)
        if b.mid:
            for i in range(9):
                for j in range(4):
                    with b.at(x - .20 + i * .05, -.054 + j * .036, H + .0002, rz=45 if (i + j) % 2 else -45):
                        b.box('pyellow', (0, 0, 0), (.022, .006, .0024), .0011)
        for q in (-1, 1):
            b.lathe('stain', (x + q * .19, y1 - .012, H - .0005), [(.008, 0), (.007, .002), (0, .0024)], seg=12)
    # channels with cables, joints at the ends
    for s in (-1, 1):
        b._edge('dark', [(s * (W / 2 - .001), -y1, 0), (s * (W / 2 - .001), y1, 0), (s * (W / 2 - .001), y1, H - .010), (s * (W / 2 - .001), -y1, H - .010)], (s, 0, 0))
        for k, y in enumerate((-.062, -.022, .020, .060)):
            b.cyl('hose', (s * (W / 2 + .014), y, .024), (.018, .016, .019, .015)[k], .030, 'x', 14)
        for y in (-.082, -.042, .000, .040, .082):
            b.box('soft', (s * (W / 2 - .003), y, .027), (.008, .006, .050), .001)
        for y in (-.128, .128):
            b.lathe('soft', (s * W / 2, y, .004), [(.013, 0), (.013, .008), (.010, .010)], seg=14)


def cable_bundle(b):
    for k, (y, z, r) in enumerate(((-.060, .020, .019), (-.020, .021, .020), (.020, .019, .018), (.058, .020, .019), (-.040, .052, .017), (.001, .054, .018), (.040, .052, .017))):
        w = .004 * (1 if k % 2 else -1)
        b.tube('hose', [(-.6, y, z), (-.3, y + w, z + abs(w) * .5), (0, y - w * .6, z), (.3, y + w, z), (.6, y, z)], r, 12, 3)
        for s in (-1, 1):
            b.disc('atlas2', (s * .6, y, z), r, 'x', s, 12, rect=('c_red', 'c_blue', 'c_black', 'c_green', 'c_brown', 'c_orange', 'c_white')[k])
    for x in (-.45, -.15, .15, .45):                            # straps with buckle
        b.box('abs', (x, 0, .0375), (.022, .166, .075), .014)
        b.box('pteal', (x, -.052, .0735), (.026, .024, .006), .002)
        b.box('abs', (x + .006, -.030, .0755), (.010, .040, .003), .001)


def riser(b):
    """Slot connector with its ribbon, origin where the card plugs in."""
    b.box('abs', (0, 0, -.006), (.018, .120, .012), .002)
    b.box('dark', (0, 0, .0002), (.007, .104, .0006), faces={'u': ('dark', None)})
    for s in (-1, 1):
        for k in range(17 if b.hi else 0):
            b.box('gold', (s * .0022, -.048 + k * .006, .0002), (.0014, .0026, .0012))
    b.box('abs', (0, .066, -.004), (.014, .012, .016), .002)
    b.box('pcb', (0, 0, -.0135), (.030, .126, .003), .0005)
    p = [(0, -.014), (.018, -.020), (.034, -.040), (.046, -.075), (.050, -.110), (.050, -.150)]
    for (x0, z0), (x1, z1) in zip(p, p[1:]):
        for y in (-.030, .012):
            q = [(x0, y - .020, z0), (x1, y - .020, z1), (x1, y + .034, z1), (x0, y + .034, z0)]
            b.poly('hose', q, [(0, z0 * 8), (0, z1 * 8), (1, z1 * 8), (1, z0 * 8)])
            b.poly('hose', q[::-1], [(1, z0 * 8), (1, z1 * 8), (0, z1 * 8), (0, z0 * 8)])
    b.box('abs', (.050, 0, -.156), (.016, .108, .018), .002)
    b.box('stain', (.050, 0, -.146), (.019, .060, .005), .001)
    for s in (-1, 1):
        b.box('nickel', (.050, s * .058, -.157), (.010, .010, .012), .002)


# ── wall equipment ─────────────────────────────────────────────────────────
def exhaust_fan(on):
    def f(b):
        W, D, H = GEAR['nz_exhaust_fan']
        r, zc, yf = .385, H / 2, -.205
        b.rplate('galv', (0, -.020, zc), W, H, .020, .010, .003)                  # wall flange
        for sx, sz in quad(4, W / 2 - .030, H / 2 - .030):
            b.lathe('stain', (sx, -.020, zc + sz), [(.014, 0), (.014, .002), (.009, .003)], 'y', 14, -1)
            b.nut('nickel', (sx, -.026, zc + sz), .010, .008, 'y')
        B = .86                                                                  # housing with folded corners
        with b.at(0, yf, zc, rx=90):
            b.plate_holes('pgrey', 0, 0, 0, [(0, 0, r + .014, B - .020, B - .020)], seg=48)
        for s in (-1, 1):
            b.box('pgrey', (s * (B / 2 - .006), (yf - .018) / 2, zc), (.012, abs(yf) - .018, B), .004)
            b.box('pgrey', (0, (yf - .018) / 2, zc + s * (B / 2 - .006)), (B - .02, abs(yf) - .018, .012), .004)
        # bell mouth rolls into the opening
        b.lathe('stain', (0, yf, zc), [(r, -.040), (r, -.006), (r + .003, .004), (r + .010, .010), (r + .020, .010), (r + .024, .004), (r + .024, 0)], 'y', 48, -1)
        b.rotor((0, yf + .004, zc), r, 'y', -1, on, depth=.135, blades=7)
        # motor on its bracket behind the hub, guard in front
        if b.mid:
            for a in (0, 120, 240):
                with b.at(0, yf + .010, zc, ry=a + 30):
                    b.box('stain', (0, 0, r / 2), (.022, .005, r), .001)
        b.guard((0, yf - .012, zc), r + .012, 'y', 9, 6, .0024, 'stain', .018)
        for k in range(6):
            a = math.pi / 3 * k + math.pi / 6
            b.box('stain', (math.cos(a) * (r + .018), yf - .008, zc + math.sin(a) * (r + .018)), (.022, .012, .022), .003)
            b.screw((math.cos(a) * (r + .018), yf - .014, zc + math.sin(a) * (r + .018)), .006)
        for sx, sz in quad(4, B / 2 - .035, B / 2 - .035):
            b.screw((sx, yf, zc + sz), .008)
        plate(b, 'caution', -B / 2 + .095, yf, zc - B / 2 + .055, .105, .0665)
        plate(b, 'rating', B / 2 - .090, yf, zc + B / 2 - .055, .100, .057)
        # isolator on the side with its cable
        with b.at(B / 2, -.110, zc - .22, rz=90):
            b.rplate('absgrey', (0, -.045, 0), .085, .110, .045, .008, .003)
            b.lathe('pyellow', (0, -.045, .012), [(.030, 0), (.030, .003), (.027, .004)], 'y', 24, -1)
            b.lathe('pred', (0, -.049, .012), [(.017, 0), (.017, .006), (.014, .008), (0, .008)], 'y', 20, -1)
            b.box('pred', (0, -.062, .012), (.010, .012, .040), .003)
            b.box('em_green' if on else 'glass_off', (0, -.0455, -.036), (.016, .0016, .005))
        b.gland((B / 2 + .022, -.110, zc - .276), .011, 'z', -1, 'abs', None)
        b.tube('hose', [(B / 2 + .022, -.110, zc - .286), (B / 2 + .022, -.106, zc - .34), (B / 2 + .010, -.060, zc - .39), (B / 2 + .004, -.018, zc - .41)], .0075, 10, 4)
    return f


def thermostat(b):
    b.rplate('stain', (0, -.004, .065), .129, .129, .004, .016, .001)
    b.rplate('pwhite', (0, -.0200, .065), .124, .124, .016, .018, .005, 7)
    b.rplate('abs', (0, -.0215, .065), .108, .108, .003, .012, .001, 7)
    b.poly('em_lcd', [(-.049, -.0230, .016), (.049, -.0230, .016), (.049, -.0230, .114), (-.049, -.0230, .114)], rect='thermo')
    for k in range(9 if b.hi else 0):
        for z in (.0015, .1285):
            b.box('dark', (-.032 + k * .008, -.012, z), (.0045, .008, .0008), faces={'d': ('dark', None), 'u': ('dark', None)})


def co2(b):
    r, y = .135, -.185
    # channel on the wall, two straps with toggle clamps
    for s in (-1, 1):
        b.box('galv', (s * .046, -.014, .70), (.006, .028, 1.32), .001)
    b.box('galv', (0, -.003, .70), (.098, .006, 1.32))
    for k in range(9 if b.hi else 0):
        b.box('dark', (0, -.0064, .16 + k * .135), (.022, .0008, .050), faces={'f': ('dark', None)})
    for z in (.36, .98):
        b.box('galv', (0, -.036, z), (.150, .022, .060), .003)
        b.lathe('stain', (0, y, z), [(r + .002, -.021), (r + .0055, -.020), (r + .0055, .020), (r + .002, .021)], seg=44)
        b.lathe('soft', (0, y, z), [(r + .0005, -.026), (r + .0030, -.024), (r + .0030, .024), (r + .0005, .026)], seg=40)
        with b.at(0, y - r - .005, z):
            b.box('stain', (0, -.006, 0), (.052, .012, .034), .003)
            b.box('pred', (.010, -.016, 0), (.058, .008, .022), .003)
            b.cyl('nickel', (-.018, -.012, 0), .005, .036, 'z', 10)
    # bottle: foot ring, body, shoulder in one turned shape
    b.lathe('soft', (0, y, .020), [(r * .92, 0), (r + .003, .004), (r + .003, .034), (r, .040)], seg=36)
    sh = [(r * math.cos(a), 1.150 + r * .92 * math.sin(a)) for a in (math.radians(q) for q in range(0, 73, 9))]
    b.lathe('pred', (0, y, 0), [(r, .058), (r, 1.150)] + sh[1:] + [(.040, 1.285)], seg=48)
    b.lathe('stain', (0, y, 1.275), [(.040, 0), (.044, .003), (.044, .016), (.036, .020), (.030, .024)], seg=28)
    # valve: body, hand wheel, gauge, release solenoid, hose to the nozzle
    b.lathe('brass', (0, y, 1.298), [(.026, 0), (.026, .050), (.021, .056), (.021, .066), (.012, .070), (.012, .082)], seg=22)
    b.lathe('pblack', (0, y, 1.376), [(.010, 0), (.036, .002), (.040, .008), (.040, .016), (.034, .021), (0, .022)], seg=30)
    for k in range(10 if b.hi else 0):
        a = math.pi * k / 5
        b.lathe('pblack', (.039 * math.cos(a), y + .039 * math.sin(a), 1.379), [(.0055, 0), (.0055, .014), (0, .016)], seg=8)
    b.cyl('brass', (0, y - .036, 1.325), .009, .030, 'y', 12)
    b.lathe('stain', (0, y - .048, 1.325), [(.022, 0), (.035, .003), (.036, .016), (.033, .020), (.031, .020), (.031, .017), (0, .017)], 'y', 32, -1)
    b.disc('atlas2', (0, y - .0665, 1.325), .0305, 'y', -1, 30, 'gauge')
    b.disc('glass', (0, y - .0682, 1.325), .0308, 'y', -1, 30)
    b.nut('brass', (.034, y, 1.325), .017, .016, 'x')
    b.lathe('pblack', (.042, y, 1.325), [(.016, 0), (.024, .004), (.024, .044), (.020, .048), (0, .048)], 'x', 22)
    b.tube('hose', [(.088, y, 1.325), (.110, y + .012, 1.300), (.112, y + .060, 1.200), (.090, y + .110, 1.150), (.060, -.040, 1.180), (.055, -.034, 1.300)], .0055, 8, 4)
    b.nut('brass', (-.034, y, 1.325), .017, .016, 'x')
    b.tube('hose', [(-.040, y, 1.325), (-.080, y, 1.328), (-.105, y + .020, 1.360), (-.100, y + .070, 1.420), (-.090, y + .110, 1.440)], .012, 12, 4)
    b.lathe('stain', (-.090, y + .110, 1.432), [(.016, 0), (.020, .006), (.026, .024), (.024, .024), (.012, .006)], seg=20)
    # label wraps round the bottle, inspection tag hangs on the neck
    n = b.seg(18)
    u0, v0, u1, v1 = b.atlas['co2']
    for k in range(n):
        q0, q1 = k / n, (k + 1) / n
        a0, a1 = -.86 + 1.72 * q0, -.86 + 1.72 * q1
        d = [(math.sin(a), -math.cos(a), 0) for a in (a0, a1)]
        P = [(d[i][0] * (r + .0010), y + d[i][1] * (r + .0010)) for i in (0, 1)]
        U = [u0 + (u1 - u0) * q for q in (q0, q1)]
        b.poly('atlas2', [(*P[0], .545), (*P[1], .545), (*P[1], .815), (*P[0], .815)], [(U[0], v1), (U[1], v1), (U[1], v0), (U[0], v0)], [d[0], d[1], d[1], d[0]])
    with b.at(.070, y - .118, 1.165, rx=8, ry=9):
        plate(b, 'inspect', 0, 0, 0, .046, .064, .0012, .003)
    b.tube('nickel', [(.068, y - .110, 1.195), (.052, y - .060, 1.255), (.040, y - .020, 1.290)], .0009, 5, 3)


def solar(on):
    def f(b):
        W, D, H = GEAR['nz_solar_inverter']
        z0 = .035
        h, zc = .640, z0 + .320
        b.box('galv', (0, -.003, zc), (.36, .006, .56), .001)
        for z in (zc - .20, zc + .20):
            b.box('galv', (0, -.018, z), (.34, .030, .040), .002)
        # cooling body: a real row of fins behind the case
        b.box('dark_alu', (0, -.055, zc), (W - .050, .014, h - .040), .002)
        for k in range(23 if b.hi else 0):
            b.box('dark_alu', (-W / 2 + .040 + k * .0191, -.075, zc), (.0036, .046, h - .036), .001)
        if not b.hi:
            b.box('fins', (0, -.075, zc), (W - .060, .046, h - .040))
        # case: rounded shell with a separate front
        b.rplate('pwhite', (0, -.192, zc), W - .010, h, .092, .034, .006, 7)
        b.rplate('pwhite', (0, -.2020, zc + .055), W - .052, h - .170, .012, .024, .004, 7)
        seam(b, 0, -.1922, zc + .055, W - .052, h - .170, .024)
        b.rplate('abs', (0, -.2060, zc + .145), .340, .220, .005, .012, .002, 6)
        q = [(-.140, -.2076, zc + .063), (.140, -.2076, zc + .063), (.140, -.2076, zc + .227), (-.140, -.2076, zc + .227)]
        b.poly('em_lcd' if on else 'glass_off', q, rect='sol_lcd')
        for k in range(4):                                                     # buttons and lamps under the screen
            b.lathe('absgrey', (-.105 + k * .040, -.2020, zc + .004), [(.0120, 0), (.0120, .003), (.0098, .0050), (0, .0050)], 'y', 20, -1)
        for k, m in enumerate(('em_green', 'em_teal', 'glass_off')):
            b.lathe(m if on else 'glass_off', (.090 + k * .020, -.2020, zc + .004), [(.0045, 0), (.0045, .001), (.003, .0024), (0, .0028)], 'y', 12, -1)
        plate(b, 'rating', -.115, -.2020, zc - .085, .140, .080)
        plate(b, 'volt2', .165, -.2020, zc - .085, .052, .052)
        plate(b, 'qr', .092, -.2020, zc - .085, .044, .044, .0018)
        # isolator and plugs on the lower edge
        b.rplate('absgrey', (0, -.1950, zc - .255), W - .070, .090, .004, .010, .0015)
        plate(b, 'sol_ports', .070, -.1950, zc - .285, .250, .040, .0018)
        b.lathe('pyellow', (-.150, -.1950, zc - .250), [(.036, 0), (.036, .003), (.033, .005)], 'y', 28, -1)
        b.lathe('pred', (-.150, -.2000, zc - .250), [(.021, 0), (.021, .008), (.018, .011), (0, .011)], 'y', 24, -1)
        b.box('pred', (-.150, -.2160, zc - .250), (.012, .014, .050), .004)
        for k, c in enumerate(('c_red', 'c_black', 'c_blue', 'c_green')):
            x = -.024 + k * .062
            b.gland((x, -.140, z0 + .002), .0125, 'z', -1, 'abs')
            b.tube('atlas2', [(x, -.140, z0 - .012), (x, -.138, z0 - .024), (x, -.128, z0 - .034)], .0065, 8, 3, caps=True, rect=c)
        for s in (-1, 1):
            for z in (zc - .19, zc + .22):
                b.screw((s * (W / 2 - .042), -.2020, z), .0055)
        b.box('em_teal' if on else 'glass_off', (0, -.2028, zc + .275), (.200, .0020, .0050))
    return f


# ── benches, crates, chests ────────────────────────────────────────────────
def repair_bench(b):
    W, D, H = 1.60, .75, .90
    # butcher block top with a steel edge, frame of square tube
    b.box('beech', (0, 0, H - .024), (W, D, .048), .005)
    for x in (-W / 2 + .035, W / 2 - .035):
        for y in (-D / 2 + .035, D / 2 - .035):
            b.box('pblack', (x, y, (H - .048) / 2 + .020), (.050, .050, H - .088), .005)
            foot(b, x, y, .040, .028)
    for y in (-D / 2 + .035, D / 2 - .035):
        b.box('pblack', (0, y, H - .078), (W - .12, .036, .056), .004)
    for x in (-W / 2 + .035, W / 2 - .035):
        for z in (H - .078, .150):
            b.box('pblack', (x, 0, z), (.036, D - .12, .040), .004)
    b.box('pblack', (0, D / 2 - .035, .150), (W - .12, .036, .040), .004)
    b.box('galv', (0, .065, .178), (W - .13, D - .24, .014), .003)                       # lower shelf with things on it
    for k, (x, m, h) in enumerate(((-.55, 'pteal', .18), (-.29, 'pblack', .15))):
        b.box(m, (x, .08, .186 + h / 2), (.22, .30, h), .010)
        b.box('stain', (x, -.074, .186 + h * .70), (.060, .006, .018), .002)
        plate(b, 'drawer', x, -.0705, .186 + h * .36, .100, .020, .0018)
        b.box(m, (x, .08, .186 + h + .004), (.232, .312, .016), .005)
    # drawer unit
    cx, cy, dz = .515, -.02, .60
    b.box('pblack', (cx, cy + .010, dz), (.420, D - .13, .440), .005)
    z = dz + .220
    for h in (.090, .090, .110, .130):
        z -= h
        b.rplate('pteal', (cx, -D / 2 + .036, z + h / 2), .400, h - .008, .020, .004, .002)
        b.box('stain', (cx, -D / 2 + .027, z + h - .018), (.360, .018, .010), .003)
        plate(b, 'drawer', cx - .110, -D / 2 + .036, z + h / 2 - .010, .080, .016, .0018)
    b.lathe('stain', (cx + .172, -D / 2 + .036, dz + .175), [(.009, 0), (.009, .003), (.007, .004), (0, .004)], 'y', 16, -1)
    # antistatic mat with ground stud and wrist strap
    b.box('soft', (-.235, -.075, H + .0015), (.840, .500, .003), .001)
    b.poly('atlas2', [(-.650, -.320, H + .0048), (.180, -.320, H + .0048), (.180, .170, H + .0048), (-.650, .170, H + .0048)], rect='bench_mat')
    b.lathe('brass', (.150, -.300, H + .003), [(.008, 0), (.008, .003), (.005, .005), (0, .006)], seg=14)
    b.tube('atlas2', [(.150, -.300, H + .008)] + [(.170 + .020 * math.cos(k * 1.25), -.270 + k * .006 + .0, H + .008 + .006 * math.sin(k * 1.25)) for k in range(14)] + [(.215, -.170, H + .006)], .0020, 5, 2, rect='c_yellow')
    b.torus('pteal', (.265, -.165, H + .008), .034, .007, 'z', 26, 8)
    # ── back wall: posts, perforated panel, tools, shelf with bins, lamp
    py = D / 2 - .022
    for x in (-W / 2 + .025, 0, W / 2 - .025):
        b.box('pblack', (x, D / 2 - .018, H + .290), (.036, .030, .580), .004)
    b.box('peg', (0, py - .012, H + .245), (W - .040, .006, .390))
    for s in (-1, 1):
        b.box('stain', (0, py - .014, H + .245 + s * .198), (W - .040, .012, .010), .002)
    yt = py - .024
    if b.mid:
        for k, (m, L) in enumerate((('pred', .15), ('pred', .13), ('pteal', .15), ('pteal', .12), ('pyellow', .10))):       # screwdrivers
            x = .090 + k * .052
            b.lathe(m, (x, yt, H + .300), [(.004, 0), (.0105, .006), (.0115, .030), (.0095, .055), (.0120, .078), (.0080, .086), (0, .087)], seg=12)
            b.cyl('stain', (x, yt, H + .300 - L / 2), .0034, L, 'z', 8)
            b.box('stain', (x, yt + .006, H + .340), (.028, .016, .004), .001)
        for k, m in enumerate(('pred', 'pteal', 'pyellow')):                                                        # pliers
            x = .400 + k * .082
            for s in (-1, 1):
                b.tube(m, [(x + s * .006, yt, H + .300), (x + s * .020, yt, H + .255), (x + s * .023, yt, H + .200), (x + s * .015, yt, H + .150)], .0066, 8, 3, caps=True)
                b.box('stain', (x + s * .0062, yt, H + .330), (.0115, .009, .060), .003)
            b.lathe('nickel', (x, yt - .003, H + .302), [(.010, 0), (.010, .003), (.007, .005), (0, .005)], 'y', 14, -1)
        for k, L in enumerate((.20, .18, .16, .14, .12)):                                                          # spanners
            x = -.095 - k * .042
            b.box('stain', (x, yt, H + .345 - L / 2), (.010, .004, L - .030), .0015)
            b.torus('stain', (x, yt, H + .345), .0105, .0036, 'y', 14, 6)
            for s in (-1, 1):
                with b.at(x + s * .0075, yt, H + .345 - L + .004, ry=s * 20):
                    b.box('stain', (0, 0, 0), (.006, .005, .022), .001)
        # coil of cable and tape rolls on hooks
        for q in range(4):
            b.torus('hose', (-.400, yt - .004 - q * .006, H + .240), .062 - q * .002, .0045, 'y', 26, 6)
        for k, c in enumerate(('pyellow', 'pred')):
            b.lathe(c, (-.545 - k * .085, yt - .012, H + .300), [(.018, -.012), (.034, -.012), (.034, .012), (.018, .012), (.018, -.012)], 'y', 22)
    sy, sz = D / 2 - .120, H + .485
    b.box('galv', (0, sy, sz), (W, .200, .010), .002)
    b.box('galv', (0, sy - .099, sz + .009), (W, .004, .026), .001)
    for x in (-W / 2 + .06, 0, W / 2 - .06):
        b._edge('pblack', [(x, D / 2 - .034, sz - .005), (x, sy - .080, sz - .005), (x, D / 2 - .034, sz - .110)], (1, 0, 0))
        b._edge('pblack', [(x, D / 2 - .034, sz - .005), (x, sy - .080, sz - .005), (x, D / 2 - .034, sz - .110)], (-1, 0, 0))
    for k in range(9):                                                                                             # open parts bins
        x = -.690 + k * .1725
        m = ('pteal', 'pred', 'pyellow')[k % 3]
        w, d, h = .150, .150, .072
        z = sz + .006
        b.box(m, (x, sy, z + .003), (w, d, .006), .002)
        b.box(m, (x, sy + d / 2 - .003, z + h / 2), (w, .006, h), .002)
        b.box(m, (x, sy - d / 2 + .003, z + h * .28), (w, .006, h * .56), .002)
        for s in (-1, 1):
            for sg in (-1, 1):
                xx = x + s * (w / 2 - .003) + sg * .003
                b._edge(m, [(xx, sy - d / 2, z), (xx, sy + d / 2, z), (xx, sy + d / 2, z + h), (xx, sy - d * .10, z + h), (xx, sy - d / 2, z + h * .56)], (sg, 0, 0))
        b.box('nickel' if k % 2 else 'brass', (x, sy + .010, z + h * .30), (w - .016, d - .030, h * .34), .012)
        plate(b, 'drawer', x, sy - d / 2, z + h * .28, .072, .0145, .0018)
    ly = sy - .060                                                                                                # lamp bar under the shelf
    b.box('stain', (0, ly, sz - .024), (W * .72, .062, .026), .006)
    b.box('em_lamp', (0, ly, sz - .0385), (W * .70, .040, .003))
    # ── on the bench: soldering station, fume arm, magnifier, spool, vice
    x, y = .500, .150
    b.rplate('abs', (x, y - .080, H + .060), .180, .110, .140, .012, .004)
    b.rplate('absgrey', (x, y - .0835, H + .060), .164, .094, .004, .008, .001)
    b.poly('em_lcd', [(x - .072, y - .0851, H + .062), (x + .008, y - .0851, H + .062), (x + .008, y - .0851, H + .100), (x - .072, y - .0851, H + .100)], rect='iron_lcd')
    b.lathe('stain', (x + .048, y - .0835, H + .072), [(.020, 0), (.020, .010), (.017, .014), (0, .014)], 'y', 26, -1)
    b.lathe('stain', (x - .050, y - .0835, H + .034), [(.012, 0), (.012, .006), (.008, .009), (.006, .009)], 'y', 18, -1)
    b.box('em_green', (x + .048, y - .0838, H + .036), (.018, .0016, .006))
    hx, hy = .690, .110                                                                                            # iron in its stand
    b.box('pblack', (hx, hy, H + .008), (.100, .130, .016), .006)
    b.box('pyellow', (hx, hy - .035, H + .022), (.060, .042, .014), .006)
    with b.at(hx, hy + .020, H + .055, rx=-34):
        for q in range(9 if b.hi else 0):
            b.torus('stain', (0, 0, -.030 + q * .012), .0165 + q * .0008, .0018, 'z', 18, 5)
        if not b.hi:
            b.cyl('stain', (0, 0, .018), .019, .096, 'z', 12, caps='')
        b.cyl('stain', (0, 0, .010), .0045, .100, 'z', 10)
        b.lathe('pteal', (0, 0, .070), [(.008, 0), (.0135, .008), (.0135, .030), (.0105, .046), (.0120, .100), (.0090, .118), (0, .120)], seg=18)
    b.tube('soft', [(hx, hy + .128, H + .205), (hx - .010, hy + .160, H + .160), (hx - .050, hy + .150, H + .060), (hx - .090, hy + .080, H + .012), (x + .020, y + .100, H + .010), (x - .010, y + .062, H + .030)], .0040, 7, 4)
    ax, ay = -.700, .230                                                                                           # extraction arm
    b.box('stain', (ax, ay, H + .010), (.080, .080, .020), .004)
    b.lathe('pblack', (ax, ay, H + .020), [(.026, 0), (.026, .030), (.020, .036)], seg=20)
    b.tube('hose', [(ax, ay, H + .050), (ax, ay, H + .200), (ax + .040, ay - .020, H + .330), (ax + .160, ay - .080, H + .400), (ax + .270, ay - .130, H + .370), (ax + .300, ay - .145, H + .310)], .020, 14, 5)
    b.lathe('pblack', (ax + .302, ay - .146, H + .322), [(.021, 0), (.024, -.010), (.060, -.060), (.066, -.076), (.063, -.076), (.050, -.056), (.018, -.012)], seg=28)
    mx, my = -.070, .215                                                                                            # ring light magnifier
    b.lathe('stain', (mx, my, H), [(.050, 0), (.050, .006), (.044, .012), (.010, .014)], seg=26)
    b.tube('stain', [(mx, my, H + .010), (mx, my, H + .160), (mx - .020, my - .040, H + .235), (mx - .050, my - .110, H + .250)], .0048, 8, 4)
    with b.at(mx - .066, my - .156, H + .246, rx=16):
        b.lathe('pwhite', (0, 0, 0), [(.040, -.012), (.054, -.012), (.058, -.004), (.058, .006), (.052, .012), (.040, .012), (.040, -.012)], seg=34)
        b.ring('em_lamp', (0, 0, -.0125), .042, .053, 'z', -1, 30)
        b.disc('glass', (0, 0, .002), .040, 'z', 1, 28)
        b.disc('glass', (0, 0, -.002), .040, 'z', -1, 28)
    b.lathe('nickel', (.300, .235, H + .036), [(.010, -.026), (.034, -.026), (.034, -.022), (.022, -.021), (.022, .021), (.034, .022), (.034, .026), (.010, .026)], 'x', 24)
    b.lathe('stain', (.300, .235, H + .036), [(.0225, -.020), (.0290, -.018), (.0290, .018), (.0225, .020)], 'x', 22)


def parts_crate(b):
    W, D, H = GEAR['nz_parts_crate']
    b.box('pine', (0, 0, .165), (W - .050, D - .050, .280))
    for s in (-1, 1):                                           # skids
        b.box('pine', (0, s * .130, .015), (W - .02, .070, .030), .003)
    for k in range(3):                                          # boards with gaps
        z = .078 + k * .093
        for s in (-1, 1):
            b.box('pine', (0, s * (D / 2 - .014), z), (W - .004, .018, .086), .0025)
            b.box('pine', (s * (W / 2 - .014), 0, z), (.018, D - .048, .086), .0025)
    for sx, sy in quad(4, W / 2, D / 2):                        # corner battens, steel angles, nails
        qx, qy = math.copysign(1, sx), math.copysign(1, sy)
        b.box('pine', (sx - qx * .040, sy - qy * .0025, .172), (.060, .012, .278), .002)
        for z in (.055, .290):
            b.box('galv', (sx - qx * .022, sy - qy * -.0035, z), (.044, .0024, .044), .0008)
            b.box('galv', (sx + qx * -.0036, sy - qy * .020, z), (.0024, .044, .044), .0008)
            for d in (.012, .032):
                b.screw((sx - qx * d, sy + qy * .0046, z), .0036, 'y', int(qy), drive='cross')
        for z in (.10, .17, .24) if b.hi else ():
            b.lathe('stain', (sx - qx * .048, sy + qy * .0032, z), [(.0035, 0), (.0026, .0010), (0, .0012)], 'y', 8, int(qy))
    for k in range(5):                                          # lid boards on two battens
        b.box('pine', (0, -D / 2 + .042 + k * .084, H - .010), (W, .078, .018), .0025)
        for s in (-1, 1):
            for q in (-.020, .020) if b.hi else ():
                b.lathe('stain', (s * (W / 2 - .050), -D / 2 + .042 + k * .084 + q, H - .001), [(.0040, 0), (.0030, .0010), (0, .0012)], seg=8)
    face(b, 'atlas2', 'parts', -.045, -D / 2 + .0040, .172, .310, .0895)
    plate(b, 'fragile', .175, -D / 2 + .0050, .172, .110, .076, .0018)
    for s in (-1, 1):                                           # rope handles
        x = s * (W / 2 - .004)
        b.tube('pine', [(x, -.075, .225), (x + s * .018, -.066, .205), (x + s * .026, -.030, .178), (x + s * .026, .030, .178), (x + s * .018, .066, .205), (x, .075, .225)], .0085, 10, 4)
        for y in (-.075, .075):
            b.torus('galv', (x + s * .001, y, .225), .011, .003, 'x', 16, 6)


def tool_chest(b):
    W, D, H = .70, .46, .98
    z0 = .118
    for sx, sy in quad(4, W / 2 - .065, D / 2 - .065):
        castor(b, sx, sy, .046, 20 if sx > 0 else -14)
    b.box('pblack', (0, 0, z0 + .012), (W, D, .024), .004)
    b.box('pred', (0, 0, (z0 + .024 + H - .034) / 2), (W, D, H - .034 - z0 - .024), .010)
    b.box('pred', (0, 0, H - .040), (W + .012, D + .012, .024), .006)
    b.box('soft', (0, 0, H - .021), (W - .020, D - .020, .016), .005)                                 # rubber top with rim
    for s in (-1, 1):
        b.box('stain', (0, s * (D / 2 - .002), H - .020), (W + .010, .012, .026), .004)
        b.box('stain', (s * (W / 2 - .001), 0, H - .020), (.012, D - .014, .026), .004)
    b.rplate('glass_off', (0, -D / 2 - .0006, .535), W - .050, .770, .001, .006, 0)                     # dark gap behind the drawers
    z = z0 + .034
    for k, h in enumerate((.176, .176, .126, .095, .095, .095)):
        b.rplate('pred', (0, -D / 2 - .016, z + h / 2), W - .058, h - .007, .016, .005, .0025)
        b.box('stain', (0, -D / 2 - .022, z + h - .0145), (W - .070, .016, .008), .003)               # full length pull with a lip
        b.box('stain', (0, -D / 2 - .0285, z + h - .0205), (W - .070, .004, .018), .0015)
        plate(b, 'drawer', -.215, -D / 2 - .016, z + h / 2 - .012, .110, .022, .0018)
        if h > .15:
            for s in (-1, 1):
                b.louvers('pred', (s * .150 + .06, -D / 2 - .016, z + h / 2 - .020), .110, 3, .013, .004)
        z += h
    b.lathe('stain', (.292, -D / 2 - .001, H - .060), [(.012, 0), (.012, .004), (.009, .006), (.0085, .0045), (0, .0045)], 'y', 20, -1)
    b.box('dark', (.292, -D / 2 - .0058, H - .060), (.0022, .0006, .010), faces={'f': ('dark', None)})
    # push handle on the side, tray with a few tools on top
    x = W / 2
    b.tube('stain', [(x, -.150, H - .120), (x + .030, -.150, H - .118), (x + .046, -.140, H - .105), (x + .046, 0, H - .105), (x + .046, .140, H - .105), (x + .030, .150, H - .118), (x, .150, H - .120)], .0110, 12, 4)
    b.lathe('soft', (x + .046, 0, H - .105), [(.0125, -.095), (.0150, -.090), (.0150, .090), (.0125, .095)], 'y', 18)
    for s in (-1, 1):
        b.lathe('stain', (x, s * .150, H - .120), [(.024, 0), (.024, .003), (.016, .007)], 'x', 18)
    with b.at(-x, 0, 0, rz=-90):
        b.louvers('pred', (0, 0, .66), .200, 5, .020)
        plate(b, 'caution', 0, 0, .46, .110, .070)
    with b.at(-.140, .020, H - .008, rz=24):
        b.lathe('stain', (0, 0, .008), [(.0080, -.085), (.0080, .060), (.0150, .070), (.0150, .092), (0, .092)], 'x', 14)
        b.lathe('pteal', (0, 0, .008), [(.0060, -.170), (.0120, -.165), (.0120, -.085), (.0085, -.080)], 'x', 16)
    b.lathe('stain', (.170, .070, H - .012), [(.046, 0), (.052, .018), (.054, .022), (.050, .022), (.044, .006), (0, .006)], seg=30)   # magnetic dish
    for k in range(9 if b.hi else 0):
        a, q = k * 2.4, .010 + .0034 * k
        b.nut('nickel' if k % 2 else 'brass', (.170 + q * math.cos(a), .070 + q * math.sin(a), H - .003), .0062, .005)


# ── stored and own power ───────────────────────────────────────────────────
def ups(on):
    def f(b):
        W, D, H = .60, .80, 1.60
        yf = -D / 2
        lit = lambda m: m if on else 'glass_off'  # noqa: E731
        for sx, sy in quad(4, W / 2 - .070, D / 2 - .070):
            castor(b, sx, sy, .030, 12)
        z0 = .078
        # frame with visible posts, side covers with vents
        b.box('pblack', (0, 0, z0 + .020), (W, D, .040), .006)
        b.box('pblack', (0, 0, H - .020), (W, D, .040), .008)
        b.box('charcoal', (0, .006, (z0 + H) / 2), (W - .030, D - .030, H - z0 - .060))
        for sx, sy in quad(4, W / 2 - .020, D / 2 - .020):
            b.box('pblack', (sx, sy, (z0 + H) / 2), (.040, .040, H - z0 - .070), .005)
        for s in (-1, 1):
            with b.at(s * (W / 2 - .002), 0, 0, rz=90 * s):
                b.rplate('pblack', (0, -.002, .840), D - .100, 1.380, .012, .010, .002)
                b.louvers('pblack', (0, -.002, 1.340), .480, 10, .022)
                b.louvers('pblack', (0, -.002, .330), .480, 10, .022)
                for sx, sz in quad(4, D / 2 - .075, .665):
                    b.lathe('nickel', (sx, -.002, .840 + sz), [(.010, 0), (.010, .003), (.008, .004), (0, .004)], 'y', 14, -1)
        # screen unit
        b.rplate('pblack', (0, yf - .004, 1.440), W - .090, .210, .016, .010, .003)
        b.rplate('abs', (-.050, yf - .008, 1.440), .340, .184, .005, .008, .0015)
        q = [(-.210, yf - .0098, 1.357), (.110, yf - .0098, 1.357), (.110, yf - .0098, 1.523), (-.210, yf - .0098, 1.523)]
        b.poly('em_lcd' if on else 'glass_off', q, rect='ups_lcd')
        for k in range(3):
            b.lathe('absgrey', (.190, yf - .004, 1.500 - k * .040), [(.0130, 0), (.0130, .004), (.0105, .006), (0, .006)], 'y', 20, -1)
            b.lathe(lit(('em_green', 'em_teal', 'em_amber')[k]), (.222, yf - .004, 1.500 - k * .040), [(.0045, 0), (.0045, .001), (0, .0025)], 'y', 12, -1)
        b.lathe('pyellow', (.205, yf - .004, 1.375), [(.024, 0), (.024, .003), (.022, .004)], 'y', 26, -1)                    # emergency stop
        b.lathe('pred', (.205, yf - .008, 1.375), [(.011, 0), (.011, .010), (.019, .012), (.020, .018), (.016, .023), (0, .025)], 'y', 26, -1)
        # five battery modules on rails with bow handles, latches and charge bars
        for k in range(5):
            z = 1.245 - k * .152
            b.box('glass_off', (0, yf + .006, z), (W - .086, .010, .150))
            b.rplate('dark_alu', (0, yf - .006, z), W - .094, .140, .020, .005, .0025)
            for s in (-1, 1):
                bar_handle_v(b, s * .205, yf - .006, z, .086)
                b.lathe('nickel', (s * .243, yf - .006, z + .050), [(.0075, 0), (.0075, .008), (.006, .010), (0, .010)], 'y', 14, -1)
                b.lathe('nickel', (s * .243, yf - .006, z - .050), [(.0075, 0), (.0075, .008), (.006, .010), (0, .010)], 'y', 14, -1)
            plate(b, 'ups_mod', -.055, yf - .006, z + .040, .210, .040, .0018)
            b.rplate('abs', (-.055, yf - .0075, z - .018), .214, .044, .002, .005, .0006)
            for q in range(10):
                b.box(lit('em_teal'), (-.146 + q * .0202, yf - .0082, z - .018), (.0135, .0014, .022))
            b.lathe(lit('em_green'), (.110, yf - .006, z + .038), [(.0050, 0), (.0050, .001), (0, .003)], 'y', 12, -1)
            for q in range(3):
                b.box('dark', (.110, yf - .0064, z - .002 - q * .014), (.046, .0008, .006), faces={'f': ('dark', None)})
        # intake with hexagonal grille and two fans behind it
        z = .345
        b.rframe('pblack', (0, yf - .008, z), W - .130, .230, .016, .014, .003)
        for s in (-1, 1):
            b.rotor((s * .118, yf + .000, z), .098, 'y', -1, on, .040, 9)
        b.guard((-.118, yf - .003, z), .100, 'y', 5, 4, .0016, 'stain')
        b.guard((.118, yf - .003, z), .100, 'y', 5, 4, .0016, 'stain')
        with b.at(0, yf + .001, z, rx=90):
            b.plate_holes('pblack', 0, 0, 0, [(s * .118, 0, .100, .235, .230) for s in (-1, 1)], seg=32)
        plate(b, 'volt2', -.205, yf - .0002, .170, .060, .060)
        plate(b, 'rating', -.105, yf - .0002, .170, .105, .060)
        plate(b, 'qr', .215, yf - .0002, .170, .052, .052, .0018)
        b.box(lit('em_teal'), (0, yf - .0012, 1.568), (W - .120, .003, .007))
        # cables leave through the roof
        for k, x in enumerate((-.16, -.08, 0, .08, .16)):
            b.gland((x, D / 2 - .110, H), .017, 'z', 1, 'abs', 'hose' if k % 2 == 0 else None, .012)
        b.lathe('stain', (-.22, -.28, H), [(.010, 0), (.010, .010)], seg=14)
        for sx, sy in quad(4, W / 2 - .060, D / 2 - .060):
            b.torus('stain', (sx, sy, H + .016), .012, .0036, 'x', 18, 7)                             # lifting eyes
            b.cyl('stain', (sx, sy, H + .003), .009, .006, 'z', 12)
    return f


def bar_handle_v(b, x, y, z, h, out=.026, r=.005):
    b.tube('stain', [(x, y, z - h / 2), (x, y - out * .75, z - h / 2), (x, y - out, z - h / 2 + out * .4), (x, y - out, z + h / 2 - out * .4), (x, y - out * .75, z + h / 2), (x, y, z + h / 2)], r, 9, 3)


# ── immersion cooling ──────────────────────────────────────────────────────
def tank(b):
    W, D, H, t = 1.70, .78, 1.04, .035
    yf = -D / 2
    for sx, sy in quad(4, W / 2 - .08, D / 2 - .08):
        foot(b, sx, sy, .050, .040)
    b.box('pblack', (0, 0, .065), (W, D, .050), .008)
    # walls: back, sides, front with a window
    b.box('pblack', (0, D / 2 - t / 2, H / 2 + .02), (W, t, H - .08), .004)
    for s in (-1, 1):
        b.box('pblack', (s * (W / 2 - t / 2), 0, H / 2 + .02), (t, D, H - .08), .006)
        with b.at(s * W / 2, 0, 0, rz=90 * s):                                                   # pressed side field with vents and light line
            b.rplate('dark_alu', (0, -.003, .560), D - .120, .740, .004, .016, .002)
            b.box('em_teal', (-.255, -.0038, .560), (.006, .002, .600))
            for sx, sz in quad(4, D / 2 - .085, .345):
                b.screw((sx, -.003, .560 + sz), .006)
            b.tube('stain', [(-.110, -.003, .700), (-.110, -.032, .700), (-.090, -.040, .700), (.090, -.040, .700), (.110, -.032, .700), (.110, -.003, .700)], .0075, 10, 3)
            for q in (-.110, .110):
                b.lathe('stain', (q, -.003, .700), [(.017, 0), (.017, .003), (.011, .006)], 'y', 16, -1)
    b.box('pblack', (0, yf + t / 2, .17), (W - .01, t, .17), .004)
    b.box('pblack', (0, yf + t / 2, H - .055), (W - .01, t, .09), .004)
    for s in (-1, 1):
        b.box('pblack', (s * (W / 2 - .05), yf + t / 2, H / 2 + .02), (.10, t, H - .16))
    z0, z1, x = .255, H - .10, W / 2 - .10
    q = [(-x, yf + .012, z0), (x, yf + .012, z0), (x, yf + .012, z1), (-x, yf + .012, z1)]
    uv = [(0, 1), (1, 1), (1, 0), (0, 0)]
    b.poly('glass', q, uv)
    b.poly('glass', [(p[0], p[1] + .012, p[2]) for p in q[::-1]], uv)
    # clamped window frame: stainless bezel, gasket, a bolt every hand's width
    zc, wh = (z0 + z1) / 2, z1 - z0
    b.rframe('stain', (0, yf - .008, zc), 2 * x - .006, wh - .006, .030, .012, .002)
    b.rframe('soft', (0, yf + .003, zc), 2 * x - .016, wh - .016, .010, .008, .002)
    for k in range(15):
        for s in (-1, 1):
            b.nut('nickel', (-x + k * 2 * x / 14, yf - .011, zc + s * (wh / 2 + .012)), .0078, .006, 'y')
    for k in range(1, 6):
        for s in (-1, 1):
            b.nut('nickel', (s * (x + .012), yf - .011, z0 + k * wh / 6), .0078, .006, 'y')
    # rim with an overflow gutter, two hinged lid halves folded back would hide the cards: only the hinges stay
    for s in (-1, 1):
        b.box('stain', (0, s * (D / 2 - .022), H - .004), (W + .012, .056, .024), .005)
        b.box('stain', (s * (W / 2 - .022), 0, H - .004), (.056, D - .060, .024), .005)
        b.box('soft', (0, s * (D / 2 - .026), H + .0095), (W - .060, .010, .005), .002)
        b.box('soft', (s * (W / 2 - .026), 0, H + .0095), (.010, D - .060, .005), .002)
    for k in range(4):
        with b.at(-.60 + k * .40, D / 2 + .004, H - .004, ry=90):
            hinge(b, 0, 0, 0, .110)
    # card rail and base tray
    b.box('dark_alu', (0, T_GPU[1], T_GPU[2] - .022), (W - .08, .05, .020), .002)
    for y in (-.15, .13):
        b.box('dark_alu', (0, y, T_GPU[2] - .060), (W - .08, .022, .022), .002)
    b.box('dark_alu', (0, 0, .094), (W - .08, D - .08, .008))
    # screen and labels on the sill, level glass, drain valve
    b.rplate('stain', (-.560, yf - .006, .160), .230, .110, .006, .008, .002)
    b.rplate('abs', (-.560, yf - .0085, .160), .204, .096, .003, .006, .001)
    b.poly('em_lcd', [(-.655, yf - .0102, .1165), (-.465, yf - .0102, .1165), (-.465, yf - .0102, .2035), (-.655, yf - .0102, .2035)], rect='tank_lcd')
    for k in range(3):
        b.lathe('stain', (-.395 + k * .044, yf, .160), [(.015, 0), (.015, .004), (.012, .008), (0, .008)], 'y', 20, -1)
        b.torus(('em_green', 'em_teal', 'glass_off')[k], (-.395 + k * .044, yf - .0045, .160), .0165, .0018, 'y', 22, 6)
    plate(b, 'rating', -.140, yf, .160, .150, .086)
    plate(b, 'caution', .060, yf, .160, .130, .082)
    plate(b, 'tank_lbl', W / 2 - .050, yf - .0002, .640, .070, .153, .0012)
    plate(b, 'volt2', -W / 2 + .050, yf - .0002, .640, .060, .060)
    b.nut('brass', (.440, yf - .010, .150), .026, .020, 'y')
    b.lathe('brass', (.440, yf - .018, .150), [(.017, 0), (.017, .030), (.020, .034), (.020, .050), (.013, .052), (.013, .046), (0, .046)], 'y', 22, -1)
    b.box('pred', (.440, yf - .040, .182), (.012, .012, .036), .003)
    b.box('pred', (.468, yf - .040, .202), (.068, .012, .010), .003)
    # fluid connections at the back: flanges, elbows, thermometer pockets
    for s, lbl in ((-1, 'flow_in'), (1, 'flow_out')):
        x = s * (W / 2 - .16)
        b.lathe('stain', (x, D / 2 - .002, .24), [(.062, 0), (.062, .010), (.036, .012), (.036, .020)], 'y', 28)
        for k in range(6):
            a = math.pi / 3 * k
            b.nut('nickel', (x + .049 * math.cos(a), D / 2 + .011, .24 + .049 * math.sin(a)), .0075, .006, 'y')
        with b.at(x, D / 2 - .001, .360, rz=180):
            plate(b, lbl, 0, 0, 0, .130, .058, .0018)


def fluid(b):
    """The liquid body: surface and front face. The scripts lay a moving bubble texture over it."""
    W, D = 1.70 - .072, .78 - .072
    z, y = FLUID_Z, -.78 / 2 + .026
    b.poly('fluid', [(-W / 2, y, z), (W / 2, y, z), (W / 2, D / 2, z), (-W / 2, D / 2, z)], [(0, 1), (2, 1), (2, 0), (0, 0)])
    b.poly('fluid', [(-W / 2, y, .10), (W / 2, y, .10), (W / 2, y, z), (-W / 2, y, z)], [(0, 1), (2, 1), (2, 0), (0, 0)])


def dry_cooler(on):
    def f(b):
        W, D, H = 1.86, .92, 1.20
        z0, z1 = .27, H - .020
        for sx, sy in quad(4, W / 2 - .05, D / 2 - .05):
            b.box('galv', (sx, sy, .140), (.060, .060, .270), .003)
            b.box('galv', (sx, sy, .006), (.130, .130, .012), .003)
            b.box('soft', (sx, sy, .016), (.090, .090, .010), .003)
            for q in (-.045, .045):
                b.nut('nickel', (sx + q, sy + q, .017), .011, .010)
        for s in (-1, 1):
            b.box('galv', (0, s * (D / 2 - .05), .200), (W - .16, .040, .040), .002)
        b.box('pgrey', (0, 0, z0 + .015), (W, D, .040), .006)
        # coil: fin block between end plates, copper bends on the outside
        for s in (-1, 1):
            y = s * (D / 2 - .058)
            b.box('fins', (0, y, .690), (W - .150, .090, .700))
            for z in (z0 + .052, 1.052):
                b.box('pgrey', (0, s * (D / 2 - .010), z), (W - .10, .020, .036), .003)
            for k in range(1, 4):
                b.box('pgrey', (-W / 2 + k * W / 4, s * (D / 2 - .008), .690), (.022, .014, .720), .003)
        for s in (-1, 1):
            x = s * (W / 2 - .042)
            b.box('pgrey', (x, 0, .690), (.076, D, .800), .006)
        for k in range(8 if b.mid else 0):                                                   # return bends on the connection side
            for sy in (-1, 1):
                z = .400 + k * .078
                y = sy * (D / 2 - .058)
                b.tube('copper', [(W / 2 - .004, y - .020, z), (W / 2 + .010, y - .020, z), (W / 2 + .018, y - .012, z + .010), (W / 2 + .020, y, z + .019), (W / 2 + .018, y + .012, z + .029), (W / 2 + .010, y + .020, z + .038), (W / 2 - .004, y + .020, z + .038)], .0065, 8, 3)
        # fan deck: two shrouds with bell mouths, rotors, domed guards
        r = .372
        with b.at(0, 0, z1):
            b.plate_holes('pgrey', 0, 0, 0, [(s * W / 4, 0, r + .010, W / 2, D) for s in (-1, 1)], seg=44)
        for s in (-1, 1):
            b.box('pgrey', (0, s * (D / 2 - .006), z1 - .055), (W, .012, .110), .003)
            b.box('pgrey', (s * (W / 2 - .006), 0, z1 - .055), (.012, D, .110), .003)
            c = (s * W / 4, 0, z1)
            b.lathe('stain', c, [(r, -.050), (r, -.004), (r + .004, .008), (r + .012, .014), (r + .022, .012), (r + .026, .004), (r + .026, 0)], 'z', 46)
            b.rotor((c[0], 0, z1 + .004), r, 'z', 1, on, .125, 7)
            b.guard((c[0], 0, z1 + .010), r + .012, 'z', 9, 6, .0026, 'stain', .012, 1)
            for k in range(6):
                a = math.pi / 3 * k + math.pi / 6
                b.box('stain', (c[0] + math.cos(a) * (r + .022), math.sin(a) * (r + .022), z1 + .010), (.024, .024, .010), .003)
                b.screw((c[0] + math.cos(a) * (r + .022), math.sin(a) * (r + .022), z1 + .015), .006, 'z', 1)
        for sx in (-W / 2 + .035, 0, W / 2 - .035):
            for sy in (-1, 1):
                b.screw((sx, sy * (D / 2 - .030), z1), .008, 'z', 1)
        # pipe connections with valves, flow labels
        for s, lbl in ((-1, 'flow_in'), (1, 'flow_out')):
            y = s * .235
            b.lathe('copper', (W / 2 - .004, y, .370), [(.030, 0), (.030, .034)], 'x', 22)
            b.lathe('stain', (W / 2 + .024, y, .370), [(.048, 0), (.048, .012), (.030, .014), (.030, .020)], 'x', 26)
            for k in range(4):
                a = math.pi / 2 * k + .78
                b.nut('nickel', (W / 2 + .038, y + .038 * math.cos(a), .370 + .038 * math.sin(a)), .007, .006, 'x')
            side(b, 'atlas2', lbl, W / 2 - .0030, y, .300, .110, .0495, 1)
        # control box with isolator and conduit
        x = -W / 2 + .330
        b.rplate('pblack', (x, -D / 2 - .034, .760), .360, .270, .044, .010, .003)
        seam(b, x, -D / 2 - .0342, .760, .330, .240, .008)
        b.rplate('pblack', (x, -D / 2 - .0375, .760), .328, .238, .004, .008, .0015)
        b.box('em_teal' if on else 'glass_off', (x, -D / 2 - .0385, .858), (.240, .002, .006))
        plate(b, 'volt2', x - .110, -D / 2 - .0375, .770, .060, .060)
        plate(b, 'rating', x - .080, -D / 2 - .0375, .690, .120, .068)
        b.lathe('pyellow', (x + .085, -D / 2 - .0375, .760), [(.044, 0), (.044, .003), (.041, .005)], 'y', 28, -1)
        b.lathe('pred', (x + .085, -D / 2 - .0425, .760), [(.025, 0), (.025, .009), (.021, .013), (0, .013)], 'y', 24, -1)
        b.box('pred', (x + .085, -D / 2 - .0600, .760), (.014, .016, .062), .004)
        for q in (-.10, 0, .10):
            b.gland((x + q, -D / 2 - .012, .625), .013, 'z', -1, 'abs')
            b.tube('hose', [(x + q, -D / 2 - .012, .612), (x + q, -D / 2 - .010, .52), (x + q * .8, -D / 2 + .000, .42), (x + q * .7, -D / 2 + .012, .330)], .0085, 9, 3)
        plate(b, 'caution', W / 2 - .30, -D / 2 - .0030, 1.052 + .062, .110, .0697)
    return f


# ── signals and hand tools ─────────────────────────────────────────────────
def beacon(m):
    def f(b):
        b.lathe('pblack', (0, 0, 0), [(.062, 0), (.064, .003), (.064, .016), (.058, .022), (.046, .024), (.046, .070), (.050, .074), (.050, .086)], seg=34)
        for k in range(3):
            a = 2.1 * k + .4
            b.screw((.0555 * math.cos(a), .0555 * math.sin(a), .0226), .0042, 'z', 1)
        # ribbed lens: a stack of rings, with a rounded top
        ribs = [(.043, .086)]
        for k in range(9):
            z = .090 + k * .0112
            ribs += [(.0440, z), (.0462, z + .0036), (.0462, z + .0056), (.0440, z + .0092)]
        b.lathe(m or 'glass_off', (0, 0, 0), ribs + [(.0440, .196), (.0415, .207), (.0340, .215)], seg=34, hard=30)
        for k in range(4):                                       # guard wires
            a = math.pi / 2 * k + math.pi / 4
            c, s = math.cos(a), math.sin(a)
            b.tube('stain', [(.053 * c, .053 * s, .078), (.054 * c, .054 * s, .150), (.052 * c, .052 * s, .205), (.036 * c, .036 * s, .228), (0, 0, .236)], .0021, 6, 4)
        b.torus('stain', (0, 0, .146), .0545, .0020, 'z', 34, 6)
        b.lathe('pblack', (0, 0, .212), [(.036, 0), (.036, .004), (.030, .012), (0, .016)], seg=26)
    return f


def tablet(b):
    b.rplate('pblack', (0, -.0065, 0), .262, .178, .0135, .016, .003, 7, back=True)
    b.rplate('glass_off', (0, -.0072, 0), .248, .164, .001, .010, .0003, 6)
    b.poly('em_lcd', [(-.1160, -.0088, -.0740), (.1160, -.0088, -.0740), (.1160, -.0088, .0740), (-.1160, -.0088, .0740)], rect='tablet')
    for sx, sz in quad(4, .121, .079):                           # rubber bumpers on the corners
        b.box('pyellow', (sx, 0, sz), (.030, .021, .030), .008)
    for s in (-1, 1):
        b.box('soft', (s * .1325, .0002, 0), (.006, .017, .100), .0025)
        for k in range(7 if b.hi else 0):
            b.box('soft', (s * .1360, .0002, -.036 + k * .012), (.0025, .014, .005), .001)
    b.lathe('glass_off', (0, -.0072, .0790), [(.0022, 0), (.0022, .0004), (0, .0005)], 'y', 12, -1)
    for k in range(3):
        b.box('absgrey', (-.030 + k * .030, 0, .0902), (.020, .006, .003), .001)


def wand(b):
    """Thermal camera on a pistol grip. Origin in the grip, looks along +Y."""
    with b.at(0, -.010, 0, rx=12):
        b.box('soft', (0, 0, -.008), (.034, .044, .128), .011)
        for k in range(6 if b.hi else 0):
            for s in (-1, 1):
                b.box('soft', (s * .0172, 0, -.052 + k * .014), (.0018, .032, .006), .0008)
        b.box('pyellow', (0, 0, -.074), (.036, .047, .010), .004)
        b.torus('stain', (0, -.004, -.086), .008, .0016, 'x', 16, 6)
    b.box('pyellow', (0, .026, .087), (.076, .140, .066), .013)
    b.box('soft', (0, .026, .087), (.078, .060, .068), .013)
    b.box('soft', (0, .100, .087), (.070, .026, .064), .010)
    b.lathe('pblack', (0, .108, .093), [(.026, 0), (.026, .010), (.023, .016), (.019, .017), (.017, .010)], 'y', 28)
    b.lathe('glass_off', (0, .112, .093), [(.0172, 0), (.0150, .0045), (.0090, .0070), (0, .0078)], 'y', 24)
    b.lathe('em_red', (.022, .112, .067), [(.0035, 0), (.0035, .002), (0, .003)], 'y', 12)
    b.box('pred', (0, .020, .040), (.013, .016, .026), .005)
    b.rplate('pblack', (0, -.0455, .087), .066, .056, .006, .006, .0015, 6)
    b.poly('em_lcd', [(-.0290, -.0471, .0655), (.0290, -.0471, .0655), (.0290, -.0471, .1090), (-.0290, -.0471, .1090)], rect='wand')
    for k in range(3):
        b.lathe('absgrey', (-.016 + k * .016, -.0455, .0560), [(.0045, 0), (.0045, .0015), (0, .0022)], 'y', 12, -1)


def meter(b):
    b.rplate('pyellow', (0, -.0150, 0), .092, .180, .032, .016, .005, 7, back=True)
    b.rplate('pblack', (0, -.0172, 0), .076, .162, .004, .010, .0015, 6)
    b.rplate('stain', (0, -.0178, .0540), .068, .036, .001, .004, .0003)
    b.poly('em_lcd', [(-.0310, -.0194, .0400), (.0310, -.0194, .0400), (.0310, -.0194, .0680), (-.0310, -.0194, .0680)], rect='meter_lcd')
    for k in range(4):
        b.box('pyellow' if k == 3 else 'absgrey', (-.0240 + k * .0160, -.0182, .0270), (.0110, .0026, .0060), .001)
    b.disc('atlas2', (0, -.0187, -.0140), .0305, 'y', -1, 32, 'meter_dial')
    with b.at(0, -.0172, -.0140, ry=-45):
        b.lathe('pblack', (0, 0, 0), [(.0150, 0), (.0160, .002), (.0150, .007), (.0130, .008), (0, .008)], 'y', 28, -1)
        b.box('pblack', (0, -.0095, 0), (.0070, .006, .0290), .002)
        b.box('atlas2', (0, -.0127, .0100), (.0018, .0006, .0070), faces={'f': ('atlas2', 'c_white')})
    for k, (m, c) in enumerate((('pblack', 'c_black'), ('pred', 'c_red'), ('pyellow', 'c_yellow'))):
        x = -.0240 + k * .0240
        b.lathe(m, (x, -.0172, -.0640), [(.0085, 0), (.0085, .003), (.0065, .004), (.0045, .004), (.0045, .001)], 'y', 18, -1)
        if k < 2:
            s = k - .5
            b.lathe(m, (x, -.0190, -.0640), [(.0040, 0), (.0060, .004), (.0060, .020), (.0040, .026)], 'y', 14, -1)
            b.tube('atlas2', [(x, -.0440, -.0640), (x + s * .012, -.0560, -.0680), (x + s * .040, -.0600, -.0900), (x + s * .080, -.0500, -.1180), (x + s * .120, -.0380, -.1420)], .0026, 7, 4, caps=True, rect=c)
    for s in (-1, 1):
        for k in range(7 if b.hi else 0):
            b.box('soft', (s * .0462, .0005, -.036 + k * .011), (.0024, .022, .0055), .001)


def probe(b):
    """Test lead tip, origin at the point, grip along +Z."""
    b.lathe('nickel', (0, 0, 0), [(0, 0), (.0008, .002), (.0011, .010), (.0011, .024)], seg=10)
    b.lathe('pred', (0, 0, .022), [(.0018, 0), (.0040, .005), (.0095, .0055), (.0095, .008), (.0050, .0085), (.0056, .020), (.0050, .030), (.0060, .050), (.0052, .080), (.0036, .095)], seg=18)
    for k in range(6 if b.hi else 0):
        b.torus('pred', (0, 0, .046 + k * .0055), .0058, .0008, 'z', 16, 5)
    b.tube('atlas2', [(0, 0, .116), (0, .002, .135), (.004, .008, .158), (.012, .014, .176)], .0024, 7, 4, caps=True, rect='c_red')


def paste(b):
    """Syringe with thermal compound, origin at the nozzle, body along +Z."""
    b.lathe('pteal', (0, 0, 0), [(.0009, 0), (.0014, .001), (.0026, .014), (.0052, .016), (.0052, .020)], seg=14)
    b.lathe('absgrey', (0, 0, .020), [(.0046, 0), (.0086, .004), (.0090, .008), (.0090, .068)], seg=24)
    b.box('absgrey', (0, 0, .0895), (.036, .017, .003), .0014)
    n = b.seg(12)                                                # printed label round the barrel
    u0, v0, u1, v1 = b.atlas['paste']
    for k in range(n):
        a0, a1 = (-1.25 + 2.5 * (k + q) / n for q in (0, 1))
        d = [(math.sin(a), -math.cos(a), 0) for a in (a0, a1)]
        U = [u0 + (u1 - u0) * (k + q) / n for q in (0, 1)]
        b.poly('atlas2', [(d[0][0] * .0095, d[0][1] * .0095, .034), (d[1][0] * .0095, d[1][1] * .0095, .034), (d[1][0] * .0095, d[1][1] * .0095, .078), (d[0][0] * .0095, d[0][1] * .0095, .078)],
               [(U[0], v1), (U[1], v1), (U[1], v0), (U[0], v0)], [d[0], d[1], d[1], d[0]])
    b.box('abs', (0, 0, .110), (.0080, .0022, .040), .0006)
    b.box('abs', (0, 0, .110), (.0022, .0080, .040), .0006)
    b.lathe('abs', (0, 0, .129), [(.0085, 0), (.0108, .0008), (.0108, .0030), (.0090, .0042), (0, .0044)], seg=22)


def air_can(b):
    r = .033
    b.lathe('stain', (0, 0, 0), [(r * .72, .004), (r * .90, 0), (r + .001, .002), (r + .001, .006), (r, .008)], seg=32)
    b.lathe('stain', (0, 0, .160), [(r, 0), (r + .001, .002), (r + .001, .006), (r * .92, .010), (r * .72, .021), (r * .52, .027), (r * .52, .031), (0, .031)], seg=32)
    n = b.seg(32)
    u0, v0, u1, v1 = b.atlas['aircan']
    for k in range(n):                                           # the print runs once around, front in the middle
        a0, a1 = (-math.pi + 2 * math.pi * (k + q) / n for q in (0, 1))
        d = [(math.sin(a), -math.cos(a), 0) for a in (a0, a1)]
        lab = lambda q: min(max((q - .5) * 2.1 + .5, 0), 1)  # noqa: E731
        U = [u0 + (u1 - u0) * lab((k + q) / n) for q in (0, 1)]
        b.poly('atlas2', [(d[0][0] * r, d[0][1] * r, .008), (d[1][0] * r, d[1][1] * r, .008), (d[1][0] * r, d[1][1] * r, .160), (d[0][0] * r, d[0][1] * r, .160)], [(U[0], v1), (U[1], v1), (U[1], v0), (U[0], v0)], [d[0], d[1], d[1], d[0]])
    b.lathe('pblack', (0, 0, .189), [(.0165, 0), (.0165, .014), (.0150, .018)], seg=24)
    b.box('pblack', (0, -.004, .212), (.0200, .034, .018), .005)
    b.box('pred', (0, .010, .2195), (.0150, .020, .008), .003)
    b.lathe('pblack', (0, -.018, .212), [(.0050, 0), (.0050, .008), (.0032, .010)], 'y', 14, -1)
    b.tube('pred', [(0, -.026, .212), (0, -.080, .2125), (0, -.130, .2110)], .0017, 7, 3, caps=True)


def dust(g):
    """Thin dirt layer over trays, rails and card fronts. The scripts fade it in with the running hours."""
    def f(b):
        W, D = RACK_W - .10, RACK_D - .10
        z = [.118] + [BAY + t * TIER + .032 for t in range(RACK_TIERS[g])]
        for h in z:
            b.poly('dust', [(-W / 2, -D / 2, h), (W / 2, -D / 2, h), (W / 2, D / 2, h), (-W / 2, D / 2, h)])
        for t in range(RACK_TIERS[g]):
            z0 = BAY + t * TIER + .040
            b.poly('dust', [(-W / 2, -.208, z0), (W / 2, -.208, z0), (W / 2, -.208, z0 + .15), (-W / 2, -.208, z0 + .15)])
            b.poly('dust', [(-W / 2, -.208, z0 + .152), (W / 2, -.208, z0 + .152), (W / 2, .11, z0 + .152), (-W / 2, .11, z0 + .152)])
    return f


def _solid(n):
    w, d, h = GEAR[n]
    y = -d / 2 if n in WALL or n == 'nz_breaker_box' else 0
    return one((0, y, h / 2), (w, d, h))


TXD = 'nayzeee_cryptomining_gear_txd'
FLOOR, HANG = dict(ground=True, sub=.10, txd=TXD), dict(wall=True, sub=.08, txd=TXD)
HAND = dict(txd=TXD)

prop('nz_breaker_box', breaker_box, _solid('nz_breaker_box'), HOLLOW, 60, **HANG)
prop('nz_breaker_door', breaker_door, None, lod=60, sub=.10, txd=TXD)
prop('nz_breaker_lever', breaker_lever, None, lod=30, **HAND)
prop('nz_breaker_toggle', breaker_toggle, None, lod=20, **HAND)
for n_, m_ in (('green', 'em_green'), ('red', 'em_red')):
    prop('nz_breaker_led_' + n_, breaker_led(m_), None, lod=30, **HAND)
prop('nz_cable_ramp', cable_ramp, _solid('nz_cable_ramp'), PLASTIC, 50, **FLOOR)
prop('nz_cable_bundle', cable_bundle, None, lod=50, **FLOOR)
prop('nz_riser_cable', riser, None, lod=15, **HAND)
prop('nz_thermostat', thermostat, None, lod=25, wall=True, txd=TXD)
prop('nz_co2_canister', co2, _solid('nz_co2_canister'), HOLLOW, 60, **HANG)
prop('nz_repair_bench', repair_bench, [((0, 0, .45), (1.60, .75, .90)), ((0, .33, 1.16), (1.60, .10, .60))], HOLLOW, 80, **FLOOR)
prop('nz_parts_crate', parts_crate, _solid('nz_parts_crate'), PLASTIC, 70, **FLOOR)
prop('nz_tool_chest', tool_chest, _solid('nz_tool_chest'), HOLLOW, 70, **FLOOR)
prop('nz_tank_12', tank, [((0, 0, .06), (1.70, .78, .10))] + [((s * .83, 0, .54), (.04, .78, 1.0)) for s in (-1, 1)] + [((0, s * .37, .54), (1.70, .04, 1.0)) for s in (-1, 1)], HOLLOW, 90, tank_bones(), **FLOOR)
prop('nz_tank_fluid', fluid, None, lod=60, **HAND)
for on in (False, True):
    s_ = '_on' if on else ''
    prop('nz_exhaust_fan' + s_, exhaust_fan(on), _solid('nz_exhaust_fan'), HOLLOW, 80, **HANG)
    prop('nz_solar_inverter' + s_, solar(on), _solid('nz_solar_inverter'), HOLLOW, 60, **HANG)
    prop('nz_ups_bank' + s_, ups(on), _solid('nz_ups_bank'), HOLLOW, 80, **FLOOR)
    prop('nz_dry_cooler' + s_, dry_cooler(on), _solid('nz_dry_cooler'), HOLLOW, 90, **FLOOR)
for n_, m_ in (('off', None), ('green', 'em_green'), ('amber', 'em_amber'), ('red', 'em_red')):
    prop('nz_beacon_' + n_, beacon(m_ and m_.replace('em_', 'lens_')), None, lod=70, **HAND)
for n_, fn_ in (('nz_diag_tablet', tablet), ('nz_thermal_wand', wand), ('nz_multimeter', meter), ('nz_meter_probe', probe), ('nz_paste_syringe', paste), ('nz_air_can', air_can)):
    prop(n_, fn_, one((0, 0, .05), (.06, .06, .10)), PLASTIC, 25, **HAND)
for g_ in (10, 20, 30):
    prop('nz_dust_%d' % g_, dust(g_), None, lod=45, **HAND)
