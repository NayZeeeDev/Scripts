/* C-arm procedure: position the arm → contrast run, find the leak → steer the wire → place the coil → pull the wire out → final run.
   The live picture sits top right; the patient and the medic's hands stay in view. */
UI.view('carm', (() => {
  const t = UI.t, clamp = UI.clamp, lerp = UI.lerp, J = () => Angio.J;
  const STEPS = ['position', 'run', 'steer', 'coil', 'withdraw', 'verify'];
  let d, g, root, dock, pip;

  const go = i => {
    g.i = i; g.step = STEPS[i]; g.k = g.step === 'verify' || g.step === 'run' ? 0 : g.k;
    if (i === 1) { UI.post('proc:mode', { mode: 'hands' }); UI.post('carm:hands'); }
    pip.classList.toggle('pick', g.step === 'run');
    paint();
  };
  const next = () => { UI.sound.good(); go(g.i + 1); };
  const aligned = () => Math.abs(g.h - d.target.height) <= d.heightTol && Math.abs(g.a - d.target.angle) <= d.angleTol;

  function frame(now) {
    if (!g || g.over) return;
    g.raf = requestAnimationFrame(frame);
    const dt = Math.min(.2, (now - g.last) / 1000 || .016); g.last = now; g.t += dt;
    if (g.step === 'position') {
      const k = 1 - Math.exp(-dt * 6);
      g.h = lerp(g.h, (.5 - g.my) * 44, k); g.a = lerp(g.a, (g.mx - .5) * 100, k);
      if ((g.post = (g.post || 0) + dt) > .06) { g.post = 0; UI.post('carm:set', { height: g.h, angle: g.a, roll: 1 }); }
    } else if (g.step === 'run' || g.step === 'verify') {
      if (g.lmb && g.dye > 0) { g.k = Math.min(1, g.k + dt / 1.6); g.dye = Math.max(0, g.dye - dt * 9); } else g.k = Math.max(0, g.k - dt / (g.lmb ? 2 : 5));
      g.peak = Math.max(g.peak || 0, g.k);
    } else if (g.step === 'steer') steer(dt);
    else if (g.step === 'coil') {
      if (g.lmb && g.coil < 1.12) { g.coil += dt / 4.2; if (g.coil > 1.1) { g.coil = .5; g.sc.hit(.2); UI.sound.bad(); g.lmb = false; dock.flash(t('carm.coil_over'), 'bad'); } }
    } else if (g.step === 'withdraw') {
      if (g.lmb || g.rmb) {
        const v = dt * .3 * clamp(g.pull || 1, .5, 1.5);
        if (g.on) { g.s -= v; if (g.s <= 0) { g.s = J()[g.on - 1]; g.on = 0; } } else g.s = Math.max(0, g.s - v);
        if (!g.on && g.s <= 0) { g.lmb = g.rmb = false; return next(); }
      }
    }
    render();
    if ((g.ui += dt) > .1) { g.ui = 0; paint(); if ((g.scr = (g.scr || 0) + 1) % 3 === 0) UI.post('proc:screen', { key: 'angio_monitor', data: picture() }); }
  }

  // LMB pushes, RMB pulls back, the mouse turns the tip. The tip decides whether the wire takes a side vessel at a junction.
  function steer(dt) {
    g.tip = lerp(g.tip, clamp((g.mx - .5) * 5, -1, 1), 1 - Math.exp(-dt * 10));
    const dir = (g.lmb ? 1 : 0) - (g.rmb ? 1 : 0);
    let v = dir * dt * .16;
    if (dir > 0) {
      const atEnd = g.on ? g.s >= .95 : g.s >= .97;
      if (atEnd) { v = 0; g.force += dt * .9; }
      else g.force = lerp(g.force, .18 + .22 * Math.abs(g.tip) * (g.on ? 1 : .6), 1 - Math.exp(-dt * 4));
      if (g.force > .92) { g.force = .2; g.sc.hit(.15); g.lmb = false; UI.sound.bad(); dock.flash(t('carm.too_hard'), 'bad'); }
    } else g.force = Math.max(0, g.force - dt * 1.6);
    if (!v) return;
    const old = g.s; g.s += v;
    if (!g.on) {
      g.s = clamp(g.s, 0, .97);
      if (dir > 0) for (let b = 1; b <= 4; b++) if (old < J()[b - 1] && g.s >= J()[b - 1] && g.tip * Angio.SIDE[b - 1] > .55) { g.on = b; g.s = .01; UI.sound.tick(); if (b !== d.target.branch) { g.sc.hit(.65); dock.flash(t('carm.wrong_vessel'), 'warn'); } else dock.flash(t('carm.in_vessel'), '', 1600); break; }
    } else if (g.s <= 0) { g.s = J()[g.on - 1] - .015; g.on = 0; }
    if (g.on === d.target.branch && g.s >= .58) { g.s = .58; g.lmb = false; g.sc.hit(1); g.force = 0; next(); }
  }

  const picture = () => {
    const mis = g.step === 'position';
    return { t: +g.t.toFixed(2), seed: d.seed, branch: d.target.branch, contrast: g.step === 'steer' || g.step === 'coil' ? .16 : g.step === 'withdraw' ? 0 : +(mis ? .3 : g.k).toFixed(3), off: mis ? [+((g.a - d.target.angle) / 130).toFixed(3), +((g.h - d.target.height) / 70).toFixed(3)] : [0, 0],
      wire: { on: g.on, s: +g.s.toFixed(4) }, cath: 1, coil: Math.min(1, g.coil), sealed: g.sealed, tip: +g.tip.toFixed(2), mark: g.mark };
  };
  function render() { Angio.draw(pip.ctx, 760, 760, picture()); }

  function paint() {
    if (!g) return;
    const s = g.step, inBand = g.coil >= .9 && g.coil <= 1.02;
    const G = {
      position: () => ({ label: t('carm.angle'), value: UI.n(g.a, 0), unit: '°', mark: (g.a + 50) / 100, band: [(d.target.angle - d.angleTol + 50) / 100, (d.target.angle + d.angleTol + 50) / 100], note: t(aligned() ? 'carm.aligned' : 'carm.not_aligned') }),
      run: () => ({ label: t('carm.contrast'), value: Math.round(g.dye), unit: 'mL', pct: g.dye / 60, tone: g.dye < 15 ? 'warn' : '' }),
      steer: () => ({ label: t('carm.force'), value: Math.round(g.force * 100), unit: '%', pct: g.force, tone: g.force > .7 ? 'bad' : g.force > .5 ? 'warn' : '' }),
      coil: () => ({ label: t('carm.coil_out'), value: Math.round(g.coil * 100), unit: '%', pct: g.coil / 1.12, band: [.9 / 1.12, 1.02 / 1.12], tone: g.coil > 1.02 ? 'bad' : '' }),
      withdraw: () => ({ label: t('carm.wire_in'), value: Math.round((g.on ? J()[g.on - 1] + g.s : g.s) * 34), unit: 'cm', pct: g.on ? J()[g.on - 1] + g.s : g.s }),
      verify: () => ({ label: t('carm.contrast'), value: Math.round(g.dye), unit: 'mL', pct: g.dye / 60 }),
    }[s]();
    dock.set({
      step: g.i + 1, steps: 6, title: t('carm.' + s), text: t('carm.' + s + '_text'), gauge: G,
      stats: s === 'position' ? [{ k: t('carm.height'), v: (g.h > 0 ? '+' : '') + UI.n(g.h, 0), u: 'cm', tone: Math.abs(g.h - d.target.height) <= d.heightTol ? 'good' : '' }, { k: t('carm.arm'), v: UI.n(g.a, 0) + '°', tone: Math.abs(g.a - d.target.angle) <= d.angleTol ? 'good' : '' }]
        : s === 'steer' ? [{ k: t('carm.tip'), v: g.tip < -.55 ? t('carm.left') : g.tip > .55 ? t('carm.right') : t('carm.straight') }, { k: t('carm.vessel'), v: g.on ? 'V' + g.on : t('carm.main'), tone: g.on && g.on !== d.target.branch ? 'bad' : g.on ? 'good' : '' }]
        : [],
      tools: s === 'coil' ? [{ id: 'detach', key: 'E', label: t('carm.detach'), icon: 'check', state: inBand && !g.lmb ? 'next' : 'off' }] : s === 'verify' ? [{ id: 'sign', key: 'E', label: t('carm.finish'), icon: 'edit', state: g.peak > .85 ? 'next' : 'off' }] : [],
      hints: { position: [{ keys: ['Mouse'], label: t('hint.arm') }, { keys: ['LMB'], label: t('hint.lock') }], run: [{ keys: ['Space'], label: t('hint.inject') }, { keys: ['LMB'], label: t('hint.mark_leak') }],
        steer: [{ keys: ['LMB'], label: t('hint.push') }, { keys: ['RMB'], label: t('hint.back') }, { keys: ['Mouse'], label: t('hint.turn_tip') }], coil: [{ keys: ['LMB'], label: t('hint.hold') }], withdraw: [{ keys: ['LMB'], label: t('hint.pull') }], verify: [{ keys: ['Space'], label: t('hint.inject') }] }[s],
    });
  }

  function down(e) {
    if (!g || g.over) return;
    if (g.step === 'position' && e.button === 0) {
      if (!aligned()) { g.sc.hit(.7); UI.sound.bad(); return dock.flash(t('carm.not_aligned'), 'warn'); }
      g.sc.hit(1); return next();
    }
    if (g.step === 'run') {
      if (e.button || !e.target.closest('.pip')) return;
      if (g.k < .35 && (g.peak || 0) < .6) return dock.flash(t('carm.run_first'), 'warn');
      const b = pip.querySelector('canvas').getBoundingClientRect(), x = (e.clientX - b.left) / b.width, y = (e.clientY - b.top) / b.height;
      const near = [1, 2, 3, 4].map(q => { const p = Angio.branch(q, .75); return [Math.hypot(p[0] - x, p[1] - y), q]; }).sort((p, q) => p[0] - q[0])[0];
      if (near[0] > .17) return;
      if (near[1] !== d.target.branch) { g.sc.hit(.4); UI.sound.bad(); return dock.flash(t('carm.not_leaking'), 'warn'); }
      g.mark = near[1]; g.sc.hit(1); return next();
    }
    if (e.button === 0) g.lmb = true;
    if (e.button === 2) g.rmb = true;
  }
  const up = e => { if (!g) return; if (e.button === 0) g.lmb = false; if (e.button === 2) g.rmb = false; };
  const move = e => { if (g) { g.mx = e.clientX / innerWidth; g.my = e.clientY / innerHeight; } };
  async function tool(id) {
    if (id === 'detach') { g.coil = Math.min(1, g.coil); g.sealed = true; g.sc.hit(1); return next(); }
    g.over = true; cancelAnimationFrame(g.raf);
    dock.set({ title: t('proc.done'), text: t('carm.sealed'), tools: [], hints: [], stats: [], gauge: null, onPause: null, onAbort: null });
    UI.sound.good();
    setTimeout(() => g && UI.game.finish({ score: Math.round(clamp(g.sc.value * 100, 0, 100)), branch: g.mark, sealed: g.sealed, wireOut: g.s <= 0 && !g.on }), 900);
  }
  const snap = () => g.lmb || g.rmb || g.step === 'coil' && g.coil > 0 ? null : { i: g.i, on: g.on, s: g.s, coil: g.coil, sealed: g.sealed, mark: g.mark, dye: Math.max(g.dye, 25), sc: g.sc.state };

  return {
    async open(p, r0) {
      d = p.data; root = r0;
      const r = p.resume;
      g = { t: 0, last: performance.now(), ui: 1, mx: .5, my: .5, h: 0, a: 0, k: 0, dye: 60, on: 0, s: 0, tip: 0, force: 0, coil: 0, sealed: false, mark: null, sc: Close.score(), step: 'position', i: 0 };
      if (r) { Object.assign(g, { on: r.on, s: r.s, coil: r.coil, sealed: r.sealed, mark: r.mark, dye: r.dye, h: d.target.height, a: d.target.angle }); g.sc.state = r.sc; }
      await UI.load('core/angio.js');
      pip = UI.el(`<div class="pip"><header><i></i><b>${UI.esc(t('carm.live'))}</b><span class="num"></span></header><canvas width="760" height="760"></canvas></div>`);
      pip.ctx = pip.querySelector('canvas').getContext('2d');
      root.append(pip);
      dock = UI.dock({ onPause: snap, onAbort: () => UI.game.stop(), onTool: tool });
      root.addEventListener('pointerdown', down); root.addEventListener('contextmenu', e => e.preventDefault());
      addEventListener('pointerup', up); addEventListener('pointermove', move);
      UI.post('carm:set', { height: g.h, angle: g.a, roll: 1 });
      go(r ? r.i : 0);
      g.raf = requestAnimationFrame(frame);
      window.__carm = { get g() { return g; }, d, go, tool };
    },
    key(e, isDown) { if (e.code === 'Space' && g && (g.step === 'run' || g.step === 'verify')) { g.lmb = isDown; return true; } return false; },
    close() { cancelAnimationFrame(g?.raf); removeEventListener('pointerup', up); removeEventListener('pointermove', move); dock?.remove(); g = null; dock = null; delete window.__carm; },
    preview(q) {
      const i = +(q.get('stage') || 1) - 1;
      UI.open('carm', { data: { seed: 9, region: 'abdomen', severity: 2, heightTol: 1.5, angleTol: 3, target: { branch: 2, height: 5, angle: -12 } },
        resume: i ? { i, on: i > 2 && i < 5 ? 2 : 0, s: i === 2 ? .4 : i > 2 && i < 5 ? .58 : 0, coil: i > 3 ? 1 : 0, sealed: i > 3, mark: i > 1 ? 2 : null, dye: 60, sc: [2, 2] } : null });
    },
  };
})());
