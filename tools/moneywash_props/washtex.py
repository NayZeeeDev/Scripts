"""Textures of the money wash props and rooms: printed labels, worn metals and paints, wood, board, grime, concrete, brick.
Everything is drawn here, nothing is copied from anywhere."""
import math
import numpy as np
from PIL import Image, ImageDraw
import textures as T

BOLD, REG, MONO, TEAL = 'Inter-Bold.otf', 'Inter-SemiBold.otf', 'JetBrainsMono-Bold.ttf', T.TEAL
HEAVY = 'Inter-ExtraBold.otf'
Q = 2                               # labels are laid out on 1024 units and drawn twice as large
N = 1024
KEYS = [['ESC'] + ['F%d' % k for k in range(1, 13)], list('`1234567890-=') + ['BKSP'], ['TAB'] + list('QWERTYUIOP[]\\'), ['CAPS'] + list("ASDFGHJKL;'") + ['ENTER'], ['SHIFT'] + list('ZXCVBNM,./') + ['SHIFT '], ['CTRL', 'FN', 'ALT', '', 'ALT ', '<', '^', '>']]
WIDE = {'BKSP': 1.9, 'TAB': 1.45, 'CAPS': 1.7, 'ENTER': 2.2, 'SHIFT': 2.2, 'SHIFT ': 2.7, 'CTRL': 1.4, 'FN': 1.0, 'ALT': 1.3, '': 6.0, 'ALT ': 1.3}
SIZES = {'dial': (200, 200), 'mk1': (300, 84), 'mk2': (300, 84), 'mk3': (300, 84), 'service': (460, 176), 'isolated': (420, 60), 'wlcd': (230, 92), 'vdial': (200, 200), 'soap': (150, 190), 'dock': (460, 200), 'box': (300, 180),
         'scale': (170, 66), 'used': (130, 180), 'new': (130, 180), 'motor': (230, 120), 'band': (230, 70), 'kit': (300, 84), 'sens': (230, 36), 'legend': (460, 170), 'pad': (180, 60), 'jam': (180, 46), 'holder': (110, 46), 'warn3': (120, 106), 'use': (230, 90), 'swbtn': (60, 60)}
REG_ = T.pack(SIZES, N)
T.ATLAS.update({'w_' + k: ((x + 1.5) / N, (y + 1.5) / N, (x + w - 1.5) / N, (y + h - 1.5) / N) for k, (x, y, w, h) in REG_.items()})
T.ATLAS['lcdfull'] = (.004, .004, .996, .996)


def key_rects():
    """Every key of the laptop: (row, x from, x to, atlas rect). x runs 0..1 over the width of the field."""
    out, (ax, ay, aw, ah) = [], REG_['legend']
    for r, row in enumerate(KEYS):
        total = sum(WIDE.get(k, 1.0) for k in row); x = 0
        for k in row:
            w = WIDE.get(k, 1.0) / total
            n = 'key%d_%d' % (r, len(out))
            T.ATLAS[n] = ((ax + aw * x + 1.5) / N, (ay + ah * r / 6 + 1.5) / N, (ax + aw * (x + w) - 1.5) / N, (ay + ah * (r + 1) / 6 - 1.5) / N)
            out.append((r, x, x + w, n, k.strip())); x += w
    return out


KEYFIELD = key_rects()
M = T.MATS
def m(n, tile, spec, fall, bump, **k): M[n] = dict(tex=k.pop('tex', n), tile=tile, spec=spec, fall=fall, bump=bump, **k)  # noqa: E302,E704
m('watlas', 1.0, .4, 40, .6)
m('perf', .10, .9, 70, 1.0)
m('slate', .16, .40, 26, .9)
m('osb', .80, .14, 12, 1.0); m('osbedge', .10, .08, 8, 1.2)
m('carton', .30, .08, 8, 1.0)
m('blued', .20, .9, 60, .6)
m('ribbed', .012, .22, 14, 1.4)
m('braid', .030, .65, 45, 1.2)
m('sawn', .55, .10, 8, 1.4)
m('silicone', .10, .18, 12, .6)
m('foam', .06, .06, 6, 1.0)
m('grime', .80, .06, 6, .3, alpha=1)
m('wear', .60, .9, 60, .4, alpha=1)
m('clear', 1.0, 1.0, 160, .0, alpha=1)
M['lcd'] = dict(tex='lcd', tile=1.0, em=1.9)
M['em_screen']['em'] = 1.0         # flat screen: no gloss, no glow
M['em_blue'] = dict(tex='em_blue', tile=1.0, em=3.5)
for a in ('stain', 'charcoal', 'pgrey', 'pblack', 'galv', 'pred', 'safety', 'pine'):
    M[a]['bump'] = 1.0
sh = lambda *a, **k: m(*a, txd='shell', **k)  # noqa: E731
sh('brick', 1.6, .14, 12, 1.6)
sh('s_grate', .32, .6, 45, .9, alpha=1)
sh('cork', .8, .05, 6, .8); sh('s_white', 1.0, .5, 60, .0); sh('s_walnut', .9, .40, 34, .7); sh('s_wood', .9, .30, 24, .7)
sh('s_tread', .11, .6, 45, 1.4); sh('s_map', 1.0, .45, 60, .2); sh('s_notes', 1.0, .10, 10, .4)
sh('s_dirt', 1.6, .08, 8, .3, alpha=1); sh('s_salt', 5.3, .05, 6, .3, alpha=1); sh('s_puddle', 1.0, 1.0, 150, .15, alpha=1); sh('s_jug', 1.0, 1.0, 120, .0, alpha=1); sh('s_plastic', .25, .35, 28, .6); sh('s_nose', .5, .3, 22, .8); sh('s_red', .3, .4, 30, .2)
M['s_haze'] = dict(tex='s_haze', tile=1.0, em=.5, alpha=1, txd='shell')
M['epoxy'].update(spec=.9, fall=70, bump=1.1)


