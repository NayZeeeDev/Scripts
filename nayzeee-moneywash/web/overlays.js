/* On top of the game: step by step card, hands-on repair, cash counter */
'use strict';

/* ── step by step card ── */
ON.guide = (m) => {
  if (!m.n) return card('guide', null);
  const s = m.steps[m.n - 1], next = m.steps[m.n], t = m.steps.length;
  card('guide', `<div class="c-top"><span class="g-n">${String(m.n).padStart(2, '0')}</span><div class="grow"><small>${esc(s.tag)}</small><b>${esc(s.title)}</b></div><span class="g-c">${m.n} / ${t}</span></div>
    <div class="bar"><i style="width:${((m.n - 1) / t) * 100}%"></i></div>
    <div class="g-rows"><div class="now">${ic('arrow-right')}<span>${esc(s.text)}</span></div>${next ? `<div>${ic('circle')}<span>Next: ${esc(next.title)}</span></div>` : ''}</div>
    <div class="g-foot"><span><kbd>Backspace</kbd>Hide</span><span>/mwtutorial</span></div>`, 'guide');
};

/* ── what the room is doing, while nothing else is open ── */
ON.room = (m) => {
  const d = m.data;
  if (d) syncClock(d.now);
  zoneCard(d && d.badges ? [{ icon: 'temperature-half', label: 'Facility', name: d.label, colour: d.temp >= 55 ? '#f0b43c' : '', value: d.temp.toFixed(1), unit: '°C' }, { icon: 'bolt', label: 'Power', name: d.powered ? 'Stable' : 'Tripped', colour: d.powered ? '#3dd68c' : '#f0b43c', value: `${d.draw}/${d.supply}`, unit: 'PU' }] : null);
  timerCard('timer', d && d.timer && d.soon && $overlay.className !== 'on' ? { icon: 'soap', title: d.soon.name, start: d.soon.start, until: d.soon.endsAt, rows: [['Expected output', money(d.soon.expect)]] } : null);
};

/* ── hotspots ── */
const px = (p) => ({ x: p.x * innerWidth, y: p.y * innerHeight });
const unit = () => Math.min(innerWidth / 1920, innerHeight / 1080);

/* ═══ repair ═══ */
let J = null;
const TOOLS = [['driver', 'Screwdriver', 'screwdriver'], ['grip', 'Grip', 'hand-back-fist'], ['tester', 'Tester', 'wave-square']];

