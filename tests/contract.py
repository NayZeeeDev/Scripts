"""Checks that the page and the game agree: python tests/contract.py
Every callback the page posts exists, every message sent is understood, every
screen opened is real, and every server request made by a client has a handler."""
import pathlib, re, sys
res = pathlib.Path(__file__).resolve().parent.parent / 'nayzeee-salon'
read = lambda d, x: '\n'.join(f.read_text() for f in sorted((res / d).glob(x)))
C, S, app, extras = read('client', '*.lua'), read('server', '*.lua'), (res / 'web/app.js').read_text(), (res / 'web/extras.js').read_text()
used = set(re.findall(r"\bsend\(\s*'(\w+)'", app)) | {'hire', 'declineApplicant', 'ready', 'portraitReady'}
offered = set(re.findall(r"UI\.on\('(\w+)'", C))
screens = set(re.findall(r'(\w+): ', re.search(r'const screens = \{(.*?)\};', app, re.S)[1]))
opened = set(re.findall(r"UI\.open\('(\w+)'", C)) | set(re.findall(r"screen = '(\w+)'", C))
sent = set(re.findall(r"action = '(\w+)'", C)); heard = set(re.search(r"!\[(.*?)\]\.includes\(m\.action\)", app)[1].replace("'", '').split(', ')) | set(re.findall(r'(\w+): \(m\) =>', extras))
fields = set(re.findall(r'data\.(\w+)', app)) | set(re.findall(r"'(\w+)' in data", app))
updates = {k for b in re.findall(r'UI\.update\(\{ (\w+) =', C) for k in [b]}
calls = set(re.findall(r"\bCall(?:Until)?\('([\w:]+)'", C)) | set(re.findall(r"\bact\('([\w:]+)'", C)) | set(re.findall(r"'(\w+:\w+)'(?:, \{ product|\))", C)); real = set(re.findall(r"RPC\.on\('([\w:]+)'", S))
fired = set(re.findall(r"TriggerClientEvent\('([\w:]+)'", S)); listens = set(re.findall(r"RegisterNetEvent\('([\w:]+)'", C))
calls = {c for c in calls if ':' in c or c in ('sync', 'elapsed')} - {'nz_salon:toast', 'nz_salon:rpc'}
bad = [f'page posts "{x}", game has no callback' for x in used - offered] + [f'game offers "{x}", page never uses it' for x in offered - used] + [f'game opens "{x}", page has no such screen' for x in opened - screens]
bad += [f'game sends "{x}", page ignores it' for x in sent - heard] + [f'game updates "{x}", page ignores it' for x in updates - fields] + [f'client calls "{x}", server has none' for x in calls - real] + [f'server offers "{x}", nothing calls it' for x in real - calls]
bad += [f'server fires "{x}", client does not listen' for x in fired - listens]
print('\n'.join(sorted(bad)) if bad else f'Contract holds: {len(opened)} screens, {len(offered)} callbacks, {len(real)} server requests, {len(fired)} events.'); sys.exit(bool(bad))
