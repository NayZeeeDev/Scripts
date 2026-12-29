/* Facility pages: laptop, read-only ledger, door, washer, storage, packing table, registry.
   One state object, one render function. A push from the server redraws in place, fields keep their focus. */
'use strict';

let CAT = { items: {}, order: [], categories: [], effects: {}, tierNames: [], supplies: {}, supplyOrder: [], methods: {}, methodOrder: [], skills: [], perms: [], roles: {}, roleOrder: [], rules: {} };
ON.init = ((base) => (m) => { base(m); if (m.catalog) CAT = m.catalog; })(ON.init);

let S = null; // { kind, v: data of the server, page, f: fields, cart, modal, busy }
const PAGES = {
  registry: ['Registry', 'table-list'], create: ['Create facility', 'plus'],
};

/* ── small pieces ── */
const chip = (text, tone = '', icon) => `<span class="chip ${tone}">${icon ? ic(icon) : ''}${text}</span>`;
const bar = (v, tone = '') => `<div class="bar ${tone}"><i style="width:${clamp(v, 0, 1) * 100}%"></i></div>`;
const tile = (label, value, sub = '', meterV, tone = '') => `<div class="t-tile ${tone}"><span>${label}</span><b>${value}</b>${sub ? `<small>${sub}</small>` : ''}${meterV != null ? bar(meterV, tone) : ''}</div>`;
const btn = (label, act, o = {}) => `<button class="btn ${o.cls || ''}" data-do="${act}"${o.x != null ? ` data-x="${esc(o.x)}"` : ''}${o.y != null ? ` data-y="${esc(o.y)}"` : ''}${o.off || (S && S.busy) ? ' disabled' : ''}>${o.icon ? ic(o.icon) : ''}${S && S.busy === act + (o.x ?? '') && o.wait ? o.wait : label}</button>`;
const kv = (a, b) => `<div class="kv"><span>${a}</span><b>${b}</b></div>`;
const none = (icon, text) => `<div class="none">${ic(icon)}<p>${text}</p></div>`;
const box = (title, body, right = '', cls = '') => `<section class="box ${cls}"><header><h3>${title}</h3>${right}</header>${body}</section>`;
const field = (key, label, o = {}) => `<label class="fld${o.pre ? ' pre' : ''}"><span>${label}${o.note ? `<em>${o.note}</em>` : ''}</span><div>${o.pre ? `<i>${o.pre}</i>` : ''}<input id="f-${key}" data-f="${key}" type="text" inputmode="${o.text ? 'text' : 'numeric'}" maxlength="${o.max || 12}" value="${esc(S.f[key] ?? '')}" placeholder="${esc(o.hint || '')}" autocomplete="off" spellcheck="false"${o.off ? ' disabled' : ''}></div></label>`;
const select = (key, label, list) => `<label class="fld"><span>${label}</span><div><select id="f-${key}" data-f="${key}">${list.map((o) => `<option value="${esc(o[0])}"${String(S.f[key] ?? '') === String(o[0]) ? ' selected' : ''}>${esc(o[1])}</option>`).join('')}</select></div></label>`;
const quick = (key, list) => `<div class="quick">${list.map((q) => `<button class="btn sm" data-do="fill" data-x="${key}" data-y="${q[1]}">${q[0]}</button>`).join('')}</div>`;
const amount = (key) => Math.floor(Number(String(S.f[key] ?? '').replace(/[^\d]/g, '')) || 0);
const art = (key, cls = '') => `<div class="art ${cls}"><img src="img/${key}.png" alt="" onerror="this.parentNode.classList.add('noimg')">${ic(({ washer: 'soap', generator: 'bolt', cooling: 'snowflake', storage: 'vault', packing: 'box-open', maintenance: 'wrench' })[(CAT.items[key] || {}).cat] || 'box')}</div>`;
const can = (p) => !S.v.readOnly && S.v.me.perms[p];
const tempTone = (t) => (t >= 55 ? 'warn' : '');
const plural = (n, one, many) => `${n} ${n === 1 ? one : many}`;
const state = (w) => w.service ? ['In repair', 'warn'] : w.broken ? ['Fault', 'warn'] : w.batch && w.batch.done ? ['Output ready', 'good'] : w.batch && w.batch.left != null ? ['On hold', 'warn'] : w.batch ? ['Washing', ''] : !w.on ? ['Off', 'off'] : w.cond < 20 ? ['Needs service', 'warn'] : ['Idle', 'off'];
const remaining = (b) => b.done ? 'Done' : b.left != null ? fmtT(b.left) : `<span data-until="${b.endsAt}">${fmtT(b.endsAt - nowS())}</span>`;
const cycleBar = (b) => b.done ? bar(1, 'good') : b.left != null ? bar(1 - b.left / Math.max(1, b.endsAt - b.start), 'warn') : `<div class="bar"><i data-start="${b.start}" data-end="${b.endsAt}" style="width:${clamp((nowS() - b.start) / (b.endsAt - b.start), 0, 1) * 100}%"></i></div>`;

/* ═══ pages ═══ */
const P = {};

P.home = () => {
  const v = S.v, r = v.ready;
  const need = [['laptop', 'Management laptop', 'Runs the facility'], ['power', 'Power system', 'Generator'], ['washer', 'Processing machine', 'Washer'], ['storage', 'Shared storage', 'Rack, cage or safe'], ['packing', 'Packaging station', 'Packing table']];
  if (need.some((n) => !r[n[0]])) {
    const next = need.find((n) => !r[n[0]]);
    const cat = { power: 'generator', washer: 'washer', storage: 'storage', packing: 'packing' }[next[0]];
    return `<div class="split wide-l">
      ${box('Finish the setup', `<div class="list">${need.map((n) => `<div class="li"><span class="ico ${r[n[0]] ? 'good' : 'warn'}">${ic(r[n[0]] ? 'check' : 'exclamation')}</span><div class="grow"><b>${n[1]}</b><small>${n[2]}</small></div>${r[n[0]] ? chip('Installed', 'good') : chip('Missing', 'warn')}</div>`).join('')}</div>`, chip(`${need.filter((n) => r[n[0]]).length}/5 systems`))}
      ${box('Buy what is missing', `<div class="pad"><p class="lead">Order the equipment, collect it at the dock, then use each crate inside this facility.</p>${v.orders.length ? kv('Open shipments', v.orders.length) : ''}${kv('Wallet', money(v.wallet))}${btn('Open Supply', 'go', { cls: 'pri wide', x: 'supply', y: cat, icon: 'cart-shopping' })}</div>`)}</div>`;
  }
  const run = v.washers.filter((w) => w.batch && !w.batch.done).length, used = v.dirtyTotal + v.clean;
  return `<div class="tiles five">
      ${tile('Washers running', `${run} / ${v.washers.length}`, v.trayTotal ? `${money(v.trayTotal)} to count` : 'Nothing to count')}
      ${tile('Money in facility', money(used + v.inWash + v.trayTotal), `${money(v.dirtyTotal + v.inWash)} dirty · ${money(v.clean + v.trayTotal)} clean`)}
      ${tile('Power', `${v.power.draw} <u>/ ${v.power.supply} PU</u>`, v.power.ok ? `${Math.max(0, v.power.supply - v.power.draw)} PU headroom` : 'Tripped', v.power.supply ? v.power.draw / v.power.supply : 0, v.power.ok ? '' : 'warn')}
      ${tile('Storage used', pct(v.room ? used / v.room : 0), `${money(used)} of ${money(v.room)}`, v.room ? used / v.room : 0, v.room && used / v.room > 0.95 ? 'warn' : '')}
      ${tile('Room noise', `${v.noise.toFixed(0)} <u>dB</u>`, v.noise > CAT.rules.quiet ? 'Can be heard outside' : 'Quiet outside', v.noise / 90, v.noise > CAT.rules.quiet ? 'warn' : '')}
    </div>
    ${tempBox()}
    ${box('Washers', washerTable(), `<button class="link" data-do="go" data-x="production">View all ${ic('arrow-right')}</button>`, 'fill')}`;
};

function tempBox() {
  const v = S.v, lo = 22, hi = 82, k = (v.temp - lo) / (hi - lo), net = v.climate.gain - v.climate.cool;
  return `<section class="box temp"><div class="t-now"><span>Facility temperature</span><b class="${tempTone(v.temp)}">${v.temp.toFixed(1)}<u>°C</u></b></div>
    <div class="t-bar"><div class="bar ${tempTone(v.temp)}"><i style="width:${Math.max(1.5, clamp(k, 0, 1) * 100)}%"></i><s style="left:${((55 - lo) / (hi - lo)) * 100}%"></s></div><div class="t-ends"><span>22°C</span><span style="left:${((55 - lo) / (hi - lo)) * 100}%">Hot 55°C</span><span>82°C</span></div></div>
    <div class="t-side">${kv('Cooling units on', `${v.climate.on} / ${v.climate.total}`)}${kv('Change', `${net >= 0 ? '+' : ''}${net.toFixed(1)} °C/min`)}</div></section>`;
}
function washerTable() {
  const v = S.v;
  if (!v.washers.length) return none('soap', 'No washers installed yet');
  return `<div class="scroll"><table><thead><tr><th>Washer</th><th>Status</th><th>Loaded</th><th>Expected</th><th>Condition</th><th>Remaining</th></tr></thead><tbody>${v.washers.map((w) => { const s = state(w); return `<tr><td><b>${esc(w.name)}</b></td><td>${chip(s[0], s[1])}</td><td>${w.batch ? money(w.batch.amount) : '-'}</td><td>${w.batch ? money(w.batch.expect) : '-'}</td><td><div class="inl">${w.cond}%${bar(w.cond / 100, w.cond < 20 ? 'warn' : '')}</div></td><td>${w.batch ? remaining(w.batch) : '-'}</td></tr>`; }).join('')}</tbody></table></div>`;
}

