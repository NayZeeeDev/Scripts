// Mix your colour: thirteen pigments and a digital scale along the bottom edge.
const GRAMS = 15;
let M = null;
on.mixStock = (s) => { if (M) { M.stock = s; drawMix(); } };
on.mix = (d) => {
  $('mix').hidden = !d;
  if (!d) { M = null; closer = null; $('mix').replaceChildren(); return; }
  M = { stock: d.stock, shade: by(CFG.shades, d.shade), mix: {}, rgb: null, test: null, left: CFG.dye.strands, formula: true, stir: 0, stirring: false, busy: false };
  let armed = 0;
  closer = () => { if (M.stirring) { M.stirring = false; return drawMix(); } if (Date.now() - armed < 3000) return post('mix:cancel'); armed = Date.now(); toast('Press Esc again to stop. You will not be paid.', 'warn'); };
  drawMix();
};
const pours = () => Object.values(M.mix).reduce((a, b) => a + b, 0);
async function mixAct(name, data, then) {
  if (M.busy) return;
  M.busy = true; drawMix();
  const r = await post(name, data);
  if (!M) return;
  M.busy = false;
  if (r.err) toast(r.err, 'bad'); else then(r);
  if (M) drawMix();
}
function drawMix() {
  const n = pours(), full = n >= CFG.dye.max, F = M.shade.recipe, used = CFG.dyes.filter((p) => M.mix[p.id]);
  const pigs = CFG.dyes.map((p) => { const [uses, present] = M.stock[`dye_${p.id}`] || [0, 0], out = !present || uses < 1, c = M.mix[p.id], want = M.formula && F[p.id];
    return h(`button.pig${out ? '.gone' : ''}${want ? '.want' : ''}`, { disabled: M.busy || M.stirring || (full && !out), 'aria-label': `${p.name}, ${uses} left`, onclick: () => (out ? mixAct('stock:emergency', { product: `dye_${p.id}` }, (r) => { M.stock = r.stock; toast(`Bought ${p.name} for ${money(r.price)}.`, 'good'); }) : mixAct('mix:pour', { id: p.id }, (r) => { M.mix = r.mix; M.rgb = null; M.test = null; })) },
      h('span.vial', { svg: Art.lock(p.rgb) }), h('b', null, p.name), out ? h('span.buy', null, `Buy ${money(CFG.stock.dyePrice * CFG.stock.emergencyMultiplier)}`) : ticks(uses, true), h(`em.num${c ? '' : '.off'}`, null, c || '0')); });
  const b = (cls, text, off, fn) => h(`button.${cls}.small`, { disabled: off || M.busy || M.stirring, onclick: fn }, text);
  fill('mix', h('div.line', null, h('h2', null, 'Mix your colour'), h('div.pair', null, h('span', { svg: Art.lock(M.shade.rgb) }), h('span', { svg: M.rgb ? Art.lock(M.rgb) : '' })),
      h('p.legend', null, h('b', null, M.shade.name), h('span', null, M.test != null ? h('b.num.hi', null, `${M.test}% match`) : M.rgb ? 'Untested' : n ? 'Not whisked yet' : 'Bowl is empty')),
      h('div.scale', null, ico('weigh'), h('b.num', null, `${String(n * GRAMS).padStart(3, '0')} g`), h('span.num', null, used.length ? used.map((p) => M.mix[p.id] * GRAMS).join(' : ') : `max ${CFG.dye.max * GRAMS} g`)),
      h('p.recipe', null, M.formula ? CFG.dyes.filter((p) => F[p.id]).map((p) => h('span', null, h('b.num', null, `${F[p.id] * GRAMS} g`), ` ${p.name}`)) : ''),
      b('quiet', M.formula ? 'Hide formula' : 'Show formula', false, () => { M.formula = !M.formula; drawMix(); }), b('quiet', 'Discard', !n, () => mixAct('mix:discard', {}, () => { M.mix = {}; M.rgb = null; M.test = null; })), b('quiet', 'Whisk', !n || M.rgb, () => { M.stirring = true; M.stir = 0; drawMix(); }),
      b('quiet', `Strand test (${M.left})`, !M.rgb || !M.left, () => mixAct('mix:strand', {}, (r) => { M.test = r.match; M.left = r.left; })), b('primary', 'Lock in', !M.rgb, () => mixAct('mix:lock', {}, () => {}))),
    h('div.pigs', null, pigs), M.stirring ? bowl() : h('span'));
}
/** Hold left click and stir: progress follows how far the pointer travels. */
function bowl() {
  const pour = Object.entries(M.mix).flatMap(([id, c]) => Array.from({ length: c }, () => by(CFG.dyes, id).rgb));
  const blobs = pour.map((c, i) => h('i', { style: `background:${Art.rgb(c)};width:62%;height:62%;left:${20 + 26 * Math.cos((i / pour.length) * 6.28)}%;top:${20 + 26 * Math.sin((i / pour.length) * 6.28)}%` })), label = h('p', null, 'Hold left click and stir'), el = h('div.bowl', { 'data-key': 'bowl' }, blobs, label);
  let last = null;
  el.onpointerdown = (e) => { el.setPointerCapture(e.pointerId); last = [e.clientX, e.clientY]; };
  el.onpointerup = () => { last = null; };
  el.onpointermove = (e) => {
    if (!last || !M || M.stir >= 1) return;
    M.stir = Math.min(1, M.stir + Math.hypot(e.clientX - last[0], e.clientY - last[1]) / (el.offsetWidth * 11)); last = [e.clientX, e.clientY];
    blobs.forEach((b, i) => { const a = (i / blobs.length) * 6.28 + M.stir * 14, r = 26 * (1 - M.stir * 0.5); b.style.left = `${20 + r * Math.cos(a)}%`; b.style.top = `${20 + r * Math.sin(a)}%`; b.style.filter = `blur(${M.stir * 1.6}rem)`; });
    label.textContent = `${Math.round(M.stir * 100)}%`;
    if (M.stir >= 1) { M.stirring = false; mixAct('mix:whisk', {}, (r) => { M.rgb = r.rgb; M.test = null; }); }
  };
  return el;
}
