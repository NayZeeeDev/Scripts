// Consultation card, reception panel and polish picker.
on.consult = (c) => {
  const err = h('p.err'), m = mood(c.patience);
  const close = () => { shut(); post('consult:close'); };
  let art, facts;
  if (c.kind === 'nails') {
    const p = by(CFG.polishes, c.req.polish), s = by(CFG.shapes, c.req.shape);
    art = h('span', { svg: Art.hand({ shape: s.id, colour: p.rgb, len: c.req.length }) });
    facts = [['Shape', s.name], ['Length', h('b.num', null, `${c.req.length} mm`)], ['Polish', h('span.row', null, swatch(p.rgb), h('b', null, p.name))]];
  } else if (c.kind === 'cut') {
    const k = by(CFG.cuts, c.req.cut);
    art = lookArt(k); facts = [['Style', k.name], ['Left, middle, right', h('b.num', null, `${k.len.join(' / ')} cm`)], ['Size', k.size[0].toUpperCase() + k.size.slice(1)]];
  } else {
    const k = by(CFG.shades, c.req.shade);
    art = h('span', { svg: Art.lock(k.rgb), style: 'width:100%;border-radius:.6rem;overflow:hidden' }); facts = [['Shade', k.name], ['Formula', `${Object.values(k.recipe).reduce((a, b) => a + b, 0)} measures`], ['Swatch', swatch(k.rgb)]];
  }
  const accept = h('button.primary', { autofocus: true, onclick: () => busy(accept, async () => {
    const r = await post('consult:accept', { id: c.id });
    if (r.ok) shut(); else err.textContent = r.err || 'That did not work. Try again.';
  }) }, 'Accept client');
  open(h('div.panel.consult', null, h('div.pic', null, art), h('div.body', null,
    h('div', null, h('p.muted', null, KIND[c.kind]), h('h1', null, c.name), h('p', { style: 'margin-top:.4rem' }, `“${c.quote}”`)),
    h('div.facts', null, facts.map(([k, v]) => h('div', null, h('span.k', null, k), typeof v === 'string' ? h('b', null, v) : v))),
    h('div', null, h('h2', { style: 'margin-bottom:.5rem' }, 'Mood'), h('div.moods', null, Object.keys(face).map((n) => h(`div${n === m ? '.on' : ''}`, null, h('i', { svg: moodIcon(n) }), n)))),
    h('p.muted', null, 'Pays ', h('b.num', { style: 'color:var(--text)' }, `${money(Math.round(c.price * CFG.minShare))} to ${money(c.price)}`), ' by grade, plus a tip for good work.'),
    err, h('div.acts', null, h('button.ghost', { onclick: close }, 'Not now'), accept))), close);
};

// Reception ---------------------------------------------------------------------
let D = null, tab = null, book = { kind: 'cut', cut: null, size: 'all', shade: null, shape: 'round', polish: 'classic_red', length: 16 }, cart = {}, apply = { percent: 40, note: '', portrait: null };
const closeDesk = () => { D = null; shut(); post('desk:close'); };
on.desk = (d) => {
  D = d; cart = {}; apply.portrait = null;
  book.cut ||= CFG.cuts[0].id; book.shade ||= CFG.shades[5].id;
  tab = d.duty && d.bookings.length ? 'requests' : 'book';
  render();
};
async function refresh() {
  const d = await post('desk:refresh');
  if (d.err) toast(d.err, 'bad'); else if (D) { D = d; render(); }
}

function tabs() {
  const t = [['book', 'Book a service']];
  if (D.duty) t.unshift(['requests', 'Bookings', D.bookings.length]);
  if (D.staff) { t.push(['stock', 'Inventory'], ['team', 'Team']); if (D.owner) t.push(['hire', 'Hire', D.apps.length]); } else t.push(['work', 'Work here'], ['team', 'Team']);
  return t;
}

