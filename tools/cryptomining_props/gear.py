"""Version 2 equipment: breaker panel, service tools, repair bench, power storage, immersion cooling.
Floor pieces have their origin at the bottom centre. Wall pieces have it at the bottom centre of the
back plate, so they sit flush when the origin lies on the wall. The working side faces -Y."""
import math

import numpy as np

from props import (BAY, CLIPS_AT, COOLER_AT, CPU_AT, HARD, HOLLOW, LATCH_AT, M2_AT, PLASTIC, RACK_D, RACK_TIERS, RACK_W, RAM_AT, SCREW_Z, SCREWS, TIER, _tube, one, prop)

GEAR = {  # name -> footprint and height used by the placement rules
    'nz_breaker_box': (.64, .15, .96), 'nz_cable_ramp': (1.0, .32, .065), 'nz_cable_bundle': (1.2, .20, .08), 'nz_exhaust_fan': (.96, .24, .96),
    'nz_thermostat': (.13, .035, .13), 'nz_co2_canister': (.36, .36, 1.42), 'nz_repair_bench': (1.60, .76, 1.42), 'nz_parts_crate': (.60, .42, .34),
    'nz_tool_chest': (.72, .48, 1.0), 'nz_ups_bank': (.62, .82, 1.62), 'nz_solar_inverter': (.50, .21, .68), 'nz_tank_12': (1.72, .80, 1.08),
    'nz_dry_cooler': (1.90, .96, 1.22),
}
WALL = {'nz_exhaust_fan': 2.05, 'nz_thermostat': 1.45, 'nz_co2_canister': .35, 'nz_solar_inverter': 1.25}     # mounting height
BREAKER = dict(door=(-.30, -.142, .02), lever=(-.165, -.085, .60), toggles=[(.232, -.082, .795 - k * .0815) for k in range(9)], z=1.10)      # the lever stands at 8 degrees when on and hangs at 172 when off: clear of the closed door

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


def _face(b, mat, rect, x, y, z, w, h):
    """Decal on a face that looks towards -Y."""
    b.poly(mat, [(x - w / 2, y, z - h / 2), (x + w / 2, y, z - h / 2), (x + w / 2, y, z + h / 2), (x - w / 2, y, z + h / 2)], rect=rect)


def _legs(b, w, d, h=.05, mat='rubber'):
    for sx in (-1, 1):
        for sy in (-1, 1):
            b.cyl(mat, (sx * (w / 2 - .06), sy * (d / 2 - .06), h / 2), .026, h, 'z', 12)


# ── breaker panel ──────────────────────────────────────────────────────────
def breaker_box(b):
    W, D, H = .62, .14, .94
    b.box('grey', (0, -.006, H / 2 + .01), (W, .012, H))
    for s in (-1, 1):
        b.box('grey', (s * (W / 2 - .008), -D / 2, H / 2 + .01), (.016, D, H), .003)
        b.box('grey', (0, -D / 2, H / 2 + .01 + s * (H / 2 - .008)), (W, D, .016), .003)
    b.box('dark_alu', (0, -.030, H / 2 + .01), (W - .034, .040, H - .034))                  # dead front
    f = -.0518
    _face(b, 'atlas2', 'main_lbl', -.095, f, .885, .34, .073)
    _face(b, 'atlas2', 'sub_lbl', .055, f, .470, .325, .735)
    _face(b, 'atlas2', 'volt2', -.205, f, .20, .11, .11)
    b.box('black_alu', (-.165, -.056, .60), (.12, .014, .30), .004)                       # lever plate
    b.box('plastic', (-.165, -.0635, .60), (.026, .003, .22))
    for z, m in ((.72, 'em_green'), (.48, 'red')):
        b.box('nickel', (-.225, -.0645, z), (.012, .003, .012))
        b.box(m if m == 'red' else 'teal', (-.225, -.0665, z), (.008, .002, .008))
    for _, _, z in BREAKER['toggles']:
        b.box('plastic', (.232, -.058, z), (.052, .016, .060), .003)
    for x in (-.18, -.06, .06, .18):
        b.cyl('steel', (x, -.07, H + .018), .020, .030, 'z', 12)
    b.box('em_teal', (.255, -.0515, .885), (.018, .002, .018))


