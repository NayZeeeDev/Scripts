/* Shared by every page: helpers, colours, requests, toasts, cards, progress, key hints, sound */
'use strict';

const RES = typeof GetParentResourceName === 'function' ? GetParentResourceName() : 'nayzeee-moneywash';
const $ = (id) => document.getElementById(id);
const $stage = $('stage'), $ops = $('ops'), $overlay = $('overlay'), $cards = $('cards'), $toasts = $('toasts');

let labels = {};
let clockOffset = 0; // server time minus local time, in seconds

/* ── helpers ── */
const esc = (s) => String(s ?? '').replace(/[&<>"']/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));
const num = (n) => Math.floor(n || 0).toLocaleString('en-US');
const money = (n) => (n < 0 ? '-$' : '$') + num(Math.abs(n || 0));
const pct = (n, d = 0) => (n * 100).toFixed(d) + '%';
const clamp = (v, a, b) => Math.min(b, Math.max(a, v));
const nowS = () => Date.now() / 1000 + clockOffset;
const fmtT = (s) => {
  s = Math.max(0, Math.ceil(s));
  const h = Math.floor(s / 3600), m = Math.floor((s % 3600) / 60), x = String(s % 60).padStart(2, '0');
  return h ? `${h}:${String(m).padStart(2, '0')}:${x}` : `${String(m).padStart(2, '0')}:${x}`;
};
const ago = (t) => { const s = Math.max(0, nowS() - t); return s < 60 ? 'just now' : s < 3600 ? Math.floor(s / 60) + ' min ago' : s < 86400 ? Math.floor(s / 3600) + ' h ago' : Math.floor(s / 86400) + ' d ago'; };
const initials = (name) => String(name || '?').split(/\s+/).map((p) => p[0] || '').join('').slice(0, 2).toUpperCase();
const syncClock = (t) => { if (t) clockOffset = t - Date.now() / 1000; };
const u = (n) => `calc(${n} * var(--u))`;
const ic = (name) => `<i class="fa-solid fa-${name}"></i>`;

function post(name, body) {
  if (window.Mock) return Mock.post(name, body || {});
  return fetch(`https://${RES}/${name}`, {
    method: 'POST', headers: { 'Content-Type': 'application/json; charset=UTF-8' }, body: JSON.stringify(body || {}),
  }).then((r) => r.json()).catch(() => null);
}
const request = (name, ...args) => post('request', { name, args });
const local = (what, extra) => post('ops:local', Object.assign({ what }, extra)).then((r) => (r && r.ok ? r.data : false));

/* ── colours: hex in the config, "r g b" in the styles ── */
function triplet(hex) {
  const h = String(hex || '').replace('#', '');
  const full = h.length === 3 ? h.split('').map((c) => c + c).join('') : h;
  if (!/^[0-9a-f]{6}$/i.test(full)) return null;
  const n = parseInt(full, 16);
  return `${(n >> 16) & 255} ${(n >> 8) & 255} ${n & 255}`;
}
function applyTheme(t) {
  const r = document.documentElement.style;
  const a = triplet((t || {}).accent || (t || {}).teal), d = triplet((t || {}).danger || (t || {}).red);
  if (a) r.setProperty('--a', a);
  if (d) r.setProperty('--d', d);
}

/* ── toasts: top centre, one column together with the cards ── */
const TOAST = { info: 'info', success: 'check', warning: 'exclamation', error: 'xmark' };
function toast(t) {
  const kind = TOAST[t.type] ? t.type : 'info';
  const life = t.duration === 0 ? 0 : t.duration || 5000;
  const el = document.createElement('div');
  el.className = `toast ${kind}`;
  if (life) el.style.setProperty('--life', life + 'ms');
  el.innerHTML = `<span class="ic">${ic(TOAST[kind])}</span><div class="tx">${t.title ? `<div class="t">${esc(t.title)}</div>` : ''}${t.message ? `<div class="m">${esc(t.message)}</div>` : ''}</div>${life ? '<span class="life"></span>' : ''}`;
  if (!t.title) el.classList.add('plain');
  const out = () => { if (el.dataset.out) return; el.dataset.out = 1; el.classList.add('out'); setTimeout(() => el.remove(), 220); };
  el.addEventListener('click', out);
  $toasts.append(el);
  while ($toasts.children.length > 5) $toasts.firstChild.remove();
  if (life) setTimeout(out, life);
  return el;
}
const fail = (res, title) => toast({ title: title || '', message: (res && res.err) || 'Something went wrong.', type: 'error' });

/* ── cards in the same column: tutorial, timers, zones ── */
function card(id, html, cls = '') {
  let el = $('card-' + id);
  if (!html) { if (el) el.remove(); return null; }
  if (!el) { el = document.createElement('div'); el.id = 'card-' + id; $cards.append(el); }
  el.className = `card ${cls}`;
  el.innerHTML = html;
  return el;
}
/** o = { icon, title, until, start, rows: [[label, value]] } */
const timerCard = (id, o) => card(id, o && `<div class="c-top"><span class="ic">${ic(o.icon || 'clock')}</span><b>${esc(o.title)}</b><span class="c-time" data-until="${o.until}">${fmtT(o.until - nowS())}</span></div>
  <div class="bar"><i data-start="${o.start}" data-end="${o.until}"></i></div>${(o.rows || []).map((r) => `<div class="kv"><span>${esc(r[0])}</span><b>${esc(r[1])}</b></div>`).join('')}`, 'timer');
/** list = [{ icon, label, name, colour, value, unit }], shown side by side */
function zoneCard(list) {
  card('zone', list && list.length ? list.map((z) => `<div class="zone" style="--t:${triplet(z.colour) || 'var(--a)'}"><span class="ic">${ic(z.icon || 'location-dot')}</span><div><span class="z-l">${esc(z.label)}</span><span class="z-n">${esc(z.name)}</span></div>${z.value != null ? `<div class="z-v"><b>${esc(z.value)}</b><small>${esc(z.unit || '')}</small></div>` : ''}</div>`).join('') : null, 'zones');
}

/* ── progress ── */
const $prog = $('progress'), $progFill = $('progress-fill');
let progTimer;
function progress(label, duration) {
  clearTimeout(progTimer);
  $('progress-label').textContent = label;
  $prog.classList.remove('hidden', 'fail');
  $progFill.style.transition = 'none';
  $progFill.style.width = '0%';
  void $progFill.offsetWidth;
  $progFill.style.transition = `width ${duration}ms linear`;
  $progFill.style.width = '100%';
}
function progressEnd(ok) {
  if (!ok) { $prog.classList.add('fail'); $progFill.style.transition = 'none'; }
  progTimer = setTimeout(() => $prog.classList.add('hidden'), ok ? 120 : 600);
}

/* ── key hints ── */
const $hint = $('hint'), $keys = $('keys');
const keycap = (k) => `<span class="k${k[2] ? ' on' : ''}"><kbd>${esc(k[0])}</kbd><em>${esc(k[1])}</em></span>`;
function hint(text) { $hint.textContent = text || ''; $hint.classList.toggle('hidden', !text); }
function keys(list, title) {
  $keys.classList.toggle('hidden', !list);
  $keys.innerHTML = list ? `<div class="k-state hidden" id="keys-state"></div><div class="k-bar">${title ? `<b>${esc(title)}</b>` : ''}${list.map(keycap).join('')}</div>` : '';
}
function keysState(ok, text) {
  const el = $('keys-state');
  if (!el) return;
  el.className = `k-state${ok ? ' ok' : ''}${text ? '' : ' hidden'}`;
  el.innerHTML = `${ic(ok ? 'check' : 'exclamation')}${esc(text)}`;
}

/* ── sound ── */
const clips = {};
function sound(name, volume) {
  const a = (clips[name] = clips[name] || new Audio(`sound/${name}.wav`)).cloneNode();
  a.volume = clamp(volume ?? 0.5, 0, 1);
  a.play().catch(() => {});
}
/* loops of the cash counter: rate follows the counting speed */
const loops = {};
function loopOn(name, volume, rate) {
  const a = loops[name] = loops[name] || new Audio(`sound/${name}.wav`);
  a.loop = true; a.volume = clamp(volume, 0, 1); a.preservesPitch = false; a.playbackRate = clamp(rate || 1, 0.5, 2);
  if (a.paused) a.play().catch(() => {});
}
function loopOff(name) { if (loops[name]) loops[name].pause(); }
let humClip;
function hum(volume) {
  if (!volume && !humClip) return;
  if (!humClip) { humClip = new Audio('sound/hum.wav'); humClip.loop = true; }
  humClip.volume = clamp(volume || 0, 0, 1);
  if (volume > 0.01) { if (humClip.paused) humClip.play().catch(() => {}); } else humClip.pause();
}

/* ── everything that counts down or fills up on its own ── */
setInterval(() => {
  const t = nowS();
  document.querySelectorAll('[data-until]').forEach((el) => { const v = fmtT(Number(el.dataset.until) - t); if (el.textContent !== v) el.textContent = v; });
  document.querySelectorAll('[data-end]').forEach((el) => { const a = Number(el.dataset.start), b = Number(el.dataset.end); el.style.width = clamp(((t - a) / Math.max(1, b - a)) * 100, 0, 100) + '%'; });
}, 500);

/* ── messages from the game ── */
const ON = {
  init(m) { applyTheme(m.theme || {}); labels = m.labels || {}; },
  toast, hint: (m) => hint(m.text), progress: (m) => progress(m.label, m.duration), progressEnd: (m) => progressEnd(m.ok),
  keys: (m) => keys(m.keys, m.title), keysState: (m) => keysState(m.ok, m.text), sound: (m) => sound(m.name, m.volume), hum: (m) => hum(m.volume),
  timer: (m) => timerCard(m.id || 'timer', m.data), zones: (m) => zoneCard(m.list),
};
window.addEventListener('message', (e) => { const m = e.data || {}; if (ON[m.action]) ON[m.action](m); });
