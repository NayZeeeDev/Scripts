/* Blood donation: squeeze on the beat, the bag fills; steady squeezing fills it fastest. */
UI.view('donation', (() => {
  const t = UI.t, clamp = UI.clamp;
  let d, g, root, dock, raf;
  const BAG = 'M46 30h108a14 14 0 0 1 14 14v168c0 26-22 42-68 42s-68-16-68-42V44a14 14 0 0 1 14-14z';
  function squeeze() {
    if (g.done) return;
    const now = performance.now(), T = 60000 / d.bpm, off = g.last ? Math.abs(now - g.last - T) / T : 0;
    g.last = now; g.flow = clamp(g.flow + (off < .28 ? .16 : -.10), .35, 1);
    g.hint = off < .28 ? '' : now - g.last > T ? 'slow' : 'off'; g.sq = 1;
    UI.sound.beep(off < .28 ? 150 : 110, 80, .05, 'triangle');
  }
  function frame(now) {
    if (!g) return;
    raf = requestAnimationFrame(frame);
    const dt = Math.min(.2, (now - (g.f || now)) / 1000); g.f = now; g.t += dt;
    if (!g.done) {
      if (now - (g.last || now) > 60000 / d.bpm * 1.6) g.flow = Math.max(.25, g.flow - dt * .22);
      g.ml = Math.min(d.volume, g.ml + d.volume / d.seconds * g.flow * dt);
      if (g.ml >= d.volume) { g.done = true; g.ml = d.volume; UI.sound.good(); finish(); }
    }
    g.sq = Math.max(0, g.sq - dt * 3.5);
    const p = g.ml / d.volume, y = 252 - 214 * p, q = s => root.querySelector(s);
    const wave = a => { let s = `M20 270V${y}`; for (let x = 20; x <= 180; x += 8) s += `L${x} ${(y + Math.sin(x * .05 + g.t * 2.2 + a) * 2.4 * (g.done ? .3 : 1)).toFixed(1)}`; return s + 'V270Z'; };
    q('.w1').setAttribute('d', wave(0)); q('.w2').setAttribute('d', wave(2));
    q('.drop').style.opacity = g.done ? 0 : .3 + g.flow * .7;
    q('.ml').innerHTML = String(Math.round(g.ml)).padStart(3, '0').split('').map(c => `<i>${c}</i>`).join('');
    const ph = ((now - (g.last || now)) % (60000 / d.bpm)) / (60000 / d.bpm);
    q('.ball i').style.transform = `scale(${1.75 - .75 * ph})`; q('.ball b').style.transform = `scale(${1 - .14 * g.sq})`;
    if ((g.ui += dt) > .15) { g.ui = 0; paint(); }
  }
  function paint() {
    const full = !!g.done;
    root.querySelector('.st').textContent = t(full ? 'donation.full' : g.flow > .75 ? 'donation.good' : g.flow > .5 ? 'donation.ok' : 'donation.weak');
    root.querySelector('.bag').classList.toggle('full', !!full);
    dock.set({ title: t(full ? 'donation.full' : 'donation.title'), text: t(full ? 'donation.full_text' : 'donation.text', UI.money(d.pay)),
      gauge: full ? null : { label: t('donation.flow'), value: Math.round(g.flow * 100), unit: '%', pct: g.flow, band: [.75, 1], tone: g.flow < .5 ? 'warn' : '' },
      stats: full ? [] : [{ k: t('donation.left'), v: UI.clock((d.volume - g.ml) / (d.volume / d.seconds * g.flow)) }, { k: t('donation.pay'), v: UI.money(d.pay) }],
      hints: full ? [] : [{ keys: ['Space'], label: t('hint.squeeze') }], onAbort: full ? null : () => UI.close('donation') });
  }
  async function finish() { paint(); await UI.post('donation:finish'); setTimeout(() => g && UI.close('donation'), 2600); }
  return {
    open(p, r) {
      d = p; root = r; g = { ml: +p.start || 0, flow: .6, t: 0, ui: 1, sq: 0 };
      root.innerHTML = `<div class="bag"><header><b>${UI.esc(t('donation.unit'))}</b><span class="st"></span></header><svg viewBox="0 0 200 290"><defs><clipPath id="bc"><path d="${BAG}"/></clipPath><linearGradient id="bg" x1="0" x2="1"><stop offset="0" stop-color="#5e0b13"/><stop offset=".45" stop-color="#a3141f"/><stop offset="1" stop-color="#6d0d16"/></linearGradient></defs>
        <path d="M88 30V10h24v20" fill="none" stroke="#5a686b" stroke-width="3"/><path d="${BAG}" fill="#12181a"/><g clip-path="url(#bc)"><path class="w2" fill="#7c0f19"/><path class="w1" fill="url(#bg)"/></g><path class="drop" d="M100 256v28" stroke="#a3141f" stroke-width="5"/>
        <path d="${BAG}" fill="none" stroke="rgba(255,255,255,.4)" stroke-width="2.5"/><path d="M50 52v150" stroke="rgba(255,255,255,.2)" stroke-width="7" stroke-linecap="round"/>${[1, 2, 3, 4].map(i => `<path d="M150 ${252 - 42.8 * i}h16" stroke="rgba(255,255,255,.65)" stroke-width="2"/><text x="144" y="${257 - 42.8 * i}">${d.volume / 5 * i}</text>`).join('')}</svg><div class="read"><span class="ml num"></span><em>/ ${d.volume} mL</em></div></div><div class="ball"><i></i><b>${UI.icon('heart')}</b></div>`;
      dock = UI.dock({}); paint();
      root.addEventListener('pointerdown', e => { if (e.button === 0) squeeze(); });
      raf = requestAnimationFrame(frame);
      window.__don = { get g() { return g; }, squeeze };
    },
    key(e, down) { if (e.code === 'Space') { if (down) squeeze(); return true; } return false; },
    close() { cancelAnimationFrame(raf); dock?.remove(); g = null; delete window.__don; },
    preview(q) { UI.open('donation', { volume: 500, seconds: +(q.get('sec') || 40), bpm: 72, pay: 150, start: +(q.get('ml') || 285) }); },
  };
})());
