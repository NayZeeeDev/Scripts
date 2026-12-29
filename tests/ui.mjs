// Opens the interface in Chrome, visits every screen and works its controls, then
// runs it again as FiveM would: node tests/ui.mjs [folder for screenshots]
import { createRequire } from 'module';
import { readFileSync, mkdirSync } from 'fs';
const { chromium } = createRequire(import.meta.url)('playwright');
const web = new URL('../nayzeee-salon/web/', import.meta.url).pathname, out = process.argv[2];
if (out) mkdirSync(out, { recursive: true });
const bad = [], must = (ok, text) => ok || bad.push(text);
const b = await chromium.launch();
const page = async (o) => { const p = await b.newPage(o); p.setDefaultTimeout(4000); return p; };
const SHOW = {
  shift: [], consult: ['service:1', 'service:2'], manicure: ['nextStep', 'count'], mix: ['add:2', 'swap:4', 'add:4', 'whisk', 'test'], cut: ['trim:0', 'nextCut'],
  results: ['result:1', 'result:2'], kiosk: ['shape:4', 'shade:9', 'design:5', 'studio'], colour: ['brush'],
  desk: ['tab:6', 'tab:1', 'tab:2', 'tab:3', 'tab:4', 'hireTab:1', 'hireTab:2', 'tab:5', 'pick:4', 'low', 'cart'],
};
const overflow = () => {   // text or a control poking out of its card, or a card out of the window
  const bad = [];
  for (const card of document.querySelectorAll('.frame:not(#guide):not(#prompt), .frame.show, .kiosk')) {
    const c = card.getBoundingClientRect();
    if (c.left < -1 || c.top < -1 || c.right > innerWidth + 1 || c.bottom > innerHeight + 1) bad.push(`${card.className} leaves the window`);
    for (const e of card.querySelectorAll('button, h1, h2, h3, p, b, small, strong, span, td')) {
      if (e.closest('.corner, .preview, .diagram, .nailshot, .applicants, .log, .queue')) continue;
      const r = e.getBoundingClientRect();
      if (r.width && (r.right > c.right + 1 || r.bottom > c.bottom + 1 || r.left < c.left - 1)) bad.push(`"${e.textContent.trim().slice(0, 24)}" leaves ${card.className}`);
      if (e.tagName === 'BUTTON' && e.scrollWidth > e.clientWidth + 2) bad.push(`"${e.textContent.trim().slice(0, 24)}" is cut off`);
    }
  }
  return [...new Set(bad)];
};
const seen = {};
await Promise.all([[1920, 1080], [1280, 720], [2560, 1080], [1440, 1080]].map(async ([width, height]) => {
  const p = await page({ viewport: { width, height } });
  p.on('pageerror', (e) => bad.push(`${width}: ${e.message}`));
  await p.goto('file://' + web + 'index.html');
  const look = async (name) => {
    await p.waitForTimeout(230);   // cards have faded in or out
    if (/results|desk|kiosk/.test(name)) must(await p.waitForFunction(() => getComputedStyle(document.querySelector('#guide')).visibility === 'hidden', null, { timeout: 3000 }).then(() => true, () => false), `${name}: the guide card covers it`);
    for (const x of await p.evaluate(overflow)) bad.push(`${name} at ${width}x${height}: ${x}`);
    must(!/undefined|NaN|\[object/.test(await p.evaluate(() => document.querySelector('#stage').textContent)), `${name}: shows a raw value`);
    if (width === 1920) { seen[name] = 1; if (out) await p.screenshot({ path: `${out}/${name.replace(/\W+/g, '_')}.png` }); }
  };
  const keys = Object.keys(SHOW), order = ['shift', 'consult', 'manicure', 'mix', 'cut', 'results', 'desk', 'kiosk', 'colour'];
  for (const s of order) {
    must(keys.includes(s), `no test for ${s}`);
    await p.keyboard.press(String(order.indexOf(s) + 1));
    await look(s);
    for (const a of SHOW[s]) {
      const [act, val] = a.split(':');
      const at = (sel) => p.locator(sel).first();
      if (!(await p.locator(`[data-action="${act}"]${val ? `[data-val="${val}"]` : ''}`).count())) await at('[data-action="menu"]').click();
      await at(`[data-action="${act}"]${val ? `[data-val="${val}"]` : ''}`).click();
      if (await p.locator('.devMenu').count()) await at('[data-action="menu"]').click();
      await look(`${s} ${a}`);
      if (act === 'studio') {
        for (const t of ['brush', 'pen', 'eraser', 'pick', 'back', 'sticker']) { await at(`#studio [data-v="${t}"]`).click(); await look(`designer ${t}`); }
        await at('#studio [data-v="Letters"]').click(); await look('designer letters');
        await p.keyboard.press('Escape'); must((await p.locator('.designer').count()) === 0 && (await p.locator('.kiosk').count()) === 1, 'Escape closes only the designer');
      }
    }
  }
  await p.close();
}));

// As the game sees it ----------------------------------------------------------------
const p = await page({ viewport: { width: 1920, height: 1080 } }), calls = [];
p.on('pageerror', (e) => bad.push(`live: ${e.message}`));
await p.addInitScript(() => { window.GetParentResourceName = () => 'nayzeee-salon'; window.invokeNative = 1; });
let answer = { ok: true };
await p.route('https://nayzeee-salon/**', async (r) => {
  const name = new URL(r.request().url()).pathname.slice(1);
  if (name !== 'ready') calls.push([name, r.request().postDataJSON()]);
  await r.fulfill({ status: 200, headers: { 'access-control-allow-origin': '*' }, contentType: 'application/json', body: JSON.stringify(name === 'ready' ? { ok: true, data: { catalog: JSON.parse(readFileSync(new URL('./catalog.json', import.meta.url))) } } : answer) });
});
await p.route('https://nui-img/**', (r) => r.fulfill({ status: 200, headers: { 'access-control-allow-origin': '*' }, contentType: 'image/png', body: Buffer.from('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==', 'base64') }));
await p.goto('file://' + web + 'index.html');
await p.waitForTimeout(300);
const send = (m) => p.evaluate((x) => new Promise((r) => { window.postMessage(x, '*'); setTimeout(r, 40); }), m);
const last = async (n) => { await p.waitForTimeout(80); must(calls.at(-1)?.[0] === n, `expected the page to call ${n}, got ${calls.at(-1)?.[0]}`); return calls.at(-1)?.[1]; };
const clickOn = (a, v) => p.locator(`#view [data-action="${a}"]${v == null ? '' : `[data-val="${v}"]`}`).first().click();
const text = () => p.evaluate(() => document.querySelector('#stage').innerText);
must((await p.evaluate(() => document.querySelector('#view').children.length)) === 0, 'live page starts empty');
must((await p.evaluate(() => getComputedStyle(document.body).backgroundColor)) === 'rgba(0, 0, 0, 0)', 'live page is transparent');
must((await p.locator('.dev').count()) === 0, 'no preview button in game');
await send({ action: 'open', screen: 'consult', data: { request: { client: '<img src=x>', service: 1, style: 3, mood: 4 }, price: 245, shiftOn: true, shift: { clean: 80, served: 2, rating: 4.4, revenue: 510, seconds: 61, running: true } } });
must((await text()).includes('<img src=x>'), 'names are shown as text'); must(/01:0\d/.test(await text()), 'the shift timer runs'); must((await text()).includes('$245'), 'the consultation shows the price');
await clickOn('accept'); await last('accept');
await send({ action: 'open', screen: 'mix', data: { request: { dye: 8 }, stock: Array(25).fill(0).map((_, i) => (i === 4 ? 0 : 5)) } });
await clickOn('swap', 4); must((await last('swapBottle')).id === 4, 'swap names the bottle'); await clickOn('add', 8); must((await last('addPigment')).id === 8, 'pour names the bottle');
answer = { ok: false, error: 'The bowl holds 6 doses.' }; await clickOn('add', 8); await p.waitForTimeout(80); must((await text()).includes('The bowl holds 6 doses.'), 'a refusal is shown'); answer = { ok: true };
await clickOn('restock'); await last('restock');
await send({ action: 'open', screen: 'results', data: { request: { shape: 1 }, result: { service: 0, score: 82, grade: 'B', base: 215, percent: 92.8, tip: 40, share: 35, earned: 70, nails: Array(10).fill(82) } } });
must((await text()).includes('$110'), 'a stylist on commission sees their own payout');
await send({ action: 'open', screen: 'results', data: { result: { service: 1, score: 90, base: 245, percent: 96, paid: 235, refund: 10, tips: [25, 50, 100], sections: [90, 90, 90] } } });
if (out) await p.screenshot({ path: `${out}/live_customer.png` });
await clickOn('tip', 50); must((await last('tip')).amount === 50, 'tip amount'); must((await text()).includes('You paid'), 'a customer sees what they paid');
const front = { staff: false, duty: false, open: true, hasOwner: true, onDuty: 1, bank: 900, percent: 100, canOrder: false, team: [], bookings: [], booking: false, deliveries: false };
await send({ action: 'open', screen: 'desk', data: { owner: false, submitted: false, portrait: false, front, tab: 0 } });
must(!/Hire|Inventory|Front Desk/.test(await text()), 'customers do not see staff tabs');
await clickOn('tab', 1); await clickOn('dye', 9); await clickOn('request'); const q = await last('requestService'); must(q.service === 2 && q.dye === 9, 'a colour booking says which colour');
await clickOn('tab', 3); await last('takePortrait'); await send({ action: 'portrait', txd: 'mug1' }); must(/^data:image\/jpeg;base64,/.test((await last('portraitReady')).image), 'the portrait is developed');
await send({ action: 'update', data: { portrait: 'data:image/jpeg;base64,AAAA' } }); await p.fill('#note', 'Five years'); await send({ action: 'update', data: { stock: Array(25).fill(3) } }); must((await p.inputValue('#note')) === 'Five years', 'typing survives an update');
await clickOn('submit'); const a = await last('applyJob'); must(a.note === 'Five years' && a.commission === 35, 'application is sent');
await send({ action: 'open', screen: 'desk', data: { owner: true, front: { ...front, staff: true, duty: true, canOrder: true, bookings: [{ id: 7, name: 'Jo', price: 220, request: { service: 1, style: 0 } }] }, applicants: [{ id: 51, name: 'Eve', commission: 35, note: '' }], tab: 6 } });
await clickOn('acceptBooking'); must((await last('acceptBooking')).id === 7, 'taking a booking names it'); await clickOn('clock'); await last('clock');
await clickOn('tab', 4); await clickOn('hire'); must((await last('hire')).id === 51, 'hiring names the applicant'); await clickOn('hireTab', 2); await last('report');
await clickOn('tab', 5); await clickOn('pick', 0); await clickOn('pick', 0); await clickOn('pick', 24); await clickOn('cart'); must((await text()).includes('$115'), 'order total'); await clickOn('order'); const o = (await last('orderSupply')).quantities; must(o.length === 25 && o[0] === 2 && o[24] === 1, 'order lists quantities');
await send({ action: 'open', screen: 'kiosk', data: { selection: { shape: 2, shade: 0, design: -1 } } }); await clickOn('design', 11); must((await text()).includes('$250'), 'design price'); await clickOn('print'); must((await last('printNails')).design === 11, 'print sends the design');
// The custom designer, worked the way a player would
await send({ action: 'open', screen: 'kiosk', data: { selection: { shape: 2, shade: 0, design: -1 } } });
const D = (d, v) => p.locator(`#studio [data-do="${d}"]${v == null ? '' : `[data-v="${v}"]`}`).first().click();
const spot = async (x, y) => { const r = await p.locator('#studio canvas').boundingBox(); return [r.x + r.width * x, r.y + r.height * y]; };
const pixel = (x, y) => p.evaluate(([x, y]) => { const c = document.querySelector('#studio canvas'); return [...c.getContext('2d').getImageData(c.width * x, c.height * y, 1, 1).data]; }, [x, y]);
const near = (a, b, t = 45) => a.slice(0, 3).every((v, i) => Math.abs(v - b[i]) < t), settle = () => p.waitForTimeout(160);
const stroke = async (...pts) => { await p.mouse.move(...(await spot(...pts[0]))); await p.mouse.down(); for (const q of pts.slice(1)) await p.mouse.move(...(await spot(...q)), { steps: 6 }); await p.mouse.up(); await settle(); };
await clickOn('studio'); await D('tool', 'brush'); await p.fill('#nhex', '#00ff00'); await settle(); const plain = await pixel(0.6, 0.5); must(plain[3] === 255 && near(plain, [200, 16, 46], 70), 'it opens on the chosen polish');
await stroke([0.4, 0.5], [0.8, 0.5]); must(near(await pixel(0.6, 0.5), [0, 255, 0]), 'the brush paints its colour');
await D('undo'); await settle(); must(near(await pixel(0.6, 0.5), plain, 6), 'undo takes it back'); await D('redo'); await settle(); must(near(await pixel(0.6, 0.5), [0, 255, 0]), 'redo puts it back');
await D('tool', 'back'); await D('pattern', 10); await settle(); const under = await pixel(0.2, 0.75); must(near(await pixel(0.6, 0.5), [0, 255, 0]), 'paint lies over a pattern');
await D('tool', 'eraser'); await stroke([0.5, 0.5], [0.7, 0.5]); must(!near(await pixel(0.6, 0.5), [0, 255, 0]) && near(await pixel(0.2, 0.75), under, 4), 'the eraser leaves the background');
await D('finger', 9); await D('tool', 'sticker'); await D('kind', 'Symbols'); await p.fill('#nhex', '#0000ff'); await D('sticker', 'Symbols/10'); await stroke([0.5, 0.4]); must(near(await pixel(0.5, 0.4), [0, 0, 255], 60), 'a sticker lands where you click');
await stroke([0.5, 0.4], [0.5, 0.7]); must(near(await pixel(0.5, 0.7), [0, 0, 255], 60) && !near(await pixel(0.5, 0.4), [0, 0, 255], 60), 'and moves when dragged');
await p.fill('#nhex', '#ffff00'); await settle(); await settle(); must(near(await pixel(0.5, 0.7), [255, 255, 0], 60), 'and takes a new colour');
await p.mouse.move(...(await spot(0.5, 0.7))); await p.mouse.wheel(0, -400); await settle(); must((await p.inputValue('#nsize')) > 170, 'the wheel resizes it');
await p.locator('#studio canvas').focus().catch(() => {}); await p.evaluate(() => document.activeElement.blur()); await p.keyboard.press('Delete'); await settle(); must(!near(await pixel(0.5, 0.7), [255, 255, 0], 60), 'Delete removes it'); await D('undo'); await settle();
await D('tool', 'back'); await p.fill('#nurl', 'https://evil.example/a.png'); await D('picture'); must((await text()).includes('Pictures can come from'), 'other sites are refused');
await p.route('https://i.imgur.com/**', (r) => (r.request().url().includes('gone') ? r.abort() : r.fulfill({ status: 200, headers: { 'access-control-allow-origin': '*' }, contentType: 'image/svg+xml', body: '<svg xmlns="http://www.w3.org/2000/svg" width="400" height="600"><rect width="400" height="600" fill="#f0f"/></svg>' })));
await D('finger', 4); await p.fill('#nurl', 'https://i.imgur.com/gone.png'); await D('picture'); await settle(); must((await text()).includes('did not open'), 'a dead link says so');
await p.fill('#nurl', 'https://i.imgur.com/ok.svg'); await D('picture'); await settle(); await settle(); must(near(await pixel(0.75, 0.5), [255, 0, 255], 60), 'a linked picture fills the nail');
await D('finger', 1); await D('copyHand'); await D('finger', 6); await settle(); must(near(await pixel(0.2, 0.75), under, 60), 'a nail copies to the other hand');
if (out) await p.screenshot({ path: `${out}/designer_live.png` });
await D('done'); must((await text()).includes('$400') && (await text()).includes('Your own design'), 'a custom set shows its price');
answer = { ok: true }; await clickOn('print'); await p.waitForTimeout(700); const made = await last('printNails'); must(/^data:image\/(png|jpeg);base64,/.test(made.own?.image) && made.own.image.length < 420 * 1024 && made.own.links[0] === 'https://i.imgur.com/ok.svg' && made.design === -1, 'printing sends the sheet and its links');
const cell = await p.evaluate(async (src) => { const i = new Image(); i.src = src; await i.decode(); const c = document.createElement('canvas'); [c.width, c.height] = [i.width, i.height]; const g = c.getContext('2d'); g.drawImage(i, 0, 0); const at = (n, x, y) => [...g.getImageData((n % 5) * 160 + 160 * x, Math.floor(n / 5) * 240 + 240 * y, 1, 1).data]; return { w: i.width, h: i.height, pinky: at(4, 0.5, 0.5), right: at(9, 0.5, 0.7), plain: at(2, 0.5, 0.5) }; }, made.own.image);
must(cell.w === 800 && cell.h === 480 && near(cell.pinky, [255, 0, 255], 20) && near(cell.right, [255, 255, 0], 30), 'every nail is in its place on the sheet'); must(near(cell.plain, [200, 16, 46], 70), 'nails left alone keep the polish');
await clickOn('clearArt'); await clickOn('print'); await p.waitForTimeout(100); must(!(await last('printNails')).own, 'removing the design goes back to polish');
await clickOn('studio'); await D('finger', 1); await settle(); must(near(await pixel(0.2, 0.75), under, 60), 'the last design is kept for next time'); await send({ action: 'close' }); must((await p.locator('.designer').count()) === 0, 'the game can close it');
await send({ action: 'open', screen: 'kiosk', data: { selection: { shape: 2, shade: 0, design: -1 } } });
await p.keyboard.press('Escape'); must((await last('close')).screen === 'kiosk', 'Escape closes');
await send({ action: 'guide', data: { title: 'Cut', hint: 'Now', value: 0.5, rows: [['Blades', '12 cm']] } }); await send({ action: 'prompt', data: { key: 'E', title: 'Door', sub: 'Open' } });
must((await p.locator('#guide.show, #prompt.show').count()) === 2, 'guide and prompt show'); await send({ action: 'guide' }); await send({ action: 'prompt' }); must((await p.locator('#guide.show, #prompt.show').count()) === 0, 'and hide');
await b.close();
console.log(bad.length ? [...new Set(bad)].join('\n') : `${Object.keys(seen).length} views passed at 4 sizes, ${calls.length} calls checked.`);
process.exit(bad.length ? 1 : 0);
