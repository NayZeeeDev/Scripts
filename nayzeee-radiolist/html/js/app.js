/* ═══════════════════════════════════════════════════════════
   NAYZEEE RADIO LIST · NUI  (v1.1)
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
  layout: 'bar', skin: 'clear', avatarShape: 'circle', avatarSource: 'auto', animatedAvatars: true,
  scale: 1, listScale: 1, opacity: 1, shape: 'cut', snap: true, barTiles: 9, listRows: 12,
  showServerId: true, showCallsign: true, showJob: true, talkersFirst: true, leetHeader: true, glitch: true,
  feed: true, sounds: true, volume: 0.35, autoHide: false, autoHideLinger: 6, headshots: true,
  showActivity: true, activityLabels: true, showShots: true, shotFeed: false, weaponStyle: 'image',
  barPos: null, listPos: null,
};

const S = {
  set: { ...DEF }, me: 0, own: null, watch: null, views: new Map(), avatars: new Map(),
  hidden: false, paused: false, key: null, allow: true, holdMs: 450,
  weaponImg: '', badImg: new Set(), shots: new Map(), canAct: true, canShoot: true,
  expanded: false, listAll: false, moving: false, panel: false, tab: 'display',
  admin: null, watching: false, admOpen: new Set(), admFilter: '', showUntil: 0, preview: false,
};

const hud = $('#hud'), bar = $('#bar'), list = $('#list');
const lead = $('#lead'), leadAv = $('#lead-av'), leadAct = $('#lead-act'), nameEl = $('#bar-name'), metaEl = $('#bar-meta');
const strip = $('#bar-strip'), rowsEl = $('#list-rows'), xr = $('#bar-xr'), feed = $('#feed');

// ── helpers ───────────────────────────────────────────────────────
function rgba(hex, a) {
  const m = /^#?([\da-f]{2})([\da-f]{2})([\da-f]{2})$/i.exec(hex || '');
  if (!m) return `rgba(255,255,255,${a})`;
  return `rgba(${parseInt(m[1], 16)},${parseInt(m[2], 16)},${parseInt(m[3], 16)},${a})`;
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
function blip(freqs) {
  if (!S.set.sounds || S.set.volume <= 0) return;
  try {
    actx = actx || new (window.AudioContext || window.webkitAudioContext)();
    const t0 = actx.currentTime;
    freqs.forEach((f, i) => {
      const o = actx.createOscillator(), g = actx.createGain();
      o.type = 'sine';
      o.frequency.value = f;
      const t = t0 + i * 0.07;
      g.gain.setValueAtTime(0, t);
      g.gain.linearRampToValueAtTime(0.18 * S.set.volume, t + 0.01);
      g.gain.exponentialRampToValueAtTime(0.0001, t + 0.09);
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
  if (old && m.act === undefined) { m.act = old.act; m.actx = old.actx; m.actp = old.actp; }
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
  return [...v.members.values()].sort((a, b) => {
    if (S.set.talkersFirst) {
      const ta = v.talk.get(a.id), tb = v.talk.get(b.id);
      if (ta && tb) return ta - tb;
      if (ta) return -1;
      if (tb) return 1;
      if (a.id === meId) return -1;
      if (b.id === meId) return 1;
    }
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
  return `<span class="ac g-${a[1]} c-${m.act}">${a[2]}<span>${actLabel(m)}</span>${extra}</span>`;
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

const PF = '<div class="pf"><i class="pulse"></i><div class="ring"><div class="av"></div></div><span class="act"></span></div>';

function makeTile() {
  const t = document.createElement('div');
  t.className = 'tile in';
  t.innerHTML = PF + '<span class="id"></span><span class="jb"></span><span class="eq"><i></i><i></i><i></i></span>';
  t.appendChild(gunNode());
  t.addEventListener('animationend', (e) => { if (e.target === t) t.classList.remove('in'); });
  strip.appendChild(t);
  t._pf = t.firstChild;
  t._av = t._pf.querySelector('.av');
  t._act = t._pf.querySelector('.act');
  t._gun = t.lastChild;
  return t;
}

function paintPf(pf, m, v) {
  const shooting = S.shots.has(m.id);
  pf.classList.toggle('talk', v.talk.has(m.id));
  pf.classList.toggle('me', m.id === S.me);
  pf.classList.toggle('down', m.act === 'down');
  pf.classList.toggle('fire', shooting && S.set.showShots);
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
  strip.style.width = Math.max(48, n * 54 - 6) + 'px';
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

  const name = enc ? 'ENCRYPTED' : who ? who.name : (v.meta.label || header(v.meta));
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
    }, 250);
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
  return h;
}

function fireChip(id) {
  const s = S.shots.get(id);
  if (!s || !S.set.showShots) return '';
  return `<span class="firec">FIRING <em>${esc(s.label)} ×${s.total}</em></span>`;
}

function drawMeta(v, ids, who, enc) {
  let h = '';
  if (ids.length) {
    if (enc) h += '<span class="cs hot">SIGNAL LOCKED</span>';
    else if (who) h += chips(who, { hot: true }) + (fireChip(who.id) || actChip(who));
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
  const c = v.meta.color || '#08afa2';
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
  return `${PF}<div class="rx"><div class="nm"><b>${esc(m.name)}</b>${m.id === S.me ? '<span class="you">YOU</span>' : ''}${chips(m)}</div><div class="sub"><span class="acx"></span></div></div><span class="eq"><i></i><i></i><i></i></span>`;
}

function paintRow(r, m, v) {
  const sig = [m.name, m.cs, m.tag, m.flag, m.id === S.me, S.set.showCallsign, S.set.showJob, S.set.showServerId].join('|');
  if (r._sig !== sig) {
    r._sig = sig;
    r.innerHTML = rowInner(m);
    r._pf = r.firstChild;
    r._av = r._pf.querySelector('.av');
    r._act = r._pf.querySelector('.act');
    r._acx = r.querySelector('.acx');
    r._gun = gunNode();
    r.querySelector('.sub').appendChild(r._gun);
    r._acxSig = null;
  }
  paintPf(r._pf, m, v);
  setAv(r._av, m);
  setActBadge(r._act, m);
  const acx = (m.act || '') + (m.actx || '') + (m.actp ? 'p' : '') + S.set.showActivity + S.set.activityLabels;
  if (r._acxSig !== acx) { r._acxSig = acx; r._acx.innerHTML = actChip(m); }
  const shot = S.shots.get(m.id);
  r.classList.toggle('firing', !!shot && S.set.showShots);
  if (shot && S.set.showShots) { if (!r._gun.classList.contains('on')) fireGun(r._gun, shot, 0); } else clearGun(r._gun);
  r.classList.toggle('talk', v.talk.has(m.id));
  r.classList.toggle('me', m.id === S.me);
  r.classList.toggle('down', m.act === 'down');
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
  rowsEl.style.height = (shown.length * 44 + 6) + 'px';
  const extra = total(v) - shown.length;
  $('#list-more').textContent = extra > 0 ? `+${extra} more` : '';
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
const feedName = (n) => `<b>${esc(String(n).toUpperCase())}</b>`;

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
      addFeed(`${feedName(m.name)} FIRING ${pic} ${esc(shot.label.toUpperCase())}`, 'shot');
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
    v.talk.delete(id);
    if (!v.talk.size) { v.lastLead = id; v.lastAt = now(); }
  }
}

function setAct(v, id, code, label, passenger) {
  const m = v.members.get(id);
  if (!m) return;
  const was = m.act;
  m.act = code;
  m.actx = label || null;
  m.actp = !!passenger;
  if (v === cur() && code === 'down' && was !== 'down' && S.set.showActivity) addFeed(`${feedName(m.name)} IS DOWN`, 'down');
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
    applySettings();
    if (S.panel) drawPanel();
  },
  self(d) { S.me = Number(d.id) || S.me; render(); },
  sync(d) {
    const data = d.d || {};
    const watch = !!data.watch;
    if (d.me) S.me = Number(d.me);
    const v = newView(d.key, data, watch);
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
      if (fresh && v === cur() && d.m.id !== S.me) { addFeed(`${feedName(d.m.name)} JOINED`); blip([660, 990]); poke(3500); }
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
      if (m && v === cur()) { addFeed(`${feedName(m.name)} LEFT`, 'left'); blip([740, 440]); poke(3500); }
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
      Object.assign(v.meta, { label: m.label, short: m.short, color: m.color, freq: m.freq, hidden: !!m.hidden });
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
    viewsFor(d.key).forEach((v) => setAct(v, Number(d.id), d.code, d.label, d.p));
    render();
  },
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
    S.tab = d.tab || 'display';
    if (d.admin) { S.admin = arr(d.admin); S.watching = d.watching || false; $('#tab-admin').hidden = false; }
    $('#panel').hidden = false;
    if (!cur()) startPreview();
    drawPanel();
    applyHud();
    if (d.edit) startMove();
  },
  admin(d) {
    S.admin = arr(d.admin);
    S.watching = d.watching || false;
    $('#tab-admin').hidden = false;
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
  const v = newView('preview', { label: 'Preview', short: 'NAYZEEE', color: '#08afa2', freq: '1.00 MHz', count: 5 }, false);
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

// ── panel ─────────────────────────────────────────────────────────
const panel = $('#panel');
let saveTimer = null;
function save() {
  clearTimeout(saveTimer);
  saveTimer = setTimeout(() => post('save', S.set), 250);
}

function setOpt(k, v) {
  S.set[k] = v;
  applySettings();
  save();
}

const seg = (key, opts) => `<div class="seg" style="grid-template-columns:repeat(${opts.length},1fr)">${opts.map(([k, l, svg]) =>
  `<button data-seg="${key}" data-v="${k}" class="${S.set[key] === k ? 'on' : ''}">${svg || ''}${l}</button>`).join('')}</div>`;

const LAYOUTS = [
  ['bar', 'Channel bar', '<svg viewBox="0 0 44 26"><rect width="44" height="26" rx="3"/><rect class="h" x="12" y="3" width="20" height="5" rx="1"/></svg>'],
  ['list', 'Side list', '<svg viewBox="0 0 44 26"><rect width="44" height="26" rx="3"/><rect class="h" x="33" y="7" width="8" height="12" rx="1"/></svg>'],
  ['both', 'Both', '<svg viewBox="0 0 44 26"><rect width="44" height="26" rx="3"/><rect class="h" x="12" y="3" width="20" height="5" rx="1"/><rect class="h" x="33" y="9" width="8" height="12" rx="1"/></svg>'],
];
const SKINS = [
  ['clear', 'Clear', '<svg viewBox="0 0 44 26"><rect width="44" height="26" rx="3"/><circle class="h" cx="10" cy="13" r="5"/><rect class="h" x="18" y="9" width="18" height="3" rx="1"/><rect class="h" x="18" y="14" width="12" height="2" rx="1" opacity=".6"/></svg>'],
  ['glass', 'Glass', '<svg viewBox="0 0 44 26"><rect width="44" height="26" rx="3"/><rect x="3" y="5" width="34" height="16" rx="2" fill="rgba(255,255,255,.12)"/><circle class="h" cx="10" cy="13" r="5"/><rect class="h" x="18" y="9" width="16" height="3" rx="1"/></svg>'],
  ['solid', 'Solid', '<svg viewBox="0 0 44 26"><rect width="44" height="26" rx="3"/><path d="M3 5h38v12l-4 4H3z" fill="rgba(0,0,0,.6)"/><circle class="h" cx="10" cy="13" r="5"/><rect class="h" x="18" y="9" width="16" height="3" rx="1"/></svg>'],
];
const AVSHAPES = [
  ['circle', 'Circle', 'circle(50% at 50% 50%)'],
  ['square', 'Square', 'inset(0 round 16%)'],
  ['octagon', 'Octagon', 'polygon(29.3% 0,70.7% 0,100% 29.3%,100% 70.7%,70.7% 100%,29.3% 100%,0 70.7%,0 29.3%)'],
  ['hexagon', 'Hexagon', 'polygon(50% 0,95% 25%,95% 75%,50% 100%,5% 75%,5% 25%)'],
  ['chamfer', 'NAYZEEE', 'polygon(0 0,100% 0,100% 72%,72% 100%,0 100%)'],
];
const SOURCES = [['auto', 'Auto'], ['discord', 'Discord'], ['headshot', 'Ped'], ['initials', 'Initials']];
const SHAPES = ['cut', 'twin', 'mirror', 'bevel', 'crest', 'flip', 'step', 'blade', 'notch', 'round'];
const SLIDERS = [
  ['scale', 'Bar size', 0.6, 1.6, 0.05, (v) => Math.round(v * 100) + '%'],
  ['listScale', 'List size', 0.6, 1.6, 0.05, (v) => Math.round(v * 100) + '%'],
  ['opacity', 'Opacity', 0.4, 1, 0.05, (v) => Math.round(v * 100) + '%'],
  ['barTiles', 'Bar portraits', 3, 16, 1, (v) => v],
  ['listRows', 'List rows', 4, 30, 1, (v) => v],
  ['volume', 'Blip volume', 0, 1, 0.05, (v) => Math.round(v * 100) + '%'],
  ['autoHideLinger', 'Auto-hide after', 1, 30, 1, (v) => v + 's'],
];
const TOGGLES = [
  ['animatedAvatars', 'Animated GIF avatars'], ['headshots', 'Ped headshots'],
  ['showActivity', 'Activity badges'], ['activityLabels', 'Activity labels'],
  ['showShots', 'Gun callouts'], ['shotFeed', 'Shots in the feed'],
  ['showServerId', 'Server IDs'], ['showCallsign', 'Callsigns'], ['showJob', 'Job tags'], ['talkersFirst', 'Talkers slide first'],
  ['leetHeader', 'H4CK3R header'], ['glitch', 'Glitch effects'], ['feed', 'Join / leave feed'], ['sounds', 'Join / leave blips'],
  ['autoHide', 'Only while talking'],
];

function drawPanel() {
  document.querySelectorAll('#tabs button').forEach((b) => b.classList.toggle('on', b.dataset.tab === S.tab));
  $('#pane-display').hidden = S.tab !== 'display';
  $('#pane-admin').hidden = S.tab !== 'admin';
  if (S.tab === 'display') drawDisplay();
  else drawAdmin();
}

function drawDisplay() {
  const s = S.set;
  const pane = $('#pane-display');
  if (!S.allow) { pane.innerHTML = '<div class="empty">Settings are locked by the server.</div>'; return; }
  const scroll = pane.scrollTop;
  pane.innerHTML = `
    <div class="grp"><h4>LAYOUT</h4>${seg('layout', LAYOUTS)}</div>
    <div class="grp"><h4>STYLE</h4>${seg('skin', SKINS)}</div>
    <div class="grp"><h4>PORTRAIT SHAPE</h4><div class="avshapes">${AVSHAPES.map(([k, l, clip]) =>
      `<button data-av="${k}" class="${s.avatarShape === k ? 'on' : ''}"><i style="clip-path:${clip}"></i>${l}</button>`).join('')}</div></div>
    <div class="grp"><h4>PORTRAIT SOURCE</h4>${seg('avatarSource', SOURCES)}</div>
    <div class="grp"><h4>WEAPON PICTURES</h4>${seg('weaponStyle', [['image', 'Inventory image'], ['silhouette', 'Silhouette']])}</div>
    <div class="grp"><h4>SIZE &amp; TUNING</h4>${SLIDERS.map(([k, l, mn, mx, st, f]) => `<div class="sl"><label>${l}</label><input type="range" data-k="${k}" min="${mn}" max="${mx}" step="${st}" value="${s[k]}"><output>${f(s[k])}</output></div>`).join('')}</div>
    <div class="grp"><h4>DETAILS</h4><div class="tg">${TOGGLES.map(([k, l]) => `<div class="sw ${s[k] ? 'on' : ''}" data-t="${k}"><span>${l}</span><i></i></div>`).join('')}</div></div>
    <div class="grp"><h4>CARD CORNERS <small>glass / solid</small></h4><div class="shapes">${SHAPES.map((k) => `<button data-shape="${k}" class="${s.shape === k ? 'on' : ''}"><i data-shape="${k}"></i>${k}</button>`).join('')}</div></div>
    <div class="grp"><h4>POSITION</h4><div class="acts"><button class="btn pri" id="btn-move">${ICON.move}Edit HUD</button><button class="btn" id="btn-pos">Reset positions</button></div></div>`;
  pane.scrollTop = scroll;
  pane.querySelectorAll('[data-seg]').forEach((b) => b.onclick = () => { setOpt(b.dataset.seg, b.dataset.v); drawDisplay(); });
  pane.querySelectorAll('[data-av]').forEach((b) => b.onclick = () => { setOpt('avatarShape', b.dataset.av); drawDisplay(); });
  pane.querySelectorAll('.shapes button').forEach((b) => b.onclick = () => { setOpt('shape', b.dataset.shape); drawDisplay(); });
  pane.querySelectorAll('input[type=range]').forEach((r) => {
    const def = SLIDERS.find((x) => x[0] === r.dataset.k);
    const paint = () => r.style.setProperty('--p', ((r.value - r.min) / (r.max - r.min)) * 100 + '%');
    paint();
    r.oninput = () => { paint(); r.nextElementSibling.textContent = def[5](Number(r.value)); setOpt(r.dataset.k, Number(r.value)); };
  });
  pane.querySelectorAll('.sw').forEach((t) => t.onclick = () => { const k = t.dataset.t; setOpt(k, !S.set[k]); t.classList.toggle('on', S.set[k]); });
  $('#btn-move').onclick = startMove;
  $('#btn-pos').onclick = resetPositions;
}

function resetPositions() {
  S.set.barPos = null;
  S.set.listPos = null;
  applySettings();
  post('save', { ...S.set, barPos: false, listPos: false });
}

// ── admin monitor ─────────────────────────────────────────────────
function admin(op, data) { post('admin', { op, ...(data || {}) }); }

function drawAdmin() {
  const pane = $('#pane-admin');
  const chans = S.admin || [];
  const q = S.admFilter.toLowerCase();
  const players = chans.reduce((n, c) => n + (c.count || 0), 0);
  const match = (c) => !q || [c.label, c.short, c.key].concat(arr(c.members).map((m) => m.name + ' ' + m.id + ' ' + (m.cs || ''))).join(' ').toLowerCase().includes(q);
  pane.innerHTML = `
    <div class="stat"><div><b>${chans.length}</b><small>CHANNELS</small></div><div><b>${players}</b><small>ON RADIO</small></div><div><b>${S.watching ? esc(S.watching) : '—'}</b><small>MONITORING</small></div></div>
    <div class="adm-top"><input class="inp" id="adm-q" placeholder="Search channel, player, id, callsign" value="${esc(S.admFilter)}"><button class="btn" id="adm-ref">${ICON.ref}Refresh</button></div>
    <div id="adm-list">${chans.filter(match).map((c) => chanCard(c)).join('') || '<div class="empty">Nobody is on the radio right now.</div>'}</div>`;
  const qi = $('#adm-q');
  qi.oninput = () => { S.admFilter = qi.value; const pos = qi.selectionStart; drawAdmin(); const n = $('#adm-q'); n.focus(); n.setSelectionRange(pos, pos); };
  $('#adm-ref').onclick = () => admin('refresh');
  pane.querySelectorAll('.chc').forEach((card) => {
    const key = card.dataset.key;
    card.querySelector('.chc-h').onclick = (e) => {
      if (e.target.closest('button')) return;
      if (S.admOpen.has(key)) S.admOpen.delete(key); else S.admOpen.add(key);
      drawAdmin();
    };
    const w = card.querySelector('[data-a=watch]');
    if (w) w.onclick = () => admin('watch', { key: S.watching === key ? false : key });
    const rn = card.querySelector('[data-a=rename]');
    if (rn) rn.onclick = () => admin('rename', { key, name: card.querySelector('.rn .inp').value });
    const rr = card.querySelector('[data-a=unname]');
    if (rr) rr.onclick = () => admin('rename', { key, name: '' });
    card.querySelectorAll('[data-a=kick]').forEach((b) => b.onclick = () => admin('kick', { id: Number(b.dataset.id) }));
    card.querySelectorAll('[data-a=move]').forEach((b) => b.onclick = () => {
      const ch = Number(b.previousElementSibling.value);
      if (ch > 0) admin('move', { id: Number(b.dataset.id), ch });
    });
  });
}

function chanCard(c) {
  const open = S.admOpen.has(c.key);
  const watched = S.watching === c.key;
  const members = arr(c.members);
  return `<div class="chc${watched ? ' watched' : ''}" data-key="${esc(c.key)}" style="--cc:${esc(c.color || '#08afa2')}"><div class="chc-in">
    <div class="chc-h">
      <div class="t"><b>${esc(header(c))}</b><small>${esc(c.label)} · ${esc(c.freq)}${c.hidden ? ' · roster hidden' : ''}${c.custom ? ' · renamed' : ''}</small></div>
      <span class="n">${c.count}</span>
      <button class="btn sm ${watched ? 'on' : ''}" data-a="watch">${ICON.eye}${watched ? 'Stop' : 'Monitor'}</button>
    </div>
    ${open ? `<div class="chc-b">
      ${members.map((m) => `<div class="row"><div class="nm"><b>${esc(m.name)}</b></div>${m.cs ? `<span class="cs">${esc(m.cs)}</span>` : ''}<span class="sid">#${m.id}</span>
        <div class="acts"><input class="inp sm" type="number" min="0.01" step="0.01" placeholder="ch"><button class="btn sm" data-a="move" data-id="${m.id}">Move</button><button class="btn sm red" data-a="kick" data-id="${m.id}">Kick</button></div></div>`).join('')}
      <div class="rn"><input class="inp" maxlength="24" placeholder="Rename channel" value="${c.custom ? esc(c.label) : ''}"><button class="btn sm" data-a="rename">Rename</button>${c.custom ? '<button class="btn sm" data-a="unname">Reset</button>' : ''}</div>
    </div>` : ''}
  </div></div>`;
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
  save();
  render();
}
$('#mover-done').onclick = endMove;
$('#mover-snap').onclick = () => { S.set.snap = !S.set.snap; editTags(); save(); };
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

function closePanel() {
  if (S.moving) endMove();
  S.panel = false;
  panel.hidden = true;
  stopPreview();
  render();
  post('close');
}
$('#panel-x').onclick = closePanel;
$('#btn-close').onclick = closePanel;
$('#btn-reset').onclick = () => post('reset').then((s) => { if (s) { S.set = { ...DEF, ...s }; applySettings(); drawPanel(); } });
document.querySelectorAll('#tabs button').forEach((b) => b.onclick = () => {
  S.tab = b.dataset.tab;
  if (S.tab === 'admin') admin('refresh');
  drawPanel();
});
window.addEventListener('keydown', (e) => {
  if (e.key !== 'Escape') return;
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
    { id: 12, name: 'Horatio Carlin', tag: 'DEDSEC', color: '#08afa2', act: 'car', actx: 'Sultan' },
    { id: 7, name: 'Wrench', cs: 'W-01', tag: 'DEDSEC', color: '#08afa2', act: 'run' },
    { id: 31, name: 'Sitara Dhawan', tag: 'DEDSEC', color: '#08afa2', act: 'heli', actx: 'Maverick', actp: true },
    { id: 4, name: 'Josh Sauchak', act: 'phone' },
    { id: 22, name: 'Marcus Holloway', cs: 'RTN-1', act: 'walk' },
    { id: 45, name: 'Ray Kenney', tag: 'LSPD', color: '#3b82f6', flag: 'K9', flagColor: '#e5a50a', act: 'emerg', actx: 'Police Cruiser' },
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
    if (name === 'reset') return { ...DEF };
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
    ['layout', 'shape', 'skin', 'avatarShape', 'avatarSource'].forEach((k) => { if (qs.get(k)) S.set[k] = qs.get(k); });
    applySettings();
    const data = { label: 'DedSec', short: 'DEDSEC', color: '#08afa2', freq: '77.70 MHz', count: 5, members: this.people.slice(0, 5).map((p) => ({ ...p })) };
    H.sync({ key: '77.7', d: data, me: 22 });
    const v = cur();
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
    btn('Stop demo', () => this.stop());
    btn('Tap key', () => toggleExpand());
    btn('Layout', () => { const o = ['bar', 'list', 'both']; S.set.layout = o[(o.indexOf(S.set.layout) + 1) % 3]; applySettings(); });
    btn('Skin', () => { const o = ['clear', 'glass', 'solid']; S.set.skin = o[(o.indexOf(S.set.skin) + 1) % 3]; applySettings(); });
    btn('Shape', () => { const o = AVSHAPES.map((a) => a[0]); S.set.avatarShape = o[(o.indexOf(S.set.avatarShape) + 1) % o.length]; applySettings(); });
    btn('Settings', () => H.panel({ tab: 'display' }));
    btn('Edit HUD', () => H.panel({ tab: 'display', edit: true }));
    btn('Monitor', () => H.panel({ tab: 'admin', admin: this.adminList(), watching: false }));
    if (qs.get('panel')) H.panel({ tab: qs.get('panel') === 'admin' ? 'admin' : 'display', admin: this.adminList(), watching: false, edit: qs.get('panel') === 'edit' });
  },
};
Demo.init();

if (IN_GAME) post('ready');
else Demo.boot();

})();
