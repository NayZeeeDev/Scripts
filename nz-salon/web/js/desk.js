// Consultation, reception desk, polish wall, take-home shelf and reveal photo.
const closeBtn = (fn) => h('button.round', { onclick: fn, 'aria-label': 'Close' }, ico('close'));
const itemsPrice = (items) => items.reduce((a, i) => a + i.price, 0);
const photo = (p) => (p.portrait ? h('img.photo', { src: p.portrait, alt: '' }) : h('div.photo', null, (p.name || '?').split(' ').map((w) => w[0]).join('').slice(0, 2)));

on.consult = (c) => {
  const m = mood(c.patience), many = c.items.length > 1;
  let pick = 0;
  const close = () => { shut(); post('consult:close'); };
  const draw = (err) => {
    const { kind, req } = c.items[pick]; let facts;
    if (kind === 'nails') { const p = by(CFG.polishes, req.polish); facts = [['Shape', by(CFG.shapes, req.shape).name], ['Length', h('b.num', null, `${req.length} mm`)], ['Polish', h('span.row', null, swatch(p.rgb), h('b', null, p.name))]]; }
    else if (kind === 'cut') { const k = by(CFG.cuts, req.cut); facts = [['Style', k.name], ['Left, middle, right', h('b.num', null, `${k.len.join(' / ')} cm`)], ['Length', cap(k.size)]]; }
    else if (kind === 'dye') { const k = by(CFG.shades, req.shade); facts = [['Shade', h('span.row', null, swatch(k.rgb), h('b', null, k.name))], ['Formula', `${Object.values(k.recipe).reduce((a, b) => a + b, 0)} pours`], ['Colour', h('span.lockchip', { svg: Art.lock(k.rgb) })]]; }
    else if (kind === 'lash') facts = [['Brow', by(CFG.brows, req.brow).name], ['Lift', 'Both eyes'], ['Tint', 'Both eyes']];
    else facts = [['Treatment', by(CFG.facials, req.facial).name], ['Steps', '5'], ['After', 'A calmer client']];
    const more = extras(req);
    open(h('div.panel.consult', { 'data-panel': 'consult' }, h('div.pic', null, preview(kind, req)), h('div.body', null,
      h('div.head', null, h('div', null, h('p.soft', null, many ? 'Bundle appointment' : KIND[kind]), h('h1', null, c.name)), closeBtn(close)),
      h('p.quote', null, `“${c.quote}”`),
      many && h('div.seg', null, c.items.map((it, i) => h(`button${i === pick ? '.on' : ''}`, { onclick: () => { pick = i; draw(); } }, KIND[it.kind]))),
      h('div.facts', null, facts.map(([k, v]) => h('div', null, h('span.sub', null, k), typeof v === 'string' ? h('b', null, v) : v))),
      more.length ? h('div.plus', null, more.map((x) => h('span', null, x))) : null,
      h('div.moods', null, Object.keys(face).map((n) => h(`div${n === m ? '.on' : ''}`, null, h('i.ico', { svg: moodIcon(n) }), n))),
      h('p.soft', null, 'Pays ', h('b.num.hi', null, `${money(Math.round(c.price * CFG.minShare))} to ${money(c.price)}`), ' by grade, plus tips for good work.'),
      h('p.err', null, err || ''), h('div.acts', null, h('button.quiet', { onclick: close }, 'Not now'), h('button.primary', { autofocus: true, onclick: press(async () => { const r = await post('consult:accept', { id: c.id }); if (r.ok) shut(); else draw(r.err || 'That did not work. Try again.'); }) }, 'Accept client')))), close);
  };
  draw();
};