def breaker_door(b):
    """Origin on the hinge, closed when it lies along +X."""
    W, H = .605, .925
    b.box('grey', (W / 2, -.006, H / 2), (W, .012, H), .004)
    b.box('grey', (W / 2, .002, H / 2), (W - .05, .008, H - .05), skip='f')
    _face(b, 'atlas2', 'volt2', W / 2, -.0125, H * .66, .15, .15)
    b.box('black_alu', (W - .05, -.016, H / 2), (.03, .010, .11), .004)
    b.cyl('nickel', (W - .05, -.024, H / 2 + .02), .009, .010, 'y', 12)
    for z in (.12, H - .12):
        b.cyl('nickel', (0, -.004, z), .008, .09, 'z', 10)


def breaker_lever(b):
    """Origin on the pivot, arm along +Z."""
    b.cyl('nickel', (0, 0, 0), .017, .070, 'x', 16)
    for s in (-1, 1):
        b.box('steel', (s * .026, 0, .055), (.008, .020, .12), .003)
    b.cyl('red', (0, 0, .125), .017, .095, 'x', 18)
    for s in (-1, 1):
        b.cyl('black_alu', (s * .050, 0, .125), .019, .006, 'x', 18)


def breaker_toggle(b):
    b.box('plastic', (0, -.004, 0), (.024, .014, .018), .003)
    b.box('black_alu', (0, -.018, .003), (.016, .022, .010), .003)
    b.box('red', (0, -.0295, .003), (.012, .0016, .006))


# ── cables on the floor ────────────────────────────────────────────────────
def cable_ramp(b):
    W, D, H = GEAR['nz_cable_ramp']
    pr = [(-D / 2, .004), (D / 2, .004), (D / 2, .010), (.075, H), (-.075, H), (-D / 2, .010)]
    for (y0, z0), (y1, z1), m in ((pr[5], pr[4], 'rubber'), (pr[4], pr[3], 'safety'), (pr[3], pr[2], 'rubber')):
        b.poly(m, [(-W / 2, y0, z0), (W / 2, y0, z0), (W / 2, y1, z1), (-W / 2, y1, z1)])
    for s in (-1, 1):
        q = [(s * W / 2, y, z) for y, z in pr]
        b.poly('rubber', q if s > 0 else q[::-1])
    for s in (-1, 1):
        q = [(-W / 2, s * D / 2, .0), (W / 2, s * D / 2, .0), (W / 2, s * D / 2, .010), (-W / 2, s * D / 2, .010)]
        b.poly('rubber', q if s < 0 else q[::-1])
    if b.hi:
        for k in range(9):
            for s in (-1, 1):
                b.box('safety', (-W / 2 + .06 + k * .11, s * .115, .042), (.05, .06, .006), .002)
    for s in (-1, 1):
        for y in (-.045, 0, .045):
            b.cyl('cable', (s * (W / 2 + .02), y, .026), .017, .05, 'x', 10)


def cable_bundle(b):
    for k, (y, z, r) in enumerate(((-.060, .020, .019), (-.020, .021, .020), (.020, .019, .018), (.058, .020, .019), (-.040, .052, .017), (.001, .054, .018), (.040, .052, .017))):
        b.cyl('cable' if k != 3 else 'red', (0, y, z), r, 1.2, 'x', 12)
    for x in (-.45, -.15, .15, .45):
        b.box('plastic', (x, 0, .038), (.022, .17, .078), .012)


def riser(b):
    """Slot connector with its ribbon, origin where the card plugs in."""
    b.box('plastic', (0, 0, -.006), (.018, .120, .012), .002)
    b.box('gold', (0, 0, .0004), (.006, .100, .001), skip='d')
    p = [(0, -.012), (.030, -.030), (.048, -.075), (.050, -.150)]
    for (x0, z0), (x1, z1) in zip(p, p[1:]):
        q = [(x0, -.045, z0), (x1, -.045, z1), (x1, .045, z1), (x0, .045, z0)]
        b.poly('cable', q)
        b.poly('cable', q[::-1])
    b.box('plastic', (.050, 0, -.158), (.016, .100, .018), .002)