P.production = () => {
  const v = S.v, ready = v.washers.filter((w) => w.batch && w.batch.done).length;
  const rows = v.washers.map((w) => {
    const s = state(w), b = w.batch, q = w.queue || [];
    return `<div class="w-row">${art(w.item)}<div class="grow"><b>${esc(w.name)}</b><small>${w.cond}% condition · ${w.power} PU${b ? ` · +${b.heat} °C` : ''}</small><small>${w.drum ? `${ic('droplet')} ${esc(CAT.supplies[w.drum.kind].label)} · ${w.drum.left} left` : 'No detergent connected'}</small></div>
      <div class="col"><small>Loaded</small><b>${b ? money(b.amount) : '-'}</b><small>${b ? `${money(b.expect)} expected` : ''}</small></div>
      <div class="col w"><small>${b ? esc(CAT.methods[b.method].label) : 'Cycle'}</small><b>${b ? remaining(b) : s[0]}</b>${b ? cycleBar(b) : ''}</div>
      <div class="col"><small>Queue</small><b>${q.length} / ${v.queueMax}</b> ${q.length && can('wash') ? `<button class="link" data-do="queueClear" data-x="${w.id}">Clear</button>` : ''}</div>
      ${chip(s[0], s[1])}
      ${b && !b.done && can('wash') ? `<button class="btn icon dan" data-do="abort" data-x="${w.id}" title="Cancel batch">${ic('stop')}</button>` : '<span class="slot"></span>'}
      <button class="sw${w.on ? ' on' : ''}" data-do="toggle" data-x="${w.id}" data-y="${w.on ? 0 : 1}"${can('wash') && !w.service ? '' : ' disabled'}><i></i></button></div>`;
  }).join('');
  const det = CAT.supplyOrder.filter((k) => CAT.supplies[k].kind === 'detergent');
  S.f.r_method ??= 'small'; S.f.r_det ??= ''; S.f.r_split ??= '100'; S.f.q_id ??= v.washers[0] ? String(v.washers[0].id) : ''; S.f.p_id ??= v.washers[0] ? String(v.washers[0].id) : '';
  return `<div class="tiles four">
      ${tile('Power', `${v.power.draw} <u>/ ${v.power.supply} PU</u>`, v.power.ok ? `${plural(v.power.gens, 'generator', 'generators')} online` : 'Tripped, washers on hold', v.power.supply ? v.power.draw / v.power.supply : 0, v.power.ok ? '' : 'warn')}
      ${tile('Temperature', `${v.temp.toFixed(1)} <u>°C</u>`, `${v.climate.gain.toFixed(1)} heat · ${v.climate.cool.toFixed(1)} cooling`, (v.temp - 22) / 60, tempTone(v.temp))}
      ${tile('Ready', ready, plural(v.washers.filter((w) => w.batch && !w.batch.done).length, 'washer running', 'washers running'))}
      ${tile('Dirty input', money(v.dirtyTotal), v.dirtyTotal ? `${pct(v.bills.dyed)} dyed · ${pct(v.bills.torn)} torn` : 'Deposit at the storage')}
    </div>
    <div class="split wide-l fill">
      ${box('Installed washers', v.washers.length ? `<div class="scroll">${rows}</div>` : none('soap', 'No washers installed yet'), '<small>Load money standing at the washer</small>', 'fill')}
      <div class="stack">
        ${box('Shift presets', `<div class="pad">${v.recipes.length ? `<div class="list tight">${v.recipes.map((r) => `<div class="li"><div class="grow"><b>${esc(r.name)}</b><small>${esc(CAT.methods[r.method].label)} · ${r.split}% load${r.detergent ? ` · ${esc(CAT.supplies[r.detergent].label)}` : ''}</small></div>${can('wash') ? `<button class="btn icon dan" data-do="recipeDel" data-x="${r.id}">${ic('trash')}</button>` : ''}</div>`).join('')}</div>` : ''}
          ${field('r_name', 'Name', { text: true, max: 24, hint: 'Night shift' })}<div class="two">${select('r_method', 'Method', CAT.methodOrder.map((m) => [m, CAT.methods[m].label]))}${field('r_split', 'Load %')}</div>
          ${select('r_det', 'Detergent', [['', 'None']].concat(det.map((k) => [k, CAT.supplies[k].label])))}${btn('Save preset', 'recipeAdd', { cls: 'wide', off: !can('wash'), icon: 'floppy-disk' })}</div>`)}
        ${box('Batch queue', v.queueMax ? `<div class="pad">${v.washers.length && v.recipes.length ? `<div class="two">${select('q_id', 'Washer', v.washers.map((w) => [w.id, w.name]))}${select('q_rec', 'Preset', v.recipes.map((r) => [r.id, r.name]))}</div>${btn('Add to queue', 'queueAdd', { cls: 'pri wide', off: !can('wash'), icon: 'list-check' })}<p class="note">The next load starts once the drum is empty and the room is below ${v.queueTemp} °C.</p>` : '<p class="note">Save a preset first.</p>'}</div>` : `<div class="pad"><p class="note">Unlock Queued Loads under Skills to line up batches.</p>${btn('Open Skills', 'go', { x: 'skills', y: 'automation', cls: 'wide' })}</div>`)}
        ${box('Detergent', `<div class="pad">${v.washers.length ? select('p_id', 'Connect to', v.washers.map((w) => [w.id, w.name])) : ''}${det.map((k) => `<div class="li flat"><span class="ico">${ic(CAT.supplies[k].icon)}</span><div class="grow"><b>${esc(CAT.supplies[k].label)}</b><small>${plural(v.stock[k] || 0, 'drum', 'drums')} in stock</small></div>${btn('Connect', 'plumb', { cls: 'sm', x: k, off: !can('wash') || !(v.stock[k] > 0) || !v.washers.length })}</div>`).join('')}</div>`)}
      </div>
    </div>`;
};

P.storage = () => {
  const v = S.v, used = v.dirtyTotal + v.clean, units = v.equip.filter((e) => CAT.items[e.item].cat === 'storage'), c = v.contract;
  return `<div class="tiles four">
      ${tile('Dirty input', money(v.dirtyTotal), `${money(v.dirty.dyed)} dyed · ${money(v.dirty.torn)} torn`)}
      ${tile('Clean output', money(v.clean), 'Ready to collect')}
      ${tile('Waiting to count', money(v.trayTotal), 'At the packing table')}
      ${tile('Free space', money(Math.max(0, v.room - used)), `of ${money(v.room)}`)}
    </div>
    <section class="box pad slim"><div class="row-b"><span class="lab">Capacity</span><b>${pct(v.room ? used / v.room : 0)} used</b></div>${bar(v.room ? used / v.room : 0, v.room && used / v.room > 0.95 ? 'warn' : '')}</section>
    <div class="route">${[['vault', 'Deposit', 'Dirty cash into the storage'], ['soap', 'Wash', 'Load a washer, wait, empty it'], ['money-bill-wave', 'Count', 'Cash counter on the packing table'], ['hand-holding-dollar', 'Collect', 'Clean cash at the storage']].map((r, i) => `${i ? ic('chevron-right') : ''}<div><span class="ico">${ic(r[0])}</span><div><b>${r[1]}</b><small>${r[2]}</small></div></div>`).join('')}</div>
    <div class="split fill">
      ${box('Installed storage', units.length ? `<div class="scroll"><div class="list">${units.map((e) => `<div class="li">${art(e.item, 's')}<div class="grow"><b>${esc(e.name)}</b><small>${money(CAT.items[e.item].room)} capacity</small></div>${chip(e.cond + '%')}</div>`).join('')}</div></div>` : none('vault', 'No storage installed yet'), chip(plural(units.length, 'unit', 'units')), 'fill')}
      ${box('Drop contracts', c ? `<div class="pad"><div class="row-b"><b class="big">${esc(c.label)}</b>${chip(`<span data-until="${c.due}">${fmtT(c.due - nowS())}</span>`, c.due - nowS() < 600 ? 'warn' : '', 'clock')}</div>${kv('Delivered', `${money(c.delivered)} of ${money(c.amount)}`)}${bar(c.delivered / c.amount)}${kv('Payout', money(c.amount * (1 + c.fee)))}<div class="two">${btn('Deliver clean cash', 'deliver', { cls: 'pri', off: !can('storage') || v.clean < 1, icon: 'truck-fast' })}${btn('Drop contract', 'dropContract', { cls: 'dan', off: !can('funds') })}</div></div>`
        : `<div class="scroll"><div class="list">${v.offers.map((o) => `<div class="li${o.open ? '' : ' dim'}"><div class="grow"><b>${esc(o.label)}</b><small>${money(o.amount)} in ${o.minutes} min · +${pct(o.fee)} fee · +${o.rep} reputation</small></div>${v.rep < o.minRep ? chip(`${o.minRep} rep`, 'off', 'lock') : btn('Accept', 'accept', { cls: 'sm', x: o.n, off: !o.open || !can('funds') })}</div>`).join('')}</div></div>`, chip(`${v.rep} reputation`, '', 'star'), 'fill')}
    </div>`;
};

P.assets = () => {
  const v = S.v;
  if (!v.equip.length) return none('boxes-stacked', 'Nothing installed yet. Order equipment under Supply.');
  return `<div class="scroll fill"><div class="cards">${v.equip.map((e) => {
    const d = CAT.items[e.item], s = e.broken ? ['Fault', 'warn'] : e.busy ? ['Busy', ''] : e.on ? ['Online', 'good'] : ['Off', 'off'];
    return `<article class="a-card">${art(e.item)}<div class="row-b"><b>${esc(e.name)}</b>${chip(s[0], s[1])}</div><small>${esc(d.spec)}</small>
      <div class="cond"><span>Condition</span><b>${e.cond}%</b></div>${bar(e.cond / 100, e.cond < 20 ? 'warn' : '')}
      <div class="acts">${btn('Move', 'move', { cls: 'pri sm', x: e.id, off: e.busy || !can('install') })}${btn('Store', 'stow', { cls: 'sm', x: e.id, off: e.busy || e.broken || !can('install') })}${btn('Sell', 'scrap', { cls: 'dan sm', x: e.id, off: e.busy || !can('funds') })}<button class="btn icon" data-do="history" data-x="${e.id}">${ic('clock-rotate-left')}</button></div></article>`;
  }).join('')}</div></div>`;
};

