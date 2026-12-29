// Shift HUD, world prompts and notes: everything outside a service.
(() => {
  let shift = null, at = 0;

  const cell = (icon, label, value, extra) => h('div.cell', null, ico(icon), h('div', null, h('span', null, label), h('div.row', null, extra, num(value))));
  function draw() {
    const busy = $('app').classList.contains('in-service');
    if (!shift || busy) { $('shift-left').hidden = $('shift-right').hidden = true; return; }
    const clean = Math.round(shift.clean);
    fill('shift-left', cell('clean', 'Cleanliness', `${clean}%`, h('i.meter', { vars: { v: clean / 100 }, class: `meter ${clean < 50 ? 'bad' : clean < 75 ? 'warn' : ''}` })),
      cell('queue', 'Customers', shift.served), h('div.cell', null, h('div', null, h('span', null, 'Rating'), h('div.row', null, stars(shift.rating), num(shift.rating.toFixed(1))))));
    fill('shift-right', cell('cash', 'Shift revenue', money(shift.revenue)), cell('time', 'Shift time', clock(shift.elapsed + (performance.now() - at) / 1000)));
  }
  Nui.on('shift', (d) => { shift = d.show ? d : null; at = performance.now(); draw(); });
  setInterval(() => { if (shift) draw(); }, 500);
  window.drawShift = draw;

  /** Keycap pill: one main key, and sometimes a second action beside it. */
  Nui.on('prompt', (p) => {
    if (!p) return hide('prompt');
    fill('prompt', h('kbd', null, p.key), h('div', null, h('span.tag', null, p.tag), h('b', null, p.title), p.sub && h('span', null, p.sub)),
      p.also ? h('div.also', null, h('kbd.small', null, p.also.key), h('span', null, p.also.text)) : null);
  });

  const note = (text) => (text ? fill('note', text) : hide('note'));
  Nui.on('hint', note);
  Nui.on('chair', (d) => note(d && `${d.stylist} is looking after you. Sit back and watch.`));
  Nui.on('setup', (d) => note(d && `${d.at} of ${d.of}. ${d.text}. E saves this spot${d.many ? `, G adds another (${d.placed} placed)` : ''}, F skips, Backspace stops.`));
  Nui.on('printing', (d) => { hide('note'); if (d) fill('note', 'Printing your nails. Hold still.', h('i.run', { style: `animation-duration:${d.time}ms` })); });
  Nui.on('countdown', (n) => {
    const el = $('count');
    el.hidden = false;
    el.replaceChildren(n ? num(n) : h('i.flash'));
    if (!n) setTimeout(() => { el.hidden = true; }, 420);
  });
  Nui.on('toast', (d) => toast(d.text, d.kind));
  Nui.on('alert', (b) => toast(`${b.name} booked ${b.bundle ? b.bundle.toLowerCase() : describe(b.items[0].kind, b.items[0].req)}. Accept it at the desk.`, 'good'));
})();
