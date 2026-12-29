// Consultation: the look, the shade, and how the client feels, side by side.
(() => {
  /** Middle column: what fills the tile, what it is called, and the numbers that matter. */
  function target(kind, req) {
    if (kind === 'nails') { const p = polishOf(req.polish); return { tile: h('div.lacquer', { vars: lacquer(p.rgb) }), title: p.name, facts: [['Length', `${req.length} mm`], ['Shape', shapeOf(req.shape).name]] }; }
    if (kind === 'dye') { const c = shadeOf(req.shade); return { tile: h('div.lacquer.hair', null, pic(Art.lock(c.rgb))), title: c.name, facts: [['Pours', String(Object.values(c.recipe).reduce((a, b) => a + b, 0))], ['Coverage', 'Full']] }; }
    if (kind === 'cut') { const c = cutOf(req.cut); return { tile: h('div.lacquer.lengths', null, ['Left', 'Middle', 'Right'].map((n, i) => h('div', null, h('i', { vars: { v: c.len[i] / 60 } }), num(c.len[i]), h('span', null, n)))), title: c.name, facts: [['Hair', cap(c.size)], ['Lengths', 'In cm']] }; }
    if (kind === 'lash') return { tile: h('div.lacquer.hair', null, pic(Art.face({ brow: by(Nui.cfg.brows, req.brow).points }), '.eyes')), title: by(Nui.cfg.brows, req.brow).name, facts: [['Lift', 'Both eyes'], ['Tint', 'Both eyes']] };
    return { tile: h('div.lacquer', { vars: lacquer([95, 159, 151]) }), title: by(Nui.cfg.facials, req.facial).name, facts: [['Steps', String(Nui.cfg.facialSteps.length)], ['Mask', 'Peel-off']] };
  }

  Nui.on('consult', (c) => {
    const mood = moodOf(c.patience), many = c.items.length > 1;
    let at = 0;
    const close = () => { Panel.close(); Nui.post('consult:close'); };
    const answer = (name) => press(async () => { const r = await Nui.post(`consult:${name}`, { id: c.id }); if (r.ok) Panel.close(); else draw(r.err || 'That did not work. Try again.'); });
    function draw(err) {
      const { kind, req } = c.items[at], t = target(kind, req), more = addonNames(req);
      Panel.open(h('div.panel.consult', { 'data-panel': 'consult' },
        h('div.look', { 'data-key': `${at}` }, portraitOf(kind, req), many ? chips(c.items.map((x, i) => [i, KIND[x.kind]]), at, (i) => { at = i; draw(); }) : h('span.badge', null, KIND[kind])),
        h('div.wish', { 'data-key': `w${at}` }, t.tile, h('h2', null, t.title), h('div.facts', null, t.facts.map(([k, v]) => h('div', null, h('span', null, k), /\d/.test(v) ? num(v) : h('b', null, v)))), h('div.tags', null, more.length ? more.map((m) => h('span', null, m)) : h('span.none', null, 'No add-ons'))),
        h('div.feel', null, h('header', null, h('div', null, h('span.tag', null, 'Waiting client'), h('h1', null, c.name)), closeButton(close)), h('p.quote', null, `“${c.quote}”`),
          h('div.moods', null, MOODS.map((m) => h(`div.${m}${m === mood ? '.on' : ''}`, null, ico(m), h('span', null, m)))),
          h('div.pays', null, h('span', null, 'Estimated payout'), h('div', null, num(money(c.price * Nui.cfg.minShare)), h('i', null, 'to'), num(money(c.price))), h('span', null, 'by grade, plus tips')),
          h('p.err', null, err || ''), h('div.acts', null, h('button.ghost', { onclick: answer('decline') }, 'Decline'), h('button.primary', { onclick: answer('accept') }, 'Accept client')))), close);
    }
    draw();
  });
})();
