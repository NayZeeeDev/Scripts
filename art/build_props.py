"""Builds every nz_salon_* prop: high/med/low meshes, collision, vertex AO,
tileable PBR textures (DDS with mipmaps) and the .ytyp.xml with real bounds.

    blender -b -P build_props.py            (Blender 4.2 or newer)
    blender -b -P render_previews.py -- furniture   (or tools, fixtures)

Units are metres, Z up, front faces +Y, transforms applied. Hand-held props have
their origin at the grip, furniture on the floor, bottles at the base.
See EXPORT.md for turning the result into .ydr/.ytd/.ytyp.
"""
import bpy, bmesh, json, math, pathlib, random, struct
import numpy as np
from mathutils import Vector, Matrix
from mathutils.bvhtree import BVHTree

HERE = pathlib.Path(__file__).resolve().parent
TEX = HERE / 'textures'; TEX.mkdir(exist_ok=True)
pi = math.pi
bpy.ops.wm.read_factory_settings(use_empty=True)

# --- materials: name -> (shader, colour, kind, size, roughness, metallic, alpha, emission) ---
MATS = {
    'plastic_dark':  ('normal_spec.sps', (.035, .05, .055), 'grain', 512, .45, 0, 1, 0),
    'plastic_white': ('normal_spec.sps', (.80, .82, .81), 'grain', 512, .35, 0, 1, 0),
    'accent':        ('normal_spec.sps', (.0024, .43, .36), 'grain', 512, .35, 0, 1, 0),
    'metal':         ('normal_spec.sps', (.60, .62, .64), 'brushed', 512, .25, 1, 1, 0),
    'wood':          ('normal_spec.sps', (.36, .19, .085), 'wood', 1024, .5, 0, 1, 0),
    'leather':       ('normal_spec.sps', (.045, .058, .062), 'leather', 1024, .55, 0, 1, 0),
    'stone':         ('normal_spec.sps', (.72, .71, .68), 'marble', 1024, .2, 0, 1, 0),
    'ceramic':       ('normal_spec.sps', (.05, .06, .065), 'smooth', 512, .1, 0, 1, 0),
    'rubber':        ('normal_spec.sps', (.02, .02, .022), 'grain', 512, .8, 0, 1, 0),
    'cardboard':     ('normal_spec.sps', (.42, .27, .14), 'card', 1024, .9, 0, 1, 0),
    'emery':         ('normal_spec.sps', (.40, .36, .33), 'emery', 512, .95, 0, 1, 0),
    'tint':          ('normal_spec_tnt.sps', (.86, .86, .86), 'smooth', 512, .2, 0, 1, 0),
    'hair':          ('normal_spec_tnt.sps', (.78, .78, .78), 'hair', 512, .4, 0, 1, 0),
    'glass':         ('normal_spec_alpha.sps', (.80, .90, .90), 'smooth', 512, .05, 0, .25, 0),
    'uv_glow':       ('emissivestrong.sps', (.42, .22, 1.0), 'smooth', 512, .4, 0, 1, 6),
    'teal_glow':     ('emissivestrong.sps', (.03, .69, .63), 'smooth', 512, .4, 0, 1, 5),
    'screen':        ('emissive.sps', (.75, .93, .91), 'screen', 1024, .2, 0, 1, 1.2),
}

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
    if kind == 'brushed': h = np.tile(np.random.default_rng(3).random(n)[:, None], (1, n)) * .12; return h, .92 + .6 * h
    if kind == 'wood':
        warp = noise(n, 4, 4) * .5 + noise(n, 8, 5) * .2
        ring = .5 + .5 * np.sin(2 * pi * (x * 9 + warp * 2)); fibre = np.repeat(noise(n, n // 4, 6)[:: 16], 16, 0)[:n]
        plank = (np.abs((x * 4) % 1 - .5) > .492)
        return np.where(plank, 0, .5 + ring * .12 + fibre * .2), np.where(plank, .45, .72 + .3 * ring + .25 * fibre)
    if kind == 'leather':
        h = .6 * noise(n, 128, 7) + .4 * noise(n, 256, 13); return h * .35, .86 + .22 * h
    if kind == 'marble':
        v = np.abs(np.sin(2 * pi * (x + y) + 7 * noise(n, 4, 8) + 3 * noise(n, 8, 9))); vein = np.clip(1 - v * 4, 0, 1) ** 2 * noise(n, 8, 14); return fine * .02, 1 - .5 * vein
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
    h, k = surface(kind, size)
    alb = np.clip(srgb(np.array(col)[None, None] * k[..., None]), 0, 1) * 255
    dx, dy = np.roll(h, 1, 1) - np.roll(h, -1, 1), np.roll(h, 1, 0) - np.roll(h, -1, 0)
    nrm = np.stack([dx * 1.6, dy * 1.6, np.ones_like(h)], 2); nrm /= np.linalg.norm(nrm, axis=2, keepdims=True)
    gloss = np.clip((1 - rough) * (.85 + .3 * h), 0, 1) * 255; spec = np.clip(.25 + .6 * metal + .25 * (1 - rough), 0, 1) * 255 * np.ones_like(h)
    dds(TEX / f'nz_{name}.dds', alb, np.full_like(h, alpha * 255) if alpha < 1 else None)
    dds(TEX / f'nz_{name}_n.dds', (nrm * .5 + .5) * 255)
    dds(TEX / f'nz_{name}_s.dds', np.stack([spec, gloss, np.zeros_like(h)], 2))
    m = bpy.data.materials.new(f'nz_{name}'); m.use_nodes = True; m['shader'] = shader
    nt = m.node_tree; b = next(n for n in nt.nodes if n.type == 'BSDF_PRINCIPLED')
    img = nt.nodes.new('ShaderNodeTexImage'); img.image = bpy.data.images.load(str(TEX / f'nz_{name}.dds')); img.image.filepath = f'//textures/nz_{name}.dds'
    nt.links.new(img.outputs['Color'], b.inputs['Base Color'])
    nm = nt.nodes.new('ShaderNodeTexImage'); nm.image = bpy.data.images.load(str(TEX / f'nz_{name}_n.dds')); nm.image.colorspace_settings.name = 'Non-Color'; nm.image.filepath = f'//textures/nz_{name}_n.dds'
    nn = nt.nodes.new('ShaderNodeNormalMap'); nt.links.new(nm.outputs['Color'], nn.inputs['Color']); nt.links.new(nn.outputs['Normal'], b.inputs['Normal'])
    b.inputs['Roughness'].default_value, b.inputs['Metallic'].default_value, b.inputs['Alpha'].default_value = rough, metal, alpha
    if glow: b.inputs['Emission Color'].default_value = (*col, 1); b.inputs['Emission Strength'].default_value = glow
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
    bm = bmesh.new(); P = [Vector(p) for p in pts]; rings = []; up = Vector((0, 0, 1))
    for i, p in enumerate(P):
        t = (P[min(i + 1, len(P) - 1)] - P[max(i - 1, 0)]).normalized()
        s = t.cross(up); s = t.cross(Vector((1, 0, 0))) if s.length < .05 else s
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

# --- props -------------------------------------------------------------------------
PROPS = {}
def prop(name, lod=30, col='box', flags='object'):
    return lambda fn: PROPS.setdefault(name, dict(fn=fn, lod=lod, col=col, flags=flags)) and fn

@prop('sign', 40)
def _():
    box('plastic_dark', (.42, .014, .24), bevel=.005); box('accent', (.40, .018, .004), (0, 0, .108)); box('accent', (.40, .018, .004), (0, 0, -.108))
    for s in (-1, 1): tube('metal', [(s * .17, 0, .115), (s * .085, 0, .165), (0, 0, .215)], .0022, 6)
    cyl('metal', .012, .012, (0, -.006, .215), (-90, 0, 0), 12)
    box('plastic_white', (.30, .0165, .075), (0, 0, -.015), bevel=.003)
@prop('chair', 45, 'multi', 'furniture')
def _():
    lathe('metal', [(0, 0), (.27, 0), (.28, .008), (.26, .018), (.06, .035), (.035, .05), (.032, .36), (.05, .37), (0, .37)], n=32)
    box('plastic_dark', (.36, .36, .03), (0, 0, .385), bevel=.01); cushion('leather', (.50, .50, .11), (0, .01, .455))
    cushion('leather', (.48, .10, .44), (0, -.25, .72), (-9, 0, 0)); cushion('leather', (.27, .07, .15), (0, -.295, 1.02), (-9, 0, 0))
    for s in (-1, 1): tube('wood', [(s * .27, -.24, .60), (s * .285, -.10, .665), (s * .285, .12, .67), (s * .28, .22, .64), (s * .27, .24, .50), (s * .25, .18, .42)], .021, 12, .7)
    tube('metal', [(-.13, .24, .37), (-.13, .36, .16), (.13, .36, .16), (.13, .24, .37)], .012, 8); box('metal', (.32, .10, .016), (0, .37, .155), (12, 0, 0))
@prop('basin', 45, 'multi', 'furniture')
def _():
    cushion('leather', (.54, 1.05, .13), (0, .35, .47)); cushion('leather', (.54, .13, .5), (0, -.10, .70), (24, 0, 0)); box('plastic_dark', (.42, .9, .38), (0, .3, .2), bevel=.02)
    box('plastic_dark', (.34, .34, .74), (0, -.52, .37), bevel=.02)
    lathe('ceramic', [(0, .74), (.16, .745), (.30, .80), (.345, .90), (.35, .95), (.335, .965), (.315, .95), (.30, .89), (.24, .82), (.08, .785), (.03, .775), (0, .775)], (0, -.50, 0), n=36)
    cyl('metal', .028, .008, (0, -.50, .777)); tube('metal', [(-.14, -.80, .95), (-.14, -.80, 1.07), (-.12, -.74, 1.10), (-.10, -.66, 1.085)], .013, 12); cyl('metal', .02, .05, (.10, -.80, .95)); box('metal', (.012, .07, .012), (.10, -.775, 1.005), bevel=.004)
@prop('nail_desk', 45, 'multi', 'furniture')
def _():
    box('stone', (1.15, .52, .03), (0, 0, .735), bevel=.008); box('wood', (1.09, .46, .09), (0, 0, .675), bevel=.006); box('accent', (1.10, .47, .006), (0, 0, .626), bevel=.001)
    for x in (-.49, .49):
        for y in (-.18, .18): tube('metal', [(x, y, .63), (x * 1.04, y * 1.1, 0)], [.018, .012], 12)
    cushion('leather', (.34, .11, .045), (0, .17, .772)); cyl('plastic_white', .05, .02, (-.46, -.12, .75)); tube('metal', [(-.46, -.12, .765), (-.46, -.12, 1.05), (-.40, -.08, 1.17), (-.26, -.02, 1.19)], .008, 10); box('plastic_white', (.22, .05, .018), (-.18, .01, 1.19), (0, 0, 14)); box('teal_glow', (.20, .035, .004), (-.18, .01, 1.180), (0, 0, 14), 0)
@prop('stool', 40, 'multi', 'furniture')
def _():
    lathe('leather', [(0, .40), (.17, .40), (.19, .42), (.195, .46), (.18, .495), (.10, .51), (0, .512)], n=28); lathe('metal', [(0, .06), (.03, .06), (.028, .40), (0, .40)], n=16); cushion('leather', (.34, .05, .18), (0, -.20, .74)); tube('metal', [(0, -.08, .40), (0, -.24, .43), (0, -.235, .70)], .012, 10)
    for i in range(5):
        a = 2 * pi * i / 5; tube('metal', [(0, 0, .08), (.24 * math.cos(a), .24 * math.sin(a), .055)], [.018, .011], 8); lathe('rubber', [(0, 0), (.018, .003), (.026, .025), (.018, .047), (0, .05)], (.24 * math.cos(a), .24 * math.sin(a), 0), n=12)
@prop('reception', 60, 'multi', 'furniture')
def _():
    box('wood', (1.80, .55, 1.0), (0, 0, .5), bevel=.01); box('stone', (1.92, .66, .04), (0, .02, 1.02), bevel=.01); box('accent', (1.81, .56, .012), (0, 0, .93), bevel=.002); box('plastic_dark', (1.74, .50, .07), (0, 0, .035), bevel=.004)
    for i in range(17): box('wood', (.035, .02, .82), (-.84 + i * .105, .282, .5), bevel=.006)
@prop('shelf', 40)
def _():
    box('plastic_dark', (1.10, .02, .78), (0, .012, .10), bevel=.006); box('accent', (1.06, .024, .005), (0, .013, .465), bevel=.001)
    for z in (-.05, .27): box('stone', (1.06, .16, .022), (0, .09, z - .011), bevel=.004); box('metal', (1.06, .008, .02), (0, .165, z + .008), bevel=.002); box('teal_glow', (1.00, .010, .005), (0, .03, z - .026), bevel=0)
@prop('rack', 50, 'multi', 'furniture')
def _():
    for x in (-.58, .58):
        for y in (-.20, .20): box('metal', (.035, .035, 1.85), (x, y, .925), bevel=.004)
    for k, z in enumerate((.18, .70, 1.22, 1.74)):
        box('wood', (1.14, .42, .03), (0, 0, z), bevel=.004)
        for i in range(3 if k < 3 else 0): box('cardboard', (.30, .30, .22 + .05 * ((i + k) % 3)), (-.36 + i * .36, 0, z + .015 + (.22 + .05 * ((i + k) % 3)) / 2), (0, 0, 4 * ((i * 7 + k) % 3 - 1)), .004)
@prop('bin', 40, 'multi', 'furniture')
def _():
    lathe('plastic_dark', [(0, 0), (.15, 0), (.16, .01), (.19, .58), (.20, .60), (.19, .605), (.178, .58), (.15, .03), (0, .03)], n=28); lathe('metal', [(.192, .56), (.198, .565), (.200, .60), (.194, .605)], n=28); box('metal', (.09, .06, .012), (0, .18, .02), bevel=.004)
@prop('vac_dock', 35)
def _():
    box('plastic_dark', (.14, .03, .46), (0, .015, .85), bevel=.012); box('plastic_dark', (.10, .07, .05), (0, .06, .72), bevel=.012); box('teal_glow', (.05, .004, .005), (0, .032, 1.04), bevel=0); box('metal', (.05, .05, .012), (0, .06, .75), bevel=.003); tube('rubber', [(0, .02, .62), (.02, .02, .35), (-.01, .02, .10), (0, .015, .02)], .005, 8)
@prop('kiosk', 60, 'multi', 'furniture')
def _():
    box('plastic_white', (.66, .52, .90), (0, 0, .45), bevel=.03, seg=3); box('plastic_dark', (.60, .47, .06), (0, 0, .03), bevel=.01); box('accent', (.665, .525, .012), (0, 0, .86), bevel=.002)
    box('plastic_dark', (.52, .03, .20), (0, .262, .985), bevel=.006)
    for s in (-1, 1): box('plastic_white', (.05, .50, .24), (s * .305, 0, 1.0), bevel=.015)
    box('plastic_white', (.66, .52, .03), (0, 0, 1.125), bevel=.012); box('plastic_white', (.66, .10, .24), (0, -.21, 1.0), bevel=.012); box('leather', (.54, .36, .02), (0, .04, .912), bevel=.006); box('teal_glow', (.50, .012, .008), (0, .20, 1.103), bevel=0)
    for s in (-1, 1): cushion('leather', (.15, .11, .03), (s * .13, .10, .93))
    box('plastic_white', (.62, .05, .46), (0, -.13, 1.40), (12, 0, 0), .02, 3); box('screen', (.56, .004, .38), (0, -.105, 1.405), (12, 0, 0), 0)
@prop('lounge', 45, 'multi', 'furniture')
def _():
    cushion('leather', (.74, .66, .20), (0, .02, .36)); cushion('leather', (.72, .18, .46), (0, -.29, .62), (-8, 0, 0))
    for s in (-1, 1): cushion('leather', (.13, .68, .32), (s * .40, .0, .44))
    for x in (-.36, .36):
        for y in (-.28, .28): tube('wood', [(x, y, .27), (x * 1.05, y * 1.05, 0)], [.02, .013], 10)

@prop('efile', 15)
def _():
    lathe('plastic_white', [(0, -.07), (.009, -.068), (.011, -.05), (.0105, .02), (.008, .045), (0, .047)], n=18); lathe('metal', [(.008, .044), (.0072, .062), (.004, .072), (0, .073)], n=16); lathe('emery', [(0, .07), (.003, .071), (.0034, .088), (.0015, .094), (0, .095)], n=12); lathe('accent', [(.0112, -.012), (.0118, -.010), (.0118, .002), (.0112, .004)], n=18)
    tube('rubber', [(0, 0, -.068), (.004, .01, -.11), (.0, .05, -.16), (.02, .12, -.18)], .0028, 8)
@prop('glue', 15)
def _():
    lathe('tint', [(0, -.03), (.012, -.03), (.0135, -.027), (.0135, .012), (.007, .020), (0, .021)], n=18); lathe('accent', [(.0065, .018), (.0065, .03), (.002, .045), (0, .046)], n=14); box('plastic_white', (.02, .0275, .022), (0, 0, -.008), bevel=.006)
@prop('tip_tray', 15)
def _():
    box('plastic_white', (.15, .09, .006), (0, 0, .003), bevel=.003)
    for x in (-.075, 0, .075): box('plastic_white', (.003, .09, .016), (x, 0, .010), bevel=.001)
    for y in (-.045, 0, .045): box('plastic_white', (.15, .003, .016), (0, y, .010), bevel=.001)
    rnd = random.Random(4)
    for i in range(16): box('tint', (.009, .024, .0016), ((-.06 + (i % 2) * .075) + rnd.uniform(0, .045), rnd.uniform(-.026, .026), .008 + i * .0004), (rnd.uniform(-8, 8), rnd.uniform(-8, 8), rnd.uniform(-50, 50)), .0006, 1)
@prop('uv_lamp', 25)
def _():
    box('plastic_white', (.40, .24, .012), (0, 0, .006), bevel=.004); box('plastic_white', (.40, .24, .022), (0, 0, .118), bevel=.01, seg=3)
    for s in (-1, 1): box('plastic_white', (.022, .24, .11), (s * .189, 0, .062), bevel=.008)
    # Open front and back: the client's wrists pass through as it slides over
    for x in (-.11, 0, .11): box('uv_glow', (.07, .17, .003), (x, 0, .1055), bevel=0)
    for s in (-1, 1): box('uv_glow', (.003, .17, .03), (s * .1765, 0, .06), bevel=0)
    box('plastic_dark', (.09, .05, .004), (0, -.03, .130), bevel=.002); box('teal_glow', (.05, .02, .001), (0, -.03, .1325), bevel=0)
@prop('nail_clipper', 15)
def _():
    for s in (-1, 1): tube('metal', [(s * .012, 0, -.055), (s * .014, 0, -.02), (s * .006, 0, .012), (s * .004, 0, .03)], [.0042, .0045, .004, .003], 10, .7); tube('accent', [(s * .0125, 0, -.056), (s * .0145, 0, -.02)], .0055, 10, .8)
    cyl('metal', .0065, .010, (0, -.005, .012), (-90, 0, 0), 14); box('metal', (.020, .003, .012), (0, 0, .034), (0, 0, 0), .001); box('metal', (.003, .020, .010), (0, .010, .034), bevel=.001)
@prop('polish', 20)
def _():
    lathe('tint', [(0, 0), (.0135, 0), (.0155, .002), (.016, .030), (.0125, .037), (.0065, .040), (.0065, .044), (0, .044)], n=20); lathe('glass', [(.0170, 0), (.0176, .003), (.0176, .032), (.0135, .0395), (.0075, .042)], n=20); lathe('plastic_dark', [(0, .042), (.0085, .042), (.0085, .044), (.007, .082), (.006, .084), (0, .084)], n=18)
@prop('polish_brush', 15)
def _():
    lathe('plastic_dark', [(0, -.012), (.0075, -.012), (.0085, .0), (.0065, .036), (0, .038)], rot=(180, 0, 0), n=16); cyl('plastic_white', .0016, .030, (0, 0, .010), n=8); lathe('tint', [(.0018, .038), (.0030, .044), (.0032, .050), (.0014, .057), (0, .058)], n=12)
@prop('nail_file', 15)
def _():
    o = [(.010 * math.cos(a), -.08 + .010 * math.sin(a)) for a in np.linspace(-pi, 0, 9)] + [(.010 * math.cos(a), .08 + .010 * math.sin(a)) for a in np.linspace(0, pi, 9)]
    sheet('emery', o, .0012, (0, .0004, 0), (90, 0, 0)); sheet('accent', [(x * .99, y * .995) for x, y in o], .0016, (0, .0020, 0), (90, 0, 0)); sheet('emery', o, .0012, (0, .0032, 0), (90, 0, 0))
@prop('sprayer', 20)
def _():
    lathe('metal', [(0, -.10), (.011, -.10), (.013, -.08), (.012, .02), (.015, .05), (.028, .075), (.031, .085), (.029, .092), (0, .092)], n=24); lathe('plastic_dark', [(0, .0925), (.026, .0925), (.026, .094), (0, .094)], n=24); box('accent', (.012, .008, .02), (0, .014, 0), bevel=.003)
    for i in range(12): a = 2 * pi * i / 12; cyl('plastic_white', .0015, .002, (.018 * math.cos(a), .018 * math.sin(a), .0935), n=6)
    tube('metal', [(0, 0, -.098), (0, -.01, -.15), (0, -.05, -.22), (.02, -.12, -.27), (.05, -.20, -.27)], .0065, 10)
def dye(level):
    def f():
        lathe('glass', [(0, 0), (.029, 0), (.032, .003), (.032, .115), (.026, .130), (.013, .137), (.013, .142)], n=24)
        if level: h = .006 + .021 * level; lathe('tint', [(0, .003), (.0275, .003), (.0295, .006), (.0295, h), (0, h + .0005)], n=24)
        box('plastic_white', (.040, .003, .050), (0, .0312, .055), bevel=.001); box('tint', (.034, .0034, .012), (0, .0317, .070), bevel=.0008)
        lathe('plastic_dark', [(0, .138), (.015, .138), (.015, .154), (.008, .160), (.0035, .182), (.002, .184), (0, .184)], n=18)
    return f
for lv in range(6): prop(f'dye_{lv}', 25)(dye(lv))
@prop('bowl', 20)
def _():
    lathe('accent', [(0, -.012), (.035, -.012), (.045, -.006), (.065, .035), (.068, .040), (.066, .042), (.062, .037), (.044, .0), (0, -.006)], n=28); lathe('tint', [(.0, .016), (.0535, .016)], n=28); box('accent', (.03, .025, .006), (0, -.075, .038), bevel=.002)
@prop('whisk', 15)
def _():
    cyl('plastic_dark', .0085, .11, (0, 0, -.055), n=16, bev=.003); lathe('metal', [(.0085, .054), (.006, .062), (0, .064)], n=14)
    for i in range(4):
        c, s = math.cos(pi * i / 4), math.sin(pi * i / 4); prof = [(.003, .06), (.013, .085), (.021, .115), (.018, .138), (.008, .150), (0, .152)]
        tube('metal', [(r * c, r * s, z) for r, z in prof] + [(-r * c, -r * s, z) for r, z in prof[-2::-1]], .0011, 6)
@prop('tint_brush', 15)
def _():
    tube('plastic_dark', [(0, 0, -.10), (0, 0, -.02), (0, 0, .04)], [.004, .0065, .008], 12, .6); box('plastic_dark', (.05, .010, .022), (0, 0, .050), bevel=.003); box('rubber', (.044, .007, .034), (0, 0, .077), bevel=.002); box('tint', (.045, .0075, .012), (0, 0, .090), bevel=.002)
@prop('scissors', 20)
def _():
    for s in (-1, 1):
        sheet('metal', [(-.0045, -.005), (.0045, -.005), (.0040, .045), (.0008, .088), (-.0012, .088), (-.0045, .045)], .0018, (0, s * .0011 + .0009, .03), (90, s * 7, 0)); tube('metal', [(0, s * .001, .028), (-s * .006, s * .001, .0), (-s * .014, s * .001, -.028)], [.0042, .0036, .0034], 10, .7)
        ring = arc((-s * .020, s * .001, -.048), .013, 0, 360, 19, 'xz'); tube('accent', ring, .0032, 8)
    cyl('accent', .0045, .008, (0, -.004, .030), (-90, 0, 0), 14); tube('metal', [(-.030, -.001, -.056), (-.038, -.001, -.066), (-.040, -.001, -.076)], [.0028, .002, .0012], 8)
def clump(seed, r, n):
    def f():
        rnd = random.Random(seed)
        for _ in range(n):
            a, d, h, q = rnd.uniform(0, 2 * pi), r * math.sqrt(rnd.random()), rnd.uniform(0, 2 * pi), rnd.uniform(-2.6, 2.6); x, y, z = d * math.cos(a), d * math.sin(a), rnd.uniform(.002, .016) * (1.4 - d / r); L = rnd.uniform(.05, .10); P = []
            for k in range(6): P.append((x, y, max(.0015, z + .004 * math.sin(k * 1.3 + h)))); x += L / 5 * math.cos(h); y += L / 5 * math.sin(h); h += q / 5
            tube('hair', P, [.0014, .0032, .0040, .0038, .0026, .0008], 5, .35)
    return f
prop('hair_floor', 20, None)(clump(3, .11, 60)); prop('hair_seat', 20, None)(clump(8, .08, 40))
@prop('vac_body', 30)
def _():
    lathe('plastic_dark', [(0, -.10), (.040, -.10), (.045, -.09), (.045, .02), (.040, .03), (0, .03)], (0, .115, .055), (-90, 0, 0), 26); lathe('glass', [(.0, 0), (.034, 0), (.036, .004), (.036, .10), (0, .10)], (0, .135, .055), (-90, 0, 0), 24); lathe('metal', [(0, .0), (.013, .0), (.016, .075), (0, .08)], (0, .15, .055), (-90, 0, 0), 18); lathe('accent', [(.0455, -.055), (.0468, -.05), (.0468, -.040), (.0455, -.035)], (0, .115, .055), (-90, 0, 0), 26)
    tube('plastic_dark', [(0, .03, .05), (0, .0, .045), (0, -.012, .0), (0, -.002, -.055), (0, .03, -.075)], [.017, .016, .0145, .015, .018], 14, .85); box('plastic_dark', (.055, .11, .038), (0, .035, -.09), bevel=.01, seg=3); box('accent', (.008, .012, .024), (0, .010, .012), bevel=.003); tube('plastic_dark', [(0, .26, .055), (0, .30, .055)], [.018, .022], 16)
@prop('vac_ext', 30)
def _():
    tube('metal', [(0, .30, .055), (0, .34, .02), (0, .52, -.62)], .0165, 16); lathe('accent', [(.018, 0), (.021, .004), (.021, .035), (.018, .04)], (0, .335, .03), (15, 0, 0), 18); tube('plastic_dark', [(0, .515, -.60), (0, .545, -.70), (0, .56, -.735)], [.020, .024, .022], 14)
    box('plastic_dark', (.27, .10, .045), (0, .58, -.755), bevel=.016, seg=3); lathe('tint', [(0, -.12), (.017, -.12), (.017, .12), (0, .12)], (0, .612, -.757), (0, 90, 0), 16); box('teal_glow', (.16, .004, .006), (0, .632, -.745), bevel=0)
@prop('box', 40)
def _():
    box('cardboard', (.46, .34, .30), (0, 0, 0), bevel=.004); box('plastic_white', (.055, .343, .303), (0, 0, 0), bevel=.001); box('accent', (.18, .002, .10), (.12, .171, .02), bevel=0); box('plastic_white', (.12, .002, .07), (-.13, .171, -.04), bevel=0)

# --- assembly ------------------------------------------------------------------------
def build(name, spec, slot):
    global parts; parts = []; spec['fn']()
    out = bmesh.new(); uv = out.loops.layers.uv.new('UVMap 0'); mats = []
    src = bpy.data.meshes.new('t')
    for bm, m in parts:
        if m not in mats: mats.append(m)
        for f in bm.faces: f.smooth = True
        n = len(out.faces); bm.to_mesh(src); bm.free(); out.from_mesh(src); out.faces.ensure_lookup_table()
        for f in out.faces[n:]: f.material_index = mats.index(m)   # set after merging: a mesh without slots clamps it to 0
    big = max(max(v.co) for v in out.verts) - min(min(v.co) for v in out.verts) > .5
    for f in out.faces:   # box projection: one tile per metre on furniture, per 20 cm on small props
        a = max(range(3), key=lambda i: abs(f.normal[i])); i, j = ((1, 2), (0, 2), (0, 1))[a]
        for l in f.loops: l[uv].uv = Vector((l.vert.co[i], l.vert.co[j])) * (1.0 if big else 5.0)
    # Vertex AO by casting rays over the hemisphere; red and green hold it, blue is the tint mask.
    tree, R = BVHTree.FromBMesh(out), random.Random(1); reach = .35 if big else .03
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
        t = 1.0 if mats[f.material_index] in ('tint', 'hair') else 0.0
        for l in f.loops: a = ao[l.vert.index]; l[cl] = (a, a, t, 1)
    me = bpy.data.meshes.new(f'nz_salon_{name}_high'); 
    for m in mats: me.materials.append(MAT[m])   # slots first, or the indices are lost again
    out.to_mesh(me); out.free()
    used = {p.material_index for p in me.polygons}
    assert used == set(range(len(mats))), f'{name}: materials {set(range(len(mats))) - used} are not on any face'
    me.set_sharp_from_angle(angle=math.radians(38))
    root = bpy.data.objects.new(f'nz_salon_{name}', None); root.empty_display_size = .05; bpy.context.scene.collection.objects.link(root); root.location = slot
    for k in ('lod', 'flags'): root[k] = spec[k]
    hi = bpy.data.objects.new(me.name, me); bpy.context.scene.collection.objects.link(hi); hi.parent = root
    tris = {'high': sum(len(p.vertices) - 2 for p in me.polygons)}
    for lod, ratio in (('med', .45), ('low', .16)):
        o = hi.copy(); o.data = me.copy(); o.name = o.data.name = f'nz_salon_{name}_{lod}'; bpy.context.scene.collection.objects.link(o)
        d = o.modifiers.new('d', 'DECIMATE'); d.ratio = ratio; dg = bpy.context.evaluated_depsgraph_get(); low = bpy.data.meshes.new_from_object(o.evaluated_get(dg)); o.modifiers.clear(); low.name = o.name; o.data = low; o.parent = root; o.hide_render = True; o.hide_set(True)
        tris[lod] = sum(len(p.vertices) - 2 for p in low.polygons)
    co = np.array([v.co for v in me.vertices]); lo, up = co.min(0), co.max(0)
    boxes = []
    if spec['col'] == 'box': boxes = [(lo, up)]
    elif spec['col'] == 'multi':   # one box per third of the height, tight to what is there
        for z0, z1 in zip(np.linspace(lo[2], up[2], 4)[:-1], np.linspace(lo[2], up[2], 4)[1:]):
            s = co[(co[:, 2] >= z0 - .02) & (co[:, 2] <= z1 + .02)]
            if len(s): a, b = s.min(0), s.max(0); a[2], b[2] = z0, z1; boxes.append((a, b))
    for i, (a, b) in enumerate(boxes):
        c = bpy.data.meshes.new(f'nz_salon_{name}_col{i}'); bm = bmesh.new(); bmesh.ops.create_cube(bm, size=1); bm.transform(Matrix.Translation(Vector((a + b) / 2)) @ Matrix.Diagonal((*np.maximum(b - a, .004), 1))); bm.to_mesh(c); bm.free()
        o = bpy.data.objects.new(c.name, c); bpy.context.scene.collection.objects.link(o); o.parent = root; o.display_type = 'WIRE'; o.hide_render = True; o.hide_set(True)
    ctr = (lo + up) / 2
    return dict(name=f'nz_salon_{name}', lo=lo, hi=up, ctr=ctr, r=float(np.linalg.norm(co - ctr, axis=1).max()), lod=spec['lod'], tris=tris, mats=[MATS[m][0] for m in mats], col=len(boxes), furn=spec['flags'] == 'furniture', slot=slot)

info = []; x = y = row = 0.0
order = sorted(PROPS, key=lambda n: (PROPS[n]['flags'] != 'furniture', n))
for n in order:
    r = build(n, PROPS[n], (0, 0, 0)); w = r['hi'][0] - r['lo'][0]; furn = r['furn']; info.append(r)

def vec(t, v): return f'<{t} x="{v[0]:.5f}" y="{v[1]:.5f}" z="{v[2]:.5f}"/>'
items = ''
for r in info:
    # 32 = static, plus 131072 on furniture so the engine keeps its bounds for navigation
    items += f'''    <Item type="CBaseArchetypeDef">
      <lodDist value="{r['lod']}"/>
      <flags value="{131072 + 32 if r['furn'] else 32}"/>
      <specialAttribute value="0"/>
      {vec('bbMin', r['lo'])}
      {vec('bbMax', r['hi'])}
      {vec('bsCentre', r['ctr'])}
      <bsRadius value="{r['r']:.5f}"/>
      <hdTextureDist value="{min(15, r['lod'] / 2):.1f}"/>
      <name>{r['name']}</name>
      <textureDictionary>nz_salon_props</textureDictionary>
      <clipDictionary/>
      <drawableDictionary/>
      <physicsDictionary>{r['name'] if r['col'] else ''}</physicsDictionary>
      <assetType>ASSET_TYPE_DRAWABLE</assetType>
      <assetName>{r['name']}</assetName>
      <extensions/>
    </Item>
'''
(HERE / 'nz_salon_props.ytyp.xml').write_text(f'''<?xml version="1.0" encoding="UTF-8"?>
<CMapTypes>
  <extensions/>
  <archetypes>
{items}  </archetypes>
  <name>nz_salon_props</name>
  <dependencies/>
  <compositeEntityTypes itemType="CCompositeEntityType"/>
</CMapTypes>
''')

# Tint palettes: one row per variant, first column white so untinted parts keep their colour.
pal = json.loads((HERE / 'palettes.json').read_text())
for k, rows in pal.items():
    g = np.full((16, 256, 4), 255, np.uint8)
    for i in range(16): g[i, 1:, :3] = rows[min(i, len(rows) - 1)]
    head = b'DDS ' + struct.pack('<7I', 124, 0x100F, 16, 256, 1024, 0, 0) + b'\0' * 44 + struct.pack('<2I4s5I', 32, 0x41, b'\0' * 4, 32, 0xFF0000, 0xFF00, 0xFF, 0xFF000000) + struct.pack('<5I', 0x1000, 0, 0, 0, 0)
    (TEX / f'nz_pal_{k}.dds').write_bytes(head + g[..., [2, 1, 0, 3]].tobytes())

lines = ['| Prop | Tris high / med / low | LOD distance | Collision boxes | Shaders |', '|---|---|---|---|---|']
for r in info: lines.append(f"| `{r['name']}` | {r['tris']['high']} / {r['tris']['med']} / {r['tris']['low']} | {r['lod']} m | {r['col'] or 'none'} | {', '.join(sorted({m[:-4] for m in r['mats']}))} |")
(HERE / 'PROPS.md').write_text('# Props\n\nWritten by `build_props.py`.\n\n' + '\n'.join(lines) + '\n')

def lay_out(names, width, gap, z=0):
    x = y = 0; tall = 0
    for r in [i for i in info if i['name'] in names]:
        w, d = r['hi'][0] - r['lo'][0], r['hi'][1] - r['lo'][1]
        if x + w > width: x = 0; y += tall + gap; tall = 0
        bpy.data.objects[r['name']].location = (x - r['lo'][0], y - r['lo'][1], z - r['lo'][2]); x += w + gap; tall = max(tall, d)
    return y + tall
big, small = [r['name'] for r in info if r['furn']], [r['name'] for r in info if not r['furn']]
lay_out(big, 6, .5); lay_out(small, 6, .12, 5)
bpy.ops.wm.save_as_mainfile(filepath=str(HERE / 'nz_salon_props.blend'), compress=True)
print('built', len(info), 'props;', sum(r['tris']['high'] for r in info), 'tris')
