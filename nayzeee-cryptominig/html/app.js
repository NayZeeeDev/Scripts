/* nayzeee-cryptominig UI. Plain JavaScript: state -> HTML strings, one delegated click handler.
   The page never decides anything: it shows what the server sent and asks it to do things. */
(() => {
'use strict';
const RES = typeof GetParentResourceName === 'function' ? GetParentResourceName() : 'nayzeee-cryptominig';
const $ = (id) => document.getElementById(id);
const root = $('root'), benchEl = $('bench'), modalEl = $('modal'), toastEl = $('toasts');

let D = null;                 // names and prices from the catalogue (sent once)
let page = null;              // entrance | laptop | admin
let snap = null;              // facility snapshot (laptop)
let skew = 0;                 // server clock minus local clock, seconds
let still = false;            // skip the opening animation on re-render
const ui = {
  app: 'planner', picker: null, build: { gpus: {}, profile: 'balanced' }, plan: null,
  basket: { items: {}, kits: {} }, mcat: 'all', sState: 'all', sCat: 'all', sText: '', rig: null, sell: {}, ftab: 'crew',
  invite: { target: '', perms: { build: true, rigs: true, storage: true, sell: false, power: false } }, busy: false,
};
const admin = { tab: 'registry', list: [], sel: null, form: null, text: '', target: '', gear: null, eco: null, ef: null, sec: 'general' };
let entrance = null, bench = null, benchSlot = null, benchStep = null, auto = true;

// ── helpers ───────────────────────────────────────────────────────────────
const esc = (s) => String(s ?? '').replace(/[&<>"']/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));
const n0 = (v) => Math.round(v || 0).toLocaleString('en-US');
const nf = (v, d) => (+v || 0).toLocaleString('en-US', { minimumFractionDigits: d, maximumFractionDigits: d });
const tk = (c) => esc(D.coins[c].ticker || c);
const pw = (kw, d = 2) => (kw >= 1000 ? [nf(kw / 1000, 2), 'MW'] : [nf(kw, d), 'kW']);
const kws = (kw, d) => pw(kw, d).join(' ');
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
function closeModal() { modalEl.innerHTML = ''; modalYes = null; ui.picker = null; }

// ── shell of the windows ──────────────────────────────────────────────────
const ticks = '<i class="tick a"></i><i class="tick b"></i><i class="tick c"></i><i class="tick d"></i>';

// ── line chart: one series, crosshair and readout on hover ────────────────
const CHARTS = {};
const hm = (t) => { const d = new Date((t - skew) * 1000); return `${String(d.getHours()).padStart(2, '0')}:${String(d.getMinutes()).padStart(2, '0')}`; };
function chart(id, times, values, { digits = 1, unit = '', pre = '', span = 1, zero = false, mark } = {}) {
  if (!Array.isArray(values) || values.length < 2) { delete CHARTS[id]; return empty('chart-line', 'The history fills up while the facility is running'); }
  const a = Math.min(...values), b = Math.max(...values), pad = Math.max((b - a) * .12, (span - (b - a)) / 2), lo = zero ? 0 : a - pad, hi = Math.max(lo + span, b + pad);
  const t0 = times[0], t1 = times[times.length - 1], X = (i) => ((times[i] - t0) / Math.max(1, t1 - t0)) * 1000, Y = (v) => 200 - ((v - lo) / (hi - lo)) * 200;
  const p = values.map((v, i) => `${X(i).toFixed(1)},${Y(v).toFixed(1)}`).join(' L'), fmt = (v) => pre + nf(v, digits) + unit;
  CHARTS[id] = { times, values, x: (i) => X(i) / 10, y: (v) => Y(v) / 2, fmt };
  const line = mark && mark.at > lo && mark.at < hi ? `<i class="lim" style="top:${Y(mark.at) / 2}%"><span>${mark.label}</span></i>` : '';
  return `<div class="chart"><div class="cy n"><span>${fmt(hi)}</span><span>${fmt((hi + lo) / 2)}</span><span>${fmt(lo)}</span></div><div class="plot" data-chart="${id}"><svg viewBox="0 0 1000 200" preserveAspectRatio="none">${zero ? `<path class="f" d="M0,200 L${p} L1000,200 Z"/>` : ''}<path d="M${p}"/></svg>${line}<i class="cur"></i><i class="pt"></i><div class="tip"><b class="n"></b><span class="n"></span></div></div><div class="ct n"><span>${hm(t0)}</span><span>${hm((t0 + t1) / 2)}</span><span>${hm(t1)}</span></div></div>`;
}
document.addEventListener('mousemove', (e) => {
  const el = e.target.closest ? e.target.closest('.plot') : null;
  document.querySelectorAll('.plot.hot').forEach((x) => { if (x !== el) x.classList.remove('hot'); });
  const c = el && CHARTS[el.dataset.chart];
  if (!c) return;
  const box = el.getBoundingClientRect(), at = ((e.clientX - box.left) / box.width) * 100;
  let i = 0;
  for (let k = 1; k < c.times.length; k++) if (Math.abs(c.x(k) - at) < Math.abs(c.x(i) - at)) i = k;
  const x = c.x(i), y = c.y(c.values[i]), tip = el.querySelector('.tip');
  el.classList.add('hot');
  el.querySelector('.cur').style.left = x + '%';
  Object.assign(el.querySelector('.pt').style, { left: x + '%', top: y + '%' });
  tip.firstChild.textContent = c.fmt(c.values[i]); tip.lastChild.textContent = hm(c.times[i]);
  tip.style.left = x + '%'; tip.style.transform = `translateX(${x > 70 ? '-112%' : '12%'})`;
});

const head = (title, extra = '', ver = true) => `<header class="top"><span class="mark"></span><h1 class="cut">${title}</h1><div class="end">${extra}${ver ? `<span class="ver">v${esc(D.version)}</span>` : ''}<button class="pill-close" data-act="close">Close</button></div></header>`;
const APPS = [
  ['planner', 'Planner', 'Build your grid', 'object-group'], ['market', 'Market', 'Hardware market', 'cart-shopping'], ['storage', 'Storage', 'Hardware storage', 'boxes-stacked'],
  ['rigs', 'Rigs', 'Rig control', 'server'], ['power', 'Power', 'Power control', 'bolt'], ['cooling', 'Cooling', 'Cooling & airflow', 'wind'], null, ['wallet', 'Wallet', 'Mining wallet', 'coins'], ['facility', 'Facility', 'Facility', 'warehouse'],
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
      root.innerHTML = `<div class="screen ${still ? 'still' : ''}">${ticks}${head(ui.app === 'facility' ? (ui.ftab === 'crew' ? 'Facility crew' : 'Infrastructure') : a[2])}${rail()}<main class="body ${anim ? 'enter' : ''}">${VIEW[ui.app]()}</main></div>${keys([['Esc', 'Close']])}`;
    } else if (page === 'entrance') root.innerHTML = entranceView();
    else if (page === 'admin') root.innerHTML = adminView();
  });
  if (ui.picker) keepFocus(modalEl, () => { modalEl.innerHTML = pickerView(); });
  still = true;
  tick();
}
const keys = (list) => `<div class="keys">${list.map(([k, t, m]) => `<span><kbd class="${m ? 'main' : ''}">${k}</kbd>${t}</span>`).join('')}</div>`;

function rail() {
  const running = snap.rigs.filter((r) => r.running).length, faults = snap.rigs.filter((r) => r.fault).length;
  const badge = { market: basketCount(), rigs: faults || running, power: snap.power.tripped || snap.power.disconnected ? '!' : 0, cooling: snap.cooling.zone > 2 ? '!' : 0 };
  return `<nav class="rail">${APPS.map((a) => (a ? `<button class="${ui.app === a[0] ? 'on' : ''}" data-act="app" data-v="${a[0]}">${ic(a[3])}<span>${a[1]}</span>${badge[a[0]] ? `<em class="n ${badge[a[0]] === '!' || (a[0] === 'rigs' && faults) ? 'hot' : ''}">${badge[a[0]]}</em>` : ''}</button>` : '<hr>')).join('')}</nav>`;
}

// ── part facts ────────────────────────────────────────────────────────────
function facts(id) {
  const d = D.items[id];
  switch (d.cat) {
    case 'rack': return `${d.slots} card slots, stackable`;
    case 'generator': return `+${d.kw} kW supply`;
    case 'mobo': case 'cpu': case 'ram': return `Drives up to ${d.maxGpus} cards, ${d.watts} W${d.sync > 1 ? `, +${nf((d.sync - 1) * 100, 1)}% hashrate` : ''}`;
    case 'm2': return d.sync > 1 ? `+${nf((d.sync - 1) * 100, 1)}% hashrate, ${d.watts} W` : `Standard sync, ${d.watts} W`;
    case 'psu': return `${n0(d.supply)} W for one rack`;
    case 'cooling': return `Removes ${d.cool} kW of heat, ${d.watts} W`;
    case 'gpu': return `${d.watts} W, best on ${esc(D.coins[D.coinOrder.reduce((a, b) => (d.hash[b] > d.hash[a] ? b : a))].name)} with ${Math.max(...Object.values(d.hash))} MH/s`;
    case 'aircon': return `Removes up to ${d.cool} kW of heat, draws ${nf(d.watts / 1000, 2)} kW at most`;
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
const planItems = () => { const m = {}; for (const c of PLAN) if (c !== 'gpu' && ui.build[c]) m[ui.build[c]] = 1; for (const [i, n] of Object.entries(ui.build.gpus)) m[i] = n; return m; };
const planParts = () => Object.values(planItems()).reduce((a, b) => a + b, 0);
function planner() {
  const b = ui.build, cap = slotCap(), used = gpuCount(), pl = ui.plan, mix = Object.entries(b.gpus);
  const tiles = PLAN.map((c) => {
    const k = cat(c), id = c === 'gpu' ? (mix[0] || [])[0] : b[c];
    const name = c === 'gpu' ? (used ? (mix.length > 1 ? `${mix.length} models` : esc(D.items[id].label)) : 'Choose cards') : id ? esc(D.items[id].label) : c === 'generator' ? 'Installed supply' : 'Choose part';
    const info = c === 'gpu' ? (used ? mix.map(([i, n]) => `${n} x ${esc(D.items[i].label.replace(' Graphics', ''))}`).join(', ') : `Up to ${cap} cards in this frame`) : id ? facts(id) : c === 'generator' ? 'No extra generator' : 'Nothing selected yet';
    return `<button class="gt ${id ? 'on' : ''}" data-act="pick" data-v="${c}"><span class="gp">${id ? `<img src="img/${id}.png" alt="">` : ic(k.icon)}</span><span class="gi"><span class="lab">${k.label}</span><b class="cut ${id ? '' : 'mute'}">${name}</b><span class="mute gd">${info}</span></span>${c === 'gpu' ? `<span class="chip n ${used > cap ? 'r' : used ? 't' : ''}">${used} / ${cap}</span>` : ''}<span class="ch">${id ? 'Change' : 'Choose'}</span></button>`;
  }).join('');
  const cells = mix.flatMap(([i, n]) => Array(n).fill(i));
  const strip = `<div class="card pad"><div class="row" style="justify-content:space-between"><span class="lab">GPU mix</span><span class="sub"><b class="n">${used}</b> of <b class="n">${cap}</b> mounts used</span></div><div class="mounts" style="grid-template-columns:repeat(${cap},1fr)">${Array.from({ length: cap }, (_, i) => `<i class="${cells[i] ? 'on' : ''}" ${cells[i] ? `title="${esc(D.items[cells[i]].label)}"` : ''}></i>`).join('')}</div></div>`;
  const lp = pl ? (pl.load / Math.max(0.01, pl.capacity)) * 100 : 0, parts = planParts(), free = snap.capacity - snap.used;
  const top = pl ? Math.max(1, ...pl.coins.map((c) => c.hash)) : 1;
  const right = !pl ? empty('gauge', 'Calculating') : `
    <div class="card pad col">
      <div class="meter"><div class="row"><span class="lab">Projected facility load</span><b class="${lp > 100 ? 'red' : ''}">${nf(pl.load, 2)} <span class="mute">of ${kws(pl.capacity, 1)}</span></b></div>${bar(lp, lp > 100 ? 'bad' : lp > 85 ? 'warn' : '')}</div>
      <div class="meter"><div class="row"><span class="lab">Rack supply</span><b class="${pl.watts > pl.supply && pl.supply ? 'red' : ''}">${n0(pl.watts)} <span class="mute">of ${n0(pl.supply)} W</span></b></div>${bar(pl.supply ? (pl.watts / pl.supply) * 100 : 0, pl.watts > pl.supply ? 'bad' : '')}</div>
      <div class="meter"><div class="row"><span class="lab">Room temperature</span><b class="${pl.temp >= D.sim.fault ? 'red' : pl.temp >= D.sim.warn ? 'amber' : ''}">${nf(pl.temp, 1)} °C</b></div>${bar(((pl.temp - 15) / (D.sim.fault - 15)) * 100, pl.temp >= D.sim.fault ? 'bad' : pl.temp >= D.sim.warn ? 'warn' : '')}</div>
      <div class="seg">${D.profileOrder.map((p) => `<button class="${b.profile === p ? 'on' : ''}" data-act="plan-profile" data-v="${p}">${D.profiles[p].label}</button>`).join('')}</div>
    </div>
    <div class="card pad"><div class="row" style="justify-content:space-between"><span class="lab">Coin effectiveness</span><span class="lab">Final MH/s</span></div>
      ${pl.coins.map((c) => `<div class="coin ${pl.best === c.id ? 'best' : ''}"><span class="tk n">${tk(c.id)}</span><div class="grow"><div class="row" style="justify-content:space-between;margin-bottom:calc(5 * var(--u))"><span class="row" style="gap:calc(7 * var(--u))">${esc(c.name)}${pl.best === c.id ? chip('Best', 't') : ''}</span><span class="mute n">${usd(c.value)} / h</span></div>${bar((c.hash / top) * 100, '')}</div><b class="big">${nf(c.hash, 1)}</b></div>`).join('')}</div>
    <div class="card pad grow scroll" data-scroll="issues">${pl.issues.length ? pl.issues.map((i) => `<div class="issue">${ic(i.level === 'info' ? 'circle-info' : 'triangle-exclamation', i.level === 'bad' ? 'red' : i.level === 'warn' ? 'amber' : 'mute')}<span>${esc(i.text)}</span></div>`).join('') : `<div class="issue">${ic('circle-check', 'teal')}<span>Every part fits together. Ready to order.</span></div>`}${parts > free ? `<div class="issue">${ic('triangle-exclamation', 'amber')}<span>The storage has ${free} free spaces, this build needs ${parts}.</span></div>` : ''}</div>
    <div class="card pad col" style="gap:calc(12 * var(--u))"><div class="row"><div class="grow"><span class="lab">${parts} parts</span><b class="n" style="display:block;font-size:calc(22 * var(--u))">${usd(pl.cost)}</b></div><div style="text-align:right"><span class="lab">Electricity</span><b class="n" style="display:block;font-size:calc(15 * var(--u))">$${nf(pl.hourly || 0, 2)} / h</b></div></div>
      <div class="row"><button class="btn sq" data-act="plan-clear" title="Clear" ${pl.cost ? '' : 'disabled'}>${ic('rotate-left')}</button><button class="btn" data-act="plan-send" ${pl.cost ? '' : 'disabled'}>${ic('cart-plus')}Basket</button><button class="btn pri grow" data-act="plan-order" ${pl.cost && snap.perms.storage && parts <= free ? '' : 'disabled'}>${ic('truck-fast')}Order build</button></div></div>`;
  return `<div class="split" style="grid-template-columns:minmax(0,1fr) calc(410 * var(--u))">
    <div class="col"><div class="tiles grow">${tiles}</div>${strip}</div>
    <div class="col">${right}</div></div>`;
}
/** Hardware library: the picker over the planner */
function pickerView() {
  const sel = ui.picker, b = ui.build, cap = slotCap(), used = gpuCount(), gpu = sel === 'gpu';
  const none = sel === 'generator' ? `<button class="part ${b.generator ? '' : 'on'}" data-act="plan-none" data-v="generator"><span class="noimg">${ic('plug')}</span><h3>Installed supply</h3><div class="spec">Use what the facility already has</div><div class="foot"><b>$0</b><span class="btn sm ${b.generator ? '' : 'pri'}">${b.generator ? 'Select' : 'Selected'}</span></div></button>` : '';
  const parts = D.order.filter((i) => D.items[i].cat === sel).map((i) => {
    const d = D.items[i], q = b.gpus[i] || 0, on = gpu ? q > 0 : b[sel] === i, no = locked(i), tag = gpu ? 'div' : 'button';
    const ctrl = no ? '' : gpu ? `<span class="step"><button data-act="gpu" data-v="${i}" data-n="-1" ${q ? '' : 'disabled'}>${ic('minus')}</button><b>${q}</b><button data-act="gpu" data-v="${i}" data-n="1" ${used >= cap ? 'disabled' : ''}>${ic('plus')}</button></span>` : `<span class="btn sm ${on ? 'pri' : ''}">${on ? 'Selected' : 'Select'}</span>`;
    return `<${tag} class="part ${on ? 'on' : ''} ${no ? 'no' : ''}" ${gpu ? '' : no ? 'disabled' : `data-act="plan-pick" data-v="${i}"`}>${no ? chip(ic('lock') + `Tier ${d.tier} required`, 'w') : ''}<img src="img/${i}.png" alt=""><h3>${esc(d.label)}</h3><div class="spec">${facts(i)}</div><div class="foot"><b>${usd(d.price)}</b>${ctrl}</div>${gpu && !no ? `<button class="btn sm wide" style="margin-top:calc(8 * var(--u))" data-act="gpu-fill" data-v="${i}" ${used >= cap ? 'disabled' : ''}>Fill free mounts</button>` : ''}</${tag}>`;
  }).join('');
  return `<div class="box lib"><div class="row"><div class="grow"><span class="lab">Hardware library</span><h2>${gpu ? `Build GPU mix - <span class="n ${used > cap ? 'red' : 'teal'}">${used} / ${cap}</span>` : 'Choose ' + cat(sel).label}</h2></div>${gpu ? '<button class="btn pri" data-act="modal-no">Done</button>' : ''}<button class="pill-close" data-act="modal-no">Close</button></div><div class="parts scroll" style="padding:0" data-scroll="lib">${none}${parts}</div></div>`;
}

// ── b) market ─────────────────────────────────────────────────────────────
const basketCount = () => { let n = 0; for (const q of Object.values(ui.basket.items)) n += q; for (const [k, q] of Object.entries(ui.basket.kits)) n += q * Object.values(D.kits.find((x) => x.id === k).items).reduce((a, b) => a + b, 0); return n; };
const basketTotal = () => { let n = 0; for (const [i, q] of Object.entries(ui.basket.items)) n += q * D.items[i].price; for (const [k, q] of Object.entries(ui.basket.kits)) n += q * D.kits.find((x) => x.id === k).price; return n; };
function basketAdd(kind, id, n) {
  const m = ui.basket[kind], v = clamp((m[id] || 0) + n, 0, kind === 'kits' ? 5 : 30);
  if (v) m[id] = v; else delete m[id];
}
const tabs = (cur, act) => [['all', 'All'], ...D.tabs.map((t) => [t.id, t.label])].map(([k, t]) => `<button class="${cur === k ? 'on' : ''}" data-act="${act}" data-v="${k}">${t}</button>`).join('');
function market() {
  const can = snap.perms.storage, cnt = basketCount(), del = D.delivery, wait = Math.min(del.maxSeconds, del.baseSeconds + cnt * del.perItemSeconds), free = snap.capacity - snap.used;
  const q = (kind, id) => { const v = ui.basket[kind][id] || 0; return v ? `<span class="step"><button data-act="basket" data-k="${kind}" data-v="${id}" data-n="-1">${ic('minus')}</button><b>${v}</b><button data-act="basket" data-k="${kind}" data-v="${id}" data-n="1">${ic('plus')}</button></span>` : `<button class="btn sm" data-act="basket" data-k="${kind}" data-v="${id}" data-n="1">${ic('plus')}Add</button>`; };
  const kits = D.kits.map((k) => { const no = k.tier > snap.facility.tier; return `<div class="part ${no ? 'no' : ''}" style="flex-direction:row;align-items:center;gap:calc(14 * var(--u))">${pic(Object.keys(k.items).find((i) => D.items[i].cat === 'gpu'), 'pic')}<div class="grow"><h3>${esc(k.label)}</h3><div class="spec" style="min-height:0">${esc(k.desc)}</div><div class="foot"><b>${usd(k.price)} <s class="mute n" style="font-size:calc(11 * var(--u));font-weight:500">${usd(k.full)}</s></b>${no ? chip(ic('lock') + `Tier ${k.tier}`, 'w') : q('kits', k.id)}</div></div></div>`; }).join('');
  const list = D.order.filter((i) => ui.mcat === 'all' || D.items[i].cat === ui.mcat).map((i) => { const d = D.items[i], no = locked(i); return `<div class="part ${no ? 'no' : ''}"><img src="img/${i}.png" alt=""><h3>${esc(d.label)}</h3><div class="spec">${facts(i)}</div><div class="foot"><b>${usd(d.price)}</b>${no ? chip(ic('lock') + `Tier ${d.tier}`, 'w') : q('items', i)}</div></div>`; }).join('');
  const line = (kind, id, label, price, n) => `<div class="kv"><span class="grow"><b class="cut" style="display:block">${esc(label)}</b><span class="mute">${n} x ${usd(price)}</span></span><b>${usd(price * n)}</b><button class="btn sm sq" data-act="basket" data-k="${kind}" data-v="${id}" data-n="-99" title="Remove">${ic('xmark')}</button></div>`;
  const lines = Object.entries(ui.basket.kits).map(([k, n]) => { const x = D.kits.find((y) => y.id === k); return line('kits', k, x.label, x.price, n); }).join('') + Object.entries(ui.basket.items).map(([i, n]) => line('items', i, D.items[i].label, D.items[i].price, n)).join('');
  const orders = snap.orders.length ? snap.orders.map((o) => `<div style="padding:calc(10 * var(--u)) 0;border-bottom:1px solid var(--soft)"><div class="row" style="justify-content:space-between;margin-bottom:calc(7 * var(--u))"><span><b>${Object.values(o.items).reduce((a, b) => a + b, 0)} parts</b> <span class="mute n">${esc(o.id)}</span></span><b class="teal n" data-until="${o.ready}"></b></div><div class="bar"><i data-from="${o.at}" data-to="${o.ready}"></i></div></div>`).join('') : empty('truck', 'No deliveries on the way');
  return `<div class="split" style="grid-template-columns:minmax(0,1fr) calc(400 * var(--u))">
    <div class="col"><div class="parts" style="padding:0;flex:none">${kits}</div>
      <div class="card col grow" style="gap:0"><header style="padding:0 calc(12 * var(--u))"><div class="seg" style="border:0;background:none;padding:0">${tabs(ui.mcat, 'mcat')}</div></header>
      <div class="parts scroll grow" style="grid-template-columns:repeat(4,minmax(0,1fr))" data-scroll="market">${list}</div></div></div>
    <div class="col"><div class="card col" style="gap:0;flex:1.25"><header><span class="lab">Basket</span><span class="r">${cnt ? chip(cnt + ' parts', 't') : ''}</span></header>
      <div class="scroll grow" style="padding:calc(4 * var(--u)) calc(16 * var(--u));display:flex;flex-direction:column" data-scroll="basket">${lines || empty('cart-shopping', 'The basket is empty')}</div>
      <div style="padding:calc(14 * var(--u)) calc(16 * var(--u));border-top:1px solid var(--soft)"><div class="kv" style="padding-top:0"><span>Delivery</span><b>${cnt ? 'about ' + dur(wait) : '-'}</b></div><div class="kv"><span>Free storage</span><b class="${cnt > free ? 'red' : ''}">${free} of ${snap.capacity}</b></div>
        <div class="row" style="margin-top:calc(12 * var(--u))"><b class="grow n" style="font-size:calc(21 * var(--u))">${usd(basketTotal())}</b><button class="btn pri" data-act="order" ${cnt && can && cnt <= free ? '' : 'disabled'}>${ic('truck-fast')}Order</button></div></div></div>
      <div class="card col" style="gap:0;flex:1"><header><span class="lab">Deliveries</span><span class="r mute">${snap.orders.length ? 'Your hardware is on its way' : 'Straight into storage'}</span></header><div class="scroll grow" style="padding:0 calc(16 * var(--u));display:flex;flex-direction:column" data-scroll="orders">${orders}</div></div></div></div>`;
}

// ── c) storage ────────────────────────────────────────────────────────────
const STATE = { storage: ['Storage', 't'], inventory: ['Inventory', 'w'], installed: ['Installed', ''], placed: ['In the room', ''] };
function storage() {
  const all = snap.components, by = (s) => all.filter((c) => c.state === s).length, text = ui.sText.toLowerCase();
  const list = all.filter((c) => (ui.sState === 'all' || c.state === ui.sState) && (ui.sCat === 'all' || D.items[c.item].cat === ui.sCat) && (!text || c.serial.toLowerCase().includes(text) || D.items[c.item].label.toLowerCase().includes(text)))
    .sort((a, b) => D.order.indexOf(a.item) - D.order.indexOf(b.item) || (a.serial < b.serial ? -1 : 1));
  const cols = 'grid-template-columns:calc(38 * var(--u)) minmax(0,1.3fr) minmax(0,.8fr) minmax(0,1fr) calc(120 * var(--u)) calc(340 * var(--u))';
  const rigName = (id) => { const r = snap.rigs.find((x) => x.id === id); return r ? r.name : ''; };
  const rows = list.map((c) => {
    const d = D.items[c.item], st = STATE[c.state], sale = Math.floor(d.price * D.resell * c.cond / 100), place = cat(d.cat).place, act = [];
    if ((c.state === 'storage' || c.state === 'inventory') && place) act.push(`<button class="btn sm pri" data-act="place" data-v="${c.serial}" data-i="${c.item}" ${snap.perms.build ? '' : 'disabled'}>Place</button>`);
    if (c.state === 'storage') act.push(`<button class="btn sm" data-act="take" data-v="${c.serial}" ${snap.perms.storage ? '' : 'disabled'}>Take item</button><button class="btn sm dan" data-act="resell" data-v="${c.serial}" ${snap.perms.storage ? '' : 'disabled'}>Resell ${usd(sale)}</button>`);
    if (c.state === 'inventory') act.push(`<button class="btn sm" data-act="store" data-v="${c.serial}">Store</button>`);
    return `<div class="tr" style="${cols}">${pic(c.item)}<span class="cut"><b>${esc(d.label)}</b><br><span class="mute n">${esc(c.serial)}</span></span><span class="sub cut">${cat(d.cat).label}</span><span><span class="row" style="gap:calc(10 * var(--u))"><span class="grow">${bar(c.cond, condCls(c.cond))}</span><b class="n" style="min-width:calc(52 * var(--u));text-align:right">${nf(c.cond, 1)}%</b></span></span><span>${chip(c.state === 'installed' ? esc(rigName(c.equip)) || st[0] : st[0], st[1])}</span><span class="row" style="justify-content:flex-end;gap:calc(6 * var(--u))">${act.join('')}</span></div>`;
  }).join('');
  const f = (k, t, n) => `<button class="${ui.sState === k ? 'on' : ''}" data-act="sstate" data-v="${k}">${t} ${n}</button>`;
  return `<div style="display:grid;grid-template-columns:repeat(4,1fr);gap:calc(14 * var(--u))">
      <div class="card stat"><span class="lab">Storage used</span><b>${snap.used}<small>of ${snap.capacity}</small></b><div style="margin-top:calc(8 * var(--u))">${bar((snap.used / snap.capacity) * 100, snap.used >= snap.capacity ? 'bad' : snap.used / snap.capacity > .85 ? 'warn' : '')}</div></div>
      <div class="card stat"><span class="lab">In storage</span><b>${by('storage')}</b><p>Ready to place or install</p></div>
      <div class="card stat"><span class="lab">In use</span><b>${by('installed') + by('placed')}</b><p>${by('installed')} installed, ${by('placed')} in the room</p></div>
      <div class="card stat"><span class="lab">On you</span><b>${by('inventory')}</b><p>Parts in your inventory</p></div></div>
    <div class="card col grow" style="gap:0"><header style="height:calc(54 * var(--u))"><div class="seg">${f('all', 'All', all.length)}${f('storage', 'Storage', by('storage'))}${f('inventory', 'Inventory', by('inventory'))}${f('installed', 'Installed', by('installed'))}${f('placed', 'Room', by('placed'))}</div>
      <div class="r"><input class="in" style="width:calc(230 * var(--u))" data-key="stext" data-in="sText" placeholder="Search model or serial" value="${esc(ui.sText)}"></div></header>
      <div class="tabs"><div class="seg">${tabs(ui.sCat, 'scat')}</div></div>
      <div class="tr th" style="${cols}"><span></span><span>Hardware and serial</span><span>Category</span><span>Condition</span><span>State</span><span style="text-align:right">Item actions</span></div>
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
  const left = L.map((x) => `<button class="rig ${x.id === r.id ? 'on' : ''}" data-act="rig" data-v="${x.id}"><div class="row">${rigDot(x)}<b class="grow cut">${esc(x.name)}</b><b class="n">${x.running ? nf(x.hash[x.coin], 0) + ' <span class="mute">MH/s</span>' : ''}</b></div><div class="row mute" style="margin-top:calc(4 * var(--u));font-size:calc(11.5 * var(--u));padding-left:calc(17 * var(--u))"><span class="grow cut">${rigText(x)}</span><span>${x.gpus} / ${x.slots}</span></div></button>`).join('');
  const primary = r.running ? `<button class="btn dan" data-act="rig-off" ${can ? '' : 'disabled'}>${ic('stop')}Stop</button>`
    : r.booted ? `<button class="btn pri" data-act="rig-on" ${can ? '' : 'disabled'}>${ic('play')}Start</button>`
      : `<button class="btn pri" data-act="rig-boot" ${can && !miss.length ? '' : 'disabled'}>${ic('power-off')}First boot</button>`;
  const st = (l, v, u, p = '', c = '') => `<div class="card stat"><span class="lab">${l}</span><b class="${c}">${v}<small>${u}</small></b><p>${p}</p></div>`;
  const top = Math.max(1, ...D.coinOrder.map((c) => r.hash[c]));
  const slots = [...D.steps.filter((s) => s !== 'gpu').map((s) => [s, cat(s).label]), ...Array.from({ length: r.slots }, (_, i) => ['gpu_' + String(i + 1).padStart(2, '0'), 'Card ' + (i + 1)])];
  const parts = slots.filter(([s]) => !s.startsWith('gpu') || r.parts[s]).map(([s, l]) => { const p = r.parts[s]; return `<div class="kv"><span class="grow cut">${p ? `<b>${esc(D.items[p.item].label)}</b> <span class="mute n">${esc(p.serial)}</span>` : `${l} <span class="amber">missing</span>`}</span>${p ? `<span style="width:calc(70 * var(--u))">${bar(p.cond, condCls(p.cond))}</span><b style="min-width:calc(48 * var(--u));text-align:right">${nf(p.cond, 1)}%</b>` : ''}</div>`; }).join('');
  return `<div class="split" style="grid-template-columns:calc(310 * var(--u)) minmax(0,1fr) calc(400 * var(--u))">
    <div class="card col" style="gap:0"><header><span class="lab">Racks</span><span class="r">${chip(nf(total, 0) + ' MH/s', total ? 't' : '')}</span></header><div class="scroll grow" data-scroll="rigs">${left}</div></div>
    <div class="col"><div class="card pad row">${pic(r.item, 'pic')}<div class="grow"><b style="font-size:calc(17 * var(--u))">${esc(r.name)}</b><div class="${r.fault ? 'red' : 'mute'}">${esc(d.label)}, ${rigText(r)}</div></div>${primary}</div>
      <div style="display:grid;grid-template-columns:repeat(4,1fr);gap:calc(14 * var(--u))">${st('Hashrate', nf(r.running ? r.hash[r.coin] : 0, 1), 'MH/s', r.running ? `${usd(r.value)} per hour` : 'Not running')}${st('Power', nf(r.watts / 1000, 2), 'kW', `of ${nf(r.supply / 1000, 1)} kW supply`)}${st('Temperature', nf(r.temp, 0), '°C', `Room ${nf(snap.power.temp, 1)} °C`, snap.power.temp >= D.sim.throttle ? 'red' : snap.power.temp >= D.sim.warn ? 'amber' : '')}${st('Condition', nf(r.cond, 1), '%', `Average ${nf(r.avg, 1)}%`, r.cond < 20 ? 'red' : r.cond < 60 ? 'amber' : '')}</div>
      <div class="card pad"><span class="lab">Profile</span><div style="display:grid;grid-template-columns:repeat(3,1fr);gap:calc(10 * var(--u));margin-top:calc(10 * var(--u))">${D.profileOrder.map((p) => { const x = D.profiles[p], s = (v) => (v === 1 ? '100%' : Math.round(v * 100) + '%'); return `<button class="opt ${r.profile === p ? 'on' : ''}" data-act="rig-profile" data-v="${p}" ${can ? '' : 'disabled'}><b>${x.label}</b><dl><dt>Hash</dt><dt>Power</dt><dt>Wear</dt><dd>${s(x.hash)}</dd><dd>${s(x.watts)}</dd><dd>${s(x.wear)}</dd></dl></button>`; }).join('')}</div></div>
      <div class="card pad grow scroll" data-scroll="coins"><div class="row" style="justify-content:space-between"><span class="lab">Coin</span><span class="lab">MH/s</span></div>${D.coinOrder.map((c) => `<button class="coin ${r.coin === c ? 'on' : ''}" style="width:100%;text-align:left" data-act="rig-coin" data-v="${c}" ${can ? '' : 'disabled'}><span class="tk n">${tk(c)}</span><span class="grow"><span class="row" style="justify-content:space-between;margin-bottom:calc(5 * var(--u))"><span class="row" style="gap:calc(7 * var(--u))">${esc(D.coins[c].name)}${r.best === c ? chip('Best', 't') : ''}${r.coin === c ? chip('Mining', 'g') : ''}</span><span class="mute n">${usdc(snap.prices[c].price)}</span></span>${bar((r.hash[c] / top) * 100)}</span><b class="big">${nf(r.hash[c], 1)}</b></button>`).join('')}</div></div>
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
const statBox = (l, v, u, t, c = '') => `<div class="card stat"><span class="lab">${l}</span><b class="${c}">${v}<small>${u}</small></b><p>${t}</p></div>`;
/** Units of these kinds: standing in the room first, then the ones waiting in storage */
function unitRows(cats, value) {
  const can = snap.perms, off = snap.power.tripped || snap.power.disconnected;
  const here = snap.units.filter((x) => cats.includes(x.cat)).map((x) => ({ ...x, here: true }));
  const stock = snap.components.filter((c) => (c.state === 'storage' || c.state === 'inventory') && cats.includes(D.items[c.item].cat)).map((c) => ({ id: c.serial, item: c.item, cond: c.cond, state: c.state }));
  return [...here, ...stock].map((x) => {
    const d = D.items[x.item];
    const act = x.here ? `<button class="sw ${x.on ? 'on' : ''}" data-act="unit" data-v="${x.id}" data-n="${x.on ? 0 : 1}" title="${x.on ? 'Disable' : 'Enable'}" ${can.rigs ? '' : 'disabled'}></button><button class="btn sm" data-act="unit-store" data-v="${x.id}" ${can.build ? '' : 'disabled'}>Return to storage</button>`
      : `<button class="btn sm pri" data-act="place" data-v="${x.id}" data-i="${x.item}" ${can.build ? '' : 'disabled'}>${ic('arrow-down')}Install</button>`;
    return `<div class="unit ${x.here && x.on && !off ? 'on' : ''}">${pic(x.item)}<div class="grow"><b class="cut" style="display:block">${esc(d.label)}</b><span class="mute n cut" style="display:block">${esc(x.id)}</span></div><div class="uv"><b class="n">${value(d)}</b><span class="mute n">${nf(x.cond, 1)}%</span></div>${chip(x.here ? (x.on ? 'Enabled' : 'Disabled') : x.state === 'inventory' ? 'Inventory' : 'Storage', x.here && x.on ? 't' : '')}<div class="ua">${act}</div></div>`;
  }).join('');
}
function power() {
  const p = snap.power, pct = (p.load / Math.max(.01, p.capacity)) * 100, C = 2 * Math.PI * 45, dead = p.tripped || p.disconnected, cls = dead || pct > 100 ? 'bad' : pct > 85 ? 'warn' : '', [lv, lu] = pw(p.load), h = snap.history;
  const uses = dead ? [] : [...snap.rigs.filter((r) => r.running).map((r) => ['server', r.name, `${D.profiles[r.profile].label}, ${r.gpus} cards`, r.watts / 1000]),
    ...snap.units.filter((c) => c.cat === 'cooling' && c.on).map((c) => ['fan', D.items[c.item].label, 'Standing in the room', D.items[c.item].watts / 1000])];
  if (!dead && snap.cooling.airDraw > 0) uses.push(['wind', 'Air coolers', `Running at ${n0(snap.cooling.duty * 100)}%`, snap.cooling.airDraw]);
  if (!dead) uses.push(['lightbulb', 'Building', 'Lights, laptop and network', Math.max(0, p.load - uses.reduce((a, x) => a + x[3], 0))]);
  const use = uses.map(([i, t, d, kw]) => `<div class="kv"><span class="tile off" style="width:calc(30 * var(--u));height:calc(30 * var(--u))">${ic(i)}</span><span class="grow cut"><b>${esc(t)}</b><br><span class="mute">${d}</span></span><span style="width:calc(130 * var(--u))">${bar((kw / Math.max(.01, p.load)) * 100)}</span><b style="min-width:calc(74 * var(--u));text-align:right">${kws(kw)}</b></div>`).join('');
  const state = p.disconnected ? chip('Disconnected', 'r') : p.tripped ? chip('Breaker tripped', 'r') : pct > 85 ? chip(ic('triangle-exclamation') + 'Low headroom', 'w') : chip('Supply on', 'g');
  const gens = unitRows(['generator'], (d) => `${d.kw} kW`);
  return `<div class="split" style="grid-template-columns:calc(350 * var(--u)) minmax(0,1fr) calc(410 * var(--u))">
    <div class="card col" style="gap:0"><header><span class="lab">Breaker load</span><span class="r">${state}</span></header><div class="grow" style="display:flex;flex-direction:column;align-items:center;justify-content:center;gap:calc(22 * var(--u))">
      <div class="ring"><svg viewBox="0 0 100 100"><circle cx="50" cy="50" r="45"/><circle class="v ${cls}" cx="50" cy="50" r="45" stroke-dasharray="${C}" stroke-dashoffset="${C * (1 - clamp(pct, 0, 100) / 100)}"/></svg><div><b>${n0(pct)}<small>%</small></b><span class="mute n">${kws(p.load)}</span></div></div>
      ${p.tripped ? `<button class="btn pri" data-act="breaker" ${snap.perms.rigs ? '' : 'disabled'}>${ic('rotate-right')}Reset breaker</button>` : `<span class="sub"><b class="n">${kws(Math.max(0, p.capacity - p.load))}</b> free</span>`}</div>
      <div style="padding:calc(4 * var(--u)) calc(16 * var(--u)) calc(8 * var(--u));border-top:1px solid var(--soft)"><div class="kv"><span>Grid supply</span><b>${kws(p.grid, 1)}</b></div><div class="kv"><span>Generators</span><b>${kws(p.generators, 1)}</b></div><div class="kv"><span>Total supply</span><b>${kws(p.capacity, 1)}</b></div></div></div>
    <div class="col"><div style="display:grid;grid-template-columns:repeat(3,1fr);gap:calc(14 * var(--u))">${statBox('Active draw', lv, lu, `of ${kws(p.capacity, 1)}`, cls === 'bad' ? 'red' : '')}${statBox('Operating cost', '$' + nf(p.cost || 0, 2), '/ h', `$${nf((p.cost || 0) * 24, 0)} per day`)}${statBox('Rigs online', p.online, `of ${p.rigs}`, p.online ? 'Mining' : 'Nothing is running')}</div>
      <div class="card col" style="gap:0;flex:1.15"><header><span class="lab">Generators</span><span class="r mute">${snap.units.filter((x) => x.cat === 'generator' && x.on).length} enabled</span></header><div class="scroll grow" style="display:flex;flex-direction:column" data-scroll="gens">${gens || empty('plug-circle-bolt', 'No generators here. Order one in the market.')}</div></div>
      <div class="card col" style="gap:0;flex:1"><header><span class="lab">Where the power goes</span></header><div class="scroll grow" style="padding:0 calc(16 * var(--u));display:flex;flex-direction:column" data-scroll="use">${use || empty('plug', 'The supply is off')}</div></div></div>
    <div class="col"><div class="card col" style="gap:0;flex:none"><header><span class="lab">Electricity account</span><span class="r">${p.disconnected ? chip('Pay to reconnect', 'r') : ''}</span></header><div style="padding:calc(14 * var(--u)) calc(16 * var(--u)) calc(16 * var(--u))">
      <div class="row"><div class="grow"><span class="lab">Open bill</span><b style="display:block;font-size:calc(32 * var(--u));font-weight:700;line-height:1.2" class="n ${p.bill >= p.floor ? 'red' : ''}">$${nf(p.bill, 2)}</b></div><button class="btn pri" data-act="pay" ${p.bill >= 1 && snap.perms.power ? '' : 'disabled'}>${ic('receipt')}Pay</button></div><div style="margin:calc(10 * var(--u)) 0 calc(4 * var(--u))">${bar((p.bill / Math.max(1, p.floor)) * 100, p.bill >= p.floor ? 'bad' : p.bill > p.floor * .7 ? 'warn' : '')}</div>
      <div class="kv"><span>Recorded energy</span><b>${nf(p.kwh, 2)} kWh</b></div><div class="kv"><span>Base rate</span><b>$${nf(p.rate, 2)} / kWh</b></div><div class="kv"><span>Next review</span><b data-until="${p.next}" data-clock="1"></b></div><div class="kv"><span>Disconnection from</span><b>${usd(p.floor)}</b></div>
      <div class="kv" style="border:0;padding-bottom:0"><span>Auto-pay<br><span class="mute" style="font-size:calc(11 * var(--u))">Pays every review from the owner's bank</span></span><button class="sw ${p.autopay ? 'on' : ''}" data-act="autopay" ${snap.role === 'owner' ? '' : 'disabled'}></button></div></div></div>
      <div class="card col grow" style="gap:0"><header><span class="lab">Power cost</span><span class="r mute">per hour</span></header>${chart('cost', h.t, h.cost, { digits: 2, pre: '$', span: .2, zero: true })}</div></div></div>`;
}

// ── cooling ───────────────────────────────────────────────────────────────
const ZONE = [['Optimal', 'z1', 't'], ['Warm', 'z2', 'w'], ['Hot', 'z3', 'o'], ['Critical', 'z4', 'r']];
function cooling() {
  const c = snap.cooling, S = D.sim, h = snap.history, z = ZONE[c.zone - 1], lo = Math.min(18, S.ambient - 3), hi = S.fault + 4, edge = [lo, S.warm, S.warn, S.throttle, hi], delta = c.temp - c.ambient;
  const range = [`below ${n0(S.warm)}°`, `${n0(S.warm)} - ${n0(S.warn)}°`, `${n0(S.warn)} - ${n0(S.throttle)}°`, `from ${n0(S.throttle)}°`];
  const cell = (l, v, u, t, k = '') => `<div><span class="lab">${l}</span><b class="n ${k}">${v}<small>${u}</small></b><span class="mute">${t}</span></div>`;
  const racks = snap.components.filter((x) => x.state === 'installed' && D.items[x.item].cat === 'cooling').map((x) => { const r = snap.rigs.find((y) => y.id === x.equip) || {}, d = D.items[x.item]; return `<div class="unit ${r.running ? 'on' : ''}">${pic(x.item)}<div class="grow"><b class="cut" style="display:block">${esc(d.label)}</b><span class="mute n cut" style="display:block">${esc(x.serial)}</span></div><div class="uv"><b class="n">${d.cool} kW</b><span class="mute n">${nf(x.cond, 1)}%</span></div>${chip(esc(r.name || 'Rack'), r.running ? 't' : '')}<div class="ua"><span class="mute">Runs with the rig</span></div></div>`; }).join('');
  const list = unitRows(['aircon', 'cooling'], (d) => `${d.cool} kW`) + racks;
  return `<div style="display:grid;grid-template-columns:calc(640 * var(--u)) minmax(0,1fr);gap:calc(14 * var(--u));height:calc(420 * var(--u));flex:none">
    <div class="card col" style="gap:0"><header><span class="lab">Room temperature</span><span class="r">${chip(z[0], z[2])}</span></header>
      <div class="grow" style="padding:calc(18 * var(--u)) calc(20 * var(--u));display:flex;flex-direction:column;justify-content:space-between"><div class="row" style="align-items:flex-end"><b class="n hero">${nf(c.temp, 1)}<small>°C</small></b><span class="grow"></span><div style="text-align:right"><span class="lab">Baseline ${nf(c.ambient, 0)} °C</span><b class="n" style="display:block;font-size:calc(18 * var(--u))">${delta >= 0 ? '+' : ''}${nf(delta, 1)}°</b><span class="mute">Settles at <b class="n">${nf(c.target, 1)} °C</b></span></div></div>
        <div class="zones"><i class="mk" style="left:${clamp(((c.temp - lo) / (hi - lo)) * 100, 0, 100)}%"></i>${ZONE.map((q, i) => `<div class="${q[1]} ${c.zone === i + 1 ? 'on' : ''}" style="flex:${edge[i + 1] - edge[i]}"><i></i><b>${q[0]}</b><span class="n">${range[i]}</span></div>`).join('')}</div></div>
      <div class="cells">${cell('Rack heat', nf(c.heat, 1), 'kW', 'to remove')}${cell('Capacity', nf(c.capacity, 1), 'kW', `${nf(c.building, 1)} from the building`)}${cell('Reserve', (c.reserve > 0 ? '+' : '') + nf(c.reserve, 1), 'kW', c.reserve < 0 ? 'The room warms up' : 'Enough cooling', c.reserve < 0 ? 'amber' : '')}${cell('Live AC draw', nf(c.airDraw, 2), 'kW', c.airMax ? `${n0(c.duty * 100)}% of ${nf(c.airMax, 2)} kW` : 'No air coolers')}</div></div>
    <div class="card col" style="gap:0"><header><span class="lab">Temperature history</span><span class="r mute">${h.t.length > 1 ? `${h.t.length} samples` : ''}</span></header>${chart('temp', h.t, h.temp, { digits: 1, unit: '°', span: 6, mark: { at: S.warn, label: `Hot from ${n0(S.warn)}°` } })}</div></div>
    <div class="card col grow" style="gap:0"><header><span class="lab">Cooling units</span><span class="r mute">Air coolers follow the demand, so you only pay for what they draw</span></header><div class="scroll grow ${list ? 'ucards' : ''}" style="${list ? '' : 'display:flex'}" data-scroll="units">${list || empty('wind', 'No cooling units yet. Order one in the market.')}</div></div>`;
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
    return `<div class="card pad col" style="gap:calc(14 * var(--u))"><div class="row"><span class="tk n teal" style="background:rgba(var(--a) / .15)">${tk(c)}</span><b class="grow" style="font-size:calc(16 * var(--u))">${esc(D.coins[c].name)}</b>${chip((ch >= 0 ? '+' : '') + nf(ch, 1) + '%', ch >= 0 ? 'g' : 'w')}</div>${spark(h)}
      <div><div class="kv"><span>Price</span><b>${usdc(p)}</b></div><div class="kv"><span>Balance</span><b>${nf(w[c], 4)} ${tk(c)}</b></div><div class="kv"><span>Market value</span><b>${usd(w[c] * p)}</b></div></div>
      <div class="fld" style="margin-top:auto"><span class="lab">Amount to sell</span><div class="row" style="gap:calc(6 * var(--u))"><input class="in n" inputmode="decimal" data-key="sell-${c}" data-sell="${c}" placeholder="0.0000" value="${esc(amt)}"><button class="btn" data-act="max" data-v="${c}" ${w[c] > 0 ? '' : 'disabled'}>Max</button></div></div>
      <button class="btn pri wide" data-act="sell" data-v="${c}" data-get="${c}" ${can && get >= 1 && +amt <= w[c] + 1e-6 ? '' : 'disabled'}>Sell${get >= 1 ? ' for ' + usd(get) : ''}</button></div>`;
  }).join('');
  return `<div class="card pad row"><span class="tile">${ic('coins')}</span><div class="grow"><span class="lab">Estimated value</span><b class="n" style="display:block;font-size:calc(26 * var(--u));font-weight:800;line-height:1.2">${usd(total)}</b></div><span class="mute">Sales go to your bank account. ${nf(D.sellFee * 100, 1)}% market fee.</span></div>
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
    const tier = `<div class="card pad col" style="gap:calc(12 * var(--u));border-color:rgba(var(--a) / .4)"><div class="row"><span class="tile">${ic('building')}</span><div class="grow"><b style="font-size:calc(15 * var(--u))">Facility tier</b><div class="mute">Unlocks hardware and levels</div></div>${chip(`Tier ${f.tier}`, 't')}</div><div class="pips">${Array.from({ length: D.maxTier }, (_, n) => `<i class="${n < f.tier ? 'on' : n >= f.maxTier ? 'cap' : ''}"></i>`).join('')}</div><div><div class="kv"><span>Highest tier here</span><b>Tier ${f.maxTier}</b></div><div class="kv"><span>Racks</span><b>${snap.rigs.length} of ${Object.values(D.tierRacks)[f.tier - 1]}</b></div></div><button class="btn wide ${f.tierPrice ? 'pri' : ''}" style="margin-top:auto" data-act="tier" ${own && f.tierPrice ? '' : 'disabled'}>${f.tierPrice ? `Tier ${f.tier + 1} for ${usd(f.tierPrice)}` : 'Fully expanded'}</button></div>`;
    return `${tabs}<div class="grow" style="display:grid;grid-template-columns:repeat(4,1fr);grid-auto-rows:minmax(0,1fr);gap:calc(14 * var(--u))">${tier}${cards}</div>`;
  }
  const crew = snap.crew.map((m) => `<div class="tr" style="grid-template-columns:calc(36 * var(--u)) minmax(0,1fr) calc(470 * var(--u)) calc(100 * var(--u));height:calc(60 * var(--u))"><span class="tile off">${ic('user')}</span><span class="cut"><b>${esc(m.name)}</b><br><span class="mute">${m.accepted ? 'Member' : 'Invitation sent'}</span></span>${permSet(obj(m.perms), `data-act="perm" data-v="${esc(m.id)}"`, !own)}<span style="text-align:right"><button class="btn sm dan" data-act="kick" data-v="${esc(m.id)}" ${own ? '' : 'disabled'}>Remove</button></span></div>`).join('');
  return `${tabs}<div class="split" style="grid-template-columns:minmax(0,1fr) calc(400 * var(--u))">
    <div class="card col" style="gap:0"><header><span class="lab">Crew</span><span class="r">${chip(`${snap.crew.length} of ${f.crewMax} seats`)}</span></header><div class="tr" style="grid-template-columns:calc(36 * var(--u)) minmax(0,1fr) auto;height:calc(60 * var(--u))"><span class="tile">${ic('crown')}</span><span><b>${esc(f.owner || 'No owner')}</b><br><span class="mute">Owner</span></span>${chip('Full access', 't')}</div><div class="scroll grow" style="display:flex;flex-direction:column" data-scroll="crew">${crew || empty('user-plus', 'Nobody else has access yet')}</div></div>
    <div class="card pad col" style="align-self:start;gap:calc(16 * var(--u))"><span class="lab">Invite somebody</span><div class="fld"><span class="lab">Player ID</span><input class="in" inputmode="numeric" data-key="inv" data-inv="1" placeholder="Server ID" value="${esc(ui.invite.target)}" ${own ? '' : 'disabled'}></div><div class="fld"><span class="lab">Permissions</span>${permSet(ui.invite.perms, 'data-act="inv-perm"', !own)}</div><button class="btn pri wide" data-act="invite" ${own ? '' : 'disabled'}>${ic('paper-plane')}Send invitation</button><div class="issue">${ic('circle-info', 'mute')}<span>They have to stand at the entrance, and answer there.</span></div></div></div>`;
}
const VIEW = { planner, market, storage, rigs, power, cooling, wallet, facility };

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
async function adminGear(id) {
  const r = await post('request', { name: 'admin:gear', args: { id } });
  if (r && r.ok && admin.sel === id) { const g = Array.isArray(r.data.gear) ? r.data.gear : []; for (const e of g) e.parts = Array.isArray(e.parts) ? e.parts : []; admin.gear = { id, list: g, stored: r.data.stored }; if (page === 'admin') render(); }
}
function adminPick(id) { if (admin.sel !== id) admin.gear = null; if (id) adminGear(id); admin.sel = id; const f = admin.list.find((x) => x.id === id); admin.form = f ? toForm(f) : blank(); }
const adminHead = () => head(admin.tab === 'economy' ? 'Server economy' : 'Facility registry', `<div class="seg"><button class="${admin.tab === 'registry' ? 'on' : ''}" data-act="a-tab" data-v="registry">Facility registry</button><button class="${admin.tab === 'economy' ? 'on' : ''}" data-act="a-tab" data-v="economy">Server economy</button></div>`);
function gearView(live) {
  const g = admin.gear && admin.gear.id === live.id ? admin.gear : null;
  if (!g) return '';
  const rows = g.list.map((e) => { const d = D.items[e.item], low = Math.min(e.cond, ...e.parts.map((p) => p.cond)); const open = admin.open === e.id; return `<button class="gear" data-act="a-gear" data-v="${e.id}" ${e.parts.length ? '' : 'disabled style="opacity:1"'}>${pic(e.item)}<span class="grow"><b class="cut" style="display:block">${esc(e.name || d.label)}</b><span class="mute n">${esc(e.id)}</span></span><span class="sub cut">${e.parts.length ? `${ic(open ? 'chevron-down' : 'chevron-right')} ${e.parts.length} parts` : cat(d.cat).label}</span><span class="row" style="gap:calc(8 * var(--u));width:calc(130 * var(--u))"><span class="grow">${bar(low, condCls(low))}</span><b class="n">${nf(low, 1)}%</b></span><span style="text-align:right">${chip(e.running ? 'Running' : e.off ? 'Disabled' : e.name ? 'Stopped' : 'Placed', e.running ? 't' : '')}</span></button>${open ? `<div class="gparts">${e.parts.map((p) => `<div><span class="grow cut">${esc(D.items[p.item].label)}</span><span class="mute n">${esc(p.serial)}</span><b class="n ${p.cond < 20 ? 'red' : p.cond < 60 ? 'amber' : ''}">${nf(p.cond, 1)}%</b></div>`).join('')}</div>` : ''}`; }).join('');
  return `<div class="card"><header><span class="lab">Installed gear</span><span class="r mute">${g.list.length} in the room, ${g.stored} parts in storage</span></header><div class="scroll" style="max-height:calc(230 * var(--u))" data-scroll="gear">${rows || `<div class="issue" style="padding:calc(14 * var(--u)) calc(16 * var(--u))">${ic('box-open', 'mute')}<span>Nothing is placed in this facility.</span></div>`}</div></div>`;
}

// ── server economy ────────────────────────────────────────────────────────
const GENERAL = { // key: [name, what it does, slider end, step, unit, shown as percent]
  rate: ['Electricity rate', 'Price of one kWh', 150, .5, '$'], generatorFactor: ['Generator energy', 'What a kWh from own generators costs compared to the grid', 2, .05, 'x'], floor: ['Disconnection', 'Open bill at which the power is cut', 20000, 100, '$'], reviewHours: ['Bill review', 'Hours between two reviews', 168, .25, 'h'],
  output: ['Mining output', 'Coins mined by every rig', 5, .05, 'x'], sellFee: ['Market fee', 'Kept from every coin sale', .5, .005, '%', 1], resell: ['Resale value', 'Paid for used parts at 100% condition', 1, .01, '%', 1], delivery: ['Delivery time', 'Base time of an order', 1800, 10, 's'], wear: ['Hardware wear', 'How fast parts lose condition', 5, .05, 'x'], heat: ['Heat', 'How much missing cooling warms a room', 3, .05, 'x'],
};
const SECTIONS = [['general', 'General', 'sliders'], ['tiers', 'Tier limits', 'building'], ['coins', 'Coin market', 'coins'], ['items', 'Hardware prices', 'microchip'], ['infra', 'Upgrade prices', 'arrow-up-right-dots']];
const ecoGet = (o, path) => path.split('.').reduce((x, k) => x[k], o);
const clone = (v) => JSON.parse(JSON.stringify(v));
const ecoForm = (e) => ({ ...clone(e.now), quotes: clone(e.quotes) });
const ecoDirty = (sec) => { const a = ecoForm(admin.eco), b = admin.ef, d = (k) => JSON.stringify(a[k]) !== JSON.stringify(b[k]); return sec ? d(sec) || (sec === 'coins' && d('quotes')) : SECTIONS.some((s) => ecoDirty(s[0])); };
function ecoView() {
  if (!admin.ef) return `<div class="screen admin ${still ? 'still' : ''}">${ticks}${adminHead()}${empty('circle-notch', 'Loading')}</div>${keys([['Esc', 'Close']])}`;
  const f = admin.ef, num = (path, extra = '', scale = 1) => `<input class="in n" type="number" step="any" min="0" data-key="e-${path}" data-e="${path}" data-scale="${scale}" value="${+(ecoGet(f, path) * scale).toFixed(4)}" ${extra}>`;
  const sec = {
    general: () => `<div class="eg">${Object.entries(GENERAL).map(([k, [t, d, max, step, unit, pct]]) => { const s = pct ? 100 : 1, p = 'general.' + k; return `<div class="card pad col" style="gap:calc(10 * var(--u))"><div class="row"><div class="grow"><b>${t}</b><div class="mute">${d}</div></div><span class="ei">${num(p, '', s)}<span class="mute">${unit}</span></span></div><input class="sl" type="range" min="0" max="${max * s}" step="${step * s}" data-e="${p}" data-scale="${s}" value="${ecoGet(f, p) * s}" style="--p:${clamp((ecoGet(f, p) / max) * 100, 0, 100)}%"></div>`; }).join('')}</div>`,
    tiers: () => `<div class="card"><div class="tr th" style="grid-template-columns:1fr 1fr 1fr"><span>Tier</span><span>Upgrade price</span><span>Racks at most</span></div>${f.tiers.map((_, i) => `<div class="tr" style="grid-template-columns:1fr 1fr 1fr;height:calc(58 * var(--u))"><b>Tier <span class="n">${i + 1}</span></b>${num(`tiers.${i}.price`, i ? '' : 'disabled')}${num(`tiers.${i}.racks`)}</div>`).join('')}</div>`,
    coins: () => { const g = 'grid-template-columns:1.3fr repeat(6,1fr)'; return `<div class="card"><div class="tr th" style="${g}"><span>Coin</span><span>Price now</span><span>Base price</span><span>Lowest</span><span>Highest</span><span>Per GH/s hour</span><span>Swing</span></div>${D.coinOrder.map((c) => `<div class="tr" style="${g};height:calc(62 * var(--u))"><span class="row"><span class="tk n">${tk(c)}</span><b class="cut">${esc(D.coins[c].name)}</b></span>${num('quotes.' + c)}${['price', 'min', 'max', 'yield', 'swing'].map((k) => num(`coins.${c}.${k}`)).join('')}</div>`).join('')}</div><div class="issue">${ic('circle-info', 'mute')}<span>The price moves by itself between the lowest and the highest value. "Swing" is the largest step, 0.05 means 5%.</span></div>`; },
    items: () => D.tabs.map((t) => `<div><span class="lab">${t.label}</span><div class="ep">${D.order.filter((i) => D.items[i].cat === t.id).map((i) => `<label class="card">${pic(i)}<span class="grow cut">${esc(D.items[i].label)}</span>${num('items.' + i)}</label>`).join('')}</div></div>`).join(''),
    infra: () => `<div class="ep">${D.infraOrder.map((k) => `<label class="card"><span class="tile">${ic(D.infra[k].icon)}</span><span class="grow cut">${D.infra[k].label}</span>${num('infra.' + k)}</label>`).join('')}</div><div class="issue">${ic('circle-info', 'mute')}<span>Price of the first upgrade. Every further level costs ${nf(D.factor, 1)} times as much.</span></div>`,
  };
  const cur = SECTIONS.find((x) => x[0] === admin.sec);
  return `<div class="screen admin ${still ? 'still' : ''}">${ticks}${adminHead()}<div class="cols"><aside class="side"><div class="grp"><span class="lab">Sections</span></div>${SECTIONS.map(([k, t, i]) => `<button class="rig ${admin.sec === k ? 'on' : ''}" data-act="e-sec" data-v="${k}"><div class="row">${ic(i, admin.sec === k ? 'teal' : 'mute')}<b class="grow">${t}</b><span class="dot ${ecoDirty(k) ? 'warn' : ''}" data-dirty="${k}" style="${ecoDirty(k) ? '' : 'visibility:hidden'}"></span></div></button>`).join('')}<div class="grow"></div><div style="padding:calc(16 * var(--u))" class="col"><div class="issue">${ic('circle-info', 'mute')}<span>Changes apply right away for every facility and stay after a restart. Open orders keep their price.</span></div><button class="btn wide" data-act="e-reset">${ic('rotate-left')}Back to config</button></div></aside>
    <section style="display:flex;flex-direction:column;min-height:0"><div class="scroll grow" style="padding:calc(20 * var(--u)) calc(24 * var(--u));display:flex;flex-direction:column;gap:calc(16 * var(--u))" data-scroll="eco-${admin.sec}"><b style="font-size:calc(17 * var(--u))">${cur[1]}</b>${sec[admin.sec]()}</div><div class="row" style="justify-content:flex-end;padding:calc(14 * var(--u)) calc(24 * var(--u));border-top:1px solid var(--soft)"><button class="btn" id="eundo" data-act="e-undo" ${ecoDirty() ? '' : 'disabled'}>Discard</button><button class="btn pri" id="esave" data-act="e-save" ${ecoDirty() ? '' : 'disabled'}>${ic('floppy-disk')}Save economy</button></div></section></div></div>${keys([['Esc', 'Close']])}`;
}
function ecoTake(d) { d.now.tiers = Object.values(d.now.tiers); d.defaults.tiers = Object.values(d.defaults.tiers); admin.eco = d; admin.ef = ecoForm(d); }
function ecoInput(t) {
  const path = t.dataset.e.split('.'), k = path.pop(), s = +t.dataset.scale || 1, v = t.value === '' ? NaN : +t.value / s;
  let o = admin.ef; for (const x of path) o = o[x];
  o[k] = +v.toFixed(8);
  root.querySelectorAll(`[data-e="${t.dataset.e}"]`).forEach((e) => { if (e !== t && !Number.isNaN(v)) e.value = +(v * s).toFixed(4); if (e.type === 'range') e.style.setProperty('--p', clamp((v * s / +e.max) * 100 || 0, 0, 100) + '%'); });
  const d = ecoDirty(); $('esave').disabled = $('eundo').disabled = !d;
  root.querySelectorAll('[data-dirty]').forEach((e) => { const x = ecoDirty(e.dataset.dirty); e.className = 'dot ' + (x ? 'warn' : ''); e.style.visibility = x ? '' : 'hidden'; });
}

function adminView() {
  if (admin.tab === 'economy') return ecoView();
  const a = admin, f = a.form, live = a.list.find((x) => x.id === f.id), t = a.text.toLowerCase();
  const list = a.list.filter((x) => !t || `${x.id} ${x.label} ${x.ownerName || ''} ${x.job || ''} ${x.gang || ''}`.toLowerCase().includes(t));
  const inp = (path, type = 'text', extra = '') => `<input class="in" type="${type}" data-key="f-${path}" data-f="${path}" value="${esc(path.split('.').reduce((o, k) => o[k], f))}" ${extra}>`;
  const fld = (span, l, c) => `<label class="fld" style="grid-column:span ${span}"><span class="lab">${l}</span>${c}</label>`;
  const gate = (k, l) => `<div class="fld" style="grid-column:span 6"><span class="lab">${l}</span><div class="row"><button class="sw ${f.gates[k] ? 'on' : ''}" data-act="gate" data-v="${k}"></button>${inp(k, 'text', `placeholder="${k === 'job' ? 'Job name' : 'Gang name'}" ${f.gates[k] ? '' : 'disabled'}`)}</div></div>`;
  const side = list.map((x) => `<button class="rig ${x.id === f.id ? 'on' : ''}" data-act="a-pick" data-v="${x.id}"><div class="row"><span class="dot ${x.disconnected || x.tripped ? 'fault' : x.online ? 'on' : ''}"></span><b class="grow cut">${esc(x.label)}</b><span class="mute">#${x.id}</span></div><div class="row mute" style="margin-top:calc(4 * var(--u));font-size:calc(11.5 * var(--u));padding-left:calc(17 * var(--u))"><span class="grow cut">${x.ownerName ? esc(x.ownerName) : 'For sale, ' + usd(x.price)}</span><span>Tier ${x.tier}</span></div></button>`).join('');
  return `<div class="screen admin ${still ? 'still' : ''}">${ticks}${adminHead()}<div class="cols"><aside class="side"><div style="padding:calc(14 * var(--u)) calc(16 * var(--u)) 0" class="row"><input class="in" data-key="a-text" data-atext="1" placeholder="Search name, owner, ID" value="${esc(a.text)}"><button class="btn pri" data-act="a-new">${ic('plus')}New</button></div><div class="grp"><span class="lab">Facilities</span><em>${list.length}</em></div><div class="scroll grow" style="display:flex;flex-direction:column" data-scroll="a-list">${side || empty('warehouse', a.list.length ? 'No facility matches' : 'No facilities yet')}</div></aside>
    <section class="scroll" style="padding:calc(20 * var(--u)) calc(24 * var(--u));display:flex;flex-direction:column;gap:calc(18 * var(--u))" data-scroll="a-form">
      ${live ? `<div class="row"><div class="grow"><b style="font-size:calc(17 * var(--u))">${esc(live.label)}</b><div class="mute">${live.ownerName ? 'Owned by ' + esc(live.ownerName) : 'No owner'}, ${live.equipment} pieces of equipment, ${live.crew} crew, ${live.inside} inside</div></div><button class="btn" data-act="a-tp">${ic('location-arrow')}Teleport</button></div>` : `<div><b style="font-size:calc(17 * var(--u))">Create a facility</b><div class="mute">Stand at the entrance, capture the position, then save.</div></div>`}
      <div class="card pad form">${fld(6, 'Name', inp('label', 'text', 'maxlength="60"'))}${fld(6, 'Interior shell', `<select class="in" data-key="f-shell" data-f="shell">${Object.keys(D.shells).sort().map((k) => `<option value="${k}" ${f.shell === k ? 'selected' : ''}>${esc(D.shells[k].label)}</option>`).join('')}</select>`)}${fld(4, 'Purchase price', inp('price', 'number', 'min="0"'))}${fld(4, 'Starting tier', `<select class="in" data-key="f-tier" data-f="tier">${Array.from({ length: D.maxTier }, (_, i) => `<option ${f.tier === i + 1 ? 'selected' : ''}>${i + 1}</option>`).join('')}</select>`)}${fld(4, 'Highest tier', `<select class="in" data-key="f-max" data-f="maxTier">${Array.from({ length: D.maxTier }, (_, i) => `<option ${f.maxTier === i + 1 ? 'selected' : ''}>${i + 1}</option>`).join('')}</select>`)}</div>
      <div class="card pad form">${fld(2, 'X', inp('entrance.x', 'number', 'step="0.01"'))}${fld(2, 'Y', inp('entrance.y', 'number', 'step="0.01"'))}${fld(2, 'Z', inp('entrance.z', 'number', 'step="0.01"'))}${fld(2, 'Heading', inp('entrance.h', 'number', 'step="0.1"'))}<div class="fld" style="grid-column:span 4;justify-content:flex-end"><button class="btn wide" data-act="a-coords">${ic('crosshairs')}Capture my position</button></div>${gate('job', 'Only for a job')}${gate('gang', 'Only for a gang')}</div>
      <div><span class="lab">Starting infrastructure</span><div class="lv" style="margin-top:calc(10 * var(--u))">${D.infraOrder.map((k) => `<div>${ic(D.infra[k].icon, 'teal')}<b>${D.infra[k].label}</b><span class="step"><button data-act="a-lv" data-v="${k}" data-n="-1" ${f.levels[k] > 1 ? '' : 'disabled'}>${ic('minus')}</button><b>${f.levels[k]}</b><button data-act="a-lv" data-v="${k}" data-n="1" ${f.levels[k] < f.tier ? '' : 'disabled'}>${ic('plus')}</button></span></div>`).join('')}</div></div>
      ${live ? gearView(live) : ''}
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
const STEP_HELP = { mobo: 'Lower the board onto the stand-offs and fasten all four corners.', cpu: 'Open the latch, seat the processor, close it and fasten the cooler on top.', ram: 'Open both clips, press the modules in and close the clips.', m2: 'Slide the drive in and fasten it.', psu: 'Push both supplies in and fasten the flanges.', cooling: 'Hang the cooling bank behind the cards and fasten it.', gpu: 'Seat the card in the riser.' };
const gslot = (i) => 'gpu_' + String(i).padStart(2, '0');
const nextGpu = () => { for (let i = 1; i <= bench.slots; i++) if (!bench.mounted[gslot(i)] && !bench.busy[gslot(i)]) return gslot(i); return null; };
function benchNext() { for (const s of D.steps) { if (s === 'gpu') return bench.gpus < bench.slots ? 'gpu' : null; if (!bench.mounted[s]) return s; } return null; }
function drawBench(first) {
  if (!bench) { benchEl.innerHTML = ''; return; }
  const cur = benchSlot || benchNext(), b = benchStep, total = D.steps.length - 1 + bench.slots, have = Object.keys(bench.mounted).length;
  const rows = D.steps.map((s, i) => {
    const m = bench.mounted[s], ok = s === 'gpu' ? bench.gpus > 0 : !!m;
    const name = s === 'gpu' ? `${bench.gpus} of ${bench.slots} mounted` : m ? `<span class="n">${esc(m.serial)}</span>` : 'Not installed';
    return `<div class="st ${ok ? 'ok' : cur === s ? '' : 'todo'} ${cur === s ? 'on' : ''}"><span class="num">${ok && s !== 'gpu' ? ic('check') : i + 1}</span><span class="cut"><b>${m ? esc(D.items[m.item].label) : cat(s).label}</b><br><span class="mute" style="font-size:calc(11 * var(--u))">${name}</span></span>${m ? `<span class="row" style="gap:calc(9 * var(--u))"><b class="n ${m.cond < 20 ? 'red' : m.cond < 60 ? 'amber' : ''}">${nf(m.cond, 1)}%</b>` : ''}${m && !b ? `<button class="btn sm sq" data-act="b-remove" data-v="${s}" title="Remove">${ic('eject')}</button>` : ''}${m ? '</span>' : ''}</div>${s === 'gpu' ? `<div style="padding:calc(10 * var(--u)) calc(16 * var(--u))" class="gslots">${Array.from({ length: bench.slots }, (_, k) => { const g = gslot(k + 1), f = bench.mounted[g]; return `<button class="${f ? 'f' : cur === 'gpu' && nextGpu() === g ? 'n' : ''}" ${f && !b ? `data-act="b-remove" data-v="${g}" title="Remove ${esc(D.items[f.item].label)} ${esc(f.serial)}, ${nf(f.cond, 1)}%"` : 'disabled style="opacity:1"'}>${k + 1}</button>`; }).join('')}</div>` : ''}`;
  }).join('');
  let now;
  if (b) {
    const L = D.labels[b.cat] || [], i = b.i || 0;
    now = `<div class="now"><div class="row" style="justify-content:space-between"><span class="lab">${cat(b.cat).label}</span><span class="mute n">${i || 1} / ${L.length}</span></div><h2>${L[Math.max(0, i - 1)] || 'Getting ready'}</h2>${b.wait ? '<span class="row sub"><kbd class="main">E</kbd>Press when you are lined up</span>' : `<span class="sub">${i ? 'Working' : 'Getting the part'}</span>`}<div class="bar"><i ${b.wait || !b.ms ? 'style="width:0"' : `style="width:100%;transform-origin:left;animation:fill ${b.ms}ms linear both"`}></i></div>${L.length > 1 ? `<div class="moves">${L.map((t, k) => `<div class="${k + 1 < i ? 'ok' : k + 1 === i ? 'on' : ''}">${ic(k + 1 < i ? 'check' : k + 1 === i ? 'caret-right' : 'minus')}<span>${t}</span></div>`).join('')}</div>` : ''}</div>`;
  } else if (cur) {
    const stock = bench.stock.filter((c) => D.items[c.item].cat === cur).sort((x, y) => y.cond - x.cond), seen = {}, ch = [];
    for (const c of stock) { const k = c.item + c.state + Math.round(c.cond); if (!seen[k]) { seen[k] = { ...c, n: 0 }; ch.push(seen[k]); } seen[k].n++; }
    now = `<div class="now"><span class="lab">Next step</span><h2>${cat(cur).label}</h2><span class="sub">${STEP_HELP[cur]}</span>${ch.length ? ch.slice(0, 5).map((c) => `<button class="pick" data-act="b-install" data-v="${c.serial}" data-i="${c.item}">${pic(c.item)}<span class="cut"><b>${esc(D.items[c.item].label)}</b><br><span class="mute" style="font-size:calc(11 * var(--u))"><span class="n">${nf(c.cond, 1)}%</span>, ${c.state === 'inventory' ? 'inventory' : 'storage'}${c.n > 1 ? `, ${c.n} pieces` : ''}</span></span><span class="btn sm pri">Install</span></button>`).join('') : `<div class="issue">${ic('box-open', 'amber')}<span>No matching part in storage or on you. Order one on the laptop.</span></div>`}${cur === 'gpu' ? `<div class="row"><button class="sw ${auto ? 'on' : ''}" data-act="b-auto"></button><span class="sub">Continue with the next slot</span></div>` : ''}</div>`;
  } else now = `<div class="now"><span class="lab">Complete</span><h2>Every slot is filled</h2></div>`;
  const ready = D.steps.every((s) => (s === 'gpu' ? bench.gpus > 0 : bench.mounted[s]));
  benchEl.innerHTML = `<div class="bench ${first ? '' : 'still'}">${ticks}<header class="top"><span class="mark"></span><h1 class="cut">Bench</h1><div class="end"><span class="mute cut">${esc(bench.name)}</span>${b ? '' : '<button class="pill-close" data-act="close">Close</button>'}</div></header>${now}<div class="scroll grow" data-scroll="bench">${rows}</div><div style="padding:calc(12 * var(--u)) calc(16 * var(--u));border-top:1px solid var(--soft)"><div class="row" style="justify-content:space-between;margin-bottom:calc(7 * var(--u))"><span class="lab">Mounted</span><b>${have} of ${total}</b></div>${bar((have / total) * 100)}${ready ? `<div class="issue" style="margin-top:calc(6 * var(--u))">${ic('laptop', 'teal')}<span>${bench.booted ? 'Ready. Start it from the laptop.' : 'Ready for the first boot on the laptop.'}</span></div>` : ''}</div></div>`;
}
let lastPick = null;
async function benchInstall(serial, item) {
  const cur = benchSlot || benchNext(), slot = cur === 'gpu' ? nextGpu() : cur;
  if (!slot) return;
  lastPick = cur === 'gpu' ? item : null;
  benchStep = { cat: cur, i: 0 };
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
  pick: (v) => { ui.picker = v; render(); },
  'plan-none': (v) => { ui.build[v] = undefined; closeModal(); render(); project(); },
  'plan-pick': (v) => { const c = D.items[v].cat; ui.build[c] = ui.build[c] === v ? undefined : v; if (c === 'rack') trimGpus(); closeModal(); render(); project(); },
  'plan-profile': (v) => { ui.build.profile = v; render(); project(); },
  gpu: (v, t) => { const n = clamp((ui.build.gpus[v] || 0) + +t.dataset.n, 0, 30); if (n) ui.build.gpus[v] = n; else delete ui.build.gpus[v]; render(); project(); },
  'gpu-fill': (v) => { ui.build.gpus[v] = (ui.build.gpus[v] || 0) + Math.max(0, slotCap() - gpuCount()); render(); project(); },
  'plan-clear': () => { ui.build = { gpus: {}, profile: ui.build.profile }; render(); project(); },
  'plan-send': () => {
    for (const c of PLAN) if (c !== 'gpu' && ui.build[c]) basketAdd('items', ui.build[c], 1);
    for (const [i, n] of Object.entries(ui.build.gpus)) basketAdd('items', i, n);
    ui.app = 'market'; render(true); toast({ kind: 'success', msg: 'The build is in your basket' });
  },
  'plan-order': async () => {
    const items = planItems(), n = planParts(), r = await ask('market:order', { items });
    if (!r) return;
    onItsWay(n); ui.app = 'market'; render(true);
  },
  // market
  mcat: (v) => { ui.mcat = v; render(); },
  basket: (v, t) => { basketAdd(t.dataset.k, v, +t.dataset.n); render(); },
  order: async () => { const n = basketCount(), r = await ask('market:order', { items: ui.basket.items, kits: ui.basket.kits }); if (r) { onItsWay(n); ui.basket = { items: {}, kits: {} }; render(); } },
  // storage
  scat: (v) => { ui.sCat = v; render(); },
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
  // power and cooling
  unit: (v, t) => ask('equip:toggle', { equip: v, on: t.dataset.n === '1' }),
  'unit-store': (v) => ask('equip:store', { equip: v }, 'Returned to storage'),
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
  // economy
  'a-tab': async (v) => { admin.tab = v; render(true); if (v === 'economy' && !(admin.ef && ecoDirty())) { const r = await ask('admin:economy'); if (r) { ecoTake(r); render(); } } },
  'e-sec': (v) => { admin.sec = v; render(); },
  'e-undo': () => { admin.ef = ecoForm(admin.eco); render(); },
  'e-save': async () => {
    const { quotes, ...data } = clone(admin.ef);
    if (/null/.test(JSON.stringify(admin.ef))) return toast({ kind: 'warning', msg: 'A value is empty' });
    for (const c of D.coinOrder) { const x = data.coins[c]; if (x.min > x.price || x.price > x.max) return toast({ kind: 'warning', title: D.coins[c].name, msg: 'The base price has to lie between the lowest and the highest price' }); }
    const r = await ask('admin:economy:save', { data, quotes }, 'The economy was saved'); if (r) { ecoTake(r); render(); }
  },
  'e-reset': () => confirmBox({ title: 'Back to config', text: 'Every value of this panel goes back to the config files. Current coin prices stay where they are.', yes: 'Reset', run: async () => { const r = await ask('admin:economy:reset', {}, 'The config values are back'); if (r) { ecoTake(r); render(); } } }),
  // registry
  'a-pick': (v) => { adminPick(+v); render(); },
  'a-gear': (v) => { admin.open = admin.open === v ? null : v; render(); },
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
function onItsWay(n) { const d = D.delivery; toast({ kind: 'success', icon: 'truck-fast', title: 'Your hardware is on its way', msg: `${n} parts arrive in about ${dur(Math.min(d.maxSeconds, d.baseSeconds + n * d.perItemSeconds))}` }); }
function trimGpus() { let over = gpuCount() - slotCap(); for (const k of Object.keys(ui.build.gpus)) { if (over <= 0) break; const n = Math.min(over, ui.build.gpus[k]); ui.build.gpus[k] -= n; over -= n; if (!ui.build.gpus[k]) delete ui.build.gpus[k]; } }

document.addEventListener('click', (e) => {
  const t = e.target.closest('[data-act]');
  if (!t || t.disabled) return;
  const f = ACT[t.dataset.act];
  if (f) f(t.dataset.v, t);
});
document.addEventListener('input', (e) => {
  const t = e.target, d = t.dataset;
  if (d.e) ecoInput(t); else if (d.in) { ui[d.in] = t.value; render(); } else if (d.sell) {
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
  for (const k of ['rigs', 'components', 'orders', 'crew', 'units']) if (!Array.isArray(s[k])) s[k] = Object.values(s[k] || {});
  for (const r of s.rigs) { r.parts = obj(r.parts); r.missing = Array.isArray(r.missing) ? r.missing : []; }
  s.history = obj(s.history); for (const k of ['t', 'temp', 'load', 'cost']) if (!Array.isArray(s.history[k])) s.history[k] = [];
  skew = s.now - Date.now() / 1000;
  snap = s;
}
const MSG = {
  open(m) {
    page = m.page; still = false;
    if (m.page === 'laptop') { take(m.data); render(true); if (ui.app === 'planner') project(); } else if (m.page === 'entrance') { entrance = m.data; render(); } else if (m.page === 'admin') { admin.tab = 'registry'; admin.ef = null; admin.sel = null; admin.list = Array.isArray(m.data.list) ? m.data.list : []; adminPick(admin.list.length ? admin.list[0].id : null); render(); }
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
  benchStep(m) { benchStep = m.cat ? { cat: m.cat, i: m.i, ms: m.ms, wait: m.wait } : null; drawBench(); },
  static(m) { D = m.data; if (!Array.isArray(D.kits)) D.kits = []; render(); drawBench(); },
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
