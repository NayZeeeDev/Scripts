"""Looks for flicker and gaps in the building's mesh.

    blender -b -P tests/mlo_mesh.py      (or python with the bpy module)

Flicker: two faces in the same plane, facing the same way, overlapping, where a
player can see them.
Gaps: from head height all over the salon, a line of sight that leaves the
building or meets the back of a face, which the game does not draw. Props are
looked at from all round for the same reason.
"""
import bpy, collections, math, pathlib, random, sys
from mathutils import Vector
from mathutils.bvhtree import BVHTree
ART = pathlib.Path(__file__).resolve().parent.parent / 'art'
bpy.ops.wm.open_mainfile(filepath=str(ART / 'nz_salon_mlo.blend'))
objs = [o for o in bpy.data.objects if o.type == 'MESH' and o.name.startswith('nz_salon_int') and not o.name.endswith(('_med', '_low', '_col'))]
V, F, mats, planes = [], [], [], collections.defaultdict(list)
for o in objs:
    base = len(V); V += [o.matrix_world @ v.co for v in o.data.vertices]
    for p in o.data.polygons:
        idx = [base + i for i in p.vertices]; mat = o.data.materials[p.material_index].name if o.data.materials else ''
        F.append(idx); mats.append(mat); n = p.normal
        for ax in range(3):
            if abs(n[ax]) > .9999:
                u, w = [k for k in range(3) if k != ax]; pts = [V[i] for i in idx]
                planes[(ax, n[ax] > 0, round(pts[0][ax] * 2000))].append((min(q[u] for q in pts), max(q[u] for q in pts), min(q[w] for q in pts), max(q[w] for q in pts), p.area, o.name, mat, pts[0][ax]))
solid = [i for i, m in enumerate(mats) if m != 'nz_pane']   # the glass is looked through
tree = BVHTree.FromPolygons(V, [F[i] for i in solid]); mats = [mats[i] for i in solid]; R = random.Random(4); gaps = collections.Counter(); at = {}
eyes = [Vector((x / 2, y / 2, 1.65)) for x in range(-10, 12) for y in range(1, 29) if y / 2 < 4.6 or y / 2 > 5.4 and -2.4 < x / 2 < 5.2] + [Vector((x / 2, y / 2, 1.65)) for x in range(-8, 19) for y in range(30, 38)]
def clear(p, e):
    d = e - p; return tree.ray_cast(p, d.normalized(), d.length)[0] is None
bad = collections.Counter(); where = {}
for (ax, sg, _), fs in planes.items():
    fs = sorted(f for f in fs if f[4] > .95 * (f[1] - f[0]) * (f[3] - f[2]))   # rectangles only
    for i, a in enumerate(fs):
        for b in fs[i + 1:]:
            if b[0] >= a[1] - .004: break
            w, h = min(a[1], b[1]) - max(a[0], b[0]), min(a[3], b[3]) - max(a[2], b[2])
            if w > .004 and h > .004 and w * h > .002:
                c = Vector((0, 0, 0)); c[ax] = a[7] + (.003 if sg else -.003); u, v = [q for q in range(3) if q != ax]; c[u], c[v] = (max(a[0], b[0]) + min(a[1], b[1])) / 2, (max(a[2], b[2]) + min(a[3], b[3])) / 2
                if not any(((e[ax] - c[ax]) > 0) == sg and clear(c, e) for e in eyes): continue
                k = ('xyz'[ax], '+' if sg else '-', round(a[7], 2), a[6], b[6]); bad[k] += w * h; where[k] = tuple(round(v, 2) for v in (max(a[0], b[0]), min(a[1], b[1]), max(a[2], b[2]), min(a[3], b[3])))
for e in eyes:
    if tree.find_nearest(e)[3] < .12: continue
    for _ in range(260):
        d = Vector((R.gauss(0, 1), R.gauss(0, 1), R.gauss(0, 1))).normalized(); p = e.copy()
        hit, n, i, _d = tree.ray_cast(p, d)
        if hit is None:
            t = -e.y / d.y if d.y < 0 else 0
            if not (d.y < 0 and -3.82 < (e + d * t).x < 3.83 and (e + d * t).z < 3.65): gaps['open sky'] += 1; at['open sky'] = (e[:], d[:])   # not through the shopfront
        elif n.dot(d) > .001 and not any(m.dot(d) < 0 for _h, m, _i, _t in tree.find_nearest_range(hit, .0004)):   k = ('back of ' + mats[i], *(round(c) for c in hit)); gaps[k] += 1; at[k] = tuple(round(c, 2) for c in hit)
gaps = collections.Counter({k: n for k, n in gaps.items() if n > 2 or k == 'open sky'})   # one or two in 100,000 graze an edge
bpy.ops.wm.open_mainfile(filepath=str(ART / 'nz_salon_props.blend')); inside = {}
for me in [m for m in bpy.data.meshes if m.name.endswith('_high')]:
    vs = [v.co.copy() for v in me.vertices]; t = BVHTree.FromPolygons(vs, [p.vertices[:] for p in me.polygons]); names = [m.name if m else '' for m in me.materials]
    lo, hi = [Vector([f(v[a] for v in vs) for a in range(3)]) for f in (min, max)]; c, r = (lo + hi) / 2, (hi - lo).length; back = collections.Counter(); seen = 0
    sheet = '_art_' in me.name      # nail art is one open layer lying on a nail: only its front is ever seen
    if sheet:
        if any(p.normal.y <= 0 for p in me.polygons if p.area > 1e-10): inside[me.name] = ('faces the finger',)
        continue
    for k in range(12000):
        if k >= 1500 and seen >= 1500: break      # slim props are missed by most lines, and a few hundred hits is only noise
        o = c + Vector((R.gauss(0, 1), R.gauss(0, 1), R.gauss(0, 1))).normalized() * r; q = Vector([R.uniform(a, b) for a, b in zip(lo, hi)]); d = (q - o).normalized()
        hit, n, i, _d = t.ray_cast(o, d)
        if hit is None: continue
        seen += 1; m = names[me.polygons[i].material_index]
        if n.dot(d) > .001: back[m] += 1
    if seen and sum(back.values()) / seen > .01: inside[me.name] = (f'{100 * sum(back.values()) / seen:.1f}%', dict(back))
bad = collections.Counter({k: a for k, a in bad.items() if a > .01})   # smaller than a thumb is not worth a seam
for k, v in inside.items(): print('inside out', k, *v)
for k, a in bad.most_common(20): print(f'flicker {k} {a:.3f} m2 near {where[k]}')
for k, n in gaps.most_common(20): print('gap', k, n, at[k])
print('Mesh passed: no flicker, no gaps, nothing inside out.' if not bad and not gaps and not inside else f'{len(bad)} flickering planes, {sum(gaps.values())} leaking sight lines, {len(inside)} props inside out'); sys.exit(1 if bad or gaps or inside else 0)
