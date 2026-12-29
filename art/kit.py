"""Shared by build_props.py and build_mlo.py: textures, materials, modelling helpers, assembly."""
import bpy, bmesh, json, math, pathlib, random, re, struct
import numpy as np
from mathutils import Vector, Matrix
from mathutils.bvhtree import BVHTree

HERE = pathlib.Path(__file__).resolve().parent
TEX = HERE / 'textures'; TEX.mkdir(exist_ok=True)
pi = math.pi
bpy.ops.wm.read_factory_settings(use_empty=True)
SPAN = {'dye_label': (math.radians(-88), math.radians(40)), 'glue_label': (-1.5 * math.pi, .5 * math.pi)}   # from and to, radians from the front
FIT = {'front_sign', 'front_hair', 'front_nails', 'crate_icons', 'crate_label', 'uv_timer', 'tray_numbers', 'file_grit'}   # pictures, not tiles
WRAP = {'dye_label', 'glue_label'}   # pictures that go round a bottle

# --- materials: name -> (shader, colour, kind, size, roughness, metallic, alpha, emission) ---
MATS = {
    'plastic_dark':  ('normal_spec.sps', (0.033, 0.018, 0.012), 'grain', 512, .45, 0, 1, 0),
    'plastic_white': ('normal_spec.sps', (0.863, 0.776, 0.658), 'grain', 512, .35, 0, 1, 0),
    'accent':        ('normal_spec.sps', (0.275, 0.068, 0.089), 'grain', 512, .35, 0, 1, 0),
    'metal':         ('normal_spec.sps', (.60, .62, .64), 'brushed', 512, .25, 1, 1, 0),
    'wood':          ('normal_spec.sps', (0.195, 0.068, 0.027), 'wood', 1024, .5, 0, 1, 0),
    'leather':       ('normal_spec.sps', (0.144, 0.056, 0.031), 'leather', 1024, .55, 0, 1, 0),
    'stone':         ('normal_spec.sps', (0.815, 0.716, 0.584), 'marble', 1024, .2, 0, 1, 0),
    'ceramic':       ('normal_spec.sps', (0.863, 0.784, 0.672), 'smooth', 512, .1, 0, 1, 0),
    'rubber':        ('normal_spec.sps', (0.014, 0.009, 0.007), 'grain', 512, .8, 0, 1, 0),
    'cardboard':     ('normal_spec.sps', (.42, .27, .14), 'card', 512, .9, 0, 1, 0),
    'emery':         ('normal_spec.sps', (.40, .36, .33), 'emery', 512, .95, 0, 1, 0),
    'tint':          ('normal_spec_tnt.sps', (.86, .86, .86), 'smooth', 512, .2, 0, 1, 0),
    'hair':          ('normal_spec_tnt.sps', (.78, .78, .78), 'hair', 512, .4, 0, 1, 0),
    'glass':         ('normal_spec_alpha.sps', (0.863, 0.815, 0.738), 'smooth', 512, .05, 0, .25, 0),
    'uv_glow':       ('emissivestrong.sps', (.42, .22, 1.0), 'smooth', 512, .4, 0, 1, 6),
    'gold_glow':     ('emissivestrong.sps', (1.0, .56, .22), 'smooth', 512, .4, 0, 1, 4),
    'plaster':       ('normal_spec.sps', (0.855, 0.791, 0.701), 'plaster', 1024, .85, 0, 1, 0),
    'clay':          ('normal_spec.sps', (0.352, 0.254, 0.202), 'plaster', 1024, .85, 0, 1, 0),
    'oak':           ('normal_spec.sps', (0.184, 0.095, 0.06), 'chevron', 1024, .45, 0, 1, 0),
    'walnut':        ('normal_spec.sps', (0.102, 0.036, 0.018), 'wood', 1024, .42, 0, 1, 0),
    'tile':          ('normal_spec.sps', (0.235, 0.117, 0.1), 'tile', 1024, .12, 0, 1, 0),
    'velvet':        ('normal_spec.sps', (0.102, 0.023, 0.032), 'velvet', 512, .95, 0, 1, 0),
    'charcoal':      ('normal_spec.sps', (0.04, 0.019, 0.012), 'grain', 512, .7, 0, 1, 0),
    'terrazzo':      ('normal_spec.sps', (0.745, 0.665, 0.558), 'terrazzo', 2048, .18, 0, 1, 0),
    'mirror':        ('normal_spec.sps', (0.485, 0.44, 0.371), 'smooth', 512, .02, 1, 1, 0),
    'rug':           ('normal_spec.sps', (0.095, 0.019, 0.028), 'leather', 512, .98, 0, 1, 0),
    'leaf':          ('normal_spec.sps', (.035, .13, .045), 'grain', 512, .6, 0, 1, 0),
    'pane':          ('normal_spec_alpha.sps', (0.847, 0.807, 0.738), 'smooth', 512, .02, 0, .10, 0),
    'gold':          ('normal_spec.sps', (0.716, 0.423, 0.15), 'brushed', 512, .22, 1, 1, 0),
    'ring_glow':     ('emissivestrong.sps', (1.0, .97, .92), 'smooth', 512, .4, 0, 1, 4),
    'warm_glow':     ('emissivestrong.sps', (1.0, .80, .56), 'smooth', 512, .4, 0, 1, 3),
    # Detailed props
    'frost':          ('normal_spec_alpha.sps', (0.839, 0.776, 0.672), 'smooth', 64, 0.42, 0, 0.34, 0),
    'acrylic':        ('normal_spec_alpha.sps', (0.791, 0.855, 0.871), 'smooth', 64, 0.06, 0, 0.24, 0),
    'steel':          ('normal_spec.sps', (0.552, 0.527, 0.491), 'brushed', 512, 0.24, 1, 1, 0),
    'chrome':         ('normal_spec.sps', (0.672, 0.651, 0.617), 'smooth', 64, 0.1, 1, 1, 0),
    'alu':            ('normal_spec.sps', (0.485, 0.456, 0.418), 'brushed', 512, 0.34, 1, 1, 0),
    'gunmetal':       ('normal_spec.sps', (0.072, 0.06, 0.053), 'brushed', 512, 0.32, 1, 1, 0),
    'soft_espresso':  ('normal_spec.sps', (0.042, 0.021, 0.013), 'grain', 256, 0.72, 0, 1, 0),
    'soft_cream':     ('normal_spec.sps', (0.831, 0.745, 0.624), 'grain', 256, 0.62, 0, 1, 0),
    'sil_rose':       ('normal_spec.sps', (0.397, 0.133, 0.144), 'grain', 256, 0.68, 0, 1, 0),
    'sil_terracotta': ('normal_spec.sps', (0.434, 0.117, 0.068), 'grain', 256, 0.68, 0, 1, 0),
    'sil_olive':      ('normal_spec.sps', (0.202, 0.188, 0.127), 'grain', 256, 0.68, 0, 1, 0),
    'gloss_dark':     ('normal_spec.sps', (0.009, 0.006, 0.004), 'smooth', 64, 0.08, 0, 1, 0),
    'tip_nat':        ('normal_spec.sps', (0.888, 0.791, 0.672), 'smooth', 64, 0.14, 0, 1, 0),
    'dye_cream':      ('normal_spec.sps', (0.863, 0.738, 0.584), 'smooth', 64, 0.16, 0, 1, 0),
    'bristle':        ('normal_spec.sps', (0.023, 0.012, 0.008), 'brushed', 512, 0.5, 0, 1, 0),
    'diamond':        ('normal_spec.sps', (0.337, 0.296, 0.25), 'emery', 512, 0.4, 1, 1, 0),
    'foam':           ('normal_spec.sps', (0.584, 0.254, 0.238), 'grain', 256, 0.9, 0, 1, 0),
    'kraft':          ('normal_spec.sps', (0.456, 0.254, 0.112), 'kraft', 1024, 0.86, 0, 1, 0),
    'flute':          ('normal_spec.sps', (0.381, 0.202, 0.08), 'flute', 256, 0.9, 0, 1, 0),
    'tape':           ('normal_spec.sps', (0.392, 0.191, 0.068), 'smooth', 64, 0.22, 0, 1, 0),
    'hair_dark':      ('normal_spec.sps', (0.044, 0.019, 0.01), 'hair', 512, 0.35, 0, 1, 0),
    'dye_label':      ('normal_spec.sps', (1, 1, 1), 'img:labels/dye_label.png', 1024, 0.75, 0, 1, 0),
    'glue_label':     ('normal_spec.sps', (1, 1, 1), 'img:labels/glue_label.png', 512, 0.7, 0, 1, 0),
    'crate_icons':    ('normal_spec.sps', (1, 1, 1), 'img:labels/crate_icons.png', 512, 0.6, 0, 1, 0),
    'crate_label':    ('normal_spec.sps', (1, 1, 1), 'img:labels/crate_label.png', 512, 0.6, 0, 1, 0),
    'uv_timer':       ('emissive.sps', (1, 1, 1), 'img:labels/uv_timer.png', 256, 0.2, 0, 1, 1),
    'tray_numbers':   ('normal_spec.sps', (1, 1, 1), 'img:labels/tray_numbers.png', 512, 0.6, 0, 1, 0),
    'file_grit':      ('normal_spec.sps', (1, 1, 1), 'img:labels/file_grit.png', 512, 0.95, 0, 1, 0),
    # The shopfront. emissivenight is what GTA uses for neon: plain by day, lit after dark
    'front_sign':    ('emissivenight.sps', (1, 1, 1), 'img:signs/sign.png', 2048, .6, 0, 1, 0),
    'front_hair':    ('emissivenight.sps', (1, 1, 1), 'img:signs/poster_hair.png', 2048, .6, 0, 1, 0),
    'front_nails':   ('emissivenight.sps', (1, 1, 1), 'img:signs/poster_nails.png', 2048, .6, 0, 1, 0),
    'front_glow':    ('emissivenight.sps', (1.0, .74, .46), 'smooth', 64, .4, 0, 1, 0),
    'screen':        ('emissive.sps', (0.965, 0.855, 0.708), 'screen', 512, .2, 0, 1, 1.2),
}

