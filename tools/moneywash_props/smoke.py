import sys, traceback
from concurrent.futures import ProcessPoolExecutor
import props, washtex, wash, textures as t
from meshlib import Builder
def go(n):
    try:
        for l in range(3):
            b = Builder(l, t.MATS, t.ATLAS); props.P[n]['fn'](b)
        return None
    except Exception: return n + '\n' + ''.join(traceback.format_exc().split('\n')[-6:-1])
if __name__ == '__main__':
    with ProcessPoolExecutor(4) as ex: r = [x for x in ex.map(go, [n for n in props.P if n.startswith('nzmw_')]) if x]
    print(len(r), 'broken'); print('\n'.join(r[:12]))
