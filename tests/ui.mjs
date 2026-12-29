// Drives every screen with a stand-in for the game. Fails on page errors,
// overflow, a wrong request or injected markup.
//   node tests/ui.mjs <screenshot folder>
import { createRequire } from 'module';
import { readFileSync } from 'fs';
const { chromium } = createRequire(import.meta.url)('playwright');
const out = process.argv[2] || '.', web = new URL('../nz-salon/web/index.html', import.meta.url).href;
const cfg = JSON.parse(readFileSync(new URL('./ui-config.json', import.meta.url)));
const stock = {}; cfg.dyes.forEach((d, i) => { stock[`dye_${d.id}`] = [i === 7 ? 0 : 5 - (i % 4), 1, i % 3]; }); cfg.polishes.forEach((d, i) => { stock[`polish_${d.id}`] = i === 2 ? [0, 0, 1] : [5 - (i % 5), 1, i % 2]; }); cfg.retail.forEach((d, i) => { stock[`retail_${d.id}`] = i === 4 ? [0, 0, 2] : [5 - i, 1, i]; });
const pic = 'data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAEAAAABACAYAAACqaXHeAAABa0lEQVR4nO2ZuxHCQBBDDdUQEVAClVAJAZVQCSUQENENRJswGN9nJZ0HvRSzK+n2zjO+aTLGGGPMv7JRNH1cL6+53/anM1UTtdkv45+wgtgymkxTnfmW51uhBNBqhhECPIBeE+gQoAFkiUeGAAsgWzQqBNohOCqQAFCrhajrCVALUJMeAPq1lV3fE6AWoMYBqAWocQBqAWrSA0B/yMiu7wlQC1ADCQC1DRB1PQGowtmrhZoq6ARkiUa+WeBboFc8+rVKOQNaTTAuR2iHYK0Z1s0Q/W7wtjssftA4Pu80XZRGJabnQIcBK95jeg5EGJAzAGEeVTc1UZTxb2RNQ9oEMM1n9ksJgG0+s293ACrzWf27AlCbD3p0NAcwivmgVU9TAKOZD1p0+YNI7R9GXf2gVl9VAKObD2p0eguoBagpDmAt4x+U6vUElDy0ttUPSnR7AtQC1DiApQfWuv+DJf2eALUANQ5ALUDN3wfwBvLLgpPNVt5/AAAAAElFTkSuQmCC';
const nails = { shape: 'almond', polish: 'coral', length: 18, addons: ['oil'] };
const skills = (...v) => Object.fromEntries(['cutting', 'colouring', 'styling', 'manicure', 'esthetics'].map((k, i) => [k, v[i]]));
const desk = { owner: true, staff: true, duty: true, hasOwner: true, ownerName: 'Ana Ruiz', open: true, onDuty: 2, bank: 4750, canOrder: true, percent: 100, stock, booking: null, application: null, visits: 3, every: 5, loyaltyOff: 0.2,
  team: [{ identifier: 'a', name: 'Ana Ruiz', owner: true, percent: 100, served: 41, duty: true, skills: skills(6, 4, 5, 7, 3) }, { identifier: 'b', name: 'Ben Okafor', percent: 35, served: 9, duty: true, skills: skills(2, 1, 2, 3, 1) }],
  apps: [{ identifier: 'c', name: '<img src=x onerror=alert(1)>', percent: 24, note: '4 years experience, evenings and weekends', portrait: pic }],
  queue: [{ id: 3, name: 'Leila Moreau', patience: 84, price: 195, items: [{ kind: 'nails', req: nails, price: 195 }] }, { id: 4, name: 'Mei Tanaka', patience: 31, price: 468, items: [{ kind: 'facial', req: { facial: 'glow', addons: [] }, price: 153 }, { kind: 'lash', req: { brow: 'arched', addons: [] }, price: 162 }] }],
  bookings: [{ id: 5, name: 'Cleo Park', bundle: 'New look', price: 612, items: [{ kind: 'cut', req: { cut: 'daphne', addons: ['finish'] }, price: 252 }, { kind: 'dye', req: { shade: 'copper', addons: ['foils'] }, price: 463 }] }] };
