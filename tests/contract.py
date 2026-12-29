"""Checks that the page and the game agree: python tests/contract.py
Every message sent has a handler, every callback used exists, and every server request is real."""
import pathlib, re, sys
web, res = (pathlib.Path(__file__).resolve().parent.parent / 'nz-salon' / p for p in ('web/js', '.'))
js = {f: f.read_text() for f in web.rglob('*.js') if f.name != 'mock.js'}; J = '\n'.join(js.values())
C = '\n'.join(f.read_text() for f in (res / 'client').glob('*.lua')); S = '\n'.join(f.read_text() for f in (res / 'server').glob('*.lua')); mock = (web / 'mock.js').read_text()
sent, heard = set(re.findall(r"UI\.send\('([^']+)'", C)), set(re.findall(r"Nui\.on\('([^']+)'", J))
offered = set(re.findall(r"UI\.on\('([^']+)'", C)); used = set(re.findall(r"(?:Nui\.)?post\('([^']+)'", J)) | {'consult:accept', 'consult:decline', 'queue:accept', 'book:accept'}
used |= {x for f in js.values() for x in re.findall(r"act\('((?:mix|stock):[^']+)'", f)}
rpc, real = set(re.findall(r"(?:Nui\.rpc|Desk\.act|this\.act)\('([^']+)'", J)), set(re.findall(r"RPC\.on\('([^']+)'", S))
bad = [f'game sends "{x}", page ignores it' for x in sent - heard] + [f'page waits for "{x}", game never sends it' for x in heard - sent] + [f'page posts "{x}", game has no callback' for x in used - offered] + [f'game offers "{x}", page never uses it' for x in offered - used] + [f'page requests "{x}", server has none' for x in rpc - real]
bad += [f'mock does not show "{x}"' for x in sent if f"'{x}'" not in mock and f'"{x}"' not in mock and x not in ('setup', 'chair', 'printing', 'alert', 'toast', 'countdown', 'retail', 'stock')]
bad += [f'client calls "{x}", server has none' for x in set(re.findall(r"\bCall\('([^']+)'", C)) - real]
print('\n'.join(sorted(bad)) if bad else f'Contract holds: {len(sent)} messages, {len(offered)} callbacks, {len(rpc)} page requests.'); sys.exit(bool(bad))