ON.repair = (m) => {
  if (J) { cancelAnimationFrame(J.raf); clearInterval(J.clock); }
  J = null;
  $overlay.innerHTML = '';
  $overlay.className = '';
  if (!m.data) return;
  J = Object.assign({ n: 0, p: 0, tool: 'driver', held: null, busy: false, end: nowS() + m.data.session, sent: 0 }, m.data);
  $overlay.className = 'on';
  repairDraw();
  let last = performance.now();
  const loop = (t) => { if (!J) return; const dt = Math.min(0.05, (t - last) / 1000); last = t; repairTick(dt); J.raf = requestAnimationFrame(loop); };
  J.raf = requestAnimationFrame(loop);
};
function repairDraw() {
  if (J.done) {
    $overlay.innerHTML = `<div class="step-card"><small>${esc(J.name)}</small><h2>Ready for work</h2><p>The service is saved and the power is back on.</p><div class="kv"><span>Condition</span><b>${J.done.cond}%</b></div><div class="kv"><span>Parts kit</span><b>Used</b></div><button class="btn pri wide" data-r="close">Return to facility</button></div>`;
    return;
  }
  const s = J.steps[J.n], at = px(J.points[s.id] || { x: 0.5, y: 0.5 }), right = s.id === 'coverOff' || s.id === 'motorOut', wrong = J.tool !== s.tool;
  $overlay.innerHTML = `<div class="step-card"><div class="row-b"><small>${esc(J.name)}</small><small>${esc(s.part)}</small></div><span class="lab">Step ${String(J.n + 1).padStart(2, '0')} / ${J.steps.length}</span><h2>${esc(s.title)}</h2><p>${esc(s.text)}</p>
      <div class="bar"><i id="r-bar"></i></div><button class="btn wide" data-r="assist">Hold to assist</button>
      <div class="kv"><span>Condition</span><b>${J.cond}% + ${J.gain}%</b></div><div class="kv"><span>Parts kit</span><b>1 reserved</b></div><div class="bar thin"><i style="width:${(J.n / J.steps.length) * 100}%"></i></div></div>
    <div class="r-top"><b data-until="${J.end}">${fmtT(J.end - nowS())}</b><small>Service session</small><button class="close" data-r="close">Close</button></div>
    <div class="spot ${s.kind}${wrong ? ' wrong' : ''}" id="r-spot" style="left:${at.x}px;top:${at.y}px"><svg viewBox="0 0 64 64"><circle cx="32" cy="32" r="28"/><circle cx="32" cy="32" r="28" id="r-ring"/></svg>${ic(s.kind === 'drag' ? (right ? 'arrow-right' : 'arrow-left') : s.kind === 'turn' ? 'rotate' : 'power-off')}<span>${s.kind === 'hold' ? 'Hold' : s.kind === 'drag' ? 'Drag' : 'Turn'}</span></div>
    <div class="tools">${TOOLS.map((t, i) => `<button class="${J.tool === t[0] ? 'on' : ''}${s.tool === t[0] ? ' need' : ''}" data-r="tool" data-x="${t[0]}"><kbd>${i + 1}</kbd>${ic(t[2])}<span>${t[1]}</span></button>`).join('')}</div>`;
  repairShow();
}
function repairShow() {
  const b = $('r-bar'), r = $('r-ring');
  if (b) b.style.width = J.p * 100 + '%';
  if (r) r.style.strokeDashoffset = 176 * (1 - J.p);
}
function repairTick(dt) {
  if (J.done || J.busy) return;
  if (nowS() > J.end) { post('ops:close'); return; }
  const s = J.steps[J.n], h = J.held;
  if (!h) { if (J.p > 0) repairSet(Math.max(0, J.p - dt * 1.6)); return; }
  if (h.assist) { if (J.tool !== s.tool) { J.tool = s.tool; repairDraw(); } repairSet(J.p + dt / 1.7); }
  else if (J.tool !== s.tool) return;
  else if (s.kind === 'hold') repairSet(J.p + dt / 2);
  else if (s.kind === 'turn') repairSet(J.p + dt / 3.2 + h.turned / (Math.PI * 5));
  h.turned = 0;
}
function repairSet(p) {
  J.p = clamp(p, 0, 1);
  repairShow();
  const t = performance.now();
  if (t - J.sent > 33) { J.sent = t; local('repair:move', { step: J.steps[J.n].id, p: J.p }); }
  if (J.p >= 1) repairNext();
}
async function repairNext() {
  const j = J;
  j.busy = true;
  j.held = null;
  const wait = 380 - (performance.now() - (j.stepAt || 0));
  if (wait > 0) await new Promise((r) => setTimeout(r, wait));
  const r = await local('repair:step', { n: j.n + 1 });
  if (J !== j) return;
  if (!r) return;
  if (r.done) j.done = r; else { j.n += 1; if (j.n >= j.steps.length) j.done = { cond: j.cond + j.gain }; }
  j.p = 0; j.busy = false; j.stepAt = performance.now();
  if (!j.done && j.steps[j.n].tool !== j.tool) sound('switch', 0.2);
  repairDraw();
}

/* ═══ cash counter ═══ */
let K = null;
ON.counter = (m) => {
  if (K) clearInterval(K.timer);
  K = null;
  $overlay.innerHTML = '';
  $overlay.className = '';
  if (!m.data) return;
  K = Object.assign({ stage: 'hopper', loaded: 0, used: new Set(), shown: 0 }, m.data);
  $overlay.className = 'on';
  counterDraw();
  setTimeout(() => { if (K && K.stage === 'hopper') { K.stage = 'load'; counterDraw(); } }, 700);
};
const COUNT = {
  hopper: ['Loading the hopper', 'Opening the feed for the notes.'], load: ['Load the notes', 'Drag a bundle into the hopper.'],
  start: ['Press Start', 'Press Start on the keypad of the machine.'], run: ['Counting notes', 'Watch the notes run through.'],
};
function counterDraw() {
  const c = COUNT[K.stage], spot = (id, p, label, icon) => `<div class="spot small" id="${id}" style="left:${p.x}px;top:${p.y}px">${ic(icon)}<span>${label}</span></div>`;
  let spots = '';
  if (K.stage === 'load') { for (let i = 1; i <= K.bundles; i++) if (!K.used.has(i)) spots += spot('k-b' + i, px(K.points['b' + i]), 'Drag', 'money-bill-wave'); spots += `<div class="drop" id="k-feed" style="left:${px(K.points.feed).x}px;top:${px(K.points.feed).y}px"></div>`; }
  if (K.stage === 'start') spots = spot('k-key', px(K.points.key), 'Start', 'play');
  $overlay.innerHTML = `<div class="step-card"><div class="row-b"><small>Cash counter</small><button class="close" data-k="close">Close</button></div><h2>${c[0]}</h2><p>${c[1]}${K.stage === 'load' ? ` ${K.loaded} of ${K.bundles} loaded.` : ''}</p>
      <div class="count" id="k-num">${money(K.shown)}</div><div class="bar"><i id="k-bar" style="width:${K.stage === 'run' ? (K.shown / K.amount) * 100 : (K.loaded / K.bundles) * 100}%"></i></div><div class="kv"><span>Batch value</span><b>${money(K.amount)}</b></div>
      ${K.stage === 'load' ? '<button class="btn wide" data-k="auto">Load automatically</button>' : K.stage === 'start' ? '<button class="btn pri wide" data-k="start">Press Start</button>' : ''}</div>${spots}`;
}
async function counterLoad(i) {
  const k = K;
  if (k.used.has(i) || k.moving) return;
  k.moving = true; k.used.add(i);
  const el = $('k-b' + i); if (el) el.remove();
  await local('count:load', { n: i });
  if (K !== k) return;
  k.moving = false; k.loaded += 1;
  if (k.loaded >= k.bundles) k.stage = 'start';
  counterDraw();
}
async function counterAuto() { const k = K; for (let i = 1; i <= k.bundles; i++) if (K === k) await counterLoad(i); }
async function counterStart() {
  const k = K;
  if (k.stage !== 'start') return;
  if (!(await local('count:start')) || K !== k) return;
  k.stage = 'run'; counterDraw();
  const t0 = performance.now(), ms = 3400;
  k.timer = setInterval(() => {
    const p = clamp((performance.now() - t0) / ms, 0, 1);
    k.shown = p >= 1 ? k.amount : Math.floor(k.amount * p / 100) * 100;
    $('k-num').textContent = money(k.shown); $('k-bar').style.width = p * 100 + '%';
    if (p >= 1) { clearInterval(k.timer); setTimeout(() => { if (K === k) local('count:finish'); }, 450); }
  }, 40);
}

