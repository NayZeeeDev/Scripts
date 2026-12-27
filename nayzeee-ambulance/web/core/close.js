/* Shared parts of the skin close-ups (suture, burn, extract).                              window.Close

   const C = await Close.start(root, { scene: {…NZA3D options}, tools: ['saline', …] })
     C.S            the 3D scene (core/skin3d.js)          C.lmb   left button is held on the scene
     C.on('down'|'up'|'frame', fn)
     C.tone         skin tone picked from the ped model (stable per seed)
     C.dispose()
   Close.dressing(C, { uv, angle, size: [mm, mm], pad: [mm, mm], cover: [uv …], view }) → { tick(dt) → { stuck, cover, state, done } , snap(), D }
   Close.score()    → { hit(points, max), value }     running average of single actions
*/
window.Close = {
  async start(root, o) {
    root.innerHTML = '<div class="stage"></div>';
    root.classList.add('close3d');
    await UI.need3d();
    if (!root.isConnected) return null;
    const stage = root.firstElementChild, fns = { down: [], up: [], frame: [] };
    const S = NZA3D.createScene(stage, o.scene);
    const C = { S, stage, lmb: false, on: (n, f) => fns[n].push(f), dispose() { S.dispose(); } };
    S.controls.limits.pan = Math.min(S.controls.limits.pan ?? .05, .05);
    S.on('down', e => { if (e.button !== 0) return; C.lmb = true; S.tools.press(true); fns.down.forEach(f => f(e)); });
    S.on('up', e => { if (!C.lmb) return; C.lmb = false; S.tools.press(false); S.fluids.jet(false); fns.up.forEach(f => f(e)); });
    S.on('frame', dt => fns.frame.forEach(f => f(dt)));
    // the button can be released outside the scene
    C.blur = () => { if (C.lmb) { C.lmb = false; S.tools.press(false); S.fluids.jet(false); fns.up.forEach(f => f({})); } };
    addEventListener('blur', C.blur);
    if (o.tools) S.prewarm(o.tools, true);
    return C;
  },
  dressing(C, o) {
    const S = C.S, MM = .001;
    S.tools.use(null);
    if (o.view) S.controls.frame([.5, .5], o.view, { instant: false, pitch: 1.24 });
    const [s, t] = S.uvToST(o.uv), off = (o.size[1] / 2 + 14) * MM + (o.away || 0);
    const rest = S.stToUv(s + Math.sin(o.angle) * -off, t - Math.cos(o.angle) * off);
    const D = S.dressing.create({ size: o.size.map(v => v * MM), pad: o.pad.map(v => v * MM), uv: o.placed ? o.uv : rest, angle: o.angle });
    D.hand = Math.max(.016, o.size[0] * MM * .3);
    let rub = false, settle = 0, cover = 0;
    Close.active = { D, rest, S };          // for test scripts
    C.on('down', () => {
      const hit = S.raycast();
      if (!hit) return;
      if (D.stuck < .25 && D.state !== 'carried' && D.pick(hit)) { if (D.pick(hit) === 'edge' || D.state === 'rest') { if (D.grab(hit)) { UI.sound.click(); return; } } }
      rub = true;
    });
    C.on('up', () => { rub = false; if (D.state === 'carried') { D.release(); settle = 0; } });
    return {
      D,
      tick(dt) {
        const hit = S.raycast();
        if (D.state === 'carried') { if (hit) D.move(hit); }
        else if (D.state === 'placed' || D.state === 'falling') {
          settle += dt;
          if (settle > .4) cover = D.covers(o.cover);
          if (rub && C.lmb && hit) D.rub(hit, dt);
        }
        return { stuck: D.stuck, cover, state: D.state, done: D.state === 'placed' && settle > .4 && cover >= .85 && D.stuck >= .8 };
      },
    };
  },
  score() { let sum = 0, n = 0; return { hit(p) { sum += p; n++; }, get value() { return n ? sum / n : 1; }, get n() { return n; }, get state() { return [sum, n]; }, set state([a, b]) { sum = a; n = b; } }; },
};