# ── wall equipment ─────────────────────────────────────────────────────────
def exhaust_fan(on):
    def f(b):
        W, D, H = GEAR['nz_exhaust_fan']
        r = .40
        b.box('grey', (0, -.015, H / 2), (W, .03, H), .004)
        with b.at(0, -.20, H / 2, rx=90):
            b.plate_holes('grey', 0, 0, 0, [(0, 0, r, W, H)], seg=36)
        for s in (-1, 1):
            b.box('grey', (s * (W / 2 - .006), -.115, H / 2), (.012, .17, H))
            b.box('grey', (0, -.115, H / 2 + s * (H / 2 - .006)), (W, .17, .012))
        b.fan((0, -.20, H / 2), r, 'y', -1, on, depth=.13, blades=7)
        if b.hi:
            for q in (.30, .52, .74, .97):
                b.ring('nickel', (0, -.215, H / 2), r * q - .003, r * q + .003, 'y', -1, 36)
            for a in range(4):
                with b.at(0, -.212, H / 2, ry=a * 45):
                    b.box('nickel', (0, 0, 0), (r * 1.96, .005, .008))
        b.box('atlas2', (W / 2 - .09, -.205, .07), (.08, .008, .06), faces={'f': ('atlas2', 'volt2')})
    return f


def thermostat(b):
    b.box('plastic', (0, -.014, .065), (.125, .028, .125), .010)
    b.poly('em_lcd', [(-.047, -.0285, .018), (.047, -.0285, .018), (.047, -.0285, .112), (-.047, -.0285, .112)], rect='thermo')


def co2(b):
    r, y = .135, -.18
    b.box('steel', (0, -.012, .70), (.10, .024, 1.30), .004)
    for z in (.40, 1.0):
        b.box('steel', (0, y / 2, z), (.09, abs(y), .05), .004)
        b.cyl('steel', (0, y, z), r + .008, .045, 'z', 28, caps='')
    b.cyl('red', (0, y, .62), r, 1.10, 'z', 30, caps='b')
    b.cyl('red', (0, y, 1.205), r, .07, 'z', 30, r2=.060, caps='')
    b.cyl('nickel', (0, y, 1.265), .034, .06, 'z', 16)
    b.cyl('nickel', (0, y - .05, 1.28), .018, .10, 'y', 12)
    b.cyl('black_alu', (0, y, 1.33), .045, .05, 'z', 16)
    b.cyl('nickel', (.055, y, 1.29), .030, .012, 'x', 18)
    b.cyl('copper', (0, y, 1.39), .012, .08, 'z', 10)
    # label wraps the cylinder
    n = b.seg(10)
    for k in range(n):
        a0, a1 = (-.62 + 1.24 * (k + q) / n for q in (0, 1))
        u0, v0, u1, v1 = b.atlas['co2']
        P = [(math.sin(a) * (r + .0012), y - math.cos(a) * (r + .0012)) for a in (a0, a1)]
        U = [u0 + (u1 - u0) * (k + q) / n for q in (0, 1)]
        b.poly('atlas2', [(*P[0], .52), (*P[1], .52), (*P[1], .80), (*P[0], .80)], [(U[0], v1), (U[1], v1), (U[1], v0), (U[0], v0)])


def solar(on):
    def f(b):
        W, D, H = GEAR['nz_solar_inverter']
        b.box('grey', (0, -.10, H / 2), (W, .19, H), .012)
        for k in range(9):
            b.box('dark_alu', (-W / 2 + .05 + k * .05, -.10, H + .004), (.006, .16, .02))
        b.box('black_alu', (0, -.1965, H * .66), (W * .74, .004, .22), .002)
        b.poly('em_lcd' if on else 'atlas2', [(-.15, -.199, H * .66 - .075), (.15, -.199, H * .66 - .075), (.15, -.199, H * .66 + .075), (-.15, -.199, H * .66 + .075)], rect='sol_lcd')
        b.box('em_green' if on else 'glass_off', (.18, -.1975, .16), (.05, .003, .010))
        b.cyl('black_alu', (-.15, -.201, .16), .030, .016, 'y', 18)
        b.box('red', (-.15, -.214, .16), (.012, .012, .050), .002)
        for x in (-.12, -.04, .04, .12):
            b.cyl('black_alu', (x, -.10, -.010), .014, .03, 'z', 12)
    return f


