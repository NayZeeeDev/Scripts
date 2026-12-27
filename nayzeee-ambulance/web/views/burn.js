/* Burn care: cool → cut away dead tissue → harvest a donor graft → mesh it → lay, smooth and staple → dressing.
   A minor burn needs no graft: cool → clean → dressing. A thermal camera picture sits in the top right corner. */
UI.view('burn', (() => {
  const MM = .001, clamp = UI.clamp, lerp = UI.lerp, t = UI.t;
  const SPEED = [18, 42], STRIP = 70;           // dermatome: good speed (mm/s), strip length (mm)
  const NX = 40, NY = 26;
  let C, S, w, dock, d, g, root, dress, therm, bench;

  const inBurn = (s, tt, k = 1) => (s / g.rx) ** 2 + (tt / g.ry) ** 2 <= k * k;
  const uv = (s, tt) => S.stToUv(s * MM, tt * MM);

  // ── heat: a coarse grid over the burn, cooled by the spray, warming back a little ──
  const cell = (i, j) => [(i / (NX - 1) - .5) * g.rx * 3, (j / (NY - 1) - .5) * g.ry * 3];
  function heatInit(temp) {
    const R = UI.rng(d.seed + 5);
    g.heat = new Float32Array(NX * NY);
    for (let j = 0; j < NY; j++) for (let i = 0; i < NX; i++) {
      const [s, tt] = cell(i, j), r = Math.hypot(s / g.rx, tt / g.ry);
      g.heat[j * NX + i] = lerp(33.2, temp, clamp(1.25 - r, 0, 1) ** .7) + (R() - .5) * .5;
    }
  }
  function heatStats() {
    let sum = 0, n = 0, max = 0;
    for (let j = 0; j < NY; j++) for (let i = 0; i < NX; i++) { const [s, tt] = cell(i, j); if (inBurn(s, tt)) { const v = g.heat[j * NX + i]; sum += v; n++; if (v > max) max = v; } }
    g.temp = sum / n; g.max = max;
  }
  function cool(s, tt, dt) {
    for (let j = 0; j < NY; j++) for (let i = 0; i < NX; i++) {
      const [a, b] = cell(i, j), r2 = ((a - s) ** 2 + (b - tt) ** 2) / 170;
      if (r2 < 6) { const k = j * NX + i; g.heat[k] += (26 - g.heat[k]) * Math.min(1, dt * 1.9 * Math.exp(-r2)); }
    }
  }
  const LUT = [[8, 6, 40], [70, 20, 120], [170, 40, 110], [236, 96, 50], [252, 180, 60], [255, 246, 200]];
  function drawThermal() {
    const c = therm.ctx, im = therm.im, px = im.data;
    for (let k = 0; k < NX * NY; k++) {
      const v = clamp((g.heat[k] - 26) / 19, 0, .999) * 5, a = LUT[v | 0], b = LUT[(v | 0) + 1], f = v % 1;
      for (let q = 0; q < 3; q++) px[k * 4 + q] = lerp(a[q], b[q], f);
      px[k * 4 + 3] = 255;
    }
    therm.small.getContext('2d').putImageData(im, 0, 0);
    c.imageSmoothingEnabled = true; c.imageSmoothingQuality = 'high';
    c.drawImage(therm.small, 0, 0, 320, 208);
    const h = S.tools.hit || S.raycast();
    if (h) {
      const x = (h.s / MM / (g.rx * 3) + .5) * 320, y = (h.t / MM / (g.ry * 3) + .5) * 208;
      c.strokeStyle = '#fff'; c.lineWidth = 1.5; c.beginPath(); c.arc(x, y, 7, 0, 7); c.moveTo(x - 12, y); c.lineTo(x + 12, y); c.moveTo(x, y - 12); c.lineTo(x, y + 12); c.stroke();
    }
    therm.el.querySelector('b').textContent = g.max.toFixed(1);
  }

  // ── dead tissue: islands that have to be shaved off, tracked as a mask ──
  function buildEschar(R) {
    g.isles = Array.from({ length: 3 + d.severity }, (_, i) => { const a = i / (3 + d.severity) * 6.28 + R(), r = .2 + R() * .42; return [Math.cos(a) * r * g.rx, Math.sin(a) * r * g.ry, 7 + R() * 5]; });
    g.isles.forEach(([s, tt, r], i) => { for (let k = 0; k < 7; k++) S.layers.splat('eschar', uv(s + (R() - .5) * r, tt + (R() - .5) * r * .8), r * .62 * MM, .85, { seed: i * 9 + k, count: 6 }); });
    g.dead = S.layers.mask(g.isles.flatMap(([s, tt, r]) => [uv(s, tt), uv(s - r * .5, tt), uv(s + r * .5, tt), uv(s, tt - r * .5), uv(s, tt + r * .5)]), 7 * MM);
    g.dead0 = Math.max(1e-6, g.dead.sum('eschar'));
  }

  // ── graft sheet: a skin coloured mesh that follows the body, with the slits of the chosen ratio ──
  function graftTexture(ratio, stretch) {
    const W = 1024, H = 640, cv = document.createElement('canvas'); cv.width = W; cv.height = H;
    const c = cv.getContext('2d'), R = UI.rng(d.seed + 9);
    c.fillStyle = '#d9a488'; c.fillRect(0, 0, W, H);
    for (let i = 0; i < 900; i++) { c.fillStyle = `rgba(${190 + R() * 50},${120 + R() * 40},${100 + R() * 30},.16)`; c.beginPath(); c.arc(R() * W, R() * H, 4 + R() * 26, 0, 7); c.fill(); }
    if (ratio) {
      const sx = ratio > 2 ? 64 : 48, sy = ratio > 2 ? 40 : 26, open = (ratio > 2 ? 1.05 : .6) * stretch;
      c.globalCompositeOperation = 'destination-out';
      for (let row = 0, y = sy / 2; y < H; y += sy, row++) for (let x = (row % 2) * sx / 2; x < W + sx; x += sx) {
        c.beginPath(); c.moveTo(x - sx * .43, y); c.quadraticCurveTo(x, y - sy * open, x + sx * .43, y); c.quadraticCurveTo(x, y + sy * open, x - sx * .43, y); c.fill();
      }
    }
    return cv;
  }
  function buildGraft() {
    const T = window.THREE, nx = 36, ny = 24, geo = new T.PlaneGeometry(1, 1, nx, ny);
    const tex = new T.CanvasTexture(graftTexture(g.mesh, 1)); tex.encoding = T.sRGBEncoding; tex.anisotropy = 4;
    const mat = new T.MeshStandardMaterial({ map: tex, color: 0xd8b09c, transparent: true, alphaTest: .35, roughness: .5, side: T.DoubleSide });
    const me = new T.Mesh(geo, mat); me.renderOrder = 5; me.frustumCulled = false; me.receiveShadow = me.castShadow = true;
    S.scene.add(me);
    g.sheet = { me, nx, ny, s: -g.rx * 1.6, t: 0, lift: 9, placed: false, w: g.rx * 2.2, h: g.ry * 2.2, smooth: 0 };
    shapeGraft();
  }
  function shapeGraft() {
    const q = g.sheet, p = q.me.geometry.attributes.position;
    for (let j = 0, k = 0; j <= q.ny; j++) for (let i = 0; i <= q.nx; i++, k++) {
      const a = i / q.nx - .5, b = j / q.ny - .5, round = 1 - .10 * (4 * a * a) * (4 * b * b) * 2;
      const s = q.s + a * q.w * round, tt = q.t + b * q.h * round, f = S.surfaceAt(uv(s, tt));
      const wrinkle = q.placed ? (1 - q.smooth) * 1.6 * (.5 + .5 * Math.sin(i * .9 + j * .5)) : 1.5 * Math.sin(i * .35) * Math.cos(j * .4);
      const n = f.normal, up = (q.lift + .5 + wrinkle) * MM;
      p.setXYZ(k, f.point.x + n.x * up, f.point.y + n.y * up, f.point.z + n.z * up);
    }
    p.needsUpdate = true; q.me.geometry.computeVertexNormals();
  }
  const stapleSpots = () => Array.from({ length: d.staples }, (_, i) => { const a = i / d.staples * 6.283 + .2; return [Math.cos(a) * g.rx * 1.0, Math.sin(a) * g.ry * 1.0, a]; });
  function staple([s, tt, a]) {
    const T = window.THREE, f = S.surfaceAt(uv(s, tt)), geo = new T.TubeGeometry(new T.CatmullRomCurve3([[-3.2, -1], [-3.1, .8], [-2.4, 1.2], [2.4, 1.2], [3.1, .8], [3.2, -1]].map(p => new T.Vector3(p[0] * MM, p[1] * MM, 0))), 18, .33 * MM, 6);
    const me = new T.Mesh(geo, g.steel ||= new T.MeshStandardMaterial({ color: 0xc8ced4, metalness: .95, roughness: .28 }));
    me.position.copy(f.point); me.quaternion.setFromUnitVectors(new T.Vector3(0, 1, 0), f.normal); me.rotateY(-a + Math.PI / 2); me.castShadow = true; me.renderOrder = 6;
    S.scene.add(me); S.controls.shake(.12, 90); UI.sound.beep(320, 40, .05, 'square');
  }

  // ── mesher bench (step 4) ──
  function drawBench() {
    const c = bench.ctx, W = 1200, H = 460, k = g.crank, sheet = bench.sheet;
    c.clearRect(0, 0, W, H);
    const steel = (y0, y1, a, b) => { const q = c.createLinearGradient(0, y0, 0, y1); q.addColorStop(0, a); q.addColorStop(.45, '#eef2f4'); q.addColorStop(1, b); return q; };
    c.fillStyle = '#c9dfe2'; c.fillRect(60, 150, 1080, 160); c.fillStyle = 'rgba(0,30,34,.12)'; for (let x = 60; x < 1140; x += 12) c.fillRect(x, 150, 2, 160);
    const x = lerp(90, 700, k), gap = 600, len = 340;      // the sheet moves right through the rollers at x = 600
    if (g.mesh) {
      c.save(); c.beginPath(); c.rect(0, 0, gap, H); c.clip(); c.drawImage(bench.plain, x, 165, len, 130); c.restore();
      c.save(); c.beginPath(); c.rect(gap, 0, W, H); c.clip(); c.drawImage(sheet, x, 165 - (g.mesh > 2 ? 26 : 10) * k, len * (1 + (g.mesh - 1) * .12), 130 + (g.mesh > 2 ? 52 : 20) * k); c.restore();
    } else c.drawImage(bench.plain, 90, 165, len, 130);
    for (const [y, dir] of [[92, 1], [318, -1]]) {
      c.fillStyle = steel(y, y + 50, '#59626a', '#4a525a'); c.fillRect(gap - 34, y - (dir > 0 ? 0 : 0), 68, 52);
      c.fillStyle = 'rgba(0,0,0,.35)'; const off = (k * 260) % 14; for (let q = -28 + off; q < 32; q += 14) c.fillRect(gap + q, y, 3, 52);
    }
    c.fillStyle = steel(100, 360, '#8a949b', '#6b747b'); c.beginPath(); c.roundRect(gap - 60, 60, 26, 340, 8); c.roundRect(gap + 34, 60, 26, 340, 8); c.fill();
    c.save(); c.translate(gap, 60); c.rotate(k * 14); c.strokeStyle = '#dfe5e8'; c.lineWidth = 12; c.lineCap = 'round'; c.beginPath(); c.moveTo(0, 0); c.lineTo(0, -44); c.stroke(); c.fillStyle = '#15191b'; c.beginPath(); c.arc(0, -44, 13, 0, 7); c.fill(); c.restore();
  }

  // ── flow ──
  const steps = () => d.graft ? ['cool', 'excise', 'harvest', 'mesh', 'lay', 'dress'] : ['cool', 'excise', 'dress'];
  function go(i) {
    g.i = i; g.step = steps()[i];
    S.markers.clear();
    bench.el.hidden = g.step !== 'mesh';
    const tool = { cool: 'saline', excise: 'scalpel', harvest: 'dermatome', lay: null }[g.step] || null;
    S.tools.use(tool, tool === 'dermatome' ? { yaw: -Math.PI / 2 } : undefined);
    if (g.step === 'harvest') {
      g.cut = g.cut || 0; g.front = -STRIP / 2; g.donorT = -g.ry - 46;
      S.controls.limits.pan = .12;
      S.controls.frame(uv(0, g.donorT), .17, { instant: false, pitch: 1.15 });
      S.markers.set('a', { uv: uv(-STRIP / 2, g.donorT), kind: 'ring', size: .006, color: 0x2fd3c6, pulse: true });
      S.markers.set('b', { uv: uv(STRIP / 2, g.donorT), kind: 'dashed', size: .006, color: 0xffffff, opacity: .6 });
    } else if (g.step !== 'dress') S.controls.frame([.5, .5], g.view, { instant: false, pitch: 1.2 });
    if (g.step === 'mesh') { g.crank = g.crank || 0; drawBench(); }
    if (g.step === 'lay' && !g.sheet) buildGraft();
    if (g.step === 'dress') dress = Close.dressing(C, { uv: [.5, .5], angle: 0, size: [g.rx * 2 + 46, g.ry * 2 + 40], pad: [g.rx * 2 + 24, g.ry * 2 + 20], view: g.view * 1.35, away: 0,
      cover: [[0, 0], [.7, 0], [-.7, 0], [0, .7], [0, -.7], [.5, .5], [-.5, -.5], [.5, -.5], [-.5, .5]].map(([a, b]) => uv(a * g.rx, b * g.ry)) });
    paint();
  }
  const next = () => { UI.sound.good(); go(g.i + 1); };

  function frame(dt) {
    if (!g || g.over) return;
    const hit = S.tools.hit, tool = S.tools.active, hs = hit ? hit.s / MM : 0, ht = hit ? hit.t / MM : 0;
    if (g.step === 'cool') {
      const on = C.lmb && hit;
      S.fluids.jet(on ? { on: true, from: tool.tipWorld(), to: hit, wash: { soot: .7, grime: .7 }, wet: 1, rate: .8, radius: 6 * MM } : false);
      if (on) cool(hs, ht, dt);
      heatStats();
      if (g.temp <= d.coolTo && !C.lmb) return next();
    } else if (g.step === 'excise') {
      if (C.lmb && hit) {
        const on = S.layers.sample('eschar', hit.uv);
        const moved = g.last ? Math.hypot(hs - g.last[0], ht - g.last[1]) : 0;
        if (moved > .15) {
          S.layers.erase('eschar', hit.uv, 4.2 * MM, clamp(dt * 9, 0, 1), { hardness: .45 });
          if (on > .12) { if (Math.random() < .25) S.layers.paint('blood', hit.uv, .9 * MM, .35, { hardness: .4 }); g.sc.hit(1); g.miss = 0; }
          else if (!isleNear(hs, ht)) {
            g.miss = (g.miss || 0) + dt;
            if (g.miss > .35) { g.miss = 0; g.sc.hit(.1); g.sc.hit(.1); S.layers.splat('blood', hit.uv, 2 * MM, .5, { count: 4 }); UI.sound.bad(); dock.flash(t('burn.healthy'), 'bad'); }
          }
        }
        g.last = [hs, ht];
      } else g.last = null;
      g.left = clamp(g.dead.sum('eschar') / g.dead0, 0, 1);
      if (g.left < .06 && !C.lmb) { S.layers.clear('eschar'); return next(); }
    } else if (g.step === 'harvest') {
      const lane = Math.abs(ht - g.donorT) < 14;
      if (C.lmb && hit && lane && (g.running || Math.abs(hs - g.front) < 12)) {
        g.running = true;
        const adv = Math.min(Math.max(0, hs - g.front), 90 * dt);
        g.speed = lerp(g.speed || 0, adv / Math.max(dt, .001), 1 - Math.exp(-dt * 9));
        if (adv > 0) {
          for (let x = 0; x < adv; x += 1.2) { const at = uv(g.front + x, g.donorT); S.layers.paint('wet', at, [2 * MM, 22 * MM], .5, { hardness: .7 }); S.layers.paint('blood', at, [1.6 * MM, 21 * MM], .07, { hardness: .6, grain: .8, grainScale: 180 }); }
          g.front += adv; g.cut = (g.front + STRIP / 2) / STRIP;
          g.sc.hit(g.speed > SPEED[1] ? .35 : g.speed < SPEED[0] * .5 ? .6 : 1);
          if (g.speed > SPEED[1] * 1.35 && !(g.fast > g.now)) { g.fast = g.now + 1.5; dock.flash(t('burn.slower'), 'warn'); }
        }
        S.markers.set('a', { uv: uv(g.front, g.donorT), kind: 'ring', size: .006, color: 0x2fd3c6, pulse: true });
        if (g.cut >= 1) { S.tools.press(false); return next(); }
      } else { g.running = false; g.speed = 0; if (C.lmb && !(g.fast > g.now)) { g.fast = g.now + 2; dock.flash(t('burn.on_ring'), 'warn'); } }
    } else if (g.step === 'mesh') {
      if (g.holdCrank && g.mesh) { g.crank = Math.min(1, g.crank + dt / 2.6); drawBench(); if (Math.floor(g.crank * 24) !== g.click) { g.click = Math.floor(g.crank * 24); UI.sound.tick(); } if (g.crank >= 1) return next(); }
    } else if (g.step === 'lay') {
      const q = g.sheet, h = S.raycast();
      if (!q.placed) { if (h && C.lmb) { const k = 1 - Math.exp(-dt * 12); q.s = lerp(q.s, h.s / MM, k); q.t = lerp(q.t, h.t / MM, k); shapeGraft(); } }
      else if (q.smooth < 1) {
        if (q.lift > 0) { q.lift = Math.max(0, q.lift - dt * 40); shapeGraft(); }
        if (C.lmb && h && inBurn(h.s / MM - q.s, h.t / MM - q.t, 1.15)) { const m = g.last ? Math.hypot(h.s / MM - g.last[0], h.t / MM - g.last[1]) : 0; q.smooth = Math.min(1, q.smooth + m / 260); g.last = [h.s / MM, h.t / MM]; if (m) shapeGraft(); if (q.smooth >= 1) { UI.sound.good(); S.tools.use('stapler'); showStaples(); } }
        else g.last = null;
      }
    } else if (g.step === 'dress') {
      const r = g.dr = dress.tick(dt);
      if (r.done) return finish();
    }
    g.now += dt;
    if ((g.ui = (g.ui || 0) + dt) > .1) { g.ui = 0; drawThermal(); paint(); }
  }
  const isleNear = (s, tt) => g.isles.some(([a, b, r]) => Math.hypot(a - s, b - tt) < r * 1.35);
  function showStaples() { g.spots = g.spots || stapleSpots(); g.spots.forEach((p, i) => p.done ? S.markers.remove('s' + i) : S.markers.set('s' + i, { uv: uv(p[0], p[1]), kind: 'ring', size: .005, color: 0x2fd3c6, pulse: true })); }

  function down() {
    if (!g || g.over || g.step !== 'lay') return;
    const q = g.sheet;
    if (q.placed && q.smooth >= 1) {
      const h = S.tools.hit;
      const i = h ? g.spots.findIndex(p => !p.done && S.distanceUv(h.uv, uv(p[0], p[1])) < 9 * MM) : -1;
      if (i < 0) return dock.flash(t('burn.staple_ring'), 'warn');
      g.spots[i].done = true; staple(g.spots[i]); showStaples();
      g.sc.hit(clamp(1.1 - S.distanceUv(h.uv, uv(g.spots[i][0], g.spots[i][1])) / MM / 14, .5, 1));
      if (g.spots.every(p => p.done)) next(); else paint();
    }
  }
  function up() {
    if (!g || g.step !== 'lay' || g.sheet.placed) return;
    const q = g.sheet, off = Math.hypot(q.s / g.rx, q.t / g.ry);
    if (off > .3) return dock.flash(t('burn.cover_bed'), 'warn');
    q.placed = true; g.sc.hit(clamp(1.1 - off, .6, 1)); UI.sound.click(); paint();
  }

  function paint() {
    if (!g) return;
    const list = steps(), s = g.step, q = g.sheet, n = (g.spots || []).filter(p => p.done).length;
    const sub = s === 'lay' && q ? (!q.placed ? 'lay' : q.smooth < 1 ? 'smooth' : 'staple') : s;
    const gauge = {
      cool: () => ({ label: t('burn.temp'), value: UI.n(g.temp, 1), unit: '°C', pct: (g.temp - 24) / 22, band: [0, (d.coolTo - 24) / 22], tone: g.temp > d.coolTo + 4 ? 'bad' : g.temp > d.coolTo ? 'warn' : '', note: t('burn.under', UI.n(d.coolTo, 0)) }),
      excise: () => ({ label: t('burn.dead'), value: Math.round((g.left ?? 1) * 100), unit: '%', pct: g.left ?? 1, tone: 'warn' }),
      harvest: () => ({ label: t('burn.speed'), value: Math.round(g.speed || 0), unit: 'mm/s', pct: null, mark: (g.speed || 0) / 80, band: [SPEED[0] / 80, SPEED[1] / 80], note: t('burn.strip', Math.round((g.cut || 0) * 100)) }),
      mesh: () => ({ label: t('burn.fed'), value: Math.round(g.crank * 100), unit: '%', pct: g.crank }),
      lay: () => ({ label: t('burn.placing'), value: '—', pct: 0 }),
      smooth: () => ({ label: t('burn.smoothed'), value: Math.round(q.smooth * 100), unit: '%', pct: q.smooth }),
      staple: () => ({ label: t('burn.staples'), value: `${n}/${d.staples}`, pct: n / d.staples }),
      dress: () => ({ label: t('suture.seal'), value: Math.round((g.dr?.stuck || 0) * 100), unit: '%', pct: g.dr?.stuck || 0, note: t('suture.covered', Math.round((g.dr?.cover || 0) * 100)) }),
    }[sub]();
    dock.set({
      step: g.i + 1, steps: list.length, title: t('burn.' + sub), text: t('burn.' + sub + '_text', d.mesh > 2 ? '1:3' : '1:1.5'), gauge,
      tools: s === 'mesh' && !g.crank ? d.meshes.map((m, i) => ({ id: m, key: i + 1, label: '1 : ' + m, icon: 'grid', state: g.mesh === m ? 'on' : '' })) : [],
      hints: s === 'mesh' ? [{ keys: ['LMB'], label: t('hint.crank') }] : s === 'dress' ? [{ keys: ['LMB'], label: t('hint.drag_rub') }] : [{ keys: ['LMB'], label: t('hint.hold_move') }, { keys: ['RMB'], label: t('hint.look') }],
    });
    therm.el.hidden = !['cool', 'excise'].includes(s);
  }

  async function finish() {
    g.over = true;
    UI.sound.good();
    dock.set({ title: t('proc.done'), text: '', hints: [], tools: [], onPause: null, onAbort: null });
    await UI.game.finish({ score: Math.round(clamp(g.sc.value * 100, 0, 100)), temp: g.temp, staples: (g.spots || []).filter(p => p.done).length, mesh: g.mesh });
  }
  const snap = () => C.lmb || g.holdCrank || (g.step === 'dress' && g.dr?.state === 'carried') ? null
    : { i: g.i, temp: g.temp, left: g.left ?? 1, cut: g.step === 'harvest' ? g.cut : 1, mesh: g.mesh || 0, placed: !!g.sheet?.placed, smooth: g.sheet?.smooth || 0, staples: (g.spots || []).map(p => p.done ? 1 : 0), sc: g.sc.state };

  return {
    async open(p, r0) {
      d = p.data; root = r0;
      const r = p.resume, R = UI.rng(d.seed);
      g = { sc: Close.score(), rx: 26 + d.severity * 7, now: 0, mesh: r?.mesh || 0 };
      g.ry = g.rx * .68; g.view = g.rx * 5.2 * MM;
      C = await Close.start(root, { tools: ['saline', 'scalpel', 'dermatome', 'stapler'], scene: { region: d.region, tone: R(), seed: d.seed % 99999, focus: { uv: [.5, .5], size: [g.rx * 2.4 * MM, g.ry * 2.4 * MM], view: g.view }, work: [g.rx * 5 * MM, .2], drape: false } });
      if (!C) return;
      S = C.S;
      therm = { el: UI.el(`<div class="thermal"><canvas width="320" height="208"></canvas><div><span>${UI.esc(t('burn.thermal'))}</span><span><b class="num"></b> °C</span></div></div>`) };
      root.append(therm.el);
      therm.ctx = therm.el.querySelector('canvas').getContext('2d'); therm.small = Object.assign(document.createElement('canvas'), { width: NX, height: NY }); therm.im = new ImageData(NX, NY);
      bench = { el: UI.el('<div class="mesher" hidden><canvas width="1200" height="460"></canvas></div>') };
      root.append(bench.el);
      bench.ctx = bench.el.querySelector('canvas').getContext('2d'); bench.plain = graftTexture(0, 0); bench.sheet = bench.plain;
      bench.el.addEventListener('pointerdown', e => { if (e.button === 0) { if (!g.mesh) dock.flash(t('burn.pick_ratio'), 'warn'); else g.holdCrank = true; } });
      const stop = () => { if (g) g.holdCrank = false; };
      addEventListener('pointerup', stop); C.stopCrank = stop;
      w = S.wounds.add({ type: 'burn', uv: [.5, .5], radius: [g.rx * MM, g.ry * MM], degree: Math.min(3, 1 + d.severity * .6), irregular: .4, blisters: 0, seed: d.seed % 9999, rim: .8, rimWidth: 6 * MM });
      for (let k = 0; k < 26; k++) { const a = R() * 6.28, q = Math.sqrt(R()) * 1.25; S.layers.splat('soot', uv(Math.cos(a) * q * g.rx, Math.sin(a) * q * g.ry), (3 + R() * 6) * MM, .12 + R() * .16, { seed: k, count: 6 }); }
      buildEschar(R);
      heatInit(r ? Math.min(d.temp, r.temp + 1) : d.temp); heatStats();
      S.layers.decay('wet', .05);
      dock = UI.dock({ onPause: snap, onAbort: () => UI.game.stop(), onTool: m => { g.mesh = m; bench.sheet = graftTexture(m, 1); drawBench(); paint(); } });
      C.on('frame', frame); C.on('down', down); C.on('up', up);
      if (r) {
        g.sc.state = r.sc; g.temp = r.temp;
        if (r.i > 0) { g.heat.forEach((v, k) => { g.heat[k] = Math.min(v, r.temp); }); }
        if (r.i > 1) S.layers.clear('eschar');
        else if (r.left < 1) { let k = 0; while (g.dead.sum('eschar') / g.dead0 > r.left && k < 400) { const q = g.isles[k % g.isles.length]; S.layers.erase('eschar', uv(q[0] + (R() - .5) * q[2] * 1.6, q[1] + (R() - .5) * q[2] * 1.6), 4 * MM, 1); k++; } }
        const lay = steps().indexOf('lay');
        if (g.mesh) bench.sheet = graftTexture(g.mesh, 1);
        if (lay >= 0 && r.i >= lay) {
          buildGraft();
          if (r.placed) { Object.assign(g.sheet, { s: 0, t: 0, lift: 0, placed: true, smooth: r.smooth }); shapeGraft(); }
          g.spots = stapleSpots(); g.spots.forEach((q, i) => { if (r.staples[i] || r.i > lay) { q.done = true; staple(q); } });
        }
      }
      go(r ? r.i : 0);
      if (r && g.step === 'lay' && g.sheet.smooth >= 1) { S.tools.use('stapler'); showStaples(); }
      S.start();
      window.__burn = { get g() { return g; }, S, go };
    },
    close() { dock?.remove(); if (C) { C.dispose(); removeEventListener('blur', C.blur); removeEventListener('pointerup', C.stopCrank); } g = C = S = dock = dress = null; delete window.__burn; },
    preview(q) {
      const st = +(q.get('stage') || 1) - 1;
      UI.open('burn', { data: { seed: 812, region: 'chest', severity: 3, temp: 42.4, coolTo: 31, graft: true, mesh: 3, meshes: [1.5, 3], staples: 10 },
        resume: st ? { i: st, temp: 30.6, left: 1, cut: 0, mesh: st > 3 ? 3 : 0, placed: st > 4 || q.has('placed'), smooth: st > 4 || q.has('placed') ? 1 : 0, staples: q.has('placed') ? [1, 1, 1, 0] : [], sc: [0, 0] } : null });
    },
  };
})());
