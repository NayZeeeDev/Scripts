// Colour shelf: a dock of thirteen pigments along the bottom edge, with the
// formula floating beside the live camera.
(() => {
  const GRAMS = 15;
  let M = null;

  Nui.on('mixStock', (v) => { if (M) { M.stock = v; draw(); } });
  Nui.on('mix', (d) => {
    if (!d) { M = null; Panel.onclose = null; return hide('dock', 'formula', 'bowl'); }
    M = { stock: d.stock, shade: shadeOf(d.shade), mix: {}, rgb: null, match: null, left: Nui.cfg.dye.strands, formula: true, stir: 0, stirring: false, busy: false };
    let armed = 0;
    Panel.onclose = () => {
      if (M.stirring) { M.stirring = false; hide('bowl'); return draw(); }
      if (Date.now() - armed < 3000) return Nui.post('mix:cancel');
      armed = Date.now();
      toast('Press Esc again to stop. You will not be paid.', 'warn');
    };
    draw();
  });

  const poured = () => Object.values(M.mix).reduce((a, b) => a + b, 0);
  /** One request at a time; the dock is locked while the game answers. */
  async function act(name, data, done) {
    if (M.busy) return;
    M.busy = true; draw();
    const r = await Nui.post(name, data);
    if (!M) return;
    M.busy = false;
    if (r.err) toast(r.err, 'bad'); else done(r);
    if (M) draw();
  }
  const reset = () => { M.rgb = null; M.match = null; M.stir = 0; };

  function slot(p) {
    const [uses, present] = M.stock[`dye_${p.id}`] || [0, 0], out = !present || uses < 1, n = M.mix[p.id] || 0, want = M.shade.recipe[p.id];
    const swap = () => act('stock:emergency', { product: `dye_${p.id}` }, (r) => { M.stock = r.stock; toast(`New bottle of ${p.name} for ${money(r.price)}.`, 'good'); });
    const pour = () => act('mix:pour', { id: p.id }, (r) => { M.mix = r.mix; reset(); });
    return h(`button.slot${out ? '.out' : ''}${want && M.formula ? '.want' : ''}`, { disabled: M.busy || M.stirring || (!out && poured() >= Nui.cfg.dye.max), 'aria-label': out ? `Swap the empty ${p.name}` : `Pour ${p.name}, ${uses} uses left`, onclick: out ? swap : pour },
      h('span.vial', { vars: lacquer(p.rgb) }, h('i.liquid', { vars: { v: out ? 0 : uses / Nui.cfg.uses } })), h(`em.num${n ? '' : '.none'}`, null, n || 0), h('b', null, p.name),
      out ? h('span.swap', null, 'Swap ', h('span.num', null, money(Nui.cfg.stock.dyePrice * Nui.cfg.stock.emergencyMultiplier))) : pips(uses));
  }

  function draw() {
    const n = poured(), lock = M.busy || M.stirring;
    const tool = (cls, label, off, fn, badge) => h(`button.${cls}`, { disabled: off || lock, onclick: fn }, label, badge != null ? h('em.num', null, badge) : null);
    fill('dock', h('header', null, h('h2', null, 'Mix your colour'),
        h('div.pair', null, h('span', null, pic(Art.lock(M.shade.rgb)), h('small', null, 'Target')), h('span', null, M.rgb ? pic(Art.lock(M.rgb)) : h('span.pic.blank'), h('small', null, 'Mix'))), h('b', null, M.shade.name),
        h('div.tools', null, tool('ghost', M.formula ? 'Hide formula' : 'Formula', false, () => { M.formula = !M.formula; draw(); }), tool('ghost', 'Discard', !n, () => act('mix:discard', {}, () => { M.mix = {}; reset(); })),
          tool('ghost', 'Whisk', !n || M.rgb, () => { M.stirring = true; M.stir = 0; draw(); stir(); }), tool('ghost', 'Test strand', !M.rgb || !M.left, () => act('mix:strand', {}, (r) => { M.match = r.match; M.left = r.left; }), M.left),
          tool('primary', 'Lock in', !M.rgb, () => act('mix:lock', {}, () => {})))),
      h('div.slots', null, Nui.cfg.dyes.map(slot)));
    drawFormula(n);
  }

  function drawFormula(n) {
    const used = Nui.cfg.dyes.filter((p) => (M.formula && M.shade.recipe[p.id]) || M.mix[p.id]), stirred = M.rgb ? 1 : M.stir;
    fill('formula', h('header', null, pic(Art.lock(M.shade.rgb)), h('div', null, h('span.tag', null, 'Formula'), h('b', null, M.shade.name)), num(`${n * GRAMS} g`)),
      h('div.rows', null, used.length ? used.map((p) => {
        const have = (M.mix[p.id] || 0) * GRAMS, want = (M.shade.recipe[p.id] || 0) * GRAMS, state = !M.formula ? '' : have === want ? '.ok' : have > want ? '.over' : '';
        return h(`div${state}`, null, drop(p.rgb), h('span', null, p.name), num(have), h('span.num', null, M.formula ? `/ ${want} g` : 'g'));
      }) : h('p', null, 'The bowl is empty.')),
      h('footer', null, ring(stirred, '.small', num(`${Math.round(stirred * 100)}`)), h('div', null, h('span.tag', null, 'Whisked'), h('b', null, M.rgb ? 'Blended' : M.stirring ? 'Keep stirring' : 'Not yet')),
        h('div.match', null, h('span.tag', null, 'Strand match'), M.match == null ? h('b', null, '--') : num(`${M.match}%`, M.match >= 85 ? '.good' : M.match >= 60 ? '.warn' : '.bad'))));
  }

  /** Hold left click and stir. Progress follows how far the pointer travels. */
  function stir() {
    const pours = Object.entries(M.mix).flatMap(([id, c]) => Array.from({ length: c }, () => by(Nui.cfg.dyes, id).rgb)), N = pours.length;
    const blobs = pours.map((c) => h('i', { style: `background:${Art.rgb(c)}` })), label = h('p', null, 'Hold left click and stir'), el = h('div.dish', null, h('div.pool', null, blobs), h('i.wire'), label);
    const place = () => blobs.forEach((b, i) => { const a = (i / N) * 6.283 + M.stir * 14, r = 26 * (1 - M.stir * 0.55); b.style.transform = `translate(${(r * Math.cos(a)) / 0.62}%, ${(r * Math.sin(a)) / 0.62}%)`; b.style.opacity = 1 - M.stir * 0.25; });
    let last = null;
    place();
    el.onpointerdown = (e) => { el.setPointerCapture(e.pointerId); last = [e.clientX, e.clientY]; };
    el.onpointerup = () => { last = null; };
    el.onpointermove = (e) => {
      const r = el.getBoundingClientRect();
      el.querySelector('.wire').style.transform = `translate(${e.clientX - r.left - r.width / 2}px, ${e.clientY - r.top - r.height / 2}px)`;
      if (!last || !M || M.stir >= 1) return;
      M.stir = Math.min(1, M.stir + Math.hypot(e.clientX - last[0], e.clientY - last[1]) / (el.offsetWidth * 11));
      last = [e.clientX, e.clientY];
      place();
      label.textContent = `${Math.round(M.stir * 100)}%`;
      drawFormula(poured());
      if (M.stir >= 1) { M.stirring = false; hide('bowl'); act('mix:whisk', {}, (x) => { M.rgb = x.rgb; M.match = null; }); }
    };
    $('bowl').replaceChildren(el);
    $('bowl').hidden = false;
  }
})();
