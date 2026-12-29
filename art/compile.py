"""Turns the props and the salon building into game files in nayzeee-salon-map/stream.

    blender -b -P build_props.py      first, if the props changed
    blender -b -P build_mlo.py        first, if the building changed
    blender -b -P compile.py          needs the .NET 8 SDK (dotnet) on PATH

Writes CodeWalker XML to a temporary folder and converts it with cwbuild, which
uses CodeWalker's library. Coloured props get one model per colour: the coloured
faces point at a flat cell of nz_palette.

The building stands where the `mlo` line in config/salons.lua says. To move it, change those
numbers and run this again: they are baked into nz_salon_mlo.ymap.
"""
import bpy, json, math, pathlib, re, shutil, struct, subprocess, sys, tempfile
import numpy as np
sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import gta
from gta import f6, v3, read, drawable_xml, common, F1, F2

HERE = pathlib.Path(__file__).resolve().parent
OUT = HERE.parent / 'nayzeee-salon-map/stream'
bpy.ops.wm.open_mainfile(filepath=str(HERE / 'nz_salon_props.blend'))
tmp = pathlib.Path(tempfile.mkdtemp(prefix='nzs')); TEX = tmp / 'tex'
shutil.copytree(HERE / 'textures', TEX, ignore=shutil.ignore_patterns('nz_pal_*'))
pal = json.loads((HERE / 'palettes.json').read_text())