# ── benches, crates, chests ────────────────────────────────────────────────
def repair_bench(b):
    W, D, H = 1.60, .75, .90
    b.box('wood', (0, 0, H - .02), (W, D, .04), .006)
    b.box('dark_alu', (0, 0, H - .055), (W - .06, D - .06, .035))
    for sx in (-1, 1):
        for sy in (-1, 1):
            b.box('charcoal', (sx * (W / 2 - .05), sy * (D / 2 - .05), (H - .07) / 2), (.05, .05, H - .07), .004)
    b.box('charcoal', (0, .08, .16), (W - .1, D - .3, .025), .003)
    b.box('dark_alu', (W / 2 - .30, -.02, H - .22), (.44, D - .14, .28), .006)            # drawers
    for k in range(2):
        b.box('black_alu', (W / 2 - .30, -D / 2 + .045, H - .15 - k * .135), (.42, .012, .125), .003)
        b.box('nickel', (W / 2 - .30, -D / 2 + .034, H - .15 - k * .135), (.16, .012, .014), .003)
    b.poly('atlas2', [(-.62, -.30, H + .0012), (.22, -.30, H + .0012), (.22, .17, H + .0012), (-.62, .17, H + .0012)], rect='bench_mat')
    # perforated back wall with a shelf and lamp
    b.box('mesh', (0, D / 2 - .02, H + .26), (W, .02, .50), .003)
    b.box('charcoal', (0, D / 2 - .10, H + .50), (W, .18, .018), .003)
    b.box('dark_alu', (0, D / 2 - .19, H + .478), (W * .7, .04, .022), .004)
    b.box('em_screen' if False else 'glass_off', (0, D / 2 - .19, H + .465), (W * .66, .026, .004))
    # soldering station
    b.box('black_alu', (.50, .16, H + .055), (.17, .16, .11), .008)
    b.poly('em_lcd', [(.44, .0785, H + .055), (.52, .0785, H + .055), (.52, .0785, H + .092), (.44, .0785, H + .092)], rect='meter')
    b.cyl('nickel', (.56, .076, H + .06), .013, .012, 'y', 14)
    with b.at(.67, .10, H + .06, rx=-32):
        b.cyl('nickel', (0, 0, 0), .016, .09, 'z', 14, r2=.022, caps='')
        b.cyl('teal', (0, 0, .085), .010, .11, 'z', 12)
    # fume arm, magnifier, spool, bins
    _tube(b, 'black_alu', (-.68, .30, H), (-.62, .26, H + .36), .011, 10)
    _tube(b, 'black_alu', (-.62, .26, H + .36), (-.36, .06, H + .44), .011, 10)
    b.cyl('black_alu', (-.32, .03, H + .40), .070, .05, 'z', 24, r2=.030, caps='')
    b.cyl('nickel', (.26, .24, H + .030), .030, .050, 'x', 16)
    for k in range(4):
        b.box('teal' if k % 2 else 'red', (-.56 + k * .15, D / 2 - .10, H + .545), (.12, .14, .07), .006)
    if b.hi:
        for k in range(5):
            b.cyl(('nickel', 'steel')[k % 2], (.30 + k * .07, D / 2 - .036, H + .28), .005, .13 + .02 * (k % 3), 'z', 8)
            b.cyl(('red', 'teal')[k % 2], (.30 + k * .07, D / 2 - .036, H + .37), .010, .07, 'z', 10)


