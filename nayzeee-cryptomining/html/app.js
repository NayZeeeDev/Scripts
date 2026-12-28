/* nayzeee-cryptomining UI. Plain JavaScript: state -> HTML strings, one delegated click handler.
   The page never decides anything: it shows what the server sent and asks it to do things. */
(() => {
'use strict';
const RES = typeof GetParentResourceName === 'function' ? GetParentResourceName() : 'nayzeee-cryptomining';
const $ = (id) => document.getElementById(id);
const root = $('root'), benchEl = $('bench'), modalEl = $('modal'), toastEl = $('toasts');

let D = null;                 // names and prices from the catalogue (sent once)
let page = null;              // entrance | laptop | admin
let snap = null;              // facility snapshot (laptop)
let skew = 0;                 // server clock minus local clock, seconds
let still = false;            // skip the opening animation on re-render
const ui = {
  app: null, picker: null, otab: 'now', mtab: 'store', wtab: 'wallet', ptab: 'pools', rtab: 'perf', pwtab: 'units', coin: null, trade: { type: 'limit', amount: '', price: '' }, tune: null, pickup: false, supplies: {}, plan_name: '', pass: { target: '', hours: 4 }, pin: '', cctv: null, logk: 'all', colo: null, rent: '', build: { gpus: {}, profile: 'balanced' }, plan: null,
  basket: { items: {}, kits: {}, supplies: {} }, mcat: 'all', sState: 'all', sCat: 'all', sText: '', rig: null, sell: {}, ftab: 'crew',
  invite: { target: '', perms: { build: true, rigs: true, storage: true, sell: false, power: false } }, busy: false,
};
const admin = { tab: 'registry', list: [], sel: null, form: null, text: '', target: '', gear: null, eco: null, ef: null, sec: 'general' };
let entrance = null, panel = null, service = null, bench = null, benchSlot = null, benchStep = null, auto = true;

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
// id, label, icon, what it is for (tooltip)
const APPS = [
  ['overview', 'Overview', 'gauge-high', 'Alerts, income and upgrades at a glance'], ['planner', 'Build Planner', 'object-group', 'Plan a rig, compare coins, order the parts'], ['market', 'Hardware Store', 'cart-shopping', 'New hardware, supplies and used parts of other players'],
  ['storage', 'Storage', 'boxes-stacked', 'Every part with its serial number and condition'], ['rigs', 'Rig Control', 'server', 'Start, stop and tune the rigs'], ['repair', 'Repair Bench', 'screwdriver-wrench', 'Broken, dry and untested parts'],
  ['power', 'Power & Breakers', 'bolt', 'Load, circuits, tariff, generators and batteries'], ['cooling', 'Cooling & Immersion', 'wind', 'Room, fans, air coolers and fluid tanks'], ['wallet', 'Wallet & Exchange', 'coins', 'Sell coins, charts and orders'],
  ['pools', 'Pools & Contracts', 'network-wired', 'Mining pool, contracts and rented slots'], ['security', 'Security & CCTV', 'shield-halved', 'Cameras, keypad, keycards and visitors'], ['crew', 'Crew & Logs', 'users', 'Members, rights and the activity log'],
];
const app = (id) => APPS.find((x) => x[0] === id);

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
  document.body.classList.toggle('busy', !!page);
  if (!page) { root.innerHTML = ''; return; }
  keepFocus(root, () => {
    if (page === 'laptop') {
      const a = ui.app && app(ui.app);
      root.innerHTML = ui.cctv ? cctvView() : `<div class="os ${still ? 'still' : ''}">${desktop()}${a ? `<section class="win ${anim ? 'pop' : ''}"><header class="top"><span class="tile">${ic(a[2])}</span><h1 class="cut">${a[1]}</h1><div class="end"><span class="mute cut">${esc(snap.facility.label)}</span><button class="btn sm helpbtn ${ui.help ? 'on' : ''}" data-act="help">${ic('circle-question')}Help</button><button class="pill-close" data-act="app" data-v="">Close</button></div></header>${helpBar(ui.app)}<main class="body ${anim ? 'enter' : ''}">${VIEW[ui.app]()}</main>${ui.help ? helpPane(ui.app) : ''}</section>` : ''}${taskbar()}</div>`;
    } else if (page === 'entrance') root.innerHTML = entranceView();
    else if (page === 'admin') root.innerHTML = adminView();
  });
  if (ui.picker) keepFocus(modalEl, () => { modalEl.innerHTML = pickerView(); });
  still = true;
  tick();
}
const keys = (list) => `<div class="keys">${list.map(([k, t, m]) => `<span><kbd class="${m ? 'main' : ''}">${k}</kbd>${t}</span>`).join('')}</div>`;

/** What needs attention: [level, icon, text, app] */
function alerts() {
  const p = snap.power, c = snap.cooling, L = snap.rigs, out = [], P = snap.panel, add = (l, i, t, a) => out.push([l, i, t, a]);
  if (L.some((r) => r.fire)) add('bad', 'fire', 'A rack is burning', 'rigs');
  if (p.disconnected) add('bad', 'plug-circle-xmark', 'Your power is cut off: pay the bill', 'power');
  else if (P.black) add('bad', 'plug-circle-xmark', 'Blackout: the whole city has no power', 'power');
  else if (p.tripped) add('bad', 'bolt', 'Main switch dropped: push the big lever up at the power panel', 'power');
  else if (!P.lever) add('warn', 'bolt', 'The power is off: push the big lever up at the power panel', 'power');
  for (const [k, v] of Object.entries(P.circuits)) if (v === 'trip') add('bad', 'bolt', `${circuitName(k)}: switch dropped, too much power used`, 'power');
  if (snap.tariff.level < 1 && !P.black) add('warn', 'tower-broadcast', `Weak power: the city delivers ${n0(snap.tariff.level * 100)}%`, 'power');
  if (c.zone > 2) add(c.zone > 3 ? 'bad' : 'warn', 'temperature-high', `Room at ${nf(c.temp, 1)} °C`, 'cooling');
  for (const r of L) {
    if (r.fault && !r.fire) add('warn', 'triangle-exclamation', `${r.name}: ${FAULT[r.fault] || r.fault}`, 'rigs');
    else if (r.running && r.risk > 25) add('bad', 'fire', `${r.name}: fire risk ${r.risk}%`, 'rigs');
    else if (r.faults) add('warn', 'screwdriver-wrench', `${r.name}: ${r.faults} broken part${r.faults > 1 ? 's' : ''}`, 'repair');
    if (r.dust >= 60) add('warn', 'broom', `${r.name}: dusty, clean it (${r.dust}%)`, 'rigs');
    if (r.paste !== null && r.paste !== undefined && r.paste < 30) add('info', 'fill-drip', `${r.name}: thermal paste is dry`, 'repair');
    if (r.running && r.wire > 1.05) add('warn', 'plug', `${r.name}: too much power for its cables`, 'rigs');
  }
  for (const u of snap.units) { if (u.litres && u.on && u.fuel < u.litres * .2) add('warn', 'gas-pump', `${D.items[u.item].label}: ${n0(u.fuel)} litres left`, 'power'); if (u.empty) add('warn', 'fire-extinguisher', 'A fire extinguisher is empty', 'security'); }
  if (p.bill >= p.floor * .7 && !p.disconnected) add('warn', 'receipt', `Open bill of ${usd(p.bill)}`, 'power');
  return out;
}
const circuitName = (k) => ({ light: 'Lights', hvac: 'Cooling', aux: 'Security' }[k] || 'Row ' + 'ABCDEF'[k.slice(3) - 1]);
const LV = { bad: 'red', warn: 'amber', info: 'mute' };
const active = () => snap.rigs.filter((r) => r.active);
const income = () => active().reduce((a, r) => a + r.value, 0);

function desktop() {
  const A = alerts(), p = snap.power, badge = badges(), run = active();
  return `<div class="desk"><div class="icons">${APPS.map((a) => `<button data-act="app" data-v="${a[0]}" data-tip="${a[3]}"><span class="ico">${ic(a[2])}${badge[a[0]] ? `<em class="${badge[a[0]] === '!' ? 'hot' : ''}">${badge[a[0]]}</em>` : ''}</span><span>${a[1]}</span></button>`).join('')}</div>
    <aside class="gadgets">${guideCard()}<div class="gad"><span class="lab">${esc(snap.facility.label)}</span><b class="n clock" data-now="1"></b><span class="mute">Tier ${snap.facility.tier}, ${esc(snap.facility.shellLabel)}</span></div>
      <div class="gad"><div class="kv"><span>Mining</span><b>${nf(run.reduce((a, r) => a + r.hash[r.coin], 0), 0)} MH/s</b></div><div class="kv"><span>Income</span><b class="teal">${usd(income())} / h</b></div><div class="kv"><span>Power use</span><b>${nf(p.load, 1)} of ${kws(p.capacity, 1)}</b></div><div class="kv"><span>Room</span><b>${nf(p.temp, 1)} °C</b></div></div>
      <div class="gad list"><span class="lab">Alerts</span>${A.length ? A.slice(0, 7).map(([l, i, t, a]) => `<button class="al" data-act="app" data-v="${a}">${ic(i, LV[l])}<span>${esc(t)}</span></button>`).join('') : `<div class="issue">${ic('circle-check', 'teal')}<span>Everything is running as it should</span></div>`}</div></aside></div>`;
}
function badges() {
  const faults = snap.rigs.filter((r) => r.fault).length, P = snap.panel;
  return { market: basketCount(), rigs: faults ? '!' : active().length, power: !P.lever || snap.power.disconnected || Object.values(P.circuits).includes('trip') ? '!' : 0, cooling: snap.cooling.zone > 2 ? '!' : 0, repair: snap.components.filter((c) => c.fault).length };
}
function taskbar() {
  const b = badges(), A = alerts(), hot = A.some((a) => a[0] === 'bad'), t = snap.tariff;
  return `<nav class="task"><button class="home ${ui.app ? '' : 'on'}" data-act="app" data-v="" data-tip="Desktop">${ic('grip')}</button><hr>${APPS.map((a) => `<button class="${ui.app === a[0] ? 'on' : ''}" data-act="app" data-v="${a[0]}" data-tip="${a[1]}">${ic(a[2])}${b[a[0]] ? `<em class="${b[a[0]] === '!' ? 'hot' : ''}">${b[a[0]]}</em>` : ''}</button>`).join('')}<span class="grow"></span>
    ${t.on ? `<button class="tray" data-act="app" data-v="power" data-tip="Electricity right now: ${BAND[t.band][0].toLowerCase()} tariff">${ic(BAND[t.band][1], BAND[t.band][2])}<span class="n">$${nf(t.rate, 2)}</span></button>` : ''}
    <button class="tray" data-act="app" data-v="overview" data-tip="${A.length ? A.length + ' alerts' : 'No alerts'}">${ic('bell', A.length ? (hot ? 'red' : 'amber') : 'mute')}${A.length ? `<span class="n">${A.length}</span>` : ''}</button>
    <span class="tray" data-tip="Your time">${ic('clock', 'mute')}<span class="n" data-now="1"></span></span><button class="tray off" data-act="close" data-tip="Leave the laptop (Esc)">${ic('power-off')}</button></nav>`;
}
const BAND = { night: ['Cheap', 'moon', 'teal'], day: ['Normal', 'sun', 'mute'], peak: ['Expensive', 'arrow-trend-up', 'amber'] };
const supply = (k) => (snap.supplies && snap.supplies[k]) || 0;
const seg = (list, cur, act) => `<div class="seg">${list.map(([k, t]) => `<button class="${cur === k ? 'on' : ''}" data-act="${act}" data-v="${k}">${t}</button>`).join('')}</div>`;

// ── overview ──────────────────────────────────────────────────────────────
function overview() {
  if (ui.otab === 'up') return `<div class="row">${seg([['now', 'Right now'], ['up', 'Upgrades']], ui.otab, 'otab')}</div>${upgrades()}`;
  const p = snap.power, run = active(), A = alerts(), c = snap.contracts.mine;
  const rows = snap.rigs.map((x) => `<button class="tr rowbtn" data-act="goto-rig" data-v="${x.id}" style="grid-template-columns:calc(14 * var(--u)) minmax(0,1.2fr) minmax(0,1.4fr) calc(120 * var(--u)) calc(90 * var(--u)) calc(110 * var(--u))">${rigDot(x)}<b class="cut">${esc(x.name)}</b><span class="mute cut">${rigText(x)}</span><b class="n">${x.active ? nf(x.hash[x.coin], 0) + ' MH/s' : '-'}</b><span class="n">${x.active ? nf(x.temp, 0) + ' °C' : ''}</span><b class="n" style="text-align:right">${x.active ? usd(x.value) + ' / h' : ''}</b></button>`).join('');
  return `<div class="row">${seg([['now', 'Right now'], ['up', 'Upgrades']], ui.otab, 'otab')}</div>
    <div style="display:grid;grid-template-columns:repeat(5,1fr);gap:calc(14 * var(--u))">${statBox('Mining speed', nf(run.reduce((a, x) => a + x.hash[x.coin], 0), 0), 'MH/s', `${run.length} of ${snap.rigs.length} rigs mining`)}${statBox('Income', usd(income()), '/ h', `Power costs $${nf(p.cost, 2)} / h`, 'teal')}${statBox('Power use', nf(p.load, 1), 'kW', `of ${kws(p.capacity, 1)}`)}${statBox('Room', nf(p.temp, 1), '°C', ZONE[snap.cooling.zone - 1][0], snap.cooling.zone > 2 ? 'amber' : '')}${statBox('Facility account', usd(snap.cash), '', 'Withdraw it in the Wallet')}</div>
    <div class="split" style="grid-template-columns:minmax(0,1.55fr) minmax(0,1fr)">
      <div class="card col" style="gap:0"><header><span class="lab">Rigs</span></header><div class="scroll grow" style="display:flex;flex-direction:column" data-scroll="ov">${rows || empty('server', 'No racks yet. Plan your first rig in the Build Planner.')}</div></div>
      <div class="col"><div class="card col" style="gap:0;flex:1.2"><header><span class="lab">Alerts</span><span class="r">${A.length ? chip(A.length, A.some((a) => a[0] === 'bad') ? 'r' : 'w') : chip('All good', 'g')}</span></header><div class="scroll grow" style="padding:calc(6 * var(--u)) calc(8 * var(--u));display:flex;flex-direction:column" data-scroll="al">${A.length ? A.map(([l, i, t, a]) => `<button class="al" data-act="app" data-v="${a}">${ic(i, LV[l])}<span class="grow">${esc(t)}</span>${ic('chevron-right', 'mute')}</button>`).join('') : empty('circle-check', 'Nothing needs your attention')}</div></div>
        <div class="card col" style="gap:0;flex:1"><header><span class="lab">News</span></header>${newsList()}</div>
        ${c.length ? `<div class="card pad">${c.map((x) => `<div class="meter" style="padding:calc(4 * var(--u)) 0"><div class="row"><span class="cut">${esc(x.client)}, ${tk(x.coin)}</span><b>${nf(x.have, 2)} of ${nf(x.need, 1)} GH/s h</b></div>${bar((x.have / x.need) * 100)}</div>`).join('')}</div>` : ''}</div></div>`;
}
const newsList = () => `<div class="scroll grow" style="padding:0 calc(16 * var(--u));display:flex;flex-direction:column" data-scroll="news">${snap.news.length ? snap.news.map((n) => `<div class="kv"><span class="grow">${n.halving ? ic('scissors', 'amber') : ic(n.up ? 'arrow-trend-up' : 'arrow-trend-down', n.up ? 'green' : 'amber')}&nbsp; ${esc(n.text)}</span><span class="mute n">${n.stop > now() ? 'active' : ago(n.at)}</span></div>`).join('') : empty('newspaper', 'No news yet')}</div>`;
const ago = (t) => { const x = now() - t; return x < 3600 ? Math.max(1, Math.floor(x / 60)) + ' min' : x < 86400 ? Math.floor(x / 3600) + ' h' : Math.floor(x / 86400) + ' d'; };

// ── help: what a page is for, what to do there, and what the words mean ────
const HELP = {
  overview: { what: 'Everything important on one page.', how: ['Red and yellow alerts come first. Click one to go to the right page.', 'Click a rig to open it.', 'Under Upgrades you make the building better. Raise the tier first, it unlocks stronger parts.'],
    words: [['Rig', 'one rack with all its parts. It earns the coins'], ['MH/s', 'how fast a rig mines. More is better'], ['Tier', 'the level of your building, 1 to 5']] },
  planner: { what: 'Try out a rig before you pay for it.', how: ['Click a tile and choose a part.', 'Look at the right side: green text means everything fits. Red text tells you what to change.', 'Press Order build to buy all parts at once.'],
    words: [['Best', 'the coin this rig mines fastest'], ['Blueprint', 'a saved build you can order again with one click']] },
  market: { what: 'Buy new parts, supplies, and used parts of other players.', how: ['New here? Buy the Starter Rig. It has everything for your first rig.', 'Put parts into the basket and press Order. They arrive in Storage after a few minutes.', 'Switch on "Pick it up myself" to save money: you then fetch the crates with a van.'],
    words: [['Supplies', 'things that get used up, like fuel or cleaning air'], ['kW', 'power. Your building only has a limited amount']] },
  storage: { what: 'All parts you own.', how: ['Press Place to put racks and machines into the room.', 'Take item moves a part into your pockets, Return puts it back.', 'Sell offers a part to other players. Resell gives you money right away, but less.'],
    words: [['Condition', '100% is new. At 0% a part is broken'], ['Grade', 'how good a chip is, from D (weak) to S (best). Test it on the repair bench']] },
  rigs: { what: 'Start, stop and set up your rigs.', how: ['First boot tests a new rig. After that press Start.', 'Choose the coin with the Best badge.', 'Eco saves power, Performance earns more but wears parts out.', 'Look at Care now and then: dust and dry paste make a rig hot and slow.'],
    words: [['Night mining', 'the rig only runs while power is cheap'], ['Tuning', 'for experts. Too much makes the rig crash. Stock brings back the normal settings']] },
  repair: { what: 'Shows which parts need work. The work itself is done at the repair bench in the room.', how: ['Take the broken part out of the rack. It goes to storage.', 'Go to the repair bench. Measure finds the problem, Repair fixes it.', 'Repaste chips when their paste gets low.'],
    words: [['Thermal paste', 'carries the heat away from a chip. It dries out with time'], ['Benchmark', 'tests a chip and shows its grade']] },
  power: { what: 'Shows where your power comes from, how much you use and what it costs.', how: ['Keep the ring below 100%. Above that the main switch drops and everything goes off.', 'A switch dropped? Stop a rig on that row, then push the switch up at the power panel in the room.', 'Pay the bill before it reaches the limit, or your power is cut off. Auto-pay does it for you.'],
    words: [['Power price', 'changes with the hour. The bars show when it is cheap'], ['Row', 'the floor is split into rows A, B, C. Each one has its own switch'], ['Battery', 'fills up while power is cheap']] },
  cooling: { what: 'Rigs make heat. This page shows if your cooling is strong enough.', how: ['Stay in the green Optimal zone.', 'Too warm? Buy an air cooler or a fan and switch it on here.', 'With a thermostat you choose the temperature yourself.'],
    words: [['Spare cooling', 'how much more heat your cooling could handle. Below zero the room gets hotter'], ['Liquid cooling', 'rigs that hang in a special fluid. No dust, no noise, for tier 4 and up']] },
  wallet: { what: 'Turn your coins into money.', how: ['Wallet: choose an amount and press Sell. The money goes to your bank.', 'Prices go up and down. Selling high earns more.', 'Exchange: let the laptop sell by itself when a price is reached. That money waits in the facility account: press Withdraw.'],
    words: [['Sell when high', 'sells when the price climbs to your number'], ['Sell when low', 'sells when the price falls to your number, so you do not lose more'], ['Candle', 'one bar = 30 minutes. Teal went up, grey went down']] },
  pools: { what: 'Choose how you get paid for mining, and find extra jobs.', how: ['A pool pays small amounts all the time. Harbor Pool is good for the start.', 'Solo pays nothing for hours, then a lot at once.', 'Contracts: mine the wanted coin long enough and get a bonus on top.', 'Rent out: let other players use your free card places, or use theirs.'],
    words: [['Fee', 'the share the pool keeps'], ['Block', 'one full payout when you mine alone']] },
  security: { what: 'Decide who gets in, and look through the cameras.', how: ['Set a PIN to let visitors in. They can look around but not touch anything.', 'Give a visitor pass to a player who stands at the door.', 'Hang a fire extinguisher on the wall. It puts out one fire by itself.'],
    words: [['Keycard', 'when cards are checked, crew without one stays outside']] },
  crew: { what: 'Your team, and a list of who did what.', how: ['Type the ID of a player who stands at your entrance and press Invite.', 'Click the rights to switch them on or off for each person.', 'Only the owner can change this.'], words: [] },
};
let seen = null;
const read = () => { try { return JSON.parse(localStorage.getItem('help') || '{}'); } catch { return {}; } };
const markSeen = (k) => { seen ||= read(); seen[k] = 1; try { localStorage.setItem('help', JSON.stringify(seen)); } catch { /* private mode */ } };
function helpBar(k) {
  seen ||= read();
  if (seen[k] || ui.help) return '';
  return `<div class="tipbar">${ic('lightbulb', 'teal')}<span class="grow">${HELP[k].what}</span><button class="btn sm pri" data-act="help">Show me how</button><button class="btn sm" data-act="help-ok">Got it</button></div>`;
}
function helpPane(k) {
  const h = HELP[k];
  return `<aside class="helppane"><header><b>${app(k)[1]}</b><button class="btn sm" data-act="help">Close help</button></header><div class="scroll grow"><p>${h.what}</p><span class="lab">What to do</span><ol>${h.how.map((x) => `<li>${x}</li>`).join('')}</ol>${h.words.length ? `<span class="lab">Words</span><dl>${h.words.map(([a, b]) => `<dt>${a}</dt><dd>${b}</dd>`).join('')}</dl>` : ''}</div></aside>`;
}
/** Getting started: the whole list, the next step open */
function guideCard() {
  const g = snap.panel.guide;
  if (!g || snap.role === 'guest') return '';
  return `<div class="gad start"><div class="row"><span class="lab grow">Getting started</span><b class="n teal">${g.step - 1} of ${D.guide.length}</b></div>${D.guide.map((x, i) => { const n = i + 1; return n === g.step ? `<div class="gstep on"><i>${n}</i><div><b>${x.title}</b><span>${g.pickup ? 'Your order waits at the depot. Press Pick up in the Hardware Store.' : x.text}</span>${x.app ? `<button class="btn sm pri" data-act="app" data-v="${x.app}">Open ${app(x.app)[1]}</button>` : ''}</div></div>` : `<div class="gstep ${n < g.step ? 'done' : ''}"><i>${n < g.step ? ic('check') : n}</i><b>${x.title}</b></div>`; }).join('')}</div>`;
}

// ── part facts ────────────────────────────────────────────────────────────
function facts(id) {
  const d = D.items[id];
  switch (d.cat) {
    case 'rack': return d.immersion ? `${d.slots} cards in fluid, no dust, needs a tank cooler` : `${d.slots} card slots, stackable`;
    case 'generator': return `+${d.kw} kW of power`;
    case 'mobo': case 'cpu': case 'ram': return `Drives up to ${d.maxGpus} cards, ${d.watts} W${d.sync > 1 ? `, +${nf((d.sync - 1) * 100, 1)}% hashrate` : ''}`;
    case 'm2': return d.sync > 1 ? `+${nf((d.sync - 1) * 100, 1)}% hashrate, ${d.watts} W` : `Standard sync, ${d.watts} W`;
    case 'psu': return `${n0(d.supply)} W for one rack`;
    case 'cooling': return `Removes ${d.cool} kW of heat, ${d.watts} W`;
    case 'gpu': return `${d.watts} W, best on ${esc(D.coins[D.coinOrder.reduce((a, b) => (d.hash[b] > d.hash[a] ? b : a))].name)} with ${Math.max(...Object.values(d.hash))} MH/s`;
    case 'aircon': return `Removes up to ${d.cool} kW of heat, draws ${nf(d.watts / 1000, 2)} kW at most`;
    case 'storage': return `+${d.space} component spaces`;
    case 'drycooler': return `Takes ${d.dry} kW from immersion tanks`;
    case 'exhaust': return `Removes ${d.cool} kW of heat, ${d.watts} W, pulls dust in`;
    case 'thermostat': return 'Lets you set the room temperature';
    case 'ups': return `${d.kwh} kWh battery, delivers ${d.kw} kW`;
    case 'solar': return `Up to ${d.kw} kW while the sun shines`;
    case 'suppression': return 'Puts out one fire by itself';
    case 'service': return 'Measure, repair, repaste and benchmark parts';
    case 'tools': return `Thermal camera, all work ${Math.round((1 - d.faster) * 100)}% faster`;
    case 'decor': return 'Protects cables on the floor';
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
  const r = await post('project', { build: ui.build, prices, now: { load: p.load, capacity: p.capacity, cooling: p.cooling, heat: p.heat, network: snap.network, shell: snap.facility.shell } });
  if (seq !== planSeq || !r || !r.coins) return;
  r.issues = Array.isArray(r.issues) ? r.issues : [];
  ui.plan = r;
  if (page === 'laptop' && ui.app === 'planner') render();
}
const planItems = () => { const m = {}; for (const c of PLAN) if (c !== 'gpu' && ui.build[c]) m[ui.build[c]] = 1; for (const [i, n] of Object.entries(ui.build.gpus)) m[i] = n; return m; };
const planParts = () => Object.values(planItems()).reduce((a, b) => a + b, 0);
const parts0 = () => Object.keys(planItems()).length;
function planner() {
  const b = ui.build, cap = slotCap(), used = gpuCount(), pl = ui.plan, mix = Object.entries(b.gpus);
  const tiles = PLAN.map((c) => {
    const k = cat(c), id = c === 'gpu' ? (mix[0] || [])[0] : b[c];
    const name = c === 'gpu' ? (used ? (mix.length > 1 ? `${mix.length} models` : esc(D.items[id].label)) : 'Choose cards') : id ? esc(D.items[id].label) : c === 'generator' ? 'No generator' : 'Choose part';
    const info = c === 'gpu' ? (used ? mix.map(([i, n]) => `${n} x ${esc(D.items[i].label.replace(' Graphics Card', ''))}`).join(', ') : `Up to ${cap} cards in this rack`) : id ? facts(id) : k.what;
    return `<button class="gt ${id ? 'on' : ''}" data-act="pick" data-v="${c}"><span class="gp">${id ? `<img src="img/${id}.png" alt="">` : ic(k.icon)}</span><span class="gi"><span class="lab">${k.label}</span><b class="cut ${id ? '' : 'mute'}">${name}</b><span class="mute gd">${info}</span></span>${c === 'gpu' ? `<span class="chip n ${used > cap ? 'r' : used ? 't' : ''}">${used} / ${cap}</span>` : ''}<span class="ch">${id ? 'Change' : 'Choose'}</span></button>`;
  }).join('');
  const cells = mix.flatMap(([i, n]) => Array(n).fill(i));
  const plans = `<div class="card pad row" style="padding-top:calc(10 * var(--u));padding-bottom:calc(10 * var(--u))"><span class="lab">Blueprints</span><div class="row grow" style="overflow:hidden">${snap.plans.map((x) => `<span class="bp"><button data-act="bp-load" data-v="${x.id}" data-tip="Load this blueprint">${esc(x.name)}</button><button data-act="bp-del" data-v="${x.id}" data-tip="Delete">${ic('xmark')}</button></span>`).join('') || '<span class="mute">Save a build to order it again with one click</span>'}</div><input class="in" style="width:calc(170 * var(--u))" maxlength="30" data-key="bpname" data-in="plan_name" placeholder="Name" value="${esc(ui.plan_name)}"><button class="btn" data-act="bp-save" ${parts0() ? '' : 'disabled'}>Save</button></div>`;
  const strip = `<div class="card pad"><div class="row" style="justify-content:space-between"><span class="lab">Graphics cards</span><span class="sub"><b class="n">${used}</b> of <b class="n">${cap}</b> places used</span></div><div class="mounts" style="grid-template-columns:repeat(${cap},1fr)">${Array.from({ length: cap }, (_, i) => `<i class="${cells[i] ? 'on' : ''}" ${cells[i] ? `title="${esc(D.items[cells[i]].label)}"` : ''}></i>`).join('')}</div></div>`;
  const lp = pl ? (pl.load / Math.max(0.01, pl.capacity)) * 100 : 0, parts = planParts(), free = snap.capacity - snap.used;
  const top = pl ? Math.max(1, ...pl.coins.map((c) => c.hash)) : 1;
  const right = !pl ? empty('gauge', 'Calculating') : `
    <div class="card pad col">
      <div class="meter"><div class="row"><span class="lab">Power use of the building</span><b class="${lp > 100 ? 'red' : ''}">${nf(pl.load, 2)} <span class="mute">of ${kws(pl.capacity, 1)}</span></b></div>${bar(lp, lp > 100 ? 'bad' : lp > 85 ? 'warn' : '')}</div>
      <div class="meter"><div class="row"><span class="lab">Power use of this rig</span><b class="${pl.watts > pl.supply && pl.supply ? 'red' : ''}">${n0(pl.watts)} <span class="mute">of ${n0(pl.supply)} W</span></b></div>${bar(pl.supply ? (pl.watts / pl.supply) * 100 : 0, pl.watts > pl.supply ? 'bad' : '')}</div>
      <div class="meter"><div class="row"><span class="lab">Room temperature</span><b class="${pl.temp >= D.sim.fault ? 'red' : pl.temp >= D.sim.warn ? 'amber' : ''}">${nf(pl.temp, 1)} °C</b></div>${bar(((pl.temp - 15) / (D.sim.fault - 15)) * 100, pl.temp >= D.sim.fault ? 'bad' : pl.temp >= D.sim.warn ? 'warn' : '')}</div>
      <div class="seg">${D.profileOrder.filter((p) => p !== 'custom').map((p) => `<button class="${b.profile === p ? 'on' : ''}" data-act="plan-profile" data-v="${p}">${D.profiles[p].label}</button>`).join('')}</div>
    </div>
    <div class="card pad"><div class="row" style="justify-content:space-between"><span class="lab">What each coin earns</span><span class="lab">Speed in MH/s</span></div>
      ${pl.coins.map((c) => `<div class="coin ${pl.best === c.id ? 'best' : ''}"><span class="tk n">${tk(c.id)}</span><div class="grow"><div class="row" style="justify-content:space-between;margin-bottom:calc(5 * var(--u))"><span class="row" style="gap:calc(7 * var(--u))">${esc(c.name)}${pl.best === c.id ? chip('Best', 't') : ''}</span><span class="mute n">${usd(c.value)} / h</span></div>${bar((c.hash / top) * 100, '')}</div><b class="big">${nf(c.hash, 1)}</b></div>`).join('')}</div>
    <div class="card pad grow scroll" data-scroll="issues">${pl.issues.length ? pl.issues.map((i) => `<div class="issue">${ic(i.level === 'info' ? 'circle-info' : 'triangle-exclamation', i.level === 'bad' ? 'red' : i.level === 'warn' ? 'amber' : 'mute')}<span>${esc(i.text)}</span></div>`).join('') : `<div class="issue">${ic('circle-check', 'teal')}<span>Every part fits together. Ready to order.</span></div>`}${parts > free ? `<div class="issue">${ic('triangle-exclamation', 'amber')}<span>The storage has ${free} free spaces, this build needs ${parts}.</span></div>` : ''}</div>
    <div class="card pad col" style="gap:calc(12 * var(--u))"><div class="row"><div class="grow"><span class="lab">${parts} parts</span><b class="n" style="display:block;font-size:calc(22 * var(--u))">${usd(pl.cost)}</b></div><div style="text-align:right"><span class="lab">Electricity</span><b class="n" style="display:block;font-size:calc(15 * var(--u))">$${nf(pl.hourly || 0, 2)} / h</b></div></div>
      <div class="row"><button class="btn sq" data-act="plan-clear" title="Clear" ${pl.cost ? '' : 'disabled'}>${ic('rotate-left')}</button><button class="btn" data-act="plan-send" ${pl.cost ? '' : 'disabled'}>${ic('cart-plus')}Basket</button><button class="btn pri grow" data-act="plan-order" ${pl.cost && snap.perms.storage && parts <= free ? '' : 'disabled'}>${ic('truck-fast')}Order build</button></div></div>`;
  return `<div class="split" style="grid-template-columns:minmax(0,1fr) calc(410 * var(--u))">
    <div class="col"><div class="tiles grow">${tiles}</div>${strip}${plans}</div>
    <div class="col">${right}</div></div>`;
}
/** Hardware library: the picker over the planner */
function pickerView() {
  const sel = ui.picker, b = ui.build, cap = slotCap(), used = gpuCount(), gpu = sel === 'gpu';
  const none = sel === 'generator' ? `<button class="part ${b.generator ? '' : 'on'}" data-act="plan-none" data-v="generator"><span class="noimg">${ic('plug')}</span><h3>No generator</h3><div class="spec">Use what the facility already has</div><div class="foot"><b>$0</b><span class="btn sm ${b.generator ? '' : 'pri'}">${b.generator ? 'Select' : 'Selected'}</span></div></button>` : '';
  const parts = D.order.filter((i) => D.items[i].cat === sel).map((i) => {
    const d = D.items[i], q = b.gpus[i] || 0, on = gpu ? q > 0 : b[sel] === i, no = locked(i), tag = gpu ? 'div' : 'button';
    const ctrl = no ? '' : gpu ? `<span class="step"><button data-act="gpu" data-v="${i}" data-n="-1" ${q ? '' : 'disabled'}>${ic('minus')}</button><b>${q}</b><button data-act="gpu" data-v="${i}" data-n="1" ${used >= cap ? 'disabled' : ''}>${ic('plus')}</button></span>` : `<span class="btn sm ${on ? 'pri' : ''}">${on ? 'Selected' : 'Select'}</span>`;
    return `<${tag} class="part ${on ? 'on' : ''} ${no ? 'no' : ''}" ${gpu ? '' : no ? 'disabled' : `data-act="plan-pick" data-v="${i}"`}>${no ? chip(ic('lock') + `Tier ${d.tier} required`, 'w') : ''}<img src="img/${i}.png" alt=""><h3>${esc(d.label)}</h3><div class="spec">${facts(i)}</div><div class="foot"><b>${usd(d.price)}</b>${ctrl}</div>${gpu && !no ? `<button class="btn sm wide" style="margin-top:calc(8 * var(--u))" data-act="gpu-fill" data-v="${i}" ${used >= cap ? 'disabled' : ''}>Fill free mounts</button>` : ''}</${tag}>`;
  }).join('');
  return `<div class="box lib"><div class="row"><div class="grow"><span class="lab">Hardware library</span><h2>${gpu ? `Build Graphics cards - <span class="n ${used > cap ? 'red' : 'teal'}">${used} / ${cap}</span>` : 'Choose ' + cat(sel).label}</h2></div>${gpu ? '<button class="btn pri" data-act="modal-no">Done</button>' : ''}<button class="pill-close" data-act="modal-no">Close</button></div><div class="parts scroll" style="padding:0" data-scroll="lib">${none}${parts}</div></div>`;
}

// ── b) market ─────────────────────────────────────────────────────────────
const basketCount = () => { let n = Object.keys(ui.basket.supplies).length; for (const q of Object.values(ui.basket.items)) n += q; for (const [k, q] of Object.entries(ui.basket.kits)) n += q * Object.values(D.kits.find((x) => x.id === k).items).reduce((a, b) => a + b, 0); return n; };
const basketTotal = () => { let n = 0; for (const [k, q] of Object.entries(ui.basket.supplies)) n += q * D.supplies[k].price; for (const [i, q] of Object.entries(ui.basket.items)) n += q * D.items[i].price; for (const [k, q] of Object.entries(ui.basket.kits)) n += q * D.kits.find((x) => x.id === k).price; return n; };
function basketAdd(kind, id, n) {
  const m = ui.basket[kind], v = clamp((m[id] || 0) + n, 0, kind === 'kits' ? 5 : kind === 'supplies' ? 20 : 30);
  if (v) m[id] = v; else delete m[id];
}
const tabs = (cur, act) => [['all', 'All'], ...D.tabs.map((t) => [t.id, t.label]), ...(act === 'mcat' ? [['supply', 'Supplies']] : [])].map(([k, t]) => `<button class="${cur === k ? 'on' : ''}" data-act="${act}" data-v="${k}">${t}</button>`).join('');
function market() {
  if (ui.mtab === 'used') return usedMarket();
  const can = snap.perms.storage, cnt = basketCount(), del = D.delivery, wait = Math.min(del.maxSeconds, del.baseSeconds + cnt * del.perItemSeconds), free = snap.capacity - snap.used;
  const q = (kind, id) => { const v = ui.basket[kind][id] || 0; return v ? `<span class="step"><button data-act="basket" data-k="${kind}" data-v="${id}" data-n="-1">${ic('minus')}</button><b>${v}</b><button data-act="basket" data-k="${kind}" data-v="${id}" data-n="1">${ic('plus')}</button></span>` : `<button class="btn sm" data-act="basket" data-k="${kind}" data-v="${id}" data-n="1">${ic('plus')}Add</button>`; };
  const kits = D.kits.map((k) => { const no = k.tier > snap.facility.tier; return `<div class="part ${no ? 'no' : ''}" style="flex-direction:row;align-items:center;gap:calc(14 * var(--u))">${pic(Object.keys(k.items).find((i) => D.items[i].cat === 'gpu'), 'pic')}<div class="grow"><h3>${esc(k.label)}</h3><div class="spec" style="min-height:0">${esc(k.desc)}</div><div class="foot"><b>${usd(k.price)} <s class="mute n" style="font-size:calc(11 * var(--u));font-weight:500">${usd(k.full)}</s></b>${no ? chip(ic('lock') + `Tier ${k.tier}`, 'w') : q('kits', k.id)}</div></div></div>`; }).join('');
  const list = ui.mcat === 'supply' ? D.supplyOrder.map((k) => { const x = D.supplies[k]; return `<div class="part"><img src="img/${x.image}.png" alt=""><h3>${esc(x.label)}</h3><div class="spec">${esc(x.desc)}. ${supply(k)} in stock</div><div class="foot"><b>${usd(x.price)}</b>${q('supplies', k)}</div></div>`; }).join('') : D.order.filter((i) => ui.mcat === 'all' || D.tabOf[D.items[i].cat] === ui.mcat).map((i) => { const d = D.items[i], no = locked(i); return `<div class="part ${no ? 'no' : ''}"><img src="img/${i}.png" alt=""><h3>${esc(d.label)}</h3><div class="what">${cat(d.cat).what}</div><div class="spec">${facts(i)}</div><div class="foot"><b>${usd(d.price)}</b>${no ? chip(ic('lock') + `Tier ${d.tier}`, 'w') : q('items', i)}</div></div>`; }).join('');
  const line = (kind, id, label, price, n) => `<div class="kv"><span class="grow"><b class="cut" style="display:block">${esc(label)}</b><span class="mute">${n} x ${usd(price)}</span></span><b>${usd(price * n)}</b><button class="btn sm sq" data-act="basket" data-k="${kind}" data-v="${id}" data-n="-99" title="Remove">${ic('xmark')}</button></div>`;
  const lines = Object.entries(ui.basket.kits).map(([k, n]) => { const x = D.kits.find((y) => y.id === k); return line('kits', k, x.label, x.price, n); }).join('') + Object.entries(ui.basket.items).map(([i, n]) => line('items', i, D.items[i].label, D.items[i].price, n)).join('') + Object.entries(ui.basket.supplies).map(([i, n]) => line('supplies', i, D.supplies[i].label, D.supplies[i].price, n)).join('');
  const partsN = cnt - Object.keys(ui.basket.supplies).length, sum = Math.floor(basketTotal() * (ui.pickup ? 1 - D.freight.discount : 1));
  const orders = snap.orders.length ? snap.orders.map((o) => `<div style="padding:calc(10 * var(--u)) 0;border-bottom:1px solid var(--soft)"><div class="row" style="justify-content:space-between;margin-bottom:calc(7 * var(--u))"><span><b>${Object.values(o.items).reduce((a, b) => a + b, 0)} parts</b>${o.freight ? ' ' + chip('Self pickup') : ''} <span class="mute n">${esc(o.id)}</span></span>${o.freight ? (o.ready <= now() ? `<button class="btn sm pri" data-act="claim" data-v="${o.id}" ${can && !o.freight.by ? '' : 'disabled'}>${o.freight.by ? 'On the way' : `Pick up ${o.freight.crates} crates`}</button>` : `<b class="teal n" data-until="${o.ready}"></b>`) : `<b class="teal n" data-until="${o.ready}"></b>`}</div><div class="bar"><i ${o.freight && o.freight.by ? `style="width:${((o.freight.loaded + o.freight.delivered) / o.freight.crates / 2) * 100}%"` : `data-from="${o.at}" data-to="${o.ready}"`}></i></div></div>`).join('') : empty('truck', 'No deliveries on the way');
  return `<div class="row">${mtabs()}</div><div class="split" style="grid-template-columns:minmax(0,1fr) calc(400 * var(--u))">
    <div class="col"><div class="parts" style="padding:0;flex:none">${kits}</div>
      <div class="card col grow" style="gap:0"><header style="padding:0 calc(12 * var(--u))"><div class="seg" style="border:0;background:none;padding:0">${tabs(ui.mcat, 'mcat')}</div></header>
      <div class="parts scroll grow" style="grid-template-columns:repeat(4,minmax(0,1fr))" data-scroll="market">${list}</div></div></div>
    <div class="col"><div class="card col" style="gap:0;flex:1.25"><header><span class="lab">Basket</span><span class="r">${cnt ? chip(cnt + ' parts', 't') : ''}</span></header>
      <div class="scroll grow" style="padding:calc(4 * var(--u)) calc(16 * var(--u));display:flex;flex-direction:column" data-scroll="basket">${lines || empty('cart-shopping', 'The basket is empty')}</div>
      <div style="padding:calc(14 * var(--u)) calc(16 * var(--u));border-top:1px solid var(--soft)"><div class="kv" style="padding-top:0"><span><b style="display:block">Pick it up myself</b><span class="mute">${nf(D.freight.discount * 100, 0)}% cheaper, by van from the depot</span></span><button class="sw ${ui.pickup ? 'on' : ''}" data-act="pickup"></button></div><div class="kv"><span>Delivery</span><b>${cnt ? (ui.pickup ? 'Self pickup' : 'about ' + dur(wait)) : '-'}</b></div><div class="kv"><span>Free storage</span><b class="${partsN > free ? 'red' : ''}">${free} of ${snap.capacity}</b></div>
        <div class="row" style="margin-top:calc(12 * var(--u))"><b class="grow n" style="font-size:calc(21 * var(--u))">${usd(sum)}</b><button class="btn pri" data-act="order" ${cnt && can && partsN <= free ? '' : 'disabled'}>${ic('truck-fast')}Order</button></div></div></div>
      <div class="card col" style="gap:0;flex:1"><header><span class="lab">Deliveries</span><span class="r mute">${snap.orders.length ? 'Your hardware is on its way' : 'Straight into storage'}</span></header><div class="scroll grow" style="padding:0 calc(16 * var(--u));display:flex;flex-direction:column" data-scroll="orders">${orders}</div></div></div></div>`;
}

const mtabs = () => seg([['store', 'New hardware'], ['used', `Used from players ${snap.listings.length ? snap.listings.length : ''}`]], ui.mtab, 'mtab');
const grade = (q) => (q ? `<span class="gr g${q.grade}" data-tip="${q.golden ? 'Golden sample. ' : ''}${q.hash >= 0 ? '+' : ''}${q.hash}% hash, ${q.watts >= 0 ? '+' : ''}${q.watts}% power, ${q.clock}% clock headroom">${q.grade}</span>` : '<span class="gr" data-tip="Not benchmarked yet">?</span>');
function usedMarket() {
  const can = snap.perms.storage, sell = snap.perms.sell;
  const rows = snap.listings.map((l) => {
    const p = l.proof || {}, d = D.items[l.item], rigL = l.kind === 'rig';
    const facts_ = rigL ? `${Object.entries(p.items || {}).filter(([i]) => D.items[i].cat === 'gpu').map(([i, n]) => `${n} x ${esc(D.items[i].label)}`).join(', ')}` : `${p.repairs ? p.repairs + ' repairs' : 'Never repaired'}${p.fault ? ', broken' : ''}`;
    return `<div class="tr" style="grid-template-columns:calc(42 * var(--u)) minmax(0,1.3fr) calc(46 * var(--u)) calc(110 * var(--u)) minmax(0,1fr) minmax(0,1fr) calc(110 * var(--u)) calc(110 * var(--u));height:calc(62 * var(--u))">${pic(l.item)}<span class="cut"><b>${rigL ? 'Complete rig, ' : ''}${esc(d.label)}</b><br><span class="mute n">${esc(l.serial)}</span></span>${rigL ? ic('server', 'teal') : grade(p.q)}<span><b class="n">${nf(p.cond, 1)}%</b><br><span class="mute n">${nf(p.hours, 0)} h</span></span><span class="sub cut">${facts_ || '-'}${rigL && p.hash ? `<br><span class="mute n">${nf(p.hash, 0)} MH/s, ${kws(p.watts / 1000)}</span>` : ''}</span><span class="mute cut">${esc(l.seller)}<br>${ago(l.at)} ago</span><b class="n" style="font-size:calc(15 * var(--u))">${usd(l.price)}</b><span style="text-align:right">${l.mine ? `<button class="btn sm" data-act="unlist" data-v="${l.id}" ${sell ? '' : 'disabled'}>Withdraw</button>` : `<button class="btn sm pri" data-act="buyused" data-v="${l.id}" ${can ? '' : 'disabled'}>Buy</button>`}</span></div>`;
  }).join('');
  return `<div class="row">${mtabs()}<span class="grow"></span><span class="mute">Offer your own parts from Storage and rigs from Rig Control. ${nf(D.trade.listingFee * 100, 0)}% fee.</span></div><div class="card col grow" style="gap:0"><div class="tr th" style="grid-template-columns:calc(42 * var(--u)) minmax(0,1.3fr) calc(46 * var(--u)) calc(110 * var(--u)) minmax(0,1fr) minmax(0,1fr) calc(110 * var(--u)) calc(110 * var(--u))"><span></span><span>Hardware and serial</span><span>Grade</span><span>Condition</span><span>Details</span><span>Seller</span><span>Price</span><span></span></div><div class="scroll grow" style="display:flex;flex-direction:column" data-scroll="used">${rows || empty('shop', 'Nobody is selling right now')}</div></div>`;
}

// ── c) storage ────────────────────────────────────────────────────────────
const STATE = { listed: ['For sale', 'w'], storage: ['Storage', 't'], inventory: ['Inventory', 'w'], installed: ['Installed', ''], placed: ['In the room', ''] };
function storage() {
  const all = snap.components, by = (s) => all.filter((c) => c.state === s).length, text = ui.sText.toLowerCase();
  const list = all.filter((c) => (ui.sState === 'all' || c.state === ui.sState) && (ui.sCat === 'all' || D.tabOf[D.items[c.item].cat] === ui.sCat) && (!text || c.serial.toLowerCase().includes(text) || D.items[c.item].label.toLowerCase().includes(text)))
    .sort((a, b) => D.order.indexOf(a.item) - D.order.indexOf(b.item) || (a.serial < b.serial ? -1 : 1));
  const cols = 'grid-template-columns:calc(38 * var(--u)) minmax(0,1.25fr) minmax(0,.7fr) calc(34 * var(--u)) minmax(0,.9fr) calc(64 * var(--u)) calc(110 * var(--u)) calc(400 * var(--u))';
  const rigName = (id) => { const r = snap.rigs.find((x) => x.id === id); return r ? r.name : ''; };
  const rows = list.map((c) => {
    const d = D.items[c.item], st = STATE[c.state], sale = Math.floor(d.price * D.resell * c.cond / 100 * (c.fault ? .5 : 1)), place = cat(d.cat).place, act = [];
    if ((c.state === 'storage' || c.state === 'inventory') && place) act.push(`<button class="btn sm pri" data-act="place" data-v="${c.serial}" data-i="${c.item}" ${snap.perms.build ? '' : 'disabled'}>Place</button>`);
    if (c.state === 'storage' && snap.perms.sell) act.push(`<button class="btn sm" data-act="offer" data-v="${c.serial}" data-tip="Offer it to other players">Sell</button>`);
    if (c.state === 'storage' && !c.crated) act.push(`<button class="btn sm" data-act="take" data-v="${c.serial}" ${snap.perms.storage ? '' : 'disabled'}>Take item</button><button class="btn sm dan" data-act="resell" data-v="${c.serial}" ${snap.perms.storage ? '' : 'disabled'}>Resell ${usd(sale)}</button>`);
    if (c.state === 'inventory') act.push(`<button class="btn sm" data-act="store" data-v="${c.serial}">Store</button>`);
    return `<div class="tr" style="${cols}">${pic(c.item)}<span class="cut"><b>${esc(d.label)}</b><br><span class="mute n">${esc(c.serial)}</span></span><span class="sub cut">${c.crated ? 'Complete rig' : cat(d.cat).label}</span>${d.cat === 'gpu' || d.cat === 'cpu' ? grade(c.q) : '<span></span>'}<span><span class="row" style="gap:calc(10 * var(--u))"><span class="grow">${bar(c.cond, condCls(c.cond))}</span><b class="n" style="min-width:calc(52 * var(--u));text-align:right">${nf(c.cond, 1)}%</b></span></span><span class="mute n">${c.hours ? nf(c.hours, 0) + ' h' : ''}</span><span>${c.fault ? chip('Broken', 'r') : c.tenant ? chip('Rented', 'w') : chip(c.state === 'installed' ? esc(rigName(c.equip)) || 'In a crate' : st[0], st[1])}</span><span class="row" style="justify-content:flex-end;gap:calc(6 * var(--u))">${act.join('')}</span></div>`;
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
      <div class="tr th" style="${cols}"><span></span><span>Hardware and serial</span><span>Category</span><span>Chip</span><span>Condition</span><span>Hours</span><span>State</span><span style="text-align:right">Item actions</span></div>
      <div class="scroll grow" style="display:flex;flex-direction:column" data-scroll="storage">${rows || empty('box-open', all.length ? 'Nothing matches this filter' : 'No parts yet. Order some in the market.')}</div></div>`;
}

// ── d) rigs ───────────────────────────────────────────────────────────────
const FAULT = { overheat: 'Shut down: overheated', part: 'Shut down: a part has failed', crash: 'Crashed: the tuning was too strong', fire: 'Stopped after a fire' };
const rigDot = (r) => `<span class="dot ${r.fire || r.fault ? 'fault' : r.active ? (snap.power.temp >= D.sim.warn ? 'warn' : 'on') : ''}"></span>`;
const rigText = (r) => (r.fire ? 'On fire' : r.fault ? FAULT[r.fault] : r.active ? 'Mining ' + D.coins[r.coin].name : r.running ? (r.night && snap.tariff.band !== 'night' ? 'Waiting for cheap power' : 'No power: the switch of this row is off') : r.missing.length ? 'Assembly not finished' : r.booted ? 'Stopped' : 'Waiting for first boot');
function rigs() {
  const L = snap.rigs;
  if (!L.length) return `<div class="card grow" style="display:flex">${empty('server', 'No racks in this facility. Place one from storage.')}</div>`;
  const r = L.find((x) => x.id === ui.rig) || L[0], can = snap.perms.rigs, d = D.items[r.item], miss = r.missing || [];
  if (ui.rig !== r.id) { ui.rig = r.id; ui.tune = null; }
  const total = active().reduce((a, x) => a + x.hash[x.coin], 0);
  const left = L.map((x) => `<button class="rig ${x.id === r.id ? 'on' : ''}" data-act="rig" data-v="${x.id}"><div class="row">${rigDot(x)}<b class="grow cut">${esc(x.name)}</b><b class="n">${x.active ? nf(x.hash[x.coin], 0) + ' <span class="mute">MH/s</span>' : ''}</b></div><div class="row mute" style="margin-top:calc(4 * var(--u));font-size:calc(11.5 * var(--u));padding-left:calc(17 * var(--u))"><span class="grow cut">${rigText(x)}</span><span class="n">${x.gpus} / ${x.slots}</span></div></button>`).join('');
  const primary = r.running ? `<button class="btn dan" data-act="rig-off" ${can ? '' : 'disabled'}>${ic('stop')}Stop</button>` : r.booted ? `<button class="btn pri" data-act="rig-on" ${can ? '' : 'disabled'}>${ic('play')}Start</button>` : `<button class="btn pri" data-act="rig-boot" ${can && !miss.length ? '' : 'disabled'}>${ic('power-off')}First boot</button>`;
  const slots = [...D.steps.filter((x) => x !== 'gpu').map((x) => [x, cat(x).label]), ...Array.from({ length: r.slots }, (_, i) => ['gpu_' + String(i + 1).padStart(2, '0'), 'Card ' + (i + 1)])];
  const parts = slots.filter(([x]) => !x.startsWith('gpu') || r.parts[x]).map(([x, l]) => { const p = r.parts[x]; return `<div class="kv"><span class="grow cut">${p ? `<b>${esc(D.items[p.item].label.replace(' Graphics Card', ''))}</b> <span class="mute n">${esc(p.serial)}</span>` : `${l} <span class="amber">missing</span>`}</span>${p ? `${p.fault ? chip('Error', 'r') : p.tenant ? `<span class="chip w" data-tip="Rented by ${esc(p.tenant)}">Rented</span>` : p.q ? grade(p.q) : ''}<span style="width:calc(56 * var(--u))">${bar(p.cond, condCls(p.cond))}</span><b style="min-width:calc(48 * var(--u));text-align:right">${nf(p.cond, 1)}%</b>` : ''}</div>`; }).join('');
  const hot = r.temp >= D.tuning.throttle ? 'red' : r.temp >= 74 ? 'amber' : '';
  return `<div class="split" style="grid-template-columns:calc(300 * var(--u)) minmax(0,1fr) calc(400 * var(--u))">
    <div class="card col" style="gap:0"><header><span class="lab">Racks and tanks</span><span class="r">${chip(nf(total, 0) + ' MH/s', total ? 't' : '')}</span></header><div class="scroll grow" data-scroll="rigs">${left}</div></div>
    <div class="col"><div class="card pad row">${pic(r.item, 'pic')}<div class="grow"><b style="font-size:calc(17 * var(--u))">${esc(r.name)}</b><div class="${r.fault || r.fire ? 'red' : 'mute'}">${esc(d.label)}, row ${'ABCDEF'[r.row - 1]}, ${rigText(r)}</div></div>${!r.running && snap.perms.sell && r.gpus ? `<button class="btn" data-act="offer" data-v="${r.id}" data-tip="Offer the complete rig to other players">${ic('tag')}Sell</button>` : ''}${primary}</div>
      <div style="display:grid;grid-template-columns:repeat(4,1fr);gap:calc(14 * var(--u))">${statBox('Mining speed', nf(r.active ? r.hash[r.coin] : 0, 1), 'MH/s', r.active ? `${usd(r.value)} per hour` : 'Not mining')}${statBox('Power', nf(r.watts / 1000, 2), 'kW', `of ${nf(r.supply / 1000, 1)} kW of power`)}${statBox('Cards', nf(r.temp, 0), '°C', r.tank ? `Fluid ${nf(snap.fluid.temp, 0)} °C` : `Fans at ${r.fan}%`, hot)}${statBox('Condition', nf(r.cond, 1), '%', `Average ${nf(r.avg, 1)}%`, r.cond < 20 ? 'red' : r.cond < 60 ? 'amber' : '')}</div>
      <div class="row">${seg([['perf', 'Performance'], ['tune', 'Tuning'], ['care', 'Care']], ui.rtab, 'rtab')}<span class="grow"></span><span class="sub" data-tip="The rig only runs while power is cheap">Night mining</span><button class="sw ${r.night ? 'on' : ''}" data-act="night" ${can && snap.tariff.on ? '' : 'disabled'}></button></div>
      ${ui.rtab === 'tune' ? tuneView(r, can) : ui.rtab === 'care' ? careView(r) : perfView(r, can)}</div>
    <div class="card col" style="gap:0"><header><span class="lab">Components</span><span class="r">${chip(`${r.gpus} / ${r.slots} cards`)}</span></header><div class="scroll grow" style="padding:0 calc(16 * var(--u))" data-scroll="rparts">${parts}</div></div></div>`;
}
function perfView(r, can) {
  const top = Math.max(1, ...D.coinOrder.map((c) => r.hash[c]));
  return `<div class="card pad"><div style="display:grid;grid-template-columns:repeat(4,1fr);gap:calc(10 * var(--u))">${D.profileOrder.map((p) => { const x = D.profiles[p], f = (v) => Math.round(v * 100) + '%'; return `<button class="opt ${r.profile === p ? 'on' : ''}" ${p === 'custom' ? 'data-act="rtab" data-v="tune"' : `data-act="rig-profile" data-v="${p}"`} ${can ? '' : 'disabled'}><b>${x.label}</b>${p === 'custom' ? '<div class="mute" style="margin-top:calc(8 * var(--u));font-size:calc(11.5 * var(--u))">Your own clocks, voltage and fans</div>' : `<dl><dt>Hash</dt><dt>Power</dt><dt>Wear</dt><dd>${f(x.hash)}</dd><dd>${f(x.watts)}</dd><dd>${f(x.wear)}</dd></dl>`}</button>`; }).join('')}</div></div>
    <div class="card pad grow scroll" data-scroll="coins"><div class="row" style="justify-content:space-between"><span class="lab">Coin</span><span class="lab">MH/s</span></div>${D.coinOrder.map((c) => `<button class="coin ${r.coin === c ? 'on' : ''}" style="width:100%;text-align:left" data-act="rig-coin" data-v="${c}" ${can ? '' : 'disabled'}><span class="tk n">${tk(c)}</span><span class="grow"><span class="row" style="justify-content:space-between;margin-bottom:calc(5 * var(--u))"><span class="row" style="gap:calc(7 * var(--u))">${esc(D.coins[c].name)}${r.best === c ? chip('Best', 't') : ''}${r.coin === c ? chip('Mining', 'g') : ''}</span><span class="mute n">${usdc(snap.prices[c].price)}</span></span>${bar((r.hash[c] / top) * 100)}</span><b class="big">${nf(r.hash[c], 1)}</b></button>`).join('')}</div>`;
}
const tuneOf = (r) => { if (!ui.tune) { const t = r.tune || {}; ui.tune = { core: t.core || 0, mem: t.mem || 0, volt: t.volt || 100, fan: t.fan || 0, curve: [...(t.curve || D.tuning.curve)] }; } return ui.tune; };
/** The same rule of thumb the simulation uses: demand of the clocks against what the weakest chip holds */
function stability(r, t) { const old = r.tune && r.profile === 'custom' ? r.tune : { volt: 100 }, base = (r.stable ?? 10) - (old.volt - 100) * .7, want = Math.max(0, t.core) + Math.max(0, t.mem) * .55, hold = base + (t.volt - 100) * .7; return { want, hold, left: hold - want }; }
function tuneView(r, can) {
  const t = tuneOf(r), T = D.tuning, s = stability(r, t), auto_ = t.fan === 0;
  const sl = (k, l, u, tip) => `<div class="slr"><span data-tip="${tip}">${l}</span><input class="sl" type="range" min="${T[k][0]}" max="${T[k][1]}" step="1" data-t="${k}" value="${t[k]}" style="--p:${((t[k] - T[k][0]) / (T[k][1] - T[k][0])) * 100}%"><b class="n" data-tv="${k}">${k === 'volt' ? '' : t[k] > 0 ? '+' : ''}${t[k]}${u}</b></div>`;
  return `<div class="card pad col grow scroll" data-scroll="tune" style="gap:calc(16 * var(--u))">${sl('core', 'Core clock', '%', 'More core clock helps Cinder and Vanta most')}${sl('mem', 'Memory clock', '%', 'More memory clock helps Meridian and Aether most')}${sl('volt', 'Voltage limit', '%', 'Lower saves power, higher keeps high clocks stable')}
    <div class="row"><span>Fans</span>${seg([['auto', 'Curve'], ['fix', 'Fixed']], auto_ ? 'auto' : 'fix', 'fanmode')}<span class="grow"></span>${auto_ ? '' : `<div class="slr" style="width:calc(330 * var(--u));grid-template-columns:1fr calc(60 * var(--u))"><input class="sl" type="range" min="${T.fan[0]}" max="${T.fan[1]}" data-t="fan" value="${t.fan}" style="--p:${((t.fan - T.fan[0]) / (T.fan[1] - T.fan[0])) * 100}%"><b class="n" data-tv="fan">${t.fan}%</b></div>`}</div>
    ${auto_ ? `<div class="curve">${[45, 65, 85].map((c, i) => `<div><span class="mute">at ${c} °C</span><input class="sl" type="range" min="${T.fan[0]}" max="${T.fan[1]}" data-t="curve.${i}" value="${t.curve[i]}" style="--p:${((t.curve[i] - T.fan[0]) / (T.fan[1] - T.fan[0])) * 100}%"><b class="n" data-tv="curve.${i}">${t.curve[i]}%</b></div>`).join('')}</div>` : ''}
    <div id="stab">${stabView(s)}</div><div class="row"><span class="mute grow">Save restarts the rig with these settings.</span><button class="btn" data-act="tune-zero">Stock</button><button class="btn pri" data-act="flash" ${can && r.gpus ? '' : 'disabled'}>${ic('microchip')}Save</button></div></div>`;
}
const stabView = (s) => `<div class="meter"><div class="row"><span class="lab">Stability</span><b class="${s.left < 0 ? 'red' : s.left < 2 ? 'amber' : 'teal'}">${s.left < -6 ? 'Will crash' : s.left < 0 ? 'Unstable, may crash' : s.left < 2 ? 'At the limit' : 'Stable'}</b></div>${bar(clamp((s.want / Math.max(1, s.hold)) * 100, 0, 100), s.left < 0 ? 'bad' : s.left < 2 ? 'warn' : '')}</div>`;
function careView(r) {
  const line = (i, l, v, c, t, extra = '') => `<div class="kv"><span class="tile off" style="width:calc(32 * var(--u));height:calc(32 * var(--u))">${ic(i)}</span><span class="grow"><b style="display:block">${l}</b><span class="mute">${t}</span></span>${extra}<span style="width:calc(120 * var(--u))">${bar(v, c)}</span><b style="min-width:calc(48 * var(--u));text-align:right">${n0(v)}%</b></div>`;
  return `<div class="card pad col grow scroll" data-scroll="care" style="gap:0">${r.tank ? `<div class="issue">${ic('water', 'teal')}<span>The fluid keeps dust out and paste fresh.</span></div>` : line('broom', 'Dust', r.dust, r.dust > 60 ? 'bad' : r.dust > 30 ? 'warn' : '', r.dust > 30 ? 'Blow it out at the rack, needs compressed air' : 'Clean')}
    ${line('fill-drip', 'Thermal paste', r.paste ?? 100, condCls(r.paste ?? 100), (r.paste ?? 100) < 40 ? 'Getting dry. Repaste the cards on the repair bench' : 'Fresh enough')}
    ${line('ethernet', 'Card connectors', r.rh, condCls(r.rh), r.riser === 'shielded' ? 'Strong ones' : 'Simple ones, wear out faster')}${line('plug', 'Power cables', r.ch, condCls(r.ch), r.cable === 'dedicated' ? 'One cable for each card' : 'Cards share a cable')}
    <div class="kv"><span class="tile off" style="width:calc(32 * var(--u));height:calc(32 * var(--u))">${ic('gauge')}</span><span class="grow"><b style="display:block">Strain on the cables</b><span class="mute">${r.each || 0} W per card</span></span><b class="${r.wire > 1 ? 'red' : r.wire > .85 ? 'amber' : ''}">${n0(r.wire * 100)}%</b></div>
    ${r.risk > 0 ? `<div class="kv"><span class="tile off" style="width:calc(32 * var(--u));height:calc(32 * var(--u))">${ic('fire', 'red')}</span><span class="grow"><b class="red">Fire risk</b></span><b class="red">${r.risk}%</b></div>` : ''}<div class="issue" style="margin-top:auto">${ic('circle-info', 'mute')}<span>Clean and swap these at the rack: open the bench there. You have ${supply('air')} compressed air, ${supply('riser')} connector kits, ${supply('cable')} cable kits.</span></div></div>`;
}
// ── repair bench (overview; the work is done at the bench) ────────────────
function repair() {
  const has = snap.components.some((c) => c.state === 'placed' && D.items[c.item].cat === 'service');
  const chips = snap.components.filter((c) => ['gpu', 'cpu', 'psu', 'cooling'].includes(D.items[c.item].cat)), rigName = (id) => (snap.rigs.find((x) => x.id === id) || {}).name || '';
  const need = chips.map((c) => { const why = []; if (c.fault) why.push(['r', c.fault === 'unknown' ? 'Broken: check it' : FIX[c.fault]]); if (c.paste !== undefined && c.paste < 40) why.push(['w', `Paste ${n0(c.paste)}%`]); if (c.cond < 60) why.push(['w', 'Worn']); return [c, why]; }).filter((x) => x[1].length).sort((a, b) => (b[0].fault ? 1 : 0) - (a[0].fault ? 1 : 0) || a[0].cond - b[0].cond);
  const untested = chips.filter((c) => (D.items[c.item].cat === 'gpu' || D.items[c.item].cat === 'cpu') && !c.q).length;
  return `<div class="split" style="grid-template-columns:minmax(0,1fr) calc(400 * var(--u))"><div class="card col" style="gap:0"><header><span class="lab">Needs work</span><span class="r">${chip(need.length + ' parts', need.length ? 'w' : 'g')}</span></header><div class="scroll grow" style="display:flex;flex-direction:column" data-scroll="rep">${need.map(([c, w]) => `<div class="tr" style="grid-template-columns:calc(38 * var(--u)) minmax(0,1fr) minmax(0,.9fr) calc(130 * var(--u)) calc(130 * var(--u))">${pic(c.item)}<span class="cut"><b>${esc(D.items[c.item].label)}</b><br><span class="mute n">${esc(c.serial)}</span></span><span class="row" style="gap:calc(6 * var(--u))">${w.map(([k, t]) => chip(t, k)).join('')}</span><span class="row" style="gap:calc(8 * var(--u))"><span class="grow">${bar(c.cond, condCls(c.cond))}</span><b class="n">${nf(c.cond, 0)}%</b></span><span class="mute cut">${c.state === 'installed' ? esc(rigName(c.equip)) : 'Storage'}</span></div>`).join('') || empty('circle-check', 'Every part is in good shape')}</div></div>
    <div class="col"><div class="card pad col"><span class="lab">How it works</span><div class="issue">${ic('1', 'teal')}<span>Take the part out of the rack. It goes to storage.</span></div><div class="issue">${ic('2', 'teal')}<span>At the repair bench: find the fault with the multimeter, then repair it with spare parts.</span></div><div class="issue">${ic('3', 'teal')}<span>Repaste dry chips. Benchmark a chip to see its grade.</span></div>${has ? '' : `<button class="btn pri wide" data-act="shop-for" data-v="storage">${ic('cart-plus')}Order a repair bench</button>`}</div>
      <div class="card pad"><span class="lab">In stock</span>${D.supplyOrder.map((k) => `<div class="kv"><span>${esc(D.supplies[k].label)}</span><b class="${supply(k) ? '' : 'mute'}">${supply(k)}</b></div>`).join('')}<button class="btn wide" style="margin-top:calc(12 * var(--u))" data-act="shop-for" data-v="supply">Order supplies</button></div>
      <div class="card pad"><div class="kv"><span>Chips without a benchmark</span><b>${untested}</b></div></div></div></div>`;
}
const FIX = { fan: 'Broken fan', vrm: 'Broken power chip', psu: 'Weak power output', riser: 'Loose connector' };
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
    return `<div class="unit ${x.here && x.on && !off ? 'on' : ''}">${pic(x.item)}<div class="grow"><b class="cut" style="display:block">${esc(d.label)}</b><span class="mute n cut" style="display:block">${esc(x.id)}</span></div><div class="uv"><b class="n">${value(d)}</b><span class="mute n">${nf(x.cond, 1)}%</span></div>${x.litres ? `<span class="mini-m" data-tip="Fuel">${bar((x.fuel / x.litres) * 100, x.fuel < x.litres * .2 ? 'bad' : '')}<span class="n">${n0(x.fuel)} l</span></span>` : x.charge !== undefined && d.kwh ? `<span class="mini-m" data-tip="Charge">${bar((x.charge / d.kwh) * 100)}<span class="n">${nf(x.charge, 1)} kWh</span></span>` : chip(x.here ? (x.empty ? 'Empty' : x.on ? 'On' : 'Off') : x.state === 'inventory' ? 'Inventory' : 'Storage', x.empty ? 'r' : x.here && x.on ? 't' : '')}<div class="ua">${act}</div></div>`;
  }).join('');
}
function power() {
  const p = snap.power, P = snap.panel, t = snap.tariff, m = snap.mix || {}, pct = (p.load / Math.max(.01, p.capacity)) * 100, C = 2 * Math.PI * 45, dead = !P.main, cls = dead || pct > 100 ? 'bad' : pct > 85 ? 'warn' : '', h = snap.history;
  const state = p.disconnected ? chip('Cut off', 'r') : P.black ? chip('Blackout', 'r') : p.tripped ? chip('Switch dropped', 'r') : !P.lever ? chip('Main switch off', 'w') : pct > 85 ? chip(ic('triangle-exclamation') + 'Almost full', 'w') : chip('Power on', 'g');
  const circuits = Object.keys(P.circuits).sort((a, b) => ORDER(a) - ORDER(b)).map((k) => { const v = P.circuits[k], l = snap.rows[k] || 0, lim = snap.limits[k], q = lim ? (l / lim) * 100 : 0; return `<div class="kv"><span class="dot ${v === 'trip' ? 'fault' : v === 'on' && P.main ? 'on' : ''}"></span><span class="grow">${circuitName(k)}</span>${lim ? `<span style="width:calc(110 * var(--u))">${bar(q, q > 100 ? 'bad' : q > 85 ? 'warn' : '')}</span>` : ''}<b style="min-width:calc(118 * var(--u));text-align:right">${v === 'trip' ? '<span class="red">Dropped</span>' : v === 'off' ? '<span class="mute">Off</span>' : lim ? `${nf(l, 1)} of ${nf(lim, 1)} kW` : kws(l)}</b></div>`; }).join('');
  const src = [['Solar', m.solar, 'solar-panel'], ['From the city', m.grid, 'tower-broadcast'], ['Generators', m.gen, 'gas-pump'], ['Batteries', m.ups, 'car-battery']];
  const gens = unitRows(['generator', 'solar', 'ups'], (d) => `${d.kw} kW`);
  return `<div class="split" style="grid-template-columns:calc(350 * var(--u)) minmax(0,1fr) calc(410 * var(--u))">
    <div class="card col" style="gap:0"><header><span class="lab">Power use</span><span class="r">${state}</span></header><div class="grow" style="display:flex;flex-direction:column;align-items:center;justify-content:center;gap:calc(16 * var(--u))">
      <div class="ring"><svg viewBox="0 0 100 100"><circle cx="50" cy="50" r="45"/><circle class="v ${cls}" cx="50" cy="50" r="45" stroke-dasharray="${C}" stroke-dashoffset="${C * (1 - clamp(pct, 0, 100) / 100)}"/></svg><div><b>${n0(pct)}<small>%</small></b><span class="mute n">${nf(p.load, 2)} of ${kws(p.capacity, 1)}</span></div></div>
      ${dead ? `<div class="issue" style="padding:0 calc(20 * var(--u))">${ic('bolt', 'amber')}<span>Go to the power panel on the back wall and push the big lever up.</span></div>` : `<span class="sub"><b class="n">${kws(Math.max(0, p.capacity - p.load))}</b> free</span>`}</div>
      <div style="padding:calc(4 * var(--u)) calc(16 * var(--u)) calc(8 * var(--u));border-top:1px solid var(--soft)">${src.map(([l, v, i]) => `<div class="kv">${ic(i, v > .005 ? 'teal' : 'mute')}<span class="grow">${l}</span><b class="${v > .005 ? '' : 'mute'}">${kws(v || 0)}</b></div>`).join('')}${m.charge > .005 ? `<div class="kv">${ic('battery-half', 'teal')}<span class="grow">Charging</span><b>${kws(m.charge)}</b></div>` : ''}</div></div>
    <div class="col"><div class="card col" style="gap:0;flex:none"><header><span class="lab">Switches</span><span class="r mute">You flip them at the power panel</span></header><div style="padding:0 calc(16 * var(--u));${Object.keys(P.circuits).length > 6 ? 'display:grid;grid-template-columns:1fr 1fr;gap:0 calc(24 * var(--u))' : ''}">${circuits}</div></div>
      <div class="card col grow" style="gap:0"><header><span class="lab">Generators, batteries, solar</span>${snap.battery.size ? `<span class="r"><span class="mute">Battery</span>${seg([['peak', 'Use when expensive'], ['backup', 'Only for blackouts']], snap.battery.mode, 'battery')}</span>` : ''}</header><div class="scroll grow" style="display:flex;flex-direction:column" data-scroll="gens">${gens || empty('plug-circle-bolt', 'No power sources of your own. Order one in the store.')}</div></div></div>
    <div class="col"><div class="card col" style="gap:0;flex:none"><header><span class="lab">Electricity account</span><span class="r">${p.disconnected ? chip('Pay to reconnect', 'r') : ''}</span></header><div style="padding:calc(14 * var(--u)) calc(16 * var(--u)) calc(14 * var(--u))">
      <div class="row"><div class="grow"><span class="lab">Open bill</span><b style="display:block;font-size:calc(30 * var(--u));font-weight:700;line-height:1.2" class="n ${p.bill >= p.floor ? 'red' : ''}">$${nf(p.bill, 2)}</b></div><button class="btn pri" data-act="pay" ${p.bill >= 1 && snap.perms.power ? '' : 'disabled'}>${ic('receipt')}Pay</button></div><div style="margin:calc(10 * var(--u)) 0 calc(4 * var(--u))">${bar((p.bill / Math.max(1, p.floor)) * 100, p.bill >= p.floor ? 'bad' : p.bill > p.floor * .7 ? 'warn' : '')}</div>
      <div class="kv"><span>Next bill check</span><b data-until="${p.next}" data-clock="1"></b></div><div class="kv"><span>Power is cut off at</span><b>${usd(p.floor)}</b></div><div class="kv" style="border:0;padding-bottom:0"><span>Auto-pay<br><span class="mute" style="font-size:calc(11 * var(--u))">Pays every bill from the owner's bank</span></span><button class="sw ${p.autopay ? 'on' : ''}" data-act="autopay" ${snap.role === 'owner' ? '' : 'disabled'}></button></div></div></div>
      <div class="card col" style="gap:0;flex:none"><header><span class="lab">Power price today</span><span class="r">${chip(ic(BAND[t.band][1]) + BAND[t.band][0], t.band === 'peak' ? 'w' : t.band === 'night' ? 't' : '')}<b class="n">$${nf(t.rate, 2)}</b></span></header>${tariffChart(t)}</div>
      <div class="card col grow" style="gap:0"><header><span class="lab">Power cost</span><span class="r mute">$${nf(p.cost, 2)} per hour now</span></header>${chart('cost', h.t, h.cost, { digits: 0, pre: '$', span: .2, zero: true })}</div></div></div>`;
}
const ORDER = (k) => ({ light: 0, hvac: 20, aux: 21 }[k] ?? +k.slice(3));
/** Price of every in-game hour. One hue, the current hour stands out */
function tariffChart(t) {
  const top = Math.max(...t.bands.map((b) => b[1]));
  return `<div class="tar">${t.bands.map((b, h) => `<i class="${h === t.hour ? 'cur' : ''}" style="height:${(b[1] / top) * 100}%" data-tip="${String(h).padStart(2, '0')}:00, $${nf(t.base * b[1], 2)}"></i>`).join('')}</div><div class="tarx n"><span>00</span><span>06</span><span>12</span><span>18</span><span>23</span></div>`;
}

// ── cooling ───────────────────────────────────────────────────────────────
const ZONE = [['Optimal', 'z1', 't'], ['Warm', 'z2', 'w'], ['Hot', 'z3', 'o'], ['Critical', 'z4', 'r']];
function cooling() {
  const c = snap.cooling, S = D.sim, h = snap.history, z = ZONE[c.zone - 1], lo = Math.min(18, S.ambient - 3), hi = S.fault + 4, edge = [lo, S.warm, S.warn, S.throttle, hi], delta = c.temp - c.ambient;
  const range = [`below ${n0(S.warm)}°`, `${n0(S.warm)} - ${n0(S.warn)}°`, `${n0(S.warn)} - ${n0(S.throttle)}°`, `from ${n0(S.throttle)}°`];
  const cell = (l, v, u, t, k = '') => `<div><span class="lab">${l}</span><b class="n ${k}">${v}<small>${u}</small></b><span class="mute">${t}</span></div>`;
  const racks = snap.components.filter((x) => x.state === 'installed' && D.items[x.item].cat === 'cooling').map((x) => { const r = snap.rigs.find((y) => y.id === x.equip) || {}, d = D.items[x.item]; return `<div class="unit ${r.running ? 'on' : ''}">${pic(x.item)}<div class="grow"><b class="cut" style="display:block">${esc(d.label)}</b><span class="mute n cut" style="display:block">${esc(x.serial)}</span></div><div class="uv"><b class="n">${d.cool} kW</b><span class="mute n">${nf(x.cond, 1)}%</span></div>${chip(esc(r.name || 'Rack'), r.running ? 't' : '')}<div class="ua"><span class="mute">Runs with the rig</span></div></div>`; }).join('');
  const list = unitRows(['aircon', 'cooling', 'exhaust', 'drycooler'], (d) => `${d.cool || d.dry} kW`) + racks;
  const fl = snap.fluid, fp = fl.dry > 0 ? (fl.heat / fl.dry) * 100 : fl.heat > 0 ? 100 : 0;
  return `<div style="display:grid;grid-template-columns:calc(600 * var(--u)) minmax(0,1fr) calc(330 * var(--u));gap:calc(14 * var(--u));height:calc(420 * var(--u));flex:none">
    <div class="card col" style="gap:0"><header><span class="lab">Room temperature</span><span class="r">${chip(z[0], z[2])}</span></header>
      <div class="grow" style="padding:calc(18 * var(--u)) calc(20 * var(--u));display:flex;flex-direction:column;justify-content:space-between"><div class="row" style="align-items:flex-end"><b class="n hero">${nf(c.temp, 1)}<small>°C</small></b><span class="grow"></span><div style="text-align:right"><span class="lab">Normal is ${nf(c.ambient, 0)} °C</span><b class="n" style="display:block;font-size:calc(18 * var(--u))">${delta >= 0 ? '+' : ''}${nf(delta, 1)}°</b><span class="mute">Will reach <b class="n">${nf(c.target, 1)} °C</b></span></div></div>
        <div class="zones"><i class="mk" style="left:${clamp(((c.temp - lo) / (hi - lo)) * 100, 0, 100)}%"></i>${ZONE.map((q, i) => `<div class="${q[1]} ${c.zone === i + 1 ? 'on' : ''}" style="flex:${edge[i + 1] - edge[i]}"><i></i><b>${q[0]}</b><span class="n">${range[i]}</span></div>`).join('')}</div></div>
      <div class="cells">${cell('Heat from rigs', nf(c.heat, 1), 'kW', 'has to go')}${cell('Your cooling', nf(c.capacity, 1), 'kW', `${nf(c.building, 1)} from the building`)}${cell('Spare cooling', (c.reserve > 0 ? '+' : '') + nf(c.reserve, 1), 'kW', c.reserve < 0 ? 'The room gets hotter' : 'Enough cooling', c.reserve < 0 ? 'amber' : '')}${cell('Air coolers use', nf(c.airDraw, 2), 'kW', c.airMax ? `${n0(c.duty * 100)}% of ${nf(c.airMax, 2)} kW` : 'No air coolers')}</div></div>
    <div class="card col" style="gap:0"><header><span class="lab">Temperature history</span><span class="r mute">${h.t.length > 1 ? `${h.t.length} samples` : ''}</span></header>${chart('temp', h.t, h.temp, { digits: 1, unit: '°', span: 6, mark: { at: S.warn, label: `Hot from ${n0(S.warn)}°` } })}</div>
    <div class="col"><div class="card pad col grow" style="gap:calc(12 * var(--u))"><span class="lab">Thermostat</span>${c.thermostat ? `<b class="n" style="font-size:calc(30 * var(--u))" id="tgt">${nf(c.setpoint, 0)} °C</b><input class="sl" type="range" min="18" max="40" step="1" data-target="1" value="${c.setpoint}" style="--p:${((c.setpoint - 18) / 22) * 100}%" ${snap.perms.rigs ? '' : 'disabled'}><span class="mute">A warmer room saves power, a cooler one saves hardware.</span>` : `<span class="sub">Without a thermostat the air coolers remove all heat. Mount one to choose the temperature yourself.</span><button class="btn wide" style="margin-top:auto" data-act="shop-for" data-v="aircon">Order one</button>`}</div>
      <div class="card pad col grow" style="gap:calc(8 * var(--u))"><span class="lab">Liquid cooling</span>${fl.tanks ? `<div class="row"><b class="n ${fl.temp > 60 ? 'red' : fl.temp > 50 ? 'amber' : ''}" style="font-size:calc(26 * var(--u))">${nf(fl.temp, 1)} °C</b><span class="mute">fluid</span></div>${bar(fp, fp > 100 ? 'bad' : fp > 85 ? 'warn' : '')}<div class="kv"><span>Heat in the tanks</span><b>${kws(fl.heat)}</b></div><div class="kv"><span>Tank coolers take away</span><b class="${fl.dry < fl.heat ? 'red' : ''}">${kws(fl.dry, 1)}</b></div>` : '<span class="sub">You have no tanks. From tier 4 on, rigs can run in a special fluid: no dust, faster, and no heat in the room.</span>'}</div></div></div>
    <div class="card col grow" style="gap:0"><header><span class="lab">Cooling units</span><span class="r mute">Air coolers only use as much power as they need</span></header><div class="scroll grow ${list ? 'ucards' : ''}" style="${list ? '' : 'display:flex'}" data-scroll="units">${list || empty('wind', 'No cooling units yet. Order one in the market.')}</div></div>`;
}

// ── wallet ────────────────────────────────────────────────────────────────
function spark(h) {
  const a = h.length > 1 ? h : [h[0], h[0]], lo = Math.min(...a), hi = Math.max(...a), s = hi - lo || 1;
  const p = a.map((v, i) => `${((i / (a.length - 1)) * 200).toFixed(1)},${(42 - ((v - lo) / s) * 38).toFixed(1)}`);
  return `<svg class="spark" viewBox="0 0 200 46" preserveAspectRatio="none"><path class="f" d="M0,46 L${p.join(' L')} L200,46 Z"/><path d="M${p.join(' L')}"/></svg>`;
}
function wallet() {
  if (ui.wtab === 'ex') return exchange();
  const w = snap.wallet, pr = snap.prices, total = D.coinOrder.reduce((a, c) => a + w[c] * pr[c].price, 0), can = snap.perms.sell;
  const cards = D.coinOrder.map((c) => {
    const p = pr[c].price, h = pr[c].history, ch = h.length > 1 ? (p / h[0] - 1) * 100 : 0, amt = ui.sell[c] || '', get = Math.floor((+amt || 0) * p * (1 - D.sellFee));
    return `<div class="card pad col" style="gap:calc(14 * var(--u))"><div class="row"><span class="tk n teal" style="background:rgba(var(--a) / .15)">${tk(c)}</span><b class="grow" style="font-size:calc(16 * var(--u))">${esc(D.coins[c].name)}</b>${chip((ch >= 0 ? '+' : '') + nf(ch, 1) + '%', ch >= 0 ? 'g' : 'w')}</div>${spark(h)}
      <div><div class="kv"><span>Price</span><b>${usdc(p)}</b></div><div class="kv"><span>Balance</span><b>${nf(w[c], 4)} ${tk(c)}</b></div><div class="kv"><span>Market value</span><b>${usd(w[c] * p)}</b></div></div>
      <div class="fld" style="margin-top:auto"><span class="lab">Amount to sell</span><div class="row" style="gap:calc(6 * var(--u))"><input class="in n" inputmode="decimal" data-key="sell-${c}" data-sell="${c}" placeholder="0.0000" value="${esc(amt)}"><button class="btn" data-act="max" data-v="${c}" ${w[c] > 0 ? '' : 'disabled'}>Max</button></div></div>
      <button class="btn pri wide" data-act="sell" data-v="${c}" data-get="${c}" ${can && get >= 1 && +amt <= w[c] + 1e-6 ? '' : 'disabled'}>Sell${get >= 1 ? ' for ' + usd(get) : ''}</button></div>`;
  }).join('');
  return `${wtop()}<div class="card pad row"><span class="tile">${ic('coins')}</span><div class="grow"><span class="lab">Estimated value</span><b class="n" style="display:block;font-size:calc(26 * var(--u));font-weight:800;line-height:1.2">${usd(total)}</b></div><span class="mute">Sales go to your bank account. ${nf(D.sellFee * 100, 1)}% market fee.</span></div>
    <div style="display:grid;grid-template-columns:repeat(4,1fr);gap:calc(14 * var(--u))" class="grow">${cards}</div>
`;
}
const wtop = () => `<div class="row">${seg([['wallet', 'Wallet'], ['ex', 'Exchange']], ui.wtab, 'wtab')}<span class="grow"></span><span class="sub" data-tip="Orders, automatic payouts, contracts, rent and marketplace sales are paid in here">Facility account</span><b class="n" style="font-size:calc(18 * var(--u))">${usd(snap.cash)}</b><button class="btn pri" data-act="withdraw" ${snap.cash >= 1 && snap.perms.sell ? '' : 'disabled'}>Withdraw</button></div>`;

/** Candles from the price points: open, high, low, close */
function candles(h) { const n = D.candle, out = []; for (let i = h.length % n; i < h.length; i += n) { const a = h.slice(Math.max(0, i - 1), i + n); out.push([a[0], Math.max(...a), Math.min(...a), a[a.length - 1]]); } return out; }
function candleChart(c) {
  const h = snap.prices[c].history, k = candles(h);
  if (k.length < 2) return empty('chart-column', 'The chart fills up with the market');
  const open_ = (snap.trades || []).filter((t) => t.coin === c && t.price), hi = Math.max(...k.map((x) => x[1]), ...open_.map((t) => t.price)), lo = Math.min(...k.map((x) => x[2]), ...open_.map((t) => t.price)), s = (hi - lo) || 1, Y = (v) => 4 + (1 - (v - lo) / s) * 192, w = 1000 / k.length, m = D.priceMinutes * D.candle;
  const f = (v) => usdc(v);
  return `<div class="chart"><div class="cy n"><span>${f(hi)}</span><span>${f((hi + lo) / 2)}</span><span>${f(lo)}</span></div><div class="plot cs"><svg viewBox="0 0 1000 200" preserveAspectRatio="none">${k.map((x, i) => { const up = x[3] >= x[0], y0 = Y(Math.max(x[0], x[3])), y1 = Y(Math.min(x[0], x[3])), X = (i + .5) * w; return `<g class="${up ? 'up' : 'dn'}"><path d="M${X},${Y(x[1])} V${Y(x[2])}"/><rect x="${X - w * .32}" y="${y0}" width="${w * .64}" height="${Math.max(1, y1 - y0)}"/></g>`; }).join('')}</svg>${open_.map((t) => `<i class="lim ${t.type}" style="top:${Y(t.price) / 2}%"><span>${t.type === 'limit' ? 'Sell at' : 'Sell at'} ${f(t.price)}</span></i>`).join('')}<div class="hits">${k.map((x, i) => `<i data-tip="Open ${f(x[0])}, high ${f(x[1])}, low ${f(x[2])}, close ${f(x[3])}"></i>`).join('')}</div></div><div class="ct n"><span>${n0((k.length * m) / 60)} h ago</span><span>now</span></div></div>`;
}
function exchange() {
  const c = ui.coin || D.coinOrder[0], x = snap.chain.coins[c], t = ui.trade, p = snap.prices[c].price, auto_ = t.type === 'auto', can = snap.perms.sell;
  const list = snap.trades.map((o) => `<div class="kv"><span class="tk n">${tk(o.coin)}</span><span class="grow cut"><b>${{ limit: 'Sell when high', stop: 'Sell when low', auto: 'Sell automatically' }[o.type]}</b><br><span class="mute n">${o.type === 'auto' ? `${nf(o.amount, 0)}% every ${nf(o.every, 0)} h` : `${nf(o.amount, 4)} at ${usdc(o.price)}`}</span></span>${o.type === 'auto' ? `<span class="mute n" data-until="${o.next}" data-clock="1"></span>` : ''}<button class="btn sm sq" data-act="trade-del" data-v="${o.id}" data-tip="Cancel" ${can ? '' : 'disabled'}>${ic('xmark')}</button></div>`).join('');
  return `${wtop()}<div class="split" style="grid-template-columns:minmax(0,1fr) calc(400 * var(--u))"><div class="col"><div style="display:grid;grid-template-columns:repeat(4,1fr);gap:calc(12 * var(--u))">${D.coinOrder.map((k) => { const h = snap.prices[k].history, ch = h.length > 1 ? (snap.prices[k].price / h[0] - 1) * 100 : 0; return `<button class="opt ${k === c ? 'on' : ''}" data-act="coin" data-v="${k}"><div class="row"><span class="tk n">${tk(k)}</span><b class="grow">${esc(D.coins[k].name)}</b><span class="n ${ch >= 0 ? 'green' : 'amber'}">${ch >= 0 ? '+' : ''}${nf(ch, 1)}%</span></div><b class="n" style="display:block;font-size:calc(19 * var(--u));margin-top:calc(6 * var(--u))">${usdc(snap.prices[k].price)}</b></button>`; }).join('')}</div>
      <div class="card col grow" style="gap:0"><header><span class="lab">${esc(D.coins[c].name)}</span><span class="r mute">${D.priceMinutes * D.candle} minutes per candle</span></header>${candleChart(c)}</div>
      <div class="card pad row" style="gap:calc(30 * var(--u))"><div data-tip="How fast all players together mine this coin"><span class="lab">All miners</span><b class="n" style="display:block">${nf(x.net / 1000, 1)} GH/s</b></div><div data-tip="More hashrate on the server lowers what every rig earns"><span class="lab">Difficulty</span><b class="n" style="display:block">${n0(100 / x.diff)}%</b></div><div data-tip="Gets smaller from time to time. The price usually rises then"><span class="lab">Reward</span><b class="n" style="display:block">${nf(snap.chain.reward * 100, 1)}%</b></div>${snap.chain.next ? `<div><span class="lab">Reward shrinks</span><b class="n" style="display:block" data-until="${snap.chain.next}" data-clock="1"></b></div>` : ''}<span class="grow"></span><div style="text-align:right"><span class="lab">Balance</span><b class="n" style="display:block">${nf(snap.wallet[c], 4)} ${tk(c)}</b></div></div></div>
    <div class="col"><div class="card pad col"><span class="lab">New order</span>${seg([['limit', 'Sell when high'], ['stop', 'Sell when low'], ['auto', 'Automatic']], t.type, 'ttype')}<div class="row"><label class="fld grow"><span class="lab">${auto_ ? 'Share in percent' : 'Amount'}</span><input class="in n" inputmode="decimal" data-key="tamount" data-trade="amount" placeholder="${auto_ ? '50' : '0.0000'}" value="${esc(t.amount)}"></label><label class="fld grow"><span class="lab">${auto_ ? 'Every hours' : 'Price'}</span><input class="in n" inputmode="decimal" data-key="tprice" data-trade="price" placeholder="${auto_ ? '12' : nf(p * (t.type === 'limit' ? 1.1 : .9), 2)}" value="${esc(t.price)}"></label></div><span class="mute">${{ limit: 'Sells by itself when the price climbs to your number.', stop: 'Sells by itself when the price falls to your number.', auto: 'Sells a part of your coins again and again.' }[t.type]} The money goes to the facility account.</span><button class="btn pri wide" data-act="trade-new" ${can && +t.amount > 0 && +t.price > 0 ? '' : 'disabled'}>Place order</button></div>
      <div class="card col" style="gap:0;flex:1"><header><span class="lab">Open orders</span><span class="r">${chip(snap.trades.length)}</span></header><div class="scroll grow" style="padding:0 calc(16 * var(--u));display:flex;flex-direction:column" data-scroll="trades">${list || empty('list-check', 'No open orders')}</div></div>
      <div class="card col" style="gap:0;flex:1"><header><span class="lab">News</span></header>${newsList()}</div></div></div>`;
}

// ── pools, contracts, colocation ──────────────────────────────────────────
function pools() {
  const top = `<div class="row">${seg([['pools', 'Pools'], ['contracts', 'Contracts'], ['colo', 'Rent out']], ui.ptab, 'ptab')}</div>`, can = snap.perms.rigs, C = snap.contracts;
  if (ui.ptab === 'contracts') return `${top}<div class="split" style="grid-template-columns:minmax(0,1fr) minmax(0,1fr)"><div class="card col" style="gap:0"><header><span class="lab">Offers</span><span class="r mute">New ones <b class="n" data-until="${C.renew}" data-clock="1"></b></span></header><div class="scroll grow" style="padding:0 calc(16 * var(--u));display:flex;flex-direction:column">${C.offers.map((o) => `<div class="kv" style="padding:calc(14 * var(--u)) 0"><span class="tk n">${tk(o.coin)}</span><span class="grow"><b style="display:block">${esc(o.client)}</b><span class="mute n">Mine it for ${nf(o.need, 1)} GH/s hours within ${o.hours} h</span></span><b class="n teal" style="font-size:calc(17 * var(--u))">${usd(o.reward)}</b><button class="btn sm pri" data-act="con-take" data-v="${o.id}" ${can ? '' : 'disabled'}>Accept</button></div>`).join('') || empty('file-signature', 'No offers right now')}</div></div>
    <div class="card col" style="gap:0"><header><span class="lab">Running</span></header><div class="scroll grow" style="padding:0 calc(16 * var(--u));display:flex;flex-direction:column">${C.mine.map((o) => `<div style="padding:calc(14 * var(--u)) 0;border-bottom:1px solid var(--soft)"><div class="row" style="margin-bottom:calc(8 * var(--u))"><span class="tk n">${tk(o.coin)}</span><b class="grow">${esc(o.client)}</b><b class="n teal">${usd(o.reward)}</b></div>${bar((o.have / o.need) * 100)}<div class="row mute" style="margin-top:calc(7 * var(--u))"><span class="n grow">${nf(o.have, 2)} of ${nf(o.need, 1)} GH/s hours</span><span class="n" data-until="${o.due}" data-clock="1"></span><button class="btn sm" data-act="con-drop" data-v="${o.id}" ${can ? '' : 'disabled'}>Cancel</button></div></div>`).join('') || empty('hourglass', 'Accept a contract and mine its coin. The bonus comes on top of the coins.')}</div></div></div>`;
  if (ui.ptab === 'colo') return top + coloView();
  const run = active();
  return `${top}<div style="display:grid;grid-template-columns:repeat(4,1fr);gap:calc(14 * var(--u))">${D.poolOrder.map((k) => { const p = D.pools[k], g = snap.pings[k] || {}, on = snap.facility.pool === k; return `<button class="card pad col pool ${on ? 'on' : ''}" data-act="pool" data-v="${k}" ${can ? '' : 'disabled'}><div class="row"><b class="grow" style="font-size:calc(16 * var(--u))">${esc(p.label)}</b>${on ? chip('In use', 't') : ''}</div><span class="sub" style="min-height:calc(36 * var(--u))">${esc(p.desc)}</span><div><div class="kv"><span>Fee</span><b>${nf(p.fee * 100, 1)}%</b></div><div class="kv" data-tip="Delay of the connection. The payout sways with it"><span>Ping</span><b>${g.ms || 0} ms</b></div><div class="kv"><span>Payout</span><b>${p.solo ? 'Whole blocks' : `Steady, ±${nf((g.sway || 0) * 100, 0)}%`}</b></div></div></button>`; }).join('')}</div>
    <div class="card col grow" style="gap:0"><header><span class="lab">Solo mining: how often you would get paid</span><span class="r mute">With the rigs that are mining now</span></header><div style="padding:0 calc(16 * var(--u))">${D.coinOrder.map((c) => { const gh = run.filter((x) => x.coin === c).reduce((a, x) => a + x.hash[c], 0) / 1000, per = gh / D.chainRules.solo, x = snap.chain.coins[c]; return `<div class="kv"><span class="tk n">${tk(c)}</span><span class="grow">${esc(D.coins[c].name)}</span><span class="mute n">${nf(x.block, 3)} ${tk(c)} per block, ${usd(x.block * snap.prices[c].price)}</span><b style="min-width:calc(170 * var(--u));text-align:right">${gh > 0 ? `about every ${per > 1 ? nf(60 / per, 0) + ' min' : nf(1 / per, 1) + ' h'}` : '-'}</b></div>`; }).join('')}</div></div>`;
}
function coloView() {
  const c = snap.colo, can = snap.perms.colo; if (!ui.colo) ui.colo = { open: c.open, slots: c.slots, fee: c.fee, cut: Math.round(c.cut * 100) }; const f = ui.colo;
  const cards = snap.components.filter((x) => x.state === 'storage' && D.items[x.item].cat === 'gpu' && !x.fault);
  const inp = (k, l, u) => `<label class="fld grow"><span class="lab">${l}</span><input class="in n" inputmode="decimal" data-key="colo-${k}" data-colo="${k}" value="${esc(f[k])}"></label>`;
  return `<div class="split" style="grid-template-columns:minmax(0,1fr) minmax(0,1fr)"><div class="col"><div class="card col" style="gap:0;flex:1"><header><span class="lab">Rent a slot elsewhere</span></header><div style="padding:calc(12 * var(--u)) calc(16 * var(--u));border-bottom:1px solid var(--soft)"><select class="in" data-key="rent" data-in="rent"><option value="">Choose a card from your storage</option>${cards.map((x) => `<option value="${x.serial}" ${ui.rent === x.serial ? 'selected' : ''}>${esc(D.items[x.item].label)}, ${x.serial}, ${nf(x.cond, 0)}%</option>`).join('')}</select></div><div class="scroll grow" style="padding:0 calc(16 * var(--u));display:flex;flex-direction:column">${c.offers.map((o) => `<div class="kv" style="padding:calc(12 * var(--u)) 0"><span class="grow"><b style="display:block">${esc(o.label)}</b><span class="mute n">$${nf(o.fee, 0)} per kWh, keeps ${n0(o.cut * 100)}%, ${o.free} free</span></span><button class="btn sm pri" data-act="rent" data-v="${o.id}" ${can && ui.rent ? '' : 'disabled'}>Rent</button></div>`).join('') || empty('building', 'No facility offers slots right now')}</div></div>
      <div class="card col" style="gap:0;flex:1"><header><span class="lab">Your cards elsewhere</span></header><div class="scroll grow" style="padding:0 calc(16 * var(--u));display:flex;flex-direction:column">${c.away.map((x) => `<div class="kv"><span class="dot ${x.online ? 'on' : ''}"></span><span class="grow cut"><b>${esc(D.items[x.item].label)}</b> <span class="mute n">${x.serial}</span><br><span class="mute">${esc(x.host)}, ${nf(x.cond, 0)}%</span></span><b class="teal">${usd(x.earned)}</b><button class="btn sm" data-act="colo-end" data-v="${x.serial}" ${can ? '' : 'disabled'}>Bring back</button></div>`).join('') || empty('truck-arrow-right', 'None of your cards is rented in')}</div></div></div>
    <div class="col"><div class="card pad col"><div class="row"><div class="grow"><b style="font-size:calc(15 * var(--u))">Rent out your free slots</b><div class="mute">${c.can ? 'Tenants pay the power and leave you a share of their coins' : `Needs a tier ${D.coloRules.tier} facility`}</div></div><button class="sw ${f.open ? 'on' : ''}" data-act="colo-open" ${c.can && can ? '' : 'disabled'}></button></div><div class="row">${inp('slots', 'Slots')}${inp('fee', '$ per kWh')}${inp('cut', 'Your share %')}</div><button class="btn pri wide" data-act="colo-save" ${c.can && can ? '' : 'disabled'}>Save offer</button></div>
      <div class="card col grow" style="gap:0"><header><span class="lab">Tenants</span><span class="r">${c.earned ? chip(usd(c.earned) + ' earned', 't') : ''}</span></header><div class="scroll grow" style="padding:0 calc(16 * var(--u));display:flex;flex-direction:column">${c.tenants.map((x) => `<div class="kv"><span class="grow cut"><b>${esc(x.name)}</b><br><span class="mute">${esc(D.items[x.item].label)} in ${esc(x.rack)}</span></span><b class="teal">${usd(x.earned)}</b><button class="btn sm" data-act="colo-end" data-v="${x.serial}" ${can ? '' : 'disabled'}>End</button></div>`).join('') || empty('users', 'No tenants yet')}</div></div></div></div>`;
}

// ── security ──────────────────────────────────────────────────────────────
function security() {
  const a = snap.access, can = snap.perms.security, n = D.cameras[snap.facility.shell], live = snap.panel.main && snap.panel.circuits.aux === 'on';
  const cams = Array.from({ length: n }, (_, i) => `<button class="cam ${live ? '' : 'dead'}" data-act="cctv" data-v="${i + 1}" ${live ? '' : 'disabled'}><span>${ic('video')}</span><b>Camera ${i + 1}</b><span class="mute">${live ? 'Live' : 'No signal'}</span></button>`).join('');
  const sup = snap.units.filter((u) => u.cat === 'suppression');
  return `<div class="split" style="grid-template-columns:minmax(0,1fr) calc(440 * var(--u))"><div class="col"><div class="card col" style="gap:0;flex:none"><header><span class="lab">Cameras</span><span class="r">${live ? '' : chip('Aux circuit is off', 'w')}</span></header><div class="cams">${cams}</div></div>
      <div class="card col grow" style="gap:0"><header><span class="lab">Fire extinguishers</span><span class="r">${sup.length ? chip(`${sup.filter((u) => !u.empty && u.on).length} of ${sup.length} ready`, sup.some((u) => u.empty) ? 'w' : 'g') : chip('None', 'w')}</span></header><div class="scroll grow" style="display:flex;flex-direction:column">${unitRows(['suppression'], () => 'CO2') || empty('fire-extinguisher', 'A fire extinguisher puts out one fire by itself. Buy one in the store.')}</div></div></div>
    <div class="col">${a ? `<div class="card pad col"><span class="lab">Door</span><div class="row"><label class="fld grow"><span class="lab">PIN, 4 to 6 digits</span><input class="in n" inputmode="numeric" maxlength="6" data-key="pin" data-pin="1" placeholder="${a.pin ? a.pin : 'Keypad is off'}" value="${esc(ui.pin)}" ${can ? '' : 'disabled'}></label><button class="btn pri" style="align-self:flex-end" data-act="pin-set" ${can && ui.pin.length >= 4 ? '' : 'disabled'}>Set</button><button class="btn" style="align-self:flex-end" data-act="pin-off" ${can && a.pin ? '' : 'disabled'}>Off</button></div><span class="mute">Whoever knows the PIN gets in as a visitor: may look around, nothing else.</span>
        <div class="kv"><span>Check keycards<br><span class="mute" style="font-size:calc(11 * var(--u))">Crew without a card stays outside</span></span><button class="sw ${a.card ? 'on' : ''}" data-act="acc" data-v="card" ${can ? '' : 'disabled'}></button></div><div class="kv" style="border:0;padding-bottom:0"><span>Motion alert<br><span class="mute" style="font-size:calc(11 * var(--u))">Message when a visitor comes in</span></span><button class="sw ${a.motion ? 'on' : ''}" data-act="acc" data-v="motion" ${can ? '' : 'disabled'}></button></div></div>
      <div class="card col grow" style="gap:0"><header><span class="lab">Visitor passes</span></header><div class="row" style="padding:calc(12 * var(--u)) calc(16 * var(--u));border-bottom:1px solid var(--soft)"><input class="in n" inputmode="numeric" data-key="ptarget" data-pass="target" placeholder="Player ID" value="${esc(ui.pass.target)}"><input class="in n" style="width:calc(80 * var(--u))" inputmode="numeric" data-key="phours" data-pass="hours" value="${esc(ui.pass.hours)}"><span class="mute">hours</span><button class="btn" data-act="pass-new" ${can ? '' : 'disabled'}>Give</button></div><div class="scroll grow" style="padding:0 calc(16 * var(--u));display:flex;flex-direction:column">${a.passes.map((g) => `<div class="kv"><span class="grow"><b>${esc(g.name)}</b></span><span class="mute n" data-until="${g.stop}"></span><button class="btn sm dan" data-act="pass-del" data-v="${g.id}" ${can ? '' : 'disabled'}>Take back</button></div>`).join('') || empty('id-badge', 'No passes. The visitor has to stand at the entrance.')}</div></div>` : `<div class="card grow" style="display:flex">${empty('lock', 'Only people with the security right see the door settings')}</div>`}</div></div>`;
}
function cctvView() {
  const n = D.cameras[snap.facility.shell];
  return `<div class="cctv"><div class="ch"><span class="rec"></span><b class="n">CAM ${ui.cctv}</b><span class="n" data-now="1"></span></div><div class="cb">${Array.from({ length: n }, (_, i) => `<button class="btn ${ui.cctv === i + 1 ? 'pri' : ''}" data-act="cctv" data-v="${i + 1}">Camera ${i + 1}</button>`).join('')}<button class="pill-close" data-act="cctv" data-v="0">Close</button></div></div>`;
}

// ── facility: crew and infrastructure ─────────────────────────────────────
const PERM = { view: 'View stats', rigs: 'Toggle rigs', build: 'Build and repair', storage: 'Order stock', sell: 'Sell coins', power: 'Pay power', colo: 'Rent out slots', security: 'Security' };
const permSet = (perms, attr, off) => `<div class="row" style="gap:calc(6 * var(--u));flex-wrap:wrap">${Object.entries(PERM).map(([k, t]) => { const y = k === 'view' ? perms[k] !== false : perms[k]; return `<button class="chip ${y ? 't' : ''}" style="height:calc(26 * var(--u))" ${attr} data-p="${k}" ${off ? 'disabled' : ''}>${ic(y ? 'check' : 'minus')}${t}</button>`; }).join('')}</div>`;
const LEVEL_TEXT = { power: (v) => `${v} kW from the grid`, cooling: (v) => `${v} kW of heat removed`, workbench: (v) => `${Math.round((1 - v) * 100)}% faster assembly`, network: (v) => `+${Math.round((v - 1) * 100)}% hashrate`, storage: (v) => `${v} components`, security: (v) => `${v} crew seats`, automation: (v) => `${Math.round((1 - v) * 100)}% less wear` };
function upgrades() {
  const f = snap.facility, own = snap.role === 'owner';
  const cards = D.infraOrder.map((k) => {
    const i = D.infra[k], l = f.levels[k], t = LEVEL_TEXT[k], max = l >= D.maxTier, cap = l >= f.tier, price = Math.floor(i.price * D.factor ** (l - 1));
    return `<div class="card pad col" style="gap:calc(10 * var(--u))"><div class="row"><span class="tile">${ic(i.icon)}</span><div class="grow"><b style="font-size:calc(15 * var(--u))">${i.label}</b><div class="mute">${i.desc}</div></div>${chip('Level ' + l)}</div><div class="pips">${Array.from({ length: D.maxTier }, (_, n) => `<i class="${n < l ? 'on' : n >= f.tier ? 'cap' : ''}"></i>`).join('')}</div>
      <div><div class="kv"><span>Now</span><b>${t(D.levels[k][l - 1])}</b></div><div class="kv"><span>Next level</span><b class="${max ? 'mute' : ''}">${max ? 'Highest level' : t(D.levels[k][l])}</b></div></div><button class="btn wide ${max || cap ? '' : 'pri'}" style="margin-top:auto" data-act="infra" data-v="${k}" ${own && !max && !cap ? '' : 'disabled'}>${max ? 'Complete' : cap ? `Needs tier ${l + 1}` : `Upgrade ${usd(price)}`}</button></div>`;
  }).join('');
  const m = f.move;
  const tier = `<div class="card pad col" style="gap:calc(10 * var(--u));border-color:rgba(var(--a) / .4)"><div class="row"><span class="tile">${ic('building')}</span><div class="grow"><b style="font-size:calc(15 * var(--u))">Facility tier</b><div class="mute">Unlocks hardware and levels</div></div>${chip(`Tier ${f.tier}`, 't')}</div><div class="pips">${Array.from({ length: D.maxTier }, (_, n) => `<i class="${n < f.tier ? 'on' : n >= f.maxTier ? 'cap' : ''}"></i>`).join('')}</div><div><div class="kv"><span>Highest tier here</span><b>Tier ${f.maxTier}</b></div><div class="kv"><span>Racks</span><b>${snap.rigs.length} of ${Object.values(D.tierRacks)[f.tier - 1]}</b></div></div><button class="btn wide ${f.tierPrice ? 'pri' : ''}" style="margin-top:auto" data-act="tier" ${own && f.tierPrice ? '' : 'disabled'}>${f.tierPrice ? `Tier ${f.tier + 1} for ${usd(f.tierPrice)}` : 'Fully expanded'}</button></div>`;
  const move = `<div class="card pad row">${ic('warehouse', 'teal')}<div class="grow"><b>${esc(f.shellLabel)}</b><div class="mute">${m ? `Move into the ${esc(m.label)}. Equipment moves along, what does not fit goes to storage.` : 'This is the largest building.'}</div></div>${m ? `<button class="btn ${f.tier >= m.tier ? 'pri' : ''}" data-act="moveup" ${own && f.tier >= m.tier ? '' : 'disabled'}>${f.tier >= m.tier ? usd(m.price) : `Needs tier ${m.tier}`}</button>` : ''}</div>`;
  return `<div class="grow" style="display:grid;grid-template-columns:repeat(4,1fr);grid-auto-rows:minmax(0,1fr);gap:calc(14 * var(--u))">${tier}${cards}</div>${move}`;
}
const KIND = { all: 'Everything', door: 'Door', breaker: 'Breakers', rig: 'Rigs', part: 'Parts', storage: 'Storage', order: 'Orders', sale: 'Sales', cash: 'Withdrawals', care: 'Care', fault: 'Faults', fire: 'Fire' };
function crew() {
  const f = snap.facility, own = snap.role === 'owner', log = Array.isArray(snap.log) ? snap.log : null;
  const list = snap.crew.map((m) => `<div class="mem"><div class="row"><span class="tile off">${ic('user')}</span><span class="grow cut"><b>${esc(m.name)}</b><br><span class="mute">${m.accepted ? 'Member' : 'Invitation sent'}</span></span><span class="mute" data-tip="Only matters while keycards are checked at the door">Keycard</span><button class="sw ${m.card ? 'on' : ''}" data-act="card" data-v="${esc(m.id)}" ${own ? '' : 'disabled'}></button><button class="btn sm dan" data-act="kick" data-v="${esc(m.id)}" ${own ? '' : 'disabled'}>Remove</button></div>${permSet(obj(m.perms), `data-act="perm" data-v="${esc(m.id)}"`, !own)}</div>`).join('');
  const lines = (log || []).filter((l) => ui.logk === 'all' || l.kind === ui.logk).map((l) => `<div class="kv lg"><span class="mute n" data-tip="${new Date((l.at - skew) * 1000).toLocaleString()}">${ago(l.at)}</span><b class="cut">${esc(l.who)}</b><span class="grow">${esc(l.text)}</span></div>`).join('');
  return `<div class="split" style="grid-template-columns:minmax(0,1.05fr) minmax(0,1fr)"><div class="col"><div class="card col grow" style="gap:0"><header><span class="lab">Crew</span><span class="r">${chip(`${snap.crew.length} of ${f.crewMax} seats`)}</span></header><div class="scroll grow" style="display:flex;flex-direction:column" data-scroll="crew"><div class="mem"><div class="row"><span class="tile">${ic('crown')}</span><span class="grow"><b>${esc(f.owner || 'No owner')}</b><br><span class="mute">Owner</span></span>${chip('Full access', 't')}</div></div>${list}</div></div>
      <div class="card pad col" style="gap:calc(12 * var(--u))"><div class="row"><span class="lab grow">Invite somebody</span><input class="in n" style="width:calc(150 * var(--u))" inputmode="numeric" data-key="inv" data-inv="1" placeholder="Player ID" value="${esc(ui.invite.target)}" ${own ? '' : 'disabled'}><button class="btn pri" data-act="invite" ${own ? '' : 'disabled'}>${ic('paper-plane')}Invite</button></div>${permSet(ui.invite.perms, 'data-act="inv-perm"', !own)}<span class="mute">They have to stand at the entrance, and answer there.</span></div></div>
    <div class="card col" style="gap:0"><header><span class="lab">Activity log</span><span class="r"><select class="in" style="width:calc(160 * var(--u));height:calc(28 * var(--u))" data-key="logk" data-in="logk">${Object.entries(KIND).map(([k, t]) => `<option value="${k}" ${ui.logk === k ? 'selected' : ''}>${t}</option>`).join('')}</select></span></header><div class="scroll grow" style="padding:0 calc(16 * var(--u));display:flex;flex-direction:column" data-scroll="log">${log ? lines || empty('clipboard-list', 'Nothing here yet') : empty('lock', 'Only people with the security right see the log')}</div></div></div>`;
}
const VIEW = { overview, planner, market, storage, rigs, repair, power, cooling, wallet, pools, security, crew };

// ── entrance card ─────────────────────────────────────────────────────────
function entranceView() {
  const e = entrance;
  const q = `<div class="quad"><div><span class="lab">Tier</span><b>${e.tier} <span class="mute" style="font-size:calc(12 * var(--u))">of ${e.maxTier}</span></b></div><div><span class="lab">Power</span><b>${e.power} kW</b></div><div><span class="lab">Storage</span><b>${e.storage} <span class="mute" style="font-size:calc(12 * var(--u))">parts</span></b></div><div><span class="lab">Crew</span><b>${e.crew} <span class="mute" style="font-size:calc(12 * var(--u))">people</span></b></div></div>`;
  let foot;
  if (e.sale) foot = `<div class="row"><div class="grow"><span class="lab">Price</span><b style="display:block;font-size:calc(24 * var(--u));font-weight:800">${usd(e.price)}</b><span class="mute">You have ${usd(e.funds)}</span></div><button class="btn pri" data-act="buy" ${e.blocked ? 'disabled' : ''}>${ic('key')}Buy facility</button></div>`;
  else if (e.invited) foot = `<div class="issue">${ic('user-plus', 'teal')}<span>You are invited to join the crew of this facility.</span></div><div class="row" style="justify-content:flex-end"><button class="btn" data-act="answer" data-v="0">Decline</button><button class="btn pri" data-act="answer" data-v="1">Accept</button></div>`;
  else if (e.role || e.admin) foot = `<div class="row"><span class="grow">${chip(e.role === 'owner' ? 'Owner' : e.role === 'guest' ? 'Visitor' : e.role ? 'Crew' : 'Admin', 't')}</span><button class="btn pri" data-act="enter" ${e.blocked && !e.admin ? 'disabled' : ''}>${ic('door-open')}Enter</button></div>`;
  else foot = `<div class="issue">${ic('lock', 'mute')}<span>This facility is privately owned.</span></div>`;
  if (e.keypad && !e.sale && e.role !== 'owner' && !(e.role && !e.blocked && e.role !== 'crew')) foot += `<div class="row pinrow"><span class="tile">${ic('keyboard')}</span><input class="in n" inputmode="numeric" maxlength="6" type="password" data-key="door" data-door="1" placeholder="PIN" value="${esc(ui.door || '')}"><button class="btn pri" data-act="door" ${(ui.door || '').length >= 4 ? '' : 'disabled'}>Unlock</button></div>`;
  return `<div class="mini">${ticks}${head(esc(e.label), '', false)}<div class="in-body"><div class="row"><span class="tile">${ic('warehouse')}</span><div class="grow"><b style="font-size:calc(15 * var(--u))">${esc(e.shell)}</b><div class="mute">Mining facility</div></div></div>${q}${e.sale ? `<div class="issue">${ic('lightbulb', 'teal')}<span>Here you build computers that earn coins. You sell the coins for money. After you buy it, the game shows you every step.</span></div>` : ''}${e.blocked ? `<div class="issue">${ic('ban', 'amber')}<span>${esc(e.blocked)}</span></div>` : ''}${foot}</div></div>${keys([['Esc', 'Close']])}`;
}

// ── facility registry ─────────────────────────────────────────────────────
const blank = () => ({ id: null, label: 'New facility', shell: Object.keys(D.shells).sort()[0], price: 60000, tier: 1, maxTier: D.maxTier, entrance: { x: 0, y: 0, z: 0, h: 0, r: D.entranceR }, job: '', gang: '', gates: { job: false, gang: false }, levels: Object.fromEntries(D.infraOrder.map((k) => [k, 1])) });
const toForm = (f) => ({ id: f.id, label: f.label, shell: f.shell, price: f.price, tier: f.tier, maxTier: f.maxTier, entrance: { r: D.entranceR, ...f.entrance }, job: f.job || '', gang: f.gang || '', gates: { job: !!f.job, gang: !!f.gang }, levels: { ...f.levels } });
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
    items: () => D.tabs.map((t) => `<div><span class="lab">${t.label}</span><div class="ep">${D.order.filter((i) => D.tabOf[D.items[i].cat] === t.id).map((i) => `<label class="card">${pic(i)}<span class="grow cut">${esc(D.items[i].label)}</span>${num('items.' + i)}</label>`).join('')}</div></div>`).join('') + `<div><span class="lab">Supplies</span><div class="ep">${D.supplyOrder.map((k) => `<label class="card">${pic(D.supplies[k].image)}<span class="grow cut">${esc(D.supplies[k].label)}</span>${num('supplies.' + k)}</label>`).join('')}</div></div>`,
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
      <div class="card pad form">${fld(6, 'Name', inp('label', 'text', 'maxlength="60"'))}${fld(6, 'Interior shell', `<select class="in" data-key="f-shell" data-f="shell">${Object.keys(D.shells).sort().map((k) => `<option value="${k}" ${f.shell === k ? 'selected' : ''}>${esc(D.shells[k].label)}${D.shells[k].minTier > 1 ? `, from tier ${D.shells[k].minTier}` : ''}</option>`).join('')}</select>`)}${fld(4, 'Purchase price', inp('price', 'number', 'min="0"'))}${fld(4, 'Starting tier', `<select class="in" data-key="f-tier" data-f="tier">${Array.from({ length: D.maxTier }, (_, i) => `<option ${f.tier === i + 1 ? 'selected' : ''}>${i + 1}</option>`).join('')}</select>`)}${fld(4, 'Highest tier', `<select class="in" data-key="f-max" data-f="maxTier">${Array.from({ length: D.maxTier }, (_, i) => `<option ${f.maxTier === i + 1 ? 'selected' : ''}>${i + 1}</option>`).join('')}</select>`)}</div>
      <div class="card pad form">${fld(2, 'X', inp('entrance.x', 'number', 'step="0.01"'))}${fld(2, 'Y', inp('entrance.y', 'number', 'step="0.01"'))}${fld(2, 'Z', inp('entrance.z', 'number', 'step="0.01"'))}${fld(3, 'Heading', inp('entrance.h', 'number', 'step="0.1"'))}${fld(3, 'Radius in metres', inp('entrance.r', 'number', `step="0.25" min="${D.radius[0]}" max="${D.radius[1]}"`))}<button class="btn pri" style="grid-column:span 6" data-act="a-sphere">${ic('circle-dot')}Place with the sphere</button><button class="btn" style="grid-column:span 6" data-act="a-coords">${ic('crosshairs')}Capture my position</button>${gate('job', 'Only for a job')}${gate('gang', 'Only for a gang')}</div>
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
  const care = bench.care && !b ? `<div class="carebox"><div class="kv"><span class="grow">Card connectors<br><span class="mute">${bench.care.riser === 'shielded' ? 'Strong' : 'Simple'}, ${bench.care.rh}%</span></span><button class="btn sm" data-act="kit" data-v="riser" ${bench.care.kits.riser ? '' : 'disabled'} >Swap (${bench.care.kits.riser})</button></div><div class="kv"><span class="grow">Power cables<br><span class="mute">${bench.care.cable === 'dedicated' ? 'One for each card' : 'Shared'}, ${bench.care.ch}%</span></span><button class="btn sm" data-act="kit" data-v="cable" ${bench.care.kits.cable ? '' : 'disabled'}>Swap (${bench.care.kits.cable})</button></div></div>` : '';
  const ready = D.steps.every((s) => (s === 'gpu' ? bench.gpus > 0 : bench.mounted[s]));
  benchEl.innerHTML = `<div class="bench ${first ? '' : 'still'}">${ticks}<header class="top"><span class="mark"></span><h1 class="cut">Bench</h1><div class="end"><span class="mute cut">${esc(bench.name)}</span>${b ? '' : '<button class="pill-close" data-act="close">Close</button>'}</div></header>${now}<div class="scroll grow" data-scroll="bench">${rows}</div>${care}<div style="padding:calc(12 * var(--u)) calc(16 * var(--u));border-top:1px solid var(--soft)"><div class="row" style="justify-content:space-between;margin-bottom:calc(7 * var(--u))"><span class="lab">Mounted</span><b>${have} of ${total}</b></div>${bar((have / total) * 100)}${ready ? `<div class="issue" style="margin-top:calc(6 * var(--u))">${ic('laptop', 'teal')}<span>${bench.booted ? 'Ready. Start it from the laptop.' : 'Ready for the first boot on the laptop.'}</span></div>` : ''}</div></div>`;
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

// ── breaker panel ─────────────────────────────────────────────────────────
function drawPanel(first) {
  if (!panel) { benchEl.innerHTML = ''; benchEl.className = ''; return; }
  const P = panel, r = P.room, can = P.can, pct = (P.load / Math.max(.01, P.capacity)) * 100;
  benchEl.className = 'right';
  benchEl.innerHTML = `<div class="bench ${first ? '' : 'still'}">${ticks}<header class="top"><span class="mark"></span><h1 class="cut">Power panel</h1><div class="end">${P.panels > 1 ? `<span class="mute">Panel ${P.panel}</span>` : ''}<button class="pill-close" data-act="close">Close</button></div></header>
    <div class="now"><span class="lab">Main switch</span><button class="lever ${r.lever ? 'on' : ''}" data-act="cb" data-v="main" data-n="${r.lever ? 0 : 1}" ${can && !P.disconnected ? '' : 'disabled'}><span class="arm"></span><span class="grow"><b>${r.lever ? 'On' : r.tripped ? 'Dropped' : 'Off'}</b><br><span class="mute">${P.disconnected ? 'Your power is cut off. Pay the bill on the laptop' : r.lever ? 'Click to turn everything off' : 'Click to turn the power on'}</span></span></button>${r.lever ? `<div class="meter"><div class="row"><span class="sub">Power use</span><b>${nf(P.load, 2)} of ${kws(P.capacity, 1)}</b></div>${bar(pct, pct > 100 ? 'bad' : pct > 85 ? 'warn' : '')}</div>` : ''}</div>
    <div class="scroll grow">${P.list.map((c) => { const v = r.circuits[c.id], q = c.limit ? (c.load / c.limit) * 100 : 0; return `<div class="cb ${v}"><button class="tog ${v}" data-act="cb" data-v="${c.id}" data-n="${v === 'on' ? 0 : 1}" ${can ? '' : 'disabled'}><i></i></button><span class="grow"><b>${c.label}</b><br><span class="${v === 'trip' ? 'red' : 'mute'}" style="font-size:calc(11.5 * var(--u))">${v === 'trip' ? 'Dropped: too much power. Stop a rig on this row, then click' : v === 'off' ? 'Off' : c.limit ? `<span class="n">${nf(c.load, 1)} of ${nf(c.limit, 1)} kW</span>` : `<span class="n">${kws(c.load)}</span>`}</span></span>${c.limit && v === 'on' ? `<span style="width:calc(70 * var(--u))">${bar(q, q > 100 ? 'bad' : q > 85 ? 'warn' : '')}</span>` : ''}</div>`; }).join('')}</div></div>`;
}
// ── repair bench ──────────────────────────────────────────────────────────
let svSel = null, svBusy = false, meterPts = null, svNote = null;
function drawService(first) {
  if (!service) { benchEl.innerHTML = ''; return; }
  const L = service.parts, c = L.find((x) => x.serial === svSel), st = (k) => (service.supplies && service.supplies[k]) || 0;
  let now_;
  if (meterPts) now_ = `<div class="now"><span class="lab">Multimeter</span><h2>Which reading is wrong?</h2><span class="sub">Compare it with the value in brackets, then choose the faulty point.</span>${meterPts.map((p, i) => `<button class="pick mp" data-act="mp" data-v="${i + 1}"><span class="n rd">${nf(p.value, 2)}</span><span class="cut"><b>${esc(p.name)}</b><br><span class="mute n">${p.unit === 'ohm' ? 'Ohm' : p.unit} (${nf(p.want, 2)})</span></span>${ic('chevron-right', 'mute')}</button>`).join('')}<button class="btn wide" data-act="mp" data-v="0">Everything looks fine</button></div>`;
  else if (c) {
    const d = D.items[c.item], chipP = d.cat === 'gpu' || d.cat === 'cpu', need = (o) => Object.entries(o).every(([k, n]) => st(k) >= n), cost = c.fault && c.fault !== 'unknown' ? { fan: 1, vrm: 2, psu: 2, riser: 1 }[c.fault] : Math.max(1, Math.ceil((100 - (c.repairs || 0) * 6 - c.cond) / 35)), top = 100 - (c.repairs || 0) * 6;
    const b = (k, l, i, ok, tip) => `<button class="btn wide ${k === 'repair' && c.fault ? 'pri' : ''}" data-act="sv" data-v="${k}" ${ok && !svBusy ? '' : 'disabled'}>${ic(i)}${l}</button><span class="mute" style="font-size:calc(11 * var(--u));margin-top:calc(-5 * var(--u))">${tip}</span>`;
    now_ = `<div class="now"><span class="lab">On the mat</span><div class="row"><h2 class="grow">${esc(d.label)}</h2>${chipP ? grade(c.q) : ''}</div><span class="mute n">${c.serial}, ${nf(c.cond, 1)}%${c.hours ? ', ' + nf(c.hours, 0) + ' h' : ''}${c.paste !== undefined ? `, paste ${n0(c.paste)}%` : ''}</span>${c.fault ? chip(c.fault === 'unknown' ? 'Broken. Press Measure' : FIX[c.fault], 'r') : ''}${svNote ? `<div class="issue">${ic(svNote[0], svNote[1])}<span>${svNote[2]}</span></div>` : ''}
      ${b('measure', 'Measure', 'wave-square', true, 'Find out what is broken')}${b('repair', 'Repair', 'screwdriver-wrench', need({ spares: cost }) && c.fault !== 'unknown' && (c.fault || c.cond < top - 8), `${cost} x spare parts, ${st('spares')} in stock`)}${chipP ? b('repaste', 'Repaste', 'fill-drip', need(d.cat === 'gpu' ? { paste: 1, pads: 1 } : { paste: 1 }), `${st('paste')} paste, ${st('pads')} pads in stock`) + b('bench', 'Benchmark', 'gauge-high', !c.fault, 'Shows the grade of the chip') : ''}</div>`;
  } else now_ = `<div class="now"><span class="lab">Repair bench</span><h2>Choose a part</h2><span class="sub">Only parts from storage can be worked on. Take them out of the rack first.</span></div>`;
  benchEl.innerHTML = `<div class="bench ${first ? '' : 'still'}">${ticks}<header class="top"><span class="mark"></span><h1 class="cut">Repair bench</h1><div class="end">${svBusy ? '' : '<button class="pill-close" data-act="close">Close</button>'}</div></header>${now_}<div class="scroll grow" data-scroll="sv">${L.map((x) => `<button class="st ${x.serial === svSel ? 'on' : ''}" style="width:100%;text-align:left" data-act="sv-pick" data-v="${x.serial}" ${svBusy ? 'disabled' : ''}>${pic(x.item)}<span class="cut"><b>${esc(D.items[x.item].label)}</b><br><span class="mute n" style="font-size:calc(11 * var(--u))">${x.serial}</span></span><span class="row" style="gap:calc(8 * var(--u))">${x.fault ? ic('triangle-exclamation', 'red') : x.paste !== undefined && x.paste < 40 ? ic('fill-drip', 'amber') : ''}<b class="n">${nf(x.cond, 0)}%</b></span></button>`).join('') || empty('box-open', 'No cards, processors, supplies or fans in storage')}</div></div>`;
}
// ── compressed air: wipe the dust away ────────────────────────────────────
function dustGame(m) {
  const old = $('dust'); if (old) old.remove();
  if (m.level === undefined) return;
  const box = document.createElement('div'); box.id = 'dust';
  box.innerHTML = `<canvas></canvas><div class="dtop"><b>Compressed air</b><span class="sub">Hold the mouse button and move over the dust</span><div class="bar"><i id="dbar" style="width:0"></i></div></div>`;
  document.body.append(box);
  const c = box.firstChild, W = (c.width = 960), H = (c.height = 480), x = c.getContext('2d'), G = 24, grid = new Uint8Array((W / G) * (H / G));
  for (let i = 0; i < 2600; i++) { const k = 118 + Math.random() * 40; x.fillStyle = `rgba(${k + 10},${k + 3},${k - 10},${.05 + (m.level / 100) * .16})`; const r = 10 + Math.random() * 42; x.beginPath(); x.ellipse(Math.random() * W, Math.random() * H, r, r * .7, Math.random() * 3, 0, 7); x.fill(); }
  let down = false, last = 0, done = 0, over = false;
  const blow = (e) => {
    if (!down || over) return;
    const b = c.getBoundingClientRect(), px = ((e.clientX - b.left) / b.width) * W, py = ((e.clientY - b.top) / b.height) * H, R = 62;
    x.globalCompositeOperation = 'destination-out'; const g = x.createRadialGradient(px, py, 8, px, py, R); g.addColorStop(0, 'rgba(0,0,0,.85)'); g.addColorStop(1, 'rgba(0,0,0,0)'); x.fillStyle = g; x.beginPath(); x.arc(px, py, R, 0, 7); x.fill(); x.globalCompositeOperation = 'source-over';
    for (let gy = 0; gy < H / G; gy++) for (let gx = 0; gx < W / G; gx++) { const k = gy * (W / G) + gx; if (grid[k] < 3 && Math.hypot(gx * G + G / 2 - px, gy * G + G / 2 - py) < R * .8) { grid[k]++; if (grid[k] === 3) done++; } }
    const pct = (done / grid.length) * 100; $('dbar').style.width = pct + '%';
    if (Date.now() - last > 230) { last = Date.now(); post('dust:puff', { x: px / W, y: py / H }); }
    if (pct >= 94) { over = true; post('dust:done', { clean: 100 }); if (window.MOCK) box.remove(); }
  };
  box.addEventListener('mousedown', (e) => { down = true; blow(e); }); box.addEventListener('mouseup', () => { down = false; }); box.addEventListener('mousemove', blow);
  box.finish = () => { if (!over) { over = true; post('dust:done', { clean: Math.round((done / grid.length) * 100) }); } };
}
const sounds = {};
function sound(m) { if (!/^[a-z_]+$/.test(m.name)) return; const a = (sounds[m.name] ||= new Audio(`sound/${m.name}.wav`)).cloneNode(); a.volume = clamp(m.volume ?? .6, 0, 1); a.play().catch(() => {}); }

// ── clicks ────────────────────────────────────────────────────────────────
const rigReq = (extra) => ask('rig:set', { rig: ui.rig, ...extra });
const ACT = {
  close: () => shut(),
  'modal-no': () => closeModal(),
  'modal-yes': () => { const f = modalYes, o = $('oprice'), v = o ? o.value : null; closeModal(); if (f) f(v); },
  help: () => { ui.help = !ui.help; markSeen(ui.app); render(); }, 'help-ok': () => { markSeen(ui.app); render(); },
  app: (v) => { ui.app = v || null; ui.help = false; ui.picker = null; render(true); if (v === 'planner') project(); },
  otab: (v) => { ui.otab = v; render(true); }, mtab: (v) => { ui.mtab = v; render(true); }, wtab: (v) => { ui.wtab = v; render(true); }, ptab: (v) => { ui.ptab = v; render(true); }, rtab: (v) => { ui.rtab = v; render(); }, ttype: (v) => { ui.trade = { type: v, amount: '', price: '' }; render(); }, coin: (v) => { ui.coin = v; render(); },
  'goto-rig': (v) => { ui.rig = v; ui.tune = null; ui.app = 'rigs'; render(true); }, 'shop-for': (v) => { ui.mcat = v; ui.mtab = 'store'; ui.app = 'market'; render(true); },
  // blueprints
  'bp-load': (v) => { const p = snap.plans.find((x) => x.id === v); ui.build = { ...p.build, gpus: { ...obj(p.build.gpus) }, profile: p.build.profile || 'balanced' }; render(); project(); },
  'bp-del': (v) => ask('plan:delete', { id: v }),
  'bp-save': async () => { const n = ui.plan_name.trim(); if (!n) return toast({ kind: 'warning', msg: 'Give the blueprint a name' }); const b = JSON.parse(JSON.stringify(ui.build)); if (await ask('plan:save', { name: n, build: b }, 'Blueprint saved')) { ui.plan_name = ''; const i = root.querySelector('[data-key=bpname]'); if (i) i.value = ''; } },
  // trade between players
  offer: (v) => { const c = snap.components.find((x) => x.serial === v), d = D.items[c.item], rigL = snap.rigs.find((x) => x.id === v); confirmBox({ title: 'Offer to players', text: `${rigL ? esc(rigL.name) + ' with all its parts leaves the floor until it is sold.' : `${esc(d.label)} ${esc(v)}${c.q ? `, grade ${c.q.grade}` : ''}.`} You get the price minus ${nf(D.trade.listingFee * 100, 0)}%.<br><br><input class="in n" id="oprice" inputmode="numeric" placeholder="Price in dollars" value="${Math.max(1, Math.floor(d.price * .8 * c.cond / 100))}">`, yes: 'Offer', danger: false, run: (p) => ask('list:create', { serial: v, price: parseInt(p, 10) || 0 }, 'The offer is online') }); },
  unlist: (v) => ask('list:cancel', { id: v }, 'Back in storage'),
  buyused: (v) => { const l = snap.listings.find((x) => x.id === v); confirmBox({ title: 'Buy used hardware', text: `${esc(D.items[l.item].label)} ${esc(l.serial)} from ${esc(l.seller)} for <b>${usd(l.price)}</b>.`, yes: 'Buy', danger: false, run: () => ask('list:buy', { id: l.id, price: l.price }, 'It is in your storage') }); },
  pickup: () => { ui.pickup = !ui.pickup; render(); },
  claim: async (v) => { const x = await ask('freight:claim', { id: v }); if (x) post('freight', x); },
  // rig care
  night: () => { const x = snap.rigs.find((y) => y.id === ui.rig); ask('rig:night', { rig: ui.rig, on: !x.night }); },
  fanmode: (v) => { ui.tune.fan = v === 'auto' ? 0 : 70; render(); }, 'tune-zero': () => { ui.tune = { core: 0, mem: 0, volt: 100, fan: 0, curve: [...D.tuning.curve] }; render(); },
  flash: async () => { const t = ui.tune, x = await ask('rig:tune', { rig: ui.rig, core: t.core, mem: t.mem, volt: t.volt, fan: t.fan, curve: t.curve }); if (x) toast({ kind: x.over > 0 ? 'warning' : 'success', title: 'Saved', msg: x.over > 0 ? 'These settings are not stable' : 'The settings are stable' }); },
  kit: (v) => post('work:kit', { what: v }),
  // money
  withdraw: () => ask('cash:withdraw', { amount: Math.floor(snap.cash) }, (x) => `${usd(x.paid)} went to your bank account`),
  'trade-new': async () => { const t = ui.trade; if (await ask('trade:create', { coin: ui.coin || D.coinOrder[0], type: t.type, amount: +t.amount, price: +t.price }, 'Order placed')) { ui.trade = { type: t.type, amount: '', price: '' }; root.querySelectorAll('[data-trade]').forEach((e) => { e.value = ''; }); render(); } },
  'trade-del': (v) => ask('trade:cancel', { id: v }), 'con-take': (v) => ask('contract:accept', { id: v }, 'Contract accepted'), 'con-drop': (v) => ask('contract:drop', { id: v }),
  battery: (v) => ask('climate:set', { battery: v }),
  // colocation
  'colo-open': () => { ui.colo.open = !ui.colo.open; render(); }, 'colo-save': () => { const f = ui.colo; ask('colo:offer', { open: f.open, slots: Math.round(+f.slots || 0), fee: +f.fee || 0, cut: (+f.cut || 0) / 100 }, 'Offer saved'); },
  rent: (v) => { const o = snap.colo.offers.find((x) => x.id === +v); ask('colo:rent', { host: o.id, serial: ui.rent, fee: o.fee, cut: o.cut }, 'The card is on its way').then((x) => { if (x) ui.rent = ''; }); }, 'colo-end': (v) => ask('colo:end', { serial: v }, 'The card is back in storage'),
  // security
  cctv: (v) => { ui.cctv = +v || null; post('cctv', { index: +v }); render(); },
  'pin-set': async () => { if (await ask('access:set', { pin: ui.pin }, 'The PIN was changed')) { ui.pin = ''; const i = root.querySelector('[data-pin]'); if (i) i.value = ''; render(); } }, 'pin-off': () => ask('access:set', { pin: '' }, 'The keypad is off'), acc: (v) => ask('access:set', { [v]: !snap.access[v] }),
  'pass-new': async () => { const t = parseInt(ui.pass.target, 10); if (!t) return toast({ kind: 'warning', msg: 'Enter the ID of a player' }); if (await ask('access:pass', { target: t, hours: clamp(parseInt(ui.pass.hours, 10) || 1, 1, 72) }, 'Pass issued')) { ui.pass.target = ''; const i = root.querySelector('[data-pass=target]'); if (i) i.value = ''; } }, 'pass-del': (v) => ask('access:revoke', { id: v }),
  card: (v) => { const m = snap.crew.find((x) => x.id === v), p = { ...obj(m.perms), card: !m.card }; ask('crew:perms', { id: v, perms: p }); },
  moveup: () => { const m = snap.facility.move; confirmBox({ title: 'Move into a larger building', text: `The ${esc(m.label)} costs <b>${usd(m.price)}</b>. Everybody is taken outside for a moment. Equipment that does not fit goes to storage, racks keep their parts.`, yes: 'Move', danger: false, run: () => ask('shell:upgrade') }); },
  door: async () => { if (await ask('access:enter', { id: entrance.id, pin: ui.door }, 'Unlocked')) { ui.door = ''; entrance.role = entrance.role || 'guest'; entrance.blocked = null; render(); post('enter', { id: entrance.id }); } },
  // breaker panel and repair bench
  cb: (v, t) => post('panel:set', { circuit: v, on: t.dataset.n === '1' }),
  'sv-pick': (v) => { svSel = v; svNote = null; const c = service.parts.find((x) => x.serial === v); post('service:show', { item: c.item }); drawService(); },
  sv: async (v) => { svBusy = true; svNote = null; drawService(); const x = await post('service:do', { kind: v, serial: svSel }); svBusy = false; meterPts = null; if (x && x.ok && x.data) { const d = x.data; svNote = v === 'measure' ? (d.right ? (d.fault ? ['circle-check', 'teal', 'Found it: ' + FIX[d.fault]] : ['circle-check', 'teal', 'No fault. This part is fine.']) : ['circle-xmark', 'red', 'That was not it. Measure again.']) : v === 'bench' ? [d.golden ? 'star' : 'gauge-high', d.golden ? 'amber' : 'teal', `${d.golden ? 'Golden sample! ' : ''}Grade ${d.grade}: ${d.hash >= 0 ? '+' : ''}${d.hash}% hash, ${d.watts >= 0 ? '+' : ''}${d.watts}% power, ${d.clock}% headroom`] : ['circle-check', 'teal', v === 'repair' ? `Repaired, ${nf(d.cond, 1)}%` : 'Fresh paste applied']; } drawService(); },
  mp: (v) => { meterPts = null; post('service:answer', { point: +v }); drawService(); },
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
  order: async () => { const n = basketCount(), r = await ask('market:order', { items: ui.basket.items, kits: ui.basket.kits, supplies: ui.basket.supplies, pickup: ui.pickup }); if (r) { if (ui.pickup) toast({ kind: 'success', icon: 'truck', title: 'Order placed', msg: 'The depot packs it. Pick it up from the list of deliveries.' }); else onItsWay(n); ui.basket = { items: {}, kits: {}, supplies: {} }; render(); } },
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
  pay: () => ask('power:pay', {}, (r) => `Paid ${usd(r.paid)}`),
  autopay: () => ask('power:auto', { on: !snap.power.autopay }),
  // wallet
  max: (v) => { ui.sell[v] = (Math.floor(snap.wallet[v] * 1e6) / 1e6).toString(); render(); const i = root.querySelector(`[data-sell="${v}"]`); if (i) i.value = ui.sell[v]; },
  sell: async (v) => { const r = await ask('wallet:sell', { coin: v, amount: +ui.sell[v] }, (x) => `${usd(x.payout)} went to your bank account`); if (r) { ui.sell[v] = ''; const i = root.querySelector(`[data-sell="${v}"]`); if (i) i.value = ''; render(); } },
  // facility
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
  'a-coords': async () => { const c = await post('coords'); admin.form.entrance = { ...admin.form.entrance, x: c.x, y: c.y, z: c.z, h: c.h }; render(); },
  'a-sphere': async () => { root.style.visibility = 'hidden'; const c = await post('sphere', admin.form.entrance); root.style.visibility = ''; if (c && c.x !== undefined) { admin.form.entrance = c; still = true; render(); toast({ kind: 'success', msg: 'Position taken over. Save to apply it.' }); } },
  'a-save': () => {
    const f = admin.form, a = { label: f.label.trim(), shell: f.shell, price: Math.round(+f.price || 0), tier: +f.tier, maxTier: Math.max(+f.tier, +f.maxTier), entrance: Object.fromEntries(Object.entries(f.entrance).map(([k, v]) => [k, k === 'r' ? +v || D.entranceR : +v || 0])), job: f.gates.job ? f.job.trim() : '', gang: f.gates.gang ? f.gang.trim() : '', levels: f.levels };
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
  if (d.t) {
    const k = d.t.split('.'), v = +t.value;
    if (k[1]) { ui.tune.curve[+k[1]] = v; for (let i = 0; i < 3; i++) if ((i < +k[1] && ui.tune.curve[i] > v) || (i > +k[1] && ui.tune.curve[i] < v)) ui.tune.curve[i] = v; } else ui.tune[k[0]] = v;
    root.querySelectorAll('[data-t]').forEach((e) => { const q = e.dataset.t.split('.'), x = q[1] ? ui.tune.curve[+q[1]] : ui.tune[q[0]]; e.value = x; e.style.setProperty('--p', ((x - e.min) / (e.max - e.min)) * 100 + '%'); const o = root.querySelector(`[data-tv="${e.dataset.t}"]`); if (o) o.textContent = `${(q[0] === 'core' || q[0] === 'mem') && x > 0 ? '+' : ''}${x}%`; });
    const st = $('stab'); if (st) st.innerHTML = stabView(stability(snap.rigs.find((x) => x.id === ui.rig), ui.tune));
  } else if (d.target) { t.style.setProperty('--p', ((t.value - 18) / 22) * 100 + '%'); $('tgt').textContent = t.value + ' °C'; clearTimeout(ui.tt); ui.tt = setTimeout(() => ask('climate:set', { target: +t.value }), 450);
  } else if (d.trade) { t.value = t.value.replace(',', '.').replace(/[^\d.]/g, ''); ui.trade[d.trade] = t.value; render(); } else if (d.colo) { t.value = t.value.replace(',', '.').replace(/[^\d.]/g, ''); ui.colo[d.colo] = t.value; } else if (d.pin) { t.value = t.value.replace(/\D/g, ''); ui.pin = t.value; render(); } else if (d.door) { t.value = t.value.replace(/\D/g, ''); ui.door = t.value; render(); } else if (d.pass) { t.value = t.value.replace(/\D/g, ''); ui.pass[d.pass] = t.value; } else if (d.e) ecoInput(t); else if (d.in) { ui[d.in] = t.value; render(); } else if (d.sell) {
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
  const g = $('dust'); if (g && g.finish) return g.finish();
  if (ui.cctv) return ACT.cctv('0');
  if (ui.help) return ACT.help();
  if (modalEl.innerHTML) { if (!$('bootbtn') || !$('bootbtn').disabled) closeModal(); } else if (page || panel || (service && !svBusy) || (bench && !benchStep)) shut();
});

function shut() { closeModal(); post('close'); if (window.MOCK) { hide(); MSG.panel({}); MSG.service({}); } }
function hide() { page = null; ui.cctv = null; still = false; closeModal(); render(); }

// ── running clocks ────────────────────────────────────────────────────────
function tick() {
  const t = now(), wall = new Date(), hh = String(wall.getHours()).padStart(2, '0') + ':' + String(wall.getMinutes()).padStart(2, '0');
  document.querySelectorAll('[data-now]').forEach((e) => { e.textContent = hh; });
  document.querySelectorAll('[data-until]').forEach((e) => {
    const left = e.dataset.until - t;
    e.textContent = left <= 0 ? (e.dataset.clock ? 'now' : 'Arriving') : e.dataset.clock ? 'in ' + dur(left) : dur(left);
  });
  document.querySelectorAll('[data-to]').forEach((e) => { e.style.width = clamp(((t - e.dataset.from) / (e.dataset.to - e.dataset.from)) * 100, 0, 100) + '%'; });
}
setInterval(tick, 1000);

// ── messages from the game ────────────────────────────────────────────────
function take(s) {
  for (const k of ['rigs', 'components', 'orders', 'crew', 'units', 'news', 'trades', 'plans', 'listings']) if (!Array.isArray(s[k])) s[k] = Object.values(s[k] || {});
  for (const r of s.rigs) { r.parts = obj(r.parts); r.missing = Array.isArray(r.missing) ? r.missing : []; }
  s.supplies = obj(s.supplies); for (const k of ['offers', 'mine']) s.contracts[k] = Object.values(s.contracts[k] || {}); for (const k of ['tenants', 'offers', 'away']) s.colo[k] = Object.values(s.colo[k] || {}); if (s.access) s.access.passes = Object.values(s.access.passes || {}); if (s.log) s.log = Object.values(s.log);
  s.tariff.bands = Object.values(s.tariff.bands).map((b) => Object.values(b));
  for (const p of s.plans) p.build = obj(p.build); for (const p of Object.values(s.prices)) p.history = Object.values(p.history);
  s.history = obj(s.history); for (const k of ['t', 'temp', 'load', 'cost']) if (!Array.isArray(s.history[k])) s.history[k] = [];
  skew = s.now - Date.now() / 1000;
  snap = s;
}
const MSG = {
  open(m) {
    root.style.visibility = '';
    page = m.page; still = false;
    ui.door = ''; ui.colo = null; ui.cctv = null;
    if (m.page === 'laptop') { take(m.data); ui.app = null; render(true); } else if (m.page === 'entrance') { entrance = m.data; render(); } else if (m.page === 'admin') { admin.tab = 'registry'; admin.ef = null; admin.sel = null; admin.list = Array.isArray(m.data.list) ? m.data.list : []; adminPick(admin.list.length ? admin.list[0].id : null); render(); }
  },
  push(m) { take(m.data); if (page === 'laptop' && !ui.cctv) { render(); if (ui.app === 'planner') project(); } },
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
  panel(m) { const first = !panel; panel = m.data || null; if (panel) panel.list = Object.values(panel.list || {}); drawPanel(first); },
  service(m) { const first = !service; service = m.data || null; if (service) { service.parts = Object.values(service.parts || {}); service.supplies = obj(service.supplies); if (first) { svSel = null; svNote = null; } if (!service.parts.some((x) => x.serial === svSel)) svSel = null; } else { svBusy = false; meterPts = null; } drawService(first); },
  meter(m) { meterPts = Object.values(m.points); drawService(); },
  dust: dustGame, sound,
  progress(m) { const p = $('progress'); p.innerHTML = m.ms ? `<b>${esc(m.label || 'Working')}</b><div class="bar"><i style="width:100%;transform-origin:left;animation:fill ${m.ms}ms linear both"></i></div><span class="mute"><kbd>Backspace</kbd> Cancel</span>` : ''; },
  freight(m) { const d = m.data; $('freight').innerHTML = d ? `<span class="tile">${ic('truck')}</span><div class="grow"><span class="lab">Freight</span><b style="display:block">${d.loaded < d.crates ? `Loaded ${d.loaded} of ${d.crates}` : `Unloaded ${d.delivered} of ${d.crates}`}</b><div style="margin-top:calc(6 * var(--u))">${bar(((d.loaded + d.delivered) / d.crates) * 50)}</div></div>` : ''; },
  guide(m) { $('guide').innerHTML = m.title ? `<div class="row"><span class="lab grow">Next step</span><b class="n teal">${m.n} of ${m.total}</b></div><b class="gh">${esc(m.title)}</b><p>${esc(m.text)}</p><div class="gpips">${Array.from({ length: m.total }, (_, i) => `<i class="${i + 1 < m.n ? 'on' : i + 1 === m.n ? 'cur' : ''}"></i>`).join('')}</div><span class="mute">${ic('hand-pointer')} ${esc(m.how || '')}</span>` : ''; },
  hints(m) { $('hints').innerHTML = m.keys ? `<div class="why" id="why" style="display:none"></div>${keys(m.keys)}` : ''; },
  hintState(m) { const w = $('why'); if (!w) return; w.style.display = m.text ? '' : 'none'; w.className = 'why' + (m.ok ? ' ok' : ''); w.innerHTML = ic(m.ok ? 'layer-group' : 'ban') + esc(m.text || ''); },
};
// the card with the next step makes room for the bench, the panel and the little games
new MutationObserver(() => document.body.classList.toggle('busy2', !!benchEl.firstChild)).observe(benchEl, { childList: true });
window.addEventListener('message', (e) => { const m = e.data; if (m && MSG[m.action] && (D || m.action === 'toast')) MSG[m.action](m); });

async function start() {
  do { D = await post('ready'); if (!D || !D.categories) await new Promise((r) => setTimeout(r, 500)); } while (!D || !D.categories);
  if (!Array.isArray(D.kits)) D.kits = [];
  window.dispatchEvent(new Event('nz-ready'));
}
// in the browser preview the mock has to be there first
if (typeof window.invokeNative === 'function') start(); else { window.NZ_START = start; window.NZ_ACT = ACT; }
})();
