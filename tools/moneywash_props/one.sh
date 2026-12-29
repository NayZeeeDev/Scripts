# rebuild and render only what matches: one.sh <filter> <views>
python3 - "$1" <<'PY'
import sys,re; sys.argv=['x']+sys.argv[1:]
import build,props
from concurrent.futures import ProcessPoolExecutor
names=[n for n in props.P if n.startswith('nzmw_') and re.search(sys.argv[1],n)]
with ProcessPoolExecutor(4) as ex: list(ex.map(build.make,[(n,'out') for n in names]))
print(len(names))
PY
NODE_ROOT=$PWD/nroot VIEWS=$2 node render.mjs out r "$1" | tail -3
