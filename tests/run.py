"""Run the simulator scenarios, each in its own process and database.

    python tests/run.py            all of them, in parallel
    python tests/run.py nails      one

Needs: lupa, pymysql, and mariadbd on PATH. A throwaway server is started in a
temporary directory and stopped at the end.
"""
import json, os, pathlib, re, shutil, subprocess, sys, tempfile, time, decimal, datetime

HERE = pathlib.Path(__file__).resolve().parent
RES = HERE.parent / 'nayzeee-salon'

def child(name, sock):
    import pymysql, lupa.lua54 as lupa
    from pymysql.cursors import DictCursor
    root = pymysql.connect(unix_socket=sock, user='root', autocommit=True)
    root.cursor().execute(f'CREATE DATABASE t_{name}')
    db = pymysql.connect(unix_socket=sock, user='root', database=f't_{name}', autocommit=True, cursorclass=DictCursor, charset='utf8mb4')
    L = lupa.LuaRuntime(unpack_returned_tuples=True)

    def to_lua(v):
        if isinstance(v, dict): return L.table_from({k: to_lua(x) for k, x in v.items() if x is not None})
        if isinstance(v, (list, tuple)): return L.table_from([to_lua(x) for x in v])
        if isinstance(v, decimal.Decimal): return float(v)
        if isinstance(v, datetime.datetime): return int(v.timestamp() * 1000)
        return v
    def to_py(v):
        if lupa.lua_type(v) != 'table': return v
        keys = list(v.keys())
        if not keys: return []
        if sorted(map(str, keys)) == sorted(map(str, range(1, len(keys) + 1))): return [to_py(v[i]) for i in range(1, len(keys) + 1)]
        return {str(k): to_py(v[k]) for k in keys}

    def sql(kind, q, args=None):
        n = q.count('?')
        vals = [args[i] if args is not None else None for i in range(1, n + 1)]
        assert args is None or all(v is not None for v in vals), f'nil parameter in: {q}'
        c = db.cursor()
        c.execute(q.replace('%', '%%').replace('?', '%s'), vals) if n else c.execute(q)
        if kind == 'insert': return c.lastrowid
        if kind == 'update': return c.rowcount
        rows = c.fetchall()
        for r in rows:
            if 'present' in r: r['present'] = bool(r['present'])   # oxmysql returns TINYINT(1) as a boolean
        if kind == 'single': return to_lua(rows[0]) if rows else None
        if kind == 'scalar': return next(iter(rows[0].values())) if rows else None
        return to_lua(rows)

    L.execute((HERE / 'sim.lua').read_text())
    Sim = L.globals().Sim
    Sim.read = lambda f: (RES / f).read_text()
    Sim.sql = sql
    Sim.compiled = L.table_from({f.stem: True for f in (HERE.parent / 'nayzeee-salon-map/stream').glob('*.ydr')})
    Sim.json = L.table_from({'encode': lambda v: json.dumps(to_py(v)), 'decode': lambda s: to_lua(json.loads(s))})
    def bank(src, amount):
        sql('query', "INSERT INTO nzsalon_wallet (identifier, bank) VALUES (?, ?) ON DUPLICATE KEY UPDATE bank = VALUES(bank)", {1: f'license:{src}', 2: amount})
    Sim.bank = bank
    man = (RES / 'fxmanifest.lua').read_text()
    lst = lambda key: L.table_from([f for f in re.findall(r"'([^']+)'", re.search(key + r'\s*\{(.*?)\}', man, re.S)[1]) if f[0] != '@'])
    Sim.files = L.table_from({k: lst(k + '_scripts') for k in ('shared', 'client', 'server')})
    # The wallet table has to exist before players join.
    for st in re.sub(r'--[^\n]*', '', (RES / 'sql/salon.sql').read_text()).split(';'):
        if st.strip(): db.cursor().execute(st)
    L.execute((HERE / 'common.lua').read_text())
    errs = []
    try: L.execute((HERE / 'scenarios' / f'{name}.lua').read_text())
    except lupa.LuaError as e: errs.append(str(e)); print(e)
    errs += list(Sim.errors.values())
    for e in errs: print('ERROR', e)
    log = Sim.log or ''
    for line in log.splitlines():
        if 'failed' in line: print('LOG', line); errs.append(line)
    sys.exit(1 if errs else 0)

if len(sys.argv) > 2 and sys.argv[1] == '--child':
    child(sys.argv[2], sys.argv[3])

names = sys.argv[1:] or sorted(p.stem for p in (HERE / 'scenarios').glob('*.lua'))
tmp = tempfile.mkdtemp(prefix='nzdb')
os.chmod(tmp, 0o777)
sock = f'{tmp}/s.sock'
as_root = ['--user=root'] if os.geteuid() == 0 else []
subprocess.run(['mariadb-install-db', '--no-defaults', f'--datadir={tmp}/d', '--auth-root-authentication-method=normal', '--skip-test-db', *as_root], check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
srv = subprocess.Popen(['mariadbd', '--no-defaults', f'--datadir={tmp}/d', f'--socket={sock}', '--skip-networking', '--innodb-flush-log-at-trx-commit=0', *as_root], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
try:
    for _ in range(100):
        if os.path.exists(sock): break
        time.sleep(0.1)
    t = time.time()
    kids = {n: subprocess.Popen([sys.executable, __file__, '--child', n, sock], stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True) for n in names}
    bad = 0
    for n, k in kids.items():
        try: out, _ = k.communicate(timeout=100)
        except subprocess.TimeoutExpired: k.kill(); out = k.communicate()[0] + 'TIMED OUT'
        ok = k.returncode == 0; bad += not ok
        print(f"{'PASS' if ok else 'FAIL'} {n}\n" + ''.join(f'    {l}\n' for l in out.strip().splitlines()[-40:]), end='')
    print(f'{len(kids) - bad}/{len(kids)} scenarios passed in {time.time() - t:.0f}s')
finally:
    srv.terminate(); srv.wait(); shutil.rmtree(tmp, ignore_errors=True)
sys.exit(1 if bad else 0)
