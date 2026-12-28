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
    # version 2 equipment: painted, moulded and plated surfaces
    'pgrey': dict(tex='pgrey', tile=.42, spec=.55, fall=42, bump=.8), 'pwhite': dict(tex='pwhite', nrm='pgrey', tile=.42, spec=.55, fall=42, bump=.8),
    'pblack': dict(tex='pblack', nrm='pgrey', tile=.42, spec=.50, fall=38, bump=.8), 'pred': dict(tex='pred', tile=.42, spec=.80, fall=70, bump=.6),
    'pteal': dict(tex='pteal', nrm='pgrey', tile=.42, spec=.60, fall=45, bump=.8), 'pyellow': dict(tex='pyellow', nrm='pgrey', tile=.42, spec=.55, fall=40, bump=.8),
    'stain': dict(tex='stain', tile=.50, spec=.95, fall=80, bump=.5), 'galv': dict(tex='galv', tile=.45, spec=.75, fall=50, bump=.5),
    'brass': dict(tex='brass', tile=.20, spec=1.0, fall=85, bump=.4), 'abs': dict(tex='abs', tile=.12, spec=.35, fall=24, bump=.9),
    'absgrey': dict(tex='absgrey', nrm='abs', tile=.12, spec=.35, fall=24, bump=.9), 'soft': dict(tex='soft', tile=.14, spec=.16, fall=10, bump=1.0),
    'beech': dict(tex='beech', tile=.90, spec=.35, fall=26, bump=.8), 'pine': dict(tex='pine', tile=.80, spec=.14, fall=12, bump=1.0),
    'peg': dict(tex='peg', tile=.20, spec=.4, fall=30, bump=1.2), 'hose': dict(tex='hose', tile=.05, spec=.25, fall=18, bump=1.0),
    'steel2': dict(tex='steel2', tile=.25, spec=.9, fall=70, bump=.5), 'board': dict(tex='board', tile=1.0, spec=.55, fall=46, bump=.8), 'board2': dict(tex='board2', tile=.05, spec=.5, fall=40, bump=.4), 'atlas3': dict(tex='atlas3', tile=1.0, spec=.75, fall=60, bump=.7), 'em_code': dict(tex='em_code', tile=1.0, em=3.0),
    'dark': dict(tex='dark', tile=1.0, spec=.1, fall=8, bump=0), 'fanblur': dict(tex='fanblur', tile=1.0, spec=.2, fall=14, bump=0), 'fanoff': dict(tex='fanoff', tile=1.0, spec=.2, fall=14, bump=0),
    'atlas2': dict(tex='atlas2', tile=1.0, spec=.50, fall=40, bump=.6),
    'glass': dict(tex='glass', tile=1.0, spec=1.0, fall=140, bump=.0, alpha=1),
    'dust': dict(tex='dust', tile=.50, spec=.03, fall=4, bump=.6, alpha=1),
    # emissive (diffuse only shader)
    'fluid': dict(tex='fluid', tile=.60, em=1.3, alpha=1),
    'em_green': dict(tex='em_green', tile=1.0, em=6.0),
    'em_lcd': dict(tex='atlas2', tile=1.0, em=1.8),
    'em_teal': dict(tex='em_teal', tile=1.0, em=5.0),
    'em_amber': dict(tex='em_amber', tile=1.0, em=6.0),
    'em_red': dict(tex='em_red', tile=1.0, em=6.0),
    'em_lamp': dict(tex='em_lamp', tile=1.0, em=3.0),
    'lens_green': dict(tex='lens_green', tile=.0112, em=5.0), 'lens_amber': dict(tex='lens_amber', tile=.0112, em=5.0), 'lens_red': dict(tex='lens_red', tile=.0112, em=5.0),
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


def paint(n, seed, base, scr=46, shade=1.0, gloss=.5):
    """Powder coat: fine orange peel, faint handling marks, a breath of dust. No brush lines."""
    peel, fine, l = grain(n, seed, 3.2, 3.2), grain(n, seed + 1, .9, .9), grain(n, seed + 2, 110, 110)
    m, rub = grain(n, seed + 3, 26, 26), np.clip(grain(n, seed + 4, 30, 9) - 1.5, 0, 1)
    sc = scratches(n, seed + 5, scr, 170, 1)
    lum = (sum(base) / 3 + 60) / 200 * shade
    return (tint(base, (l, 2.4 * lum), (m, 1.7 * lum), (peel, .9), (fine, 1.0), (sc, 12), (rub, 3)),
            np.clip(gloss + l * .02 - m * .015 - rub * .05 - sc * .10 + peel * .012, 0, 1), peel * .15 + fine * .06 - sc * .5)


def moulded(n, seed, base, amp=1.1, spec=.32, height=.24):
    """Injection moulded plastic with a spark eroded texture."""
    g, f, l = grain(n, seed, 1.7, 1.7), grain(n, seed + 1, .7, .7), grain(n, seed + 2, 60, 60)
    return tint(base, (g, amp), (f, amp * .5), (l, 1.0)), np.clip(spec + g * .03 + l * .015, 0, 1), g * height


def boards(n, seed, base, count, amp):
    """Glued strips of wood, each with its own tone and grain."""
    yy, xx = np.mgrid[0:n, 0:n] / n
    k = np.floor(yy * count).astype(int)
    r = rng(seed)
    tone, shift = r.normal(0, 1, count), r.integers(0, n, count)
    w1, w2, pore = grain(n, seed + 1, 150, 2.0), grain(n, seed + 2, 220, 8), grain(n, seed + 3, 12, .7)
    idx = (np.arange(n)[None, :] + shift[k]) % n
    row = np.arange(n)[:, None]
    w1, w2, pore = w1[row, idx], w2[row, idx], pore[row, idx]
    cut = (np.floor((xx + (k * .37) % 1) * 2) != np.floor((xx + (k * .37) % 1 - 1 / n) * 2)).astype(float) if count > 6 else 0 * xx
    joint = np.exp(-(line_dist(yy, 1 / count) * n / 1.2) ** 2) + cut * .7
    return (tint(base, (tone[k], amp), (w1, amp * .8), (w2, amp * .9), (np.clip(pore - 1.2, 0, 2), -9), (joint, -34)),
            np.clip(.34 + w1 * .02 - joint * .2, 0, 1), w1 * .22 - joint * 2 - np.clip(pore - 1.2, 0, 2) * .6)