// Reception ----------------------------------------------------------------------
let D = null, tab = null, cart = {}, G = { page: 0, data: null }, R = null, pickDay = null;
const pickd = { kind: 'cut', bundle: null, part: 0, size: 'all', reqs: {} }, apply = { percent: 40, note: '', portrait: null };
const closeDesk = () => { D = null; shut(); post('desk:close'); };
on.desk = (d) => {
  D = d; cart = {}; apply.portrait = null; G = { page: 0, data: null }; R = null; pickd.bundle = null; pickd.part = 0;
  const q = pickd.reqs; q.cut ||= { cut: CFG.cuts[0].id, addons: [] }; q.dye ||= { shade: 'copper', addons: [] }; q.nails ||= { shape: 'round', polish: 'classic_red', length: 16, addons: [] }; q.lash ||= { brow: CFG.brows[0].id, addons: [] }; q.facial ||= { facial: CFG.facials[0].id, addons: [] };
  tab = d.duty ? 'queue' : 'book';
  render();
};
async function refresh() { const d = await post('desk:refresh'); if (d.err) toast(d.err, 'bad'); else if (D) { D = d; render(); } }
const act = (name, data, ok) => press(async () => { const { res, err } = await rpc(name, data); if (err) toast(err, 'bad'); else if (ok) toast(typeof ok === 'function' ? ok(res) : ok, 'good'); await refresh(); });

function tabs() {
  const t = [];
  if (D.duty) t.push(['queue', 'Queue', D.queue.length + D.bookings.length]);
  t.push(['book', 'Book'], ['gallery', 'Lookbook']);
  if (D.staff) t.push(['stock', 'Inventory']);
  t.push(['team', 'Team']);
  if (D.owner) t.push(['hire', 'Hire', D.apps.length], ['chart', 'Reports']);
  if (!D.staff) t.push(['work', 'Work here']);
  return t;
}
function render() {
  const list = tabs();
  if (!list.some((t) => t[0] === tab)) tab = 'book';
  open(h('div.panel.desk', { 'data-panel': 'desk' }, h('nav', null,
    list.map(([id, name, n]) => h(`button${id === tab ? '.on' : ''}`, { onclick: () => { tab = id; render(); } }, ico(id), h('span', null, name), n ? h('em.num', null, n) : null)),
    h('div.foot', null, h(`div.state${D.open ? '.on' : ''}`, null, h('i'), D.open ? 'Open' : 'Closed'), D.staff && h(`button.${D.duty ? 'quiet' : 'primary'}.small`, { onclick: act('staff:clock', {}, (r) => (r.duty ? 'You are on shift. Flip the door sign to open.' : 'You are off shift.')) }, D.duty ? 'Clock out' : 'Clock in'))),
    h('main', { 'data-key': tab }, ...VIEW[tab]())), closeDesk);
}
const head = (title, sub, right) => h('div.head', null, h('div', null, h('h1', null, title), sub && h('p.soft', null, sub)), h('div.row', null, right || '', closeBtn(closeDesk)));
const seg = (items, value, set) => h('div.seg', null, items.map(([id, name]) => h(`button${id === value ? '.on' : ''}`, { onclick: () => { set(id); render(); } }, name)));
const card = (sel, chosen, fn, ...kids) => h(`button.card${sel}${chosen ? '.on' : ''}`, { 'aria-pressed': String(!!chosen), onclick: () => { fn(); render(); } }, ...kids, h('i.mark', { svg: icon('check') }));
const none = (i, text) => h('div.none', null, ico(i), h('p', null, text));

