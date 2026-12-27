"""Turns nz_salon_props.blend into game files in nz-salon/stream.

    blender -b -P build_props.py      first, if the models changed
    blender -b -P compile.py          needs the .NET 8 SDK (dotnet) on PATH

Writes CodeWalker XML to a temporary folder and converts it with cwbuild, which
uses CodeWalker's library. Coloured props get one model per colour: the coloured
faces point at a flat cell of nz_palette.
"""
import bpy, bmesh, json, pathlib, re, shutil, struct, subprocess, sys, tempfile
import numpy as np

HERE = pathlib.Path(__file__).resolve().parent
OUT = HERE.parent / 'nz-salon/stream'
bpy.ops.wm.open_mainfile(filepath=str(HERE / 'nz_salon_props.blend'))
tmp = pathlib.Path(tempfile.mkdtemp(prefix='nzs')); TEX = tmp / 'tex'
shutil.copytree(HERE / 'textures', TEX, ignore=shutil.ignore_patterns('nz_pal_*'))
pal = json.loads((HERE / 'palettes.json').read_text())

# --- palette: 16 px flat cells, 8 x 8, few enough mips that cells never blend ---
cells = [[246, 243, 238]] + pal['dye'] + pal['polish'] + pal['hair']
START = {'dye': 1, 'polish': 1 + len(pal['dye']), 'hair': 1 + len(pal['dye']) + len(pal['polish'])}
img = np.full((128, 128, 3), 255, np.uint8)
for i, c in enumerate(cells): img[i // 8 * 16:i // 8 * 16 + 16, i % 8 * 16:i % 8 * 16 + 16] = c
def raw_dds(path, im, mips):
    n = im.shape[0]; data = b''; m = im
    for _ in range(mips): data += np.dstack([m[..., 2], m[..., 1], m[..., 0], np.full(m.shape[:2], 255, np.uint8)]).tobytes(); m = m[::2, ::2]
    path.write_bytes(b'DDS ' + struct.pack('<7I', 124, 0x2100F, n, n, n * 4, 0, mips) + b'\0' * 44 + struct.pack('<2I4s5I', 32, 0x41, b'\0' * 4, 32, 0xFF0000, 0xFF00, 0xFF, 0xFF000000) + struct.pack('<5I', 0x401008, 0, 0, 0, 0) + data)
raw_dds(TEX / 'nz_palette.dds', img, 3)
raw_dds(TEX / 'nz_palette_s.dds', np.full((16, 16, 3), (90, 150, 0), np.uint8), 1)
for n in ('tint', 'hair'):
    for f in TEX.glob(f'nz_{n}*.dds'): f.unlink()
def uv_cell(i): return ((i % 8 * 16 + 8) / 128, (i // 8 * 16 + 8) / 128)

# --- shaders: the parameter lists already used by the other nayzeee props ---
SPEC = [('HardAlphaBlend', (1,)), ('useTessellation', (0,)), ('wetnessMultiplier', (1,))]
NS = [('DiffuseSampler', ''), ('BumpSampler', '_n'), ('SpecSampler', '_s'), *SPEC, ('bumpiness', (.7,)), ('specMapIntMask', (1, 0, 0)), ('specularIntensityMult', (.35,)), ('specularFalloffMult', (60,)), ('specularFresnel', (.8,))]
ANIM = [('globalAnimUV1', (0, 1, 0)), ('globalAnimUV0', (1, 0, 0))]
SHADERS = {
    'normal_spec': (0, NS, True), 'normal_spec_alpha': (1, NS, True),
    'spec': (0, [('DiffuseSampler', ''), ('SpecSampler', '_s'), *SPEC, ('specMapIntMask', (1, 0, 0)), ('specularIntensityMult', (.3,)), ('specularFalloffMult', (60,)), ('specularFresnel', (.9,)), *ANIM], False),
    'emissive': (0, [('DiffuseSampler', ''), ('matMaterialColorScale', (1, 0, 0, 1)), ('HardAlphaBlend', (1,)), ('useTessellation', (0,)), ('emissiveMultiplier', (1,)), *ANIM], False),
}
f6 = lambda x: f'{x:.6f}'
v3 = lambda v: f'x="{f6(v[0])}" y="{f6(v[1])}" z="{f6(v[2])}"'

def shader_of(mat):
    if mat in ('nz_tint', 'nz_hair'): return 'spec', 'nz_palette'
    s = bpy.data.materials[mat]['shader'][:-4]
    return ('emissive' if s.startswith('emissive') else s), mat

def shader_xml(mat):
    s, tex = shader_of(mat); bucket, params, _ = SHADERS[s]; o = ''
    for n, d in params:
        if isinstance(d, str): o += f'<Item name="{n}" type="Texture"><Name>{tex}{d}</Name></Item>'
        else:
            if n == 'emissiveMultiplier' and mat != 'nz_screen': d = (4,)
            v = (*d, 0, 0, 0)[:4]; o += f'<Item name="{n}" type="Vector" x="{v[0]:g}" y="{v[1]:g}" z="{v[2]:g}" w="{v[3]:g}"/>'
    return f'<Item><Name>{s}</Name><FileName>{s}.sps</FileName><RenderBucket value="{bucket}"/><Parameters>{o}</Parameters></Item>'

def read(obj):
    """Triangles of a mesh by material: { material: (vertices, indices) }."""
    me = obj.data.copy(); bm = bmesh.new(); bm.from_mesh(me); bmesh.ops.triangulate(bm, faces=bm.faces); bmesh.ops.dissolve_degenerate(bm, dist=1e-6, edges=bm.edges); bmesh.ops.triangulate(bm, faces=bm.faces); bm.to_mesh(me); bm.free()
    uv = me.uv_layers[0]; me.calc_tangents(uvmap=uv.name); col = me.color_attributes[0].data; out = {}
    for p in me.polygons:
        name = obj.data.materials[p.material_index].name; seen, vs, ix = out.setdefault(name, ({}, [], []))
        for li in p.loop_indices:
            l = me.loops[li]; t = l.tangent; u = uv.data[li].uv; c = int(round(col[li].color_srgb[0] * 255)) if hasattr(col[li], 'color_srgb') else 255
            row = (*me.vertices[l.vertex_index].co, *l.normal, c, u[0], 1 - u[1], *t, l.bitangent_sign)
            k = tuple(round(x, 5) for x in row)
            if k not in seen: seen[k] = len(vs); vs.append(k)
            ix.append(seen[k])
    return {m: (np.array(vs), ix) for m, (_, vs, ix) in out.items()}

def model_xml(tag, data, mats, cell):
    o = ''; u, w = uv_cell(cell)
    for m, (vs, ix) in data.items():
        flat = m in ('nz_tint', 'nz_hair'); tan = SHADERS[shader_of(m)[0]][2]; lo, hi = vs[:, :3].min(0), vs[:, :3].max(0)
        rows = '\n'.join(' '.join(f6(x) for x in r[:6]) + f' {int(r[6])} {int(r[6])} {int(r[6])} 255 ' + (f'{f6(u)} {f6(w)}' if flat else f'{f6(r[7])} {f6(r[8])}') + (' ' + ' '.join(f6(x) for x in r[9:13]) if tan else '') for r in vs)
        o += (f'<Item><ShaderIndex value="{mats.index(m)}"/><BoundingBoxMin {v3(lo)} w="0"/><BoundingBoxMax {v3(hi)} w="0"/><VertexBuffer><Flags value="0"/><Layout type="GTAV1"><Position/><Normal/><Colour0/><TexCoord0/>{"<Tangent/>" if tan else ""}</Layout><Data>\n{rows}\n</Data></VertexBuffer>'
              f'<IndexBuffer><Data>{" ".join(map(str, ix))}</Data></IndexBuffer></Item>')
    return f'<DrawableModels{tag}><Item><RenderMask value="255"/><Flags value="0"/><HasSkin value="0"/><BoneIndex value="0"/><Unknown1 value="0"/><Geometries>{o}</Geometries></Item></DrawableModels{tag}>'

def common(lo, hi, margin, vol, mat):
    c, e = (lo + hi) / 2, hi - lo; i = [(e[1] ** 2 + e[2] ** 2) / 12, (e[0] ** 2 + e[2] ** 2) / 12, (e[0] ** 2 + e[1] ** 2) / 12]
    return (f'<BoxMin {v3(lo)}/><BoxMax {v3(hi)}/><BoxCenter {v3(c)}/><SphereCenter {v3(c)}/><SphereRadius value="{f6(np.linalg.norm(e / 2))}"/><Margin value="{f6(margin)}"/><Volume value="{vol:.9f}"/><Inertia {v3(i)}/>'
            f'<MaterialIndex value="{mat}"/><MaterialColourIndex value="0"/><ProceduralID value="0"/><RoomID value="0"/><PedDensity value="0"/><UnkFlags value="0"/><PolyFlags value="0"/><UnkType value="1"/>')
F1 = 'MAP_WEAPON, MAP_DYNAMIC, MAP_ANIMAL, MAP_COVER, MAP_VEHICLE'
F2 = 'VEHICLE_NOT_BVH, VEHICLE_BVH, PED, RAGDOLL, ANIMAL, ANIMAL_RAGDOLL, OBJECT, PLANT, PROJECTILE, EXPLOSION, FORKLIFT_FORKS, TEST_WEAPON, TEST_CAMERA, TEST_AI, TEST_SCRIPT, TEST_VEHICLE_WHEEL, GLASS'
def bounds_xml(boxes):
    if not boxes: return ''
    kids = ''.join(f'<Item type="Box">{common(a, b, min(.04, (b - a).min() / 8), np.prod(b - a), 88)}<CompositeTransform>\n1 0 0 0\n0 1 0 0\n0 0 1 0\n0 0 0 1\n</CompositeTransform><CompositeFlags1>{F1}</CompositeFlags1><CompositeFlags2>{F2}</CompositeFlags2></Item>' for a, b in boxes)
    lo, hi = np.min([b[0] for b in boxes], 0), np.max([b[1] for b in boxes], 0)
    return f'<Bounds type="Composite">{common(lo, hi, 0, sum(np.prod(b - a) for a, b in boxes), 0)}<Children>{kids}</Children></Bounds>'

ytyp = (HERE / 'nz_salon_props.ytyp.xml').read_text()
items = dict(re.findall(r'(?s)(?=    <Item type="CBaseArchetypeDef">.*?<name>(\w+)</name>)(    <Item.*?</Item>\n)', ytyp))
items = {k: v for v, k in ((m, re.search(r'<name>(\w+)</name>', m)[1]) for m in re.findall(r'(?s)    <Item type="CBaseArchetypeDef">.*?</Item>\n', ytyp))}
arch = ''; made = 0
for root in [o for o in bpy.data.objects if o.type == 'EMPTY']:
    name = root.name; kids = {c.name[len(name) + 1:]: c for c in root.children}
    lods = {t: read(kids[k]) for t, k in (('High', 'high'), ('Medium', 'med'), ('Low', 'low'))}
    mats = list(lods['High']); lods = {t: {m: d for m, d in l.items() if m in mats} for t, l in lods.items()}
    allv = np.concatenate([v[:, :3] for v, _ in lods['High'].values()]); lo, hi = allv.min(0), allv.max(0); ctr = (lo + hi) / 2; rad = np.linalg.norm(allv - ctr, axis=1).max()
    boxes = [(co.min(0), co.max(0)) for co in (np.array([v.co for v in kids[k].data.vertices]) for k in sorted(kids) if k.startswith('col'))]
    kind = 'dye' if '_dye_' in name else 'polish' if name.endswith('_polish') else 'hair' if '_hair_' in name else None
    far = root['lod']
    for i in range(len(pal[kind]) if kind else 1):
        n = f'{name}_{i:02d}' if kind else name; cell = START[kind] + i if kind else 0
        (tmp / f'{n}.ydr.xml').write_text(f'<?xml version="1.0" encoding="UTF-8"?>\n<Drawable><Name>{n}</Name><BoundingSphereCenter {v3(ctr)}/><BoundingSphereRadius value="{f6(rad)}"/><BoundingBoxMin {v3(lo)}/><BoundingBoxMax {v3(hi)}/>'
            f'<LodDistHigh value="{max(6, far * .3):g}"/><LodDistMed value="{max(12, far * .6):g}"/><LodDistLow value="{far:g}"/><LodDistVlow value="{far:g}"/><FlagsHigh value="1"/><FlagsMed value="1"/><FlagsLow value="1"/><FlagsVlow value="0"/>'
            f'<ShaderGroup><Shaders>{"".join(map(shader_xml, mats))}</Shaders></ShaderGroup>' + ''.join(model_xml(t, l, mats, cell) for t, l in lods.items()) + bounds_xml(boxes) + '</Drawable>')
        arch += items[name].replace(f'<name>{name}<', f'<name>{n}<').replace(f'<assetName>{name}<', f'<assetName>{n}<').replace(f'<physicsDictionary>{name}<', f'<physicsDictionary>{n}<'); made += 1
(tmp / 'nz_salon_props.ytyp.xml').write_text(re.sub(r'(?s)<archetypes>.*</archetypes>', lambda _: f'<archetypes>\n{arch}  </archetypes>', ytyp))
ytd = ''
for f in sorted(TEX.glob('*.dds')):
    h = f.read_bytes()[:128]; w, m, cc = struct.unpack('<I', h[16:20])[0], struct.unpack('<I', h[28:32])[0], h[84:88]
    fmt = {b'DXT1': 'D3DFMT_DXT1', b'DXT5': 'D3DFMT_DXT5'}.get(cc, 'D3DFMT_A8R8G8B8'); use = 'NORMAL' if f.stem.endswith('_n') else 'SPECULAR' if f.stem.endswith('_s') else 'DIFFUSE'
    ytd += f'<Item><Name>{f.stem}</Name><Unk32 value="0"/><Usage>{use}</Usage><UsageFlags>UNK24</UsageFlags><ExtraFlags value="0"/><Width value="{w}"/><Height value="{w}"/><MipLevels value="{m}"/><Format>{fmt}</Format><FileName>{f.name}</FileName></Item>\n'
(tmp / 'nz_salon_props.ytd.xml').write_text(f'<?xml version="1.0" encoding="UTF-8"?>\n<TextureDictionary>\n{ytd}</TextureDictionary>')
print('wrote', made, 'models')
for f in OUT.glob('nz_salon_*'): f.unlink()
r = subprocess.run(['dotnet', 'run', '-c', 'Release', '--project', str(HERE / 'cwbuild'), '--', str(tmp), str(TEX), str(OUT)])
shutil.rmtree(tmp); sys.exit(r.returncode)