def spangle(n, seed, base, cells=260):
    r = rng(seed)
    p, br = r.uniform(0, 1, (cells, 2)), r.uniform(-1, 1, cells)
    h = n // 2
    best, who = np.full((h, h), 9.0), np.zeros((h, h), int)
    y, x = np.mgrid[0:h, 0:h] / h
    for k, (px, py) in enumerate(p):
        dx, dy = np.abs(x - px), np.abs(y - py)
        d = np.hypot(np.minimum(dx, 1 - dx), np.minimum(dy, 1 - dy))
        w = d < best
        best[w], who[w] = d[w], k
    sp = np.kron(br[who], np.ones((2, 2)))
    g, l = grain(n, seed + 1), grain(n, seed + 2, 60, 60)
    return tint(base, (sp, 6), (l, 2.4), (g, 1.5)), np.clip(.62 + sp * .10 + l * .02, 0, 1), g * .05 + sp * .08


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
    T['plastic'] = moulded(n, 80, (20, 21, 23), 1.0, .32, .2)
    T['fanblade'] = matte(n, 85, (31, 33, 37), 1.4, .38, .06)
    T['rubber'] = matte(n, 90, (17, 17, 18), 2.2, .1, .3)
    T['teal'] = paint(n, 95, TEAL, 16, .9, .55)
    T['glass_off'] = matte(n, 97, (11, 24, 25), .4, .8, .0, .6)
    N = 1024
    T['pgrey'], T['pwhite'] = paint(n, 500, (122, 127, 130)), paint(n, 510, (178, 182, 183))
    T['pblack'], T['pred'] = paint(n, 520, (30, 32, 35), 60, 1.2, .46), paint(n, 530, (152, 24, 22), 40, .9, .66)
    T['pteal'], T['pyellow'] = paint(n, 540, (9, 138, 129), 40, .9), paint(n, 550, (206, 152, 26), 50)
    T['stain'] = metal(n, 560, (158, 161, 164), 5.5, 1.8, .82, .05, 90)
    T['galv'] = spangle(n, 565, (142, 147, 151))
    T['brass'] = metal(n, 570, (186, 148, 74), 4.0, 1.4, .85, .03)
    T['abs'], T['absgrey'], T['soft'] = moulded(n, 575, (25, 26, 29)), moulded(n, 580, (92, 96, 100)), moulded(n, 585, (21, 22, 23), 1.4, .14, .5)
    T['beech'], T['pine'] = boards(N, 590, (170, 126, 78), 14, 5.5), boards(n, 595, (176, 142, 94), 5, 6)
    pg = np.hypot(line_dist(xx + .125, .25), line_dist(yy + .125, .25))
    hole = 1 - np.clip((pg - .030) / .006, 0, 1)
    edge = np.exp(-((pg - .038) / .008) ** 2)
    d_, s_, h_ = paint(n, 600, (62, 66, 70), 20)
    T['peg'] = (d_ * (1 - hole * .9)[..., None] + (edge * 16)[..., None], np.clip(s_ - hole * .4, 0, 1), h_ - hole * 9 + edge)
    hc = np.abs((yy * 8) % 1 - .5) * 2
    T['hose'] = (tint((26, 27, 30), (1 - hc, 14), (grain(n, 605), 1.2)), .24 + (1 - hc) * .12, -hc ** 2 * 6)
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
    T['safety'], T['red'], T['grey'] = paint(n, 300, (206, 156, 32), 20), paint(n, 304, (158, 28, 26), 20, .9, .62), paint(n, 308, (116, 121, 124), 20)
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
SIZE2 = {   # second decal sheet of the props: name -> size in px, packed into 2048 x 2048
    'tablet': (720, 460), 'bench_mat': (820, 470), 'directory': (420, 560), 'co2': (460, 520), 'aircan': (420, 500), 'tank_lbl': (220, 480), 'on_lbl': (200, 150), 'off_lbl': (200, 150), 'hint': (512, 70), 'danger': (330, 420),
    'thermo': (360, 360), 'meter_dial': (340, 340), 'paste': (200, 330), 'ups_lcd': (560, 300), 'sol_lcd': (480, 280), 'inspect': (200, 280), 'arc': (420, 260), 'bface': (330, 250),
    'rating': (420, 240), 'gauge': (240, 240), 'wand': (320, 240), 'volt2': (200, 200), 'caution': (300, 190), 'fragile': (260, 180), 'tank_lcd': (360, 180), 'ground': (160, 160),
    'arrow2': (160, 160), 'energy': (330, 150), 'meter_lcd': (330, 150), 'parts': (520, 150), 'qr': (140, 140), 'iron_lcd': (260, 130), 'main_lbl': (512, 110), 'panelname': (418, 110),
    'sol_ports': (480, 90), 'flow_in': (200, 90), 'flow_out': (200, 90), 'barcode': (220, 90), 'ups_mod': (420, 80), 'hazard2': (512, 64), 'drawer': (300, 60),
}
ROWS = ('LIGHTS', 'ROW A', 'ROW B', 'ROW C', 'ROW D', 'ROW E', 'ROW F', 'COOLING', 'SECURITY')
SIZE2.update({'row%d' % (k + 1): (400, 72) for k in range(9)})
WIRE = {'c_red': (178, 34, 30), 'c_blue': (28, 74, 158), 'c_green': (40, 132, 62), 'c_white': (206, 208, 206), 'c_black': (20, 21, 23), 'c_orange': (222, 110, 26), 'c_yellow': (214, 178, 42), 'c_brown': (92, 56, 36)}
SIZE2.update({k: (24, 24) for k in WIRE})
SIZE2.update({'gen_lcd': (420, 230), 'kw3': (300, 110), 'kw7': (300, 110), 'kw12': (300, 110), 'fuel': (200, 110), 'ac_lcd': (380, 170), 'cold': (300, 80), 'filter': (300, 80), 'start': (260, 110), 'outlets': (260, 60)})
N2 = 2048


