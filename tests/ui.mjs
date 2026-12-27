// Drives every screen with a stand-in for the game, fails on page errors,
// overflow or a wrong request. Run: node tests/ui.mjs <output dir for screenshots>
import { createRequire } from 'module';
import { readFileSync } from 'fs';
const { chromium } = createRequire(import.meta.url)('playwright');
const out = process.argv[2] || '.', web = new URL('../nz-salon/web/index.html', import.meta.url).href;
const cfg = JSON.parse(readFileSync(new URL('./ui-config.json', import.meta.url)));
const stock = {}; cfg.dyes.forEach((d, i) => { stock[`dye_${d.id}`] = [i === 7 ? 0 : 5 - (i % 4), 1, i % 3]; }); cfg.polishes.forEach((d, i) => { stock[`polish_${d.id}`] = i === 2 ? [0, 0, 1] : [5 - (i % 5), 1, i % 2]; });
const pic = 'data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAEAAAABACAYAAACqaXHeAAABa0lEQVR4nO2ZuxHCQBBDDdUQEVAClVAJAZVQCSUQENENRJswGN9nJZ0HvRSzK+n2zjO+aTLGGGPMv7JRNH1cL6+53/anM1UTtdkv45+wgtgymkxTnfmW51uhBNBqhhECPIBeE+gQoAFkiUeGAAsgWzQqBNohOCqQAFCrhajrCVALUJMeAPq1lV3fE6AWoMYBqAWocQBqAWrSA0B/yMiu7wlQC1ADCQC1DRB1PQGowtmrhZoq6ARkiUa+WeBboFc8+rVKOQNaTTAuR2iHYK0Z1s0Q/W7wtjssftA4Pu80XZRGJabnQIcBK95jeg5EGJAzAGEeVTc1UZTxb2RNQ9oEMM1n9ksJgG0+s293ACrzWf27AlCbD3p0NAcwivmgVU9TAKOZD1p0+YNI7R9GXf2gVl9VAKObD2p0eguoBagpDmAt4x+U6vUElDy0ttUPSnR7AtQC1DiApQfWuv+DJf2eALUANQ5ALUDN3wfwBvLLgpPNVt5/AAAAAElFTkSuQmCC';
const desk = { owner: true, staff: true, duty: true, hasOwner: true, ownerName: 'Ana Ruiz', open: true, onDuty: 2, bank: 4750, canOrder: true, percent: 100, stock, booking: null, application: null,
  team: [{ identifier: 'a', name: 'Ana Ruiz', owner: true, percent: 100, served: 41, duty: true, skills: { cutting: 6, colouring: 4, styling: 5, manicure: 7 } }, { identifier: 'b', name: 'Ben Okafor', percent: 35, served: 9, duty: true, skills: { cutting: 2, colouring: 1, styling: 2, manicure: 3 } }],
  apps: [{ identifier: 'c', name: '<img src=x onerror=alert(1)>', percent: 24, note: '4 years experience, evenings and weekends', portrait: pic }],
  bookings: [{ id: 5, name: 'Cleo Park', kind: 'nails', req: { shape: 'coffin', polish: 'navy', length: 18 }, price: 190 }] };