class Pen:
    """ImageDraw in layout units, drawn Q times larger."""
    def __init__(self, img): self.d = ImageDraw.Draw(img)
    def __getattr__(self, name):
        f = getattr(self.d, name)
        def scale(v): return [scale(q) for q in v] if isinstance(v, (list, tuple)) else v * Q
        def go(xy, *a, **k):
            if 'width' in k: k['width'] = max(1, round(k['width'] * Q))
            if name == 'rounded_rectangle' and a: a = (a[0] * Q,) + a[1:]
            v = scale(xy); return f([tuple(p) for p in v] if v and isinstance(v[0], list) else v, *a, **k)
        return go
    def tx(self, x, y, t, f, z, c, a='mm', gap=0):
        ft = T.font(f, z * Q)
        if gap:                        # spaced capitals
            w = sum(ft.getlength(q) for q in t) + gap * Q * (len(t) - 1); px = x * Q - (w / 2 if a[0] == 'm' else 0)
            for q in t: self.d.text((px, y * Q), q, font=ft, fill=c, anchor='l' + a[1]); px += ft.getlength(q) + gap * Q
        else: self.d.text((x * Q, y * Q), t, font=ft, fill=c, anchor=a)
    def stencil(self, img, x, y, t, z, c, a='mm', gap=2.0, f=HEAVY):
        """Sprayed through a stencil: every closed letter keeps its bridges."""
        ft = T.font(f, z * Q); w = sum(ft.getlength(q) for q in t) + gap * Q * (len(t) - 1); px = x * Q - (w / 2 if a[0] == 'm' else 0); mask = Image.new('L', img.size, 0); md = ImageDraw.Draw(mask)
        for q in t:
            L = ft.getlength(q); md.text((px, y * Q), q, font=ft, fill=235, anchor='lm')
            if q in 'ABDOPQR04689G':
                k = max(1.0, z * Q * .045); md.rectangle([px + L / 2 - k, (y - z * .48) * Q, px + L / 2 + k, (y + z * .48) * Q], fill=0)
            px += L + gap * Q
        img.paste(c, (0, 0), mask)


def warn(d, x, y, r, c, bg):
    d.polygon([(x, y - r), (x - r * 1.02, y + r * .78), (x + r * 1.02, y + r * .78)], fill=c)
    d.polygon([(x, y - r * .68), (x - r * .70, y + r * .58), (x + r * .70, y + r * .58)], fill=bg)
    d.polygon([(x + r * .16, y - r * .40), (x - r * .24, y + r * .16), (x - r * .02, y + r * .16), (x - r * .14, y + r * .50), (x + r * .26, y - r * .06), (x + r * .04, y - r * .06)], fill=c)


