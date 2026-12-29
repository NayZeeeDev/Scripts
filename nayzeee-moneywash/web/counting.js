/* Cash counter: mode, guides, fan, hopper, start, jams, rejects, paper band. The page runs the clock, client/ops/count.lua moves the parts. */
'use strict';

let K = null;
ON.counter = (m) => {
  if (K) cancelAnimationFrame(K.raf);
  loopOff('belt'); loopOff('flutter');
  const had = K;
  K = null;
  if (had || m.data) { $overlay.innerHTML = ''; $overlay.className = ''; }
  if (!m.data) return;
  K = Object.assign({ step: 'setup', mode: 'mix', batch: 0, loaded: [], p: 0, prog: 0, sent: 0, tick: 0, beeps: 0, held: null, busy: false, auto: false, strapped: false, plan: null }, m.data);
  $overlay.className = 'on';
  countDraw();
  let last = performance.now();
  const loop = (t) => { if (!K) return; const dt = Math.min(0.06, (t - last) / 1000); last = t; countFrame(dt); if (K) K.raf = requestAnimationFrame(loop); };
  K.raf = requestAnimationFrame(loop);
};

/* press = click the spot, path = drag along a line, rub = move to and fro, load = carry a bundle into the hopper */
const COUNT = {
  setup: { n: 1, title: 'Power and mode', text: 'Pick a mode on the keypad. A batch stop is optional.' },
  guides: { n: 2, title: 'Adjust the guides', text: 'Slide the steel guides in until they touch the bills.', kind: 'path', from: 'guide', to: 'guideTo', icon: 'arrow-left', label: 'Slide', time: 0.7 },
  fan: { n: 3, title: 'Fan the bundle', text: 'Rub your thumb across the notes so none stick together.', kind: 'rub', from: 'b1', icon: 'hand-pointer', label: 'Rub', time: 1.2 },
  load: { n: 4, title: 'Seat the stack', text: 'Put every bundle flat against the back plate of the hopper.', kind: 'load' },
  start: { n: 5, title: 'Press Start', text: 'The keypad is ready.', kind: 'press', from: 'start', icon: 'play', label: 'Start' },
  run: { n: 5, title: 'Counting', text: 'Watch the notes run into the stacker.' },
  lidOpen: { n: 5, title: 'Feed is jammed', text: 'Lift the hinged cover. The count is kept.', kind: 'path', from: 'lid', to: 'lidUp', icon: 'arrow-up', label: 'Lift', time: 0.5, warn: true },
  jam: { n: 5, title: 'Pull the bill free', text: 'Ease the crumpled bill out of the rollers.', kind: 'path', from: 'jam', to: 'jamTo', icon: 'arrow-down', label: 'Pull', time: 0.8, warn: true },
  lidShut: { n: 5, title: 'Close the cover', text: 'Snap it shut and the count goes on.', kind: 'path', from: 'lidUp', to: 'lid', icon: 'arrow-down', label: 'Shut', time: 0.4, warn: true },
  pull: { n: 6, title: 'Pull the stack', text: 'Take the counted stack out of the lower pocket.', kind: 'path', from: 'out', to: 'strap', icon: 'arrow-down', label: 'Pull', time: 0.6 },
  strap: { n: 6, title: 'Strap it', text: 'Slide the paper band around the stack.', kind: 'path', from: 'band', to: 'bandTo', icon: 'arrow-left', label: 'Strap', time: 0.7 },
  reject: { n: 7, title: 'Empty the reject pocket', text: 'Dyed and suspect notes. Screen them again or throw them away.' },
  done: { n: 7, title: 'Into the storage', text: 'Moving the cash.' },
};

const pt = (k) => px(K.points[k]);
const counted = () => { const r = K.plan, out = Math.floor(K.prog * r.rejected / 100) * 100, p = K.prog >= 1; return { pcs: Math.round(r.pieces * K.prog), rej: p ? Math.ceil(r.rejected / 100) : out / 100, rejMoney: p ? r.rejected : out, total: (p ? r.amount : Math.floor(r.amount * K.prog / 100) * 100) - (p ? r.rejected : out) }; };