const b = await chromium.launch();
const page = await (await b.newContext({ viewport: { width: 1920, height: 1080 } })).newPage();
const errors = []; page.on('pageerror', (e) => errors.push(e.message)); page.on('dialog', (d) => { errors.push('script injected'); d.dismiss(); });
await page.addInitScript(({ cfg, desk, stock, pic }) => {
  window.calls = [];
  const mix = {};
  window.mock = async (n, d) => {
    window.calls.push([n, d]);
    if (n === 'ready') return cfg;
    if (n === 'desk:refresh') return desk;
    if (n === 'portrait') return { txd: 'x', url: pic };
    if (n === 'mix:pour') { mix[d.id] = (mix[d.id] || 0) + 1; return { mix: { ...mix } }; }
    if (n === 'mix:whisk') return { rgb: [170, 88, 46] };
    if (n === 'mix:strand') return { match: 91, left: 2, rgb: [170, 88, 46] };
    if (n === 'rpc') return { res: { count: 3, duty: true } };
    if (n === 'stock:emergency') return { price: 90, stock };
    return { ok: true, res: {} };
  };
}, { cfg, desk, stock, pic });
await page.goto(web); await page.waitForTimeout(200);
await page.addStyleTag({ content: 'body{background:linear-gradient(160deg,#6d5a49,#a08a72 45%,#3d3a39)!important}' });
const send = (action, data) => page.evaluate(([action, data]) => window.postMessage({ action, data }, '*'), [action, data]).then(() => page.waitForTimeout(260));
const called = (n) => page.evaluate((n) => window.calls.filter((c) => c[0] === n).map((c) => c[1]), n);
const must = (c, m) => { if (!c) errors.push(m); };
const shot = async (n) => {
  const bad = await page.evaluate(() => [...document.querySelectorAll('.panel, .screen, #mix, #pill, #card, #strip, #prompt, #shift, button, h1, h2, .title')].filter((e) => { const r = e.getBoundingClientRect(); return r.width && getComputedStyle(e).textOverflow !== 'ellipsis' && (r.right > innerWidth + 1 || r.bottom > innerHeight + 1 && !e.closest('.scroll') || (e.scrollWidth > e.clientWidth + 2 && !e.closest('.bowl'))); }).map((e) => e.className + ':' + e.textContent.slice(0, 30)));
  if (bad.length) errors.push(`${n} overflows: ${bad.slice(0, 4).join(' | ')}`);
  await page.screenshot({ path: `${out}/${n}.png` });
};
const click = (t) => page.getByRole('button', { name: t, exact: true }).first().click();
const shift = { show: true, clean: 87.5, served: 5, rating: 4.6, revenue: 1213, elapsed: 4354 };

