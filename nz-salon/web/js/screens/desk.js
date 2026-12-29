// Reception hub: rail on the left, workspace in the middle, live preview on the right.
const Desk = {
  data: null, tab: null, views: {},
  /** What the customer is putting together: one main service per page, others added on. */
  visit: { size: 'all', extra: new Set(), reqs: null },
  cart: {}, apply: { percent: 40, note: '', portrait: null }, gallery: { page: 0, data: null }, report: null,

  open(d) {
    const c = Nui.cfg;
    this.data = d; this.cart = {}; this.gallery = { page: 0, data: null }; this.report = null; this.apply.portrait = null; this.visit.extra = new Set();
    this.visit.reqs ||= { cut: { cut: c.cuts[0].id, addons: [] }, dye: { shade: 'copper', addons: [] }, nails: { shape: 'round', polish: 'classic_red', length: 16, addons: [] }, lash: { brow: c.brows[0].id, addons: [] }, facial: { facial: c.facials[0].id, addons: [] } };
    this.tab = d.duty ? 'queue' : 'cut';
    this.draw();
  },
  close() { Desk.data = null; Panel.close(); Nui.post('desk:close'); },
  async refresh() {
    const d = await Nui.post('desk:refresh');
    if (!this.data) return;
    if (d.err) toast(d.err, 'bad'); else { this.data = d; this.draw(); }
  },
  /** A button handler that calls the server, reports back and refreshes. */
  act: (name, data, ok) => press(async () => {
    const { res, err } = await Nui.rpc(name, data);
    if (err) toast(err, 'bad'); else if (ok) toast(typeof ok === 'function' ? ok(res) : ok, 'good');
    await Desk.refresh();
  }),
  go(tab) { this.tab = tab; this.draw(); },

  rail() {
    const d = this.data, out = [];
    if (d.duty) out.push(['Today', [['queue', 'Queue', 'queue', d.queue.length + d.bookings.length]]]);
    out.push(['Services', [['cut', 'Look Book', 'cut'], ['dye', 'Colour Studio', 'dye'], ['nails', 'Nail Studio', 'nails'], ['beauty', 'Lash and Facial', 'lash'], ['gallery', 'Gallery', 'gallery'], ['shop', 'Retail Shelf', 'retail']]]);
    const manage = [];
    if (d.owner) manage.push(['team', 'Hire and Roster', 'team', d.apps.length], ['analytics', 'Analytics', 'chart']); else if (d.staff) manage.push(['team', 'Roster', 'team']); else manage.push(['work', 'Work Here', 'work']);
    if (d.staff) manage.push(['stock', 'Inventory', 'stock']);
    out.push([d.staff ? 'Manage' : 'Careers', manage]);
    return out;
  },
  draw() {
    const groups = this.rail(), d = this.data;
    if (!groups.some(([, l]) => l.some((x) => x[0] === this.tab))) this.tab = 'cut';
    Panel.open(h('div.panel.desk', { 'data-panel': 'desk' },
      h('nav', null, h('i.glide'), groups.map(([name, list]) => [h('span.group', null, name), list.map(([id, label, icon, n]) => h(`button${id === this.tab ? '.on' : ''}`, { onclick: () => this.go(id) }, ico(icon), h('span', null, label), n ? h('em.num', null, n) : null))]),
        h('div.foot', null, h(`span.state${d.open ? '.open' : ''}`, null, h('i'), d.open ? `Open, ${d.onDuty} on shift` : 'Closed'), d.staff ? h(`button.${d.duty ? 'ghost' : 'primary'}`, { onclick: this.act('staff:clock', {}, (r) => (r.duty ? 'You are on shift. Flip the door sign to open.' : 'You are off shift.')) }, d.duty ? 'Clock out' : 'Clock in') : null)),
      h('main', { 'data-key': this.tab }, this.views[this.tab]())), Desk.close);
  },
};
Nui.on('desk', (d) => Desk.open(d));
Nui.on('stock', (v) => { if (Desk.data) { Desk.data.stock = v; if (Desk.tab === 'stock' || Desk.tab === 'shop') Desk.draw(); } });

