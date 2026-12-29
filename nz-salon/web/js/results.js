// Graded results, for the stylist and for a real customer.
const FINGER = ['Thumb', 'Index', 'Middle', 'Ring', 'Little'], VERDICT = { A: 'Beautiful work', B: 'Lovely result', C: 'Good enough', D: 'A bit rough', F: 'Not your best day' };
on.results = (r) => {
  const close = (next) => { shut(); post('results:close', { next: next === true }); };
  let body;
  const tile = (name, s, note) => h('div.score', null, h('p.soft', null, name), h(`b.g.${s.letter}`, null, s.letter), h('p.num', null, `${s.score}/100`), note);
  if (r.kind === 'nails') {
    const c = by(CFG.polishes, r.req.polish), side = (from, name, mirror) => h('div', null, h('h2', null, name), h('div.in', null, h('span', { svg: Art.hand({ shape: r.req.shape, colour: c.rgb, len: r.req.length, mirror }) }), h('div', null, r.detail.nails.slice(from, from + 5).map((n, i) => h('div.nailrow', null, FINGER[i], h(`b.${n.letter}`, null, n.letter), h('span', null, 'Length ', h(`b.num${n.length < 100 ? '.no' : ''}`, null, n.length)), h('span', null, 'Shape ', h(`b.num${n.shape < 100 ? '.no' : ''}`, null, n.shape)))))));
    body = [h('div.hands', null, side(0, 'Left hand', true), side(5, 'Right hand', false)), !r.detail.rightShade && h('p.err', null, 'The polish was not the shade on the card, so the score was reduced.')];
  } else if (r.kind === 'cut') { const c = by(CFG.cuts, r.req.cut); body = [h('div.withpic', null, h('div.thumb.tall', null, lookArt(c)), h('div.trio', null, r.detail.sections.map((s, i) => tile(['Left', 'Middle', 'Right'][i], s, h('p.soft', null, 'Cut to ', h('span.num', null, `${s.len} cm`), h('br'), 'Target ', h('span.num', null, `${s.target} cm`))))))]; }
  else if (r.kind === 'dye') body = [h('div.duo', null, h('figure', null, h('span', { svg: Art.lock(r.detail.target) }), h('figcaption', null, `Requested: ${r.detail.shade}`)), h('figure', null, h('span', { svg: Art.lock(r.detail.mix) }), h('figcaption', null, 'Finished colour'))), h('div.trio.slim', null, tile('Colour match', { letter: grade(r.detail.match), score: r.detail.match }), tile('Coverage', { letter: grade(r.detail.coverage), score: r.detail.coverage }))];
  else body = [h('div.withpic', null, h('div.thumb.tall', null, preview(r.kind, r.req)), h('div.trio', { style: `grid-template-columns:repeat(${r.detail.parts.length > 4 ? 3 : 2},1fr)` }, r.detail.parts.map((p) => tile(p.name, p))))];
  const col = (k, v) => h('div', null, h('span.sub', null, k), h('b.num', null, v)), next = r.more ? 'Next service' : 'Done';
  let pay;
  if (r.customer) {
    const done = h('button.primary', { onclick: () => close() }, 'Done');
    const tips = h('div.acts', null, r.tips.map((t) => h('button.quiet', { onclick: press(async () => { const { err } = await rpc('book:tip', { amount: t }); if (err) toast(err, 'bad'); else { tips.replaceChildren(done); toast(`You tipped ${r.stylist} ${money(t)}.`, 'good'); } }) }, 'Tip ', h('span.num', null, money(t)))), done);
    pay = [col('You paid', money(r.paid)), col('Returned', money(r.refund)), col('Visits', `${r.visits % r.every || (r.visits ? r.every : 0)}/${r.every}`), tips];
  } else pay = [col(r.percent < 100 ? `Your ${r.percent}%` : 'Service', money(r.earned)), col('Tip', money(r.tip)), r.bought && col(`Took home ${r.bought.name}`, money(r.bought.price)), col('To your bank', money(r.total)), h('div.acts', null, r.more && h('button.quiet', { onclick: () => close() }, 'Take a moment'), h('button.primary', { autofocus: true, onclick: () => close(r.more) }, next))];
  const turn = 2 * Math.PI * 52;
  open(h('div.panel.results', { 'data-panel': 'results' }, h('div.sum', null, h(`div.dial.${r.letter}`, null, h('span', { svg: `<svg viewBox="0 0 120 120"><circle cx="60" cy="60" r="52" fill="none" stroke="#ffffff14" stroke-width="5"/><circle class="arc" cx="60" cy="60" r="52" fill="none" stroke="currentColor" stroke-width="5" stroke-linecap="round" stroke-dasharray="${(turn * r.score) / 100} ${turn}" transform="rotate(-90 60 60)"/></svg>` }), h('b', null, r.letter)), h('p.big.num', null, r.score, h('small', null, '/100')), h('p', null, VERDICT[r.letter]), r.finish && h('div.plus', null, h('span', null, by(CFG.finishes, r.finish).name)), !r.customer && h('p.soft', { style: 'margin-top:auto' }, `Skill level ${r.level}`)),
    h('div.body', null, h('div.head', null, h('h1', null, KIND[r.kind], ' results')), ...body.filter(Boolean), h('div.pay', null, pay))), () => close());
};
const grade = (s) => (s >= 90 ? 'A' : s >= 75 ? 'B' : s >= 60 ? 'C' : s >= 45 ? 'D' : 'F');
