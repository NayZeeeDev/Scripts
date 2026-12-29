// In-service overlay. The camera belongs to the hands, hair and basin, so this
// stays at the edges: a pill, a spec card and one line of readings.
(() => {
  let svc = null;
  const CM = 66;   // longest hair the bars show

  Nui.on('svcOpen', (d) => { svc = { ...d, at: performance.now(), hud: {} }; $('app').classList.add('in-service'); drawShift(); drawSpec(); });
  Nui.on('svcClose', () => { svc = null; $('app').classList.remove('in-service'); $('app').dataset.view = ''; hide('pill', 'spec', 'strip', 'sweep'); drawShift(); });
  /** Only fields that changed arrive. */
  Nui.on('svc', (d) => {
    if (!svc) return;
    Object.assign(svc.hud, d);
    $('app').dataset.view = svc.hud.view || '';
    drawPill(); drawStrip();
    if ('bars' in d || 'section' in d || 'dots' in d || 'step' in d) drawSpec();
  });
  setInterval(() => { if (svc) drawPill(); }, 1000);

  const patience = () => clamp(svc.patience - ((performance.now() - svc.at) / 1000) * (svc.decay || 0), 0, 100);

  function drawPill() {
    const u = svc.hud;
    if (!u.title) return hide('pill');
    const part = u.total ? clamp(u.done / u.total, 0, 1) : 0, p = patience(), basin = u.view === 'basin';
    fill('pill', u.step ? ring(part, '.steps', num(u.step), h('span.num', null, `/${u.steps}`)) : h('i'),
      h('div', null, h('b', null, u.title), h('span', null, u.hint)),
      basin ? h('kbd.small', null, 'LMB') : u.total > 1 && u.view !== 'paint' ? h('span.count.num', null, u.total > 24 ? `${Math.round(part * 100)}%` : `${u.done}/${u.total}`) : h('i'),
      svc.decay ? h(`i.patience.${moodOf(p)}`, { vars: { v: (p / 100).toFixed(3) }, title: `Patience: ${moodOf(p)}` }) : h('i'));
  }

  function drawStrip() {
    const u = svc.hud, cells = [];
    if (typeof u.cover === 'number' && u.view === 'paint') cells.push(h('div.wide', null, h('span', null, 'Coverage'), h('i.meter', { vars: { v: u.cover } }), num(`${Math.round(u.cover * 100)}%`)));
    if (typeof u.gauge === 'number') cells.push(h(`div.wide${u.gauge > 0.7 ? '.hot' : ''}`, null, h('span', null, 'Heat'), h('i.meter', { vars: { v: u.gauge } }), num(`${Math.round(u.gauge * 100)}%`)));
    for (const [k, v] of u.strip || []) if (k !== 'Heat') cells.push(h('div', null, h('span', null, k), num(v)));
    if (cells.length) fill('strip', cells); else hide('strip');
    if (typeof u.sweep === 'number') fill('sweep', h('i.zone'), h('i.needle', { style: `transform:translateX(${(u.sweep / 100) * 22}rem)` })); else hide('sweep');
  }

  const dotRow = (from, name) => h('div', { title: name }, h('span', null, name[0]), Array.from({ length: 5 }, (_, i) => h(`i${(svc.hud.dots || '')[from + i] === '1' ? '.on' : ''}`)));
  const wants = () => { const more = addonNames(svc.req); return more.length ? h('div.tags', null, more.map((m) => h('span', null, m))) : null; };

  function drawSpec() {
    const { kind, req } = svc, el = $('spec');
    el.className = `float ${kind}`;
    if (kind === 'nails') {
      const p = polishOf(req.polish);
      return fill('spec', h('div.top', null, h('div', null, h('span.tag', null, svc.name), h('strong', null, shapeOf(req.shape).name), h('div.mm', null, num(req.length), ' mm'), h('div.shade', null, drop(p.rgb), p.name)), pic(Art.chip({ shape: req.shape, colour: p.rgb }), '.whole')), h('div.dots', null, dotRow(0, 'Left hand'), dotRow(5, 'Right hand')), wants());
    }
    if (kind === 'cut') {
      const c = cutOf(req.cut), b = svc.hud.bars || null;
      return fill('spec', h('div.top', null, h('div', null, h('span.tag', null, svc.name), h('strong', null, c.name), h('span', null, `${cap(c.size)} hair`)), cutPhoto(c)),
        b ? h('div.bars', null, ['Left', 'Middle', 'Right'].map((n, i) => {
          const over = b.len[i] - b.target[i], state = Math.abs(over) <= 1 ? 'hit' : over < 0 ? 'short' : '';
          return h(`div.${state || 'long'}${svc.hud.section === i + 1 ? '.on' : ''}`, null, h('div.track', null, h('i.len', { vars: { v: (b.len[i] / CM).toFixed(3) } }), h('i.goal', { style: `top:${(b.target[i] / CM) * 100}%` })), num(Math.round(b.len[i])), h('span', null, n));
        })) : null, wants());
    }
    if (kind === 'dye') {
      const c = shadeOf(req.shade);
      return fill('spec', h('div.top', null, pic(Art.lock(c.rgb)), h('div', null, h('span.tag', null, `${svc.name} wants`), h('strong', null, c.name))), wants());
    }
    fill('spec', h('div.top', null, portraitOf(kind, req), h('div', null, h('span.tag', null, svc.name), h('strong', null, describe(kind, req)), h('span', null, KIND[kind]))), wants());
  }

  // Optional heat finish after a haircut
  Nui.on('finishPick', (d) => {
    if (!d) { Panel.onclose = null; return hide('choose'); }
    const send = (id) => Nui.post('finish:pick', { id });
    Panel.onclose = () => send(null);
    fill('choose', h('div', null, h('b', null, d.wanted ? 'Your client asked for a finish' : 'Add a finish?'), h('span', null, d.wanted ? 'Pick what suits the cut.' : 'Good heat work earns a bigger tip.')),
      Nui.cfg.finishes.map((f) => h('button.option', { onclick: press(() => send(f.id)) }, ico(f.id), h('b', null, f.name), h('span', null, f.note))), h('button.ghost', { onclick: press(() => send(null)) }, 'Skip'));
  });
})();
