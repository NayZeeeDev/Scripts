/* CPR: press on the beat; with the defibrillator the monitor shows the rhythm, charges and delivers the shock. */
UI.view('cpr', (() => {
  const t = UI.t, clamp = UI.clamp;
  let d, g, root, dock, ecg, mon, raf;

  function press() {
    if (g.over || g.pause) return;
    const now = performance.now(), T = 60000 / d.bpm;
    const gap = g.last ? now - g.last : T;
    g.last = now;
    const off = Math.abs(gap - T) / 1000, good = off <= d.window;
    g.n++; if (good) g.good++;
    g.rate = g.rate ? g.rate * .7 + 60000 / gap * .3 : d.bpm;
    g.hint = good ? 'ok' : gap > T ? 'slow' : 'fast';
    ecg?.kick(); g.pump = 1;
    UI.sound.beep(good ? 180 : 130, 60, .06, 'triangle');
    const b = root.querySelector('.beat b'); b.classList.remove('hit', 'miss'); void b.offsetWidth; b.classList.add(good ? 'hit' : 'miss');
    if (g.n >= d.cycle) endCycle();
    paint();
  }
  async function endCycle() {
    const good = g.good / g.n;
    g.n = g.good = 0; g.cycles++;
    const r = await UI.post('cpr:cycle', { good });
    if (!g) return;
    if (r?.rosc) return rosc();
    if (r?.rhythm && r.rhythm !== g.rhythm) setRhythm(r.rhythm);
    if (r?.ok) dock.flash(t(good > .75 ? 'cpr.good_cycle' : 'cpr.weak_cycle'), good > .75 ? '' : 'warn');
  }
  const setRhythm = r => { g.rhythm = r; paint(); };
  function charge() {
    if (!d.defib || g.charge != null || g.over) return;
    g.charge = 0; g.t0 = performance.now(); g.ready = false;
    UI.post('cpr:charge', { energy: g.energy });
    paint();
  }
  async function shock() {
    if (!g.ready) return;
    g.charge = null; g.ready = false;
    UI.sound.beep(90, 260, .12, 'sawtooth');
    ecg.shock(); g.shockFx = 1;
    const fl = UI.el('<div class="zap"></div>'); root.append(fl); setTimeout(() => fl.remove(), 420);
    const was = g.rhythm, r = await UI.post('cpr:shock');
    if (!g) return;
    if (r?.rosc) return rosc();
    if (r?.rhythm) setRhythm(r.rhythm);
    dock.flash(t(was !== 'vf' ? 'cpr.not_shockable' : r?.rhythm === 'vf' ? 'cpr.still_vf' : 'cpr.after_shock'), was !== 'vf' ? 'warn' : '');
  }
  function rosc() {
    if (g.over) return;
    g.over = true; g.rhythm = 'sinus'; g.hr = 88;
    UI.sound.good(); paint();
    UI.post('cpr:rosc');
  }
  function frame(now) {
    if (!g) return;
    raf = requestAnimationFrame(frame);
    const dt = Math.min(.2, (now - (g.f || now)) / 1000); g.f = now;
    if (g.charge != null && !g.ready) { g.charge = Math.min(1, (now - g.t0) / d.charge); if ((g.tick = (g.tick || 0) + dt) > .22) { g.tick = 0; UI.sound.beep(400 + 900 * g.charge, 60, .02, 'square'); } if (g.charge >= 1) { g.ready = true; UI.sound.beep(1500, 400, .04, 'square'); } paint(); }
    if (g.over && ecg) { const p = ecg.beatPhase(); if (p < g.bp) UI.sound.beep(980, 60, .03); g.bp = p; }
    if (ecg) { ecg.step(dt, { rhythm: g.rhythm, hr: 88 }); draw(); }
    const ring = root.querySelector('.beat i'), ph = ((now - (g.last || now)) % (60000 / d.bpm)) / (60000 / d.bpm);
    ring.style.transform = `scale(${2.3 - 1.3 * ph})`; ring.style.opacity = .15 + .6 * ph;
    if ((g.sync = (g.sync || 0) + dt) > .5) {
      g.sync = 0;
      UI.post('cpr:rate', { bpm: now - (g.last || 0) < 1500 ? g.rate : 0 });
      if (d.defib) { UI.post('cpr:screen', { rhythm: g.rhythm, hr: hr(), label: t('rhythm.' + g.rhythm), energy: g.energy, charge: g.charge || 0, pump: g.pump, shock: g.shockFx }); g.pump = g.shockFx = 0; }
      paint();
    }
  }
  const hr = () => g.rhythm === 'sinus' ? 88 : g.rhythm === 'pea' ? 84 : g.rhythm === 'vf' ? '---' : 0;
  function draw() {
    const c = mon.ctx; c.fillStyle = '#05090a'; c.fillRect(0, 0, 720, 250); ecg.draw(c, 0, 0, 720, 250);
    mon.el.querySelector('.hr').textContent = hr(); mon.el.querySelector('.rh').textContent = t('rhythm.' + g.rhythm);
    mon.el.classList.toggle('alarm', g.rhythm !== 'sinus');
  }
  function paint() {
    if (!g) return;
    const left = Math.max(0, d.left), rate = Math.round(g.rate || 0), sh = g.rhythm === 'vf';
    dock.set({
      title: t(g.over ? 'cpr.rosc' : 'cpr.title'), tone: '',
      text: g.over ? t('cpr.rosc_text') : g.hint === 'slow' ? t('cpr.faster') : g.hint === 'fast' ? t('cpr.slower') : d.defib && sh && !g.ready ? t('cpr.charge_now') : t('cpr.text'),
      stats: g.over ? [] : [{ k: t('cpr.rate'), v: g.last ? rate : '--', u: '/min', tone: !g.last ? '' : Math.abs(rate - d.bpm) < 12 ? 'good' : 'warn' }, { k: t('cpr.compressions'), v: `${g.n}/${d.cycle}` }, { k: t('cpr.cycles'), v: g.cycles }],
      gauge: g.over ? null : g.charge != null ? { label: t(g.ready ? 'cpr.ready' : 'cpr.charging'), value: g.energy, unit: 'J', pct: g.charge, tone: g.ready ? 'bad' : 'warn' } : { label: t('cpr.target'), value: d.bpm, unit: '/min', mark: clamp(((g.rate || d.bpm) - 60) / 100, 0, 1), band: [(d.bpm - 12 - 60) / 100, (d.bpm + 12 - 60) / 100] },
      tools: g.over || !d.defib ? [] : [...d.energy.map((e, i) => ({ id: e, key: i + 1, label: e + ' J', state: g.energy === e ? 'on' : g.charge != null ? 'off' : '' })), { id: 'charge', key: 'C', label: t('cpr.charge'), icon: 'bolt', state: g.charge != null ? 'off' : sh ? 'next' : '' }, { id: 'shock', key: 'F', label: t('cpr.shock'), icon: 'bolt', state: g.ready ? 'next' : 'off' }],
      hints: g.over ? [] : [{ keys: ['Space'], label: t('hint.press') }],
      onAbort: g.over ? null : () => UI.close('cpr'),
    });
    root.querySelector('.beat').hidden = g.over;
  }
  return {
    open(p, r) {
      d = p; root = r;
      g = { n: 0, good: 0, cycles: 0, rate: 0, rhythm: d.rhythm, energy: d.energy[1], charge: null, bp: 0 };
      root.innerHTML = '<div class="beat"><i></i><b></b></div>';
      if (d.defib) {
        mon = { el: UI.el(`<div class="mon"><header>${UI.icon('pulse')}<b>${UI.esc(t('cpr.monitor'))}</b><span class="rh"></span></header><canvas width="720" height="250"></canvas><footer><span>${UI.esc(t('cpr.hr'))}</span><b class="num hr"></b></footer></div>`) };
        root.append(mon.el); mon.ctx = mon.el.querySelector('canvas').getContext('2d');
      }
      dock = UI.dock({ onTool: id => id === 'charge' ? charge() : id === 'shock' ? shock() : (g.energy = id, paint()) });
      root.addEventListener('pointerdown', e => { if (e.button === 0) press(); });
      paint();
      UI.load('core/ecg.js').then(() => { if (g && d.defib) ecg = Ecg(); raf = requestAnimationFrame(frame); });
      window.__cpr = { get g() { return g; }, press, charge, shock };
    },
    key(e, down) { if (e.code === 'Space') { if (down) press(); return true; } return false; },
    close() { cancelAnimationFrame(raf); dock?.remove(); g = null; ecg = null; delete window.__cpr; },
    msg: { rosc() { if (g) rosc(); }, shock() {} },
    preview(q) { UI.mock('cpr:cycle', () => ({ ok: true, rhythm: 'vf' })); UI.mock('cpr:shock', () => ({ ok: true, rosc: true })); UI.open('cpr', { defib: !q.has('nodefib'), rhythm: q.get('r') || 'vf', left: 200, bpm: 110, window: .12, cycle: 30, energy: [150, 200, 300], charge: 4000 }); },
  };
})());
