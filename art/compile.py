"""Turns the props and the salon building into game files in nz-salon/stream.

    blender -b -P build_props.py      first, if the props changed
    blender -b -P build_mlo.py        first, if the building changed
    blender -b -P compile.py          needs the .NET 8 SDK (dotnet) on PATH

Writes CodeWalker XML to a temporary folder and converts it with cwbuild, which
uses CodeWalker's library. Coloured props get one model per colour: the coloured
faces point at a flat cell of nz_palette.

The building stands where Config.MLO in config.lua says. To move it, change those
numbers and run this again: they are baked into nz_salon_mlo.ymap.
"""
import bpy, json, math, pathlib, re, shutil, struct, subprocess, sys, tempfile
import numpy as np
sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import gta
from gta import f6, v3, read, drawable_xml, common, F1, F2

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

gta.uv_cell = uv_cell

ytyp = (HERE / 'nz_salon_props.ytyp.xml').read_text()
items = dict(re.findall(r'(?s)(?=    <Item type="CBaseArchetypeDef">.*?<name>(\w+)</name>)(    <Item.*?</Item>\n)', ytyp))
items = {k: v for v, k in ((m, re.search(r'<name>(\w+)</name>', m)[1]) for m in re.findall(r'(?s)    <Item type="CBaseArchetypeDef">.*?</Item>\n', ytyp))}
arch = ''; made = 0
for root in [o for o in bpy.data.objects if o.type == 'EMPTY']:
    name = root.name; kids = {c.name[len(name) + 1:]: c for c in root.children}
    lods = {t: read(kids[k]) for t, k in (('High', 'high'), ('Medium', 'med'), ('Low', 'low'))}
    mats = list(lods['High']); lods = {t: {m: d for m, d in l.items() if m in mats} for t, l in lods.items()}
    boxes = [(co.min(0), co.max(0)) for co in (np.array([v.co for v in kids[k].data.vertices]) for k in sorted(kids) if k.startswith('col'))]
    kind = 'dye' if '_dye_' in name else 'polish' if name.endswith('_polish') else 'hair' if '_hair_' in name else None
    far = root['lod']
    for i in range(len(pal[kind]) if kind else 1):
        n = f'{name}_{i:02d}' if kind else name; cell = START[kind] + i if kind else 0
        (tmp / f'{n}.ydr.xml').write_text(drawable_xml(n, lods, mats, cell, boxes, far)[0])
        arch += items[name].replace(f'<name>{name}<', f'<name>{n}<').replace(f'<assetName>{name}<', f'<assetName>{n}<').replace(f'<physicsDictionary>{name}<', f'<physicsDictionary>{n}<'); made += 1

# --- the building -------------------------------------------------------------------
M = json.loads((HERE / 'mlo.json').read_text()); NAME = 'nz_salon_int'
place = {k: float(re.search(r'Config\.MLO = \{[^}]*?\b%s = (-?[\d.]+)' % k, (HERE.parent / 'nz-salon/config.lua').read_text(), re.S)[1]) for k in 'xyzw'}
bpy.ops.wm.open_mainfile(filepath=str(HERE / 'nz_salon_mlo.blend'))
A = lambda v: np.array(v, float)
def archetype(n, lo, hi, ctr, rad, phys, txd='nz_salon_props'):
    return (f'<lodDist value="200"/><flags value="32"/><specialAttribute value="0"/><bbMin {v3(lo)}/><bbMax {v3(hi)}/><bsCentre {v3(ctr)}/><bsRadius value="{f6(rad)}"/><hdTextureDist value="60"/><name>{n}</name>'
            f'<textureDictionary>{txd}</textureDictionary><clipDictionary/><drawableDictionary/><physicsDictionary>{phys}</physicsDictionary><assetType>%s</assetType><assetName>{n}</assetName><extensions/>')
def entity(kind, n, pos, w, extra='', flags=1572864):
    """Ordinary entities store the inverse of their rotation; an interior instance stores it as it is."""
    z = math.sin(math.radians(w) / 2) * (1 if kind == 'CMloInstanceDef' else -1)
    return (f'<Item type="{kind}"><archetypeName>{n}</archetypeName><flags value="{flags}"/><guid value="0"/><position {v3(pos)}/><rotation x="0" y="0" z="{f6(z)}" w="{f6(math.cos(math.radians(w) / 2))}"/><scaleXY value="1"/><scaleZ value="1"/><parentIndex value="-1"/>'
            f'<lodDist value="200"/><childLodDist value="0"/><lodLevel>LODTYPES_DEPTH_ORPHANHD</lodLevel><numChildren value="0"/><priorityLevel>PRI_REQUIRED</priorityLevel><extensions/><ambientOcclusionMultiplier value="255"/><artificialAmbientOcclusion value="255"/><tintValue value="0"/>{extra}</Item>')