/** Menu for one service. Changes pickd.reqs[kind]. */
function menu(kind) {
  const q = pickd.reqs[kind];
  if (kind === 'cut') return [seg([['all', 'All'], ['short', 'Short'], ['medium', 'Medium'], ['long', 'Long']], pickd.size, (s) => { pickd.size = s; }),
    h('div.looks', null, CFG.cuts.filter((x) => pickd.size === 'all' || x.size === pickd.size).map((x) => card('.look', x.id === q.cut, () => { q.cut = x.id; }, lookArt(x), h('div', null, h('b', null, x.name), h('span.num', null, money(x.price))))))];
  if (kind === 'dye') return [h('div.shades', null, CFG.shades.map((x) => card('.shade', x.id === q.shade, () => { q.shade = x.id; }, h('span', { svg: Art.lock(x.rgb) }), h('b', null, x.name), h('span.num', null, money(x.price)))))];
  if (kind === 'lash') return [h('div.faces', null, CFG.brows.map((x) => card('.look', x.id === q.brow, () => { q.brow = x.id; }, h('span', { svg: Art.face({ brow: x.points }) }), h('div', null, h('b', null, x.name), h('span.num', null, money(x.price)))))), h('p.soft', null, 'Brow shaping, a lash lift and a tint in one visit.')];
  if (kind === 'facial') return [h('div.faces', null, CFG.facials.map((x, i) => card('.look', x.id === q.facial, () => { q.facial = x.id; }, h('span', { svg: Art.face({ mask: true, skin: [[226, 176, 146], [206, 150, 118], [236, 190, 164]][i] }) }), h('div', null, h('b', null, x.name), h('span.num', null, money(x.price)))))), h('p.soft', null, `Steam, cleanse, mask, peel, moisturise. Your stamina recovers faster for ${CFG.boost} minutes after.`)];
  const p = by(CFG.polishes, q.polish);
  return [h('section', null, h('h2', null, 'Shape'), h('div.five', null, CFG.shapes.map((x) => card('.chip', x.id === q.shape, () => { q.shape = x.id; }, h('span', { svg: Art.chip({ shape: x.id, colour: p.rgb }) }), h('b', null, x.name))))),
    h('section', null, h('h2', null, 'Polish'), h('div.six', null, CFG.polishes.map((x) => card('.finger', x.id === q.polish, () => { q.polish = x.id; }, h('span', { svg: Art.chip({ shape: 'round', colour: x.rgb }) }), h('b', null, x.name))))),
    h('section', null, h('h2', null, 'Length', h('b.num', { id: 'len' }, `${q.length} mm`)), h('input', { type: 'range', 'aria-label': 'Nail length', min: CFG.nailRange[0], max: CFG.nailRange[1], value: q.length, oninput: (e) => { q.length = +e.target.value; $('len').textContent = `${q.length} mm`; }, onchange: () => render() }))];
}
const basePrice = (kind, q) => (kind === 'cut' ? by(CFG.cuts, q.cut) : kind === 'dye' ? by(CFG.shades, q.shade) : kind === 'lash' ? by(CFG.brows, q.brow) : kind === 'facial' ? by(CFG.facials, q.facial) : by(CFG.shapes, q.shape)).price;
const fullPrice = (kind) => basePrice(kind, pickd.reqs[kind]) + pickd.reqs[kind].addons.reduce((a, id) => a + by(CFG.addons, id).price, 0);

