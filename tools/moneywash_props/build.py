#!/usr/bin/env python3
"""Builds the nayzeee-cryptomining props: textures, CodeWalker XML (3 LODs, bones, box collision),
ytyp archetypes, preview JSON and shared/props.lua.

    pip install numpy pillow
    python3 build.py --out <folder>            everything
    python3 build.py --out <folder> --no-tex   geometry only (textures already built)

Convert <folder>/xml to binaries with ../cwtool or CodeWalker, see README.md."""
import argparse
import json
import math
import os
from concurrent.futures import ProcessPoolExecutor

import numpy as np

import boardtex
import props
import washtex  # noqa: F401
import wash  # noqa: F401
import textures
from meshlib import Builder

f6 = lambda v: '0' if abs(v) < 5e-7 else ('%.6f' % v).rstrip('0').rstrip('.')  # noqa: E731
v3 = lambda v: 'x="%s" y="%s" z="%s"' % tuple(f6(float(q)) for q in v)  # noqa: E731


def bone_tag(name):
    h = 0
    for ch in name.upper():
        h = ((h << 4) + ord(ch)) & 0xFFFFFFFF
        x = h & 0xF0000000
        if x:
            h ^= x >> 24
        h &= ~x & 0xFFFFFFFF
    return h % 0xFE8F + 0x170


def shader_xml(mat):
    m = textures.MATS[mat]
    base = textures.P + m['tex']

    def tex(n, t):
        return f'<Item name="{n}" type="Texture"><Name>{t}</Name></Item>'

    def vec(n, *v):
        v = list(v) + [0] * (4 - len(v))
        return f'<Item name="{n}" type="Vector" x="{f6(v[0])}" y="{f6(v[1])}" z="{f6(v[2])}" w="{f6(v[3])}" />'
    if 'em' in m:
        p = [tex('DiffuseSampler', base + '_d'), vec('matMaterialColorScale', 1, 0, 0, 1), vec('HardAlphaBlend', 1), vec('useTessellation', 0),
             vec('emissiveMultiplier', m['em']), vec('globalAnimUV1', 0, 1, 0), vec('globalAnimUV0', 1, 0, 0)]
        name = 'emissivestrong_alpha' if 'alpha' in m else 'emissivestrong'
    else:
        p = [tex('DiffuseSampler', base + '_d'), tex('BumpSampler', textures.P + m.get('nrm', m['tex']) + '_n'), tex('SpecSampler', textures.P + m.get('nrm', m['tex']) + '_s'), vec('HardAlphaBlend', 1),
             vec('useTessellation', 0), vec('wetnessMultiplier', 0), vec('bumpiness', m['bump']), vec('specMapIntMask', 1, 0, 0),
             vec('specularIntensityMult', m['spec']), vec('specularFalloffMult', m['fall']), vec('specularFresnel', .85)]
        name = 'normal_spec_alpha' if 'alpha' in m else 'normal_spec'
    return f'<Item><Name>{name}</Name><FileName>{name}.sps</FileName><RenderBucket value="{int("alpha" in m)}" /><Parameters>{"".join(p)}</Parameters></Item>'


def geometry_xml(mat, g, idx):
    P = np.asarray(g.p)
    em = 'em' in textures.MATS[mat]
    rows = []
    for p, n, uv, t, c in zip(g.p, g.n, g.uv, g.t, g.c):
        r = '%s %s %s   %s %s %s   %d %d %d %d   %s %s' % (*map(f6, p), *map(f6, n), *c, *map(f6, uv))
        rows.append(r if em else r + '   %s %s %s %s' % tuple(map(f6, t)))
    # weld: corners that agree in every value share one vertex, so neighbouring faces have no hairline gaps
    first, remap = {}, []
    for r in rows:
        remap.append(first.setdefault(r, len(first)))
    rows = list(first)
    index = [remap[k] for k in g.i]
    assert len(rows) < 65536, 'too many vertices for one geometry: ' + mat
    lay = '<Position /><Normal /><Colour0 /><TexCoord0 />' + ('' if em else '<Tangent />')
    return (f'<Item><ShaderIndex value="{idx}" /><BoundingBoxMin {v3(P.min(0))} w="0" /><BoundingBoxMax {v3(P.max(0))} w="0" />'
            f'<VertexBuffer><Flags value="0" /><Layout type="GTAV1">{lay}</Layout><Data>\n' + '\n'.join(rows) + '\n</Data></VertexBuffer>'
            f'<IndexBuffer><Data>{" ".join(map(str, index))}</Data></IndexBuffer></Item>')