shells = {}
for part, boxes in (('int_main', []), ('int_stock', []), ('ext', [(A(a), A(b)) for a, b in M['ext']])):
    n = f'nz_salon_{part}'; high = read(bpy.data.objects[n + '_high'])
    xml, box = drawable_xml(n, {'High': high}, list(high), 0, boxes, 200, M['lights'].get(part, ())); (tmp / f'{n}.ydr.xml').write_text(xml); shells[n] = box
    arch += '<Item type="CBaseArchetypeDef">' + archetype(n, *box, n if boxes else '') % 'ASSET_TYPE_DRAWABLE' + '</Item>'; made += 1
things = [dict(name='nz_salon_int_main', room=1, x=0, y=0, z=0, w=0), dict(name='nz_salon_int_stock', room=2, x=0, y=0, z=0, w=0)] + M['furniture']
ents = ''.join(entity('CEntityDef', f['name'], (f['x'], f['y'], f['z']), f['w']) for f in things)
rooms = ''.join(f'<Item><name>{r["name"]}</name><bbMin {v3(r["lo"])}/><bbMax {v3(r["hi"])}/><blend value="1"/><timecycleName>{r["tc"]}</timecycleName><secondaryTimecycleName/><flags value="{r["flags"]}"/>'
    f'<portalCount value="{sum(i in (p["a"], p["b"]) for p in M["portals"])}"/><floorId value="0"/><exteriorVisibiltyDepth value="-1"/><attachedObjects>{" ".join(str(k) for k, f in enumerate(things) if f["room"] == i)}</attachedObjects></Item>' for i, r in enumerate(M['rooms']))
ports = ''.join(f'<Item><roomFrom value="{p["a"]}"/><roomTo value="{p["b"]}"/><flags value="0"/><mirrorPriority value="0"/><opacity value="0"/><audioOcclusion value="0"/><corners>' + '\n'.join(', '.join(f6(k) for k in c) for c in p['c']) + '</corners><attachedObjects/></Item>' for p in M['portals'])
lo, hi = A(M['rooms'][0]['lo']), A(M['rooms'][0]['hi'])
arch += ('<Item type="CMloArchetypeDef">' + archetype(NAME, lo, hi, (lo + hi) / 2, np.linalg.norm(hi - lo) / 2, NAME, '') % 'ASSET_TYPE_ASSETLESS'
    + f'<mloFlags value="0"/><entities>{ents}</entities><rooms itemType="CMloRoomDef">{rooms}</rooms><portals itemType="CMloPortalDef">{ports}</portals><entitySets itemType="CMloEntitySet"/><timeCycleModifiers itemType="CMloTimeCycleModifier"/></Item>')
(tmp / 'nz_salon_props.ytyp.xml').write_text(re.sub(r'(?s)<archetypes>.*</archetypes>', lambda _: f'<archetypes>\n{arch}  </archetypes>', ytyp))

# Collision: triangles whose material carries the room number. That is how the game knows which room you are in.
keys = sorted({(b['m'], b['r']) for b in M['boxes']}); verts, polys = [], ''
QUADS = [(0, 3, 2, 1), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)]
for b in M['boxes']:
    (x0, y0, z0), (x1, y1, z1) = b['a'], b['b']; k = len(verts); m = keys.index((b['m'], b['r']))
    verts += [(x0, y0, z0), (x1, y0, z0), (x1, y1, z0), (x0, y1, z0), (x0, y0, z1), (x1, y0, z1), (x1, y1, z1), (x0, y1, z1)]
    for q in QUADS: polys += ''.join(f'<Triangle m="{m}" v1="{k + a}" v2="{k + c}" v3="{k + d}" f1="0" f2="0" f3="0"/>' for a, c, d in ((q[0], q[1], q[2]), (q[0], q[2], q[3])))
V = np.array(verts); lo, hi = V.min(0), V.max(0); ctr = (lo + hi) / 2
glass = lambda m: 'FLAG_SEE_THROUGH' if m == 113 else 'NONE'
mats = ''.join(f'<Item><Type value="{m}"/><ProceduralID value="0"/><RoomID value="{r}"/><PedDensity value="0"/><Flags>{glass(m)}</Flags><MaterialColourIndex value="0"/><Unk value="0"/></Item>' for m, r in keys)
rel = '\n'.join(', '.join(f6(k) for k in v - ctr) for v in V)
(tmp / f'{NAME}.ybn.xml').write_text(f'<?xml version="1.0" encoding="UTF-8"?>\n<BoundsFile><Bounds type="Composite">{common(lo, hi, 0, 1, 0)}<Children><Item type="GeometryBVH">{common(lo, hi, .04, 1, 0)}'
    f'<CompositeTransform>\n1 0 0 0\n0 1 0 0\n0 0 1 0\n0 0 0 1\n</CompositeTransform><CompositeFlags1>{F1}</CompositeFlags1><CompositeFlags2>{F2}</CompositeFlags2><GeometryCenter {v3(ctr)}/><UnkFloat1 value="0"/><UnkFloat2 value="0"/>'
    f'<Materials>{mats}</Materials><Vertices>\n{rel}\n</Vertices><Polygons>{polys}</Polygons></Item></Children></Bounds></BoundsFile>')

