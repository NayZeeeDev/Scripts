"""
Treatment rooms and close-up tools: check-in kiosk, exam bed, procedure table, rolling C-arm (base + rotating arc)
and the hand-held instruments of the hands-on procedures. Furniture: origin on the floor, head end / front = +Y.
Hand tools: origin = middle of the grip, working tip towards +Y, +Z up.
"""
from __future__ import annotations

import math

import numpy as np
from PIL import Image, ImageDraw

from nzprops import (TEAL, TEAL_HI, DecalCanvas, Geo, box, catmull, cylinder, extrude, lathe, pillow, polyline_fillet, prop, rrect,
                     sphere, sweep, torus, tube)
from nzprops.mesh import plane

from .common import (align, button, knob, label_canvas, m_alu, m_black_plastic, m_chrome, m_gloss_black, m_grip, m_led, m_rubber,
                     m_steel, m_teal, m_white_plastic, rating_plate, screws, strain_relief)
from .hospital import _pliers
from .parts import boost, caster, caster_top, collar, m_hosp_dark, m_hosp_grey, m_hosp_white, m_stainless, m_teal_led, m_vinyl, pole, vents

INK = (30, 34, 36)


def _along_y(g: Geo):
    return g.rotate(-90, 0, 0)


def _screen(w, h, center, normal_y=1, tilt=0.0):
    """fixed-uv quad facing +Y, tilted back by `tilt` degrees"""
    g = plane(w, h, "x", fixed_uv=True)
    g.rotate(90, 0, 0)            # lies in XZ, faces -Y
    if normal_y > 0:
        g.rotate(0, 0, 180)
    g.rotate(tilt, 0, 0)
    return g.translate(*center)


# =============================================================================================
# Check-in kiosk
# =============================================================================================
def _kiosk_ui():
    im = Image.new("RGB", (512, 768), (11, 14, 15))
    d = ImageDraw.Draw(im)
    d.rectangle((0, 0, 512, 10), fill=(8, 175, 162))
    d.ellipse((186, 220, 326, 360), outline=(8, 175, 162), width=8)
    d.rectangle((244, 252, 268, 328), fill=(8, 175, 162))
    d.rectangle((218, 278, 294, 302), fill=(8, 175, 162))
    d.rounded_rectangle((96, 470, 416, 550), 16, fill=(8, 175, 162))
    for k in range(3):
        d.rounded_rectangle((96 + k * 110, 600, 190 + k * 110, 612), 6, fill=(40, 48, 50))
    return im


@prop("nz_amb_kiosk", atlas=2048, lod=80, hd=14, static=True, doc={
    "title": "Self check-in kiosk with a ticket printer",
    "origin": "floor, centre of the base plate",
    "axes": "+Y = front (screen side), +Z up",
    "screen": "nz_amb_screen - portrait quad 0.36 x 0.54 m centred at (0, 0.105, 1.30), tilted back 12 deg, UV 0..1, top-left = (0,0)",
    "attach": "user stands at (0, 0.75, 0) facing -Y; ticket slot at (0, 0.135, 0.94)",
})
def kiosk(b):
    white, grey, dark, blk, alu, led = m_hosp_white(b), m_hosp_grey(b), m_hosp_dark(b), m_black_plastic(b), m_alu(b), m_teal_led(b)
    b.add(box((0.52, 0.42, 0.025), dark, r=0.01, seg=2, center=(0, 0, 0.0125), face_density={"-z": 0.1}))
    b.add(box((0.30, 0.17, 0.90), white, r=0.045, seg=4, center=(0, -0.02, 0.475)))
    b.add(box((0.306, 0.012, 0.80), led, r=0.003, seg=1, center=(0, 0.062, 0.46), faces="+x -x"))
    b.add(box((0.20, 0.008, 0.70), grey, r=0.003, seg=1, center=(0, 0.068, 0.42)))
    head = box((0.46, 0.075, 0.70), white, r=0.03, seg=4)
    head += box((0.41, 0.008, 0.61), m_gloss_black(b), r=0.003, seg=1, center=(0, 0.037, 0.03))
    head += box((0.10, 0.02, 0.014), blk, r=0.003, seg=1, center=(0, 0.036, -0.315))
    head.rotate(12, 0, 0).translate(0, 0.055, 1.275)
    b.add(head)
    b.screen(_screen(0.36, 0.54, (0, 0.1025, 1.314), tilt=12), image=_kiosk_ui(), size=(512, 768))
    # printer shelf with the ticket slot, card reader
    b.add(box((0.30, 0.13, 0.075), grey, r=0.018, seg=3, center=(0, 0.095, 0.915)))
    b.add(box((0.105, 0.006, 0.012), blk, r=0.002, seg=1, center=(0, 0.160, 0.925)))
    b.add(box((0.085, 0.045, 0.0008), b.mat("paper", color=(244, 244, 238), spec=0.05, gloss=0.1), center=(0, 0.180, 0.923)))
    b.add(box((0.075, 0.035, 0.11), blk, r=0.008, seg=2, center=(0.19, 0.075, 0.98)))
    b.add(button(m_led(b, "led_ok", (70, 255, 170)), 0.006, 0.002).rotate(-90, 0, 0).translate(0.19, 0.093, 1.02))
    for x in (-0.2, 0.2):
        for y in (-0.16, 0.16):
            b.add(cylinder(0.009, 0.006, alu, segs=6, z0=0.025).translate(x, y, 0))
    lab = DecalCanvas(0.19, 0.16, ppm=2600)
    lab.cross(0.095, 0.045, 0.045, color=TEAL)
    lab.text(0.095, 0.105, "CHECK-IN", 0.026, fnt="label", color=INK, spacing=0.002)
    lab.text(0.095, 0.138, "TAKE A TICKET", 0.0125, fnt="label-semi", color=(96, 104, 108), spacing=0.0012)
    b.decal(lab, center=(0, 0.0725, 0.66), normal=(0, 1, 0), mats=["hosp_grey"], depth=0.01)
    b.decal(rating_plate(0.08, 0.03, "SELF SERVICE TERMINAL", "CK-1", "SN 26-01120", rating="230 V  50 Hz", ppm=3500),
            center=(0, -0.1051, 0.25), normal=(0, -1, 0), mats=["hosp_white"], depth=0.02)
    b.col_box((-0.26, -0.21, 0), (0.26, 0.21, 0.03), "METAL_SOLID_SMALL")
    b.col_box((-0.15, -0.11, 0.03), (0.15, 0.07, 0.95), "PLASTIC_HIGH_DENSITY")
    b.col_box((-0.23, -0.06, 0.93), (0.23, 0.17, 1.63), "PLASTIC_HIGH_DENSITY")