/* ── mouse and keys for both ── */
let drag = null;
$overlay.addEventListener('pointerdown', (e) => {
  const t = e.target;
  if (J) {
    const b = t.closest('[data-r]');
    if (b) {
      if (b.dataset.r === 'close') { post('ops:close'); return; }
      if (b.dataset.r === 'tool') { J.tool = b.dataset.x; sound('switch', 0.3); return repairDraw(); }
      if (b.dataset.r === 'assist') J.held = { assist: true, turned: 0 };
      return;
    }
    if (t.closest('#r-spot') && !J.busy && !J.done) {
      if (J.tool !== J.steps[J.n].tool) { const n = document.querySelector('.tools .need'); if (n) { n.classList.remove('shake'); void n.offsetWidth; n.classList.add('shake'); } return; }
      const c = px(J.points[J.steps[J.n].id]);
      J.held = { x: e.clientX, y: e.clientY, turned: 0, a: Math.atan2(e.clientY - c.y, e.clientX - c.x), c };
    }
  } else if (K) {
    const b = t.closest('[data-k]');
    if (b) { if (b.dataset.k === 'close') post('ops:close'); if (b.dataset.k === 'auto') { b.disabled = true; counterAuto(); } if (b.dataset.k === 'start') counterStart(); return; }
    if (t.closest('#k-key')) return void counterStart();
    const s = t.closest('.spot');
    if (s) { drag = { el: s, i: Number(s.id.slice(3)) }; s.classList.add('held'); }
  }
});
addEventListener('pointermove', (e) => {
  if (J && J.held && !J.held.assist && !J.busy) {
    const h = J.held, s = J.steps[J.n];
    if (s.kind === 'turn') { const a = Math.atan2(e.clientY - h.c.y, e.clientX - h.c.x); let d = a - h.a; if (d > Math.PI) d -= Math.PI * 2; if (d < -Math.PI) d += Math.PI * 2; h.turned += Math.abs(d); h.a = a; }
    if (s.kind === 'drag') { const dir = s.id === 'coverOff' || s.id === 'motorOut' ? 1 : -1; const el = $('r-spot'), dx = clamp((e.clientX - h.x) * dir, 0, 260 * unit()); if (el) el.style.transform = `translate(calc(-50% + ${dx * dir}px), -50%)`; repairSet(dx / (260 * unit())); }
  }
  if (drag) { drag.el.style.left = e.clientX + 'px'; drag.el.style.top = e.clientY + 'px'; }
});
addEventListener('pointerup', (e) => {
  if (J && J.held) { const d = J.steps[J.n] && J.steps[J.n].kind === 'drag' && !J.held.assist; J.held = null; if (d && J.p < 1) { const el = $('r-spot'); if (el) el.style.transform = ''; } }
  if (drag && K) { const f = px(K.points.feed), d = drag; drag = null; if (Math.hypot(e.clientX - f.x, e.clientY - f.y) < 110 * unit()) counterLoad(d.i); else counterDraw(); }
});
document.addEventListener('keydown', (e) => {
  if (!J && !K) return;
  if (e.key === 'Escape') { e.preventDefault(); return void post('ops:close'); }
  if (J && !J.done && '123'.includes(e.key)) { J.tool = TOOLS[Number(e.key) - 1][0]; repairDraw(); }
});
