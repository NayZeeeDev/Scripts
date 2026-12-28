"""Fit and leak checks on a finished build: python3 check.py <build folder>
Writes preview/check_tank.json and preview/check_panel.json, and shoots rays through every interior:
none may leave it, with the outer skin left out, and every seam is probed on its own."""
import json, os, sys
import numpy as np
import props, shells, gear
from meshlib import rot
B = sys.argv[1]
load = lambda n: json.load(open(os.path.join(B, 'preview', n + '.json')))  # noqa: E731


def compose(name, parts):
    out = {}
    for n, at, R in parts:
        for g in load(n)['lods'][0]:
            o = out.setdefault(g['mat'], dict(mat=g['mat'], tex=g['tex'], nrm=g.get('nrm'), em=g['em'], p=[], n=[], uv=[], t=[], i=[]))
            b = len(o['p']) // 3
            o['p'] += (np.reshape(g['p'], (-1, 3)) @ R.T + at).ravel().tolist()
            o['n'] += (np.reshape(g['n'], (-1, 3)) @ R.T).ravel().tolist()
            o['uv'] += g['uv']; o['t'] += g['t']; o.setdefault('c', []).extend(g['c']); o['i'] += [i + b for i in g['i']]
    P = np.concatenate([np.reshape(o['p'], (-1, 3)) for o in out.values()])
    json.dump(dict(name=name, min=P.min(0).tolist(), max=P.max(0).tolist(), lods=[list(out.values())]), open(os.path.join(B, 'preview', name + '.json'), 'w'))


I = np.eye(3)
b = gear.tank_bones()
parts = [('nz_tank_12', (0, 0, 0), I)]
for n, s in (('nz_mobo_v2', 'mb_slot'), ('nz_cpu_cooler_on', 'cooler_slot'), ('nz_ram_pair', 'ram_slot'), ('nz_m2_drive', 'm2_slot'), ('nz_psu_unit', 'psu_slot_1'), ('nz_psu_unit', 'psu_slot_2'), ('nz_cooling_bank_on', 'cool_slot')):
    parts.append((n, b[s], I))
parts += [('nz_gpu_f180_on', b['gpu_slot_%02d' % (i + 1)], I) for i in range(12)] + [('nz_tank_fluid', (0, 0, 0), I)]
compose('check_tank', parts)
K = gear.BREAKER
panel = lambda door, lever: [('nz_breaker_box', (0, 0, 0), I), ('nz_breaker_door', K['door'], rot(rz=door)), ('nz_breaker_lever', K['lever'], rot(rx=lever)), ('nz_beacon_' + ('green' if lever < 90 else 'red'), (0, -.115, .966), I)] + [('nz_breaker_toggle', t, rot(rx=(0 if k == 3 else 18) if lever < 90 else -18)) for k, t in enumerate(K['toggles'])] + [('nz_breaker_led_' + ('red' if k == 3 else 'green'), gear.LED(k), I) for k in range(9) if lever < 90]  # noqa: E731
compose('check_panel', panel(-118, 8) + [(n, np.add(p, (1.2, 0, 0)), R) for n, p, R in panel(0, 172)])


def hits(tri, o, d):
    """nearest hit distance per ray (Moeller Trumbore, both sides count)"""
    best = np.full(len(d), np.inf)
    a, e1, e2 = tri[:, 0], tri[:, 1] - tri[:, 0], tri[:, 2] - tri[:, 0]
    for k in range(0, len(d), 200):
        D = d[k:k + 200][:, None]
        O = o[k:k + 200][:, None]
        h = np.cross(D, e2[None])
        det = (h * e1[None]).sum(-1)
        f = np.where(np.abs(det) > 1e-9, 1 / np.where(np.abs(det) > 1e-9, det, 1), 0)
        s = O - a[None]
        u = f * (s * h).sum(-1)
        q = np.cross(s, e1[None])
        v = f * (D * q).sum(-1)
        t = f * (e2[None] * q).sum(-1)
        ok = (np.abs(det) > 1e-9) & (u >= 0) & (v >= 0) & (u + v <= 1) & (t > 1e-4)
        best[k:k + 200] = np.where(ok, t, np.inf).min(1)
    return best


bad = 0
r = np.random.default_rng(3)
for kind, S in shells.SHELLS.items():
    X, Y, H = S['w'] / 2, S['d'] / 2, S['h']
    tri = []
    for g in load('nz_shell_' + kind)['lods'][0]:
        P = np.reshape(g['p'], (-1, 3))
        T = P[np.reshape(g['i'], (-1, 3))]
        out = np.zeros(len(T), bool) if g['mat'] != 's_dark' else (np.abs(T[..., 0]).min(1) > X + .8) | (np.abs(T[..., 1]).min(1) > Y + .8) | (T[..., 2].max(1) < -.55) | (T[..., 2].min(1) > H + .55)
        big = np.linalg.norm(np.cross(T[:, 1] - T[:, 0], T[:, 2] - T[:, 0]), axis=1) > .05
        tri.append(T[~out & big])                                  # without the second skin and without small parts
    tri = np.concatenate(tri)
    n = 1500
    o = np.stack([r.uniform(-X + .4, X - .4, n), r.uniform(-Y + .4, Y - .4, n), r.uniform(.3, H - .3, n)], 1)
    d = r.normal(size=(n, 3)); d /= np.linalg.norm(d, axis=1, keepdims=True)
    # rays straight into the seams: wall/floor, wall/roof, corners, door frame
    s = []
    for u in np.linspace(-1, 1, 60):
        for z in (0, H):
            s += [(u * X, sy * Y, z) for sy in (-1, 1)] + [(sx * X, u * Y, z) for sx in (-1, 1)]
        s += [(sx * X, sy * Y, (u + 1) / 2 * H) for sx in (-1, 1) for sy in (-1, 1)]
        s += [(sx * .65, -Y, (u + 1) / 2 * 2.3) for sx in (-1, 1)] + [(u * .65, -Y, 2.3)]
    s = np.repeat(np.array(s), 3, 0) + r.normal(0, .003, (len(s) * 3, 3))
    c = np.array([(0, 0, H / 2)])
    ds = s - c; ds /= np.linalg.norm(ds, axis=1, keepdims=True)
    t = np.concatenate([hits(tri, o, d), hits(tri, np.repeat(c, len(ds), 0), ds)])
    miss = int(np.isinf(t).sum())
    bad += miss
    print('%-11s %5d rays, %d escaped' % (kind, len(t), miss))
sys.exit(1 if bad else 0)