def skeleton_xml(name, bones):
    items = [(name, 0, -1, -1, (0, 0, 0), True)]
    n = len(bones)
    for i, (b, pos) in enumerate(bones.items()):
        items.append((b, bone_tag(b), 0, i + 2 if i + 1 < n else -1, pos, False))
    tags = [q[1] for q in items]
    assert len(set(tags)) == len(tags), 'bone tag clash in ' + name
    out = []
    for i, (b, tag, par, sib, pos, root) in enumerate(items):
        out.append(f'<Item><Name>{b}</Name><Tag value="{tag}" /><Index value="{i}" /><ParentIndex value="{par}" /><SiblingIndex value="{sib}" />'
                   f'<Flags>{"Unk0" if root else "None"}</Flags><Translation {v3(pos)} /><Rotation x="0" y="0" z="0" w="1" /><Scale x="1" y="1" z="1" />'
                   f'<TransformUnk x="0" y="4" z="-3" w="0" /></Item>')
    return ('<Skeleton><Unknown1C value="16777216" /><Unknown50 value="567032952" /><Unknown54 value="2134582703" /><Unknown58 value="2503907467" />'
            f'<Bones>{"".join(out)}</Bones></Skeleton>')


def bake(lods, ground, wall, room=0):
    """Ambient occlusion per vertex, written into the vertex colour: red dims daylight, green dims lamps.
    Corners, gaps and undersides get darker, the way real objects look. Needs trimesh and embreex."""
    from trimesh import Trimesh
    from trimesh.ray.ray_pyembree import RayMeshIntersector
    solid = [(np.asarray(g.p), np.asarray(g.i).reshape(-1, 3)) for m, g in lods[0].items() if 'alpha' not in textures.MATS[m]]
    if not solid:
        return
    V, F, n = [], [], 0
    for p, i in solid:
        V.append(p)
        F.append(i + n)
        n += len(p)
    V, F = np.concatenate(V), np.concatenate(F)
    size = float(np.linalg.norm(V.max(0) - V.min(0)))
    for k, on in ((0, ground), (1, wall)):
        if on:                                    # the floor below, or the wall behind
            z = V[:, 2].min() - .0008 if k == 0 else V[:, 1].max() + .0008
            q = np.array([(-9, -9, z), (9, -9, z), (9, 9, z), (-9, 9, z)] if k == 0 else [(-9, z, -9), (9, z, -9), (9, z, 9), (-9, z, 9)], float)
            F = np.concatenate([F, np.array([(0, 1, 2), (0, 2, 3)]) + len(V)])
            V = np.concatenate([V, q])
    ray = RayMeshIntersector(Trimesh(V, F, process=False))
    k = np.arange(40) + .5
    z, a = np.sqrt(1 - k / 40), k * math.pi * (1 + 5 ** .5)
    H = np.stack([np.cos(a) * np.sqrt(1 - z * z), np.sin(a) * np.sqrt(1 - z * z), z], -1)      # cosine weighted
    reach = room or min(.45, max(.02, size * .45))
    for geo in lods:
        for m, g in geo.items():
            if 'em' in textures.MATS[m] or 'alpha' in textures.MATS[m] or not g.p:
                continue
            P, N = np.asarray(g.p), np.asarray(g.n)
            key = np.round(np.concatenate([P * 2000, N * 20], 1)).astype(np.int64)
            _, first, back = np.unique(key, axis=0, return_index=True, return_inverse=True)
            P, N = P[first], N[first]
            t = np.where(np.abs(N[:, 2:]) < .9, (0, 0, 1.0), (1.0, 0, 0))
            u = np.cross(N, t)
            u /= np.linalg.norm(u, axis=1, keepdims=True)
            v = np.cross(N, u)
            D = (H[None, :, :1] * u[:, None] + H[None, :, 1:2] * v[:, None] + H[None, :, 2:] * N[:, None]).reshape(-1, 3)
            O = np.repeat(P + N * max(.0006, size * .0006), len(H), 0)
            tri, idx, loc = ray.intersects_id(O, D, return_locations=True, multiple_hits=False)
            occ = np.zeros(len(O))
            occ[idx] = np.clip(1 - np.linalg.norm(loc - O[idx], axis=1) / reach, 0, 1)
            open_ = 1 - occ.reshape(len(P), -1).mean(1)
            val = np.clip(.22 + .82 * open_ ** 1.25, .22, 1)[np.ravel(back)]
            g.c = [(int(255 * q),) * 2 + (255, 255) if c == (255, 255, 255, 255) else (int(140 * q), int(255 * q), 255, 255) if room else c for q, c in zip(val, g.c)]


