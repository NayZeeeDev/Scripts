"""Puts the parts together exactly where the scripts put them. Grey green blocks stand in for the native cash."""
import json, math, sys, subprocess
import numpy as np
import os
R = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', 'nayzeee-moneywash')
lua = '''dofile('tests/fake.lua') for _, f in ipairs({'config/config.lua','config/ops.lua','shared/config.lua','shared/utils.lua','shared/catalog.lua','shared/cash.lua'}) do assert(loadfile(f))() end
local m = { { 'pack', vec3(-.2,-.14,0), vec3(.2,.14,.13) } } local out = {} for k, s in pairs(Catalog.Shelves) do out[k] = Cash.Fill(s, k == 'table_pack' and { { 'bun', vec3(-.08,-.035,0), vec3(.08,.035,.04) } } or m, 1, 8) end
print(json.encode({seats=Catalog.Seats, table=Catalog.Table, k=Catalog.Counter, door=Catalog.SafeDoor, fans=Catalog.Fans, cash=out}))'''
C = json.loads(subprocess.run(['lua5.4', '-e', lua], cwd=R, capture_output=True, text=True, check=True).stdout)


def dummy(w, d, h):
    p, n, uv, i = [], [], [], []
    for ax in range(3):
        for s in (-1, 1):
            c = np.zeros((4, 3)); u, v = (ax + 1) % 3, (ax + 2) % 3; c[:, ax] = s; c[:, u] = (-1, 1, 1, -1); c[:, v] = (-1, -1, 1, 1)
            c = c if s > 0 else c[::-1]; b = len(p); p += [((q[0]) * w / 2, q[1] * d / 2, (q[2] + 1) * h / 2) for q in c]; n += [tuple(s if k == ax else 0 for k in range(3))] * 4; uv += [(0, 0), (1, 0), (1, 1), (0, 1)]; i += [b, b + 1, b + 2, b, b + 2, b + 3]
    return dict(lods=[[dict(mat='pteal', tex='carton', nrm='carton', em=0, al=0, p=np.ravel(p).tolist(), n=np.ravel(n).tolist(), uv=np.ravel(uv).tolist(), t=[1, 0, 0, 1] * len(p), c=[255] * len(p), i=i)]])


DUM = {'pack': dummy(.4, .28, .13), 'bun': dummy(.16, .07, .04), 'note': dummy(.155, .066, .002)}


def scene(name, parts):
    allg, mn, mx = [], np.full(3, 9.), np.full(3, -9.)
    for n, (x, y, z), rot in parts:
        d = DUM.get(n) or json.load(open(f'out/preview/nzmw_{n}.json')); rx, ry, h = rot if isinstance(rot, tuple) else (0, 0, rot)
        from meshlib import rot as RR
        M = RR(rz=h) @ RR(rx=rx) @ RR(ry=ry)
        for g in d['lods'][0]:
            g = dict(g); p = np.array(g['p']).reshape(-1, 3) @ M.T + np.array((x, y, z)); g['p'] = p.ravel().tolist(); g['n'] = (np.array(g['n']).reshape(-1, 3) @ M.T).ravel().tolist()
            t = np.array(g['t']).reshape(-1, 4); t[:, :3] = t[:, :3] @ M.T; g['t'] = t.ravel().tolist(); allg.append(g); mn = np.minimum(mn, p.min(0)); mx = np.maximum(mx, p.max(0))
    json.dump(dict(name=name, min=mn.tolist(), max=mx.tolist(), lods=[allg] * 3), open(f'out/preview/zz_{name}.json', 'w'))


def repair(k, off):
    s = C['seats']['washer_' + k]; c, m = s['cover'], s['motor']; P = [(f'washer_{k}', (0, 0, 0), 0), (f'washer_{k}_drum', s['drum'][:3], 0)]; x, z = c[3] / 2 - .035, c[4] / 2 - .035
    if off: P += [(f'washer_{k}_cover', (c[0] - (c[3] + .22), c[1] + .10, c[2] - .10), -14), ('motor', m[:3], 0), ('motor_worn', (m[0] - .46, m[1] + .44, .12), 0)] + [('bolt', (m[0] + q, m[1] + .10, m[2] - .135), 0) for q in (.115, -.115)]
    else: P += [(f'washer_{k}_cover', c[:3], 0)] + [('screw', (a * x, c[1] + .018, c[2] + b * z), 0) for a in (1, -1) for b in (1, -1)]
    scene(f'repair_{k}_{"off" if off else "on"}', P)


if __name__ == '__main__':
    for k in ('mk1', 'mk2', 'ind'): repair(k, 1); repair(k, 0)
    s = C['seats']['washer_mk1']['drum'][:3]
    scene('stack', [q for i in range(4) for q in (lambda x, z: [('washer_mk1', (x, 0, z), 0), ('washer_mk1_drum', (x + s[0], s[1], z + s[2]), (0, i * 40, 0)), ('washer_mk1_led_run', (x, 0, z), 0), ('washer_mk1_cover', (x, .352, z + .53), 0)])((i % 2) * .72, (i // 2) * 1.02)])
    K, T = C['k'], C['table']; o = T['counter']; on = lambda v, x=0, y=0, z=0: (o[0] + v[0] + x, o[1] + v[1] + y, o[2] + v[2] + z)
    g = K['guides']
    def count(lid, slide, cash): return [('table_pack', (0, 0, 0), 0), ('counter', o, 0), ('counter_lid', on(K['lid']), (lid, 0, 0)), ('counter_rollers', on(K['rollers']), 0), ('counter_guide', on((g[0] - slide, g[1], g[2])), 0), ('counter_guide', on((-g[0] + slide, g[1], g[2])), 0)] + cash
    scene('count_a', count(0, 0, [('bun', b, 0) for b in T['bundles']]))
    scene('count_b', count(0, .026, [('bun', on(K['feed']), 0), ('bun', on(K['feed'], 0, 0, .02), 0), ('note', on(K['reject']), 12), ('bun', on(K['out']), 0), ('bun', T['strap'], 0), ('band_2', T['strap'], 0)]))
    scene('count_c', count(-72, .026, [('bun', on(K['feed']), 0)]))
    scene('cooler', [('cooler_industrial_on', (0, 0, 0), 0)] + [('fan_rotor', q, 0) for q in C['fans']])
    cash = lambda k, m: [(m, (p['x'], p['y'], p['z']), p['h']) for p in C['cash'][k]]
    scene('rack', [('storage_rack', (0, 0, 0), 0)] + cash('storage_rack', 'pack')); scene('cage', [('storage_cage', (0, 0, 0), 0)] + cash('storage_cage', 'pack'))
    scene('safe', [('storage_safe', (0, 0, 0), 0), ('storage_safe_door', C['door']['at'], C['door']['open']), ('storage_safe_lamps_4', (0, 0, 0), 0)] + cash('storage_safe', 'pack')); scene('safe_shut', [('storage_safe', (0, 0, 0), 0), ('storage_safe_door', C['door']['at'], 0), ('storage_safe_lamps_2', (0, 0, 0), 0)])
    scene('table', [('table_pack', (0, 0, 0), 0)] + cash('table_pack', 'bun'))
