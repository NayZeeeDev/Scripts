// Everything shown while the camera belongs to the game.
const clock = (s) => [s / 3600, (s / 60) % 60, s % 60].map((v) => String(Math.floor(v)).padStart(2, '0')).join(':');

let shift = null, shiftAt = 0;
on.shift = (d) => {
  $('shift').hidden = !d.show;
  if (!d.show) { shift = null; return; }
  shift = d; shiftAt = performance.now();
  const cell = (label, value, id) => h('div', null, h('span', null, label), h('b.num', { id }, value));
  $('shift').replaceChildren(
    cell('Clean', `${Math.round(d.clean)}%`), cell('Served', d.served), cell('Rating', Number(d.rating).toFixed(1)),
    cell('Revenue', money(d.revenue)), cell('Shift', clock(d.elapsed), 'shift-clock'));
};
setInterval(() => {
  if (shift && $('shift-clock')) $('shift-clock').textContent = clock(shift.elapsed + (performance.now() - shiftAt) / 1000);
  if (svc) drawPatience();
}, 500);

on.prompt = (p) => {
  $('prompt').hidden = !p;
  if (p) $('prompt').replaceChildren(h('kbd', null, p.key), h('div', null, h('span.tag', null, p.tag), h('b', null, p.title), p.sub && h('span.sub', null, p.sub)));
};
on.hint = (t) => { $('note').hidden = !t; $('note').textContent = t || ''; };
on.chair = (d) => on.hint(d && `${d.stylist} is doing your ${KIND[d.kind].toLowerCase()}. Sit back and watch.`);
on.setup = (d) => on.hint(d && `${d.at} of ${d.of}. ${d.text}. E saves this spot${d.many ? `, G adds another (${d.placed} placed)` : ''}, F skips, Backspace stops.`);
on.printing = (d) => {
  $('note').hidden = !d;
  if (d) $('note').replaceChildren('Printing your nails. Hold still.', h('i.fill', { style: `animation-duration:${d.time}ms` }));
};

// Service overlay ------------------------------------------------------------
let svc = null;
on.svcOpen = (d) => {
  svc = { ...d, at: performance.now(), hud: {} };
  drawCard();
};
on.svcClose = () => { svc = null; for (const id of ['pill', 'card', 'strip']) $(id).hidden = true; };
on.svc = (d) => {
  if (!svc) return;
  Object.assign(svc.hud, d);
  drawPill(); drawStrip();
  if (d.bars || 'section' in d) drawBars();
};

function drawPill() {
  const s = svc.hud, share = s.total ? s.done / s.total : 0;
  $('pill').hidden = !s.title;
  $('pill').replaceChildren(
    s.step ? h('div.ring', { style: `--p:${share}` }, h('b.num', null, s.step), h('span.num', null, `of ${s.steps}`)) : '',
    h('div', null, h('b', null, s.title), h('span', null, s.hint)),
    s.total === 10 ? h('div.count.num', null, `${s.done}/10`) : '');
}
function drawStrip() {
  const s = svc.hud.strip;
  $('strip').hidden = !s || !s.length;
  if (s && s.length) $('strip').replaceChildren(...s.map(([k, v]) => h('div', null, h('span', null, k), h('b.num', null, v))));
}
function drawCard() {
  const { kind, req } = svc;
  let art, title, rows = [];
  if (kind === 'nails') {
    const c = by(CFG.polishes, req.polish), s = by(CFG.shapes, req.shape);
    art = h('span', { svg: Art.chip({ shape: s.id, colour: c.rgb }) });
    title = s.name;
    rows = [h('div.big.num', null, `${req.length} mm`), h('div.row', null, swatch(c.rgb), c.name)];
  } else if (kind === 'cut') {
    const c = by(CFG.cuts, req.cut);
    art = lookArt(c); title = c.name; rows = [h('div.bars', { id: 'bars' })];
  } else {
    const c = by(CFG.shades, req.shade);
    art = h('span', { svg: Art.lock(c.rgb) }); title = c.name; rows = [h('div.sub', null, 'Target shade')];
  }
  $('card').hidden = false;
  $('card').className = kind;
  $('card').replaceChildren(h('div.top', null, h('div.pic', null, art), h('div', null, h('span.sub', null, svc.name), h('b.title', null, title), ...rows)), h('div', { id: 'patience' }));
  drawPatience();
}
function drawPatience() {
  if (!svc.decay) return;
  const p = Math.max(0, svc.patience - ((performance.now() - svc.at) / 1000) * svc.decay), m = mood(p);
  $('patience')?.replaceChildren(h('i', { svg: moodIcon(m) }), h('span', null, m), h('div.meter', null, h('i', { style: `width:${p}%` })));
}
function drawBars() {
  const b = svc.hud.bars;
  if (!b || !$('bars')) return;
  const max = 66;
  $('bars').replaceChildren(...['Left', 'Middle', 'Right'].map((n, i) => {
    const len = b.len[i], t = b.target[i], over = len - t, hit = Math.abs(over) <= 1;
    return h(`div.bar${svc.hud.section === i + 1 ? '.on' : ''}${hit ? '.hit' : over < 0 ? '.short' : ''}`, null,
      h('span', null, n), h('div.track', null, h('i', { style: `width:${(len / max) * 100}%` }), h('u', { style: `left:${(t / max) * 100}%` })), h('b.num', null, `${Math.round(len)}`));
  }));
}

on.alert = (b) => toast(`${b.name} booked: ${describe(b.kind, b.req)}. Accept it at the reception desk.`, 'good');
