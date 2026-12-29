"""Prints of the mainboard set: the board itself with its tracks and labels, and one sheet for everything small.
Drawn from the positions in board.py, so every label sits next to its part."""
import math

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

import board as B
from textures import BOLD, MONO, REG, TEAL, font, grain, metal, pack, rng

SIZE3 = {'pins': (640, 640), 'cpu_top2': (640, 640), 'cpu_pads2': (640, 640), 'lid': (560, 560), 'mark': (240, 80), 'm2_lbl': (560, 88), 'sink_lbl': (330, 80), 'choke': (96, 96),
         'hub_lbl': (360, 190), 'io_face': (1000, 270), 'shroud': (640, 100), 'battery': (200, 200), 'chip_a': (200, 200), 'chip_b': (160, 160), 'chip_c': (140, 140), 'ram_lbl': (600, 145), 'fingers3': (720, 48), 'wire': (24, 24), 'green': (24, 24)}
REG3 = pack(SIZE3, 2048)
UV3 = {k: ((x + 1) / 2048, (y + 1) / 2048, (x + w - 1) / 2048, (y + h - 1) / 2048) for k, (x, y, w, h) in REG3.items()}
W_, K = (206, 210, 210), (20, 22, 25)


def board():
    """Matt dark board seen from above, 2048 x 2048 stretched over 299 x 239 mm."""
    n, w, d = 2048, B.W - .006, B.D - .006
    X, Y = lambda x: (x / w + .5) * n, lambda y: (.5 - y / d) * n  # noqa: E731
    sx, sy = n / w, n / d
    img, hgt = Image.new('RGB', (n, n), (17, 20, 24)), Image.new('L', (n, n), 60)
    dr, dh = ImageDraw.Draw(img), ImageDraw.Draw(hgt)
    plane, trace, trace2, via = (23, 28, 34), (40, 53, 61), (54, 70, 78), (150, 120, 66)

    def area(x0, x1, y0, y1, c=plane, r=10):
        dr.rounded_rectangle([X(x0), Y(y1), X(x1), Y(y0)], r, fill=c)
    # power planes: large quiet fields
    for a in ((-.147, -.092, -.012, .092), (-.088, .010, .0745, .0945), (.060, .147, .008, .068), (.060, .147, .070, .117), (-.147, -.100, -.070, -.016), (.066, .146, -.064, -.010)):
        area(*a)

    def line(pts, c=trace, wd=3, ends=True):
        q = [(X(x), Y(y)) for x, y in pts]
        dr.line(q, fill=c, width=wd, joint='curve')
        dh.line(q, fill=92, width=wd, joint='curve')
        if ends:
            for px, py in (q[0], q[-1]):
                dr.ellipse([px - 6, py - 6, px + 6, py + 6], fill=via)
                dr.ellipse([px - 2, py - 2, px + 2, py + 2], fill=(8, 9, 10))

    def bus(a, b, cnt, pitch, way, c=trace, tune=0.0, mid=.5):
        """Bundle of parallel tracks from a to b with 45 degree corners. way = x: leaves sideways, y: leaves up or down."""
        for k in range(cnt):
            o = (k - (cnt - 1) / 2) * pitch
            if way == 'x':
                (x0, y0), (x1, y1) = (a[0], a[1] + o), (b[0], b[1] + o)
                s = abs(y1 - y0)
                m = x0 + (x1 - x0) * mid - math.copysign(s / 2, x1 - x0) + o * (.41 if (y1 - y0) * (x1 - x0) < 0 else -.41)
                p = [(x0, y0), (m, y0), (m + math.copysign(s, x1 - x0), y1)]
                if tune and k % 2 == 0:                       # length matching: a short wave
                    xx, g = p[-1][0] + .001, .0011
                    while abs(x1 - xx) > .004 and (x1 - xx) * (x1 - x0) > 0 and len(p) < 40:
                        p += [(xx, y1), (xx + .0005, y1 + g), (xx + .0011, y1 + g), (xx + .0016, y1)]
                        xx += .0021
                p.append((x1, y1))
            else:
                (x0, y0), (x1, y1) = (a[0] + o, a[1]), (b[0] + o, b[1])
                s = abs(x1 - x0)
                m = y0 + (y1 - y0) * mid - math.copysign(s / 2, y1 - y0) + o * (.41 if (y1 - y0) * (x1 - x0) < 0 else -.41)
                p = [(x0, y0), (x0, m), (x1, m + math.copysign(s, y1 - y0)), (x1, y1)]
            line(p, c if k % 5 else trace2)
    cx, cy = B.CPU
    for k in range(6):                                          # processor to memory
        bus((cx + .034, cy - .030 + k * .0125), (.0165, cy - .046 + k * .0190), 10, .00105, 'x', tune=1, mid=.34)
    for i, x in enumerate(B.SLOT_X):                            # processor and hub to the cards
        if i < 5:
            bus((cx - .024 + i * .0115, cy - .036), (x + .002, B.SLOT_Y + .028), 7, .0011, 'y', mid=.62 - .05 * i)
        else:
            bus((x - .003 if i < 7 else x, -.0250 if i < 7 else B.HUB[1] - .0240), (x + .002 if i < 7 else x, B.SLOT_Y + .0335), 7, .0011, 'y', mid=.4)
    bus((cx + .034, cy - .031), (B.HUB[0] - .024, B.HUB[1] + .008), 8, .0011, 'x', trace2, mid=.62)
    bus((-.1300, -.0090), (-.1300, -.0600), 9, .0012, 'y')
    bus((-.1130, -.0520), (-.0900, -.0600), 6, .0011, 'x')
    bus((.0610, .0720), (.0610, .0980), 5, .0012, 'y')
    bus((.0980, .0700), (.1080, .0760), 6, .0011, 'y')
    bus((.1200, .0100), (.1310, .0100), 8, .0012, 'x')
    bus((.0830, .0470), (.0960, -.0060), 7, .0011, 'y')
    bus((.1090, .0480), (.1080, -.0060), 6, .0011, 'y')
    bus((.0660, .0560), (.0745, .0560), 5, .0012, 'x', mid=.5)
    bus((-.0500, .0965), (cx - .012, cy + .038), 9, .0011, 'y')
    bus((-.1080, -.0240), (-.0900, .0020), 5, .0011, 'y')
    for x0, x1, y in ((-.130, -.114, -.0040), (.095, .101, .1040), (.095, .101, .0830)):
        bus((x0, y), (x1, y), 6, .0011, 'x')
    r = rng(5)
    for _ in range(420):                                       # stitching vias
        x, y = X(r.uniform(-w / 2 + .004, w / 2 - .004)), Y(r.uniform(-d / 2 + .004, d / 2 - .004))
        if img.getpixel((int(x), int(y))) in ((17, 20, 24), plane):
            dr.ellipse([x - 4, y - 4, x + 4, y + 4], fill=(74, 64, 44))
            dr.ellipse([x - 1.5, y - 1.5, x + 1.5, y + 1.5], fill=(8, 9, 10))
    # ── white print: outlines and plain names next to every part
    lay = Image.new('RGBA', (n, n), (0, 0, 0, 0))
    ds = ImageDraw.Draw(lay)

    def box(x, y, bw, bh, wd=3, c=W_, r=6):
        ds.rounded_rectangle([X(x - bw / 2), Y(y + bh / 2), X(x + bw / 2), Y(y - bh / 2)], r, outline=c, width=wd)

    def text(x, y, s, mm=2.4, c=W_, a='mm', f=BOLD, turn=0):
        h = int(mm / 1000 * sy * 1.32)
        im = Image.new('RGBA', (int(len(s) * h * 1.0) + 20, int(h * 1.6)), (0, 0, 0, 0))
        ImageDraw.Draw(im).text((im.width / 2, im.height / 2), s, font=font(f, h), fill=c, anchor='mm')
        im = im.crop(im.getbbox())
        im = im.resize((max(1, int(im.width * sx / sy)), im.height), Image.LANCZOS)      # the sheet is stretched, letters are not
        if turn:
            im = im.rotate(90, expand=True)
            im = im.resize((max(1, int(im.width * (sx / sy) ** 1)), max(1, int(im.height / (sx / sy)))), Image.LANCZOS)
        ox = {'l': 0, 'm': -im.width / 2, 'r': -im.width}[a[0]]
        lay.alpha_composite(im, (int(X(x) + ox), int(Y(y) - im.height / 2)))
    box(cx, cy, .0750, .0790)
    text(cx - .0020, cy - .0440, 'PROCESSOR', 3.0, a='lm')
    for k in range(4):
        x = B.RAM[0] + (k - 2) * B.RAM_DX
        text(x, B.RAM[1] + .0815, str(k + 1), 2.6, W_ if k % 2 == 0 else (60, 214, 200))
    text(B.RAM[0] - .008, B.RAM[1] + .0865, 'MEMORY  USE 2 + 4', 2.2)
    box(B.M2[0], B.M2[1], .0900, .0270)
    text(B.M2[0] + .0445, B.M2[1] + .0165, 'SYSTEM DRIVE', 2.6, a='rm')
    for i, x in enumerate(B.SLOT_X):
        box(x, B.SLOT_Y + .0010, .0112, .0530, 2)
        text(x, B.SLOT_Y + .0310, 'CARD %d' % (i + 1), 2.2)
    for x, y, bw, bh, s, tx, ty, t_ in ((.1385, .036, .0150, .0560, 'MAIN POWER', .1285, .036, 1), (-.1385, .066, .0150, .0220, 'CPU POWER', -.1385, .0810, 0), (-.1385, .040, .0150, .0220, '', 0, 0, 0),
                                        (.1080, .0300, .0200, .0140, 'CODE', .1080, .0205, 0), (.0800, .0040, .0250, .0250, 'BATTERY', .0800, -.0115, 0), (.1160, .1040, .0090, .0170, '', 0, 0, 0), (.1160, .0830, .0090, .0170, 'FRONT PANEL', .1250, .0935, 1)):
        box(x, y, bw, bh, 2)
        if s:
            text(tx, ty, s, 2.3, turn=t_)
    text(.0760, .0220, 'START', 2.0)
    text(.0895, .0220, 'RESET', 2.0)
    for x, s in ((.0560, 'FAN 1'), (.0720, 'FAN 2'), (.0880, 'FAN 3')):
        text(x, .1040, s, 2.0)
    text(.1420, -.0540, 'DATA', 2.0)
    text(.0300, .1145, 'MINING BOARD  V2', 2.6, a='mm')
    text(-.1180, .1140, 'REV 2.1', 1.8, a='mm', f=REG)
    for x0, y0, x1, y1 in ((-.146, -.0735, -.122, -.0735), (.121, -.0735, .146, -.0735)):
        ds.line([X(x0), Y(y0), X(x1), Y(y1)], fill=(*TEAL, 255), width=5)
    for k in range(5):                                          # accent stripes in the free corner
        a = -.1440 + k * .0050
        ds.polygon([(X(a), Y(-.0440)), (X(a + .0024), Y(-.0440)), (X(a + .0084), Y(-.0340)), (X(a + .0060), Y(-.0340))], fill=(*TEAL, 210))
    m = np.asarray(lay, float)
    al = m[..., 3:] / 255 * .92
    a = np.asarray(img, float) * (1 - al) + m[..., :3] * al
    h = np.asarray(hgt.filter(ImageFilter.GaussianBlur(.7)), float) / 255
    a = a + grain(n, 700)[..., None] * .7
    lum = a.mean(-1)
    return a, np.clip(.34 + (lum - 20) / 420, 0, 1), h * 1.8 + al[..., 0] * .5


