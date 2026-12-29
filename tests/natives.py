"""Check every native the resource calls against the official FiveM typings.

Usage: python tests/natives.py <node_modules dir holding @citizenfx/client and @citizenfx/server>
Reports calls to functions that do not exist, and calls with too many arguments.
"""
import re, sys, pathlib

root = pathlib.Path(__file__).resolve().parent.parent / 'nayzeee-salon'
mods = pathlib.Path(sys.argv[1]) / '@citizenfx'
LUA = set('''print type tostring tonumber pairs ipairs next select error pcall assert setmetatable getmetatable require
CreateThread Wait SetTimeout RegisterNetEvent AddEventHandler TriggerEvent TriggerServerEvent TriggerClientEvent
TriggerLatentServerEvent TriggerLatentClientEvent RegisterNUICallback RegisterCommand vector2 vector3 vector4 joaat Player Entity
AddStateBagChangeHandler SendNUIMessage'''.split())

def params(s):
    """Split a parameter or argument list at top-level commas."""
    out, depth, cur, q = [], 0, '', None
    for ch in s:
        if q:
            cur += ch
            if ch == q: q = None
            continue
        if ch in '\'"': q = ch
        elif ch in '([{': depth += 1
        elif ch in ')]}': depth -= 1
        if ch == ',' and depth == 0: out.append(cur); cur = ''
        else: cur += ch
    if cur.strip(): out.append(cur)
    return out

def load(*files):
    d = {}
    for f in files:
        for m in re.finditer(r'declare function (\w+)\((.*?)\):', f.read_text()):
            d[m[1]] = max(d.get(m[1], 0), len(params(m[2])))
    return d

def body(src, i):
    depth, j = 1, i
    while depth and j < len(src):
        depth += {'(': 1, ')': -1}.get(src[j], 0); j += 1
    return src[i:j - 1]

natives = {
    'client': load(mods / 'client/natives_universal.d.ts', mods / 'client/index.d.ts'),
    'server': load(mods / 'server/natives_server.d.ts', mods / 'server/index.d.ts'),
}
files = {s: [root / f'bridge/{s}.lua', *sorted((root / s).glob('*.lua'))] for s in natives}
shared = [*sorted((root / 'config').glob('*.lua')), root / 'shared/logic.lua']
bad = 0
for side, paths in files.items():
    texts = {p: re.sub(r'--[^\n]*', '', p.read_text()) for p in shared + paths}
    own = set(re.findall(r'(?:function|local)\s+([A-Z]\w*)', ' '.join(texts.values()))) | set(re.findall(r'^([A-Z]\w*)\s*=', '\n'.join(texts.values()), re.M))
    seen = set()
    for p, t in texts.items():
        for m in re.finditer(r'(?<![\w.:])([A-Z]\w+)\(', t):
            n = m[1]
            if n in LUA or n in own or n.isupper() or re.fullmatch(r'[A-Z_]+', n): continue   # SQL functions are all capitals
            seen.add(n)
            line = t[:m.start()].count('\n') + 1
            if n not in natives[side]:
                bad += 1; print(f'{p.relative_to(root)}:{line}: {n} is not a {side} native')
            elif len(params(body(t, m.end()))) > natives[side][n] + 1:
                bad += 1; print(f'{p.relative_to(root)}:{line}: {n} takes {natives[side][n]} arguments')
    print(f'{side}: {len(seen)} natives checked')
sys.exit(1 if bad else 0)