textures.ATLAS.update(boardtex.UV3)
textures.ATLAS['code'] = (.004, .004, .996, .996)
F1 = 'MAP_WEAPON, MAP_DYNAMIC, MAP_ANIMAL, MAP_COVER, MAP_VEHICLE'
F2 = ('VEHICLE_NOT_BVH, VEHICLE_BVH, PED, RAGDOLL, ANIMAL, ANIMAL_RAGDOLL, OBJECT, PLANT, PROJECTILE, EXPLOSION, FORKLIFT_FORKS, '
      'TEST_WEAPON, TEST_CAMERA, TEST_AI, TEST_SCRIPT, TEST_VEHICLE_WHEEL, GLASS')


def bound_fields(mn, mx, margin, vol, inertia, mat):
    c = (mn + mx) / 2
    return (f'<BoxMin {v3(mn)} /><BoxMax {v3(mx)} /><BoxCenter {v3(c)} /><SphereCenter {v3(c)} /><SphereRadius value="{f6(np.linalg.norm(mx - c))}" />'
            f'<Margin value="{f6(margin)}" /><Volume value="{vol:.9f}" /><Inertia {v3(inertia)} /><MaterialIndex value="{mat}" /><MaterialColourIndex value="0" />'
            '<ProceduralID value="0" /><RoomID value="0" /><PedDensity value="0" /><UnkFlags value="0" /><PolyFlags value="0" /><UnkType value="1" />')


def bounds_xml(boxes, mat):
    B = [(np.subtract(c, np.multiply(s, .5)), np.add(c, np.multiply(s, .5))) for c, s in boxes]
    mn, mx = np.min([b[0] for b in B], 0), np.max([b[1] for b in B], 0)
    kids, tot = [], 0
    ine = lambda e: ((e[1] ** 2 + e[2] ** 2) / 12, (e[0] ** 2 + e[2] ** 2) / 12, (e[0] ** 2 + e[1] ** 2) / 12)  # noqa: E731
    for a, b in B:
        e = b - a
        vol = float(np.prod(e))
        tot += vol
        kids.append(f'<Item type="Box">{bound_fields(a, b, min(.04, e.min() / 8), vol, ine(e), mat)}<CompositeTransform>\n1 0 0 0\n0 1 0 0\n0 0 1 0\n0 0 0 1\n</CompositeTransform>'
                    f'<CompositeFlags1>{F1}</CompositeFlags1><CompositeFlags2>{F2}</CompositeFlags2></Item>')
    return f'<Bounds type="Composite">{bound_fields(mn, mx, 0, tot, ine(mx - mn), 0)}<Children>{"".join(kids)}</Children></Bounds>'