(() => {
  const V = Desk.visit, page = () => Desk.data;
  const redraw = () => Desk.draw();
  const head = (title, sub, ...right) => h('header.head', null, h('div', null, h('h1', null, title), sub ? h('p', null, sub) : null), h('div.row', null, right, closeButton(Desk.close)));
  Object.assign(Desk, { head });
  const pick = (sel, on, set, ...kids) => h(`button.${sel}${on ? '.on' : ''}`, { 'aria-pressed': String(!!on), onclick: () => { set(); redraw(); } }, kids, h('i.tick', null, ico('check')));

  // Prices, worked out the way the server does -----------------------------------------------
  const ORDER = ['cut', 'dye', 'nails', 'lash', 'facial'];
  const base = (k, q) => (k === 'cut' ? cutOf(q.cut) : k === 'dye' ? shadeOf(q.shade) : k === 'nails' ? shapeOf(q.shape) : k === 'lash' ? by(Nui.cfg.brows, q.brow) : by(Nui.cfg.facials, q.facial)).price;
  const priceOf = (k) => base(k, V.reqs[k]) + V.reqs[k].addons.reduce((a, id) => a + by(Nui.cfg.addons, id).price, 0);
  function quote(main) {
    const kinds = ORDER.filter((k) => k === main || V.extra.has(k)), d = page();
    const deal = kinds.length > 1 ? Nui.cfg.bundles.find((b) => b.kinds.length === kinds.length && b.kinds.every((k) => kinds.includes(k))) || Nui.cfg.ownVisit : null;
    const loyal = (d.visits + 1) % d.every === 0;
    const lines = kinds.map((k) => { let p = Math.round(priceOf(k) * (1 - (deal ? deal.off : 0))); if (loyal) p = Math.round(p * (1 - d.loyaltyOff)); return [k, p]; });
    return { kinds, deal, loyal, lines, total: lines.reduce((a, l) => a + l[1], 0) };
  }
  const flip = (k) => { if (V.extra.has(k)) V.extra.delete(k); else V.extra.add(k); redraw(); };
  const toggle = (on, label, price, fn) => h(`button.toggle${on ? '.on' : ''}`, { role: 'switch', 'aria-checked': String(on), onclick: fn }, h('i'), h('span', null, label), num(price));

  /** Right-hand pane: big preview, add-ons, what else is in the visit, and the price. */
  function pane(kind, art, label) {
    const d = page(), q = V.reqs[kind], t = quote(kind), adds = Nui.cfg.addons.filter((a) => a.kind === kind);
    const shut = !d.open || d.onDuty - (d.duty ? 1 : 0) < 1;
    if (d.booking) return booked(d.booking);
    return h('aside.pane', null, h('div.hero', { 'data-key': kind }, art, h('span.badge', null, 'Your selection')),
      h('div.name', null, h('h2', null, label || describe(kind, q)), num(money(base(kind, q)))),
      adds.map((a) => { const on = q.addons.includes(a.id); return toggle(on, a.name, `+${money(a.price)}`, () => { q.addons = on ? q.addons.filter((x) => x !== a.id) : [...q.addons, a.id]; redraw(); }); }),
      h('div.also', null, h('span.tag', null, 'Same visit'), h('div', null, ORDER.filter((k) => k !== kind).map((k) => h(`button${V.extra.has(k) ? '.on' : ''}`, { title: `${KIND[k]}: ${describe(k, V.reqs[k])}, ${money(priceOf(k))}`, 'aria-label': `Add ${KIND[k]}`, 'aria-pressed': String(V.extra.has(k)), onclick: () => flip(k) }, ico(k))))),
      h('div.bill', null, t.lines.length > 1 ? t.lines.map(([k, p]) => h('div', null, h('span', null, describe(k, V.reqs[k])), num(money(p)))) : null,
        t.deal ? h('div.off', null, h('span', null, t.deal.name), num(`-${Math.round(t.deal.off * 100)}%`)) : null, t.loyal ? h('div.off', null, h('span', null, 'Loyalty reward'), num(`-${Math.round(d.loyaltyOff * 100)}%`)) : null, h('div.loyalty', null, h('span', null, 'Loyalty'), stamps(d.visits % d.every ? d.visits % d.every : 0, d.every))),
      h('p.fine', null, shut ? (d.open ? 'No one is on shift to take you right now.' : 'The salon is closed. Come back when the sign says open.') : `Held now. Up to ${money(t.total - Math.round(t.total * Nui.cfg.minShare))} comes back if the grade falls short.`),
      h('button.primary.wide', { disabled: shut, onclick: press(async () => {
        const body = t.kinds.length > 1 ? { items: Object.fromEntries(t.kinds.map((k) => [k, V.reqs[k]])) } : { kind, req: q };
        const { err } = await Nui.post('book:create', body);
        if (err) return toast(err, 'bad');
        toast('Booked. A stylist will call you over.', 'good');
        await Desk.refresh();
      }) }, 'Book for up to ', h('span.num', null, money(t.total))));
  }
  function booked(b) {
    return h('aside.pane', null, h('div.hero', { 'data-key': 'booked' }, portraitOf(b.items[0].kind, b.items[0].req), h('span.badge', null, 'Your booking')), h('div.name', null, h('h2', null, b.bundle || KIND[b.items[0].kind]), num(money(b.price))),
      h('div.bill', null, b.items.map((i) => h('div', null, h('span', null, describe(i.kind, i.req)), num(money(i.price))))), h('p.fine', null, b.status === 'waiting' ? 'Waiting for a stylist to take you. Stay in the salon.' : 'Your stylist has started.'),
      twice('button.ghost.wide', 'Cancel booking', 'Cancel and refund', async () => { const { err } = await Nui.rpc('book:cancel'); if (err) toast(err, 'bad'); await Desk.refresh(); }));
  }
  const work = (kind, art, label, ...body) => h('div.work', null, h('div.scroll', null, body), pane(kind, art, label));

  Object.assign(Desk.views, {
    queue() {
      const d = page(), rows = [...d.bookings.map((b) => ({ ...b, real: true })), ...[...d.queue].sort((a, b) => a.patience - b.patience)];
      return [head('Queue', 'Bookings first, then whoever has the least patience left.'), h('div.scroll', null, rows.length ? h('div.list.stagger', null, rows.map((r) => {
        const mood = r.real ? null : moodOf(r.patience), first = r.items[0];
        return h('div.item', { 'data-key': `${r.real ? 'b' : 'w'}${r.id}` }, h('div.thumb', null, portraitOf(first.kind, first.req)), h('div.grow', null, h('b', null, r.name), h('p', null, r.items.map((i) => `${KIND[i.kind]}: ${describe(i.kind, i.req)}`).join(', then ')), h('div.tags', null, r.real ? h('span', null, r.bundle || 'Booking') : null, r.items.flatMap((i) => addonNames(i.req)).map((x) => h('span', null, x)))),
          mood ? h(`div.mood.${mood}`, null, ico(mood), h('div', null, h('span', null, mood), h('i.meter', { vars: { v: r.patience / 100 } }))) : null, num(money(r.price)),
          h('button.primary', { onclick: press(async () => { const x = await Nui.post(r.real ? 'book:accept' : 'queue:accept', { id: r.id }); if (x.ok) { Desk.data = null; Panel.close(); } else { toast(x.err, 'bad'); await Desk.refresh(); } }) }, 'Accept'));
      })) : empty('queue', d.open ? 'No one is waiting right now.' : 'Flip the door sign to open, and clients will start coming in.'))];
    },

    cut() {
      const q = V.reqs.cut, list = Nui.cfg.cuts.filter((x) => V.size === 'all' || x.size === V.size);
      return [head('Look Book', 'Seven cuts, each graded on three sections.', chips([['all', 'All'], ['short', 'Short'], ['medium', 'Medium'], ['long', 'Long']], V.size, (x) => { V.size = x; redraw(); })),
        work('cut', cutPhoto(cutOf(q.cut)), null, h('div.grid.four.stagger', { 'data-key': V.size }, list.map((x) => pick('card.photo', x.id === q.cut, () => { q.cut = x.id; }, cutPhoto(x), h('div', null, h('b', null, x.name), h('span', null, `${cap(x.size)} hair`), num(money(x.price)))))))];
    },
    dye() {
      const q = V.reqs.dye, c = shadeOf(q.shade);
      return [head('Colour Studio', 'Mixed by hand from thirteen pigments.'), work('dye', h('div.sheen', null, pic(Art.lock(c.rgb))), null,
        h('div.grid.three.stagger', null, Nui.cfg.shades.map((x) => pick('card.shade', x.id === q.shade, () => { q.shade = x.id; }, pic(Art.lock(x.rgb)), h('div', null, h('b', null, x.name), num(money(x.price)))))))];
    },
    nails() {
      const q = V.reqs.nails, p = polishOf(q.polish), cut = V.reqs.cut;
      const heat = V.extra.has('cut') && cut.addons.includes('finish');
      const extra = (on, icon, name, note, price, fn) => h(`button.card.extra${on ? '.on' : ''}`, { 'aria-pressed': String(on), onclick: fn }, ico(icon), h('div', null, h('b', null, name), h('span', null, note)), num(`+${money(price)}`), h('i.tick', null, ico('check')));
      return [head('Nail Studio', 'Five shapes, twelve polishes, any length from 10 to 26 mm.'.replace('10', Nui.cfg.nailRange[0]).replace('26', Nui.cfg.nailRange[1])), work('nails', pic(Art.hand({ shape: q.shape, colour: p.rgb, len: q.length }), '.whole'), `${shapeOf(q.shape).name} nails`,
        h('div.showcase', null, pic(Art.fingers({ shape: q.shape, colour: p.rgb, len: q.length })), h('div.over', null, h('div', null, drop(p.rgb), h('b', null, p.name)), h('div', null, num(`${q.length}`, '.len'), ' mm'))),
        h('div.polishes', null, Nui.cfg.polishes.map((x) => h(`button.dot${x.id === q.polish ? '.on' : ''}`, { 'aria-label': x.name, title: x.name, vars: lacquer(x.rgb), onclick: () => { q.polish = x.id; redraw(); } }))),
        h('div.grid.five', null, Nui.cfg.shapes.map((x) => pick('card.shape', x.id === q.shape, () => { q.shape = x.id; }, pic(Art.chip({ shape: x.id, colour: p.rgb }), '.whole'), h('b', null, x.name)))),
        h('label.range', null, h('span', null, 'Length'), h('input', { type: 'range', 'aria-label': 'Nail length', min: Nui.cfg.nailRange[0], max: Nui.cfg.nailRange[1], value: q.length, oninput: (e) => { q.length = +e.target.value; document.querySelector('.showcase .len').textContent = q.length; }, onchange: redraw })),
        h('div.grid.three', null, extra(V.extra.has('lash'), 'lash', 'Lash and brow lift', by(Nui.cfg.brows, V.reqs.lash.brow).name, priceOf('lash'), () => flip('lash')), extra(V.extra.has('facial'), 'facial', 'Express facial', by(Nui.cfg.facials, V.reqs.facial.facial).name, priceOf('facial'), () => flip('facial')),
          extra(heat, 'silk', 'Cut and heat styling', cutOf(cut.cut).name, base('cut', cut) + by(Nui.cfg.addons, 'finish').price, () => { if (heat) V.extra.delete('cut'); else { V.extra.add('cut'); if (!cut.addons.includes('finish')) cut.addons = [...cut.addons, 'finish']; } redraw(); })))];
    },
    beauty() {
      const on = V.beauty || 'lash', L = V.reqs.lash, F = V.reqs.facial;
      return [head('Lash and Facial', `A facial also speeds up your stamina for ${Nui.cfg.boost} minutes.`, chips([['lash', 'Lash and brow'], ['facial', 'Express facial']], on, (x) => { V.beauty = x; V.extra.delete(x); redraw(); })),
        on === 'lash' ? work('lash', portraitOf('lash', L), null, h('div.grid.three.stagger', { 'data-key': 'l' }, Nui.cfg.brows.map((x) => pick('card.photo.face', x.id === L.brow, () => { L.brow = x.id; }, pic(Art.face({ brow: x.points })), h('div', null, h('b', null, x.name), h('span', null, 'Shape, lift and tint'), num(money(x.price)))))))
          : work('facial', portraitOf('facial', F), null, h('div.grid.three.stagger', { 'data-key': 'f' }, Nui.cfg.facials.map((x, i) => pick('card.photo.face', x.id === F.facial, () => { F.facial = x.id; }, pic(Art.face({ mask: true, skin: [[226, 176, 146], [206, 150, 118], [236, 190, 164]][i] })), h('div', null, h('b', null, x.name), h('span', null, `${Nui.cfg.facialSteps.length} steps`), num(money(x.price)))))))];
    },

    gallery() {
      const G = Desk.gallery;
      if (!G.data) {
        Nui.rpc('gallery:list', { page: G.page }).then(({ res, err }) => { if (!Desk.data) return; G.data = res || { cards: [] }; if (err) toast(err, 'bad'); if (Desk.tab === 'gallery') redraw(); });
        return [head('Gallery', 'Before and after, shared by the people wearing them.'), h('div.grid.three', null, Array.from({ length: 6 }, () => h('div.card.shot.wait')))];
      }
      const go = (n) => { Desk.gallery = { page: n, data: null }; redraw(); };
      return [head('Gallery', 'Before and after, shared by the people wearing them.', G.data.cards.length ? [h('button.ghost.small', { disabled: !G.page, onclick: () => go(G.page - 1) }, 'Newer'), h('button.ghost.small', { disabled: !G.data.more, onclick: () => go(G.page + 1) }, 'Older')] : null),
        h('div.scroll', null, G.data.cards.length ? h('div.grid.three.stagger', null, G.data.cards.map((c) => h('div.card.shot', { 'data-key': `g${c.id}` },
          h('div.duo', null, h('figure', null, c.before ? h('img', { src: c.before, alt: 'Before' }) : portraitOf(c.kind, c.req), h('figcaption', null, c.before ? 'Before' : 'The look')), h('figure', null, h('img', { src: c.after, alt: 'After' }), h('figcaption', null, 'After')), h(`b.letter.${c.letter}`, null, c.letter)),
          h('footer', null, h('div', null, h('b', null, describe(c.kind, c.req)), h('span', null, `${c.customer}, by ${c.stylist}`)), c.mine ? twice('button.ghost.small', 'Remove', 'Remove it?', async () => { const { err } = await Nui.rpc('gallery:remove', { id: c.id }); if (err) toast(err, 'bad'); go(G.page); }) : null,
            h('button.primary.small', { onclick: () => { V.extra.clear(); V.reqs[c.kind] = { ...c.req, addons: [...(c.req.addons || [])] }; if (c.kind === 'lash' || c.kind === 'facial') V.beauty = c.kind; Desk.go(c.kind === 'lash' || c.kind === 'facial' ? 'beauty' : c.kind); } }, 'Book this look')))))
          : empty('camera', 'No photos yet. After an appointment, step into the reveal booth to add the first one.'))];
    },

    shop: () => [head('Retail Shelf', 'Paid from your bank, straight into your inventory.'), Shop.view(page().stock, redraw)],

    work() {
      const d = page(), A = Desk.apply, S = Nui.cfg.staff;
      if (!d.hasOwner) return [head('Work Here'), empty('work', 'The salon has no owner yet, so there is no one to read applications.')];
      if (d.application) {
        const a = d.application;
        return [head('Work Here', 'Your application is with the owner.'), h('div.item', null, a.portrait ? h('img.mug', { src: a.portrait, alt: '' }) : h('span.mug', null, ico('team')), h('div.grow', null, h('b', null, 'Asking for ', num(`${a.percent}%`), ' per client'), h('p', null, a.note || 'No note')), twice('button.ghost', 'Withdraw', 'Withdraw it', async () => { const { err } = await Nui.rpc('staff:withdraw'); if (err) toast(err, 'bad'); await Desk.refresh(); }))];
      }
      return [head('Work Here', `${d.ownerName} reads every application.`), h('div.form', null,
        h('div.card.split', null, h('div', null, h('h2', null, 'Your commission'), h('p', null, 'Your share of what each client pays.')), h('div', null, num(`${A.percent}%`, '.share'), h('span.badge.ok', null, 'Tips 100% yours')), h('input', { type: 'range', 'aria-label': 'Your commission', min: S.min, max: S.max, value: A.percent, oninput: (e) => { A.percent = +e.target.value; document.querySelector('.share').textContent = `${A.percent}%`; } })),
        h('div.card.note', null, h('header', null, h('h2', null, 'Experience'), h('span.num', { id: 'left' }, `${A.note.length}/${S.note}`)), h('textarea', { placeholder: 'What you have done, and when you can work', maxLength: S.note, value: A.note, oninput: (e) => { A.note = e.target.value; $('left').textContent = `${A.note.length}/${S.note}`; } })),
        h('div.card.frame', null, A.portrait ? h('img', { src: A.portrait, alt: 'Your portrait' }) : h('div', null, ico('camera')), h('div', null, h('h2', null, 'Studio portrait'), h('p', null, 'Taken of your character as they look now. The owner sees it with your application.'), h('button.ghost', { onclick: press(async () => { const r = await Nui.post('portrait'); try { if (r.err) throw r.err; A.portrait = await studio(r); redraw(); } catch { toast(r.err || 'The photo did not come out. Try again.', 'bad'); } }) }, A.portrait ? 'Retake photo' : 'Take photo'))),
        h('button.primary.wide', { onclick: press(async () => { const { err } = await Nui.rpc('staff:apply', { percent: A.percent, note: A.note.trim(), portrait: A.portrait || undefined }); if (err) toast(err, 'bad'); else toast('Application sent.', 'good'); await Desk.refresh(); }) }, 'Submit application'))];
    },
  });
})();