# --- palette: 16 px flat cells, 8 x 8, few enough mips that cells never blend ---
cells, START = [[246, 243, 238]], {}
for k in ('dye', 'polish', 'hair', 'retail'): START[k] = len(cells); cells += pal[k]
img = np.full((128, 128, 3), 255, np.uint8)
for i, c in enumerate(cells): img[i // 8 * 16:i // 8 * 16 + 16, i % 8 * 16:i % 8 * 16 + 16] = c
def raw_dds(path, im, mips):
    n = im.shape[0]; data = b''; m = im
    for _ in range(mips): data += np.dstack([m[..., 2], m[..., 1], m[..., 0], np.full(m.shape[:2], 255, np.uint8)]).tobytes(); m = m[::2, ::2]
    path.write_bytes(b'DDS ' + struct.pack('<7I', 124, 0x2100F, n, n, n * 4, 0, mips) + b'\0' * 44 + struct.pack('<2I4s5I', 32, 0x41, b'\0' * 4, 32, 0xFF0000, 0xFF00, 0xFF, 0xFF000000) + struct.pack('<5I', 0x401008, 0, 0, 0, 0) + data)
raw_dds(TEX / 'nz_palette.dds', img, 3)
raw_dds(TEX / 'nz_gloss_s.dds', np.full((16, 16, 3), (205, 236, 0), np.uint8), 1)
raw_dds(TEX / 'nz_palette_s.dds', np.full((16, 16, 3), (90, 150, 0), np.uint8), 1)
for n in ('tint', 'hair', 'nail'):
    for k in ('', '_n', '_s'): (TEX / f'nz_{n}{k}.dds').unlink(missing_ok=True)
def uv_cell(i): return ((i % 8 * 16 + 8) / 128, (i // 8 * 16 + 8) / 128)

gta.uv_cell = uv_cell

ytyp = (HERE / 'nz_salon_props.ytyp.xml').read_text()
items = dict(re.findall(r'(?s)(?=    <Item type="CBaseArchetypeDef">.*?<name>(\w+)</name>)(    <Item.*?</Item>\n)', ytyp))
items = {k: v for v, k in ((m, re.search(r'<name>(\w+)</name>', m)[1]) for m in re.findall(r'(?s)    <Item type="CBaseArchetypeDef">.*?</Item>\n', ytyp))}
arch = ''; made = 0
DICTS = {}   # texture dictionary -> textures its drawables need
def use(mats, d):
    for m in mats:
        s, tex = gta.shader_of(m); DICTS.setdefault(d, set()).update(tex + k for _, k in gta.SHADERS[s][1] if isinstance(k, str))
        if m == 'nz_nail' or m[:6] == 'nz_own': DICTS[d].add('nz_gloss_s'); DICTS[d].discard(m + '_s')
for root in [o for o in bpy.data.objects if o.type == 'EMPTY']:
    name = root.name; kids = {c.name[len(name) + 1:]: c for c in root.children}
    lods = {t: read(kids[k]) for t, k in (('High', 'high'), ('Medium', 'med'), ('Low', 'low')) if k in kids}
    mats = list(lods['High']); lods = {t: {m: d for m, d in l.items() if m in mats} for t, l in lods.items()}
    boxes = [(co.min(0), co.max(0)) for co in (np.array([v.co for v in kids[k].data.vertices]) for k in sorted(kids) if k.startswith('col'))]
    if len(lods) < 3: lods = {'High': lods['High']}
    kind = 'dye' if '_dye_' in name or name.endswith('_tint_brush') else 'polish' if name.endswith(('_polish', '_polish_brush')) or name.startswith('nz_salon_set_') else 'hair' if '_hair_' in name else 'retail' if name.endswith('_retail') else None
    far = root['lod']; use(mats, root['dict'])
    if root['flags'] == 'door': boxes = boxes[0]
    for i in range(len(pal[kind]) if kind else 1):
        n = f'{name}_{i:02d}' if kind else name; cell = START[kind] + i if kind else 0
        (tmp / f'{n}.ydr.xml').write_text(drawable_xml(n, lods, mats, cell, boxes, far)[0])
        arch += items[name].replace(f'<name>{name}<', f'<name>{n}<').replace(f'<assetName>{name}<', f'<assetName>{n}<').replace(f'<physicsDictionary>{name}<', f'<physicsDictionary>{n}<'); made += 1

# --- the building -------------------------------------------------------------------
M = json.loads((HERE / 'mlo.json').read_text()); NAME = 'nz_salon_int'
place = {k: float(re.search(r'mlo = \{[^}]*?\b%s = (-?[\d.]+)' % k, (HERE.parent / 'nayzeee-salon/config/salons.lua').read_text(), re.S)[1]) for k in 'xyzw'}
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
TXD = {'int_studio': 'nz_salon_tex_a', 'int_fittings': 'nz_salon_tex_b', 'int_wash': 'nz_salon_tex_d'}   # the rest share c
for part, room in M['parts']:
    txd = TXD.get(part, 'nz_salon_tex_c')
    n = f'nz_salon_{part}'; high = read(bpy.data.objects[n + '_high']); use(high, txd)
    xml, box = drawable_xml(n, {'High': high}, list(high), 0, [], 120, M['lights'].get(part, ())); (tmp / f'{n}.ydr.xml').write_text(xml)
    arch += '<Item type="CBaseArchetypeDef">' + archetype(n, *box, '', txd) % 'ASSET_TYPE_DRAWABLE' + '</Item>'; made += 1
for part in M['outside']:   # what hangs on the shopfront: a map entity of its own
    n = f'nz_salon_{part}'; high = read(bpy.data.objects[n + '_high']); use(high, 'nz_salon_tex_e')
    xml, box = drawable_xml(n, {'High': high}, list(high), 0, [], 200); (tmp / f'{n}.ydr.xml').write_text(xml); OUTBOX = box
    arch += '<Item type="CBaseArchetypeDef">' + archetype(n, *box, '', 'nz_salon_tex_e') % 'ASSET_TYPE_DRAWABLE' + '</Item>'; made += 1
things = [dict(name=f'nz_salon_{p}', room=r, x=0, y=0, z=0, w=0) for p, r in M['parts']] + M['furniture']
isdoor = lambda f: f['name'].endswith('_door')
ents = ''.join(entity('CEntityDef', f['name'], (f['x'], f['y'], f['z']), f['w'], flags=1572872 if isdoor(f) else 1572864) for f in things)
rooms = ''.join(f'<Item><name>{r["name"]}</name><bbMin {v3(r["lo"])}/><bbMax {v3(r["hi"])}/><blend value="1"/><timecycleName>{r["tc"]}</timecycleName><secondaryTimecycleName/><flags value="{r["flags"]}"/>'
    f'<portalCount value="{sum(i in (p["a"], p["b"]) for p in M["portals"])}"/><floorId value="0"/><exteriorVisibiltyDepth value="-1"/><attachedObjects>{" ".join(str(k) for k, f in enumerate(things) if f["room"] == i and not isdoor(f))}</attachedObjects></Item>' for i, r in enumerate(M['rooms']))
ports = ''.join(f'<Item><roomFrom value="{p["a"]}"/><roomTo value="{p["b"]}"/><flags value="0"/><mirrorPriority value="0"/><opacity value="0"/><audioOcclusion value="0"/><corners>' + ''.join(f'<Item>{f6(c[0])}, {f6(c[1])}, {f6(c[2])}, 0</Item>' for c in p['c']) + '</corners><attachedObjects>' + (' '.join(str(k) for k, f in enumerate(things) if isdoor(f)) if p['attach'] else '') + '</attachedObjects></Item>' for p in M['portals'])
lo, hi = A(M['rooms'][0]['lo']), A(M['rooms'][0]['hi'])
arch += ('<Item type="CMloArchetypeDef">' + archetype(NAME, lo, hi, (lo + hi) / 2, np.linalg.norm(hi - lo) / 2, NAME, '').replace('<flags value="32"/>', '<flags value="0"/>') % 'ASSET_TYPE_ASSETLESS'
    + f'<mloFlags value="0"/><entities>{ents}</entities><rooms itemType="CMloRoomDef">{rooms}</rooms><portals itemType="CMloPortalDef">{ports}</portals><entitySets itemType="CMloEntitySet"/><timeCycleModifiers itemType="CMloTimeCycleModifier"/></Item>')
(tmp / 'nz_salon_props.ytyp.xml').write_text(re.sub(r'(?s)<archetypes>.*</archetypes>', lambda _: f'<archetypes>\n{arch}  </archetypes>', ytyp))

# Collision: triangles whose material carries the room number. That is how the game knows which room you are in.
OWN = json.loads((HERE / 'attached/collision.json').read_text())   # the studio's own, with the openings cut
keys = sorted({(b['m'], b['r']) for b in M['boxes'] + OWN}); verts, polys = [], ''
QUADS = [(0, 3, 2, 1), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)]
for b in M['boxes']:
    (x0, y0, z0), (x1, y1, z1) = b['a'], b['b']; k = len(verts); m = keys.index((b['m'], b['r']))
    verts += [(x0, y0, z0), (x1, y0, z0), (x1, y1, z0), (x0, y1, z0), (x0, y0, z1), (x1, y0, z1), (x1, y1, z1), (x0, y1, z1)]
    for q in QUADS: polys += ''.join(f'<Triangle m="{m}" v1="{k + a}" v2="{k + c}" v3="{k + d}" f1="0" f2="0" f3="0"/>' for a, c, d in ((q[0], q[1], q[2]), (q[0], q[2], q[3])))
for t in OWN: k = len(verts); verts += [tuple(p) for p in t['v']]; polys += f'<Triangle m="{keys.index((t["m"], t["r"]))}" v1="{k}" v2="{k + 1}" v3="{k + 2}" f1="0" f2="0" f3="0"/>'
V = np.array(verts); lo, hi = V.min(0), V.max(0); ctr = (lo + hi) / 2
glass = lambda m: 'FLAG_SEE_THROUGH' if m == 113 else 'NONE'
mats = ''.join(f'<Item><Type value="{m}"/><ProceduralID value="0"/><RoomID value="{r}"/><PedDensity value="0"/><Flags>{glass(m)}</Flags><MaterialColourIndex value="0"/><Unk value="0"/></Item>' for m, r in keys)
rel = '\n'.join(', '.join(f6(k) for k in v - ctr) for v in V)
(tmp / f'{NAME}.ybn.xml').write_text(f'<?xml version="1.0" encoding="UTF-8"?>\n<BoundsFile><Bounds type="Composite">{common(lo, hi, 0, 1, 0)}<Children><Item type="GeometryBVH">{common(lo, hi, .04, 1, 0)}'
    f'<CompositeTransform>\n1 0 0 0\n0 1 0 0\n0 0 1 0\n0 0 0 1\n</CompositeTransform><CompositeFlags1>{F1}</CompositeFlags1><CompositeFlags2>{F2}</CompositeFlags2><GeometryCenter {v3(ctr)}/><UnkFloat1 value="0"/><UnkFloat2 value="0"/>'
    f'<Materials>{mats}</Materials><Vertices>\n{rel}\n</Vertices><Polygons>{polys}</Polygons></Item></Children></Bounds></BoundsFile>')

# Map placement
def world(x, y, z): a = math.radians(place['w']); return (place['x'] + x * math.cos(a) - y * math.sin(a), place['y'] + x * math.sin(a) + y * math.cos(a), place['z'] + z)
el, eh = A(M['rooms'][0]['lo']), A(M['rooms'][0]['hi'])
cs = np.array([world(x, y, z) for x in (el[0], eh[0]) for y in (el[1], eh[1]) for z in (el[2], eh[2])]); lo, hi = cs.min(0), cs.max(0)
mlo = f'<groupId value="0"/><floorId value="0"/><defaultEntitySets/><numExitPortals value="{sum(p["b"] == 0 for p in M["portals"])}"/><MLOInstflags value="0"/>'
(tmp / 'nz_salon_mlo.ymap.xml').write_text(f'<?xml version="1.0" encoding="UTF-8"?>\n<CMapData><name>nz_salon_mlo</name><parent/><flags value="0"/><contentFlags value="73"/><streamingExtentsMin {v3(lo - 200)}/><streamingExtentsMax {v3(hi + 200)}/><entitiesExtentsMin {v3(lo)}/><entitiesExtentsMax {v3(hi)}/>'
    f'<entities>{entity("CMloInstanceDef", NAME, world(0, 0, 0), place["w"], mlo, 1572872)}</entities><containerLods itemType="rage__fwContainerLodDef"/><boxOccluders itemType="BoxOccluder"/><occludeModels itemType="OccludeModel"/><physicsDictionaries><Item>{NAME}</Item></physicsDictionaries>'
    '<timeCycleModifiers itemType="CTimeCycleModifier"/><carGenerators itemType="CCarGen"/><block><version value="0"/><flags value="0"/><name>nz_salon_mlo</name><exportedBy/><owner/><time/></block></CMapData>')
cs = np.array([world(x, y, z) for x in (OUTBOX[0][0], OUTBOX[1][0]) for y in (OUTBOX[0][1], OUTBOX[1][1]) for z in (OUTBOX[0][2], OUTBOX[1][2])]); lo, hi = cs.min(0), cs.max(0)
(tmp / 'nz_salon_front.ymap.xml').write_text(f'<?xml version="1.0" encoding="UTF-8"?>\n<CMapData><name>nz_salon_front</name><parent/><flags value="0"/><contentFlags value="1"/><streamingExtentsMin {v3(lo - 200)}/><streamingExtentsMax {v3(hi + 200)}/><entitiesExtentsMin {v3(lo)}/><entitiesExtentsMax {v3(hi)}/>'
    f'<entities>{entity("CEntityDef", "nz_salon_front", world(0, 0, 0), place["w"])}</entities><containerLods itemType="rage__fwContainerLodDef"/><boxOccluders itemType="BoxOccluder"/><occludeModels itemType="OccludeModel"/><physicsDictionaries/>'
    '<timeCycleModifiers itemType="CTimeCycleModifier"/><carGenerators itemType="CCarGen"/><block><version value="0"/><flags value="0"/><name>nz_salon_front</name><exportedBy/><owner/><time/></block></CMapData>')
(tmp / 'expect_front.txt').write_text(' '.join(['nz_salon_front', *map(f6, world(0, 0, 0)), f6(place['w'])]))
(tmp / 'expect_portals.txt').write_text('\n'.join(' '.join(f6(k) for c in p['c'] for k in c) for p in M['portals']))
# What cwbuild must find when it loads the map: name, world position and heading of every piece
(tmp / 'expect.txt').write_text('\n'.join(' '.join([f['name'], *map(f6, world(f['x'], f['y'], f['z'])), f6((f['w'] + place['w']) % 360)]) for f in things))
# The interior manifest: tells the game which collision belongs to the interior
(tmp / '_manifest.ymf.xml').write_text(f'''<?xml version="1.0" encoding="UTF-8"?>
<CPackFileMetaData><MapDataGroups itemType="CMapDataGroup"/><HDTxdBindingArray itemType="CHDTxdAssetBinding"/><imapDependencies itemType="CImapDependency"/>
<imapDependencies_2 itemType="CImapDependencies"><Item><imapName>nz_salon_mlo</imapName><manifestFlags>INTERIOR_DATA</manifestFlags><itypDepArray><Item>nz_salon_props</Item></itypDepArray></Item><Item><imapName>nz_salon_front</imapName><manifestFlags/><itypDepArray><Item>nz_salon_props</Item></itypDepArray></Item></imapDependencies_2>
<itypDependencies_2 itemType="CItypDependencies"/><Interiors itemType="CInteriorBoundsFiles"><Item><Name>{NAME}</Name><Bounds><Item>{NAME}</Item></Bounds></Item></Interiors></CPackFileMetaData>''')

# Every station, shelf slot and camera in world coordinates, straight into config/salons.lua
def wp(p): x, y, z = world(p['x'], p['y'], p['z']); return dict(x=x, y=y, z=z, w=(p['w'] + place['w']) % 360)
def lua(v):
    if isinstance(v, list): return '{ ' + ', '.join(map(lua, v)) + ' }'
    return '{{ x = {x:.3f}, y = {y:.3f}, z = {z:.3f}, w = {w:.2f} }}'.format(**wp(v))
vec = lambda v: '{{ x = {:.3f}, y = {:.3f}, z = {:.3f} }}'.format(*world(*v))
KEY = 'davis'; GONE = ('retail', 'beds', 'suiteDoor', 'booth')   # built into the room, but not stations
L = {k: v for k, v in M['layout'].items() if k not in GONE}; out = f'Config.Salons.{KEY}.layout = {{\n' + ''.join(f'    {k} = ' + (lua(v) if not isinstance(v, list) else '{\n' + ''.join(f'        {lua(p)},\n' for p in v) + '    }') + ',\n' for k, v in L.items() if k not in ('slots', 'cameras'))
out += '    -- where each bottle stands, in the order of Config.Dyes and Config.Polishes\n    slots = {\n' + ''.join(f'        {k} = {{\n' + ''.join(f'            {lua(p)},\n' for p in L['slots'][k]) + '        },\n' for k in ('dye', 'polish')) + '    },\n'
out += '    cameras = {\n' + ''.join(f"        {k} = {{ pos = {vec(v['pos'])}, look = {vec(v['look'])} }},\n" for k, v in L['cameras'].items() if k not in GONE) + '    },\n'
out += '    -- display pieces that are never used up\n    decor = {\n' + ''.join(f"        {{ model = 'nz_salon_retail_{i:02d}', at = {lua(p)} }},\n" for i, p in enumerate(L['slots']['retail'])) + '    },\n}\n'
rl = lambda r: f"{{ name = '{r['name']}', x0 = {r['lo'][0]:g}, y0 = {r['lo'][1]:g}, x1 = {r['hi'][0]:g}, y1 = {r['hi'][1]:g} }}"
out += f'-- Rooms of the interior, measured from the door\nConfig.Salons.{KEY}.mlo.rooms = {{\n' + ''.join(f'    {rl(r)},\n' for r in M['rooms'][1:][::-1]) + '}\n'
cf = HERE.parent / 'nayzeee-salon/config/salons.lua'; t = cf.read_text(); a, b = '-- >>> written by art/compile.py\n', '-- <<< end of generated layout\n'
assert a in t and b in t; cf.write_text(t[:t.index(a) + len(a)] + out + t[t.index(b):])
# The same numbers as a readable map
row = lambda n, p: '| {} | {:.3f} | {:.3f} | {:.3f} | {:.2f} |\n'.format(n, *(wp(p)[k] for k in 'xyzw'))
NAMES = dict(entrance='Shop door', door='Door sign', hall='Client route', reception='Reception', chairs='Styling chair', basins='Wash basin', desks='Manicure desk', colourShelf='Colour bar', polishWall='Polish wall', kiosk='Nail machine', rack='Stock rack', bin='Bin', dock='Vacuum dock', waiting='Waiting seat', dropBox='Delivery drop point', clientSpawn='Walk-ins appear', clientExit='Walk-ins leave', truckSpawn='Truck appears', truckStop='Truck parks', truckExit='Truck leaves')
md = '# Coordinate map\n\nWritten by `compile.py`. The same values are in `config/salons.lua`, which is what the script reads.\n\n| Station | X | Y | Z (floor) | Heading |\n|---|---|---|---|---|\n'
for k, n in NAMES.items(): md += ''.join(row(f'{n} {i + 1}', p) for i, p in enumerate(L[k])) if isinstance(L[k], list) else row(n, L[k])
md += '\n## Shelf slots\n\n| Slot | X | Y | Z | Heading |\n|---|---|---|---|---|\n' + ''.join(row(f'{k.capitalize()} {i + 1}', p) for k, v in L['slots'].items() if k != 'retail' for i, p in enumerate(v))
md += '\n## Cameras\n\n| Camera | Position | Looks at |\n|---|---|---|\n' + ''.join('| {} | {:.3f}, {:.3f}, {:.3f} | {:.3f}, {:.3f}, {:.3f} |\n'.format(k.capitalize(), *world(*v['pos']), *world(*v['look'])) for k, v in L['cameras'].items() if k not in GONE)
md += '\nThe manicure, basin, haircut and reveal cameras follow the client\'s hands or head, so they have no fixed position.\n\n## Rooms and portals\n\n| Room | Size (m) | Portals |\n|---|---|---|\n' + ''.join('| `{}` | {:.1f} x {:.1f} x {:.1f} | {} |\n'.format(r['name'], *(r['hi'][k] - r['lo'][k] for k in range(3)), sum(i in (p['a'], p['b']) for p in M['portals'])) for i, r in enumerate(M['rooms']))
(HERE / 'COORDINATES.md').write_text(md)
for d, names in DICTS.items():
    ytd, total = '', 0
    for n in sorted(names):
        f = TEX / f'{n}.dds'; h = f.read_bytes()[:128]; w, m, cc = struct.unpack('<I', h[16:20])[0], struct.unpack('<I', h[28:32])[0], h[84:88]; total += f.stat().st_size
        fmt = {b'DXT1': 'D3DFMT_DXT1', b'DXT5': 'D3DFMT_DXT5'}.get(cc, 'D3DFMT_A8R8G8B8'); kind = 'NORMAL' if n.endswith('_n') else 'SPECULAR' if n.endswith('_s') else 'DIFFUSE'
        ytd += f'<Item><Name>{n}</Name><Unk32 value="0"/><Usage>{kind}</Usage><UsageFlags>UNK24</UsageFlags><ExtraFlags value="0"/><Width value="{w}"/><Height value="{w}"/><MipLevels value="{m}"/><Format>{fmt}</Format><FileName>{f.name}</FileName></Item>\n'
    print(f'{d}: {len(names)} textures, {total / 2 ** 20:.1f} MB in memory'); assert total < 16 * 2 ** 20, f'{d} is over 16 MB, which FiveM may refuse to stream'
    (tmp / f'{d}.ytd.xml').write_text(f'<?xml version="1.0" encoding="UTF-8"?>\n<TextureDictionary>\n{ytd}</TextureDictionary>')
print('wrote', made, 'models')
for f in OUT.rglob('nz_salon_*'):
    if f.is_file(): f.unlink()
# The attached MLO's own map files (shopfront opening, collision and occlusion around it)
own = HERE / 'attached'; dst = OUT / 'attached'
mapfiles = [f for f in own.iterdir() if f.suffix in ('.ybn', '.ymap', '.ydr')]; dst.mkdir(exist_ok=True); [shutil.copy(f, dst) for f in mapfiles]; print('copied', len(mapfiles), 'map files of the original studio')
r = subprocess.run(['dotnet', 'run', '-c', 'Release', '--project', str(HERE / 'cwbuild'), '--', str(tmp), str(TEX), str(OUT)])
shutil.rmtree(tmp); sys.exit(r.returncode)
