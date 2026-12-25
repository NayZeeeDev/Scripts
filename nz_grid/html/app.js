/* nz_grid UI. Plain JavaScript: state -> HTML strings, one delegated click handler.
   The page never decides anything: it shows what the server sent and asks it to do things. */
(() => {
'use strict';
const RES = typeof GetParentResourceName === 'function' ? GetParentResourceName() : 'nz_grid';
const $ = (id) => document.getElementById(id);
const root = $('root'), benchEl = $('bench'), modalEl = $('modal'), toastEl = $('toasts');

let D = null;                 // names and prices from the catalogue (sent once)
let page = null;              // entrance | laptop | admin
let snap = null;              // facility snapshot (laptop)
let skew = 0;                 // server clock minus local clock, seconds
let still = false;            // skip the opening animation on re-render
const ui = {
  app: 'planner', slot: 'rack', build: { gpus: {}, profile: 'balanced' }, plan: null,
  basket: { items: {}, kits: {} }, mcat: 'all', sState: 'all', sCat: 'all', sText: '', rig: null, sell: {}, ftab: 'crew',
  invite: { target: '', perms: { build: true, rigs: true, storage: true, sell: false, power: false } }, busy: false,
};
const admin = { list: [], sel: null, form: null, text: '', target: '' };
let entrance = null, bench = null, benchSlot = null, benchStep = null, auto = true;

// ── helpers ───────────────────────────────────────────────────────────────
const esc = (s) => String(s ?? '').replace(/[&<>"']/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));
const n0 = (v) => Math.round(v || 0).toLocaleString('en-US');
const nf = (v, d) => (+v || 0).toLocaleString('en-US', { minimumFractionDigits: d, maximumFractionDigits: d });
const usd = (v) => '$' + n0(v);
const usdc = (v) => '$' + nf(v, v < 10 ? 3 : 2);
const ic = (n, c = '') => `<i class="fa-solid fa-${n} ${c}"></i>`;
const cat = (id) => D.categories.find((c) => c.id === id);
const pic = (item, c = 'pic') => `<img class="${c}" src="img/${item}.png" alt="">`;
const now = () => Date.now() / 1000 + skew;
const clamp = (v, a, b) => Math.max(a, Math.min(b, v));
const obj = (v) => (Array.isArray(v) || !v ? {} : v); // an empty Lua table arrives as []
function dur(s) {
  s = Math.max(0, Math.floor(s));
  const h = Math.floor(s / 3600), m = Math.floor(s / 60) % 60, x = s % 60;
  return h ? `${h}h ${String(m).padStart(2, '0')}m` : `${m}:${String(x).padStart(2, '0')}`;
}
const condCls = (v) => (v < 20 ? 'bad' : v < 60 ? 'warn' : '');
const bar = (v, c = '') => `<div class="bar"><i class="${c}" style="width:${clamp(v, 0, 100)}%"></i></div>`;
const chip = (t, c = '') => `<span class="chip ${c}">${t}</span>`;
const empty = (icon, text) => `<div class="empty">${ic(icon)}<span>${text}</span></div>`;

async function post(name, data) {
  if (window.MOCK) return window.MOCK(name, data || {});
  try {
    const r = await fetch(`https://${RES}/${name}`, { method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify(data || {}) });
    return await r.json();
  } catch { return { ok: false, err: 'No answer' }; }
}

/** Sends a request to the server; shows the reason when it is refused. */
async function ask(name, args, done) {
  if (ui.busy) return null;
  ui.busy = true;
  const r = await post('request', { name, args: args || {} });
  ui.busy = false;
  if (!r || !r.ok) { toast({ kind: 'error', msg: (r && r.err) || 'Not possible right now' }); return null; }
  if (done) toast({ kind: 'success', msg: typeof done === 'function' ? done(r.data) : done });
  return r.data ?? true;
}

// ── notifications ─────────────────────────────────────────────────────────
const ICON = { info: 'info', success: 'check', warning: 'exclamation', error: 'xmark' };
function toast({ kind = 'info', title, msg, life = 5000, icon }) {
  if (!ICON[kind]) kind = 'info';
  const t = document.createElement('div');
  t.className = 'toast ' + kind;
  t.style.setProperty('--life', life + 'ms');
  t.innerHTML = `<span class="ic">${ic(icon || ICON[kind])}</span><div class="tx">${title ? `<div class="t">${esc(title)}</div>${msg ? `<div class="m">${esc(msg)}</div>` : ''}` : `<div class="m solo">${esc(msg)}</div>`}</div><span class="life"></span>`;
  toastEl.append(t);
  while (toastEl.children.length > 5) toastEl.firstChild.remove();
  setTimeout(() => { t.classList.add('out'); setTimeout(() => t.remove(), 220); }, life);
}

// ── modal ─────────────────────────────────────────────────────────────────
let modalYes = null;
function confirmBox({ title, text, yes, danger = true, run }) {
  modalYes = run;
  modalEl.innerHTML = `<div class="box"><h2>${title}</h2><p class="sub">${text}</p><div class="row" style="justify-content:flex-end"><button class="btn" data-act="modal-no">Cancel</button><button class="btn ${danger ? 'dan' : 'pri'}" data-act="modal-yes">${yes}</button></div></div>`;
}
function closeModal() { modalEl.innerHTML = ''; modalYes = null; }

// ── shell of the windows ──────────────────────────────────────────────────
const ticks = '<i class="tick a"></i><i class="tick b"></i><i class="tick c"></i><i class="tick d"></i>';
const head = (title, extra = '', ver = true) => `<header class="top"><span class="mark"></span><h1 class="cut">${title}</h1><div class="end">${extra}${ver ? `<span class="ver">v${esc(D.version)}</span>` : ''}<button class="pill-close" data-act="close">Close</button></div></header>`;
const APPS = [
  ['planner', 'Build Planner', 'Build your grid', 'object-group'], ['market', 'Market', 'Hardware market', 'cart-shopping'], ['storage', 'Storage', 'Storage', 'boxes-stacked'],
  ['rigs', 'Rig Control', 'Rig control', 'server'], ['power', 'Power', 'Power control', 'bolt'], null, ['wallet', 'Wallet', 'Coin wallet', 'coins'], ['facility', 'Facility', 'Facility', 'warehouse'],
];

function keepFocus(el, draw) {
  const f = document.activeElement, key = f && f.dataset && f.dataset.key;
  const sel = key && f.type !== 'number' ? [f.selectionStart, f.selectionEnd] : null, val = key ? f.value : null;
  const tops = {};
  el.querySelectorAll('[data-scroll]').forEach((s) => { tops[s.dataset.scroll] = s.scrollTop; });
  draw();
  el.querySelectorAll('[data-scroll]').forEach((s) => { if (tops[s.dataset.scroll]) s.scrollTop = tops[s.dataset.scroll]; });
  if (key) {
    const e = el.querySelector(`[data-key="${CSS.escape(key)}"]`);
    if (e) { if (e.tagName === 'INPUT') e.value = val; e.focus(); if (sel) try { e.setSelectionRange(sel[0], sel[1]); } catch { /* number inputs */ } }
  }
}

function render(anim) {
  if (!page) { root.innerHTML = ''; return; }
  keepFocus(root, () => {
    if (page === 'laptop') {
      const a = APPS.find((x) => x && x[0] === ui.app);
      root.innerHTML = `<div class="screen ${still ? 'still' : ''}">${ticks}${head(a[2])}<main class="body ${anim ? 'enter' : ''}">${VIEW[ui.app]()}</main>${dock()}</div>${keys([['Esc', 'Close']])}`;
    } else if (page === 'entrance') root.innerHTML = entranceView();
    else if (page === 'admin') root.innerHTML = adminView();
  });
  still = true;
  tick();
}
const keys = (list) => `<div class="keys">${list.map(([k, t, m]) => `<span><kbd class="${m ? 'main' : ''}">${k}</kbd>${t}</span>`).join('')}</div>`;

function dock() {
  const running = snap.rigs.filter((r) => r.running).length, faults = snap.rigs.filter((r) => r.fault).length;
  const badge = { market: basketCount(), rigs: faults || running, storage: 0, power: snap.power.tripped || snap.power.disconnected ? '!' : 0 };
  return `<nav class="dock">${APPS.map((a) => (a ? `<button class="${ui.app === a[0] ? 'on' : ''}" data-act="app" data-v="${a[0]}">${ic(a[3])}${a[1]}${badge[a[0]] ? `<em class="${a[0] === 'power' || (a[0] === 'rigs' && faults) ? 'hot' : ''}">${badge[a[0]]}</em>` : ''}</button>` : '<hr>')).join('')}</nav>`;
}

// ── part facts ────────────────────────────────────────────────────────────
function facts(id) {
  const d = D.items[id];
  switch (d.cat) {
    case 'rack': return `${d.slots} card slots, stackable`;
    case 'generator': return `+${d.kw} kW supply`;
    case 'mobo': case 'cpu': case 'ram': return `Drives up to ${d.maxGpus} cards, ${d.watts} W`;
    case 'm2': return d.sync > 1 ? `+${nf((d.sync - 1) * 100, 1)}% hashrate, ${d.watts} W` : `Standard sync, ${d.watts} W`;
    case 'psu': return `${n0(d.supply)} W for one rack`;
    case 'cooling': return `Removes ${d.cool} kW of heat, ${d.watts} W`;
    case 'gpu': return `${d.watts} W, best on ${D.coinOrder.reduce((a, b) => (d.hash[b] > d.hash[a] ? b : a))} with ${Math.max(...Object.values(d.hash))} MH/s`;
    case 'storage': return `+${d.space} component spaces`;
    default: return '';
  }
}
const locked = (id) => D.items[id].tier > snap.facility.tier;

// ── a) planner ────────────────────────────────────────────────────────────
const PLAN = ['rack', 'generator', 'mobo', 'cpu', 'ram', 'm2', 'psu', 'cooling', 'gpu'];
const gpuCount = () => Object.values(ui.build.gpus).reduce((a, b) => a + b, 0);
const slotCap = () => (ui.build.rack ? D.items[ui.build.rack].slots : 10);
let planSeq = 0;
async function project() {
  const seq = ++planSeq, p = snap.power;
  const prices = {};
  for (const c of D.coinOrder) prices[c] = snap.prices[c].price;
  const r = await post('project', { build: ui.build, prices, now: { load: p.load, capacity: p.capacity, cooling: p.cooling, network: snap.network, shell: snap.facility.shell } });
  if (seq !== planSeq || !r || !r.coins) return;
  r.issues = Array.isArray(r.issues) ? r.issues : [];
  ui.plan = r;
  if (page === 'laptop' && ui.app === 'planner') render();
}
function planner() {
  const b = ui.build, cap = slotCap(), used = gpuCount(), sel = ui.slot, pl = ui.plan;
  const left = PLAN.map((c) => {
    const id = c === 'gpu' ? null : b[c], k = cat(c), has = c === 'gpu' ? used : id;
    return `<button class="slot ${sel === c ? 'on' : ''}" data-act="plan-slot" data-v="${c}"><span class="tile ${has ? '' : 'off'}">${ic(k.icon)}</span><span class="grow"><span class="lab">${k.label}</span><b class="cut ${has ? '' : 'mute'}">${c === 'gpu' ? (used ? `${used} card${used > 1 ? 's' : ''} selected` : 'Choose cards') : id ? esc(D.items[id].label) : c === 'generator' ? 'Optional' : 'Choose part'}</b></span>${c === 'gpu' ? chip(`${used} / ${cap}`, used > cap ? 'r' : used ? 't' : '') : id ? `<span class="teal">${ic('check')}</span>` : ''}</button>`;
  }).join('');
  const parts = D.order.filter((i) => D.items[i].cat === sel).map((i) => {
    const d = D.items[i], q = b.gpus[i] || 0, on = sel === 'gpu' ? q > 0 : b[sel] === i, no = locked(i);
    const ctrl = sel === 'gpu'
      ? `<span class="step"><button data-act="gpu" data-v="${i}" data-n="-1" ${q ? '' : 'disabled'}>${ic('minus')}</button><b>${q}</b><button data-act="gpu" data-v="${i}" data-n="1" ${no || used >= cap ? 'disabled' : ''}>${ic('plus')}</button></span>`
      : no ? '' : `<span class="btn sm ${on ? 'pri' : ''}">${on ? 'Selected' : 'Select'}</span>`;
    return `<${sel === 'gpu' ? 'div' : 'button'} class="part ${on ? 'on' : ''} ${no ? 'no' : ''}" ${sel === 'gpu' || no ? '' : `data-act="plan-pick" data-v="${i}"`}>${no ? chip(ic('lock') + `Tier ${d.tier}`, 'w') : ''}<img src="img/${i}.png" alt=""><h3>${esc(d.label)}</h3><div class="spec">${facts(i)}</div><div class="foot"><b>${usd(d.price)}</b>${ctrl}</div>${sel === 'gpu' && !no ? `<button class="btn sm wide" style="margin-top:calc(8 * var(--u))" data-act="gpu-fill" data-v="${i}" ${used >= cap ? 'disabled' : ''}>Fill free slots</button>` : ''}</${sel === 'gpu' ? 'div' : 'button'}>`;
  }).join('');
  const lp = pl ? (pl.load / Math.max(0.01, pl.capacity)) * 100 : 0;
  const top = pl ? Math.max(1, ...pl.coins.map((c) => c.hash)) : 1;
  const right = !pl ? empty('gauge', 'Calculating') : `
    <div class="card pad col">
      <div class="meter"><div class="row"><span class="lab">Facility load</span><b class="${lp > 100 ? 'red' : ''}">${nf(pl.load, 1)} <span class="mute">of ${nf(pl.capacity, 1)} kW</span></b></div>${bar(lp, lp > 100 ? 'bad' : lp > 85 ? 'warn' : '')}</div>
      <div class="meter"><div class="row"><span class="lab">Rack supply</span><b class="${pl.watts > pl.supply && pl.supply ? 'red' : ''}">${n0(pl.watts)} <span class="mute">of ${n0(pl.supply)} W</span></b></div>${bar(pl.supply ? (pl.watts / pl.supply) * 100 : 0, pl.watts > pl.supply ? 'bad' : '')}</div>
      <div class="meter"><div class="row"><span class="lab">Room temperature</span><b class="${pl.temp >= D.sim.fault ? 'red' : pl.temp >= D.sim.warn ? 'amber' : ''}">${nf(pl.temp, 1)} °C</b></div>${bar(((pl.temp - 15) / (D.sim.fault - 15)) * 100, pl.temp >= D.sim.fault ? 'bad' : pl.temp >= D.sim.warn ? 'warn' : '')}</div>
      <div class="seg">${D.profileOrder.map((p) => `<button class="${b.profile === p ? 'on' : ''}" data-act="plan-profile" data-v="${p}">${D.profiles[p].label}</button>`).join('')}</div>
    </div>
    <div class="card pad"><div class="row" style="justify-content:space-between"><span class="lab">Output per coin</span><span class="lab">MH/s</span></div>
      ${pl.coins.map((c) => `<div class="coin ${pl.best === c.id ? 'best' : ''}"><span class="tk">${c.id}</span><div class="grow"><div class="row" style="justify-content:space-between;margin-bottom:calc(5 * var(--u))"><span class="row" style="gap:calc(7 * var(--u))">${esc(c.name)}${pl.best === c.id ? chip('Best', 't') : ''}</span><span class="mute">${usd(c.value)} / h</span></div>${bar((c.hash / top) * 100, '')}</div><b style="min-width:calc(56 * var(--u));text-align:right">${nf(c.hash, 1)}</b></div>`).join('')}</div>
    <div class="card pad grow scroll" data-scroll="issues">${pl.issues.length ? pl.issues.map((i) => `<div class="issue">${ic(i.level === 'info' ? 'circle-info' : 'triangle-exclamation', i.level === 'bad' ? 'red' : i.level === 'warn' ? 'amber' : 'mute')}<span>${esc(i.text)}</span></div>`).join('') : `<div class="issue">${ic('circle-check', 'teal')}<span>Every part fits together. Ready to order.</span></div>`}</div>
    <div class="card pad row"><div class="grow"><span class="lab">Total</span><b style="display:block;font-size:calc(21 * var(--u))">${usd(pl.cost)}</b></div><button class="btn sq" data-act="plan-clear" title="Clear" ${pl.cost ? '' : 'disabled'}>${ic('rotate-left')}</button><button class="btn pri" data-act="plan-send" ${pl.cost ? '' : 'disabled'}>${ic('cart-plus')}Send to basket</button></div>`;
  return `<div class="split" style="grid-template-columns:calc(330 * var(--u)) minmax(0,1fr) calc(400 * var(--u))">
    <div class="card scroll" data-scroll="slots">${left}</div>
    <div class="card col" style="gap:0"><header><span class="lab">${cat(sel).label}</span><span class="r mute">${sel === 'gpu' ? 'Mix any models up to the slots of the rack' : ''}</span></header><div class="parts scroll grow" data-scroll="parts-${sel}">${parts}</div></div>
    <div class="col">${right}</div></div>`;
}

// ── b) market ─────────────────────────────────────────────────────────────
const basketCount = () => { let n = 0; for (const q of Object.values(ui.basket.items)) n += q; for (const [k, q] of Object.entries(ui.basket.kits)) n += q * Object.values(D.kits.find((x) => x.id === k).items).reduce((a, b) => a + b, 0); return n; };
const basketTotal = () => { let n = 0; for (const [i, q] of Object.entries(ui.basket.items)) n += q * D.items[i].price; for (const [k, q] of Object.entries(ui.basket.kits)) n += q * D.kits.find((x) => x.id === k).price; return n; };
function basketAdd(kind, id, n) {
  const m = ui.basket[kind], v = clamp((m[id] || 0) + n, 0, kind === 'kits' ? 5 : 30);
  if (v) m[id] = v; else delete m[id];
}
function market() {
  const can = snap.perms.storage, cnt = basketCount(), del = D.delivery, wait = Math.min(del.maxSeconds, del.baseSeconds + cnt * del.perItemSeconds), free = snap.capacity - snap.used;
  const q = (kind, id) => { const v = ui.basket[kind][id] || 0; return v ? `<span class="step"><button data-act="basket" data-k="${kind}" data-v="${id}" data-n="-1">${ic('minus')}</button><b>${v}</b><button data-act="basket" data-k="${kind}" data-v="${id}" data-n="1">${ic('plus')}</button></span>` : `<button class="btn sm" data-act="basket" data-k="${kind}" data-v="${id}" data-n="1">${ic('plus')}Add</button>`; };
  const kits = D.kits.map((k) => { const no = k.tier > snap.facility.tier; return `<div class="part ${no ? 'no' : ''}" style="flex-direction:row;align-items:center;gap:calc(14 * var(--u))">${pic(Object.keys(k.items).find((i) => D.items[i].cat === 'gpu'), 'pic')}<div class="grow"><h3>${esc(k.label)}</h3><div class="spec" style="min-height:0">${esc(k.desc)}</div><div class="foot"><b>${usd(k.price)} <s class="mute" style="font-size:calc(11 * var(--u));font-weight:500">${usd(k.full)}</s></b>${no ? chip(ic('lock') + `Tier ${k.tier}`, 'w') : q('kits', k.id)}</div></div></div>`; }).join('');
  const list = D.order.filter((i) => ui.mcat === 'all' || D.items[i].cat === ui.mcat).map((i) => { const d = D.items[i], no = locked(i); return `<div class="part ${no ? 'no' : ''}"><img src="img/${i}.png" alt=""><h3>${esc(d.label)}</h3><div class="spec">${facts(i)}</div><div class="foot"><b>${usd(d.price)}</b>${no ? chip(ic('lock') + `Tier ${d.tier}`, 'w') : q('items', i)}</div></div>`; }).join('');
  const line = (kind, id, label, price, n) => `<div class="kv"><span class="grow"><b class="cut" style="display:block">${esc(label)}</b><span class="mute">${n} x ${usd(price)}</span></span><b>${usd(price * n)}</b><button class="btn sm sq" data-act="basket" data-k="${kind}" data-v="${id}" data-n="-99" title="Remove">${ic('xmark')}</button></div>`;
  const lines = Object.entries(ui.basket.kits).map(([k, n]) => { const x = D.kits.find((y) => y.id === k); return line('kits', k, x.label, x.price, n); }).join('') + Object.entries(ui.basket.items).map(([i, n]) => line('items', i, D.items[i].label, D.items[i].price, n)).join('');
  const orders = snap.orders.length ? snap.orders.map((o) => `<div style="padding:calc(10 * var(--u)) 0;border-bottom:1px solid var(--soft)"><div class="row" style="justify-content:space-between;margin-bottom:calc(7 * var(--u))"><span><b>${Object.values(o.items).reduce((a, b) => a + b, 0)} parts</b> <span class="mute">${esc(o.id)}</span></span><b class="teal" data-until="${o.ready}"></b></div><div class="bar"><i data-from="${o.at}" data-to="${o.ready}"></i></div></div>`).join('') : empty('truck', 'No deliveries on the way');
  return `<div class="split" style="grid-template-columns:minmax(0,1fr) calc(400 * var(--u))">
    <div class="col"><div class="parts" style="padding:0;flex:none">${kits}</div>
      <div class="card col grow" style="gap:0"><header style="padding:0 calc(12 * var(--u))"><div class="seg" style="border:0;background:none;padding:0">${[['all', 'All'], ...D.categories.map((c) => [c.id, { rack: 'Racks', generator: 'Generators', mobo: 'Boards', cpu: 'CPU', ram: 'RAM', m2: 'M.2', psu: 'Power', cooling: 'Cooling', gpu: 'Graphics', storage: 'Storage' }[c.id]])].map(([k, t]) => `<button class="${ui.mcat === k ? 'on' : ''}" data-act="mcat" data-v="${k}">${t}</button>`).join('')}</div></header>
      <div class="parts scroll grow" style="grid-template-columns:repeat(4,minmax(0,1fr))" data-scroll="market">${list}</div></div></div>
    <div class="col"><div class="card col" style="gap:0;flex:1.25"><header><span class="lab">Basket</span><span class="r">${cnt ? chip(cnt + ' parts', 't') : ''}</span></header>
      <div class="scroll grow" style="padding:calc(4 * var(--u)) calc(16 * var(--u));display:flex;flex-direction:column" data-scroll="basket">${lines || empty('cart-shopping', 'The basket is empty')}</div>
      <div style="padding:calc(14 * var(--u)) calc(16 * var(--u));border-top:1px solid var(--soft)"><div class="kv" style="padding-top:0"><span>Delivery</span><b>${cnt ? 'about ' + dur(wait) : '-'}</b></div><div class="kv"><span>Free storage</span><b class="${cnt > free ? 'red' : ''}">${free} of ${snap.capacity}</b></div>
        <div class="row" style="margin-top:calc(12 * var(--u))"><b class="grow" style="font-size:calc(21 * var(--u))">${usd(basketTotal())}</b><button class="btn pri" data-act="order" ${cnt && can && cnt <= free ? '' : 'disabled'}>${ic('truck-fast')}Order</button></div></div></div>
      <div class="card col" style="gap:0;flex:1"><header><span class="lab">Deliveries</span><span class="r mute">Straight into storage</span></header><div class="scroll grow" style="padding:0 calc(16 * var(--u));display:flex;flex-direction:column" data-scroll="orders">${orders}</div></div></div></div>`;
}

// ── c) storage ────────────────────────────────────────────────────────────
const STATE = { storage: ['Storage', 't'], inventory: ['Inventory', 'w'], installed: ['Installed', ''], placed: ['In the room', ''] };
function storage() {
  const all = snap.components, by = (s) => all.filter((c) => c.state === s).length, text = ui.sText.toLowerCase();
  const list = all.filter((c) => (ui.sState === 'all' || c.state === ui.sState) && (ui.sCat === 'all' || D.items[c.item].cat === ui.sCat) && (!text || c.serial.toLowerCase().includes(text) || D.items[c.item].label.toLowerCase().includes(text)))
    .sort((a, b) => D.order.indexOf(a.item) - D.order.indexOf(b.item) || (a.serial < b.serial ? -1 : 1));
  const cols = 'grid-template-columns:calc(38 * var(--u)) minmax(0,1.3fr) minmax(0,1fr) minmax(0,1fr) calc(120 * var(--u)) calc(330 * var(--u))';
  const rigName = (id) => { const r = snap.rigs.find((x) => x.id === id); return r ? r.name : ''; };
  const rows = list.map((c) => {
    const d = D.items[c.item], st = STATE[c.state], sale = Math.floor(d.price * D.resell * c.cond / 100), place = cat(d.cat).place, act = [];
    if ((c.state === 'storage' || c.state === 'inventory') && place) act.push(`<button class="btn sm pri" data-act="place" data-v="${c.serial}" data-i="${c.item}" ${snap.perms.build ? '' : 'disabled'}>Place</button>`);
    if (c.state === 'storage') act.push(`<button class="btn sm" data-act="take" data-v="${c.serial}" ${snap.perms.storage ? '' : 'disabled'}>Take item</button><button class="btn sm dan" data-act="resell" data-v="${c.serial}" ${snap.perms.storage ? '' : 'disabled'}>Resell ${usd(sale)}</button>`);
    if (c.state === 'inventory') act.push(`<button class="btn sm" data-act="store" data-v="${c.serial}">Store</button>`);
    return `<div class="tr" style="${cols}">${pic(c.item)}<span class="cut"><b>${esc(d.label)}</b><br><span class="mute">${cat(d.cat).label}</span></span><span class="sub cut">${esc(c.serial)}</span><span><span class="row" style="gap:calc(10 * var(--u))"><span class="grow">${bar(c.cond, condCls(c.cond))}</span><b style="min-width:calc(48 * var(--u));text-align:right">${nf(c.cond, 1)}%</b></span></span><span>${chip(c.state === 'installed' ? esc(rigName(c.equip)) || st[0] : st[0], st[1])}</span><span class="row" style="justify-content:flex-end;gap:calc(6 * var(--u))">${act.join('')}</span></div>`;
  }).join('');
  const f = (k, t, n) => `<button class="${ui.sState === k ? 'on' : ''}" data-act="sstate" data-v="${k}">${t} ${n}</button>`;
  return `<div style="display:grid;grid-template-columns:repeat(4,1fr);gap:calc(14 * var(--u))">
      <div class="card stat"><span class="lab">Storage used</span><b>${snap.used}<small>of ${snap.capacity}</small></b><div style="margin-top:calc(8 * var(--u))">${bar((snap.used / snap.capacity) * 100, snap.used >= snap.capacity ? 'bad' : snap.used / snap.capacity > .85 ? 'warn' : '')}</div></div>
      <div class="card stat"><span class="lab">In storage</span><b>${by('storage')}</b><p>Ready to place or install</p></div>
      <div class="card stat"><span class="lab">In use</span><b>${by('installed') + by('placed')}</b><p>${by('installed')} installed, ${by('placed')} in the room</p></div>
      <div class="card stat"><span class="lab">On you</span><b>${by('inventory')}</b><p>Parts in your inventory</p></div></div>
    <div class="card col grow" style="gap:0"><header style="height:calc(54 * var(--u))"><div class="seg">${f('all', 'All', all.length)}${f('storage', 'Storage', by('storage'))}${f('inventory', 'Inventory', by('inventory'))}${f('installed', 'Installed', by('installed'))}${f('placed', 'Room', by('placed'))}</div>
      <div class="r"><select class="in" style="width:calc(190 * var(--u))" data-key="scat" data-in="sCat">${[['all', 'Every category'], ...D.categories.map((c) => [c.id, c.label])].map(([k, t]) => `<option value="${k}" ${ui.sCat === k ? 'selected' : ''}>${t}</option>`).join('')}</select><input class="in" style="width:calc(230 * var(--u))" data-key="stext" data-in="sText" placeholder="Search model or serial" value="${esc(ui.sText)}"></div></header>
      <div class="tr th" style="${cols}"><span></span><span>Model</span><span>Serial</span><span>Condition</span><span>Location</span><span></span></div>
      <div class="scroll grow" style="display:flex;flex-direction:column" data-scroll="storage">${rows || empty('box-open', all.length ? 'Nothing matches this filter' : 'No parts yet. Order some in the market.')}</div></div>`;
}

// ── d) rigs ───────────────────────────────────────────────────────────────
const FAULT = { overheat: 'Shut down: overheated', part: 'Shut down: a part has failed' };
const rigDot = (r) => `<span class="dot ${r.fault ? 'fault' : r.running ? (snap.power.temp >= D.sim.warn ? 'warn' : 'on') : ''}"></span>`;
const rigText = (r) => (r.fault ? FAULT[r.fault] : r.running ? 'Running' : r.missing.length ? 'Assembly not finished' : r.booted ? 'Stopped' : 'Waiting for first boot');
function rigs() {
  const L = snap.rigs;
  if (!L.length) return `<div class="card grow" style="display:flex">${empty('server', 'No racks in this facility. Place one from storage.')}</div>`;
  const r = L.find((x) => x.id === ui.rig) || L[0], can = snap.perms.rigs, d = D.items[r.item], miss = r.missing || [];
  ui.rig = r.id;
  const total = L.filter((x) => x.running).reduce((a, x) => a + x.hash[x.coin], 0);
  const left = L.map((x) => `<button class="rig ${x.id === r.id ? 'on' : ''}" data-act="rig" data-v="${x.id}"><div class="row">${rigDot(x)}<b class="grow cut">${esc(x.name)}</b><b>${x.running ? nf(x.hash[x.coin], 0) + ' <span class="mute">MH/s</span>' : ''}</b></div><div class="row mute" style="margin-top:calc(4 * var(--u));font-size:calc(11.5 * var(--u));padding-left:calc(17 * var(--u))"><span class="grow cut">${rigText(x)}</span><span>${x.gpus} / ${x.slots}</span></div></button>`).join('');
  const primary = r.running ? `<button class="btn dan" data-act="rig-off" ${can ? '' : 'disabled'}>${ic('stop')}Stop</button>`
    : r.booted ? `<button class="btn pri" data-act="rig-on" ${can ? '' : 'disabled'}>${ic('play')}Start</button>`
      : `<button class="btn pri" data-act="rig-boot" ${can && !miss.length ? '' : 'disabled'}>${ic('power-off')}First boot</button>`;
  const st = (l, v, u, p = '', c = '') => `<div class="card stat"><span class="lab">${l}</span><b class="${c}">${v}<small>${u}</small></b><p>${p}</p></div>`;
  const top = Math.max(1, ...D.coinOrder.map((c) => r.hash[c]));
  const slots = [...D.steps.filter((s) => s !== 'gpu').map((s) => [s, cat(s).label]), ...Array.from({ length: r.slots }, (_, i) => ['gpu_' + String(i + 1).padStart(2, '0'), 'Card ' + (i + 1)])];
  const parts = slots.filter(([s]) => !s.startsWith('gpu') || r.parts[s]).map(([s, l]) => { const p = r.parts[s]; return `<div class="kv"><span class="grow cut">${p ? `<b>${esc(D.items[p.item].label)}</b> <span class="mute">${esc(p.serial)}</span>` : `${l} <span class="amber">missing</span>`}</span>${p ? `<span style="width:calc(70 * var(--u))">${bar(p.cond, condCls(p.cond))}</span><b style="min-width:calc(48 * var(--u));text-align:right">${nf(p.cond, 1)}%</b>` : ''}</div>`; }).join('');
  return `<div class="split" style="grid-template-columns:calc(310 * var(--u)) minmax(0,1fr) calc(400 * var(--u))">
    <div class="card col" style="gap:0"><header><span class="lab">Racks</span><span class="r">${chip(nf(total, 0) + ' MH/s', total ? 't' : '')}</span></header><div class="scroll grow" data-scroll="rigs">${left}</div></div>
    <div class="col"><div class="card pad row">${pic(r.item, 'pic')}<div class="grow"><b style="font-size:calc(17 * var(--u))">${esc(r.name)}</b><div class="${r.fault ? 'red' : 'mute'}">${esc(d.label)}, ${rigText(r)}</div></div>${primary}</div>
      <div style="display:grid;grid-template-columns:repeat(4,1fr);gap:calc(14 * var(--u))">${st('Hashrate', nf(r.running ? r.hash[r.coin] : 0, 1), 'MH/s', r.running ? `${usd(r.value)} per hour` : 'Not running')}${st('Power', nf(r.watts / 1000, 2), 'kW', `of ${nf(r.supply / 1000, 1)} kW supply`)}${st('Temperature', nf(r.temp, 0), '°C', `Room ${nf(snap.power.temp, 1)} °C`, snap.power.temp >= D.sim.throttle ? 'red' : snap.power.temp >= D.sim.warn ? 'amber' : '')}${st('Condition', nf(r.cond, 1), '%', `Average ${nf(r.avg, 1)}%`, r.cond < 20 ? 'red' : r.cond < 60 ? 'amber' : '')}</div>
      <div class="card pad"><span class="lab">Profile</span><div style="display:grid;grid-template-columns:repeat(3,1fr);gap:calc(10 * var(--u));margin-top:calc(10 * var(--u))">${D.profileOrder.map((p) => { const x = D.profiles[p], s = (v) => (v === 1 ? '100%' : Math.round(v * 100) + '%'); return `<button class="opt ${r.profile === p ? 'on' : ''}" data-act="rig-profile" data-v="${p}" ${can ? '' : 'disabled'}><b>${x.label}</b><dl><dt>Hash</dt><dt>Power</dt><dt>Wear</dt><dd>${s(x.hash)}</dd><dd>${s(x.watts)}</dd><dd>${s(x.wear)}</dd></dl></button>`; }).join('')}</div></div>
      <div class="card pad grow scroll" data-scroll="coins"><div class="row" style="justify-content:space-between"><span class="lab">Coin</span><span class="lab">MH/s</span></div>${D.coinOrder.map((c) => `<button class="coin ${r.coin === c ? 'on' : ''}" style="width:100%;text-align:left" data-act="rig-coin" data-v="${c}" ${can ? '' : 'disabled'}><span class="tk">${c}</span><span class="grow"><span class="row" style="justify-content:space-between;margin-bottom:calc(5 * var(--u))"><span class="row" style="gap:calc(7 * var(--u))">${esc(D.coins[c].name)}${r.best === c ? chip('Best', 't') : ''}${r.coin === c ? chip('Mining', 'g') : ''}</span><span class="mute">${usdc(snap.prices[c].price)}</span></span>${bar((r.hash[c] / top) * 100)}</span><b style="min-width:calc(60 * var(--u));text-align:right">${nf(r.hash[c], 1)}</b></button>`).join('')}</div></div>
    <div class="card col" style="gap:0"><header><span class="lab">Components</span><span class="r">${chip(`${r.gpus} / ${r.slots} cards`)}</span></header><div class="scroll grow" style="padding:0 calc(16 * var(--u))" data-scroll="rparts">${parts}</div></div></div>`;
}
async function firstBoot() {
  const id = ui.rig;
  const r = await ask('rig:boot', { rig: id });
  if (!r) return;
  modalYes = null;
  modalEl.innerHTML = `<div class="box" style="width:calc(520 * var(--u))"><h2>First boot check</h2><div class="checks">${r.checks.map((c) => `<div class="check"><span>${ic('circle-notch', 'mute spin')}</span><span>${esc(c.label)}</span><span class="mute">${esc(c.note || '')}</span></div>`).join('')}</div><div class="row"><span class="grow sub" id="bootmsg">Checking hardware</span><button class="btn" data-act="modal-no" id="bootbtn" disabled>Continue</button></div></div>`;
  const rows = [...modalEl.querySelectorAll('.check')];
  for (let i = 0; i < rows.length; i++) {
    await new Promise((ok) => setTimeout(ok, 380));
    if (!rows[i].isConnected) return;
    rows[i].classList.add('done');
    rows[i].firstChild.innerHTML = ic(r.checks[i].ok ? 'check' : 'xmark', r.checks[i].ok ? 'teal' : 'red');
    if (!r.checks[i].ok) rows[i].lastChild.className = 'red';
  }
  const m = $('bootmsg'), b = $('bootbtn');
  if (m) { m.textContent = r.pass ? 'All checks passed. The rig is ready to start.' : 'The rig can not start yet.'; m.className = 'grow ' + (r.pass ? 'teal' : 'red'); b.disabled = false; }
}

// ── e) power ──────────────────────────────────────────────────────────────
function power() {
  const p = snap.power, pct = (p.load / Math.max(.01, p.capacity)) * 100, C = 2 * Math.PI * 45, cls = p.tripped || p.disconnected || pct > 100 ? 'bad' : pct > 85 ? 'warn' : '';
  const st = (l, v, u, t, c = '') => `<div class="card stat"><span class="lab">${l}</span><b class="${c}">${v}<small>${u}</small></b><p>${t}</p></div>`;
  const uses = p.tripped || p.disconnected ? [] : [...snap.rigs.filter((r) => r.running).map((r) => ['server', r.name, `${D.profiles[r.profile].label}, ${r.gpus} cards`, r.watts / 1000]),
    ...snap.components.filter((c) => c.state === 'placed' && D.items[c.item].cat === 'cooling').map((c) => ['fan', D.items[c.item].label, 'Standing in the room', D.items[c.item].watts / 1000])];
  if (!p.tripped && !p.disconnected) uses.push(['lightbulb', 'Building', 'Lights, laptop and network', Math.max(0, p.load - uses.reduce((a, x) => a + x[3], 0))]);
  const use = uses.map(([i, t, d, kw]) => `<div class="kv"><span class="tile off" style="width:calc(30 * var(--u));height:calc(30 * var(--u))">${ic(i)}</span><span class="grow cut"><b>${esc(t)}</b><br><span class="mute">${d}</span></span><span style="width:calc(160 * var(--u))">${bar((kw / Math.max(.01, p.load)) * 100)}</span><b style="min-width:calc(64 * var(--u));text-align:right">${nf(kw, 2)} kW</b></div>`).join('');
  const state = p.disconnected ? chip('Disconnected', 'r') : p.tripped ? chip('Breaker tripped', 'r') : chip('Supply on', 'g');
  return `<div class="split" style="grid-template-columns:calc(420 * var(--u)) minmax(0,1fr) calc(420 * var(--u))">
    <div class="card col" style="gap:0"><header><span class="lab">Breaker load</span><span class="r">${state}</span></header><div class="grow" style="display:flex;flex-direction:column;align-items:center;justify-content:center;gap:calc(22 * var(--u))">
      <div class="ring"><svg viewBox="0 0 100 100"><circle cx="50" cy="50" r="45"/><circle class="v ${cls}" cx="50" cy="50" r="45" stroke-dasharray="${C}" stroke-dashoffset="${C * (1 - clamp(pct, 0, 100) / 100)}"/></svg><div><b>${n0(pct)}<small>%</small></b><span class="mute">${nf(p.load, 2)} kW</span></div></div>
      ${p.tripped ? `<button class="btn pri" data-act="breaker" ${snap.perms.rigs ? '' : 'disabled'}>${ic('rotate-right')}Reset breaker</button>` : `<span class="sub">${nf(Math.max(0, p.capacity - p.load), 2)} kW free</span>`}</div>
      <div style="padding:calc(4 * var(--u)) calc(16 * var(--u)) calc(8 * var(--u));border-top:1px solid var(--soft)"><div class="kv"><span>Grid supply</span><b>${nf(p.grid, 1)} kW</b></div><div class="kv"><span>Generators</span><b>${nf(p.generators, 1)} kW</b></div></div></div>
    <div class="col"><div style="display:grid;grid-template-columns:repeat(2,1fr);gap:calc(14 * var(--u))">${st('Current draw', nf(p.load, 2), 'kW', `of ${nf(p.capacity, 1)} kW`, cls === 'bad' ? 'red' : '')}${st('Rigs online', p.online, `of ${p.rigs}`, p.online ? 'Mining' : 'Nothing is running')}${st('Cooling capacity', nf(p.cooling, 1), 'kW', `${nf(p.heat, 1)} kW of heat`, p.heat > p.cooling ? 'amber' : '')}${st('Room temperature', nf(p.temp, 1), '°C', `Settles at ${nf(p.target, 1)} °C`, p.temp >= D.sim.throttle ? 'red' : p.temp >= D.sim.warn ? 'amber' : '')}</div>
      <div class="card pad"><span class="lab">Temperature limits</span><div style="display:grid;grid-template-columns:repeat(3,1fr);gap:calc(16 * var(--u));margin-top:calc(10 * var(--u))">${[['Extra wear', D.sim.warn, 'warn'], ['Hashrate drops', D.sim.throttle, 'warn'], ['Shutdown', D.sim.fault, 'bad']].map(([t, v, c]) => `<div class="meter"><div class="row"><span class="sub">${t}</span><b>${v} °C</b></div>${bar(((p.temp - 15) / (v - 15)) * 100, p.temp >= v ? c : '')}</div>`).join('')}</div></div>
      <div class="card col grow" style="gap:0"><header><span class="lab">Where the power goes</span><span class="r mute">Every watt becomes heat</span></header><div class="scroll grow" style="padding:0 calc(16 * var(--u));display:flex;flex-direction:column" data-scroll="use">${use || empty('plug', 'The supply is off')}</div></div></div>
    <div class="card col" style="gap:0"><header><span class="lab">Electricity bill</span><span class="r">${p.disconnected ? chip('Pay to reconnect', 'r') : ''}</span></header><div class="grow" style="padding:calc(16 * var(--u));display:flex;flex-direction:column">
      <span class="lab">Open amount</span><b style="font-size:calc(38 * var(--u));font-weight:800;line-height:1.2" class="${p.bill >= p.floor ? 'red' : ''}">$${nf(p.bill, 2)}</b><div style="margin:calc(10 * var(--u)) 0">${bar((p.bill / p.floor) * 100, p.bill >= p.floor ? 'bad' : p.bill > p.floor * .7 ? 'warn' : '')}</div>
      <div class="kv"><span>Recorded energy</span><b>${nf(p.kwh, 2)} kWh</b></div><div class="kv"><span>Base rate</span><b>$${nf(p.rate, 2)} / kWh</b></div><div class="kv"><span>Next review</span><b data-until="${p.next}" data-clock="1"></b></div><div class="kv"><span>Disconnection from</span><b>${usd(p.floor)}</b></div>
      <div class="kv" style="border:0;padding-top:calc(16 * var(--u))"><span><b style="display:block">Auto-pay</b><span class="mute">Pays each review from the owner's bank</span></span><button class="sw ${p.autopay ? 'on' : ''}" data-act="autopay" ${snap.role === 'owner' ? '' : 'disabled'}></button></div>
      <button class="btn pri wide" style="margin-top:auto" data-act="pay" ${p.bill >= 1 && snap.perms.power ? '' : 'disabled'}>${ic('receipt')}Pay ${usd(Math.ceil(p.bill))}</button></div></div></div>`;
}

// ── wallet ────────────────────────────────────────────────────────────────
function spark(h) {
  const a = h.length > 1 ? h : [h[0], h[0]], lo = Math.min(...a), hi = Math.max(...a), s = hi - lo || 1;
  const p = a.map((v, i) => `${((i / (a.length - 1)) * 200).toFixed(1)},${(42 - ((v - lo) / s) * 38).toFixed(1)}`);
  return `<svg class="spark" viewBox="0 0 200 46" preserveAspectRatio="none"><path class="f" d="M0,46 L${p.join(' L')} L200,46 Z"/><path d="M${p.join(' L')}"/></svg>`;
}
function wallet() {
  const w = snap.wallet, pr = snap.prices, total = D.coinOrder.reduce((a, c) => a + w[c] * pr[c].price, 0), can = snap.perms.sell;
  const cards = D.coinOrder.map((c) => {
    const p = pr[c].price, h = pr[c].history, ch = h.length > 1 ? (p / h[0] - 1) * 100 : 0, amt = ui.sell[c] || '', get = Math.floor((+amt || 0) * p * (1 - D.sellFee));
    return `<div class="card pad col" style="gap:calc(14 * var(--u))"><div class="row"><span class="tk teal" style="background:rgba(var(--a) / .15)">${c}</span><b class="grow" style="font-size:calc(16 * var(--u))">${esc(D.coins[c].name)}</b>${chip((ch >= 0 ? '+' : '') + nf(ch, 1) + '%', ch >= 0 ? 'g' : 'w')}</div>${spark(h)}
      <div><div class="kv"><span>Price</span><b>${usdc(p)}</b></div><div class="kv"><span>Balance</span><b>${nf(w[c], 4)} ${c}</b></div><div class="kv"><span>Market value</span><b>${usd(w[c] * p)}</b></div></div>
      <div class="fld" style="margin-top:auto"><span class="lab">Amount to sell</span><div class="row" style="gap:calc(6 * var(--u))"><input class="in" inputmode="decimal" data-key="sell-${c}" data-sell="${c}" placeholder="0.0000" value="${esc(amt)}"><button class="btn" data-act="max" data-v="${c}" ${w[c] > 0 ? '' : 'disabled'}>Max</button></div></div>
      <button class="btn pri wide" data-act="sell" data-v="${c}" data-get="${c}" ${can && get >= 1 && +amt <= w[c] + 1e-6 ? '' : 'disabled'}>Sell${get >= 1 ? ' for ' + usd(get) : ''}</button></div>`;
  }).join('');
  return `<div class="card pad row"><span class="tile">${ic('coins')}</span><div class="grow"><span class="lab">Total market value</span><b style="display:block;font-size:calc(26 * var(--u));font-weight:800;line-height:1.2">${usd(total)}</b></div><span class="mute">Sales go to your bank account. ${nf(D.sellFee * 100, 1)}% market fee.</span></div>
    <div style="display:grid;grid-template-columns:repeat(4,1fr);gap:calc(14 * var(--u))" class="grow">${cards}</div>
    <div class="card pad"><span class="lab">Mining pool</span><div style="display:grid;grid-template-columns:repeat(3,1fr);gap:calc(10 * var(--u));margin-top:calc(10 * var(--u))">${D.poolOrder.map((k) => { const p = D.pools[k]; return `<button class="opt row ${snap.facility.pool === k ? 'on' : ''}" data-act="pool" data-v="${k}" ${snap.perms.rigs ? '' : 'disabled'}><span class="grow"><b>${esc(p.label)}</b><br><span class="mute">${esc(p.desc)}</span></span>${chip(nf(p.fee * 100, 1) + '% fee', snap.facility.pool === k ? 't' : '')}</button>`; }).join('')}</div></div>`;
}

// ── facility: crew and infrastructure ─────────────────────────────────────
const PERM = { build: 'Build', rigs: 'Rigs', storage: 'Storage', sell: 'Sell', power: 'Power' };
const permSet = (perms, attr, off) => `<div class="row" style="gap:calc(6 * var(--u));flex-wrap:wrap">${Object.entries(PERM).map(([k, t]) => `<button class="chip ${perms[k] ? 't' : ''}" style="height:calc(26 * var(--u))" ${attr} data-p="${k}" ${off ? 'disabled' : ''}>${ic(perms[k] ? 'check' : 'minus')}${t}</button>`).join('')}</div>`;
const LEVEL_TEXT = { power: (v) => `${v} kW from the grid`, cooling: (v) => `${v} kW of heat removed`, workbench: (v) => `${Math.round((1 - v) * 100)}% faster assembly`, network: (v) => `+${Math.round((v - 1) * 100)}% hashrate`, storage: (v) => `${v} components`, security: (v) => `${v} crew seats`, automation: (v) => `${Math.round((1 - v) * 100)}% less wear` };
function facility() {
  const f = snap.facility, own = snap.role === 'owner';
  const tabs = `<div class="row"><div class="seg" style="width:calc(340 * var(--u))"><button class="${ui.ftab === 'crew' ? 'on' : ''}" data-act="ftab" data-v="crew">Crew access</button><button class="${ui.ftab === 'infra' ? 'on' : ''}" data-act="ftab" data-v="infra">Infrastructure</button></div><span class="grow"></span><span class="sub">${esc(f.label)}, ${esc(f.shellLabel)}</span>${chip(`Tier ${f.tier}`, 't')}</div>`;
  if (ui.ftab === 'infra') {
    const cards = D.infraOrder.map((k) => {
      const i = D.infra[k], l = f.levels[k], t = LEVEL_TEXT[k], max = l >= D.maxTier, cap = l >= f.tier, price = Math.floor(i.price * D.factor ** (l - 1));
      return `<div class="card pad col" style="gap:calc(12 * var(--u))"><div class="row"><span class="tile">${ic(i.icon)}</span><div class="grow"><b style="font-size:calc(15 * var(--u))">${i.label}</b><div class="mute">${i.desc}</div></div>${chip('Level ' + l)}</div><div class="pips">${Array.from({ length: D.maxTier }, (_, n) => `<i class="${n < l ? 'on' : n >= f.tier ? 'cap' : ''}"></i>`).join('')}</div>
        <div><div class="kv"><span>Now</span><b>${t(D.levels[k][l - 1])}</b></div><div class="kv"><span>Next level</span><b class="${max ? 'mute' : ''}">${max ? 'Highest level' : t(D.levels[k][l])}</b></div></div><button class="btn wide ${max || cap ? '' : 'pri'}" style="margin-top:auto" data-act="infra" data-v="${k}" ${own && !max && !cap ? '' : 'disabled'}>${max ? 'Complete' : cap ? `Needs tier ${l + 1}` : `Upgrade ${usd(price)}`}</button></div>`;
    }).join('');
    const tier = `<div class="card pad col" style="gap:calc(12 * var(--u));border-color:rgba(var(--a) / .4)"><div class="row"><span class="tile">${ic('building')}</span><div class="grow"><b style="font-size:calc(15 * var(--u))">Facility tier</b><div class="mute">Unlocks hardware and levels</div></div>${chip(`Tier ${f.tier}`, 't')}</div><div class="pips">${Array.from({ length: D.maxTier }, (_, n) => `<i class="${n < f.tier ? 'on' : n >= f.maxTier ? 'cap' : ''}"></i>`).join('')}</div><div><div class="kv"><span>Highest tier here</span><b>Tier ${f.maxTier}</b></div></div><button class="btn wide ${f.tierPrice ? 'pri' : ''}" style="margin-top:auto" data-act="tier" ${own && f.tierPrice ? '' : 'disabled'}>${f.tierPrice ? `Tier ${f.tier + 1} for ${usd(f.tierPrice)}` : 'Fully expanded'}</button></div>`;
    return `${tabs}<div class="grow" style="display:grid;grid-template-columns:repeat(4,1fr);grid-auto-rows:minmax(0,1fr);gap:calc(14 * var(--u))">${tier}${cards}</div>`;
  }
  const crew = snap.crew.map((m) => `<div class="tr" style="grid-template-columns:calc(36 * var(--u)) minmax(0,1fr) calc(470 * var(--u)) calc(100 * var(--u));height:calc(60 * var(--u))"><span class="tile off">${ic('user')}</span><span class="cut"><b>${esc(m.name)}</b><br><span class="mute">${m.accepted ? 'Member' : 'Invitation sent'}</span></span>${permSet(obj(m.perms), `data-act="perm" data-v="${esc(m.id)}"`, !own)}<span style="text-align:right"><button class="btn sm dan" data-act="kick" data-v="${esc(m.id)}" ${own ? '' : 'disabled'}>Remove</button></span></div>`).join('');
  return `${tabs}<div class="split" style="grid-template-columns:minmax(0,1fr) calc(400 * var(--u))">
    <div class="card col" style="gap:0"><header><span class="lab">Crew</span><span class="r">${chip(`${snap.crew.length} of ${f.crewMax} seats`)}</span></header><div class="tr" style="grid-template-columns:calc(36 * var(--u)) minmax(0,1fr) auto;height:calc(60 * var(--u))"><span class="tile">${ic('crown')}</span><span><b>${esc(f.owner || 'No owner')}</b><br><span class="mute">Owner</span></span>${chip('Full access', 't')}</div><div class="scroll grow" style="display:flex;flex-direction:column" data-scroll="crew">${crew || empty('user-plus', 'Nobody else has access yet')}</div></div>
    <div class="card pad col" style="align-self:start;gap:calc(16 * var(--u))"><span class="lab">Invite somebody</span><div class="fld"><span class="lab">Player ID</span><input class="in" inputmode="numeric" data-key="inv" data-inv="1" placeholder="Server ID" value="${esc(ui.invite.target)}" ${own ? '' : 'disabled'}></div><div class="fld"><span class="lab">Permissions</span>${permSet(ui.invite.perms, 'data-act="inv-perm"', !own)}</div><button class="btn pri wide" data-act="invite" ${own ? '' : 'disabled'}>${ic('paper-plane')}Send invitation</button><div class="issue">${ic('circle-info', 'mute')}<span>They have to stand at the entrance, and answer there.</span></div></div></div>`;
}
const VIEW = { planner, market, storage, rigs, power, wallet, facility };

// ── entrance card ─────────────────────────────────────────────────────────
function entranceView() {
  const e = entrance, lv = Object.values(e.levels).reduce((a, b) => a + b, 0) / Object.keys(e.levels).length;
  const q = `<div class="quad"><div><span class="lab">Tier</span><b>${e.tier} <span class="mute" style="font-size:calc(12 * var(--u))">of ${e.maxTier}</span></b></div><div><span class="lab">Power</span><b>${e.power} kW</b></div><div><span class="lab">Storage</span><b>${e.storage}</b></div><div><span class="lab">Crew</span><b>${e.crew}</b></div></div>`;
  let foot;
  if (e.sale) foot = `<div class="row"><div class="grow"><span class="lab">Price</span><b style="display:block;font-size:calc(24 * var(--u));font-weight:800">${usd(e.price)}</b><span class="mute">You have ${usd(e.funds)}</span></div><button class="btn pri" data-act="buy" ${e.blocked ? 'disabled' : ''}>${ic('key')}Buy facility</button></div>`;
  else if (e.invited) foot = `<div class="issue">${ic('user-plus', 'teal')}<span>You are invited to join the crew of this facility.</span></div><div class="row" style="justify-content:flex-end"><button class="btn" data-act="answer" data-v="0">Decline</button><button class="btn pri" data-act="answer" data-v="1">Accept</button></div>`;
  else if (e.role || e.admin) foot = `<div class="row"><span class="grow">${chip(e.role === 'owner' ? 'Owner' : e.role ? 'Crew' : 'Admin', 't')}</span><button class="btn pri" data-act="enter" ${e.blocked && !e.admin ? 'disabled' : ''}>${ic('door-open')}Enter</button></div>`;
  else foot = `<div class="issue">${ic('lock', 'mute')}<span>This facility is privately owned.</span></div>`;
  return `<div class="mini">${ticks}${head(esc(e.label), '', false)}<div class="in-body"><div class="row"><span class="tile">${ic('warehouse')}</span><div class="grow"><b style="font-size:calc(15 * var(--u))">${esc(e.shell)}</b><div class="mute">Average infrastructure level ${nf(lv, 1)}</div></div></div>${q}${e.blocked ? `<div class="issue">${ic('ban', 'amber')}<span>${esc(e.blocked)}</span></div>` : ''}${foot}</div></div>${keys([['Esc', 'Close']])}`;
}

// ── facility registry ─────────────────────────────────────────────────────
const blank = () => ({ id: null, label: 'New facility', shell: Object.keys(D.shells).sort()[0], price: 60000, tier: 1, maxTier: D.maxTier, entrance: { x: 0, y: 0, z: 0, h: 0 }, job: '', gang: '', gates: { job: false, gang: false }, levels: Object.fromEntries(D.infraOrder.map((k) => [k, 1])) });
const toForm = (f) => ({ id: f.id, label: f.label, shell: f.shell, price: f.price, tier: f.tier, maxTier: f.maxTier, entrance: { ...f.entrance }, job: f.job || '', gang: f.gang || '', gates: { job: !!f.job, gang: !!f.gang }, levels: { ...f.levels } });
function adminPick(id) { admin.sel = id; const f = admin.list.find((x) => x.id === id); admin.form = f ? toForm(f) : blank(); }
function adminView() {
  const a = admin, f = a.form, live = a.list.find((x) => x.id === f.id), t = a.text.toLowerCase();
  const list = a.list.filter((x) => !t || `${x.id} ${x.label} ${x.ownerName || ''} ${x.job || ''} ${x.gang || ''}`.toLowerCase().includes(t));
  const inp = (path, type = 'text', extra = '') => `<input class="in" type="${type}" data-key="f-${path}" data-f="${path}" value="${esc(path.split('.').reduce((o, k) => o[k], f))}" ${extra}>`;
  const fld = (span, l, c) => `<label class="fld" style="grid-column:span ${span}"><span class="lab">${l}</span>${c}</label>`;
  const gate = (k, l) => `<div class="fld" style="grid-column:span 6"><span class="lab">${l}</span><div class="row"><button class="sw ${f.gates[k] ? 'on' : ''}" data-act="gate" data-v="${k}"></button>${inp(k, 'text', `placeholder="${k === 'job' ? 'Job name' : 'Gang name'}" ${f.gates[k] ? '' : 'disabled'}`)}</div></div>`;
  const side = list.map((x) => `<button class="rig ${x.id === f.id ? 'on' : ''}" data-act="a-pick" data-v="${x.id}"><div class="row"><span class="dot ${x.disconnected || x.tripped ? 'fault' : x.online ? 'on' : ''}"></span><b class="grow cut">${esc(x.label)}</b><span class="mute">#${x.id}</span></div><div class="row mute" style="margin-top:calc(4 * var(--u));font-size:calc(11.5 * var(--u));padding-left:calc(17 * var(--u))"><span class="grow cut">${x.ownerName ? esc(x.ownerName) : 'For sale, ' + usd(x.price)}</span><span>Tier ${x.tier}</span></div></button>`).join('');
  return `<div class="screen admin ${still ? 'still' : ''}">${ticks}${head('Facility registry')}<div class="cols"><aside class="side"><div style="padding:calc(14 * var(--u)) calc(16 * var(--u)) 0" class="row"><input class="in" data-key="a-text" data-atext="1" placeholder="Search name, owner, ID" value="${esc(a.text)}"><button class="btn pri" data-act="a-new">${ic('plus')}New</button></div><div class="grp"><span class="lab">Facilities</span><em>${list.length}</em></div><div class="scroll grow" style="display:flex;flex-direction:column" data-scroll="a-list">${side || empty('warehouse', a.list.length ? 'No facility matches' : 'No facilities yet')}</div></aside>
    <section class="scroll" style="padding:calc(20 * var(--u)) calc(24 * var(--u));display:flex;flex-direction:column;gap:calc(18 * var(--u))" data-scroll="a-form">
      ${live ? `<div class="row"><div class="grow"><b style="font-size:calc(17 * var(--u))">${esc(live.label)}</b><div class="mute">${live.ownerName ? 'Owned by ' + esc(live.ownerName) : 'No owner'}, ${live.equipment} pieces of equipment, ${live.crew} crew, ${live.inside} inside</div></div><button class="btn" data-act="a-tp">${ic('location-arrow')}Teleport</button></div>` : `<div><b style="font-size:calc(17 * var(--u))">Create a facility</b><div class="mute">Stand at the entrance, capture the position, then save.</div></div>`}
      <div class="card pad form">${fld(6, 'Name', inp('label', 'text', 'maxlength="60"'))}${fld(6, 'Interior shell', `<select class="in" data-key="f-shell" data-f="shell">${Object.keys(D.shells).sort().map((k) => `<option value="${k}" ${f.shell === k ? 'selected' : ''}>${esc(D.shells[k].label)}</option>`).join('')}</select>`)}${fld(4, 'Purchase price', inp('price', 'number', 'min="0"'))}${fld(4, 'Starting tier', `<select class="in" data-key="f-tier" data-f="tier">${Array.from({ length: D.maxTier }, (_, i) => `<option ${f.tier === i + 1 ? 'selected' : ''}>${i + 1}</option>`).join('')}</select>`)}${fld(4, 'Highest tier', `<select class="in" data-key="f-max" data-f="maxTier">${Array.from({ length: D.maxTier }, (_, i) => `<option ${f.maxTier === i + 1 ? 'selected' : ''}>${i + 1}</option>`).join('')}</select>`)}</div>
      <div class="card pad form">${fld(2, 'X', inp('entrance.x', 'number', 'step="0.01"'))}${fld(2, 'Y', inp('entrance.y', 'number', 'step="0.01"'))}${fld(2, 'Z', inp('entrance.z', 'number', 'step="0.01"'))}${fld(2, 'Heading', inp('entrance.h', 'number', 'step="0.1"'))}<div class="fld" style="grid-column:span 4;justify-content:flex-end"><button class="btn wide" data-act="a-coords">${ic('crosshairs')}Capture my position</button></div>${gate('job', 'Only for a job')}${gate('gang', 'Only for a gang')}</div>
      <div><span class="lab">Starting infrastructure</span><div class="lv" style="margin-top:calc(10 * var(--u))">${D.infraOrder.map((k) => `<div>${ic(D.infra[k].icon, 'teal')}<b>${D.infra[k].label}</b><span class="step"><button data-act="a-lv" data-v="${k}" data-n="-1" ${f.levels[k] > 1 ? '' : 'disabled'}>${ic('minus')}</button><b>${f.levels[k]}</b><button data-act="a-lv" data-v="${k}" data-n="1" ${f.levels[k] < f.tier ? '' : 'disabled'}>${ic('plus')}</button></span></div>`).join('')}</div></div>
      ${live ? `<div class="card pad row"><div class="fld" style="width:calc(170 * var(--u))"><span class="lab">New owner</span><input class="in" inputmode="numeric" data-key="a-target" data-atarget="1" placeholder="Player ID" value="${esc(a.target)}"></div><button class="btn" style="align-self:flex-end" data-act="a-owner">Assign</button><button class="btn dan" style="align-self:flex-end" data-act="a-unowner" ${live.ownerName ? '' : 'disabled'}>Remove owner</button><span class="grow"></span><button class="btn" style="align-self:flex-end" data-act="a-reset">${ic('rotate-left')}Reset computer</button><button class="btn dan" style="align-self:flex-end" data-act="a-delete">${ic('trash')}Delete</button></div>` : ''}
      <div class="row" style="justify-content:flex-end"><button class="btn pri" data-act="a-save">${ic('floppy-disk')}${live ? 'Save changes' : 'Create facility'}</button></div></section></div></div>${keys([['Esc', 'Close']])}`;
}
async function adminDo(name, args, done) {
  const r = await ask('admin:' + name, args, done);
  if (!r) return;
  if (r.list) admin.list = Array.isArray(r.list) ? r.list : [];
  adminPick(r.id || (name === 'delete' ? null : admin.sel));
  render();
}

// ── bench panel ───────────────────────────────────────────────────────────
const STEP_HELP = { mobo: 'Lower the board onto the stand-offs and fasten all four corners.', cpu: 'Set the processor into the socket.', ram: 'Press both modules into their slots.', m2: 'Slide the drive in and fasten it.', psu: 'Push both supplies in and fasten the flanges.', cooling: 'Hang the cooling bank behind the cards and fasten it.', gpu: 'Seat the card in the riser.' };
const gslot = (i) => 'gpu_' + String(i).padStart(2, '0');
const nextGpu = () => { for (let i = 1; i <= bench.slots; i++) if (!bench.mounted[gslot(i)] && !bench.busy[gslot(i)]) return gslot(i); return null; };
function benchNext() { for (const s of D.steps) { if (s === 'gpu') return bench.gpus < bench.slots ? 'gpu' : null; if (!bench.mounted[s]) return s; } return null; }
function drawBench(first) {
  if (!bench) { benchEl.innerHTML = ''; return; }
  const cur = benchSlot || benchNext(), b = benchStep, total = D.steps.length - 1 + bench.slots, have = Object.keys(bench.mounted).length;
  const rows = D.steps.map((s, i) => {
    const m = bench.mounted[s], ok = s === 'gpu' ? bench.gpus > 0 : !!m;
    const name = s === 'gpu' ? `${bench.gpus} of ${bench.slots} mounted` : m ? `${esc(D.items[m.item].label)}, ${nf(m.cond, 1)}%` : 'Not installed';
    return `<div class="st ${ok ? 'ok' : cur === s ? '' : 'todo'} ${cur === s ? 'on' : ''}"><span class="num">${ok && s !== 'gpu' ? ic('check') : i + 1}</span><span class="cut"><b>${cat(s).label}</b><br><span class="mute" style="font-size:calc(11 * var(--u))">${name}</span></span>${m && !b ? `<button class="btn sm sq" data-act="b-remove" data-v="${s}" title="Remove">${ic('eject')}</button>` : ''}</div>${s === 'gpu' ? `<div style="padding:calc(10 * var(--u)) calc(16 * var(--u))" class="gslots">${Array.from({ length: bench.slots }, (_, k) => { const g = gslot(k + 1), f = bench.mounted[g]; return `<button class="${f ? 'f' : cur === 'gpu' && nextGpu() === g ? 'n' : ''}" ${f && !b ? `data-act="b-remove" data-v="${g}" title="Remove ${esc(D.items[f.item].label)} ${nf(f.cond, 1)}%"` : 'disabled style="opacity:1"'}>${k + 1}</button>`; }).join('')}</div>` : ''}`;
  }).join('');
  let now;
  if (b) {
    const t = b.step === 'seat' ? 'Seating the part' : `Screw ${b.i} of ${b.n}`;
    now = `<div class="now"><span class="lab">Working</span><h2>${t}</h2><span class="sub">${b.wait ? 'Hold steady and press E to tighten.' : b.step === 'seat' ? 'Guide it into place.' : 'Tightening.'}</span><div class="bar"><i ${b.wait ? 'style="width:0"' : `style="width:100%;transform-origin:left;animation:fill ${b.ms}ms linear both"`}></i></div></div>`;
  } else if (cur) {
    const stock = bench.stock.filter((c) => D.items[c.item].cat === cur).sort((x, y) => y.cond - x.cond), seen = {}, ch = [];
    for (const c of stock) { const k = c.item + c.state + Math.round(c.cond); if (!seen[k]) { seen[k] = { ...c, n: 0 }; ch.push(seen[k]); } seen[k].n++; }
    now = `<div class="now"><span class="lab">Next step</span><h2>${cat(cur).label}</h2><span class="sub">${STEP_HELP[cur]}</span>${ch.length ? ch.slice(0, 5).map((c) => `<button class="pick" data-act="b-install" data-v="${c.serial}" data-i="${c.item}">${pic(c.item)}<span class="cut"><b>${esc(D.items[c.item].label)}</b><br><span class="mute" style="font-size:calc(11 * var(--u))">${nf(c.cond, 1)}%, ${c.state === 'inventory' ? 'inventory' : 'storage'}${c.n > 1 ? `, ${c.n} pieces` : ''}</span></span><span class="btn sm pri">Install</span></button>`).join('') : `<div class="issue">${ic('box-open', 'amber')}<span>No matching part in storage or on you. Order one on the laptop.</span></div>`}${cur === 'gpu' ? `<div class="row"><button class="sw ${auto ? 'on' : ''}" data-act="b-auto"></button><span class="sub">Continue with the next slot</span></div>` : ''}</div>`;
  } else now = `<div class="now"><span class="lab">Complete</span><h2>Every slot is filled</h2></div>`;
  const ready = D.steps.every((s) => (s === 'gpu' ? bench.gpus > 0 : bench.mounted[s]));
  benchEl.innerHTML = `<div class="bench ${first ? '' : 'still'}">${ticks}<header class="top"><span class="mark"></span><h1 class="cut">Bench</h1><div class="end"><span class="mute cut">${esc(bench.name)}</span>${b ? '' : '<button class="pill-close" data-act="close">Close</button>'}</div></header>${now}<div class="scroll grow" data-scroll="bench">${rows}</div><div style="padding:calc(12 * var(--u)) calc(16 * var(--u));border-top:1px solid var(--soft)"><div class="row" style="justify-content:space-between;margin-bottom:calc(7 * var(--u))"><span class="lab">Mounted</span><b>${have} of ${total}</b></div>${bar((have / total) * 100)}${ready ? `<div class="issue" style="margin-top:calc(6 * var(--u))">${ic('laptop', 'teal')}<span>${bench.booted ? 'Ready. Start it from the laptop.' : 'Ready for the first boot on the laptop.'}</span></div>` : ''}</div></div>`;
}
let lastPick = null;
async function benchInstall(serial, item) {
  const cur = benchSlot || benchNext(), slot = cur === 'gpu' ? nextGpu() : cur;
  if (!slot) return;
  lastPick = cur === 'gpu' ? item : null;
  benchStep = { step: 'seat', ms: 100000 };
  drawBench();
  const r = await post('bench:install', { slot, serial, item });
  benchStep = null;
  drawBench();
  // keep going with the same card model until the rack is full
  if (r && r.ok && bench && lastPick && auto && nextGpu()) {
    const n = bench.stock.filter((c) => c.item === lastPick && c.cond >= D.minCondition).sort((x, y) => y.cond - x.cond)[0];
    if (n) setTimeout(() => { if (bench && !benchStep) benchInstall(n.serial, n.item); }, 250);
  }
}

// ── clicks ────────────────────────────────────────────────────────────────
const rigReq = (extra) => ask('rig:set', { rig: ui.rig, ...extra });
const ACT = {
  close: () => shut(),
  'modal-no': () => closeModal(),
  'modal-yes': () => { const f = modalYes; closeModal(); if (f) f(); },
  app: (v) => { ui.app = v; render(true); if (v === 'planner') project(); },
  // planner
  'plan-slot': (v) => { ui.slot = v; render(); },
  'plan-pick': (v) => { const c = D.items[v].cat; ui.build[c] = ui.build[c] === v ? undefined : v; if (c === 'rack') trimGpus(); render(); project(); },
  'plan-profile': (v) => { ui.build.profile = v; render(); project(); },
  gpu: (v, t) => { const n = clamp((ui.build.gpus[v] || 0) + +t.dataset.n, 0, 30); if (n) ui.build.gpus[v] = n; else delete ui.build.gpus[v]; render(); project(); },
  'gpu-fill': (v) => { ui.build.gpus[v] = (ui.build.gpus[v] || 0) + Math.max(0, slotCap() - gpuCount()); render(); project(); },
  'plan-clear': () => { ui.build = { gpus: {}, profile: ui.build.profile }; render(); project(); },
  'plan-send': () => {
    for (const c of PLAN) if (c !== 'gpu' && ui.build[c]) basketAdd('items', ui.build[c], 1);
    for (const [i, n] of Object.entries(ui.build.gpus)) basketAdd('items', i, n);
    ui.app = 'market'; render(true); toast({ kind: 'success', msg: 'The build is in your basket' });
  },
  // market
  mcat: (v) => { ui.mcat = v; render(); },
  basket: (v, t) => { basketAdd(t.dataset.k, v, +t.dataset.n); render(); },
  order: async () => { const r = await ask('market:order', { items: ui.basket.items, kits: ui.basket.kits }, 'Order placed. The delivery is on its way.'); if (r) { ui.basket = { items: {}, kits: {} }; render(); } },
  // storage
  sstate: (v) => { ui.sState = v; render(); },
  take: (v) => ask('storage:take', { serial: v }, 'Moved to your inventory'),
  store: (v) => ask('storage:store', { serial: v }, 'Moved to storage'),
  place: (v, t) => post('place', { serial: v, item: t.dataset.i }),
  resell: (v) => {
    const c = snap.components.find((x) => x.serial === v), d = D.items[c.item];
    confirmBox({ title: 'Resell part', text: `${esc(d.label)} ${esc(c.serial)} at ${nf(c.cond, 1)}% for <b>${usd(Math.floor(d.price * D.resell * c.cond / 100))}</b>. The part is gone afterwards.`, yes: 'Resell', run: () => ask('storage:resell', { serial: v }, (r) => `Sold for ${usd(r.price)}`) });
  },
  // rigs
  rig: (v) => { ui.rig = v; render(); },
  'rig-on': () => ask('rig:power', { rig: ui.rig, on: true }),
  'rig-off': () => ask('rig:power', { rig: ui.rig, on: false }),
  'rig-boot': firstBoot,
  'rig-profile': (v) => rigReq({ profile: v }),
  'rig-coin': (v) => rigReq({ coin: v }),
  pool: (v) => ask('pool:set', { pool: v }),
  // power
  breaker: () => ask('power:reset', {}, 'The breaker is back on'),
  pay: () => ask('power:pay', {}, (r) => `Paid ${usd(r.paid)}`),
  autopay: () => ask('power:auto', { on: !snap.power.autopay }),
  // wallet
  max: (v) => { ui.sell[v] = (Math.floor(snap.wallet[v] * 1e6) / 1e6).toString(); render(); const i = root.querySelector(`[data-sell="${v}"]`); if (i) i.value = ui.sell[v]; },
  sell: async (v) => { const r = await ask('wallet:sell', { coin: v, amount: +ui.sell[v] }, (x) => `${usd(x.payout)} went to your bank account`); if (r) { ui.sell[v] = ''; const i = root.querySelector(`[data-sell="${v}"]`); if (i) i.value = ''; render(); } },
  // facility
  ftab: (v) => { ui.ftab = v; render(true); },
  infra: (v) => ask('infra:upgrade', { key: v }, `${D.infra[v].label} upgraded`),
  tier: () => confirmBox({ title: `Tier ${snap.facility.tier + 1}`, text: `Expand the facility for <b>${usd(snap.facility.tierPrice)}</b>. This unlocks more hardware and the next infrastructure level.`, yes: 'Expand', danger: false, run: () => ask('tier:upgrade', {}, 'The facility was expanded') }),
  'inv-perm': (_, t) => { const p = ui.invite.perms; p[t.dataset.p] = !p[t.dataset.p]; render(); },
  invite: async () => { const id = parseInt(ui.invite.target, 10); if (!id) return toast({ kind: 'warning', msg: 'Enter the ID of a player' }); if (await ask('crew:invite', { target: id, perms: ui.invite.perms }, 'Invitation sent')) { ui.invite.target = ''; const i = root.querySelector('[data-inv]'); if (i) i.value = ''; render(); } },
  perm: (v, t) => { const m = snap.crew.find((x) => x.id === v), p = { ...obj(m.perms) }; p[t.dataset.p] = !p[t.dataset.p]; ask('crew:perms', { id: v, perms: p }); },
  kick: (v) => { const m = snap.crew.find((x) => x.id === v); confirmBox({ title: 'Remove from crew', text: `${esc(m.name)} loses all access to this facility.`, yes: 'Remove', run: () => ask('crew:remove', { id: v }) }); },
  // entrance
  buy: () => confirmBox({ title: 'Buy facility', text: `${esc(entrance.label)} for <b>${usd(entrance.price)}</b>.`, yes: 'Buy', danger: false, run: async () => { if (await ask('buy', { id: entrance.id }, 'The facility is yours')) { entrance.sale = false; entrance.role = 'owner'; render(); } } }),
  enter: () => post('enter', { id: entrance.id }),
  answer: async (v) => { if (await ask('invite:answer', { id: entrance.id, accept: v === '1' })) { entrance.invited = false; if (v === '1') entrance.role = 'crew'; render(); } },
  // registry
  'a-pick': (v) => { adminPick(+v); render(); },
  'a-new': () => { adminPick(null); render(); },
  gate: (v) => { admin.form.gates[v] = !admin.form.gates[v]; render(); },
  'a-lv': (v, t) => { admin.form.levels[v] = clamp(admin.form.levels[v] + +t.dataset.n, 1, admin.form.tier); render(); },
  'a-coords': async () => { const c = await post('coords'); admin.form.entrance = { x: c.x, y: c.y, z: c.z, h: c.h }; render(); },
  'a-save': () => {
    const f = admin.form, a = { label: f.label.trim(), shell: f.shell, price: Math.round(+f.price || 0), tier: +f.tier, maxTier: Math.max(+f.tier, +f.maxTier), entrance: Object.fromEntries(Object.entries(f.entrance).map(([k, v]) => [k, +v || 0])), job: f.gates.job ? f.job.trim() : '', gang: f.gates.gang ? f.gang.trim() : '', levels: f.levels };
    if (a.label.length < 2) return toast({ kind: 'warning', msg: 'Give the facility a name' });
    return f.id ? adminDo('save', { id: f.id, ...a }, 'Changes saved') : adminDo('create', a, 'Facility created');
  },
  'a-tp': () => post('teleport', { id: admin.form.id }).then((r) => { if (r && !r.ok) toast({ kind: 'error', msg: r.err }); }),
  'a-owner': () => { const t = parseInt(admin.target, 10); if (!t) return toast({ kind: 'warning', msg: 'Enter the ID of a player' }); admin.target = ''; return adminDo('owner', { id: admin.form.id, target: t }, 'Owner assigned'); },
  'a-unowner': () => confirmBox({ title: 'Remove owner', text: 'The owner and the whole crew lose access. Equipment and coins stay in the facility.', yes: 'Remove', run: () => adminDo('owner', { id: admin.form.id, target: 0 }, 'Owner removed') }),
  'a-reset': () => confirmBox({ title: 'Reset computer', text: 'All rigs stop and need a new first boot. Breaker, faults, profiles and the pool go back to default. Hardware and coins stay.', yes: 'Reset', run: () => adminDo('reset', { id: admin.form.id }, 'Computer reset') }),
  'a-delete': () => confirmBox({ title: 'Delete facility', text: `${esc(admin.form.label)} is deleted with all equipment, parts, coins and crew. This can not be undone.`, yes: 'Delete', run: () => adminDo('delete', { id: admin.form.id }, 'Facility deleted') }),
  // bench
  'b-install': (v, t) => benchInstall(v, t.dataset.i),
  'b-remove': (v) => post('bench:remove', { slot: v }),
  'b-auto': () => { auto = !auto; drawBench(); },
};
function trimGpus() { let over = gpuCount() - slotCap(); for (const k of Object.keys(ui.build.gpus)) { if (over <= 0) break; const n = Math.min(over, ui.build.gpus[k]); ui.build.gpus[k] -= n; over -= n; if (!ui.build.gpus[k]) delete ui.build.gpus[k]; } }

document.addEventListener('click', (e) => {
  const t = e.target.closest('[data-act]');
  if (!t || t.disabled) return;
  const f = ACT[t.dataset.act];
  if (f) f(t.dataset.v, t);
});
document.addEventListener('input', (e) => {
  const t = e.target, d = t.dataset;
  if (d.in) { ui[d.in] = t.value; render(); } else if (d.sell) {
    t.value = t.value.replace(',', '.').replace(/[^\d.]/g, '');
    ui.sell[d.sell] = t.value; render();
  } else if (d.inv) { t.value = t.value.replace(/\D/g, ''); ui.invite.target = t.value; } else if (d.atext) { admin.text = t.value; render(); } else if (d.atarget) { t.value = t.value.replace(/\D/g, ''); admin.target = t.value; } else if (d.f) {
    const p = d.f.split('.'), k = p.pop(); let o = admin.form; for (const x of p) o = o[x];
    o[k] = d.f === 'tier' || d.f === 'maxTier' ? +t.value : t.value;
    if (d.f === 'tier') { for (const l of D.infraOrder) admin.form.levels[l] = Math.min(admin.form.levels[l], admin.form.tier); admin.form.maxTier = Math.max(admin.form.maxTier, admin.form.tier); render(); }
  }
});
document.addEventListener('keydown', (e) => {
  if (e.key !== 'Escape') return;
  if (modalEl.innerHTML) { if (!$('bootbtn') || !$('bootbtn').disabled) closeModal(); } else if (page || (bench && !benchStep)) shut();
});

function shut() { closeModal(); post('close'); if (window.MOCK) hide(); }
function hide() { page = null; still = false; closeModal(); render(); }

// ── running clocks ────────────────────────────────────────────────────────
function tick() {
  const t = now();
  document.querySelectorAll('[data-until]').forEach((e) => {
    const left = e.dataset.until - t;
    e.textContent = left <= 0 ? (e.dataset.clock ? 'now' : 'Arriving') : e.dataset.clock ? 'in ' + dur(left) : dur(left);
  });
  document.querySelectorAll('[data-to]').forEach((e) => { e.style.width = clamp(((t - e.dataset.from) / (e.dataset.to - e.dataset.from)) * 100, 0, 100) + '%'; });
}
setInterval(tick, 1000);

// ── messages from the game ────────────────────────────────────────────────
function take(s) {
  for (const k of ['rigs', 'components', 'orders', 'crew']) if (!Array.isArray(s[k])) s[k] = Object.values(s[k] || {});
  for (const r of s.rigs) { r.parts = obj(r.parts); r.missing = Array.isArray(r.missing) ? r.missing : []; }
  skew = s.now - Date.now() / 1000;
  snap = s;
}
const MSG = {
  open(m) {
    page = m.page; still = false;
    if (m.page === 'laptop') { take(m.data); render(true); if (ui.app === 'planner') project(); } else if (m.page === 'entrance') { entrance = m.data; render(); } else if (m.page === 'admin') { admin.list = Array.isArray(m.data.list) ? m.data.list : []; adminPick(admin.list.length ? admin.list[0].id : null); render(); }
  },
  push(m) { take(m.data); if (page === 'laptop') { render(); if (ui.app === 'planner') project(); } },
  close() { hide(); },
  toast,
  bench(m) {
    const first = !bench;
    if (!m.data) { bench = null; benchSlot = null; benchStep = null; drawBench(); return; }
    bench = m.data; bench.mounted = obj(bench.mounted); bench.busy = obj(bench.busy); bench.stock = Array.isArray(bench.stock) ? bench.stock : [];
    if (first) benchStep = null;
    drawBench(first);
  },
  benchStep(m) { benchStep = m.step ? { step: m.step, i: m.i, n: m.n, ms: m.ms, wait: m.wait } : null; drawBench(); },
  prompt(m) { $('prompt').innerHTML = (m.labels || []).map((t, i) => `<span><kbd class="${i ? '' : 'main'}">${'EGH'[i]}</kbd>${esc(t)}</span>`).join(''); },
  hints(m) { $('hints').innerHTML = m.keys ? `<div class="why" id="why" style="display:none"></div>${keys(m.keys)}` : ''; },
  hintState(m) { const w = $('why'); if (!w) return; w.style.display = m.text ? '' : 'none'; w.className = 'why' + (m.ok ? ' ok' : ''); w.innerHTML = ic(m.ok ? 'layer-group' : 'ban') + esc(m.text || ''); },
};
window.addEventListener('message', (e) => { const m = e.data; if (m && MSG[m.action] && (D || m.action === 'toast')) MSG[m.action](m); });

async function start() {
  do { D = await post('ready'); if (!D || !D.categories) await new Promise((r) => setTimeout(r, 500)); } while (!D || !D.categories);
  if (!Array.isArray(D.kits)) D.kits = [];
  window.dispatchEvent(new Event('nz-ready'));
}
// in the browser preview the mock has to be there first
if (typeof window.invokeNative === 'function') start(); else window.NZ_START = start;
})();
