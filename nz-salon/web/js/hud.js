// Everything shown while the camera belongs to the game: light, and at the edges.
const clock = (s) => [s / 3600, (s / 60) % 60, s % 60].map((v) => String(Math.floor(v)).padStart(2, '0')).join(':');
const fill = (id, ...kids) => { const el = $(id), next = h('div', null, ...kids); el.hidden = false; const x = [...el.childNodes], y = [...next.childNodes]; y.forEach((n, i) => (x[i] ? morph(x[i], n) : el.append(n))); x.slice(y.length).forEach((n) => n.remove()); };

let shift = null, shiftAt = 0;
on.shift = (d) => {
  $('shift').hidden = !d.show;
  if (!d.show) { shift = null; return; }
  shift = d; shiftAt = performance.now();
  drawShift();
};
function drawShift() {
  const d = shift, cell = (i, label, value) => h('div', { title: label }, ico(i), h('b.num', null, value));
  fill('shift', cell('clean', 'Cleanliness', `${Math.round(d.clean)}%`), cell('queue', 'Clients served', d.served), cell('star', 'Rating', Number(d.rating).toFixed(1)),
    cell('cash', 'Shift revenue', money(d.revenue)), cell('clock', 'Shift time', clock(d.elapsed + (performance.now() - shiftAt) / 1000)));
}
setInterval(() => { if (shift) drawShift(); if (svc) drawPatience(); }, 500);

on.prompt = (p) => { if (!p) { $('prompt').hidden = true; return; } fill('prompt', h('kbd', null, p.key), h('div', null, h('span.tag', null, p.tag), h('b', null, p.title), p.sub && h('span.sub', null, p.sub))); };
on.hint = (t) => { if (!t) { $('note').hidden = true; $('note').replaceChildren(); return; } fill('note', t); };
on.chair = (d) => on.hint(d && `${d.stylist} is looking after you. Sit back and watch.`);
on.setup = (d) => on.hint(d && `${d.at} of ${d.of}. ${d.text}. E saves this spot${d.many ? `, G adds another (${d.placed} placed)` : ''}, F skips, Backspace stops.`);
on.printing = (d) => { $('note').replaceChildren(); $('note').hidden = !d; if (d) $('note').append('Printing your nails. Hold still.', h('i.fill', { style: `animation-duration:${d.time}ms` })); };
on.countdown = (n) => { const el = $('count'); el.hidden = false; el.replaceChildren(n ? h('b.num', null, n) : h('i.flash')); if (!n) setTimeout(() => { el.hidden = true; }, 420); };

