// Polish wall, take-home shelf and the reveal booth.
(() => {
  Nui.on('polishPick', (d) => {
    const want = polishOf(d.want), extra = money(Nui.cfg.stock.polishPrice * Nui.cfg.stock.emergencyMultiplier), close = () => { Panel.close(); Nui.post('polish:close'); };
    const draw = (stock, err) => Panel.open(h('div.panel.wall', { 'data-panel': 'polish' }, h('header.head', null, h('div', null, h('h1', null, 'Pick a polish'), h('p.row', null, 'Your client asked for', drop(want.rgb), h('b', null, want.name))), closeButton(close)),
      h('div.grid.six.stagger', null, Nui.cfg.polishes.map((p) => {
        const [uses, present] = stock[`polish_${p.id}`] || [0, 0], has = present && uses > 0;
        return h(`button.card.shape${has ? '' : '.gone'}${p.id === d.want ? '.want' : ''}`, { onclick: press(async () => {
          if (has) { const r = await Nui.post('polish:take', { id: p.id }); if (r.ok) Panel.close(); else draw(stock, r.err); return; }
          const r = await Nui.post('stock:emergency', { product: `polish_${p.id}` });
          if (r.err) draw(stock, r.err); else { toast(`New bottle of ${p.name} for ${money(r.price)}.`, 'good'); draw(r.stock); }
        }) }, pic(Art.chip({ shape: 'round', colour: p.rgb }), '.whole'), h('b', null, p.name), has ? pips(uses) : h('span.swap', null, 'Order ', h('span.num', null, extra)));
      })), h('p.err', null, err || '')), close);
    draw(d.stock);
  });

  Nui.on('retail', (d) => {
    let stock = d.stock;
    const close = () => { Panel.close(); Nui.post('retail:close'); };
    const draw = (next) => { stock = next || stock; Panel.open(h('div.panel.shop', { 'data-panel': 'retail' }, h('header.head', null, h('div', null, h('h1', null, 'Retail Shelf'), h('p', null, 'Paid from your bank, straight into your inventory.')), closeButton(close)), Shop.view(stock, draw)), close); };
    Shop.bag = {};
    draw();
  });

  // The before photo waits here until its owner decides to share it.
  let before = null;
  Nui.on('photo', async (d) => { try { before = await studio(d); } catch { before = null; } });
  Nui.on('reveal', async (d) => {
    const close = () => { Panel.close(); Nui.post('booth:close'); };
    let after;
    try { after = await studio(d); } catch { toast('The photo did not come out. Try again.', 'bad'); return close(); }
    const shot = (src, name) => h('figure', null, h('img', { src, alt: name }), h('figcaption', null, name));
    Panel.open(h('div.panel.reveal', { 'data-panel': 'reveal' }, h('header.head', null, h('div', null, h('h1', null, describe(d.kind, d.req)), h('p', null, `By ${d.stylist}`)), closeButton(close)), h('div.duo', null, before ? shot(before, 'Before') : null, shot(after, 'After'), h(`b.letter.${letterOf(d.score)}`, null, letterOf(d.score))),
      h('p.fine', null, 'The gallery shows these photos and your name to everyone at the desk. You can remove them later.'), h('div.acts', null, h('button.ghost', { onclick: close }, 'Keep it to myself'),
        h('button.primary', { onclick: press(async () => { const { err } = await Nui.rpc('booth:save', { before: before || undefined, after }); if (err) return toast(err, 'bad'); before = null; toast('Added to the gallery.', 'good'); close(); }) }, 'Add to the gallery'))), close);
  });
})();