def atlas():
    n = N * Q
    img = Image.new('RGB', (n, n), (24, 25, 28)); d = Pen(img)
    spc = Image.new('L', (n, n), 70); s = Pen(spc); keep = np.ones((n, n))
    R, tx = lambda k: REG_[k], d.tx  # noqa: E731
    def fill(k, c, sp=70, worn=1.0):
        x, y, w, h = R(k); d.rectangle([x, y, x + w, y + h], fill=c); s.rectangle([x, y, x + w, y + h], fill=sp); keep[y * Q:(y + h) * Q, x * Q:(x + w) * Q] = worn; return x, y, w, h
    W, K, G = (236, 239, 240), (26, 27, 29), (150, 154, 158)
    for k, unit in (('dial', 'BAR'), ('vdial', '')):
        x, y, w, h = fill(k, (22, 23, 26), 90, .3); c = (x + w / 2, y + h / 2); r = w / 2 - 3; ink = K if k == 'dial' else (226, 228, 230)
        d.ellipse([c[0] - r, c[1] - r, c[0] + r, c[1] + r], fill=(228, 228, 222) if k == 'dial' else (30, 31, 35), outline=(120, 124, 128), width=3)
        for q in range(41 if k == 'dial' else 100):
            a = math.radians(225 - q * 270 / 40) if k == 'dial' else 2 * math.pi * q / 100; long = q % (5 if k == 'dial' else 10) == 0; i = .74 if long else .84
            d.line([(c[0] + math.cos(a) * r * i, c[1] - math.sin(a) * r * i), (c[0] + math.cos(a) * r * .93, c[1] - math.sin(a) * r * .93)], fill=ink if k == 'vdial' or q < 30 else (196, 70, 34), width=2.6 if long else 1.2)
            if long: tx(c[0] + math.cos(a) * r * .58, c[1] - math.sin(a) * r * .58, str(q // 5) if k == 'dial' else str(q), BOLD, 13 if k == 'dial' else 12, ink)
        if k == 'dial':
            a = math.radians(225 - 270 * .46); d.line([c, (c[0] + math.cos(a) * r * .78, c[1] - math.sin(a) * r * .78)], fill=(196, 52, 34), width=3.4); d.ellipse([c[0] - 8, c[1] - 8, c[0] + 8, c[1] + 8], fill=K); tx(c[0], c[1] + 44, unit, BOLD, 13, ink)
    g = T.grain(n, 3, 60, .6)
    for k, t, kg in (('mk1', 'MK1', '12 KG'), ('mk2', 'MK2', '28 KG'), ('mk3', 'IND', '60 KG')):        # brushed badge, letters filled with black
        x, y, w, h = fill(k, (150, 153, 157), 190, .3)
        d.rectangle([x + 2, y + 2, x + w - 3, y + h - 3], outline=(98, 101, 105), width=2)
        d.rectangle([x + 14, y + 18, x + 22, y + h - 18], fill=TEAL); tx(x + 36, y + h / 2, t, HEAVY, 50, K, 'lm')
        d.line([(x + 172, y + 18), (x + 172, y + h - 18)], fill=(98, 101, 105), width=1.5)
        tx(x + 184, y + h / 2 - 13, kg, MONO, 21, (44, 46, 50), 'lm'); tx(x + 184, y + h / 2 + 14, 'EXTRACTOR', BOLD, 14.5, (74, 77, 82), 'lm')
    x, y, w, h = fill('service', (226, 172, 40), 70, .9)
    d.rectangle([x + 7, y + 7, x + w - 8, y + h - 8], outline=K, width=4); warn(d, x + 62, y + h / 2 - 2, 42, K, (226, 172, 40))
    tx(x + 120, y + 56, 'SERVICE ACCESS', HEAVY, 36, K, 'lm'); d.rectangle([x + 120, y + 82, x + w - 26, y + 86], fill=K); tx(x + 120, y + 116, 'ISOLATE POWER FIRST', HEAVY, 26.5, K, 'lm')
    tx(x + 120, y + 146, 'REMOVE 4 SCREWS, SLIDE ASIDE', MONO, 14, (60, 50, 20), 'lm')
    x, y, w, h = fill('isolated', (214, 216, 214), 60, .8); tx(x + 16, y + h / 2 - 10, '230 V  50 HZ  16 A', MONO, 18, K, 'lm'); tx(x + 16, y + h / 2 + 13, 'CLASS I   IPX4   KEEP VENTS CLEAR', MONO, 13.5, (74, 76, 78), 'lm')
    x, y, w, h = fill('wlcd', (8, 22, 21), 90, 0); tx(x + 14, y + 28, 'READY', BOLD, 27, (120, 240, 226), 'lm'); tx(x + 14, y + 66, '00:00   41 °C', MONO, 21, (62, 176, 164), 'lm')
    x, y, w, h = fill('scale', (150, 178, 160), 90, 0); tx(x + w - 12, y + h / 2, '0.00 kg', MONO, 30, (24, 36, 30), 'rm')
    x, y, w, h = fill('soap', (206, 210, 212), 60); d.rectangle([x, y + 34, x + w, y + 100], fill=(18, 92, 88)); tx(x + w / 2, y + 67, 'WASH', HEAVY, 40, W); tx(x + w / 2, y + 126, 'CONCENTRATE', BOLD, 15.5, (40, 44, 46)); tx(x + w / 2, y + 154, '5 L', MONO, 22, (70, 74, 78))
    x, y, w, h = R('dock'); a = T.boards(512, 595, (166, 134, 90), 5, 6)[0]; img.paste(Image.fromarray(T.u8(a)).crop((0, 0, 512, int(512 * h / w))).resize((w * Q, h * Q), Image.LANCZOS), (x * Q, y * Q)); s.rectangle([x, y, x + w, y + h], fill=16); keep[y * Q:(y + h) * Q, x * Q:(x + w) * Q] = 1.6
    c = (44, 32, 22)
    d.stencil(img, x + w / 2, y + 58, 'DOCK 24', 74, c, gap=5); d.stencil(img, x + w / 2, y + 118, 'MACHINE PARTS', 35, c, gap=3); d.stencil(img, x + w / 2, y + 162, 'KEEP DRY', 35, c, gap=3)
    x, y, w, h = fill('box', (186, 148, 100), 20, 1.2); d.rectangle([x + 34, y + 30, x + w - 35, y + h - 24], fill=(232, 229, 218)); tx(x + w / 2, y + 66, 'RECORDS', HEAVY, 40, (34, 34, 36))
    for q, t in enumerate(('DATE', 'BOX')): tx(x + 48, y + 106 + q * 27, t, MONO, 12, (110, 108, 100), 'lm'); d.line([(x + 92, y + 112 + q * 27), (x + w - 50, y + 112 + q * 27)], fill=(150, 148, 140), width=1)
    for k, c, t, u in (('used', (156, 44, 34), 'WORN', 'REPLACE'), ('new', (10, 128, 112), 'NEW', 'TESTED')):
        x, y, w, h = fill(k, c, 50, .8 if k == 'used' else .2); d.ellipse([x + w / 2 - 9, y + 10, x + w / 2 + 9, y + 28], fill=(30, 30, 32)); tx(x + w / 2, y + 74, t, HEAVY, 34 if t == 'WORN' else 42, W); d.rectangle([x + 14, y + 106, x + w - 15, y + 108], fill=W); tx(x + w / 2, y + 132, u, MONO, 17, W)
        for q in range(9): d.rectangle([x + 22 + q * 10, y + 150, x + 22 + q * 10 + (3 if q % 3 else 6), y + 168], fill=W)
    x, y, w, h = fill('motor', (150, 154, 158), 170); d.rectangle([x + 3, y + 3, x + w - 4, y + h - 4], outline=(96, 99, 103), width=1.5); tx(x + 14, y + 28, 'DRIVE MOTOR', HEAVY, 23, K, 'lm')
    for q, t in enumerate(('1.5 kW   230 V', '1420 RPM  50 HZ', 'IP 54   CL. F')): tx(x + 14, y + 56 + q * 21, t, MONO, 15.5, (48, 50, 54), 'lm')
    x, y, w, h = fill('band', (196, 160, 74), 30, .4); d.rectangle([x, y + 9, x + w, y + 12], fill=(96, 74, 26)); d.rectangle([x, y + h - 13, x + w, y + h - 10], fill=(96, 74, 26)); tx(x + w / 2, y + h / 2, '$10,000', HEAVY, 27, (64, 48, 14))
    x, y, w, h = fill('kit', (24, 25, 28), 60, .5); d.rectangle([x + 3, y + 3, x + w - 4, y + h - 4], outline=(92, 95, 99), width=2); tx(x + w / 2, y + 32, 'SERVICE ACCESS', HEAVY, 28, W); tx(x + w / 2, y + 60, 'TOOLS & PARTS', BOLD, 17, (178, 182, 186), gap=2.4)
    x, y, w, h = fill('sens', (46, 51, 58), 60, .1)
    for q, t in enumerate(('CIS', 'UV', 'MG', 'IR')): d.rounded_rectangle([x + 6 + q * 56, y + 6, x + 54 + q * 56, y + h - 7], 5, outline=(150, 156, 162), width=1.6); tx(x + 30 + q * 56, y + h / 2, t, BOLD, 15.5, (214, 219, 223))
    x, y, w, h = fill('legend', (21, 22, 24), 40, .15)
    for r, x0, x1, _, t in KEYFIELD: tx(x + (x0 + x1) / 2 * w, y + (r + .5) * h / 6, t if t not in '<^>' or not t else {'<': '\u2190', '^': '\u2191', '>': '\u2192'}[t], REG, 11 if len(t) < 2 else 7.4, (196, 202, 206))
    x, y, w, h = fill('pad', (62, 68, 76), 30, .1)
    for q, t in enumerate(('MODE', 'BATCH', 'ADD', 'CLR', 'START', 'STOP')):
        a, b = x + (q % 3) * 60, y + (q // 3) * 30; go = t == 'START'; d.rectangle([a, b, a + 59, b + 29], fill=(8, 150, 138) if go else (150, 44, 40) if t == 'STOP' else (62, 68, 76)); tx(a + 30, b + 15, t, HEAVY, 12.5, W)
    x, y, w, h = fill('jam', (46, 51, 58), 60, .1); tx(x + 12, y + 15, 'JAM ACCESS', HEAVY, 14, (240, 180, 60), 'lm'); tx(x + 12, y + 33, 'LIFT TO OPEN', BOLD, 11.5, (190, 196, 200), 'lm'); d.polygon([(x + 146, y + 32), (x + 166, y + 32), (x + 156, y + 14)], fill=(240, 180, 60))
    x, y, w, h = fill('holder', (222, 220, 210), 50, .4); tx(x + w / 2, y + h / 2, 'A - F', BOLD, 20, (50, 50, 52))
    x, y, w, h = fill('warn3', (226, 172, 40), 70, .6); warn(d, x + w / 2, y + h / 2 + 4, 44, K, (226, 172, 40))
    x, y, w, h = fill('use', (30, 32, 36), 60, .3); tx(x + 12, y + 20, 'WEAR GLOVES', BOLD, 15, W, 'lm'); tx(x + 12, y + 44, 'HOT SURFACE INSIDE', BOLD, 15, (240, 180, 60), 'lm'); tx(x + 12, y + 68, 'LOAD MAX. 75% OF DRUM', BOLD, 13, G, 'lm')
    x, y, w, h = fill('swbtn', (26, 27, 29), 70, 0); d.ellipse([x + 16, y + 16, x + 44, y + 44], outline=W, width=3); d.rectangle([x + 26, y + 10, x + 34, y + 30], fill=(26, 27, 29)); d.rectangle([x + 28.5, y + 11, x + 31.5, y + 29], fill=W)
    a = np.asarray(img, float); fine, cl = T.grain(n, 77), T.grain(n, 78, 26, 26); chip = np.clip(T.grain(n, 79, 3, 3) - 2.05, 0, 1) * keep; sc = T.scratches(n, 80, 110, 160, 1) * np.minimum(keep, 1)
    met = np.zeros((n, n))
    for k in ('mk1', 'mk2', 'mk3', 'motor'): x, y, w, h = R(k); met[y * Q:(y + h) * Q, x * Q:(x + w) * Q] = 1
    a = a + (fine * 1.2 + cl * 2.2 * keep + g * 5 * met + sc * 16)[..., None]; a = a * (1 - chip[..., None] * .55) + chip[..., None] * .55 * 116
    return a, np.clip(np.asarray(spc, float) / 255 + fine * .01 + cl * .03 - chip * .2, .02, 1), fine * .06 - chip * 1.2 - sc * .5 + g * .05 * met


# ── metals and paints with a history ─────────────────────────────────────────
def smudge(n, seed, amt):
    """Finger marks, wiped cleaner and dull patches: only the gloss changes, the colour hardly."""
    l, md, f = T.grain(n, seed, 60, 60), T.grain(n, seed + 1, 14, 30), T.grain(n, seed + 2, 5, 5)
    return amt * (l * .55 + np.clip(md - .4, 0, 2) * .8 + np.clip(f - 1.2, 0, 1) * .6)


def worn(t, seed, gloss=.11, lo=.22, hi=.92, streak=1.5):
    """Adds uneven gloss, faint drips and rubbed spots to a finished tile."""
    d, s, h = t; n = d.shape[0]
    k, drip = smudge(n, seed, gloss), np.clip(T.grain(n, seed + 5, 1.6, 90) - 1.1, 0, 2)
    return d - (k * 26 + drip * streak * 2.4)[..., None], np.clip(s - k - drip * .05, 1 - hi, 1 - lo + .06), h - drip * .05


def perf(n=256):
    base, sp, h = T.metal(n, 31, (156, 160, 164), 4, 1.4, .8, .04, 60)
    y, x = np.mgrid[0:n, 0:n]; c = n / 8
    k = np.floor(y / c); d = np.hypot((x + (k % 2) * c / 2) % c - c / 2, y % c - c / 2); m_ = np.clip((c * .30 - d) / 2 + .5, 0, 1); rim = np.exp(-((d - c * .34) / 2.2) ** 2)
    return base * (1 - m_[..., None] * .92) + rim[..., None] * 18, sp * (1 - m_ * .9), h - m_ * 3.4 + rim * 1.2


def osb(n=1024):
    """Pressed strands: many overlapping flakes, each with its own tone, grain and height."""
    r = T.rng(301); im = Image.new('RGB', (n, n), (168, 128, 80)); hg = Image.new('L', (n, n), 90); d, g = ImageDraw.Draw(im), ImageDraw.Draw(hg)
    for k in range(2600):
        x, y, a, L, w = r.uniform(0, n), r.uniform(0, n), r.normal(.0, .55) + (math.pi / 2 if k % 4 == 0 else 0), r.uniform(50, 170), r.uniform(9, 30)
        t = r.normal(0, 1); c = tuple(int(v) for v in np.clip(np.array((178, 138, 88)) + t * np.array((12, 12, 11)) + r.normal(0, 4, 3), 0, 255)); dx, dy = math.cos(a), math.sin(a)
        pts = [(x + dx * u * L / 2 - dy * v * w / 2 * j, y + dy * u * L / 2 + dx * v * w / 2 * j) for u, v, j in ((-1, -1, .7), (1, -1, 1), (1.04, 1, .6), (-1, 1, 1))]
        for ox in (-n, 0, n):
            for oy in (-n, 0, n):
                q = [(px + ox, py + oy) for px, py in pts]
                if min(p[0] for p in q) < n and max(p[0] for p in q) > 0 and min(p[1] for p in q) < n and max(p[1] for p in q) > 0:
                    d.polygon(q, fill=c, outline=tuple(int(v * .80) for v in c)); g.polygon(q, fill=int(90 + t * 14 + r.uniform(0, 40)))
                    e = [(px, py) for px, py in q]
                    for u in (.3, .6): d.line([(e[0][0] * (1 - u) + e[3][0] * u, e[0][1] * (1 - u) + e[3][1] * u), (e[1][0] * (1 - u) + e[2][0] * u, e[1][1] * (1 - u) + e[2][1] * u)], fill=tuple(int(v * .93) for v in c))
    f, l, sc = T.grain(n, 302), T.grain(n, 303, 70, 70), T.scratches(n, 304, 60, 260, 2)
    a = np.asarray(im, float) + (f * 3 + l * 5 - np.clip(l - 1, 0, 2) * 12 - sc * 26)[..., None]
    return a, np.clip(.16 + l * .02 + sc * .06, 0, 1), np.asarray(hg, float) * .035 + f * .15 - sc * 1.2


def osbedge(n=256):
    y = np.mgrid[0:n, 0:n][0] / n; l, s = T.grain(n, 311, 40, 1.6), T.grain(n, 312, 5, 1.0)
    return T.tint((150, 112, 68), (l, 15), (s, 9), (np.clip(s - 1.4, 0, 2), -46)), np.full((n, n), .10), l * .8 - np.clip(s - 1.4, 0, 2) * 3 + y * 0


def carton(n=512):
    y, x = np.mgrid[0:n, 0:n] / n; fl = np.sin(x * 2 * math.pi * 44); l, f, c = T.grain(n, 321, 60, 60), T.grain(n, 322, 1.2, 1.2), np.clip(T.grain(n, 323, 9, 26) - 1.5, 0, 1); sc = T.scratches(n, 324, 24, 160, 2)
    return T.tint((178, 140, 94), (fl, 1.7), (l, 4.5), (f, 3), (c, -26), (sc, 20)), np.full((n, n), .08), fl * .16 + f * .12 - c - sc * .5


def blued(n=512):
    """Steel that ran too hot: straw, purple and blue bands, carbon dust and a film of oil."""
    d, s, h = T.metal(n, 331, (112, 108, 104), 5, 2.4, .7, .08, 60); q = T.grain(n, 334, 60, 40) * .8 + T.grain(n, 335, 20, 20) * .3; dust = np.clip(T.grain(n, 336, 16, 16) + .2, 0, 2); oil = np.clip(T.grain(n, 337, 34, 60) - .3, 0, 2)
    heat = np.stack([np.interp(q, (-1, -.2, .5, 1.2, 2), v) for v in ((0, 15, 6, -18, -8), (0, 3, -12, -9, -3), (0, -16, 2, 14, 2))], -1)
    return (d + heat) * (1 - (dust * .24 + oil * .16)[..., None]), np.clip(s - dust * .28 + oil * .22, .05, .95), h + dust * .15


def ribbed(n=128):
    y = np.mgrid[0:n, 0:n][0] / n; r = np.abs((y * 2) % 1 - .5) * 2; g = T.grain(n, 341)
    return T.tint((22, 22, 24), (r, 16), (g, 1.6)), .12 + r * .16, r ** .6 * 9


def braid(n=256):
    y, x = np.mgrid[0:n, 0:n] / n; a, b = ((x + y) * 6) % 1, ((x - y) * 6) % 1; up = (np.floor((x + y) * 6) + np.floor((x - y) * 6)) % 2; h = np.where(up > 0, np.sin(a * math.pi), np.sin(b * math.pi)); w = np.sin(np.where(up > 0, b, a) * math.pi * 10) * .15
    return T.tint((128, 131, 136), (h - .6, 78), (w, 60)), np.clip(.35 + h * .4, 0, 1), (h + w) * 6


def sawn(n=1024):
    """Rough pine straight from the saw: arcs of the blade, knots, dark pores."""
    d, s, h = T.boards(n, 595, (170, 136, 88), 5, 7); y, x = np.mgrid[0:n, 0:n] / n; saw = np.sin((x + .10 * np.sin(y * math.pi * 2)) * 2 * math.pi * 46) * np.clip(T.grain(n, 351, 50, 50) * .5 + .7, 0, 1.4)
    k = np.zeros((n, n)); ring = np.zeros((n, n)); r = T.rng(352)
    for _ in range(9):
        cx, cy, q = r.uniform(0, 1), r.uniform(0, 1), r.uniform(.010, .022); dx, dy = np.abs(x - cx), np.abs(y - cy); e = np.hypot(np.minimum(dx, 1 - dx) / 1.6, np.minimum(dy, 1 - dy)) / q
        k = np.maximum(k, np.clip(1.4 - e, 0, 1)); ring += np.exp(-((e - 1.6) / .35) ** 2)
    scuff, dirt = T.scratches(n, 353, 34, 300, 5), np.clip(T.grain(n, 354, 60, 24) - .7, 0, 2)
    return d + (saw * 3.4 - k * 62 - ring * 16 - scuff * 34 - dirt * 14)[..., None], np.clip(s * .35 - dirt * .03, .03, 1), h * 1.3 + saw * .8 - scuff * 2 + k


def overlay(n, col, al):
    return np.concatenate([np.ones((n, n, 3)) * np.asarray(col, float) + T.grain(n, 361)[..., None] * 3, np.clip(al, 0, 1)[..., None] * 255], -1)


def grime(n=512):
    """Dirt that climbs up from the floor. v = 1 is the ground."""
    y = np.mgrid[0:n, 0:n][0] / n; c, f, dr = T.grain(n, 371, 24, 24), T.grain(n, 372, 2, 2), np.clip(T.grain(n, 373, 2.2, 70), 0, 3)
    al = np.clip((y ** 2.4) * (.30 + c * .11) + (y ** 1.4) * dr * .055 + f * .035 * y, 0, .52) * np.clip(y * 9, 0, 1) * np.clip((1 - y) * 60, .8, 1)
    return overlay(n, (52, 45, 36), al), np.full((n, n), .05), f * .2


def wear(n=512):
    """Bare metal where hands, boots and trolleys rub: scratches and chips."""
    sc = T.scratches(n, 381, 70, 190, 1) + T.scratches(n, 382, 26, 120, 3) * .8; ch = np.clip(T.grain(n, 383, 3.4, 2.4) - 1.95, 0, 1) * 1.6; soft = np.clip(T.grain(n, 384, 26, 9) - .9, 0, 1) * .16; y = np.mgrid[0:n, 0:n][0] / n
    return overlay(n, (158, 160, 163), (sc * .55 + ch * .7 + soft) * np.clip(np.sin(y * math.pi) * 3, 0, 1)), np.clip(.5 + sc * .3, 0, 1), -sc * .8 - ch


def lcd():
    im = Image.new('RGB', (512, 256), (7, 24, 22)); d = ImageDraw.Draw(im); f = lambda n, z: T.font(n, z)  # noqa: E731
    d.text((24, 40), 'MODE', font=f(BOLD, 21), fill=(63, 159, 147), anchor='lm'); d.text((100, 40), 'MIX', font=f(BOLD, 27), fill=(125, 240, 226), anchor='lm'); d.text((488, 40), 'STANDBY', font=f(BOLD, 25), fill=(125, 240, 226), anchor='rm')
    d.text((488, 128), '$0', font=f(HEAVY, 82), fill=(182, 255, 245), anchor='rm')
    for x, t in ((24, 'PCS'), (210, 'REJ'), (374, 'BATCH')): d.text((x, 216), t, font=f(BOLD, 21), fill=(63, 159, 147), anchor='lm')
    for x, t in ((82, '0'), (266, '0'), (470, '-')): d.text((x, 216), t, font=f(BOLD, 27), fill=(125, 240, 226), anchor='lm')
    return np.asarray(im, float)


# ── rooms ────────────────────────────────────────────────────────────────────
def concrete(n=2048):
    """Troweled slab, 4.8 m a tile: saw cuts every 2.4 m, hairline cracks, trowel sweeps, tyre and jack marks, damp areas."""
    y, x = np.mgrid[0:n, 0:n] / n * 4.8; g, md, l, big = T.grain(n, 400, .8, .8), T.grain(n, 401, 10, 10), T.grain(n, 402, 90, 90), T.grain(n, 403, 240, 240)
    j = np.minimum(T.line_dist(x, 2.4), T.line_dist(y, 2.4)); joint, lip = np.exp(-(j / .0045) ** 2), np.exp(-(j / .016) ** 2)
    trowel = T.blur(T.scratches(n, 404, 240, 700, 14), 4, 4).clip(-1, 3); r = T.rng(405); im = Image.new('L', (n, n), 0); d = ImageDraw.Draw(im)
    for _ in range(11):                                                 # cracks wander and fork
        px, py, a = r.uniform(0, n), r.uniform(0, n), r.uniform(0, 6.28)
        for s in range(int(r.uniform(40, 130))):
            a += r.normal(0, .34); qx, qy = px + math.cos(a) * 11, py + math.sin(a) * 11
            for ox in (-n, 0, n):
                for oy in (-n, 0, n): d.line([(px + ox, py + oy), (qx + ox, qy + oy)], fill=200 if r.random() < .7 else 110, width=1 if r.random() < .75 else 2)
            px, py = qx, qy
    crack = np.asarray(im, float) / 255; im = Image.new('L', (n, n), 0); d = ImageDraw.Draw(im)
    for k in range(4):                                                  # pairs of narrow wheels
        px, py, a, b, w = r.uniform(0, n), r.uniform(0, n), r.uniform(0, 6.28), r.normal(0, .0011), (30, 78)[k % 2]
        for s in range(900):
            a += b * .3; px, py = px + math.cos(a) * 2, py + math.sin(a) * 2
            for o in (-w, w):
                cx, cy = (px - math.sin(a) * o) % n, (py + math.cos(a) * o) % n; q = 13 if k % 2 else 7; d.ellipse([cx - q, cy - q, cx + q, cy + q], fill=150)
    skid = np.clip(T.blur(np.asarray(im, float), 3, 3), 0, 3) * np.clip(.75 + T.grain(n, 406, 6, 6) * .3, 0, 1.4); damp, stain, pore = np.clip(big * .7 + l * .35 - .9, 0, 1), np.clip(T.grain(n, 407, 40, 40) - 1.4, 0, 1), (T.grain(n, 408, 1.3, 1.3) > 2.6).astype(float); scr = T.scratches(n, 409, 260, 220, 1)
    return (T.tint((112, 110, 106), (l, 6.5), (big, 5), (md, 3), (g, 2.6), (trowel, 2.6), (joint, -62), (lip, -7), (crack, -44), (skid, -5), (stain, -20), (pore, -26), (damp, -24), (scr, 11)),
            np.clip(.30 + trowel * .05 + damp * .52 - stain * .12 - joint * .3 - crack * .2 + l * .03 + skid * .04, .04, .95), g * .10 + md * .20 + trowel * .14 - joint * 7 - crack * 4 - pore * 2 - scr * .4 - damp * .1)


def brick(n=2048):
    y, x = np.mgrid[0:n, 0:n] / n; rows, cols = 20, 7; r = T.rng(41); k = np.floor(y * rows).astype(int); xs = (x + (k % 2) * .5 / cols) % 1; j = np.floor(xs * cols).astype(int)
    tone, hue, dep = r.normal(0, 1, (rows, cols)), r.normal(0, 1, (rows, cols)), r.normal(0, 1, (rows, cols)); burnt = (r.random((rows, cols)) < .12).astype(float)
    ey, ex = np.minimum(y * rows % 1, 1 - y * rows % 1) / rows, np.minimum(xs * cols % 1, 1 - xs * cols % 1) / cols; e = np.minimum(ex, ey) * n; rc = np.hypot(np.clip(16 - ex * n, 0, 99), np.clip(16 - ey * n, 0, 99)); e = np.minimum(e, 16 - rc + 0.0)
    e = e + T.grain(n, 42, 9, 9) * 1.9 + T.grain(n, 46, 2.5, 2.5) * .9; m_ = np.clip((e - 6.5) / 4, 0, 1); soft = np.clip((e - 6.5) / 16, 0, 1)
    g, f, l, pit, face = T.grain(n, 43, 3, 3), T.grain(n, 44), T.grain(n, 45, 150, 150), np.clip(T.grain(n, 47, 3.4, 2.6) - 1.7, 0, 2), T.grain(n, 48, 22, 7)
    b = np.array((106, 60, 47.0)) + tone[k, j][..., None] * np.array((13, 8, 6)) + hue[k, j][..., None] * np.array((7, -1, -5)) - burnt[k, j][..., None] * np.array((38, 16, 8)) + (g * 5.5 + f * 4 + l * 6 + face * 4 - pit * 24)[..., None]; b = b * (.80 + .20 * soft[..., None])
    mort = np.array((112, 105, 95.0)) + (g * 7 + f * 6 + l * 5)[..., None]; mort = mort * (.60 + .40 * np.clip(1 - e / 9, 0, 1))[..., None]
    return b * m_[..., None] + mort * (1 - m_[..., None]), np.clip(.13 + m_ * .10 + g * .02 - pit * .06, .03, 1), m_ * 11 + soft * 3 + dep[k, j] * 1.4 * m_ + (g * 1.1 + face * .8 - pit * 3) * m_ + (g * 1.2 + f * .5) * (1 - m_)


def grate(n=256):
    y, x = np.mgrid[0:n, 0:n]; g, l = T.grain(n, 61), T.grain(n, 62, 20, 20); a, c = np.abs(x % 32 - 16), np.abs(y % 128 - 64); bars, twist = np.clip(3.6 - a, 0, 1), np.clip(4.6 - c, 0, 1); al = np.maximum(bars, twist)
    rgb = np.array((132, 137, 142.0)) + (g * 4 + l * 7 - a * 9 * (bars > 0) - 20 * twist * (1 - bars) + np.sin(x / 32 * math.pi * 6) * 12 * twist * (1 - bars))[..., None]
    return np.concatenate([np.clip(rgb, 40, 210), al[..., None] * 255], -1), np.clip((.62 + l * .08) * al, 0, 1), al * 4 + bars * 2


def cork(n=512):
    g, l, f, h = T.grain(n, 71, 2.6, 2.6), T.grain(n, 72, 40, 40), T.grain(n, 73), (T.grain(n, 74, 1.8, 1.8) > 2.7).astype(float); return T.tint((150, 112, 70), (g, 17), (l, 7), (f, 7), (h, -52)), np.full((n, n), .07), g * 1.2 - h * 3


def tread(n=256):
    """Diamond plate."""
    y, x = np.mgrid[0:n, 0:n] / n; h = np.zeros((n, n))
    for a, ox, oy in ((1, 0, 0), (-1, .5, 0), (-1, 0, .5), (1, .5, .5)):
        dx, dy = (x * 2 - ox * 2 - .5 + .5) % 1 - .5, (y * 2 - oy * 2 - .5 + .5) % 1 - .5
        for sx in (0,): u, v = (dx + a * dy) * .7071, (dy - a * dx) * .7071; h = np.maximum(h, np.where((np.floor(x * 2) + np.floor(y * 2)) % 2 == (0 if a > 0 else 1), np.clip(1 - (np.abs(u) / .34) ** 2 - (np.abs(v) / .075) ** 2, 0, 1), 0))
    g, l = T.grain(n, 75), T.grain(n, 76, 20, 20); return T.tint((96, 99, 104), (np.clip(h * 3, 0, 1), 46), (g, 3), (l, 6)), np.clip(.35 + h * .5, 0, 1), np.clip(h * 2.4, 0, 1) * 9 + g * .1


def route():
    """Dry-erase street map with a marked route and hand-written notes."""
    w, h = 1024, 640; im = Image.new('RGB', (w, h), (228, 231, 230)); d = ImageDraw.Draw(im); r = T.rng(91); xs, ys = [0], [0]
    while xs[-1] < w: xs.append(xs[-1] + int(r.integers(52, 104)))
    while ys[-1] < h: ys.append(ys[-1] + int(r.integers(44, 84)))
    d.polygon([(0, 470), (180, 505), (340, 590), (380, 640), (0, 640)], fill=(170, 196, 208))
    for i in range(len(xs) - 1):
        for j in range(len(ys) - 1):
            if ys[j] > 430 and xs[i] < 330: continue
            c = [(204, 209, 207), (212, 214, 208), (196, 203, 204), (190, 207, 184)][int(r.choice(4, p=(.4, .3, .22, .08)))]; g = 6
            if r.random() < .3: q = (ys[j] + ys[j + 1]) // 2; d.rectangle([xs[i] + g, ys[j] + g, xs[i + 1] - g, q - 3], fill=c); d.rectangle([xs[i] + g, q + 3, xs[i + 1] - g, ys[j + 1] - g], fill=c)
            else: d.rectangle([xs[i] + g, ys[j] + g, xs[i + 1] - g, ys[j + 1] - g], fill=c)
    d.line([(0, 250), (300, 300), (560, 250), (1024, 330)], fill=(240, 214, 140), width=17); d.line([(700, 0), (660, 260), (760, 640)], fill=(240, 214, 140), width=13)
    X, Y = lambda i: xs[min(i, len(xs) - 2)], lambda j: ys[min(j, len(ys) - 2)]  # noqa: E731
    path = [(X(2), Y(6)), (X(2), Y(4)), (X(5), Y(4)), (X(5), Y(2)), (X(9), Y(2)), (X(9), Y(5)), (X(11), Y(5))]; d.line(path, fill=(12, 140, 130), width=8, joint='curve')
    for q, p in enumerate((path[0], path[3], path[-1])): d.ellipse([p[0] - 21, p[1] - 21, p[0] + 21, p[1] + 21], outline=(190, 44, 38), width=6); d.text((p[0] + 32, p[1] - 30), ('1', '2', '3')[q], font=T.font(HEAVY, 34), fill=(190, 44, 38))
    d.text((44, 40), 'ROUTES', font=T.font(HEAVY, 40), fill=(34, 40, 60))
    for q, t in enumerate(('MON  DOCK 24', 'WED  CASH RUN', 'FRI  SERVICE')): d.text((760, 510 + q * 34), t, font=T.font(MONO, 25), fill=(40, 60, 120))
    a = np.asarray(im, float); er = np.asarray(Image.fromarray(T.u8(T.grain(1024, 92, 50, 16)[:h] * 40 + 120)), float) / 255 - .47; return a + (er * 22)[..., None], np.clip(.55 - np.abs(er) * .3, 0, 1), np.zeros((h, w))


def notes():
    """Papers for the cork board: list, receipt, plan, photo of the street, small notes. 4 x 2 cells."""
    im = Image.new('RGB', (1024, 512), (214, 212, 204)); d = ImageDraw.Draw(im); r = T.rng(93); ink = (52, 54, 62)
    for c in range(8):
        x, y = (c % 4) * 256, (c // 4) * 256; col = [(226, 223, 214), (234, 232, 226), (196, 208, 218), (236, 214, 128), (228, 226, 220), (222, 218, 206), (206, 222, 200), (232, 230, 224)][c]; d.rectangle([x, y, x + 255, y + 255], fill=col); t = ['SHIFT LIST', 'RECEIPT', 'FLOOR PLAN', 'CALL AT 9', 'PARTS', 'POWER', 'KEYS', 'ROUTE 2'][c]; d.text((x + 22, y + 22), t, font=T.font(HEAVY, 28), fill=ink)
        if c == 2:
            d.rectangle([x + 30, y + 74, x + 226, y + 226], outline=(50, 80, 120), width=4); d.line([(x + 120, y + 74), (x + 120, y + 160)], fill=(50, 80, 120), width=4); d.line([(x + 120, y + 160), (x + 226, y + 160)], fill=(50, 80, 120), width=4)
            for q in range(4): d.rectangle([x + 44 + q * 17, y + 90, x + 56 + q * 17, y + 106], outline=(50, 80, 120), width=2)
        else:
            for q in range(6):
                w = int(r.integers(90, 190)); d.line([(x + 24, y + 80 + q * 26), (x + 24 + w, y + 80 + q * 26 + int(r.integers(-1, 2)))], fill=(110, 112, 120), width=4)
                if c in (1, 4): d.line([(x + 202, y + 80 + q * 26), (x + 232, y + 80 + q * 26)], fill=(150, 60, 54), width=4)
    f = T.grain(1024, 94)[:512]; l = T.grain(1024, 95, 60, 60)[:512]; return np.asarray(im, float) + (f * 2 + l * 4)[..., None], np.full((512, 1024), .10), l * .4


def shell_overlays():
    n = 512; y, x = np.mgrid[0:n, 0:n] / n; c, f, big = T.grain(n, 421, 22, 22), T.grain(n, 422, 2.5, 2.5), T.grain(n, 423, 60, 40); out = {}
    # dirt along the foot of walls and machines: v = 1 is the dirty edge
    out['s_dirt'] = (overlay(n, (34, 30, 26), np.clip(y ** 2.2 * (.62 + c * .2) + f * .05 * y, 0, .8) * np.clip(y * 8, 0, 1)), np.full((n, n), .05), f * .2)
    # efflorescence: white salt that blooms out of damp brick
    p1, p2, p3, run = T.grain(n, 431, 26, 110), T.grain(n, 432, 7, 30), T.grain(n, 433, 1.6, 5), np.clip(T.grain(n, 434, 1.4, 90), 0, 3)
    out['s_salt'] = (overlay(n, (186, 180, 168), np.clip(p1 * .34 + p2 * .30 + p3 * .10 - .12, 0, 1.2) * np.sin(np.clip(y * 1.05, 0, 1) * math.pi) ** .9 * (.20 + run * .05)), np.full((n, n), .04), f * .3)
    d = np.hypot(x - .5, y - .5) * 2 + T.grain(n, 424, 45, 45) * .13 + T.grain(n, 425, 14, 14) * .035; out['s_puddle'] = (overlay(n, (30, 31, 32), np.clip((.86 - d) * 9, 0, 1) * .46), np.clip((.86 - d) * 9, 0, 1), np.zeros((n, n)))
    h = 128; yy, xx = np.mgrid[0:h, 0:h] / h; al = np.sin(xx * math.pi) ** 1.6 * np.clip(1 - yy, 0, 1) ** 1.5; out['s_haze'] = (np.concatenate([np.ones((h, h, 3)) * (206, 222, 226.0), al[..., None] * 34], -1), None, None)
    out['s_jug'] = (np.full((64, 64, 4), (70, 140, 206, 92.0)), np.ones((64, 64)), np.zeros((64, 64)))
    return out


def sources():
    solid = lambda c: np.ones((16, 16, 3)) * np.asarray(c, float)  # noqa: E731
    n, T0 = 512, T
    w = np.ones((64, 64, 3)) * np.array((218, 221, 222.0)) + T.grain(64, 430)[..., None]
    gun = T.paint(n, 440, (54, 58, 64), 30, 1.0, .42); walnut = T.boards(1024, 81, (86, 58, 40), 3, 5); sc, ring = T.scratches(1024, 82, 60, 260, 1), np.clip(T.grain(1024, 83, 50, 50) - 1, 0, 2); walnut = (walnut[0] + (sc * 26 - ring * 9)[..., None], np.clip(walnut[1] + .16 - ring * .12 - sc * .1, .05, 1), walnut[2] - sc * .5)
    rubf = np.clip(T.grain(n, 451, 26, 26) - .6, 0, 2)
    out = dict(watlas=atlas(), perf=perf(), osb=osb(), osbedge=osbedge(), carton=carton(), blued=blued(), ribbed=ribbed(), braid=braid(), sawn=sawn(), grime=grime(), wear=wear(), lcd=(lcd(), None, None),
               slate=(T.tint((47, 52, 59), (T.grain(n, 460, 2.6, 2.6), 1.5), (T.grain(n, 461), 1.0), (T.grain(n, 462, 60, 60), 1.6), (rubf, 2.0)), np.clip(.34 + T.grain(n, 460, 2.6, 2.6) * .04 + rubf * .10, 0, 1), T.grain(n, 460, 2.6, 2.6) * .55),
               silicone=T.matte(n, 470, (62, 68, 76), 1.4, .2, .16), foam=T.moulded(n, 475, (24, 25, 27), 3, .06, 1.0), clear=(np.full((64, 64, 4), (190, 214, 216, 15.0)), np.ones((64, 64)), np.zeros((64, 64))),
               stain=worn(T.metal(n, 560, (150, 153, 157), 6.5, 2.0, .74, .07, 90), 700, .15), charcoal=worn(gun, 710, .10), pgrey=worn(T.paint(n, 500, (118, 123, 126)), 720), pblack=worn(T.paint(n, 520, (30, 32, 35), 60, 1.2, .46), 730, .10, streak=.6), galv=worn(T.spangle(n, 565, (134, 139, 143)), 740, .13), pred=worn((lambda q: (q[0], q[1] * .62, q[2] + T0.grain(n, 531, 1.8, 1.8) * .2))(T.paint(n, 530, (146, 26, 22), 40, .9, .60)), 750, .10, streak=.8), safety=worn(T.paint(n, 300, (198, 146, 28), 60), 760, .12, streak=2.4),
               brick=brick(), s_grate=grate(), cork=cork(), epoxy=concrete(), s_tread=tread(), s_map=route(), s_notes=notes(), s_walnut=walnut, s_white=(w, np.full((64, 64), .5), np.zeros((64, 64))), s_wood=T.boards(1024, 85, (128, 94, 60), 8, 7), s_plastic=T.moulded(n, 480, (176, 180, 182), 1.2, .36, .2), s_nose=worn(T.paint(n, 545, (206, 152, 26), 60), 770, .10), s_red=(solid((150, 34, 30)), np.full((16, 16), .4), np.zeros((16, 16))), em_blue=(solid((70, 170, 255)), None, None))
    out.update(shell_overlays())
    return out
