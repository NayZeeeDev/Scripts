// Opens the page the way Chrome does, shows every screen from js/mock.js and uses it.
// Fails on page errors, overflow, a wrong request, a name on screen, injected markup,
// a covered camera, or CSS that FiveM's browser does not know.
//   node tests/ui.mjs <screenshot folder>
import { createRequire } from 'module';
import { readFileSync, readdirSync } from 'fs';
const { chromium } = createRequire(import.meta.url)('playwright');
const out = process.argv[2] || '.', root = new URL('../nz-salon/web/', import.meta.url), url = `${root.href}index.html?bare`;
const errors = [], must = (ok, what) => { if (!ok) errors.push(what); };

// Files -------------------------------------------------------------------------------------------
const read = (f) => readFileSync(new URL(f, root), 'utf8');
for (const f of ['tokens', 'components', 'kiosk']) {
  const m = read(`styles/${f}.css`).replace(/\/\*.*?\*\//gs, '').match(/[\s;{](translate|scale|rotate):|:has\(|@container|color-mix|@layer|@media \(width/);
  must(!m, `${f}.css uses ${m && m[0].trim()}, too new for FiveM`);
}
const scripts = ['js/nui.js', 'js/ui.js', 'js/app.js', ...readdirSync(new URL('js/screens', root)).map((f) => `js/screens/${f}`)];
for (const f of scripts) must(!/innerHTML|insertAdjacentHTML|document\.write|on\w+="/.test(read(f)), `${f} builds HTML from strings`);
must(!/nayzee|vanity|lumi[eè]re|\bNZ\b/i.test(['index.html', ...scripts, 'js/art.js', 'js/mock.js'].map(read).join('').replace(/nz_salon|nz-salon/g, '')), 'a name is written in the page');

// Screens -----------------------------------------------------------------------------------------
const b = await chromium.launch();
const LIVE = ['Shift HUD', 'Manicure', 'Wash basin', 'Colour shelf', 'Hair painting', 'Haircut', 'Heat finish', 'Lash lift', 'Facial steam', 'Vacuum', 'Vacuum, handheld'];
async function open(width, height) {
  const p = await b.newPage({ viewport: { width, height } });
  p.on('pageerror', (e) => errors.push(e.message));
  p.on('dialog', (d) => { errors.push('injected script ran'); d.dismiss(); });
  await p.goto(url); await p.waitForFunction(() => Nui.cfg.cuts);
  const t = {
    p, wait: (ms) => p.waitForTimeout(ms), calls: (n) => p.evaluate((n) => Mock.calls.filter((c) => c[0] === n).map((c) => c[1]), n), rpc: async (n) => (await t.calls('rpc')).filter((c) => c.name === n).map((c) => c.data),
    async show(name) { await p.evaluate((n) => { Mock.calls.length = 0; Mock.show(n); }, name); await p.waitForTimeout(560); },
    btn: (name, i = 0) => p.getByRole('button', { name, exact: true }).nth(i).click(),
    async check(name, file) {
      const bad = await p.evaluate(() => [...document.querySelectorAll('.panel, .kiosk, .screen, .float, aside, .card, .ware, .item, .nail, .slot, .pick, button, h1, h2, nav, .stats > div, .facts > div')].filter((e) => {
        const r = e.getBoundingClientRect(), s = getComputedStyle(e);
        if (!r.width || s.opacity === '0' || e.closest('#shift-left, #shift-right') && e.closest('.has-panel')) return false;
        const clipped = e.closest('.scroll');
        return r.left < -1 || r.right > innerWidth + 1 || (!clipped && (r.top < -1 || r.bottom > innerHeight + 1)) || (s.overflowX !== 'auto' && e.scrollWidth > e.clientWidth + 2 && s.textOverflow !== 'ellipsis') || (e.matches('.pane, .slot, .pick, button, .ware, .nail') && !e.matches('.card.photo') && e.scrollHeight > e.clientHeight + 3);
      }).map((e) => `${e.tagName}.${e.className} "${e.textContent.slice(0, 24)}"`));
      must(!bad.length, `${name}: ${bad.slice(0, 3).join(' | ')}`);
      const hidden = await p.evaluate(() => [...document.querySelectorAll('.ware > .badge')].filter((e) => { const a = e.getBoundingClientRect(), n = document.createRange(); n.selectNodeContents(e.parentElement.querySelector('b')); const c = n.getBoundingClientRect(); return a.left < c.right && a.right > c.left && a.top < c.bottom && a.bottom > c.top; }).map((e) => e.parentElement.textContent.slice(0, 14)));
      must(!hidden.length, `${name} at ${width}: a label covers "${hidden[0]}"`);
      const text = await p.evaluate(() => document.body.innerText.match(/undefined|NaN|\[object|null|nayzee\S*|vanity|lumi\S*re/i));
      must(!text, `${name} shows "${text && text[0]}"`);
      await p.screenshot({ path: `${out}/${file || name.replace(/\W+/g, '-')}${width === 1920 ? '' : `-${width}`}.png` });
    },
  };
  return t;
}
const all = await (async () => { const t = await open(1920, 1080), v = await t.p.evaluate(() => Mock.views); await t.p.close(); return v; })();
const tour = (n, k) => async () => { const t = await open(1920, 1080); for (let i = k; i < all.length; i += n) { await t.show(all[i]); await t.check(all[i], `${String(i).padStart(2, '0')}-${all[i].replace(/\W+/g, '-')}`); if (LIVE.includes(all[i])) { const seen = await t.p.evaluate(() => { document.body.classList.remove('mock'); const free = [getComputedStyle(document.documentElement), getComputedStyle(document.body), getComputedStyle(document.getElementById('app')), getComputedStyle(document.getElementById('stage'))].every((s) => s.backgroundColor === 'rgba(0, 0, 0, 0)' && s.backgroundImage === 'none'); let covered = 0; for (let x = 0; x < 48; x++) for (let y = 0; y < 27; y++) { const e = document.elementFromPoint((x + 0.5) * 40, (y + 0.5) * 40); if (e && e.closest('.float, .panel')) covered++; } document.body.classList.add('mock'); return { free, covered: covered / (48 * 27) }; }); must(seen.free, `${all[i]}: something paints over the camera`); must(seen.covered < (all[i] === 'Colour shelf' ? 0.32 : all[i] === 'Heat finish' ? 0.14 : 0.12), `${all[i]} covers ${Math.round(seen.covered * 100)}% of the view`); } } await t.p.close(); };

// Using them --------------------------------------------------------------------------------------
const use = [
  async (t) => {
    await t.show('Consultation'); await t.btn('Accept client'); await t.wait(80); must((await t.calls('consult:accept'))[0]?.id === 3, 'accept names the client');
    await t.show('Consultation, bundle'); await t.p.locator('.look .seg button').nth(1).click(); await t.wait(300); must((await t.p.locator('.wish h2').innerText()) === 'Burgundy', 'bundle parts can be read one by one'); await t.check('Consultation, second part'); await t.btn('Decline'); await t.wait(80); must((await t.calls('consult:decline')).length === 1, 'decline is sent');
    await t.show('Consultation'); await t.p.keyboard.press('Escape'); await t.wait(80); must((await t.calls('consult:close')).length === 1, 'Esc closes the consultation');
    await t.show('Polish wall'); await t.p.locator('.wall .card').nth(2).click(); await t.wait(150); must((await t.calls('stock:emergency'))[0]?.product === 'polish_coral', 'empty polish is ordered'); await t.p.locator('.wall .card').nth(2).click(); await t.wait(80); must((await t.calls('polish:take'))[0]?.id === 'coral', 'then taken');
    await t.show('Heat finish'); await t.p.locator('.option').nth(1).click(); must((await t.calls('finish:pick'))[0]?.id === 'silk', 'heat finish choice');
    await t.show('Haircut'); must((await t.p.locator('#spec .short').count()) === 1, 'a section cut too short is marked'); await t.p.evaluate(() => Mock.next()); await t.wait(300); must((await t.p.locator('#spec .hit').count()) === 3, 'sections on target are marked');
    await t.show('Manicure'); for (let i = 0; i < 3; i++) await t.p.evaluate(() => Mock.next()); await t.wait(150); must((await t.p.locator('.dots i.on').count()) === 6, 'nail dots follow the work');
  },
  async (t) => {
    await t.show('Colour shelf');
    for (const p of ['Dark Natural', 'Dark Red', 'Gold']) { await t.p.locator('.slot', { hasText: p }).last().click(); await t.wait(90); }
    must((await t.p.locator('#formula header > b').innerText()) === '45 g', 'grams add up'); await t.p.locator('.slot.out').first().click(); await t.wait(100); must((await t.calls('stock:emergency')).length === 1, 'an empty bottle is swapped, not poured');
    await t.p.locator('.tools button', { hasText: 'Whisk' }).click(); await t.wait(250); await t.check('Whisking'); const r = await t.p.locator('.dish').boundingBox(), cx = r.x + r.width / 2, cy = r.y + r.height / 2;
    await t.p.mouse.move(cx, cy - 70); await t.p.mouse.down(); for (let i = 0; i < 160 && (await t.p.locator('.dish').count()); i++) await t.p.mouse.move(cx + Math.sin(i / 3) * 80, cy - Math.cos(i / 3) * 80); await t.p.mouse.up(); await t.wait(150);
    must((await t.calls('mix:whisk')).length === 1, 'whisk is sent once'); await t.p.locator('.tools button', { hasText: 'Test strand' }).click(); await t.wait(150); must((await t.p.locator('.match .num').innerText()) === '91%', 'strand match is shown'); await t.check('Mixed'); await t.btn('Lock in'); must((await t.calls('mix:lock')).length === 1, 'lock is sent');
    await t.show('Haircut result'); await t.p.locator('.tips button').nth(1).click(); await t.wait(80); must((await t.rpc('book:tip'))[0]?.amount === 50, 'tip amount'); await t.p.locator('.results footer button', { hasText: 'Reveal booth' }).click(); must((await t.calls('results:booth')).length === 1, 'booth button');
    await t.show('Colour result'); await t.btn('Next service'); must((await t.calls('results:close'))[0]?.next === true, 'next service of a bundle');
    await t.show('Nail machine'); await t.p.getByLabel('Checkerboard').click(); await t.p.getByLabel('Coffin').click(); await t.p.getByLabel('Sky Blue').click(); await t.p.mouse.move(420, 380); await t.wait(300); must((await t.p.locator('.display footer .num').innerText()) === '$250', 'design price'); await t.check('Nail machine, design'); await t.btn('Print nails'); const k = (await t.calls('kiosk:print'))[0]; must(k?.design === 'checkerboard' && k.shape === 'coffin' && k.colour === 'sky_blue', 'print request');
    await t.show('Nail machine'); must((await t.p.locator('.pick.on').count()) === 2, 'the chosen set is kept'); await t.p.locator('.clear').click(); await t.wait(80); must((await t.p.locator('.display footer .num').innerText()) === '$150', 'design can be removed');
  },
  async (t) => {
    await t.show('Look Book'); await t.btn('Long'); await t.wait(200); must((await t.p.locator('.card.photo').count()) === 2, 'long filter'); await t.p.locator('.card.photo').nth(1).click(); await t.p.locator('.toggle').click(); await t.wait(300); await t.p.locator('.pane .primary').click(); await t.wait(80); let q = (await t.calls('book:create'))[0]; must(q?.kind === 'cut' && q.req.cut === 'metsi' && q.req.addons[0] === 'finish', 'single booking');
    await t.show('Nail Studio'); await t.p.getByLabel('Sky Blue').click(); await t.p.locator('.card.shape').nth(4).click(); await t.p.locator('.card.extra').nth(0).click(); await t.p.locator('.card.extra').nth(2).click(); await t.wait(350); await t.check('Nail Studio, visit'); const total = await t.p.locator('.pane .primary .num').innerText(); await t.p.locator('.pane .primary').click(); await t.wait(80); q = (await t.calls('book:create'))[0]; must(q?.items && Object.keys(q.items).sort().join() === 'cut,lash,nails' && q.items.nails.polish === 'sky_blue' && q.items.nails.shape === 'stiletto' && q.items.cut.addons.includes('finish'), 'three services in one visit'); must(/^\$\d/.test(total), 'visit has a price');
    await t.show('Lash and Facial'); await t.btn('Express facial'); await t.wait(300); await t.check('Express facial');
    await t.show('Gallery'); await t.wait(200); await t.p.locator('.shot .primary').nth(1).click(); await t.wait(250); must((await t.p.locator('.pane h2').innerText()) === 'Lilac', 'gallery books the same look');
    await t.show('Retail Shelf'); await t.p.getByLabel('One more Gloss Shampoo').click(); await t.p.getByLabel('One more Gloss Shampoo').click(); await t.p.getByLabel('One more Argan Hair Oil').click(); await t.wait(150); await t.check('Retail Shelf, bag'); await t.btn('Pay from bank'); await t.wait(200); must((await t.calls('retail:buy')).map((c) => c.product).join() === 'retail_shampoo,retail_shampoo,retail_hair_oil', 'bag is bought item by item');
    await t.show('Work Here'); await t.p.locator('textarea').fill('4 years experience'); await t.btn('Take photo'); await t.wait(200); await t.p.locator('.form input').fill('32'); await t.check('Work Here, filled'); await t.btn('Submit application'); await t.wait(80); const a = (await t.rpc('staff:apply'))[0]; must(a?.percent === 32 && a.note === '4 years experience' && a.portrait.startsWith('data:image/jpeg') && a.portrait.length < 120000, 'application');
  },
  async (t) => {
    await t.show('Queue'); await t.p.locator('.item .primary').nth(1).click(); await t.wait(80); must((await t.calls('queue:accept'))[0]?.id === 4, 'queue accepts the least patient walk-in');
    await t.show('Hire and Roster'); await t.p.locator('.applicant .primary').first().click(); await t.wait(80); must((await t.rpc('staff:decide'))[0]?.accept === true, 'approve'); await t.p.locator('.applicant .ghost').first().click(); must((await t.rpc('staff:decide')).length === 1, 'decline asks first'); await t.p.locator('.applicant .ghost').first().click(); await t.wait(80); must((await t.rpc('staff:decide'))[1]?.accept === false, 'then declines');
    await t.show('Analytics'); await t.wait(200); const c = await t.p.locator('.chart svg').boundingBox(); await t.p.mouse.move(c.x + c.width * 0.35, c.y + 60); await t.wait(250); must((await t.p.locator('.tip.on').count()) === 1, 'chart readout'); await t.check('Analytics, readout');
    await t.show('Inventory'); await t.p.getByLabel('One more Ash').click(); await t.p.getByLabel('One more Nail File Kit').click(); await t.wait(120); await t.check('Inventory, order'); await t.p.locator('.rush').first().click(); await t.wait(120); must((await t.calls('stock:emergency'))[0]?.product === 'dye_mahogany', 'emergency order'); await t.btn('Order delivery'); await t.wait(80); const o = (await t.rpc('stock:order'))[0]; must(o?.items.dye_ash === 1 && o.items.retail_file_kit === 1 && Object.keys(o.items).length === 2, 'delivery order');
    await t.show('Reveal booth'); await t.wait(250); await t.btn('Add to the gallery'); await t.wait(80); const s = (await t.rpc('booth:save'))[0]; must(s?.before && s.after && s.after.length < 90000, 'both photos are saved'); await t.p.keyboard.press('Escape');
    await t.show('Inventory'); await t.p.keyboard.press('Escape'); await t.wait(250); must((await t.calls('desk:close')).length === 1 && (await t.p.locator('#stage > *').count()) === 0, 'Esc closes the desk');
  },
].map((fn) => async () => { const t = await open(1920, 1080); await fn(t); await t.p.close(); });
const small = [[1280, 720], [1440, 1080], [3440, 1440]].map(([w, h]) => async () => { const t = await open(w, h); for (const v of ['Colour shelf', 'Nail Studio', 'Inventory', 'Nail machine', 'Colour result', 'Consultation']) { await t.show(v); await t.check(v); } await t.p.close(); });
const bar = async () => { const p = await b.newPage({ viewport: { width: 1600, height: 900 } }); await p.goto(url.replace('?bare', '')); await p.waitForTimeout(500); await p.locator('#bar button', { hasText: 'Inventory' }).click(); await p.waitForTimeout(600); must((await p.locator('.desk .ware').count()) === 31, 'the toolbar switches screens'); const r = await p.locator('.desk').boundingBox(); must(r.y > 44 && r.y + r.height < 900, 'the toolbar does not cover the page'); await p.screenshot({ path: `${out}/toolbar.png` }); await p.close(); };

const jobs = [tour(4, 0), tour(4, 1), tour(4, 2), tour(4, 3), ...use, ...small, bar];
await Promise.all([0, 1, 2, 3].map(async () => { while (jobs.length) { try { await jobs.shift()(); } catch (e) { errors.push(e.message.split('\n')[0]); } } }));
await b.close();
console.log(errors.length ? [...new Set(errors)].join('\n') : `${all.length} screens passed.`);
process.exit(errors.length ? 1 : 0);
