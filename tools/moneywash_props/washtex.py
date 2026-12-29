"""Textures of the money wash props: label sheet, banknotes, perforated steel, brick, steel grate. All drawn here."""
import math
import numpy as np
from PIL import Image, ImageDraw
import textures as T

BOLD, REG, MONO, TEAL = T.BOLD, T.REG, T.MONO, T.TEAL
N = 1024
SIZES = {'note': (420, 178), 'edge': (420, 90), 'side': (300, 90), 'dial': (220, 220), 'mk1': (330, 96), 'mk2': (330, 96), 'mk3': (330, 96), 'service': (420, 150), 'isolated': (420, 104), 'keypad': (240, 200), 'clcd': (230, 104),
         'wlcd': (260, 104), 'vdial': (220, 220), 'soap': (150, 190), 'dock': (360, 150), 'box': (260, 150), 'scale': (200, 80), 'used': (160, 84), 'new': (160, 84), 'motor': (230, 120), 'seal': (120, 90)}
REG_ = T.pack(SIZES, N)
T.ATLAS.update({'w_' + k: ((x + 1) / N, (y + 1) / N, (x + w - 1) / N, (y + h - 1) / N) for k, (x, y, w, h) in REG_.items()})
M = T.MATS
M['watlas'] = dict(tex='watlas', tile=1.0, spec=.4, fall=40, bump=.6)
M['perf'] = dict(tex='perf', tile=.10, spec=.8, fall=60, bump=1.0)
M['paper'] = dict(tex='paper', tile=.16, spec=.08, fall=8, bump=.4)
M['brick'] = dict(tex='brick', tile=1.6, spec=.10, fall=10, bump=1.3, txd='shell')
M['s_grate'] = dict(tex='s_grate', tile=.32, spec=.5, fall=40, bump=.8, alpha=1, txd='shell')
M['cork'] = dict(tex='cork', tile=.8, spec=.05, fall=6, bump=.6, txd='shell')
M['s_white'] = dict(tex='s_white', tile=1.0, spec=.5, fall=60, bump=.0, txd='shell')
M['s_wood'] = dict(tex='s_wood', tile=.9, spec=.35, fall=30, bump=.5, txd='shell')
M['em_screen']['em'] = 1.0         # flat screen: no gloss, no glow
M['em_blue'] = dict(tex='em_blue', tile=1.0, em=3.5)


def note(d, x, y, w, h):
    paper, ink = (196, 204, 184), (72, 104, 82)
    d.rectangle([x, y, x + w - 1, y + h - 1], fill=paper)
    d.rectangle([x + 9, y + 9, x + w - 10, y + h - 10], outline=ink, width=4)
    d.rectangle([x + 18, y + 18, x + w - 19, y + h - 19], outline=(128, 152, 130), width=2)
    for k in range(0, w - 44, 7):
        d.line([x + 22 + k, y + 24, x + 22 + k + 5, y + h - 24], fill=(180, 191, 168))
    cx, cy = x + w / 2, y + h / 2
    d.ellipse([cx - 48, cy - 58, cx + 48, cy + 58], fill=(168, 182, 158), outline=ink, width=4)
    d.polygon([(cx - 26, cy + 34), (cx - 26, cy - 8), (cx, cy - 34), (cx + 26, cy - 8), (cx + 26, cy + 34)], fill=(98, 126, 104))    # a tower instead of a face
    for sx in (-1, 1):
        d.text((cx + sx * 138, cy), '100', font=T.font(BOLD, 50), fill=ink, anchor='mm')
    for a in ((x + 42, y + 34), (x + w - 42, y + h - 34)):
        d.text(a, '100', font=T.font(BOLD, 18), fill=ink, anchor='mm')