function countDraw() {
  const s = COUNT[K.step], m = K.modes[K.mode], spots = [], c = K.plan ? counted() : { pcs: 0, rej: 0, total: 0, rejMoney: 0 };
  const spot = (id, at, label, icon, cls) => spots.push(`<div class="spot small ${cls || ''}" id="${id}" style="left:${at.x}px;top:${at.y}px">${ic(icon)}<span>${label}</span></div>`);
  const line = (a, b) => spots.push(`<i class="way" style="left:${a.x}px;top:${a.y}px;width:${Math.hypot(b.x - a.x, b.y - a.y)}px;transform:rotate(${Math.atan2(b.y - a.y, b.x - a.x)}rad)"></i>`);
  if (K.step === 'setup') { spot('k-mode', pt('mode'), 'Mode', 'sliders', 'tiny'); spot('k-batch', pt('batch'), 'Batch', 'layer-group', 'tiny'); }
  if (s.kind === 'path') { line(pt(s.from), pt(s.to)); spot('k-go', pt(s.from), s.label, s.icon, s.warn ? 'warn' : ''); }
  if (s.kind === 'rub' || s.kind === 'press') spot('k-go', pt(s.from), s.label, s.icon);
  if (K.step === 'load') { const f = pt('feed'); for (let i = 1; i <= K.bundles; i++) if (!K.loaded.includes(i)) spot('k-b' + i, pt('b' + i), 'Drag', 'money-bill-wave'); spots.push(`<div class="drop" style="left:${f.x}px;top:${f.y}px"></div>`); }
  const seg = (list, cur, key, text) => `<div class="seg">${list.map((v) => `<button class="${v === cur ? 'on' : ''}" data-k="${key}" data-x="${v}">${text(v)}</button>`).join('')}</div>`;
  const read = K.plan ? `<div class="reads"><div><small>Pieces</small><b id="k-pcs">${num(c.pcs)}</b></div><div><small>Rejected</small><b id="k-rej">${c.rej}</b></div></div><div class="count" id="k-num">${money(c.total)}</div>` : '';
  let foot = `<button class="btn wide" data-k="assist">Do it for me<kbd>Space</kbd></button>`;
  if (K.step === 'setup') foot = '<button class="btn pri wide" data-k="next">Continue<kbd>Space</kbd></button>';
  if (K.step === 'run' || K.step === 'done') foot = '';
  if (K.step === 'reject') foot = `<button class="btn pri wide" data-k="screen">Screen again<kbd>Space</kbd></button><button class="btn dan wide" data-k="discard">Discard ${money(c.rejMoney)}</button>`;
  $overlay.innerHTML = `<div class="step-card${s.warn ? ' warn' : ''}"><div class="row-b"><small>Cash counter</small><button class="close" data-k="close">Close</button></div><span class="lab">Step ${String(s.n).padStart(2, '0')} / 07</span><h2>${s.title}</h2><p>${s.text}</p>
      ${K.step === 'setup' ? `<span class="lab">Mode</span>${seg(K.order, K.mode, 'mode', (v) => K.modes[v].label)}<p>${esc(m.text)}</p><span class="lab">Batch stop</span>${seg(K.batches, K.batch, 'batch', (v) => (v ? v : 'Off'))}` : ''}${read}
      <div class="bar${s.warn ? ' amber' : ''}"><i id="k-bar"></i></div>
      <div class="kv"><span>Batch value</span><b>${money(K.amount)}</b></div><div class="kv"><span>${K.step === 'setup' ? 'Speed' : 'Mode'}</span><b>${K.step === 'setup' ? '' : m.label + ' · '}${num(m.speed)} / min</b></div>${K.batch && K.plan ? `<div class="kv"><span>Straps of ${K.batch}</span><b id="k-straps">${Math.ceil(c.pcs / K.batch)}</b></div>` : ''}${K.step === 'setup' ? `<div class="kv"><span>Feed rollers</span><b class="${K.cond < 50 ? 'amber' : ''}">${K.cond}%</b></div>` : ''}${foot}</div>${spots.join('')}`;
  countBar();
}
function countBar() { const b = $('k-bar'); if (!b) return; const s = COUNT[K.step]; b.style.width = (K.step === 'run' ? K.prog : K.step === 'load' ? K.loaded.length / K.bundles : s.kind ? K.p : (s.n - 1) / 7) * 100 + '%'; }
function countGo(step) { K.step = step; K.p = 0; K.held = null; K.busy = false; K.auto = false; countDraw(); }
const countKeys = () => { sound('key', 0.5); local('count:keys', { mode: K.mode, batch: K.batch }); countDraw(); };