# =============================================================================================
# Exam bed, procedure table
# =============================================================================================
EX_TOP = 0.72
PT_TOP = 0.90


@prop("nz_amb_exam_bed", atlas=2048, lod=100, hd=16, static=True, falloff=70, doc={
    "title": "Hospital bed for the exam bays",
    "origin": "floor, under the centre of the mattress",
    "axes": "length along Y (head end +Y), +Z up",
    "attach": f"patient: surface z = {EX_TOP}, head towards +Y; medic stands at (0.75, 0.0) facing -X",
})
def exam_bed(b):
    white, grey, dark, alu, blk = m_hosp_white(b), m_hosp_grey(b), m_hosp_dark(b), m_alu(b), m_black_plastic(b)
    sheet = b.mat("sheet", color=(222, 230, 231), spec=0.06, gloss=0.12, bump="fabric", bump_amp=0.00010, bump_scale=0.0016, grain=0.03, grain_scale=0.05, edge=0.1)
    vinyl = m_vinyl(b, "mattress_blue", (38, 92, 110))
    zc = caster_top(0.06)
    for sx in (-1, 1):
        for sy in (-1, 1):
            b.add(caster(b, sx * 0.36, sy * 0.82, r=0.06, w=0.035, lock=True))
            b.add(cylinder(0.022, 0.30 - zc, alu, segs=16, z0=zc).translate(sx * 0.36, sy * 0.82, 0))
        b.add(box((0.05, 1.86, 0.05), white, r=0.012, seg=2, center=(sx * 0.36, 0, 0.32)))
        b.add(box((0.04, 1.96, 0.045), white, r=0.01, seg=2, center=(sx * 0.42, 0, 0.555)))
    for sy in (-1, 1):
        b.add(box((0.72, 0.05, 0.05), white, r=0.012, seg=2, center=(0, sy * 0.82, 0.32)))
        # scissor lift arms
        arm = tube(np.array([(0.0, sy * 0.62, 0.33), (0.0, sy * 0.22, 0.54)]), 0.02, grey, segs=12)
        b.add(arm.copy().translate(-0.28, 0, 0))
        b.add(arm.translate(0.28, 0, 0))
    b.add(box((0.86, 1.98, 0.035), dark, r=0.012, seg=2, center=(0, 0, 0.575)))
    b.add(box((0.84, 1.94, 0.13), vinyl, r=0.035, seg=3, center=(0, 0, EX_TOP - 0.067)))
    b.add(box((0.852, 1.30, 0.118), sheet, r=0.032, seg=3, center=(0, -0.10, EX_TOP - 0.059)))
    b.add(pillow(0.56, 0.36, 0.09, sheet).rotate(-90, 0, 0).translate(0, 0.74, EX_TOP + 0.03))
    # head and foot boards
    for sy, h in ((1, 0.52), (-1, 0.36)):
        b.add(box((0.90, 0.045, h), white, r=0.02, seg=3, center=(0, sy * 1.015, 0.52 + h / 2)))
        b.add(box((0.62, 0.05, h * 0.42), grey, r=0.015, seg=2, center=(0, sy * 1.015, 0.52 + h * 0.55)))
    # folding side rails
    for sx in (-1, 1):
        for y0 in (-0.05,):
            for z in (0.80, 0.90):
                b.add(tube(np.array([(sx * 0.47, y0 - 0.36, z), (sx * 0.47, y0 + 0.36, z)]), 0.012, alu, segs=12, tag="rail"))
            for k in range(4):
                y = y0 - 0.33 + k * 0.22
                b.add(tube(np.array([(sx * 0.47, y, 0.56), (sx * 0.47, y, 0.90)]), 0.009, alu, segs=10))
    b.add(box((0.05, 0.11, 0.16), dark, r=0.012, seg=2, center=(0.485, -0.62, 0.66)))
    for k, m in enumerate((m_teal(b), grey, grey, grey)):
        b.add(align(button(m, 0.013, 0.003), (1, 0, 0), (0, 0, 1), (0.5105, -0.62, 0.72 - k * 0.032)))
    lab = label_canvas(0.26, 0.04, "EXAM BED", "EB-2  ·  SWL 220 kg", ppm=2200, color=INK, sub_color=TEAL)
    b.decal(lab, center=(0, -1.0381, 0.60), normal=(0, -1, 0), mats=["hosp_white"], depth=0.01)
    for c in b.geo.charts:
        if float(c.pos[:, 2].max()) < 0.55:
            c.density *= 0.5
    b.col_box((-0.45, -1.02, 0.53), (0.45, 1.02, EX_TOP), "PLASTIC_HIGH_DENSITY")
    b.col_box((-0.40, -0.88, 0.02), (0.40, 0.88, 0.53), "METAL_HOLLOW_SMALL")
    b.col_box((-0.45, 0.99, 0.5), (0.45, 1.04, 1.04), "PLASTIC_HIGH_DENSITY")
    b.col_box((-0.45, -1.04, 0.5), (0.45, -0.99, 0.88), "PLASTIC_HIGH_DENSITY")