P.supply = () => {
  const v = S.v, tab = S.f.tab || (S.f.tab = 'equipment');
  const tabs = `<div class="tabs">${[['equipment', 'Equipment', 'soap'], ['supplies', 'Supplies', 'droplet'], ['orders', 'Orders', 'truck']].map((t) => `<button class="${tab === t[0] ? 'on' : ''}" data-do="tab" data-x="${t[0]}">${ic(t[2])}${t[1]}${t[0] === 'orders' && v.orders.length ? `<em>${v.orders.length}</em>` : ''}</button>`).join('')}</div>`;
  let body;
  if (tab === 'orders') {
    const runners = [['', 'Anyone on pickup']].concat(v.members.filter((m) => (m.perms || []).includes('pickup')).map((m) => [m.cid, m.name]));
    body = v.orders.length ? `<div class="scroll fill"><div class="list">${v.orders.map((o) => {
      const ready = o.ready <= nowS();
      S.f['run' + o.id] ??= o.runner || '';
      return `<section class="box order"><header><h3>Shipment ${o.id}</h3>${ready ? chip('Ready at the dock', 'good', 'check') : chip(`Packing <span data-until="${o.ready}">${fmtT(o.ready - nowS())}</span>`, 'warn', 'clock')}</header><div class="split"><div>${o.lines.map((l) => kv(`${l.qty} × ${esc((CAT.items[l.key] || CAT.supplies[l.key]).label)}`, money(l.price))).join('')}${kv('Total', money(o.total))}</div>
        <div class="stack">${select('run' + o.id, 'Collected by', runners)}<div class="two">${btn('Assign', 'assign', { x: o.id, off: !can('buy') })}${btn('Set route', 'route', { cls: 'pri', icon: 'location-arrow' })}</div>${btn('Cancel order', 'cancelOrder', { cls: 'dan', x: o.id, off: !can('buy') })}</div></div></section>`;
    }).join('')}</div></div>` : none('truck', 'No open shipments');
    return tabs + body;
  }
  const isEq = tab === 'equipment', cat = S.f.cat || 'all';
  const keysOf = isEq ? CAT.order.filter((k) => cat === 'all' || CAT.items[k].cat === cat) : CAT.supplyOrder;
  const pills = isEq ? `<div class="pills">${[{ id: 'all', label: 'All', icon: 'border-all' }].concat(CAT.categories).map((c) => `<button class="${cat === c.id ? 'on' : ''}" data-do="cat" data-x="${c.id}">${ic(c.icon)}${c.label}</button>`).join('')}</div>` : '';
  const cards = keysOf.map((k) => {
    const d = CAT.items[k] || CAT.supplies[k], n = S.cart[k] || 0, lock = d.tier && d.tier > v.tier, own = d.max ? v.fittings[k] || 0 : 0, full = d.max && own >= d.max, more = S.f.more === k;
    return `<article class="s-card${n ? ' sel' : ''}${lock || full ? ' dim' : ''}">${isEq ? art(k) : `<div class="art big">${ic(d.icon)}</div>`}<b>${esc(d.label)}</b><small>${esc(isEq ? d.spec : d.kind === 'fitting' ? `${own} of ${d.max} installed` : `${v.stock[k] || 0} in stock`)}</small><div class="price">${money(d.price)}</div>
      <button class="link" data-do="more" data-x="${k}">Details ${more ? '-' : '+'}</button>${more ? `<p>${esc(d.desc)}</p>` : ''}
      <footer>${lock ? chip(`Tier ${d.tier}`, 'off', 'lock') : full ? chip('Installed', 'good') : `<div class="step"><button data-do="qty" data-x="${k}" data-y="-1"${n ? '' : ' disabled'}>${ic('minus')}</button><b>${n}</b><button data-do="qty" data-x="${k}" data-y="1"${n >= Math.min(6, d.max ? d.max - own : 6) || S.v.readOnly ? ' disabled' : ''}>${ic('plus')}</button></div><small>${n ? `${n} in order` : 'Quantity'}</small>`}</footer></article>`;
  }).join('');
  return `${tabs}${pills}<div class="split shop fill"><div class="scroll"><div class="cards three">${cards}</div></div><div class="stack">${walletBox()}${cartBox()}</div></div>`;
};
function walletBox() {
  const v = S.v;
  S.f.add ??= '10000';
  const n = amount('add'), most = Math.min(v.me.bank, v.walletMax - v.wallet);
  return box('Facility wallet', `<div class="pad"><b class="sum">${money(v.wallet)}</b>${field('add', 'Add clean money', { pre: '$', note: `${money(v.me.bank)} in the bank`, off: v.readOnly })}${quick('add', [['10K', 10000], ['25K', 25000], ['Maximum', Math.max(0, most)]])}
    ${btn(`Add ${money(n)}`, 'fund', { cls: 'pri wide', off: n < 1 || n > most || v.readOnly, wait: 'Adding funds...', icon: 'plus' })}</div>`);
}
function cartBox() {
  const v = S.v, lines = Object.entries(S.cart).filter((l) => l[1] > 0), total = lines.reduce((a, l) => a + (CAT.items[l[0]] || CAT.supplies[l[0]]).price * l[1], 0), short = total - v.wallet;
  return box('Shipment', `<div class="pad">${lines.length ? `<div class="scroll short">${lines.map((l) => { const d = CAT.items[l[0]] || CAT.supplies[l[0]]; return `<div class="li flat"><div class="grow"><b>${esc(d.label)}</b><small>${l[1]} × ${money(d.price)}</small></div><b>${money(d.price * l[1])}</b><button class="btn icon sm" data-do="qty" data-x="${l[0]}" data-y="0">${ic('xmark')}</button></div>`; }).join('')}</div>` : '<p class="note">Nothing selected</p>'}
    ${kv('Shipment total', money(total))}${lines.length ? `<p class="note ${short > 0 ? 'warn' : ''}">${short > 0 ? `The wallet needs ${money(short)} more` : 'The wallet covers it'}</p>` : ''}
    ${btn('Create shipment', 'order', { cls: 'pri wide', off: !lines.length || short > 0 || lines.length > 12 || !can('buy'), wait: 'Creating shipment...', icon: 'truck' })}<p class="note">12 lines, 6 per item at most</p></div>`, chip(plural(lines.reduce((a, l) => a + l[1], 0), 'item', 'items')));
}

/* the text of an effect, the same way the script writes it */
const fxText = (k, v) => { const e = CAT.effects[k]; if (e.flag) return ''; const n = e.pct ? v * 100 : v; return `${e.minus || (e.pct || 1) < 0 ? '-' : '+'}${e.money ? money(n) : String(Math.round(n * 10) / 10)}${e.pct ? '%' : e.unit || ''}`; };
const fxSum = (b, upTo) => { const out = {}; b.tiers.slice(0, upTo).forEach((t) => Object.entries(t.fx).forEach(([k, v]) => { out[k] = (out[k] || 0) + v; })); return out; };
P.skills = () => {
  const v = S.v, id = S.f.skill || (S.f.skill = 'capacity'), b = CAT.skills.find((s) => s.id === id), at = v.skills[id] || 0, max = b.tiers.length;
  const pick = clamp(Number(S.f.node) || Math.min(max, at + 1), 1, max), t = b.tiers[pick - 1], all = CAT.skills.reduce((x, s) => x + s.tiers.length, 0), have = CAT.skills.reduce((x, s) => x + (v.skills[s.id] || 0), 0);
  const cols = max > 12 ? 5 : 4, rows = Math.ceil(max / cols), now = Object.entries(fxSum(b, at)), way = b.tiers.slice(at, pick).reduce((x, n) => x + n.cost, 0);
  const node = (n, i) => {
    const k = i + 1, row = Math.floor(i / cols), back = row % 2 === 1, col = back ? cols - 1 - (i % cols) : i % cols, turn = i % cols === cols - 1;
    return `<button class="${k <= at ? 'done' : k === at + 1 ? 'next' : 'lock'}${k === pick ? ' on' : ''}${k === max ? ' last' : turn ? ' down' : back ? ' left' : ''}" style="grid-area:${row + 1}/${col + 1}" data-do="node" data-x="${k}"><span>${ic(n.icon)}<em>${k <= at ? ic('check') : k}</em></span><div><b>${esc(n.name)}</b><small>${esc(n.text)}</small></div></button>`;
  };
  return `<div class="branches">${CAT.skills.map((s) => { const n = v.skills[s.id] || 0; return `<button class="${s.id === id ? 'on' : ''}" data-do="skill" data-x="${s.id}">${ic(s.icon)}<span>${esc(s.label)}</span><em>${n} / ${s.tiers.length}</em>${bar(n / s.tiers.length)}</button>`; }).join('')}</div>
    <div class="split tree fill"><section class="box path"><header><h3>${esc(b.title)}</h3><small>${at} of ${max} here, ${have} of ${all} in total</small></header><img class="ghost" src="img/${b.art}.png" alt="" onerror="this.remove()">
      <div class="nodes" style="grid-template:repeat(${rows},minmax(0,${u(190)}))/repeat(${cols},minmax(0,1fr))">${b.tiers.map(node).join('')}</div></section>
      <div class="stack fill">${box(esc(t.name), `<div class="pad"><div class="fx">${Object.entries(t.fx).map(([k, x]) => `<div><span class="ico">${ic(CAT.effects[k].icon)}</span><div><b>${fxText(k, x) || 'New'}</b><small>${esc(CAT.effects[k].label)}</small></div></div>`).join('')}</div>${kv('Wallet', money(v.wallet))}${kv('Price', money(t.cost))}${pick > at + 1 ? kv(`Everything up to ${pick}`, money(way)) : ''}${pick <= at ? chip('Installed', 'good', 'check') : btn('Unlock upgrade', 'unlock', { cls: 'pri wide', x: id, off: pick !== at + 1 || v.wallet < t.cost || !can('funds'), wait: 'Unlocking...', icon: 'unlock' })}${pick > at + 1 ? `<p class="note">Unlock ${esc(b.tiers[at].name)} first</p>` : pick > at && v.wallet < t.cost ? `<p class="note warn">The wallet needs ${money(t.cost - v.wallet)} more</p>` : ''}</div>`, chip(`${pick} / ${max}`))}
      ${box('Active in this branch', now.length ? `<div class="scroll pad">${now.map(([k, x]) => kv(esc(CAT.effects[k].label), fxText(k, x) || 'On')).join('')}</div>` : none(b.icon, 'Nothing unlocked yet'), '', 'fill')}</div></div>`;
};