# Worn nails: polish in one flat colour per variant, and the nail art as a clear layer over it
DESIGNS = ['french', 'glitter', 'hearts', 'starry', 'daisies', 'butterfly', 'cherries', 'smiley', 'polka', 'leopard', 'checkerboard', 'swirl']
MATS['nail'] = ('normal_spec_tnt.sps', (.86, .30, .34), 'smooth', 64, .06, 0, 1, 0)
for _d in DESIGNS: MATS['art_' + _d] = ('normal_spec_alpha.sps', (1, 1, 1), f'img:../nayzeee-salon/web/img/nails/{_d}.png', 256, .08, 0, .999, 0)

for _i in range(1, 5): MATS[f'own{_i}'] = ('spec.sps', (.95, .85, .80), 'smooth', 64, .06, 0, 1, 0)      # swapped in game for a player's own design

def noise(n, cells, seed):
    """Tileable value noise."""
    g = np.random.default_rng(seed).random((cells, cells))
    t = np.arange(n) * cells / n; i = t.astype(int); f = t - i; f = f * f * (3 - 2 * f); j = (i + 1) % cells
    a = g[np.ix_(i, i)] * (1 - f)[None] + g[np.ix_(i, j)] * f[None]
    b = g[np.ix_(j, i)] * (1 - f)[None] + g[np.ix_(j, j)] * f[None]
    return a * (1 - f)[:, None] + b * f[:, None]

