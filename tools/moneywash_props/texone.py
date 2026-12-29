# rebuild single textures: python3 texone.py grime,wear   (props) or name@shell
import sys, os, washtex, textures as T
from concurrent.futures import ProcessPoolExecutor
src = washtex.sources()
def job(n): return T._one(('out', 'nzmw_shells_txd' if washtex.M.get(n, {}).get('txd') == 'shell' else 'nzmw_props_txd', n, *src[n], 1.0))
if __name__ == '__main__':
    with ProcessPoolExecutor(4) as ex: list(ex.map(job, sys.argv[1].split(',')))
