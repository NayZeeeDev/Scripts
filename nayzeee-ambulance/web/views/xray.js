/* X-ray: aim the light field and expose two views on the patient, then read the films: mark the break, name it, sign. */
UI.view('xray', (() => {
  const t = UI.t, clamp = UI.clamp;
  const KINDS = ['transverse', 'oblique', 'spiral', 'comminuted'];
  let d, g, root, dock, box;

  const limb = () => d.region.includes('leg') ? 'leg' : 'arm';
  const side = () => d.region[0].toUpperCase();
  const film = view => ({ seed: d.seed, limb: limb(), side: side(), view, fracture: d.fracture });
  const share = () => UI.post('proc:screen', { key: 'lightbox', data: { films: g.shot, seed: d.seed, limb: limb(), side: side(), fracture: d.fracture, mark: g.mark, kind: g.kind } });

  function expose() {
    if (g.phase !== 'aim' || g.wait) return;
    if (!g.aim.ok) { g.sc.hit(.6); UI.sound.bad(); return dock.flash(t('xray.not_centred'), 'warn'); }
    g.wait = true;
    g.sc.hit(clamp(1.05 - g.aim.off * 4, .75, 1));
    UI.post('xray:expose');
    UI.sound.beep(1200, 500, .05);
    const fl = UI.el('<div class="flash"></div>'); root.append(fl);
    setTimeout(() => {
      fl.remove();
      if (!g) return;
      g.wait = false;
      g.shot.push(d.views[g.shot.length]);
      UI.sound.good();
      if (g.shot.length >= d.views.length) read(); else paint();
    }, 900);
  }

  function read() {
    g.phase = 'mark';
    UI.post('proc:mode', { mode: 'read' }); UI.post('xray:read');
    box = UI.el('<div class="lbox"><div class="glass"><canvas width="1120" height="760"></canvas></div><footer><i></i><span></span></footer></div>');
    box.querySelector('span').textContent = t('xray.viewer');
    root.append(box);
    const cv = box.querySelector('canvas');
    cv.addEventListener('pointermove', e => { const p = at(e); g.hover = p; draw(); });
    cv.addEventListener('pointerleave', () => { g.hover = null; draw(); });
    cv.addEventListener('pointerdown', e => {
      if (e.button || g.phase === 'done') return;
      const p = at(e);
      if (!p) return;
      g.mark = p.t; UI.sound.click();
      if (g.phase === 'mark') g.phase = 'compare';
      draw(); share(); paint();
    });
    document.fonts.ready.then(draw);
    draw(); share(); paint();
  }
  const PANES = [[70, 40, 460, 680], [590, 40, 460, 680]];
  function at(e) {
    const b = e.target.getBoundingClientRect(), x = (e.clientX - b.left) / b.width * 1120, y = (e.clientY - b.top) / b.height * 760;
    const i = PANES.findIndex(([px, py, w, h]) => x > px && x < px + w && y > py && y < py + h);
    if (i < 0) return null;
    const v = ((y - PANES[i][1]) / PANES[i][3] - Film.pad) / (1 - 2 * Film.pad);
    return v < 0 || v > 1 ? null : { t: v, x, y, i };
  }
  function draw() {
    if (!box || !g) return;
    const c = box.querySelector('canvas').getContext('2d');
    const bg = c.createRadialGradient(560, 380, 60, 560, 380, 760); bg.addColorStop(0, '#f4faff'); bg.addColorStop(1, '#cfe0ea'); c.fillStyle = bg; c.fillRect(0, 0, 1120, 760);
    d.views.forEach((v, i) => { const [x, y, w, h] = PANES[i]; c.save(); c.shadowColor = 'rgba(0,20,30,.5)'; c.shadowBlur = 16; c.fillStyle = '#05080a'; c.fillRect(x, y, w, h); c.restore(); Film.draw(c, x, y, w, h, film(v)); });
    if (g.mark != null) PANES.forEach(([x, y, w, h]) => {      // the mark lands at the same height on both views
      const yy = y + h * (Film.pad + g.mark * (1 - 2 * Film.pad));
      c.strokeStyle = '#ff5b5f'; c.lineWidth = 3; c.beginPath(); c.ellipse(x + w / 2, yy, 74, 40, 0, 0, 7); c.stroke();
      c.lineWidth = 2; c.setLineDash([7, 7]); c.globalAlpha = .6; c.beginPath(); c.moveTo(x + 14, yy); c.lineTo(x + w / 2 - 74, yy); c.moveTo(x + w / 2 + 74, yy); c.lineTo(x + w - 14, yy); c.stroke(); c.setLineDash([]); c.globalAlpha = 1;
    });
    if (g.hover && g.phase !== 'done') {      // magnifier
      const { x, y, i } = g.hover, z = 1.9, r = 105, [px, py, w, h] = PANES[i];
      c.save(); c.beginPath(); c.arc(x, y, r, 0, 7); c.clip(); c.fillStyle = '#05080a'; c.fillRect(x - r, y - r, 2 * r, 2 * r);
      c.translate(x, y); c.scale(z, z); c.translate(-x, -y); Film.draw(c, px, py, w, h, film(d.views[i])); c.restore();
      c.strokeStyle = 'rgba(8,175,162,.95)'; c.lineWidth = 3; c.beginPath(); c.arc(x, y, r, 0, 7); c.stroke();
    }
  }

  function paint() {
    if (!g) return;
    const v = d.views[g.shot.length] || '';
    if (g.phase === 'aim') dock.set({
      step: g.shot.length + 1, steps: 4, title: t('xray.position', t('xray.' + v)), text: t('xray.position_text'),
      stats: [{ k: t('xray.view'), v }, { k: t('xray.films'), v: `${g.shot.length}/${d.views.length}` }],
      gauge: { label: t('xray.centring'), value: UI.n(g.aim.off * 100, 1), unit: 'cm', pct: clamp(1 - g.aim.off / .25, 0, 1), tone: g.aim.ok ? '' : 'warn', note: t(g.aim.ok ? 'xray.centred' : 'xray.move') },
      hints: [{ keys: ['Mouse'], label: t('hint.move_field') }, { keys: ['LMB'], label: t('hint.expose') }], tools: [] });
    else dock.set({
      step: g.phase === 'mark' ? 3 : 4, steps: 4, title: t(g.phase === 'mark' ? 'xray.mark' : 'xray.sign'), text: t(g.phase === 'mark' ? 'xray.mark_text' : 'xray.sign_text'),
      stats: g.mark != null ? [{ k: t('xray.level'), v: Math.round(g.mark * 100), u: '%' }] : [], gauge: null,
      tools: g.phase === 'mark' ? [] : [...KINDS.map((k, i) => ({ id: k, key: i + 1, label: t('fracture.' + k), state: g.kind === k ? 'on' : '' })), { id: 'sign', key: 'Enter', label: t('xray.sign_btn'), icon: 'edit', state: g.kind ? 'next' : 'off' }],
      hints: g.phase === 'mark' ? [{ keys: ['LMB'], label: t('hint.mark') }] : [] });
  }
  async function tool(id) {
    if (id !== 'sign') { g.kind = id; share(); return paint(); }
    g.phase = 'done';
    UI.sound.good();
    dock.set({ title: t('proc.done'), text: t('xray.finding', t('fracture.' + g.kind), t('region.' + d.region)), tools: [], stats: [], onPause: null, onAbort: null });
    box.classList.add('signed');
    setTimeout(() => g && UI.game.finish({ score: Math.round(clamp(g.sc.value * 100, 0, 100)), t: g.mark, kind: g.kind }), 1300);
  }
  const snap = () => g.wait ? null : { shot: g.shot, mark: g.mark, kind: g.kind, sc: g.sc.state };

  return {
    async open(p, r0) {
      d = p.data; root = r0; box = null;
      const r = p.resume;
      g = { phase: 'aim', shot: r?.shot || [], mark: r?.mark ?? null, kind: r?.kind || null, aim: { off: .2, ok: false }, sc: Close.score() };
      if (r) g.sc.state = r.sc;
      await UI.load('core/film.js');
      dock = UI.dock({ onPause: snap, onAbort: () => UI.game.stop(), onTool: tool });
      root.addEventListener('pointerdown', e => { if (e.button === 0 && g?.phase === 'aim') expose(); });
      if (g.shot.length >= d.views.length) { read(); if (g.mark != null) { g.phase = 'compare'; draw(); paint(); } } else paint();
      window.__xray = { get g() { return g; }, expose, tool };
    },
    close() { dock?.remove(); g = null; dock = null; delete window.__xray; },
    msg: { aim(m) { if (g) { g.aim = m; if (g.phase === 'aim') paint(); } } },
    preview(q) {
      const st = q.get('stage');
      UI.open('xray', { data: { seed: +(q.get('seed') || 5), region: q.get('region') || 'l_arm', severity: 2, views: ['AP', 'LAT'], tolerance: .06, fracture: { t: .46, kind: q.get('kind') || 'oblique', bone: 1 } },
        resume: st > 1 ? { shot: ['AP', 'LAT'], mark: st > 2 ? .47 : null, kind: st > 2 ? 'oblique' : null, sc: [2, 2] } : null });
    },
  };
})());