const day = (n) => new Date(Date.now() - n * 864e5).toISOString().slice(0, 10);
const report = { today: day(0), days: [0, 1, 2, 4, 5, 6, 8, 9, 11, 12].map((n) => ({ day: day(n), taken: String(420 + ((n * 733) % 1900)), owner: String(200 + ((n * 311) % 800)), served: 2 + (n % 7) })), kinds: [['dye', 4120], ['cut', 3310], ['nails', 2480], ['facial', 960], ['lash', 720], ['kiosk', 650], ['retail', 304]].map(([kind, taken]) => ({ kind, taken: String(taken), n: 5 })), pay: [{ name: 'Ana Ruiz', n: 22, score: '91.2', cut: '4120', tips: '880' }, { name: 'Ben Okafor', n: 9, score: '78', cut: '640', tips: '210' }], log: Array.from({ length: 16 }, (_, i) => ({ at: `28 Dec 1${i % 10}:2${i % 6}`, kind: ['dye', 'cut', 'retail', 'nails', 'kiosk'][i % 5], name: i % 5 === 4 ? '' : 'Ben Okafor', gross: 220 + i, tip: i, owner_cut: 143 })) };
const gallery = { page: 0, more: true, cards: ['cut', 'dye', 'nails', 'cut'].map((kind, i) => ({ id: i + 1, customer: ['Cleo Park', 'Mo Diaz', '<b>x</b>', 'Ivy Chen'][i], stylist: 'Ana Ruiz', kind, req: { cut: { cut: i ? 'sienna' : 'short_bob' }, dye: { shade: 'lilac', addons: ['foils'] }, nails }[kind], score: 90 - i * 9, letter: 'ABCD'[i], before: i === 2 ? null : pic, after: pic, mine: i === 0 })) };
const errors = [];
// FiveM's browser is older than the one this test runs in, so refuse newer CSS by name.
for (const f of ['style', 'panels', 'kiosk']) { const m = readFileSync(new URL(`../nz-salon/web/css/${f}.css`, import.meta.url), 'utf8').match(/[\s;{](translate|scale|rotate):|:has\(|@container|color-mix|@layer/); if (m) errors.push(`${f}.css uses ${m[0].trim()}, too new for FiveM`); }
const b = await chromium.launch();
async function session(size, run) {
  const page = await (await b.newContext({ viewport: size })).newPage();
  page.on('pageerror', (e) => errors.push(e.message)); page.on('dialog', (d) => { errors.push('script injected'); d.dismiss(); });
  await page.addInitScript(({ cfg, desk, stock, pic, report, gallery }) => {
    window.calls = []; const mix = {};
    window.mock = async (n, d) => {
      window.calls.push([n, d]);
      if (n === 'ready') return cfg;
      if (n === 'desk:refresh') return window.deskNow || desk;
      if (n === 'portrait') return { txd: 'x', url: pic };
      if (n === 'mix:pour') { mix[d.id] = (mix[d.id] || 0) + 1; return { mix: { ...mix } }; }
      if (n === 'mix:whisk') return { rgb: [170, 88, 46] };
      if (n === 'mix:strand') return { match: 91, left: 2, rgb: [170, 88, 46] };
      if (n === 'rpc' && d.name === 'owner:report') return { res: report };
      if (n === 'rpc' && d.name === 'gallery:list') return { res: gallery };
      if (n === 'rpc') return { res: { count: 3, duty: true } };
      if (n === 'stock:emergency') return { price: 90, stock };
      if (n === 'retail:buy') return { name: 'Gloss Shampoo', price: 38, stock };
      return { ok: true, res: {} };
    };
  }, { cfg, desk, stock, pic, report, gallery });
  await page.goto(web); await page.waitForTimeout(150);
  await page.addStyleTag({ content: 'body{background:linear-gradient(160deg,#8b7866,#c3b199 42%,#6b5b50 75%,#3c3532)!important}' });
  const t = {
    page, send: (action, data) => page.evaluate(([action, data]) => window.postMessage({ action, data }, '*'), [action, data]).then(() => page.waitForTimeout(330)),
    called: (n) => page.evaluate((n) => window.calls.filter((c) => c[0] === n).map((c) => c[1]), n), must: (c, m) => { if (!c) errors.push(m); },
    click: (x) => page.getByRole('button', { name: x, exact: true }).first().click(), nav: async (x) => { await page.locator('nav button', { hasText: x }).first().click(); await page.waitForTimeout(280); },
    shot: async (n) => {
      const bad = await page.evaluate(() => [...document.querySelectorAll('.panel, .screen, .float, aside, .card, .score, .item, .good, button, h1, h2, .title')].filter((e) => { const r = e.getBoundingClientRect(), s = getComputedStyle(e); return r.width && !e.closest('.bowl') && s.textOverflow !== 'ellipsis' && (r.right > innerWidth + 1 || (r.bottom > innerHeight + 1 && !e.closest('.scroll')) || e.scrollWidth > e.clientWidth + 2 || (e.matches('aside, .card, .screen, .kright, .item, button') && e.scrollHeight > e.clientHeight + 3)); }).map((e) => `${e.tagName}.${e.className}:${e.textContent.slice(0, 30)}`));
      const bare = await page.evaluate(() => [...document.querySelectorAll('.toast, #card, #pill, #shift, #prompt, #strip, #mix, #choose')].filter((e) => e.offsetWidth && !/gradient/.test(getComputedStyle(e).backgroundImage)).map((e) => e.id || e.className)); if (bare.length) errors.push(`${n}: no backing behind ${bare[0]}`);
      if (bad.length) errors.push(`${n} overflows: ${bad.slice(0, 4).join(' | ')}`);
      const names = await page.evaluate(() => document.body.innerText.match(/nayzee\S*|\bNZ\b|vanity|lumi\S*re/gi)); if (names) errors.push(`${n} shows a name: ${names[0]}`);
      await page.screenshot({ path: `${out}/${n}.png` });
    },
  };
  await run(t); await page.close();
}
const HD = { width: 1920, height: 1080 };
await Promise.all([
  session(HD, async ({ page, send, shot, click, called, must }) => {
    await send('shift', { show: true, clean: 87.5, served: 5, rating: 4.6, revenue: 1213, elapsed: 4354 }); await send('prompt', { tag: 'Bottles', title: 'Take the empty Copper', sub: 'The bin is in the stock room', key: 'E' }); await send('toast', { text: 'Delivery outside: 6 bottles.', kind: 'good' }); await shot('01-hud'); await send('prompt', null);
    await send('svcOpen', { kind: 'nails', req: { shape: 'round', polish: 'baby_pink', length: 16, addons: ['oil'] }, name: 'Leila Moreau', patience: 78, decay: 0.1 });
    await send('svc', { step: 5, steps: 8, title: 'Cut the tips to length', hint: 'Move along a tip to read its length, click to cut there', done: 3, total: 10, strip: [['Length', '18.4 mm'], ['Target', '16 mm']] }); await shot('02-manicure');
    await send('svcOpen', { kind: 'cut', req: { cut: 'fluffy', addons: ['finish'] }, name: 'Naomi Reed', patience: 45, decay: 0.1 }); await send('svc', { step: 1, steps: 1, title: 'Cut each section to length', hint: 'Click to snip at the blade line. Enter when you are done', bars: { len: [8, 34, 61], target: [8, 18, 8] }, section: 2, done: 0, total: 0, strip: [['Blade', '18.2 cm'], ['Target', '18 cm']] }); await shot('03-haircut');
    await send('svc', { strip: false }); await send('finishPick', { wanted: true }); await shot('04-finish'); await page.locator('#choose .tile').nth(1).click(); must((await called('finish:pick'))[0].id === 'silk', 'finish choice'); await send('finishPick', null);
    await send('svcOpen', { kind: 'lash', req: { brow: 'arched', addons: [] }, name: 'Mei Tanaka', patience: 88, decay: 0.1 }); await send('svc', { step: 2, steps: 3, title: 'Set the lift', hint: 'Click when the marker is centred, one eye at a time', done: 1, total: 2, sweep: 22, gauge: 0.8, strip: [['Eye', 'Second']] }); await shot('05-lash');
    await send('svcOpen', { kind: 'dye', req: { shade: 'copper', addons: ['mask', 'foils'] }, name: 'Mei Tanaka', patience: 90, decay: 0.1 }); await send('svc', { step: 2, steps: 3, title: 'Mix the formula', hint: 'Pour pigments, then whisk. Nothing blends until you stir', strip: false, done: 0, total: 0 });
    await send('mix', { stock, shade: 'copper' }); for (const p of ['Gold', 'Clear', 'Red']) { await page.locator('.pig', { hasText: p }).first().click(); await page.waitForTimeout(60); } await click('Whisk'); await page.waitForTimeout(260); await shot('06-whisk');
    const bb = await page.locator('.bowl').boundingBox(); await page.mouse.move(bb.x + 120, bb.y + 60); await page.mouse.down(); for (let i = 0; i < 160 && (await page.locator('.bowl').count()); i++) await page.mouse.move(bb.x + 120 + Math.cos(i / 3) * 70, bb.y + 120 + Math.sin(i / 3) * 70);
    await page.mouse.up(); await page.waitForTimeout(150); must((await called('mix:whisk')).length === 1, 'whisk not sent once'); await page.locator('button', { hasText: 'Strand test' }).click(); await page.waitForTimeout(250); await shot('07-mix'); await click('Lock in'); must((await called('mix:lock')).length === 1, 'lock not sent');
    await send('mix', null); await send('svcClose'); await send('countdown', 3); await shot('08-countdown'); await send('countdown', 0); await page.waitForTimeout(500);
    const full = Array.from({ length: 10 }, (_, i) => (i === 4 ? { score: 50, letter: 'D', length: 100, shape: 0, len: 16 } : { score: 100, letter: 'A', length: 100, shape: 100, len: 16 }));
    await send('results', { kind: 'nails', req: { shape: 'round', polish: 'baby_pink', length: 16 }, score: 95, letter: 'A', detail: { nails: full, rightShade: true }, gross: 162, earned: 57, tip: 41, total: 98, percent: 35, level: 3, bought: { name: 'Cuticle Serum', price: 24 } }); await page.waitForTimeout(500); await shot('09-results-nails'); await click('Done'); await page.waitForTimeout(220);
    await send('results', { kind: 'cut', req: { cut: 'sienna' }, score: 67, letter: 'C', detail: { sections: [{ score: 100, letter: 'A', len: 34, target: 34 }, { score: 82, letter: 'B', len: 27, target: 30 }, { score: 19, letter: 'F', len: 16, target: 26 }] }, paid: 213, refund: 32, visits: 4, every: 5, customer: true, stylist: 'Ana Ruiz', tips: [25, 50, 100] }); await page.waitForTimeout(500); await shot('10-results-cut'); await page.locator('.pay .quiet').nth(1).click(); await page.waitForTimeout(80); must((await called('rpc')).some((c) => c.name === 'book:tip' && c.data.amount === 50), 'tip amount'); await click('Done'); await page.waitForTimeout(220);
    await send('results', { kind: 'dye', req: { shade: 'copper' }, score: 88, letter: 'B', detail: { match: 86, coverage: 97, target: cfg.shades[5].rgb, mix: [170, 88, 46], shade: 'Copper' }, gross: 400, earned: 400, tip: 92, total: 492, percent: 100, level: 4, more: true }); await page.waitForTimeout(500); await shot('11-results-dye'); await click('Next service'); must((await called('results:close')).at(-1).next === true, 'next service'); await page.waitForTimeout(220);
    await send('results', { kind: 'facial', req: { facial: 'glow' }, score: 83, letter: 'B', detail: { parts: cfg.facialSteps.map((f, i) => ({ name: f.name, score: 98 - i * 9, letter: 'AABBC'[i] })) }, gross: 160, earned: 160, tip: 22, total: 182, percent: 100, level: 2 }); await page.waitForTimeout(500); await shot('12-results-facial'); await click('Done');
  }),
  session(HD, async ({ page, send, shot, click, called, must, nav }) => {
    await send('consult', { id: 3, name: 'Leila Moreau', quote: 'I have a wedding on Saturday.', items: [{ kind: 'nails', req: nails, price: 195 }], patience: 85, price: 195 }); await shot('20-consult'); await click('Accept client'); must((await called('consult:accept'))[0].id === 3, 'accept wrong client'); await page.waitForTimeout(220);
    await send('consult', { id: 4, name: 'Mei Tanaka', quote: 'Just treating myself today.', items: desk.queue[1].items, patience: 35, price: 315 }); await shot('21-consult-bundle'); await page.keyboard.press('Escape'); await page.waitForTimeout(220);
    await send('desk', desk); await shot('22-queue'); await nav('Book'); await shot('23-book-cut'); await click('Long'); must((await page.locator('.looks .look').count()) === 2, 'long filter');
    await page.locator('.services button', { hasText: 'Hair colour' }).click(); await page.locator('.addon').nth(1).click(); await page.waitForTimeout(260); await shot('24-book-colour'); await page.locator('.services button', { hasText: 'Manicure' }).click(); await page.waitForTimeout(260); await shot('25-book-nails');
    await page.locator('.services button', { hasText: 'Lash and brow' }).click(); await page.waitForTimeout(260); await shot('26-book-lash'); await page.locator('.services button', { hasText: 'Facial' }).click(); await page.waitForTimeout(260); await shot('27-book-facial');
    await page.locator('.services button', { hasText: 'New look' }).click(); await page.waitForTimeout(260); await shot('28-book-bundle'); await page.locator('aside .primary').click(); await page.waitForTimeout(100); const bk = (await called('book:create'))[0]; must(bk.bundle === 'new_look' && bk.items.dye.addons[0] === 'foils' && bk.items.cut.cut, 'bundle contents');
    await nav('Lookbook'); await page.waitForTimeout(200); await shot('29-gallery'); await page.locator('.shot .primary').nth(1).click(); await page.waitForTimeout(200); must((await page.locator('aside h2').innerText()) === 'Lilac', 'book this look');
    await nav('Inventory'); await page.getByLabel('One more Ash').click(); await page.getByLabel('One more Lash Serum').click(); await shot('30-inventory'); await click('Order delivery'); await page.waitForTimeout(80); const od = (await called('rpc')).find((c) => c.name === 'stock:order'); must(od.data.items.dye_ash === 1 && od.data.items.retail_lash_serum === 1 && Object.keys(od.data.items).length === 2, 'order contents');
    await nav('Team'); await shot('31-team'); await nav('Hire'); await shot('32-hire'); await nav('Reports'); await page.waitForTimeout(250); await page.locator('.col').nth(5).hover(); await page.waitForTimeout(250); await shot('33-reports'); await page.keyboard.press('Escape'); await page.waitForTimeout(220); must((await called('desk:close')).length === 1, 'esc closes the desk');
  }),
  session(HD, async ({ page, send, shot, click, called, must, nav }) => {
    const guest = { ...desk, owner: false, staff: false, duty: false, canOrder: false, bookings: [], queue: [], apps: [], visits: 4 }; await page.evaluate((g) => { window.deskNow = g; }, guest);
    await send('desk', guest); await shot('40-guest'); await nav('Work here'); await click('Take my photo'); await page.waitForTimeout(200); await page.locator('textarea').fill('4 years experience'); await shot('41-apply'); await click('Send application'); await page.waitForTimeout(80); const ap = (await called('rpc')).find((c) => c.name === 'staff:apply'); must(ap && ap.data.portrait.startsWith('data:image/jpeg') && ap.data.note === '4 years experience', 'application contents'); await page.keyboard.press('Escape'); await page.waitForTimeout(220);
    await send('polishPick', { stock, want: 'coral' }); await shot('42-polish'); await page.keyboard.press('Escape'); await page.waitForTimeout(220); await send('retail', { stock }); await shot('43-retail'); await page.getByLabel('Buy Gloss Shampoo').click(); must((await called('retail:buy'))[0].product === 'retail_shampoo', 'retail product'); await page.keyboard.press('Escape'); await page.waitForTimeout(220);
    await send('photo', { slot: 'before', txd: 'x', url: pic }); await send('reveal', { txd: 'x', url: pic, kind: 'cut', req: { cut: 'daphne' }, score: 96, stylist: 'Ana Ruiz' }); await page.waitForTimeout(200); await shot('44-reveal'); await click('Add to lookbook'); await page.waitForTimeout(80); const sv = (await called('rpc')).find((c) => c.name === 'booth:save'); must(sv && sv.data.before && sv.data.after, 'both photos saved'); await page.waitForTimeout(250);
    await send('kiosk', { bank: 4750, wearing: { s: 'square', c: 'hot_pink', d: 'glitter' } }); await shot('45-kiosk'); await page.getByLabel('Checkerboard').click(); await page.getByLabel('Coffin').click(); await page.getByLabel('Sky Blue').click(); await page.mouse.move(420, 380); await page.waitForTimeout(280); await shot('46-kiosk-design'); await click('Print my nails'); const k = (await called('kiosk:print'))[0]; must(k.design === 'checkerboard' && k.shape === 'coffin' && k.colour === 'sky_blue', 'print contents');
  }),
  session({ width: 1280, height: 720 }, async ({ page, send, shot }) => { await send('kiosk', { bank: 40 }); await shot('50-kiosk-720p'); await page.keyboard.press('Escape'); await page.waitForTimeout(220); await send('desk', desk); await shot('51-desk-720p'); }),
  session({ width: 1440, height: 1080 }, async ({ page, send, shot, nav }) => { await send('mix', { stock, shade: 'smoke' }); await shot('52-mix-4x3'); await send('mix', null); await send('desk', desk); await nav('Book'); await shot('53-book-4x3'); }),
]);
await b.close();
console.log(errors.length ? errors.join('\n') : 'All screens passed.'); process.exit(errors.length ? 1 : 0);
