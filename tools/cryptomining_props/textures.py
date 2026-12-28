"""Procedural materials for the nayzeee-cryptomining props: tiling diffuse/normal/specular sets, one decal
atlas and the emissive colours. Everything is generated, nothing is copied from anywhere."""
import io
import math
import os
import struct

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
P = 'nzg_'                      # texture name prefix inside nayzeee_cryptomining_txd.ytd
TEAL = (8, 175, 162)

# name -> shader, texture, uv tile size in metres, specular parameters
MATS = {
    'black_alu': dict(tex='black_alu', tile=.35, spec=.55, fall=45, bump=.6),
    'dark_alu': dict(tex='dark_alu', tile=.40, spec=.75, fall=60, bump=.6),
    'charcoal': dict(tex='charcoal', tile=.45, spec=.6, fall=45, bump=.7),
    'steel': dict(tex='steel', tile=.40, spec=.7, fall=55, bump=.5),
    'nickel': dict(tex='nickel', tile=.25, spec=1.0, fall=90, bump=.5),
    'copper': dict(tex='copper', tile=.20, spec=.9, fall=70, bump=.5),
    'gold': dict(tex='gold', tile=.10, spec=1.0, fall=80, bump=.2),
    'plastic': dict(tex='plastic', tile=.20, spec=.3, fall=25, bump=.5),
    'fanblade': dict(tex='fanblade', tile=.20, spec=.35, fall=30, bump=.4),
    'rubber': dict(tex='rubber', tile=.15, spec=.08, fall=8, bump=.7),
    'fins': dict(tex='fins', tile=.06, spec=.7, fall=50, bump=1.2),
    'hex': dict(tex='hex', tile=.09, spec=.5, fall=40, bump=1.2),
    'mesh': dict(tex='mesh', tile=.05, spec=.35, fall=30, bump=1.0),
    'crate': dict(tex='crate', tile=.40, spec=.28, fall=22, bump=1.0),
    'knurl': dict(tex='knurl', tile=.012, spec=.4, fall=30, bump=1.4),
    'pcb': dict(tex='pcb', tile=.30, spec=.45, fall=40, bump=1.0),
    'teal': dict(tex='teal', tile=.20, spec=.6, fall=50, bump=.4),
    'glass_off': dict(tex='glass_off', tile=.20, spec=.9, fall=110, bump=.0),
    'atlas': dict(tex='atlas', tile=1.0, spec=.55, fall=50, bump=1.0),
    'safety': dict(tex='safety', tile=.40, spec=.45, fall=35, bump=.6),
    'red': dict(tex='red', tile=.40, spec=.6, fall=50, bump=.5),
    'grey': dict(tex='grey', tile=.45, spec=.35, fall=28, bump=.6),
    'cable': dict(tex='cable', tile=.04, spec=.22, fall=16, bump=1.0),
    'wood': dict(tex='wood', tile=.80, spec=.18, fall=14, bump=1.0),
    'atlas2': dict(tex='atlas2', tile=1.0, spec=.45, fall=40, bump=.6),
    'glass': dict(tex='glass', tile=1.0, spec=1.0, fall=140, bump=.0, alpha=1),
    'dust': dict(tex='dust', tile=.50, spec=.03, fall=4, bump=.6, alpha=1),
    # emissive (diffuse only shader)
    'fluid': dict(tex='fluid', tile=.60, em=1.3, alpha=1),
    'em_green': dict(tex='em_green', tile=1.0, em=6.0),
    'em_lcd': dict(tex='lcd', tile=1.0, em=1.8),
    'em_teal': dict(tex='em_teal', tile=1.0, em=5.0),
    'em_amber': dict(tex='em_amber', tile=1.0, em=6.0),
    'em_red': dict(tex='em_red', tile=1.0, em=6.0),
    'em_screen': dict(tex='screen', tile=1.0, em=2.2),
    # companion shells (own dictionary)
    'epoxy': dict(tex='epoxy', tile=4.8, spec=.6, fall=55, bump=.7, txd='shell'),
    'wall': dict(tex='wall', tile=4.8, spec=.14, fall=14, bump=1.0, txd='shell'),
    'panel': dict(tex='panel', tile=1.2, spec=.45, fall=35, bump=1.2, txd='shell'),
    'ceiling': dict(tex='ceiling', tile=2.4, spec=.12, fall=14, bump=1.1, txd='shell'),
    'duct': dict(tex='duct', tile=1.2, spec=.7, fall=50, bump=.7, txd='shell'),
    's_steel': dict(tex='s_steel', tile=.8, spec=.5, fall=40, bump=.6, txd='shell'),
    's_dark': dict(tex='s_dark', tile=.8, spec=.35, fall=30, bump=.6, txd='shell'),
    's_door': dict(tex='s_door', tile=1.0, spec=.4, fall=30, bump=1.0, txd='shell'),
    's_line': dict(tex='s_line', tile=1.0, spec=.3, fall=20, bump=.4, txd='shell'),
    's_hazard': dict(tex='s_hazard', tile=.6, spec=.3, fall=20, bump=.4, txd='shell'),
    's_cable': dict(tex='s_cable', tile=.10, spec=.2, fall=16, bump=1.0, txd='shell'),
    's_tube': dict(tex='s_tube', tile=1.0, spec=.4, fall=30, bump=.0, txd='shell'),
    's_atlas': dict(tex='s_atlas', tile=1.0, spec=.2, fall=20, bump=.2, alpha=1, txd='shell'),
    's_glass': dict(tex='s_glass', tile=1.0, spec=1.0, fall=140, bump=.0, alpha=1, txd='shell'),
    's_light': dict(tex='s_light', tile=1.0, em=7.0, txd='shell'),
    's_exit': dict(tex='s_exit', tile=1.0, em=1.6, txd='shell'),
    's_teal': dict(tex='s_teal', tile=1.0, em=3.0, txd='shell'),
}


def font(name, size):
    return ImageFont.truetype(os.path.join(HERE, 'fonts', name), int(size))


BOLD, REG, MONO = 'DejaVuSans-Bold.ttf', 'DejaVuSans.ttf', 'DejaVuSansMono.ttf'


# ── noise helpers (all tile) ───────────────────────────────────────────────
def rng(seed):
    return np.random.default_rng(seed)


def blur(a, sx, sy):
    f = np.fft.fft2(a)
    fy, fx = np.fft.fftfreq(a.shape[0])[:, None], np.fft.fftfreq(a.shape[1])[None, :]
    out = np.real(np.fft.ifft2(f * np.exp(-2 * (math.pi ** 2) * ((fx * sx) ** 2 + (fy * sy) ** 2))))
    return (out - out.mean()) / (out.std() + 1e-9)


def grain(n, seed, sx=.7, sy=.7):
    return blur(rng(seed).standard_normal((n, n)), sx, sy)


def tint(base, *layers):
    out = np.ones(layers[0][0].shape + (3,)) * np.asarray(base, float)
    for arr, amp in layers:
        out = out + (arr * amp)[..., None]
    return out


def normal_from(h, strength):
    """Tangent space normal map, green = +v (DirectX style, what the game expects)."""
    dx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * .5 * strength
    dy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * .5 * strength
    n = np.stack([-dx, -dy, np.ones_like(h)], -1)
    return n / np.linalg.norm(n, axis=-1, keepdims=True)


def metal(n, seed, base, streak=4.0, grainamp=1.6, spec=.6, height=.05, long=90):
    s, l, g = grain(n, seed, long, .6), grain(n, seed + 1, 60, 40), grain(n, seed + 2)
    return tint(base, (s, streak), (l, streak * .16), (g, grainamp)), spec + s * .03 + l * .012, s * height + g * height * .4


def matte(n, seed, base, amp=1.8, spec=.35, height=.12, cloud=1.5):
    g, l = grain(n, seed, .8, .8), grain(n, seed + 1, 50, 50)
    return tint(base, (g, amp), (l, cloud * .5)), spec + l * .01 + g * .02, g * height