P.team = () => {
  const v = S.v, online = v.members.filter((m) => m.online).length + (v.ownerOnline ? 1 : 0);
  S.f.t_role ??= 'operator';
  if (!S.perms) S.perms = new Set(CAT.roles[S.f.t_role].perms);
  const roles = CAT.roleOrder.filter((r) => r !== 'manager' || v.isOwner);
  return `<div class="split wide-l fill"><div class="stack fill">
      ${box('Members', `<div class="scroll"><div class="list"><div class="li"><span class="av">${initials(v.owner)}</span><div class="grow"><b>${esc(v.owner)}</b><small>Owns the facility</small></div><i class="dot${v.ownerOnline ? ' on' : ''}"></i>${chip('Owner', '', 'crown')}</div>${v.members.map((m) => `<div class="li"><span class="av">${initials(m.name)}</span><div class="grow"><b>${esc(m.name)}</b><small>${(m.perms || []).map((p) => (CAT.perms.find((x) => x.id === p) || {}).label).filter(Boolean).join(' · ') || 'No permissions'}</small></div><i class="dot${m.online ? ' on' : ''}"></i>${chip(CAT.roles[m.role].label, '', CAT.roles[m.role].icon)}${can('team') && (v.isOwner || m.role !== 'manager') ? `<button class="btn icon" data-do="editMember" data-x="${esc(m.cid)}">${ic('pen')}</button><button class="btn icon dan" data-do="kick" data-x="${esc(m.cid)}">${ic('user-minus')}</button>` : ''}</div>`).join('')}</div></div>`, chip(`${online}/${v.members.length + 1} online`), 'fill')}
      ${box('Operational coverage', `<div class="cover">${CAT.roleOrder.map((r) => `<div class="${v.coverage[r] ? 'on' : ''}"><span class="ico">${ic(CAT.roles[r].icon)}</span><small>${CAT.roles[r].label}</small><b>${v.coverage[r] || 0}</b></div>`).join('')}</div>`, chip(`${CAT.roleOrder.filter((r) => v.coverage[r]).length}/4 roles staffed`))}</div>
    <div class="stack">${box('Add player', `<div class="pad"><div class="two">${field('t_id', 'Server ID', { hint: '14', max: 5 })}${select('t_role', 'Role', roles.map((r) => [r, CAT.roles[r].label]))}</div><div class="checks">${CAT.perms.map((p) => `<button class="${S.perms.has(p.id) ? 'on' : ''}" data-do="perm" data-x="${p.id}"><i>${ic('check')}</i>${p.label}</button>`).join('')}</div>${btn('Add to team', 'addMember', { cls: 'pri wide', off: !can('team') || !amount('t_id'), icon: 'user-plus' })}</div>`)}
      ${box('Clearance map', `<div class="list">${CAT.roleOrder.map((r) => `<div class="li"><span class="ico">${ic(CAT.roles[r].icon)}</span><div class="grow"><b>${CAT.roles[r].label}</b><small>${esc(CAT.roles[r].text)}</small></div>${chip(v.coverage[r] ? `${v.coverage[r]} active` : 'Unstaffed', v.coverage[r] ? '' : 'off')}</div>`).join('')}</div>`)}</div></div>`;
};

P.activity = () => {
  const v = S.v, f = S.f.log || 'all', icon = { money: 'dollar-sign', wash: 'soap', repair: 'wrench', gear: 'box', team: 'user', security: 'shield-halved' };
  const rows = v.log.filter((l) => f === 'all' || (f === 'money' ? l.kind === 'money' : l.kind === 'wash')), net = v.stats.moneyIn - v.stats.moneyOut;
  return `<div class="tiles three">${tile('Clean output', money(v.stats.clean), 'All time')}${tile('Average yield', v.stats.washed ? pct(v.stats.clean / v.stats.washed, 1) : '-', `${money(v.stats.washed)} washed`)}${tile('Completed batches', num(v.stats.batches), `${v.rep} reputation`)}</div>
    <div class="split wide-l fill"><div class="stack fill"><div class="tabs s">${[['all', 'All activity'], ['money', 'Transactions'], ['wash', 'Wash cycles']].map((t) => `<button class="${f === t[0] ? 'on' : ''}" data-do="log" data-x="${t[0]}">${t[1]}</button>`).join('')}</div>
      <section class="box fill"><div class="scroll">${rows.length ? `<div class="list">${rows.map((l) => `<div class="li"><span class="ico">${ic(icon[l.kind] || 'circle')}</span><div class="grow"><b>${esc(l.title)}</b><small>${esc(l.text || '')}${l.who && l.who !== l.text ? ` · ${esc(l.who)}` : ''}</small></div><div class="col r">${l.amount ? `<b class="${l.amount > 0 ? 'good' : ''}">${l.amount > 0 ? '+' : ''}${money(l.amount)}</b>` : ''}<small>${ago(l.at)}</small></div></div>`).join('')}</div>` : none('clock-rotate-left', 'Nothing here yet')}</div></section></div>
      ${box('Money movement', `<div class="pad"><span class="lab">Net movement</span><b class="sum">${money(net)}</b>${kv('Money in', money(v.stats.moneyIn))}${kv('Money out', money(v.stats.moneyOut))}${kv('Wash cycles', num(v.stats.batches))}${kv('Latest record', v.log[0] ? ago(v.log[0].at) : '-')}</div>`)}</div>`;
};

P.facility = () => {
  const v = S.v, r = v.ready, sys = [['laptop', 'Management laptop'], ['power', 'Power system'], ['washer', 'Processing machine'], ['storage', 'Shared storage'], ['packing', 'Packaging station']], cond = v.equip.length ? Math.round(v.equip.reduce((a, e) => a + e.cond, 0) / v.equip.length) : 100, cam = v.fittings.camera > 0, cool = v.purgeAt > nowS();
  const tierName = CAT.tierNames[v.tier - 1];
  return `<div class="split fill"><div class="stack fill">
      ${box(esc(v.label), `<div class="pad">${kv('Facility tier', `${v.tier} · ${esc(tierName)}`)}${kv('Layout', esc(v.shellLabel))}${kv('Owner', esc(v.owner))}${kv('Your role', esc((CAT.roles[v.me.role] || { label: v.me.role === 'owner' ? 'Owner' : 'Guest' }).label))}${kv('Condition', cond + '%')}${kv('Reputation', v.rep)}${kv('Installed assets', v.equip.length)}</div>`, chip(`Tier ${v.tier}`))}
      ${box('Security', `<div class="pad"><div class="two">${tile('Noise', `${v.noise.toFixed(0)} <u>dB</u>`, v.noise > CAT.rules.quiet ? 'Heard outside' : 'Quiet outside', v.noise / 90, v.noise > CAT.rules.quiet ? 'warn' : '')}${tile('Evidence', pct(v.evidence / 100), 'Fades over time', v.evidence / 100, v.evidence > 50 ? 'warn' : '')}</div>
        ${v.flagged && nowS() - v.flagged < 1800 ? `<div class="alert">${ic('exclamation')}Police know about this address (${ago(v.flagged)})</div>` : ''}
        <div class="row-b"><span class="lab">Door camera</span>${cam ? btn('Watch the door', 'camera', { cls: 'sm', off: v.readOnly || !v.seated, icon: 'video' }) : chip('Not installed', 'off')}</div>
        ${v.motion.length ? v.motion.slice(0, 4).map((m) => kv(`${plural(m.n, 'person', 'people')} at the door`, ago(m.at))).join('') : `<p class="note">${cam ? 'No movement recorded' : 'Order the camera under Supply, Supplies'}</p>`}
        ${btn(cool ? `Purge ready in <span data-until="${v.purgeAt}">${fmtT(v.purgeAt - nowS())}</span>` : 'Emergency purge', 'purge', { cls: 'dan wide', off: cool || !can('funds'), icon: 'burst' })}</div>`, '', 'fill')}</div>
    <div class="stack fill">${walletBox()}${v.isOwner && !v.readOnly ? `<div class="two">${btn('Take from wallet', 'takeOut', { off: v.wallet < 1 })}${btn('Issue ledger · $2,500', 'ledger', { off: v.wallet < 2500, icon: 'book' })}</div>` : ''}
      ${box('Facility readiness', `<div class="ready">${sys.map((s) => `<div class="${r[s[0]] ? 'on' : ''}"><span class="ico ${r[s[0]] ? 'good' : 'warn'}">${ic(r[s[0]] ? 'check' : 'exclamation')}</span><div><b>${s[1]}</b><small>${r[s[0]] ? 'Installed' : 'Missing'}</small></div></div>`).join('')}</div>`, chip(`${sys.filter((s) => r[s[0]]).length}/5 systems`))}
      ${v.isOwner && !v.readOnly ? btn('Sell this facility', 'sellFacility', { cls: 'dan wide', icon: 'trash' }) : ''}</div></div>`;
};

/* ── registry ── */
P.registry = () => {
  const l = S.v.list, sel = l.find((f) => f.id === S.f.fid);
  return `<div class="split wide-l fill">${box('Facilities', l.length ? `<div class="scroll"><table class="pick"><thead><tr><th>ID</th><th>Name</th><th>Size</th><th>Owner</th><th>Price</th><th>Wallet</th><th>Machines</th></tr></thead><tbody>${l.map((f) => `<tr class="${sel && sel.id === f.id ? 'sel' : ''}" data-do="fid" data-x="${f.id}"><td>${f.id}</td><td><b>${esc(f.label)}</b></td><td>${esc((S.v.shells.find((s) => s.id === f.shell) || {}).label)}</td><td>${f.sale ? chip('For sale', 'off') : esc(f.owner)}</td><td>${money(f.price)}</td><td>${money(f.wallet)}</td><td>${f.equip}</td></tr>`).join('')}</tbody></table></div>` : none('warehouse', 'No facilities yet'), chip(plural(l.length, 'facility', 'facilities')), 'fill')}
    ${sel ? `<div class="stack">${box(esc(sel.label), `<div class="pad">${field('a_label', 'Name', { text: true, max: 32 })}<div class="two">${field('a_price', 'Price', { pre: '$' })}${select('a_shell', 'Size', S.v.shells.map((s) => [s.id, s.label]))}</div>${btn('Save', 'aSave', { cls: 'pri wide' })}
      <div class="two">${btn('Move entrance', 'aMove', { icon: 'location-dot' })}${btn('Teleport', 'aTp', { icon: 'location-arrow' })}</div><div class="two end">${field('a_owner', 'Server ID', { max: 5 })}${btn('Set owner', 'aOwner', { off: !amount('a_owner') })}</div><div class="two end">${field('a_money', 'Amount', { pre: '$' })}${btn('Add to wallet', 'aMoney', { off: !amount('a_money') || sel.sale })}</div>${btn('Finish all timers', 'aFinish', { off: sel.sale, icon: 'forward' })}
      <div class="two">${btn('Reset', 'aReset', { cls: 'dan' })}${btn('Delete', 'aDelete', { cls: 'dan', icon: 'trash' })}</div></div>`)}</div>` : box('Details', none('hand-pointer', 'Pick a facility'))}</div>`;
};
P.create = () => {
  S.f.c_shell ??= 'small'; S.f.c_price ??= '250000';
  const e = S.f.c_at;
  return `<div class="narrow">${box('New facility', `<div class="pad">${field('c_label', 'Name', { text: true, max: 32, hint: 'Harbour Workshop' })}<div class="two">${select('c_shell', 'Size', S.v.shells.map((s) => [s.id, s.label]))}${field('c_price', 'Price', { pre: '$' })}</div>
    <div class="row-b"><div><span class="lab">Entrance</span><p class="note">${e ? `${e.x}, ${e.y}, ${e.z} · ${e.h}°` : 'Not set'}</p></div><div class="inl">${btn('Where I stand', 'cHere')}${btn('Pick in the world', 'cPick', { icon: 'location-dot' })}</div></div>
    ${btn('Create facility', 'cCreate', { cls: 'pri wide', off: !e || !String(S.f.c_label || '').trim(), icon: 'plus' })}</div>`)}</div>`;
};

