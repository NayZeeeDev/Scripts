// Graded results, for the stylist and for a real customer.
const FINGER = ['Thumb', 'Index', 'Middle', 'Ring', 'Little'];
const VERDICT = { A: 'Beautiful work', B: 'Lovely result', C: 'Good enough', D: 'A bit rough', F: 'Not your best day' };

on.results = (r) => {
  const close = () => { shut(); post('results:close'); };
  let body;
  if (r.kind === 'nails') {
    const c = by(CFG.polishes, r.req.polish), side = (from, name, mirror) => h('div', null, h('h2', null, name), h('div.in', null, h('span', { svg: Art.hand({ shape: r.req.shape, colour: c.rgb, len: r.req.length, mirror }) }),
      h('div', null, r.detail.nails.slice(from, from + 5).map((n, i) => h('div.nailrow', null, FINGER[i], h('span.g', null, n.letter), h('small', null, h(`span${n.length < 100 ? '.no' : ''}`, null, 'Length ', h('span.num', null, n.length)), '  ', h(`span${n.shape < 100 ? '.no' : ''}`, null, 'Shape ', h('span.num', null, n.shape))))))));
    body = [h('h1', null, 'Manicure results'), h('div.hands', null, side(0, 'Left hand', true), side(5, 'Right hand', false)), !r.detail.rightShade && h('p.err', null, 'The polish was not the shade on the card, so the score was reduced.')];
  } else if (r.kind === 'cut') {
    const c = by(CFG.cuts, r.req.cut);
    body = [h('h1', null, `${c.name} results`), h('div.trio', null, r.detail.sections.map((s, i) => h('div', null, h('p.muted', null, `${['Left', 'Middle', 'Right'][i]} section`), h('p.g', null, s.letter), h('p.num', null, `${s.score}/100`), h('p.muted', { style: 'margin-top:.6rem;font-size:.9rem' }, 'Cut to ', h('span.num', null, `${s.len} cm`), ', target ', h('span.num', null, `${s.target} cm`)))))];
  } else {
    body = [h('h1', null, `${r.detail.shade} results`), h('div.duo', null, h('div', null, h('span', { svg: Art.lock(r.detail.target) }), h('p', null, 'Requested shade')), h('div', null, h('span', { svg: Art.lock(r.detail.mix) }), h('p', null, 'Finished colour'))),
      h('p.muted', null, 'Colour match ', h('b.num', { style: 'color:var(--text)' }, `${r.detail.match}%`), ', coverage ', h('b.num', { style: 'color:var(--text)' }, `${r.detail.coverage}%`))];
  }
  const col = (k, v) => h('div', null, h('span.k', null, k), h('b.num', null, v));
  let pay;
  if (r.customer) {
    const tips = h('div.acts', null, r.tips.map((t) => { const b = h('button.ghost', { onclick: () => busy(b, async () => { const { err } = await rpc('book:tip', { amount: t }); if (err) toast(err, 'bad'); else { tips.replaceWith(h('div.acts', null, done)); toast(`You tipped ${r.stylist} ${money(t)}.`, 'good'); } }) }, `Tip ${money(t)}`); return b; }));
    const done = h('button.primary', { onclick: close }, 'Done');
    tips.append(done);
    pay = [col('You paid', money(r.paid)), col('Returned', money(r.refund)), tips];
  } else pay = [col(r.percent < 100 ? `Your ${r.percent}%` : 'Service', money(r.earned)), col('Tip', money(r.tip)), col('Paid to your bank', money(r.total)), h('div.acts', null, h('button.primary', { autofocus: true, onclick: close }, 'Done'))];
  open(h('div.panel.results', null, h('div.mark', null, h(`div.letter.${r.letter}`, null, r.letter), h('div.score.num', null, r.score, h('span', null, '/100')), h('p', null, VERDICT[r.letter]), !r.customer && h('p.muted', { style: 'margin-top:auto' }, `Skill level ${r.level}`)), h('div.body', null, ...body.filter(Boolean), h('div.pay', null, pay))), close);
};
