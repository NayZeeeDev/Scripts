"""Writes tests/ui-config.json: the settings the page receives in game, taken from config.lua."""
import json, pathlib, lupa.lua54 as lupa
here = pathlib.Path(__file__).resolve().parent; res = here.parent / 'nz-salon'
L = lupa.LuaRuntime(); L.execute((res / 'plan.lua').read_text()); L.execute((res / 'config.lua').read_text()); L.execute((res / 'shared/logic.lua').read_text())
src = (res / 'client/core.lua').read_text(); a = src.index("UI.on('ready'"); body = src[src.index('return {', a):src.index('end)', a)]
def py(v):
    if lupa.lua_type(v) != 'table': return v
    k = list(v.keys()); return [py(v[i]) for i in range(1, len(k) + 1)] if k and all(isinstance(x, int) for x in k) else {str(x): py(v[x]) for x in k}
(here / 'ui-config.json').write_text(json.dumps(py(L.execute(body))))