/* ═══ windows at the machines ═══ */
const W = {};
W.washer = () => {
  const d = S.v, b = d.batch, m = d.methods.find((x) => x.id === S.f.method) || d.methods[0], most = Math.min(m.max, d.input), n = amount('load'), ok = n >= d.min && n <= most;
  const det = CAT.supplyOrder.filter((k) => CAT.supplies[k].kind === 'detergent');
  const head = `<div class="m-head">${art(d.item)}<div><small>Washer controls</small><h2>${esc(d.name)}</h2>${chip(b ? (b.done ? 'Output ready' : 'Washing') : d.why ? 'Not ready' : 'Ready to load', b ? 'good' : d.why ? 'warn' : '')}</div></div>
    <div class="tiles three s">${tile('Input in storage', money(d.input))}${tile('Drum capacity', money(d.cap))}${tile('Room', `${d.temp.toFixed(1)} <u>°C</u>`, '', null, tempTone(d.temp))}</div>`;
  const foot = `<div class="cond"><span>Machine condition · ${d.forecast} cycles left</span><b>${d.cond}%</b></div>${bar(d.cond / 100, d.cond < 20 ? 'warn' : '')}`;
  if (b) return `${head}${box('Current cycle', `<div class="pad">${kv('Loaded', money(b.amount))}${kv('Expected output', money(b.expect))}${kv('Remaining', remaining(b))}${cycleBar(b)}</div>`)}${foot}`;
  return `${head}${d.why ? `<div class="alert">${ic('exclamation')}${esc(d.why)}</div>` : ''}
    ${select('method', 'Wash method', d.methods.map((x) => [x.id, `${x.label} · ${pct(x.yield)} · ${fmtT(x.time)}`]))}
    ${field('load', 'Amount to load', { pre: '$', note: `${money(d.min)} to ${money(m.max)}` })}
    ${quick('load', [['25%', Math.max(d.min, Math.floor(most * 0.25))], ['50%', Math.max(d.min, Math.floor(most * 0.5))], ['Maximum', most]])}
    <p class="note">Loads cash from the shared storage, not from your pockets.</p>
    <section class="est"><div>${['Clean output', 'Cycle time', 'Yield', 'Heat'].map((x) => `<small>${x}</small>`).join('')}</div><div><b>${money(Math.floor(n * m.yield + 1e-6))}</b><b>${fmtT(m.time)}</b><b>${pct(m.yield, 1)}</b><b>+${m.heat} °C</b></div></section>
    ${d.bills.dyed > 0.005 || d.bills.torn > 0.005 ? `<p class="note warn">${pct(d.bills.dyed)} of the bills are dyed, ${pct(d.bills.torn)} torn. Screen them at the packing table for a better yield.</p>` : ''}
    <div class="row-b"><span class="lab">Detergent</span><div class="inl">${det.map((k) => `<button class="btn icon${d.drum && d.drum.kind === k ? ' pri' : ''}" data-do="wPlumb" data-x="${k}" title="${esc(CAT.supplies[k].label)}"${d.stock[k] > 0 && !(d.drum && d.drum.kind === k) ? '' : ' disabled'}>${ic(CAT.supplies[k].icon)}</button>`).join('')}<small>${d.drum ? `${esc(CAT.supplies[d.drum.kind].label)}, ${d.drum.left} cycles` : 'None connected'}</small></div></div>
    ${foot}${btn('Start cycle', 'wStart', { cls: 'pri wide', off: !ok || !!d.why, wait: 'Starting...', icon: 'play' })}`;
};
W.storage = () => {
  const d = S.v, tab = S.f.stab || (S.f.stab = d.tab || (d.clean > 0 ? 'collect' : 'deposit')), src = d.sources.find((x) => x.key === S.f.src) || d.sources[0], free = Math.max(0, d.room - d.used);
  const n = amount('amt'), most = tab === 'deposit' ? Math.min(src ? src.total : 0, free) : tab === 'withdraw' ? d.dirtyTotal : d.clean, after = tab === 'deposit' ? d.used + Math.min(n, most) : d.used - Math.min(n, most);
  return `<div class="m-head">${art('storage_rack')}<div><small>${esc(d.label)}</small><h2>Facility storage</h2>${chip('Shared cash reserve', '', 'lock')}</div></div>
    <div class="tabs">${[['deposit', 'Deposit'], ['withdraw', 'Withdraw'], ['collect', 'Collect clean']].map((t) => `<button class="${tab === t[0] ? 'on' : ''}" data-do="stab" data-x="${t[0]}">${t[1]}</button>`).join('')}</div>
    <div class="tiles two">${tile('Stored dirty cash', money(d.dirtyTotal), `${money(d.dirty.dyed)} dyed · ${money(d.dirty.torn)} torn`)}${tile('Clean cash ready', money(d.clean))}</div>
    ${tab === 'deposit' && d.sources.length > 1 ? select('src', 'Take from', d.sources.map((x) => [x.key, `${x.label} · ${money(x.total)}`])) : ''}
    ${field('amt', tab === 'deposit' ? 'Amount to deposit' : tab === 'withdraw' ? 'Amount to withdraw' : 'Amount to collect', { pre: '$', note: `Up to ${money(most)}` })}
    ${quick('amt', [['25%', Math.floor(most * 0.25)], ['50%', Math.floor(most * 0.5)], ['Maximum', most]])}
    ${tab === 'deposit' && !d.sources.length ? '<p class="note">You are not carrying any dirty cash.</p>' : tab === 'deposit' && !free ? '<p class="note warn">Storage is full.</p>' : ''}
    <div class="cond"><span>Storage after transfer</span><b>${money(after)} / ${money(d.room)}</b></div>${bar(d.room ? after / d.room : 0)}
    ${btn({ deposit: 'Deposit dirty cash', withdraw: 'Withdraw dirty cash', collect: 'Collect clean cash' }[tab], 'transfer', { cls: `${tab === 'withdraw' ? '' : 'pri '}wide`, off: n < 1 || n > most, wait: 'Moving cash...', icon: tab === 'deposit' ? 'arrow-down' : 'arrow-up' })}`;
};
W.table = () => {
  const d = S.v, bad = d.dirty.dyed + d.dirty.torn;
  const job = (icon, title, text, value, b) => `<div class="job"><span class="ico">${ic(icon)}</span><div class="grow"><b>${title}</b><small>${text}</small></div><b>${value}</b>${b}</div>`;
  return `<div class="m-head">${art('table_pack')}<div><small>${esc(d.label)}</small><h2>Packing table</h2>${chip(`${money(d.limit)} at a time`)}</div></div>
    ${job('money-bill-wave', 'Count the wash', `${plural(d.batches, 'batch', 'batches')} waiting`, money(d.tray), btn('Count', 'jCount', { cls: 'pri', off: d.tray < 1 }))}
    ${job('magnifying-glass-dollar', 'Screen dirty bills', 'Sorts out dye and torn notes, 2% is lost', money(bad), btn('Screen', 'jScreen', { off: bad < 1 }))}
    ${d.bricks.map((s) => job('box', `Wrap ${money(s)}`, 'Sealed brick with a serial number', `${Math.floor(d.clean / s)} possible`, btn('Wrap', 'jWrap', { x: s, off: d.clean < s || d.limit < s }))).join('')}
    <div class="cond"><span>Clean cash in storage</span><b>${money(d.clean)}</b></div>${bar(d.room ? d.used / d.room : 0)}`;
};
W.door = () => {
  const d = S.v;
  return `<div class="m-head"><div class="art">${ic('warehouse')}</div><div><small>${esc(d.shellLabel)}</small><h2>${esc(d.label)}</h2>${d.sale ? chip('For sale', '', 'tag') : chip(d.role ? CAT.roles[d.role] ? CAT.roles[d.role].label : 'Owner' : 'Occupied', d.role ? 'good' : 'off')}</div></div>
    ${kv('Floor', `${d.size[0]} × ${d.size[1]} m`)}${d.sale ? kv('Price', money(d.price)) + kv('Your bank', money(d.bank)) : ''}${d.role ? kv('Owner', esc(d.ownerName)) : ''}
    ${d.police && d.flagged ? `<div class="alert">${ic('exclamation')}Noise was reported at this address</div>` : ''}
    ${d.sale ? `${d.canBuy ? '' : '<p class="note warn">You already own a facility.</p>'}${btn(`Buy for ${money(d.price)}`, 'buyPlace', { cls: 'pri wide', off: !d.canBuy || d.bank < d.price, wait: 'Signing...', icon: 'key' })}` : ''}
    ${d.role ? btn('Enter', 'enter', { cls: 'pri wide', icon: 'door-open' }) : ''}
    ${d.police && !d.sale ? btn('Force the door', 'breach', { cls: 'wide', icon: 'hammer' }) : ''}
    ${!d.sale && !d.role && !d.police ? '<p class="note">This door is locked.</p>' : ''}`;
};

