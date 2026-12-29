"""Reads the attached nail studio: its models, collision, portals and place in the world.

Everything is returned in the salon's own axes (origin in the middle of the shop
door, +Y into the shop), so it can be reworked next to new geometry. The files in
art/attached/studio are the author's and stay out of git.
"""
import math, pathlib, re, subprocess
import xml.etree.ElementTree as ET
import numpy as np

HERE = pathlib.Path(__file__).resolve().parent
SRC, XML = HERE / 'attached/studio', HERE / 'attached/xml'
ANCHOR, HEADING = np.array([225.0167, -1539.9755, 28.2885]), 127.98322631   # the same numbers as Config.MLO
if not SRC.is_dir(): raise SystemExit('art/attached/studio is missing: copy the original studio files there (see art/README.md)')
if not (XML / 'v_nailstu.ybn.xml').exists():
    subprocess.run(['dotnet', 'run', '-c', 'Release', '--project', str(HERE / 'cwbuild'), '--', 'unpack', str(SRC), str(XML)], check=True)

inst = ET.parse(XML / 'nailstu_mlo.ymap.xml').getroot().find('entities')[0]
POS = np.array([float(inst.find('position').get(k)) for k in 'xyz'])
assert abs(float(inst.find('rotation').get('w')) - 1) < 1e-4, 'the studio is expected without rotation'
_a = math.radians(HEADING); _R = np.array([[math.cos(_a), -math.sin(_a), 0], [math.sin(_a), math.cos(_a), 0], [0, 0, 1]])
def local(v): return (np.asarray(v, float) + POS - ANCHOR) @ _R

def pieces():
    """Every separate piece of the high-detail models: (file, texture, glowing, vertices, triangles)."""
    size = {'Position': 3, 'Normal': 3, 'Colour0': 4, 'TexCoord0': 2, 'Tangent': 4}
    for f in ('nailstu', 'nailstu_detail'):
        d = ET.parse(XML / f'{f}.ydr.xml').getroot(); shaders = []
        for s in d.find('ShaderGroup/Shaders'):
            tex = [p.findtext('Name') for p in s.find('Parameters') if p.get('type') == 'Texture']; shaders.append((tex[0] if tex else '', 'emissive' in s.findtext('Name')))
        for g in d.find('DrawableModelsHigh').iter('Item'):
            vb = g.find('VertexBuffer')
            if vb is None: continue
            rows = np.array([[float(x) for x in r.split()] for r in (vb.findtext('Data') or vb.findtext('Data2')).strip().split('\n')]); assert rows.shape[1] == sum(size[c.tag] for c in vb.find('Layout'))
            v = local(rows[:, :3]); t = np.array(g.findtext('IndexBuffer/Data').split(), int).reshape(-1, 3)
            keys = {}; same = np.array([keys.setdefault(tuple(p), len(keys)) for p in v.round(3)]); up = list(range(len(keys)))
            def top(a):
                while up[a] != a: up[a] = up[up[a]]; a = up[a]
                return a
            for a, b, c in same[t]: up[top(b)] = top(a); up[top(c)] = top(a)
            groups = {}
            for tri in t: groups.setdefault(top(same[tri[0]]), []).append(tri)
            tex, glow = shaders[int(g.find('ShaderIndex').get('value'))]
            uniq = np.zeros((len(keys), 3)); uniq[same] = v
            for ts in groups.values():
                ts = same[np.array(ts)]; ts = ts[(ts[:, 0] != ts[:, 1]) & (ts[:, 1] != ts[:, 2]) & (ts[:, 0] != ts[:, 2])]; use, ix = np.unique(ts, return_inverse=True)
                yield f, tex, glow, uniq[use], ix.reshape(-1, 3)

def collision():
    """(surface type, triangle corners) of the studio's own collision, untouched. The file holds several meshes."""
    out = []
    for g in ET.parse(XML / 'v_nailstu.ybn.xml').getroot().iter('Item'):
        if g.get('type') != 'GeometryBVH': continue
        c = np.array([float(g.find('GeometryCenter').get(k)) for k in 'xyz'])
        v = local(np.array([[float(x) for x in l.split(',')] for l in g.findtext('Vertices').strip().split('\n')]) + c); kinds = [int(m.find('Type').get('value')) for m in g.find('Materials')]
        assert all(p.tag == 'Triangle' for p in g.find('Polygons'))
        out += [(kinds[int(p.get('m'))] or 1, v[[int(p.get(f'v{i}')) for i in (1, 2, 3)]]) for p in g.find('Polygons')]
    return out

def portals():
    """Corners of the three shopfront portals, in the author's order. The middle one is the doorway."""
    out = []
    for p in ET.parse(XML / 'nailstu_ytyp.ytyp.xml').getroot().iter('portals'):
        for i in p: out.append([local([float(x) for x in c.text.split(',')[:3]]).round(4).tolist() for c in i.find('corners')])
    return sorted(out, key=lambda c: abs(sum(p[0] for p in c)))

def jenkins(s):
    h = 0
    for c in s.lower().encode(): h = (h + c) & 0xffffffff; h = (h + (h << 10)) & 0xffffffff; h ^= h >> 6
    h = (h + (h << 3)) & 0xffffffff; h ^= h >> 11; return (h + (h << 15)) & 0xffffffff
# The game props the author dressed the studio with
GAME = {jenkins(n): n for n in '''prop_till_02 apa_mp_h_lit_lamptable_14 apa_mp_h_acc_vase_flowers_04 prop_cs_nail_file prop_couch_lg_02 v_res_fa_mag_rumor v_res_fa_magtidy v_res_fa_candle01 v_res_fa_candle02 v_res_fa_candle03
prop_mug_04 v_res_fa_potcof v_res_fa_pottea prop_kettle_01 v_ret_hd_prod1_ v_ret_hd_prod2_ v_ret_hd_prod4_ ba_prop_club_water_bottle apa_mp_h_acc_fruitbowl_02 hei_heist_acc_flowers_01 prop_plant_int_03a prop_toilet_soap_04 apa_mp_h_din_chair_04 v_res_mm_audio v_res_tissues'''.split()}
def props():
    """Game props placed by the author: (name, x, y, z, heading), all upright."""
    for i in next(ET.parse(XML / 'nailstu_ytyp.ytyp.xml').getroot().iter('entities')):
        m = i.findtext('archetypeName'); m = GAME.get(int(m[5:], 16)) if m.startswith('hash_') else None
        if m: r = i.find('rotation'); p = local([float(i.find('position').get(k)) for k in 'xyz']); yield (m, *p.round(3).tolist(), round((-2 * math.degrees(math.atan2(float(r.get('z')), float(r.get('w')))) - HEADING) % 360, 1))
