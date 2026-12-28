// Screenshots and layout checks of every page: node tests/shots.mjs <out dir>   (needs playwright)
import http from 'node:http'; import fs from 'node:fs'; import path from 'node:path'; import { createRequire } from 'node:module'; import { fileURLToPath } from 'node:url';
const { chromium } = createRequire(path.join(process.env.NODE_ROOT || process.cwd(), 'x.js'))('playwright');
const html = path.join(path.dirname(fileURLToPath(import.meta.url)), '../html'), out = process.argv[2] || 'shots'; fs.mkdirSync(out, { recursive: true });
const T = { '.html': 'text/html', '.js': 'text/javascript', '.css': 'text/css', '.png': 'image/png', '.woff2': 'font/woff2' };
const srv = http.createServer((q, s) => { const f = path.join(html, decodeURIComponent(q.url.split('?')[0]).replace(/^\/$/, '/index.html')); if (!fs.existsSync(f)) { s.statusCode = 404; return s.end(); } s.setHeader('content-type', T[path.extname(f)] || 'text/plain'); fs.createReadStream(f).pipe(s); }).listen(0);
await new Promise((r) => srv.once('listening', r)); const url = `http://127.0.0.1:${srv.address().port}/`;
const views = (process.env.VIEWS || 'start,guide,tips,help,desktop,overview,upgrades,planner,picker,gpumix,market,used,storage,rigs,tune,care,repair,power,cooling,wallet,exchange,pools,contracts,colo,security,crew,cctv,keypad,panel,dark,service,meter,dust,entrance,sale,invited,admin,gear,economy,coins,prices,bench,benchwork,placing,prompt,toasts').split(',');
const br = await chromium.launch(); let bad = 0;
const jobs = [[1920, 1080], [1280, 720]].flatMap(([w, h]) => views.map((v) => [v, w, h]));
await Promise.all([0, 1, 2].map(async () => {
  for (let j; (j = jobs.shift());) {
    const [v, w, h] = j, pg = await br.newPage({ viewport: { width: w, height: h } }), errs = [];
    pg.on('pageerror', (e) => errs.push(e.message)); pg.on('console', (m) => { if (m.type() === 'error') errs.push(m.text()); }); pg.on('requestfailed', (r) => errs.push('failed ' + r.url())); pg.on('response', (r) => { if (r.status() >= 400) errs.push(r.status() + ' ' + r.url()); });
    await pg.goto(url + '?view=' + v); await pg.waitForTimeout(900);
    // anything sticking out of the screen, out of its card, or cut off without an ellipsis or a scrollbar
    errs.push(...await pg.evaluate(() => {
      const r = [], W = innerWidth, H = innerHeight;
      for (const e of document.querySelectorAll('body *')) {
        const b = e.getBoundingClientRect(), s = getComputedStyle(e); if (!b.width || [...e.children].some((c) => c.matches('.tick,.mini>.tick,.bench,.ico>em')) || s.visibility === 'hidden' || e.closest('.tick') || e.closest('.life')) continue;
        if (b.right > W + 1 || b.bottom > H + 1 || b.left < -1 || b.top < -1) { let p = e.parentElement, sc = false; while (p) { if (/(auto|scroll|hidden)/.test(getComputedStyle(p).overflowY)) { sc = p !== document.body; if (sc) break; } p = p.parentElement; } if (!sc) r.push(`off screen: ${e.className || e.tagName}`); }
        if (e.scrollWidth > e.clientWidth + 2 && s.display !== 'inline' && !/(auto|scroll)/.test(s.overflowX) && s.textOverflow !== 'ellipsis' && !/^(svg|path|INPUT|SELECT|I|HTML|BODY)$/i.test(e.tagName)) r.push(`too wide: .${e.className || e.tagName} "${e.textContent.trim().slice(0, 40)}" ${e.scrollWidth}>${e.clientWidth}`);
        if (e.scrollHeight > e.clientHeight + 2 && s.display !== 'inline' && !/(auto|scroll)/.test(s.overflowY) && s.textOverflow !== 'ellipsis' && /(card|screen|body|mini|btn|chip|split|col|stat)/.test(e.className)) r.push(`too tall: .${e.className} ${e.scrollHeight}>${e.clientHeight}`);
      }
      return [...new Set(r)].slice(0, 12);
    }));
    await pg.screenshot({ path: path.join(out, `${v}_${h}.png`) }); if (errs.length) { bad++; console.log(`${v} ${w}x${h}\n   ` + errs.join('\n   ')); } await pg.close();
  }
}));
await br.close(); srv.close(); console.log(bad ? `${bad} view(s) with problems` : 'all views clean'); process.exit(bad ? 1 : 0);
