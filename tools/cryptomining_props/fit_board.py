"""Moves every part of the mainboard set through its whole install movement and looks for real contact between
the meshes. python3 fit_board.py <build folder> [moves recorded by tests/client.lua with CRYPTOMINING_PATH=file]. Also writes preview/check_board_*.json for a look at the stages."""
import json, os, sys

import fcl
import numpy as np

import board as P
import props
from meshlib import rot

B = sys.argv[1]
load = lambda n: json.load(open(os.path.join(B, 'preview', n + '.json')))['lods'][0]  # noqa: E731
I = np.eye(3)


def mesh(n, only=None):
    V, F, M, k = [], [], [], 0
    for g in load(n):
        if only and not only(g['mat']):
            continue
        p = np.reshape(g['p'], (-1, 3)); f = np.reshape(g['i'], (-1, 3))
        V.append(p); F.append(f + k); M += [g['mat']] * len(f); k += len(p)
    return np.concatenate(V), np.concatenate(F), np.array(M)


class Part:
    def __init__(self, n):
        self.v, self.f, self.m = mesh(n)
        g = fcl.BVHModel(); g.beginModel(len(self.v), len(self.f)); g.addSubModel(self.v, self.f); g.endModel()
        self.g = g

    def at(self, R, t):
        return fcl.CollisionObject(self.g, fcl.Transform(R, np.asarray(t, float)))


def touch(a, oa, b, ob):
    """Contact points between two placed meshes."""
    q, r = fcl.CollisionRequest(num_max_contacts=4000, enable_contact=True), fcl.CollisionResult()
    fcl.collide(oa, ob, q, r)
    return [(np.asarray(c.pos), a.m[c.b1], b.m[c.b2]) for c in r.contacts]


S = P.SEATS
part = {n: Part(n) for n in ('nz_mobo_v2', 'nz_cpu_chip', 'nz_cpu_latch', 'nz_cpu_lever', 'nz_ram_clips', 'nz_ram_stick', 'nz_ram_pair', 'nz_m2_drive', 'nz_cpu_cooler', 'nz_prop_screwdriver')}
base = part['nz_mobo_v2'].at(I, (0, 0, 0))
turn = rot(rz=180)
bad = 0


def check(what, pose, others=()):
    """pose = [(name, R, t)] moving; others = [(name, R, t)] standing around. Board included."""
    global bad
    seen = {}
    for n, R, t in pose:
        o = part[n].at(R, t)
        for m, mo in [('nz_mobo_v2', base)] + [(k, part[k].at(r2, t2)) for k, r2, t2 in others]:
            for p, x, y in touch(part[n], o, part[m], mo):
                seen.setdefault((n[3:], m[3:], x, y), []).append(p)
    for k, v in seen.items():
        c = np.mean(v, 0)
        print('  %-26s %s (%s) touches %s (%s) at %s, %d points' % (what, k[0], k[2], k[1], k[3], np.round(c, 4).tolist(), len(v)))
    bad += len(seen)


plate = lambda a: ('nz_cpu_latch', rot(rx=a), S['latch'])  # noqa: E731
arm = lambda a: ('nz_cpu_lever', rot(rx=a), S['lever'])  # noqa: E731
clip = lambda a: [('nz_ram_clips', rot(rx=a), S['clips'][0]), ('nz_ram_clips', turn @ rot(rx=a), S['clips'][1])]  # noqa: E731
up = lambda s, z, y=0.0: np.add(S[s], (0, y, z))  # noqa: E731
O = P.OPEN
chip, pair, drive = ('nz_cpu_chip', I, S['cpu']), ('nz_ram_pair', I, S['ram']), ('nz_m2_drive', I, S['m2'])
for q in np.linspace(0, 1, 9):
    check('lever opens %d%%' % (q * 100), [arm(O['lever'] * q)], [plate(0)])
    check('plate opens %d%%' % (q * 100), [plate(O['latch'] * q)], [arm(O['lever'])])
    check('plate closes on the processor %d%%' % (q * 100), [plate(O['latch'] * q)], [arm(O['lever']), chip])
    check('memory clips %d%%' % (q * 100), clip(O['clips'] * q))
    check('memory clips close %d%%' % (q * 100), clip(O['clips'] * q), [pair])
for z in (.10, .05, .02, .008, .004, .002, .0008, 0):
    check('processor %.1f mm' % (z * 1000), [('nz_cpu_chip', I, up('cpu', z))], [plate(O['latch']), arm(O['lever'])])
    check('memory %.1f mm' % (z * 1000), [('nz_ram_stick', I, up('ram', z) + (d, 0, 0)) for d in (-P.RAM_DX, P.RAM_DX)], clip(O['clips']))
    check('cooler %.1f mm' % (z * 1000), [('nz_cpu_cooler', I, up('cooler', z))], [plate(0), arm(0), chip, pair, drive] + clip(0))