/* ═══ the laptop: desktop, windows, taskbar ═══ */
/** What needs attention: [level, icon, text, page] */
function alerts() {
  const v = S.v, out = [], add = (l, i, t, p) => out.push([l, i, t, p]), used = v.dirtyTotal + v.clean, late = v.orders.filter((o) => o.ready <= nowS()).length;
  if (!v.power.ok) add('bad', 'bolt', 'Power tripped, every washer is on hold', 'assets');
  if (v.temp >= 55) add(v.temp >= 68 ? 'bad' : 'warn', 'temperature-high', `Room at ${v.temp.toFixed(1)} °C, the yield drops`, 'home');
  if (v.flagged && nowS() - v.flagged < 1800) add('bad', 'shield-halved', 'Police know about this address', 'facility');
  if (v.noise > CAT.rules.quiet) add('warn', 'volume-high', `${v.noise.toFixed(0)} dB, it can be heard outside`, 'facility');
  for (const e of v.equip) { if (e.broken) add('bad', 'triangle-exclamation', `${e.name}: fault, repair it`, 'assets'); else if (e.cond < 20) add('warn', 'wrench', `${e.name}: ${e.cond}% condition, needs a repair`, 'assets'); else if (e.forecast != null && e.forecast <= 4 && !e.busy) add('info', 'wrench', `${e.name}: ${plural(e.forecast, 'cycle', 'cycles')} until it locks out`, 'assets'); }
  for (const w of v.washers) if (w.batch && w.batch.done) add('info', 'soap', `${w.name}: empty the drum`, 'production');
  if (v.trayTotal) add('info', 'money-bill-wave', `${money(v.trayTotal)} to count at the packing table`, 'storage');
  if (v.room && used / v.room > 0.95) add('warn', 'vault', 'Storage is almost full', 'storage');
  if (late) add('info', 'truck', `${plural(late, 'shipment waits', 'shipments wait')} at the dock`, 'orders');
  if (v.contract && v.contract.due - nowS() < 1200) add('warn', 'clock', `${v.contract.label}: deadline is close`, 'storage');
  if (v.motion.length && nowS() - v.motion[0].at < 300) add('info', 'video', `Movement at the door, ${ago(v.motion[0].at)}`, 'facility');
  return out;
}
const LEVEL = { bad: 'red', warn: 'amber', info: 'mute' };
const alertRow = (a) => `<button class="al" data-do="go" data-x="${a[3] === 'orders' ? 'supply' : a[3]}" data-y="${a[3] === 'orders' ? 'orders' : ''}">${deskIcon(a[1], LEVEL[a[0]])}<span>${esc(a[2])}</span></button>`;
function badges() {
  const v = S.v, bad = v.equip.some((e) => e.broken || e.cond < 20);
  return { production: v.power.ok ? v.washers.filter((w) => w.batch && w.batch.done).length : '!', assets: bad ? '!' : 0, supply: v.orders.length, storage: v.contract ? 1 : 0, home: v.temp >= 55 ? '!' : 0, facility: v.noise > CAT.rules.quiet || (v.flagged && nowS() - v.flagged < 1800) ? '!' : 0 };
}
const STEP_APP = { supply: 'supply', fund: 'supply', order: 'supply', collect: 'supply', deposit: 'storage', wash: 'production', payout: 'storage' };
const appOf = (id) => APPS.find((a) => a[0] === id);
/** Getting started: what is done, the step that is on, what comes next */
function guideGadget() {
  const n = S.v.guide, all = CAT.guide || [];
  if (!n || !all.length || S.v.readOnly) return '';
  const from = clamp(n - 2, 0, Math.max(0, all.length - 4));
  return `<div class="gad start"><div class="row-b"><span class="lab">Getting started</span><b class="n teal-t">${n - 1} of ${all.length}</b></div>${all.slice(from, from + 4).map((x, i) => { const k = from + i + 1, go = STEP_APP[x.id]; return k === n ? `<div class="gstep on"><i>${k}</i><div><b>${esc(x.title)}</b><span>${esc(x.text)}</span>${go ? `<button class="btn sm pri" data-do="go" data-x="${go}" data-y="${x.id === 'collect' ? 'orders' : ''}">Open ${appOf(go)[1]}</button>` : ''}</div></div>` : `<div class="gstep ${k < n ? 'done' : ''}"><i>${k < n ? ic('check') : k}</i><b>${esc(x.title)}</b></div>`; }).join('')}</div>`;
}
const roleName = () => (CAT.roles[S.v.me.role] || { label: S.v.me.role === 'owner' ? 'Owner' : 'Guest' }).label;
function desk() {
  const v = S.v, A = alerts(), run = v.washers.filter((w) => w.batch && !w.batch.done).length, used = v.dirtyTotal + v.clean, guide = guideGadget();
  return desktopHtml({ badges: badges(), gadgets: `${guide}${clockGadget(esc(v.label), `Tier ${v.tier}, ${esc(v.shellLabel)}`)}
    <div class="gad">${gadgetRow('Washers running', `${run} / ${v.washers.length}`)}${gadgetRow('Power', v.power.ok ? `${v.power.draw} of ${v.power.supply} PU` : 'Tripped', v.power.ok ? '' : 'amber')}${gadgetRow('Room', `${v.temp.toFixed(1)} °C`, v.temp >= 55 ? 'amber' : '')}${gadgetRow('Storage used', pct(v.room ? used / v.room : 0))}${gadgetRow('Wallet', money(v.wallet), 'teal-t')}</div>
    <div class="gad list"><span class="lab">Alerts</span>${A.length ? A.slice(0, guide ? 3 : 7).map(alertRow).join('') : `<div class="al flat">${deskIcon('circle-check', 'teal-t')}<span>Everything is running as it should</span></div>`}</div>
    ${guide ? '' : `<div class="gad me"><span class="av">${initials(v.me.name)}</span><div><b>${esc(v.me.name)}</b><small>${esc(roleName())}</small></div>${v.readOnly ? chip('Read-only', 'warn', 'lock') : `<small class="fw">${esc((v.framework || '').toUpperCase())}</small>`}</div>`}` });
}
function task() {
  const v = S.v, A = alerts(), hot = A.some((a) => a[0] === 'bad');
  return taskbarHtml({ badges: badges(), page: S.page, tray: `<button class="tray" data-do="go" data-x="assets" data-tip="Power in use">${deskIcon('bolt', v.power.ok ? 'mute' : 'red')}<span class="n">${v.power.draw}/${v.power.supply} PU</span></button>
    <button class="tray" data-do="go" data-x="supply" data-tip="Facility wallet">${deskIcon('wallet', 'mute')}<span class="n">${money(v.wallet)}</span></button>
    <button class="tray" data-do="go" data-x="" data-tip="${A.length ? plural(A.length, 'alert', 'alerts') : 'No alerts'}">${deskIcon('bell', A.length ? (hot ? 'red' : 'amber') : 'mute')}${A.length ? `<span class="n">${A.length}</span>` : ''}</button>` });
}

/* what a page is for, what to do there, what the words mean */
const HELP = {
  home: ['The state of your facility on one page.', ['Keep the room below 55 °C and the power below its limit.', 'The table shows every washer, what is in it and how long it still runs.', 'Something red or yellow? The alerts on the desktop lead to the right page.'], [['PU', 'power units. Washers and coolers use them, generators make them'], ['Tier', 'the level of the facility. Raise it under Skills to unlock better machines']]],
  production: ['Plan and watch the washing.', ['Money is loaded by hand: stand at a washer and open its controls.', 'Save a shift preset with a method, a load and a detergent.', 'With Queued Loads unlocked, add a preset to the queue and the next load starts by itself.', 'Connect a drum of detergent for a better yield.'], [['Yield', 'how much clean money comes out of the dirty money'], ['On hold', 'the power tripped. The cycle goes on when it is back']]],
  storage: ['All the cash inside the facility.', ['Deposit dirty cash at a rack, cage or safe.', 'Wash it, count it at the packing table, then collect it here.', 'Contracts pay a fee on top: deliver clean cash before the deadline.'], [['Dyed and torn', 'bad notes. Screen them at the packing table'], ['Reputation', 'better contracts open up as it grows']]],
  assets: ['Every machine you own.', ['Move puts you into the room and lets you place the machine again.', 'Store packs it into a crate.', 'The clock shows its history and when it needs a repair. Repairs are done at the machine with a parts kit.'], [['Condition', 'below 20% a machine refuses to start']]],
  supply: ['Buy machines and supplies.', ['Put clean money into the facility wallet first.', 'Choose what you need and create a shipment.', 'When it is packed, collect it at the dock, or give the job to a runner under Orders.'], [['Wallet', 'pays for orders and upgrades of the facility'], ['Parts kit', 'one repair']]],
  skills: ['Permanent upgrades, from 8 to 15 in every branch.', ['Pick a branch, then unlock its upgrades one after the other.', 'Click any upgrade further on to see what it does and what the way there costs.', 'Everything is paid from the wallet.', 'Workshop and Complex in the Facility branch open the stronger machines.'], [['Equipment tier', 'which machines you may buy under Supply']]],
  team: ['Decide who works here.', ['The player has to be close by. Type the server ID, choose a role and press Add to team.', 'The pen changes role and permissions of a member.'], [['Runner', 'may collect shipments at the dock']]],
  activity: ['Who did what.', ['Filter for money or wash cycles.', 'The right side shows what came in and what went out.'], []],
  facility: ['Security and the building itself.', ['Watch the door through the camera.', 'Keep noise below the limit, or somebody calls the police.', 'The purge removes heat and evidence at once, but destroys part of the dirty cash.'], [['Evidence', 'what police find when they get in. It fades with time']]],
};
let helpSeen = null;
const seenHelp = () => { if (!helpSeen) { try { helpSeen = JSON.parse(localStorage.getItem('nzmw_help') || '{}'); } catch { helpSeen = {}; } } return helpSeen; };
const markHelp = (k) => { seenHelp()[k] = 1; try { localStorage.setItem('nzmw_help', JSON.stringify(helpSeen)); } catch { /* storage is off */ } };
const tipBar = (k) => (seenHelp()[k] || S.help ? '' : `<div class="tipbar">${deskIcon('lightbulb', 'teal-t')}<span class="grow">${HELP[k][0]}</span><button class="btn sm pri" data-do="help">Show me how</button><button class="btn sm" data-do="helpOk">Got it</button></div>`);
const helpPane = (k) => `<aside class="helppane"><header><b>${appOf(k)[1]}</b><button class="btn sm" data-do="help">Close help</button></header><div class="scroll"><p>${HELP[k][0]}</p><span class="lab">What to do</span><ol>${HELP[k][1].map((x) => `<li>${x}</li>`).join('')}</ol>${HELP[k][2].length ? `<span class="lab">Words</span><dl>${HELP[k][2].map((w) => `<dt>${w[0]}</dt><dd>${w[1]}</dd>`).join('')}</dl>` : ''}</div></aside>`;