def parts_crate(b):
    W, D, H = GEAR['nz_parts_crate']
    b.box('wood', (0, 0, .165), (W - .04, D - .04, .29))
    for z in (.03, .165, .30):
        for s in (-1, 1):
            b.box('wood', (0, s * (D / 2 - .012), z), (W, .022, .075), .003)
            b.box('wood', (s * (W / 2 - .012), 0, z), (.022, D - .046, .075), .003)
    for sx in (-1, 1):
        for sy in (-1, 1):
            b.box('steel', (sx * (W / 2 - .02), sy * (D / 2 - .001), .165), (.035, .004, .31))
    for k in range(4):
        b.box('wood', (0, -D / 2 + .06 + k * .10, H - .010), (W, .085, .020), .003)
    _face(b, 'atlas2', 'parts', 0, -D / 2 - .0005, .165, .34, .070)


def tool_chest(b):
    W, D, H = .70, .46, .98
    for sx in (-1, 1):
        for sy in (-1, 1):
            b.cyl('rubber', (sx * (W / 2 - .07), sy * (D / 2 - .07), .045), .045, .03, 'x', 18)
            b.box('nickel', (sx * (W / 2 - .07), sy * (D / 2 - .07), .098), (.05, .06, .02), .003)
    b.box('red', (0, 0, .10 + (H - .14) / 2), (W, D, H - .14), .010)
    b.box('rubber', (0, 0, H - .028), (W - .01, D - .01, .024), .006)
    zs, z = (.17, .17, .12, .09, .09, .09), .125
    for h in zs:
        b.box('black_alu', (0, -D / 2 - .006, z + h / 2), (W - .06, .014, h - .012), .004)
        b.box('nickel', (0, -D / 2 - .018, z + h - .030), (W - .16, .014, .014), .004)
        z += h
    b.cyl('nickel', (W / 2 + .03, 0, H - .14), .012, D * .7, 'y', 12)
    for s in (-1, 1):
        b.box('nickel', (W / 2 + .012, s * D * .32, H - .14), (.04, .02, .03), .003)


# ── stored and own power ───────────────────────────────────────────────────
def ups(on):
    def f(b):
        W, D, H = .60, .80, 1.60
        _legs(b, W, D, .04)
        b.box('black_alu', (0, 0, .04 + (H - .04) / 2), (W, D, H - .04), .010)
        b.box('hex', (0, -D / 2 - .002, .30), (W - .10, .008, .42), .002)
        for k in range(4):
            z = .60 + k * .165
            b.box('dark_alu', (0, -D / 2 - .004, z), (W - .08, .012, .150), .004)
            b.box('nickel', (-.17, -D / 2 - .016, z), (.09, .014, .016), .004)
            b.box('em_teal' if on else 'glass_off', (.17, -D / 2 - .0110, z), (.080, .002, .012))
        b.poly('em_lcd' if on else 'atlas2', [(-.17, -D / 2 - .0012, 1.30), (.17, -D / 2 - .0012, 1.30), (.17, -D / 2 - .0012, 1.462), (-.17, -D / 2 - .0012, 1.462)], rect='ups_lcd')
        b.box('em_teal' if on else 'glass_off', (0, -D / 2 - .0012, 1.545), (W - .10, .003, .008))
        for s in (-1, 1):
            b.box('mesh', (s * (W / 2 + .001), .05, .95), (.004, D * .6, .9))
        for x in (-.15, 0, .15):
            b.cyl('cable', (x, D / 2 - .10, H + .015), .024, .05, 'z', 12)
    return f