def tiles():
    """name -> (diffuse float rgb, spec 0..1, height) ; diffuse only entries hold None."""
    n = 512
    yy, xx = np.mgrid[0:n, 0:n] / n
    T = {}
    T['black_alu'] = matte(n, 10, (24, 25, 28), 1.6, .42, .10)
    T['dark_alu'] = metal(n, 20, (50, 52, 57), 3.4, 1.2, .62)
    T['charcoal'] = metal(n, 30, (60, 62, 66), 4.2, 1.6, .5, .08, 70)
    T['steel'] = metal(n, 40, (122, 125, 130), 5.0, 2.0, .62)
    T['nickel'] = metal(n, 50, (150, 152, 157), 5.0, 1.6, .8)
    T['copper'] = metal(n, 60, (176, 104, 66), 5.0, 2.0, .75)
    T['gold'] = metal(n, 70, (206, 166, 72), 3.0, 1.2, .85, .02)
    T['plastic'] = matte(n, 80, (19, 20, 22), 1.4, .3, .16)
    T['fanblade'] = matte(n, 85, (31, 33, 37), 1.4, .38, .06)
    T['rubber'] = matte(n, 90, (17, 17, 18), 2.2, .1, .3)
    T['teal'] = metal(n, 95, TEAL, 3.0, 1.4, .55, .03)
    T['glass_off'] = matte(n, 97, (11, 24, 25), .4, .8, .0, .6)
    # aluminium fin stack: 16 fins per tile, dark gaps
    f = (xx * 16) % 1
    fin = np.clip(1 - np.abs(f - .5) * 3.2, 0, 1) ** .7
    g = grain(n, 101)
    T['fins'] = (tint((16, 17, 19), (fin, 104), (g, 1.6)), .15 + fin * .6, fin * 3.0)
    # honeycomb perforation: 6 x (6/sqrt3*...) cells, tileable
    nx, ny, r3 = 7, 4, 7 / 4           # 7 columns x 4 double rows is hexagonal to within 1%
    d = np.full((n, n), 9.0)
    for j in range(-1, ny + 1):
        for i in range(-1, nx + 1):
            for o in (0, .5):
                dx, dy = np.abs(xx * nx - i - o), np.abs(yy * ny - j - o) * r3
                d = np.minimum(d, np.maximum(dx, dx * .5 + dy * .866))
    hole = 1 - np.clip((d - .38) / .04, 0, 1)
    rim = np.exp(-((d - .44) / .03) ** 2)
    T['hex'] = (tint((38, 40, 44), (hole, -32), (rim, 16), (g, 1.2)), np.clip(.5 - hole * .48, 0, 1), -hole * 5)
    m = (np.abs(np.sin(xx * math.pi * 24)) ** .5 * np.abs(np.sin(yy * math.pi * 24)) ** .5)
    T['mesh'] = (tint((44, 46, 50), (m, -34), (g, 1.2)), .42 - m * .38, -m * 2.5)
    # leather grain ABS for the flight case
    c = grain(n, 110, 2.2, 2.2)
    T['crate'] = (tint((27, 28, 31), (c, 2.4), (g, 1.2)), .3 + c * .04, c * .55)
    kn = np.abs(((xx + yy) * 2) % 1 - .5) + np.abs(((xx - yy) * 2) % 1 - .5)
    T['knurl'] = (tint((22, 23, 25), (kn, 22), (g, 1)), .3 + kn * .2, kn * 9)
    T['pcb'] = pcb(1024)
    T['safety'] = metal(n, 300, (206, 158, 40), 3, 2.0, .45, .05)
    T['red'] = metal(n, 304, (170, 34, 32), 2.4, 1.6, .55, .04)
    T['grey'] = matte(n, 308, (112, 116, 120), 1.8, .35, .10)
    cb = np.abs((yy * 6) % 1 - .5) * 2
    T['cable'] = (tint((18, 19, 21), (1 - cb, 16), (g, 1.2)), .22 + (1 - cb) * .1, -cb ** 2 * 5)
    w1, w2 = grain(n, 312, 120, 2.2), grain(n, 313, 180, 9)
    T['wood'] = (tint((168, 132, 88), (w1, 10), (w2, 8), (g, 2)), .18 + w1 * .02, w1 * .5)
    T['glass'] = (np.full((64, 64, 4), (170, 214, 212, 30.0)), np.ones((64, 64)), np.zeros((64, 64)))
    cl, fi = grain(n, 320, 10, 10), grain(n, 321, 1.2, 1.2)
    al = np.clip(.58 + cl * .14 + fi * .10, .12, .95) * 255
    T['dust'] = (np.concatenate([tint((122, 114, 102), (cl, 7), (fi, 7)), al[..., None]], -1), .04 + fi * .01, fi * .7 + cl * .4)
    return T


def line_dist(v, step):
    """distance to the nearest multiple of step, in units of v"""
    f = (v / step) % 1
    return np.minimum(f, 1 - f) * step


def scratches(n, seed, count, length, width=1):
    im = Image.new('L', (n, n), 0)
    d, r = ImageDraw.Draw(im), rng(seed)
    for _ in range(count):
        x, y, a, ln = r.uniform(0, n), r.uniform(0, n), r.uniform(0, math.pi), r.uniform(.2, 1) * length
        bend, pts = r.normal(0, .35), []
        for k in range(9):
            t = k / 8
            pts.append((x + math.cos(a + bend * t) * ln * t, y + math.sin(a + bend * t) * ln * t))
        v = int(r.uniform(60, 255))
        for ox in (-n, 0, n):
            for oy in (-n, 0, n):
                q = [(px + ox, py + oy) for px, py in pts]
                if max(p[0] for p in q) > 0 and min(p[0] for p in q) < n and max(p[1] for p in q) > 0 and min(p[1] for p in q) < n:
                    d.line(q, fill=v, width=width, joint='curve')
    return np.asarray(im, float) / 255