await send('shift', shift); await send('prompt', { tag: 'Bottles', title: 'Take the empty Copper', sub: 'The bin is in the stock room', key: 'E' }); await send('toast', { text: 'Delivery outside: 6 bottles.', kind: 'good' }); await shot('01-hud'); await send('prompt', null);
await send('svcOpen', { kind: 'nails', req: { shape: 'round', polish: 'baby_pink', length: 16 }, name: 'Leila Moreau', patience: 78, decay: 0.1 });
await send('svc', { step: 5, steps: 8, title: 'Cut the tips to length', hint: 'Move along a tip to read its length, click to cut there', done: 3, total: 10, strip: [['Length', '18.4 mm'], ['Target', '16 mm']] }); await shot('02-manicure');
await send('svcOpen', { kind: 'cut', req: { cut: 'fluffy' }, name: 'Naomi Reed', patience: 45, decay: 0.1 }); await send('svc', { step: 1, steps: 1, title: 'Cut each section to length', hint: 'Click to snip at the blade line. Enter when you are done', bars: { len: [8, 34, 61], target: [8, 18, 8] }, section: 2, done: 0, total: 0, strip: [['Blade', '18.2 cm'], ['Target', '18 cm']] }); await shot('03-haircut');
await send('svcOpen', { kind: 'dye', req: { shade: 'copper' }, name: 'Mei Tanaka', patience: 90, decay: 0.1 }); await send('svc', { step: 2, steps: 3, title: 'Mix the formula', hint: 'Pour pigments, then whisk. Nothing blends until you stir', strip: false, done: 0, total: 0 });
await send('mix', { stock, shade: 'copper' }); for (const p of ['Gold', 'Clear', 'Red']) await page.locator('.pig', { hasText: p }).first().click();
await click('Whisk'); await page.waitForTimeout(100); await shot('04-whisk');
const bb = await page.locator('.bowl').boundingBox(); await page.mouse.move(bb.x + 120, bb.y + 60); await page.mouse.down();
for (let i = 0; i < 160 && (await page.locator('.bowl').count()); i++) await page.mouse.move(bb.x + 120 + Math.cos(i / 3) * 70, bb.y + 120 + Math.sin(i / 3) * 70);
await page.mouse.up(); await page.waitForTimeout(150); must((await called('mix:whisk')).length === 1, 'whisk not sent once'); await page.locator('button', { hasText: 'Strand test' }).click(); await page.waitForTimeout(100); await shot('05-mix'); await click('Lock in'); must((await called('mix:lock')).length === 1, 'lock not sent');
await send('mix', null); await send('svcClose'); await send('shift', { show: false });
await send('consult', { id: 3, name: 'Leila Moreau', quote: 'I have a wedding on Saturday.', kind: 'nails', req: { shape: 'almond', polish: 'coral', length: 18 }, patience: 85, price: 180 }); await shot('06-consult'); await click('Accept client'); must((await called('consult:accept'))[0].id === 3, 'accept wrong client');
await send('desk', { ...desk, bookings: [] }); await shot('07-lookbook'); await click('Long'); must((await page.locator('.looks .pick').count()) === 2, 'long filter'); await click('Hair colour'); await shot('08-colour'); await click('Manicure'); await shot('09-nails'); await click('Coffin'); await page.locator('.buy .primary').click(); must((await called('book:create'))[0].req.shape === 'coffin', 'booking shape');
await page.waitForTimeout(100); await page.locator('.tab', { hasText: 'Inventory' }).click(); await page.getByLabel('One more Ash').click(); await shot('10-inventory'); await click('Order delivery'); must((await called('rpc')).some((c) => c.name === 'stock:order' && c.data.items.dye_ash === 1), 'order contents');
await page.waitForTimeout(100); await page.locator('.tab', { hasText: 'Team' }).click(); await shot('11-team'); await page.locator('.tab', { hasText: 'Hire' }).click(); await shot('12-hire'); await page.locator('.tab', { hasText: 'Bookings' }).click(); await shot('13-bookings'); await page.keyboard.press('Escape'); must((await called('desk:close')).length === 1, 'esc closes the desk');
await send('desk', { ...desk, owner: false, staff: false, duty: false, canOrder: false, bookings: [], apps: [] }); await page.locator('.tab', { hasText: 'Work here' }).click(); await click('Take my photo'); await page.waitForTimeout(150); await page.locator('textarea').fill('4 years experience'); await shot('14-apply'); await click('Send application'); const ap = (await called('rpc')).find((c) => c.name === 'staff:apply'); must(ap && ap.data.portrait.startsWith('data:image/jpeg') && ap.data.note === '4 years experience', 'application contents'); await page.keyboard.press('Escape');
await send('polishPick', { stock, want: 'coral' }); await shot('15-polish'); await page.keyboard.press('Escape');
const nails = Array.from({ length: 10 }, (_, i) => (i === 4 ? { score: 50, letter: 'D', length: 100, shape: 0, len: 16 } : { score: 100, letter: 'A', length: 100, shape: 100, len: 16 }));
await send('results', { kind: 'nails', req: { shape: 'round', polish: 'baby_pink', length: 16 }, score: 95, letter: 'A', detail: { nails, rightShade: true }, gross: 162, earned: 57, tip: 41, total: 98, percent: 35, level: 3 }); await shot('16-results-nails'); await click('Done');
await send('results', { kind: 'cut', req: { cut: 'sienna' }, score: 67, letter: 'C', detail: { sections: [{ score: 100, letter: 'A', len: 34, target: 34 }, { score: 82, letter: 'B', len: 27, target: 30 }, { score: 19, letter: 'F', len: 16, target: 26 }] }, paid: 213, refund: 32, customer: true, stylist: 'Ana Ruiz', tips: [25, 50, 100] }); await shot('17-results-cut'); await click('Tip $50'); await click('Done');
await send('results', { kind: 'dye', req: { shade: 'copper' }, score: 88, letter: 'B', detail: { match: 86, coverage: 97, target: cfg.shades[5].rgb, mix: [170, 88, 46], shade: 'Copper' }, gross: 400, earned: 400, tip: 92, total: 492, percent: 100, level: 4 }); await shot('18-results-dye'); await click('Done');
await send('kiosk', { bank: 4750, wearing: { s: 'square', c: 'hot_pink', d: 'glitter' } }); await shot('19-kiosk'); await page.getByLabel('Checkerboard').click(); await page.getByLabel('Coffin').click(); await page.getByLabel('Sky Blue').click(); await shot('20-kiosk-design'); await click('Print my nails'); const k = (await called('kiosk:print'))[0]; must(k.design === 'checkerboard' && k.shape === 'coffin' && k.colour === 'sky_blue', 'print contents');
await page.setViewportSize({ width: 1280, height: 720 }); await send('kiosk', { bank: 40 }); await shot('21-kiosk-720p');
await page.setViewportSize({ width: 1440, height: 1080 }); await page.keyboard.press('Escape'); await send('mix', { stock, shade: 'smoke' }); await shot('22-mix-4x3');
await b.close();
console.log(errors.length ? errors.join('\n') : 'All screens passed.'); process.exit(errors.length ? 1 : 0);