function render() {
  const list = tabs();
  if (!list.some((t) => t[0] === tab)) tab = 'book';
  const clockBtn = D.staff && h('button', { className: D.duty ? 'ghost' : 'primary', onclick: () => busy(clockBtn, async () => {
    const { res, err } = await rpc('staff:clock');
    if (err) toast(err, 'bad'); else { toast(res.duty ? 'You are on shift. Flip the door sign to open.' : 'You are off shift.', 'good'); await refresh(); }
  }) }, D.duty ? 'Clock out' : 'Clock in');
  const keep = document.querySelector('.desk .scroll')?.scrollTop || 0, was = document.querySelector('.desk')?.dataset.tab;
  const el = h('div.panel.desk', { 'data-tab': tab }, h('div.side', null,
    h('div.brand', null, h('b', null, CFG.brand.name), h('span', null, CFG.brand.tagline)),
    list.map(([id, name, n]) => h(`button.tab${id === tab ? '.on' : ''}`, { onclick: () => { tab = id; render(); } }, name, n ? h('span.num', null, n) : null)),
    h('div.foot', null, h('div', null, h(`span.dot${D.open ? '.on' : ''}`), D.open ? 'Open now' : 'Closed'), h('div.muted', null, `${D.onDuty} on shift`), h('div.muted', null, 'Your bank ', h('b.num', { style: 'color:var(--text)' }, money(D.bank))),
      clockBtn, h('button.ghost', { onclick: closeDesk }, 'Close'))),
    h('div.main', null, ...VIEW[tab]()));
  open(el, closeDesk);
  if (was) el.style.animation = 'none';
  if (was === tab) { const s = el.querySelector('.scroll'); if (s) s.scrollTop = keep; }
}
const head = (title, sub, right) => h('div.head', null, h('div', null, h('h1', null, title), sub && h('p.muted', null, sub)), right);
const seg = (items, value, set) => h('div.seg', null, items.map(([id, name]) => h(`button${id === value ? '.on' : ''}`, { onclick: () => { set(id); render(); } }, name)));
const pick = (onsel, fn, ...kids) => h(`button.pick${onsel ? '.on' : ''}`, { 'aria-pressed': String(!!onsel), onclick: () => { fn(); render(); } }, ...kids);

