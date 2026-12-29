"""Checks the salon's floor plan: python tests/mlo.py   (after art/build_mlo.py)"""
import json, math, pathlib, re, sys
art = pathlib.Path(__file__).resolve().parent.parent / 'art'
M = json.loads((art / 'mlo.json').read_text()); L = M['layout']; bad = []
arch = {n: ([float(v) for v in a], [float(v) for v in b]) for a, b, n in (((m[1], m[2], m[3]), (m[4], m[5], m[6]), m[7]) for m in re.finditer(
    r'<bbMin x="(\S+)" y="(\S+)" z="(\S+)"/>\s*<bbMax x="(\S+)" y="(\S+)" z="(\S+)"/>.*?<name>(\w+)</name>', (art / 'nz_salon_props.ytyp.xml').read_text(), re.S))}
OWN = json.loads((art / 'attached/collision.json').read_text())   # the studio's own collision
WALLS = [t for t in ([p[:2] for p in t['v']] for t in OWN if max(p[2] for p in t['v']) > .25 and min(p[2] for p in t['v']) < 1.6)]
for n, (w, d, h) in M['sizes'].items(): arch[n] = ([-w / 2, -d / 2, 0], [w / 2, d / 2, h])
M['furniture'] = [f for f in M['furniture'] if f['name'] in arch]   # the rest is small dressing on counters
def solid(f):   # furniture footprint in the room, headings are multiples of 90
    lo, hi = arch[f['name']]; a = math.radians(f['w']); c, s = round(math.cos(a)), round(math.sin(a)); p = [(x * c - y * s + f['x'], x * s + y * c + f['y']) for x in (lo[0], hi[0]) for y in (lo[1], hi[1])]
    return [min(q[0] for q in p), min(q[1] for q in p), lo[2] + f['z']], [max(q[0] for q in p), max(q[1] for q in p), hi[2] + f['z']], f['name']
blocks = [(b['a'], b['b'], 'wall') for b in M['boxes'] if b['b'][2] > .1] + [solid(f) for f in M['furniture']]
def by_wall(x, y, r):
    for t in WALLS:
        for (ax, ay), (bx, by) in ((t[0], t[1]), (t[1], t[2]), (t[2], t[0])):
            if min(ax, bx) - r > x or max(ax, bx) + r < x or min(ay, by) - r > y or max(ay, by) + r < y: continue
            L2 = (bx - ax) ** 2 + (by - ay) ** 2; k = 0 if L2 < 1e-9 else max(0, min(1, ((x - ax) * (bx - ax) + (y - ay) * (by - ay)) / L2))
            if math.hypot(x - ax - k * (bx - ax), y - ay - k * (by - ay)) < r: return ['studio wall']
    return []
def hits(x, y, r=.28, skip=()): return ([] if 'studio wall' in skip or -.9 < x < .9 and y < .5 else by_wall(x, y, r)) + [n for a, b, n in blocks if n not in skip and n != 'nz_salon_door' and a[2] < 1.6 and b[2] > .25 and a[0] - r < x < b[0] + r and a[1] - r < y < b[1] + r]
def route(name, pts, skip=()):
    for p, q in zip(pts, pts[1:]):
        n = max(2, int(math.dist(p, q) / .05))
        for i in range(n + 1):
            h = hits(p[0] + (q[0] - p[0]) * i / n, p[1] + (q[1] - p[1]) * i / n, skip=skip)
            if h: bad.append(f'{name}: blocked by {h[0]} between {p} and {q}'); return
def off(p, r, f, w=0): a = math.radians(p['w'] + w); s, c = math.sin(a), math.cos(a); return (round(p['x'] + r * c - f * s, 3), round(p['y'] + r * s + f * c, 3))
xy = lambda p: (p['x'], p['y']); e = L['entrance']; outside, inside, hall = off(e, 0, 1.3), off(e, 0, -1.9), [xy(h) for h in L['hall']]
def via(a, b):   # the same choice as WalkIn in core.lua: join the way at the nearest point, leave it at the nearest
    i, j = (min(range(len(hall)), key=lambda k: math.dist(hall[k], p)) for p in (a, b)); return hall[i:j + 1] if j >= i else hall[j:i + 1][::-1]
seats = [off(s, 0, .75) for s in L['waiting']]; sd = L['suiteDoor']; suite_in, suite_out = off(sd, 0, .9), off(sd, 0, -.9)
# Where client/*.lua sends people: the same offsets as in haircut.lua, dye.lua, manicure.lua and beauty.lua
spots = {f'chair {i + 1}': [off(c, .85, -1.4), off(c, .85, 0)] for i, c in enumerate(L['chairs'])} | {f'basin {i + 1}': [off(c, -.75, 1.3)] for i, c in enumerate(L['basins'])} \
    | {f'nail table {i + 1}': [off(c, 0, 1.45)] for i, c in enumerate(L['desks'])} | {f'bed {i + 1}': [suite_out, suite_in, off(c, 0, 1.45)] for i, c in enumerate(L['beds'])} | {'booth': [off(L['booth'], .95, 1.0)]}
