// Nail Art Studio: the one sunlit screen in the salon, with a hand that follows you.
const K = { shape: 'round', colour: 'hot_pink', design: 'none', d: null };
const nailName = (n) => `${by(CFG.shapes, n.s).name}, ${by(CFG.polishes, n.c).name}${n.d && n.d !== 'none' ? `, ${by(CFG.designs, n.d).name}` : ''}`;
const closeKiosk = () => { K.d = null; shut(); post('kiosk:close'); };
on.kiosk = (d) => { K.d = d; drawKiosk(); };
function tilt(e) { const b = e.currentTarget, r = b.getBoundingClientRect(), s = b.querySelector('.model'); s.style.transform = `rotateY(${((e.clientX - r.left) / r.width - 0.5) * 26}deg) rotateX(${(0.5 - (e.clientY - r.top) / r.height) * 16}deg) scale(1.03)`; }
function rest(e) { e.currentTarget.querySelector('.model').style.transform = ''; }
function drawKiosk() {
  const s = by(CFG.shapes, K.shape), c = by(CFG.polishes, K.colour), g = by(CFG.designs, K.design), plain = K.design === 'none', price = plain ? CFG.kiosk.plain : CFG.kiosk.design, short = K.d.bank < price;
  const cell = (key, x, ...kids) => h(`button.kpick${K[key] === x.id ? '.on' : ''}`, { 'aria-pressed': String(K[key] === x.id), 'aria-label': x.name, onclick: () => { K[key] = x.id; drawKiosk(); } }, ...kids);
  const print = async () => { const r = await post('kiosk:print', { shape: K.shape, colour: K.colour, design: K.design }); if (r.ok) { K.d = null; shut(); } else toast(r.err, 'bad'); };
  const remove = async () => { const r = await post('kiosk:remove'); if (r.ok) { K.d.wearing = null; drawKiosk(); toast('Nails removed.', 'good'); } else toast(r.err, 'bad'); };
  open(h('div.kiosk', { 'data-panel': 'kiosk' }, h('div.screen', null,
    h('div.khead', null, h('h1', null, 'Nail Art Studio'), h('p', null, 'Pick a shape, a colour and a design, then rest your hands in the bay.'), K.d.wearing ? h('span.wear', null, 'Wearing ', h('b', null, nailName(K.d.wearing))) : h('span.wear')),
    h('div.kleft', { onpointermove: tilt, onpointerleave: rest }, h('div.model', null, h('span', { svg: Art.hand({ shape: K.shape, colour: c.rgb, design: K.design, len: CFG.kiosk.length, skin: [230, 180, 150] }) })), h('p', null, `${s.name}, ${c.name}${plain ? '' : `, ${g.name}`}`)),
    h('div.kright', null, h('section', null, h('h2', null, 'Shape', h('span', null, s.note)), h('div.k5', null, CFG.shapes.map((x) => cell('shape', x, h('span', { svg: Art.chip({ shape: x.id, colour: c.rgb }) }), x.name)))),
      h('section', null, h('h2', null, 'Colour', h('span', null, c.name)), h('div.k12', null, CFG.polishes.map((x) => h(`button.kdot${x.id === c.id ? '.on' : ''}`, { 'aria-label': x.name, title: x.name, style: gloss(x.rgb), onclick: () => { K.colour = x.id; drawKiosk(); } })))),
      h('section', null, h('h2', null, 'Design', h('span', null, plain ? 'Included' : [`${g.name}, `, h('b.num', null, `+${money(CFG.kiosk.design - CFG.kiosk.plain)}`)])), h('div.k7', null, CFG.designs.map((x) => cell('design', x, h('span', { svg: Art.chip({ shape: 'round', colour: c.rgb, design: x.id }) }), x.name))))),
    h('div.kfoot', null, h('b.num', null, money(price)), h('p', null, plain ? 'Polish only' : `Polish ${money(CFG.kiosk.plain)} + design ${money(CFG.kiosk.design - CFG.kiosk.plain)}`, h('br'), h(`span${short ? '.short' : ''}`, null, short ? `You have ${money(K.d.bank)}, not enough for this set` : `Your bank ${money(K.d.bank)}`)),
      h('div.kacts', null, K.d.wearing ? confirmButton('button.kghost', 'Remove my nails', 'Remove them?', remove) : null, h('button.kghost', { onclick: closeKiosk }, 'Close'), h('button.kprint', { disabled: short, onclick: press(print) }, 'Print my nails'))))), closeKiosk);
}