const VIEW = {
  book() {
    if (D.booking) {
      const b = D.booking;
      return [head('Your booking'), h('div.item', null, h('div.grow', null, h('b', null, `${KIND[b.kind]}: ${describe(b.kind, b.req)}`), h('p.muted', null, b.status === 'waiting' ? 'Waiting for a stylist to take you. Stay in the salon.' : 'Your stylist has started.')), h('b.num', null, money(b.price)),
        confirmButton('button.ghost', 'Cancel booking', 'Cancel and refund', async () => { const { err } = await rpc('book:cancel'); if (err) toast(err, 'bad'); await refresh(); }))];
    }
    const kinds = seg([['cut', 'Haircut'], ['dye', 'Hair colour'], ['nails', 'Manicure']], book.kind, (k) => { book.kind = k; });
    let grid, art, name, sub, price, req, title;
    if (book.kind === 'cut') {
      const c = by(CFG.cuts, book.cut);
      title = 'Look book'; name = c.name; sub = `${c.size[0].toUpperCase() + c.size.slice(1)} hair`; price = c.price; req = { cut: c.id }; art = lookArt(c);
      grid = [h('div.group', { style: 'display:flex' }, seg([['all', 'All'], ['short', 'Short'], ['medium', 'Medium'], ['long', 'Long']], book.size, (s) => { book.size = s; })),
        h('div.looks', null, CFG.cuts.filter((x) => book.size === 'all' || x.size === book.size).map((x) => pick(x.id === c.id, () => { book.cut = x.id; }, h('div.pic', null, lookArt(x)), h('div.cap', null, h('b', null, x.name), h('span', null, x.size[0].toUpperCase() + x.size.slice(1))))))];
    } else if (book.kind === 'dye') {
      const c = by(CFG.shades, book.shade);
      title = 'Colour studio'; name = c.name; sub = 'All-over colour'; price = c.price; req = { shade: c.id }; art = h('span', { svg: Art.look({ ...by(CFG.cuts, 'alana'), colour: c.rgb }) });
      grid = [h('div.shades', null, CFG.shades.map((x) => pick(x.id === c.id, () => { book.shade = x.id; }, h('span.pic', { svg: Art.lock(x.rgb) }), x.name)))];
    } else {
      const s = by(CFG.shapes, book.shape), p = by(CFG.polishes, book.polish);
      title = 'Nail studio'; name = s.name; sub = `${p.name}, ${book.length} mm`; price = s.price; req = { shape: s.id, polish: p.id, length: book.length }; art = h('span', { svg: Art.hand({ shape: s.id, colour: p.rgb, len: book.length }) });
      const len = h('b.num', null, `${book.length} mm`);
      grid = [h('div.group', null, h('h2', null, 'Shape', h('span', null, s.note)), h('div.five', null, CFG.shapes.map((x) => pick(x.id === s.id, () => { book.shape = x.id; }, h('span', { svg: Art.chip({ shape: x.id, colour: p.rgb }) }), x.name)))),
        h('div.group', null, h('h2', null, 'Polish', h('span', null, p.name)), h('div.six', null, CFG.polishes.map((x) => pick(x.id === p.id, () => { book.polish = x.id; }, swatch(x.rgb), x.name)))),
        h('div.group', null, h('h2', null, 'Length', len), h('input', { type: 'range', 'aria-label': 'Nail length', min: CFG.nailRange[0], max: CFG.nailRange[1], value: book.length, oninput: (e) => { book.length = +e.target.value; len.textContent = `${book.length} mm`; }, onchange: () => render() }))];
    }
    const off = !D.open || D.onDuty - (D.duty ? 1 : 0) < 1;
    const go = h('button.primary', { disabled: off, onclick: () => busy(go, async () => {
      const { err } = await post('book:create', { kind: book.kind, req });
      if (err) toast(err, 'bad'); else { toast('Booked. A stylist will call you over.', 'good'); await refresh(); }
    }) }, `Book for up to ${money(price)}`);
    return [head(title, 'You pay by the grade your stylist earns.', kinds), h('div.split', null, h('div.scroll', null, grid),
      h('div.buy', null, h('div.pic', null, art), h('div', null, h('h2', null, name), h('p.muted', null, sub)), h('p.muted', { style: 'font-size:.86rem' }, off ? (D.open ? 'No one is on shift to take you right now.' : 'The salon is closed. Come back when the sign says open.') : `${money(price)} is held now. You get back up to ${money(price - Math.round(price * CFG.minShare))} if the result falls short.`), go))];
  },

  requests() {
    return [head('Bookings', 'Real customers waiting in the salon.'), h('div.scroll', null, D.bookings.length ? h('div.list', null, D.bookings.map((b) => {
      const go = h('button.primary', { onclick: () => busy(go, async () => { const r = await post('book:accept', { id: b.id }); if (r.ok) { D = null; shut(); } else { toast(r.err, 'bad'); await refresh(); } }) }, 'Accept');
      return h('div.item', null, h('div.grow', null, h('b', null, b.name), h('p.muted', null, `${KIND[b.kind]}: ${describe(b.kind, b.req)}`)), h('span.num', null, `up to ${money(b.price)}`), go);
    })) : h('div.empty', null, 'No bookings waiting. You will get an alert when someone books.'))];
  },

  work() {
    if (!D.hasOwner) return [head('Work here'), h('div.empty', null, 'The salon has no owner yet, so there is no one to read applications.')];
    if (D.application) {
      const a = D.application;
      return [head('Work here', 'Your application is with the owner.'), h('div.item', null, photo(a), h('div.grow', null, h('b', null, `Asking for ${a.percent}% per client, plus all tips`), a.note && h('p.muted', null, a.note)),
        confirmButton('button.ghost', 'Withdraw', 'Withdraw it', async () => { const { err } = await rpc('staff:withdraw'); if (err) toast(err, 'bad'); await refresh(); }))];
    }
    const S = CFG.staff, share = h('b.num', { style: 'font-size:1.5rem' }, `${apply.percent}%`), left = h('span.num', null, `${apply.note.length}/${S.note}`);
    const send = h('button.primary', { onclick: () => busy(send, async () => {
      const { err } = await rpc('staff:apply', { percent: apply.percent, note: apply.note.trim(), portrait: apply.portrait || undefined });
      if (err) toast(err, 'bad'); else { toast('Application sent.', 'good'); await refresh(); }
    }) }, 'Send application');
    const snap = h('button.ghost', { onclick: () => busy(snap, async () => { const p = await portrait(); if (p.err) toast(p.err, 'bad'); else { apply.portrait = p.img; render(); } }) }, apply.portrait ? 'Retake my photo' : 'Take my photo');
    return [head('Work here', `${D.ownerName} reads every application.`), h('div.scroll', { style: 'max-width:42rem' },
      h('div.group', null, h('h2', null, 'Your share per client', share), h('input', { type: 'range', 'aria-label': 'Your share per client', min: S.min, max: S.max, value: apply.percent, oninput: (e) => { apply.percent = +e.target.value; share.textContent = `${apply.percent}%`; } }), h('p.muted', { style: 'margin-top:.6rem' }, 'Of what the client pays. Tips are always yours in full.')),
      h('div.group', null, h('h2', null, 'Experience', left), h('textarea', { placeholder: 'What you have done and when you can work (optional)', maxLength: S.note, value: apply.note, oninput: (e) => { apply.note = e.target.value; left.textContent = `${apply.note.length}/${S.note}`; } })),
      h('div.group', { style: 'display:flex;gap:1.1rem;align-items:center' }, apply.portrait ? h('img.photo.xl', { src: apply.portrait, alt: 'Your portrait' }) : h('div.photo.xl', null, 'No photo yet'), h('div', null, h('p.muted', { style: 'margin-bottom:.6rem' }, 'A studio portrait of your character, for the owner to see.'), snap)), send)];
  },

  stock() {
    let total = 0, count = 0;
    const all = [...CFG.dyes.map((d) => ({ ...d, pid: `dye_${d.id}`, price: CFG.stock.dyePrice })), ...CFG.polishes.map((d) => ({ ...d, pid: `polish_${d.id}`, price: CFG.stock.polishPrice }))];
    for (const p of all) { const n = cart[p.pid] || 0; total += n * p.price; count += n; }
    const card = (p) => {
      const [uses, present, rack] = D.stock[p.pid] || [0, 0, 0], n = cart[p.pid] || 0;
      const add = (k) => { cart[p.pid] = Math.max(0, n + k); render(); };
      return h(`div.item${!rack && uses < 2 ? '.low' : ''}`, null, swatch(p.rgb), h('div.grow', null, h('b', null, p.name), h('div.ticks', { title: `${uses} of ${CFG.uses} uses left on the shelf` }, Array.from({ length: CFG.uses }, (_, i) => h(`i${present && i < uses ? '.on' : ''}`))), h('span.muted', { style: 'font-size:.76rem' }, `${rack} in stock room`)),
        D.canOrder && h('div.step', null, h('button', { 'aria-label': `One less ${p.name}`, disabled: !n, onclick: () => add(-1) }, '−'), h('b.num', null, n), h('button', { 'aria-label': `One more ${p.name}`, disabled: count >= CFG.stock.maxOrder, onclick: () => add(1) }, '+')));
    };
    const go = h('button.primary', { disabled: !count, onclick: () => busy(go, async () => {
      const { res, err } = await rpc('stock:order', { items: cart });
      if (err) toast(err, 'bad'); else { cart = {}; toast(`Ordered ${res.count} bottles. The truck is on its way.`, 'good'); await refresh(); }
    }) }, 'Order delivery');
    return [head('Inventory', `Each bottle has ${CFG.uses} uses. Marks show what is left on the shelf.`), h('div.scroll', null, h('div.group', null, h('h2', null, 'Hair dye', h('span', null, `${money(CFG.stock.dyePrice)} each`)), h('div.stock', null, all.slice(0, 13).map(card))), h('div.group', null, h('h2', null, 'Nail polish', h('span', null, `${money(CFG.stock.polishPrice)} each`)), h('div.stock', null, all.slice(13).map(card)))),
      D.canOrder ? h('div.bill', null, h('span.muted', null, `${count} of ${CFG.stock.maxOrder} bottles`), h('div', { style: 'display:flex;align-items:center;gap:1.2rem' }, h('b.num', null, money(total)), go)) : h('p.muted.bill', null, 'Only the owner can order stock.')];
  },

  team() {
    const team = [...D.team].sort((a, b) => (b.owner - a.owner) || (b.duty - a.duty));
    return [head('Team'), h('div.scroll', null, team.length ? h('div.list', null, team.map((t) => h('div.item', null, photo(t), h('div.grow', null, h('div', null, h(`span.dot${t.duty ? '.on' : ''}`), h('b', null, t.name), h('span.muted', null, `  ${t.owner ? 'Owner' : t.duty ? 'On shift' : 'Off shift'}${t.percent && !t.owner ? `, ${t.percent}% per client` : ''}, ${t.served} served`)),
      h('div.skills', null, [['cutting', 'Cutting'], ['colouring', 'Colouring'], ['styling', 'Styling'], ['manicure', 'Manicure']].map(([k, n]) => h('div', null, `${n} `, h('b.num', null, t.skills[k]), h('div.meter', null, h('i', { style: `width:${(t.skills[k] / CFG.staff.maxLevel) * 100}%` })))))),
      D.owner && !t.owner && confirmButton('button.ghost.small', 'Let go', 'Let them go?', async () => { const { err } = await rpc('staff:fire', { identifier: t.identifier }); if (err) toast(err, 'bad'); await refresh(); })))) : h('div.empty', null, 'No one works here yet.'))];
  },

  hire() {
    const decide = (a, accept) => async () => { const { err } = await rpc('staff:decide', { identifier: a.identifier, accept }); if (err) toast(err, 'bad'); else toast(accept ? `${a.name} is hired.` : `${a.name} was turned down.`, 'good'); await refresh(); };
    return [head('Hire', 'People keep their share of each client and all of their tips.'), h('div.scroll', null, D.apps.length ? h('div.list', null, D.apps.map((a) => { const yes = h('button.primary', { onclick: () => busy(yes, decide(a, true)) }, 'Accept');
      return h('div.item', null, photo(a), h('div.grow', null, h('b', null, a.name), h('p.num', null, `${a.percent}% per client`), h('p.muted', null, a.note || 'No note')), confirmButton('button.ghost', 'Decline', 'Decline?', decide(a, false)), yes); })) : h('div.empty', null, 'No applications right now. Players apply from the Work here tab.'))];
  },
};