for i, s in enumerate(seats):
    route(f'street to seat {i + 1}', [xy(L['clientSpawn']), outside, inside, s])
    for n, p in spots.items(): route(f'seat {i + 1} to {n}', [s, *via(s, p[0]), *p])
for n, p in spots.items():
    route(f'{n} to the street', [*p[::-1], *via(p[0], inside), inside, outside, xy(L['clientExit'])])
    if n.startswith('basin'): [route(f'{n} to {m}', [*p, *via(p[-1], q[0]), *q]) for m, q in spots.items() if m.startswith('chair')]
# Every place someone stands to press a key must be free floor
def stand(name, p, r, f):
    x, y = off(p, r, f)
    if hits(x, y): bad.append(f'{name}: nobody can stand at ({x}, {y}), {hits(x, y)[0]} is there')
    if not any(a <= x <= c and b <= y <= d for a, b, c, d in M['floors']) and not any(b['a'][0] <= x <= b['b'][0] and b['a'][1] <= y <= b['b'][1] and abs(b['b'][2]) < .001 for b in M['boxes']): bad.append(f'{name}: no floor at ({x}, {y})')
for k, f in dict(reception=0, colourShelf=.8, polishWall=.8, retail=.8, rack=.8, bin=.75, dock=.6, kiosk=.65, door=-.7).items(): stand(k, L[k], 0, f)
stand('mixing', L['colourShelf'], .35, .8)
for i, c in enumerate(L['chairs']): stand(f'behind chair {i + 1}', c, 0, -.85)
for i, c in enumerate(L['basins']): stand(f'behind basin {i + 1}', c, 0, -1.3)
for i, c in enumerate(L['desks']): stand(f'nail table {i + 1}', c, .95, -.9)
for i, c in enumerate(L['beds']): stand(f'behind bed {i + 1}', c, -.55, -1.5)
# Cameras must not sit inside anything
for k, c in L['cameras'].items():
    x, y, z = c['pos']
    for a, b, n in blocks:
        if n != 'nz_salon_ring_light' and all(a[i] - .05 < v < b[i] + .05 for i, v in enumerate((x, y, z))): bad.append(f'camera {k} is inside {n}')
for f in M['furniture']:   # nothing standing inside a wall or another piece
    a, b, n = solid(f)
    for a2, b2, n2 in blocks:
        if (a, b) != (a2, b2) and not {n, n2} & {'v_ret_ta_stool', 'nz_salon_door', 'prop_till_02'} and not ('plant' in n and n2 == 'wall') and all(a[i] + .05 < b2[i] and b[i] - .05 > a2[i] for i in range(3)): bad.append(f'{n} overlaps {n2} at ({f["x"]}, {f["y"]})')
R = M['rooms']
for p in M['portals']:
    c = p['c']; u, v = ([c[i][k] - c[0][k] for k in range(3)] for i in (1, 2)); n = [u[1] * v[2] - u[2] * v[1], u[2] * v[0] - u[0] * v[2], u[0] * v[1] - u[1] * v[0]]
    mid = [sum(q[k] for q in c) / 4 for k in range(3)]; far = (0, -5, 1) if p['b'] == 0 else [(R[p['b']]['lo'][k] + R[p['b']]['hi'][k]) / 2 for k in range(3)]
    if sum(n[k] * (far[k] - mid[k]) for k in range(2)) <= 0 or abs(n[2]) > .02: bad.append(f'portal {p["a"]}->{p["b"]} points the wrong way')
# With the attached MLO at hand: nothing of the building we stand in may cut through the rooms
tri = pathlib.Path(sys.argv[1]) if len(sys.argv) > 1 else None
if tri:
    import pickle
    for f, t in pickle.loads(tri.read_bytes()):
        for r in R[1:]:
            q = t.mean(0)
            if r is R[1] and not any(a <= q[0] <= c and b <= q[1] <= d for a, b, c, d in M['floors']): continue
            if all(r['lo'][i] + .1 < q[i] < r['hi'][i] - .1 for i in range(3)): bad.append(f'the map has collision inside {r["name"]} at {q.round(2)}')
print('\n'.join(sorted(set(bad))) if bad else f'Floor plan passed: {len(M["furniture"])} pieces, {len(M["portals"])} portals'); sys.exit(bool(bad))
