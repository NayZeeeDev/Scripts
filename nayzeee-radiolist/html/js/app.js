/* ═══════════════════════════════════════════════════════════
   NAYZEEE RADIO LIST · NUI  (v1.3)
   Event driven: Lua sends roster diffs, talk states, activities
   and shots; this file keeps one view per channel and only
   touches the DOM nodes that changed. Timers run only while
   someone talks or shoots.
   ═══════════════════════════════════════════════════════════ */
'use strict';
(() => {

// in game the NUI page has window.invokeNative; in a browser mock.js stands in for Lua
const IN_GAME = typeof window.invokeNative === 'function';
const RES = typeof window.GetParentResourceName === 'function' ? window.GetParentResourceName() : 'nayzeee-radiolist';
const U = (n) => `calc(${n} * var(--u))`;
const FI = (name, cls) => `<i class="fa-solid fa-${name}${cls ? ' ' + cls : ''}"></i>`;
const $ = (s, r = document) => r.querySelector(s);
const now = () => performance.now();
const esc = (t) => String(t == null ? '' : t).replace(/[&<>"']/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));
const clamp = (v, a, b) => Math.min(b, Math.max(a, v));

function post(name, data) {
  return fetch(`https://${RES}/${name}`, { method: 'POST', headers: { 'Content-Type': 'application/json; charset=UTF-8' }, body: JSON.stringify(data || {}) })
    .then((r) => r.json()).catch(() => null);
}

// ── icons ─────────────────────────────────────────────────────────
const ICON = {
  ant: FI('tower-broadcast', 'ic'), lock: FI('lock', 'ic'), eye: FI('eye'), move: FI('up-down-left-right'), ref: FI('rotate'),
  padlock: FI('lock'), arrow: FI('arrow-up'), alert: FI('triangle-exclamation'), pin: FI('location-dot'),
  mute: FI('volume-xmark'), hide: FI('eye-slash'), kick: FI('right-from-bracket'), tag: FI('tag'),
};

// boss tag icons
const TAGI = {
  star: FI('star'), shield: FI('shield-halved'), dog: FI('dog'), heli: FI('helicopter'), cross: FI('kit-medical'), fire: FI('fire'),
  car: FI('car'), moto: FI('motorcycle'), boat: FI('ship'), eye: FI('eye'), bolt: FI('bolt'), crown: FI('crown'), wrench: FI('wrench'), badge: FI('id-badge'),
};

// activities: code → [label, group, svg]
const ACT = {
  idle: ['STANDING', 'movement', FI('person')],
  walk: ['WALKING', 'movement', FI('person-walking')],
  run: ['RUNNING', 'movement', FI('person-running')],
  sprint: ['SPRINTING', 'movement', FI('person-running')],
  sneak: ['SNEAKING', 'movement', FI('user-ninja')],
  chill: ['CHILLING', 'movement', FI('couch')],
  afk: ['AFK', 'movement', FI('moon')],
  swim: ['SWIMMING', 'movement', FI('person-swimming')],
  dive: ['DIVING', 'movement', FI('water')],
  climb: ['CLIMBING', 'movement', FI('stairs')],
  fall: ['FALLING', 'movement', FI('person-falling')],
  parachute: ['PARACHUTING', 'movement', FI('parachute-box')],
  skydive: ['SKYDIVING', 'movement', FI('person-falling-burst')],
  ragdoll: ['KNOCKED DOWN', 'movement', FI('person-falling-burst')],
  down: ['DOWN', 'status', FI('heart-pulse')],
  cuffed: ['CUFFED', 'status', FI('handcuffs')],
  aim: ['AIMING', 'combat', FI('crosshairs')],
  reload: ['RELOADING', 'combat', FI('rotate')],
  melee: ['FIGHTING', 'combat', FI('hand-fist')],
  cover: ['IN COVER', 'combat', FI('shield-halved')],
  phone: ['ON PHONE', 'needs', FI('mobile-screen')],
  eat: ['EATING', 'needs', FI('burger')],
  drink: ['DRINKING', 'needs', FI('mug-hot')],
  smoke: ['SMOKING', 'needs', FI('smoking')],
  car: ['DRIVING', 'vehicles', FI('car')],
  emerg: ['RESPONDING', 'vehicles', FI('car-on')],
  truck: ['TRUCKING', 'vehicles', FI('truck')],
  moto: ['RIDING', 'vehicles', FI('motorcycle')],
  cycle: ['CYCLING', 'vehicles', FI('bicycle')],
  boat: ['BOATING', 'vehicles', FI('ship')],
  heli: ['FLYING', 'vehicles', FI('helicopter')],
  plane: ['FLYING', 'vehicles', FI('plane')],
  train: ['ON TRAIN', 'vehicles', FI('train')],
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
const strip = $('#bar-strip'), rowsEl = $('#list-rows'), xr = $('#bar-xr');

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
  strip.style.width = U(Math.max(size, n * step - (step - size)));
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
  rows.forEach((r) => { r.style.setProperty('--step', U(step)); r.style.height = U(step - (S.set.listStyle === 'cards' ? 6 : 2)); });
  rowsEl.style.height = U(shown.length * step + 6);
  const hiddenN = [...v.members.keys()].filter((id) => S.hiddenIds.has(id)).length;
  const extra = total(v) - shown.length - hiddenN;
  $('#list-more').textContent = extra > 0 ? `+${extra} more` : '';
  $('#list-hidden').textContent = hiddenN ? `${hiddenN} hidden` : '';
}

// ── notifications + on-screen cards: one stacked column, top centre ──
const stackEl = $('#stack');
const NT = { info: 'info', success: 'check', warning: 'exclamation', error: 'xmark' };
const NT_ALIAS = { inform: 'info', primary: 'info', ok: 'success', warn: 'warning', danger: 'error' };

function placeStack() {
  const u = Math.min(innerWidth / 1920, innerHeight / 1080);
  let top = null;
  if (!S.panel) {
    const r = bar.getBoundingClientRect();
    const shown = !bar.classList.contains('out') && !hud.classList.contains('is-hidden') && !hud.classList.contains('is-paused') && !hud.classList.contains('is-idle');
    // the bar sits at the top centre: start the column just under it
    if (shown && r.height > 0 && r.top < innerHeight * 0.4 && Math.abs(r.left + r.width / 2 - innerWidth / 2) < r.width / 2 + 210 * u) top = r.bottom + 10 * u;
  }
  stackEl.style.setProperty('--stack-top', top == null ? U(24) : top + 'px');
}
window.addEventListener('resize', placeStack);
if (window.ResizeObserver) new ResizeObserver(placeStack).observe(bar);

function trimStack() {
  const list = stackEl.querySelectorAll('.toast:not(.out)');
  for (let i = 0; i < list.length - 5; i += 1) list[i].dispatchEvent(new Event('kill'));
}

// notify({ type: info|success|warning|error, title?, msg | html, icon?, life (ms), sticky? })
function notify(o) {
  const type = NT[o.type] ? o.type : (NT_ALIAS[o.type] || 'info');
  const life = o.sticky ? 0 : Math.max(800, Number(o.life) || 5000);
  const el = document.createElement('div');
  el.className = `toast ${type} click`;
  if (life) el.style.setProperty('--life', life + 'ms');
  el.innerHTML = `<span class="ic">${FI(o.icon || NT[type])}</span><div class="tx">${o.title ? `<div class="t">${esc(o.title)}</div>` : ''}<div class="m">${o.html || esc(o.msg || '')}</div></div>${life ? '<span class="life"></span>' : ''}`;
  const kill = () => { if (el._gone) return; el._gone = true; el.classList.add('out'); setTimeout(() => el.remove(), 220); };
  el.addEventListener('kill', kill);
  el.onclick = kill;
  if (life) setTimeout(kill, life);
  stackEl.appendChild(el);
  trimStack();
  placeStack();
  return el;
}

// list events (join, leave, down, ping, shots) honour the player's feed setting
function feedToast(icon, html, type, life) {
  if (!S.set.feed) return;
  notify({ type: type || 'info', icon, html, life: life || 3500 });
}
const feedName = (n) => `<b>${esc(String(typeof n === 'object' ? shownName(n) : n))}</b>`;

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
      feedToast('crosshairs', `${feedName(m)} is firing a ${esc(shot.label)}`, 'warning');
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
  placeStack();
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
  hs.setProperty('--tsz', U(tsz));
  hs.setProperty('--tstep', U(tstep));
  hs.setProperty('--ps', s.portraitScale || 1);
  hs.setProperty('--fs', s.fontScale || 1);
  hs.setProperty('--lw', U(s.listWidth || 300));
  hs.setProperty('--ring-custom', s.ringCustom || '#23d18b');
  hs.setProperty('--bg-k', s.bgOpacity == null ? 1 : s.bgOpacity);
  const bg = /^#([\da-f]{2})([\da-f]{2})([\da-f]{2})$/i.exec(s.bgColor || '');
  if (bg) hs.setProperty('--bg-rgb', `${parseInt(bg[1], 16)},${parseInt(bg[2], 16)},${parseInt(bg[3], 16)}`); else hs.removeProperty('--bg-rgb');
  if (s.textColor) { hs.setProperty('--white', s.textColor); hs.setProperty('--ink', s.textColor); } else { hs.removeProperty('--white'); hs.removeProperty('--ink'); }
  const k = s.shadow == null ? 1 : s.shadow;
  hs.setProperty('--ts', k > 0 ? `0 1px ${U(2)} rgba(0,0,0,${Math.min(1, 0.95 * k)}),0 0 ${U(10)} rgba(0,0,0,${Math.min(1, 0.55 * k)})` : 'none');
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
// the Channel tab lists members: redraw it when the roster changes (not on talk events)
let chanTabTimer = null;
function refreshChannelTab() {
  if (!S.panel || S.tab !== 'channel') return;
  clearTimeout(chanTabTimer);
  chanTabTimer = setTimeout(() => { if (S.panel && S.tab === 'channel' && !document.activeElement.matches('input,textarea,select')) drawPanel(); }, 120);
}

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

// ── panic alerts: timer cards in the stack ─────────────────────────
let panicTimer = null;
function alarm() {
  const vol = S.set.alertVolume == null ? 0.6 : S.set.alertVolume;
  if (vol <= 0) return;
  try {
    actx = actx || new (window.AudioContext || window.webkitAudioContext)();
    const t0 = actx.currentTime;
    for (let i = 0; i < 6; i += 1) {
      const o = actx.createOscillator(), g = actx.createGain();
      o.type = 'square';
      o.frequency.value = i % 2 ? 660 : 980;
      const t = t0 + i * 0.22;
      g.gain.setValueAtTime(0, t);
      g.gain.linearRampToValueAtTime(0.12 * vol, t + 0.02);
      g.gain.linearRampToValueAtTime(0, t + 0.2);
      o.connect(g).connect(actx.destination);
      o.start(t);
      o.stop(t + 0.21);
    }
  } catch (e) { /* audio blocked */ }
}

function cardHtml(o) {
  return `<div class="top"><span class="ic">${FI(o.icon)}</span><div class="tt"><small>${esc(o.kicker)}</small><b>${esc(o.title)}</b></div>
    <span class="cd">${o.left}<small>s</small></span></div><div class="bar5"><i style="transform:scaleX(${Math.max(0, Math.min(1, o.frac))})"></i></div>
    ${o.rows.map(([k, v]) => `<div class="kv"><span>${esc(k)}</span><b>${v}</b></div>`).join('')}`;
}

function removeCard(el) {
  if (!el || el._gone) return;
  el._gone = true;
  el.classList.add('out');
  setTimeout(() => { el.remove(); placeStack(); }, 220);
}

function drawPanics() {
  S.panics.forEach((p, id) => {
    if (!p.el || !p.el.isConnected) {
      p.el = document.createElement('div');
      p.el.className = 'ncard beat';
      stackEl.appendChild(p.el);
    }
    const left = Math.max(0, Math.ceil((p.until - now()) / 1000));
    const rows = p.me ? [['Status', 'Your channel and responders can see you'], ['Cancel', 'Press your panic key again']]
      : [['Callsign', esc(p.cs || '—')], ['Channel', esc(p.label || '—')], ['Distance', distOf(p) || '—']];
    const html = cardHtml({ icon: 'triangle-exclamation', kicker: p.me ? 'Your panic is active' : 'Panic button', title: p.name, left, frac: left / (p.ttl0 || 60), rows });
    if (p.el._h !== html) { p.el._h = html; p.el.innerHTML = html; }
  });
  stackEl.querySelectorAll('.ncard.beat').forEach((el) => {
    let keep = false;
    S.panics.forEach((p) => { if (p.el === el) keep = true; });
    if (!keep) removeCard(el);
  });
  placeStack();
  clearInterval(panicTimer);
  if (S.panics.size) {
    panicTimer = setInterval(() => {
      S.panics.forEach((p, id) => { if (now() >= p.until) S.panics.delete(id); });
      drawPanics();
      if (!S.panics.size) render();
    }, 1000);
  }
}

// ── join requests (owner): timer cards in the stack ────────────────
let reqTimer = null;
function drawReqs() {
  const t = now();
  const cmd = (S.commands && S.commands.accept) || 'radioaccept';
  const deny = (S.commands && S.commands.deny) || 'radiodeny';
  S.reqs.forEach((r, id) => {
    if (t >= r.until) { removeCard(r.el); S.reqs.delete(id); return; }
    if (!r.el || !r.el.isConnected) {
      r.el = document.createElement('div');
      r.el.className = 'ncard info req';
      stackEl.appendChild(r.el);
    }
    const left = Math.ceil((r.until - t) / 1000);
    const html = cardHtml({ icon: 'user-lock', kicker: 'Join request', title: r.name, left, frac: left / (r.ttl0 || 60),
      rows: [['Let them in', `<code>/${esc(cmd)} ${id}</code>`], ['Turn them away', `<code>/${esc(deny)} ${id}</code>`]] });
    if (r.el._h !== html) { r.el._h = html; r.el.innerHTML = html; }
  });
  stackEl.querySelectorAll('.ncard.req').forEach((el) => {
    let keep = false;
    S.reqs.forEach((r) => { if (r.el === el) keep = true; });
    if (!keep) removeCard(el);
  });
  placeStack();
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
  if (v === cur() && code === 'down' && was !== 'down' && S.set.showActivity) feedToast('heart-pulse', `${feedName(m)} is down`, 'warning', 5000);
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
      if (fresh && v === cur() && d.m.id !== S.me) { feedToast('user-plus', `${feedName(d.m)} joined the channel`); blip([660, 990]); poke(3500); }
    });
    render();
    refreshChannelTab();
  },
  del(d) {
    const id = Number(d.id);
    viewsFor(d.key).forEach((v) => {
      const m = v.members.get(id);
      v.members.delete(id);
      v.order.delete(id);
      v.talk.delete(id);
      if (m && v === cur()) { feedToast('user-minus', `${feedName(m)} left the channel`); blip([740, 440]); poke(3500); }
    });
    S.avatars.delete(id);
    S.shots.delete(id);
    render();
    refreshChannelTab();
  },
  upd(d) {
    viewsFor(d.key).forEach((v) => { if (v.members.has(Number(d.m.id))) addMember(v, d.m); });
    render();
    refreshChannelTab();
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
    feedToast('location-crosshairs', `${feedName(m)} pinged a spot ${distOf({ d: d.d, a: d.a })}`);
    blip([880, 1320, 880]);
    const t = tiles.get(m.id);
    if (t) { retrigger(t._pf, 'ping'); setTimeout(() => t._pf.classList.remove('ping'), 2100); }
    poke(4000);
  },
  panic(d) {
    const id = Number(d.id);
    if (d.off) S.panics.delete(id);
    else {
      const prev = S.panics.get(id);
      S.panics.set(id, { ...d, until: now() + (Number(d.ttl) || 60) * 1000, el: prev && prev.el, ttl0: prev ? prev.ttl0 : (Number(d.ttl) || 60) });
      if (!prev && !d.update && !d.me) alarm();
    }
    drawPanics();
    render();
    poke(8000);
  },
  req(d) {
    if (!d.r) return;
    const old = S.reqs.get(Number(d.r.id));
    S.reqs.set(Number(d.r.id), { name: d.r.name, until: now() + (Number(d.r.ttl) || 60) * 1000, ttl0: Number(d.r.ttl) || 60, el: old && old.el });
    drawReqs();
    blip([520, 780]);
    poke(6000);
  },
  chaninfo(d) {
    S.chan = d.d || null;
    if (S.chan && S.chan.requests) {
      const keep = new Map(S.reqs);
      S.reqs.clear();
      arr(S.chan.requests).forEach((r) => { const o = keep.get(Number(r.id)); S.reqs.set(Number(r.id), { name: r.name, until: now() + (Number(r.left) || 0) * 1000, ttl0: o ? o.ttl0 : (Number(r.left) || 60), el: o && o.el }); });
      keep.forEach((o, id) => { if (!S.reqs.has(id)) removeCard(o.el); });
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
  notify(d) { notify({ type: d.type, title: d.title, msg: d.msg, life: d.life, icon: d.icon }); },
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
  Preview.people.forEach((p, i) => addMember(v, { ...p, id: i === 0 ? (S.me || 1) : p.id }));
  S.views.set('p:preview', v);
  Preview.loop(v);
  render();
}
function stopPreview() {
  if (!S.preview) return;
  S.preview = false;
  S.views.delete('p:preview');
  Preview.stop();
}

// sample members for the in-game preview (settings open while not on a channel)
const Preview = {
  people: [
    { id: 1, name: 'You', act: 'walk' },
    { id: 7, name: 'Alex Rivera', cs: 'A-12', tag: 'LSPD', color: '#3b82f6', act: 'car', actx: 'Police Cruiser', btag: 'K9', bicon: 'dog', bcolor: '#3b82f6' },
    { id: 12, name: 'Jordan Hale', tag: 'EMS', color: '#e5a50a', act: 'run' },
    { id: 31, name: 'Sam Okafor', act: 'heli', actx: 'Maverick', actp: true },
    { id: 4, name: 'Riley Chen', act: 'phone' },
  ],
  acts: ['walk', 'run', 'car', 'moto', 'boat', 'heli', 'drink', 'phone', 'idle', 'swim'],
  guns: [['WEAPON_CARBINERIFLE', 'Carbine Rifle', 'rifle'], ['WEAPON_PISTOL', 'Pistol', 'pistol']],
  timer: null,
  stop() { clearTimeout(this.timer); this.timer = null; },
  loop(v) {
    this.stop();
    const tick = () => {
      const ids = [...v.members.keys()];
      const pick = () => ids[(Math.random() * ids.length) | 0];
      const r = Math.random();
      if (r < 0.4 && v.talk.size < 3) setTalk(v, pick(), true);
      else if (r < 0.7 && v.talk.size) setTalk(v, [...v.talk.keys()][(Math.random() * v.talk.size) | 0], false);
      else if (r < 0.82) { const g = this.guns[(Math.random() * this.guns.length) | 0]; onShot(v, pick(), { w: g[0], label: g[1], class: g[2], n: 2 }); }
      else setAct(v, pick(), this.acts[(Math.random() * this.acts.length) | 0]);
      render();
      this.timer = setTimeout(tick, 800 + Math.random() * 1200);
    };
    this.timer = setTimeout(tick, 600);
  },
};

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

const NI = {
  sliders: FI('sliders'), palette: FI('palette'), drop: FI('droplet'), move: FI('up-down-left-right'), list: FI('list'),
  bolt: FI('bolt'), sound: FI('volume-high'), user: FI('user'), radio: FI('tower-broadcast'), eye: FI('eye'), check: FI('check'),
  reset: FI('rotate-left'), lock: FI('lock'), tag: FI('tag'), hide: FI('eye-slash'), mute: FI('volume-xmark'), kick: FI('right-from-bracket'),
  people: FI('users'), chart: FI('chart-simple'), ref: FI('rotate'), warn: FI('triangle-exclamation'), play: FI('play'), save: FI('floppy-disk'),
  search: FI('magnifying-glass'), layers: FI('layer-group'), user_lock: FI('user-lock'), mic: FI('microphone'),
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
function markDirty(on = true) {
  dirty = on;
  const st = $('#st-state');
  st.textContent = on ? 'Unsaved changes' : 'All changes saved';
  st.classList.toggle('dirty', on);
}
function save() {
  return post('save', S.set).then(() => { S.snap = clone(S.set); markDirty(false); toast('Changes saved'); });
}
function setOpt(k, v) {
  S.set[k] = v;
  applySettings();
  markDirty();
}
function toast(text) { notify({ type: 'success', msg: text, life: 2500 }); }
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
const segc = (k, opts) => `<div class="seg">${opts.map(([v, l]) => `<button data-segc="${k}" data-v="${v}" class="${S.set[k] === v ? 'on' : ''}">${l}</button>`).join('')}</div>`;
const pct = (v) => Math.round(v * 100) + '%';
const rng = (k, mn, mx, st, f) => `<div class="rng"><input type="range" data-rng="${k}" data-f="${f}" min="${mn}" max="${mx}" step="${st}" value="${S.set[k]}"><span>${FMT[f](S.set[k])}</span></div>`;
const FMT = { pct, px: (v) => v + ' px', n: (v) => String(v), s: (v) => v + 's' };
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
const B = (l, t, w, h, teal, extra) => `<span class="blk${teal ? ' t' : ''}" style="left:${U(l)};top:${U(t)};width:${U(w)};height:${U(h)};${extra || ''}"></span>`;
function pvLayout(v) {
  const bar = v !== 'list' ? B(48, 14, 70, 9, true) + B(58, 26, 50, 3, false, 'opacity:.6') : '';
  const list = v !== 'bar' ? B(128, 30, 30, 4, true) + B(128, 38, 30, 4) + B(128, 46, 26, 4) + B(128, 54, 28, 4) : '';
  return `<span class="scr"></span>${bar}${list}`;
}
function pvBar(v) {
  const d = (n, t) => Array.from({ length: n }, (_, i) => `<span class="dot${i < t ? ' t' : ''}"></span>`).join('');
  if (v === 'slim') return `<div class="row1" style="left:${U(12)};top:${U(36)}"><span class="dot t"></span><span class="ln" style="width:${U(30)}"></span><span class="ln s" style="width:${U(22)}"></span>${d(4, 1)}</div>`;
  if (v === 'dock') return `<div class="row1" style="left:${U(22)};top:${U(28)};gap:${U(9)}">${['t', '', '', ''].map((t) => `<span style="display:flex;flex-direction:column;align-items:center;gap:${U(4)}"><span class="dot ${t}" style="width:${U(16)};height:${U(16)}"></span><span class="ln s" style="width:${U(14)}"></span></span>`).join('')}</div>`;
  return `<div class="row1" style="left:${U(10)};top:${U(22)}"><span class="dot t" style="width:${U(26)};height:${U(26)}"></span><span style="display:flex;flex-direction:column;gap:${U(4)}"><span class="ln" style="width:${U(44)};background:var(--t)"></span><span class="ln" style="width:${U(56)};height:${U(5)}"></span><span class="ln s" style="width:${U(36)}"></span></span></div><div class="row1" style="right:${U(10)};top:${U(30)}">${d(4, 2)}</div>`;
}
function pvList(v) {
  const rows = (n, fn) => Array.from({ length: n }, (_, i) => fn(i)).join('');
  if (v === 'overlay') return rows(3, (i) => `<div class="row1" style="left:${U(30)};top:${U(16 + i * 20)}"><span class="dot${i === 0 ? ' t' : ''}" style="width:${U(13)};height:${U(13)}"></span><span style="height:${U(11)};width:${U(48 - i * 8)};border-radius:${U(3)};background:rgba(0,0,0,.55)"></span></div>`);
  if (v === 'compact') return rows(5, (i) => `<div class="row1" style="left:${U(26)};top:${U(14 + i * 12)}"><span class="dot${i === 0 ? ' t' : ''}" style="width:${U(7)};height:${U(7)}"></span><span class="ln" style="width:${U(50 - i * 5)}"></span><span class="ln s" style="width:${U(10)}"></span></div>`);
  if (v === 'cards') return rows(3, (i) => `<div class="row1" style="left:${U(20)};right:${U(20)};top:${U(12 + i * 22)};height:${U(18)};padding:0 ${U(5)};border-radius:${U(4)};background:rgba(8,9,10,.6);border-left:${U(2)} solid ${i === 0 ? 'var(--t)' : 'rgba(255,255,255,.3)'}"><span class="dot${i === 0 ? ' t' : ''}" style="width:${U(9)};height:${U(9)}"></span><span class="ln" style="width:${U(38)}"></span></div>`);
  return rows(3, (i) => `<div class="row1" style="left:${U(24)};top:${U(14 + i * 21)}"><span class="dot${i === 0 ? ' t' : ''}" style="width:${U(13)};height:${U(13)}"></span><span style="display:flex;flex-direction:column;gap:${U(3)}"><span class="ln" style="width:${U(52 - i * 6)}"></span><span class="ln s" style="width:${U(28)};background:var(--t)"></span></span></div>`);
}
const pvSkin = (v) => `<div class="mbar ${v}"><span class="pp"></span><span class="tx"><i></i><i></i></span></div>`;
const pvShape = (clip) => `<div class="face" style="--clip:${clip}"><i></i></div>`;
const pvTalk = (v) => `<div class="talk"><span class="ptk"><i></i></span>${v === 'wave' ? '<span class="wv"><b></b><b></b><b></b><b></b><b></b></span>' : v === 'noise' ? '<span class="nz"><b></b><b></b><b></b></span>' : ''}</div>`;

// ── navigation ──
function drawNav() {
  const visible = TABS.filter((t) => t[0] !== 'admin' || S.isAdmin);
  const groupOf = [];
  let g = null;
  visible.forEach((t) => { if (t[4]) g = t[4]; groupOf.push(g); });
  let h = '';
  visible.forEach(([id, label, icon, , group], i) => {
    if (group) h += `<div class="grp">${group}<em>${groupOf.filter((x) => x === group).length}</em></div>`;
    const badge = id === 'channel' && S.reqs.size ? `<span class="cnt">${S.reqs.size}</span>` : '';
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
  drawNav();
  const scroll = stBody.scrollTop;
  if (!S.allow && t[0] !== 'channel' && t[0] !== 'admin') {
    stBody.innerHTML = `<div class="empty">${NI.lock}<span>Player settings are turned off on this server.</span></div>`;
    return;
  }
  const fn = { general: tabGeneral, style: tabStyle, colours: tabColours, size: tabSize, roster: tabRoster, activity: tabActivity, sound: tabSound, profiles: tabProfiles, channel: drawChannelBody, admin: drawAdminBody }[t[0]];
  stBody.innerHTML = `<p class="desc" style="margin-top:${U(20)}">${esc(t[3])}</p>` + fn();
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
      opt('Hide or show the list', 'Hold the key', `<span class="kb">${esc(S.key || 'unbound')}</span>`)
      + opt('Expand the full roster', 'Tap the key', `<span class="kb">${esc(S.key || 'unbound')}</span>`)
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
      + opt('Drag it yourself', 'Move both, scroll to resize each one', `<button class="btn" data-act="move">${NI.move}Edit layout</button>`)
      + opt('Snap to guides', 'Snap to the screen centre and edges while dragging', tg('snap'))
      + opt('Reset positions', 'Back to the default spots', `<button class="btn" data-act="resetpos">${NI.reset}Reset</button>`));
}

function tabRoster() {
  const v = cur();
  const hidden = v ? [...v.members.keys()].filter((id) => S.hiddenIds.has(id)).length : 0;
  return sec('Order',
    opt('Sort members by', 'Talkers still go first when that is on', segc('sortMode', [['join', 'Joined'], ['name', 'Name'], ['callsign', 'Callsign'], ['distance', 'Distance']]))
    + opt('Your own row', '', segc('selfMode', [['first', 'First'], ['order', 'In order'], ['hide', 'Hidden']])))
    + sec('On each member', chipT([['showServerId', 'Server ID', 'list'], ['showCallsign', 'Callsign', 'radio'], ['showJob', 'Job tag', 'people'], ['showTags', 'Boss tag', 'tag'], ['showDistance', 'Distance', 'move']]))
    + sec('On the bar', chipT([['showHeader', 'Channel header'], ['showFreq', 'Frequency'], ['showTimer', 'Talk timer'], ['showHint', 'Key hint'], ['showMeta', 'Info line'], ['showCount', 'Member count']]))
    + sec('Hidden players', opt(`${hidden} hidden on this channel`, 'Hide or mute people from the Channel tab', `<button class="btn" data-act="tochannel">${NI.people}Open Channel</button>`));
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
      + optCol('Blip volume', '', `<div class="acts" style="flex-wrap:nowrap">${rng('volume', 0, 1, 0.05, 'pct')}<button class="btn sm" data-act="testblip">${NI.play}Test</button></div>`)
      + optCol('Panic and ping volume', '', `<div class="acts" style="flex-wrap:nowrap">${rng('alertVolume', 0, 1, 0.05, 'pct')}<button class="btn sm" data-act="testalarm">${NI.play}Test</button></div>`));
}

function tabProfiles() {
  return sec('Saved looks', [1, 2, 3].map((n) => {
    const p = profiles[String(n)];
    return `<div class="lrow"><span class="av">${n}</span><div class="rt"><b>${p ? esc(p.name) : 'Empty slot'}</b><span>${p ? 'Saved look' : 'Save your current look here'}</span></div>
      <input class="input" data-pname="${n}" maxlength="20" placeholder="Name" value="${p ? esc(p.name) : ''}" style="width:${U(130)}">
      <button class="btn sm" data-psave="${n}">Save</button>${p ? `<button class="btn pri sm" data-pload="${n}">Load</button><button class="btn danger sm" data-pdel="${n}">Delete</button>` : ''}</div>`;
  }).join(''))
    + sec('Share a look', `<p class="desc">Export your look as a code friends can import. Positions stay yours.</p>
      <div class="acts"><button class="btn" id="c-export">Export code</button><button class="btn pri" id="c-import">Import code</button></div>
      <textarea class="input" id="c-code" rows="3" placeholder="Paste a look code here, then Import" spellcheck="false" style="margin-top:${U(10)}"></textarea>`)
    + sec('Reset', opt('Reset everything', 'All settings back to the server defaults', `<button class="btn danger" data-act="resetall">${NI.reset}Reset to default</button>`));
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
  stModal.innerHTML = `<div class="box"><div class="mb"><span class="mi${danger ? ' bad' : ''}">${danger ? FI('trash-can') : NI.warn}</span><div><h4>${esc(title)}</h4><p>${esc(text)}</p></div></div>
    <div class="mf">${extra ? `<button class="btn danger" data-m="extra">${esc(extra[0])}</button>` : ''}<button class="btn" data-m="no">Keep editing</button><button class="${danger ? 'btn danger' : 'btn pri'}" data-m="ok">${esc(okLabel)}</button></div></div>`;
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
  if (!v || v.key === 'preview' || v.watch) return `<div class="empty">${NI.radio}<span>You are not on a radio channel</span></div>`;
  const c = S.chan && S.chan.key === v.key ? S.chan : null;
  const owner = c && c.isOwner;
  const lock = (c && c.lock) || v.meta.lock || false;
  const canLock = S.features.locks && owner && (!c || c.lockable !== false);
  const viewer = S.viewer || {};
  const members = [...v.members.values()].sort((a, b) => v.order.get(a.id) - v.order.get(b.id));
  const reqs = [...S.reqs.entries()];
  const hist = (S.history.get(v.key) || []).slice(-10).reverse();

  return `<div class="stats">
      <div class="stat"><span>${esc(v.meta.label)}</span><b>${esc(v.meta.freq || v.key)}</b></div>
      <div class="stat"><span>On channel</span><b>${total(v)}</b></div>
      <div class="stat"><span>Owner · ${esc((c && c.ownerName) || '—')}</span><b>${lock === 'password' ? 'Password' : lock ? 'Locked' : 'Open'}</b></div>
    </div>`
    + (canLock ? sec('Lock', opt('Who can join', 'Approve sends you a request each time someone tunes in', `<div class="seg">${[['off', 'Open'], ['approve', 'Approve joins'], ['password', 'Password']].map(([m, l]) => `<button data-lock="${m}" class="${(lock || 'off') === m ? 'on' : ''}">${l}</button>`).join('')}</div>`)
      + opt('Password', 'Players join with /radiopass', `<div class="acts"><input class="input" id="ch-pw" type="password" maxlength="24" placeholder="New password" style="width:${U(150)}"><button class="btn pri sm" data-lock="password">Set</button></div>`)) : '')
    + (owner && reqs.length ? sec('Join requests', reqs.map(([id, r]) => `<div class="lrow req"><span class="av">${esc(initials(r.name))}</span><div class="rt"><b>${esc(r.name)}</b><span>#${id} · expires in ${Math.max(0, Math.ceil((r.until - now()) / 1000))}s</span></div>
        <button class="btn pri sm" data-acc="${id}">Accept</button><button class="btn danger sm" data-den="${id}">Deny</button></div>`).join('')) : '')
    + sec('Members', members.map((m) => memberRow(m, owner, lock, viewer)).join(''), `${members.length}`)
    + (S.set.history ? sec('Recent transmissions', hist.length ? `<table class="tbl"><tr><th>Speaker</th><th class="n">Length</th><th class="n">When</th></tr>${hist.map((t) => `<tr><td><b>${esc(t.name)}</b></td><td class="n">${clock(t.dur)}</td><td class="n">${ago(now() - t.at)} ago</td></tr>`).join('')}</table>` : `<div class="empty">${NI.sound}<span>Quiet so far</span></div>`) : '');
}

function memberRow(m, owner, lock, viewer) {
  const me = m.id === S.me;
  const canTag = S.features.tags && (viewer.admin || (viewer.tagger && m.job && m.job === viewer.job));
  const presets = arr(viewer.presets);
  const sub = [m.cs, '#' + m.id, m.act && m.act !== 'idle' ? actLabel(m) : null].filter(Boolean).join(' · ');
  let h = `<div class="lrow">${avHtml(m)}<div class="rt"><b>${esc(m.name)}${me ? ' <span class="badge">You</span>' : ''}${m.btag ? ` <span class="badge warn">${esc(m.btag)}</span>` : ''}</b><span>${esc(sub)}</span></div>
    <div class="acts">
      ${canTag ? `<button class="btn icon sm" title="Tag" data-tagopen="${m.id}">${NI.tag}</button>` : ''}
      ${!me ? `<button class="btn icon sm warn ${S.hiddenIds.has(m.id) ? 'on' : ''}" title="Hide from my list" data-hide="${m.id}">${NI.hide}</button>` : ''}
      ${!me && (viewer.source || 'pma') === 'pma' ? `<button class="btn icon sm ${S.muted.has(m.id) ? 'on' : ''}" title="Mute on my radio" data-mute="${m.id}">${NI.mute}</button>` : ''}
      ${!me && owner && (lock || viewer.admin) ? `<button class="btn icon sm danger" title="Remove from channel" data-kick="${m.id}">${NI.kick}</button>` : ''}
    </div></div>`;
  if (S.tagOpen === m.id && canTag) {
    h += `<div class="tagbox">${presets.map((p) => `<button class="chip" data-preset="${esc(p[0])}" data-icon="${esc(p[1])}">${TAGI[p[1]] || ''}${esc(p[0])}</button>`).join('')}
      <input class="input" id="tag-text" maxlength="12" placeholder="Custom tag" value="${esc(m.btag || '')}" style="width:${U(120)}">
      <select id="tag-icon">${Object.keys(TAGI).map((k) => `<option value="${k}" ${m.bicon === k ? 'selected' : ''}>${k}</option>`).join('')}</select>
      <button class="btn pri sm" id="tag-save">Save</button>${m.btag ? '<button class="btn danger sm" id="tag-clear">Clear</button>' : ''}</div>`;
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
      <div class="stat"><span>Live channels</span><b>${chans.length}</b></div>
      <div class="stat"><span>On the radio</span><b>${players}</b></div>
      <div class="stat"><span>Monitoring</span><b>${S.watching ? esc(S.watching) : '—'}</b></div>
    </div>`
    + sec('Channels', `<div class="acts" style="margin-bottom:${U(10)};flex-wrap:nowrap"><input class="input" id="adm-q" placeholder="Search channel, player, ID or callsign" value="${esc(S.admFilter)}" style="flex:1"><button class="btn" data-adm="refresh">${NI.ref}Refresh</button></div>
      ${chans.filter(match).map(chanCard).join('') || `<div class="empty">${NI.radio}<span>Nobody is on the radio</span></div>`}`)
    + (top.length ? sec('Talk time · this session', `<table class="tbl"><tr><th>Player</th><th style="width:34%"></th><th class="n">Talk</th><th class="n">TX</th></tr>
      ${top.slice(0, 10).map((p) => `<tr class="${p.online ? '' : 'offl'}"><td><b>${esc(p.name)}</b>${p.id ? ` · #${p.id}` : ''}</td><td><div class="meter" style="width:${Math.round(p.talk / max * 100)}%"></div></td><td class="n">${fmt(p.talk)}</td><td class="n">${p.tx}</td></tr>`).join('')}</table>
      ${arr(st.channels).length ? `<table class="tbl" style="margin-top:${U(14)}"><tr><th>Channel</th><th class="n">Talk</th><th class="n">TX</th></tr>${arr(st.channels).slice(0, 6).map((c) => `<tr><td><b>${esc(c.label)}</b> · ${esc(c.key)}</td><td class="n">${fmt(c.talk)}</td><td class="n">${c.tx}</td></tr>`).join('')}</table>` : ''}`) : '');
}

function chanCard(c) {
  const open = S.admOpen.has(c.key);
  const watched = S.watching === c.key;
  return `<div class="chc${watched ? ' watched' : ''}" data-key="${esc(c.key)}" style="--cc:${esc(c.color || '#08afa2')}">
    <div class="chc-h"><div class="t"><b>${esc(c.label)}</b><small>${esc(c.freq)} · ${esc(header(c))}${c.hidden ? ' · roster hidden' : ''}${c.custom ? ' · renamed' : ''}</small></div>
      <span class="badge ${c.count ? '' : 'mute'}">${c.count} on</span>
      <button class="btn sm ${watched ? 'on' : ''}" data-watch="${esc(c.key)}">${NI.eye}${watched ? 'Stop' : 'Monitor'}</button></div>
    ${open ? `<div class="chc-b">${arr(c.members).map((m) => `<div class="lrow"><span class="av">${esc(initials(m.name))}</span><div class="rt"><b>${esc(m.name)}</b><span>${[m.cs, '#' + m.id].filter(Boolean).join(' · ')}</span></div>
        <div class="acts"><input class="input" type="number" min="0.01" step="0.01" placeholder="Channel" style="width:${U(90)}"><button class="btn sm" data-move="${m.id}">Move</button><button class="btn danger sm" data-kickadm="${m.id}">Kick</button></div></div>`).join('')}
      <div class="acts" style="margin-top:${U(8)};flex-wrap:nowrap"><input class="input" maxlength="24" placeholder="Rename channel" value="${c.custom ? esc(c.label) : ''}" style="flex:1"><button class="btn pri sm" data-rename="${esc(c.key)}">Rename</button>${c.custom ? `<button class="btn sm" data-unname="${esc(c.key)}">Reset</button>` : ''}</div></div>` : ''}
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
  if (S.panel && !S.moving && stModal.hidden && (e.ctrlKey || e.metaKey)) {
    const k = e.key.toLowerCase();
    if (k === 's') { e.preventDefault(); save(); return; }
    if (k === 'e') { e.preventDefault(); startMove(); return; }
  }
  if (e.key !== 'Escape') return;
  if (!stModal.hidden) { stModal.hidden = true; stModal.innerHTML = ''; return; }
  if (S.moving) endMove();
  else if (S.panel) closePanel();
});

// Browser preview: no game here, so mock.js plays Lua (sample data for
// every NUI callback and message). In game this never loads.
if (IN_GAME) {
  post('ready');
} else {
  const m = document.createElement('script');
  m.src = 'js/mock.js';
  document.body.appendChild(m);
}

})();
