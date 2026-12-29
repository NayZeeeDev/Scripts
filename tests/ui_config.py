"""Writes what the game sends the page at start (client/ui.lua, 'ready') to tests/catalog.json,
and checks that the page's own demo lists are the same as the config."""
import json, pathlib, re, sys, lupa.lua54 as lupa
here = pathlib.Path(__file__).resolve().parent; res = here.parent / 'nayzeee-salon'
L = lupa.LuaRuntime()
for f in ('config/main.lua', 'config/services.lua', 'config/salons.lua', 'shared/logic.lua'): L.execute((res / f).read_text())
L.execute("UI = {} function UI.hex(c) return ('#%02x%02x%02x'):format(c[1], c[2], c[3]) end function UI.on(_, fn) ready = fn end")
src = (res / 'client/ui.lua').read_text(); L.execute(src[src.index("UI.on('ready'"):])
def py(v):
    if lupa.lua_type(v) != 'table': return v
    k = list(v.keys()); return [py(v[i]) for i in range(1, len(k) + 1)] if k and all(isinstance(x, int) for x in k) else {str(x): py(v[x]) for x in k}
cat = py(L.eval('ready()'))['catalog']; (here / 'catalog.json').write_text(json.dumps(cat))
app = (res / 'web/app.js').read_text()
def js(name): return json.loads(re.sub(r',\s*\]', ']', re.search(r'\b%s(?: =|:) (\[.*?\])' % name, app, re.S)[1].replace("'", '"')))
want = {'pigments': [d['name'] for d in cat['dyes']], 'dyes': [d['hex'] for d in cat['dyes']], 'shades': [d['name'] for d in cat['polishes']], 'polish': [d['hex'] for d in cat['polishes']],
    'styles': [d['name'] for d in cat['cuts']], 'cuts': [d['size'] for d in cat['cuts']], 'shapes': [d['name'] for d in cat['shapes']], 'art': [d['name'] for d in cat['designs']]}
bad = [k for k, v in want.items() if js(k) != v]
pr = app[app.index('const prices'):app.index('const steps')]
for k, l in (('cuts', cat['cuts']), ('dyes', cat['dyes']), ('shapes', cat['shapes'])):
    if json.loads(re.search(k + r': (\[.*?\])', pr)[1]) != [d['price'] for d in l]: bad.append('prices.' + k)
print('Page and config differ: ' + ', '.join(bad) if bad else 'The page lists match the config.'); sys.exit(bool(bad))