def pack(sizes, n, gap=4):
    """Places every region in the free rectangle it fits best (MaxRects)."""
    free, out = [(0, 0, n, n)], {}
    for k, (w, h) in sorted(sizes.items(), key=lambda q: (-max(q[1]), -min(q[1]), q[0])):
        W, H = w + gap, h + gap
        fit = [(min(fw - W, fh - H), fy, fx) for fx, fy, fw, fh in free if fw >= W and fh >= H]
        assert fit, 'decal sheet is full at ' + k
        _, y, x = min(fit)
        out[k] = (x, y, w, h)
        cut = []
        for fx, fy, fw, fh in free:
            if x >= fx + fw or x + W <= fx or y >= fy + fh or y + H <= fy:
                cut.append((fx, fy, fw, fh))
                continue
            if x > fx: cut.append((fx, fy, x - fx, fh))  # noqa: E701
            if x + W < fx + fw: cut.append((x + W, fy, fx + fw - x - W, fh))  # noqa: E701
            if y > fy: cut.append((fx, fy, fw, y - fy))  # noqa: E701
            if y + H < fy + fh: cut.append((fx, y + H, fw, fy + fh - y - H))  # noqa: E701
        free = [p for i, p in enumerate(cut) if not any(i != j and p[0] >= q[0] and p[1] >= q[1] and p[0] + p[2] <= q[0] + q[2] and p[1] + p[3] <= q[1] + q[3] and (p != q or i > j) for j, q in enumerate(cut))]
    return out


REG2 = None
for _s in range(100, 60, -2):                                   # the largest scale that fits
    try:
        REG2 = pack({k: (round(w * _s / 100), round(h * _s / 100)) for k, (w, h) in SIZE2.items()}, N2)
        break
    except AssertionError:
        pass
for _k, (_x, _y, _w, _h) in REG2.items():
    ATLAS[_k] = ((_x + 1) / N2, (_y + 1) / N2, (_x + _w - 1) / N2, (_y + _h - 1) / N2)