def lights_xml(pts):
    out = []
    for d in pts:
        p, c = d['p'], d.get('c', (236, 244, 246))
        z = lambda n, v=0: f'<{n} value="{v}" />'  # noqa: E731
        out.append(f'<Item><Position {v3(p)} /><Colour r="{c[0]}" g="{c[1]}" b="{c[2]}" />{z("Flashiness")}{z("Intensity", d["i"])}{z("Flags")}{z("BoneId")}<Type>Point</Type>'
                   f'{z("GroupId")}{z("TimeFlags", 16777215)}{z("Falloff", d["r"])}{z("FalloffExponent", 6)}<CullingPlaneNormal x="0" y="0" z="0" />{z("CullingPlaneOffset")}'
                   f'{z("Unknown45")}{z("Unknown46")}{z("VolumeIntensity")}{z("VolumeSizeScale", 1)}<VolumeOuterColour r="255" g="255" b="255" />{z("LightHash")}'
                   f'{z("VolumeOuterIntensity")}{z("CoronaSize")}{z("VolumeOuterExponent", 1)}{z("LightFadeDistance")}{z("ShadowBlur")}{z("ShadowFadeDistance")}'
                   f'{z("SpecularFadeDistance")}{z("VolumetricFadeDistance")}{z("ShadowNearClip", 0.01)}{z("CoronaIntensity")}{z("CoronaZBias", 0.1)}'
                   f'<Direction x="0" y="0" z="-1" /><Tangent x="1" y="0" z="0" />{z("ConeInnerAngle", 5)}{z("ConeOuterAngle", 60)}<Extent x="1" y="1" z="1" /><ProjectedTextureHash /></Item>')
    return f'<Lights>{"".join(out)}</Lights>'


