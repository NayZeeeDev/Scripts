// Self-service nail machine: the one bright screen in the salon.
(() => {
  const K = { shape: 'round', colour: 'hot_pink', design: 'none', d: null };
  const close = () => { K.d = null; Panel.close(); Nui.post('kiosk:close'); };
  Nui.on('kiosk', (d) => { K.d = d; draw(); });

  const tilt = (e) => { const b = e.currentTarget, r = b.getBoundingClientRect(); b.querySelector('.model').style.transform = `rotateY(${((e.clientX - r.left) / r.width - 0.5) * 22}deg) rotateX(${(0.5 - (e.clientY - r.top) / r.height) * 12}deg)`; };
  const rest = (e) => { e.currentTarget.querySelector('.model').style.transform = ''; };

  function draw() {
    const c = Nui.cfg, shape = shapeOf(K.shape), colour = polishOf(K.colour), art = by(c.designs, K.design), plain = K.design === 'none', price = plain ? c.kiosk.plain : c.kiosk.design, short = K.d.bank < price, w = K.d.wearing;
    const cell = (key, x, value, markup) => h(`button.pick${K[key] === x.id ? '.on' : ''}`, { 'aria-pressed': String(K[key] === x.id), 'aria-label': x.name, onclick: () => { K[key] = value; draw(); } }, pic(markup, '.whole'), h('span', null, x.name), h('i.tick', null, ico('check')));
    const print = async () => { const r = await Nui.post('kiosk:print', { shape: K.shape, colour: K.colour, design: K.design }); if (r.ok) { K.d = null; Panel.close(); } else toast(r.err, 'bad'); };
    const remove = async () => { const r = await Nui.post('kiosk:remove'); if (r.ok) { K.d.wearing = null; draw(); toast('Nails removed.', 'good'); } else toast(r.err, 'bad'); };
    const row = (title, value, body) => h('section', null, h('header', null, h('h2', null, title), h('span', null, value)), body);
    Panel.open(h('div.kiosk', { 'data-panel': 'kiosk' }, h('div.screen', null,
      h('header', null, h('div', null, h('h1', null, 'Nail Art Studio'), h('p', null, 'Pick a shape, a colour and a design, then rest your hands in the bay.')), w ? h('span.wearing', null, 'Wearing ', h('b', null, `${shapeOf(w.s).name}, ${polishOf(w.c).name}${w.d && w.d !== 'none' ? `, ${by(c.designs, w.d).name}` : ''}`)) : null, h('button.round', { onclick: close, 'aria-label': 'Close' }, ico('close'))),
      h('div.display', { onpointermove: tilt, onpointerleave: rest }, h('div.model', null, pic(Art.hand({ shape: K.shape, colour: colour.rgb, design: K.design, len: c.kiosk.length, skin: [232, 184, 156] }), '.whole')),
        h('footer', null, h('div', null, h('span', null, plain ? 'Polish only' : `Polish ${money(c.kiosk.plain)} + design ${money(c.kiosk.design - c.kiosk.plain)}`), num(money(price)), h(`span${short ? '.short' : ''}`, null, short ? `You have ${money(K.d.bank)}, not enough for this set` : `Your bank ${money(K.d.bank)}`)), h('button.print', { disabled: short, onclick: press(print) }, 'Print nails'))),
      h('div.pickers', null,
        row('Shape', shape.note, h('div.shapes', null, c.shapes.map((x) => cell('shape', x, x.id, Art.chip({ shape: x.id, colour: colour.rgb }))))),
        row('Colour', colour.name, h('div.colours', null, c.polishes.map((x) => h(`button.dot${x.id === K.colour ? '.on' : ''}`, { 'aria-label': x.name, title: x.name, vars: lacquer(x.rgb), onclick: () => { K.colour = x.id; draw(); } })))),
        row('Nail art', plain ? 'None. Pick one to add it' : h('button.clear', { onclick: () => { K.design = 'none'; draw(); } }, `${art.name}, remove`), h('div.designs', null, c.designs.filter((x) => x.id !== 'none').map((x) => cell('design', x, K.design === x.id ? 'none' : x.id, Art.chip({ shape: 'round', colour: colour.rgb, design: x.id }))))),
        w ? twice('button.undo', 'Take my nails off', 'Take them off?', remove) : null))), close);
  }
})();