// Take-home products, at the desk and at the shelf itself -----------------------------------------
const Shop = {
  bag: {},
  view(stock, redraw) {
    const bag = this.bag, list = Nui.cfg.retail, left = (p) => { const [uses, present] = stock[`retail_${p.id}`] || [0, 0]; return present ? uses : 0; };
    for (const p of list) if (bag[p.id] > left(p)) bag[p.id] = left(p);
    const lines = list.filter((p) => bag[p.id]), total = lines.reduce((a, p) => a + p.price * bag[p.id], 0);
    /** One request per item. Stops at the first refusal and keeps the rest in the bag. */
    const buy = press(async () => {
      let got = 0, last = stock;
      for (const p of lines) {
        while (bag[p.id] > 0) {
          const r = await Nui.post('retail:buy', { product: `retail_${p.id}` });
          if (r.stock) last = r.stock;
          if (r.err) { toast(r.err, 'bad'); return redraw(last); }
          bag[p.id] -= 1; got += 1;
        }
      }
      toast(`${got} ${got === 1 ? 'item is' : 'items are'} in your inventory.`, 'good');
      redraw(last);
    });
    return h('div.work', null, h('div.scroll', null, h('div.grid.three.stagger', null, list.map((p, i) => { const n = left(p); return h(`div.card.product${n ? '' : '.gone'}`, null, productArt(p, i), h('b', null, p.name), h('span', null, n ? `${n} on the shelf` : 'Sold out'), h('footer', null, num(money(p.price)), stepper(bag[p.id] || 0, p.name, (x) => { bag[p.id] = x; redraw(); }, (bag[p.id] || 0) >= n))); }))),
      h('aside.pane.bag', null, h('h2', null, 'Your bag'), lines.length ? h('div.bill', null, lines.map((p) => h('div', null, h('span', null, `${p.name}${bag[p.id] > 1 ? ` x${bag[p.id]}` : ''}`), num(money(p.price * bag[p.id]))))) : empty('retail', 'Add something to take home.'),
        h('div.sum', null, h('span', null, 'Total'), num(money(total))), h('button.primary.wide', { disabled: !lines.length, onclick: buy }, 'Pay from bank'), lines.length ? h('button.ghost.wide', { onclick: () => { Shop.bag = {}; redraw(); } }, 'Empty the bag') : null));
  },
};