# ── immersion cooling ──────────────────────────────────────────────────────
def tank(b):
    W, D, H = 1.70, .78, 1.04
    t = .035
    _legs(b, W, D, .04)
    b.box('dark_alu', (0, 0, .065), (W, D, .05), .006)
    b.box('charcoal', (0, D / 2 - t / 2, H / 2 + .02), (W, t, H - .08))
    for s in (-1, 1):
        b.box('charcoal', (s * (W / 2 - t / 2), 0, H / 2 + .02), (t, D, H - .08))
        b.box('teal', (s * (W / 2 + .001), -D * .12, H * .55), (.004, .05, H * .55))
    b.box('charcoal', (0, -D / 2 + t / 2, .17), (W, t, .17))                              # sill under the window
    b.box('charcoal', (0, -D / 2 + t / 2, H - .055), (W, t, .09))
    for s in (-1, 1):
        b.box('charcoal', (s * (W / 2 - .05), -D / 2 + t / 2, H / 2 + .02), (.10, t, H - .16))
    z0, z1, x = .255, H - .10, W / 2 - .10
    q = [(-x, -D / 2 + .010, z0), (x, -D / 2 + .010, z0), (x, -D / 2 + .010, z1), (-x, -D / 2 + .010, z1)]
    uv = [(0, 1), (1, 1), (1, 0), (0, 0)]
    b.poly('glass', q, uv)
    b.poly('glass', [(p[0], p[1] + .012, p[2]) for p in q[::-1]], uv)
    for s in (-1, 1):                                                                   # rim
        b.box('nickel', (0, s * (D / 2 - .02), H - .005), (W + .01, .05, .022), .004)
        b.box('nickel', (s * (W / 2 - .02), 0, H - .005), (.05, D - .05, .022), .004)
    # card rail and base tray
    b.box('dark_alu', (0, T_GPU[1], T_GPU[2] - .022), (W - .08, .05, .020))
    for y in (-.15, .13):
        b.box('dark_alu', (0, y, T_GPU[2] - .060), (W - .08, .022, .022))
    b.box('dark_alu', (0, 0, .094), (W - .08, D - .08, .008))
    # fluid connections
    for s in (-1, 1):
        b.cyl('nickel', (s * (W / 2 - .16), D / 2 + .010, .24), .034, .05, 'y', 18)
        b.cyl('black_alu', (s * (W / 2 - .16), D / 2 + .006, .24), .050, .014, 'y', 20)
    _face(b, 'atlas2', 'tank_lbl', W / 2 - .05, -D / 2 - .0008, .62, .072, .155)
    b.poly('atlas2', [(-.12, -D / 2 - .0008, .135), (.12, -D / 2 - .0008, .135), (.12, -D / 2 - .0008, .205), (-.12, -D / 2 - .0008, .205)], rect='main_lbl') if False else None


def fluid(b):
    """The liquid body: surface and front face. The scripts lay a moving bubble texture over it."""
    W, D = 1.70 - .072, .78 - .072
    z, y = FLUID_Z, -.78 / 2 + .026
    b.poly('fluid', [(-W / 2, y, z), (W / 2, y, z), (W / 2, D / 2, z), (-W / 2, D / 2, z)], [(0, 1), (2, 1), (2, 0), (0, 0)])
    b.poly('fluid', [(-W / 2, y, .10), (W / 2, y, .10), (W / 2, y, z), (-W / 2, y, z)], [(0, 1), (2, 1), (2, 0), (0, 0)])


def dry_cooler(on):
    def f(b):
        W, D, H = 1.88, .92, 1.20
        for sx in (-1, 1):
            for sy in (-1, 1):
                b.box('steel', (sx * (W / 2 - .05), sy * (D / 2 - .05), .13), (.07, .07, .26), .004)
                b.box('steel', (sx * (W / 2 - .05), sy * (D / 2 - .05), .008), (.13, .13, .016), .003)
        b.box('grey', (0, 0, .28), (W, D, .05), .006)
        for s in (-1, 1):
            b.box('fins', (0, s * (D / 2 - .06), .66), (W - .16, .10, .72))
            b.box('grey', (s * (W / 2 - .04), 0, .69), (.08, D, .80), .006)
        z = H - .10
        with b.at(0, 0, z + .10):
            b.plate_holes('grey', 0, 0, 0, [(s * W / 4, 0, .375, W / 2, D) for s in (-1, 1)], seg=32)
        for s in (-1, 1):
            b.box('grey', (0, s * (D / 2 - .006), z + .03), (W, .012, .14))
            b.box('grey', (s * (W / 2 - .006), 0, z + .03), (.012, D, .14))
            b.fan((s * W / 4, 0, z + .10), .375, 'z', 1, on, depth=.12, blades=7)
            if b.hi:
                for q in (.35, .62, .95):
                    b.ring('nickel', (s * W / 4, 0, z + .112), .375 * q - .003, .375 * q + .003, 'z', 1, 32)
                for a in range(3):
                    with b.at(s * W / 4, 0, z + .110, rz=a * 60):
                        b.box('nickel', (0, 0, 0), (.73, .008, .005))
            b.cyl('copper', (W / 2 + .03, s * .22, .42), .032, .10, 'x', 18)
            b.cyl('nickel', (W / 2 + .075, s * .22, .42), .046, .014, 'x', 20)
        b.box('black_alu', (-W / 2 + .30, -D / 2 - .010, .80), (.34, .05, .24), .006)
        b.box('em_teal' if on else 'glass_off', (-W / 2 + .30, -D / 2 - .0365, .87), (.24, .003, .010))
        _face(b, 'atlas2', 'volt2', -W / 2 + .30, -D / 2 - .0362, .77, .11, .11)
    return f