def substrate(n=256):
    g = grain(n, 710)
    yy = np.mgrid[0:n, 0:n][0] / n
    return np.ones((n, n, 3)) * np.asarray((19, 26, 27.0)) + g[..., None] * .9 + (np.sin(yy * 60) > .96)[..., None] * 3, np.full((n, n), .42), g * .05


def small():
    n = 2048
    img, hgt = Image.new('RGB', (n, n), (26, 28, 31)), Image.new('L', (n, n), 0)

    class Card:
        def __init__(self, k, c, h=0):
            self.x, self.y, self.w, self.h = REG3[k]
            self.im, self.hm = Image.new('RGB', (self.w, self.h), c), Image.new('L', (self.w, self.h), h)
            self.d, self.e = ImageDraw.Draw(self.im), ImageDraw.Draw(self.hm)

        def __enter__(self):
            return self

        def __exit__(self, *_):
            img.paste(self.im, (self.x, self.y))
            hgt.paste(self.hm, (self.x, self.y))

        def t(self, x, y, s, size, c, a='mm', f=BOLD):
            self.d.text((x, y), s, font=font(f, size), fill=c, anchor=a)

        def both(self, b, c, h, r=0):
            self.d.rounded_rectangle(b, r, fill=c)
            self.e.rounded_rectangle(b, r, fill=h)
    gold = (206, 168, 84)
    with Card('pins', (24, 25, 28)) as c:                       # fine spring contacts around a middle field
        q = 40
        p = c.w / q
        for i in range(q):
            for j in range(q):
                if 14 <= i < 26 and 14 <= j < 26 or i < 1 or j < 1 or i >= q - 1 or j >= q - 1:
                    continue
                x, y = (i + .5) * p, (j + .5) * p
                c.both([x - 5, y - 5, x + 5, y + 5], (44, 40, 32), 60, 2)
                c.both([x - 4, y - 2.5, x + 4, y + 2.5], gold if (i + j) % 2 else (224, 188, 104), 220, 2)
        c.both([14 * p + 4, 14 * p + 4, 26 * p - 4, 26 * p - 4], (17, 18, 20), 0, 8)
        for i in range(4):
            for j in range(3):
                c.both([14 * p + 28 + i * 38, 14 * p + 40 + j * 46, 14 * p + 50 + i * 38, 14 * p + 54 + j * 46], (120, 88, 60), 160, 2)
    with Card('cpu_pads2', (26, 58, 48)) as c:
        q = 38
        p = c.w / q
        for i in range(1, q - 1):
            for j in range(1, q - 1):
                if not (13 <= i < 25 and 13 <= j < 25):
                    c.both([i * p + 2.5, j * p + 2.5, i * p + p - 2.5, j * p + p - 2.5], (212, 174, 90), 140, 3)
        for i in range(5):
            for j in range(5):
                c.both([13 * p + 22 + i * 37, 13 * p + 28 + j * 37, 13 * p + 44 + i * 37, 13 * p + 42 + j * 37], (126, 98, 72), 230, 2)
    with Card('cpu_top2', (24, 50, 43)) as c:                   # green rim with fan-out tracks
        m = c.w / 2
        for k in range(64):
            o = -260 + k * 8.3
            for a, b in (((m + o * .8, 110), (m + o, 6)), ((m + o * .8, c.h - 110), (m + o, c.h - 6)), ((110, m + o * .8), (6, m + o)), ((c.w - 110, m + o * .8), (c.w - 6, m + o))):
                c.d.line([a, b], fill=(36, 74, 62), width=3)
        c.d.rectangle([3, 3, c.w - 4, c.h - 4], outline=(40, 84, 70), width=4)
    with Card('lid', (160, 163, 167)) as c:                     # laser marking on the brushed lid
        me, _, _ = metal(c.w, 720, (160, 163, 167), 4.0, 1.4, .8, .05, 120)
        c.im.paste(Image.fromarray(np.clip(me, 0, 255).astype(np.uint8)), (0, 0))
        e, m = (74, 77, 81), c.w / 2
        c.t(m, 118, 'MINING', 76, e)
        c.t(m, 200, 'PROCESSOR', 76, e)
        c.d.line([80, 262, c.w - 80, 262], fill=e, width=3)
        c.t(m, 306, 'LOT 26 0417   MADE IN SAN ANDREAS', 21, e, f=REG)
        c.t(m, 346, 'S/N 00A7 5C21 F3', 26, e, f=MONO)
        r = rng(3).random((16, 16)) > .48
        for i in range(16):
            for j in range(16):
                if r[i, j] or i == 0 or j == 15:
                    c.d.rectangle([80 + i * 7, 400 + j * 7, 86 + i * 7, 406 + j * 7], fill=e)
        c.d.polygon([(c.w - 170, 500), (c.w - 90, 500), (c.w - 130, 420)], outline=e, width=5)
        c.t(c.w - 130, 478, '!', 40, e)
        c.t(m + 12, 456, 'HANDLE BY', 22, e, f=REG)
        c.t(m + 12, 486, 'THE EDGES', 22, e, f=REG)
    with Card('mark', (150, 154, 158)) as c:
        c.d.rectangle([0, 0, c.w, c.h], fill=(24, 26, 29))
        c.t(c.w / 2, 41, 'LIFT', 52, W_)
    with Card('m2_lbl', K) as c:
        c.d.rectangle([0, 0, 12, c.h], fill=TEAL)
        c.t(36, 30, 'SYSTEM DRIVE', 40, W_, 'lm')
        c.t(36, 66, 'FAST STORAGE FOR THE MINER', 19, (140, 146, 150), 'lm', REG)
        c.t(c.w - 18, 44, 'M.2', 46, TEAL, 'rm')
    for k, s, z in (('sink_lbl', 'POWER STAGE', 38), ('shroud', 'MINING BOARD', 54)):
        with Card(k, (33, 35, 38)) as c:
            c.t(24 if k == 'shroud' else c.w / 2, c.h / 2, s, z, W_, 'lm' if k == 'shroud' else 'mm')
            if k == 'shroud':
                for i in range(6):
                    c.d.polygon([(500 + i * 22, 78), (510 + i * 22, 78), (536 + i * 22, 22), (526 + i * 22, 22)], fill=TEAL)
    with Card('choke', (78, 81, 84)) as c:
        c.t(48, 50, 'R22', 34, (196, 198, 198))
        c.d.rectangle([5, 5, 90, 90], outline=(52, 54, 57), width=4)
    with Card('hub_lbl', (152, 156, 160)) as c:
        me, _, _ = metal(512, 722, (158, 161, 164), 5, 1.6, .8)
        c.im.paste(Image.fromarray(np.clip(me[:c.h, :c.w], 0, 255).astype(np.uint8)), (0, 0))
        c.t(c.w / 2, 74, 'CARD HUB', 56, (44, 47, 51))
        c.t(c.w / 2, 128, 'CONNECTS ALL GRAPHICS CARDS', 18, (70, 74, 78), f=REG)
        c.d.rectangle([40, 158, c.w - 40, 166], fill=TEAL)
    with Card('io_face', (168, 171, 175)) as c:
        me, _, _ = metal(1024, 723, (164, 167, 171), 4, 1.4, .8)
        c.im.paste(Image.fromarray(np.clip(me[:c.h, :c.w], 0, 255).astype(np.uint8)), (0, 0))
        dark = (12, 13, 15)

        def port(x, y, w, h, col, s=None):
            c.both([x - 6, y - 6, x + w + 6, y + h + 6], (110, 113, 117), 90, 8)
            c.both([x, y, x + w, y + h], dark, 0, 5)
            c.both([x + 8, y + h * .34, x + w - 8, y + h * .66], col, 120, 3)
            if s:
                c.t(x + w / 2, 254, s, 19, (52, 55, 59))
        port(40, 34, 92, 82, (150, 150, 152))
        port(40, 140, 92, 82, (150, 150, 152), 'SCREEN')
        for k in range(3):
            port(178 + k * 122, 34, 92, 44, (24, 98, 170))
            port(178 + k * 122, 104, 92, 44, (24, 98, 170))
            port(178 + k * 122, 174, 92, 44, TEAL, 'USB')
        for k in range(2):
            port(562 + k * 142, 60, 110, 128, (176, 150, 84), 'NETWORK %d' % (k + 1))
        for i, q in enumerate(((52, 170, 92), (206, 120, 150), (40, 110, 180))):
            y = 48 + i * 70
            c.both([868, y - 26, 920, y + 26], (90, 93, 97), 80, 26)
            c.both([874, y - 20, 914, y + 20], q, 120, 20)
            c.both([884, y - 10, 904, y + 10], dark, 0, 10)
        c.t(894, 254, 'SOUND', 19, (52, 55, 59))
    with Card('battery', (188, 191, 194)) as c:
        me, _, _ = metal(256, 724, (188, 191, 194), 4, 1.4, .8)
        c.im.paste(Image.fromarray(np.clip(me[:c.h, :c.w], 0, 255).astype(np.uint8)), (0, 0))
        c.t(100, 70, '+', 76, (96, 99, 103))
        c.t(100, 128, '3 V', 44, (96, 99, 103))
    for k, a, b in (('chip_a', 'BIOS', '8 MB'), ('chip_b', 'PWM', '6+2'), ('chip_c', 'LAN', '2.5G')):
        with Card(k, (27, 28, 31)) as c:
            c.t(c.w / 2, c.h * .42, a, c.w * .24, (150, 154, 158))
            c.t(c.w / 2, c.h * .68, b, c.w * .13, (112, 116, 120), f=MONO)
            c.d.ellipse([12, 12, 28, 28], fill=(52, 54, 58))
    with Card('ram_lbl', (33, 35, 38)) as c:
        c.t(24, 54, 'MEMORY', 66, W_, 'lm')
        c.t(24, 112, 'KEEPS THE RIG RUNNING', 23, (140, 146, 150), 'lm', REG)
        for i in range(7):
            c.d.polygon([(400 + i * 26, 116), (412 + i * 26, 116), (446 + i * 26, 28), (434 + i * 26, 28)], fill=TEAL)
    with Card('fingers3', (19, 26, 27)) as c:
        for k in range(72):
            c.both([k * 10 + 2, 5, k * 10 + 8, 46], (216, 178, 92), 160, 1)
    for k, c_ in (('wire', (24, 25, 27)), ('green', (27, 58, 49))):
        with Card(k, c_):
            pass
    a = np.asarray(img, float)
    lum = a.mean(-1)
    return a + grain(n, 711)[..., None] * .6, np.clip(.36 + lum / 520, 0, 1), np.asarray(hgt.filter(ImageFilter.GaussianBlur(.6)), float) / 255 * 2.6


def code():
    """Two digit status display that glows: 88 would mean trouble, A0 means everything is fine."""
    im = Image.new('RGB', (140, 84), (10, 3, 3))
    d = ImageDraw.Draw(im)
    seg = {'A': 'abcefg', '0': 'abcdef'}
    for i, ch in enumerate('A0'):
        x, y = 18 + i * 58, 12
        S = dict(a=(x + 6, y, x + 40, y + 8), g=(x + 6, y + 27, x + 40, y + 35), d=(x + 6, y + 54, x + 40, y + 62), f=(x, y + 4, x + 8, y + 30), b=(x + 38, y + 4, x + 46, y + 30), e=(x, y + 32, x + 8, y + 58), c=(x + 38, y + 32, x + 46, y + 58))
        for k, q in S.items():
            d.rounded_rectangle(q, 3, fill=(255, 74, 56) if k in seg[ch] else (44, 10, 10))
    return np.asarray(im, float)