const VIEW = {
  queue() {
    const rows = [...D.bookings.map((b) => ({ ...b, real: true })), ...D.queue.sort((a, b) => a.patience - b.patience)];
    return [head('Queue', 'Bookings first, then whoever has the least patience left.'), h('div.scroll', null, rows.length ? h('div.list', null, rows.map((r) => {
      const m = r.real ? null : mood(r.patience), first = r.items[0];
      return h('div.item', null, h('div.thumb', null, preview(first.kind, first.req)), h('div.grow', null, h('b', null, r.name), h('p.soft', null, r.items.map((i) => `${KIND[i.kind]}: ${describe(i.kind, i.req)}`).join(', then ')), h('div.plus', null, r.real && h('span', null, r.bundle || 'Booking'), r.items.flatMap((i) => extras(i.req)).map((x) => h('span', null, x)))),
        m && h('div.feel', null, h('i.ico', { svg: moodIcon(m) }), h('div', null, h('span.sub', null, m), h('div.meter', null, h('i', { style: `transform:scaleX(${r.patience / 100})` })))), h('b.num', null, money(r.price)),
        h('button.primary', { onclick: press(async () => { const x = await post(r.real ? 'book:accept' : 'queue:accept', { id: r.id }); if (x.ok) { D = null; shut(); } else { toast(x.err, 'bad'); await refresh(); } }) }, 'Accept')); })) : none('queue', D.open ? 'No one is waiting right now.' : 'Flip the door sign to open, and clients will start coming in.'))];
  },

  book() {
    if (D.booking) { const b = D.booking; return [head('Your booking'), h('div.item', null, h('div.thumb', null, preview(b.items[0].kind, b.items[0].req)), h('div.grow', null, h('b', null, b.bundle || KIND[b.items[0].kind]), h('p.soft', null, b.items.map((i) => describe(i.kind, i.req)).join(', then ')), h('p.soft', null, b.status === 'waiting' ? 'Waiting for a stylist to take you. Stay in the salon.' : 'Your stylist has started.')), h('b.num', null, money(b.price)), confirmButton('button.quiet', 'Cancel booking', 'Cancel and refund', async () => { const { err } = await rpc('book:cancel'); if (err) toast(err, 'bad'); await refresh(); }))]; }
    const bun = pickd.bundle && by(CFG.bundles, pickd.bundle), kinds = bun ? bun.kinds : [pickd.kind], kind = kinds[Math.min(pickd.part, kinds.length - 1)], q = pickd.reqs[kind];
    const off = bun ? bun.off : 0, raw = kinds.map((k) => Math.round(fullPrice(k) * (1 - off))), loyal = (D.visits + 1) % D.every === 0;
    const total = raw.reduce((a, p) => a + (loyal ? Math.round(p * (1 - D.loyaltyOff)) : p), 0), adds = CFG.addons.filter((a) => a.kind === kind), stamps = D.visits % D.every;
    const closed = !D.open || D.onDuty - (D.duty ? 1 : 0) < 1;
    return [head('Book a visit', 'You pay by the grade your stylist earns.'), h('div.booking', null,
      h('div.services', null, Object.keys(KIND).map((k) => h(`button${!bun && k === pickd.kind ? '.on' : ''}`, { onclick: () => { pickd.bundle = null; pickd.kind = k; pickd.part = 0; render(); } }, ico(k), KIND[k])), h('span.sub', null, 'Bundles'), CFG.bundles.map((b) => h(`button.bun${pickd.bundle === b.id ? '.on' : ''}`, { onclick: () => { pickd.bundle = b.id; pickd.part = 0; render(); } }, ico('bundle'), h('span', null, b.name, h('small', null, `${b.kinds.length} services, ${Math.round(b.off * 100)}% off`))))),
      h('div.scroll.menu', { 'data-key': kind }, bun && seg(kinds.map((k, i) => [i, KIND[k]]), pickd.part, (i) => { pickd.part = i; }), ...menu(kind)),
      h('aside', null, h('div.hero', { 'data-key': kind }, preview(kind, q)), h('div', null, h('h2', null, describe(kind, q)), h('p.soft', null, bun ? `${bun.name}, part ${pickd.part + 1} of ${kinds.length}` : KIND[kind])),
        adds.map((a) => { const has = q.addons.includes(a.id); return h(`button.addon${has ? '.on' : ''}`, { role: 'switch', 'aria-checked': String(has), onclick: () => { q.addons = has ? q.addons.filter((x) => x !== a.id) : [...q.addons, a.id]; render(); } }, h('i.tog'), h('span', null, a.name), h('b.num', null, `+${money(a.price)}`)); }),
        h('div.stamps', { title: `${stamps} of ${D.every} visits` }, Array.from({ length: D.every }, (_, i) => h(`i${i < stamps ? '.on' : ''}${i === D.every - 1 ? '.gift' : ''}`, { svg: icon(i === D.every - 1 ? 'gift' : 'check') }))),
        h('p.soft.fine', null, closed ? (D.open ? 'No one is on shift to take you right now.' : 'The salon is closed. Come back when the sign says open.') : loyal ? `This is your ${D.every}th visit: ${Math.round(D.loyaltyOff * 100)}% off today.` : `Held now. You get back up to ${money(total - Math.round(total * CFG.minShare))} if the result falls short.`),
        h('button.primary.wide', { disabled: closed, onclick: press(async () => { const body = bun ? { bundle: bun.id, items: Object.fromEntries(kinds.map((k) => [k, pickd.reqs[k]])) } : { kind, req: q }; const { err } = await post('book:create', body); if (err) toast(err, 'bad'); else { toast('Booked. A stylist will call you over.', 'good'); await refresh(); } }) }, 'Book for up to ', h('span.num', null, money(total)))))];
  },

  gallery() {
    if (!G.data) { rpc('gallery:list', { page: G.page }).then(({ res, err }) => { if (!D) return; G.data = res || { cards: [] }; if (err) toast(err, 'bad'); if (tab === 'gallery') render(); }); return [head('Lookbook', 'Real results, shared by the people wearing them.'), h('div.shots', null, Array.from({ length: 6 }, () => h('div.shot.wait')))]; }
    const go = (p) => { G = { page: p, data: null }; render(); };
    return [head('Lookbook', 'Real results, shared by the people wearing them.', G.data.cards.length ? h('div.row', null, h('button.quiet.small', { disabled: !G.page, onclick: () => go(G.page - 1) }, 'Newer'), h('button.quiet.small', { disabled: !G.data.more, onclick: () => go(G.page + 1) }, 'Older')) : null),
      h('div.scroll', null, G.data.cards.length ? h('div.shots', null, G.data.cards.map((c) => h('div.shot', { 'data-key': c.id }, h('div.two', null, c.before ? h('img', { src: c.before, alt: 'Before' }) : h('span.thumb', null, preview(c.kind, c.req)), h('img', { src: c.after, alt: 'After' }), h('b.grade', null, c.letter)), h('div.cap', null, h('div', null, h('b', null, describe(c.kind, c.req)), h('span.sub', null, `${c.customer}, by ${c.stylist}`)), c.mine && confirmButton('button.quiet.small', 'Remove', 'Remove it?', async () => { const { err } = await rpc('gallery:remove', { id: c.id }); if (err) toast(err, 'bad'); go(G.page); }), h('button.primary.small', { onclick: () => { pickd.bundle = null; pickd.kind = c.kind; pickd.reqs[c.kind] = { ...c.req, addons: [...(c.req.addons || [])] }; tab = 'book'; render(); } }, 'Book this'))))) : none('camera', 'No photos yet. After an appointment, step into the reveal booth to add the first one.'))];
  },

  stock() {
    const all = [...CFG.dyes.map((d) => ({ ...d, pid: `dye_${d.id}`, cost: CFG.stock.dyePrice, art: Art.lock(d.rgb) })), ...CFG.polishes.map((d) => ({ ...d, pid: `polish_${d.id}`, cost: CFG.stock.polishPrice, art: Art.chip({ shape: 'round', colour: d.rgb }) })), ...CFG.retail.map((d, i) => ({ ...d, pid: `retail_${d.id}`, art: d.prop ? Art.kit() : Art.bottle(d.rgb, i) }))];
    const count = all.reduce((a, p) => a + (cart[p.pid] || 0), 0), total = all.reduce((a, p) => a + (cart[p.pid] || 0) * p.cost, 0);
    const line = (p) => { const [uses, present, rack] = D.stock[p.pid] || [0, 0, 0], n = cart[p.pid] || 0, add = (k) => { cart[p.pid] = Math.max(0, n + k); render(); };
      return h(`div.ware${!rack && uses < 2 ? '.low' : ''}`, null, h('span.pic', { svg: p.art }), h('div.grow', null, h('b', null, p.name), ticks(uses, present), h('span.sub', null, h('span.num', null, rack), ' in stock room')), D.canOrder && h('div.step', null, h('button', { 'aria-label': `One less ${p.name}`, disabled: !n, onclick: () => add(-1) }, ico('minus')), h('b.num', null, n), h('button', { 'aria-label': `One more ${p.name}`, disabled: count >= CFG.stock.maxOrder, onclick: () => add(1) }, ico('plus')))); };
    const part = (t, cost, a, b) => h('section', null, h('h2', null, t, h('span.num', null, cost)), h('div.goods', null, all.slice(a, b).map(line)));
    return [head('Inventory', `Each bottle has ${CFG.uses} uses. Marks show what is left on the shelf.`), h('div.scroll', null, part('Hair dye', `${money(CFG.stock.dyePrice)} each`, 0, 13), part('Nail polish', `${money(CFG.stock.polishPrice)} each`, 13, 25), part('Take-home', `sells for ${money(Math.min(...CFG.retail.map((r) => r.price)))} to ${money(Math.max(...CFG.retail.map((r) => r.price)))}`, 25)),
      h('div.bill', null, D.canOrder ? [h('span.soft', null, h('span.num', null, `${count}/${CFG.stock.maxOrder}`), ' products'), h('b.num', null, money(total)), h('button.primary', { disabled: !count, onclick: press(async () => { const { res, err } = await rpc('stock:order', { items: Object.fromEntries(Object.entries(cart).filter(([, n]) => n)) }); if (err) toast(err, 'bad'); else { cart = {}; toast(`Ordered ${res.count} products. The truck is on its way.`, 'good'); } await refresh(); }) }, 'Order delivery')] : h('span.soft', null, 'Only the owner can order stock.'))];
  },

  team() {
    const S = [['cutting', 'Cutting'], ['colouring', 'Colouring'], ['styling', 'Styling'], ['manicure', 'Manicure'], ['esthetics', 'Esthetics']], team = [...D.team].sort((a, b) => (b.owner - a.owner) || (b.duty - a.duty));
    return [head('Team', `${D.onDuty} on shift`), h('div.scroll', null, team.length ? h('div.list', null, team.map((t) => h('div.item', null, photo(t), h('div.who', null, h('b', null, t.name), h('p.soft', null, h(`i.dot${t.duty ? '.on' : ''}`), t.owner ? 'Owner' : t.duty ? 'On shift' : 'Off shift'), h('p.soft', null, h('span.num', null, t.served), ' served', t.percent && !t.owner ? [', ', h('span.num', null, `${t.percent}%`), ' per client'] : '')),
      h('div.skills', null, S.map(([k, n]) => h('div', null, h('span', null, n, h('b.num', null, t.skills[k])), h('div.meter', null, h('i', { style: `transform:scaleX(${t.skills[k] / CFG.staff.maxLevel})` }))))), D.owner && !t.owner && confirmButton('button.quiet.small', 'Let go', 'Let them go?', async () => { const { err } = await rpc('staff:fire', { identifier: t.identifier }); if (err) toast(err, 'bad'); await refresh(); })))) : none('team', 'No one works here yet.'))];
  },

  hire() {
    const decide = (a, accept) => async () => { const { err } = await rpc('staff:decide', { identifier: a.identifier, accept }); if (err) toast(err, 'bad'); else toast(accept ? `${a.name} is hired.` : `${a.name} was turned down.`, 'good'); await refresh(); };
    return [head('Hire', 'People keep their share of each client and all of their tips.'), h('div.scroll', null, D.apps.length ? h('div.list', null, D.apps.map((a) => h('div.item', null, photo(a), h('div.grow', null, h('b', null, a.name), h('p.soft', null, a.note || 'No note')), h('div.ask', null, h('b.num', null, `${a.percent}%`), h('span.sub', null, 'per client')), confirmButton('button.quiet', 'Decline', 'Decline?', decide(a, false)), h('button.primary', { onclick: press(decide(a, true)) }, 'Accept')))) : none('hire', 'No applications right now. Players apply from the Work here tab.'))];
  },

  chart() {
    if (!R) { rpc('owner:report').then(({ res, err }) => { if (!D) return; R = res || { days: [], kinds: [], pay: [], log: [] }; if (err) toast(err, 'bad'); if (tab === 'chart') render(); }); return [head('Reports', 'The last 14 days.'), h('div.none', null, h('p', null, 'Adding it up.'))]; }
    const end = new Date(`${R.today || new Date().toISOString().slice(0, 10)}T12:00:00Z`), days = Array.from({ length: 14 }, (_, i) => { const d = new Date(end - (13 - i) * 864e5), id = d.toISOString().slice(0, 10), r = R.days.find((x) => x.day === id); return { id, label: d.toLocaleDateString('en-GB', { weekday: 'short', day: 'numeric', timeZone: 'UTC' }), taken: +(r?.taken || 0), owner: +(r?.owner || 0), served: +(r?.served || 0) }; });
    const top = Math.max(1, ...days.map((d) => d.taken)), step = [50, 100, 250, 500, 1000, 2500, 5000, 10000, 25000, 50000, 1e5, 1e6].find((s) => top / s <= 4) || top, max = Math.ceil(top / step) * step, sum = (k) => days.reduce((a, d) => a + d[k], 0), hov = days.find((d) => d.id === pickDay) || days[13];
    const stat = (k, v) => h('div', null, h('span.sub', null, k), h('b.num', null, v)), NAME = { ...KIND, retail: 'Take-home', kiosk: 'Nail machine' }, km = Math.max(1, ...R.kinds.map((k) => +k.taken));
    return [head('Reports', 'The last 14 days.'), h('div.scroll', null, h('div.stats', null, stat('Taken', money(sum('taken'))), stat('Your share', money(sum('owner'))), stat('Clients served', sum('served')), stat('Average ticket', money(sum('served') ? Math.round(sum('taken') / sum('served')) : 0))),
      h('div.charts', null, h('section.chart', null, h('h2', null, 'Money taken by day', h('span', null, `${hov.label}: `, h('b.num', null, money(hov.taken)), `, ${hov.served} served`)), h('div.plot', null, Array.from({ length: Math.round(max / step) + 1 }, (_, i) => h('i.grid', { style: `bottom:${(i * step / max) * 100}%` }, h('span.num', null, money(i * step)))), h('div.cols', null, days.map((d) => h(`div.col${d.id === hov.id ? '.on' : ''}`, { tabIndex: 0, 'aria-label': `${d.label}: ${money(d.taken)}, ${d.served} served`, onpointerenter: () => { pickDay = d.id; render(); } }, h('i', { style: `height:${(d.taken / max) * 100}%` }))))), h('div.axis', null, days.map((d, i) => h('span', null, i % 2 ? d.label : '')))),
        h('section.chart', null, h('h2', null, 'By service'), R.kinds.length ? R.kinds.map((k) => h('div.hbar', null, h('span', null, NAME[k.kind]), h('div', null, h('i', { style: `width:${(+k.taken / km) * 100}%` })), h('b.num', null, money(k.taken)))) : h('p.soft', null, 'Nothing yet.'))),
      h('div.charts.even', null, h('section', null, h('h2', null, 'Payroll'), h('table', null, h('tr', null, ['Name', 'Clients', 'Grade', 'Share', 'Tips'].map((x) => h('th', null, x))), R.pay.map((p) => h('tr', null, h('td', null, p.name), h('td.num', null, p.n), h('td.num', null, p.score ? Math.round(p.score) : '-'), h('td.num', null, money(p.cut)), h('td.num', null, money(p.tips)))))),
        h('section', null, h('h2', null, 'Latest entries'), h('table', null, h('tr', null, ['When', 'What', 'By', 'Taken', 'You'].map((x) => h('th', null, x))), R.log.slice(0, 14).map((l) => h('tr', null, h('td.num', null, l.at), h('td', null, NAME[l.kind]), h('td', null, l.name || '-'), h('td.num', null, money(+l.gross + +l.tip)), h('td.num', null, money(l.owner_cut))))))))];
  },

  work() {
    if (!D.hasOwner) return [head('Work here'), none('work', 'The salon has no owner yet, so there is no one to read applications.')];
    if (D.application) { const a = D.application; return [head('Work here', 'Your application is with the owner.'), h('div.item', null, photo(a), h('div.grow', null, h('b', null, `Asking for ${a.percent}% per client, plus all tips`), a.note && h('p.soft', null, a.note)), confirmButton('button.quiet', 'Withdraw', 'Withdraw it', async () => { const { err } = await rpc('staff:withdraw'); if (err) toast(err, 'bad'); await refresh(); }))]; }
    const S = CFG.staff;
    return [head('Work here', `${D.ownerName} reads every application.`), h('div.scroll.form', null, h('div.shotbox', null, apply.portrait ? h('img', { src: apply.portrait, alt: 'Your portrait' }) : h('div', null, ico('camera'), 'A studio portrait of your character'), h('button.quiet', { onclick: press(async () => { const r = await post('portrait'); try { if (!r.txd) throw 0; apply.portrait = await studio(r.txd, r.url); render(); } catch { toast(r.err || 'The photo did not come out. Try again.', 'bad'); } }) }, apply.portrait ? 'Retake my photo' : 'Take my photo')),
      h('div', null, h('section', null, h('h2', null, 'Your share per client', h('b.num.hi', { id: 'share' }, `${apply.percent}%`)), h('input', { type: 'range', 'aria-label': 'Your share per client', min: S.min, max: S.max, value: apply.percent, oninput: (e) => { apply.percent = +e.target.value; $('share').textContent = `${apply.percent}%`; } }), h('p.soft', null, 'Of what the client pays. Tips are always yours in full.')),
        h('section', null, h('h2', null, 'Experience', h('span.num', { id: 'chars' }, `${apply.note.length}/${S.note}`)), h('textarea', { placeholder: 'What you have done and when you can work (optional)', maxLength: S.note, value: apply.note, oninput: (e) => { apply.note = e.target.value; $('chars').textContent = `${apply.note.length}/${S.note}`; } })),
        h('button.primary', { onclick: press(async () => { const { err } = await rpc('staff:apply', { percent: apply.percent, note: apply.note.trim(), portrait: apply.portrait || undefined }); if (err) toast(err, 'bad'); else toast('Application sent.', 'good'); await refresh(); }) }, 'Send application')))];
  },
};