def build_atlas2():
    n = N2
    img = Image.new('RGB', (n, n), (30, 31, 34))
    K, W, Y, R, O = (22, 23, 26), (232, 234, 234), (232, 186, 44), (196, 34, 32), (236, 122, 30)
    LCD, GLOW, DIM = (6, 18, 20), (170, 246, 238), (76, 168, 160)

    class Card:
        """One region to draw in, with its own origin."""
        def __init__(self, k, c):
            self.k, (self.w, self.h) = k, SIZE2[k]
            self.im = Image.new('RGB', (self.w, self.h), c)
            self.d = ImageDraw.Draw(self.im)

        def __enter__(self):
            return self

        def __exit__(self, *_):
            x, y, w, h = REG2[self.k]
            img.paste(self.im.resize((w, h), Image.LANCZOS), (x, y))

        def t(self, x, y, s, size, c=K, a='lm', f=BOLD):
            self.d.text((x, y), s, font=font(f, size), fill=c, anchor=a)

        def edge(self, c, i=5, r=10, w=4):
            self.d.rounded_rectangle([i, i, self.w - i, self.h - i], r, outline=c, width=w)

        def bolt(self, x, y, s, c=K):
            p = [(.14, -.5), (-.24, .08), (-.02, .08), (-.14, .5), (.26, -.10), (.04, -.10)]
            self.d.polygon([(x + a * s, y + b * s) for a, b in p], fill=c)

        def tri(self, x, y, s, bolt=True):
            for q, c in ((1, K), (.80, Y)):
                self.d.polygon([(x, y - s * .56 * q), (x - s * .62 * q, y + s * .46 * q), (x + s * .62 * q, y + s * .46 * q)], fill=c)
            self.bolt(x, y + s * .10, s * .62) if bolt else self.t(x, y + s * .13, '!', s * .62, K, 'mm')

        def screws(self, i=16):
            for x in (i, self.w - i):
                self.d.ellipse([x - 7, self.h / 2 - 7, x + 7, self.h / 2 + 7], fill=(150, 152, 156), outline=(60, 62, 66), width=2)
                self.d.line([x - 4, self.h / 2, x + 4, self.h / 2], fill=(50, 52, 56), width=2)

    # ── breaker panel
    for k, s, z in (('main_lbl', 'MAIN SWITCH', 52), ('panelname', 'POWER PANEL', 38)):
        with Card(k, K) as c:
            c.edge((92, 96, 100), 6, 8, 3)
            c.t(c.w / 2, c.h / 2, s, z, W, 'mm')
            c.screws(26)
    for i, s in enumerate(ROWS):
        with Card('row%d' % (i + 1), (226, 228, 226)) as c:
            c.d.rectangle([0, 0, 66, c.h], fill=TEAL if i in (0, 7, 8) else (44, 47, 52))
            c.t(33, c.h / 2, str(i + 1), 40, (255, 255, 255), 'mm')
            c.t(86, c.h / 2, s, 44, K)
            c.d.rectangle([0, 0, c.w - 1, c.h - 1], outline=(150, 152, 152), width=2)
    with Card('directory', (240, 238, 228)) as c:
        c.d.rectangle([0, 0, c.w, 62], fill=(44, 47, 52))
        c.t(c.w / 2, 32, 'WHAT EACH SWITCH DOES', 25, W, 'mm')
        for i, (a, b) in enumerate(zip(ROWS, ('Lamps in the hall', 'Racks in row A', 'Racks in row B', 'Racks in row C', 'Racks in row D', 'Racks in row E', 'Racks in row F', 'Fans, air coolers', 'Cameras, network'))):
            y = 92 + i * 46
            c.t(20, y, str(i + 1), 24, TEAL)
            c.t(52, y, a, 22)
            c.t(198, y, b, 20, (70, 72, 74), 'lm', REG)
            c.d.line([14, y + 23, c.w - 14, y + 23], fill=(200, 198, 188), width=2)
        c.t(20, 520, 'SWITCH FELL DOWN? TOO MUCH LOAD.', 17, R)
        c.t(20, 542, 'Stop a rig on that row, push it up again.', 16, (70, 72, 74), 'lm', REG)
    with Card('energy', LCD) as c:
        c.t(18, 28, 'ENERGY METER', 20, DIM)
        c.t(18, 86, '04817.3', 54, GLOW, 'lm', MONO)
        c.t(c.w - 14, 98, 'kWh', 22, DIM, 'rm')
        for i in range(3):
            c.d.ellipse([20 + i * 60, 126, 32 + i * 60, 138], fill=(60, 220, 120))
            c.t(38 + i * 60, 132, 'L%d' % (i + 1), 16, DIM)
    with Card('danger', W) as c:
        c.edge(K, 5, 16, 4)
        c.d.rounded_rectangle([14, 14, c.w - 14, 104], 10, fill=R)
        c.t(c.w / 2, 60, 'DANGER', 60, (255, 255, 255), 'mm')
        c.tri(c.w / 2, 208, 150)
        c.t(c.w / 2, 316, 'HIGH VOLTAGE', 36, K, 'mm')
        c.t(c.w / 2, 354, 'Switch off before', 24, K, 'mm', REG)
        c.t(c.w / 2, 384, 'you work inside', 24, K, 'mm', REG)
    with Card('arc', W) as c:
        c.d.rectangle([0, 0, c.w, 70], fill=O)
        c.tri(52, 36, 50, False)
        c.t(100, 36, 'WARNING', 46)
        for i, s in enumerate(('ARC FLASH HAZARD', 'Keep the door closed.', 'Do not remove the cover', 'while the power is on.')):
            c.t(24, 104 + i * 36, s, 27 if not i else 24, K, 'lm', BOLD if not i else REG)
        c.edge(K, 3, 8, 3)
    with Card('rating', (176, 180, 184)) as c:
        c.edge((90, 94, 98), 6, 8, 3)
        for i, (a, b) in enumerate((('TYPE', 'DISTRIBUTION BOARD'), ('MAIN', '225 A'), ('VOLTS', '230 / 400 V'), ('PHASE', '3  50/60 Hz'), ('SERIAL', '26-04417'))):
            y = 34 + i * 43
            c.t(24, y, a, 22, (70, 74, 78))
            c.t(140, y, b, 23, K, 'lm', MONO)
            c.d.line([20, y + 21, c.w - 20, y + 21], fill=(140, 144, 148), width=2)
    with Card('bface', (38, 40, 44)) as c:
        c.t(24, 40, 'C63', 46, W)
        c.t(24, 84, '400 V~', 24, (150, 154, 158), 'lm', MONO)
        c.t(24, 116, '10 000 A', 24, (150, 154, 158), 'lm', MONO)
        c.d.line([(200, 28), (200, 60), (226, 100)], fill=W, width=5)
        c.d.line([(200, 104), (200, 134)], fill=W, width=5)
        c.t(262, 34, 'I', 34, (60, 220, 120), 'mm')
        c.t(262, 130, 'O', 34, (236, 80, 74), 'mm')
        c.d.rectangle([0, 160, c.w, c.h], fill=(30, 32, 35))
        for i in range(12):
            c.d.rectangle([14 + i * 26, 176, 28 + i * 26, 236], fill=(22, 23, 25))
    for k, s, q, up in (('on_lbl', 'ON', (30, 140, 72), 1), ('off_lbl', 'OFF', R, -1)):
        with Card(k, q) as c:
            c.t(100, 104 if up > 0 else 46, s, 66, (255, 255, 255), 'mm')
            y = 34 if up > 0 else 116
            c.d.polygon([(100, y - 24 * up), (62, y + 20 * up), (138, y + 20 * up)], fill=(255, 255, 255))
    with Card('hint', Y) as c:
        c.t(c.w / 2, 36, 'PUSH UP = POWER ON', 38, K, 'mm')
    with Card('volt2', Y) as c:
        c.edge(K, 5, 14, 5)
        c.tri(c.w / 2, c.h / 2 - 2, 146)
    with Card('ground', (34, 120, 60)) as c:
        c.d.ellipse([10, 10, 150, 150], outline=W, width=6)
        c.d.line([80, 36, 80, 84], fill=W, width=8)
        for i, q in enumerate((42, 27, 12)):
            c.d.line([80 - q, 84 + i * 16, 80 + q, 84 + i * 16], fill=W, width=8)
    # ── power units
    with Card('ups_lcd', LCD) as c:
        c.t(28, 38, 'BATTERY BANK', 28, DIM)
        c.d.ellipse([c.w - 120, 28, c.w - 100, 48], fill=(60, 220, 120))
        c.t(c.w - 90, 38, 'OK', 26, (120, 240, 170))
        c.t(28, 122, '100%', 92, GLOW, 'lm', MONO)
        c.d.rounded_rectangle([290, 82, 520, 162], 10, outline=DIM, width=5)
        c.d.rectangle([522, 106, 534, 138], fill=DIM)
        for i in range(8):
            c.d.rectangle([304 + i * 26, 94, 322 + i * 26, 150], fill=TEAL)
        for i, (a, b) in enumerate((('IN', '230 V'), ('OUT', '230 V'), ('TIME', '45 MIN'))):
            x = 28 + i * 178
            c.d.rounded_rectangle([x, 196, x + 164, 276], 8, outline=(24, 70, 70), width=3)
            c.t(x + 14, 218, a, 20, DIM)
            c.t(x + 14, 252, b, 28, GLOW, 'lm', MONO)
    with Card('ups_mod', (44, 47, 51)) as c:
        c.t(18, 40, 'BATTERY', 30, (196, 200, 202))
        c.t(c.w - 18, 40, '1.5 kWh', 26, (120, 124, 128), 'rm', MONO)
    with Card('sol_lcd', LCD) as c:
        c.t(24, 34, 'SOLAR POWER', 26, DIM)
        c.t(24, 98, '3.2', 84, GLOW, 'lm', MONO)
        c.t(190, 112, 'kW', 38, DIM)
        p = [(24 + i * 14.4, 256 - 84 * max(0, math.sin((i - 3) / 25 * math.pi)) ** 1.2 * (1 if i % 7 else .86)) for i in range(31)]
        c.d.polygon(p + [(p[-1][0], 260), (24, 260)], fill=(8, 60, 58))
        c.d.line(p, fill=TEAL, width=5)
        c.d.ellipse([388, 46, 440, 98], fill=(250, 196, 60))
        for i in range(8):
            a = i * math.pi / 4
            c.d.line([414 + 34 * math.cos(a), 72 + 34 * math.sin(a), 414 + 46 * math.cos(a), 72 + 46 * math.sin(a)], fill=(250, 196, 60), width=5)
    with Card('sol_ports', (196, 199, 201)) as c:
        for i, s in enumerate(('SUN +', 'SUN -', 'GRID', 'EARTH')):
            c.t(60 + i * 120, 45, s, 26, (R, K, (28, 74, 158), (34, 120, 60))[i], 'mm')
    with Card('barcode', W) as c:
        r_, x = rng(9), 12
        while x < 204:
            q = int(r_.integers(2, 7))
            c.d.rectangle([x, 10, x + q, 62], fill=K)
            x += q + int(r_.integers(3, 7))
        c.t(110, 76, '2604 4170 0318', 18, K, 'mm', MONO)
    with Card('qr', W) as c:
        q = rng(12).random((17, 17)) > .5
        for i in range(17):
            for j in range(17):
                on = q[i, j]
                for a, b in ((3, 3), (3, 13), (13, 3)):
                    e = max(abs(i - a), abs(j - b))
                    if e <= 4:
                        on = e in (3, 1, 0)
                if on:
                    c.d.rectangle([10 + i * 7, 10 + j * 7, 16 + i * 7, 16 + j * 7], fill=K)
    # ── cooling
    with Card('thermo', LCD) as c:
        m = c.w / 2
        for k in range(41):
            a = math.radians(135 + k * 6.75)
            on = k <= 17
            c.d.line([m + 128 * math.cos(a), m + 128 * math.sin(a), m + (154 if on else 146) * math.cos(a), m + (154 if on else 146) * math.sin(a)], fill=TEAL if on else (30, 62, 62), width=6)
        c.t(m, m - 6, '24', 118, GLOW, 'mm')
        c.t(m + 92, m - 42, '\u00b0C', 28, DIM, 'mm')
        c.t(m, m + 72, 'SET TO', 24, DIM, 'mm')
        c.t(76, c.h - 34, '\u2212', 48, W, 'mm')
        c.t(c.w - 76, c.h - 34, '+', 48, W, 'mm')
    for k, s, q in (('flow_in', 'COLD IN', (28, 104, 190)), ('flow_out', 'HOT OUT', R)):
        with Card(k, q) as c:
            c.t(c.w / 2, 30, s, 30, (255, 255, 255), 'mm')
            c.d.polygon([(40, 58), (130, 58), (130, 48), (164, 66), (130, 84), (130, 74), (40, 74)], fill=(255, 255, 255))
    with Card('tank_lbl', W) as c:
        c.d.rectangle([0, 0, c.w, 84], fill=TEAL)
        c.t(c.w / 2, 30, 'COOLING', 30, (255, 255, 255), 'mm')
        c.t(c.w / 2, 62, 'FLUID', 30, (255, 255, 255), 'mm')
        x, y = c.w / 2, 178
        c.d.ellipse([x - 46, y - 20, x + 46, y + 72], fill=TEAL)
        c.d.polygon([(x, y - 78), (x - 42, y + 8), (x + 42, y + 8)], fill=TEAL)
        c.t(x, 296, 'SAFE FOR', 28, K, 'mm')
        c.t(x, 328, 'ELECTRONICS', 25, K, 'mm')
        c.d.line([24, 360, c.w - 24, 360], fill=(150, 152, 152), width=3)
        c.t(x, 390, 'No water. No drinks.', 19, (60, 62, 64), 'mm', REG)
        c.t(x, 420, 'Close the lid', 19, (60, 62, 64), 'mm', REG)
        c.t(x, 446, 'after work.', 19, (60, 62, 64), 'mm', REG)
    with Card('tank_lcd', LCD) as c:
        c.t(20, 30, 'FLUID', 24, DIM)
        c.t(20, 98, '38\u00b0', 84, GLOW, 'lm', MONO)
        c.t(220, 74, 'PUMP', 22, DIM)
        c.t(220, 108, 'ON', 34, (120, 240, 170))
        for i in range(12):
            c.d.rectangle([20 + i * 27, 150, 40 + i * 27, 164], fill=TEAL if i < 7 else (24, 56, 56))
    with Card('caution', Y) as c:
        c.edge(K, 5, 12, 5)
        c.tri(60, 98, 84, False)
        c.t(116, 62, 'CAUTION', 34)
        c.t(116, 104, 'Spinning fan', 24, K, 'lm', REG)
        c.t(116, 136, 'Keep hands off', 22, K, 'lm', REG)
    with Card('hazard2', Y) as c:
        for i in range(-2, 18):
            c.d.polygon([(i * 32, 64), (i * 32 + 16, 64), (i * 32 + 80, 0), (i * 32 + 64, 0)], fill=K)
    with Card('gen_lcd', LCD) as c:
        c.t(20, 28, 'GENERATOR', 24, DIM)
        c.d.ellipse([306, 18, 326, 38], fill=(60, 220, 120))
        c.t(336, 28, 'READY', 20, (120, 240, 170))
        c.t(20, 98, '230', 80, GLOW, 'lm', MONO)
        c.t(176, 112, 'V', 34, DIM)
        c.t(236, 98, '50', 80, GLOW, 'lm', MONO)
        c.t(342, 112, 'Hz', 34, DIM)
        c.t(20, 176, 'FUEL', 22, DIM)
        c.t(400, 176, 'FULL', 22, DIM, 'rm')
        for i in range(16):
            c.d.rectangle([20 + i * 24, 192, 39 + i * 24, 214], fill=TEAL if i < 14 else (24, 56, 56))
    for k in ('3', '7', '12'):
        with Card('kw' + k, TEAL) as c:
            c.t(18, 56, k, 92, (255, 255, 255))
            c.t(76 if len(k) < 2 else 138, 38, 'kW', 44, (255, 255, 255))
            c.t(76 if len(k) < 2 else 138, 82, 'GENERATOR' if len(k) < 2 else 'POWER', 30, (214, 246, 242))
    with Card('fuel', K) as c:
        c.t(100, 34, 'FUEL', 44, Y, 'mm')
        c.t(100, 80, 'DIESEL ONLY', 24, W, 'mm')
    with Card('start', K) as c:
        for i, (s, q) in enumerate((('START', (60, 220, 120)), ('AUTO', W), ('STOP', R))):
            c.t(44 + i * 86, 55, s, 25, q, 'mm')
    with Card('outlets', K) as c:
        c.t(130, 30, 'POWER OUT', 30, W, 'mm')
    with Card('ac_lcd', LCD) as c:
        c.t(18, 28, 'COOLING', 24, DIM)
        c.t(18, 104, '18\u00b0', 104, GLOW, 'lm', MONO)
        x, y = 302, 92
        for i in range(6):
            a = i * math.pi / 3
            c.d.line([x, y, x + 58 * math.cos(a), y + 58 * math.sin(a)], fill=TEAL, width=7)
            for q in (-.5, .5):
                c.d.line([x + 34 * math.cos(a), y + 34 * math.sin(a), x + 52 * math.cos(a + q * .7), y + 52 * math.sin(a + q * .7)], fill=TEAL, width=6)
    with Card('cold', (28, 104, 190)) as c:
        c.t(150, 40, 'COLD AIR', 44, (255, 255, 255), 'mm')
    with Card('filter', W) as c:
        c.t(150, 27, 'AIR FILTER', 32, K, 'mm')
        c.t(150, 60, 'Keep it clean', 21, (70, 74, 78), 'mm', REG)
    # ── fire suppression
    with Card('co2', W) as c:
        c.d.rectangle([0, 0, c.w, 112], fill=R)
        c.t(c.w / 2, 40, 'FIRE', 46, (255, 255, 255), 'mm')
        c.t(c.w / 2, 84, 'PUTS IT OUT BY ITSELF', 26, (255, 255, 255), 'mm')
        x, y = 92, 214
        c.d.rounded_rectangle([x - 26, y - 40, x + 18, y + 72], 14, fill=R)
        c.d.rectangle([x - 14, y - 62, x + 6, y - 38], fill=R)
        c.d.line([(x + 4, y - 54), (x + 46, y - 70), (x + 60, y - 14)], fill=R, width=10)
        for i, s in enumerate(('1  Alarm sounds', '2  Leave the room', '3  Gas fills the hall')):
            c.t(176, 166 + i * 46, s, 25)
        c.d.line([24, 312, c.w - 24, 312], fill=(150, 152, 152), width=3)
        c.t(c.w / 2, 356, 'CO2   45 KG', 46, R, 'mm', MONO)
        c.t(c.w / 2, 410, 'Works once. Refill it after a fire.', 23, K, 'mm', REG)
        c.d.rectangle([0, 446, c.w, c.h], fill=K)
        c.t(c.w / 2, 484, 'DO NOT COVER', 30, Y, 'mm')
    with Card('gauge', (238, 239, 238)) as c:
        m = 120
        c.d.ellipse([4, 4, 236, 236], fill=(238, 239, 238), outline=(110, 114, 118), width=6)
        for a0, a1, q in ((150, 205, R), (205, 335, (44, 160, 78)), (335, 390, R)):
            c.d.arc([26, 26, 214, 214], a0, a1, fill=q, width=20)
        for k in range(13):
            a = math.radians(150 + k * 20)
            c.d.line([m + 66 * math.cos(a), m + 66 * math.sin(a), m + 78 * math.cos(a), m + 78 * math.sin(a)], fill=K, width=4)
        a = math.radians(286)
        c.d.line([m - 20 * math.cos(a), m - 20 * math.sin(a), m + 76 * math.cos(a), m + 76 * math.sin(a)], fill=K, width=8)
        c.d.ellipse([m - 13, m - 13, m + 13, m + 13], fill=K)
        c.t(m, 176, 'bar', 24, (90, 94, 98), 'mm')
    with Card('inspect', (44, 160, 78)) as c:
        c.d.ellipse([84, 14, 116, 46], fill=K)
        c.d.rectangle([14, 60, c.w - 14, c.h - 14], fill=W)
        c.t(100, 86, 'CHECKED', 28, (30, 110, 56), 'mm')
        for i in range(4):
            c.d.rectangle([26, 112 + i * 36, c.w - 26, 140 + i * 36], outline=(150, 152, 152), width=2)
            c.t(36, 126 + i * 36, ('01/26', '04/26', '07/26', '10/26')[i], 19, (60, 62, 64), 'lm', MONO)
            if i < 3:
                c.d.line([(132, 126 + i * 36), (142, 135 + i * 36), (162, 116 + i * 36)], fill=(30, 110, 56), width=5)
    # ── bench and tools
    with Card('bench_mat', (14, 62, 66)) as c:
        for k in range(0, c.w, 20):
            c.d.line([k, 0, k, c.h], fill=(24, 80, 84) if k % 100 else (54, 122, 124), width=1 if k % 100 else 2)
        for k in range(0, c.h, 20):
            c.d.line([0, k, c.w, k], fill=(24, 80, 84) if k % 100 else (54, 122, 124), width=1 if k % 100 else 2)
        c.edge((90, 160, 160), 6, 12, 3)
        for k in range(1, 8):
            c.t(k * 100 + 4, 22, str(k * 5), 18, (120, 186, 184))
        for x, w_, s in ((540, 250, 'SCREWS'), (540, 250, 'BROKEN')):
            y = 280 if s == 'SCREWS' else 372
            c.d.rounded_rectangle([x, y, x + w_, y + 78], 8, outline=(120, 186, 184), width=3)
            c.t(x + 14, y + 18, s, 18, (120, 186, 184))
        c.t(34, c.h - 34, 'STATIC SAFE MAT', 26, (120, 186, 184))
        c.bolt(300, c.h - 34, 30, Y)
    with Card('iron_lcd', LCD) as c:
        c.t(14, 26, 'IRON', 20, DIM)
        c.t(14, 80, '350\u00b0', 72, (255, 176, 70), 'lm', MONO)
    with Card('drawer', (228, 230, 228)) as c:
        c.d.rectangle([0, 0, c.w - 1, c.h - 1], outline=(120, 122, 124), width=3)
        c.t(c.w / 2, 31, 'SPARE PARTS', 28, K, 'mm')
    with Card('parts', (190, 152, 98)) as c:
        c.im.paste(Image.fromarray(np.clip(boards(1024, 595, (176, 142, 94), 5, 6)[0][:c.h, :c.w], 0, 255).astype(np.uint8)), (0, 0))
        c.t(22, 52, 'SPARE PARTS', 58, (46, 36, 26))
        c.t(22, 112, 'FANS  CHIPS  FUSES', 30, (70, 56, 40))
        c.d.rectangle([4, 4, c.w - 5, c.h - 5], outline=(70, 56, 40), width=5)
    with Card('fragile', W) as c:
        c.edge(R, 5, 8, 6)
        c.t(c.w / 2, 40, 'FRAGILE', 42, R, 'mm')
        x, y = 74, 116
        c.d.polygon([(x - 30, y - 40), (x + 30, y - 40), (x + 18, y), (x + 4, y + 8), (x + 4, y + 34), (x + 20, y + 42), (x - 20, y + 42), (x - 4, y + 34), (x - 4, y + 8), (x - 18, y)], fill=R)
        for i in (0, 1):
            x = 156 + i * 54
            c.d.polygon([(x, 74), (x - 22, 106), (x - 9, 106), (x - 9, 154), (x + 9, 154), (x + 9, 106), (x + 22, 106)], fill=R)
    with Card('arrow2', Y) as c:
        c.d.polygon([(80, 16), (20, 84), (56, 84), (56, 144), (104, 144), (104, 84), (140, 84)], fill=K)
    with Card('meter_lcd', (158, 176, 156)) as c:
        c.t(c.w - 52, 78, '12.04', 80, (24, 30, 26), 'rm', MONO)
        c.t(c.w - 12, 108, 'V', 36, (24, 30, 26), 'rm')
        c.t(14, 22, 'AUTO', 18, (40, 48, 42))
        c.d.rectangle([14, 126, 30 + 190, 134], fill=(24, 30, 26))
    with Card('meter_dial', (30, 31, 34)) as c:
        m = 170
        for i, (s, q) in enumerate((('OFF', W), ('V~', Y), ('V=', Y), ('OHM', TEAL), ('BEEP', TEAL), ('A', R), ('mA', R), ('\u00b0C', O))):
            a = math.radians(-90 + i * 45)
            c.t(m + 136 * math.cos(a), m + 136 * math.sin(a), s, 26, q, 'mm')
            c.d.line([m + 98 * math.cos(a), m + 98 * math.sin(a), m + 110 * math.cos(a), m + 110 * math.sin(a)], fill=q, width=5)
        c.d.ellipse([m - 92, m - 92, m + 92, m + 92], outline=(74, 78, 82), width=4)
    with Card('tablet', (10, 12, 14)) as c:
        c.t(28, 40, 'PART CHECK', 36, W)
        c.d.rounded_rectangle([540, 20, 692, 60], 20, fill=(60, 46, 14))
        c.t(616, 40, '1 PROBLEM', 20, Y, 'mm')
        for i, (a, v, s, q) in enumerate((('CHIP', .92, 'GOOD', TEAL), ('POWER', .74, 'GOOD', TEAL), ('FAN', .97, 'GOOD', TEAL), ('CABLE', .28, 'REPLACE', (240, 172, 50)))):
            y = 84 + i * 88
            c.d.rounded_rectangle([28, y, 692, y + 76], 10, fill=(20, 23, 27), outline=(38, 42, 48), width=2)
            c.t(48, y + 38, a, 28, (222, 226, 228))
            c.d.rounded_rectangle([200, y + 30, 520, y + 46], 8, fill=(40, 44, 50))
            c.d.rounded_rectangle([200, y + 30, 200 + 320 * v, y + 46], 8, fill=q)
            c.t(676, y + 38, s, 24, q, 'rm')
    with Card('wand', (24, 8, 58)) as c:
        gy, gx = np.mgrid[0:c.h, 0:c.w].astype(float)
        heat = sum(a * np.exp(-(((gx - x) / sx) ** 2 + ((gy - y) / sy) ** 2)) for x, y, sx, sy, a in ((120, 118, 52, 44, 1), (224, 98, 44, 60, .62), (60, 200, 60, 30, .35)))
        t_ = np.clip(heat, 0, 1)[..., None]
        ramp = np.array([(20, 8, 60), (110, 16, 120), (214, 52, 60), (250, 150, 30), (255, 240, 170)], float)
        f = np.clip(t_ * 4, 0, 3.999)
        i0 = f.astype(int)[..., 0]
        c.im.paste(Image.fromarray(np.clip(ramp[i0] * (1 - (f - i0[..., None])) + ramp[i0 + 1] * (f - i0[..., None]), 0, 255).astype(np.uint8)), (0, 0))
        for a, b in (((106, 118), (134, 118)), ((120, 104), (120, 132))):
            c.d.line([a, b], fill=(255, 255, 255), width=3)
        c.t(c.w - 12, 24, '84\u00b0C', 30, (255, 255, 255), 'rm')
    with Card('paste', (236, 238, 238)) as c:
        c.d.rectangle([0, 0, c.w, 90], fill=TEAL)
        c.t(100, 46, 'THERMAL', 32, (255, 255, 255), 'mm')
        c.t(100, 124, 'PASTE', 44, K, 'mm')
        c.t(100, 176, 'Keeps chips', 22, (70, 74, 78), 'mm', REG)
        c.t(100, 202, 'cool', 22, (70, 74, 78), 'mm', REG)
        c.d.rectangle([24, 236, 176, 300], outline=(150, 152, 152), width=3)
        c.t(100, 268, '4 g', 34, K, 'mm', MONO)
    with Card('aircan', (238, 240, 240)) as c:
        c.d.rectangle([0, 0, c.w, 170], fill=TEAL)
        c.t(c.w / 2, 60, 'CLEAN', 68, (255, 255, 255), 'mm')
        c.t(c.w / 2, 124, 'AIR', 68, (255, 255, 255), 'mm')
        c.t(c.w / 2, 214, 'DUST REMOVER', 40, K, 'mm')
        for i in range(5):
            y = 256 + i * 22
            c.d.line([(60 + i * 12, y), (250 + (i % 3) * 40, y)], fill=TEAL, width=6)
        c.t(c.w / 2, 400, '1  Hold the can upright', 24, (50, 54, 58), 'mm', REG)
        c.t(c.w / 2, 434, '2  Short bursts', 24, (50, 54, 58), 'mm', REG)
        c.d.rectangle([0, 460, c.w, c.h], fill=Y)
        c.t(c.w / 2, 481, 'KEEP AWAY FROM FIRE', 24, K, 'mm')
    for k, q in WIRE.items():
        with Card(k, q):
            pass
    a = np.asarray(img, float)
    lum = a.mean(-1)
    return a + grain(n, 410)[..., None] * .7, np.clip(.36 + lum / 900, 0, 1), lum / 255 * .4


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