/* moves a part and finishes the step at the end of the way */
function countSet(p, extra) {
  K.p = p > 0.95 ? 1 : clamp(p, 0, 1); // the last bit snaps into place
  countBar();
  const s = COUNT[K.step], el = $('k-go'), now = performance.now();
  if (s.kind === 'path' && el) { const a = pt(s.from), b = pt(s.to); el.style.left = a.x + (b.x - a.x) * K.p + 'px'; el.style.top = a.y + (b.y - a.y) * K.p + 'px'; }
  if (now - K.sent > 33 || K.p >= 1) { K.sent = now; local('count:step', Object.assign({ s: K.step, p: K.p }, extra)); }
  if (K.p >= 1 && !K.busy && s.kind !== 'load') countDone();
}
function countDone() {
  K.busy = true;
  const next = { guides: 'fan', fan: 'load', lidOpen: 'jam', jam: 'lidShut', lidShut: 'run', pull: 'strap' }[K.step];
  if (K.step === 'guides' || K.step === 'lidOpen') sound('switch', 0.5);
  if (K.step === 'lidShut') { sound('lid', 0.8); K.plan.jamAt = null; }
  if (K.step === 'pull') sound('drop', 0.4);
  if (K.step === 'strap') { sound('band', 0.7); K.strapped = true; return void setTimeout(() => { if (K) K.prog < 1 ? countGo('run') : countEnd(); }, 350); }
  if (next) setTimeout(() => { if (K) countGo(next); }, 160);
}
async function countLoad(i, from) {
  const k = K;
  if (k.busy || k.loaded.includes(i)) return;
  k.busy = true;
  const el = $('k-b' + i); if (el) el.remove();
  const t0 = performance.now();
  await new Promise((done) => { const go = () => { if (K !== k) return done(); const p = clamp((performance.now() - t0) / 380, 0, 1); local('count:step', { s: 'load', p, n: i }); if (p < 1) setTimeout(go, 30); else done(); }; go(); });
  if (K !== k) return;
  sound('drop', 0.5);
  k.loaded.push(i); k.busy = false;
  if (k.loaded.length >= k.bundles) countGo('start'); else { countDraw(); if (from) countLoad(k.loaded.length + 1, true); }
}
async function countStart() {
  const k = K;
  if (k.step !== 'start' || k.busy) return;
  k.busy = true;
  sound('key', 0.6);
  const r = await local('count:start', { mode: k.mode, batch: k.batch });
  if (K !== k || !r) return;
  k.plan = r;
  countGo('run');
}
async function countEnd() {
  if (K.plan.rejected > 0 && !K.sorted) return countGo('reject');
  countGo('done');
  await local('count:finish', { reject: K.choice || 'screen' });
}
async function countReject(choice) {
  const k = K;
  if (k.busy) return;
  k.busy = true; k.choice = choice; k.sorted = true;
  const t0 = performance.now();
  const go = () => { if (K !== k) return; const p = clamp((performance.now() - t0) / 450, 0, 1); local('count:step', { s: 'reject', p }); if (p < 1) setTimeout(go, 30); else { sound('drop', 0.3); countEnd(); } };
  go();
}

