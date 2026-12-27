/* Suturing: irrigate → numb the edges → stitch from edge to edge → dressing. */
UI.view('suture', (() => {
  const MM = .001, clamp = UI.clamp, t = UI.t;
  const STEPS = ['irrigate', 'numb', 'stitch', 'dress'];
  const BAND = [.42, .64];            // needle depth that counts as a good bite (4 - 6 mm of 9.5)
  let C, S, w, dock, d, g, dress, ringEl;

  const markers = side => Array.from({ length: Math.ceil(d.injections / 2) + 1 }, (_, i) => i).slice(0, side > 0 ? Math.ceil(d.injections / 2) : Math.floor(d.injections / 2));
  const slotT = i => .5 + (i - (d.stitches - 1) / 2) * (.84 / Math.max(1, d.stitches - 1));

  function buildWound(R) {
    const len = 44 + d.severity * 9, gape = 3.2 + d.severity * 1.1;
    w = S.wounds.add({ type: 'laceration', uv: [.5, .5], angle: -1.12 + (R() - .5) * .2, length: len * MM, curve: (R() - .5) * 5 * MM, wobble: .4, jagged: .3 + R() * .3,
      gape: gape * MM, depth: (5 + d.severity) * MM, rim: .7, rimWidth: 3 * MM, swell: .7 * MM, seed: d.seed % 9999 });
    g.len = len; g.gape = gape;
  }

  function dirt(R, level) {
    for (let i = 0; i < 70; i++) {
      const at = w.edge(R(), R() < .5 ? 1 : -1, (.3 + R() * R() * 8) * MM);
      S.layers.splat('grime', at, (.8 + R() * 1.6) * MM, (.3 + R() * .5) * level, { seed: i, count: 4 });
    }
    for (let i = 0; i < 16; i++) S.layers.paint('grime', w.at(.05 + R() * .9).uv, 2.2 * MM, (.35 + R() * .4) * level, { hardness: .3, grain: .5, grainScale: 140 });
    for (let i = 0; i < 9; i++) S.layers.splat('blood', w.edge(R(), R() < .5 ? 1 : -1, R() * 5 * MM), (1.5 + R() * 2.5) * MM, .4 * level, { seed: 90 + i, count: 5 });
  }

  const dirty = () => clamp(g.mask.sum('grime') / g.mask0, 0, 1) * g.from;

  function go(step) {
    g.step = step;
    S.markers.clear();
    S.stitches.preview(null);
    S.tools.use([null, 'saline', 'syringe', 'needleDriver', null][step]);
    if (step === 2) showNumb();
    if (step === 3) showSlot();
    if (step === 4) {
      const c = w.at(.5);
      dress = Close.dressing(C, { uv: c.uv, angle: Math.atan2(-c.dir[1], c.dir[0]), size: [g.len + 28, 40], pad: [g.len + 12, 24], view: (g.len + 80) * MM,
        cover: Array.from({ length: 9 }, (_, i) => w.at(.05 + i * .1125).uv) });
    }
    paint();
  }
  const next = () => { UI.sound.good(); go(g.step + 1); };

  // ── numbing: a ring on each edge ──
  const numbSpots = () => [1, -1].flatMap(side => markers(side).map((_, i, a) => ({ side, tN: (i + .5) / a.length })));
  function showNumb() {
    g.spots.forEach((s, i) => S.markers.set('n' + i, { uv: s.uv, kind: s.ml >= 1 ? 'check' : 'ring', size: .0036, color: 0x2fd3c6, pulse: s.ml < 1 }));
  }
  const pair = tN => [w.edge(tN, g.L, 5 * MM), w.edge(tN, -g.L, 5 * MM)];      // left, right
  // ── stitching: enter on the left edge, leave on the right one ──
  function showSlot() {
    const i = g.done.length;
    S.markers.clear();
    if (i >= d.stitches) return;
    const tN = slotT(i), side = g.bite ? -1 : 1;
    [g.a, g.b] = pair(tN);
    S.markers.set('here', { uv: side > 0 ? g.a : g.b, kind: 'ring', size: .0036, color: 0x2fd3c6, pulse: true });
    S.markers.set('then', { uv: side > 0 ? g.b : g.bite.uv, kind: 'dashed', size: .003, color: 0xffffff, opacity: .6 });
  }
  const near = uv => { const h = S.tools.hit; return h ? S.distanceUv(h.uv, uv) / MM : 99; };

  function release() {
    if (g.step !== 3 || g.press == null) return;
    const depth = g.press;
    g.press = null;
    const good = depth >= BAND[0] && depth <= BAND[1];
    if (depth < .22) return dock.flash(t('suture.shallow'), 'warn');
    if (depth > .92) { S.layers.splat('blood', S.tools.hit?.uv || g.a, 2.4 * MM, .5, { count: 5 }); g.sc.hit(.2); UI.sound.bad(); g.bite = null; showSlot(); return dock.flash(t('suture.torn'), 'bad'); }
    const q = (good ? 1 : clamp(1 - Math.min(Math.abs(depth - BAND[0]), Math.abs(depth - BAND[1])) * 2.4, .3, 1)) * clamp(1.15 - g.off / 5, .5, 1);
    g.sc.hit(q);
    UI.sound.click();
    const uv = g.pressUv;
    if (!g.bite) { g.bite = { uv, depth }; showSlot(); return dock.flash(good ? t('suture.good_bite') : t('suture.uneven'), good ? '' : 'warn', 1400); }
    addStitch(slotT(g.done.length), g.bite.uv, uv);
    g.bite = null;
    S.stitches.preview(null);
    UI.sound.good();
    if (g.done.length >= d.stitches) return next();
    showSlot();
  }
  function addStitch(tN, a, b) {
    S.stitches.add({ a, b, knot: 'a', tails: 1, seed: g.done.length * 31 + 7 });
    w.close(tN, .93, .55 / d.stitches);
    g.done.push([tN, a, b]);
  }

  function frame(dt) {
    if (!g || g.over) return;
    const hit = S.tools.hit, tool = S.tools.active;
    ring(0);
    if (g.step === 1) {
      const on = C.lmb && hit;
      S.fluids.jet(on ? { on: true, from: tool.tipWorld(), to: hit, wash: { grime: 7.5, blood: 4 }, wet: 1, rate: 1, radius: 4.6 * MM } : false);
      if (on && tool) tool.set({ squeeze: 1 });
      g.cont = dirty();
      if (g.cont * 100 <= d.cleanAt && !C.lmb) return next();
    } else if (g.step === 2) {
      if (C.lmb && hit) {
        const i = g.spots.findIndex(s => s.ml < 1 && near(s.uv) < 4.5);
        if (i < 0) { if (!g.warned) { g.warned = true; g.sc.hit(.6); dock.flash(t('suture.numb_ring'), 'warn'); } }
        else {
          const s = g.spots[i];
          s.ml = Math.min(1, s.ml + dt / 1.3);
          tool?.set({ plunger: s.ml });
          s.bump = s.bump || S.bumps.add({ uv: s.uv, radius: .0014, height: .0001 });
          s.bump.set({ radius: (1.4 + 1.6 * s.ml) * MM, height: (.1 + .45 * s.ml) * MM });
          ring(s.ml);
          if (s.ml >= 1) { g.sc.hit(1); UI.sound.good(); showNumb(); if (g.spots.every(x => x.ml >= 1)) return next(); }
        }
      } else g.warned = false;
    } else if (g.step === 3) {
      if (g.press != null) {
        g.press = Math.min(1, g.press + dt / 1.35);
        tool?.set({ open: 0 });
        ring(g.press, BAND);
        if (g.press >= 1) { C.lmb = false; release(); }
      }
      S.stitches.preview(g.bite ? g.bite.uv : null, g.bite && hit ? hit.point : null);
    } else if (g.step === 4) {
      const r = dress.tick(dt);
      g.dr = r;
      if (r.state === 'placed' && r.cover && r.cover < .85 && !g.coverWarn) { g.coverWarn = true; dock.flash(t('suture.cover_all'), 'warn'); }
      if (r.state === 'carried') g.coverWarn = false;
      if (r.done) return finish();
    }
    if ((g.ui = (g.ui || 0) + dt) > .1) { g.ui = 0; paint(); }
  }

  // a small dial at the cursor while something is held
  function ring(p, band) {
    if (!p) { ringEl.hidden = true; return; }
    const at = S.pointer || { x: .5, y: .5 }, L = 2 * Math.PI * 28;
    ringEl.hidden = false;
    ringEl.style.left = at.x * 100 + '%'; ringEl.style.top = at.y * 100 + '%';
    const set = (c, from, to) => { const e = ringEl.querySelector(c); e.setAttribute('stroke-dasharray', `${(to - from) * L} ${L}`); e.setAttribute('stroke-dashoffset', -from * L); };
    set('.b', 0, p); set('.c', band ? band[0] : 0, band ? band[1] : 0);
  }

  function paint() {
    if (!g) return;
    const s = g.step, k = STEPS[s - 1];
    const numb = g.spots.filter(x => x.ml >= 1).length;
    dock.set({
      step: s, steps: 4, title: t(`suture.${k}`), text: t(`suture.${k}_text`),
      stats: s === 3 ? [{ k: t('suture.bite'), v: t(g.bite ? 'suture.right_edge' : 'suture.left_edge') }] : [],
      gauge: s === 1 ? { label: t('suture.dirt'), value: Math.round(g.cont * 100), unit: '%', pct: g.cont, band: [0, d.cleanAt / 100], tone: g.cont > .3 ? 'warn' : '', note: t('suture.target', d.cleanAt) }
        : s === 2 ? { label: t('suture.injections'), value: `${numb}/${g.spots.length}`, pct: g.spots.reduce((a, x) => a + x.ml, 0) / g.spots.length }
        : s === 3 ? (g.press != null ? { label: t('suture.depth'), value: UI.n(g.press * 9.5, 1), unit: 'mm', pct: g.press, band: BAND, note: '4 - 6 mm', tone: g.press > BAND[1] ? 'bad' : '' }
          : { label: t('suture.stitches'), value: `${g.done.length}/${d.stitches}`, pct: g.done.length / d.stitches })
        : { label: t('suture.seal'), value: Math.round((g.dr?.stuck || 0) * 100), unit: '%', pct: g.dr?.stuck || 0, note: t('suture.covered', Math.round((g.dr?.cover || 0) * 100)) },
      hints: s === 4 ? [{ keys: ['LMB'], label: t('hint.drag_rub') }] : [{ keys: ['LMB'], label: t('hint.hold') }, { keys: ['RMB'], label: t('hint.look') }],
    });
  }

  async function finish() {
    g.over = true;
    UI.sound.good();
    dock.set({ title: t('proc.done'), text: '', hints: [], onPause: null, onAbort: null });
    const score = Math.round(clamp(g.sc.value * 100, 0, 100));
    const r = await UI.game.finish({ score, stitches: g.done.length, contamination: Math.round(g.cont * 100) });
    if (!r?.ok && !UI.inGame) console.warn(r);
  }

  const snap = () => g.press != null || g.bite || (g.step === 4 && g.dr?.state === 'carried') ? null
    : { step: g.step, cont: g.cont, ml: g.spots.map(s => s.ml >= 1 ? 1 : 0), done: g.done.map(x => x[0]), sc: g.sc.state };

  return {
    async open(p, root) {
      d = p.data;
      const r = p.resume, R = UI.rng(d.seed);
      g = { step: 0, done: [], sc: Close.score(), from: (r ? Math.max(r.cont * 100, .5) : d.contamination) / 100, cont: 1, press: null };
      const len = (44 + d.severity * 9) * MM;
      C = await Close.start(root, { tools: ['saline', 'syringe', 'needleDriver'], scene: { region: d.region, tone: R(), seed: d.seed % 99999, focus: { uv: [.5, .5], size: [len + .024, .03], view: len * 2.5 }, drape: false } });
      if (!C) return;
      S = C.S;
      ringEl = UI.el('<div class="steer" hidden><svg viewBox="0 0 64 64"><circle class="a" cx="32" cy="32" r="28"/><circle class="c" cx="32" cy="32" r="28"/><circle class="b" cx="32" cy="32" r="28"/></svg></div>');
      root.append(ringEl);
      buildWound(R);
      S.controls.frame(S.stToUv(0, .009), len * 2.65, { pitch: 1.18 });
      g.L = S.project(w.edge(.5, 1, .005)).x < S.project(w.edge(.5, -1, .005)).x ? 1 : -1;      // which side is the left edge
      dirt(R, 1);
      g.mask = S.layers.mask(Array.from({ length: 25 }, (_, i) => w.at(i / 24).uv), (g.gape / 2 + 2.4) * MM);
      g.mask0 = Math.max(1e-6, g.mask.sum('grime'));
      S.fluids.bleed(w, .7 + d.severity * .35);
      S.layers.decay('wet', .06);
      g.spots = numbSpots().map(s => ({ ...s, uv: w.edge(s.tN, s.side, 5.5 * MM), ml: 0 }));
      dock = UI.dock({ onPause: snap, onAbort: () => UI.game.stop() });
      C.on('frame', frame);
      C.on('down', () => {
        if (g.step === 3 && !g.over) {
          const want = g.bite ? g.b : g.a, off = near(want);
          if (off > 7) return dock.flash(t(g.bite ? 'suture.aim_right' : 'suture.aim_left'), 'warn');
          g.press = 0; g.off = off; g.pressUv = S.tools.hit.uv.slice();
        }
      });
      C.on('up', release);
      if (r) {
        if (r.step > 1) { S.layers.clear('grime'); g.from = r.cont; g.cont = r.cont; }
        r.ml.forEach((v, i) => { if (v && g.spots[i]) { g.spots[i].ml = 1; g.spots[i].bump = S.bumps.add({ uv: g.spots[i].uv, radius: 3 * MM, height: .5 * MM }); } });
        r.done.forEach(tN => addStitch(tN, ...pair(tN)));
        g.sc.state = r.sc;
      }
      go(r ? r.step : 1);
      S.start();
      Object.assign(window, { __suture: { get g() { return g; }, S, w, go, get C() { return C; } } });
    },
    close() { dock?.remove(); C?.dispose(); C && removeEventListener('blur', C.blur); g = C = S = w = dock = dress = null; delete window.__suture; },
    preview(q) {
      UI.open('suture', { data: { seed: +(q.get('seed') || 4211), region: q.get('region') || 'l_arm', severity: +(q.get('sev') || 2), kind: 'laceration', contamination: 58, cleanAt: 5, injections: 4, stitches: 6 },
        resume: +q.get('stage') > 1 ? { step: +q.get('stage'), cont: .03, ml: [1, 1, 1, 1], done: q.get('stage') > 3 ? [.08, .248, .416, .584, .752, .92] : q.get('stage') > 2 ? [.08, .248] : [], sc: [0, 0] } : null });
    },
  };
})());