def build(out, use):
    """use = {dictionary: texture names}. Writes <out>/xml/<dictionary>/*.dds + png previews.
    Returns {dictionary: [(name, usage, w, h, mips, fmt)]}"""
    from concurrent.futures import ProcessPoolExecutor
    solid = lambda c, n=16: np.ones((n, n, 3)) * np.asarray(c, float)  # noqa: E731
    src = {**tiles(), **shell_tiles(), 'atlas': build_atlas(), 'atlas2': build_atlas2()}
    import boardtex
    src.update(steel2=metal(512, 725, (112, 115, 119), 5.0, 1.8, .8, .05, 90), board=boardtex.board(), board2=boardtex.substrate(), atlas3=boardtex.small(), em_code=(boardtex.code(), None, None))
    blank = (np.full((16, 16), .1), np.zeros((16, 16)))
    src['dark'] = (solid((7, 8, 9)), *blank)
    for name, on in (('fanblur', True), ('fanoff', False)):
        src[name] = (fan_disc(256, on), *blank)
    src['fluid'] = (np.full((64, 64, 4), (24, 190, 178, 92.0)), None, None)
    for name, c in (('em_green', (40, 230, 110)), ('em_teal', (20, 214, 198)), ('em_amber', (255, 170, 40)), ('em_red', (255, 48, 44)), ('em_lamp', (255, 246, 226)), ('s_light', (236, 244, 246)), ('s_teal', (20, 214, 198))):
        src[name] = (solid(c), None, None)
    rib = .52 + .48 * np.sin(np.linspace(0, math.pi, 32)) ** 1.5             # moulded rings of a lamp lens
    for name, c in (('lens_green', (52, 236, 116)), ('lens_amber', (255, 172, 44)), ('lens_red', (255, 56, 48))):
        src[name] = (np.repeat(np.repeat(rib[:, None, None], 32, 1), 3, 2) * np.asarray(c, float), None, None)
    src['screen'] = (np.asarray(build_screen().resize((1024, 512), Image.LANCZOS), float), None, None)
    src['s_exit'] = (exit_sign(), None, None)
    jobs = [(out, txd, name, *(src[name] if (name in maps) else (src[name][0], None, None)), 1.0) for txd, (names, maps) in use.items() for name in sorted(names | maps)]
    res = {}
    with ProcessPoolExecutor(4) as ex:
        for txd, items in ex.map(_one, jobs):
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
        fine = half if name != 'panel' else im.size[0]      # the ribs need their full normal map
        nm = Image.fromarray(u8((normal_from(hgt, 1.0) * .5 + .5) * 255)).resize((fine, fine), Image.BOX)
        half = min(half, 512) if txd.endswith('shells_txd') else half
        nm.save(os.path.join(png, base + '_n.png'))
        items.append((base + '_n', 'NORMAL') + write_dds(os.path.join(folder, base + '_n.dds'), nm, 'DXT5'))
        sp = Image.fromarray(u8(spec * 255)).resize((half, half), Image.BOX).convert('RGB')
        sp.save(os.path.join(png, base + '_s.png'))
        items.append((base + '_s', 'SPECULAR') + write_dds(os.path.join(folder, base + '_s.dds'), sp))
    return txd, items
