# geometry only, filtered: python3 geo.py <regex>
import sys, re, build, props
from concurrent.futures import ProcessPoolExecutor
if __name__ == '__main__':
    names = [n for n in props.P if n.startswith('nzmw_') and re.search(sys.argv[1], n)]
    with ProcessPoolExecutor(4) as ex:
        for q in ex.map(build.make, [(n, 'out') for n in names]): print('%-30s %6d %6d %6d' % (q[0], *q[5]))