@prop("nz_amb_procedure_table", atlas=2048, lod=100, hd=16, static=True, falloff=70, doc={
    "title": "Floating procedure table (surgery and fluoroscopy)",
    "origin": "floor, under the centre of the table top",
    "axes": "length along Y (head end +Y); the pedestal stands under the foot end so a C-arm can reach under the chest",
    "attach": f"patient: surface z = {PT_TOP}, head towards +Y; C-arm base at (0.95, 0.15, 0) heading +90 deg; medic at (-0.75, 0.0) facing +X",
})
def procedure_table(b):
    white, grey, dark, alu, blk, led = m_hosp_white(b), m_hosp_grey(b), m_hosp_dark(b), m_alu(b), m_black_plastic(b), m_teal_led(b)
    pad = m_vinyl(b, "pad_dark", (30, 40, 44))
    carbon = b.mat("carbon", color=(52, 55, 60), spec=0.45, gloss=0.6, bump="fabric", bump_amp=0.00006, bump_scale=0.0022, grain=0.02, edge=0.35)
    b.add(box((0.62, 0.92, 0.06), dark, r=0.025, seg=3, center=(0, -0.62, 0.03), face_density={"-z": 0.1}))
    b.add(box((0.59, 0.89, 0.01), led, center=(0, -0.62, 0.066), faces="+x -x +y -y"))
    b.add(box((0.36, 0.46, 0.50), white, r=0.07, seg=4, center=(0, -0.66, 0.32)))
    b.add(box((0.30, 0.38, 0.20), alu, r=0.05, seg=3, center=(0, -0.66, 0.66)))
    b.add(box((0.52, 0.90, 0.06), white, r=0.02, seg=3, center=(0, -0.60, 0.79)))
    b.add(box((0.56, 2.24, 0.035), carbon, r=0.015, seg=3, center=(0, 0, 0.84)))
    b.add(box((0.50, 2.10, 0.045), pad, r=0.018, seg=3, center=(0, 0, PT_TOP - 0.0225)))
    for sx in (-1, 1):
        b.add(box((0.010, 1.30, 0.026), alu, r=0.003, seg=1, center=(sx * 0.292, -0.42, 0.838)))
    # control box on the rail
    b.add(box((0.045, 0.24, 0.10), dark, r=0.012, seg=2, center=(-0.325, -0.55, 0.86)))
    for k in range(6):
        b.add(align(button(m_teal(b) if k == 0 else grey, 0.018, 0.004), (0, 0, 1), (0, 1, 0), (-0.325, -0.635 + (k % 6) * 0.034, 0.91)))
    lab = label_canvas(0.24, 0.045, "PROCEDURE TABLE", "PT-3  ·  RADIOLUCENT TOP", ppm=2400, color=INK, sub_color=TEAL)
    for sx in (-1, 1):
        b.decal(lab, center=(sx * 0.1801, -0.66, 0.44), normal=(sx, 0, 0), mats=["hosp_white"], depth=0.02)
    b.decal(rating_plate(0.10, 0.035, "PROCEDURE TABLE", "PT-3", "SN 26-03318", rating="230 V  50/60 Hz  ·  SWL 250 kg", ppm=3500),
            center=(0, -0.8901, 0.30), normal=(0, -1, 0), mats=["hosp_white"], depth=0.02)
    b.col_box((-0.29, -1.12, 0.80), (0.29, 1.12, PT_TOP), "PLASTIC_HIGH_DENSITY")
    b.col_box((-0.31, -1.08, 0.0), (0.31, -0.16, 0.07), "METAL_SOLID_MEDIUM")
    b.col_box((-0.20, -0.90, 0.07), (0.20, -0.40, 0.80), "PLASTIC_HIGH_DENSITY")