# ── signals and hand tools ─────────────────────────────────────────────────
def beacon(m):
    def f(b):
        b.cyl('black_alu', (0, 0, .012), .062, .024, 'z', 24)
        b.cyl('black_alu', (0, 0, .055), .046, .064, 'z', 24)
        b.cyl(m or 'glass_off', (0, 0, .150), .044, .125, 'z', 26, caps='')
        for k in range(3):
            b.cyl('black_alu', (0, 0, .110 + k * .040), .0455, .004, 'z', 24, caps='')
        b.cyl('black_alu', (0, 0, .222), .047, .020, 'z', 24, r2=.036)
    return f


def tablet(b):
    b.box('rubber', (0, 0, 0), (.262, .014, .178), .006)
    b.box('black_alu', (0, -.0075, 0), (.246, .002, .162))
    b.poly('em_lcd', [(-.116, -.0092, -.072), (.116, -.0092, -.072), (.116, -.0092, .072), (-.116, -.0092, .072)], rect='tablet')
    for s in (-1, 1):
        b.box('safety', (s * .130, 0, 0), (.008, .018, .12), .003)


def wand(b):
    """Thermal camera on a pistol grip. Origin in the grip, looks along +Y."""
    with b.at(0, -.010, 0, rx=12):
        b.box('rubber', (0, 0, -.01), (.034, .044, .125), .010)
    b.box('safety', (0, .030, .085), (.074, .150, .070), .010)
    b.box('black_alu', (0, .110, .085), (.066, .020, .062), .006)
    b.cyl('nickel', (0, .125, .092), .020, .018, 'y', 22)
    b.cyl('glass_off', (0, .1345, .092), .016, .002, 'y', 22)
    b.box('red', (0, .022, .038), (.012, .014, .024), .003)
    b.poly('em_lcd', [(-.030, -.0462, .062), (.030, -.0462, .062), (.030, -.0462, .110), (-.030, -.0462, .110)], rect='wand')


def meter(b):
    b.box('safety', (0, 0, 0), (.092, .034, .176), .010)
    b.box('black_alu', (0, -.0165, 0), (.080, .004, .162), .002)
    b.poly('em_lcd', [(-.036, -.0190, -.046), (.036, -.0190, -.046), (.036, -.0190, .046), (-.036, -.0190, .046)], rect='meter')
    for k, m in enumerate(('plastic', 'red')):
        x = -.018 + k * .036
        b.cyl(m, (x, -.020, -.066), .0085, .008, 'y', 14)
        p = [(x, -.030, -.066), (x + (k - .5) * .06, -.060, -.110), (x + (k - .5) * .16, -.040, -.150)]
        for u, v in zip(p, p[1:]):
            _tube(b, m, u, v, .0028, 8)


def probe(b):
    """Test lead tip, origin at the point, grip along +Z."""
    b.cyl('nickel', (0, 0, .012), .0006, .024, 'z', 8, r2=.0016)
    b.cyl('red', (0, 0, .070), .0058, .094, 'z', 14)
    b.cyl('red', (0, 0, .028), .0095, .005, 'z', 14)


