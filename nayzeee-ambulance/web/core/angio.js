/* Fluoroscopy picture: vessels fill with contrast, wire, catheter, coil. Used by the C-arm view and the monitor in the room.
   Angio.draw(ctx, w, h, { t, seed, branch 1..4 (the leaking one), contrast 0..1, off [dx, tilt] (misalignment), wire: { on: 0..4, s }, cath 0..1,
                           coil 0..1, sealed, tip -1..1, mark })
   Angio.junction(b) = where branch b leaves the main vessel (0..1)      Angio.point(on, s) = [x, y] in 0..1 */
window.Angio = (() => {
  const J = [.30, .46, .62, .77], SIDE = [-1, 1, -1, 1];
  const main = s => [.5 + .035 * Math.sin(s * 4.2) - .02 * Math.sin(s * 9), 1.02 - s * .98];
  const branch = (b, s) => { const [x, y] = main(J[b - 1]), d = SIDE[b - 1], L = [.30, .33, .30, .27][b - 1]; return [x + d * L * (s ** .82) + d * .014 * Math.sin(s * 8 + b), y - .035 * Math.sin(s * 3.1) - s * .12 + .012 * Math.sin(s * 11 + b)]; };
  const point = (on, s) => on ? branch(on, s) : main(s);
  let grain;
  const line = (c, fn, a, b, w, h, n = 40) => { c.beginPath(); for (let i = 0; i <= n; i++) { const [x, y] = fn(a + (b - a) * i / n); c[i ? 'lineTo' : 'moveTo'](x * w, y * h); } };
  function draw(c, w, h, o) {
    if (!grain) { grain = document.createElement('canvas'); grain.width = grain.height = 256; const g = grain.getContext('2d'), im = g.createImageData(256, 256); for (let i = 0; i < 65536; i++) { const v = 128 + (Math.random() - .5) * 110; im.data.set([v, v, v, 255], i * 4); } g.putImageData(im, 0, 0); }
    const [dx, tilt] = o.off || [0, 0], K = o.contrast || 0, breathe = Math.sin((o.t || 0) * 1.3) * .004;
    c.save(); c.fillStyle = '#aeb6b8'; c.fillRect(0, 0, w, h);
    const v = c.createRadialGradient(w / 2, h / 2, h * .2, w / 2, h / 2, h * .8); v.addColorStop(0, '#c9d0d1'); v.addColorStop(1, '#7c8587'); c.fillStyle = v; c.fillRect(0, 0, w, h);
    c.translate(w / 2 + dx * w, h / 2 + breathe * h); c.rotate(tilt); c.scale(1 - Math.abs(tilt) * .3, 1); c.translate(-w / 2, -h / 2);
    // spine, pelvis, ribs
    c.save(); c.filter = `blur(${w / 160}px)`; c.globalAlpha = .5;
    for (let i = 0; i < 7; i++) { const y = h * (.02 + i * .135); c.fillStyle = '#6b7476'; c.beginPath(); c.roundRect(w * .435, y, w * .13, h * .105, w * .015); c.fill(); c.fillStyle = '#7d8789'; c.beginPath(); c.ellipse(w * .40, y + h * .05, w * .05, h * .014, .1, 0, 7); c.ellipse(w * .60, y + h * .05, w * .05, h * .014, -.1, 0, 7); c.fill(); }
    c.strokeStyle = '#7f898b'; c.lineWidth = w * .028; for (const s of [-1, 1]) for (let i = 0; i < 3; i++) { c.beginPath(); c.ellipse(w * (.5 + s * .06), h * (.02 + i * .11), w * .42, h * .2, 0, s > 0 ? .1 : Math.PI - .1 - 1.2, s > 0 ? 1.3 : Math.PI - .1); c.stroke(); }
    c.fillStyle = '#6f797b'; for (const s of [-1, 1]) { c.beginPath(); c.ellipse(w * (.5 + s * .30), h * 1.0, w * .20, h * .16, s * .5, 0, 7); c.fill(); }
    c.restore();
    c.lineCap = c.lineJoin = 'round';
    // vessels
    if (K > .01) {
      const vessel = (fn, a, b, lw, al) => { line(c, fn, a, b, w, h); c.strokeStyle = `rgba(22,28,30,${al * .5})`; c.lineWidth = lw * w * 1.35; c.stroke(); c.strokeStyle = `rgba(14,18,20,${al})`; c.lineWidth = lw * w; c.stroke(); };
      vessel(main, 0, Math.min(1, K * 1.5), .024, .8 * Math.min(1, K * 1.6));
      for (let b = 1; b <= 4; b++) {
        const al = Math.max(0, Math.min(1, K * 2.2 - J[b - 1])), closed = o.sealed && b === o.branch;
        if (al <= 0) continue;
        vessel(s => branch(b, s), 0, closed ? .60 : al, .0125, .75 * al);
        if (!closed) for (let q = 0; q < 4; q++) { const s0 = .45 + q * .15; vessel(s => { const [x, y] = branch(b, Math.min(1, s0 + s * .06)); return [x + SIDE[b - 1] * s * .07, y + (q % 2 ? 1 : -1) * s * .075]; }, 0, al, .005, .5 * al); }
        if (b === o.branch && !o.sealed) {           // the leak: contrast that stays in the tissue
          const [x, y] = branch(b, .82), r = w * .085 * al;
          const g = c.createRadialGradient(x * w, y * h, 0, x * w, y * h, r); g.addColorStop(0, `rgba(8,10,12,${.85 * al})`); g.addColorStop(.6, `rgba(12,16,18,${.45 * al})`); g.addColorStop(1, 'rgba(12,16,18,0)');
          c.fillStyle = g; c.beginPath(); for (let i = 0; i <= 20; i++) { const a = i / 20 * 6.283, rr = r * (.8 + .22 * Math.sin(a * 3 + (o.seed || 1)) + .08 * Math.sin(a * 7)); c.lineTo(x * w + Math.cos(a) * rr, y * h + Math.sin(a) * rr); } c.fill();
        }
      }
    }
    // coil
    if (o.coil > 0) { const [x, y] = branch(o.branch, .66); c.strokeStyle = '#0b0d0e'; c.lineWidth = w * .0036; c.beginPath(); for (let i = 0; i < 150 * o.coil; i++) { const a = i * .42, r = w * (.006 + .012 * Math.abs(Math.sin(i * .11))); c.lineTo(x * w + Math.cos(a) * r * 1.35, y * h + Math.sin(a * 1.07 + 1) * r); } c.stroke(); }
    // catheter and wire
    const W = o.wire;
    if (W && (W.on || W.s > 0)) {
      const run = (to, lw, col) => {        // `to` = metres-free length back from the tip, 0 = tip
        const all = W.on ? J[W.on - 1] + W.s : W.s, end = Math.max(0, all - to); if (end <= 0) return;
        c.strokeStyle = col; c.lineWidth = lw * w;
        line(c, main, 0, W.on ? Math.min(J[W.on - 1], end) : end, w, h); c.stroke();
        if (W.on && end > J[W.on - 1]) { line(c, s => branch(W.on, s), 0, end - J[W.on - 1], w, h); c.stroke(); }
      };
      if (o.cath) run(.10, .0085, 'rgba(30,36,38,.75)');
      run(0, .0038, '#0c0f10');
      const [x, y] = point(W.on, W.s), [x0, y0] = point(W.on, Math.max(0, W.s - .02)), a = Math.atan2((y - y0) * h, (x - x0) * w) + (o.tip || 0) * .75;
      c.lineWidth = w * .0038; c.beginPath(); c.moveTo(x * w, y * h); c.quadraticCurveTo(x * w + Math.cos(a) * w * .012, y * h + Math.sin(a) * w * .012, x * w + Math.cos(a + (o.tip || 0) * .5) * w * .028, y * h + Math.sin(a + (o.tip || 0) * .5) * w * .028); c.stroke();
    }
    if (o.mark) { const [x, y] = branch(o.mark, .72); c.strokeStyle = '#08AFA2'; c.lineWidth = w * .004; c.setLineDash([w * .012, w * .01]); c.beginPath(); c.arc(x * w, y * h, w * .075, 0, 7); c.stroke(); c.setLineDash([]); }
    c.restore();
    c.save(); c.globalCompositeOperation = 'overlay'; c.globalAlpha = .5; const f = Math.floor((o.t || 0) * 12); c.translate(-(f * 91 % 256), -(f * 47 % 256)); c.fillStyle = c.createPattern(grain, 'repeat'); c.fillRect(0, 0, w + 256, h + 256); c.restore();
    c.save(); c.strokeStyle = '#05080a'; c.lineWidth = w * .5; c.beginPath(); c.arc(w / 2, h / 2, Math.hypot(w, h) / 2 * .93 + w * .25, 0, 7); c.stroke(); c.restore();
  }
  return { draw, point, branch, J, SIDE };
})();
