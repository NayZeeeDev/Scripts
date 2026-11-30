/* ═══════════════════════════════════════════════════════════
   NAYZEEE RADIO LIST · NUI
   Event driven: Lua sends roster diffs and talk states, this
   file keeps one view per channel and only touches the DOM
   nodes that changed. Timers run only while someone talks.
   ═══════════════════════════════════════════════════════════ */
'use strict';
(() => {

const IN_GAME = typeof window.GetParentResourceName === 'function';
const RES = IN_GAME ? window.GetParentResourceName() : 'nayzeee-radiolist';
const $ = (s, r = document) => r.querySelector(s);
const now = () => performance.now();
const esc = (t) => String(t == null ? '' : t).replace(/[&<>"']/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));

function post(name, data) {
  if (!IN_GAME) return Promise.resolve(Demo.post(name, data));
  return fetch(`https://${RES}/${name}`, { method: 'POST', headers: { 'Content-Type': 'application/json; charset=UTF-8' }, body: JSON.stringify(data || {}) })
    .then((r) => r.json()).catch(() => null);
}

const ICON = {
  ant: '<svg class="ic" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.75" stroke-linecap="round" stroke-linejoin="round"><circle cx="12" cy="10" r="2"/><path d="M12 12v9M9 21h6M8.3 6.3a5.2 5.2 0 0 0 0 7.4M15.7 6.3a5.2 5.2 0 0 1 0 7.4M5.5 3.5a9.2 9.2 0 0 0 0 13M18.5 3.5a9.2 9.2 0 0 1 0 13"/></svg>',
  lock: '<svg class="ic" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.75" stroke-linecap="round" stroke-linejoin="round"><path d="M5 11h14v8l-2 2H5z"/><path d="M8 11V8a4 4 0 0 1 8 0v3"/><path d="M12 15v2"/></svg>',
  eye: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.9" stroke-linecap="round" stroke-linejoin="round"><path d="M2 12s3.6-7 10-7 10 7 10 7-3.6 7-10 7S2 12 2 12z"/><circle cx="12" cy="12" r="3"/></svg>',
  move: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.9" stroke-linecap="round" stroke-linejoin="round"><path d="M12 3v18M3 12h18M9 6l3-3 3 3M9 18l3 3 3-3M6 9l-3 3 3 3M18 9l3 3-3 3"/></svg>',
  ref: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.9" stroke-linecap="round" stroke-linejoin="round"><path d="M20 11a8 8 0 0 0-14.3-4.9L4 8M4 4v4h4M4 13a8 8 0 0 0 14.3 4.9L20 16M20 20v-4h-4"/></svg>',
};

// ── settings ──────────────────────────────────────────────────────
const DEF = {
  layout: 'bar', scale: 1, opacity: 1, shape: 'cut', barTiles: 9, listRows: 12,
  showServerId: true, showCallsign: true, showJob: true, talkersFirst: true, leetHeader: true, glitch: true,
  feed: true, sounds: true, volume: 0.35, autoHide: false, autoHideLinger: 6, headshots: true, barPos: null, listPos: null,
};

const S = {
  set: { ...DEF }, me: 0, own: null, watch: null, views: new Map(), avatars: new Map(),
  hidden: false, paused: false, key: null, allow: true, holdMs: 450,
  expanded: false, listAll: false, moving: false, panel: false, tab: 'display',
  admin: null, watching: false, admOpen: new Set(), admFilter: '', showUntil: 0, preview: false,
};

const hud = $('#hud'), bar = $('#bar'), list = $('#list');
const lead = $('#lead'), leadAv = $('#lead-av'), nameEl = $('#bar-name'), metaEl = $('#bar-meta');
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

function ago(ms) {
  const s = Math.max(0, Math.round(ms / 1000));
  return s < 60 ? `${s}s` : `${Math.floor(s / 60)}m`;
}

function clock(ms) {
  const s = Math.floor(ms / 1000);
  return `${String(Math.floor(s / 60)).padStart(2, '0')}:${String(s % 60).padStart(2, '0')}`;
}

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
    for (let i = 0; i < text.length; i += 1) {
      out += (i < text.length * p || text[i] === ' ') ? text[i] : SCR[(Math.random() * SCR.length) | 0];
    }
    node.textContent = out;
    if (f < total) node._scr = setTimeout(step, 30);
    else node.textContent = text;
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
    talk: new Map(),          // id → start time
    lastLead: null, lastAt: 0, leadSig: '',
  };
}

function addMember(v, m) {
  const id = Number(m.id);
  m.id = id;
  if (!v.order.has(id)) { v.seq += 1; v.order.set(id, v.seq); }
  v.members.set(id, m);
}

const arr = (x) => (Array.isArray(x) ? x : (x && typeof x === 'object' ? Object.values(x) : []));
function viewsFor(key) {
  const out = [];
  if (S.own && S.own === key && S.views.get('o:' + key)) out.push(S.views.get('o:' + key));
  if (S.watch && S.watch === key && S.views.get('w:' + key)) out.push(S.views.get('w:' + key));
  return out;
}
const cur = () => (S.watch && S.views.get('w:' + S.watch)) || (S.own && S.views.get('o:' + S.own)) || (S.preview && S.views.get('p:preview')) || null;
const total = (v) => (v.meta.hidden ? Math.max(v.count, v.members.size) : v.members.size);

function talkers(v) {
  return [...v.talk.entries()].sort((a, b) => a[1] - b[1]).map((e) => e[0]);
}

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

// ── avatars ───────────────────────────────────────────────────────
function setAv(node, m, size) {
  const img = (S.set.headshots && S.avatars.get(m.id)) || m.av || null;
  const sig = img ? 'i' + img : 'm' + m.name + (m.color || '');
  if (node._sig === sig) return;
  node._sig = sig;
  node.className = 'av';
  node.style.setProperty('--avs', size + 'px');
  if (m.color) {
    node.style.setProperty('--av-hi', rgba(m.color, 0.55));
    node.style.setProperty('--av-lo', rgba(m.color, 0.08));
  } else {
    node.style.removeProperty('--av-hi');
    node.style.removeProperty('--av-lo');
  }
  if (img) {
    node.removeAttribute('data-mono');
    node.innerHTML = `<img alt="" src="${esc(img)}">`;
    const im = node.firstChild;
    im.onerror = () => { node._sig = ''; S.avatars.delete(m.id); im.remove(); node.setAttribute('data-mono', initials(m.name)); };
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

function makeTile(m) {
  const t = document.createElement('div');
  t.className = 'tile in';
  t.innerHTML = '<div class="av"></div><span class="id"></span><span class="jb"></span><span class="eq"><i></i><i></i><i></i></span>';
  t.addEventListener('animationend', () => t.classList.remove('in'), { once: true });
  strip.appendChild(t);
  return t;
}

function drawStrip(v) {
  const all = ordered(v);
  const max = Math.max(3, S.set.barTiles | 0);
  const shown = all.slice(0, max);
  const extra = total(v) - shown.length;
  const leadId = talkers(v)[0];
  const keep = new Set();

  shown.forEach((m, i) => {
    let t = tiles.get(m.id);
    if (!t) { t = makeTile(m); tiles.set(m.id, t); }
    t.classList.remove('gone');
    t.style.setProperty('--i', i);
    t.classList.toggle('talk', v.talk.has(m.id));
    t.classList.toggle('me', m.id === S.me);
    t.classList.toggle('lead1', m.id === leadId);
    t.style.setProperty('--jc', m.color || 'transparent');
    t.children[1].textContent = m.id;
    setAv(t.firstChild, m, 44);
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
      overTile.innerHTML = '<div class="av"></div>';
      strip.appendChild(overTile);
    }
    overTile.style.setProperty('--i', n);
    overTile.firstChild.textContent = '+' + extra;
    n += 1;
  } else if (overTile) {
    overTile.remove();
    overTile = null;
  }
  strip.style.width = Math.max(46, n * 52 - 6) + 'px';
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

  const name = enc ? 'ENCRYPTED' : who ? who.name : (v.meta.label || header(v.meta));
  const changed = sig.slice(1) !== v.leadSig.slice(1) || (v.leadSig[0] === 'C') !== (sig[0] === 'C');
  if (enc) setAvIcon(leadAv, 'lock');
  else if (who) setAv(leadAv, who, 74);
  else setAvIcon(leadAv, 'ant');

  nameEl.classList.toggle('dim', !on && !who);
  nameEl.classList.toggle('enc', enc);
  if (changed || nameEl.dataset.text !== name) {
    nameEl.dataset.text = name;
    if (changed && on) {
      scramble(nameEl, name);
      glitch(nameEl);
      if (S.set.glitch) { lead.classList.remove('swap'); void lead.offsetWidth; lead.classList.add('swap'); }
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

function drawMeta(v, ids, who, enc) {
  let h = '';
  if (ids.length) {
    if (enc) h += '<span class="cs hot">SIGNAL LOCKED</span>';
    else if (who) h += chips(who, { hot: true });
    if (ids.length > 1) h += `<span class="air">+${ids.length - 1} ON AIR</span>`;
    h += `<span class="sep"></span><span class="tmr">${clock(now() - v.talk.get(ids[0]))}</span>`;
  } else if (who) {
    h += '<span>LAST TX</span>' + chips(who) + `<span class="sep"></span><span class="tmr">${ago(now() - v.lastAt)} ago</span>`;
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
  const hint = $('#bar-hint');
  hint.classList.toggle('nokey', !S.key);
  $('#bar-key').textContent = S.key || '';
  drawStrip(v);
  drawLead(v);
  if (S.expanded) drawExpanded(v);
}

// ── expanded roster (tap) ─────────────────────────────────────────
let xrTimer = null;
function rowHtml(m, v) {
  return `<div class="pic"><div class="av"></div></div><div class="nm"><b>${esc(m.name)}</b>${m.id === S.me ? '<span class="you">YOU</span>' : ''}</div>${chips(m)}<span class="eq"><i></i><i></i><i></i></span>`;
}
function drawExpanded(v) {
  const all = ordered(v);
  xr.hidden = false;
  xr.style.setProperty('--cols', all.length > 6 ? 2 : 1);
  xr.innerHTML = '<div class="xr-in"></div>';
  const inner = xr.firstChild;
  inner.style.setProperty('--cols', all.length > 6 ? 2 : 1);
  all.slice(0, 24).forEach((m) => {
    const r = document.createElement('div');
    r.className = 'row' + (v.talk.has(m.id) ? ' talk' : '') + (m.id === S.me ? ' me' : '');
    r.innerHTML = rowHtml(m, v);
    setAv(r.querySelector('.av'), m, 26);
    inner.appendChild(r);
  });
}
function toggleExpand() {
  const v = cur();
  if (!v) return;
  const barOn = S.set.layout !== 'list';
  clearTimeout(xrTimer);
  if (barOn) {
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

// ── side list ─────────────────────────────────────────────────────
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
      r.addEventListener('animationend', () => r.classList.remove('in'), { once: true });
      rowsEl.appendChild(r);
      rows.set(m.id, r);
    }
    const sig = m.name + '|' + m.cs + '|' + m.tag + '|' + m.flag + '|' + (m.id === S.me) + S.set.showCallsign + S.set.showJob + S.set.showServerId;
    if (r._sig !== sig) {
      r._sig = sig;
      r.innerHTML = rowHtml(m, v);
    }
    setAv(r.querySelector('.av'), m, 26);
    r.style.setProperty('--i', i);
    r.classList.remove('gone');
    r.classList.toggle('talk', v.talk.has(m.id));
    r.classList.toggle('me', m.id === S.me);
    keep.add(m.id);
  });
  rows.forEach((r, id) => {
    if (keep.has(id)) return;
    rows.delete(id);
    r.classList.add('gone');
    setTimeout(() => r.remove(), 240);
  });
  rowsEl.style.height = (shown.length * 36 + 6) + 'px';
  const extra = total(v) - shown.length;
  $('#list-more').textContent = extra > 0 ? `+${extra} more` : '';
}

// ── feed ──────────────────────────────────────────────────────────
function addFeed(name, joined) {
  if (!S.set.feed || S.set.layout === 'list') return;
  const line = document.createElement('div');
  line.className = 'fl' + (joined ? '' : ' left');
  line.innerHTML = `<i></i><b>${esc(String(name).toUpperCase())}</b> ${joined ? 'JOINED' : 'LEFT'}`;
  feed.prepend(line);
  while (feed.children.length > 3) feed.lastChild.remove();
  setTimeout(() => { line.classList.add('out'); setTimeout(() => line.remove(), 300); }, 3200);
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
  const anyTalk = v ? v.talk.size > 0 : false;
  const idle = S.set.autoHide && !anyTalk && !S.panel && !S.moving && !S.expanded && now() > S.showUntil;
  hud.classList.toggle('is-hidden', S.hidden && !S.panel && !S.moving);
  hud.classList.toggle('is-paused', S.paused && !S.panel);
  hud.classList.toggle('is-idle', idle);
  hud.classList.toggle('show-ids', S.set.showServerId);
  hud.classList.toggle('show-cs', S.set.showCallsign);
  hud.classList.toggle('show-jobs', S.set.showJob);
  bar.classList.toggle('out', !v || L === 'list');
  list.classList.toggle('out', !v || L === 'bar');
  clearTimeout(idleTimer);
  if (S.set.autoHide && !anyTalk && !idle) idleTimer = setTimeout(applyHud, Math.max(50, S.showUntil - now() + 20));
}

function applySettings() {
  const s = S.set;
  document.documentElement.dataset.shape = s.shape || 'cut';
  [bar, list].forEach((n) => { n.style.setProperty('--s', s.scale); n.style.setProperty('--o', s.opacity); });
  if (s.barPos) { bar.style.setProperty('--bx', s.barPos.x); bar.style.setProperty('--by', s.barPos.y); }
  else { bar.style.removeProperty('--bx'); bar.style.removeProperty('--by'); }
  list.classList.toggle('free', !!s.listPos);
  if (s.listPos) { list.style.setProperty('--lx', s.listPos.x); list.style.setProperty('--ly', s.listPos.y); }
  render();
}

function render() {
  const v = cur();
  if (!v) { drawnKey = null; wipe(); applyHud(); return; }
  const k = (v.watch ? 'w:' : 'o:') + v.key;
  if (drawnKey !== k) { wipe(); drawnKey = k; }
  drawBar(v);
  drawList(v);
  applyHud();
}

// ── messages from Lua ─────────────────────────────────────────────
const H = {
  config(d) {
    S.set = { ...DEF, ...(d.s || {}) };
    S.key = d.key || null;
    S.allow = d.allow !== false;
    S.holdMs = d.holdMs || 450;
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
      if (fresh && v === cur() && d.m.id !== S.me) { addFeed(d.m.name, true); blip([660, 990]); poke(3500); }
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
      if (m && v === cur()) { addFeed(m.name, false); blip([740, 440]); poke(3500); }
    });
    S.avatars.delete(id);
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
    if (S.panel && !cur()) startPreview();
    render();
  },
  talk(d) {
    const id = Number(d.id);
    viewsFor(d.key).forEach((v) => setTalk(v, id, !!d.on));
    if (d.on) poke();
    render();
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
  },
  admin(d) {
    S.admin = arr(d.admin);
    S.watching = d.watching || false;
    $('#tab-admin').hidden = false;
    if (S.panel && S.tab === 'admin') drawAdmin();
  },
};

function setTalk(v, id, on) {
  if (on) {
    if (!v.talk.has(id)) v.talk.set(id, now());
  } else if (v.talk.has(id)) {
    v.talk.delete(id);
    if (!v.talk.size) { v.lastLead = id; v.lastAt = now(); }
  }
}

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
  Demo.loop(v, true);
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

const LAYOUTS = [
  ['bar', 'Channel bar', '<svg viewBox="0 0 44 26"><rect width="44" height="26" rx="3"/><rect class="h" x="12" y="3" width="20" height="5" rx="1"/></svg>'],
  ['list', 'Side list', '<svg viewBox="0 0 44 26"><rect width="44" height="26" rx="3"/><rect class="h" x="33" y="7" width="8" height="12" rx="1"/></svg>'],
  ['both', 'Both', '<svg viewBox="0 0 44 26"><rect width="44" height="26" rx="3"/><rect class="h" x="12" y="3" width="20" height="5" rx="1"/><rect class="h" x="33" y="9" width="8" height="12" rx="1"/></svg>'],
];
const SHAPES = ['cut', 'twin', 'mirror', 'bevel', 'crest', 'flip', 'step', 'blade', 'notch', 'round'];
const SLIDERS = [
  ['scale', 'Size', 0.7, 1.4, 0.05, (v) => Math.round(v * 100) + '%'],
  ['opacity', 'Opacity', 0.4, 1, 0.05, (v) => Math.round(v * 100) + '%'],
  ['barTiles', 'Bar portraits', 3, 16, 1, (v) => v],
  ['listRows', 'List rows', 4, 30, 1, (v) => v],
  ['volume', 'Blip volume', 0, 1, 0.05, (v) => Math.round(v * 100) + '%'],
  ['autoHideLinger', 'Auto-hide after', 1, 30, 1, (v) => v + 's'],
];
const TOGGLES = [
  ['showServerId', 'Server IDs'], ['showCallsign', 'Callsigns'], ['showJob', 'Job tags'], ['talkersFirst', 'Talkers slide first'],
  ['leetHeader', 'H4CK3R header'], ['glitch', 'Glitch effects'], ['feed', 'Join / leave feed'], ['sounds', 'Join / leave blips'],
  ['autoHide', 'Only while talking'], ['headshots', 'Ped portraits'],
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
  pane.innerHTML = `
    <div class="grp"><h4>LAYOUT</h4><div class="seg">${LAYOUTS.map(([k, l, svg]) => `<button data-layout="${k}" class="${s.layout === k ? 'on' : ''}">${svg}${l}</button>`).join('')}</div></div>
    <div class="grp"><h4>CORNERS</h4><div class="shapes">${SHAPES.map((k) => `<button data-shape="${k}" class="${s.shape === k ? 'on' : ''}"><i></i>${k}</button>`).join('')}</div></div>
    <div class="grp"><h4>TUNING</h4>${SLIDERS.map(([k, l, mn, mx, st, f]) => `<div class="sl"><label>${l}</label><input type="range" data-k="${k}" min="${mn}" max="${mx}" step="${st}" value="${s[k]}"><output>${f(s[k])}</output></div>`).join('')}</div>
    <div class="grp"><h4>DETAILS</h4><div class="tg">${TOGGLES.map(([k, l]) => `<div class="sw ${s[k] ? 'on' : ''}" data-t="${k}"><span>${l}</span><i></i></div>`).join('')}</div></div>
    <div class="grp"><h4>POSITION</h4><div class="acts"><button class="btn" id="btn-move">${ICON.move}Move HUD</button><button class="btn" id="btn-pos">Reset positions</button></div></div>`;
  // shape buttons preview their own shape
  pane.querySelectorAll('.shapes button').forEach((b) => b.querySelector('i').setAttribute('data-shape', b.dataset.shape));
  pane.querySelectorAll('[data-layout]').forEach((b) => b.onclick = () => { setOpt('layout', b.dataset.layout); drawDisplay(); });
  pane.querySelectorAll('.shapes button').forEach((b) => b.onclick = () => { setOpt('shape', b.dataset.shape); drawDisplay(); });
  pane.querySelectorAll('input[type=range]').forEach((r) => {
    const def = SLIDERS.find((x) => x[0] === r.dataset.k);
    const paint = () => r.style.setProperty('--p', ((r.value - r.min) / (r.max - r.min)) * 100 + '%');
    paint();
    r.oninput = () => { paint(); r.nextElementSibling.textContent = def[5](Number(r.value)); setOpt(r.dataset.k, Number(r.value)); };
  });
  pane.querySelectorAll('.sw').forEach((t) => t.onclick = () => { const k = t.dataset.t; setOpt(k, !S.set[k]); t.classList.toggle('on', S.set[k]); });
  $('#btn-move').onclick = startMove;
  $('#btn-pos').onclick = () => { S.set.barPos = null; S.set.listPos = null; applySettings(); post('save', { ...S.set, barPos: false, listPos: false }); };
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

// ── move mode ─────────────────────────────────────────────────────
function startMove() {
  S.moving = true;
  panel.hidden = true;
  $('#mover').hidden = false;
  hud.classList.add('moving');
  if (S.set.layout === 'bar') list.classList.remove('out');
  if (S.set.layout === 'list') bar.classList.remove('out');
}
function endMove() {
  S.moving = false;
  hud.classList.remove('moving');
  $('#mover').hidden = true;
  panel.hidden = false;
  save();
  render();
}
$('#mover-done').onclick = endMove;

function draggable(node, onMove) {
  let start = null;
  node.addEventListener('pointerdown', (e) => {
    if (!S.moving) return;
    const r = node.getBoundingClientRect();
    start = { x: e.clientX, y: e.clientY, r };
    node.setPointerCapture(e.pointerId);
  });
  node.addEventListener('pointermove', (e) => {
    if (!start) return;
    const dx = e.clientX - start.x, dy = e.clientY - start.y;
    onMove(start.r, dx, dy);
  });
  node.addEventListener('pointerup', () => { start = null; });
}
draggable(bar, (r, dx, dy) => {
  const W = innerWidth, Hh = innerHeight;
  const cx = Math.min(W - r.width / 2, Math.max(r.width / 2, r.left + r.width / 2 + dx));
  const top = Math.min(Hh - r.height, Math.max(0, r.top + dy));
  S.set.barPos = { x: +(cx / W).toFixed(4), y: +(top / Hh).toFixed(4) };
  bar.style.setProperty('--bx', S.set.barPos.x);
  bar.style.setProperty('--by', S.set.barPos.y);
});
draggable(list, (r, dx, dy) => {
  const W = innerWidth, Hh = innerHeight;
  const x = Math.min(W - r.width, Math.max(0, r.left + dx));
  const y = Math.min(Hh - r.height, Math.max(0, r.top + dy));
  S.set.listPos = { x: +(x / W).toFixed(4), y: +(y / Hh).toFixed(4) };
  list.classList.add('free');
  list.style.setProperty('--lx', S.set.listPos.x);
  list.style.setProperty('--ly', S.set.listPos.y);
});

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
const Demo = {
  people: [
    { id: 12, name: 'Horatio Carlin', cs: '', tag: 'DEDSEC', color: '#08afa2' },
    { id: 7, name: 'Wrench', cs: 'W-01', tag: 'DEDSEC', color: '#08afa2' },
    { id: 31, name: 'Sitara Dhawan', cs: '', tag: 'DEDSEC', color: '#08afa2' },
    { id: 4, name: 'Josh Sauchak', cs: '', tag: '', color: '' },
    { id: 22, name: 'Marcus Holloway', cs: 'RTN-1', tag: '', color: '' },
    { id: 45, name: 'Ray Kenney', cs: '', tag: 'LSPD', color: '#3b82f6', flag: 'K9', flagColor: '#e5a50a' },
    { id: 51, name: 'Amy Walsh', cs: '2-L-04', tag: 'EMS', color: '#e5484d' },
  ],
  timer: null,
  stop() { clearTimeout(this.timer); this.timer = null; },
  loop(v, quiet) {
    this.stop();
    const tick = () => {
      const ids = [...v.members.keys()];
      if (!ids.length) return;
      const r = Math.random();
      if (r < 0.45 && v.talk.size < 3) setTalk(v, ids[(Math.random() * ids.length) | 0], true);
      else if (v.talk.size) setTalk(v, [...v.talk.keys()][(Math.random() * v.talk.size) | 0], false);
      if (!quiet) poke();
      render();
      this.timer = setTimeout(tick, 900 + Math.random() * 1400);
    };
    this.timer = setTimeout(tick, 600);
  },
  post(name, data) {
    if (name === 'save') return S.set;
    if (name === 'reset') return { ...DEF };
    if (name === 'admin' && data.op === 'watch') { H.admin({ admin: S.admin, watching: data.key || false }); }
    if (name === 'admin' && data.op === 'refresh') { H.admin({ admin: Demo.adminList(), watching: S.watching }); }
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
    document.body.style.background = 'radial-gradient(1200px 600px at 60% 30%,#1d3f7a,#0a1730 60%,#050a14)';
    const qs = new URLSearchParams(location.search);
    S.me = 22;
    S.key = 'HOME';
    if (qs.get('layout')) S.set.layout = qs.get('layout');
    if (qs.get('shape')) S.set.shape = qs.get('shape');
    applySettings();
    const data = { label: 'DedSec', short: 'DEDSEC', color: '#08afa2', freq: '77.70 MHz', count: 5, members: this.people.slice(0, 5) };
    H.sync({ key: '77.7', d: data, me: 22 });
    const v = cur();
    if (qs.get('talk')) {
      qs.get('talk').split(',').forEach((id, i) => { setTalk(v, Number(id), true); v.talk.set(Number(id), now() - 4000 + i * 900); });
      render();
    } else {
      this.loop(v);
    }
    const ctl = $('#demo');
    ctl.hidden = !!qs.get('clean');
    const btn = (label, fn) => { const b = document.createElement('button'); b.className = 'btn sm'; b.textContent = label; b.onclick = fn; ctl.appendChild(b); };
    ctl.innerHTML = '<b>BROWSER DEMO</b>';
    let next = 0;
    btn('Join', () => { const pool = this.people.slice(5); const p = pool[next++ % pool.length]; if (!cur().members.has(p.id)) H.add({ key: '77.7', m: { ...p } }); });
    btn('Leave', () => { const c = cur(); const ids = [...c.members.keys()].filter((i) => i !== S.me); if (ids.length) H.del({ key: '77.7', id: ids[ids.length - 1] }); });
    btn('You talk', () => { const c = cur(); H.talk({ key: '77.7', id: S.me, on: !c.talk.has(S.me) }); });
    btn('Stop demo', () => this.stop());
    btn('Tap key', () => toggleExpand());
    btn('Layout', () => { const o = ['bar', 'list', 'both']; S.set.layout = o[(o.indexOf(S.set.layout) + 1) % 3]; applySettings(); });
    btn('Settings', () => H.panel({ tab: 'display' }));
    btn('Monitor', () => H.panel({ tab: 'admin', admin: this.adminList(), watching: false }));
    if (qs.get('panel')) H.panel({ tab: qs.get('panel') === 'admin' ? 'admin' : 'display', admin: this.adminList(), watching: false });
  },
};

if (IN_GAME) post('ready');
else Demo.boot();

})();