// Polish wall, step 6 of a manicure ---------------------------------------------
on.polishPick = (d) => {
  const close = () => { shut(); post('polish:close'); }, want = by(CFG.polishes, d.want), extra = money(CFG.stock.polishPrice * CFG.stock.emergencyMultiplier);
  const draw = (stock, err) => open(h('div.panel.wall', { 'data-panel': 'polish' }, h('div.head', null, h('div', null, h('h1', null, 'Pick a polish'), h('p.soft.row', null, 'Your client asked for', swatch(want.rgb), want.name)), closeBtn(close)), h('div.six', null, CFG.polishes.map((p) => {
    const [uses, present] = stock[`polish_${p.id}`] || [0, 0], has = present && uses > 0;
    return h(`button.card.finger${has ? '' : '.gone'}`, { onclick: press(async () => { if (has) { const r = await post('polish:take', { id: p.id }); if (r.ok) shut(); else draw(stock, r.err); return; } const r = await post('stock:emergency', { product: `polish_${p.id}` }); if (r.err) draw(stock, r.err); else { toast(`Bought ${p.name} for ${money(r.price)}.`, 'good'); draw(r.stock); } }) }, h('span', { svg: Art.chip({ shape: 'round', colour: p.rgb }) }), h('b', null, p.name), has ? ticks(uses, true) : h('span.buy', null, `Buy ${extra}`)); })), h('p.err', null, err || '')), close);
  draw(d.stock);
};

