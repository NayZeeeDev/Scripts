/* Radiograph of a forearm or lower leg, used by the X-ray view and by the lightbox in the room.
   Film.draw(ctx, x, y, w, h, { seed, limb 'arm'|'leg', side 'L'|'R', view 'AP'|'LAT', fracture: { t, kind, bone }, clear 0..1 (exposure) })
   The bone runs from the top (t = 0) to the bottom (t = 1) of the film's inner area: Film.pad = share of the height left free. */
window.Film = (() => {
  const PAD = .12, cache = new Map();
  function render(w, h, o) {
    const cv = document.createElement('canvas'); cv.width = w; cv.height = h;
    const c = cv.getContext('2d', { willReadFrequently: true }), R = UIrng(o.seed + (o.view === 'LAT' ? 77 : 0)), leg = o.limb === 'leg', lat = o.view === 'LAT';
    c.fillStyle = '#05080a'; c.fillRect(0, 0, w, h);
    const top = h * PAD, len = h * (1 - 2 * PAD), cx = w / 2, f = o.fracture;
    // soft tissue
    const tissue = (t) => w * (leg ? .27 - .11 * t + .05 * Math.sin(t * 3) : .22 - .07 * t) * (lat ? .86 : 1);
    c.filter = `blur(${w / 60}px)`;
    const g = c.createLinearGradient(cx - w * .3, 0, cx + w * .3, 0); g.addColorStop(0, 'rgba(70,86,96,0)'); g.addColorStop(.18, 'rgba(82,98,108,.75)'); g.addColorStop(.5, 'rgba(98,114,124,.8)'); g.addColorStop(.82, 'rgba(82,98,108,.75)'); g.addColorStop(1, 'rgba(70,86,96,0)');
    c.fillStyle = g; c.beginPath();
    for (let i = 0; i <= 40; i++) { const t = i / 40 * 1.3 - .15; c.lineTo(cx - tissue(t), top + len * t); }
    for (let i = 40; i >= 0; i--) { const t = i / 40 * 1.3 - .15; c.lineTo(cx + tissue(t), top + len * t); }
    c.fill(); c.filter = 'none';
    // bones are painted row by row: bright cortex at both edges, darker marrow in the shaft, spongy bone at the ends
    const noise = new Float32Array(4096).map(() => R());
    const nz = (x, y) => noise[((x * 13 | 0) * 71 + (y * 13 | 0) * 37 & 4095)];
    const paint = (y0, y1, axis, half, skip, bright = 1) => {      // axis / half take the row, both in px
      const L = c.getImageData(0, 0, w, h), px = L.data;
      for (let y = Math.max(0, y0 | 0); y < Math.min(h, y1); y++) {
        const x0 = axis(y), r = half(y);
        if (r <= .5) continue;
        for (let x = Math.max(0, x0 - r - 2 | 0); x <= Math.min(w - 1, x0 + r + 2); x++) {
          const u = (x - x0) / r, m = Math.abs(u);
          if (m > 1.06 || skip?.(x, y, u)) continue;
          const wide = Math.min(1, Math.max(0, (r / (w * .03) - 1) * 1.1));                       // flared end = spongy, thin cortex
          const cortex = Math.exp(-(((m - .86) / (.13 - .07 * wide)) ** 2)), body = Math.sqrt(Math.max(0, 1 - m * m));
          let v = (.34 * body + (.62 - .30 * wide) * cortex) + wide * (.12 + .20 * (nz(x * .32, y * .20 + u) - .5)) * body;
          v *= bright * Math.min(1, Math.max(0, (1.05 - m) * 9));
          const i = (y * w + x) * 4; for (let q = 0; q < 3; q++) px[i + q] += (244 - px[i + q]) * Math.min(.95, Math.max(0, v)) * [1, 1.0, 1.0][q];
        }
      }
      c.putImageData(L, 0, 0);
    };
    const bones = [{ x: -.032, w: leg ? .044 : .0235, bow: .012, hi: leg ? 1.35 : .45, lo: leg ? .62 : 1.25 }, { x: leg ? .072 : .044, w: leg ? .0165 : .0215, bow: -.016, hi: leg ? .65 : 1.25, lo: leg ? .75 : .35 }];
    const k = lat ? .42 : 1, T = y => (y - top) / len;
    bones.forEach((b, bi) => {
      const broken = f && f.bone === bi + 1, ax = t => cx + w * (b.x * k + b.bow * Math.sin(Math.min(1, Math.max(0, t)) * Math.PI) * (lat ? -1 : 1));
      const half = y => { const t = T(y), cap = Math.min(1, Math.max(0, Math.min((t + .025) / .025, (1.025 - t) / .025))); return w * b.w * (1 + b.hi * Math.exp(-((t / .10) ** 2)) + b.lo * Math.exp(-(((1 - t) / .09) ** 2))) * Math.sqrt(cap); };
      if (!broken) return paint(top - len * .025, top + len * 1.025, y => ax(T(y)), half);
      const slope = { transverse: .10, oblique: .95, spiral: 1.9, comminuted: .30 }[f.kind], yf = top + len * f.t, R1 = w * b.w;
      const shift = { transverse: .010, oblique: .016, spiral: .010, comminuted: .013 }[f.kind] * w * (lat ? -.75 : 1), lean = (lat ? -1 : 1) * .035;
      const cut = u => yf + (f.kind === 'spiral' ? Math.sin(u * 2.2) * R1 * slope : u * R1 * slope) + (nz(u * 7, 3) - .5) * h * .007;
      paint(top - len * .025, yf + R1 * 2.4, y => ax(T(y)), half, (x, y, u) => y > cut(u) - h * .0022);
      paint(yf - R1 * 2.4, top + len * 1.025, y => ax(T(y)) + shift + (y - yf) * lean, half, (x, y, u) => y < cut(u) + h * .0022);
      const n = f.kind === 'comminuted' ? 6 : f.kind === 'spiral' ? 1 : 0;
      for (let i = 0; i < n; i++) { const fx = ax(f.t) + (R() - .5) * R1 * 3.6, fy = yf + (R() - .5) * R1 * 2.4, r = R1 * (.18 + R() * .30), sl = (R() - .5) * 1.6; paint(fy - r * 1.7, fy + r * 1.7, y => fx + (y - fy) * sl, y => r * (1 - Math.abs(y - fy) / (r * 1.7)), null, 1.15); }
    });
    // the neighbours at both joints
    const round = (x, y, rx, ry, br = .8) => paint(y - ry, y + ry, () => x, q => rx * Math.sqrt(Math.max(0, 1 - ((q - y) / ry) ** 2)), null, br);
    const y0 = top - len * .034, y1 = top + len * 1.034;
    if (leg) {
      for (const q of lat ? [0] : [-1, 1]) round(cx - w * .03 * k + q * w * .055, y0 - h * .035, w * (lat ? .085 : .062), h * .038);        // femur condyles
      paint(0, y0 - h * .02, () => cx - w * .03 * k, y => w * (.062 + .04 * Math.exp(-(((y0 - y) / (h * .05)) ** 2))), null, .85);
      if (lat) round(cx + w * .10, y0 - h * .055, w * .022, h * .024, .7);                                                                  // kneecap
      round(cx + w * .004, y1 + h * .018, w * .058, h * .020); round(cx + w * (lat ? -.05 : .01), y1 + h * .058, w * (lat ? .11 : .062), h * .030, .7);
    } else {
      for (const q of lat ? [0] : [-1, 1]) round(cx + q * w * .042, y0 - h * .024, w * .046, h * .025);                                    // elbow
      paint(0, y0 - h * .012, () => cx, y => w * (.037 + .042 * Math.exp(-(((y0 - y) / (h * .045)) ** 2))), null, .85);
      [[-.052, .012, .021, .014], [-.012, .010, .020, .013], [.028, .013, .017, .012], [-.060, .040, .018, .013], [-.026, .040, .017, .015], [.008, .041, .018, .014], [.040, .038, .015, .012]].forEach(([dx, dy, rx, ry]) => round(cx + w * dx * (lat ? .55 : 1), y1 + h * dy, w * rx, h * ry, .72));
      for (let i = 0; i < 5; i++) { const x = cx + w * (-.068 + i * .031) * (lat ? .5 : 1); paint(y1 + h * .062, h, y => x + (y - y1) * (i - 2) * .05, y => w * (.0095 + .006 * Math.exp(-(((y - y1 - h * .066) / (h * .012)) ** 2))), null, .75); }
    }
    // grain, collimation, markers
    const im = c.getImageData(0, 0, w, h), px = im.data;
    for (let i = 0; i < px.length; i += 4) { const n = (R() - .5) * 13; px[i] += n; px[i + 1] += n; px[i + 2] += n; }
    c.putImageData(im, 0, 0);
    c.strokeStyle = '#000'; c.lineWidth = w * .05; c.strokeRect(0, 0, w, h);
    c.fillStyle = '#eef4f6'; c.font = `700 ${w * .075}px Lexend, sans-serif`; c.textAlign = 'left'; c.fillText(o.side || 'L', w * .07, h * .10);
    c.font = `500 ${w * .034}px JBMono, monospace`; c.fillStyle = 'rgba(238,244,246,.8)'; c.textAlign = 'right'; c.fillText(o.view, w * .93, h * .085);
    return cv;
  }
  const UIrng = seed => { let s = (seed >>> 0) || 1; return () => { s = (s + 0x6D2B79F5) | 0; let t = Math.imul(s ^ (s >>> 15), 1 | s); t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t; return ((t ^ (t >>> 14)) >>> 0) / 4294967296; }; };
  function draw(c, x, y, w, h, o) {
    const key = JSON.stringify([w | 0, h | 0, o.seed, o.limb, o.view, o.side, o.fracture]);
    if (!cache.has(key)) { if (cache.size > 8) cache.clear(); cache.set(key, render(w | 0, h | 0, o)); }
    c.save(); c.globalAlpha = o.clear ?? 1; c.drawImage(cache.get(key), x, y, w, h); c.restore();
  }
  return { draw, pad: PAD };
})();
