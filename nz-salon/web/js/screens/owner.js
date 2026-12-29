// Owner and staff pages of the desk: people, money, stock.
(() => {
  const SKILLS = [['colouring', 'Colouring'], ['cutting', 'Cutting'], ['styling', 'Styling'], ['manicure', 'Manicure'], ['esthetics', 'Esthetics']];
  const NAMES = { ...KIND, retail: 'Retail', kiosk: 'Nail machine' };
  const face = (p) => (p.portrait ? h('img.mug', { src: p.portrait, alt: '' }) : h('span.mug', null, (p.name || '?').split(' ').map((w) => w[0]).join('').slice(0, 2)));

  Desk.views.team = () => {
    const d = Desk.data, team = [...d.team].sort((a, b) => (b.owner - a.owner) || (b.duty - a.duty));
    const decide = (a, accept) => async () => { const { err } = await Nui.rpc('staff:decide', { identifier: a.identifier, accept }); if (err) toast(err, 'bad'); else toast(accept ? `${a.name} is hired.` : `${a.name} was turned down.`, 'good'); await Desk.refresh(); };
    return [Desk.head(d.owner ? 'Hire and Roster' : 'Roster', `${d.onDuty} on shift`), h('div.scroll', null,
      d.owner ? h('section', null, h('h2', null, 'Applicants', num(d.apps.length)), d.apps.length ? h('div.grid.two.stagger', null, d.apps.map((a) => h('div.card.applicant', { 'data-key': `a${a.identifier}` }, face(a), h('div.grow', null, h('b', null, a.name), h('p', null, a.note || 'No note'), h('div.row', null, num(`${a.percent}%`, '.ask'), h('span', null, 'commission asked'))), h('div.acts', null, twice('button.ghost', 'Decline', 'Decline?', decide(a, false)), h('button.primary', { onclick: press(decide(a, true)) }, 'Approve'))))) : h('p.quiet', null, 'No applications right now. Players apply from the Work Here tab.')) : null,
      h('section', null, h('h2', null, 'Roster', num(team.length)), team.length ? h('div.list.stagger', null, team.map((t) => h('div.item', { 'data-key': `t${t.name}` }, face(t), h('div.who', null, h('b', null, t.name), h(`span.live${t.duty ? '.on' : ''}`, null, h('i'), `${t.owner ? 'Owner, ' : ''}${t.duty ? (t.owner ? 'on' : 'On') : t.owner ? 'off' : 'Off'} shift`), h('span', null, num(t.served), ' served', t.percent && !t.owner ? [', ', num(`${t.percent}%`), ' commission'] : null)),
        h('div.skills', null, SKILLS.map(([k, n]) => h('div', { title: `${n} level ${t.skills[k]}` }, h('span', null, n, num(t.skills[k])), h('i.meter', { vars: { v: t.xp ? t.xp[k] : t.skills[k] / Nui.cfg.staff.maxLevel } })))), d.owner ? h('div.last', null, t.owner ? null : twice('button.ghost.small', 'Let go', 'Sure?', async () => { const { err } = await Nui.rpc('staff:fire', { identifier: t.identifier }); if (err) toast(err, 'bad'); await Desk.refresh(); })) : null))) : empty('team', 'No one works here yet.')))];
  };

  // Analytics ------------------------------------------------------------------------------------
  /** Money by day as a line over a soft area, with a readout that follows the pointer. */
  function chart(days) {
    const W = 760, H = 230, L = 56, B = 28, T = 14, top = Math.max(1, ...days.map((d) => d.taken));
    const unit = [50, 100, 250, 500, 1000, 2500, 5000, 1e4, 2.5e4, 5e4, 1e5, 2.5e5, 1e6].find((u) => top / u <= 4) || top, max = Math.ceil(top / unit) * unit;
    const x = (i) => L + ((W - L - 12) * i) / (days.length - 1), y = (v) => T + (H - T - B) * (1 - v / max), line = days.map((d, i) => `${i ? 'L' : 'M'}${x(i).toFixed(1)},${y(d.taken).toFixed(1)}`).join('');
    const rows = Array.from({ length: Math.round(max / unit) + 1 }, (_, i) => i * unit), ink = s('g', { class: 'cross' }, s('line', { y1: T, y2: H - B }), s('circle', { r: 4.5 }));
    const tip = h('div.tip', null), box = h('div.chart', { 'data-key': 'chart' });
    const show = (i) => { const d = days[i]; ink.firstChild.setAttribute('x1', x(i)); ink.firstChild.setAttribute('x2', x(i)); ink.lastChild.setAttribute('cx', x(i)); ink.lastChild.setAttribute('cy', y(d.taken)); ink.setAttribute('class', 'cross on'); tip.replaceChildren(h('span', null, d.label), num(money(d.taken)), h('span', null, `${d.served} served, ${money(d.owner)} yours`)); tip.className = 'tip on'; tip.style.left = `${clamp((x(i) / W) * 100, 12, 88)}%`; tip.style.top = `${(y(d.taken) / H) * 100}%`; };
    const svg = s('svg', { viewBox: `0 0 ${W} ${H}`, role: 'img', 'aria-label': 'Revenue for the last 14 days' }, s('defs', {}, s('linearGradient', { id: 'area', x2: 0, y2: 1 }, s('stop', { 'stop-color': '#08afa2', 'stop-opacity': 0.32 }), s('stop', { offset: 1, 'stop-color': '#08afa2', 'stop-opacity': 0 }))),
      rows.map((v) => s('g', { class: 'rule' }, s('line', { x1: L, x2: W - 12, y1: y(v), y2: y(v) }), s('text', { x: L - 10, y: y(v) + 4 }, money(v)))), days.map((d, i) => (i % 2 ? s('text', { class: 'day', x: x(i), y: H - 6 }, d.label) : '')),
      s('path', { d: `${line}L${x(days.length - 1)},${y(0)}L${x(0)},${y(0)}Z`, fill: 'url(#area)' }), s('path', { d: line, class: 'line' }), ink);
    box.append(svg, tip);
    box.onpointermove = (e) => { const r = svg.getBoundingClientRect(); show(clamp(Math.round((((e.clientX - r.left) / r.width) * W - L) / ((W - L - 12) / (days.length - 1))), 0, days.length - 1)); };
    box.onpointerleave = () => { ink.setAttribute('class', 'cross'); tip.className = 'tip'; };
    return box;
  }

  Desk.views.analytics = () => {
    const R = Desk.report;
    if (!R) {
      Nui.rpc('owner:report').then(({ res, err }) => { if (!Desk.data) return; Desk.report = res || { days: [], kinds: [], pay: [], log: [] }; if (err) toast(err, 'bad'); if (Desk.tab === 'analytics') Desk.draw(); });
      return [Desk.head('Analytics', 'The last 14 days.'), empty('chart', 'Adding it up.')];
    }
    const end = new Date(`${R.today || new Date().toISOString().slice(0, 10)}T12:00:00Z`);
    const days = Array.from({ length: 14 }, (_, i) => { const t = new Date(end - (13 - i) * 864e5), id = t.toISOString().slice(0, 10), r = R.days.find((q) => q.day === id) || {}; return { label: t.toLocaleDateString('en-GB', { weekday: 'short', day: 'numeric', timeZone: 'UTC' }), taken: +(r.taken || 0), owner: +(r.owner || 0), served: +(r.served || 0) }; });
    const sum = (k) => days.reduce((a, d) => a + d[k], 0), stat = (k, v, note) => h('div', null, h('span', null, k), num(v), note ? h('small', null, note) : null), most = Math.max(1, ...R.kinds.map((k) => +k.taken));
    const table = (cols, rows) => h('table', null, h('tr', null, cols.map((c) => h('th', null, c))), rows.map((r) => h('tr', null, r.map((v) => h('td', { class: typeof v === 'string' && /^[$\d]/.test(v) ? 'num' : '' }, v)))));
    return [Desk.head('Analytics', 'The last 14 days.'), h('div.scroll', null,
      h('div.stats', null, stat('Taken', money(sum('taken'))), stat('Your share', money(sum('owner'))), stat('Clients served', String(sum('served'))), stat('Paid while you were away', money(R.away ? R.away.amount : 0), R.away ? `On ${R.away.at}` : 'Held and paid when you log in')),
      h('div.columns', null, h('section.card', null, h('h2', null, 'Shift revenue'), chart(days)), h('section.card', null, h('h2', null, 'By service'), h('div.bars', null, R.kinds.length ? R.kinds.map((k) => h('div', null, h('span', null, NAMES[k.kind]), h('i.meter', { vars: { v: k.taken / most } }), num(money(k.taken)))) : h('p.quiet', null, 'Nothing yet.')))),
      h('div.columns.even', null, h('section.card', null, h('h2', null, 'Payroll'), table(['Name', 'Clients', 'Grade', 'Commission', 'Tips'], R.pay.map((p) => [p.name, String(p.n), p.score ? `${letterOf(p.score)} ${Math.round(p.score)}` : '-', money(p.cut), money(p.tips)]))), h('section.card', null, h('h2', null, 'Latest entries'), table(['When', 'What', 'By', 'Taken', 'You'], R.log.slice(0, 12).map((l) => [l.at, NAMES[l.kind], l.name || '-', money(+l.gross + +l.tip), money(l.owner_cut)])))))];
  };

  // Inventory ------------------------------------------------------------------------------------
  Desk.views.stock = () => {
    const d = Desk.data, c = Nui.cfg, cart = Desk.cart, max = c.stock.maxOrder;
    const all = [...c.dyes.map((p) => ({ ...p, pid: `dye_${p.id}`, cost: c.stock.dyePrice, kind: 'dye' })), ...c.polishes.map((p) => ({ ...p, pid: `polish_${p.id}`, cost: c.stock.polishPrice, kind: 'polish' })), ...c.retail.map((p, i) => ({ ...p, pid: `retail_${p.id}`, kind: 'retail', i }))];
    const count = all.reduce((a, p) => a + (cart[p.pid] || 0), 0), total = all.reduce((a, p) => a + (cart[p.pid] || 0) * p.cost, 0), set = (p, n) => { cart[p.pid] = n; Desk.draw(); };
    const state = (p) => { const [uses, present, rack] = d.stock[p.pid] || [0, 0, 0], left = present ? uses : 0; return { left, rack, level: !left ? 'empty' : left <= c.stock.lowAt && !rack ? 'low' : 'ok' }; };
    const rescue = (p) => press(async () => { const r = await Nui.post('stock:emergency', { product: p.pid }); if (r.err) toast(r.err, 'bad'); else { d.stock = r.stock; toast(`${p.name} is back on the shelf for ${money(r.price)}.`, 'good'); } Desk.draw(); });
    const card = (p) => {
      const t = state(p);
      return h(`div.ware.${t.level}`, null, p.kind === 'dye' ? h('span.vial', { vars: lacquer(p.rgb) }, h('i.liquid', { vars: { v: t.left / c.uses } })) : p.kind === 'polish' ? pic(Art.chip({ shape: 'round', colour: p.rgb }), '.whole') : productArt(p, p.i),
        h('div', null, h('b', null, p.name), pips(t.left), h('span', null, num(t.rack), ' in stock room')), t.level !== 'ok' ? h('span.badge', null, t.level === 'low' ? 'Low' : 'Empty') : null,
        t.level === 'empty' && p.kind !== 'retail' && d.duty ? h('button.rush', { disabled: !d.serving, title: d.serving ? 'A full bottle straight onto the shelf' : 'Only while someone is with a client', onclick: rescue(p) }, 'Emergency order ', num(money(p.cost * c.stock.emergencyMultiplier))) : d.canOrder ? stepper(cart[p.pid] || 0, p.name, (n) => set(p, n), count >= max) : null);
    };
    const group = (name, kind) => { const list = all.filter((p) => p.kind === kind), low = list.filter((p) => state(p).level !== 'ok').length; return h('section', null, h('h2', null, name, low ? h('span.badge.warn', null, `${low} to restock`) : h('span.badge.ok', null, 'In stock')), h('div.wares', null, list.map(card))); };
    const D = d.deliveries || { road: 0, kerb: 0, boxes: 0 }, lines = all.filter((p) => cart[p.pid]);
    return [Desk.head('Inventory', `25 backbar products, ${c.uses} uses a bottle.`), h('div.work', null, h('div.scroll', null, group('Hair dye', 'dye'), group('Nail polish', 'polish'), group('Retail', 'retail')),
      h('aside.pane.drawer', null, h('h2', null, 'Restock delivery'),
        h('div.live', null, h(`div${D.road ? '.on' : ''}`, null, ico('truck'), h('div', null, h('span', null, 'On the road'), num(D.road))), h(`div${D.boxes ? '.on' : ''}`, null, ico('box'), h('div', null, h('span', null, D.boxes === 1 ? '1 box outside' : `${D.boxes} boxes outside`), num(D.kerb)))),
        d.canOrder ? [h('div.box', null, h('div', null, h('span', null, 'This box'), num(`${count}/${max}`)), h('i.meter', { vars: { v: count / max } })), h('div.bill.scroll', null, lines.length ? lines.map((p) => h('div', null, h('span', null, `${p.name} x${cart[p.pid]}`), num(money(p.cost * cart[p.pid])))) : h('p.quiet', null, 'Use + on a product to add it.')),
          h('button.ghost.wide', { onclick: () => { let n = count; for (const p of all) if (n < max && state(p).level !== 'ok' && !cart[p.pid]) { cart[p.pid] = 1; n += 1; } Desk.draw(); } }, 'Add everything low'), h('div.sum', null, h('span', null, 'Total'), num(money(total))),
          h('button.primary.wide', { disabled: !count, onclick: press(async () => { const { res, err } = await Nui.rpc('stock:order', { items: Object.fromEntries(Object.entries(cart).filter(([, n]) => n)) }); if (err) toast(err, 'bad'); else { Desk.cart = {}; toast(`${res.count} products ordered. The truck is on its way.`, 'good'); } await Desk.refresh(); }) }, 'Order delivery')] : h('p.quiet', null, 'Only the owner can order stock.')))];
  };
})();
