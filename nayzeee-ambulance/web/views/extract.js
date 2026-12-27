/* Fragment removal: find every fragment with the ultrasound probe (the probe moves on the real patient, client/modules/
   procedures.lua sends where it is), then take each one out with the forceps in a skin close-up. */
UI.view('extract', (() => {
  const MM = .001, clamp = UI.clamp, lerp = UI.lerp, t = UI.t;
  const REACH = [.26, .20];                     // the scanned area in metres (along, across the body)
  let d, g, root, dock, us, C, S;

  // ── 1. scanning ──
  const spot = f => ({ along: (f.u - .5) * REACH[0], side: (f.v - .5) * REACH[1] });
  // for the beam: how strongly each fragment shows, and where in the picture
  function echoes() {
    return d.fragments.map((f, i) => {
      const p = spot(f), off = Math.abs(p.side - g.side) * 1000;
      return { i, x: (p.along - g.along) * 1000, depth: f.depth, angle: f.angle, power: Math.exp(-((off / 9) ** 2)), found: g.found[i] };
    });
  }
  function scan(dt) {
    g.t += dt;
    const list = echoes();
    g.best = list.filter(e => !e.found).sort((a, b) => b.power - a.power)[0];
    Sono.draw(us.ctx, 640, 520, { t: g.t, seed: d.seed, echoes: list, along: g.along, side: g.side });
    if ((g.ui += dt) > .12) {
      g.ui = 0;
      paint();
      if ((g.scr = (g.scr || 0) + 1) % 3 === 0) UI.post('proc:screen', { key: 'us_cart', data: { seed: d.seed, echoes: list.map(e => ({ x: e.x, depth: e.depth, angle: e.angle, power: e.power, found: !!e.found })), along: g.along, side: g.side } });
    }
  }
  function mark() {
    if (g.phase !== 'scan') return;
    const e = g.best;
    if (e && e.power > .72 && Math.abs(e.x) < 9) {
      g.found[e.i] = true; g.sc.hit(clamp(1.05 - Math.abs(e.x) / 30, .7, 1)); UI.sound.good();
      if (g.found.every(Boolean)) { setTimeout(() => g && startRemoval(), 700); }
    } else { g.sc.hit(.55); UI.sound.bad(); dock.flash(t(e && e.power > .4 ? 'extract.centre' : 'extract.nothing'), 'warn'); }
    paint();
  }
  const loop = now => { if (!g || g.phase !== 'scan') return; g.raf = requestAnimationFrame(loop); scan(Math.min(.2, (now - (g.last || now)) / 1000)); g.last = now; };

  // ── 2. forceps ──
  async function startRemoval() {
    g.phase = 'load';
    cancelAnimationFrame(g.raf);
    UI.post('proc:mode', { mode: 'hands' }); UI.post('proc:screen', { key: 'us_cart' });
    us.el.hidden = true;
    const host = UI.el('<div class="view"></div>');
    root.append(host);
    const R = UI.rng(d.seed), n = d.fragments.length, gun = d.kind === 'gunshot' && n === 1;
    C = await Close.start(host, { tools: ['forceps', 'gauze'], scene: { region: d.region, tone: R(), seed: d.seed % 99999, focus: { uv: [.5, .5], size: [.07, .05], view: .13 }, drape: { radius: .055, uv: [.5, .5] } } });
    if (!C) return;
    S = C.S;
    g.holes = d.fragments.map((f, i) => {
      const a = i / Math.max(1, n) * 6.28 + .6, r = n > 1 ? 19 : 0, uv = S.stToUv(Math.cos(a) * r * MM, Math.sin(a) * r * .62 * MM);
      const w = S.wounds.add({ type: 'gunshot', uv, radius: (gun ? 4.6 : 3 + R()) * MM, ring: 2.6 * MM, depth: 9 * MM, jagged: gun ? .3 : .8, open: 1, seed: d.seed % 9000 + i });
      S.fluids.bleed(w, .8 + d.severity * .25);
      for (let k = 0; k < 7; k++) S.layers.splat('blood', S.stToUv((Math.cos(a) * r + (R() - .5) * 18) * MM, (Math.sin(a) * r * .62 + (R() - .5) * 14) * MM), (1 + R() * 2.4) * MM, .4, { seed: i * 11 + k, count: 5 });
      return { uv, w, depth: f.depth, out: !!g.removed[i] };
    });
    S.controls.frame([.5, .5], .135, { pitch: 1.12 });
    dish();
    C.on('frame', pull); C.on('down', down); C.on('up', up);
    g.phase = 'pull'; g.cur = null;
    S.tools.use('forceps'); S.tools.active?.set({ open: 1 });
    rings();
    S.start();
    paint();
  }
  const rings = () => g.holes.forEach((h, i) => h.out || g.cur ? S.markers.remove('h' + i) : S.markers.set('h' + i, { uv: h.uv, kind: 'ring', size: .009, color: 0x2fd3c6, pulse: true }));

  // the kidney dish that collects the fragments
  function dish() {
    g.dish = UI.el('<div class="dish"><canvas width="420" height="250"></canvas></div>');
    root.append(g.dish);
    drawDish();
  }
  function drawDish() {
    const c = g.dish.firstElementChild.getContext('2d');
    c.clearRect(0, 0, 420, 250);
    const steel = c.createLinearGradient(0, 20, 60, 240); steel.addColorStop(0, '#f1f5f6'); steel.addColorStop(.5, '#9aa5ab'); steel.addColorStop(1, '#d3dadd');
    const bean = k => { c.beginPath(); c.moveTo(40 + k, 120); c.bezierCurveTo(40 + k, 20 + k, 380 - k, 20 + k, 380 - k, 120); c.bezierCurveTo(385 - k, 235 - k, 290, 230 - k, 270, 185 - k * .2); c.bezierCurveTo(240, 150 - k * .2, 180, 150 - k * .2, 150, 185 - k * .2); c.bezierCurveTo(130, 230 - k, 35 + k, 235 - k, 40 + k, 120); c.closePath(); };
    bean(0); c.fillStyle = steel; c.fill(); bean(12); c.fillStyle = '#7e898f'; c.fill(); bean(17); const inn = c.createRadialGradient(210, 90, 20, 210, 120, 190); inn.addColorStop(0, '#dfe6e9'); inn.addColorStop(1, '#939ea4'); c.fillStyle = inn; c.fill();
    const R = UI.rng(d.seed + 3);
    g.removed.forEach((on, i) => {
      if (!on) return;
      const x = 110 + i * 58, y = 95 + R() * 26;
      c.save(); c.translate(x, y); c.rotate(R() * 6); c.shadowColor = 'rgba(0,0,0,.5)'; c.shadowBlur = 8; c.shadowOffsetY = 4;
      c.fillStyle = 'rgba(140,14,18,.5)'; c.beginPath(); c.ellipse(4, 6, 22, 13, 0, 0, 7); c.fill();
      const br = c.createLinearGradient(-14, -10, 14, 12); if (d.kind === 'gunshot') { br.addColorStop(0, '#f0c98c'); br.addColorStop(1, '#7a4c1e'); } else { br.addColorStop(0, '#c2c9cd'); br.addColorStop(1, '#3f474c'); }
      c.fillStyle = br; c.beginPath();
      if (d.kind === 'gunshot') { c.moveTo(-16, -9); c.lineTo(6, -12); c.quadraticCurveTo(20, 0, 6, 12); c.lineTo(-14, 10); c.quadraticCurveTo(-20, 0, -16, -9); } else for (let k = 0; k < 7; k++) { const a = k / 7 * 6.28, r = 9 + R() * 10; c.lineTo(Math.cos(a) * r, Math.sin(a) * r); }
      c.closePath(); c.fill(); c.restore();
    });
  }

  function down() {
    if (g.phase !== 'pull' || g.cur) return;
    const h = S.tools.hit, i = h ? g.holes.findIndex(x => !x.out && S.distanceUv(h.uv, x.uv) < 7 * MM) : -1;
    if (i < 0) return dock.flash(t('extract.aim'), 'warn');
    g.cur = { i, mode: 'in', depth: 0, grip: false, sway: 0, vx: 0, y0: S.pointer.y, x0: S.pointer.x };
    rings();
  }
  // LMB held: the forceps go deeper; letting go inside the band closes them on the fragment
  function up() {
    const c = g.cur;
    if (!c) return;
    const f = g.holes[c.i].depth;
    if (c.mode === 'in') {
      if (Math.abs(c.depth - f) <= 4.5) { c.mode = 'out'; c.top = c.depth; g.sc.hit(clamp(1.1 - Math.abs(c.depth - f) / 9, .7, 1)); S.tools.active?.set({ open: 0 }); UI.sound.click(); dock.flash(t('extract.gripped'), '', 1800); c.y0 = S.pointer.y; }
      else { g.sc.hit(.5); dock.flash(t(c.depth < f ? 'extract.not_deep' : 'extract.too_deep'), 'warn'); if (c.depth > f + 8) S.layers.splat('blood', g.holes[c.i].uv, 5 * MM, .5, { count: 6 }); g.cur = null; rings(); }
    }
    paint();
  }
  function pull(dt) {
    if (!g || g.phase !== 'pull') return;
    const c = g.cur, tool = S.tools.active;
    if (c) {
      const h = g.holes[c.i];
      if (c.mode === 'in') { if (C.lmb) c.depth = Math.min(64, c.depth + dt * 14); }
      else {
        // drag up to pull; the fragment has to come out through its channel, so the hand keeps steady sideways
        c.t = (c.t || 0) + dt;
        c.sway = clamp((S.pointer.x - c.x0) * 7 + Math.sin(c.t * 1.7) * .35 + Math.sin(c.t * 2.9 + 1) * .2, -1.6, 1.6);
        const want = clamp(c.top * (1 - (c.y0 - S.pointer.y) * 2.6), 0, c.top);
        if (C.lmb) { const v = clamp((c.depth - want) / Math.max(dt, .001), 0, 46); c.depth = Math.max(0, c.depth - v * dt); }
        else if (c.y0 !== S.pointer.y) { c.y0 = S.pointer.y; c.top = c.depth; }
        if (Math.abs(c.sway) > 1 && c.depth > 6) {
          c.wall = (c.wall || 0) + dt;
          if (c.wall > .5) { c.wall = 0; g.sc.hit(.3); S.layers.splat('blood', h.uv, 4 * MM, .45, { count: 5, seed: c.t * 100 | 0 }); S.controls.shake(.2, 160); UI.sound.bad(); dock.flash(t('extract.wall'), 'bad'); }
        } else c.wall = 0;
        if (c.depth <= .5) {
          h.out = true; g.removed[c.i] = true; g.cur = null; g.sc.hit(1); UI.sound.good(); UI.sound.beep(2400, 60, .04, 'triangle');
          h.w.set({ open: .55 }); S.fluids.bleed(h.w, .2); drawDish(); S.tools.active?.set({ open: 1 });
          if (g.removed.every(Boolean)) return finish();
          rings();
        }
      }
      if (tool && g.cur) {     // the jaws really go into the wound
        const f = S.surfaceAt(h.uv);
        tool.group.position.set(f.point.x + (c.mode === 'out' ? c.sway * 1.6 * MM : 0), f.point.y, f.point.z).addScaledVector(f.normal, -Math.min(c.depth, 26) * .55 * MM);
      }
    }
    if ((g.ui += dt) > .08) { g.ui = 0; paint(); }
  }

  function paint() {
    if (!g || g.over) return;
    if (g.phase === 'scan') {
      const e = g.best, n = g.found.filter(Boolean).length;
      us.el.querySelector('.st').textContent = e && e.power > .72 ? t('extract.on_target') : e && e.power > .25 ? t('extract.near') : t('extract.searching');
      us.el.classList.toggle('lock', !!e && e.power > .72 && Math.abs(e.x) < 9);
      dock.set({ step: 1, steps: 2, title: t('extract.scan'), text: t('extract.scan_text'),
        stats: [{ k: t('extract.found'), v: `${n}/${d.fragments.length}` }, { k: t('extract.depth'), v: e && e.power > .5 ? UI.n(e.depth, 0) : '--', u: 'mm' }],
        gauge: { label: t('extract.signal'), value: Math.round((e?.power || 0) * 100), unit: '%', pct: e?.power || 0, band: [.72, 1] },
        hints: [{ keys: ['Mouse'], label: t('hint.move_probe') }, { keys: ['LMB'], label: t('hint.mark') }] });
    } else {
      const c = g.cur, f = c ? g.holes[c.i].depth : 0, n = g.removed.filter(Boolean).length;
      dock.set({ step: 2, steps: 2, title: t('extract.remove'), text: t(!c ? 'extract.remove_text' : c.mode === 'in' ? 'extract.in_text' : 'extract.out_text'),
        stats: [{ k: t('extract.removed'), v: `${n}/${d.fragments.length}` }, { k: t('extract.heart'), v: d.bpm + Math.round(6 * Math.sin(performance.now() / 4000)), u: 'bpm' }],
        gauge: !c ? null : c.mode === 'in' ? { label: t('extract.depth'), value: UI.n(c.depth, 0), unit: 'mm', pct: c.depth / 64, band: [(f - 4.5) / 64, (f + 4.5) / 64], tone: c.depth > f + 4.5 ? 'bad' : '' }
          : { label: t('extract.steady'), value: UI.n(c.depth, 0), unit: 'mm', band: [.19, .81], mark: .5 + c.sway / 3.2, tone: Math.abs(c.sway) > 1 ? 'bad' : '', note: t('extract.to_go') },
        hints: [{ keys: ['LMB'], label: t(c?.mode === 'out' ? 'hint.drag_up' : 'hint.hold') }, { keys: ['RMB'], label: t('hint.look') }] });
    }
  }
  async function finish() {
    g.over = true;
    dock.set({ title: t('proc.done'), text: '', hints: [], stats: [], gauge: null, onPause: null, onAbort: null });
    await UI.game.finish({ score: Math.round(clamp(g.sc.value * 100, 0, 100)), removed: g.removed.filter(Boolean).length });
  }
  const snap = () => g.cur || g.phase === 'load' ? null : { found: g.found, removed: g.removed, sc: g.sc.state };

  return {
    async open(p, r0) {
      d = p.data; root = r0;
      const r = p.resume;
      g = { phase: 'scan', t: 0, ui: 1, along: .08, side: .06, sc: Close.score(), found: r?.found || d.fragments.map(() => false), removed: r?.removed || d.fragments.map(() => false) };
      if (r) g.sc.state = r.sc;
      await UI.load('core/sono.js');
      us = { el: UI.el(`<div class="usp"><header>${UI.icon('scan')}<b>${UI.esc(t('extract.device'))}</b><span class="st"></span></header><canvas width="640" height="520"></canvas></div>`) };
      us.ctx = us.el.querySelector('canvas').getContext('2d');
      root.append(us.el);
      root.addEventListener('pointerdown', e => { if (e.button === 0) mark(); });
      dock = UI.dock({ onPause: snap, onAbort: () => UI.game.stop() });
      if (!UI.inGame) root.addEventListener('pointermove', e => { g.along = (.5 - e.clientY / innerHeight) * .32; g.side = (e.clientX / innerWidth - .5) * .3; });
      if (g.found.every(Boolean)) startRemoval(); else { paint(); g.raf = requestAnimationFrame(loop); }
      window.__extract = { get g() { return g; }, get S() { return S; }, mark };
    },
    close() { cancelAnimationFrame(g?.raf); dock?.remove(); if (C) { C.dispose(); removeEventListener('blur', C.blur); } g = C = S = dock = null; delete window.__extract; },
    msg: { probe(m) { if (g) { g.along = m.along; g.side = m.side; } } },
    preview(q) {
      UI.open('extract', { data: { seed: 77, region: 'chest', severity: 3, kind: q.get('kind') || 'gunshot', bpm: 102, fragments: q.has('one') ? [{ u: .6, v: .4, depth: 34, angle: 20 }] : [{ u: .6, v: .4, depth: 34, angle: 20 }, { u: .35, v: .55, depth: 26, angle: -30 }] },
        resume: q.get('stage') === '2' ? { found: q.has('one') ? [true] : [true, true], removed: q.has('one') ? [false] : [true, false], sc: [0, 0] } : null });
    },
  };
})());
