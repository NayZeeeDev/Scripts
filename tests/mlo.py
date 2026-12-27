"""Checks the salon's floor plan: python tests/mlo.py   (after art/build_mlo.py)"""
import json, math, pathlib, re, sys
art = pathlib.Path(__file__).resolve().parent.parent / 'art'
M = json.loads((art / 'mlo.json').read_text()); L = M['layout']; bad = []
arch = {n: ([float(v) for v in a], [float(v) for v in b]) for a, b, n in (((m[1], m[2], m[3]), (m[4], m[5], m[6]), m[7]) for m in re.finditer(
    r'<bbMin x="(\S+)" y="(\S+)" z="(\S+)"/>\s*<bbMax x="(\S+)" y="(\S+)" z="(\S+)"/>.*?<name>(\w+)</name>', (art / 'nz_salon_props.ytyp.xml').read_text(), re.S))}
def solid(f):   # furniture footprint in the room, headings are multiples of 90
    lo, hi = arch[f['name']]; a = math.radians(f['w']); c, s = round(math.cos(a)), round(math.sin(a)); p = [(x * c - y * s + f['x'], x * s + y * c + f['y']) for x in (lo[0], hi[0]) for y in (lo[1], hi[1])]
    return [min(q[0] for q in p), min(q[1] for q in p), lo[2] + f['z']], [max(q[0] for q in p), max(q[1] for q in p), hi[2] + f['z']], f['name']
blocks = [(b['a'], b['b'], 'wall') for b in M['boxes'] if b['b'][2] > .1] + [solid(f) for f in M['furniture']]
def hits(x, y, r=.28, skip=()): return [n for a, b, n in blocks if n not in skip and a[2] < 1.6 and b[2] > .25 and a[0] - r < x < b[0] + r and a[1] - r < y < b[1] + r]
def route(name, pts, skip=()):
    for p, q in zip(pts, pts[1:]):
        n = max(2, int(math.dist(p, q) / .05))
        for i in range(n + 1):
            h = hits(p[0] + (q[0] - p[0]) * i / n, p[1] + (q[1] - p[1]) * i / n, skip=skip)
            if h: bad.append(f'{name}: blocked by {h[0]} between {p} and {q}'); return
def off(p, r, f, w=0): a = math.radians(p['w'] + w); s, c = math.sin(a), math.cos(a); return (round(p['x'] + r * c - f * s, 3), round(p['y'] + r * s + f * c, 3))
xy = lambda p: (p['x'], p['y']); e = L['entrance']; outside, inside, hall = off(e, 0, 1.3), off(e, 0, -1.3), xy(L['hall'])
seats = [off(s, 0, .75) for s in L['waiting']]
for i, s in enumerate(seats):
    route(f'street to seat {i + 1}', [xy(L['clientSpawn']), outside, inside, s])
    for j, c in enumerate(L['chairs']): route(f'seat {i + 1} to chair {j + 1}', [s, hall, off(c, .85, 0)])
    for j, c in enumerate(L['basins']): route(f'seat {i + 1} to basin {j + 1}', [s, hall, off(c, .75, 1.3)])
    for j, c in enumerate(L['desks']): route(f'seat {i + 1} to nail table {j + 1}', [s, hall, off(c, 0, 1.45)])
for j, c in enumerate(L['chairs']): route(f'chair {j + 1} to the street', [off(c, .85, 0), hall, inside, outside, xy(L['clientExit'])])
for j, c in enumerate(L['desks']): route(f'nail table {j + 1} to the street', [off(c, 0, 1.45), hall, inside, outside, xy(L['clientExit'])])
for b in L['basins']:
    for c in L['chairs']: route('basin to chair', [off(b, .75, 1.3), hall, off(c, .85, 0)])
# Every place someone stands to press a key must be reachable floor within prompt range
def stand(name, p, r, f):
    x, y = off(p, r, f)
    if hits(x, y): bad.append(f'{name}: nobody can stand at ({x}, {y}), {hits(x, y)[0]} is there')
    if not any(b['a'][0] <= x <= b['b'][0] and b['a'][1] <= y <= b['b'][1] and abs(b['b'][2]) < .001 for b in M['boxes']): bad.append(f'{name}: no floor at ({x}, {y})')
for k, f in dict(reception=0, colourShelf=.8, polishWall=.8, rack=.8, bin=.75, dock=.6, kiosk=.65, door=-.7).items(): stand(k, L[k], 0, f)
stand('mixing', L['colourShelf'], .35, .8)
for i, c in enumerate(L['chairs']): stand(f'behind chair {i + 1}', c, 0, -.85)
for i, c in enumerate(L['basins']): stand(f'behind basin {i + 1}', c, .8, -.6)
for i, c in enumerate(L['desks']): stand(f'nail table {i + 1}', c, .95, -.9)
for f in M['furniture']:   # nothing standing inside a wall or another piece
    a, b, n = solid(f)
    for a2, b2, n2 in blocks:
        if (a, b) != (a2, b2) and n != 'nz_salon_stool' and n2 != 'nz_salon_stool' and all(a[i] + .03 < b2[i] and b[i] - .03 > a2[i] for i in range(3)): bad.append(f'{n} overlaps {n2} at ({f["x"]}, {f["y"]})')
R = M['rooms']
for p in M['portals']:
    c = p['c']; u, v = ([c[i][k] - c[0][k] for k in range(3)] for i in (1, 2)); n = [u[1] * v[2] - u[2] * v[1], u[2] * v[0] - u[0] * v[2], u[0] * v[1] - u[1] * v[0]]
    want = 1 if p['b'] == 2 else -1
    if n[1] * want <= 0 or abs(n[0]) + abs(n[2]) > 1e-6: bad.append(f'portal {p["a"]}->{p["b"]} points the wrong way')
print('\n'.join(sorted(set(bad))) if bad else f'Floor plan passed: {len(M["furniture"])} pieces, {len(M["portals"])} portals'); sys.exit(bool(bad))