function countTick(state) {
  const c = counted();
  local('count:tick', { p: K.prog, pcs: c.pcs, total: c.total, rej: c.rej, state, pulled: K.strapped });
  const set = (id, v) => { const e = $(id); if (e) e.textContent = v; };
  set('k-pcs', num(c.pcs)); set('k-rej', c.rej); set('k-num', money(c.total));
  if (K.batch) set('k-straps', Math.ceil(c.pcs / K.batch));
  if (c.rej > K.beeps && K.seen !== c.rej && performance.now() - (K.beepAt || 0) > 900) { sound('reject', 0.45); K.beepAt = performance.now(); }
  K.beeps = c.rej;
}
function countFrame(dt) {
  const s = COUNT[K.step];
  if (K.step === 'run') {
    const r = K.plan, rate = r.speed / 1000, stop = K.batch && !K.strapped && K.batch < r.pieces ? K.batch / r.pieces : 1;
    loopOn('belt', 0.30, 0.9 + rate * 0.1); loopOn('flutter', 0.42, rate);
    K.prog = Math.min(1, K.prog + dt * 1000 / r.ms);
    let next = null;
    if (r.jamAt && K.prog >= r.jamAt && !(stop < 1 && K.prog >= stop)) { K.prog = r.jamAt; next = 'lidOpen'; } else if (K.prog >= stop && !K.strapped) { K.prog = stop; next = 'pull'; } else if (K.prog >= 1) next = 'end';
    countBar();
    if (next || performance.now() - K.tick > 100) { K.tick = performance.now(); countTick(next === 'lidOpen' ? 'JAM' : next === 'pull' && stop < 1 ? 'BATCH' : next ? 'DONE' : 'COUNT'); }
    if (next) { loopOff('belt'); loopOff('flutter'); if (next === 'lidOpen') sound('jam', 0.6); else sound('key', 0.4); if (next === 'end') countEnd(); else countGo(next); }
    return;
  }
  if (K.busy || !s.kind) return;
  if (K.auto && (s.kind === 'path' || s.kind === 'rub')) { if (s.kind === 'rub' && K.p === 0) sound('riffle', 0.6); return countSet(K.p + dt / s.time); }
  if (s.kind === 'path' && !K.held && K.p > 0) countSet(Math.max(0, K.p - dt * 2));
}
function countAssist() {
  if (!K || K.busy) return;
  const s = COUNT[K.step];
  if (K.step === 'setup') { sound('key', 0.4); return countGo('guides'); }
  if (K.step === 'reject') return countReject('screen');
  if (s.kind === 'press') return countStart();
  if (s.kind === 'load') return countLoad([1, 2, 3].find((i) => !K.loaded.includes(i)), true);
  if (s.kind) K.auto = true;
}

$overlay.addEventListener('pointerdown', (e) => {
  if (!K) return;
  const b = e.target.closest('[data-k]'), s = e.target.closest('.spot');
  if (b) {
    const k = b.dataset.k, x = b.dataset.x;
    if (k === 'close') return void post('ops:close');
    if (k === 'mode') { K.mode = x; return countKeys(); }
    if (k === 'batch') { K.batch = Number(x); return countKeys(); }
    if (k === 'next' || k === 'assist') return void countAssist();
    if (k === 'screen' || k === 'discard') return void countReject(k);
  }
  if (!s || K.busy) return;
  const turn = (list, cur) => list[(list.indexOf(cur) + 1) % list.length], kind = COUNT[K.step].kind;
  if (s.id === 'k-mode') { K.mode = turn(K.order, K.mode); return countKeys(); }
  if (s.id === 'k-batch') { K.batch = turn(K.batches, K.batch); return countKeys(); }
  if (kind === 'press') return void countStart();
  K.held = { kind, x: e.clientX, y: e.clientY, i: Number(s.id.slice(3)), el: s, rub: 0 };
  s.classList.add('held');
});
addEventListener('pointermove', (e) => {
  if (!K || !K.held || K.busy) return;
  const h = K.held, s = COUNT[K.step];
  if (h.kind === 'load') { h.el.style.left = e.clientX + 'px'; h.el.style.top = e.clientY + 'px'; }
  if (h.kind === 'rub') { const d = Math.abs(e.clientX - h.x) + Math.abs(e.clientY - h.y); h.x = e.clientX; h.y = e.clientY; h.rub += d; if (h.rub > 60 * unit() && performance.now() - (K.rubAt || 0) > 480) { K.rubAt = performance.now(); h.rub = 0; sound('riffle', 0.6); } countSet(K.p + d / (900 * unit())); }
  if (h.kind === 'path') { const a = pt(s.from), b = pt(s.to), L = Math.max(30, Math.hypot(b.x - a.x, b.y - a.y)); countSet(((e.clientX - h.x) * (b.x - a.x) + (e.clientY - h.y) * (b.y - a.y)) / (L * L)); }
});
addEventListener('pointerup', (e) => {
  if (!K || !K.held) return;
  const h = K.held; K.held = null; h.el.classList.remove('held');
  if (h.kind === 'load' && !K.busy) { const f = pt('feed'); if (Math.hypot(e.clientX - f.x, e.clientY - f.y) < 100 * unit()) countLoad(h.i); else countDraw(); }
});
document.addEventListener('keydown', (e) => {
  if (!K) return;
  if (e.key === 'Escape') { e.preventDefault(); return void post('ops:close'); }
  if (e.key === ' ' && !e.repeat) { e.preventDefault(); countAssist(); }
});