for a in np.linspace(1, 0, 7):                                                   # drive: goes in slanted, then lies down
    A = np.radians(20 * a)
    check('drive %d degrees' % (20 * a), [('nz_m2_drive', rot(ry=-20 * a), np.add(S['m2'], (-.0400 + .0400 * np.cos(A), 0, .0400 * np.sin(A))))], [plate(0)])
for q in (.012, .008, .004, .001):                                               # drive: slides along its own slant into the lips
    A = np.radians(20)
    check('drive slides %.0f mm' % (q * 1000), [('nz_m2_drive', rot(ry=-20), np.add(S['m2'], (-.04 + (.04 + q) * np.cos(A), 0, (.04 + q) * np.sin(A))))], [plate(0)])
full = [plate(0), arm(0), chip, pair, drive]
for z in (.012, .006, .001):
    tool = lambda c: ('nz_prop_screwdriver', rot(rx=180), np.add(c, (0, 0, .1779 + .0024 + z)))  # noqa: E731
    for x in (-.044, .044):
        for y in (-.044, .044):
            check('cooler screw', [tool(np.add(S['cooler'], (x, y, .0076)))], full + clip(0) + [('nz_cpu_cooler', I, S['cooler'])])
    check('drive screw', [tool(np.add(S['m2'], (.0405, 0, .0010)))], full + clip(0) + [('nz_cpu_cooler', I, S['cooler'])])
    for x, y in props.SCREWS:
        check('board screw', [tool((x, y, props.SCREW_Z))])
if len(sys.argv) > 2:                                                             # the moves the script really makes, frame by frame
    rec = json.load(open(sys.argv[2]))
    seat = np.array(rec.pop('seat'))
    for slot, moves in rec.items():
        there, frames, last = {}, 0, {}
        done = {'cpu': [], 'ram': [plate(0), arm(0), chip, ('nz_cpu_cooler', I, S['cooler'])], 'm2': [plate(0), arm(0), chip, ('nz_cpu_cooler', I, S['cooler']), pair] + clip(0)}[slot]
        for m, e, x, y, z, rx, ry, rz in moves:
            n = m[2:]
            if n not in part or n in ('nz_prop_screwdriver', 'nz_mobo_v2'):
                continue
            t, R = np.array((x, y, z)) - seat, rot(rz=rz) @ rot(rx=rx) @ rot(ry=ry)
            if n == 'nz_ram_pair' or n in [d[0] for d in done]:
                continue                                                          # drawn in place by the world, not moved by hand
            there[e] = (n, R, t)
            if e in last and np.abs(last[e][1] - t).max() < 4e-4 and np.abs(last[e][0] - R).max() < .006:
                continue
            for k in [k for k, v in there.items() if k != e and v[0] == n and np.abs(v[2] - t).max() < 1e-3 and np.abs(v[1] - R).max() < .02]:
                there.pop(k)                                                      # the finished part is handed over to the world
            last[e], frames = (R, t), frames + 1
            check('script %s' % slot, [there[e]], done + [v for k, v in there.items() if k != e])
        print('%s: %d recorded positions, %d models' % (slot, frames, len(there)))
        bad += frames < 40
print('%d contacts' % bad)


def stage(name, parts):
    out = {}
    for n, R, t in [('nz_mobo_v2', I, (0, 0, 0))] + parts:
        for g in load(n):
            o = out.setdefault(g['mat'], dict(mat=g['mat'], tex=g['tex'], nrm=g.get('nrm'), em=g['em'], p=[], n=[], uv=[], t=[], c=[], i=[]))
            k = len(o['p']) // 3
            o['p'] += (np.reshape(g['p'], (-1, 3)) @ R.T + t).ravel().tolist(); o['n'] += (np.reshape(g['n'], (-1, 3)) @ R.T).ravel().tolist()
            o['uv'] += g['uv']; o['t'] += g['t']; o['c'] += g['c']; o['i'] += [i + k for i in g['i']]
    v = np.concatenate([np.reshape(o['p'], (-1, 3)) for o in out.values()])
    json.dump(dict(name=name, min=v.min(0).tolist(), max=v.max(0).tolist(), lods=[list(out.values())]), open(os.path.join(B, 'preview', name + '.json'), 'w'))


stage('check_board_open', [plate(O['latch']), arm(O['lever']), ('nz_cpu_chip', I, up('cpu', .045, -.015))] + clip(O['clips']) + [('nz_ram_stick', I, up('ram', 0) - (P.RAM_DX, 0, 0)), ('nz_ram_stick', I, up('ram', .035) + (P.RAM_DX, 0, 0)), ('nz_m2_drive', rot(ry=-20), np.add(S['m2'], (-.0024 + .0120, 0, .0137 + .0044)))])
stage('check_board_cpu', [plate(0), arm(0), chip, pair, drive] + clip(0))
stage('check_board_full', [plate(0), arm(0), chip, pair, drive, ('nz_cpu_cooler', I, S['cooler'])] + clip(0))
sys.exit(1 if bad else 0)