def make(job):
    name, out = job
    d = props.P[name]
    lods = []
    for lod in range(3):
        b = Builder(lod, textures.MATS, textures.ATLAS)
        b.sub, b.cap = d['sub'], 48 if d['lod'] >= 300 else 24
        d['fn'](b)
        lods.append(b.geo)
    room = d['lod'] >= 300
    if room:
        lods = lods[:1]
    bake(lods, d['ground'], d['wall'], 1.1 if room else 0)
    mats = []
    for g in lods:
        for m in g:
            if m not in mats:
                mats.append(m)
    pts = np.concatenate([np.asarray(g.p) for g in lods[0].values()])
    mn, mx = pts.min(0), pts.max(0)
    c = (mn + mx) / 2
    r = float(np.linalg.norm(pts - c, axis=1).max())
    size = float((mx - mn).max())
    hi = min(d['lod'] * .4, max(6, size * 11))
    dist = (hi, max(hi * 2.2, d['lod'] * .6), d['lod'] * 1.2) if d['lod'] < 300 else (300, 300, 300)
    use = lods if d['lod'] < 300 else lods[:1]
    models = ''
    for tag, geo in zip(('High', 'Medium', 'Low'), use):
        gs = ''.join(geometry_xml(m, g, mats.index(m)) for m, g in geo.items())
        models += (f'<DrawableModels{tag}><Item><RenderMask value="255" /><Flags value="0" /><HasSkin value="0" /><BoneIndex value="0" /><Unknown1 value="0" />'
                   f'<Geometries>{gs}</Geometries></Item></DrawableModels{tag}>')
    n = len(use)
    xml = (f'<?xml version="1.0" encoding="UTF-8"?>\n<Drawable><Name>{name}</Name><BoundingSphereCenter {v3(c)} /><BoundingSphereRadius value="{f6(r)}" />'
           f'<BoundingBoxMin {v3(mn)} /><BoundingBoxMax {v3(mx)} /><LodDistHigh value="{f6(dist[0])}" /><LodDistMed value="{f6(dist[1])}" /><LodDistLow value="{f6(dist[2])}" />'
           f'<LodDistVlow value="{f6(dist[2])}" /><FlagsHigh value="1" /><FlagsMed value="{int(n > 1)}" /><FlagsLow value="{int(n > 2)}" /><FlagsVlow value="0" />'
           f'<ShaderGroup><Shaders>{"".join(shader_xml(m) for m in mats)}</Shaders></ShaderGroup>'
           + (skeleton_xml(name, d['bones']) if d['bones'] else '') + models
           + (bounds_xml(d['boxes'], d['mat']) if d['boxes'] else '') + (lights_xml(d['lights']) if d['lights'] else '') + '</Drawable>\n')
    with open(os.path.join(out, 'xml', name + '.ydr.xml'), 'w') as f:
        f.write(xml)
    # preview: high + a lod check
    pv = {'name': name, 'min': mn.tolist(), 'max': mx.tolist(), 'lights': d['lights'], 'lods': []}
    for geo in (lods * 3)[:3]:
        pv['lods'].append([dict(mat=m, tex=textures.MATS[m]['tex'], nrm=textures.MATS[m].get('nrm', textures.MATS[m]['tex']), em=textures.MATS[m].get('em', 0), al=int('alpha' in textures.MATS[m]), p=np.round(g.p, 5).ravel().tolist(), n=np.round(g.n, 4).ravel().tolist(),
                                uv=np.round(g.uv, 5).ravel().tolist(), t=np.round(g.t, 4).ravel().tolist(), c=[q[0] for q in g.c], i=g.i) for m, g in geo.items()])
    with open(os.path.join(out, 'preview', name + '.json'), 'w') as f:
        json.dump(pv, f)
    tris = [sum(len(g.i) for g in geo.values()) // 3 for geo in (lods * 3)[:3]]
    return name, mn.tolist(), mx.tolist(), c.tolist(), r, tris


def ytyp_xml(name, items):
    rows = []
    for n, mn, mx, c, r, _ in items:
        d = props.P[n]
        phys = n if d['boxes'] else ''        # collision is embedded in the drawable
        rows.append(f'<Item type="CBaseArchetypeDef"><lodDist value="{d["lod"]}" /><flags value="32" /><specialAttribute value="0" /><bbMin {v3(mn)} /><bbMax {v3(mx)} />'
                    f'<bsCentre {v3(c)} /><bsRadius value="{f6(r)}" /><hdTextureDist value="{f6(min(20, d["lod"] * .4))}" /><name>{n}</name><textureDictionary>{d["txd"]}</textureDictionary>'
                    f'<clipDictionary /><drawableDictionary /><physicsDictionary>{phys}</physicsDictionary><assetType>ASSET_TYPE_DRAWABLE</assetType><assetName>{n}</assetName><extensions /></Item>')
    return ('<?xml version="1.0" encoding="UTF-8"?>\n<CMapTypes><extensions /><archetypes>' + '\n'.join(rows) +
            f'</archetypes><name>{name}</name><dependencies /><compositeEntityTypes /></CMapTypes>\n')


def ytd_xml(items):
    out = []
    for n, usage, w, h, mips, fmt in items:
        out.append(f'<Item><Name>{n}</Name><Unk32 value="0" /><Usage>{usage}</Usage><UsageFlags>UNK24</UsageFlags><ExtraFlags value="0" /><Width value="{w}" /><Height value="{h}" />'
                   f'<MipLevels value="{mips}" /><Format>D3DFMT_{fmt}</Format><FileName>{n}.dds</FileName></Item>')
    return '<?xml version="1.0" encoding="UTF-8"?>\n<TextureDictionary>' + '\n'.join(out) + '</TextureDictionary>\n'


def frame_boxes(g):
    """Solid parts of a rack that can stand between the camera and a seat: (centre, size)."""
    p = props
    H, hx, hy, w = p.rack_height(g), p.RACK_W / 2 - p.POST / 2, p.RACK_D / 2 - p.POST / 2, p.POST
    n = p.RACK_TIERS[g]
    out = [((sx * hx, sy * hy, H / 2), (w, w, H)) for sx in (-1, 1) for sy in (-1, 1)]
    levels = [p.FOOT + w / 2 + .005] + [p.BAY - w / 2 + t * p.TIER for t in range(n)] + [H - w / 2]
    for z in levels:
        out += [((0, sy * hy, z), (p.RACK_W, w, w)) for sy in (-1, 1)] + [((sx * hx, 0, z), (w, p.RACK_D, w)) for sx in (-1, 1)]
    out += [((sx * hx, 0, (levels[0] + levels[1]) / 2), (.006, p.RACK_D, levels[1] - levels[0])) for sx in (-1, 1)]
    for t in range(n):
        z = p.BAY + t * p.TIER
        out += [((0, y, z + .001), (p.RACK_W - .08, .024, .020)) for y in (-.145, .065)] + [((0, -.045, z + .001), (p.RACK_W - .08, .05, .006))]
    return out


def tank_boxes():
    W, D, H = 1.70, .78, 1.04
    return [((0, D / 2 - .02, .55), (W, .04, H)), ((-W / 2 + .02, 0, .55), (.04, D, H)), ((W / 2 - .02, 0, .55), (.04, D, H)), ((0, -D / 2 + .02, .17), (W, .04, .17)), ((0, -D / 2 + .02, H - .045), (W, .05, .11)),
            ((-W / 2 + .05, -D / 2 + .02, .55), (.10, .04, H)), ((W / 2 - .05, -D / 2 + .02, .55), (.10, .04, H)), ((0, -.02, .433), (W - .08, .05, .02)), ((0, -.15, .395), (W - .08, .022, .022)), ((0, .13, .395), (W - .08, .022, .022))]


def laptop_screen():
    from meshlib import rot
    R = rot(rx=-18)                       # same hinge as in props.laptop
    c = np.array((0, .245 / 2 - .004, .016 + .004)) + R @ np.array((0, -.0020, .120))
    return c, R @ np.array((0, -1.0, 0))


def lua_props(res):
    """shared/props.lua: sizes and seats, generated so scripts and models never disagree."""
    n3 = lambda v: '{ %s, %s, %s }' % tuple(f6(float(q)) for q in v)  # noqa: E731
    L = ['--[[', '    nayzeee-cryptomining - prop model mapping (GENERATED by tools/cryptomining_props/build.py)', '',
         '    Props.Size    footprint of every placeable or mountable model: width (x), depth (y), height (z)',
         '    Props.Mounts  seats on the racks, in rack space. The same seats exist as bones on the models',
         "                  (mb_slot, psu_slot_1, psu_slot_2, cool_slot, gpu_slot_01.., screw_01.., cpu_slot, ram_slot, m2_slot,",
         "                  cooler_slot, latch_slot, lever_slot, clip_slot_1, clip_slot_2)",
         '    To use your own models change the names in shared/catalog.lua and the numbers here.', ']]', '', 'Props = {}', '', 'Props.Size = {']
    for n, mn, mx, *_ in res:
        s = np.subtract(mx, mn)
        if n.startswith('nz_rack_') and n[8:].isdigit():
            s = (props.RACK_W, props.RACK_D, props.rack_height(int(n[8:])))
        elif n.startswith('nz_generator_'):
            s = props.GENS[n[13:]]
        elif n.startswith('nz_aircon_'):
            s = props.AIRCON[n[10:].replace('_on', '')]
        elif n.replace('_on', '') in props.gear.GEAR:
            s = props.gear.GEAR[n.replace('_on', '')]
        elif n == 'nz_storage_crate':
            s = (.92, .60, .56)
        L.append(f'    {n} = {n3(s)},')
    L += ['}', '', 'Props.Mounts = {']
    for g, b in [('nz_rack_%d' % g, props.rack_bones(g)) for g in (10, 20, 30)] + [('nz_tank_12', props.gear.tank_bones())]:
        L.append(f'    {g} = {{')
        L += [f'        {k} = {n3(v)},' for k, v in b.items()]
        L.append('    },')
    L += ['}', '', '-- what can stand between the camera and a seat: centre x, y, z, size x, y, z', 'Props.Frame = {']
    for n, bx in [('nz_rack_%d' % g, frame_boxes(g)) for g in (10, 20, 30)] + [('nz_tank_12', tank_boxes())]:
        L.append('    %s = { %s },' % (n, ', '.join('{ %s }' % ', '.join(f6(float(v)) for v in (*c, *s)) for c, s in bx)))
    L += ['}', '', '-- screws that hold a part down: relative to that part\'s own seat', 'Props.Screws = {',
          '    mobo = { %s },' % ', '.join(n3((x, y, props.SCREW_Z)) for x, y in props.SCREWS),
          '    m2 = { %s },' % n3((.0405, 0, .0010)),
          '    psu = { %s },' % ', '.join(n3(v) for v in props.PSU_SCREWS),
          '    cooler = { %s },' % ', '.join(n3((sx * props.COOLER_ARM, sy * props.COOLER_ARM, .0076)) for sx, sy in ((-1, -1), (1, 1), (1, -1), (-1, 1))),
          '    cooling = { %s },' % ', '.join(n3(v) for v in props.COOL_SCREWS), '}', '',
          '-- which way the screw head looks: up for boards, towards the player for the front flanges',
          "Props.ScrewAxis = { mobo = 'up', m2 = 'up', cooler = 'up', psu = 'front', cooling = 'front' }", '',
          '-- equipment that hangs on a wall, and at which height', 'Props.Wall = { %s }' % ', '.join(f'{k} = {f6(v)}' for k, v in props.gear.WALL.items()), '',
          '-- moving parts of the breaker panel, relative to the box', 'Props.Breaker = {', '    z = %s, door = %s, lever = %s,' % (f6(props.gear.BREAKER['z']), n3(props.gear.BREAKER['door']), n3(props.gear.BREAKER['lever'])),
          '    toggles = { %s },' % ', '.join(n3(v) for v in props.gear.BREAKER['toggles']), '    leds = { %s },' % ', '.join(n3(props.gear.LED(k)) for k in range(9)), '}', '',
          '-- how far the levers of the board open, in degrees', 'Props.RamGap = %s' % props.board.RAM_DX, 'Props.Open = { latch = %d, lever = %d, clips = %d }' % tuple(props.board.OPEN[k] for k in ('latch', 'lever', 'clips')), '',
          '-- laptop screen: centre, direction it looks to, width and height', 'Props.Laptop = { at = %s, normal = %s, w = .34, h = .204 }' % tuple(n3(v) for v in laptop_screen()), '']
    return '\n'.join(L)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--out', default='out')
    ap.add_argument('--no-tex', action='store_true')
    ap.add_argument('--only', default='')
    ap.add_argument('--tex', action='store_true', help='textures only')
    a = ap.parse_args()
    for s in ('xml', 'preview', 'png'):
        os.makedirs(os.path.join(a.out, s), exist_ok=True)
    if not a.no_tex:
        use = {}                       # every dictionary only holds what its own models need
        for n, d in [q for q in props.P.items() if q[0].startswith('nzmw_')]:
            mats = set()
            for lod in range(3):       # simpler models may use other materials than the close one
                b = Builder(lod, textures.MATS, textures.ATLAS)
                d['fn'](b)
                mats |= set(b.geo)
            names, maps = use.setdefault(d['txd'], (set(), set()))
            for m in sorted(mats):
                q = textures.MATS[m]
                names.add(q['tex'])
                if 'em' not in q:
                    maps.add(q.get('nrm', q['tex']))
        for txd, items in textures.build(a.out, use).items():
            with open(os.path.join(a.out, 'xml', txd + '.ytd.xml'), 'w') as f:
                f.write(ytd_xml(items))
    if a.tex:
        return
    names = [n for n in props.P if n.startswith('nzmw_') and (not a.only or a.only in n)]
    with ProcessPoolExecutor(4) as ex:
        res = list(ex.map(make, [(n, a.out) for n in names]))
    for n, mn, mx, c, r, tris in res:
        print('%-24s %5d %5d %5d tris   %s' % (n, *tris, ' x '.join('%.3f' % v for v in np.subtract(mx, mn))))
    if a.only:
        return
    main_, shells = [q for q in res if props.P[q[0]]['lod'] < 300], [q for q in res if props.P[q[0]]['lod'] >= 300]
    for name, items in (('nzmw_props', main_), ('nzmw_shells', shells)):
        with open(os.path.join(a.out, 'xml', name + '.ytyp.xml'), 'w') as f:
            f.write(ytyp_xml(name, items))
    json.dump({n: [round(float(v), 3) for v in np.subtract(mx, mn)] for n, mn, mx, *_ in res}, open(os.path.join(a.out, 'sizes.json'), 'w'))


if __name__ == '__main__':
    main()
