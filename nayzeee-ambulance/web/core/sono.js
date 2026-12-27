/* Ultrasound picture (fan beam), used by the page and by the cart's screen.
   Sono.draw(ctx, w, h, { t, seed, along, side (m), echoes: [{ x mm, depth mm, angle, power 0..1, found }] }) */
window.Sono = (() => {
  const DEPTH = 70, SPREAD = .62;           // mm shown, half angle of the fan
  let noise;
  const makeNoise = () => {
    const n = document.createElement('canvas'); n.width = n.height = 256;
    const c = n.getContext('2d'), im = c.createImageData(256, 256);
    for (let i = 0; i < 65536; i++) { const v = Math.random() ** 2.2 * 255; im.data.set([v, v, v, 255], i * 4); }
    c.putImageData(im, 0, 0);
    return n;
  };
  function draw(c, w, h, o) {
    noise ||= makeNoise();
    const cx = w / 2, top = h * .05, R0 = h * .13, R1 = h * .92, k = (R1 - R0) / DEPTH;      // px per mm of depth
    const oy = top - R0 * Math.cos(SPREAD) + h * .02, at = (x, z) => { const a = x / 62 * SPREAD * 1.0, r = R0 + z * k; return [cx + Math.sin(a) * r, oy + Math.cos(a) * r, a]; };
    c.fillStyle = '#000'; c.fillRect(0, 0, w, h);
    c.save();
    c.beginPath(); c.arc(cx, oy, R1, Math.PI / 2 - SPREAD, Math.PI / 2 + SPREAD); c.arc(cx, oy, R0, Math.PI / 2 + SPREAD, Math.PI / 2 - SPREAD, true); c.closePath(); c.clip();
    const g = c.createRadialGradient(cx, oy, R0, cx, oy, R1); g.addColorStop(0, '#8f9599'); g.addColorStop(.12, '#4d5357'); g.addColorStop(.5, '#2b3033'); g.addColorStop(1, '#0c0e10');
    c.fillStyle = g; c.fillRect(0, 0, w, h);
    const dx = (o.along || 0) * 1000, dy = (o.side || 0) * 1000, s = o.seed || 1;
    // tissue layers slide with the probe
    c.lineCap = 'round';
    for (const [z, amp, lw, al] of [[5, 1, 3, .75], [11, 2, 2, .5], [19, 3.2, 4, .42], [29, 4, 2, .3], [47, 6, 5, .3], [58, 4, 2, .18]]) {
      c.strokeStyle = `rgba(214,222,226,${al})`; c.lineWidth = lw * w / 640; c.beginPath();
      for (let x = -62; x <= 62; x += 3) { const zz = z + amp * Math.sin((x + dx) * .06 + z + s % 7) + amp * .6 * Math.sin((x + dx) * .021 + dy * .05 + z * 2) + Math.sin((o.t || 0) * 1.4 + z) * .25; const [px, py] = at(x, zz); x === -62 ? c.moveTo(px, py) : c.lineTo(px, py); }
      c.stroke();
    }
    // vessels: dark and pulsing
    for (const [vx, vz, vr] of [[-34, 37, 5], [48, 44, 7]]) { const x = ((vx - dx + s) % 160 + 240) % 160 - 80, [px, py] = at(x, vz + dy * .08), r = vr * k * (1 + .07 * Math.sin((o.t || 0) * 9)) * .7; c.fillStyle = 'rgba(4,6,8,.92)'; c.beginPath(); c.ellipse(px, py, r * 1.2, r, 0, 0, 7); c.fill(); c.strokeStyle = 'rgba(200,210,214,.35)'; c.lineWidth = 1.5; c.stroke(); }
    // fragments: a bright line with a shadow and comet tail below
    for (const e of o.echoes || []) {
      if (e.power < .05) continue;
      const [px, py, a] = at(e.x, e.depth);
      c.save(); c.translate(px, py); c.rotate(-a); c.globalAlpha = Math.min(1, e.power * 1.1);
      const sh = c.createLinearGradient(0, 0, 0, h * .5); sh.addColorStop(0, 'rgba(0,0,0,.85)'); sh.addColorStop(1, 'rgba(0,0,0,.2)'); c.fillStyle = sh; c.beginPath(); c.moveTo(-9 * k * .6, 4); c.lineTo(9 * k * .6, 4); c.lineTo(9 * k * .9, h * .5); c.lineTo(-9 * k * .9, h * .5); c.fill();
      c.strokeStyle = 'rgba(255,255,255,.35)'; c.lineWidth = 2; for (let i = 1; i < 5; i++) { c.globalAlpha = e.power * (.5 - i * .1); c.beginPath(); c.moveTo(-5 * k * .5, i * 11); c.lineTo(5 * k * .5, i * 11); c.stroke(); }
      c.globalAlpha = Math.min(1, e.power * 1.1); c.rotate(e.angle * .004); c.shadowColor = '#fff'; c.shadowBlur = 14; c.strokeStyle = '#fff'; c.lineWidth = 6 * w / 640; c.beginPath(); c.moveTo(-6 * k * .5, 0); c.quadraticCurveTo(0, -5, 6 * k * .5, 1); c.stroke();
      c.restore();
      if (e.found) { c.strokeStyle = '#2fd3c6'; c.lineWidth = 2; c.beginPath(); c.arc(px, py, 26 * w / 640, 0, 7); c.stroke(); }
    }
    c.globalCompositeOperation = 'overlay'; c.globalAlpha = .55;
    const f = Math.floor((o.t || 0) * 14), ox = (f * 97 + dx * 3) % 256, oz = (f * 53) % 256;
    c.fillStyle = c.createPattern(noise, 'repeat'); c.translate(-(((ox % 256) + 256) % 256), -oz); c.fillRect(0, 0, w + 256, h + 256);
    c.restore();
    c.save(); c.globalAlpha = 1; c.fillStyle = '#9fb0b3'; c.font = `500 ${Math.round(w / 48)}px JBMono, monospace`; c.textAlign = 'right';
    for (let z = 0; z <= DEPTH; z += 10) { const y = oy + (R0 + z * k); c.fillRect(w - 18, y, z % 20 ? 5 : 10, 1.5); if (z && z % 20 === 0) c.fillText(z + '', w - 24, y + 4); }
    c.restore();
  }
  return { draw };
})();