function laptop() {
  const v = S.v, a = S.page && appOf(S.page);
  return `<div class="os">${desk()}${a ? `<section class="owin${S.pop ? ' pop' : ''}"><header class="o-head"><span class="ico">${ic(a[2])}</span><h1>${a[1]}</h1><div class="end"><span class="mute">${esc(v.label)}</span>${v.readOnly ? chip('Read-only', 'warn', 'lock') : ''}<button class="btn sm helpbtn${S.help ? ' on' : ''}" data-do="help">${ic('circle-question')}Help</button><button class="close" data-do="go" data-x="">Close</button></div></header>${tipBar(S.page)}<main class="page" id="page">${P[S.page]()}</main>${S.help ? helpPane(S.page) : ''}</section>` : ''}${task()}${modal()}</div>`;
}

/* ═══ frame of the registry ═══ */
function side() {
  const nav = (id, extra) => `<button class="${S.page === id ? 'on' : ''}" data-do="go" data-x="${id}">${ic(PAGES[id][1])}<span>${PAGES[id][0]}</span>${extra || ''}</button>`;
  return `<nav class="side"><div class="grp">Admin<em>2</em></div>${nav('registry', `<em>${S.v.list.length}</em>`)}${nav('create')}</nav>`;
}
function modal() {
  const m = S.modal;
  if (!m) return '';
  return `<div class="dim-bg"><div class="modal"><header><h3>${m.title}</h3></header><div class="pad">${m.body}</div><footer>${btn(m.no || 'Cancel', 'mClose')}${m.yes ? `<button class="btn ${m.tone || 'dan solid'}" data-do="mYes"${S.busy ? ' disabled' : ''}>${m.yes}</button>` : ''}</footer></div></div>`;
}

let lastHtml = '';
function draw_ops() {
  if (!S) return;
  const os = S.kind === 'laptop' || S.kind === 'ledger', big = os || S.kind === 'admin';
  const el = document.activeElement, focus = el && el.id && $ops.contains(el) ? [el.id, el.selectionStart, el.selectionEnd] : null;
  const scrolls = [...$ops.querySelectorAll('.scroll')].map((x) => x.scrollTop);
  const page = S.page, keep = S.drawn === page + (S.f.tab || '') + (S.f.cat || '');
  const html = S.away ? `<div class="cam"><div class="cam-top">${chip('Door camera', '', 'video')}<span>${new Date(nowS() * 1000).toLocaleTimeString()}</span></div>${btn('Back to the laptop', 'camOff', { cls: 'pri' })}</div>`
    : os ? laptop() : big ? `<div class="win app"><header class="w-head"><span class="mark"></span><h1>${PAGES[page][0]}</h1>${S.v.version ? `<span class="ver">v${esc(S.v.version)}</span>` : ''}<button class="close" data-do="close">Close</button></header><div class="w-body">${side()}<main class="page" id="page">${P[page]()}</main></div>${modal()}</div>`
      : `<div class="win small"><header class="w-head"><span class="mark"></span><h1>${{ washer: 'Washer', storage: 'Storage', table: 'Packing', door: 'Facility' }[S.kind]}</h1><button class="close" data-do="close">Close</button></header><main class="page">${W[S.kind]()}</main>${modal()}</div>`;
  if (html === lastHtml && $ops.firstChild) return;
  lastHtml = html;
  $ops.innerHTML = html;
  S.pop = false;
  $ops.className = `on${os ? ' desk-on' : big ? '' : ' aside'}${S.away ? ' away' : ''}`;
  $ops.firstChild.classList.toggle('still', !!S.shown);
  S.shown = true;
  if (keep) [...$ops.querySelectorAll('.scroll')].forEach((x, i) => { if (scrolls[i]) x.scrollTop = scrolls[i]; });
  S.drawn = page + (S.f.tab || '') + (S.f.cat || '');
  if (focus) { const f = $(focus[0]); if (f) { f.focus({ preventScroll: true }); if (f.setSelectionRange && f.tagName === 'INPUT') f.setSelectionRange(focus[1], focus[2]); } }
}

ON.ops = (m) => {
  const v = m.data;
  syncClock(v.now);
  S = { kind: m.kind, v, page: m.kind === 'admin' ? (v.create ? 'create' : 'registry') : null, f: {}, cart: {} };
  if (m.kind === 'washer') { S.f.method = v.methods[0].id; S.f.load = String(clamp(Math.min(v.methods[0].max, v.input), v.min, v.methods[0].max)); }
  if (m.kind === 'storage') setMax();
  lastHtml = '';
  draw_ops();
};
ON.opsPush = (m) => { if (!S || (S.kind !== 'laptop' && S.kind !== 'ledger')) return; const seated = S.v.seated; syncClock(m.data.now); S.v = m.data; S.v.seated = seated; draw_ops(); };
ON.opsClose = () => { S = null; lastHtml = ''; $ops.innerHTML = ''; $ops.className = ''; };
function setMax() {
  const d = S.v, tab = S.f.stab || d.tab || (d.clean > 0 ? 'collect' : 'deposit'), src = d.sources.find((x) => x.key === S.f.src) || d.sources[0];
  S.f.amt = String(tab === 'deposit' ? Math.min(src ? src.total : 0, Math.max(0, d.room - d.used)) : tab === 'withdraw' ? d.dirtyTotal : d.clean);
}

/* ═══ actions ═══ */
async function ask(act, name, args, o = {}) {
  if (!S || S.busy) return null;
  const mine = S;
  S.busy = act; draw_ops();
  const r = await post('ops:call', { name, args: args || {} });
  if (S !== mine) return null;
  S.busy = null;
  if (!r || !r.ok) { fail(r); draw_ops(); return null; }
  if (o.done) toast(Object.assign({ type: 'success' }, typeof o.done === 'function' ? o.done(r.data || {}) : o.done));
  if (o.after) o.after(r.data || {});
  draw_ops();
  return r.data == null ? true : r.data;
}
const sure = (title, body, yes, run) => { S.modal = { title, body: `<p class="lead">${body}</p>`, yes, run }; draw_ops(); };
const equipOf = (id) => S.v.equip.find((e) => e.id === Number(id));
const washerOf = (id) => S.v.washers.find((e) => e.id === Number(id));

