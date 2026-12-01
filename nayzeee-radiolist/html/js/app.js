/* ═══════════════════════════════════════════════════════════
   NAYZEEE RADIO LIST · NUI  (v1.3)
   Event driven: Lua sends roster diffs, talk states, activities
   and shots; this file keeps one view per channel and only
   touches the DOM nodes that changed. Timers run only while
   someone talks or shoots.
   ═══════════════════════════════════════════════════════════ */
'use strict';
(() => {

const IN_GAME = typeof window.GetParentResourceName === 'function';
const RES = IN_GAME ? window.GetParentResourceName() : 'nayzeee-radiolist';
const $ = (s, r = document) => r.querySelector(s);
const now = () => performance.now();
const esc = (t) => String(t == null ? '' : t).replace(/[&<>"']/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));
const clamp = (v, a, b) => Math.min(b, Math.max(a, v));

function post(name, data) {
  if (!IN_GAME) return Promise.resolve(Demo.post(name, data));
  return fetch(`https://${RES}/${name}`, { method: 'POST', headers: { 'Content-Type': 'application/json; charset=UTF-8' }, body: JSON.stringify(data || {}) })
    .then((r) => r.json()).catch(() => null);
}

// ── icons ─────────────────────────────────────────────────────────
const SV = (d, extra = '') => `<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.9" stroke-linecap="round" stroke-linejoin="round"${extra}>${d}</svg>`;
const ICON = {
  ant: '<svg class="ic" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.75" stroke-linecap="round" stroke-linejoin="round"><circle cx="12" cy="10" r="2"/><path d="M12 12v9M9 21h6M8.3 6.3a5.2 5.2 0 0 0 0 7.4M15.7 6.3a5.2 5.2 0 0 1 0 7.4M5.5 3.5a9.2 9.2 0 0 0 0 13M18.5 3.5a9.2 9.2 0 0 1 0 13"/></svg>',
  lock: '<svg class="ic" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.75" stroke-linecap="round" stroke-linejoin="round"><path d="M5 11h14v8l-2 2H5z"/><path d="M8 11V8a4 4 0 0 1 8 0v3"/><path d="M12 15v2"/></svg>',
  eye: SV('<path d="M2 12s3.6-7 10-7 10 7 10 7-3.6 7-10 7S2 12 2 12z"/><circle cx="12" cy="12" r="3"/>'),
  move: SV('<path d="M12 3v18M3 12h18M9 6l3-3 3 3M9 18l3 3 3-3M6 9l-3 3 3 3M18 9l3 3-3 3"/>'),
  ref: SV('<path d="M20 11a8 8 0 0 0-14.3-4.9L4 8M4 4v4h4M4 13a8 8 0 0 0 14.3 4.9L20 16M20 20v-4h-4"/>'),
  padlock: SV('<rect x="5" y="11" width="14" height="10" rx="2"/><path d="M8 11V8a4 4 0 0 1 8 0v3"/>'),
  arrow: '<svg viewBox="0 0 24 24" fill="currentColor"><path d="M12 2l7 18-7-4-7 4z"/></svg>',
  alert: SV('<path d="M12 3l10 18H2z"/><path d="M12 10v5M12 18v.5"/>'),
  pin: SV('<path d="M12 22s7-7.5 7-13a7 7 0 0 0-14 0c0 5.5 7 13 7 13z"/><circle cx="12" cy="9" r="2.5"/>'),
  mute: SV('<path d="M4 9h4l5-4v14l-5-4H4z"/><path d="M17 9l4 6M21 9l-4 6"/>'),
  hide: SV('<path d="M2 12s3.6-7 10-7c2.1 0 3.9.7 5.4 1.7M22 12s-3.6 7-10 7c-2.1 0-3.9-.7-5.4-1.7M3 3l18 18"/>'),
  kick: SV('<path d="M15 3h4v18h-4M10 17l5-5-5-5M15 12H3"/>'),
  tag: SV('<path d="M3 12V3h9l9 9-9 9z"/><circle cx="7.5" cy="7.5" r="1.5"/>'),
};

// boss tag icons
const TAGI = {
  star: SV('<path d="M12 3l2.7 5.6 6.1.9-4.4 4.3 1 6.1L12 17l-5.4 2.9 1-6.1L3.2 9.5l6.1-.9z"/>'),
  shield: SV('<path d="M12 3l7 3v6c0 4.5-3 7.5-7 9-4-1.5-7-4.5-7-9V6z"/>'),
  dog: SV('<path d="M5 8l2-4 2 3h6l2-3 2 4v5a7 7 0 0 1-14 0z"/><circle cx="9.5" cy="12" r=".8"/><circle cx="14.5" cy="12" r=".8"/><path d="M11 16h2"/>'),
  heli: SV('<path d="M3 5h18M12 5v3"/><path d="M6 11a6 4 0 0 1 12 0v3H9a3 3 0 0 1-3-3z"/><path d="M8 18h10"/>'),
  cross: SV('<path d="M9 3h6v6h6v6h-6v6H9v-6H3V9h6z"/>'),
  fire: SV('<path d="M12 22c4 0 7-3 7-7 0-5-5-7-5-12-3 2-4 5-4 7-1-1-2-2-2-4-2 2-3 5-3 9 0 4 3 7 7 7z"/>'),
  car: SV('<path d="M3 16v-4l2-5h14l2 5v4z"/><circle cx="7" cy="16.5" r="2"/><circle cx="17" cy="16.5" r="2"/>'),
  moto: SV('<circle cx="5.5" cy="16" r="3.5"/><circle cx="18.5" cy="16" r="3.5"/><path d="M5.5 16l4-6h5l4 6M14 6h3l-2.5 4"/>'),
  boat: SV('<path d="M3 15h18l-3 5H6zM12 3v12M12 4l6 8h-6"/>'),
  eye: SV('<path d="M2 12s3.6-7 10-7 10 7 10 7-3.6 7-10 7S2 12 2 12z"/><circle cx="12" cy="12" r="3"/>'),
  bolt: SV('<path d="M13 2L4 14h7l-1 8 9-12h-7z"/>'),
  crown: SV('<path d="M3 8l4 4 5-7 5 7 4-4-2 11H5z"/>'),
  wrench: SV('<path d="M14.5 6.5a4 4 0 0 0 5 5L21 13l-8 8-3-3 8-8z" transform="rotate(0)"/><path d="M3 21l7-7"/>'),
  badge: SV('<circle cx="12" cy="9" r="6"/><path d="M8.5 14L7 22l5-3 5 3-1.5-8"/>'),
};

// activities: code → [label, group, svg]
const ACT = {
  idle: ['STANDING', 'movement', SV('<circle cx="12" cy="4.5" r="2"/><path d="M12 7v7M12 14l-2.5 7M12 14l2.5 7M8.5 10h7"/>')],
  walk: ['WALKING', 'movement', SV('<circle cx="13" cy="4.5" r="2"/><path d="M12.5 7.5l-1.5 6 3 3v4.5M11 13.5l-3 7.5M12 9l3.5 2.5M12 9l-3.5 2"/>')],
  run: ['RUNNING', 'movement', SV('<circle cx="15" cy="4.5" r="2"/><path d="M14 8l-3 5 3.5 2.5-1 5.5M11 13l-4 1.5-2 4M13.5 8.5l3.5 3 3-1M14 8l-4.5.5-2.5 3"/>')],
  sprint: ['SPRINTING', 'movement', SV('<circle cx="16" cy="4.5" r="2"/><path d="M15 8l-3 5 3.5 2.5-1 5.5M12 13l-4 1.5-2 4M14.5 8.5l3.5 3 3-1M15 8l-4.5.5-2.5 3M1.5 9h4M1 13h3.5"/>')],
  sneak: ['SNEAKING', 'movement', SV('<circle cx="10" cy="6" r="2"/><path d="M11 8.5l3 3.5 4 1M13 12l-2 4h4l1 5M11 8.5l-3 4-1 7"/>')],
  chill: ['CHILLING', 'movement', SV('<path d="M6 4v9h10v7M6 13v7M16 13h2M6 9h8"/>')],
  afk: ['AFK', 'movement', SV('<path d="M4 6h6l-6 7h6M14 12h5l-5 6h5"/>')],
  swim: ['SWIMMING', 'movement', SV('<circle cx="16" cy="7" r="2"/><path d="M3 12l5-3 4 3 3-1.5M2 17c2 0 2-1.5 4-1.5s2 1.5 4 1.5 2-1.5 4-1.5 2 1.5 4 1.5 2-1.5 4-1.5"/>')],
  dive: ['DIVING', 'movement', SV('<path d="M2 6c2 0 2-1.5 4-1.5s2 1.5 4 1.5 2-1.5 4-1.5 2 1.5 4 1.5 2-1.5 4-1.5"/><circle cx="9" cy="12" r="1.5"/><circle cx="14" cy="16" r="2"/><circle cx="10" cy="19.5" r="1"/>')],
  climb: ['CLIMBING', 'movement', SV('<path d="M7 3v18M17 3v18M7 7h10M7 12h10M7 17h10"/>')],
  fall: ['FALLING', 'movement', SV('<path d="M12 3v14M7 12l5 5 5-5M6 21h12"/>')],
  parachute: ['PARACHUTING', 'movement', SV('<path d="M3 11a9 7 0 0 1 18 0M3 11l9 7 9-7M8 11l4 7 4-7"/><circle cx="12" cy="20" r="1.5"/>')],
  skydive: ['SKYDIVING', 'movement', SV('<circle cx="12" cy="8" r="2"/><path d="M4 7l4 3h8l4-3M10 10l-2 8M14 10l2 8"/>')],
  ragdoll: ['KNOCKED DOWN', 'movement', SV('<path d="M12 3l1.8 5.2L19 9l-4 3.6 1.2 5.4L12 15.3 7.8 18l1.2-5.4L5 9l5.2-.8z"/>')],
  down: ['DOWN', 'status', SV('<path d="M2 12h5l2-5 3 10 2-5h8"/>')],
  cuffed: ['CUFFED', 'status', SV('<circle cx="7.5" cy="14" r="4"/><circle cx="16.5" cy="14" r="4"/><path d="M10 9.5l1-3h2l1 3"/>')],
  aim: ['AIMING', 'combat', SV('<circle cx="12" cy="12" r="7"/><path d="M12 2v5M12 17v5M2 12h5M17 12h5"/>')],
  reload: ['RELOADING', 'combat', SV('<path d="M9 3h6l-1 18h-4z"/><path d="M10 8h4M10 12h4"/>')],
  melee: ['FIGHTING', 'combat', SV('<path d="M5 10h14v6a5 5 0 0 1-5 5h-4a5 5 0 0 1-5-5z"/><path d="M9 10V6M12 10V5M15 10V6"/>')],
  cover: ['IN COVER', 'combat', SV('<path d="M12 3l7 3v6c0 4.5-3 7.5-7 9-4-1.5-7-4.5-7-9V6z"/>')],
  phone: ['ON PHONE', 'needs', SV('<rect x="7" y="2.5" width="10" height="19" rx="2"/><path d="M11 18.5h2"/>')],
  eat: ['EATING', 'needs', SV('<path d="M4 11a8 6 0 0 1 16 0z"/><path d="M3 14.5h18M4 18h16l-1 2.5H5z"/>')],
  drink: ['DRINKING', 'needs', SV('<path d="M6 8h12l-1.5 13h-9z"/><path d="M12 8l2-5h3"/>')],
  smoke: ['SMOKING', 'needs', SV('<path d="M2 15h15v3H2zM19 15v3M21 15v3"/><path d="M17 11c0-2 2-2 2-4M20 11c0-2 2-2 2-4"/>')],
  car: ['DRIVING', 'vehicles', SV('<path d="M3 16v-4l2-5h14l2 5v4z"/><path d="M3 12h18"/><circle cx="7" cy="16.5" r="2"/><circle cx="17" cy="16.5" r="2"/>')],
  emerg: ['RESPONDING', 'vehicles', SV('<path d="M3 17v-4l2-4h14l2 4v4z"/><circle cx="7" cy="17.5" r="1.8"/><circle cx="17" cy="17.5" r="1.8"/><path d="M10 9V6h4v3M12 2.5v1.5M7.5 4l1 1M16.5 4l-1 1"/>')],
  truck: ['TRUCKING', 'vehicles', SV('<path d="M2 6h11v10H2zM13 9h5l3 4v3h-8"/><circle cx="6" cy="17" r="2"/><circle cx="17" cy="17" r="2"/>')],
  moto: ['RIDING', 'vehicles', SV('<circle cx="5.5" cy="16" r="3.5"/><circle cx="18.5" cy="16" r="3.5"/><path d="M5.5 16l4-6h5l4 6M14 6h3l-2.5 4M9 10l2 3h3"/>')],
  cycle: ['CYCLING', 'vehicles', SV('<circle cx="5.5" cy="16" r="3.5"/><circle cx="18.5" cy="16" r="3.5"/><path d="M5.5 16L9 9h6l3.5 7M9 9l3 7 3-7M8 6h3M15 9l-1-3h2"/>')],
  boat: ['BOATING', 'vehicles', SV('<path d="M3 15h18l-3 5H6zM12 3v12M12 4l6 8h-6"/>')],
  heli: ['FLYING', 'vehicles', SV('<path d="M3 5h18M12 5v3"/><path d="M6 11a6 4 0 0 1 12 0v3H9a3 3 0 0 1-3-3z"/><path d="M18 12h4M8 18h10M10 14v4M15 14v4"/>')],
  plane: ['FLYING', 'vehicles', SV('<path d="M21 13l-8-4V4a1 1 0 0 0-2 0v5l-8 4v2l8-2v5l-2 1.5V21l3-1 3 1v-1.5L13 18v-5l8 2z"/>')],
  train: ['ON TRAIN', 'vehicles', SV('<rect x="5" y="3" width="14" height="13" rx="3"/><path d="M5 10h14M7 16l-1 4M17 16l1 4"/>')],
};

// weapon silhouettes (original NAYZEEE art, muzzle on the right) and muzzle height
const GUN = {
  pistol: ['M22 7h56l2 2v7H50l-2 3h-6l-.5 1.5c2 .5 3 2 2.5 4l-1 2h-3l.8-2.5c.2-.8-.3-1.5-1-1.5h-1L36 31H22l6-15h-4l-2-2z', '32%'],
  smg: ['M10 9h70v3h8v4H70l-2 3h-8l-3 13h-8l3-13h-6l-2 4h-7l2-4H28l-4 8H12l4-10h-6z', '38%'],
  rifle: ['M2 12l14-3h46l2-2h10v2h18v3h4v3H80l-2 2h-8l-3 4h-6l1-4h-5l-3 11h-9l3-11h-8l-2 4H34l2-4H18L4 18z', '38%'],
  shotgun: ['M2 13l16-4h20V8h58v3H68v3h20v3H52l-4 2h-6l-3 3h-6l2-4H20L4 20z', '28%'],
  sniper: ['M2 13l14-3h46l2-2h10v2h22v3h2v2H80l-2 2h-8l-3 4h-6l1-4h-5l-3 11h-9l3-11h-8l-2 4H34l2-4H18L4 19zM40 2h24v4H40zM45 6h3v3h-3zM56 6h3v3h-3z', '40%'],
  mg: ['M2 12l14-3h46l2-2h10v2h22v3h2v3H80l-2 2h-6l-1 2h-6l-3 11h-9l3-11h-4l-1 2H44v8H32v-8l1-2H18L4 18zM78 18h2l4 12h-2zM74 18h2l-3 12h-2z', '38%'],
  heavy: ['M8 10h80l6-3v20l-6-3H8zM30 24h6l-2 8h-6zM50 24h6l2 8h-6zM18 6h10v4H18z', '50%'],
  throw: ['M44 9h12v4H44zM55 7l8-4 2 3-8 4zM50 14a11 11 0 1 1 0 22 11 11 0 0 1 0-22z', '50%'],
  melee: ['M10 15h26v6H10zM36 12h4v12h-4zM40 14h44l10 4-10 4H40z', '50%'],
  misc: ['M30 6h40l6 6v20H24V12zM36 2h12v4H36z', '50%'],
};
const FLASH = '<svg viewBox="0 0 24 24"><path d="M2 12l7-2.5L6 3l8 5 3-6 1 7 6 1-6 3 6 4-7-1 1 7-4-6-4 5 1-7-7 3 5-5z" fill="#ffd66b"/><circle cx="9" cy="12" r="3.5" fill="#fff6d0"/></svg>';
const gunSvg = (cls) => `<svg viewBox="0 0 100 36"><path d="${(GUN[cls] || GUN.pistol)[0]}"/></svg>`;

// ── settings ──────────────────────────────────────────────────────
const DEF = {
  layout: 'bar', barStyle: 'full', listStyle: 'roster', talkStyle: 'wave', ringColor: 'accent',
  showDistance: true, showTags: true, jobTheme: true, history: true,
  skin: 'clear', avatarShape: 'circle', avatarSource: 'auto', animatedAvatars: true,
  scale: 1, listScale: 1, opacity: 1, shape: 'cut', snap: true, barTiles: 9, listRows: 12,
  showServerId: true, showCallsign: true, showJob: true, talkersFirst: true, leetHeader: true, glitch: true,
  feed: true, sounds: true, volume: 0.35, autoHide: false, autoHideLinger: 6, headshots: true,
  showActivity: true, activityLabels: true, showShots: true, shotFeed: false, weaponStyle: 'image',
  barPos: null, listPos: null,
  accentColor: '', textColor: '', ringCustom: '#23d18b', bgColor: '', bgOpacity: 1, fontScale: 1, portraitScale: 1,
  listWidth: 300, nameFont: 'lexend', nameMode: 'full', namesUpper: false, nameMax: 22, sortMode: 'join', selfMode: 'first',
  showHeader: true, showFreq: true, showTimer: true, showHint: true, showMeta: true, showCount: true,
  motion: 'full', shadow: 1, soundPack: 'soft', alertVolume: 0.6,
};

const S = {
  set: { ...DEF }, me: 0, own: null, watch: null, views: new Map(), avatars: new Map(),
  hidden: false, paused: false, key: null, allow: true, holdMs: 450,
  weaponImg: '', badImg: new Set(), shots: new Map(), canAct: true, canShoot: true,
  expanded: false, listAll: false, moving: false, panel: false, tab: 'display',
  admin: null, watching: false, admOpen: new Set(), admFilter: '', showUntil: 0, preview: false,
  viewer: {}, speedUnit: 'MPH', distUnit: 'm', features: {}, commands: {},
  dist: new Map(),        // id → { d, a }
  hiddenIds: new Set(), muted: new Set(),
  history: new Map(),     // view key → [{ id, name, at, dur }]
  panics: new Map(),      // id → data
  reqs: new Map(),        // id → { name, until }
  chan: null, stats: null, tagOpen: null,
};

function tileDims() {
  const [sz, st] = TILE[S.set.barStyle] || TILE.full;
  const ps = S.set.portraitScale || 1;
  return [Math.round(sz * ps), Math.round(st - sz + sz * ps)];
}
const PFBASE = { roster: 32, overlay: 32, compact: 20, cards: 34 };
function rowStep() {
  const ls = S.set.listStyle;
  return Math.round((ROWSTEP[ls] || 44) + (PFBASE[ls] || 32) * ((S.set.portraitScale || 1) - 1));
}

// tile size / step per bar design, row step per list design
const TILE = { full: [48, 54], slim: [32, 38], dock: [54, 66] };
const ROWSTEP = { roster: 44, overlay: 42, compact: 28, cards: 56 };

const hud = $('#hud'), bar = $('#bar'), list = $('#list');
const lead = $('#lead'), leadAv = $('#lead-av'), leadAct = $('#lead-act'), nameEl = $('#bar-name'), metaEl = $('#bar-meta');
const strip = $('#bar-strip'), rowsEl = $('#list-rows'), xr = $('#bar-xr'), feed = $('#feed');

// ── helpers ───────────────────────────────────────────────────────
function rgba(hex, a) {
  const m = /^#?([\da-f]{2})([\da-f]{2})([\da-f]{2})$/i.exec(hex || '');
  if (!m) return `rgba(255,255,255,${a})`;
  return `rgba(${parseInt(m[1], 16)},${parseInt(m[2], 16)},${parseInt(m[3], 16)},${a})`;
}

// how a member's name is shown (player preference)
function shownName(m) {
  if (!m) return '';
  let n = String(m.name || '');
  const mode = S.set.nameMode;
  if (mode === 'first') n = n.split(' ')[0];
  else if (mode === 'initials') n = n.split(/\s+/).map((p) => p[0] || '').join('.') + '.';
  else if (mode === 'callsign' && m.cs) n = m.cs;
  if (S.set.namesUpper) n = n.toUpperCase();
  const max = S.set.nameMax || 22;
  return n.length > max ? n.slice(0, max - 1) + '…' : n;
}

function initials(name) {
  const parts = String(name || '?').replace(/[^\p{L}\p{N} ]/gu, '').trim().split(/\s+/);
  const a = (parts[0] || '?')[0] || '?';
  const b = parts.length > 1 ? parts[parts.length - 1][0] : (parts[0] || '')[1] || '';
  return (a + b).toUpperCase();
}

function leet(text) {
  return text.split(' ').map((w) => {
    if (w.length <= 3) return w;
    const i = w.search(/[AEIO]/);
    if (i < 0) return w;
    return w.slice(0, i) + ({ A: '4', E: '3', I: '1', O: '0' })[w[i]] + w.slice(i + 1);
  }).join(' ');
}

function header(meta) {
  const t = `${(meta.short || 'OPEN')} CHANNEL`.toUpperCase();
  return S.set.leetHeader ? leet(t) : t;
}

const ago = (ms) => { const s = Math.max(0, Math.round(ms / 1000)); return s < 60 ? `${s}s` : `${Math.floor(s / 60)}m`; };
const clock = (ms) => { const s = Math.floor(ms / 1000); return `${String(Math.floor(s / 60)).padStart(2, '0')}:${String(s % 60).padStart(2, '0')}`; };

const SCR = '▓▒░<>/\\[]{}=+*#01XZ';
function scramble(node, text) {
  clearTimeout(node._scr);
  if (!S.set.glitch || !text) { node.textContent = text; return; }
  let f = 0;
  const total = 11;
  const step = () => {
    f += 1;
    const p = f / total;
    let out = '';
    for (let i = 0; i < text.length; i += 1) out += (i < text.length * p || text[i] === ' ') ? text[i] : SCR[(Math.random() * SCR.length) | 0];
    node.textContent = out;
    if (f < total) node._scr = setTimeout(step, 30); else node.textContent = text;
  };
  step();
}

function glitch(node) {
  if (!S.set.glitch) return;
  node.classList.remove('glitch');
  void node.offsetWidth;
  node.classList.add('glitch');
  clearTimeout(node._gl);
  node._gl = setTimeout(() => node.classList.remove('glitch'), 440);
}

function retrigger(node, cls) {
  node.classList.remove(cls);
  void node.offsetWidth;
  node.classList.add(cls);
}

// ── sounds (generated, no files) ──────────────────────────────────
let actx = null;
const PACKS = { soft: ['sine', 1, 0.09], radio: ['square', 0.75, 0.06], hacker: ['triangle', 1.5, 0.05] };
function blip(freqs) {
  if (!S.set.sounds || S.set.volume <= 0 || S.set.soundPack === 'off') return;
  const [wave, mul, len] = PACKS[S.set.soundPack] || PACKS.soft;
  try {
    actx = actx || new (window.AudioContext || window.webkitAudioContext)();
    const t0 = actx.currentTime;
    freqs.forEach((f, i) => {
      const o = actx.createOscillator(), g = actx.createGain();
      o.type = wave;
      o.frequency.value = f * mul;
      const t = t0 + i * 0.07;
      g.gain.setValueAtTime(0, t);
      g.gain.linearRampToValueAtTime(0.18 * S.set.volume, t + 0.01);
      g.gain.exponentialRampToValueAtTime(0.0001, t + len);
      o.connect(g).connect(actx.destination);
      o.start(t);
      o.stop(t + 0.1);
    });
  } catch (e) { /* audio blocked */ }
}

// ── views ─────────────────────────────────────────────────────────
function newView(key, d, watch) {
  return {
    key, watch,
    meta: { label: d.label || '', short: d.short || 'OPEN', color: d.color || '#08afa2', freq: d.freq || '', hidden: !!d.hidden },
    count: Number(d.count) || 0,
    members: new Map(), order: new Map(), seq: 0,
    talk: new Map(),
    lastLead: null, lastAt: 0, leadSig: '',
  };
}

function addMember(v, m) {
  const id = Number(m.id);
  m.id = id;
  const old = v.members.get(id);
  if (old && m.act === undefined) { m.act = old.act; m.actx = old.actx; m.actp = old.actp; m.spd = old.spd; m.sir = old.sir; }
  if (!v.order.has(id)) { v.seq += 1; v.order.set(id, v.seq); }
  v.members.set(id, m);
}

const arr = (x) => (Array.isArray(x) ? x : (x && typeof x === 'object' ? Object.values(x) : []));
function viewsFor(key) {
  const out = [];
  if (S.own && S.own === key && S.views.get('o:' + key)) out.push(S.views.get('o:' + key));
  if (S.watch && S.watch === key && S.views.get('w:' + key)) out.push(S.views.get('w:' + key));
  if (S.preview && key === 'preview' && S.views.get('p:preview')) out.push(S.views.get('p:preview'));
  return out;
}
const cur = () => (S.watch && S.views.get('w:' + S.watch)) || (S.own && S.views.get('o:' + S.own)) || (S.preview && S.views.get('p:preview')) || null;
const total = (v) => (v.meta.hidden ? Math.max(v.count, v.members.size) : v.members.size);
const talkers = (v) => [...v.talk.entries()].sort((a, b) => a[1] - b[1]).map((e) => e[0]);

function ordered(v) {
  const meId = S.me;
  const self = S.set.selfMode, sort = S.set.sortMode;
  const dist = (m) => { const d = S.dist.get(m.id); return d ? d.d : 1e9; };
  return [...v.members.values()].filter((m) => !S.hiddenIds.has(m.id) && !(self === 'hide' && m.id === meId)).sort((a, b) => {
    if (S.set.talkersFirst) {
      const ta = v.talk.get(a.id), tb = v.talk.get(b.id);
      if (ta && tb) return ta - tb;
      if (ta) return -1;
      if (tb) return 1;
    }
    if (self === 'first') {
      if (a.id === meId) return -1;
      if (b.id === meId) return 1;
    }
    if (sort === 'name') return shownName(a).localeCompare(shownName(b));
    if (sort === 'callsign') return String(a.cs || '~').localeCompare(String(b.cs || '~'), undefined, { numeric: true });
    if (sort === 'distance') return dist(a) - dist(b);
    return v.order.get(a.id) - v.order.get(b.id);
  });
}

// ── portraits ─────────────────────────────────────────────────────
// auto: Discord (animated when allowed) > custom URL > ped headshot > initials
function picOf(m) {
  const src = S.set.avatarSource;
  if (src === 'initials') return null;
  const disc = m.dav ? ((S.set.animatedAvatars && m.dava) ? m.dava : m.dav) : null;
  const head = S.set.headshots ? S.avatars.get(m.id) : null;
  if (src === 'discord') return disc || m.av || null;
  if (src === 'headshot') return head || null;
  return disc || m.av || head || null;
}

function setAv(node, m) {
  const img = picOf(m);
  const sig = img ? 'i' + img : 'm' + m.name + (m.color || '');
  if (node._sig === sig) return;
  node._sig = sig;
  node.className = 'av';
  if (m.color) {
    node.style.setProperty('--av-hi', rgba(m.color, 0.6));
    node.style.setProperty('--av-lo', rgba(m.color, 0.1));
  } else {
    node.style.removeProperty('--av-hi');
    node.style.removeProperty('--av-lo');
  }
  if (img) {
    node.removeAttribute('data-mono');
    node.innerHTML = `<img alt="" src="${esc(img)}">`;
    const im = node.firstChild;
    im.onerror = () => {
      node._sig = '';
      if (S.avatars.get(m.id) === img) S.avatars.delete(m.id);
      im.remove();
      node.setAttribute('data-mono', initials(m.name));
    };
  } else {
    node.innerHTML = '';
    node.setAttribute('data-mono', initials(m.name));
  }
}

function setAvIcon(node, kind) {
  const sig = 'icon' + kind;
  if (node._sig === sig) return;
  node._sig = sig;
  node.removeAttribute('data-mono');
  node.style.removeProperty('--av-hi');
  node.style.removeProperty('--av-lo');
  node.className = 'av ' + (kind === 'lock' ? 'enc' : 'idle');
  node.innerHTML = kind === 'lock' ? ICON.lock : ICON.ant;
}

// ── activities ────────────────────────────────────────────────────
function actLabel(m) {
  const a = ACT[m.act];
  if (!a) return '';
  if (a[1] === 'vehicles' && m.actp) return 'PASSENGER';
  return a[0];
}

function setActBadge(node, m) {
  const code = S.canAct && S.set.showActivity ? m.act : null;
  const a = code && code !== 'idle' ? ACT[code] : null;
  if (!a) { node.classList.remove('on'); node._code = null; return; }
  if (node._code !== code) {
    const first = node._code != null;
    node._code = code;
    node.className = `act on g-${a[1]} c-${code}`;
    node.innerHTML = a[2];
    if (first) retrigger(node, 'pop');
  }
}

function actChip(m, withName) {
  if (!S.canAct || !S.set.showActivity || !m.act || m.act === 'idle' || !ACT[m.act]) return '';
  const a = ACT[m.act];
  const extra = withName !== false && m.actx ? `<em>· ${esc(m.actx)}</em>` : '';
  let h = `<span class="ac g-${a[1]} c-${m.act}">${a[2]}<span>${actLabel(m)}</span>${extra}</span>`;
  if (a[1] === 'vehicles') {
    if (m.sir) h += `<span class="sir${m.sir === 2 ? ' c2' : ''}">CODE ${m.sir}</span>`;
    if (m.spd != null && m.spd !== false) h += `<span class="spd">${m.spd} ${S.speedUnit}</span>`;
  }
  return h;
}

function tagChip(m) {
  if (!m.btag || !S.set.showTags) return '';
  const c = m.bcolor || '#08afa2';
  return `<span class="btag" style="--bc:${esc(c)};--bcw:${rgba(c, 0.28)}">${TAGI[m.bicon] || TAGI.badge}${esc(m.btag)}</span>`;
}

function distHtml(id) { return distOf(S.dist.get(id)); }
function distOf(d) {
  if (!d || d.d == null) return '';
  const txt = d.d >= 1000 && S.distUnit === 'm' ? (d.d / 1000).toFixed(1) + 'km' : d.d + S.distUnit;
  return `<span class="dist" style="--a:${d.a}deg">${ICON.arrow}${txt}</span>`;
}
function setDist(node, id) {
  if (!node) return;
  const d = S.dist.get(id);
  const sig = d && S.set.showDistance ? d.d + ':' + d.a : '';
  if (node._sig === sig) return;
  node._sig = sig;
  if (!sig) { node.innerHTML = ''; node.style.display = 'none'; return; }
  node.style.display = '';
  node.style.setProperty('--a', d.a + 'deg');
  const txt = d.d >= 1000 && S.distUnit === 'm' ? (d.d / 1000).toFixed(1) + 'km' : d.d + S.distUnit;
  if (!node.firstChild) node.innerHTML = ICON.arrow + '<b></b>';
  node.lastChild.textContent = txt;
}

// ── gun callouts ──────────────────────────────────────────────────
function weaponUrl(w) {
  if (!w || !S.weaponImg || S.set.weaponStyle !== 'image' || S.badImg.has(w)) return null;
  return S.weaponImg.replace(/\{NAME\}/g, w.toUpperCase()).replace(/\{name\}/g, w.toLowerCase());
}

function gunNode() {
  const g = document.createElement('div');
  g.className = 'gun';
  g.innerHTML = `<div class="wp"></div><span class="fl">${FLASH}</span><i class="sh"></i><span class="n"></span><span class="lb"></span>`;
  return g;
}

function fireGun(g, shot, burst) {
  const cls = GUN[shot.cls] ? shot.cls : 'pistol';
  const url = weaponUrl(shot.w);
  const key = (url || 'svg:' + cls);
  if (g._w !== key) {
    g._w = key;
    const wp = g.firstChild;
    if (url) {
      wp.innerHTML = `<img alt="" src="${esc(url)}">`;
      wp.firstChild.onerror = () => { S.badImg.add(shot.w); g._w = 'svg:' + cls; wp.innerHTML = gunSvg(cls); };
    } else {
      wp.innerHTML = gunSvg(cls);
    }
    g.style.setProperty('--my', GUN[cls][1]);
  }
  g.className = `gun on ${cls}`;
  g.querySelector('.n').textContent = '×' + shot.total;
  g.querySelector('.lb').textContent = shot.label || '';
  if (burst) {
    g.style.setProperty('--k', Math.min(6, Math.max(1, burst)));
    retrigger(g, 'bang');
  } else {
    g.classList.add('bang');
  }
}

function clearGun(g) {
  if (!g) return;
  g.classList.remove('on', 'bang');
}

// ── bar: strip ────────────────────────────────────────────────────
const tiles = new Map();
let overTile = null;
let drawnKey = null;

function wipe() {
  tiles.forEach((t) => t.remove());
  tiles.clear();
  rows.forEach((r) => r.remove());
  rows.clear();
  if (overTile) { overTile.remove(); overTile = null; }
  feed.innerHTML = '';
  xr.hidden = true;
  S.expanded = false;
}

const PF = '<div class="pf"><i class="halo"></i><i class="pulse"></i><div class="ring"><div class="av"></div></div><span class="act"></span></div>';

function makeTile() {
  const t = document.createElement('div');
  t.className = 'tile in';
  t.innerHTML = PF + '<span class="id"></span><span class="jb"></span><span class="tn"></span><span class="tgi"></span>';
  t.appendChild(gunNode());
  const dist = document.createElement('span');
  dist.className = 'dist';
  t.appendChild(dist);
  t.addEventListener('animationend', (e) => { if (e.target === t) t.classList.remove('in'); });
  strip.appendChild(t);
  t._pf = t.firstChild;
  t._av = t._pf.querySelector('.av');
  t._act = t._pf.querySelector('.act');
  t._gun = t.querySelector('.gun');
  t._dist = dist;
  t._tn = t.querySelector('.tn');
  t._tgi = t.querySelector('.tgi');
  return t;
}

function paintPf(pf, m, v) {
  const shooting = S.shots.has(m.id);
  pf.classList.toggle('talk', v.talk.has(m.id));
  pf.classList.toggle('me', m.id === S.me);
  pf.classList.toggle('down', m.act === 'down');
  pf.classList.toggle('fire', shooting && S.set.showShots);
  pf.classList.toggle('panic', S.panics.has(m.id));
}

function drawStrip(v) {
  const all = ordered(v);
  const max = Math.max(3, S.set.barTiles | 0);
  const shown = all.slice(0, max);
  const extra = total(v) - shown.length;
  const keep = new Set();

  shown.forEach((m, i) => {
    let t = tiles.get(m.id);
    if (!t) { t = makeTile(); tiles.set(m.id, t); }
    t.classList.remove('gone');
    t.style.setProperty('--i', i);
    t.classList.toggle('talk', v.talk.has(m.id));
    t.style.setProperty('--jc', m.color || 'transparent');
    t.children[1].textContent = m.id;
    const first = S.set.nameMode === 'full' ? shownName({ ...m, name: String(m.name).split(' ')[0] }) : shownName(m);
    if (t._tn.textContent !== first) t._tn.textContent = first;
    const tg = m.btag && S.set.showTags ? m.bicon + m.bcolor : '';
    if (t._tgi._sig !== tg) {
      t._tgi._sig = tg;
      t._tgi.innerHTML = tg ? (TAGI[m.bicon] || TAGI.badge) : '';
      t._tgi.style.display = tg ? '' : 'none';
      if (tg) t._tgi.style.setProperty('--bc', m.bcolor || '#08afa2');
    }
    setDist(t._dist, m.id);
    paintPf(t._pf, m, v);
    setAv(t._av, m);
    setActBadge(t._act, m);
    const shot = S.shots.get(m.id);
    if (shot && S.set.showShots) { if (!t._gun.classList.contains('on')) fireGun(t._gun, shot, 0); } else clearGun(t._gun);
    keep.add(m.id);
  });

  tiles.forEach((t, id) => {
    if (keep.has(id)) return;
    tiles.delete(id);
    t.classList.add('gone');
    setTimeout(() => t.remove(), 260);
  });

  let n = shown.length;
  if (extra > 0) {
    if (!overTile) {
      overTile = document.createElement('div');
      overTile.className = 'tile over in';
      overTile.innerHTML = PF;
      strip.appendChild(overTile);
    }
    overTile.style.setProperty('--i', n);
    overTile.querySelector('.av').textContent = '+' + extra;
    n += 1;
  } else if (overTile) {
    overTile.remove();
    overTile = null;
  }
  const [size, step] = tileDims();
  strip.style.width = Math.max(size, n * step - (step - size)) + 'px';
}

// ── bar: lead speaker ─────────────────────────────────────────────
const LAST_MS = 8000;
let tickTimer = null;

function drawLead(v) {
  const ids = talkers(v);
  const on = ids.length > 0;
  let who = null, enc = false, sig;

  if (on) {
    who = v.members.get(ids[0]) || null;
    enc = !who;
    v.lastLead = ids[0];
    v.lastAt = 0;
    sig = 'T' + ids[0];
  } else if (v.lastLead != null && v.lastAt && now() - v.lastAt < LAST_MS && v.members.get(v.lastLead)) {
    who = v.members.get(v.lastLead);
    sig = 'L' + who.id;
  } else {
    sig = 'C' + v.key;
  }

  bar.classList.toggle('talk', on);
  lead.classList.toggle('talk', on);
  lead.classList.toggle('me', !!who && who.id === S.me && !on);
  lead.classList.toggle('down', !!who && who.act === 'down');
  lead.classList.toggle('fire', !!who && S.shots.has(who.id) && S.set.showShots);
  lead.classList.toggle('panic', !!who && S.panics.has(who.id));

  const name = enc ? 'ENCRYPTED' : who ? shownName(who) : (v.meta.label || header(v.meta));
  const changed = sig.slice(1) !== v.leadSig.slice(1) || (v.leadSig[0] === 'C') !== (sig[0] === 'C');
  if (enc) setAvIcon(leadAv, 'lock');
  else if (who) setAv(leadAv, who);
  else setAvIcon(leadAv, 'ant');
  if (who) setActBadge(leadAct, who); else setActBadge(leadAct, {});

  nameEl.classList.toggle('dim', !on && !who);
  nameEl.classList.toggle('enc', enc);
  if (changed || nameEl.dataset.text !== name) {
    nameEl.dataset.text = name;
    if (changed && on) {
      scramble(nameEl, name);
      glitch(nameEl);
      if (S.set.glitch) retrigger(lead, 'swap');
    } else {
      nameEl.textContent = name;
    }
  }
  v.leadSig = sig;
  drawMeta(v, ids, who, enc);

  const needTick = on || (who && v.lastAt);
  if (needTick && !tickTimer) {
    tickTimer = setInterval(() => {
      const c = cur();
      if (!c) { clearInterval(tickTimer); tickTimer = null; return; }
      const t = c.talk.size ? talkers(c) : [];
      if (!t.length && !(c.lastAt && now() - c.lastAt < LAST_MS)) {
        clearInterval(tickTimer); tickTimer = null; drawLead(c); return;
      }
      const tm = metaEl.querySelector('.tmr');
      if (tm) tm.textContent = t.length ? clock(now() - c.talk.get(t[0])) : `${ago(now() - c.lastAt)} ago`;
    }, 500);
  }
}

function chips(m, opts = {}) {
  let h = '';
  if (m.flag) h += `<span class="flag" style="--fc:${esc(m.flagColor || '#e5484d')}">${esc(m.flag)}</span>`;
  if (S.set.showCallsign && m.cs) h += `<span class="cs${opts.hot ? ' hot' : ''}">${esc(m.cs)}</span>`;
  if (S.set.showJob && m.tag) {
    const c = m.color || '#9ea5aa';
    h += `<span class="tag" style="--jc:${esc(c)};--jcw:${rgba(c, 0.14)};--jce:${rgba(c, 0.4)}">${esc(m.tag)}</span>`;
  }
  if (S.set.showServerId && opts.id !== false) h += `<span class="sid">#${m.id}</span>`;
  return tagChip(m) + h;
}

function fireChip(id) {
  const s = S.shots.get(id);
  if (!s || !S.set.showShots) return '';
  return `<span class="firec">FIRING <em>${esc(s.label)} ×${s.total}</em></span>`;
}

function drawMeta(v, ids, who, enc) {
  // talk events arrive fast: rebuild the meta line only when what it shows changed
  const shot = who && S.shots.get(who.id);
  const sig = [ids.length, ids[0], enc, who && who.id, who && [who.name, who.cs, who.tag, who.flag, who.btag, who.act, who.actx, who.spd, who.sir].join(','),
    shot && shot.total, v.lastAt ? 1 : 0, who && S.dist.get(who.id) && S.dist.get(who.id).d + ':' + S.dist.get(who.id).a, total(v), v.meta.hidden, S.set.showActivity, S.set.showCallsign, S.set.showJob, S.set.showServerId, S.set.showTags].join('|');
  if (metaEl._sig === sig) return;
  metaEl._sig = sig;
  let h = '';
  if (ids.length) {
    if (enc) h += '<span class="cs hot">SIGNAL LOCKED</span>';
    else if (who) h += chips(who, { hot: true }) + (fireChip(who.id) || actChip(who)) + (who.id !== S.me && S.set.showDistance ? distHtml(who.id) : '');
    if (ids.length > 1) h += `<span class="air">+${ids.length - 1} ON AIR</span>`;
    h += `<span class="sep"></span><span class="tmr">${clock(now() - v.talk.get(ids[0]))}</span>`;
  } else if (who) {
    h += '<span>LAST TX</span>' + chips(who) + (fireChip(who.id) || actChip(who, false)) + `<span class="sep"></span><span class="tmr">${ago(now() - v.lastAt)} ago</span>`;
  } else {
    const n = total(v);
    h += `<span>STANDING BY</span><span class="sep"></span><span>${n} ON CHANNEL</span>`;
    if (v.meta.hidden) h += '<span class="sep"></span><span style="color:var(--red)">ROSTER HIDDEN</span>';
  }
  metaEl.innerHTML = h;
}

function drawBar(v) {
  $('#bar-chan').textContent = header(v.meta);
  $('#bar-freq').textContent = v.meta.freq || '';
  $('#bar-freq').hidden = !v.meta.freq;
  $('#bar-mon').hidden = !v.watch;
  const lk = $('#bar-lock');
  lk.hidden = !v.meta.lock;
  if (v.meta.lock && lk._m !== v.meta.lock) { lk._m = v.meta.lock; lk.innerHTML = ICON.padlock + (v.meta.lock === 'password' ? 'PASSWORD' : 'LOCKED'); }
  // open channels take the viewer's job / gang theme colour
  const th = S.viewer && S.viewer.theme;
  const c = S.set.accentColor || (!v.meta.configured && S.set.jobTheme && th && th.color) || v.meta.color || '#08afa2';
  hud.style.setProperty('--acc', c);
  hud.style.setProperty('--acc-hi', c);
  hud.style.setProperty('--acc-lo', rgba(c, 0.55));
  hud.style.setProperty('--acc-edge', rgba(c, 0.5));
  hud.style.setProperty('--acc-wash', rgba(c, 0.12));
  $('#bar-hint').classList.toggle('nokey', !S.key);
  $('#bar-key').textContent = S.key || '';
  drawStrip(v);
  drawLead(v);
  if (S.expanded) drawExpanded(v);
}

// ── rows (list + expanded roster) ─────────────────────────────────
function rowInner(m) {
  return `${PF}<div class="rx"><div class="nm"><b>${esc(shownName(m))}</b>${m.id === S.me ? '<span class="you">YOU</span>' : ''}${chips(m)}</div><div class="sub"><span class="acx"></span><span class="dist"></span></div></div><span class="eq"><i></i><i></i><i></i></span>`;
}

function paintRow(r, m, v) {
  const sig = [shownName(m), m.cs, m.tag, m.flag, m.btag, m.bicon, m.id === S.me, S.set.showCallsign, S.set.showJob, S.set.showServerId, S.set.showTags].join('|');
  if (r._sig !== sig) {
    r._sig = sig;
    r.innerHTML = rowInner(m);
    r._pf = r.firstChild;
    r._av = r._pf.querySelector('.av');
    r._act = r._pf.querySelector('.act');
    r._acx = r.querySelector('.acx');
    r._dist = r.querySelector('.dist');
    r._gun = gunNode();
    r.querySelector('.sub').insertBefore(r._gun, r._dist);
    r._acxSig = null;
  }
  paintPf(r._pf, m, v);
  setAv(r._av, m);
  setActBadge(r._act, m);
  const acx = [m.act, m.actx, m.actp, m.spd, m.sir, S.set.showActivity, S.set.activityLabels].join('|');
  if (r._acxSig !== acx) { r._acxSig = acx; r._acx.innerHTML = actChip(m); }
  const shot = S.shots.get(m.id);
  r.classList.toggle('firing', !!shot && S.set.showShots);
  if (shot && S.set.showShots) { if (!r._gun.classList.contains('on')) fireGun(r._gun, shot, 0); } else clearGun(r._gun);
  r.classList.toggle('talk', v.talk.has(m.id));
  r.classList.toggle('me', m.id === S.me);
  r.classList.toggle('down', m.act === 'down');
  r.classList.toggle('panic', S.panics.has(m.id));
  r.style.setProperty('--rc', m.color || 'rgba(255,255,255,.15)');
  setDist(r._dist, m.id);
}

let xrTimer = null;
function drawExpanded(v) {
  const all = ordered(v);
  xr.hidden = false;
  xr.innerHTML = '<div class="xr-in"></div>';
  const inner = xr.firstChild;
  inner.style.setProperty('--cols', all.length > 6 ? 2 : 1);
  all.slice(0, 24).forEach((m) => {
    const r = document.createElement('div');
    r.className = 'row';
    inner.appendChild(r);
    paintRow(r, m, v);
  });
  if (S.set.history) {
    const h = historyHtml(v, 6);
    if (h) inner.insertAdjacentHTML('beforeend', `<div class="hist"><h5>RECENT TRANSMISSIONS</h5>${h}</div>`);
  }
}

function historyHtml(v, max) {
  const list = (S.history.get(v.key) || []).slice(-max).reverse();
  return list.map((t) => `<div class="hx"><i></i><b>${esc(t.name)}</b><span class="d">${clock(t.dur)}</span><span class="w">${ago(now() - t.at)}</span></div>`).join('');
}

function toggleExpand() {
  const v = cur();
  if (!v) return;
  clearTimeout(xrTimer);
  if (S.set.layout !== 'list') {
    S.expanded = !S.expanded;
    if (S.expanded) { drawExpanded(v); xrTimer = setTimeout(() => { S.expanded = false; xr.hidden = true; }, 10000); }
    else xr.hidden = true;
  } else {
    S.listAll = !S.listAll;
    drawList(v);
    if (S.listAll) xrTimer = setTimeout(() => { S.listAll = false; const c = cur(); if (c) drawList(c); }, 10000);
  }
  poke();
}

const rows = new Map();
function drawList(v) {
  $('#list-chan').textContent = header(v.meta) + (v.watch ? ' · MON' : '');
  $('#list-label').textContent = [v.meta.label, v.meta.freq].filter(Boolean).join(' · ');
  $('#list-count').textContent = total(v);
  const all = ordered(v);
  const max = S.listAll ? 40 : Math.max(4, S.set.listRows | 0);
  const shown = all.slice(0, max);
  const keep = new Set();
  shown.forEach((m, i) => {
    let r = rows.get(m.id);
    if (!r) {
      r = document.createElement('div');
      r.className = 'row in';
      r.addEventListener('animationend', (e) => { if (e.target === r) r.classList.remove('in'); });
      rowsEl.appendChild(r);
      rows.set(m.id, r);
    }
    paintRow(r, m, v);
    r.style.setProperty('--i', i);
    r.classList.remove('gone');
    keep.add(m.id);
  });
  rows.forEach((r, id) => {
    if (keep.has(id)) return;
    rows.delete(id);
    r.classList.add('gone');
    setTimeout(() => r.remove(), 240);
  });
  const step = rowStep();
  rows.forEach((r) => { r.style.setProperty('--step', step + 'px'); r.style.height = (step - (S.set.listStyle === 'cards' ? 6 : 2)) + 'px'; });
  rowsEl.style.height = (shown.length * step + 6) + 'px';
  const hiddenN = [...v.members.keys()].filter((id) => S.hiddenIds.has(id)).length;
  const extra = total(v) - shown.length - hiddenN;
  $('#list-more').textContent = extra > 0 ? `+${extra} more` : '';
  $('#list-hidden').textContent = hiddenN ? `${hiddenN} hidden` : '';
}

// ── feed ──────────────────────────────────────────────────────────
function addFeed(html, kind) {
  if (!S.set.feed || S.set.layout === 'list') return;
  const line = document.createElement('div');
  line.className = 'fl ' + (kind || '');
  line.innerHTML = '<i></i>' + html;
  feed.prepend(line);
  while (feed.children.length > 4) feed.lastChild.remove();
  setTimeout(() => { line.classList.add('out'); setTimeout(() => line.remove(), 300); }, 3200);
}
const feedName = (n) => `<b>${esc(String(typeof n === 'object' ? shownName(n) : n).toUpperCase())}</b>`;

// ── shots ─────────────────────────────────────────────────────────
const shotFeedAt = new Map();
function onShot(v, id, d) {
  if (!S.canShoot || !S.set.showShots) return;
  const m = v.members.get(id);
  if (!m) return;
  const prev = S.shots.get(id);
  const sameGun = prev && prev.w === (d.w || null) && prev.cls === d.class;
  const shot = {
    w: d.w || null, label: d.label || 'Weapon', cls: d.class || 'pistol',
    total: (sameGun ? prev.total : 0) + (Number(d.n) || 1),
  };
  clearTimeout(prev && prev.timer);
  shot.timer = setTimeout(() => {
    S.shots.delete(id);
    const t = tiles.get(id);
    if (t) clearGun(t._gun);
    const r = rows.get(id);
    if (r) clearGun(r._gun);
    render();
  }, 1800);
  S.shots.set(id, shot);

  const burst = Number(d.n) || 1;
  if (v === cur()) {
    render();
    const t = tiles.get(id);
    if (t) { fireGun(t._gun, shot, burst); t._pf.style.setProperty('--k', Math.min(6, burst)); retrigger(t._pf, 'kick'); }
    const r = rows.get(id);
    if (r) fireGun(r._gun, shot, burst);
    if (S.set.shotFeed && now() - (shotFeedAt.get(id) || 0) > 4000) {
      shotFeedAt.set(id, now());
      const url = weaponUrl(shot.w);
      const pic = url ? `<span class="wpi"><img alt="" src="${esc(url)}"></span>` : `<span class="wpi">${gunSvg(shot.cls)}</span>`;
      addFeed(`${feedName(m)} FIRING ${pic} ${esc(shot.label.toUpperCase())}`, 'shot');
    }
  }
}

// ── visibility / auto hide ────────────────────────────────────────
let idleTimer = null;
function poke(ms) {
  S.showUntil = Math.max(S.showUntil, now() + (ms || S.set.autoHideLinger * 1000));
  applyHud();
}

function applyHud() {
  const v = cur();
  const L = S.set.layout;
  const anyTalk = v ? v.talk.size > 0 || S.shots.size > 0 : false;
  const idle = S.set.autoHide && !anyTalk && !S.panel && !S.moving && !S.expanded && now() > S.showUntil;
  hud.classList.toggle('is-hidden', S.hidden && !S.panel && !S.moving);
  hud.classList.toggle('is-paused', S.paused && !S.panel);
  hud.classList.toggle('is-idle', idle);
  hud.classList.toggle('show-ids', S.set.showServerId);
  hud.classList.toggle('show-cs', S.set.showCallsign);
  hud.classList.toggle('show-jobs', S.set.showJob);
  hud.classList.toggle('show-act', S.set.showActivity && S.canAct);
  hud.classList.toggle('act-labels', S.set.activityLabels);
  hud.classList.toggle('show-shots', S.set.showShots && S.canShoot);
  hud.classList.toggle('show-dist', S.set.showDistance && !!S.features.distance);
  hud.classList.toggle('show-tags', S.set.showTags);
  bar.classList.toggle('out', !v || L === 'list');
  list.classList.toggle('out', !v || L === 'bar');
  clearTimeout(idleTimer);
  if (S.set.autoHide && !anyTalk && !idle) idleTimer = setTimeout(applyHud, Math.max(50, S.showUntil - now() + 20));
}

function applySettings() {
  const s = S.set;
  document.documentElement.dataset.shape = s.shape || 'cut';
  hud.dataset.skin = s.skin || 'clear';
  hud.dataset.av = s.avatarShape || 'circle';
  const shp = AVSHAPES.find((a) => a[0] === s.avatarShape);
  $('#panel').style.setProperty('--avclip', shp ? shp[2] : 'circle(50% at 50% 50%)');
  hud.dataset.bar = s.barStyle || 'full';
  hud.dataset.list = s.listStyle || 'roster';
  hud.dataset.talk = s.talkStyle || 'wave';
  hud.dataset.ring = s.ringColor || 'accent';
  hud.dataset.font = s.nameFont || 'lexend';
  hud.dataset.motion = s.motion || 'full';
  const hs = hud.style;
  const [tsz, tstep] = tileDims();
  hs.setProperty('--tsz', tsz + 'px');
  hs.setProperty('--tstep', tstep + 'px');
  hs.setProperty('--ps', s.portraitScale || 1);
  hs.setProperty('--fs', s.fontScale || 1);
  hs.setProperty('--lw', (s.listWidth || 300) + 'px');
  hs.setProperty('--ring-custom', s.ringCustom || '#23d18b');
  hs.setProperty('--bg-k', s.bgOpacity == null ? 1 : s.bgOpacity);
  const bg = /^#([\da-f]{2})([\da-f]{2})([\da-f]{2})$/i.exec(s.bgColor || '');
  if (bg) hs.setProperty('--bg-rgb', `${parseInt(bg[1], 16)},${parseInt(bg[2], 16)},${parseInt(bg[3], 16)}`); else hs.removeProperty('--bg-rgb');
  if (s.textColor) { hs.setProperty('--white', s.textColor); hs.setProperty('--ink', s.textColor); } else { hs.removeProperty('--white'); hs.removeProperty('--ink'); }
  const k = s.shadow == null ? 1 : s.shadow;
  hs.setProperty('--ts', k > 0 ? `0 1px 2px rgba(0,0,0,${Math.min(1, 0.95 * k)}),0 0 10px rgba(0,0,0,${Math.min(1, 0.55 * k)})` : 'none');
  ['Header', 'Freq', 'Timer', 'Hint', 'Meta', 'Count'].forEach((n) => hud.classList.toggle('no-' + n.toLowerCase(), s['show' + n] === false));
  metaEl._sig = '';
  bar.style.setProperty('--s', s.scale);
  list.style.setProperty('--ls', s.listScale);
  [bar, list].forEach((n) => n.style.setProperty('--o', s.opacity));
  if (s.barPos) { bar.style.setProperty('--bx', s.barPos.x); bar.style.setProperty('--by', s.barPos.y); }
  else { bar.style.removeProperty('--bx'); bar.style.removeProperty('--by'); }
  list.classList.toggle('free', !!s.listPos);
  if (s.listPos) { list.style.setProperty('--lx', s.listPos.x); list.style.setProperty('--ly', s.listPos.y); }
  // portraits may change source / animation: force repaint
  tiles.forEach((t) => { t._av._sig = ''; });
  rows.forEach((r) => { r._sig = ''; });
  leadAv._sig = '';
  editTags();
  render();
}

function render() {
  const v = cur();
  if (!v) { drawnKey = null; wipe(); applyHud(); return; }
  const k = (v.watch ? 'w:' : v.key === 'preview' ? 'p:' : 'o:') + v.key;
  if (drawnKey !== k) { wipe(); drawnKey = k; }
  drawBar(v);
  drawList(v);
  applyHud();
}

// ── messages from Lua ─────────────────────────────────────────────
function setTalk(v, id, on) {
  if (on) {
    if (!v.talk.has(id)) v.talk.set(id, now());
  } else if (v.talk.has(id)) {
    const dur = now() - v.talk.get(id);
    v.talk.delete(id);
    if (!v.talk.size) { v.lastLead = id; v.lastAt = now(); }
    if (dur > 400) {
      const m = v.members.get(id);
      const list = S.history.get(v.key) || [];
      list.push({ id, name: m ? m.name : 'ENCRYPTED', at: now(), dur });
      if (list.length > 30) list.shift();
      S.history.set(v.key, list);
    }
  }
}

// ── panic banners ─────────────────────────────────────────────────
const panicsEl = $('#panics');
let panicTimer = null;
function alarm() {
  if ((S.set.alertVolume == null ? 0.6 : S.set.alertVolume) <= 0) return;
  try {
    actx = actx || new (window.AudioContext || window.webkitAudioContext)();
    const t0 = actx.currentTime;
    for (let i = 0; i < 6; i += 1) {
      const o = actx.createOscillator(), g = actx.createGain();
      o.type = 'square';
      o.frequency.value = i % 2 ? 660 : 980;
      const t = t0 + i * 0.22;
      g.gain.setValueAtTime(0, t);
      g.gain.linearRampToValueAtTime(0.12 * (S.set.alertVolume == null ? 0.6 : S.set.alertVolume), t + 0.02);
      g.gain.linearRampToValueAtTime(0, t + 0.2);
      o.connect(g).connect(actx.destination);
      o.start(t);
      o.stop(t + 0.21);
    }
  } catch (e) { /* audio blocked */ }
}

function drawPanics() {
  const keep = new Set();
  S.panics.forEach((p, id) => {
    keep.add(String(id));
    let el = panicsEl.querySelector(`[data-id="${id}"]`);
    if (!el) {
      el = document.createElement('div');
      el.className = 'pnc' + (p.me ? ' mine' : '');
      el.dataset.id = id;
      panicsEl.appendChild(el);
    }
    const left = Math.max(0, Math.ceil((p.until - now()) / 1000));
    const meta = [p.cs ? `<span class="cs">${esc(p.cs)}</span>` : '', p.tag ? `<span>${esc(p.tag)}</span>` : '', p.label ? `<span>${esc(p.label)}</span>` : '',
      !p.me ? distOf(p) : ''].join('');
    const html = `<span class="pi">${ICON.alert}</span><div class="pt"><small>${p.me ? 'YOUR PANIC IS ACTIVE · PRESS AGAIN TO CANCEL' : 'PANIC BUTTON'}</small><b>${esc(p.name)}</b><div class="pm">${meta}</div></div><span class="pc">${left}</span>`;
    if (el._h !== html) { el._h = html; el.innerHTML = html; }
  });
  panicsEl.querySelectorAll('.pnc').forEach((el) => {
    if (keep.has(el.dataset.id) || el.classList.contains('out')) return;
    el.classList.add('out');
    setTimeout(() => el.remove(), 300);
  });
  clearInterval(panicTimer);
  if (S.panics.size) {
    panicTimer = setInterval(() => {
      S.panics.forEach((p, id) => { if (now() >= p.until) S.panics.delete(id); });
      drawPanics();
      if (!S.panics.size) render();
    }, 1000);
  }
}

// ── join requests (owner) ─────────────────────────────────────────
const reqsEl = $('#reqs');
let reqTimer = null;
function drawReqs() {
  const t = now();
  S.reqs.forEach((r, id) => { if (t >= r.until) S.reqs.delete(id); });
  const cmd = (S.commands && S.commands.accept) || 'radioaccept';
  reqsEl.innerHTML = [...S.reqs.entries()].map(([id, r]) =>
    `<div class="rq">${ICON.padlock.replace('<svg', '<svg width="12" height="12"')}<b>${esc(String(r.name).toUpperCase())}</b> wants in <code>/${esc(cmd)} ${id}</code><span class="t">${Math.ceil((r.until - t) / 1000)}s</span></div>`).join('');
  clearTimeout(reqTimer);
  if (S.reqs.size) reqTimer = setTimeout(drawReqs, 1000);
  if (S.panel && typeof drawNav === 'function') drawNav();
}

function setAct(v, id, code, label, passenger, spd, sir) {
  const m = v.members.get(id);
  if (!m) return;
  const was = m.act;
  m.act = code;
  m.actx = label || null;
  m.actp = !!passenger;
  m.spd = spd == null || spd === false ? null : spd;
  m.sir = sir || null;
  if (v === cur() && code === 'down' && was !== 'down' && S.set.showActivity) addFeed(`${feedName(m)} IS DOWN`, 'down');
}

const H = {
  config(d) {
    S.set = { ...DEF, ...(d.s || {}) };
    S.key = d.key || null;
    S.allow = d.allow !== false;
    S.holdMs = d.holdMs || 450;
    S.weaponImg = d.weaponImg || '';
    S.canAct = d.activities !== false;
    S.canShoot = d.shooting !== false;
    S.speedUnit = d.speedUnit || 'MPH';
    S.distUnit = d.distUnit || 'm';
    S.features = d.features || {};
    S.commands = d.commands || {};
    if (d.viewer) S.viewer = d.viewer;
    if (d.viewer && d.viewer.admin) S.isAdmin = true;
    applySettings();
    if (S.panel) { S.snap = clone(S.set); markDirty(false); drawPanel(); }
  },
  self(d) { S.me = Number(d.id) || S.me; render(); },
  sync(d) {
    const data = d.d || {};
    const watch = !!data.watch;
    if (d.me) S.me = Number(d.me);
    if (!watch && data.viewer) S.viewer = data.viewer;
    const v = newView(d.key, data, watch);
    v.meta.configured = !!data.configured;
    v.meta.lock = data.lock || null;
    arr(data.members).forEach((m) => addMember(v, m));
    if (watch) {
      if (S.watch) S.views.delete('w:' + S.watch);
      S.watch = d.key;
      S.views.set('w:' + d.key, v);
    } else {
      if (S.own) S.views.delete('o:' + S.own);
      S.own = d.key;
      S.views.set('o:' + d.key, v);
    }
    stopPreview();
    poke();
    render();
  },
  add(d) {
    viewsFor(d.key).forEach((v) => {
      const fresh = !v.members.has(Number(d.m.id));
      addMember(v, d.m);
      if (fresh && v === cur() && d.m.id !== S.me) { addFeed(`${feedName(d.m)} JOINED`); blip([660, 990]); poke(3500); }
    });
    render();
  },
  del(d) {
    const id = Number(d.id);
    viewsFor(d.key).forEach((v) => {
      const m = v.members.get(id);
      v.members.delete(id);
      v.order.delete(id);
      v.talk.delete(id);
      if (m && v === cur()) { addFeed(`${feedName(m)} LEFT`, 'left'); blip([740, 440]); poke(3500); }
    });
    S.avatars.delete(id);
    S.shots.delete(id);
    render();
  },
  upd(d) {
    viewsFor(d.key).forEach((v) => { if (v.members.has(Number(d.m.id))) addMember(v, d.m); });
    render();
  },
  count(d) {
    viewsFor(d.key).forEach((v) => { v.count = Number(d.n) || 0; });
    render();
  },
  meta(d) {
    viewsFor(d.key).forEach((v) => {
      const m = d.d || {};
      Object.assign(v.meta, { label: m.label, short: m.short, color: m.color, freq: m.freq, hidden: !!m.hidden, configured: !!m.configured, lock: m.lock || null });
      if (v === cur()) glitch($('#bar-chan'));
    });
    render();
  },
  clear(d) {
    if (d.watch) {
      if (S.watch) S.views.delete('w:' + S.watch);
      S.watch = null;
    } else if (!d.key || d.key === S.own) {
      if (S.own) S.views.delete('o:' + S.own);
      S.own = null;
    }
    S.shots.forEach((s) => clearTimeout(s.timer));
    S.shots.clear();
    if (S.panel && !cur()) startPreview();
    render();
  },
  talk(d) {
    const id = Number(d.id);
    viewsFor(d.key).forEach((v) => setTalk(v, id, !!d.on));
    if (d.on) poke();
    render();
  },
  act(d) {
    viewsFor(d.key).forEach((v) => setAct(v, Number(d.id), d.code, d.label, d.p, d.spd, d.sir));
    render();
  },
  viewer(d) { S.viewer = d.v || {}; if (S.viewer.admin) S.isAdmin = true; render(); if (S.panel) drawPanel(); },
  dist(d) {
    S.dist.clear();
    arr(d.list).forEach((e) => S.dist.set(Number(e[0]), { d: e[1], a: e[2] }));
    S.panics.forEach((p, id) => { const e = S.dist.get(id); if (e) { p.d = e.d; p.a = e.a; } });
    if (S.panics.size) drawPanics();
    render();
  },
  ping(d) {
    const v = cur();
    const m = v && v.members.get(Number(d.id));
    if (!m) return;
    addFeed(`${feedName(m)} PINGED ${distOf({ d: d.d, a: d.a })}`, 'ping');
    blip([880, 1320, 880]);
    const t = tiles.get(m.id);
    if (t) { retrigger(t._pf, 'ping'); setTimeout(() => t._pf.classList.remove('ping'), 2100); }
    poke(4000);
  },
  panic(d) {
    const id = Number(d.id);
    if (d.off) S.panics.delete(id);
    else {
      const fresh = !S.panics.has(id);
      S.panics.set(id, { ...d, until: now() + (Number(d.ttl) || 60) * 1000 });
      if (fresh && !d.update && !d.me) alarm();
      if (fresh && !d.update) addFeed(`${feedName(d.name)} PANIC`, 'down');
    }
    drawPanics();
    render();
    poke(8000);
  },
  req(d) {
    if (!d.r) return;
    S.reqs.set(Number(d.r.id), { name: d.r.name, until: now() + (Number(d.r.ttl) || 60) * 1000 });
    drawReqs();
    blip([520, 780]);
    poke(6000);
  },
  chaninfo(d) {
    S.chan = d.d || null;
    if (S.chan && S.chan.requests) {
      S.reqs.clear();
      arr(S.chan.requests).forEach((r) => S.reqs.set(Number(r.id), { name: r.name, until: now() + (Number(r.left) || 0) * 1000 }));
      drawReqs();
    }
    if (S.panel && S.tab === 'channel') drawChannel();
  },
  stats(d) { S.stats = d.d || null; if (S.panel && S.tab === 'admin') drawAdmin(); },
  shot(d) {
    viewsFor(d.key).forEach((v) => onShot(v, Number(d.id), d));
    poke();
  },
  avatar(d) {
    S.avatars.set(Number(d.id), d.img);
    render();
  },
  visible(d) {
    S.hidden = !!d.hidden;
    S.paused = !!d.paused;
    applyHud();
  },
  expand() { toggleExpand(); },
  panel(d) {
    S.panel = true;
    S.tab = OLDTAB[d.tab] || d.tab || 'general';
    if (d.admin) { S.admin = arr(d.admin); S.watching = d.watching || false; S.isAdmin = true; }
    S.snap = clone(S.set);
    markDirty(false);
    $('#panel').hidden = false;
    if (!cur()) startPreview();
    drawPanel();
    applyHud();
    if (d.edit) startMove();
  },
  admin(d) {
    S.admin = arr(d.admin);
    S.watching = d.watching || false;
    S.isAdmin = true;
    if (S.panel && S.tab === 'admin') drawAdmin();
  },
};

window.addEventListener('message', (e) => {
  const d = e.data;
  if (d && typeof d.a === 'string' && H[d.a]) H[d.a](d);
});

// ── preview (panel open while not on a channel) ───────────────────
function startPreview() {
  if (S.preview) return;
  S.preview = true;
  const v = newView('preview', { label: 'Preview', short: 'RADIO', color: '#08afa2', freq: '1.00 MHz', count: 5 }, false);
  Demo.people.slice(0, 5).forEach((p, i) => addMember(v, { ...p, id: i === 0 ? (S.me || 1) : p.id }));
  S.views.set('p:preview', v);
  Demo.loop(v, 'preview', true);
  render();
}
function stopPreview() {
  if (!S.preview) return;
  S.preview = false;
  S.views.delete('p:preview');
  Demo.stop();
}

// ═══════════════════════════════════════════════════════════════════
// Settings window: NAYZEEE UI design system. Sidebar of tabs, header
// (title, one-line description, Edit layout / Save / Close), scrolling
// sections of option rows and style cards with live previews.
// Changes preview live; Save stores them, Close asks if unsaved.
// ═══════════════════════════════════════════════════════════════════
const panel = $('#panel');
const stBody = $('#st-body'), stNav = $('#st-nav'), stModal = $('#st-modal');
const clone = (o) => JSON.parse(JSON.stringify(o));
let dirty = false;
let profiles = {};

const IC = (d, fill) => `<svg class="ic" viewBox="0 0 24 24" ${fill ? 'fill="currentColor"' : 'fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"'}>${d}</svg>`;
const NI = {
  sliders: IC('<path d="M4 6h9M17 6h3M4 12h3M11 12h9M4 18h11M19 18h1"/><circle cx="15" cy="6" r="2"/><circle cx="9" cy="12" r="2"/><circle cx="17" cy="18" r="2"/>'),
  palette: IC('<path d="M12 3a9 9 0 1 0 0 18c1.1 0 1.8-.9 1.8-1.9 0-.5-.2-.9-.5-1.3-.3-.3-.5-.8-.5-1.3 0-1 .8-1.8 1.8-1.8H17a4 4 0 0 0 4-4C21 6.6 17 3 12 3z"/><circle cx="7.5" cy="11" r="1.2" fill="currentColor"/><circle cx="10.5" cy="7" r="1.2" fill="currentColor"/><circle cx="15" cy="7.5" r="1.2" fill="currentColor"/>'),
  drop: IC('<path d="M12 3s7 7.6 7 12a7 7 0 0 1-14 0c0-4.4 7-12 7-12z"/>'),
  move: IC('<path d="M12 3v18M3 12h18M9 6l3-3 3 3M9 18l3 3 3-3M6 9l-3 3 3 3M18 9l3 3-3 3"/>'),
  list: IC('<path d="M9 6h11M9 12h11M9 18h11"/><circle cx="4.5" cy="6" r="1.3" fill="currentColor"/><circle cx="4.5" cy="12" r="1.3" fill="currentColor"/><circle cx="4.5" cy="18" r="1.3" fill="currentColor"/>'),
  bolt: IC('<path d="M13 2L4 14h7l-1 8 9-12h-7z"/>'),
  sound: IC('<path d="M4 9h4l5-4v14l-5-4H4z"/><path d="M16.5 8.5a5 5 0 0 1 0 7M19 6a8.5 8.5 0 0 1 0 12"/>'),
  user: IC('<circle cx="12" cy="8" r="4"/><path d="M4 21a8 8 0 0 1 16 0"/>'),
  radio: IC('<circle cx="12" cy="10" r="1.6"/><path d="M12 12v9M8.6 6.6a4.8 4.8 0 0 0 0 6.8M15.4 6.6a4.8 4.8 0 0 1 0 6.8M5.8 3.8a8.8 8.8 0 0 0 0 12.4M18.2 3.8a8.8 8.8 0 0 1 0 12.4"/>'),
  eye: IC('<path d="M2 12s3.6-7 10-7 10 7 10 7-3.6 7-10 7S2 12 2 12z"/><circle cx="12" cy="12" r="3"/>'),
  check: IC('<path d="M5 12.5l4.5 4.5L19 7.5"/>'),
  reset: IC('<path d="M3 12a9 9 0 1 0 3-6.7L3 8M3 3v5h5"/>'),
  lock: IC('<rect x="5" y="11" width="14" height="10" rx="2"/><path d="M8 11V8a4 4 0 0 1 8 0v3"/>'),
  tag: IC('<path d="M3 12V3h9l9 9-9 9z"/><circle cx="7.5" cy="7.5" r="1.5"/>'),
  hide: IC('<path d="M2 12s3.6-7 10-7c2.1 0 3.9.7 5.4 1.7M22 12s-3.6 7-10 7c-2.1 0-3.9-.7-5.4-1.7M3 3l18 18"/>'),
  mute: IC('<path d="M4 9h4l5-4v14l-5-4H4z"/><path d="M17 9l4 6M21 9l-4 6"/>'),
  kick: IC('<path d="M15 3h4v18h-4M10 17l5-5-5-5M15 12H3"/>'),
  people: IC('<circle cx="9" cy="8" r="3.5"/><path d="M2.5 20a6.5 6.5 0 0 1 13 0"/><circle cx="17" cy="9" r="2.5"/><path d="M16 14.5a5 5 0 0 1 5.5 5"/>'),
  chart: IC('<path d="M4 20V10M10 20V4M16 20v-7M22 20H2"/>'),
  ref: IC('<path d="M20 11a8 8 0 0 0-14.3-4.9L4 8M4 4v4h4M4 13a8 8 0 0 0 14.3 4.9L20 16M20 20v-4h-4"/>'),
  warn: IC('<path d="M12 9v5M12 17.5v.01"/><path d="M10.3 3.9 2.5 17.5A2 2 0 0 0 4.2 20.5h15.6a2 2 0 0 0 1.7-3L13.7 3.9a2 2 0 0 0-3.4 0z"/>'),
  play: IC('<path d="M7 4l13 8-13 8z"/>', true),
};

const TABS = [
  ['general', 'General', 'sliders', 'Layout, designs and how the list behaves', 'Settings'],
  ['style', 'Style', 'palette', 'Skins, portrait shapes and the talking indicator'],
  ['colours', 'Colours & Text', 'drop', 'Accent, text, background and how names look'],
  ['size', 'Size & Position', 'move', 'Scale everything and place it on screen'],
  ['roster', 'Roster', 'list', 'What each member shows and in which order'],
  ['activity', 'Activity', 'bolt', 'Activity badges, gun callouts and weapon pictures'],
  ['sound', 'Sound & Motion', 'sound', 'Blips, alert volume and animations'],
  ['profiles', 'Profiles', 'user', 'Save, load and share your look'],
  ['channel', 'Channel', 'radio', 'Lock, join requests, members and recent traffic', 'Radio'],
  ['admin', 'Monitor', 'eye', 'Every live channel and talk statistics'],
];
const OLDTAB = { display: 'general', custom: 'colours' };

const AVSHAPES = [
  ['circle', 'Circle', 'circle(50% at 50% 50%)'],
  ['square', 'Square', 'inset(0 round 16%)'],
  ['octagon', 'Octagon', 'polygon(29.3% 0,70.7% 0,100% 29.3%,100% 70.7%,70.7% 100%,29.3% 100%,0 70.7%,0 29.3%)'],
  ['hexagon', 'Hexagon', 'polygon(50% 0,95% 25%,95% 75%,50% 100%,5% 75%,5% 25%)'],
  ['chamfer', 'Cut corner', 'polygon(0 0,100% 0,100% 72%,72% 100%,0 100%)'],
];
const SHAPES = ['cut', 'twin', 'mirror', 'bevel', 'crest', 'flip', 'step', 'blade', 'notch', 'round'];
const SWATCH = ['#08afa2', '#22d3ee', '#23d18b', '#84cc16', '#facc15', '#e5a50a', '#f97316', '#e5484d', '#f472b6', '#a78bfa', '#6366f1', '#60a5fa', '#f5f5f5', '#9ea5aa'];
const POS_BAR = [['tl', 'Top left', { x: 0.2, y: 0.02 }], ['tc', 'Top centre', null], ['tr', 'Top right', { x: 0.8, y: 0.02 }], ['bc', 'Bottom', { x: 0.5, y: 0.8 }]];
const POS_LIST = [['l', 'Left edge', { x: 0.012, y: 0.34 }], ['r', 'Right edge', null], ['tr', 'Top right', { x: 0.8, y: 0.06 }], ['br', 'Bottom right', { x: 0.8, y: 0.6 }]];

// ── state helpers ──
function markDirty(on = true) { dirty = on; $('#st-dirty').hidden = !on; }
function save() {
  return post('save', S.set).then(() => { S.snap = clone(S.set); markDirty(false); toast('Changes saved'); });
}
function setOpt(k, v) {
  S.set[k] = v;
  applySettings();
  markDirty();
}
function toast(text) {
  const win = panel.querySelector('.st-win');
  const old = win.querySelector('.st-toast');
  if (old) old.remove();
  const t = document.createElement('div');
  t.className = 'st-toast';
  t.innerHTML = NI.check + esc(text);
  win.appendChild(t);
  setTimeout(() => t.remove(), 1800);
}
function resetPositions() {
  S.set.barPos = null;
  S.set.listPos = null;
  applySettings();
  markDirty();
  post('save', { ...S.set, barPos: false, listPos: false }).then(() => { S.snap = clone(S.set); markDirty(false); });
}

// ── component builders (markup from the design system) ──
const opt = (title, desc, ctrl, cls) => `<div class="opt${cls ? ' ' + cls : ''}"><div class="opt-t"><b>${title}</b>${desc ? `<small>${desc}</small>` : ''}</div>${ctrl}</div>`;
const optCol = (title, desc, ctrl, cls) => `<div class="opt col${cls ? ' ' + cls : ''}"><div class="opt-t"><b>${title}</b>${desc ? `<small>${desc}</small>` : ''}</div>${ctrl}</div>`;
const sec = (title, inner, note) => `<section class="sec"><h4>${title}${note ? `<small>${note}</small>` : ''}</h4>${inner}</section>`;
const tg = (k) => `<button class="tg ${S.set[k] ? 'on' : ''}" data-tg="${k}"><i></i></button>`;
const segc = (k, opts) => `<div class="segc">${opts.map(([v, l]) => `<button data-segc="${k}" data-v="${v}" class="${S.set[k] === v ? 'on' : ''}">${l}</button>`).join('')}</div>`;
const pct = (v) => Math.round(v * 100) + '%';
const rng = (k, mn, mx, st, f) => `<div class="rng"><input type="range" data-rng="${k}" data-f="${f}" min="${mn}" max="${mx}" step="${st}" value="${S.set[k]}"><span>${FMT[f](S.set[k])}</span></div>`;
const FMT = { pct, px: (v) => v + 'px', n: (v) => String(v), s: (v) => v + 's' };
const swatches = (k, auto) => {
  const v = (S.set[k] || '').toLowerCase();
  return `<div class="swatches">${auto ? `<button class="swatch auto ${!v ? 'on' : ''}" data-sw="${k}" data-v="">Auto</button>` : ''}
    ${SWATCH.map((c) => `<button class="swatch ${v === c ? 'on' : ''}" data-sw="${k}" data-v="${c}" style="--sw:${c}"></button>`).join('')}
    <input class="input hex" data-hex="${k}" maxlength="7" placeholder="#RRGGBB" value="${esc(v)}"></div>`;
};
const cards = (k, items, cols) => `<div class="cards c${cols}">${items.map(([v, l, pv, sm]) =>
  `<button class="card ${S.set[k] === v ? 'on' : ''}" data-card="${k}" data-v="${v}"><div class="pv">${pv}</div><span>${l}</span>${sm ? `<small>${sm}</small>` : ''}</button>`).join('')}</div>`;
const chipT = (list) => `<div class="chips">${list.map(([k, l, i]) => `<button class="chip ${S.set[k] ? 'on' : ''}" data-chip="${k}">${i ? NI[i] || '' : ''}${l}</button>`).join('')}</div>`;

// ── live previews ──
const ringHex = () => (S.set.ringColor === 'green' ? '#23d18b' : S.set.ringColor === 'custom' ? (S.set.ringCustom || '#23d18b') : (S.set.accentColor || '#08afa2'));
const B = (l, t, w, h, teal, extra) => `<span class="blk${teal ? ' t' : ''}" style="left:${l}px;top:${t}px;width:${w}px;height:${h}px;${extra || ''}"></span>`;
function pvLayout(v) {
  const bar = v !== 'list' ? B(48, 14, 70, 9, true) + B(58, 26, 50, 3, false, 'opacity:.6') : '';
  const list = v !== 'bar' ? B(128, 30, 30, 4, true) + B(128, 38, 30, 4) + B(128, 46, 26, 4) + B(128, 54, 28, 4) : '';
  return `<span class="scr"></span>${bar}${list}`;
}
function pvBar(v) {
  const d = (n, t) => Array.from({ length: n }, (_, i) => `<span class="dot${i < t ? ' t' : ''}"></span>`).join('');
  if (v === 'slim') return `<div class="row1" style="left:12px;top:36px"><span class="dot t"></span><span class="ln" style="width:30px"></span><span class="ln s" style="width:22px"></span>${d(4, 1)}</div>`;
  if (v === 'dock') return `<div class="row1" style="left:22px;top:28px;gap:9px">${['t', '', '', ''].map((t) => `<span style="display:flex;flex-direction:column;align-items:center;gap:4px"><span class="dot ${t}" style="width:16px;height:16px"></span><span class="ln s" style="width:14px"></span></span>`).join('')}</div>`;
  return `<div class="row1" style="left:10px;top:22px"><span class="dot t" style="width:26px;height:26px"></span><span style="display:flex;flex-direction:column;gap:4px"><span class="ln" style="width:44px;background:var(--t)"></span><span class="ln" style="width:56px;height:5px"></span><span class="ln s" style="width:36px"></span></span></div><div class="row1" style="right:10px;top:30px">${d(4, 2)}</div>`;
}
function pvList(v) {
  const rows = (n, fn) => Array.from({ length: n }, (_, i) => fn(i)).join('');
  if (v === 'overlay') return rows(3, (i) => `<div class="row1" style="left:30px;top:${16 + i * 20}px"><span class="dot${i === 0 ? ' t' : ''}" style="width:13px;height:13px"></span><span style="height:11px;width:${48 - i * 8}px;border-radius:3px;background:rgba(0,0,0,.55)"></span></div>`);
  if (v === 'compact') return rows(5, (i) => `<div class="row1" style="left:26px;top:${14 + i * 12}px"><span class="dot${i === 0 ? ' t' : ''}" style="width:7px;height:7px"></span><span class="ln" style="width:${50 - i * 5}px"></span><span class="ln s" style="width:10px"></span></div>`);
  if (v === 'cards') return rows(3, (i) => `<div class="row1" style="left:20px;right:20px;top:${12 + i * 22}px;height:18px;padding:0 5px;border-radius:4px;background:rgba(8,9,10,.6);border-left:2px solid ${i === 0 ? 'var(--t)' : 'rgba(255,255,255,.3)'}"><span class="dot${i === 0 ? ' t' : ''}" style="width:9px;height:9px"></span><span class="ln" style="width:38px"></span></div>`);
  return rows(3, (i) => `<div class="row1" style="left:24px;top:${14 + i * 21}px"><span class="dot${i === 0 ? ' t' : ''}" style="width:13px;height:13px"></span><span style="display:flex;flex-direction:column;gap:3px"><span class="ln" style="width:${52 - i * 6}px"></span><span class="ln s" style="width:28px;background:var(--t)"></span></span></div>`);
}
const pvSkin = (v) => `<div class="mbar ${v}"><span class="pp"></span><span class="tx"><i></i><i></i></span></div>`;
const pvShape = (clip) => `<div class="face" style="--clip:${clip}"><i></i></div>`;
const pvTalk = (v) => `<div class="talk"><span class="ptk"><i></i></span>${v === 'wave' ? '<span class="wv"><b></b><b></b><b></b><b></b><b></b></span>' : v === 'noise' ? '<span class="nz"><b></b><b></b><b></b></span>' : ''}</div>`;

// ── navigation ──
function drawNav() {
  let h = '';
  TABS.forEach(([id, label, icon, , group]) => {
    if (id === 'admin' && !S.isAdmin) return;
    if (group) h += `<div class="grp">${group}</div>`;
    const badge = id === 'channel' && S.reqs.size ? `<em>${S.reqs.size}</em>` : '';
    h += `<button class="nav ${S.tab === id ? 'on' : ''}" data-nav="${id}">${NI[icon]}<span>${label}</span>${badge}</button>`;
  });
  stNav.innerHTML = h;
  stNav.querySelectorAll('[data-nav]').forEach((b) => b.onclick = () => openTab(b.dataset.nav));
}

function openTab(id) {
  S.tab = OLDTAB[id] || id;
  if (S.tab === 'admin') admin('refresh');
  if (S.tab === 'channel') chanOp('info');
  if (S.tab === 'profiles') post('profiles').then((p) => { if (p && typeof p === 'object') { profiles = p; if (S.tab === 'profiles') drawPanel(); } });
  stBody.scrollTop = 0;
  drawPanel();
}

function drawPanel() {
  S.tab = OLDTAB[S.tab] || S.tab || 'general';
  if (S.tab === 'admin' && !S.isAdmin) S.tab = 'general';
  const t = TABS.find((x) => x[0] === S.tab) || TABS[0];
  $('#st-title').textContent = t[1];
  $('#st-desc').textContent = t[3];
  $('#st-edit').innerHTML = NI.move + 'Edit layout';
  $('#st-save').innerHTML = NI.check + 'Save changes';
  drawNav();
  const scroll = stBody.scrollTop;
  if (!S.allow && t[0] !== 'channel' && t[0] !== 'admin') {
    stBody.innerHTML = `<div class="empty" style="margin-top:20px">${NI.lock}<b>Settings are locked</b><span>The server owner turned player settings off.</span></div>`;
    return;
  }
  const fn = { general: tabGeneral, style: tabStyle, colours: tabColours, size: tabSize, roster: tabRoster, activity: tabActivity, sound: tabSound, profiles: tabProfiles, channel: drawChannelBody, admin: drawAdminBody }[t[0]];
  stBody.innerHTML = fn();
  stBody.scrollTop = scroll;
  bindControls();
  if (t[0] === 'channel') bindChannel();
  if (t[0] === 'admin') bindAdmin();
  if (t[0] === 'profiles') bindProfiles();
}

// ── tabs ──
function tabGeneral() {
  const s = S.set;
  return sec('Layout', cards('layout', [['bar', 'Channel bar', pvLayout('bar'), 'Top middle'], ['list', 'Side list', pvLayout('list'), 'Right edge'], ['both', 'Both', pvLayout('both'), 'Bar + list']], 3))
    + sec('Bar design', cards('barStyle', [['full', 'Full', pvBar('full'), 'Speaker, header, strip'], ['slim', 'Slim', pvBar('slim'), 'One line'], ['dock', 'Dock', pvBar('dock'), 'Portraits only']], 3))
    + sec('List design', cards('listStyle', [['roster', 'Roster', pvList('roster')], ['overlay', 'Overlay', pvList('overlay')], ['compact', 'Compact', pvList('compact')], ['cards', 'Cards', pvList('cards')]], 4))
    + sec('Behaviour',
      opt('Talkers slide to the front', 'Whoever talks moves first in the strip and to the top of the list', tg('talkersFirst'))
      + opt('Only show while someone talks', 'The list fades out when the channel is quiet', tg('autoHide'))
      + optCol('Hide after', 'Seconds the list stays after the last transmission', rng('autoHideLinger', 1, 30, 1, 's'), s.autoHide ? '' : 'off')
      + opt('Recent transmissions', 'Show the last speakers in the dropdown and the Channel tab', tg('history'))
      + opt('Join / leave feed', 'Lines under the bar when people join, leave, go down or ping', tg('feed')))
    + sec('Keys',
      opt('Hide or show the list', 'Hold the key', `<kbd>${esc(S.key || 'unbound')}</kbd>`)
      + opt('Expand the full roster', 'Tap the key', `<kbd>${esc(S.key || 'unbound')}</kbd>`)
      + opt('Rebind', 'Settings → Key Bindings → FiveM → Radio list', ''));
}

function tabStyle() {
  const s = S.set;
  return sec('Skin', cards('skin', [['clear', 'Clear', pvSkin('clear'), 'No background'], ['glass', 'Glass', pvSkin('glass'), 'Soft fade'], ['solid', 'Solid', pvSkin('solid'), 'Dark card']], 3))
    + sec('Portrait shape', cards('avatarShape', AVSHAPES.map(([k, l, c]) => [k, l, pvShape(c)]), 5))
    + sec('Portraits',
      opt('Picture source', 'Auto uses Discord, then ped headshots, then initials', segc('avatarSource', [['auto', 'Auto'], ['discord', 'Discord'], ['headshot', 'Ped'], ['initials', 'Initials']]))
      + opt('Animated Discord avatars', 'Play GIF avatars instead of a still frame', tg('animatedAvatars'))
      + opt('Ped headshots', 'Real faces for players near you', tg('headshots')))
    + sec('Talking indicator', cards('talkStyle', [['wave', 'Voice wave', pvTalk('wave')], ['noise', 'Glitch trail', pvTalk('noise')], ['ring', 'Ring only', pvTalk('ring')]], 3)
      + opt('Speaking ring colour', '', segc('ringColor', [['accent', 'Accent'], ['green', 'Discord green'], ['custom', 'Custom']]))
      + (s.ringColor === 'custom' ? opt('Custom ring', '', swatches('ringCustom', false)) : '')
      + opt('Glitch effects', 'Scramble and glitch when the speaker changes', tg('glitch'))
      + opt('H4CK3R header', 'Leet-style channel header like D3DSEC CH4NNEL', tg('leetHeader')))
    + sec('Card corners', `<div class="chips">${SHAPES.map((k) => `<button class="chip ${s.shape === k ? 'on' : ''}" data-shapec="${k}">${k}</button>`).join('')}</div>`, 'Glass and Solid skins');
}

function tabColours() {
  return sec('Accent',
    optCol('Accent colour', 'Auto uses the channel colour, or your job colour on open channels', swatches('accentColor', true))
    + opt('Job theme colours', 'Open channels take your job or gang colour', tg('jobTheme')))
    + sec('Text', optCol('Text colour', '', swatches('textColor', true)) + optCol('Text shadow', 'Keeps names readable over bright scenes', rng('shadow', 0, 1.5, 0.05, 'pct')))
    + sec('Background', optCol('Background tint', 'Used by Glass, Solid and Cards', swatches('bgColor', true)) + optCol('Background strength', '', rng('bgOpacity', 0, 1.5, 0.05, 'pct')))
    + sec('Names',
      opt('Font', '', segc('nameFont', [['lexend', 'Clean'], ['mono', 'Mono'], ['pixel', 'Pixel']]))
      + opt('Show names as', '', segc('nameMode', [['full', 'Full'], ['first', 'First'], ['initials', 'Initials'], ['callsign', 'Callsign']]))
      + opt('Uppercase names', '', tg('namesUpper'))
      + optCol('Text size', '', rng('fontScale', 0.8, 1.4, 0.05, 'pct'))
      + optCol('Longest name', 'Longer names end in …', rng('nameMax', 8, 32, 1, 'n')));
}

function tabSize() {
  return sec('Scale',
    `<div class="two">${optCol('Bar size', '', rng('scale', 0.6, 1.6, 0.05, 'pct'))}${optCol('List size', '', rng('listScale', 0.6, 1.6, 0.05, 'pct'))}
    ${optCol('Portrait size', '', rng('portraitScale', 0.7, 1.5, 0.05, 'pct'))}${optCol('List width', '', rng('listWidth', 220, 420, 10, 'px'))}
    ${optCol('Opacity', '', rng('opacity', 0.4, 1, 0.05, 'pct'))}${optCol('Portraits in the bar', '', rng('barTiles', 3, 16, 1, 'n'))}
    ${optCol('Rows in the list', '', rng('listRows', 4, 30, 1, 'n'))}</div>`)
    + sec('Position',
      optCol('Bar', 'Quick spots', `<div class="chips">${POS_BAR.map(([k, l]) => `<button class="chip" data-pb="${k}">${l}</button>`).join('')}</div>`)
      + optCol('List', 'Quick spots', `<div class="chips">${POS_LIST.map(([k, l]) => `<button class="chip" data-pl="${k}">${l}</button>`).join('')}</div>`)
      + opt('Drag it yourself', 'Move both, scroll to resize each one', `<button class="btn-line" data-act="move">${NI.move}Edit layout</button>`)
      + opt('Snap to guides', 'Snap to the screen centre and edges while dragging', tg('snap'))
      + opt('Reset positions', 'Back to the default spots', `<button class="btn-line" data-act="resetpos">${NI.reset}Reset</button>`));
}

function tabRoster() {
  const v = cur();
  const hidden = v ? [...v.members.keys()].filter((id) => S.hiddenIds.has(id)).length : 0;
  return sec('Order',
    opt('Sort members by', 'Talkers still go first when that is on', segc('sortMode', [['join', 'Joined'], ['name', 'Name'], ['callsign', 'Callsign'], ['distance', 'Distance']]))
    + opt('Your own row', '', segc('selfMode', [['first', 'First'], ['order', 'In order'], ['hide', 'Hidden']])))
    + sec('On each member', chipT([['showServerId', 'Server ID', 'list'], ['showCallsign', 'Callsign', 'radio'], ['showJob', 'Job tag', 'people'], ['showTags', 'Boss tag', 'tag'], ['showDistance', 'Distance', 'move']]))
    + sec('On the bar', chipT([['showHeader', 'Channel header'], ['showFreq', 'Frequency'], ['showTimer', 'Talk timer'], ['showHint', 'Key hint'], ['showMeta', 'Info line'], ['showCount', 'Member count']]))
    + sec('Hidden players', opt(`${hidden} hidden on this channel`, 'Hide or mute people from the Channel tab', `<button class="btn-line" data-act="tochannel">${NI.people}Open Channel</button>`));
}

function tabActivity() {
  const offA = S.canAct ? '' : 'off', offS = S.canShoot ? '' : 'off';
  return sec('Activity',
    opt('Activity badges', 'Driving, flying, swimming, eating… on every portrait', tg('showActivity'), offA)
    + opt('Activity labels', '“DRIVING · Sultan” next to the badge', tg('activityLabels'), offA), S.canAct ? '' : 'Turned off by the server')
    + sec('Shooting',
      opt('Gun callouts', 'Weapon picture with recoil and muzzle flash when someone fires', tg('showShots'), offS)
      + opt('Shots in the feed', '“WRENCH FIRING CARBINE RIFLE”', tg('shotFeed'), offS)
      + opt('Weapon pictures', 'Your inventory images, or clean silhouettes', segc('weaponStyle', [['image', 'Inventory'], ['silhouette', 'Silhouette']]), offS), S.canShoot ? '' : 'Turned off by the server');
}

function tabSound() {
  return sec('Animations', opt('Motion', 'Reduced keeps the rings still; Off stops every animation', segc('motion', [['full', 'Full'], ['reduced', 'Reduced'], ['off', 'Off']])))
    + sec('Sounds',
      opt('Join / leave blips', '', tg('sounds'))
      + opt('Blip sound', '', segc('soundPack', [['soft', 'Soft'], ['radio', 'Radio'], ['hacker', 'Hacker'], ['off', 'Off']]))
      + optCol('Blip volume', '', `<div class="acts" style="flex-wrap:nowrap">${rng('volume', 0, 1, 0.05, 'pct')}<button class="btn-line sm" data-act="testblip">${NI.play}Test</button></div>`)
      + optCol('Panic and ping volume', '', `<div class="acts" style="flex-wrap:nowrap">${rng('alertVolume', 0, 1, 0.05, 'pct')}<button class="btn-line sm" data-act="testalarm">${NI.play}Test</button></div>`));
}

function tabProfiles() {
  return sec('Saved looks', [1, 2, 3].map((n) => {
    const p = profiles[String(n)];
    return `<div class="lrow"><span class="av">${n}</span><div class="rt"><b>${p ? esc(p.name) : 'Empty slot'}</b><span>${p ? 'Saved look' : 'Save your current look here'}</span></div>
      <input class="input" data-pname="${n}" maxlength="20" placeholder="Name" value="${p ? esc(p.name) : ''}" style="width:130px">
      <button class="btn-line sm" data-psave="${n}">Save</button>${p ? `<button class="btn-teal sm" data-pload="${n}">Load</button><button class="btn-red sm" data-pdel="${n}">Delete</button>` : ''}</div>`;
  }).join(''))
    + sec('Share a look', `<p class="desc">Export your look as a code friends can import. Positions stay yours.</p>
      <div class="acts"><button class="btn-line" id="c-export">Export code</button><button class="btn-teal" id="c-import">Import code</button></div>
      <textarea class="input" id="c-code" rows="3" placeholder="Paste a look code here, then Import" spellcheck="false" style="margin-top:10px"></textarea>`)
    + sec('Reset', opt('Reset everything', 'All settings back to the server defaults', `<button class="btn-red" data-act="resetall">${NI.reset}Reset to default</button>`));
}

// ── wiring for every settings control ──
function bindControls() {
  const body = stBody;
  body.querySelectorAll('[data-tg]').forEach((b) => b.onclick = () => { setOpt(b.dataset.tg, !S.set[b.dataset.tg]); drawPanel(); });
  body.querySelectorAll('[data-chip]').forEach((b) => b.onclick = () => { setOpt(b.dataset.chip, !S.set[b.dataset.chip]); b.classList.toggle('on', !!S.set[b.dataset.chip]); });
  body.querySelectorAll('[data-segc]').forEach((b) => b.onclick = () => { setOpt(b.dataset.segc, b.dataset.v); drawPanel(); });
  body.querySelectorAll('[data-card]').forEach((b) => b.onclick = () => { setOpt(b.dataset.card, b.dataset.v); drawPanel(); });
  body.querySelectorAll('[data-shapec]').forEach((b) => b.onclick = () => { setOpt('shape', b.dataset.shapec); drawPanel(); });
  body.querySelectorAll('[data-sw]').forEach((b) => b.onclick = () => { setOpt(b.dataset.sw, b.dataset.v); drawPanel(); });
  body.querySelectorAll('[data-hex]').forEach((i) => i.onchange = () => {
    const v = i.value.trim().toLowerCase();
    if (v === '' || /^#[\da-f]{6}$/.test(v)) { setOpt(i.dataset.hex, v); drawPanel(); } else i.classList.add('bad');
  });
  body.querySelectorAll('[data-rng]').forEach((r) => {
    const paint = () => r.style.setProperty('--p', ((r.value - r.min) / (r.max - r.min)) * 100 + '%');
    paint();
    r.oninput = () => { paint(); const v = Number(r.value); r.nextElementSibling.textContent = FMT[r.dataset.f](v); setOpt(r.dataset.rng, v); };
  });
  body.querySelectorAll('[data-pb]').forEach((b) => b.onclick = () => { const p = POS_BAR.find((x) => x[0] === b.dataset.pb); setOpt('barPos', p[2]); });
  body.querySelectorAll('[data-pl]').forEach((b) => b.onclick = () => { const p = POS_LIST.find((x) => x[0] === b.dataset.pl); setOpt('listPos', p[2]); });
  body.querySelectorAll('[data-act]').forEach((b) => b.onclick = () => ACTIONS[b.dataset.act] && ACTIONS[b.dataset.act]());
}

const ACTIONS = {
  move: () => startMove(),
  resetpos: () => resetPositions(),
  tochannel: () => openTab('channel'),
  testblip: () => { const was = S.set.sounds; S.set.sounds = true; blip([660, 990]); S.set.sounds = was; },
  testalarm: () => alarm(),
  resetall: () => confirmBox('Reset everything?', 'Every radio list setting goes back to the server defaults. Your saved profiles stay.', 'Reset', () =>
    post('reset').then((s) => { if (s) { S.set = { ...DEF, ...s }; S.snap = clone(S.set); markDirty(false); applySettings(); drawPanel(); toast('Back to defaults'); } }), true),
};

function bindProfiles() {
  stBody.querySelectorAll('[data-psave]').forEach((b) => b.onclick = () => {
    const n = b.dataset.psave;
    post('profile', { op: 'save', slot: Number(n), name: stBody.querySelector(`[data-pname="${n}"]`).value || 'Profile ' + n }).then((p) => { if (p) profiles = p; drawPanel(); toast('Look saved to slot ' + n); });
  });
  stBody.querySelectorAll('[data-pload]').forEach((b) => b.onclick = () => post('profile', { op: 'load', slot: Number(b.dataset.pload) }).then((p) => { if (p) profiles = p; toast('Look loaded'); }));
  stBody.querySelectorAll('[data-pdel]').forEach((b) => b.onclick = () => post('profile', { op: 'delete', slot: Number(b.dataset.pdel) }).then((p) => { if (p) profiles = p; drawPanel(); }));
  $('#c-export').onclick = () => {
    const out = { ...S.set };
    delete out.barPos; delete out.listPos;
    const ta = $('#c-code');
    ta.value = JSON.stringify(out);
    ta.select();
    try { document.execCommand('copy'); } catch (e) { /* selected is enough */ }
    toast('Code copied');
  };
  $('#c-import').onclick = () => post('import', { code: $('#c-code').value }).then((r) => { if (!r || !r.ok) $('#c-code').classList.add('bad'); else toast('Look imported'); });
}

// ── confirm modal ──
function confirmBox(title, text, okLabel, onOk, danger, extra) {
  stModal.hidden = false;
  stModal.innerHTML = `<div class="box"><div class="mb"><span class="warn">${NI.warn}</span><div><h4>${esc(title)}</h4><p>${esc(text)}</p></div></div>
    <div class="mf">${extra ? `<button class="btn-line" data-m="extra">${esc(extra[0])}</button>` : ''}<button class="btn-line" data-m="no">Keep editing</button><button class="${danger ? 'btn-red' : 'btn-teal'}" data-m="ok">${esc(okLabel)}</button></div></div>`;
  const close = () => { stModal.hidden = true; stModal.innerHTML = ''; };
  stModal.querySelector('[data-m="no"]').onclick = close;
  stModal.querySelector('[data-m="ok"]').onclick = () => { close(); onOk(); };
  const ex = stModal.querySelector('[data-m="extra"]');
  if (ex) ex.onclick = () => { close(); extra[1](); };
}

// ── channel tab: owner lock, requests, hide / mute, boss tags, history ──
function chanOp(op, data) { post('chan', { op, ...(data || {}) }); }
function drawChannel() { if (S.panel && S.tab === 'channel') drawPanel(); }

function avHtml(m) {
  const img = picOf(m);
  return `<span class="av">${img ? `<img alt="" src="${esc(img)}">` : esc(initials(m.name))}</span>`;
}

function drawChannelBody() {
  const v = cur();
  if (!v || v.key === 'preview' || v.watch) return `<div class="empty" style="margin-top:20px">${NI.radio}<b>You are not on a radio channel</b><span>Tune your radio to a channel and its members, lock and traffic show up here.</span></div>`;
  const c = S.chan && S.chan.key === v.key ? S.chan : null;
  const owner = c && c.isOwner;
  const lock = (c && c.lock) || v.meta.lock || false;
  const canLock = S.features.locks && owner && (!c || c.lockable !== false);
  const viewer = S.viewer || {};
  const members = [...v.members.values()].sort((a, b) => v.order.get(a.id) - v.order.get(b.id));
  const reqs = [...S.reqs.entries()];
  const hist = (S.history.get(v.key) || []).slice(-10).reverse();

  return `<div class="stats">
      <div class="stat"><span class="stile">${NI.radio}</span><div><span>${esc(v.meta.label)}</span><b>${esc(v.meta.freq || v.key)}</b></div></div>
      <div class="stat"><span class="stile">${NI.people}</span><div><span>On channel</span><b>${total(v)}</b></div></div>
      <div class="stat"><span class="stile">${NI.lock}</span><div><span>Owner · ${esc((c && c.ownerName) || '—')}</span><b>${lock === 'password' ? 'Password' : lock ? 'Locked' : 'Open'}</b></div></div>
    </div>`
    + (canLock ? sec('Lock', opt('Who can join', 'Approve sends you a request each time someone tunes in', `<div class="segc">${[['off', 'Open'], ['approve', 'Approve joins'], ['password', 'Password']].map(([m, l]) => `<button data-lock="${m}" class="${(lock || 'off') === m ? 'on' : ''}">${l}</button>`).join('')}</div>`)
      + opt('Password', 'Players join with /radiopass', `<div class="acts"><input class="input" id="ch-pw" type="password" maxlength="24" placeholder="New password" style="width:150px"><button class="btn-teal sm" data-lock="password">Set</button></div>`)) : '')
    + (owner && reqs.length ? sec('Join requests', reqs.map(([id, r]) => `<div class="lrow req"><span class="av">${esc(initials(r.name))}</span><div class="rt"><b>${esc(r.name)}</b><span>#${id} · expires in ${Math.max(0, Math.ceil((r.until - now()) / 1000))}s</span></div>
        <button class="btn-teal sm" data-acc="${id}">Accept</button><button class="btn-red sm" data-den="${id}">Deny</button></div>`).join('')) : '')
    + sec('Members', members.map((m) => memberRow(m, owner, lock, viewer)).join(''), `${members.length}`)
    + (S.set.history ? sec('Recent transmissions', hist.length ? `<table class="tbl"><tr><th>Speaker</th><th class="n">Length</th><th class="n">When</th></tr>${hist.map((t) => `<tr><td><b>${esc(t.name)}</b></td><td class="n">${clock(t.dur)}</td><td class="n">${ago(now() - t.at)} ago</td></tr>`).join('')}</table>` : `<div class="empty">${NI.sound}<b>Quiet so far</b><span>Transmissions show up here as people talk.</span></div>`) : '');
}

function memberRow(m, owner, lock, viewer) {
  const me = m.id === S.me;
  const canTag = S.features.tags && (viewer.admin || (viewer.tagger && m.job && m.job === viewer.job));
  const presets = arr(viewer.presets);
  const sub = [m.cs, '#' + m.id, m.act && m.act !== 'idle' ? actLabel(m) : null].filter(Boolean).join(' · ');
  let h = `<div class="lrow">${avHtml(m)}<div class="rt"><b>${esc(m.name)}${me ? ' <span class="tagp live">You</span>' : ''}${m.btag ? ` <span class="tagp amber">${esc(m.btag)}</span>` : ''}</b><span>${esc(sub)}</span></div>
    <div class="acts">
      ${canTag ? `<button class="ibtn" title="Tag" data-tagopen="${m.id}">${NI.tag}</button>` : ''}
      ${!me ? `<button class="ibtn amber ${S.hiddenIds.has(m.id) ? 'on' : ''}" title="Hide from my list" data-hide="${m.id}">${NI.hide}</button>` : ''}
      ${!me && (viewer.source || 'pma') === 'pma' ? `<button class="ibtn ${S.muted.has(m.id) ? 'on' : ''}" title="Mute on my radio" data-mute="${m.id}">${NI.mute}</button>` : ''}
      ${!me && owner && (lock || viewer.admin) ? `<button class="ibtn" title="Remove from channel" data-kick="${m.id}">${NI.kick}</button>` : ''}
    </div></div>`;
  if (S.tagOpen === m.id && canTag) {
    h += `<div class="tagbox">${presets.map((p) => `<button class="chip" data-preset="${esc(p[0])}" data-icon="${esc(p[1])}">${TAGI[p[1]] ? TAGI[p[1]].replace('<svg', '<svg class="ic"') : ''}${esc(p[0])}</button>`).join('')}
      <input class="input" id="tag-text" maxlength="12" placeholder="Custom tag" value="${esc(m.btag || '')}" style="width:120px">
      <select id="tag-icon">${Object.keys(TAGI).map((k) => `<option value="${k}" ${m.bicon === k ? 'selected' : ''}>${k}</option>`).join('')}</select>
      <button class="btn-teal sm" id="tag-save">Save</button>${m.btag ? '<button class="btn-red sm" id="tag-clear">Clear</button>' : ''}</div>`;
  }
  return h;
}

function bindChannel() {
  const b = stBody;
  b.querySelectorAll('[data-lock]').forEach((x) => x.onclick = () => chanOp('lock', { mode: x.dataset.lock, pass: ($('#ch-pw') || {}).value || '' }));
  b.querySelectorAll('[data-acc]').forEach((x) => x.onclick = () => { S.reqs.delete(Number(x.dataset.acc)); chanOp('accept', { id: Number(x.dataset.acc) }); drawReqs(); drawPanel(); });
  b.querySelectorAll('[data-den]').forEach((x) => x.onclick = () => { S.reqs.delete(Number(x.dataset.den)); chanOp('deny', { id: Number(x.dataset.den) }); drawReqs(); drawPanel(); });
  b.querySelectorAll('[data-hide]').forEach((x) => x.onclick = () => { const id = Number(x.dataset.hide); if (S.hiddenIds.has(id)) S.hiddenIds.delete(id); else S.hiddenIds.add(id); render(); drawPanel(); });
  b.querySelectorAll('[data-mute]').forEach((x) => x.onclick = () => { const id = Number(x.dataset.mute); const on = !S.muted.has(id); if (on) S.muted.add(id); else S.muted.delete(id); post('mute', { id, on }); drawPanel(); });
  b.querySelectorAll('[data-kick]').forEach((x) => x.onclick = () => chanOp('kick', { id: Number(x.dataset.kick) }));
  b.querySelectorAll('[data-tagopen]').forEach((x) => x.onclick = () => { const id = Number(x.dataset.tagopen); S.tagOpen = S.tagOpen === id ? null : id; drawPanel(); });
  b.querySelectorAll('[data-preset]').forEach((x) => x.onclick = () => { post('tag', { id: S.tagOpen, text: x.dataset.preset, icon: x.dataset.icon }); S.tagOpen = null; });
  const ts = $('#tag-save');
  if (ts) ts.onclick = () => { post('tag', { id: S.tagOpen, text: $('#tag-text').value, icon: $('#tag-icon').value }); S.tagOpen = null; };
  const tc = $('#tag-clear');
  if (tc) tc.onclick = () => { post('tag', { id: S.tagOpen, text: '' }); S.tagOpen = null; };
}

// ── monitor tab (admins) ──
function admin(op, data) { post('admin', { op, ...(data || {}) }); }
function drawAdmin() { if (S.panel && S.tab === 'admin') drawPanel(); }

function drawAdminBody() {
  const chans = S.admin || [];
  const q = S.admFilter.toLowerCase();
  const players = chans.reduce((n, c) => n + (c.count || 0), 0);
  const match = (c) => !q || [c.label, c.short, c.key].concat(arr(c.members).map((m) => m.name + ' ' + m.id + ' ' + (m.cs || ''))).join(' ').toLowerCase().includes(q);
  const st = S.stats;
  const top = st ? arr(st.players) : [];
  const max = Math.max(1, ...top.map((p) => p.talk));
  const fmt = (sec2) => sec2 >= 3600 ? `${Math.floor(sec2 / 3600)}h ${Math.floor(sec2 % 3600 / 60)}m` : `${Math.floor(sec2 / 60)}m ${sec2 % 60}s`;
  return `<div class="stats">
      <div class="stat"><span class="stile">${NI.radio}</span><div><span>Live channels</span><b>${chans.length}</b></div></div>
      <div class="stat"><span class="stile">${NI.people}</span><div><span>On the radio</span><b>${players}</b></div></div>
      <div class="stat"><span class="stile">${NI.eye}</span><div><span>Monitoring</span><b>${S.watching ? esc(S.watching) : '—'}</b></div></div>
    </div>`
    + sec('Channels', `<div class="acts" style="margin-bottom:10px;flex-wrap:nowrap"><input class="input" id="adm-q" placeholder="Search channel, player, ID or callsign" value="${esc(S.admFilter)}" style="flex:1"><button class="btn-line" data-adm="refresh">${NI.ref}Refresh</button></div>
      ${chans.filter(match).map(chanCard).join('') || `<div class="empty">${NI.radio}<b>Nobody is on the radio</b><span>Live channels show up here.</span></div>`}`)
    + (top.length ? sec('Talk time · this session', `<table class="tbl"><tr><th>Player</th><th style="width:34%"></th><th class="n">Talk</th><th class="n">TX</th></tr>
      ${top.slice(0, 10).map((p) => `<tr class="${p.online ? '' : 'offl'}"><td><b>${esc(p.name)}</b>${p.id ? ` · #${p.id}` : ''}</td><td><div class="meter" style="width:${Math.round(p.talk / max * 100)}%"></div></td><td class="n">${fmt(p.talk)}</td><td class="n">${p.tx}</td></tr>`).join('')}</table>
      ${arr(st.channels).length ? `<table class="tbl" style="margin-top:14px"><tr><th>Channel</th><th class="n">Talk</th><th class="n">TX</th></tr>${arr(st.channels).slice(0, 6).map((c) => `<tr><td><b>${esc(c.label)}</b> · ${esc(c.key)}</td><td class="n">${fmt(c.talk)}</td><td class="n">${c.tx}</td></tr>`).join('')}</table>` : ''}`) : '');
}

function chanCard(c) {
  const open = S.admOpen.has(c.key);
  const watched = S.watching === c.key;
  return `<div class="chc${watched ? ' watched' : ''}" data-key="${esc(c.key)}" style="--cc:${esc(c.color || '#08afa2')}">
    <div class="chc-h"><div class="t"><b>${esc(c.label)}</b><small>${esc(c.freq)} · ${esc(header(c))}${c.hidden ? ' · roster hidden' : ''}${c.custom ? ' · renamed' : ''}</small></div>
      <span class="tagp ${c.count ? 'live' : 'off'}">${c.count} on</span>
      <button class="btn-line sm ${watched ? 'on' : ''}" data-watch="${esc(c.key)}">${NI.eye}${watched ? 'Stop' : 'Monitor'}</button></div>
    ${open ? `<div class="chc-b">${arr(c.members).map((m) => `<div class="lrow"><span class="av">${esc(initials(m.name))}</span><div class="rt"><b>${esc(m.name)}</b><span>${[m.cs, '#' + m.id].filter(Boolean).join(' · ')}</span></div>
        <div class="acts"><input class="input" type="number" min="0.01" step="0.01" placeholder="Channel" style="width:90px"><button class="btn-line sm" data-move="${m.id}">Move</button><button class="btn-red sm" data-kickadm="${m.id}">Kick</button></div></div>`).join('')}
      <div class="acts" style="margin-top:8px;flex-wrap:nowrap"><input class="input" maxlength="24" placeholder="Rename channel" value="${c.custom ? esc(c.label) : ''}" style="flex:1"><button class="btn-teal sm" data-rename="${esc(c.key)}">Rename</button>${c.custom ? `<button class="btn-line sm" data-unname="${esc(c.key)}">Reset</button>` : ''}</div></div>` : ''}
  </div>`;
}

function bindAdmin() {
  const b = stBody;
  const qi = $('#adm-q');
  if (qi) qi.oninput = () => { S.admFilter = qi.value; const pos = qi.selectionStart; drawPanel(); const n = $('#adm-q'); n.focus(); n.setSelectionRange(pos, pos); };
  b.querySelectorAll('[data-adm="refresh"]').forEach((x) => x.onclick = () => admin('refresh'));
  b.querySelectorAll('.chc-h').forEach((h) => h.onclick = (e) => {
    if (e.target.closest('button')) return;
    const key = h.parentElement.dataset.key;
    if (S.admOpen.has(key)) S.admOpen.delete(key); else S.admOpen.add(key);
    drawPanel();
  });
  b.querySelectorAll('[data-watch]').forEach((x) => x.onclick = () => admin('watch', { key: S.watching === x.dataset.watch ? false : x.dataset.watch }));
  b.querySelectorAll('[data-rename]').forEach((x) => x.onclick = () => admin('rename', { key: x.dataset.rename, name: x.previousElementSibling.value }));
  b.querySelectorAll('[data-unname]').forEach((x) => x.onclick = () => admin('rename', { key: x.dataset.unname, name: '' }));
  b.querySelectorAll('[data-kickadm]').forEach((x) => x.onclick = () => admin('kick', { id: Number(x.dataset.kickadm) }));
  b.querySelectorAll('[data-move]').forEach((x) => x.onclick = () => { const ch = Number(x.previousElementSibling.value); if (ch > 0) admin('move', { id: Number(x.dataset.move), ch }); });
}

// ── edit mode: drag, scroll to resize, snap guides ────────────────
const guideV = $('#guide-v'), guideH = $('#guide-h');

function editTags() {
  $('#bar-tag').textContent = `BAR · ${Math.round(S.set.scale * 100)}%`;
  $('#list-tag').textContent = `LIST · ${Math.round(S.set.listScale * 100)}%`;
  $('#mover-snap').textContent = `Snap: ${S.set.snap ? 'on' : 'off'}`;
}

function startMove() {
  S.moving = true;
  panel.hidden = true;
  $('#mover').hidden = false;
  hud.classList.add('moving');
  editTags();
  applyHud();
}
function endMove() {
  S.moving = false;
  hud.classList.remove('moving');
  $('#mover').hidden = true;
  guideV.classList.remove('on');
  guideH.classList.remove('on');
  panel.hidden = false;
  markDirty();
  render();
  drawPanel();
}
$('#mover-done').onclick = endMove;
$('#mover-snap').onclick = () => { S.set.snap = !S.set.snap; editTags(); markDirty(); };
$('#mover-reset').onclick = () => { S.set.scale = 1; S.set.listScale = 1; resetPositions(); editTags(); };

const SNAP = 12, EDGE = 16;
function guide(el, axis, px) {
  if (px == null) { el.classList.remove('on'); return; }
  el.classList.add('on');
  el.style[axis === 'v' ? 'left' : 'top'] = px + 'px';
}

function draggable(node, onMove) {
  let start = null;
  node.addEventListener('pointerdown', (e) => {
    if (!S.moving) return;
    start = { x: e.clientX, y: e.clientY, r: node.getBoundingClientRect() };
    node.classList.add('drag');
    node.setPointerCapture(e.pointerId);
  });
  node.addEventListener('pointermove', (e) => {
    if (!start) return;
    onMove(start.r, e.clientX - start.x, e.clientY - start.y);
  });
  const end = () => { start = null; node.classList.remove('drag'); guide(guideV, 'v'); guide(guideH, 'h'); };
  node.addEventListener('pointerup', end);
  node.addEventListener('pointercancel', end);
}

draggable(bar, (r, dx, dy) => {
  const W = innerWidth, Hh = innerHeight;
  let cx = clamp(r.left + r.width / 2 + dx, r.width / 2, W - r.width / 2);
  let top = clamp(r.top + dy, 0, Hh - r.height);
  let gv = null, gh = null;
  if (S.set.snap) {
    if (Math.abs(cx - W / 2) < SNAP) { cx = W / 2; gv = W / 2; }
    if (Math.abs(top - EDGE) < SNAP) { top = EDGE; gh = EDGE; }
    if (Math.abs(top + r.height - (Hh - EDGE)) < SNAP) { top = Hh - EDGE - r.height; gh = Hh - EDGE; }
    if (Math.abs(top + r.height / 2 - Hh / 2) < SNAP) { top = Hh / 2 - r.height / 2; gh = Hh / 2; }
  }
  guide(guideV, 'v', gv);
  guide(guideH, 'h', gh);
  S.set.barPos = { x: +(cx / W).toFixed(4), y: +(top / Hh).toFixed(4) };
  bar.style.setProperty('--bx', S.set.barPos.x);
  bar.style.setProperty('--by', S.set.barPos.y);
});

draggable(list, (r, dx, dy) => {
  const W = innerWidth, Hh = innerHeight;
  let x = clamp(r.left + dx, 0, W - r.width);
  let y = clamp(r.top + dy, 0, Hh - r.height);
  let gv = null, gh = null;
  if (S.set.snap) {
    if (Math.abs(x - EDGE) < SNAP) { x = EDGE; gv = EDGE; }
    if (Math.abs(x + r.width - (W - EDGE)) < SNAP) { x = W - EDGE - r.width; gv = W - EDGE; }
    if (Math.abs(x + r.width / 2 - W / 2) < SNAP) { x = W / 2 - r.width / 2; gv = W / 2; }
    if (Math.abs(y - EDGE) < SNAP) { y = EDGE; gh = EDGE; }
    if (Math.abs(y + r.height / 2 - Hh / 2) < SNAP) { y = Hh / 2 - r.height / 2; gh = Hh / 2; }
    if (Math.abs(y + r.height - (Hh - EDGE)) < SNAP) { y = Hh - EDGE - r.height; gh = Hh - EDGE; }
  }
  guide(guideV, 'v', gv);
  guide(guideH, 'h', gh);
  S.set.listPos = { x: +(x / W).toFixed(4), y: +(y / Hh).toFixed(4) };
  list.classList.add('free');
  list.style.setProperty('--lx', S.set.listPos.x);
  list.style.setProperty('--ly', S.set.listPos.y);
});

function wheelScale(node, key) {
  node.addEventListener('wheel', (e) => {
    if (!S.moving) return;
    e.preventDefault();
    S.set[key] = +clamp(S.set[key] + (e.deltaY < 0 ? 0.05 : -0.05), 0.6, 1.6).toFixed(2);
    if (key === 'scale') bar.style.setProperty('--s', S.set.scale); else list.style.setProperty('--ls', S.set.listScale);
    editTags();
  }, { passive: false });
}
wheelScale(bar, 'scale');
wheelScale(list, 'listScale');

function closePanel(force) {
  if (dirty && !force) {
    confirmBox('Save your changes?', 'You changed how your radio list looks. Save them, or close and go back to how it was.', 'Save and close',
      () => save().then(() => closePanel(true)), false, ['Discard', () => { S.set = clone(S.snap || S.set); applySettings(); markDirty(false); closePanel(true); }]);
    return;
  }
  if (S.moving) endMove();
  markDirty(false);
  S.panel = false;
  stModal.hidden = true;
  panel.hidden = true;
  stopPreview();
  render();
  post('close');
}
$('#st-close').onclick = () => closePanel();
$('#st-save').onclick = () => save();
$('#st-edit').onclick = () => startMove();
window.addEventListener('keydown', (e) => {
  if (e.key !== 'Escape') return;
  if (!stModal.hidden) { stModal.hidden = true; stModal.innerHTML = ''; return; }
  if (S.moving) endMove();
  else if (S.panel) closePanel();
});

// ═══════════════════════════════════════════════════════════════════
// Demo: runs in a browser (no FiveM) and as the in-game preview
// ═══════════════════════════════════════════════════════════════════
function fakePfp(seed, animated) {
  const h1 = (seed * 67) % 360, h2 = (h1 + 50) % 360;
  const spin = animated ? `<animateTransform attributeName="gradientTransform" type="rotate" from="0 .5 .5" to="360 .5 .5" dur="3s" repeatCount="indefinite"/>` : '';
  const svg = `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64"><defs><linearGradient id="g" x1="0" y1="0" x2="1" y2="1">${spin}<stop offset="0" stop-color="hsl(${h1},70%,55%)"/><stop offset="1" stop-color="hsl(${h2},75%,30%)"/></linearGradient></defs><rect width="64" height="64" fill="url(#g)"/><circle cx="32" cy="25" r="11" fill="rgba(255,255,255,.85)"/><path d="M12 64c2-14 10-21 20-21s18 7 20 21z" fill="rgba(255,255,255,.85)"/></svg>`;
  return 'data:image/svg+xml;utf8,' + encodeURIComponent(svg);
}

const Demo = {
  people: [
    { id: 12, name: 'Horatio Carlin', tag: 'DEDSEC', color: '#08afa2', act: 'car', actx: 'Sultan', spd: 85, job: 'police' },
    { id: 7, name: 'Wrench', cs: 'W-01', tag: 'DEDSEC', color: '#08afa2', act: 'run', btag: 'K9', bicon: 'dog', bcolor: '#3b82f6', job: 'police' },
    { id: 31, name: 'Sitara Dhawan', tag: 'DEDSEC', color: '#08afa2', act: 'heli', actx: 'Maverick', actp: true, btag: 'AIR-1', bicon: 'heli', bcolor: '#3b82f6', job: 'police' },
    { id: 4, name: 'Josh Sauchak', act: 'phone' },
    { id: 22, name: 'Marcus Holloway', cs: 'RTN-1', act: 'walk' },
    { id: 45, name: 'Ray Kenney', tag: 'LSPD', color: '#3b82f6', act: 'emerg', actx: 'Police Cruiser', spd: 110, sir: 3, btag: 'SUPERVISOR', bicon: 'star', bcolor: '#3b82f6', job: 'police' },
    { id: 51, name: 'Amy Walsh', cs: '2-L-04', tag: 'EMS', color: '#e5484d', act: 'drink' },
  ],
  guns: [['WEAPON_CARBINERIFLE', 'Carbine Rifle', 'rifle'], ['WEAPON_PISTOL', 'Pistol', 'pistol'], ['WEAPON_SMG', 'SMG', 'smg'], ['WEAPON_PUMPSHOTGUN', 'Pump Shotgun', 'shotgun'], ['WEAPON_HEAVYSNIPER', 'Heavy Sniper', 'sniper'], ['WEAPON_GRENADE', 'Grenade', 'throw']],
  acts: ['walk', 'run', 'sprint', 'swim', 'car', 'moto', 'boat', 'heli', 'plane', 'eat', 'drink', 'phone', 'aim', 'idle', 'cycle', 'dive', 'parachute'],
  timer: null,
  init() {
    this.people.forEach((p, i) => {
      if (i % 3 !== 2) { p.dav = fakePfp(p.id, false); if (i % 2 === 0) p.dava = fakePfp(p.id, true); }
    });
  },
  stop() { clearTimeout(this.timer); this.timer = null; },
  loop(v, key, quiet) {
    this.stop();
    const tick = () => {
      const ids = [...v.members.keys()];
      if (!ids.length) return;
      const r = Math.random();
      const pick = () => ids[(Math.random() * ids.length) | 0];
      if (r < 0.35 && v.talk.size < 3) setTalk(v, pick(), true);
      else if (r < 0.6 && v.talk.size) setTalk(v, [...v.talk.keys()][(Math.random() * v.talk.size) | 0], false);
      else if (r < 0.8) { const g = this.guns[(Math.random() * this.guns.length) | 0]; H.shot({ key, id: pick(), w: g[0], label: g[1], class: g[2], n: 1 + ((Math.random() * 4) | 0) }); }
      else { const a = this.acts[(Math.random() * this.acts.length) | 0]; setAct(v, pick(), a, ({ car: 'Sultan', moto: 'Bati 801', boat: 'Speeder', heli: 'Maverick', plane: 'Luxor', cycle: 'BMX' })[a]); }
      if (!quiet) poke();
      render();
      this.timer = setTimeout(tick, 700 + Math.random() * 1200);
    };
    this.timer = setTimeout(tick, 600);
  },
  post(name, data) {
    if (name === 'save') return S.set;
    if (name === 'profiles') return Demo.prof || {};
    if (name === 'profile') { Demo.prof = Demo.prof || {}; if (data.op === 'save') Demo.prof[String(data.slot)] = { name: data.name, s: { ...S.set } }; if (data.op === 'delete') delete Demo.prof[String(data.slot)]; if (data.op === 'load' && Demo.prof[String(data.slot)]) { S.set = { ...DEF, ...Demo.prof[String(data.slot)].s }; applySettings(); } return Demo.prof; }
    if (name === 'import') { try { S.set = { ...DEF, ...JSON.parse(data.code) }; applySettings(); return { ok: true }; } catch (e) { return { ok: false }; } }
    if (name === 'reset') return { ...DEF };
    if (name === 'chan' && data.op === 'info') setTimeout(() => H.chaninfo({ d: { key: '77.7', isOwner: true, lock: S.views.get('o:77.7') && S.views.get('o:77.7').meta.lock, lockable: true, ownerName: 'Marcus Holloway', requests: [...S.reqs.entries()].map(([id, r]) => ({ id, name: r.name, left: Math.ceil((r.until - now()) / 1000) })) } }), 50);
    if (name === 'chan' && data.op === 'lock') { const v = S.views.get('o:77.7'); if (v) { v.meta.lock = data.mode === 'off' ? null : data.mode; render(); Demo.post('chan', { op: 'info' }); } }
    if (name === 'tag') { const v = cur(); const m = v && v.members.get(Number(data.id)); if (m) { m.btag = data.text ? String(data.text).toUpperCase() : null; m.bicon = data.icon || 'badge'; m.bcolor = '#3b82f6'; render(); drawChannel(); } }
    if (name === 'admin' && data.op === 'watch') H.admin({ admin: S.admin, watching: data.key || false });
    if (name === 'admin' && data.op === 'refresh') H.admin({ admin: Demo.adminList(), watching: S.watching });
    return 1;
  },
  adminList() {
    return [
      { key: '1', ch: 1, freq: '1.00 MHz', label: 'LSPD Dispatch', short: 'LSPD', color: '#3b82f6', count: 3, members: [this.people[5], { id: 9, name: 'Lena Cruz', cs: '1-A-12' }, { id: 18, name: 'Tom Price', cs: '1-A-15' }] },
      { key: '3', ch: 3, freq: '3.00 MHz', label: 'EMS Dispatch', short: 'EMS', color: '#e5484d', count: 1, members: [this.people[6]] },
      { key: '77.7', ch: 77.7, freq: '77.70 MHz', label: 'DedSec', short: 'DEDSEC', color: '#08afa2', custom: true, count: 5, members: this.people.slice(0, 5) },
    ];
  },
  boot() {
    document.documentElement.classList.add('browser');
    document.body.style.background = 'radial-gradient(1200px 600px at 60% 30%,#3c5d86,#16263f 60%,#0a111d)';
    const qs = new URLSearchParams(location.search);
    S.me = 22;
    S.key = 'HOME';
    S.features = { distance: true, ping: true, panic: true, locks: true, tags: true };
    S.commands = { accept: 'radioaccept' };
    S.viewer = { job: 'police', tagger: true, admin: true, presets: [['K9', 'dog'], ['AIR-1', 'heli'], ['SUPERVISOR', 'star'], ['SWAT', 'shield']] };
    S.stats = { players: [{ id: 7, name: 'Wrench', talk: 742, tx: 61, online: true }, { id: 12, name: 'Horatio Carlin', talk: 515, tx: 40, online: true }, { id: 31, name: 'Sitara Dhawan', talk: 300, tx: 22, online: true }, { id: false, name: 'Lena Cruz', talk: 120, tx: 9, online: false }],
      channels: [{ key: '1', label: 'LSPD Dispatch', talk: 1820, tx: 140 }, { key: '77.7', label: 'DedSec', talk: 1557, tx: 123 }] };
    ['layout', 'shape', 'skin', 'avatarShape', 'avatarSource'].forEach((k) => { if (qs.get(k)) S.set[k] = qs.get(k); });
    applySettings();
    const data = { label: 'DedSec', short: 'DEDSEC', color: '#08afa2', freq: '77.70 MHz', count: 5, members: this.people.slice(0, 5).map((p) => ({ ...p })) };
    H.sync({ key: '77.7', d: data, me: 22 });
    const v = cur();
    H.dist({ list: [[12, 320, 40], [7, 85, 300], [31, 1450, 180], [4, 42, 95]] });
    [[7, 'Wrench', 9000], [31, 'Sitara Dhawan', 4000], [12, 'Horatio Carlin', 12000]].forEach(([id, name, dur], i) => {
      const l = S.history.get('77.7') || []; l.push({ id, name, at: now() - (i + 1) * 15000, dur }); S.history.set('77.7', l);
    });
    ['barStyle', 'listStyle', 'talkStyle', 'ringColor'].forEach((k) => { if (qs.get(k)) S.set[k] = qs.get(k); });
    applySettings();
    if (qs.get('panic')) H.panic({ id: 45, name: 'Ray Kenney', cs: '1-ADAM-12', tag: 'LSPD', label: 'LSPD Dispatch', d: 640, a: 35, ttl: 60 });
    if (qs.get('req')) H.req({ key: '77.7', r: { id: 51, name: 'Amy Walsh', ttl: 60 } });
    if (qs.get('locked')) { v.meta.lock = 'approve'; render(); }
    if (qs.get('talk')) {
      qs.get('talk').split(',').forEach((id, i) => { setTalk(v, Number(id), true); v.talk.set(Number(id), now() - 4000 + i * 900); });
      render();
      if (qs.get('shoot')) {
        const [id, gi] = qs.get('shoot').split(':').map(Number);
        const g = this.guns[gi || 0];
        H.shot({ key: '77.7', id, w: g[0], label: g[1], class: g[2], n: 3 });
        clearTimeout(S.shots.get(id).timer);
      }
    } else {
      this.loop(v, '77.7');
    }
    const ctl = $('#demo');
    ctl.hidden = !!qs.get('clean');
    const btn = (label, fn) => { const b = document.createElement('button'); b.className = 'btn sm'; b.textContent = label; b.onclick = fn; ctl.appendChild(b); };
    ctl.innerHTML = '<b>BROWSER DEMO</b>';
    let next = 0;
    btn('Join', () => { const pool = this.people.slice(5); const p = pool[next++ % pool.length]; if (!cur().members.has(p.id)) H.add({ key: '77.7', m: { ...p } }); });
    btn('Leave', () => { const c = cur(); const ids = [...c.members.keys()].filter((i) => i !== S.me); if (ids.length) H.del({ key: '77.7', id: ids[ids.length - 1] }); });
    btn('You talk', () => { const c = cur(); H.talk({ key: '77.7', id: S.me, on: !c.talk.has(S.me) }); });
    btn('You shoot', () => { const g = this.guns[0]; H.shot({ key: '77.7', id: S.me, w: g[0], label: g[1], class: g[2], n: 3 }); });
    btn('Down', () => H.act({ key: '77.7', id: 7, code: 'down' }));
    btn('Panic', () => H.panic(S.panics.has(45) ? { id: 45, off: true } : { id: 45, name: 'Ray Kenney', cs: '1-ADAM-12', tag: 'LSPD', label: 'LSPD Dispatch', d: 640, a: 35, ttl: 60 }));
    btn('Ping', () => H.ping({ key: '77.7', id: 7, d: 210, a: 60 }));
    btn('Request', () => H.req({ key: '77.7', r: { id: 51, name: 'Amy Walsh', ttl: 60 } }));
    btn('Bar design', () => { const o = ['full', 'slim', 'dock']; S.set.barStyle = o[(o.indexOf(S.set.barStyle) + 1) % 3]; applySettings(); });
    btn('List design', () => { const o = ['roster', 'overlay', 'compact', 'cards']; S.set.listStyle = o[(o.indexOf(S.set.listStyle) + 1) % 4]; applySettings(); });
    btn('Stop demo', () => this.stop());
    btn('Tap key', () => toggleExpand());
    btn('Layout', () => { const o = ['bar', 'list', 'both']; S.set.layout = o[(o.indexOf(S.set.layout) + 1) % 3]; applySettings(); });
    btn('Skin', () => { const o = ['clear', 'glass', 'solid']; S.set.skin = o[(o.indexOf(S.set.skin) + 1) % 3]; applySettings(); });
    btn('Shape', () => { const o = AVSHAPES.map((a) => a[0]); S.set.avatarShape = o[(o.indexOf(S.set.avatarShape) + 1) % o.length]; applySettings(); });
    btn('Settings', () => H.panel({ tab: 'display' }));
    btn('Edit HUD', () => H.panel({ tab: 'display', edit: true }));
    btn('Monitor', () => H.panel({ tab: 'admin', admin: this.adminList(), watching: false }));
    if (qs.get('panel')) {
      const tab = ({ admin: 'admin', channel: 'channel', custom: 'custom' })[qs.get('panel')] || 'display';
      H.panel({ tab, admin: this.adminList(), watching: false, edit: qs.get('panel') === 'edit' });
      if (tab === 'channel') Demo.post('chan', { op: 'info' });
    }
  },
};
Demo.init();

if (IN_GAME) post('ready');
else Demo.boot();

})();