def atlas():
    img = Image.new('RGB', (N, N), (24, 25, 28)); d = ImageDraw.Draw(img)
    spc = Image.new('L', (N, N), 70); s = ImageDraw.Draw(spc)
    hgt = np.zeros((N, N))
    R = lambda k: REG_[k]  # noqa: E731
    tx = lambda x, y, t, f, z, c, a='mm': d.text((x, y), t, font=T.font(f, z), fill=c, anchor=a)  # noqa: E731
    def fill(k, c, sp=70):
        x, y, w, h = R(k); d.rectangle([x, y, x + w - 1, y + h - 1], fill=c); s.rectangle([x, y, x + w - 1, y + h - 1], fill=sp); return x, y, w, h
    x, y, w, h = R('note'); note(d, x, y, w, h)
    for k in ('edge', 'side'):
        x, y, w, h = fill(k, (190, 197, 178), 20)
        r = T.rng(5)
        for q in range(0, h, 2):
            v = int(r.normal(0, 13)); d.line([x, y + q, x + w - 1, y + q], fill=(184 + v, 192 + v, 172 + v))
        for q in (.33, .66):
            d.line([x, y + int(h * q), x + w - 1, y + int(h * q)], fill=(96, 106, 92), width=3)
        a = x + w * .42 if k == 'edge' else x
        d.rectangle([a, y, a + (w * .16 if k == 'edge' else 0), y + h - 1], fill=(206, 160, 58) if k == 'edge' else None)
    for k, unit, mx in (('dial', 'BAR', 8), ('vdial', '', 100)):
        x, y, w, h = fill(k, (22, 23, 26)); c = (x + w / 2, y + h / 2); r = w / 2 - 4
        d.ellipse([c[0] - r, c[1] - r, c[0] + r, c[1] + r], fill=(232, 232, 226) if k == 'dial' else (30, 31, 35), outline=(120, 124, 128), width=5)
        ink = (30, 32, 34) if k == 'dial' else (226, 228, 230); n = 40 if k == 'dial' else 50
        for q in range(n + (k == 'dial')):
            a = math.radians(225 - q * 270 / 40) if k == 'dial' else 2 * math.pi * q / 50; long = q % 5 == 0
            d.line([c[0] + math.cos(a) * r * (.72 if long else .82), c[1] - math.sin(a) * r * (.72 if long else .82), c[0] + math.cos(a) * r * .92, c[1] - math.sin(a) * r * .92], fill=ink if k == 'vdial' or q < 30 else (206, 130, 30), width=5 if long else 2)
        if k == 'dial':
            a = math.radians(225 - 270 * .46); d.line([c, (c[0] + math.cos(a) * r * .74, c[1] - math.sin(a) * r * .74)], fill=(196, 60, 40), width=7); d.ellipse([c[0] - 13, c[1] - 13, c[0] + 13, c[1] + 13], fill=(30, 32, 34)); tx(c[0], c[1] + 52, unit, BOLD, 24, ink)
    for k, t in (('mk1', 'MK1'), ('mk2', 'MK2'), ('mk3', 'IX')):
        x, y, w, h = fill(k, (18, 19, 22), 90); d.rectangle([x + 12, y + 26, x + 24, y + 70], fill=TEAL); tx(x + 44, y + h / 2, t, BOLD, 60, (232, 235, 238), 'lm'); tx(x + 186, y + h / 2 - 13, {'mk1': '12 KG', 'mk2': '28 KG', 'mk3': '60 KG'}[k], MONO, 24, (160, 164, 168), 'lm'); tx(x + 186, y + h / 2 + 16, 'EXTRACTOR', MONO, 19, (120, 124, 128), 'lm')
    x, y, w, h = fill('service', (28, 50, 62), 80); tx(x + 24, y + 48, 'SERVICE ACCESS', BOLD, 38, (236, 240, 242), 'lm'); tx(x + 24, y + 98, 'REAR COVER   DRIVE MOTOR', MONO, 21, (176, 196, 204), 'lm')
    x, y, w, h = fill('isolated', (222, 212, 178), 50); tx(x + 22, y + 38, 'ISOLATE POWER FIRST', BOLD, 30, (34, 34, 32), 'lm'); tx(x + 22, y + 74, 'REMOVE 4 SCREWS, SLIDE TO OPEN', MONO, 18, (70, 68, 60), 'lm')
    x, y, w, h = fill('keypad', (30, 32, 36), 60)
    for q, t in enumerate(('7', '8', '9', 'CLR', '4', '5', '6', 'ADD', '1', '2', '3', 'BAT', '0', '00', '', 'GO')):
        a, b = x + 10 + (q % 4) * 56, y + 10 + (q // 4) * 46
        d.rounded_rectangle([a, b, a + 50, b + 40], 7, fill=TEAL if t == 'GO' else (60, 64, 70) if len(t) < 3 else (84, 88, 94)); tx(a + 25, b + 20, t, BOLD, 21 if len(t) < 3 else 16, (238, 240, 242))
    x, y, w, h = fill('clcd', (150, 178, 160), 90); tx(x + 14, y + 26, 'COUNT', MONO, 22, (34, 48, 40), 'lm'); tx(x + w - 14, y + 68, '0', MONO, 54, (24, 36, 30), 'rm')
    x, y, w, h = fill('wlcd', (12, 22, 22), 90); tx(x + 14, y + 30, 'READY', BOLD, 30, (92, 230, 216), 'lm'); tx(x + 14, y + 72, '00:00   41 C', MONO, 26, (60, 170, 160), 'lm')
    x, y, w, h = fill('scale', (150, 178, 160), 90); tx(x + w - 12, y + h / 2, '0.00 KG', MONO, 34, (24, 36, 30), 'rm')
    x, y, w, h = fill('soap', (214, 218, 220), 60); d.rectangle([x, y + 34, x + w, y + 104], fill=(18, 92, 88)); tx(x + w / 2, y + 68, 'WASH', BOLD, 40, (240, 244, 244)); tx(x + w / 2, y + 138, 'CONCENTRATE', BOLD, 18, (40, 44, 46)); tx(x + w / 2, y + 166, '5 L', MONO, 22, (70, 74, 78))
    x, y, w, h = fill('dock', (150, 116, 74), 20); c = (46, 34, 22); d.rectangle([x + 10, y + 10, x + w - 11, y + h - 11], outline=c, width=5); tx(x + w / 2, y + 54, 'DOCK 24', BOLD, 58, c); tx(x + w / 2, y + 112, 'MACHINE PARTS   KEEP DRY', MONO, 20, c)
    x, y, w, h = fill('box', (206, 190, 160), 20); d.rectangle([x + 20, y + 20, x + w - 21, y + h - 21], fill=(238, 236, 228)); tx(x + w / 2, y + 58, 'RECORDS', BOLD, 36, (40, 40, 40))
    for q in range(3): d.line([x + 40, y + 88 + q * 16, x + w - 40, y + 88 + q * 16], fill=(170, 168, 160), width=2)
    for k, c, t in (('used', (150, 52, 40), 'WORN'), ('new', (28, 96, 90), 'NEW')):
        x, y, w, h = fill(k, c, 60); tx(x + w / 2, y + h / 2, t, BOLD, 44, (242, 240, 236))
    x, y, w, h = fill('motor', (150, 154, 158), 150); tx(x + 14, y + 30, 'DRIVE MOTOR', BOLD, 26, (34, 36, 38), 'lm'); tx(x + 14, y + 66, '1.5 KW  230 V', MONO, 20, (54, 56, 58), 'lm'); tx(x + 14, y + 94, 'IP 54', MONO, 20, (54, 56, 58), 'lm')
    x, y, w, h = fill('seal', (206, 160, 58), 60); tx(x + w / 2, y + h / 2, 'SEALED', BOLD, 24, (46, 34, 10))
    g = T.grain(N, 77)
    return np.asarray(img, float) + g[..., None] * 1.2, np.asarray(spc, float) / 255 + g * .01, hgt + g * .06


def perf(n=256):
    base, sp, h = T.metal(n, 31, (156, 160, 164), 4, 1.4, .8, .04, 60)
    y, x = np.mgrid[0:n, 0:n]; c = n / 8
    k = np.floor(y / c); d = np.hypot((x + (k % 2) * c / 2) % c - c / 2, y % c - c / 2); m = np.clip((c * .30 - d) / 2 + .5, 0, 1); rim = np.exp(-((d - c * .34) / 2.2) ** 2)
    return base * (1 - m[..., None] * .9) + rim[..., None] * 16, sp * (1 - m * .9), h - m * 3 + rim


def paper(n=256):
    g = T.grain(n, 8); im = Image.new('RGB', (420, 178)); note(ImageDraw.Draw(im), 0, 0, 420, 178)
    a = np.asarray(im.resize((n, n), Image.LANCZOS), float); return a + g[..., None] * 3, np.full((n, n), .15), g * .3


def brick(n=1024):
    y, x = np.mgrid[0:n, 0:n] / n; rows, cols = 20, 7; r = T.rng(41)
    k = np.floor(y * rows).astype(int); xs = (x + (k % 2) * .5 / cols) % 1; j = np.floor(xs * cols).astype(int)
    tone = r.normal(0, 1, (rows, cols)); hue = r.normal(0, 1, (rows, cols))
    ey = np.minimum(y * rows % 1, 1 - y * rows % 1) / rows; ex = np.minimum(xs * cols % 1, 1 - xs * cols % 1) / cols; e = np.minimum(ex, ey) * n
    wob = T.grain(n, 42, 8, 8) * .9; m = np.clip((e + wob - 4) / 3, 0, 1)
    g, f, l = T.grain(n, 43, 2.5, 2.5), T.grain(n, 44), T.grain(n, 45, 90, 90)
    b = np.array((74, 52, 46.0))[None, None] + tone[k, j][..., None] * np.array((9, 7, 6)) + hue[k, j][..., None] * np.array((5, 0, -3)) + (g * 4 + f * 2.5 + l * 5)[..., None]
    mort = np.array((62, 60, 58.0)) + (g * 4 + f * 3 + l * 3)[..., None]
    return b * m[..., None] + mort * (1 - m[..., None]), .12 + m * .06, m * 5 + g * .8 * m + f * .3


def grate(n=256):
    y, x = np.mgrid[0:n, 0:n]; g = T.grain(n, 61)
    bars = np.maximum(np.clip(3.4 - np.abs(x % 32 - 16), 0, 1), np.clip(4.4 - np.abs(y % 128 - 64), 0, 1))
    rgb = np.array((58, 61, 66.0)) + (g * 3 + (3 - np.abs(x % 32 - 16)) * 4 * (bars > 0))[..., None]
    return np.concatenate([rgb, bars[..., None] * 255], -1), np.clip(.55 * bars, 0, 1), bars * 3


def cork(n=512):
    g, l, f = T.grain(n, 71, 2.2, 2.2), T.grain(n, 72, 40, 40), T.grain(n, 73)
    return T.tint((164, 124, 78), (g, 13), (l, 5), (f, 6)), np.full((n, n), .08), g * .8


def sources():
    solid = lambda c: np.ones((16, 16, 3)) * np.asarray(c, float)  # noqa: E731
    w = np.ones((64, 64, 3)) * np.array((226, 229, 231.0))
    return dict(watlas=atlas(), perf=perf(), paper=paper(), brick=brick(), s_grate=grate(), cork=cork(), s_white=(w, np.full((64, 64), .5), np.zeros((64, 64))), s_wood=T.boards(512, 81, (142, 104, 66), 6, 5), em_blue=(solid((70, 170, 255)), None, None))