const photo = (p) => (p.portrait ? h('img.photo', { src: p.portrait, alt: '' }) : h('div.photo', null, (p.name || '?').split(' ').map((w) => w[0]).join('').slice(0, 2)));

/** Composes the transparent in-game headshot onto a studio backdrop. */
async function portrait() {
  const r = await post('portrait');
  if (!r.txd) return { err: r.err || 'The photo did not come out. Try again.' };
  try {
    const blob = await (await fetch(r.url || `https://nui-img/${r.txd}/${r.txd}?t=${Date.now()}`)).blob();
    const bmp = await createImageBitmap(blob), c = h('canvas', { width: 256, height: 256 }), g = c.getContext('2d');
    const bg = g.createRadialGradient(128, 100, 20, 128, 128, 190);
    bg.addColorStop(0, '#2f7f7a'); bg.addColorStop(1, '#0f2a2b');
    g.fillStyle = bg; g.fillRect(0, 0, 256, 256); g.drawImage(bmp, 0, 0, 256, 256);
    return { img: c.toDataURL('image/jpeg', 0.86) };
  } catch { return { err: 'The photo did not come out. Try again.' }; }
}

// Step 6 of a manicure -----------------------------------------------------------
on.polishPick = (d) => {
  const close = () => { shut(); post('polish:close'); };
  const err = h('p.err');
  const draw = (stock) => {
    const want = by(CFG.polishes, d.want);
    open(h('div.panel.pol', null, h('div.head', { style: 'margin:0' }, h('div', null, h('h1', null, 'Pick a polish'), h('p.row.muted', { style: 'margin-top:.3rem' }, 'Your client asked for', swatch(want.rgb), want.name)), h('button.ghost.small', { onclick: close }, 'Back')),
      h('div.six', null, CFG.polishes.map((p) => {
        const [uses, present] = stock[`polish_${p.id}`] || [0, 0], has = present && uses > 0;
        const b = h(`button.pick${has ? '' : '.gone'}`, { onclick: () => busy(b, async () => {
          if (has) { const r = await post('polish:take', { id: p.id }); if (r.ok) shut(); else err.textContent = r.err; return; }
          const r = await post('stock:emergency', { product: `polish_${p.id}` });
          if (r.err) err.textContent = r.err; else { toast(`Bought ${p.name} for ${money(r.price)}.`, 'good'); draw(r.stock); }
        }) }, swatch(p.rgb), p.name, has ? h('div.ticks', null, Array.from({ length: CFG.uses }, (_, i) => h(`i${i < uses ? '.on' : ''}`))) : h('div', { style: 'color:var(--warn);font-size:.72rem' }, `Buy ${money(CFG.stock.polishPrice * CFG.stock.emergencyMultiplier)}`));
        return b;
      })), err), close);
  };
  draw(d.stock);
};
