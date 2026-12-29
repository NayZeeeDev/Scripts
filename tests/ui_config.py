"""Copies the settings the page receives in game from config.lua into web/js/mock.js, so the page works in a browser."""
import json, pathlib, lupa.lua54 as lupa
here = pathlib.Path(__file__).resolve().parent; res = here.parent / 'nz-salon'
L = lupa.LuaRuntime(); L.execute((res / 'config.lua').read_text()); L.execute((res / 'shared/logic.lua').read_text())
src = (res / 'client/core.lua').read_text(); a = src.index("UI.on('ready'"); body = src[src.index('return {', a):src.index('end)', a)]
def py(v):
    if lupa.lua_type(v) != 'table': return v
    k = list(v.keys()); return [py(v[i]) for i in range(1, len(k) + 1)] if k and all(isinstance(x, int) for x in k) else {str(x): py(v[x]) for x in k}
p = res / 'web/js/mock.js'; t = p.read_text(); a, b = '/* config:start */', '/* config:end */'
p.write_text(t[:t.index(a) + len(a)] + ' ' + json.dumps(py(L.execute(body))) + ' ' + t[t.index(b):])
