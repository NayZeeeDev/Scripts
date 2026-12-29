/* State, formatting, account maths, sound and the bridge to the game client. */
const T = window.T = {};
const S = T.state = {
  open: false, device: null, cfg: null, player: '', profile: null, accounts: {}, active: null, alerts: [],
  list: [], by: {}, t: 0, session: { code: 'open' }, news: [], calendar: [], unread: 0, books: {}, prints: {}, drawings: {},
  focus: 'FRUT', settings: {}, watchlists: [], workspace: {},
};
const DEFAULTS = { sound: true, keys: true, volume: 0.6, confirm: false, hotkeys: true, wall: 'ridges', sway: true, magnet: true, riskCash: 250 };

// ── DOM ─────────────────────────────────────────────────────────
T.$ = (sel, root = document) => root.querySelector(sel);
T.$$ = (sel, root = document) => [...root.querySelectorAll(sel)];
T.el = (html) => { const t = document.createElement('template'); t.innerHTML = html.trim(); return t.content.firstElementChild; };
const ESC = { '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' };
T.esc = (s) => String(s ?? '').replace(/[&<>"']/g, (c) => ESC[c]);
T.fa = (name) => `<i class="fa-solid fa-${name}"></i>`;
T.text = (el, v) => { if (el && el.textContent !== v) el.textContent = v; };
T.refs = (root) => { const r = {}; T.$$('[data-r]', root).forEach((el) => { r[el.dataset.r] = el; }); return r; };
T.empty = (icon, text) => `<div class="empty">${T.fa(icon)}<span>${text}</span></div>`;
T.num = (v) => { const n = parseFloat(String(v ?? '').replace(/[,$%\s]/g, '')); return Number.isFinite(n) ? n : null; };
T.u = () => Math.min(innerWidth / 1920, innerHeight / 1080);
// Replaces markup only when it changed, so inputs and hover states survive live updates.
T.html = (el, markup) => { if (el && el._html !== markup) { el._html = markup; el.innerHTML = markup; } };

// ── events ──────────────────────────────────────────────────────
const subs = {};
T.on = (name, fn) => { (subs[name] = subs[name] || new Set()).add(fn); return () => subs[name].delete(fn); };
T.emit = (name, data) => { if (subs[name]) [...subs[name]].forEach((fn) => fn(data)); };

// ── formatting ──────────────────────────────────────────────────
const cache = {};
const fixed = (n) => (cache[n] = cache[n] || new Intl.NumberFormat('en-US', { minimumFractionDigits: n, maximumFractionDigits: n }));
T.decimals = (tick) => { let d = 0; while (d < 6 && Math.abs(Math.round(tick * 10 ** d) - tick * 10 ** d) > 1e-9) d++; return tick < 1 ? Math.max(2, d) : d; };
T.px = (m, p) => (p == null || !Number.isFinite(p) ? '—' : fixed(m.dp).format(p));
T.raw = (m, p) => (p == null ? '' : p.toFixed(m.dp));
T.round = (m, p) => +(Math.round(p / m.tick) * m.tick).toFixed(6);
T.qtyFloor = (m, q) => (q > 0 ? +(Math.floor(q / m.step + 1e-7) * m.step).toFixed(6) : 0);
T.qty = (q) => new Intl.NumberFormat('en-US', { maximumFractionDigits: 4 }).format(q);
T.usd = (v, d = 2) => (v == null || !Number.isFinite(v) ? '—' : (v < 0 ? '-$' : '$') + fixed(d).format(Math.abs(v)));
T.pnl = (v) => (v == null ? '—' : (v > 0.004 ? '+' : '') + T.usd(Math.abs(v) < 0.005 ? 0 : v));
T.pct = (v, d = 2) => (v == null || !Number.isFinite(v) ? '—' : (v > 0 ? '+' : '') + v.toFixed(d) + '%');
T.big = (v) => { const a = Math.abs(v); return a >= 1e9 ? (v / 1e9).toFixed(2) + 'B' : a >= 1e6 ? (v / 1e6).toFixed(2) + 'M' : a >= 1e4 ? (v / 1e3).toFixed(1) + 'K' : T.qty(+v.toFixed(a < 10 ? 3 : 0)); };
T.dir = (v) => (v > 0 ? 'up' : v < 0 ? 'dn' : '');
const two = (n) => String(n).padStart(2, '0');
T.time = (t, s) => { const d = new Date(t * 1000); return two(d.getHours()) + ':' + two(d.getMinutes()) + (s ? ':' + two(d.getSeconds()) : ''); };
T.date = (t) => new Date(t * 1000).toLocaleDateString('en-US', { month: 'short', day: 'numeric' });
T.span = (s) => { s = Math.max(0, Math.round(s)); const h = Math.floor(s / 3600), m = Math.floor(s / 60) % 60; return h >= 48 ? Math.floor(h / 24) + 'd' : h ? `${h}h ${two(m)}m` : `${m}:${two(s % 60)}`; };
T.ago = (t) => { const s = S.t - t; return s < 60 ? 'now' : s < 3600 ? Math.floor(s / 60) + 'm' : s < 86400 ? Math.floor(s / 3600) + 'h' : Math.floor(s / 86400) + 'd'; };

// ── instruments ─────────────────────────────────────────────────
T.TF = { '1m': 60, '5m': 300, '15m': 900, '1h': 3600, '4h': 14400, '1d': 86400 };
T.shift = () => (S.cfg ? (S.cfg.sessions.utcOffset - S.cfg.sessions.dayStart) * 3600 : 0);
T.bucket = (t, sec) => { const k = sec < 14400 ? 0 : T.shift(); return t - ((((t + k) % sec) + sec) % sec); };
T.day = (t) => Math.floor((t + T.shift()) / 86400);
T.sessionOf = (t) => {
  const c = S.cfg.sessions;
  if (!c.enabled) return 'open';
  const h = ((((t + c.utcOffset * 3600) % 86400) + 86400) % 86400) / 3600;
  const within = (a, b) => (a <= b ? h >= a && h < b : h >= a || h < b);
  return within(c.open, c.close) ? 'open' : within(c.pre, c.open) ? 'pre' : within(c.close, c.post) ? 'post' : 'closed';
};
T.cls = (m) => S.cfg.classes[m.c];
T.mark = (m) => (m.q.bid + m.q.ask) / 2;
T.change = (m) => (m.pc ? (m.q.last / m.pc - 1) * 100 : 0);
T.halted = (m) => m.halt > S.t;
T.trading = (m) => (T.halted(m) ? `${m.s} is halted` : T.cls(m).always || S.session.code !== 'closed' ? null : 'The equity market is closed');
T.rvol = (m) => { const day = 86400, gone = ((((S.t + T.shift()) % day) + day) % day) / day; return m.av > 0 ? m.q.vol / (m.av * Math.max(0.04, gone)) : 1; };
T.notional = (m, q, p) => Math.abs(q) * (m.inv ? 1 : p * m.mult);
T.profit = (m, entry, exit, q) => (m.inv ? ((exit - entry) * q) / exit : (exit - entry) * q * m.mult);
T.fee = (m, q, p, maker) => {
  const f = T.cls(m).fees, rate = maker ? f.maker : f.taker;
  const v = f.unit === 'bps' ? (T.notional(m, q, p) * rate) / 10000 : Math.abs(q) * rate;
  return v > 0 ? Math.max(v, f.min) : v;
};

// ── accounts (mirrors the server maths for display only) ────────
T.account = () => S.accounts[S.active] || null;
T.position = (sym, a = T.account()) => (a ? a.positions.find((p) => p.sym === sym) : null);
T.leverage = (a, m) => (a.kind === 'cash' || (a.kind === 'margin' && a.balance < S.cfg.accounts.margin.minEquity) ? 1 : T.cls(m).leverage);
T.metrics = (a = T.account()) => {
  if (!a) return null;
  let open = 0, used = 0, maintenance = 0, gross = 0;
  for (const p of a.positions) {
    const m = S.by[p.sym]; if (!m) continue;
    const mark = T.mark(m), n = T.notional(m, p.qty, mark);
    open += T.profit(m, p.avg, mark, p.qty);
    gross += n;
    used += a.kind === 'cash' ? T.notional(m, p.qty, p.avg) : n / T.leverage(a, m);
    maintenance += a.kind === 'cash' ? 0 : n * T.cls(m).maintenance;
  }
  const equity = a.balance + open;
  const restricted = a.kind === 'cash' && (a.restrictedUntil || 0) > S.t;
  const available = a.kind === 'cash' ? a.balance - used - (restricted ? a.unsettled : 0) : equity - used;
  return { equity, open, used, maintenance, gross, available, day: equity - a.dayStart, health: maintenance > 0 ? equity / maintenance : Infinity,
    withdrawable: Math.max(0, a.kind === 'cash' ? a.balance - used - a.unsettled : Math.min(a.balance, available)) };
};
T.liqPrice = (m, qty, avg, a = T.account(), extra = 0) => {
  if (!a || a.kind === 'cash' || !qty) return null;
  let spare = a.balance - extra;
  for (const p of a.positions) {
    if (p.sym === m.s) continue;
    const o = S.by[p.sym], k = T.mark(o);
    spare += T.profit(o, p.avg, k, p.qty) - T.notional(o, p.qty, k) * T.cls(o).maintenance;
  }
  const r = T.cls(m).maintenance;
  let price;
  if (m.inv) price = (avg * qty) / (spare + qty - r * Math.abs(qty));
  else { const un = qty * m.mult; price = (avg * un - spare) / (un - r * Math.abs(un)); }
  // a level already behind the entry means the account cannot carry the trade at all
  return price > 0 && Number.isFinite(price) && (qty > 0 ? price < avg : price > avg && price < avg * 50) ? price : null;
};
T.kindName = (a) => (a.kind === 'evaluation' ? (a.evaluation?.funded ? 'Funded ' : '') + (a.evaluation?.plan.label || 'Challenge') : S.cfg.accounts[a.kind].label);

// ── game client ─────────────────────────────────────────────────
T.resource = typeof GetParentResourceName === 'function' ? GetParentResourceName() : null;
T.post = async (name, data) => {
  if (!T.resource) return T.mock ? T.mock(name, data) : null;
  const res = await fetch(`https://${T.resource}/${name}`, { method: 'POST', headers: { 'Content-Type': 'application/json; charset=UTF-8' }, body: JSON.stringify(data || {}) });
  return res.json();
};
T.api = async (action, data = {}) => {
  try { return (await T.post('api', { action, data })) || { ok: false, err: 'No response' }; } catch { return { ok: false, err: 'Connection lost' }; }
};
// Account-scoped request; shows the server's reason when it refuses.
T.act = async (action, data = {}) => {
  const res = await T.api(action, { account: S.active, ...data });
  if (!res.ok) { T.sound('reject'); T.toast({ kind: 'error', title: 'Not done', text: res.err }); }
  return res;
};

// ── saving profile state ────────────────────────────────────────
const timers = {};
T.later = (key, ms, fn) => { clearTimeout(timers[key]); timers[key] = setTimeout(fn, ms); };
T.saveSettings = () => T.later('settings', 500, () => T.api('saveSettings', { value: S.settings }));
T.saveWorkspace = () => T.later('workspace', 700, () => T.api('saveWorkspace', { value: S.workspace }));
T.saveLists = () => T.later('lists', 400, () => T.api('saveWatchlists', { value: S.watchlists }));

// ── sound (synthesised, except the order-filled recording) ───────────────────────────────
let audio, master, noise;
function startAudio() {
  if (!audio) {
    audio = new AudioContext();
    master = audio.createGain();
    master.connect(audio.destination);
    noise = audio.createBuffer(1, audio.sampleRate / 4, audio.sampleRate);
    const d = noise.getChannelData(0);
    for (let i = 0; i < d.length; i++) d[i] = Math.random() * 2 - 1;
  }
  if (audio.state === 'suspended') audio.resume();
  master.gain.value = S.settings.volume ?? DEFAULTS.volume;
}
function tone(freq, at, len, gain, type = 'sine', to) {
  const t = audio.currentTime + at, o = audio.createOscillator(), g = audio.createGain();
  o.type = type; o.frequency.setValueAtTime(freq, t);
  if (to) o.frequency.exponentialRampToValueAtTime(to, t + len);
  g.gain.setValueAtTime(0.0001, t); g.gain.exponentialRampToValueAtTime(gain, t + 0.006); g.gain.exponentialRampToValueAtTime(0.0001, t + len);
  o.connect(g).connect(master); o.start(t); o.stop(t + len + 0.03);
}
function clack(at, gain, freq) {
  const t = audio.currentTime + at, s = audio.createBufferSource(), f = audio.createBiquadFilter(), g = audio.createGain();
  s.buffer = noise; f.type = 'bandpass'; f.frequency.value = freq; f.Q.value = 1.3;
  g.gain.setValueAtTime(gain, t); g.gain.exponentialRampToValueAtTime(0.0001, t + 0.03);
  s.connect(f).connect(g).connect(master); s.start(t, Math.random() * 0.2); s.stop(t + 0.05);
}
// Replace html/sounds/order-filled.ogg to change this one. Several fills at once play it once.
const recording = new Audio('sounds/order-filled.ogg');
recording.preload = 'auto';
const FX = {
  filled() {
    if (!recording.paused && recording.currentTime < 0.35) return;
    recording.volume = Math.min(1, Math.max(0, S.settings.volume ?? DEFAULTS.volume));
    recording.currentTime = 0;
    recording.play().catch(() => FX.fill());
  },
  fill() { tone(1318.5, 0, 0.3, 0.13); tone(1760, 0.08, 0.5, 0.12); },
  submit() { [0, 0.06, 0.11].forEach((t) => clack(t, 0.14, 2200 + Math.random() * 900)); clack(0.2, 0.22, 1500); },
  key() { clack(0, 0.06, 2300 + Math.random() * 1600); },
  tick() { clack(0, 0.05, 4200); },
  cancel() { tone(700, 0, 0.12, 0.07, 'triangle', 430); },
  reject() { tone(196, 0, 0.11, 0.04, 'square'); tone(165, 0.13, 0.16, 0.04, 'square'); },
  alert() { [0, 0.13, 0.26].forEach((t) => tone(1568, t, 0.1, 0.1, 'triangle')); },
  news() { tone(988, 0, 0.18, 0.06); tone(1318, 0.1, 0.26, 0.06); },
  lid() { clack(0, 0.16, 900); clack(0.05, 0.1, 520); },
  powerOn() { clack(0, 0.12, 1500); [392, 587.3, 784].forEach((f, i) => tone(f, 0.12 + i * 0.09, 0.55, 0.07)); },
  powerOff() { clack(0, 0.12, 1500); [587.3, 392].forEach((f, i) => tone(f, 0.08 + i * 0.1, 0.4, 0.06)); },
  unlock() { tone(880, 0, 0.14, 0.07); tone(1174.7, 0.07, 0.3, 0.07); },
  buzz() { [0, 0.16, 0.32, 0.48].forEach((t) => tone(150, t, 0.11, 0.06, 'sawtooth')); },
};
T.sound = (name) => {
  if (S.settings.sound === false || (name === 'key' && S.settings.keys === false)) return;
  try { startAudio(); FX[name]?.(); } catch { /* no audio device */ }
};
document.addEventListener('keydown', (e) => { if (S.open && !e.repeat && /INPUT|TEXTAREA/.test(e.target.tagName)) T.sound('key'); });

// ── loading & live data ─────────────────────────────────────────
const readRow = (q, r) => { q.last = r[0]; q.bid = r[1]; q.ask = r[2]; q.vol = r[3]; q.hi = r[4]; q.lo = r[5]; q.delta = r[6]; q.vwap = r[7]; };
T.load = (boot) => {
  Object.assign(S, { cfg: boot.cfg, player: boot.player, t: boot.t, session: boot.session, news: boot.news || [], calendar: boot.calendar || [], books: {}, prints: {}, drawings: {}, unread: 0 });
  S.list = boot.market.map((m) => { const q = {}; readRow(q, m.q); return { ...m, q: { ...q, dir: 0 }, dp: T.decimals(m.tick) }; });
  S.by = Object.fromEntries(S.list.map((m) => [m.s, m]));
  S.profile = boot.profile || null; S.gate = boot.gate || {};
  S.settings = { ...DEFAULTS, sway: S.cfg.sway, ...(S.profile?.settings || {}) };
  S.workspace = S.profile?.workspace && !Array.isArray(S.profile.workspace) ? S.profile.workspace : {};
  S.watchlists = S.profile?.watchlists?.length ? S.profile.watchlists : [{ name: 'Main', symbols: [] }];
  S.alerts = boot.alerts || [];
  T.setAccounts(boot.accounts || []);
  if (!S.by[S.focus]) S.focus = S.list[0].s;
};
T.setAccounts = (list) => {
  S.accounts = Object.fromEntries(list.map((a) => [a.id, a]));
  const wanted = S.accounts[S.active] ? S.active : S.profile?.activeAccount;
  S.active = S.accounts[wanted] ? wanted : list[0]?.id ?? null;
};
// msgpack turns empty Lua tables into objects; normalise once here
const list = (v) => (Array.isArray(v) ? v : v ? Object.values(v) : []);
T.fixAccount = (a) => { a.positions = list(a.positions); a.orders = list(a.orders); a.orders.forEach((o) => { if (o.tps) o.tps = list(o.tps); }); return a; };
T.setSettings = (patch) => { Object.assign(S.settings, patch); T.saveSettings(); T.emit('settings'); };

T.onTick = (d) => {
  S.t = d.t;
  if (d.q) {
    for (const key in d.q) {
      const m = S.list[key - 1]; if (!m) continue;
      const old = m.q.last;
      readRow(m.q, d.q[key]);
      m.q.dir = Math.sign(m.q.last - old);
      m.q.fresh = true;
    }
  }
  if (d.b) for (const sym in d.b) { S.books[sym] = d.b[sym].d; const p = list(d.b[sym].p); if (p.length) (S.prints[sym] = p.map((x) => ({ p: x[0], q: x[1], up: x[2] === 1, blk: x[3] === 1, t: d.t })).concat(S.prints[sym] || []).slice(0, 60)); S.newPrints = S.newPrints || {}; S.newPrints[sym] = p; }
  T.emit('tick');
  if (d.q) for (const key in d.q) if (S.list[key - 1]) S.list[key - 1].q.fresh = false;
};
