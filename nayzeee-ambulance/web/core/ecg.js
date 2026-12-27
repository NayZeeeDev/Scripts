/* ECG trace that scrolls like a monitor. const e = Ecg(); e.step(dt, { rhythm, cpr (compressions felt), kick }); e.draw(ctx, x, y, w, h, colour) */
window.Ecg = () => {
  const N = 900, SPAN = 6, buf = new Float32Array(N);        // SPAN seconds across
  let head = 0, t = 0, carry = 0, beat = 0, push = 0, flat = 0, vfP = 0;
  const bump = (x, c, w, a) => a * Math.exp(-(((x - c) / w) ** 2));
  const sinus = p => bump(p, .14, .028, .13) - bump(p, .245, .011, .12) + bump(p, .27, .013, 1) - bump(p, .298, .013, .24) + bump(p, .47, .05, .26);
  const sample = (r, dt, hr) => {
    t += dt;
    const n = (Math.random() - .5) * .03;
    if (flat > 0) { flat -= dt; return n * .5; }
    if (r === 'vf') { vfP += dt * (5.2 + Math.sin(t * .9) * 1.4); return (.42 * Math.sin(vfP * 6.283) + .25 * Math.sin(vfP * 9.1 + 1) + .16 * Math.sin(vfP * 15.7)) * (.7 + .3 * Math.sin(t * 1.7)) + n; }
    if (r === 'sinus' || r === 'pea') { beat += dt * hr / 60; if (beat >= 1) beat -= 1; return sinus(beat) * (r === 'pea' ? .55 : 1) + n; }
    return n + .02 * Math.sin(t * 1.1);
  };
  return {
    kick() { push = 1; }, shock() { buf[head] = 1.6; flat = 1.1; beat = 0; },
    beatPhase: () => beat,
    step(dt, o) { carry += dt * N / SPAN; while (carry >= 1) { carry--; push *= .965; buf[head] = sample(o.rhythm, SPAN / N, o.hr || 84) + (push > .02 ? -.75 * push * Math.sin((1 - push) * 5.2) : 0); head = (head + 1) % N; } },
    draw(c, x, y, w, h, col = '#4ee6a8') {
      c.save(); c.beginPath(); c.rect(x, y, w, h); c.clip();
      c.strokeStyle = 'rgba(78,230,168,.10)'; c.lineWidth = 1; for (let i = 0; i <= 24; i++) { c.beginPath(); c.moveTo(x + i * w / 24, y); c.lineTo(x + i * w / 24, y + h); c.stroke(); } for (let i = 0; i <= 8; i++) { c.beginPath(); c.moveTo(x, y + i * h / 8); c.lineTo(x + w, y + i * h / 8); c.stroke(); }
      c.strokeStyle = col; c.lineWidth = Math.max(1.6, h / 60); c.lineJoin = 'round'; c.beginPath();
      let pen = false;
      for (let i = 0; i < N; i++) { const gap = (i - head + N) % N; if (gap < 26) { pen = false; continue; } const X = x + i / N * w, Y = y + h * .62 - buf[i] * h * .42; pen ? c.lineTo(X, Y) : c.moveTo(X, Y); pen = true; }
      c.stroke();
      const X = x + head / N * w; c.fillStyle = col; c.beginPath(); c.arc(X, y + h * .62 - buf[(head - 1 + N) % N] * h * .42, Math.max(2.5, h / 40), 0, 7); c.fill();
      c.restore();
    },
  };
};
