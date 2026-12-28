"""Puts parts into the rack seats from props.py and writes a preview of the finished rig, to check that
everything really fits. python3 assemble.py <build folder>  ->  preview/check_rig.json"""
import json, os, sys
import numpy as np
import props
B = sys.argv[1]
load = lambda n: json.load(open(os.path.join(B, 'preview', n + '.json')))  # noqa: E731
out, lo, hi = {}, [], []


def add(name, at):
    d = load(name)
    for g in d['lods'][0]:
        o = out.setdefault(g['mat'], dict(mat=g['mat'], tex=g['tex'], em=g['em'], p=[], n=[], uv=[], t=[], i=[]))
        base = len(o['p']) // 3
        o['p'] += (np.reshape(g['p'], (-1, 3)) + at).ravel().tolist()
        for k in ('n', 'uv', 't'):
            o[k] += g[k]
        o['i'] += [i + base for i in g['i']]
    lo.append(np.add(d['min'], at)); hi.append(np.add(d['max'], at))


def rig(rack, z, cards, on=True, parts=True):
    m = props.rack_bones(rack)
    p = lambda k: np.add(m[k], (0, 0, z))  # noqa: E731
    add('nz_rack_%d' % rack, (0, 0, z))
    if parts:
        add('nz_mobo_v2', p('mb_slot')); add('nz_cpu_chip', p('cpu_slot')); add('nz_ram_pair', p('ram_slot')); add('nz_m2_drive', p('m2_slot'))
        add('nz_cpu_cooler' + ('_on' if on else ''), p('cooler_slot')); add('nz_cpu_latch', p('latch_slot')); add('nz_cpu_lever', p('lever_slot')); add('nz_ram_clips', p('clip_slot_1'))
        add('nz_psu_unit', p('psu_slot_1')); add('nz_psu_unit', p('psu_slot_2')); add('nz_cooling_bank' + ('_on' if on else ''), p('cool_slot'))
        for i in range(4):
            add('nz_rack_screw', p('screw_%02d' % (i + 1)))
    for i, c in enumerate(cards, 1):
        if c:
            add('nz_gpu_%s%s' % (c, '_on' if on else ''), p('gpu_slot_%02d' % i))
    if on:
        add('nz_rack_led_on', (0, 0, z))
    return z + props.rack_height(rack)


z = rig(20, 0, ['f140'] * 8 + [None, 'f180'] + ['f180'] * 7)
rig(10, z, ['f100'] * 5 + [None] + ['f140'] * 3, on=False)
json.dump(dict(name='check_rig', min=np.min(lo, 0).tolist(), max=np.max(hi, 0).tolist(), lods=[list(out.values())]), open(os.path.join(B, 'preview', 'check_rig.json'), 'w'))
