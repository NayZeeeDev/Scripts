// Mix your colour: thirteen pigments along the bottom of the screen.
let M = null;
on.mixStock = (s) => { if (M) { M.stock = s; drawMix(); } };
on.mix = (d) => {
  $('mix').hidden = !d;
  if (!d) { M = null; closer = null; $('mix').replaceChildren(); return; }
  M = { stock: d.stock, shade: by(CFG.shades, d.shade), mix: {}, rgb: null, test: null, left: CFG.dye.strands, formula: true, stir: 0, stirring: false, busy: false };
  let armed = 0;
  closer = () => {
    if (M.stirring) { M.stirring = false; return drawMix(); }
    if (Date.now() - armed < 3000) return post('mix:cancel');
    armed = Date.now(); toast('Press Esc again to stop. You will not be paid.', 'warn');
  };
  drawMix();
};
const measures = () => Object.values(M.mix).reduce((a, b) => a + b, 0);

async function act(name, data, then) {
  if (M.busy) return;
  M.busy = true; drawMix();
  const r = await post(name, data);
  if (!M) return;
  M.busy = false;
  if (r.err) toast(r.err, 'bad'); else then(r);
  if (M) drawMix();
}

function drawMix() {
  const n = measures(), full = n >= CFG.dye.max;
  const pigs = CFG.dyes.map((p) => {
    const [uses, present] = M.stock[`dye_${p.id}`] || [0, 0], out = !present || uses < 1, c = M.mix[p.id], want = M.formula && M.shade.recipe[p.id];
    return h(`button.pig${out ? '.gone' : ''}${want ? '.want' : ''}`, { disabled: M.busy || M.stirring || (full && !out), title: `${p.name} ${p.code}`, onclick: () => (out
      ? act('stock:emergency', { product: `dye_${p.id}` }, (r) => { M.stock = r.stock; toast(`Bought ${p.name} for ${money(r.price)}.`, 'good'); })
      : act('mix:pour', { id: p.id }, (r) => { M.mix = r.mix; M.rgb = null; M.test = null; })) },
      h('span', { svg: Art.lock(p.rgb) }), h('b', null, p.name), out ? h('span.top-up', null, `Buy ${money(CFG.stock.dyePrice * CFG.stock.emergencyMultiplier)}`) : h('div.ticks', null, Array.from({ length: CFG.uses }, (_, i) => h(`i${i < uses ? '.on' : ''}`))),
      c ? h('span.n.num', null, c) : null);
  });
  const formula = CFG.dyes.filter((p) => M.shade.recipe[p.id]).map((p) => `${M.shade.recipe[p.id]} ${p.name}`).join(', ');
  const b = (sel, text, off, fn) => h(sel, { disabled: off || M.busy || M.stirring, onclick: fn }, text);
  $('mix').replaceChildren(
    h('div.line', null, h('h2', { style: 'margin-right:.4rem' }, 'Mix your colour'),
      h('div.pair', null, h('span', { style: `background:${Art.rgb(M.shade.rgb)}` }), h('span', { style: `background:${M.rgb ? Art.rgb(M.rgb) : 'var(--raise)'}` })),
      h('p.legend', null, `Target: ${M.shade.name}`, h('br'), M.test != null ? h('b.num', { style: 'color:var(--lift)' }, `${M.test}% match`) : M.rgb ? 'Your mix, untested' : n ? 'Not whisked yet' : 'Bowl is empty'),
      h('p.legend', { style: 'flex:1;text-align:right' }, M.formula ? `Formula: ${formula}` : ''),
      h('span.num.muted', { style: 'white-space:nowrap' }, `${n}/${CFG.dye.max} measures`),
      b('button.ghost.small', M.formula ? 'Hide formula' : 'Show formula', false, () => { M.formula = !M.formula; drawMix(); }),
      b('button.ghost.small', 'Discard', !n, () => act('mix:discard', {}, () => { M.mix = {}; M.rgb = null; M.test = null; })),
      b('button.ghost.small', 'Whisk', !n || M.rgb, () => { M.stirring = true; M.stir = 0; drawMix(); }),
      b('button.ghost.small', `Strand test (${M.left})`, !M.rgb || !M.left, () => act('mix:strand', {}, (r) => { M.test = r.match; M.left = r.left; })),
      b('button.primary.small', 'Lock in', !M.rgb, () => act('mix:lock', {}, () => {}))),
    h('div.line', null, h('div.pigs', null, pigs)),
    M.stirring ? bowl() : '');
}

/** Hold left click and stir: progress follows how far the pointer travels. */
function bowl() {
  const pour = Object.entries(M.mix).flatMap(([id, c]) => Array.from({ length: c }, () => by(CFG.dyes, id).rgb));
  const blobs = pour.map((c, i) => h('i', { style: `background:${Art.rgb(c)};width:62%;height:62%;left:${20 + 26 * Math.cos((i / pour.length) * 6.28)}%;top:${20 + 26 * Math.sin((i / pour.length) * 6.28)}%` }));
  const label = h('p', null, 'Hold left click and stir');
  const el = h('div.bowl', null, blobs, label);
  let last = null;
  el.onpointerdown = (e) => { el.setPointerCapture(e.pointerId); last = [e.clientX, e.clientY]; };
  el.onpointerup = () => { last = null; };
  el.onpointermove = (e) => {
    if (!last || !M || M.stir >= 1) return;
    M.stir = Math.min(1, M.stir + Math.hypot(e.clientX - last[0], e.clientY - last[1]) / (el.offsetWidth * 11));
    last = [e.clientX, e.clientY];
    blobs.forEach((b, i) => { const a = (i / blobs.length) * 6.28 + M.stir * 14, r = 26 * (1 - M.stir * 0.5); b.style.left = `${20 + r * Math.cos(a)}%`; b.style.top = `${20 + r * Math.sin(a)}%`; b.style.filter = `blur(${M.stir * 1.6}rem)`; });
    label.textContent = `${Math.round(M.stir * 100)}%`;
    if (M.stir >= 1) { el.classList.add('ok'); M.stirring = false; act('mix:whisk', {}, (r) => { M.rgb = r.rgb; M.test = null; }); }
  };
  return el;
}