// Service overlay --------------------------------------------------------------
let svc = null;
on.svcOpen = (d) => { svc = { ...d, at: performance.now(), hud: {} }; drawCard(); };
on.svcClose = () => { svc = null; for (const id of ['pill', 'card', 'strip', 'sweep']) { $(id).hidden = true; $(id).replaceChildren(); } };
on.svc = (d) => {
  if (!svc) return;
  Object.assign(svc.hud, d);
  drawPill(); drawStrip(); drawSweep();
  if (d.bars || 'section' in d) drawBars();
};
function drawPill() {
  const s = svc.hud;
  if (!s.title) { $('pill').hidden = true; return; }
  const part = s.total ? Math.min(1, s.done / s.total) : 0;
  fill('pill', s.step ? h('div.ring', { style: `--p:${part}` }, h('b.num', null, `${s.step}`), h('span.num', null, `/${s.steps}`)) : h('span'),
    h('div.say', null, h('b', null, s.title), h('span', null, s.hint)),
    s.total > 1 && s.total <= 18 ? h('div.pips', null, Array.from({ length: s.total }, (_, i) => h(`i${i < s.done ? '.on' : ''}`))) : h('span'),
    h(`div.heat${typeof s.gauge === 'number' ? '' : '.off'}`, null, h(`i${s.gauge > 0.7 ? '.hot' : ''}`, { style: `transform:scaleX(${s.gauge || 0})` })));
}
function drawStrip() { const s = svc.hud.strip; if (!s || !s.length) { $('strip').hidden = true; return; } fill('strip', ...s.map(([k, v]) => h('div', null, h('span', null, k), h('b.num', null, v)))); }
function drawSweep() { const v = svc.hud.sweep; if (typeof v !== 'number') { $('sweep').hidden = true; return; } fill('sweep', h('i.zone'), h('i.needle', { style: `transform:translateX(${v / 100 * 22}rem)` })); }
function drawCard() {
  const { kind, req } = svc; let art, title, rows;
  if (kind === 'nails') { const c = by(CFG.polishes, req.polish), s = by(CFG.shapes, req.shape); art = h('span', { svg: Art.chip({ shape: s.id, colour: c.rgb }) }); title = s.name; rows = [h('div.big.num', null, `${req.length} mm`), h('div.row', null, swatch(c.rgb), c.name)]; }
  else if (kind === 'cut') { const c = by(CFG.cuts, req.cut); art = lookArt(c); title = c.name; rows = [h('div.bars', { id: 'bars' })]; }
  else if (kind === 'dye') { const c = by(CFG.shades, req.shade); art = h('span', { svg: Art.lock(c.rgb) }); title = c.name; rows = [h('div.sub', null, 'Target shade')]; }
  else { art = preview(kind, req); title = describe(kind, req); rows = [h('div.sub', null, KIND[kind])]; }
  const more = extras(req);
  $('card').className = `float ${kind}`; $('card').hidden = false;
  $('card').replaceChildren(h('div.top', null, h('div.pic', null, art), h('div', null, h('span.sub', null, svc.name), h('b.title', null, title), rows, more.length ? h('div.plus', null, more.map((m) => h('span', null, m))) : null)), h('div', { id: 'patience' }));
  drawPatience();
}
function drawPatience() {
  if (!svc.decay || !$('patience')) return;
  const p = Math.max(0, svc.patience - ((performance.now() - svc.at) / 1000) * svc.decay), m = mood(p);
  fill('patience', h('i.ico', { svg: moodIcon(m) }), h('span', null, m), h('div.meter', null, h('i', { style: `transform:scaleX(${(p / 100).toFixed(3)})` })));
}
function drawBars() {
  const b = svc.hud.bars, max = 66;
  if (!b || !$('bars')) return;
  fill('bars', ...['Left', 'Middle', 'Right'].map((n, i) => { const over = b.len[i] - b.target[i];
    return h(`div.bar${svc.hud.section === i + 1 ? '.on' : ''}${Math.abs(over) <= 1 ? '.hit' : over < 0 ? '.short' : ''}`, null, h('span', null, n), h('div.track', null, h('i', { style: `transform:scaleX(${b.len[i] / max})` }), h('u', { style: `left:${(b.target[i] / max) * 100}%` })), h('b.num', null, `${Math.round(b.len[i])}`)); }));
}
on.finishPick = (d) => {
  if (!d) { $('choose').hidden = true; $('choose').replaceChildren(); closer = null; return; }
  const send = (id) => post('finish:pick', { id });
  closer = () => send(null);
  fill('choose', h('div', null, h('b', null, d.wanted ? 'Your client asked for a styled finish' : 'Add a styled finish?'), h('span', null, d.wanted ? 'Pick what suits the cut.' : 'Good heat work earns a bigger tip.')),
    ...CFG.finishes.map((f) => h('button.tile', { onclick: press(() => send(f.id)) }, ico(f.id), h('b', null, f.name), h('span', null, f.note))), h('button.quiet', { onclick: press(() => send(null)) }, 'Skip'));
};
on.alert = (b) => toast(`${b.name} booked ${b.bundle ? `the ${b.bundle} bundle` : describe(b.items[0].kind, b.items[0].req)}. Accept it at the desk.`, 'good');
