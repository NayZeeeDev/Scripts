// Nail art machine: a bright touchscreen with a live hand on the left.
const K = { shape: 'round', colour: 'hot_pink', design: 'none', d: null };
const nailName = (n) => `${by(CFG.shapes, n.s).name}, ${by(CFG.polishes, n.c).name}${n.d && n.d !== 'none' ? `, ${by(CFG.designs, n.d).name}` : ''}`;
const closeKiosk = () => { K.d = null; shut(); post('kiosk:close'); };
on.kiosk = (d) => { K.d = d; drawKiosk(true); };

function drawKiosk(first) {
  const s = by(CFG.shapes, K.shape), c = by(CFG.polishes, K.colour), g = by(CFG.designs, K.design), plain = K.design === 'none';
  const price = plain ? CFG.kiosk.plain : CFG.kiosk.design, short = K.d.bank < price;
  const cell = (key, x, ...kids) => h(`button.kpick${K[key] === x.id ? '.on' : ''}`, { 'aria-pressed': String(K[key] === x.id), 'aria-label': x.name, onclick: () => { K[key] = x.id; drawKiosk(); } }, ...kids);
  const print = h('button.kprint', { disabled: short, onclick: () => busy(print, async () => { const r = await post('kiosk:print', { shape: K.shape, colour: K.colour, design: K.design }); if (r.ok) { K.d = null; shut(); } else toast(r.err, 'bad'); }) }, 'Print my nails');
  const el = h('div.kiosk', null, h('div.screen', null,
    h('div.khead', null, h('b', null, CFG.brand.kiosk), h('span', null, 'Pick a shape, a colour and a design, then rest your hands in the bay.'), K.d.wearing && h('span.wear', null, 'Wearing ', h('b', null, nailName(K.d.wearing)))),
    h('div.kleft', null, h('span', { svg: Art.hand({ shape: K.shape, colour: c.rgb, design: K.design, len: CFG.kiosk.length }) }), h('p', null, `${s.name}, ${c.name}${plain ? '' : `, ${g.name}`}`)),
    h('div.kright', null,
      h('section', null, h('h2', null, 'Shape', h('span', null, s.name)), h('div.k5', null, CFG.shapes.map((x) => cell('shape', x, h('span', { svg: Art.chip({ shape: x.id, colour: c.rgb }) }), x.name)))),
      h('section', null, h('h2', null, 'Colour', h('span', null, c.name)), h('div.k12', null, CFG.polishes.map((x) => h(`button.kdot${x.id === c.id ? '.on' : ''}`, { 'aria-label': x.name, title: x.name, style: `background:radial-gradient(circle at 32% 26%, #ffffffb0, transparent 34%), ${Art.rgb(x.rgb)}`, onclick: () => { K.colour = x.id; drawKiosk(); } })))),
      h('section', null, h('h2', null, 'Design', h('span', null, plain ? 'Included' : `${g.name}, +${money(CFG.kiosk.design - CFG.kiosk.plain)}`)), h('div.k7', null, CFG.designs.map((x) => cell('design', x, h('span', { svg: Art.chip({ shape: 'round', colour: c.rgb, design: x.id }) }), x.name))))),
    h('div.kfoot', null, h('b.num', null, money(price)), h('p', null, plain ? `Polish ${money(price)}` : `Polish ${money(CFG.kiosk.plain)} + design ${money(CFG.kiosk.design - CFG.kiosk.plain)}`, h('br'), h(`span${short ? '.short' : ''}`, null, short ? `You have ${money(K.d.bank)}, not enough for this set` : `Your bank ${money(K.d.bank)}`)),
      h('div.kacts', null, K.d.wearing && confirmButton('button.kghost', 'Remove my nails', 'Remove them?', async () => { const r = await post('kiosk:remove'); if (r.ok) { K.d.wearing = null; drawKiosk(); toast('Nails removed.', 'good'); } else toast(r.err, 'bad'); }), h('button.kghost', { onclick: closeKiosk }, 'Close'), print))));
  open(el, closeKiosk);
  if (!first) el.style.animation = 'none';
}