def surface(kind, n):
    """height 0..1 and albedo multiplier for each material kind."""
    y, x = np.mgrid[0:n, 0:n] / n
    fine = noise(n, n // 4, 1)
    if kind == 'grain': return fine * .10, .97 + .06 * noise(n, 16, 2)
    if kind == 'brushed': h = np.tile(np.random.default_rng(3).random(n)[:, None], (1, n)) * .12; return h * .2, .92 + .6 * h   # fine streaks, too shallow to look like grooves on a thin handle
    if kind == 'wood':
        warp = noise(n, 4, 4) * .5 + noise(n, 8, 5) * .2
        ring = .5 + .5 * np.sin(2 * pi * (x * 9 + warp * 2)); fibre = np.repeat(noise(n, n // 4, 6)[:: 16], 16, 0)[:n]
        plank = (np.abs((x * 4) % 1 - .5) > .492)
        return np.where(plank, 0, .5 + ring * .12 + fibre * .2), np.where(plank, .45, .72 + .3 * ring + .25 * fibre)
    if kind == 'chevron':   # four columns of angled boards to the metre, each its own tone, fine dark joints
        u = x * 4; col = np.floor(u).astype(int) % 4; f = u % 1; v = y * 8 + np.where(col % 2, 1 - f, f) * 2; b = v % 1
        tone = np.random.default_rng(41).random((4, 8))[col, np.floor(v).astype(int) % 8]; along = np.where(col % 2, 1 - f, f) * 6 + b * 2
        grain = .5 + .5 * np.sin(2 * pi * (b * 5 + noise(n, 8, 42) * 2.2 + tone * 7)); fibre = noise(n, n // 4, 43); joint = (b < .035) | (np.minimum(f, 1 - f) < .012)
        return np.where(joint, 0, .5 + grain * .06 + fibre * .12), np.where(joint, .42, .74 + .30 * tone + .10 * grain + .12 * fibre)
    if kind == 'leather':
        h = .6 * noise(n, 128, 7) + .4 * noise(n, 256, 13); return h * .35, .86 + .22 * h
    if kind == 'marble':
        v = np.abs(np.sin(2 * pi * (x + y) + 7 * noise(n, 4, 8) + 3 * noise(n, 8, 9))); vein = np.clip(1 - v * 4, 0, 1) ** 2 * noise(n, 8, 14); return fine * .02, 1 - .5 * vein
    if kind == 'plaster': h = .5 * noise(n, 24, 30) + .3 * noise(n, 64, 31) + .2 * fine; return h * .22, .93 + .14 * noise(n, 12, 32)
    if kind == 'velvet': h = noise(n, n // 2, 33); return h * .3, .82 + .3 * noise(n, 32, 34)
    if kind == 'tile':   # slim vertical tiles with soft edges and small glaze differences
        u, v = (x * 12) % 1, (y * 4 + (np.floor(x * 12) % 2) * .5) % 1; e = np.minimum(np.minimum(u, 1 - u) * .33, np.minimum(v, 1 - v)); g = e < .012
        tone = np.random.default_rng(35).random((12, 5))[np.floor(x * 12).astype(int) % 12, np.floor(y * 4 + (np.floor(x * 12) % 2) * .5).astype(int) % 5]
        return np.clip(e * 9, 0, 1) * .5, np.where(g, 1.9, .82 + .36 * tone)
    if kind == 'terrazzo':   # chips in several shades, and one grout line per metre
        a, b, c = noise(n, 64, 20), noise(n, 96, 21), noise(n, 48, 22); m = np.ones((n, n))
        m = np.where(a > .74, .62, m); m = np.where(b > .78, 1.25, m); m = np.where(c > .80, .42, m)
        g = (np.minimum(x, 1 - x) < .003) | (np.minimum(y, 1 - y) < .003); return np.where(g, 0, .1), np.where(g, .5, m * (.97 + .06 * fine))
    if kind == 'kraft':   # flutes showing faintly through the liner, long fibres and flecks
        h = .5 + .5 * np.sin(2 * pi * x * 120); fib = np.repeat(noise(n, n // 2, 50)[:, ::8], 8, 1)[:, :n]; fleck = noise(n, n // 3, 51)
        return h * .05 + fine * .05, .90 + .035 * h + .10 * fib + .08 * noise(n, 6, 52) - .16 * (fleck > .86)
    if kind == 'flute':   # the cut edge of corrugated board: a wave between two liners
        w = .5 + .30 * np.sin(2 * pi * x * 16); on = (np.abs(y - w) < .10) | (y < .10) | (y > .90); return np.where(on, .5, 0), np.where(on, 1.15, .30)
    if kind == 'card': h = .5 + .5 * np.sin(2 * pi * x * 96); return h * .15 + fine * .1, .92 + .1 * noise(n, 64, 10) + .04 * h
    if kind == 'emery': r = np.random.default_rng(11).random((n, n)); return r, .7 + .5 * r
    if kind == 'hair': s = np.tile(np.random.default_rng(12).random(n)[None], (n, 1)); return s, .45 + .6 * s
    if kind == 'screen': return np.zeros((n, n)), np.where((np.abs((x * 4) % 1 - .5) < .42) & (np.abs((y * 6) % 1 - .5) < .38), 1.0, .82)
    return np.zeros((n, n)), np.ones((n, n))

def bc_colour(img):
    """BC1 blocks (min/max endpoints). img: n x n x 3 uint8."""
    n = img.shape[0]; b = img.reshape(n // 4, 4, n // 4, 4, 3).swapaxes(1, 2).reshape(-1, 16, 3).astype(np.int32)
    hi, lo = b.max(1), b.min(1)
    p = lambda c: ((c[:, 0] >> 3) << 11) | ((c[:, 1] >> 2) << 5) | (c[:, 2] >> 3)
    c0, c1 = p(hi), p(lo)
    ax = (hi - lo).astype(float); d = (ax * ax).sum(1); d[d == 0] = 1
    t = ((b - lo[:, None]) * ax[:, None]).sum(2) / d[:, None]
    idx = np.select([t > 5 / 6, t > .5, t > 1 / 6], [0, 2, 3], 1); idx[c0 == c1] = 0
    bits = (idx.astype(np.uint64) << (np.arange(16, dtype=np.uint64) * 2)).sum(1).astype(np.uint32)
    out = np.zeros(len(b), dtype=[('a', '<u2'), ('b', '<u2'), ('i', '<u4')]); out['a'], out['b'], out['i'] = c0, c1, bits
    return out.tobytes()

def bc_alpha(a):
    n = a.shape[0]; b = a.reshape(n // 4, 4, n // 4, 4).swapaxes(1, 2).reshape(-1, 16).astype(np.int32)
    hi, lo = b.max(1), b.min(1); d = np.maximum(hi - lo, 1); t = np.rint((b - lo[:, None]) * 7 / d[:, None]).astype(int)
    idx = np.array([1, 7, 6, 5, 4, 3, 2, 0])[t]; idx[hi == lo] = 0
    bits = (idx.astype(np.uint64) << (np.arange(16, dtype=np.uint64) * 3)).sum(1)
    raw = np.zeros((len(b), 8), np.uint8); raw[:, 0], raw[:, 1] = hi, lo
    for k in range(6): raw[:, 2 + k] = (bits >> np.uint64(8 * k)) & np.uint64(255)
    return raw

def dds(path, img, alpha=None):
    """DXT1, or DXT5 when an alpha channel is given, with a full mip chain."""
    n, data, mips = img.shape[0], b'', 0
    im, al = img.astype(float), None if alpha is None else alpha.astype(float)
    while im.shape[0] >= 4:
        c = bc_colour(np.clip(im, 0, 255).astype(np.uint8))
        if al is None: data += c
        else: data += np.concatenate([bc_alpha(np.clip(al, 0, 255)), np.frombuffer(c, np.uint8).reshape(-1, 8)], 1).tobytes()
        mips += 1; m = im.shape[0] // 2
        im = im.reshape(m, 2, m, 2, 3).mean((1, 3)); al = None if al is None else al.reshape(m, 2, m, 2).mean((1, 3))
    head = b'DDS ' + struct.pack('<7I', 124, 0xA1007, n, n, n * n // (2 if alpha is None else 1), 0, mips) + b'\0' * 44
    head += struct.pack('<2I4s5I', 32, 4, b'DXT1' if alpha is None else b'DXT5', 0, 0, 0, 0, 0) + struct.pack('<5I', 0x401008, 0, 0, 0, 0)
    path.write_bytes(head + data)

def srgb(v): return np.where(v <= .0031308, v * 12.92, 1.055 * np.power(np.maximum(v, 1e-6), 1 / 2.4) - .055)

def material(name):
    shader, col, kind, size, rough, metal, alpha, glow = MATS[name]
    clear = None
    if kind.startswith('img:'):
        im = bpy.data.images.load(str(HERE / kind[4:])); im.scale(size, size); h = np.zeros((64, 64))   # any shape of picture, stretched back over its face
        px = np.array(im.pixels[:]).reshape(im.size[1], im.size[0], -1)[::-1]; alb = px[..., :3] * 255; clear = px[..., 3] * 255 if name.startswith('art_') else None
    else:
        h, k = surface(kind, size)
        alb = np.clip(srgb(np.array(col)[None, None] * k[..., None]), 0, 1) * 255
    dx, dy = np.roll(h, 1, 1) - np.roll(h, -1, 1), np.roll(h, 1, 0) - np.roll(h, -1, 0)
    nrm = np.stack([dx * 1.6, dy * 1.6, np.ones_like(h)], 2); nrm /= np.linalg.norm(nrm, axis=2, keepdims=True)
    gloss = np.clip((1 - rough) * (.85 + .3 * h), 0, 1) * 255; spec = np.clip(.25 + .6 * metal + .25 * (1 - rough), 0, 1) * 255 * np.ones_like(h)
    dds(TEX / f'nz_{name}.dds', alb, clear if name.startswith('art_') else np.full_like(h, alpha * 255) if alpha < 1 else None)
    def less(t, to):      # the colour map carries the sharpness, so surface maps are kept small to save video memory
        while t.shape[0] > to: t = t.reshape(t.shape[0] // 2, 2, t.shape[0] // 2, 2, 3).mean((1, 3))
        return t
    dds(TEX / f'nz_{name}_n.dds', less((nrm * .5 + .5) * 255, 1024 if size == 2048 else 512))
    dds(TEX / f'nz_{name}_s.dds', less(np.stack([spec, gloss, np.zeros_like(h)], 2), 256))
    m = bpy.data.materials.new(f'nz_{name}'); m.use_nodes = True; m['shader'] = shader
    nt = m.node_tree; b = next(n for n in nt.nodes if n.type == 'BSDF_PRINCIPLED')
    img = nt.nodes.new('ShaderNodeTexImage'); img.image = bpy.data.images.load(str(TEX / f'nz_{name}.dds')); img.image.filepath = f'//textures/nz_{name}.dds'
    nt.links.new(img.outputs['Color'], b.inputs['Base Color'])
    if clear is not None: nt.links.new(img.outputs['Alpha'], b.inputs['Alpha'])
    nm = nt.nodes.new('ShaderNodeTexImage'); nm.image = bpy.data.images.load(str(TEX / f'nz_{name}_n.dds')); nm.image.colorspace_settings.name = 'Non-Color'; nm.image.filepath = f'//textures/nz_{name}_n.dds'
    nn = nt.nodes.new('ShaderNodeNormalMap'); nt.links.new(nm.outputs['Color'], nn.inputs['Color']); nt.links.new(nn.outputs['Normal'], b.inputs['Normal'])
    b.inputs['Roughness'].default_value, b.inputs['Metallic'].default_value, b.inputs['Alpha'].default_value = rough, metal, alpha
    if glow: b.inputs['Emission Color'].default_value = (*col, 1); b.inputs['Emission Strength'].default_value = glow
    if glow and kind.startswith('img:'): nt.links.new(img.outputs['Color'], b.inputs['Emission Color'])
    return m
MAT = {n: material(n) for n in MATS}

# --- modelling helpers. Each adds to the current part list as (bmesh, material) ---
parts = []
def add(bm, mat, loc=(0, 0, 0), rot=(0, 0, 0)):
    M = Matrix.Translation(loc) @ Matrix.Rotation(math.radians(rot[2]), 4, 'Z') @ Matrix.Rotation(math.radians(rot[1]), 4, 'Y') @ Matrix.Rotation(math.radians(rot[0]), 4, 'X')
    bm.transform(M); parts.append((bm, mat))
def box(mat, size, loc=(0, 0, 0), rot=(0, 0, 0), bevel=.004, seg=2):
    bm = bmesh.new(); bmesh.ops.create_cube(bm, size=1); bm.transform(Matrix.Diagonal((*size, 1)))
    if bevel: bmesh.ops.bevel(bm, geom=bm.edges[:], offset=min(bevel, min(size) * .45), segments=seg, affect='EDGES', profile=.5)
    add(bm, mat, loc, rot)
def lathe(mat, prof, loc=(0, 0, 0), rot=(0, 0, 0), n=20):
    """Surface of revolution round Z from (radius, z) points. Quads, with fan caps where the radius reaches 0."""
    bm = bmesh.new(); rings = []
    for r, z in prof: rings.append([bm.verts.new((0, 0, z))] if r < 1e-5 else [bm.verts.new((r * math.cos(2 * pi * i / n), r * math.sin(2 * pi * i / n), z)) for i in range(n)])
    for a, b in zip(rings, rings[1:]):
        for i in range(n):
            j = (i + 1) % n
            if len(a) == 1 and len(b) == 1: break
            if len(a) == 1: bm.faces.new((a[0], b[j], b[i]))
            elif len(b) == 1: bm.faces.new((a[i], a[j], b[0]))
            else: bm.faces.new((a[i], a[j], b[j], b[i]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces); add(bm, mat, loc, rot)
def cyl(mat, r, h, loc=(0, 0, 0), rot=(0, 0, 0), n=20, bev=.002):
    b = min(bev, r * .4, h * .4); lathe(mat, [(0, 0), (r - b, 0), (r, b), (r, h - b), (r - b, h), (0, h)], loc, rot, n)
def tube(mat, pts, r, n=10, flat=1.0):
    """Tube through points; r may be a list of radii."""
    bm = bmesh.new(); P = [Vector(p) for p in pts]; rings = []; s = None
    for i, p in enumerate(P):
        t = (P[min(i + 1, len(P) - 1)] - P[max(i - 1, 0)]).normalized()
        if s is None: s = t.cross(Vector((0, 0, 1)) if abs(t.z) < .99 else Vector((1, 0, 0)))
        else: s = s - t * s.dot(t)   # carried along the tube, so it never twists or pinches
        s.normalize(); u = s.cross(t); q = r[i] if isinstance(r, (list, tuple)) else r
        rings.append([bm.verts.new(p + s * math.cos(2 * pi * k / n) * q + u * math.sin(2 * pi * k / n) * q * flat) for k in range(n)])
    for a, b in zip(rings, rings[1:]):
        for k in range(n): bm.faces.new((a[k], a[(k + 1) % n], b[(k + 1) % n], b[k]))
    bm.faces.new(rings[0]); bm.faces.new(rings[-1]); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); add(bm, mat)
def cushion(mat, size, loc, rot=(0, 0, 0)): box(mat, size, loc, rot, bevel=min(size) * .42, seg=4)
def arc(c, r, a0, a1, n, plane='xy'):
    o = []
    for i in range(n):
        a = math.radians(a0 + (a1 - a0) * i / (n - 1)); u, v = r * math.cos(a), r * math.sin(a)
        o.append((c[0] + u, c[1] + v, c[2]) if plane == 'xy' else (c[0] + u, c[1], c[2] + v) if plane == 'xz' else (c[0], c[1] + u, c[2] + v))
    return o
def sheet(mat, outline, t, loc=(0, 0, 0), rot=(0, 0, 0)):
    """Flat outline in XY extruded by t."""
    bm = bmesh.new(); f = bm.faces.new([bm.verts.new((x, y, 0)) for x, y in outline]); e = bmesh.ops.extrude_face_region(bm, geom=[f])
    bmesh.ops.translate(bm, verts=[v for v in e['geom'] if isinstance(v, bmesh.types.BMVert)], vec=(0, 0, t)); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); add(bm, mat, loc, rot)

# --- assembly ------------------------------------------------------------------------
def build(name, spec, slot, prefix='nz_salon_', reach=None, mlo=False):
    global parts; parts = []; spec['fn']()
    out = bmesh.new(); uv = out.loops.layers.uv.new('UVMap 0'); mats = []
    src = bpy.data.meshes.new('t')
    for bm, m in parts:
        if m not in mats: mats.append(m)
        for f in bm.faces: f.smooth = True
        n = len(out.faces); bm.to_mesh(src); bm.free(); out.from_mesh(src); out.faces.ensure_lookup_table()
        for f in out.faces[n:]: f.material_index = mats.index(m)   # set after merging: a mesh without slots clamps it to 0
    big = mlo or max(max(v.co) for v in out.verts) - min(min(v.co) for v in out.verts) > .5
    for f in out.faces:   # box projection: one tile per metre on furniture, per 20 cm on small props
        a = max(range(3), key=lambda i: abs(f.normal[i])); i, j = ((1, 2), (0, 2), (0, 1))[a]
        for l in f.loops: l[uv].uv = Vector((l.vert.co[i], l.vert.co[j])) * (1.0 if big else 5.0)
    for m in FIT & set(mats):   # pictures: stretch once over all their faces
        fs = [f for f in out.faces if mats[f.material_index] == m]; a = max(range(3), key=lambda i: abs(fs[0].normal[i])); i, j = ((1, 2), (0, 2), (0, 1))[a]
        flip = -1 if (a == 1 and fs[0].normal[a] > 0) or (a == 0 and fs[0].normal[a] < 0) else 1   # so that it reads left to right from the front
        pts = [l.vert.co for f in fs for l in f.loops]; lo = [min(p[k] for p in pts) for k in (i, j)]; hi = [max(p[k] for p in pts) for k in (i, j)]
        for f in fs:
            for l in f.loops: u = (l.vert.co[i] - lo[0]) / (hi[0] - lo[0]); l[uv].uv = (u if flip > 0 else 1 - u, (l.vert.co[j] - lo[1]) / (hi[1] - lo[1]))
    for m in [m for m in mats if m.startswith('art_')]:      # nail art: once over the nail, tip at the top of the picture
        fs = [f for f in out.faces if mats[f.material_index] == m]; p = [l.vert.co for f in fs for l in f.loops]; x0, x1, w = min(q.x for q in p), max(q.x for q in p), max(abs(q.z) for q in p)
        for f in fs:
            for l in f.loops: l[uv].uv = (.5 + l.vert.co.z / (2 * w), (l.vert.co.x - x0) / (x1 - x0))
    for m in [m for m in mats if re.fullmatch(r'own\d', m)]:      # one cell of the printed sheet: five fingers across, left hand above right
        i = int(name[5]); p = [v.co for v in out.verts]; x0, x1, w = min(q.x for q in p), max(q.x for q in p), max(abs(q.z) for q in p); inset = lambda t: .015 + .97 * t
        for f in out.faces:
            for l in f.loops: l[uv].uv = ((i % 5 + inset(.5 + l.vert.co.z / (2 * w))) / 5, (1 - i // 5 + inset((l.vert.co.x - x0) / (x1 - x0))) / 2)
    for m in WRAP & set(mats):   # labels: angle round the bottle, unwrapped face by face so the join at the back never folds
        fs = [f for f in out.faces if mats[f.material_index] == m]; mid = lambda f: math.atan2(f.calc_center_median().x, f.calc_center_median().y); w = SPAN[m]
        zs = [l.vert.co.z for f in fs for l in f.loops]; z0, z1 = min(zs), max(zs)
        for f in fs:
            c = mid(f)
            for l in f.loops: d = (math.atan2(l.vert.co.x, l.vert.co.y) - c + pi) % (2 * pi) - pi; l[uv].uv = (1 - (c + d - w[0]) / (w[1] - w[0]), (l.vert.co.z - z0) / (z1 - z0))
    # Vertex AO by casting rays over the hemisphere; red and green hold it, blue is the tint mask.
    tree, R = BVHTree.FromBMesh(out), random.Random(1); reach = reach or (.35 if big else .03)
    dirs = [Vector((R.gauss(0, 1), R.gauss(0, 1), R.gauss(0, 1))).normalized() for _ in range(28)]; ao = {}
    out.normal_update()
    for v in out.verts:
        hit = n = 0
        for d in dirs:
            if d.dot(v.normal) < .15: continue
            n += 1; hit += tree.ray_cast(v.co + v.normal * reach * .01, d, reach)[0] is not None
        ao[v.index] = 1 - .75 * hit / max(n, 1)
    cl = out.loops.layers.color.new('Color 1')
    for f in out.faces:
        t = 1.0 if mats[f.material_index] in ('tint', 'hair', 'nail') else 0.0
        for l in f.loops: a = ao[l.vert.index]; l[cl] = (a, a, t, 1)
    me = bpy.data.meshes.new(f'{prefix}{name}_high'); 
    for m in mats: me.materials.append(MAT[m])   # slots first, or the indices are lost again
    out.to_mesh(me); out.free()
    used = {p.material_index for p in me.polygons}
    assert used == set(range(len(mats))), f'{name}: materials {set(range(len(mats))) - used} are not on any face'
    me.set_sharp_from_angle(angle=math.radians(38))
    root = bpy.data.objects.new(f'{prefix}{name}', None); root.empty_display_size = .05; bpy.context.scene.collection.objects.link(root); root.location = slot
    for k in ('lod', 'flags'): root[k] = spec[k]
    root['dict'] = spec.get('dict', 'nz_salon_props')
    hi = bpy.data.objects.new(me.name, me); bpy.context.scene.collection.objects.link(hi); hi.parent = root
    tris = {'high': sum(len(p.vertices) - 2 for p in me.polygons)}
    for lod, ratio in () if mlo else (('med', .45), ('low', .16)) if not spec.get('single') else ():
        o = hi.copy(); o.data = me.copy(); o.name = o.data.name = f'{prefix}{name}_{lod}'; bpy.context.scene.collection.objects.link(o)
        d = o.modifiers.new('d', 'DECIMATE'); d.ratio = ratio; dg = bpy.context.evaluated_depsgraph_get(); low = bpy.data.meshes.new_from_object(o.evaluated_get(dg)); o.modifiers.clear(); low.name = o.name; o.data = low; o.parent = root; o.hide_render = True; o.hide_set(True)
        tris[lod] = sum(len(p.vertices) - 2 for p in low.polygons)
    co = np.array([v.co for v in me.vertices]); lo, up = co.min(0), co.max(0)
    boxes = []
    if spec['col'] == 'door': boxes = [(np.array([.03, -.03, -1.25]), np.array([1.12, .03, 1.25]))]
    elif spec['col'] == 'box': boxes = [(lo, up)]
    elif spec['col'] == 'multi':   # one box per third of the height, tight to what is there
        for z0, z1 in zip(np.linspace(lo[2], up[2], 4)[:-1], np.linspace(lo[2], up[2], 4)[1:]):
            s = co[(co[:, 2] >= z0 - .02) & (co[:, 2] <= z1 + .02)]
            if len(s): a, b = s.min(0), s.max(0); a[2], b[2] = z0, z1; boxes.append((a, b))
    for i, (a, b) in enumerate(boxes):
        c = bpy.data.meshes.new(f'{prefix}{name}_col{i}'); bm = bmesh.new(); bmesh.ops.create_cube(bm, size=1); bm.transform(Matrix.Translation(Vector((a + b) / 2)) @ Matrix.Diagonal((*np.maximum(b - a, .004), 1))); bm.to_mesh(c); bm.free()
        o = bpy.data.objects.new(c.name, c); bpy.context.scene.collection.objects.link(o); o.parent = root; o.display_type = 'WIRE'; o.hide_render = True; o.hide_set(True)
    ctr = (lo + up) / 2
    return dict(name=f'{prefix}{name}', lo=lo, hi=up, ctr=ctr, r=float(np.linalg.norm(co - ctr, axis=1).max()), lod=spec['lod'], tris=tris, mats=[MATS[m][0] for m in mats], col=len(boxes), furn=spec['flags'] == 'furniture', slot=slot)