def paste(b):
    """Syringe with thermal compound, origin at the nozzle, body along +Z."""
    b.cyl('teal', (0, 0, .010), .0014, .020, 'z', 10, r2=.0036)
    b.cyl('grey', (0, 0, .054), .0085, .068, 'z', 18)
    b.box('grey', (0, 0, .090), (.034, .016, .003), .001)
    b.cyl('plastic', (0, 0, .110), .0060, .038, 'z', 12)
    b.cyl('plastic', (0, 0, .130), .0105, .004, 'z', 16)


def air_can(b):
    b.cyl('teal', (0, 0, .085), .033, .170, 'z', 26, caps='b')
    b.cyl('nickel', (0, 0, .178), .033, .016, 'z', 26, r2=.020, caps='a')
    b.box('plastic', (0, -.004, .200), (.022, .040, .030), .005)
    b.cyl('red', (0, -.075, .206), .0018, .110, 'y', 8)
    b.box('atlas2', (0, -.0325, .09), (.040, .002, .050), faces={'f': ('atlas2', 'paste')})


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


def _solid(n, z=None):
    w, d, h = GEAR[n]
    y = -d / 2 if n in WALL or n == 'nz_breaker_box' else 0
    return one((0, y, h / 2), (w, d, h))


prop('nz_breaker_box', breaker_box, _solid('nz_breaker_box'), HOLLOW, 60)
prop('nz_breaker_door', breaker_door, None, lod=60)
prop('nz_breaker_lever', breaker_lever, None, lod=30)
prop('nz_breaker_toggle', breaker_toggle, None, lod=20)
prop('nz_cable_ramp', cable_ramp, _solid('nz_cable_ramp'), PLASTIC, 50)
prop('nz_cable_bundle', cable_bundle, None, lod=50)
prop('nz_riser_cable', riser, None, lod=15)
prop('nz_thermostat', thermostat, None, lod=25)
prop('nz_co2_canister', co2, _solid('nz_co2_canister'), HOLLOW, 60)
prop('nz_repair_bench', repair_bench, [((0, 0, .45), (1.60, .75, .90)), ((0, .33, 1.16), (1.60, .10, .52))], HOLLOW, 80)
prop('nz_parts_crate', parts_crate, _solid('nz_parts_crate'), PLASTIC, 70)
prop('nz_tool_chest', tool_chest, _solid('nz_tool_chest'), HOLLOW, 70)
W_, D_, H_ = GEAR['nz_tank_12']
prop('nz_tank_12', tank, [((0, 0, .06), (1.70, .78, .10))] + [((s * .83, 0, .54), (.04, .78, 1.0)) for s in (-1, 1)] + [((0, s * .37, .54), (1.70, .04, 1.0)) for s in (-1, 1)], HOLLOW, 90, tank_bones())
prop('nz_tank_fluid', fluid, None, lod=60)
for on in (False, True):
    s_ = '_on' if on else ''
    prop('nz_exhaust_fan' + s_, exhaust_fan(on), _solid('nz_exhaust_fan'), HOLLOW, 80)
    prop('nz_solar_inverter' + s_, solar(on), _solid('nz_solar_inverter'), HOLLOW, 60)
    prop('nz_ups_bank' + s_, ups(on), _solid('nz_ups_bank'), HOLLOW, 80)
    prop('nz_dry_cooler' + s_, dry_cooler(on), _solid('nz_dry_cooler'), HOLLOW, 90)
for n_, m_ in (('off', None), ('green', 'em_green'), ('amber', 'em_amber'), ('red', 'em_red')):
    prop('nz_beacon_' + n_, beacon(m_), None, lod=70)
for n_, fn_ in (('nz_diag_tablet', tablet), ('nz_thermal_wand', wand), ('nz_multimeter', meter), ('nz_meter_probe', probe), ('nz_paste_syringe', paste), ('nz_air_can', air_can)):
    prop(n_, fn_, one((0, 0, .05), (.06, .06, .10)), PLASTIC, 25)
for g_ in (10, 20, 30):
    prop('nz_dust_%d' % g_, dust(g_), None, lod=45)
assert np is not None