# Map placement
def world(x, y, z): a = math.radians(place['w']); return (place['x'] + x * math.cos(a) - y * math.sin(a), place['y'] + x * math.sin(a) + y * math.cos(a), place['z'] + z)
el, eh = np.minimum(M['rooms'][0]['lo'], shells['nz_salon_ext'][0]), np.maximum(M['rooms'][0]['hi'], shells['nz_salon_ext'][1])
cs = np.array([world(x, y, z) for x in (el[0], eh[0]) for y in (el[1], eh[1]) for z in (el[2], eh[2])]); lo, hi = cs.min(0), cs.max(0)
mlo = f'<groupId value="0"/><floorId value="0"/><defaultEntitySets/><numExitPortals value="{sum(p["b"] == 0 for p in M["portals"])}"/><MLOInstflags value="0"/>'
(tmp / 'nz_salon_mlo.ymap.xml').write_text(f'<?xml version="1.0" encoding="UTF-8"?>\n<CMapData><name>nz_salon_mlo</name><parent/><flags value="0"/><contentFlags value="9"/><streamingExtentsMin {v3(lo - 200)}/><streamingExtentsMax {v3(hi + 200)}/><entitiesExtentsMin {v3(lo)}/><entitiesExtentsMax {v3(hi)}/>'
    f'<entities>{entity("CMloInstanceDef", NAME, world(0, 0, 0), place["w"], mlo, 1572872)}{entity("CEntityDef", "nz_salon_ext", world(0, 0, 0), place["w"])}</entities><containerLods itemType="rage__fwContainerLodDef"/><boxOccluders itemType="BoxOccluder"/><occludeModels itemType="OccludeModel"/><physicsDictionaries/>'
    '<timeCycleModifiers itemType="CTimeCycleModifier"/><carGenerators itemType="CCarGen"/><block><version value="0"/><flags value="0"/><name>nz_salon_mlo</name><exportedBy/><owner/><time/></block></CMapData>')
# What cwbuild must find when it loads the map: name, world position and heading of every piece
(tmp / 'expect.txt').write_text('\n'.join(' '.join([f['name'], *map(f6, world(f['x'], f['y'], f['z'])), f6((f['w'] + place['w']) % 360)]) for f in things))
# The same plan for the script, in the building's own coordinates
def lua(v):
    if isinstance(v, list): return '{ ' + ', '.join(map(lua, v)) + ' }'
    return f"{{ x = {v['x']:g}, y = {v['y']:g}, z = {v['z']:g}, w = {v['w']:g} }}"
(HERE.parent / 'nz-salon/plan.lua').write_text('-- Written by art/compile.py. Stations of the built-in salon, measured from its entrance.\n-- config.lua turns them into world positions with Config.MLO.\nPlan = {\n' + ''.join(f'    {k} = {lua(v)},\n' for k, v in M['layout'].items()) + '}\n')
ytd = ''
for f in sorted(TEX.glob('*.dds')):
    h = f.read_bytes()[:128]; w, m, cc = struct.unpack('<I', h[16:20])[0], struct.unpack('<I', h[28:32])[0], h[84:88]
    fmt = {b'DXT1': 'D3DFMT_DXT1', b'DXT5': 'D3DFMT_DXT5'}.get(cc, 'D3DFMT_A8R8G8B8'); use = 'NORMAL' if f.stem.endswith('_n') else 'SPECULAR' if f.stem.endswith('_s') else 'DIFFUSE'
    ytd += f'<Item><Name>{f.stem}</Name><Unk32 value="0"/><Usage>{use}</Usage><UsageFlags>UNK24</UsageFlags><ExtraFlags value="0"/><Width value="{w}"/><Height value="{w}"/><MipLevels value="{m}"/><Format>{fmt}</Format><FileName>{f.name}</FileName></Item>\n'
(tmp / 'nz_salon_props.ytd.xml').write_text(f'<?xml version="1.0" encoding="UTF-8"?>\n<TextureDictionary>\n{ytd}</TextureDictionary>')
print('wrote', made, 'models')
for f in OUT.rglob('nz_salon_*'):
    if f.is_file(): f.unlink()
r = subprocess.run(['dotnet', 'run', '-c', 'Release', '--project', str(HERE / 'cwbuild'), '--', str(tmp), str(TEX), str(OUT)])
shutil.rmtree(tmp); sys.exit(r.returncode)