# =============================================================================================
# Rolling C-arm: base + rotating arc (two models so the script can turn the arc)
# =============================================================================================
CA_PIVOT = (0.0, 0.62, 1.10)      # arc axis on the base (the arc turns around Y)
CA_R = 0.68


@prop("nz_amb_carm", atlas=2048, lod=110, hd=18, static=True, falloff=80, doc={
    "title": "Mobile C-arm: base with lift column and support arm",
    "origin": "floor, centre of the wheel base",
    "axes": "+Y = towards the patient table; -Y = steering handle",
    "attach": f"nz_amb_carm_arc: attach to this entity at {CA_PIVOT}, rotation (0, orbit angle, 0); height = +z on that offset (0 .. 0.25)",
})
def carm(b):
    white, grey, dark, alu, blk, led = m_hosp_white(b), m_hosp_grey(b), m_hosp_dark(b), m_alu(b), m_black_plastic(b), m_teal_led(b)
    chrome = m_chrome(b)
    for sx in (-1, 1):
        b.add(box((0.08, 1.05, 0.085), white, r=0.03, seg=3, center=(sx * 0.27, 0.05, 0.075), face_density={"-z": 0.1}))
        b.add(caster(b, sx * 0.27, 0.55, r=0.04, w=0.03))
        b.add(caster(b, sx * 0.30, -0.42, r=0.07, w=0.04, lock=True))
    b.add(box((0.60, 0.56, 0.62), white, r=0.07, seg=4, center=(0, -0.20, 0.45)))
    b.add(box((0.605, 0.44, 0.012), led, center=(0, -0.20, 0.20), faces="+x -x"))
    b.add(box((0.44, 0.40, 0.03), dark, r=0.02, seg=3, center=(0, -0.20, 0.775)))
    b.add(box((0.22, 0.20, 0.44), alu, r=0.03, seg=3, center=(0, 0.0, 0.94)))
    b.add(box((0.20, 0.26, 0.22), white, r=0.05, seg=4, center=(0, 0.06, 1.10)))
    b.add(cylinder(0.058, 0.36, alu, segs=32).rotate(-90, 0, 0).translate(0, 0.16, 1.10))
    b.add(cylinder(0.092, 0.10, white, segs=36, bevel=0.012).rotate(-90, 0, 0).translate(0, 0.50, 1.10))
    # steering bar, brake pedal, console
    bar = polyline_fillet([(-0.24, -0.46, 0.70), (-0.24, -0.62, 0.90), (0.24, -0.62, 0.90), (0.24, -0.46, 0.70)], 0.05, 6)
    b.add(tube(bar, 0.014, chrome, segs=14))
    b.add(tube(np.array([(-0.14, -0.62, 0.90), (0.14, -0.62, 0.90)]), 0.019, blk, segs=16))
    con = box((0.30, 0.20, 0.022), m_gloss_black(b), r=0.01, seg=2)
    for k in range(8):
        con += button(m_teal(b) if k < 2 else grey, 0.02, 0.004, kind="round").translate(-0.105 + (k % 4) * 0.07, -0.035 + (k // 4) * 0.07, 0.011)
    b.add(con.rotate(-18, 0, 0).translate(0, -0.25, 0.83))
    b.add(box((0.16, 0.05, 0.02), blk, r=0.006, seg=1, center=(0, -0.52, 0.06)))
    lab = label_canvas(0.30, 0.055, "MOBILE C-ARM", "CF-9  ·  FLUOROSCOPY", ppm=2200, color=INK, sub_color=TEAL)
    for sx in (-1, 1):
        b.decal(lab, center=(sx * 0.3001, -0.20, 0.52), normal=(sx, 0, 0), mats=["hosp_white"], depth=0.02)
    b.decal(vents(0.34, 0.10, 7, ppm=2400), center=(0, -0.4801, 0.34), normal=(0, -1, 0), mats=["hosp_white"], depth=0.02)
    b.col_box((-0.31, -0.50, 0.02), (0.31, 0.58, 0.14), "METAL_SOLID_MEDIUM")
    b.col_box((-0.30, -0.48, 0.14), (0.30, 0.08, 0.80), "METAL_SOLID_MEDIUM")
    b.col_box((-0.11, -0.10, 0.80), (0.11, 0.60, 1.22), "METAL_SOLID_MEDIUM")


@prop("nz_amb_carm_arc", atlas=2048, lod=110, hd=18, static=False, falloff=80, doc={
    "title": "C-arm arc with X-ray tube (bottom) and flat detector (top)",
    "origin": "the orbit axis (centre of the arc's mounting shoe)",
    "axes": "the C lies in the XZ plane, 0.70 m in front (+Y) of the shoe; detector up, tube down",
    "attach": f"attach to nz_amb_carm at {CA_PIVOT}; the beam runs through (0, 0.70, 0) of this prop",
})
def carm_arc(b):
    white, grey, dark, alu, blk, led = m_hosp_white(b), m_hosp_grey(b), m_hosp_dark(b), m_alu(b), m_black_plastic(b), m_teal_led(b)
    yb = 0.70
    # the C opens towards +Y: it is swept in the YZ plane around the beam centre
    pts = []
    for k in range(49):
        a = math.radians(90 + 180 * k / 48)          # top -> back -> bottom
        pts.append((0.0, yb + CA_R * math.cos(a), CA_R * math.sin(a)))
    path = np.array(pts)
    b.add(sweep(rrect(0.10, 0.075, 0.014, 3), path, white, side=(1, 0, 0), tag="arc"))
    b.add(sweep(rrect(0.045, 0.078, 0.004, 1), path[2:-2], alu, side=(1, 0, 0), tag="track"))
    b.add(box((0.17, 0.13, 0.30), grey, r=0.03, seg=3, center=(0, 0.045, 0)))
    b.add(cylinder(0.075, 0.08, dark, segs=32, bevel=0.006).rotate(-90, 0, 0).translate(0, -0.04, 0))
    # detector
    b.add(box((0.10, 0.16, 0.10), white, r=0.02, seg=2, center=(0, yb - 0.02, 0.63)))
    b.add(box((0.38, 0.38, 0.075), white, r=0.03, seg=4, center=(0, yb, 0.545)))
    b.add(box((0.34, 0.34, 0.008), dark, r=0.003, seg=1, center=(0, yb, 0.504)))
    b.add(box((0.382, 0.382, 0.006), led, center=(0, yb, 0.55), faces="+x -x +y -y"))
    for sx in (-1, 1):
        h = polyline_fillet([(sx * 0.19, yb - 0.1, 0.55), (sx * 0.23, yb - 0.1, 0.55), (sx * 0.23, yb + 0.1, 0.55), (sx * 0.19, yb + 0.1, 0.55)], 0.015, 4)
        b.add(tube(h, 0.008, blk, segs=10))
    # tube housing + collimator
    b.add(cylinder(0.095, 0.40, white, segs=36, bevel=0.02, bevel_seg=3).rotate(0, 90, 0).translate(-0.20, yb, -0.60))
    b.add(box((0.17, 0.17, 0.10), grey, r=0.02, seg=2, center=(0, yb, -0.49)))
    b.add(cylinder(0.05, 0.02, dark, segs=28).translate(0, yb, -0.44))
    lab = label_canvas(0.20, 0.035, "FLAT DETECTOR", "30 x 30 cm", ppm=2600, color=INK, sub_color=TEAL)
    b.decal(lab, center=(0, yb + 0.1901, 0.565), normal=(0, 1, 0), mats=["hosp_white"], depth=0.01)
    b.col_box((-0.19, yb - 0.19, 0.50), (0.19, yb + 0.19, 0.60), "PLASTIC_HIGH_DENSITY")
    b.col_box((-0.20, yb - 0.10, -0.70), (0.20, yb + 0.10, -0.43), "METAL_SOLID_MEDIUM")
    b.col_box((-0.09, -0.04, -0.20), (0.09, 0.12, 0.20), "METAL_SOLID_MEDIUM")


# =============================================================================================
# Hand tools (origin = grip, tip = +Y)
# =============================================================================================
def _hand(title, attach="Config.Attach.hand - PH_R_Hand (57005)"):
    return {"title": title, "origin": "middle of the grip", "axes": "+Y = working tip, +Z up", "attach": attach}


@prop("nz_amb_irrigation", atlas=512, alpha_atlas=256, lod=40, hd=7, doc=_hand("Saline irrigation bottle with nozzle"))
def irrigation(b):
    body = b.mat("squeeze", color=(226, 238, 242), spec=0.45, gloss=0.65, bump="orange_peel", bump_amp=0.00001, bump_scale=0.001, edge=0.2)
    teal = m_teal(b)
    white = m_white_plastic(b)
    g = lathe([(0, -0.085), (0.029, -0.085), (0.0325, -0.081), (0.0325, 0.045), (0.030, 0.060), (0.016, 0.076), (0.0125, 0.079), (0.0125, 0.092), (0, 0.092)],
              body, segs=40, smooth_angle=40)
    for z in (-0.04, -0.02, 0.0, 0.02):
        g += torus(0.0323, 0.0009, body, segs=40, tube_segs=6).translate(0, 0, z)
    g += lathe([(0, 0.080), (0.0155, 0.080), (0.0155, 0.096), (0.012, 0.099), (0, 0.099)], teal, segs=32, smooth_angle=30)
    noz = catmull(np.array([(0, 0, 0.098), (0, 0, 0.118), (0, 0.012, 0.135), (0, 0.030, 0.148)]), n=6)
    g += tube(noz, 0.0045, white, segs=12, scale=np.linspace(1.0, 0.45, len(noz)))
    b.add(g.rotate(-70, 0, 0))
    lab = DecalCanvas(0.075, 0.07, ppm=6000)
    lab.rect(0, 0, 0.075, 0.018, color=TEAL)
    lab.text(0.0375, 0.0095, "IRRIGATION", 0.008, fnt="label", color=(255, 255, 255))
    lab.text(0.0375, 0.032, "SALINE 0.9%", 0.009, fnt="label", color=INK)
    lab.text(0.0375, 0.045, "STERILE  ·  500 mL", 0.0052, fnt="label-semi", color=(90, 98, 102))
    lab.barcode(0.016, 0.053, 0.043, 0.011, seed=11, color=INK)
    n = np.array([0, math.sin(math.radians(20)), math.cos(math.radians(20))])
    b.decal(lab, center=tuple(n * 0.0325 + np.array([0, -0.015, 0.005])), normal=tuple(n), up=(0, 1, 0), mats=["squeeze"], depth=0.03)
    b.col_box((-0.033, -0.085, -0.045), (0.033, 0.10, 0.04))


@prop("nz_amb_forceps", atlas=512, lod=35, hd=6, doc=_hand("Extraction forceps"))
def forceps(b):
    b.add(_pliers(m_steel(b), 0.17, 0.062, open_deg=5, ratchet=True))
    b.col_box((-0.035, -0.12, -0.006), (0.035, 0.065, 0.006), "METAL_SOLID_SMALL")


@prop("nz_amb_needle_driver", atlas=512, lod=35, hd=6, doc=_hand("Needle driver holding a curved needle"))
def needle_driver(b):
    steel, chrome = m_steel(b), m_chrome(b)
    b.add(_pliers(steel, 0.16, 0.042, open_deg=1.5, ratchet=True))
    a = np.radians(np.linspace(-20, 170, 22))
    arc = np.stack([0.011 * np.cos(a), np.full_like(a, 0.040), 0.011 * np.sin(a)], axis=1)
    b.add(tube(arc, 0.0006, chrome, segs=8, scale=np.linspace(1.0, 0.25, len(arc))))
    b.col_box((-0.035, -0.13, -0.006), (0.035, 0.045, 0.014), "METAL_SOLID_SMALL")


@prop("nz_amb_suture_thread", atlas=256, lod=25, hd=5, doc={
    "title": "Suture thread segment (0.10 m)", "origin": "one end of the segment", "axes": "runs along +Y; chain segments end to end",
    "attach": "scale is fixed: rotate each segment towards the next anchor"})
def suture_thread(b):
    th = b.mat("nylon", color=(34, 44, 92), spec=0.5, gloss=0.6, bump="ribs_u", bump_amp=0.00001, bump_scale=0.0004)
    p = catmull(np.array([(0, 0, 0), (0.0008, 0.03, 0.0012), (-0.0006, 0.07, 0.0010), (0, 0.10, 0)]), n=6)
    b.add(tube(p, 0.0007, th, segs=6))
    b.col_box((-0.002, 0, -0.002), (0.002, 0.10, 0.003))


@prop("nz_amb_gauze_pad", atlas=512, lod=35, hd=6, doc={
    "title": "Sterile gauze pad 10 x 10 cm", "origin": "centre of the lower face", "axes": "flat in XY, +Z up", "attach": "lies on skin or a tray"})
def gauze_pad(b):
    m = b.mat("gauze", color=(243, 244, 240), spec=0.05, gloss=0.1, bump="fabric", bump_amp=0.00016, bump_scale=0.0014, grain=0.04, grain_scale=0.02, edge=0.1)
    for k, (rot, w) in enumerate(((0, 0.100), (1.5, 0.099), (-2, 0.098), (0.8, 0.0985))):
        b.add(box((w, w, 0.0022), m, r=0.0009, seg=1, center=(0, 0, 0.0011 + k * 0.0021)).rotate(0, 0, rot))
    b.col_box((-0.05, -0.05, 0), (0.05, 0.05, 0.009), "PLASTIC_HIGH_DENSITY")


@prop("nz_amb_burn_sprayer", atlas=512, lod=40, hd=7, doc=_hand("Burn cooling sprayer"))
def burn_sprayer(b):
    white, teal, blk = m_white_plastic(b), m_teal(b), m_black_plastic(b)
    g = lathe([(0, -0.115), (0.027, -0.115), (0.030, -0.111), (0.030, 0.0), (0.027, 0.014), (0.013, 0.024), (0.013, 0.034), (0, 0.034)], white, segs=36, smooth_angle=40)
    g += cylinder(0.016, 0.018, teal, segs=28, bevel=0.002, z0=0.028)
    g += box((0.026, 0.074, 0.030), teal, r=0.007, seg=3, center=(0, 0.016, 0.060))
    g += cylinder(0.008, 0.012, blk, segs=20, bevel=0.001).rotate(-90, 0, 0).translate(0, 0.053, 0.062)
    trig = polyline_fillet([(0, 0.034, 0.048), (0, 0.040, 0.028), (0, 0.030, 0.006)], 0.008, 5)
    g += tube(trig, 0.0045, blk, segs=10)
    b.add(g)
    lab = DecalCanvas(0.07, 0.075, ppm=6000)
    lab.rect(0, 0, 0.07, 0.02, color=(36, 104, 196))
    lab.text(0.035, 0.0105, "BURN COOL", 0.0085, fnt="label", color=(255, 255, 255))
    lab.text(0.035, 0.036, "HYDROGEL", 0.009, fnt="label", color=INK)
    lab.text(0.035, 0.050, "COOLING SPRAY  ·  250 mL", 0.0042, fnt="label-semi", color=(90, 98, 102))
    lab.barcode(0.014, 0.058, 0.042, 0.011, seed=23, color=INK)
    b.decal(lab, center=(0, 0.0301, -0.055), normal=(0, 1, 0), mats=["white_plastic"], depth=0.03)
    b.col_cyl((0, 0, -0.04), 0.03, 0.15, "z", "PLASTIC_HIGH_DENSITY")
    b.col_box((-0.013, -0.02, 0.03), (0.013, 0.06, 0.075))


@prop("nz_amb_debrider", atlas=512, lod=35, hd=6, doc=_hand("Eschar debridement blade"))
def debrider(b):
    steel, grip, teal = m_steel(b), m_grip(b), m_teal(b)
    b.add(box((0.018, 0.115, 0.010), grip, r=0.004, seg=3, center=(0, -0.03, 0)))
    b.add(box((0.0184, 0.012, 0.0104), teal, r=0.003, seg=2, center=(0, 0.034, 0)))
    b.add(box((0.009, 0.045, 0.004), steel, r=0.001, seg=1, center=(0, 0.060, 0)))
    b.add(box((0.062, 0.026, 0.0035), steel, r=0.001, seg=1, center=(0, 0.090, 0)))
    b.add(extrude(np.array([(0.0, 0.0), (0.0016, 0.0), (0.0002, 0.012), (0.0, 0.012)]), 0.060, m_chrome(b)).rotate(0, 90, 0).translate(-0.030, 0.102, 0))
    b.col_box((-0.031, -0.09, -0.006), (0.031, 0.115, 0.006), "METAL_SOLID_SMALL")


@prop("nz_amb_dermatome", atlas=1024, lod=40, hd=7, doc=_hand("Battery dermatome for skin grafts"))
def dermatome(b):
    white, blk, steel, teal, chrome = m_white_plastic(b), m_black_plastic(b), m_steel(b), m_teal(b), m_chrome(b)
    g = lathe([(0, -0.10), (0.015, -0.10), (0.019, -0.095), (0.0195, -0.02), (0.017, 0.02), (0.018, 0.05), (0.014, 0.062), (0, 0.062)], white, segs=36, smooth_angle=40)
    for z in (-0.075, -0.063, -0.051, -0.039):
        g += torus(0.0194, 0.0013, blk, segs=36, tube_segs=6).translate(0, 0, z)
    g += cylinder(0.0155, 0.022, blk, segs=28, bevel=0.002, z0=-0.121)
    b.add(_along_y(g))
    b.add(box((0.030, 0.030, 0.022), steel, r=0.005, seg=2, center=(0, 0.072, -0.002)))
    b.add(box((0.118, 0.034, 0.016), steel, r=0.004, seg=2, center=(0, 0.098, -0.006)))
    b.add(box((0.108, 0.010, 0.0012), chrome, center=(0, 0.118, -0.0125)))
    b.add(cylinder(0.005, 0.104, blk, segs=16).rotate(0, 90, 0).translate(-0.052, 0.122, -0.002))
    for sx in (-1, 1):
        b.add(knob(teal, 0.013, 0.008).rotate(0, sx * 90, 0).translate(sx * 0.059, 0.098, -0.004))
    b.add(button(teal, 0.012, 0.003).translate(0, 0.01, 0.0165))
    lab = DecalCanvas(0.05, 0.014, ppm=7000)
    lab.text(0.025, 0.005, "DERMATOME", 0.0058, fnt="label", color=INK)
    lab.text(0.025, 0.0108, "0.2 - 0.6 mm", 0.0034, fnt="label-semi", color=(90, 98, 102))
    b.decal(lab, center=(0, -0.012, 0.0195), normal=(0, 0, 1), up=(1, 0, 0), mats=["white_plastic"], depth=0.008)
    b.col_box((-0.06, -0.12, -0.02), (0.06, 0.125, 0.02), "METAL_SOLID_SMALL")


@prop("nz_amb_mesher", atlas=1024, lod=50, hd=8, static=True, doc={
    "title": "Skin graft mesher with two carriers (1:1.5 and 1:3)", "origin": "bottom centre", "axes": "the graft runs through along Y, crank on +X",
    "attach": "stands on a tray; graft carrier plane z = 0.062, enters at (0, -0.10), leaves at (0, 0.10)"})
def mesher(b):
    st, chrome, blk, teal = m_stainless(b), m_chrome(b), m_black_plastic(b), m_teal(b)
    b.add(box((0.21, 0.17, 0.012), st, r=0.004, seg=2, center=(0, 0, 0.006)))
    for sx in (-1, 1):
        side = extrude(np.array([(-0.075, 0.0), (0.075, 0.0), (0.045, 0.112), (-0.045, 0.112)]), 0.012, st, bevel=0.002, bevel_seg=1)
        side.transform(np.array([[0, 0, 1.0], [1.0, 0, 0], [0, 1.0, 0]]))
        b.add(side.translate(sx * 0.090 - 0.006, 0, 0.012))
    for z, m in ((0.044, chrome), (0.086, chrome)):
        b.add(cylinder(0.017, 0.166, m, segs=36).rotate(0, 90, 0).translate(-0.083, 0, z))
        for k in range(14):
            b.add(torus(0.0171, 0.0009, m, segs=30, tube_segs=5).rotate(0, 90, 0).translate(-0.072 + k * 0.011, 0, z))
    b.add(tube(np.array([(-0.09, 0, 0.118), (0.09, 0, 0.118)]), 0.006, st, segs=12))
    crank = polyline_fillet([(0.098, 0, 0.086), (0.128, 0, 0.086), (0.128, 0.05, 0.150), (0.150, 0.05, 0.150)], 0.008, 5)
    b.add(tube(crank, 0.005, chrome, segs=12))
    b.add(cylinder(0.011, 0.045, blk, segs=20, bevel=0.003).rotate(0, 90, 0).translate(0.147, 0.05, 0.150))
    carrier = b.mat("carrier", color=(214, 232, 236), spec=0.4, gloss=0.6, bump="ribs", bump_amp=0.0002, bump_scale=0.003, edge=0.2)
    b.add(box((0.135, 0.22, 0.0022), carrier, r=0.0008, seg=1, center=(0, 0.0, 0.0645)))
    for k, (t, c) in enumerate((("1 : 1.5", TEAL), ("1 : 3", (36, 104, 196)))):
        b.add(box((0.05, 0.004, 0.022), teal, r=0.001, seg=1, center=(-0.04 + k * 0.08, -0.084, 0.024)))
        dc = DecalCanvas(0.05, 0.022, ppm=6000)
        dc.rect(0, 0, 0.05, 0.022, color=c)
        dc.text(0.025, 0.011, t, 0.013, fnt="label", color=(255, 255, 255))
        b.decal(dc, center=(-0.04 + k * 0.08, -0.0861, 0.024), normal=(0, -1, 0), mats=["teal"], depth=0.004)
    b.col_box((-0.105, -0.085, 0), (0.105, 0.085, 0.125), "METAL_SOLID_SMALL")


@prop("nz_amb_guidewire", atlas=512, alpha_atlas=256, lod=35, hd=6, doc=_hand("Catheter handpiece with guidewire"))
def guidewire(b):
    white, teal, chrome, blue = m_white_plastic(b), m_teal(b), m_chrome(b), b.mat("cath", color=(38, 96, 170), spec=0.4, gloss=0.6)
    g = lathe([(0, -0.055), (0.007, -0.055), (0.0095, -0.050), (0.0095, 0.018), (0.006, 0.030), (0.004, 0.040), (0, 0.040)], white, segs=28, smooth_angle=40)
    g += lathe([(0, -0.012), (0.0125, -0.012), (0.0130, -0.010), (0.0130, 0.004), (0.0125, 0.006), (0, 0.006)], teal, segs=28, smooth_angle=30)
    b.add(_along_y(g))
    b.add(tube(np.array([(0, 0.004, 0.006), (0, -0.014, 0.024)]), 0.0042, white, segs=14))
    b.add(cylinder(0.0055, 0.007, teal, segs=18).rotate(45, 0, 0).translate(0, -0.014, 0.024))
    b.add(tube(catmull(np.array([(0, 0.038, 0), (0, 0.09, 0.001), (0.004, 0.14, -0.002), (0.0, 0.19, -0.010)]), n=8), 0.0016, blue, segs=8))
    b.add(tube(catmull(np.array([(0, 0.188, -0.010), (-0.004, 0.225, -0.017), (0.002, 0.245, -0.017), (0.008, 0.240, -0.013)]), n=8), 0.0005, chrome, segs=6))
    b.add(tube(catmull(np.array([(0, -0.055, 0), (0.01, -0.10, 0.004), (0.04, -0.14, 0.0), (0.05, -0.10, -0.004), (0.02, -0.08, -0.002)]), n=10), 0.0005, chrome, segs=6))
    b.col_box((-0.014, -0.06, -0.014), (0.014, 0.20, 0.03))
