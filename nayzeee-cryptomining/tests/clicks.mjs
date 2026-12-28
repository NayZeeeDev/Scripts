// Presses every button of every page and reports script errors, unknown actions and undefined/NaN texts:
// node tests/clicks.mjs [requests.json]   (needs playwright). VIEWS=a,b limits it. The file gets every request the
// pages sent; tests/requests.lua checks them against the rules of the real server.
import http from 'node:http'; import fs from 'node:fs'; import path from 'node:path'; import { createRequire } from 'node:module'; import { fileURLToPath } from 'node:url';
const { chromium } = createRequire(path.join(process.env.NODE_ROOT || process.cwd(), 'x.js'))('playwright');
const root = path.join(path.dirname(fileURLToPath(import.meta.url)), '..'), html = path.join(root, 'html');
const T = { '.html': 'text/html', '.js': 'text/javascript', '.css': 'text/css', '.png': 'image/png', '.woff2': 'font/woff2', '.wav': 'audio/wav' };
let bad = 0; const fail = (t) => { bad++; console.log('  ' + t); };

// 1. requests: whatever the page asks for has to be let through by the client and known to the server
const js = fs.readFileSync(path.join(html, 'app.js'), 'utf8'), nui = fs.readFileSync(path.join(root, 'client/nui.lua'), 'utf8');
const lua = (d) => fs.readdirSync(path.join(root, d)).map((f) => fs.readFileSync(path.join(root, d, f), 'utf8')).join('\n'), client = lua('client'), server = lua('server');
const pass = nui.slice(nui.indexOf('local PASS'), nui.indexOf('PASS[n]'));
const asked = [...js.matchAll(/(ask|adminDo)\('([\w:]+)'/g)].map((m) => (m[1] === 'ask' ? '' : 'admin:') + m[2]).filter((n) => !n.endsWith(':'));
for (const n of new Set(asked)) {
  if (!pass.includes(`'${n}'`)) fail(`request ${n} is not on the client list`);
  if (!server.includes(`Register('${n}'`) && !(n.startsWith('admin:') && server.includes(`admin('${n.slice(6)}'`))) fail(`request ${n} is unknown to the server`);
}
for (const n of new Set([...js.matchAll(/post\('([\w:]+)'/g)].map((m) => m[1]))) if (!client.includes(`RegisterNUICallback('${n}'`)) fail(`page calls ${n}, the client has no such callback`);
const msgs = new Set([...client.matchAll(/action = '(\w+)'/g)].map((m) => m[1])), MSG = js.slice(js.indexOf('const MSG = {'));
for (const n of msgs) if (!new RegExp(`\\b${n}[(:,]`).test(MSG)) fail(`message ${n} is not handled by the page`);

// 2. every button
const srv = http.createServer((q, s) => { const f = path.join(html, decodeURIComponent(q.url.split('?')[0]).replace(/^\/$/, '/index.html')); if (!fs.existsSync(f)) { s.statusCode = 404; return s.end(); } s.setHeader('content-type', T[path.extname(f)] || 'text/plain'); fs.createReadStream(f).pipe(s); }).listen(0);
await new Promise((r) => srv.once('listening', r)); const url = `http://127.0.0.1:${srv.address().port}/`;
const views = (process.env.VIEWS || 'start,guide,tips,help,desktop,overview,upgrades,planner,picker,gpumix,market,used,storage,rigs,tune,care,repair,power,cooling,wallet,exchange,pools,contracts,colo,security,crew,cctv,keypad,panel,dark,service,meter,entrance,sale,invited,admin,gear,economy,coins,prices,bench').split(',');
const br = await chromium.launch(), sent = []; let presses = 0;
await Promise.all([0, 1, 2].map(async () => {
  for (let v; (v = views.shift());) {
    const pg = await br.newPage({ viewport: { width: 1920, height: 1080 } }), errs = new Set(); let last = 'start';
    await pg.exposeFunction('SENT', (j) => sent.push(j));
    pg.on('pageerror', (e) => errs.add(`${last}: ${e.message}`));
    const load = async () => { await pg.goto(url + '?view=' + v); await pg.waitForTimeout(350);
      await pg.evaluate(() => { const m = window.MOCK; window.MOCK = (n, a) => { if (n === 'request') window.SENT(JSON.stringify(a)); return m(n, a); }; for (let i = 0; i < 2; i++) for (const k of new Set([...document.querySelectorAll('input[data-key]:not([type=number])')].map((e) => e.dataset.key))) { const e = document.querySelector(`input[data-key="${k}"]`); if (e && !e.value && !/text|search/.test(k)) { e.value = k === 'bpname' ? 'Test build' : k === 'tprice' ? '12' : k === 'tamount' ? '5' : '4711'; e.dispatchEvent(new Event('input', { bubbles: true })); } } const s = document.querySelector('select[data-key=rent]'); if (s && s.options[1]) { s.value = s.options[1].value; for (const t of ['input', 'change']) s.dispatchEvent(new Event(t, { bubbles: true })); } }); };
    const scan = () => pg.evaluate(() => {
      const out = { keys: [], bad: [] };
      for (const e of document.querySelectorAll('[data-act]')) { const d = e.dataset; if (!window.NZ_ACT[d.act]) out.bad.push('no such action: ' + d.act); if (!e.disabled) out.keys.push(['act', 'v', 'n', 'p'].map((k) => d[k] ?? '').join('|')); }
      for (const m of document.body.innerText.matchAll(/.{0,30}(undefined|NaN|\[object|null|Infinity).{0,30}/g)) out.bad.push('text: ' + m[0]);
      return out;
    });
    const press = (k) => pg.evaluate((k) => { const e = [...document.querySelectorAll('[data-act]')].find((e) => !e.disabled && ['act', 'v', 'n', 'p'].map((x) => e.dataset[x] ?? '').join('|') === k); if (e) e.click(); return !!e; }, k);
    await load(); const first = await scan(); first.bad.forEach((x) => errs.add(x));
    // of long lists (parts, cards) three of a kind are enough
    const seen = {}, todo = [...new Set(first.keys)].filter((k) => { const a = k.split('|')[0]; if (a === 'app' && v !== 'desktop') return false; seen[a] = (seen[a] || 0) + 1; return seen[a] <= (/^(take|resell|offer|store|sv-pick|place|add|qty|pick|plan-pick|gpu|rig|unlist|toggle)$/.test(a) ? 3 : 14); });
    for (const k of todo) {
      last = k; if (!(await press(k))) { await load(); if (!(await press(k))) continue; }
      presses++; await pg.waitForTimeout(95);
      const modal = await pg.evaluate(() => { const y = document.querySelector('#modal [data-act=modal-yes]'); if (y) y.click(); return !!y; });
      if (modal) await pg.waitForTimeout(95);
      (await scan()).bad.forEach((x) => errs.add(`${k} -> ${x}`));
    }
    if (errs.size) { bad++; console.log(`${v}\n   ` + [...errs].slice(0, 12).join('\n   ')); } await pg.close();
  }
}));
if (process.argv[2]) fs.writeFileSync(process.argv[2], '[' + [...new Set(sent)].join(',\n') + ']');
await br.close(); srv.close(); console.log(`${presses} presses, ` + (bad ? `${bad} problem(s)` : 'no problems')); process.exit(bad ? 1 : 0);
