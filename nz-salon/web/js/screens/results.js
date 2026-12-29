// Graded results. One frame, a breakdown for each kind of service, and what it paid.
(() => {
  const WORDS = { A: 'A perfect finish', B: 'Beautiful work', C: 'Good enough', D: 'A bit rough', F: 'Not your best day' };
  const grade = (l) => h(`b.letter.${l}`, null, l);
  const tile = (name, x, ...rest) => h('div.tile', null, h('header', null, h('span', null, name), grade(x.letter)), h('i.meter', { vars: { v: x.score / 100 }, class: `meter ${x.letter}` }), h('div.row', null, num(x.score), rest));

  /** A hand with one tile per nail set around it: little, ring, middle, index, thumb for a left hand. */
  function hand(r, from, name, mirror) {
    const c = polishOf(r.req.polish), nail = (i) => { const n = r.detail.nails[from + i]; return h('div.nail', { class: `nail f${i} ${n.letter}`, title: `Length ${n.length}, shape ${n.shape}` }, h('span', null, FINGERS[i]), h('div.row', null, grade(n.letter), num(n.score)), h('small', null, n.score === 100 ? 'On target' : n.length < 100 && n.shape < 100 ? 'Length and shape' : n.length < 100 ? 'Length off' : 'Shape off')); };
    return h(`div.hand${mirror ? '.left' : '.right'}`, null, h('h2', null, name), [0, 1, 2, 3, 4].map(nail), pic(Art.hand({ shape: r.req.shape, colour: c.rgb, len: r.req.length, mirror }), '.whole'));
  }
  const BODY = {
    nails: (r) => [h('div.hands', null, hand(r, 0, 'Left hand', true), hand(r, 5, 'Right hand', false)), r.detail.rightShade === false && h('p.err', null, 'The polish was not the shade on the card, so the score was reduced.')],
    cut: (r) => h('div.trio', null, ['Left', 'Middle', 'Right'].map((n, i) => { const x = r.detail.sections[i]; return h(`div.card.${x.letter}`, null, pic(Art.section(i), '.whole'), h('h2', null, `${n} section`), h('div.row', null, grade(x.letter), num(`${x.score}`), h('span', null, '/100')), h('i.meter', { vars: { v: x.score / 100 }, class: `meter ${x.letter}` }), h('p', null, 'Cut to ', num(`${x.len} cm`), ', target ', num(`${x.target} cm`))); })),
    dye: (r) => [h('div.shades', null, h('figure', null, pic(Art.lock(r.detail.target)), h('figcaption', null, h('span', null, 'Requested target'), h('b', null, r.detail.shade))), h('div.vs', null, ring(r.detail.match / 100, `.${letterOf(r.detail.match)}`, num(`${r.detail.match}%`), h('span', null, 'match'))), h('figure', null, pic(Art.lock(r.detail.mix)), h('figcaption', null, h('span', null, 'Mixed formula'), h('b', null, 'Finished colour')))), h('div.two', null, tile('Colour match', { score: r.detail.match, letter: letterOf(r.detail.match) }), tile('Coverage', { score: r.detail.coverage, letter: letterOf(r.detail.coverage) }))],
    parts: (r) => h('div.parts', null, portraitOf(r.kind, r.req), h('div', null, r.detail.parts.map((p) => tile(p.name, p)))),
  };

  function stamps(visits, every) {
    const n = visits % every || (visits ? every : 0);
    return h('div.stamps', { title: `${n} of ${every} visits` }, Array.from({ length: every }, (_, i) => h(`i${i < n ? '.on' : ''}`, null, ico(i === every - 1 ? 'gift' : 'check'))));
  }
  window.stamps = stamps;

  Nui.on('results', (r) => {
    const close = (next) => { Panel.close(); Nui.post('results:close', { next: next === true }); };
    const col = (label, value, cls = '') => h(`div${cls}`, null, h('span', null, label), typeof value === 'string' ? num(value) : value);
    let foot;
    if (r.customer) {
      const tips = h('div.tips', null, r.tips.map((t) => h('button.ghost', { onclick: press(async () => { const { err } = await Nui.rpc('book:tip', { amount: t }); if (err) return toast(err, 'bad'); tips.replaceChildren(h('span', null, `You tipped ${money(t)}`)); toast(`${r.stylist} got your ${money(t)} tip.`, 'good'); }) }, 'Tip ', h('span.num', null, money(t)))));
      foot = [col('You paid', money(r.paid)), col('Returned', money(r.refund)), col('Loyalty', stamps(r.visits, r.every)), col(`Tip ${r.stylist}`, tips),
        h('div.acts', null, h('button.ghost', { onclick: () => { Panel.close(); Nui.post('results:booth'); } }, ico('camera'), 'Reveal booth'), h('button.primary', { onclick: () => close() }, 'Done'))];
    } else {
      const [from, to] = r.rating || [], up = to >= from;
      foot = [col(`Base pay, ${Math.round((r.gross / (r.full || r.gross)) * 100)}%`, money(r.gross)), r.percent < 100 ? col(`Your ${r.percent}%`, money(r.earned)) : null, col('Tip', money(r.tip)), col('To your bank', money(r.total), '.grand'),
        to ? col('Star rating', h('div.row', null, num(to.toFixed(2)), h(`em.num.${up ? 'up' : 'down'}`, null, `${up ? '+' : ''}${(to - from).toFixed(2)}`))) : null, r.visits != null ? col('Their loyalty', stamps(r.visits, r.every)) : null, r.bought ? col(`Took home ${r.bought.name}`, money(r.bought.price)) : null,
        h('div.acts', null, r.more ? h('button.ghost', { onclick: () => close() }, 'Take a moment') : null, h('button.primary', { onclick: () => close(r.more) }, r.more ? 'Next service' : 'Done'))];
    }
    const extras = [r.finish && by(Nui.cfg.finishes, r.finish).name, ...addonNames(r.req)].filter(Boolean);
    Panel.open(h(`div.panel.results.${r.kind}`, { 'data-panel': 'results' },
      h('aside', null, ring(r.score / 100, `.score.${r.letter}`, num(r.score), h('span', null, 'of 100')), h(`div.seal.${r.letter}`, null, r.letter), h('b', null, WORDS[r.letter]), h('span', null, describe(r.kind, r.req)), extras.length ? h('div.tags', null, extras.map((x) => h('span', null, x))) : null, r.level ? h('span.level', null, 'Skill level ', num(r.level)) : null),
      h('section', null, h('header', null, h('h1', null, `${KIND[r.kind]} results`), closeButton(() => close())), h('div.canvas', null, (BODY[r.kind] || BODY.parts)(r)), h('footer', null, foot))), () => close());
  });
})();