// Take-home shelf ------------------------------------------------------------------
on.retail = (d) => {
  const close = () => { shut(); post('retail:close'); };
  const draw = (stock) => open(h('div.panel.wall', { 'data-panel': 'retail' }, h('div.head', null, h('div', null, h('h1', null, 'Take-home shelf'), h('p.soft', null, 'Paid from your bank, straight into your inventory.')), closeBtn(close)), h('div.products', null, CFG.retail.map((p, i) => {
    const [uses, present] = stock[`retail_${p.id}`] || [0, 0], n = present ? uses : 0;
    return h('div.product', null, h('span', { svg: p.prop ? Art.kit() : Art.bottle(p.rgb, i) }), h('b', null, p.name), h('span.sub', null, n ? `${n} on the shelf` : 'Sold out'), h('button.primary.small', { disabled: !n, 'aria-label': `Buy ${p.name}`, onclick: press(async () => { const r = await post('retail:buy', { product: `retail_${p.id}` }); if (r.err) toast(r.err, 'bad'); else toast(`${r.name} is in your inventory.`, 'good'); draw(r.stock || stock); }) }, h('span.num', null, money(p.price)))); }))), close);
  draw(d.stock);
};

// Reveal booth ------------------------------------------------------------------------
let beforeShot = null;
on.photo = async (d) => { try { beforeShot = await studio(d.txd, d.url); } catch { beforeShot = null; } };
on.reveal = async (d) => {
  const close = () => { shut(); post('booth:close'); };
  let after; try { after = await studio(d.txd, d.url); } catch { toast('The photo did not come out. Try again.', 'bad'); close(); return; }
  open(h('div.panel.reveal', { 'data-panel': 'reveal' }, h('div.head', null, h('div', null, h('h1', null, describe(d.kind, d.req)), h('p.soft', null, `By ${d.stylist}`)), closeBtn(close)), h('div.two', null, beforeShot && h('figure', null, h('img', { src: beforeShot, alt: 'Before' }), h('figcaption', null, 'Before')), h('figure', null, h('img', { src: after, alt: 'After' }), h('figcaption', null, 'After'))),
    h('p.soft', null, 'Adding it to the lookbook shows both photos and your name to everyone who opens the desk. You can remove it later.'), h('div.acts', null, h('button.quiet', { onclick: close }, 'Keep it to myself'), h('button.primary', { onclick: press(async () => { const { err } = await rpc('booth:save', { before: beforeShot || undefined, after }); if (err) toast(err, 'bad'); else { beforeShot = null; toast('Added to the lookbook.', 'good'); close(); } }) }, 'Add to lookbook'))), close);
};