def shell_tiles():
    T = {}
    # floor: worn grey epoxy, saw cut joints every 2.4 m, tyre marks, scratches, dull stains
    n = 2048
    yy, xx = np.mgrid[0:n, 0:n] / n * 4.8
    g, m, l = grain(n, 200, .8, .8), grain(n, 201, 14, 14), grain(n, 203, 130, 130)
    fleck = (grain(n, 202, 1.1, 1.1) > 2.0).astype(float)
    joint = np.exp(-(np.minimum(line_dist(xx, 2.4), line_dist(yy, 2.4)) / .006) ** 2)
    tyre, scr = blur(scratches(n, 5, 9, 1100, 34), 9, 9).clip(0, 4), scratches(n, 6, 420, 260, 1)
    stain = np.clip(grain(n, 204, 70, 70) - 1.25, 0, 1)
    T['epoxy'] = (tint((82, 85, 89), (l, 2.6), (m, 1.9), (g, 1.7), (fleck, 17), (tyre, -2.2), (scr, 13), (stain, -13), (joint, -48)),
                  np.clip(.60 + l * .03 - m * .02 - tyre * .05 - stain * .22 - scr * .18 - joint * .5, 0, 1), g * .03 + m * .05 - scr * .5 - joint * 5)
    # wall: cast concrete panels 2.4 x 1.2 m with tie holes, faint streaks from the joints
    g, m, l = grain(n, 210, .8, .8), grain(n, 211, 9, 9), grain(n, 212, 150, 90)
    st = grain(n, 213, 3, 220)
    dj = np.minimum(line_dist(xx, 2.4), line_dist(yy, 1.2))
    joint, edge = np.exp(-(dj / .007) ** 2), np.exp(-(dj / .05) ** 2)
    hole = np.exp(-(np.hypot(line_dist(xx - .6, 1.2), line_dist(yy - .3, .6)) / .016) ** 4)
    pores = (grain(n, 214, 1.6, 1.6) > 2.5).astype(float)
    T['wall'] = (tint((104, 107, 110), (l, 3.2), (m, 2.1), (g, 2.2), (st, 1.7), (pores, -22), (edge, -4), (joint, -46), (hole, -42)),
                 np.clip(.16 + m * .012 - joint * .14 - hole * .14, 0, 1), g * .12 + m * .22 - pores * 1.6 - joint * 6 - hole * 6)
    n = 1024
    yy, xx = np.mgrid[0:n, 0:n] / n
    g, l = grain(n, 220, .8, .8), grain(n, 221, 50, 50)
    # wall cladding: trapezoid profile, 6 ribs a tile, fasteners
    f = (xx * 6) % 1
    rib = np.clip((np.abs(f - .5) - .22) / .09, 0, 1)
    scr = np.exp(-(np.hypot((f - .5) / 6, line_dist(yy, .5)) / .007) ** 4)
    seam = np.exp(-(line_dist(yy, 1.0) / .003) ** 2)
    T['panel'] = (tint((52, 55, 60), (rib, -9), (l, 1.8), (g, 1.2), (scr, 40), (seam, -26), (grain(n, 222, .7, 50), 1.1)),
                  np.clip(.42 + rib * .05 + scr * .3 - seam * .3 + l * .01, 0, 1), -rib * 22 + scr * 3 + g * .05 - seam * 5)
    # roof deck: wide profile across, purlin shadow line
    f = (yy * 8) % 1
    rib = np.clip((np.abs(f - .5) - .16) / .12, 0, 1)
    T['ceiling'] = (tint((70, 73, 77), (rib, -20), (l, 1.6), (g, 1.8)), np.clip(.16 + rib * .04, 0, 1), -rib * 18 + g * .1)
    # galvanised sheet: spangle from the nearest of random crystal centres
    r = rng(230)
    p, br = r.uniform(0, 1, (420, 2)), r.uniform(-1, 1, 420)
    best, who = np.full((n // 2, n // 2), 9.0), np.zeros((n // 2, n // 2), int)
    y2, x2 = np.mgrid[0:n // 2, 0:n // 2] / (n // 2)
    for k, (px, py) in enumerate(p):
        dx, dy = np.abs(x2 - px), np.abs(y2 - py)
        d = np.hypot(np.minimum(dx, 1 - dx), np.minimum(dy, 1 - dy))
        w = d < best
        best[w], who[w] = d[w], k
    sp = np.kron(br[who], np.ones((2, 2)))
    seam = np.exp(-(line_dist(xx, 1.0) / .006) ** 2)
    T['duct'] = (tint((136, 140, 145), (sp, 7), (l, 3), (g, 1.5), (seam, -40)), np.clip(.62 + sp * .12 + l * .02 - seam * .3, 0, 1), g * .04 + sp * .06 + seam * 6)
    fy = (yy * 10) % 1
    rib = np.clip(np.abs(fy - .5) * 2, 0, 1) ** .7
    kick = (yy > .86).astype(float)
    T['s_door'] = (tint((64, 67, 72), (rib * (1 - kick), 13), (g, 1.4), (l, 2), (kick, -14), (scratches(n, 7, 60, 200), 12)), np.clip(.4 + rib * .06, 0, 1), rib * (1 - kick) * 9)
    n = 512
    yy, xx = np.mgrid[0:n, 0:n] / n
    g, l = grain(n, 240, .8, .8), grain(n, 241, 40, 40)
    for k in ('duct', 's_door'):
        T[k] = tuple(v.reshape(n, 2, n, 2, -1).mean((1, 3)).squeeze() for v in T[k])
    T['s_steel'] = metal(n, 210, (118, 121, 126), 5, 2, .55)
    T['s_dark'] = matte(n, 215, (33, 34, 38), 1.6, .35, .12)
    worn = np.clip(grain(n, 242, 3, 3) - 1.35, 0, 1)
    T['s_line'] = (tint((168, 170, 166), (g, 3), (l, 3), (worn, -70)), .3 - worn * .1, g * .08 - worn * 1.5)
    st = (((xx + yy) * 2) % 1 < .5).astype(float)
    T['s_hazard'] = (tint((26, 27, 29), (st, 160), (g, 2), (worn, -30)) * np.stack([np.ones_like(st), 1 - st * .22, 1 - st * .78], -1), .3 - worn * .1, g * .06 - worn)
    c = np.abs((yy * 4) % 1 - .5) * 2
    T['s_cable'] = (tint((20, 21, 23), (1 - c, 14), (g, 1.4)), .25 + (1 - c) * .1, -c ** 2 * 6)
    T['s_tube'] = matte(n, 246, (150, 156, 158), 1, .4, 0)
    a = np.full((64, 64, 4), (150, 190, 190, 26.0))
    T['s_glass'] = (a, np.ones((64, 64)), np.zeros((64, 64)))
    T['s_atlas'] = shell_decals()
    return T


SREG = {  # x, y, w, h in the 1024 px decal sheet of the shells
    'sA': (0, 0, 160, 200), 'sB': (168, 0, 160, 200), 'sC': (336, 0, 160, 200), 'sD': (504, 0, 160, 200), 'sE': (672, 0, 160, 200), 'sF': (840, 0, 160, 200),
    'volt': (0, 210, 200, 280), 'fire': (210, 210, 200, 200), 'ear': (420, 210, 200, 280), 'noentry': (630, 210, 200, 200), 'wet': (0, 500, 200, 200),
    'z_gen': (0, 710, 700, 90), 'z_cool': (0, 806, 700, 90), 'z_ctrl': (0, 902, 700, 90), 'arrow': (720, 700, 200, 290), 'grime': (420, 500, 500, 190),
}


def shell_decals():
    n = 1024
    img = Image.new('RGBA', (n, n), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    c = lambda k: (SREG[k][0] + SREG[k][2] / 2, SREG[k][1] + SREG[k][3] / 2)  # noqa: E731
    box = lambda k, i=0: [SREG[k][0] + i, SREG[k][1] + i, SREG[k][0] + SREG[k][2] - i, SREG[k][1] + SREG[k][3] - i]  # noqa: E731
    paint = (176, 180, 176, 215)
    for ch in 'ABCDEF':
        d.text(c('s' + ch), ch, font=font(BOLD, 190), fill=paint, anchor='mm')
    Y, K, W = (222, 176, 46, 255), (22, 22, 24, 255), (232, 234, 232, 255)
    for k, t1, t2 in (('volt', 'DANGER', 'HIGH VOLTAGE'), ('ear', 'WARNING', 'WEAR EAR PROTECTION')):
        d.rounded_rectangle(box(k, 2), 12, fill=W)
        x, y = c(k)
        d.polygon([(x, y - 110), (x - 74, y + 18), (x + 74, y + 18)], fill=K)
        d.polygon([(x, y - 90), (x - 58, y + 8), (x + 58, y + 8)], fill=Y)
        if k == 'volt':
            d.polygon([(x + 10, y - 70), (x - 20, y - 26), (x - 2, y - 26), (x - 12, y + 2), (x + 22, y - 36), (x + 4, y - 36)], fill=K)
        else:
            d.arc([x - 26, y - 56, x + 26, y - 4], 180, 360, fill=K, width=7)
            d.rounded_rectangle([x - 32, y - 34, x - 18, y - 6], 5, fill=K)
            d.rounded_rectangle([x + 18, y - 34, x + 32, y - 6], 5, fill=K)
        d.text((x, y + 50), t1, font=font(BOLD, 32), fill=K, anchor='mm')
        for i, w in enumerate((t2.split(' ') if k == 'volt' else ['WEAR EAR', 'PROTECTION'])):
            d.text((x, y + 82 + i * 26), w, font=font(BOLD, 22), fill=K, anchor='mm')
    R = (190, 38, 36, 255)
    d.rounded_rectangle(box('fire', 2), 12, fill=R)
    x, y = c('fire')
    d.rounded_rectangle([x - 26, y - 34, x + 14, y + 66], 12, fill=W)
    d.rectangle([x - 14, y - 52, x + 2, y - 34], fill=W)
    d.line([(x + 2, y - 46), (x + 40, y - 60), (x + 52, y - 10)], fill=W, width=9)
    d.rounded_rectangle(box('noentry', 2), 12, fill=W)
    x, y = c('noentry')
    d.ellipse([x - 78, y - 78, x + 78, y + 78], fill=R)
    d.rectangle([x - 54, y - 15, x + 54, y + 15], fill=W)
    d.rounded_rectangle(box('wet', 2), 12, fill=Y)
    x, y = c('wet')
    d.text((x, y - 24), '80 dB', font=font(BOLD, 50), fill=K, anchor='mm')
    d.text((x, y + 36), 'FANS START', font=font(BOLD, 24), fill=K, anchor='mm')
    for k, t in (('z_gen', 'GENERATOR BAY'), ('z_cool', 'COOLING'), ('z_ctrl', 'CONTROL ROOM')):
        d.text((SREG[k][0] + 10, c(k)[1]), t, font=font(BOLD, 74), fill=paint, anchor='lm')
    x, y = c('arrow')
    d.polygon([(x, y - 130), (x - 80, y - 30), (x - 32, y - 30), (x - 32, y + 130), (x + 32, y + 130), (x + 32, y - 30), (x + 80, y - 30)], fill=paint)
    a = np.asarray(img, float).copy()
    worn = np.clip(grain(n, 250, 2.4, 2.4) - 1.1, 0, 1)[..., None]
    keep = np.zeros((n, n, 1))
    for k in ('volt', 'fire', 'ear', 'noentry', 'wet'):
        X, Y_, w, h = SREG[k]
        keep[Y_:Y_ + h, X:X + w] = 1
    a[..., 3:] *= 1 - worn * (1 - keep) * .9
    X, Y_, w, h = SREG['grime']                                   # soft dirt patch for corners and drains
    gy, gx = np.mgrid[0:h, 0:w] / np.array([h, w])[:, None, None] * 2 - 1
    al = np.clip(1 - np.hypot(gx, gy), 0, 1) * np.clip(.6 + grain(1024, 251, 18, 18)[:h, :w] * .35, 0, 1) * 120
    a[Y_:Y_ + h, X:X + w] = np.concatenate([np.full((h, w, 3), 24.0), al[..., None]], -1)
    a[..., :3][a[..., 3] < 1] = 120
    return a, np.full((n, n), .25), np.zeros((n, n))


def pcb(n):
    """Matte dark board (#101318) with fine etched copper and silver traces."""
    img, h = Image.new('RGB', (n, n), (16, 19, 24)), Image.new('L', (n, n), 0)
    d, dh = ImageDraw.Draw(img), ImageDraw.Draw(h)
    r = rng(5)
    cols = [(58, 45, 36), (70, 54, 42), (52, 56, 62), (44, 48, 54)]
    for _ in range(150):                      # bundles of parallel 45 degree routed traces
        x, y = (int(v) for v in r.integers(0, n, 2))
        cnt, pit, col = int(r.integers(2, 9)), 5, cols[int(r.integers(0, 4))]
        path, a = [(x, y)], int(r.integers(0, 8))
        for _ in range(int(r.integers(2, 5))):
            ln, dr = int(r.integers(40, 200)), a * math.pi / 4
            x, y = x + int(math.cos(dr) * ln), y + int(math.sin(dr) * ln)
            path.append((x, y))
            a += int(r.choice([-1, 1]))
        for k in range(cnt):
            q = [(px + k * pit, py + k * pit * (1 if a % 2 else -1)) for px, py in path]
            d.line(q, fill=col, width=2, joint='curve')
            dh.line(q, fill=150, width=2, joint='curve')
            for px, py in (q[0], q[-1]):
                d.ellipse([px - 4, py - 4, px + 4, py + 4], fill=(120, 92, 60))
                d.ellipse([px - 1.5, py - 1.5, px + 1.5, py + 1.5], fill=(10, 11, 13))
                dh.ellipse([px - 4, py - 4, px + 4, py + 4], fill=220)
    for _ in range(420):                      # SMD parts
        x, y = (int(v) for v in r.integers(6, n - 20, 2))
        w, hh = ((12, 7) if r.random() < .5 else (7, 12))
        d.rectangle([x, y, x + w, y + hh], fill=(150, 152, 156))
        inner = [x + 3, y, x + w - 3, y + hh] if w > hh else [x, y + 3, x + w, y + hh - 3]
        d.rectangle(inner, fill=[(24, 24, 26), (104, 80, 60), (38, 40, 44)][int(r.integers(0, 3))])
        dh.rectangle([x, y, x + w, y + hh], fill=255)
    for _ in range(60):
        x, y = (int(v) for v in r.integers(6, n - 60, 2))
        d.text((x, y), '%s%d' % ('RCQLU'[int(r.integers(0, 5))], int(r.integers(1, 420))), font=font(MONO, 12), fill=(120, 124, 128))
    a, ha = np.asarray(img, float), np.asarray(h, float) / 255
    lum = a.mean(-1)
    return a + grain(n, 7)[..., None] * .9, np.clip(.22 + (lum - 20) / 200, 0, 1), ha * 1.6


# ── decal atlas ────────────────────────────────────────────────────────────
ASIZE = 2048
REG_PX = {   # x, y, w, h
    'fan_off': (0, 0, 384, 384), 'fan_blur': (384, 0, 384, 384), 'hub': (768, 0, 128, 128),
    'socket': (896, 0, 256, 256), 'cpu_top': (1152, 0, 384, 384), 'cpu_pads': (1536, 0, 384, 384),
    'io': (0, 400, 640, 176), 'psu_ports': (656, 400, 560, 260), 'ac_in': (1232, 400, 360, 260), 'spec_psu': (1608, 400, 420, 260),
    'gen_readout': (0, 592, 512, 288), 'spec_gen': (528, 680, 420, 200), 'warn': (960, 680, 200, 200), 'crate_label': (1176, 680, 520, 200),
    'fingers': (0, 896, 512, 48), 'pin8': (528, 896, 160, 96), 'tag_f100': (704, 896, 320, 80), 'tag_f140': (1040, 896, 320, 80),
    'tag_f180': (1376, 896, 320, 80), 'm2_top': (0, 1008, 640, 180), 'dimm_label': (656, 1008, 420, 90), 'chip': (1092, 1008, 180, 180),
    'vent': (1288, 1008, 256, 180), 'pin24': (1560, 1008, 256, 72), 'bracket': (1840, 1008, 96, 400),
    'keyboard': (0, 1208, 880, 420), 'touch': (896, 1208, 300, 200), 'louver': (1216, 1208, 384, 384), 'riser': (1616, 1208, 200, 60),
    'stencil3': (0, 1648, 400, 160), 'stencil7': (416, 1648, 400, 160), 'stencil12': (832, 1648, 400, 160), 'hazard': (1248, 1648, 512, 64),
    'switch': (1776, 1424, 160, 200), 'plate': (1248, 1728, 384, 120), 'black': (1960, 0, 64, 64), 'pads': (896, 272, 240, 112),
}


def atlas_uv(name, inset=1.5):
    x, y, w, h = REG_PX[name]
    return ((x + inset) / ASIZE, (y + inset) / ASIZE, (x + w - inset) / ASIZE, (y + h - inset) / ASIZE)


ATLAS = {k: atlas_uv(k) for k in REG_PX}
ATLAS['screen'] = (0.004, 0.004, 0.996, 0.996)          # own texture
ATLAS['full'] = (0, 0, 1, 1)
for _k, (_x, _y, _w, _h) in SREG.items():
    ATLAS[_k] = ((_x + 1) / 1024, (_y + 1) / 1024, (_x + _w - 1) / 1024, (_y + _h - 1) / 1024)
REG2 = {  # second decal sheet of the props, 1024 px
    'main_lbl': (0, 0, 420, 90), 'sub_lbl': (0, 96, 420, 420), 'volt2': (430, 0, 150, 150), 'ups_lcd': (0, 524, 420, 200), 'sol_lcd': (430, 160, 300, 150),
    'thermo': (430, 320, 220, 220), 'meter': (660, 320, 220, 280), 'tablet': (0, 732, 460, 284), 'wand': (470, 560, 180, 140), 'co2': (740, 0, 280, 310),
    'bench_mat': (470, 710, 540, 306), 'parts': (660, 606, 350, 96), 'tank_lbl': (890, 320, 130, 280), 'paste': (590, 0, 140, 150),
}
for _k, (_x, _y, _w, _h) in REG2.items():
    ATLAS[_k] = ((_x + 1) / 1024, (_y + 1) / 1024, (_x + _w - 1) / 1024, (_y + _h - 1) / 1024)


def build_atlas2():
    n = 1024
    img = Image.new('RGB', (n, n), (30, 31, 34))
    d = ImageDraw.Draw(img)

    def at(k):
        x, y, w, h = REG2[k]
        return x, y, w, h

    def plate(k, c, r=8):
        x, y, w, h = at(k)
        d.rectangle([x, y, x + w, y + h], fill=c)
        return x, y, w, h
    T = lambda p, t, f, s, c, a='mm': d.text(p, t, font=font(f, s), fill=c, anchor=a)  # noqa: E731
    hi, dim = (226, 229, 230), (130, 134, 138)
    x, y, w, h = plate('main_lbl', (24, 25, 28))
    T((x + 20, y + h / 2), 'MAIN BREAKER', BOLD, 40, hi, 'lm')
    x, y, w, h = plate('sub_lbl', (196, 199, 200))
    for k, t in enumerate(('LIGHTING', 'ROW A', 'ROW B', 'ROW C', 'ROW D', 'ROW E', 'ROW F', 'HVAC COOLING', 'AUX SECURITY')):
        yy = y + 8 + k * 45.5
        d.rectangle([x + 8, yy, x + w - 8, yy + 38], fill=(224, 226, 226))
        T((x + 20, yy + 19), '%d' % (k + 1), MONO, 24, (90, 94, 98), 'lm')
        T((x + 62, yy + 19), t, BOLD, 25, (30, 32, 35), 'lm')
    x, y, w, h = plate('volt2', (222, 176, 46))
    d.polygon([(x + 86, y + 18), (x + 44, y + 82), (x + 70, y + 82), (x + 56, y + 132), (x + 106, y + 66), (x + 78, y + 66)], fill=(20, 20, 22))
    x, y, w, h = plate('ups_lcd', (8, 22, 24))
    T((x + 24, y + 34), 'BATTERY', BOLD, 24, (90, 196, 188), 'lm')
    T((x + 24, y + 96), '100%', MONO, 72, (150, 240, 232), 'lm')
    for k in range(8):
        d.rectangle([x + 236 + k * 21, y + 66, x + 252 + k * 21, y + 126], fill=TEAL)
    T((x + 24, y + 166), 'ONLINE   0.0 KW', MONO, 24, (90, 196, 188), 'lm')
    x, y, w, h = plate('sol_lcd', (8, 22, 24))
    T((x + 20, y + 32), 'SOLAR INPUT', BOLD, 22, (90, 196, 188), 'lm')
    T((x + 20, y + 84), '3.2 KW', MONO, 52, (150, 240, 232), 'lm')
    d.line([(x + 20 + k * 13, y + 134 - 18 * math.sin(k / 20 * math.pi)) for k in range(21)], fill=TEAL, width=4)
    x, y, w, h = plate('thermo', (8, 20, 22))
    d.arc([x + 22, y + 22, x + w - 22, y + h - 22], 130, 410, fill=(30, 60, 60), width=12)
    d.arc([x + 22, y + 22, x + w - 22, y + h - 22], 130, 280, fill=TEAL, width=12)
    T((x + w / 2, y + h / 2), '24.0', MONO, 56, (170, 244, 238))
    T((x + w / 2, y + h / 2 + 44), 'TARGET', BOLD, 17, (90, 196, 188))
    x, y, w, h = plate('meter', (34, 35, 38))
    d.rounded_rectangle([x + 18, y + 16, x + w - 18, y + 100], 8, fill=(156, 172, 160))
    T((x + w - 30, y + 58), '12.04', MONO, 52, (24, 32, 28), 'rm')
    d.ellipse([x + 50, y + 122, x + 170, y + 242], fill=(20, 21, 23), outline=(210, 176, 60), width=4)
    d.line([x + 110, y + 182, x + 74, y + 146], fill=(230, 232, 232), width=8)
    for k in range(9):
        a = math.radians(200 + k * 35)
        T((x + 110 + math.cos(a) * 76, y + 182 + math.sin(a) * 74), 'VAOmhFV~='[k], BOLD, 15, (200, 204, 206))
    x, y, w, h = plate('tablet', (9, 11, 13))
    T((x + 22, y + 32), 'DIAGNOSTICS', BOLD, 24, (240, 242, 244), 'lm')
    for k in range(4):
        yy = y + 62 + k * 52
        d.rounded_rectangle([x + 18, yy, x + w - 18, yy + 42], 6, fill=(20, 22, 26))
        T((x + 34, yy + 21), ('CORE', 'VRM', 'FAN', 'RISER')[k], BOLD, 18, (200, 204, 206), 'lm')
        d.rectangle([x + 140, yy + 17, x + 380, yy + 25], fill=(40, 43, 48))
        d.rectangle([x + 140, yy + 17, x + 140 + (210, 160, 236, 90)[k], yy + 25], fill=TEAL if k != 3 else (240, 180, 60))
    x, y, w, h = plate('wand', (20, 10, 60))
    for k in range(60):
        r_ = 70 - k
        t = k / 60
        d.ellipse([x + 90 - r_, y + 70 - r_ * .8, x + 90 + r_, y + 70 + r_ * .8], fill=(int(40 + 215 * t), int(20 + 200 * t * t), int(110 * (1 - t))))
    x, y, w, h = plate('co2', (232, 234, 232))
    d.rectangle([x, y, x + w, y + 74], fill=(190, 38, 36))
    T((x + w / 2, y + 38), 'FIRE SUPPRESSION', BOLD, 25, (255, 255, 255))
    for k, t in enumerate(('AUTOMATIC RELEASE', 'LEAVE THE AREA WHEN', 'THE ALARM SOUNDS')):
        T((x + w / 2, y + 116 + k * 34), t, BOLD, 21, (30, 32, 35))
    T((x + w / 2, y + 262), 'CO2  45 KG', MONO, 32, (190, 38, 36))
    x, y, w, h = plate('bench_mat', (18, 58, 66))
    for k in range(0, w, 27):
        d.line([x + k, y, x + k, y + h], fill=(28, 74, 82) if k % 135 else (52, 104, 112))
    for k in range(0, h, 27):
        d.line([x, y + k, x + w, y + k], fill=(28, 74, 82) if k % 135 else (52, 104, 112))
    x, y, w, h = plate('parts', (198, 170, 122))
    T((x + 18, y + h / 2), 'SPARE PARTS', BOLD, 38, (40, 34, 26), 'lm')
    x, y, w, h = plate('tank_lbl', (222, 226, 226))
    T((x + w / 2, y + 40), 'DIELECTRIC', BOLD, 18, (30, 32, 35))
    T((x + w / 2, y + 66), 'FLUID', BOLD, 18, (30, 32, 35))
    d.polygon([(x + 65, y + 90), (x + 40, y + 140), (x + 65, y + 166), (x + 90, y + 140)], fill=TEAL)
    T((x + w / 2, y + 206), 'NON', BOLD, 18, (30, 32, 35))
    T((x + w / 2, y + 230), 'CONDUCTIVE', BOLD, 16, (30, 32, 35))
    x, y, w, h = plate('paste', (226, 228, 228))
    T((x + w / 2, y + 50), 'TIM', BOLD, 44, TEAL)
    T((x + w / 2, y + 100), '12 W/mK', BOLD, 24, (60, 64, 68))
    a = np.asarray(img, float)
    lum = a.mean(-1)
    return a + grain(n, 410)[..., None] * .8, np.clip(.35 + lum / 900, 0, 1), lum / 255 * .4


def fan_disc(size, blurred):
    y, x = np.mgrid[0:size, 0:size] / size * 2 - 1
    r, th = np.hypot(x, y), np.arctan2(y, x)
    if blurred:
        v = 30 + 9 * np.cos(r * 34) * (r > .36) + 7 * np.cos(th * 2 + 1.1) + 5 * np.cos(th * 9 + r * 5)
        v = v - 12 * np.clip((r - .82) / .18, 0, 1)
    else:
        b = np.cos(th * 9 + r * 3.4)
        v = 12 + 26 * np.clip(b * 2 + .5, 0, 1)
    v = np.where(r < .34, 20 + 8 * np.cos(np.clip(r / .34, 0, 1) * 1.5), v)
    v = np.where((r > .335) & (r < .36), 44, v)
    return np.repeat(np.clip(v, 4, 255)[..., None], 3, -1)


def build_atlas():
    n = ASIZE
    img = Image.new('RGB', (n, n), (20, 21, 23))
    hgt, spc = Image.new('L', (n, n), 0), Image.new('L', (n, n), 90)
    d, dh, ds = ImageDraw.Draw(img), ImageDraw.Draw(hgt), ImageDraw.Draw(spc)

    def reg(name):
        x, y, w, h = REG_PX[name]
        return x, y, w, h

    def fill(name, col, spec=90):
        x, y, w, h = reg(name)
        d.rectangle([x, y, x + w - 1, y + h - 1], fill=col)
        ds.rectangle([x, y, x + w - 1, y + h - 1], fill=spec)
        return x, y, w, h

    def rect(b, col, spec=None, height=None, r=0):
        d.rounded_rectangle(b, r, fill=col)
        if spec is not None:
            ds.rounded_rectangle(b, r, fill=spec)
        if height is not None:
            dh.rounded_rectangle(b, r, fill=height)

    def text(x, y, s, f, size, col, anchor='la'):
        d.text((x, y), s, font=font(f, size), fill=col, anchor=anchor)

    for name, bl in (('fan_off', False), ('fan_blur', True)):
        x, y, w, h = reg(name)
        img.paste(Image.fromarray(fan_disc(w, bl).astype(np.uint8)), (x, y))
    x, y, w, h = fill('hub', (26, 27, 30))
    d.ellipse([x + 14, y + 14, x + w - 14, y + h - 14], outline=(74, 78, 82), width=3)
    d.ellipse([x + 44, y + 44, x + w - 44, y + h - 44], outline=TEAL, width=4)
    fill('black', (8, 8, 9), 40)

    # CPU socket: contact field inside a frame
    x, y, w, h = fill('socket', (30, 31, 34))
    for i in range(20):
        for j in range(20):
            if not (7 <= i <= 12 and 7 <= j <= 12):
                px, py = x + 18 + i * 11.6, y + 18 + j * 11.6
                rect([px - 3, py - 3, px + 3, py + 3], (176, 142, 70), 200, 160)
    # CPU heat spreader: brushed nickel with neutral etched markings
    x, y, w, h = fill('cpu_top', (170, 172, 176), 205)
    m, _, _ = metal(w, 300, (150, 152, 157), 4, 1.5, .8)
    img.paste(Image.fromarray(np.clip(m, 0, 255).astype(np.uint8)), (x, y))
    e = (108, 110, 114)
    for ty, s, f, z in ((70, 'C8', BOLD, 92), (160, '8 CORE  5.0 GHZ', MONO, 27), (204, 'LOT 26-0417', MONO, 23), (246, 'S/N 00A7 5C21 F3', MONO, 23), (330, 'ASSEMBLED IN SAN ANDREAS', REG, 18)):
        text(x + w / 2, y + ty, s, f, z, e, 'mm')
        dh.text((x + w / 2, y + ty), s, font=font(f, z), fill=120, anchor='mm')
    for i in range(9):
        for j in range(9):
            if (i * 7 + j * 5 + i * j) % 3:
                d.rectangle([x + 26 + i * 5, y + 296 + j * 5, x + 30 + i * 5, y + 300 + j * 5], fill=e)
    x, y, w, h = fill('cpu_pads', (22, 40, 34), 70)
    for i in range(26):
        for j in range(26):
            if not (10 <= i <= 15 and 10 <= j <= 15):
                px, py = x + 20 + i * 13.8, y + 20 + j * 13.8
                rect([px - 4, py - 4, px + 4, py + 4], (206, 166, 72), 220, 120, 2)
    for i in range(4):
        for j in range(4):
            rect([x + 160 + i * 18, y + 162 + j * 17, x + 172 + i * 18, y + 170 + j * 17], (120, 92, 66), 90, 200)

    # rear I/O
    x, y, w, h = fill('io', (150, 153, 157), 190)
    for i, (px, pw, ph, col) in enumerate(((20, 60, 110, (16, 17, 19)), (100, 56, 50, (16, 17, 19)), (100, 56, 50, (16, 17, 19)), (176, 56, 50, (16, 17, 19)), (176, 56, 50, (20, 60, 92)),
                                           (256, 78, 110, (18, 19, 21)), (356, 60, 46, (20, 60, 92)), (356, 60, 46, (20, 60, 92)), (440, 50, 50, (12, 60, 56)), (510, 34, 34, (12, 60, 56)), (510, 34, 34, (90, 90, 94)), (570, 40, 110, (18, 19, 21)))):
        py = 34 if i in (0, 1, 3, 5, 6, 8, 9, 11) else 94
        rect([x + px, y + py, x + px + pw, y + py + ph], (96, 98, 102), 200, 200, 4)
        rect([x + px + 5, y + py + 5, x + px + pw - 5, y + py + ph - 5], col, 40, 0, 3)
    # PSU modular port bank
    x, y, w, h = fill('psu_ports', (26, 27, 30))
    for row, cols, cnt, label in ((0, 6, 6, 'PCIE / CPU'), (1, 6, 5, 'PERIPHERAL')):
        text(x + 18, y + 12 + row * 124, label, BOLD, 18, (150, 154, 158))
        for i in range(cnt):
            bx, by = x + 18 + i * 90, y + 38 + row * 124
            rect([bx, by, bx + 78, by + 72], (12, 12, 14), 60, 255, 5)
            for a in range(4):
                for b in range(2):
                    rect([bx + 9 + a * 16, by + 12 + b * 28, bx + 20 + a * 16, by + 30 + b * 28], (48, 49, 53), 120, 40, 2)
    # AC inlet + rocker recess
    x, y, w, h = fill('ac_in', (58, 60, 64), 120)
    rect([x + 30, y + 40, x + 210, y + 220], (12, 12, 13), 40, 0, 16)
    for q in ((90, 100), (120, 150), (150, 100)):
        rect([x + q[0] - 6, y + q[1] - 18, x + q[0] + 6, y + q[1] + 18], (170, 172, 176), 220, 200, 2)
    text(x + 285, y + 222, 'I / O', BOLD, 22, (160, 164, 168), 'mm')
    x, y, w, h = fill('switch', (14, 14, 16), 120)
    rect([x + 14, y + 14, x + w - 14, y + h - 14], (24, 25, 28), 150, 255, 10)
    d.line([x + w / 2, y + 40, x + w / 2, y + 78], fill=(220, 222, 224), width=8)
    d.ellipse([x + w / 2 - 20, y + 122, x + w / 2 + 20, y + 162], outline=(220, 222, 224), width=8)

    def spec_sheet(name, title, rows):
        x, y, w, h = fill(name, (14, 15, 17), 60)
        d.rectangle([x + 8, y + 8, x + w - 9, y + h - 9], outline=(96, 100, 104), width=2)
        text(x + 22, y + 18, title, BOLD, 30, (226, 229, 232))
        for i, (a, b) in enumerate(rows):
            yy = y + 66 + i * 28
            d.line([x + 20, yy - 4, x + w - 20, yy - 4], fill=(58, 60, 64))
            text(x + 22, yy, a, REG, 18, (150, 154, 158))
            text(x + w - 22, yy, b, MONO, 18, (210, 214, 218), 'ra')
    spec_sheet('spec_psu', '1600 W', [('AC INPUT', '200-240 V'), ('DC 12 V', '133.3 A'), ('DC 5 V', '22 A'), ('DC 3.3 V', '22 A'), ('EFFICIENCY', '94.2 %'), ('MAX TEMP', '50 C')])
    spec_sheet('spec_gen', 'AC OUTPUT', [('VOLTAGE', '230 V'), ('PHASE', '1 / 3'), ('FREQUENCY', '50 HZ'), ('CLASS', 'IP44')])
    # generator load readout: analog gauge + digital figure
    x, y, w, h = fill('gen_readout', (13, 15, 17), 130)
    rect([x + 14, y + 14, x + w - 14, y + h - 14], (7, 9, 11), 150, 40, 14)
    cx, cy = x + 150, y + 168
    for k in range(41):
        a = math.radians(200 - k * 5.5)
        c, r0 = (TEAL if k < 24 else (62, 66, 70)), 104 if k % 5 else 96
        d.line([cx + math.cos(a) * r0, cy - math.sin(a) * r0, cx + math.cos(a) * 116, cy - math.sin(a) * 116], fill=c, width=4)
    a = math.radians(200 - 24 * 5.5)
    d.line([cx, cy, cx + math.cos(a) * 88, cy - math.sin(a) * 88], fill=(236, 238, 240), width=5)
    d.ellipse([cx - 9, cy - 9, cx + 9, cy + 9], fill=(236, 238, 240))
    text(cx, cy + 46, 'LOAD', BOLD, 20, (150, 154, 158), 'mm')
    text(x + 296, y + 62, '58%', BOLD, 72, (236, 238, 240))
    text(x + 298, y + 150, '230 V   50 HZ', MONO, 22, (150, 154, 158))
    text(x + 298, y + 188, 'HOURS 001284', MONO, 22, (150, 154, 158))
    d.rectangle([x + 298, y + 230, x + 470, y + 236], fill=(40, 44, 46))
    d.rectangle([x + 298, y + 230, x + 398, y + 236], fill=TEAL)
    # warning triangle
    x, y, w, h = fill('warn', (20, 21, 23))
    d.polygon([(x + 100, y + 22), (x + 184, y + 172), (x + 16, y + 172)], fill=(214, 160, 40))
    d.polygon([(x + 100, y + 48), (x + 164, y + 162), (x + 36, y + 162)], fill=(20, 20, 20))
    d.polygon([(x + 108, y + 72), (x + 82, y + 122), (x + 100, y + 122), (x + 92, y + 154), (x + 122, y + 108), (x + 102, y + 108)], fill=(214, 160, 40))
    # stencilled serial panel on the crate
    x, y, w, h = fill('crate_label', (27, 28, 31), 70)
    c = (196, 199, 202)
    d.rectangle([x + 10, y + 10, x + w - 11, y + h - 11], outline=c, width=3)
    text(x + 28, y + 24, 'FACILITY STORAGE', BOLD, 34, c)
    text(x + 28, y + 76, 'SERIAL', REG, 20, c)
    d.rectangle([x + 118, y + 72, x + w - 30, y + 104], outline=c, width=2)
    text(x + 130, y + 76, 'FS-0417-26', MONO, 24, c)
    text(x + 28, y + 122, 'GROSS 48 KG', MONO, 22, c)
    text(x + 230, y + 122, 'THIS SIDE UP', MONO, 22, c)
    for k in range(44):
        if (k * 7) % 5 < 3:
            d.rectangle([x + 28 + k * 10, y + 156, x + 28 + k * 10 + (k % 3) + 3, y + 180], fill=c)
    # gold edge pins
    x, y, w, h = fill('fingers', (14, 18, 17))
    for k in range(40):
        if k != 11:
            rect([x + 6 + k * 12.6, y + 6, x + 14 + k * 12.6, y + h - 1], (210, 170, 78), 225, 120)
    x, y, w, h = fill('pin8', (18, 18, 20))
    for a in range(4):
        for b in range(2):
            rect([x + 14 + a * 36, y + 12 + b * 40, x + 38 + a * 36, y + 40 + b * 40], (52, 53, 57), 130, 180, 3)
    x, y, w, h = fill('pin24', (18, 18, 20))
    for a in range(12):
        for b in range(2):
            rect([x + 8 + a * 20, y + 8 + b * 30, x + 23 + a * 20, y + 30 + b * 30], (52, 53, 57), 130, 180, 2)
    for t in ('100', '140', '180'):
        x, y, w, h = fill('tag_f' + t, (22, 23, 26), 90)
        text(x + 18, y + h / 2, 'F' + t, BOLD, 52, (214, 218, 222), 'lm')
        text(x + 190, y + h / 2 - 12, {'100': '8 GB', '140': '16 GB', '180': '24 GB'}[t], MONO, 24, (150, 154, 158), 'lm')
        text(x + 190, y + h / 2 + 16, {'100': '180 W', '140': '260 W', '180': '340 W'}[t], MONO, 20, (120, 124, 128), 'lm')
    # M.2 label side
    x, y, w, h = fill('m2_top', (14, 17, 20))
    for i, bx in enumerate((26, 200, 372)):
        rect([x + bx, y + 26, x + bx + (130 if i else 120), y + h - 26], (21, 22, 24), 100, 230, 3)
        text(x + bx + 14, y + 44, ('CTRL', 'NAND 0', 'NAND 1')[i], MONO, 20, (110, 114, 118))
        text(x + bx + 14, y + 72, ('E26', 'TLC 1T', 'TLC 1T')[i], MONO, 18, (92, 96, 100))
    for k in range(20):
        rect([x + 540, y + 10 + k * 8, x + 636, y + 14 + k * 8], (210, 170, 78), 225, 100)
    for k in range(14):
        rect([x + 156 + (k % 2) * 14, y + 24 + k * 9, x + 164 + (k % 2) * 14, y + 29 + k * 9], (150, 140, 120), 150, 200)
    x, y, w, h = fill('dimm_label', (24, 25, 28), 100)
    text(x + 20, y + h / 2, '2 X 16 GB   6000 MT/S', BOLD, 27, (176, 180, 184), 'lm')
    x, y, w, h = fill('chip', (24, 25, 28), 110)
    d.rectangle([x + 6, y + 6, x + w - 7, y + h - 7], outline=(46, 48, 52), width=2)
    text(x + w / 2, y + h / 2 - 14, 'HUB', BOLD, 30, (110, 114, 118), 'mm')
    text(x + w / 2, y + h / 2 + 22, 'B0-417', MONO, 20, (96, 100, 104), 'mm')
    # vents / louvers
    x, y, w, h = fill('vent', (30, 31, 34))
    for k in range(9):
        rect([x + 12, y + 10 + k * 19, x + w - 12, y + 20 + k * 19], (7, 7, 8), 20, 0, 5)
    x, y, w, h = fill('louver', (56, 58, 62), 110)
    for k in range(12):
        yy = y + k * 32
        d.rectangle([x, yy, x + w, yy + 12], fill=(10, 10, 11))
        d.rectangle([x, yy + 13, x + w, yy + 16], fill=(88, 91, 96))
        for q in range(16):
            dh.line([x, yy + 13 + q, x + w, yy + 13 + q], fill=255 - q * 13)
    x, y, w, h = fill('bracket', (166, 169, 173), 200)
    for k in range(9):
        rect([x + 18, y + 20 + k * 15, x + w - 18, y + 27 + k * 15], (10, 10, 11), 20, 0, 3)
    for k in range(4):
        rect([x + 28, y + 176 + k * 54, x + w - 28, y + 216 + k * 54], (12, 12, 14), 40, 0, 4)
    x, y, w, h = fill('riser', (18, 18, 20))
    for k in range(18):
        rect([x + 10 + k * 10, y + 14, x + 15 + k * 10, y + 46], (190, 154, 74), 210, 120)
    x, y, w, h = fill('pads', (24, 25, 28))
    for k in range(5):
        for j in range(2):
            rect([x + 12 + k * 45, y + 12 + j * 50, x + 48 + k * 45, y + 48 + j * 50], (44, 46, 50), 120, 200, 4)
    # keyboard + touchpad (backlit legends)
    x, y, w, h = fill('keyboard', (13, 14, 16), 60)
    legends = ['` 1 2 3 4 5 6 7 8 9 0 - = BKSP', 'TAB Q W E R T Y U I O P [ ] \\', "CAPS A S D F G H J K L ; ' ENTER", 'SHIFT Z X C V B N M , . / SHIFT', 'CTRL FN ALT _ ALT CTRL < >']
    wide = {'BKSP': 1.7, 'TAB': 1.4, 'CAPS': 1.6, 'ENTER': 2.0, 'SHIFT': 2.1, 'CTRL': 1.4, 'ALT': 1.2, '_': 6.0}
    for r_, row in enumerate(legends):
        keys = row.split(' ')
        tot = sum(wide.get(k, 1) for k in keys)
        px, un = x + 14.0, (w - 28 - len(keys) * 6) / tot
        for k in keys:
            kw = un * wide.get(k, 1)
            rect([px, y + 14 + r_ * 79, px + kw, y + 14 + r_ * 79 + 70], (30, 31, 35), 100, 255, 7)
            if k != '_':
                text(px + kw / 2, y + 49 + r_ * 79, k, BOLD, 15 if len(k) > 1 else 22, (122, 212, 205), 'mm')
            px += kw + 6
    x, y, w, h = fill('touch', (40, 42, 46), 150)
    d.rounded_rectangle([x + 3, y + 3, x + w - 4, y + h - 4], 10, outline=(66, 69, 74), width=2)
    for t, kw in (('stencil3', '3'), ('stencil7', '7'), ('stencil12', '12')):
        x, y, w, h = fill(t, (60, 62, 66), 110)
        text(x + 20, y + h / 2, kw, BOLD, 118, (206, 209, 212), 'lm')
        ox = 40 + int(d.textlength(kw, font=font(BOLD, 118)))
        text(x + ox, y + 62, 'KW', BOLD, 44, (206, 209, 212), 'lm')
        text(x + ox, y + 106, 'FACILITY POWER', REG, 19, (160, 163, 167), 'lm')
    x, y, w, h = reg('hazard')
    hz = Image.new('RGB', (w, h), (20, 21, 23))
    for k in range(-2, 20):
        ImageDraw.Draw(hz).polygon([(k * 32, h), (k * 32 + 16, h), (k * 32 + 48, 0), (k * 32 + 32, 0)], fill=(198, 150, 44))
    img.paste(hz, (x, y))
    x, y, w, h = fill('plate', (150, 153, 157), 190)
    text(x + 20, y + 20, 'SERIAL', REG, 18, (50, 52, 55))
    text(x + 20, y + 48, 'NZ-0417-26-A', MONO, 34, (40, 42, 45))

    base = np.asarray(img, float) + grain(n, 400)[..., None] * 1.0
    return base, np.asarray(spc, float) / 255, np.asarray(hgt.filter(ImageFilter.GaussianBlur(.8)), float) / 255 * 3.2


def build_screen():
    """Laptop screen: quiet dark dashboard in the nayzeee-cryptomining colours."""
    w, h = 1024, 640
    img = Image.new('RGB', (w, h), (7, 8, 10))
    d = ImageDraw.Draw(img)
    for x in range(12, w, 22):
        for y in range(12, h, 22):
            d.point((x, y), fill=(24, 26, 28))
    line, dim = (34, 36, 40), (110, 114, 118)
    d.rounded_rectangle([40, 36, w - 40, h - 96], 8, fill=(12, 12, 15), outline=line)
    d.rectangle([62, 58, 74, 70], fill=TEAL)
    d.text((88, 64), 'RIG CONTROL', font=font(BOLD, 22), fill=(244, 246, 248), anchor='lm')
    d.rounded_rectangle([w - 130, 50, w - 62, 78], 14, fill=(229, 72, 77))
    for i, (a, b) in enumerate((('HASHRATE', '1 284.6'), ('LOAD', '58%'), ('ROOM', '27.4 C'), ('ONLINE', '4 / 5'))):
        x = 62 + i * 226
        d.rounded_rectangle([x, 98, x + 212, 178], 6, fill=(17, 18, 22), outline=line)
        d.text((x + 16, 118), a, font=font(BOLD, 12), fill=dim, anchor='lm')
        d.text((x + 16, 150), b, font=font(BOLD, 28), fill=(244, 246, 248), anchor='lm')
    d.rounded_rectangle([62, 196, 616, 520], 6, fill=(17, 18, 22), outline=line)
    r = rng(77)
    pts, v = [], 60.0
    for k in range(52):
        v = min(200, max(20, v + r.normal(2, 11)))
        pts.append((78 + k * 10.3, 500 - v))
    d.polygon(pts + [(pts[-1][0], 506), (78, 506)], fill=(9, 48, 46))
    d.line(pts, fill=TEAL, width=3)
    for k in range(5):
        y = 196 + k * 65
        d.rounded_rectangle([634, y, w - 62, y + 56], 6, fill=(17, 18, 22), outline=line)
        d.ellipse([652, y + 23, 662, y + 33], fill=TEAL if k != 3 else (70, 74, 78))
        d.text((676, y + 28), 'RACK %02d' % (k + 1), font=font(BOLD, 16), fill=(244, 246, 248), anchor='lm')
        d.rectangle([800, y + 26, 930, y + 31], fill=(36, 38, 42))
        d.rectangle([800, y + 26, 800 + (112, 88, 120, 0, 74)[k], y + 31], fill=TEAL)
    d.rounded_rectangle([w / 2 - 170, h - 80, w / 2 + 170, h - 24], 10, fill=(14, 14, 17), outline=line)
    for k in range(5):
        x = w / 2 - 150 + k * 62
        d.rounded_rectangle([x, h - 72, x + 48, h - 32], 8, fill=TEAL if k == 3 else (28, 29, 33))
    return img


# ── DDS ────────────────────────────────────────────────────────────────────
def _level(img, fmt):
    w, h = img.size
    a = np.asarray(img.convert('RGBA'))
    if w < 4 or h < 4:
        a = np.pad(a, ((0, max(4, h) - h), (0, max(4, w) - w), (0, 0)), mode='edge')
    b = io.BytesIO()
    Image.fromarray(a).save(b, 'DDS', pixel_format=fmt)
    return b.getvalue()[128:][:((w + 3) // 4) * ((h + 3) // 4) * (8 if fmt == 'DXT1' else 16)]


def write_dds(path, img, fmt='DXT1'):
    img = img.convert('RGBA' if img.mode == 'RGBA' else 'RGB')
    w, h = img.size
    levels, cur = [], img
    while True:
        levels.append(_level(cur, fmt))
        if min(cur.size) <= 4:
            break
        cur = cur.resize((cur.size[0] // 2, cur.size[1] // 2), Image.BOX)
    head = struct.pack('<4s7I', b'DDS ', 124, 0xA1007, h, w, len(levels[0]), 0, len(levels)) + b'\0' * 44
    head += struct.pack('<II4s5I', 32, 4, fmt.encode(), 0, 0, 0, 0, 0) + struct.pack('<5I', 0x401008, 0, 0, 0, 0)
    with open(path, 'wb') as f:
        f.write(head)
        for lv in levels:
            f.write(lv)
    return w, h, len(levels), fmt


def exit_sign():
    img = Image.new('RGB', (256, 128), (6, 110, 62))
    d = ImageDraw.Draw(img)
    d.text((160, 64), 'EXIT', font=font(BOLD, 66), fill=(228, 255, 240), anchor='mm')
    d.polygon([(14, 64), (50, 34), (50, 54), (78, 54), (78, 74), (50, 74), (50, 94)], fill=(228, 255, 240))
    return np.asarray(img, float)


def u8(a):
    return np.clip(a, 0, 255).astype(np.uint8)


def build(out):
    """Writes <out>/<txd>/*.dds + png previews. Returns {txd: [(name, usage, w, h, mips, fmt)]}"""
    from concurrent.futures import ProcessPoolExecutor
    jobs = []
    for txd, src in (('nayzeee_cryptomining_txd', tiles()), ('nayzeee_cryptomining_shells_txd', shell_tiles())):
        for name, (dif, spec, hgt) in src.items():
            jobs.append((txd, name, dif, spec, hgt, 1.0))
    d, s, h = build_atlas()
    jobs.append(('nayzeee_cryptomining_txd', 'atlas', d, s, h, 1.0))
    solid = lambda c, n=16: np.ones((n, n, 3)) * np.asarray(c, float)  # noqa: E731
    d, sp, h = build_atlas2()
    jobs.append(('nayzeee_cryptomining_txd', 'atlas2', d, sp, h, 1.0))
    jobs.append(('nayzeee_cryptomining_txd', 'lcd', d, None, None, 0))
    jobs.append(('nayzeee_cryptomining_txd', 'fluid', np.full((64, 64, 4), (24, 190, 178, 92.0)), None, None, 0))
    for name, c in (('em_green', (40, 230, 110)), ('em_teal', (20, 214, 198)), ('em_amber', (255, 170, 40)), ('em_red', (255, 48, 44))):
        jobs.append(('nayzeee_cryptomining_txd', name, solid(c), None, None, 0))
    jobs.append(('nayzeee_cryptomining_txd', 'screen', np.asarray(build_screen().resize((1024, 512), Image.LANCZOS), float), None, None, 0))
    jobs.append(('nayzeee_cryptomining_shells_txd', 's_light', solid((236, 244, 246)), None, None, 0))
    jobs.append(('nayzeee_cryptomining_shells_txd', 's_exit', exit_sign(), None, None, 0))
    jobs.append(('nayzeee_cryptomining_shells_txd', 's_teal', solid((20, 214, 198)), None, None, 0))
    res = {}
    with ProcessPoolExecutor(4) as ex:
        for txd, items in ex.map(_one, [(out,) + j for j in jobs]):
            res.setdefault(txd, []).extend(items)
    return res


def _one(job):
    out, txd, name, dif, spec, hgt, _ = job
    folder, png = os.path.join(out, 'xml', txd), os.path.join(out, 'png')
    os.makedirs(folder, exist_ok=True)
    os.makedirs(png, exist_ok=True)
    items, base = [], P + name
    im = Image.fromarray(u8(dif))
    im.save(os.path.join(png, base + '_d.png'))
    items.append((base + '_d', 'DIFFUSE') + write_dds(os.path.join(folder, base + '_d.dds'), im, 'DXT5' if im.mode == 'RGBA' else 'DXT1'))
    if spec is not None:
        half = max(32, im.size[0] // 2)
        fine = half if name not in ('panel', 'ceiling') else im.size[0]      # profiles need their full normal map
        nm = Image.fromarray(u8((normal_from(hgt, 1.0) * .5 + .5) * 255)).resize((fine, fine), Image.BOX)
        half = min(half, 512) if txd.endswith('shells_txd') else half
        nm.save(os.path.join(png, base + '_n.png'))
        items.append((base + '_n', 'NORMAL') + write_dds(os.path.join(folder, base + '_n.dds'), nm, 'DXT5'))
        sp = Image.fromarray(u8(spec * 255)).resize((half, half), Image.BOX).convert('RGB')
        sp.save(os.path.join(png, base + '_s.png'))
        items.append((base + '_s', 'SPECULAR') + write_dds(os.path.join(folder, base + '_s.dds'), sp))
    return txd, items