const DO = {
  close: () => { post('ops:close'); if (window.Mock) ON.opsClose(); },
  go: (x, y) => { S.pop = !!x && S.page !== x; S.page = x || null; S.help = false; if (x === 'supply') { S.f.tab = y === 'orders' ? 'orders' : 'equipment'; S.f.cat = y && y !== 'orders' ? y : 'all'; } if (x === 'skills' && y) S.f.skill = y; if (S.kind === 'laptop' && x) post('ops:call', { name: 'page', args: { page: x } }); draw_ops(); },
  help: () => { S.help = !S.help; markHelp(S.page); draw_ops(); }, helpOk: () => { markHelp(S.page); draw_ops(); },
  fill: (x, y) => { S.f[x] = String(y); draw_ops(); },
  mClose: () => { S.modal = null; draw_ops(); },
  mYes: async () => { const run = S.modal.run; S.modal = null; await run(); draw_ops(); },
  tab: (x) => { S.f.tab = x; draw_ops(); }, cat: (x) => { S.f.cat = x; draw_ops(); }, more: (x) => { S.f.more = S.f.more === x ? null : x; draw_ops(); },
  log: (x) => { S.f.log = x; draw_ops(); }, skill: (x) => { S.f.skill = x; S.f.node = null; draw_ops(); }, node: (x) => { S.f.node = x; draw_ops(); },
  stab: (x) => { S.f.stab = x; setMax(); draw_ops(); },
  qty: (x, y) => { const n = Number(y), d = CAT.supplies[x], cap = Math.min(6, d && d.max ? d.max - (S.v.fittings[x] || 0) : 6); S.cart[x] = n === 0 ? 0 : clamp((S.cart[x] || 0) + n, 0, cap); if (!S.cart[x]) delete S.cart[x]; draw_ops(); },
  fund: () => ask('fund', 'wallet:add', { amount: amount('add') }, { done: { title: 'Wallet funded', message: `${money(amount('add'))} added to the facility wallet.` }, after: (r) => { S.v.wallet = r.wallet ?? S.v.wallet; } }),
  order: () => ask('order', 'order:create', { lines: S.cart }, { done: (r) => ({ title: 'Shipment created', message: r.instant ? 'Everything was delivered.' : 'Track it under Orders until it is ready at the dock.' }), after: () => { S.cart = {}; S.f.tab = 'orders'; } }),
  assign: (x) => ask('assign', 'order:assign', { id: Number(x), cid: S.f['run' + x] || null }, { done: { title: '', message: 'Pickup assigned.' } }),
  route: () => local('dock'),
  cancelOrder: (x) => sure('Cancel the order?', 'The wallet gets 80% of the price back.', 'Cancel order', () => ask('cancelOrder', 'order:cancel', { id: Number(x) }, { done: (r) => ({ title: 'Order cancelled', message: `${money(r.back)} refunded.` }) })),
  toggle: (x, y) => ask('toggle' + x, 'toggle', { id: Number(x), on: y === '1' }),
  abort: (x) => sure('Cancel this batch?', `${esc(washerOf(x).name)} stops. 90% of the dirty cash goes back into the storage.`, 'Cancel batch', () => ask('abort', 'washer:abort', { id: Number(x) })),
  recipeAdd: () => ask('recipeAdd', 'recipe:save', { name: S.f.r_name, method: S.f.r_method, split: amount('r_split'), detergent: S.f.r_det || null }, { done: { title: '', message: 'Preset saved.' }, after: () => { S.f.r_name = ''; } }),
  recipeDel: (x) => ask('recipeDel', 'recipe:delete', { id: x }),
  queueAdd: () => ask('queueAdd', 'queue:add', { id: Number(S.f.q_id), recipe: S.f.q_rec || (S.v.recipes[0] || {}).id }, { done: { title: '', message: 'Added to the queue.' } }),
  queueClear: (x) => ask('queueClear', 'queue:clear', { id: Number(x) }),
  plumb: (x) => ask('plumb', 'washer:plumb', { id: Number(S.f.p_id), kind: x }, { done: { title: '', message: `${CAT.supplies[x].label} connected.` } }),
  accept: (x) => ask('accept', 'contract:accept', { n: Number(x) }, { done: { title: 'Contract accepted', message: 'Deliver the clean cash before the deadline.' } }),
  deliver: () => ask('deliver', 'contract:deliver', {}, { done: (r) => ({ title: r.paid ? 'Contract paid' : 'Delivered', message: r.paid ? `${money(r.paid)} is in the wallet.` : `${money(r.delivered)} handed over.` }) }),
  dropContract: () => sure('Drop the contract?', 'What you delivered comes back without the fee. You lose reputation.', 'Drop contract', () => ask('dropContract', 'contract:drop')),
  move: (x) => local('move', { id: Number(x) }), stow: (x) => local('stow', { id: Number(x) }),
  scrap: (x) => { const e = equipOf(x); sure('Sell this machine?', `${esc(e.name)} is at ${e.cond}% condition. The wallet gets ${money(e.refund)}.`, `Sell for ${money(e.refund)}`, () => ask('scrap', 'scrap', { id: Number(x) }, { done: (r) => ({ title: 'Machine sold', message: `${money(r.paid)} added to the wallet.` }) })); },
  history: (x) => {
    const e = equipOf(x), h = e.hist || { cycles: 0, money: 0, faults: 0, swaps: [] };
    S.modal = { title: esc(e.name), no: 'Done', body: `<div class="two">${tile('Lifetime cycles', num(h.cycles), `${money(h.money)} washed`)}${tile('Faults', num(h.faults), `${e.cond}% condition now`)}</div>${e.forecast != null ? `<div class="alert ${e.forecast > 8 ? 'calm' : ''}">${ic(e.forecast > 8 ? 'gauge-high' : 'exclamation')}About ${plural(e.forecast, 'cycle', 'cycles')} until it locks out at 20%</div>` : ''}<span class="lab">Motor swaps</span>${(h.swaps || []).length ? h.swaps.map((s) => kv(`${esc(s.by)} · to ${s.cond}%`, ago(s.at))).join('') : '<p class="note">Still on the first motor</p>'}` };
    draw_ops();
  },
  unlock: (x) => ask('unlock', 'skill:unlock', { id: x }, { done: (r) => ({ title: 'Upgrade unlocked', message: r.name }), after: () => { S.f.node = null; } }),
  perm: (x) => { if (S.perms.has(x)) S.perms.delete(x); else S.perms.add(x); draw_ops(); },
  addMember: () => ask('addMember', 'team:add', { target: amount('t_id'), role: S.f.t_role, perms: [...S.perms] }, { done: { title: '', message: 'Added to the team.' }, after: () => { S.f.t_id = ''; } }),
  editMember: (x) => { const m = S.v.members.find((k) => k.cid === x); S.edit = { cid: x, role: m.role, perms: new Set(m.perms) }; memberModal(); },
  eRole: (x) => { S.edit.role = x; S.edit.perms = new Set(CAT.roles[x].perms); memberModal(); },
  ePerm: (x) => { const p = S.edit.perms; if (p.has(x)) p.delete(x); else p.add(x); memberModal(); },
  kick: (x) => { const m = S.v.members.find((k) => k.cid === x); sure('Remove from the team?', `${esc(m.name)} loses all access and is put outside.`, 'Remove member', () => ask('kick', 'team:remove', { cid: x })); },
  camera: async () => { if (await local('camera', { on: true })) { S.away = true; draw_ops(); } },
  camOff: async () => { S.away = false; await local('camera', { on: false }); draw_ops(); },
  purge: () => sure('Emergency purge?', 'Clears heat and evidence at once. Every running load is dumped and 35% of all dirty cash is destroyed.', 'Purge now', () => ask('purge', 'purge', {}, { done: (r) => ({ title: 'Purge complete', message: `${money(r.lost)} of dirty cash was destroyed.`, type: 'warning' }) })),
  takeOut: () => { S.f.take = String(S.v.wallet); S.modal = { title: 'Take from the wallet', body: field('take', 'Amount', { pre: '$', note: `Up to ${money(S.v.wallet)}` }), yes: 'Take money', tone: 'pri', run: () => ask('takeOut', 'wallet:take', { amount: amount('take') }, { done: { title: '', message: 'Moved to your bank account.' } }) }; draw_ops(); },
  ledger: () => ask('ledger', 'ledger:issue', {}, { done: { title: 'Ledger issued', message: 'It opens these pages read-only, anywhere.' } }),
  sellFacility: () => sure('Sell this facility?', 'Everything inside is sold with it. You get back part of the price, the wallet, the clean cash and what the machines are worth. Dirty cash is lost.', 'Sell facility', () => ask('sellFacility', 'facility:sell', {}, { done: (r) => ({ title: 'Facility sold', message: `${money(r.paid)} paid to your bank.` }) })),
  /* at the machines */
  wPlumb: (x) => ask('wPlumb', 'washer:plumb', { id: S.v.id, kind: x }, { after: reloadWasher }),
  wStart: () => ask('wStart', 'washer:start', { id: S.v.id, method: S.f.method, amount: amount('load') }, { done: (r) => ({ title: 'Cycle started', message: `${money(r.expect)} expected.` }), after: () => DO.close() }),
  transfer: () => {
    const tab = S.f.stab, src = S.v.sources.find((x) => x.key === S.f.src) || S.v.sources[0];
    return ask('transfer', `store:${tab}`, { amount: amount('amt'), source: src && src.key }, {
      done: (r) => ({ title: { deposit: 'Cash deposited', withdraw: 'Cash withdrawn', collect: 'Clean cash collected' }[tab], message: money(r.amount) + (r.dyed || r.torn ? ` · ${money(r.dyed)} dyed, ${money(r.torn)} torn` : '') }),
      after: async () => { const r = await post('ops:call', { name: 'store:open', args: {} }); if (S && r && r.ok) { S.v = r.data; setMax(); draw_ops(); } },
    });
  },
  jCount: () => local('count', { id: S.v.id }), jScreen: () => local('screen'), jWrap: (x) => local('wrap', { size: Number(x) }),
  enter: () => local('enter', { id: S.v.id }), breach: () => local('breach', { id: S.v.id }),
  buyPlace: () => ask('buyPlace', 'buyFacility', { id: S.v.id }, { done: { title: 'Facility bought', message: 'The laptop is in your inventory. Go inside and set it on the desk.' }, after: () => local('enter', { id: S.v.id }) }),
  /* registry */
  fid: (x) => { const f = S.v.list.find((k) => k.id === Number(x)); Object.assign(S.f, { fid: f.id, a_label: f.label, a_price: String(f.price), a_shell: f.shell, a_owner: '', a_money: '' }); draw_ops(); },
  aSave: () => admin('admin:update', { label: S.f.a_label, price: amount('a_price'), shell: S.f.a_shell }, 'Saved.'),
  aMove: async () => { const r = await local('pick'); if (r) admin('admin:entrance', { entrance: r }, 'Entrance moved.'); },
  aTp: () => local('teleport', { id: S.f.fid }),
  aOwner: () => admin('admin:owner', { target: amount('a_owner') }, 'Owner set.'), aMoney: () => admin('admin:money', { amount: amount('a_money') }, 'Added to the wallet.'), aFinish: () => admin('admin:finish', {}, 'All timers finished.'),
  aReset: () => sure('Reset this facility?', 'Owner, team, machines, wallet and cash are wiped. This can not be undone.', 'Reset facility', () => admin('admin:reset', {}, 'Facility reset.')),
  aDelete: () => sure('Delete this facility?', 'It disappears from the map with everything inside. This can not be undone.', 'Delete facility', () => admin('admin:delete', {}, 'Facility deleted.')),
  cHere: async () => { S.f.c_at = (await local('coords')) || S.f.c_at; draw_ops(); }, cPick: async () => { const r = await local('pick'); if (S && r) S.f.c_at = r; draw_ops(); },
  cCreate: () => ask('cCreate', 'admin:create', { label: S.f.c_label, shell: S.f.c_shell, price: amount('c_price'), entrance: S.f.c_at }, { done: { title: 'Facility created', message: 'It is for sale now.' }, after: (r) => { S.v = Object.assign(S.v, r); S.page = 'registry'; S.f = {}; } }),
};
const admin = (name, args, msg) => ask(name, name, Object.assign({ id: S.f.fid }, args), { done: { title: '', message: msg }, after: (r) => { Object.assign(S.v, r); } });
async function reloadWasher() { const r = await post('ops:call', { name: 'washer:open', args: { id: S.v.id } }); if (S && r && r.ok) { S.v = r.data; draw_ops(); } }
function memberModal() {
  const e = S.edit, roles = CAT.roleOrder.filter((r) => r !== 'manager' || S.v.isOwner);
  S.modal = { title: esc((S.v.members.find((m) => m.cid === e.cid) || {}).name), tone: 'pri', yes: 'Save', run: () => ask('team', 'team:set', { cid: e.cid, role: e.role, perms: [...e.perms] }, { done: { title: '', message: 'Permissions saved.' } }),
    body: `<div class="tabs s">${roles.map((r) => `<button class="${e.role === r ? 'on' : ''}" data-do="eRole" data-x="${r}">${CAT.roles[r].label}</button>`).join('')}</div><div class="checks">${CAT.perms.map((p) => `<button class="${e.perms.has(p.id) ? 'on' : ''}" data-do="ePerm" data-x="${p.id}"><i>${ic('check')}</i>${p.label}</button>`).join('')}</div>` };
  draw_ops();
}

$ops.addEventListener('click', (e) => { const el = e.target.closest('[data-do]'); if (!el || !S || el.disabled) return; const fn = DO[el.dataset.do]; if (fn) fn(el.dataset.x, el.dataset.y); });
$ops.addEventListener('input', (e) => {
  const k = e.target.dataset && e.target.dataset.f;
  if (!k || !S) return;
  S.f[k] = e.target.value;
  if (k === 't_role') S.perms = new Set(CAT.roles[S.f.t_role].perms);
  if (k === 'src') setMax();
  if (k === 'method') { const m = S.v.methods.find((x) => x.id === S.f.method); S.f.load = String(clamp(Math.min(m.max, S.v.input), S.v.min, m.max)); }
  draw_ops();
});
document.addEventListener('keydown', (e) => {
  if (!S || e.key !== 'Escape') return;
  e.preventDefault();
  if (S.modal) return DO.mClose();
  if (S.away) return DO.camOff();
  if (S.help) return DO.help();
  DO.close();
});
