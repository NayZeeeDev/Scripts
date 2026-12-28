"""Finds surfaces that would flicker in the game: two faces that look the same way, closer than 0.16 mm.
python3 flicker.py <build folder> [name part]"""
import glob, json, os, sys
import numpy as np
from trimesh import Trimesh
from trimesh.ray.ray_pyembree import RayMeshIntersector
bad = 0
for f in sorted(glob.glob(os.path.join(sys.argv[1], 'preview', 'nz_*.json'))):
    n = os.path.basename(f)[:-5]
    if len(sys.argv) > 2 and sys.argv[2] not in n or 'shell' in n or 'dust' in n:
        continue
    T, M = [], []
    for g in json.load(open(f))['lods'][0]:
        p = np.reshape(g['p'], (-1, 3))[np.reshape(g['i'], (-1, 3))]
        T.append(p); M += [g['mat']] * len(p)
    T, M = np.concatenate(T), np.array(M)
    N = np.cross(T[:, 1] - T[:, 0], T[:, 2] - T[:, 0]); A = np.linalg.norm(N, axis=1); N /= np.maximum(A, 1e-15)[:, None]
    ok = A > 2e-6
    ray = RayMeshIntersector(Trimesh(T.reshape(-1, 3), np.arange(len(T) * 3).reshape(-1, 3), process=False))
    C = T[ok].mean(1); I = np.nonzero(ok)[0]
    tri, idx, loc = ray.intersects_id(C - N[ok] * 5e-6, -N[ok], return_locations=True, multiple_hits=False)
    d = np.linalg.norm(loc - C[idx], axis=1)
    m = (d < .00016) & (M[tri] != M[I[idx]]) & ((N[tri] * N[ok][idx]).sum(1) > .95)
    if m.any():
        pairs = {}
        for t, i, q, l in zip(tri[m], idx[m], d[m], loc[m]):
            k = (M[I[i]], M[t]); e = pairs.setdefault(k, [0, 9, l]); e[0] += 1; e[1] = min(e[1], q)
        bad += 1
        print(n, '; '.join('%s over %s x%d %.2f mm at %s' % (*k, v[0], v[1] * 1000, np.round(v[2], 3).tolist()) for k, v in pairs.items()))
print('%d models with close surfaces' % bad)
