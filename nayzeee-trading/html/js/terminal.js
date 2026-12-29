/* Main trading workspace. */
(() => {
  const S = T.state, { esc, fa, text, html } = T;
  const C = T.chartColors;
  const TYPES = [['market', 'Market'], ['limit', 'Limit'], ['stop', 'Stop'], ['stop_limit', 'Stop limit'], ['trail', 'Trailing']];
  const TYPE_NAME = { ...Object.fromEntries(TYPES), exit: 'Exit' };
  const ROLE = { sl: 'Stop loss', tp: 'Target', exit: 'Exit' };
  T.typeName = (o) => ROLE[o.role] || TYPE_NAME[o.type] || o.type;
  T.pages = {};

  const newInds = () => ['ema', 'vwap', 'vol'].map(T.ind.create);
  const newPane = (sym, tf = '5m') => ({ sym, tf, type: 'candles', inds: newInds() });

  // The ticket survives page changes.
  const tk = T.ticket = { sym: null, side: 'buy', type: 'market', qty: null, limit: null, stop: null, trail: null, trailMode: '$', tif: 'day', bracket: false, sl: null, tps: [] };
  T.fillTicket = (patch) => { Object.assign(tk, { bracket: false, sl: null, tps: [], type: 'market' }, patch); if (patch.sym) S.focus = patch.sym; T.go('terminal', true); };

  // ── order actions used across pages ───────────────────────────
  T.placeOrder = async (d) => {
    if (S.settings.confirm) {
      const m = S.by[d.symbol], price = d.limit || d.stop;
      if (!(await T.confirm({ title: `${d.side === 'buy' ? 'Buy' : 'Sell'} ${T.qty(d.qty)} ${d.symbol}?`, text: `${TYPE_NAME[d.type]} order${price ? ' at ' + T.px(m, price) : ''} on your ${T.kindName(T.account())} account.`, ok: 'Send order', kind: d.side === 'sell' ? 'sell' : 'primary' }))) return null;
    }
    T.sound('submit');
    return T.act('order', d);
  };
  T.closePosition = (sym, fraction = 1) => T.act('reduce', { symbol: sym, fraction });
  T.panic = async () => {
    const a = T.account(); if (!a || (!a.positions.length && !a.orders.length)) return T.toast({ text: 'Nothing to close on this account.' });
    if (S.settings.confirm && !(await T.confirm({ title: 'Flatten everything?', text: 'Closes every position at market and cancels all working orders.', ok: 'Flatten all', kind: 'danger' }))) return;
    T.act('flatten');
  };
  T.protectModal = (sym) => {
    const p = T.position(sym), m = S.by[sym]; if (!p) return;
    const a = T.account(), sl = a.orders.find((o) => o.sym === sym && o.role === 'sl'), tp = a.orders.find((o) => o.sym === sym && o.role === 'tp');
    T.modal({ title: `Protect ${sym}`, ok: 'Save exits', body: `<p class="hint">Attaches a stop loss and a target to your ${p.qty > 0 ? 'long' : 'short'} position. They cancel each other. Leave both empty to remove the current exits.</p>
      <div class="two"><label class="f"><span class="lab">Stop loss</span><input class="in" data-r="sl" value="${sl ? T.raw(m, sl.stop) : ''}"></label><label class="f"><span class="lab">Take profit</span><input class="in" data-r="tp" value="${tp ? T.raw(m, tp.limit) : ''}"></label></div>`,
      run: async (r) => { const target = T.num(r.tp.value); return (await T.act('protect', { symbol: sym, sl: T.num(r.sl.value), tps: target ? [{ price: target, pct: 100 }] : [] })).ok; } });
  };

  T.pages.terminal = { title: 'Terminal', icon: 'chart-line', group: 'Trade', mount(root) {
    const W = S.workspace;
    if (!Array.isArray(W.panes) || !W.panes.length || !W.panes.every((p) => S.by[p.sym])) W.panes = [newPane(S.focus)];
    W.layout = W.layout || 1; W.listIndex = Math.min(W.listIndex || 0, S.watchlists.length - 1);
    if (W.syncCross === undefined) W.syncCross = true;
    W.panes.forEach((p) => { p.inds = T.rows(p.inds).filter((x) => T.ind.DEF[x.id]); });
    W.panes[0].sym = S.focus;

    root.innerHTML = `<div class="term">
      <section class="panel wl"><div class="ph"><select class="in grow" data-r="lists"></select><button class="btn sm ico" data-r="listMenu" title="List options">${fa('ellipsis')}</button></div>
        <div class="find"><input class="in" data-r="find" placeholder="Search or add"></div><div class="pb flush" data-r="rows"></div></section>
      <div class="mid">
        <section class="panel head" data-r="head"></section>
        <section class="panel chartbox"><div class="ctools" data-r="tools"></div><div class="carea"><div class="rail" data-r="rail"></div><div class="grid" data-r="grid"></div></div></section>
        <section class="panel"><div class="ph"><div class="tabs grow" data-r="btabs"></div><div class="acts" data-r="bacts"></div></div><div class="pb flush" data-r="blot"></div></section>
      </div>
      <section class="panel dom"><div class="ph"><h2 class="grow">Depth</h2><span class="chip" data-r="ex"></span></div><div class="rows" data-r="dom"></div>
        <div class="ph"><h2 class="grow">Time & sales</h2></div><div class="tape" data-r="tape"></div></section>
      <section class="panel tk"><div class="ph"><h2 class="grow">Order ticket</h2><span class="chip a" data-r="tkAcct"></span></div><div class="pb" data-r="ticket"></div></section>
    </div>`;
    const r = T.refs(root), offs = [];
    let charts = [], active = 0, blot = 'positions', history = null, rowRefs = {}, hd = {}, cells = {}, loadId = 0;
    const m = () => S.by[S.focus];

    // ── watchlists ──────────────────────────────────────────────
    const current = () => S.watchlists[W.listIndex] || S.watchlists[0];
    function drawLists() { r.lists.innerHTML = S.watchlists.map((l, i) => `<option value="${i}" ${i === W.listIndex ? 'selected' : ''}>${esc(l.name)}</option>`).join('') + Object.entries(S.cfg.classes).map(([k, c]) => `<option value="${k}" ${W.listIndex === k ? 'selected' : ''}>${c.label}</option>`).join(''); }
    function drawRows() {
      const q = r.find.value.trim().toLowerCase(), byClass = typeof W.listIndex === 'string';
      const items = q ? S.list.filter((x) => x.s.toLowerCase().includes(q) || x.n.toLowerCase().includes(q)) : byClass ? S.list.filter((x) => x.c === W.listIndex) : current().symbols.map((s) => S.by[s]).filter(Boolean);
      rowRefs = {};
      r.rows.innerHTML = items.length ? items.map((x) => { const inList = !byClass && current().symbols.includes(x.s), al = S.alerts.filter((a) => a.sym === x.s).length;
        return `<div class="wrow ${x.s === S.focus ? 'on' : ''}" data-sym="${x.s}"><b>${x.s}${al ? `<i class="fa-solid fa-bell" title="${al} alerts"></i>` : ''}${T.halted(x) ? '<i>HALT</i>' : ''}</b>${T.spark(x.spark)}<span class="px"></span><span class="nm">${esc(x.n)}</span><span class="ch"></span>${byClass ? '' : `<button class="btn sm ico rm" data-list="${x.s}" title="${inList ? 'Remove from list' : 'Add to list'}">${fa(inList ? 'xmark' : 'plus')}</button>`}</div>`; }).join('') : T.empty('star', q ? 'No match' : 'Search for a symbol to add it');
      T.$$('.wrow', r.rows).forEach((el) => { rowRefs[el.dataset.sym] = { el, px: el.children[2], ch: el.children[4] }; });
      liveRows(true);
    }
    function liveRows(all) {
      for (const sym in rowRefs) {
        const x = S.by[sym], ref = rowRefs[sym]; if (!all && !x.q.fresh) continue;
        text(ref.px, T.px(x, x.q.last)); const c = T.change(x); text(ref.ch, T.pct(c)); ref.ch.className = 'ch ' + T.dir(c);
        if (!all && x.q.dir) { const k = x.q.dir > 0 ? 'fu' : 'fd'; ref.px.classList.add(k); setTimeout(() => ref.px.classList.remove(k), 220); }
      }
    }
    r.lists.onchange = () => { const v = r.lists.value; W.listIndex = S.cfg.classes[v] ? v : +v; T.saveWorkspace(); drawRows(); };
    r.find.oninput = drawRows;
    r.rows.onclick = (e) => {
      const b = e.target.closest('[data-list]');
      if (b) { const l = current(), s = b.dataset.list; l.symbols = l.symbols.includes(s) ? l.symbols.filter((x) => x !== s) : l.symbols.concat(s); T.saveLists(); return drawRows(); }
      const row = e.target.closest('[data-sym]'); if (row) { T.sound('tick'); setSymbol(row.dataset.sym); }
    };
    r.listMenu.onclick = (e) => T.menu([
      { icon: 'plus', label: 'New list', run: () => nameList() },
      typeof W.listIndex === 'number' && { icon: 'pen', label: 'Rename list', run: () => nameList(true) },
      typeof W.listIndex === 'number' && S.watchlists.length > 1 && { icon: 'trash', label: 'Delete list', run: async () => { if (await T.confirm({ title: `Delete "${current().name}"?`, text: 'The symbols stay available in the class lists.', ok: 'Delete list', kind: 'danger' })) { S.watchlists.splice(W.listIndex, 1); W.listIndex = 0; T.saveLists(); drawLists(); drawRows(); } } },
    ].filter(Boolean), e);
    const nameList = (rename) => T.modal({ title: rename ? 'Rename list' : 'New list', ok: 'Save', body: `<label class="f"><span class="lab">Name</span><input class="in" data-r="n" maxlength="20" value="${rename ? esc(current().name) : ''}"></label>`, run: (x) => {
      const n = x.n.value.trim(); if (!n) return false; if (rename) current().name = n; else { if (S.watchlists.length >= 6) { T.toast({ kind: 'warning', text: 'You can keep up to 6 lists.' }); return true; } S.watchlists.push({ name: n, symbols: [] }); W.listIndex = S.watchlists.length - 1; } T.saveLists(); T.saveWorkspace(); drawLists(); drawRows(); return true; } });

    // ── symbol header ───────────────────────────────────────────
    function drawHead() {
      const x = m();
      r.head.innerHTML = `<div class="sy"><b>${x.s}</b> <span data-r="st"></span><small>${esc(x.n)}</small></div><div><div class="lp" data-r="last"></div><div class="lc" data-r="chg"></div></div>
        <div class="cells">${[['bid', 'Bid'], ['ask', 'Ask'], ['spr', 'Spread'], ['hl', 'Day range'], ['vol', 'Volume'], ['vw', 'VWAP'], ['x', x.c === 'coin' ? 'Funding' : 'RVOL']].map(([k, l]) => `<div><span class="lab">${l}</span><b data-r="${k}"></b></div>`).join('')}</div>`;
      hd = T.refs(r.head); liveHead();
    }
    function liveHead() {
      const x = m(), q = x.q, c = T.change(x), ses = S.session.code;
      text(hd.last, T.px(x, q.last)); text(hd.chg, `${q.last >= x.pc ? '+' : ''}${T.px(x, q.last - x.pc)} (${T.pct(c)})`); hd.chg.className = 'lc ' + T.dir(c);
      text(hd.bid, T.px(x, q.bid)); text(hd.ask, T.px(x, q.ask)); text(hd.spr, x.pip ? ((q.ask - q.bid) / x.pip).toFixed(1) + ' pips' : T.px(x, q.ask - q.bid));
      text(hd.hl, `${T.px(x, q.lo)} – ${T.px(x, q.hi)}`); text(hd.vol, T.big(q.vol)); text(hd.vw, T.px(x, q.vwap)); text(hd.x, x.c === 'coin' ? T.pct((x.fund || 0) * 100, 3) : T.rvol(x).toFixed(2) + '×');
      const st = T.halted(x) ? ['w', `Halted ${T.span(x.halt - S.t)}`] : T.cls(x).always ? ['a', 'Open 24h'] : { open: ['a', 'Open'], pre: ['w', 'Pre-market'], post: ['i', 'After hours'], closed: ['', 'Closed'] }[ses];
      hd.st.className = 'chip ' + st[0]; text(hd.st, st[1]);
    }

    // ── charts ──────────────────────────────────────────────────
    const pane = () => W.panes[active];
    function drawTools() {
      const p = pane();
      r.tools.innerHTML = `<div class="seg">${Object.keys(T.TF).map((t) => `<button data-tf="${t}" class="${p.tf === t ? 'on' : ''}">${t}</button>`).join('')}</div>
        <select class="in" data-r="ctype">${T.CHART_TYPES.map(([k, l]) => `<option value="${k}" ${p.type === k ? 'selected' : ''}>${l}</option>`).join('')}</select>
        <button class="btn sm" data-r="inds">${fa('wave-square')}Indicators</button><span class="grow"></span>
        <button class="btn sm ${charts[active]?.auto === false ? '' : 'on'}" data-r="auto" title="Fit price axis">Auto</button>
        <div class="seg">${[[1, '1×1'], [2, '1×2'], [4, '2×2']].map(([n, l]) => `<button data-lay="${n}" class="${W.layout === n ? 'on' : ''}">${l}</button>`).join('')}</div>
        ${W.layout > 1 ? `<button class="btn sm ico ${W.syncSym ? 'on' : ''}" data-r="ss" title="Same symbol in every chart">${fa('link')}</button><button class="btn sm ico ${W.syncCross ? 'on' : ''}" data-r="sc" title="Sync crosshair">${fa('crosshairs')}</button>` : ''}`;
      const x = T.refs(r.tools);
      T.$$('[data-tf]', r.tools).forEach((b) => { b.onclick = () => setTf(b.dataset.tf); });
      T.$$('[data-lay]', r.tools).forEach((b) => { b.onclick = () => { W.layout = +b.dataset.lay; while (W.panes.length < W.layout) W.panes.push(newPane(W.syncSym ? S.focus : (current().symbols || [])[W.panes.length] || S.focus, ['5m', '15m', '1h', '1m'][W.panes.length])); active = Math.min(active, W.layout - 1); T.saveWorkspace(); buildCharts(); }; });
      x.ctype.onchange = () => { p.type = charts[active].type = x.ctype.value; charts[active].dirty(); T.saveWorkspace(); };
      x.inds.onclick = indicatorModal;
      x.auto.onclick = () => { const c = charts[active]; c.auto = !c.auto; c.dirty(); drawTools(); };
      if (x.ss) x.ss.onclick = () => { W.syncSym = !W.syncSym; if (W.syncSym) { W.panes.slice(0, W.layout).forEach((q) => { q.sym = S.focus; }); buildCharts(); } T.saveWorkspace(); drawTools(); };
      if (x.sc) x.sc.onclick = () => { W.syncCross = !W.syncCross; T.saveWorkspace(); drawTools(); };
    }
    function setTf(tf) { pane().tf = tf; T.saveWorkspace(); loadPane(active); drawTools(); }

    function indicatorModal() {
      const p = pane();
      T.modal({ title: 'Indicators', wide: true, body: '<div class="cols" style="grid-template-columns:1fr 1.5fr"><div data-r="all"></div><div data-r="mine" class="stack"></div></div>', setup: (x) => {
        const draw = () => {
          x.all.innerHTML = ['Overlays', 'Panes'].map((h, k) => `<div class="lab" style="padding:8px 0 4px">${h}</div>` + Object.entries(T.ind.DEF).filter(([, d]) => !!d.pane === !!k).map(([id, d]) => `<button class="nav" data-add="${id}">${fa('plus')}<span>${d.name}</span></button>`).join('')).join('');
          x.mine.innerHTML = p.inds.length ? p.inds.map((ind, i) => { const d = T.ind.DEF[ind.id]; return `<div class="brk"><div class="hd"><b>${d.name}</b><button class="btn sm ico danger" data-del="${i}">${fa('xmark')}</button></div><div class="three">${d.params.map((q) => `<label class="f"><span class="lab">${q.label}</span><input class="in" type="number" data-i="${i}" data-k="${q.k}" min="${q.min}" max="${q.max}" step="${q.step}" value="${ind.p[q.k]}"></label>`).join('')}<div class="f"><span class="lab">Colours</span><div class="bar">${ind.c.map((c, n) => `<input type="color" data-i="${i}" data-c="${n}" value="${c}" style="width:26px;height:26px;padding:0">`).join('')}</div></div></div></div>`; }).join('') : T.empty('wave-square', 'Add an indicator from the left');
        };
        const apply = () => { charts[active].inds = p.inds; charts[active].dirty(); T.saveWorkspace(); };
        x.all.onclick = (e) => { const b = e.target.closest('[data-add]'); if (!b) return; if (p.inds.length >= 12) return T.toast({ kind: 'warning', text: 'That is enough indicators for one chart.' }); p.inds.push(T.ind.create(b.dataset.add)); draw(); apply(); };
        x.mine.onclick = (e) => { const b = e.target.closest('[data-del]'); if (b) { p.inds.splice(+b.dataset.del, 1); draw(); apply(); } };
        x.mine.oninput = (e) => { const t = e.target, ind = p.inds[t.dataset.i]; if (t.dataset.k) { const q = T.ind.DEF[ind.id].params.find((z) => z.k === t.dataset.k), v = T.num(t.value); if (v == null || v < q.min || v > q.max) return; ind.p[t.dataset.k] = v; } else ind.c[t.dataset.c] = t.value; apply(); };
        draw();
      } });
    }

    function buildCharts() {
      charts.forEach((c) => c.destroy()); charts = []; active = Math.min(active, W.layout - 1);
      r.grid.className = 'grid' + (W.layout > 1 ? ' g' + W.layout : ''); r.grid.innerHTML = '';
      W.panes.slice(0, W.layout).forEach((p, i) => {
        const cell = r.grid.appendChild(T.el('<div class="cell"><div class="leg"></div></div>')), leg = cell.firstChild;
        const c = new T.Chart(cell, { type: p.type, inds: p.inds,
          onActive: () => activate(i), onAuto: () => i === active && drawTools(),
          onCross: (t, price) => { if (W.syncCross) charts.forEach((o) => { if (o !== c) o.mirror(t, o.m === c.m ? price : null); }); },
          onLegend: (k, prev, vals) => { const x = S.by[p.sym], ch = prev ? (k.c / prev.c - 1) * 100 : 0; html(leg, `<b>${p.sym} ${p.tf}</b><span>O ${T.px(x, k.o)}</span><span>H ${T.px(x, k.h)}</span><span>L ${T.px(x, k.l)}</span><span>C ${T.px(x, k.c)}</span><span class="${T.dir(ch)}">${T.pct(ch)}</span>` + vals.map((v) => `<span>${v.name} ${v.parts.map((q) => `<span style="color:${q.color}">${q.v == null ? '—' : T.px(x, q.v)}</span>`).join(' ')}</span>`).join('')); },
          onContext: (price, e) => priceMenu(S.by[p.sym], price, e),
          onTool: (t) => { tool = t; drawRail(); }, onSelect: (d) => i === active && drawBar(d), onText: (d) => editText(d) });
        charts.push(c);
      });
      T.$$('.cell', r.grid).forEach((el, i) => el.classList.toggle('act', i === active));
      T.api('watch', { symbols: [...new Set(W.panes.slice(0, W.layout).map((p) => p.sym))] });
      W.panes.slice(0, W.layout).forEach((_, i) => loadPane(i)); drawTools(); drawRail();
    }
    function activate(i) {
      if (i === active) return; active = i; T.$$('.cell', r.grid).forEach((el, k) => el.classList.toggle('act', k === i)); drawBar(null); drawTools();
      if (pane().sym !== S.focus) { S.focus = pane().sym; symbolChanged(); }
    }
    async function loadPane(i) {
      const p = W.panes[i], c = charts[i], id = ++loadId; c.want = id; T.loadDrawings(p.sym);
      const res = await T.api('candles', { symbol: p.sym, tf: p.tf }); if (c.want !== id || !charts.includes(c)) return;
      if (res.ok) c.setData(S.by[p.sym], p.tf, res.data); else T.toast({ kind: 'warning', text: res.err }); lines();
    }
    function setSymbol(sym) {
      if (sym === S.focus && pane().sym === sym) return; S.focus = sym;
      if (W.syncSym) W.panes.slice(0, W.layout).forEach((p) => { p.sym = sym; }); else pane().sym = sym; T.saveWorkspace();
      T.api('watch', { symbols: [...new Set(W.panes.slice(0, W.layout).map((p) => p.sym))] });
      W.panes.slice(0, W.layout).forEach((p, i) => { if (W.syncSym || i === active) { charts[i].draw2.select(null); loadPane(i); } }); symbolChanged();
    }
    function symbolChanged() { Object.values(rowRefs).forEach((x) => x.el.classList.toggle('on', x.el.dataset.sym === S.focus)); drawHead(); buildDom(); resetTicket(); drawTicket(); }

    // order, position and alert lines; draggable ones send the change on release
    function lines() {
      const a = T.account();
      charts.forEach((c) => {
        if (!c.m || c.lines.some((l) => l.moving)) return; const x = c.m, L = [];
        const p = T.position(x.s, a);
        if (p) { const v = T.profit(x, p.avg, T.mark(x), p.qty); L.push({ price: p.avg, solid: true, color: p.qty > 0 ? C.up : C.dn, fg: p.qty > 0 ? '#02110f' : '#fff', label: `${p.qty > 0 ? 'Long' : 'Short'} ${T.qty(Math.abs(p.qty))}  ${T.pnl(v)}` }); const q = T.liqPrice(x, p.qty, p.avg, a); if (q) L.push({ price: q, color: C.warn, label: 'Liquidation' }); }
        for (const o of a?.orders || []) {
          if (o.sym !== x.s) continue; const isStop = o.type === 'stop' || o.type === 'trail' || (o.type === 'stop_limit' && !o.triggered), left = T.qty(+(o.qty - o.filled).toFixed(6));
          const colour = o.role === 'tp' ? C.up : o.role === 'sl' ? C.dn : C.warn, price = isStop ? o.stop : o.limit; if (price == null) continue;
          L.push({ price, color: colour, fg: o.role === 'sl' ? '#fff' : undefined, label: `${o.role ? ROLE[o.role] : (o.side === 'buy' ? 'Buy ' : 'Sell ') + TYPE_NAME[o.type].toLowerCase()} ${left}`, drag: async (to, from) => { const res = await T.act('modify', { id: o.id, [isStop ? 'stop' : 'limit']: to }); if (!res.ok) { const k = c.lines.find((z) => z.price === to); if (k) k.price = from; lines(); } } });
          if (!o.role && (o.sl || o.tps)) { const edit = (patch) => T.act('modify', { id: o.id, ...patch }).then(lines); if (o.sl) L.push({ price: o.sl, color: C.dn, fg: '#fff', label: 'Stop loss (pending)', drag: (to) => edit({ sl: to }) }); (o.tps || []).forEach((t, k) => L.push({ price: t.price, color: C.up, label: `TP${k + 1} (pending)`, drag: (to) => edit({ tps: o.tps.map((z, n) => ({ price: n === k ? to : z.price, pct: z.pct * 100 })) }) })); }
        }
        for (const al of S.alerts) if (al.sym === x.s && al.kind === 'price') L.push({ price: al.value, color: '#58a6ff', label: `Alert ${al.cond}` });
        if (x.s === tk.sym && tk.bracket) { if (tk.sl) L.push({ price: tk.sl, color: C.dn, fg: '#fff', label: 'Stop loss (ticket)', drag: (to) => { tk.sl = to; drawTicket(); } }); tk.tps.forEach((t, k) => { if (t.price) L.push({ price: t.price, color: C.up, label: `TP${k + 1} (ticket)`, drag: (to) => { t.price = to; drawTicket(); } }); }); }
        if (x.s === tk.sym && tk.limit && (tk.type === 'limit' || tk.type === 'stop_limit')) L.push({ price: tk.limit, color: '#9ea5aa', label: 'Limit (ticket)', drag: (to) => { tk.limit = to; drawTicket(); } });
        if (x.s === tk.sym && tk.stop && (tk.type === 'stop' || tk.type === 'stop_limit')) L.push({ price: tk.stop, color: '#9ea5aa', label: 'Stop (ticket)', drag: (to) => { tk.stop = to; drawTicket(); } });
        c.lines = L; c.dirty();
      });
    }
    function priceMenu(x, price, e) {
      const above = price > x.q.last, p = T.px(x, price), use = (side, type, k) => { Object.assign(tk, { side, type, [k]: price }); drawTicket(); lines(); };
      T.menu([{ icon: 'arrow-down', label: `Buy limit ${p}`, run: () => use('buy', 'limit', 'limit') }, { icon: 'arrow-up', label: `Sell limit ${p}`, run: () => use('sell', 'limit', 'limit') }, { icon: 'bolt', label: `${above ? 'Buy' : 'Sell'} stop ${p}`, run: () => use(above ? 'buy' : 'sell', 'stop', 'stop') }, null,
        { icon: 'bell', label: `Alert ${above ? 'above' : 'below'} ${p}`, run: () => T.addAlert({ symbol: x.s, kind: 'price', cond: above ? 'above' : 'below', value: price }) }], e);
    }

    // ── drawing rail ────────────────────────────────────────────
    let tool = null; const pick = W.toolPick = W.toolPick || {};
    function drawRail() {
      const sym = pane().sym;
      r.rail.innerHTML = `<button data-t="" class="${tool ? '' : 'on'}" title="Cursor">${fa('arrow-pointer')}</button>` + T.TOOL_GROUPS.map((g, i) => { const k = g.includes(tool) ? tool : pick[i] || g[0]; return `<button data-t="${k}" data-g="${i}" class="${g.length > 1 ? 'more' : ''} ${g.includes(tool) ? 'on' : ''}" title="${T.TOOLS[k].name}${g.length > 1 ? ' (right-click for more)' : ''}">${fa(T.TOOLS[k].icon)}</button>`; }).join('')
        + `<hr><button data-a="magnet" class="${S.settings.magnet ? 'on' : ''}" title="Magnet: snap to candle prices">${fa('magnet')}</button><button data-a="lock" class="${S.lockDrawings ? 'on' : ''}" title="Lock drawings">${fa(S.lockDrawings ? 'lock' : 'lock-open')}</button><button data-a="hide" class="${S.hideDrawings ? 'on' : ''}" title="Hide drawings">${fa(S.hideDrawings ? 'eye-slash' : 'eye')}</button><button data-a="undo" title="Undo">${fa('rotate-left')}</button><button data-a="redo" title="Redo">${fa('rotate-right')}</button><button data-a="clear" title="Clear ${sym} drawings">${fa('trash')}</button>`;
    }
    const setTool = (t) => { tool = t || null; charts.forEach((c) => c.draw2.setTool(tool)); drawRail(); };
    r.rail.onclick = async (e) => {
      const b = e.target.closest('button'); if (!b) return; T.sound('tick');
      if (b.dataset.t !== undefined) return setTool(tool === b.dataset.t ? null : b.dataset.t);
      const sym = pane().sym, a = b.dataset.a;
      if (a === 'magnet') T.setSettings({ magnet: !S.settings.magnet }); if (a === 'lock') S.lockDrawings = !S.lockDrawings; if (a === 'hide') S.hideDrawings = !S.hideDrawings;
      if (a === 'undo' || a === 'redo') T.undoDrawing(sym, a === 'redo');
      if (a === 'clear' && (S.drawings[sym] || []).length && (await T.confirm({ title: `Clear drawings on ${sym}?`, text: 'Locked drawings stay. You can undo this.', ok: 'Clear', kind: 'danger' }))) T.clearDrawings(sym);
      charts.forEach((c) => c.dirty()); drawRail();
    };
    r.rail.oncontextmenu = (e) => { e.preventDefault(); const b = e.target.closest('[data-g]'); if (!b) return; T.menu(T.TOOL_GROUPS[b.dataset.g].map((k) => ({ icon: T.TOOLS[k].icon, label: T.TOOLS[k].name, on: k === tool, run: () => { pick[b.dataset.g] = k; T.saveWorkspace(); setTool(k); } })), e); };
    const editText = (d) => T.modal({ title: 'Text callout', ok: 'Save', body: `<label class="f"><span class="lab">Text</span><input class="in" data-r="t" maxlength="80" value="${esc(d.txt || '')}"></label>`, run: (x) => { charts[active].draw2.edit({ txt: x.t.value.trim() || 'Text' }); return true; } });
    function drawBar(d) {
      T.$('.dbar', r.grid)?.remove(); if (!d) return; const c = charts[active], def = T.TOOLS[d.k], side = def.side;
      const bar = T.el(`<div class="dbar">${side ? `<label class="lab">Risk $</label><input class="in" style="width:70px" data-r="risk" value="${S.settings.riskCash}"><button class="btn sm primary" data-r="send">${fa('paper-plane')}Send order</button>` : T.DRAW_COLORS.map((k) => `<button class="sw2 ${d.c === k ? 'on' : ''}" data-c="${k}" style="background:${k}"></button>`).join('')}
        ${def.levels ? `<input class="in" data-r="lv" title="Ratio levels" value="${(d.lv || def.levels).join(', ')}">` : ''}${d.k === 'text' ? `<button class="btn sm ico" data-r="txt">${fa('pen')}</button>` : ''}
        <button class="btn sm ico ${d.lock ? 'on' : ''}" data-r="lk" title="Lock">${fa('lock')}</button><button class="btn sm ico danger" data-r="rm" title="Delete">${fa('trash')}</button></div>`);
      T.$$('.cell', r.grid)[active].appendChild(bar); const x = T.refs(bar);
      bar.onclick = (e) => { const k = e.target.closest('[data-c]'); if (k) { c.draw2.edit({ c: k.dataset.c }); drawBar(c.draw2.selected()); } };
      if (x.lv) x.lv.onchange = () => { const v = x.lv.value.split(',').map(Number).filter((n) => Number.isFinite(n) && Math.abs(n) < 20).slice(0, 14); if (v.length) c.draw2.edit({ lv: v }); };
      if (x.txt) x.txt.onclick = () => editText(d);
      x.lk.onclick = () => { c.draw2.edit({ lock: !d.lock }); drawBar(c.draw2.selected()); }; x.rm.onclick = () => { c.draw2.remove(); if (!c.draw2.selected()) drawBar(null); };
      if (x.risk) x.risk.oninput = () => { const v = T.num(x.risk.value); if (v > 0) { T.setSettings({ riskCash: v }); c.dirty(); } };
      if (x.send) x.send.onclick = () => { const p = T.positionPlan(c.m, d), mk = p.side === 'buy' ? c.m.q.ask : c.m.q.bid, limitSide = p.side === 'buy' ? p.entry <= mk : p.entry >= mk;
        Object.assign(tk, { sym: c.m.s, side: p.side, type: limitSide ? 'limit' : 'stop', limit: limitSide ? p.entry : null, stop: limitSide ? null : p.entry, qty: p.qty, bracket: true, sl: p.stop, tps: [{ price: p.target, pct: 100 }] }); drawTicket(); lines(); T.sound('tick'); T.toast({ text: `Ticket filled: ${T.qty(p.qty)} ${c.m.s} for ${T.usd(p.risk)} risk.` }); };
    }

    // ── depth & tape ────────────────────────────────────────────
    let lv = { a: [], b: [] }, spread;
    function buildDom() {
      const row = (k) => `<div class="lv ${k}"><b></b><span></span></div>`;
      r.dom.innerHTML = row('a').repeat(15) + '<div class="sprd"><span>Spread</span><b></b></div>' + row('b').repeat(15);
      lv = { a: T.$$('.lv.a', r.dom).reverse(), b: T.$$('.lv.b', r.dom) }; spread = T.$('.sprd b', r.dom); text(r.ex, m().ex); r.tape.innerHTML = ''; (S.prints[S.focus] || []).slice().reverse().forEach(print); liveDom();
    }
    function liveDom() {
      const b = S.books[S.focus], x = m(); text(spread, T.px(x, x.q.ask - x.q.bid)); if (!b) return;
      const mine = new Set((T.account()?.orders || []).filter((o) => o.sym === S.focus && o.limit && (o.type === 'limit' || o.triggered)).map((o) => T.raw(x, o.limit)));
      const max = Math.max(...b.a.map((l) => l[1]), ...b.b.map((l) => l[1]), 1e-9);
      for (const k of ['a', 'b']) lv[k].forEach((el, i) => { const l = b[k][i]; if (!l) return; el.dataset.p = l[0]; text(el.children[0], T.px(x, l[0])); text(el.children[1], T.big(l[1])); el.style.setProperty('--w', ((l[1] / max) * 100).toFixed(0) + '%'); el.classList.toggle('me', mine.has(T.raw(x, l[0]))); });
    }
    r.dom.onclick = (e) => { const el = e.target.closest('.lv'); if (!el?.dataset.p) return; Object.assign(tk, { side: el.classList.contains('a') ? 'sell' : 'buy', type: 'limit', limit: +el.dataset.p }); drawTicket(); lines(); };
    function print(p, me) { const x = m(), el = document.createElement('div'); el.className = `pr ${p.up ? 'l' : 'h'} ${p.blk ? 'blk' : ''} ${me === true ? 'me' : ''}`; el.innerHTML = `<span>${me === true ? 'You' : T.time(p.t, true)}</span><b>${T.px(x, p.p)}</b><em style="font-style:normal">${T.big(p.q)}</em>`; r.tape.prepend(el); while (r.tape.childElementCount > 42) r.tape.lastChild.remove(); }

    // ── ticket ──────────────────────────────────────────────────
    let t = {};
    function resetTicket() { const x = m(); if (tk.sym === x.s) return; Object.assign(tk, { sym: x.s, qty: null, limit: null, stop: null, trail: null, bracket: false, sl: null, tps: [] }); }
    const reference = () => { const q = m().q; return tk.type === 'limit' || tk.type === 'stop_limit' ? tk.limit : tk.type === 'stop' ? tk.stop : tk.side === 'buy' ? q.ask : q.bid; };
    function defaultQty(x) { return T.qtyFloor(x, Math.max(x.step, Math.min(5000, (T.metrics()?.available || 5000) * 0.1) * (T.account() ? T.leverage(T.account(), x) : 1) / T.notional(x, 1, x.q.last))); }
    function seed() {
      const x = m(), q = x.q, buy = tk.side === 'buy'; if (tk.qty == null) tk.qty = defaultQty(x) || x.step;
      if ((tk.type === 'limit' || tk.type === 'stop_limit') && !tk.limit) tk.limit = buy ? q.bid : q.ask;
      if ((tk.type === 'stop' || tk.type === 'stop_limit') && !tk.stop) { tk.stop = T.round(x, q.last * (buy ? 1.003 : 0.997)); if (tk.type === 'stop_limit') tk.limit = T.round(x, tk.stop * (buy ? 1.0005 : 0.9995)); }
      if (tk.type === 'trail' && !tk.trail) tk.trail = tk.trailMode === '$' ? T.round(x, Math.max(x.tick, q.last * 0.004)) : 0.5;
    }
    function drawTicket() {
      seed(); const x = m(), a = T.account(), step = (k, v, w) => `<div class="step"><button data-st="${k}:-1">${fa('minus')}</button><input data-k="${k}" value="${v ?? ''}" ${w || ''}><button data-st="${k}:1">${fa('plus')}</button></div>`;
      const price = (k, l) => `<label class="f"><span class="lab">${l}</span>${step(k, T.raw(x, tk[k]))}</label>`;
      text(r.tkAcct, a ? T.kindName(a) : 'No account');
      r.ticket.innerHTML = `<div class="seg big"><button data-side="buy" class="${tk.side === 'buy' ? 'on' : ''}">Buy</button><button data-side="sell" class="s ${tk.side === 'sell' ? 'on' : ''}">Sell</button></div>
        <div class="two"><label class="f"><span class="lab">Order type</span><select class="in" data-k="type">${TYPES.map(([k, l]) => `<option value="${k}" ${tk.type === k ? 'selected' : ''}>${l}</option>`).join('')}</select></label>
          <label class="f"><span class="lab">Time in force</span><select class="in" data-k="tif">${[['day', 'Day'], ['gtc', 'GTC'], ['ioc', 'IOC'], ['fok', 'FOK']].map(([k, l]) => `<option value="${k}" ${tk.tif === k ? 'selected' : ''}>${l}</option>`).join('')}</select></label></div>
        <label class="f"><span class="lab">Quantity <em data-r="qn" style="font-style:normal;letter-spacing:0;text-transform:none"></em></span>${step('qty', tk.qty)}</label>
        <div class="quick">${[10, 25, 50, 100].map((p) => `<button class="btn sm" data-pct="${p}">${p}%</button>`).join('')}</div>
        ${tk.type === 'limit' ? price('limit', 'Limit price') : tk.type === 'stop' ? price('stop', 'Stop price') : tk.type === 'stop_limit' ? `<div class="two">${price('stop', 'Stop')}${price('limit', 'Limit')}</div>` : tk.type === 'trail' ? `<div class="two"><label class="f"><span class="lab">Trail by</span>${step('trail', tk.trail)}</label><div class="f"><span class="lab">Unit</span><div class="seg big"><button data-tm="$" class="${tk.trailMode === '$' ? 'on' : ''}">$</button><button data-tm="%" class="${tk.trailMode === '%' ? 'on' : ''}">%</button></div></div></div>` : ''}
        <div class="brk"><div class="hd"><span class="lab">Bracket exits</span><button class="sw ${tk.bracket ? 'on' : ''}" data-r="bsw"><i></i></button></div>
          ${tk.bracket ? `<label class="f"><span class="lab">Stop loss</span>${step('sl', T.raw(x, tk.sl))}</label><div class="f"><span class="lab">Targets <button class="up" data-r="addTp" ${tk.tps.length >= S.cfg.maxTargets ? 'style="visibility:hidden"' : ''}>${fa('plus')}</button></span>${tk.tps.map((q, i) => `<div class="tp"><input class="in" data-tp="${i}" value="${T.raw(x, q.price)}"><input class="in" data-tpq="${i}" value="${q.pct}%"><button class="mut" data-tprm="${i}">${fa('xmark')}</button></div>`).join('')}</div>` : ''}</div>
        <div class="sum" data-r="sum"></div><div class="err" data-r="err"></div>
        <button class="btn wide ${tk.side === 'buy' ? 'primary' : 'sell'}" data-r="go"></button>
        <div class="quick" style="grid-template-columns:1fr 1fr"><button class="btn sm" data-q="joinBid">Join bid</button><button class="btn sm" data-q="joinAsk">Join ask</button></div>
        <div class="quick"><button class="btn sm" data-q="s25" title="Scale out a quarter">-25%</button><button class="btn sm" data-q="s50" title="Scale out half">-50%</button><button class="btn sm" data-q="rev" title="Reverse position">Rev</button><button class="btn sm" data-q="flat" title="Close ${x.s}">Flat</button></div>
        <button class="btn sm danger wide" data-q="panic">${fa('triangle-exclamation')}Flatten all / cancel all</button>`;
      t = T.refs(r.ticket); liveTicket();
    }
    function review() {
      const x = m(), a = T.account(), ref = reference(), qty = T.qtyFloor(x, tk.qty || 0), sign = tk.side === 'buy' ? 1 : -1; if (!a) return { err: 'Open an account first' };
      const pos = T.position(x.s, a)?.qty || 0, reduces = pos * sign < 0 && qty <= Math.abs(pos) + 1e-9, mt = T.metrics(a), out = { qty, ref, reduces };
      const book = S.books[x.s]; let avg = ref;
      if (tk.type === 'market' && book && qty) { let left = qty, cost = 0; for (const [p, z] of book[tk.side === 'buy' ? 'a' : 'b']) { const k = Math.min(left, z); cost += k * p; left -= k; if (left <= 0) break; } avg = left < qty ? cost / (qty - left) : ref; out.thin = left > 0; }
      out.avg = avg; out.slip = ref ? T.notional(x, qty, ref) * Math.abs(avg / ref - 1) : 0; out.notional = ref ? T.notional(x, qty, ref) : 0; out.fee = ref ? T.fee(x, qty, ref, tk.type === 'limit' && !(sign > 0 ? ref >= x.q.ask : ref <= x.q.bid)) : 0;
      const opens = reduces ? 0 : pos * sign < 0 ? qty - Math.abs(pos) : qty; out.margin = ref ? T.notional(x, opens, ref) / T.leverage(a, x) : 0;
      if (!reduces && ref) out.liq = T.liqPrice(x, pos * sign >= 0 ? pos + sign * qty : sign * opens, pos * sign > 0 ? (Math.abs(pos) * T.position(x.s, a).avg + qty * ref) / (Math.abs(pos) + qty) : ref, a, out.fee);
      if (tk.bracket && tk.sl && ref) { out.risk = Math.abs(T.profit(x, ref, tk.sl, qty)); const sum = tk.tps.reduce((s, q) => s + q.pct, 0) || 1; out.reward = tk.tps.reduce((s, q) => s + (q.price ? T.profit(x, ref, q.price, sign * qty) * (q.pct / sum) : 0), 0); }
      out.err = qty <= 0 ? 'Enter a quantity' : !ref ? 'Enter a price' : tk.type === 'market' ? T.trading(x) : null;
      if (!out.err && a.locked && !reduces) out.err = 'Daily loss limit reached. Entries unlock next session';
      if (!out.err && a.kind === 'cash' && (!S.cfg.accounts.cash.classes[x.c] || (!reduces && pos + sign * qty < 0))) out.err = 'This needs a margin account';
      if (!out.err && !reduces && out.margin + Math.max(0, out.fee) > mt.available + (pos * sign < 0 ? T.notional(x, pos, ref) / T.leverage(a, x) : 0)) out.err = 'Insufficient buying power';
      return out;
    }
    function liveTicket() {
      if (!t.go) return; const x = m(), v = review(), a = T.account();
      text(t.qn, v.notional ? T.usd(v.notional, 0) : '');
      html(t.sum, `<div><span>${tk.type === 'market' ? 'Est. fill' : 'Price'}</span><b>${T.px(x, v.avg)}</b></div>${tk.type === 'market' ? `<div><span>Est. slippage</span><b>${T.usd(v.slip)}${v.thin ? ' +' : ''}</b></div>` : ''}<div><span>${a?.kind === 'cash' ? 'Cost' : 'Margin'}</span><b>${T.usd(v.margin)}</b></div><div><span>${v.fee < 0 ? 'Maker rebate' : 'Fee'}</span><b>${T.usd(Math.abs(v.fee || 0))}</b></div><div><span>Buying power</span><b>${T.usd(T.metrics(a)?.available)}</b></div>${v.liq ? `<div><span>Liquidation</span><b>${T.px(x, v.liq)}</b></div>` : ''}${v.risk ? `<div><span>Risk / reward</span><b><span class="dn">${T.usd(v.risk)}</span> / <span class="up">${T.usd(v.reward)}</span></b></div><div><span>R:R</span><b>${(v.reward / v.risk).toFixed(2)}</b></div>` : ''}`);
      text(t.err, v.err || ''); t.go.disabled = !!v.err;
      text(t.go, `${tk.side === 'buy' ? 'Buy' : 'Sell'} ${v.qty ? T.qty(v.qty) : ''} ${x.s}`);
    }
    const payload = () => ({ symbol: tk.sym, side: tk.side, type: tk.type, qty: T.qtyFloor(m(), tk.qty), limit: /limit/.test(tk.type) ? tk.limit : null, stop: /stop/.test(tk.type) ? tk.stop : null, trail: tk.type === 'trail' && tk.trailMode === '$' ? tk.trail : null, trailPct: tk.type === 'trail' && tk.trailMode === '%' ? tk.trail : null, tif: tk.tif, sl: tk.bracket ? tk.sl : null, tps: tk.bracket ? tk.tps.filter((q) => q.price).map((q) => ({ price: q.price, pct: q.pct })) : [] });
    async function submit() { const v = review(); if (v.err) return; t.go.disabled = true; const res = await T.placeOrder(payload()); if (res?.ok) { tk.bracket = false; tk.sl = null; tk.tps = []; drawTicket(); lines(); } else liveTicket(); }
    const quick = (extra) => T.placeOrder({ symbol: S.focus, qty: T.qtyFloor(m(), tk.qty || 0), tif: 'day', ...extra });
    const ACT = { buyAsk: () => quick({ side: 'buy', type: 'market' }), sellBid: () => quick({ side: 'sell', type: 'market' }), joinBid: () => quick({ side: 'buy', type: 'limit', join: true }), joinAsk: () => quick({ side: 'sell', type: 'limit', join: true }),
      reverse: () => T.act('reverse', { symbol: S.focus }), scale25: () => T.closePosition(S.focus, 0.25), scale50: () => T.closePosition(S.focus, 0.5), cancelAll: () => T.act('cancelAll', { symbol: S.focus, keepExits: true }), panic: T.panic };
    r.ticket.onclick = (e) => {
      const b = e.target.closest('button'); if (!b) return; const d = b.dataset, x = m();
      if (d.side) { tk.side = d.side; tk.limit = tk.stop = tk.sl = null; tk.tps = []; tk.bracket = false; drawTicket(); return lines(); }
      if (d.st) { const [k, s] = d.st.split(':'); if (k === 'qty') tk.qty = Math.max(x.step, +((tk.qty || 0) + s * x.step * (x.step < 1 ? 100 : 1)).toFixed(6)); else if (k === 'trail') tk.trail = +Math.max(0.01, tk.trail + s * (tk.trailMode === '$' ? x.tick * 5 : 0.1)).toFixed(6); else tk[k] = T.round(x, (tk[k] || x.q.last) + s * x.tick); drawTicket(); return lines(); }
      if (d.pct) { const a = T.account(), ref = reference() || x.q.last, p = T.position(x.s, a), sign = tk.side === 'buy' ? 1 : -1; const room = p && p.qty * sign < 0 ? Math.abs(p.qty) : ((T.metrics(a)?.available || 0) * 0.985 * (a ? T.leverage(a, x) : 1)) / T.notional(x, 1, ref); tk.qty = T.qtyFloor(x, room * (d.pct / 100)); return drawTicket(); }
      if (d.tm) { tk.trailMode = d.tm; tk.trail = null; return drawTicket(); }
      if (b === t.bsw) { tk.bracket = !tk.bracket; const ref = reference() || x.q.last, s = tk.side === 'buy' ? 1 : -1, w = Math.max(x.tick * 10, ref * 0.006); if (tk.bracket) { tk.sl = T.round(x, ref - s * w); tk.tps = [{ price: T.round(x, ref + s * w * 2), pct: 100 }]; } drawTicket(); return lines(); }
      if (b === t.addTp) { const s = tk.side === 'buy' ? 1 : -1, last = tk.tps[tk.tps.length - 1]?.price || reference(), n = tk.tps.length + 1; tk.tps.push({ price: T.round(x, last + s * Math.max(x.tick * 10, last * 0.005)), pct: 0 }); tk.tps.forEach((q, i) => { q.pct = n === 1 ? 100 : n === 2 ? 50 : [50, 30, 20][i]; }); drawTicket(); return lines(); }
      if (d.tprm) { tk.tps.splice(+d.tprm, 1); if (tk.tps.length === 1) tk.tps[0].pct = 100; drawTicket(); return lines(); }
      if (b === t.go) return submit();
      ({ joinBid: ACT.joinBid, joinAsk: ACT.joinAsk, s25: ACT.scale25, s50: ACT.scale50, rev: ACT.reverse, flat: () => T.act('flatten', { symbol: S.focus }), panic: T.panic })[d.q]?.();
    };
    r.ticket.oninput = (e) => { const d = e.target.dataset; if (d.tp !== undefined) tk.tps[d.tp].price = T.num(e.target.value); else if (d.tpq !== undefined) tk.tps[d.tpq].pct = T.num(e.target.value) || 0; else if (d.k === 'type' || d.k === 'tif') { tk[d.k] = e.target.value; if (d.k === 'type') { tk.limit = tk.stop = null; drawTicket(); } } else if (d.k) tk[d.k] = T.num(e.target.value); liveTicket(); lines(); };
    r.ticket.onkeydown = (e) => { if (e.key === 'Enter' && e.target.tagName === 'INPUT') submit(); };

    // ── blotter ─────────────────────────────────────────────────
    function drawBlot() {
      const a = T.account(), P = a?.positions || [], O = a?.orders || [];
      r.btabs.innerHTML = [['positions', 'Positions', P.length], ['orders', 'Working', O.length], ['fills', 'Fills', 0]].map(([k, l, n]) => `<button data-b="${k}" class="${blot === k ? 'on' : ''}">${l}${n ? `<em>${n}</em>` : ''}</button>`).join('');
      r.bacts.innerHTML = blot === 'positions' && P.length ? `<button class="btn sm danger" data-x="flat">Flatten all</button>` : blot === 'orders' && O.length ? `<button class="btn sm danger" data-x="cancel">Cancel all</button>` : '';
      cells = {};
      if (blot === 'positions') {
        r.blot.innerHTML = P.length ? `<table><thead><tr><th>Symbol</th><th>Side</th><th class="r">Size</th><th class="r">Entry</th><th class="r">Mark</th><th class="r">P&L</th><th class="r">Return</th><th class="r">Liq.</th><th></th></tr></thead><tbody>${P.map((p) => `<tr class="pick ${p.sym === S.focus ? 'on' : ''}" data-sym="${p.sym}"><td><b>${p.sym}</b></td><td class="${p.qty > 0 ? 'up' : 'dn'}">${p.qty > 0 ? 'Long' : 'Short'}</td><td class="r">${T.qty(Math.abs(p.qty))}</td><td class="r">${T.px(S.by[p.sym], p.avg)}</td><td class="r" data-c="m"></td><td class="r" data-c="p"></td><td class="r" data-c="q"></td><td class="r" data-c="l"></td><td><div class="acts"><button class="btn sm" data-prot="${p.sym}">Protect</button><button class="btn sm" data-half="${p.sym}">Half</button><button class="btn sm danger" data-close="${p.sym}">Close</button></div></td></tr>`).join('')}</tbody></table>` : T.empty('briefcase', 'No open positions');
        T.$$('tr[data-sym]', r.blot).forEach((el) => { cells[el.dataset.sym] = Object.fromEntries(T.$$('[data-c]', el).map((c) => [c.dataset.c, c])); }); liveBlot();
      } else if (blot === 'orders') {
        r.blot.innerHTML = O.length ? T.ordersTable(O, true) : T.empty('list', 'No working orders');
      } else if (!history) { r.blot.innerHTML = T.empty('clock', 'Loading fills'); T.api('history', { account: S.active }).then((res) => { history = res.ok ? res.data : { fills: [] }; if (blot === 'fills') drawBlot(); }); } else r.blot.innerHTML = T.fillsTable(T.rows(history.fills).slice(0, 80));
    }
    function liveBlot() { if (blot !== 'positions') return; const a = T.account(); for (const p of a?.positions || []) { const c = cells[p.sym], x = S.by[p.sym]; if (!c) continue; const k = T.mark(x), v = T.profit(x, p.avg, k, p.qty); text(c.m, T.px(x, k)); text(c.p, T.pnl(v)); c.p.className = 'r ' + T.dir(v); const q = (v / (T.notional(x, p.qty, p.avg) / T.leverage(a, x))) * 100; text(c.q, T.pct(q)); c.q.className = 'r ' + T.dir(v); text(c.l, T.px(x, T.liqPrice(x, p.qty, p.avg, a))); } }
    r.btabs.onclick = (e) => { const b = e.target.closest('[data-b]'); if (b) { blot = b.dataset.b; if (blot === 'fills') history = null; drawBlot(); } };
    r.bacts.onclick = (e) => { const b = e.target.closest('[data-x]'); if (b) b.dataset.x === 'flat' ? T.panic() : T.act('cancelAll'); };
    r.blot.onclick = (e) => { const b = e.target.closest('button'), d = b?.dataset || {}; if (d.prot) return T.protectModal(d.prot); if (d.half) return T.closePosition(d.half, 0.5); if (d.close) return T.act('flatten', { symbol: d.close }); if (d.cancel) return T.act('cancel', { id: +d.cancel }); const row = e.target.closest('tr[data-sym]'); if (row) setSymbol(row.dataset.sym); };

    // ── wiring ──────────────────────────────────────────────────
    resetTicket(); drawLists(); drawRows(); drawHead(); buildDom(); buildCharts(); drawTicket(); drawBlot();
    offs.push(T.on('drawings', () => charts.forEach((c) => c.dirty())));
    return {
      tick() { liveRows(); liveHead(); liveDom(); const np = S.newPrints?.[S.focus]; if (np) { np.slice().reverse().forEach((p) => print({ p: p[0], q: p[1], up: p[2] === 1, blk: p[3] === 1, t: S.t })); } S.newPrints = {}; charts.forEach((c) => c.update(S.t)); lines(); liveTicket(); liveBlot(); },
      account() { drawBlot(); liveTicket(); lines(); liveDom(); if (T.$('.ph .chip.a', root)) text(r.tkAcct, T.account() ? T.kindName(T.account()) : 'No account'); },
      fill(f) { history = null; if (f.sym === S.focus) print({ p: f.price, q: f.qty, up: f.side === 'buy', t: f.time }, true); if (blot === 'fills') drawBlot(); },
      alerts() { drawRows(); lines(); }, halt() { drawRows(); liveHead(); },
      keys: () => { const k = S.cfg.keys, n = (v) => v.replace('shift+', '⇧').toUpperCase(); return [[n(k.buyAsk), 'Buy'], [n(k.sellBid), 'Sell'], [n(k.reverse), 'Reverse'], [n(k.scale50), 'Half'], [n(k.panic), 'Flatten all'], ...(S.device === 'laptop' ? [[n(k.fullscreen), 'Fullscreen']] : [])]; },
      key(e) {
        if ((e.ctrlKey || e.metaKey) && /^[zy]$/i.test(e.key)) { T.undoDrawing(pane().sym, /y/i.test(e.key) || e.shiftKey); return true; }
        if (e.key === 'Delete') { charts[active].draw2.remove(); drawBar(charts[active].draw2.selected()); return true; }
        if (e.key === 'ArrowUp' || e.key === 'ArrowDown') { const l = Object.keys(rowRefs), i = l.indexOf(S.focus); if (l.length) setSymbol(l[(i + (e.key === 'ArrowDown' ? 1 : -1) + l.length) % l.length]); return true; }
        if (!S.settings.hotkeys) return false; const combo = (e.shiftKey ? 'shift+' : '') + e.key.toLowerCase(), hit = Object.keys(ACT).find((k) => S.cfg.keys[k] === combo); if (hit) { ACT[hit](); return true; } return false;
      },
      escape() { if (tool || charts[active].draw2.live) { setTool(null); return true; } return false; },
      destroy() { offs.forEach((f) => f()); charts.forEach((c) => c.destroy()); T.api('watch', { symbols: [] }); },
    };
  } };

  // ── tables shared with other pages ────────────────────────────
  T.rows = (v) => (Array.isArray(v) ? v : Object.values(v || {}));
  T.ordersTable = (list, live) => `<table><thead><tr><th>Time</th><th>Symbol</th><th>Side</th><th>Type</th><th class="r">Filled</th><th class="r">Price</th><th>TIF</th>${live ? '<th></th>' : '<th class="r">Avg fill</th><th>Status</th><th>Note</th>'}</tr></thead><tbody>${list.map((o) => { const x = S.by[o.sym]; if (!x) return ''; const st = { filled: 'a', rejected: 'w', expired: '', cancelled: '' }[o.status] || '';
    return `<tr class="pick" data-sym="${o.sym}"><td>${live ? '' : T.date(o.created) + ' '}${T.time(o.created, true)}</td><td><b>${o.sym}</b></td><td class="${o.side === 'buy' ? 'up' : 'dn'}">${o.side === 'buy' ? 'Buy' : 'Sell'}</td><td>${T.typeName(o)}${o.sl || o.tps ? ' <span class="chip">Bracket</span>' : ''}</td><td class="r">${T.qty(o.filled)} / ${T.qty(o.qty)}</td><td class="r">${o.type === 'market' ? 'Market' : T.px(x, o.stop && !o.triggered ? o.stop : o.limit || o.stop)}</td><td>${(o.tif || '').toUpperCase()}</td>${live ? `<td><div class="acts"><button class="btn sm ico danger" data-cancel="${o.id}">${fa('xmark')}</button></div></td>` : `<td class="r"><b>${o.filled ? T.px(x, o.avgFill) : '—'}</b></td><td><span class="chip ${st} caps">${o.status}</span></td><td class="mut">${esc(o.reason)}</td>`}</tr>`; }).join('')}</tbody></table>`;
  T.fillsTable = (list) => (list.length ? `<table><thead><tr><th>Time</th><th>Symbol</th><th>Side</th><th class="r">Size</th><th class="r">Price</th><th class="r">Fee</th><th class="r">Realized</th><th></th></tr></thead><tbody>${list.map((f) => { const x = S.by[f.sym]; return x ? `<tr><td>${T.date(f.time)} ${T.time(f.time, true)}</td><td><b>${f.sym}</b></td><td class="${f.side === 'buy' ? 'up' : 'dn'}">${f.side === 'buy' ? 'Buy' : 'Sell'}</td><td class="r">${T.qty(f.qty)}</td><td class="r"><b>${T.px(x, f.price)}</b></td><td class="r">${T.usd(f.fee)}</td><td class="r ${T.dir(f.realized)}">${f.realized ? T.pnl(f.realized) : '—'}</td><td>${f.maker ? '<span class="chip a">Maker</span>' : ''}</td></tr>` : ''; }).join('')}</tbody></table>` : T.empty('receipt', 'No fills yet'));
})();
