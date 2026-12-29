/* Every page except the terminal. */
(() => {
  const S = T.state, { $, $$, esc, fa, text, html } = T, C = T.chartColors;
  const stat = (id, label, sub = '') => `<div class="stat"><span class="lab">${label}</span><b data-r="${id}">—</b><small data-r="${id}_s">${sub}</small></div>`;
  const panel = (title, body, extra = '', cls = '') => `<section class="panel ${cls}"><div class="ph"><h2 class="grow">${title}</h2>${extra}</div>${body}</section>`;
  const seg = (attr, items, on) => `<div class="seg">${items.map(([k, l]) => `<button data-${attr}="${k}" class="${k === on ? 'on' : ''}">${l}</button>`).join('')}</div>`;
  const symbols = (sel) => Object.entries(S.cfg.classes).map(([k, c]) => `<optgroup label="${c.label}">${S.list.filter((m) => m.c === k).map((m) => `<option value="${m.s}" ${m.s === sel ? 'selected' : ''}>${m.s} · ${esc(m.n)}</option>`).join('')}</optgroup>`).join('');
  const trade = (sym) => { S.focus = sym; T.go('terminal', true); };
  const setVal = (r, id, value, dir, sub) => { text(r[id], value); if (r[id]) r[id].className = dir === undefined ? '' : T.dir(dir); if (sub !== undefined) text(r[id + '_s'], sub); };

  // ── sign-up & sign-in ─────────────────────────────────────────
  const pinInput = (ref, label, hint = '') => `<label class="f"><span class="lab">${label}</span><input class="in pin" data-r="${ref}" type="password" inputmode="numeric" autocomplete="off" maxlength="${S.cfg.account.pinMax}" placeholder="${hint}"></label>`;
  const digitsOnly = (root) => root.addEventListener('input', (e) => { if (e.target.classList.contains('pin')) e.target.value = e.target.value.replace(/\D/g, ''); });
  const pinLengths = () => `${S.cfg.account.pinMin} to ${S.cfg.account.pinMax} digits`;

  T.pages.signup = { title: 'Create your account', icon: 'user', mount(root) {
    let kind = 'paper', agree = false; const cfg = S.cfg, lev = Math.max(...Object.values(cfg.classes).map((c) => c.leverage));
    const kinds = [['paper', 'Paper', `${T.usd(cfg.accounts.paper.startingBalance, 0)} of simulated money to practise with.`], ['cash', 'Cash', 'Your own money, no leverage. Sales settle the next in-game day.'], ['margin', 'Margin', `Your own money with up to ${lev}× leverage, shorting, futures and FX.`]];
    root.innerHTML = `<div class="gt"><span class="av">${fa('user-plus')}</span><h1>Create your trading account</h1><p class="hint">You need an account before you can trade.</p></div>
      <label class="f"><span class="lab">Username</span><input class="in" data-r="n" maxlength="${cfg.account.nameMax}" placeholder="Letters, numbers, dots, dashes" autocomplete="off"></label>
      <div class="two">${pinInput('p', 'PIN', pinLengths())}${pinInput('q', 'Repeat PIN')}</div>
      <div class="f"><span class="lab">Start with</span><div class="pick3">${kinds.map(([k, l, d]) => `<button class="card ${k === kind ? 'on' : ''}" data-k="${k}" ${k !== 'paper' && !cfg.funded ? 'disabled style="opacity:.35"' : ''}><b>${l}</b><span>${d}</span></button>`).join('')}</div></div>
      <div class="opt" style="border:0;padding:0"><span class="hint">I understand that trading can lose money, and faster with leverage.</span><button class="sw" data-r="ag" aria-label="Accept the risk notice"><i></i></button></div>
      <p class="err" data-r="err"></p><button class="btn primary wide" data-r="go">Create account</button>`;
    const r = T.refs(root); digitsOnly(root);
    async function submit() {
      const problem = r.n.value.trim().length < cfg.account.nameMin ? `Use at least ${cfg.account.nameMin} characters for your username` : r.p.value.length < cfg.account.pinMin ? `Use a PIN of ${pinLengths()}` : r.p.value !== r.q.value ? 'The two PINs are different' : !agree ? 'Accept the risk notice first' : '';
      text(r.err, problem); if (problem) return T.sound('reject');
      r.go.disabled = true; const res = await T.api('signUp', { name: r.n.value.trim(), pin: r.p.value, kind, terms: agree }); r.go.disabled = false;
      if (!res.ok) { T.sound('reject'); return text(r.err, res.err); }
      T.enter(res.data); T.sound('unlock'); T.toast({ kind: 'success', title: 'Account created', text: `Welcome, ${S.profile.name}. Your PIN signs you in next time.` });
    }
    root.onclick = (e) => {
      const k = e.target.closest('[data-k]'); if (k) { kind = k.dataset.k; $$('[data-k]', root).forEach((b) => b.classList.toggle('on', b === k)); }
      if (e.target.closest('[data-r=ag]')) { agree = !agree; r.ag.classList.toggle('on', agree); T.sound('tick'); }
      if (e.target.closest('[data-r=go]')) submit();
    };
    root.onkeydown = (e) => { if (e.key === 'Enter' && e.target.tagName === 'INPUT') submit(); };
    setTimeout(() => r.n?.focus(), 50); return {};
  } };

  T.pages.signin = { title: 'Sign in', icon: 'lock', mount(root) {
    const fresh = S.gate.newPin, name = S.gate.name;
    root.innerHTML = `<div class="gt"><span class="av">${esc(name.slice(0, 2).toUpperCase())}</span><h1>${esc(name)}</h1><p class="hint">${fresh ? `Choose a new PIN of ${pinLengths()}` : 'Enter your PIN to start trading'}</p></div>
      ${pinInput('p', fresh ? 'New PIN' : 'PIN')}${fresh ? pinInput('q', 'Repeat PIN') : ''}<p class="err" data-r="err"></p><button class="btn primary wide" data-r="go">${fresh ? 'Save and sign in' : 'Sign in'}</button>`;
    const r = T.refs(root); digitsOnly(root);
    async function submit() {
      if (r.go.disabled || !r.p.value) return; if (fresh && r.p.value !== r.q.value) { T.sound('reject'); return text(r.err, 'The two PINs are different'); }
      r.go.disabled = true; const res = await T.api('signIn', { pin: r.p.value }); r.go.disabled = false;
      if (res.ok) { T.enter(res.data); return T.sound('unlock'); }
      T.sound('reject'); text(r.err, res.err); r.p.value = ''; if (r.q) r.q.value = ''; r.p.focus();
    }
    r.go.onclick = submit; root.onkeydown = (e) => { if (e.key === 'Enter') submit(); };
    setTimeout(() => r.p?.focus(), 50); return {};
  } };

  const changePin = () => T.modal({ title: 'Change your PIN', ok: 'Save PIN', body: `${pinInput('old', 'Current PIN')}<div class="two">${pinInput('p', 'New PIN', pinLengths())}${pinInput('q', 'Repeat new PIN')}</div><p class="err" data-r="err"></p>`, setup: (r, m) => digitsOnly(m),
    run: async (r) => {
      if (r.p.value !== r.q.value) { text(r.err, 'The two PINs are different'); return false; }
      const res = await T.api('changePin', { old: r.old.value, new: r.p.value }); if (!res.ok) { T.sound('reject'); text(r.err, res.err); return false; }
      T.toast({ kind: 'success', text: 'PIN changed.' }); return true;
    } });

  // ── portfolio ─────────────────────────────────────────────────
  T.pages.portfolio = { title: 'Portfolio', icon: 'briefcase', group: 'Trade', mount(root) {
    let tab = 'orders', history = null;
    root.innerHTML = `<div class="stats">${stat('eq', 'Equity')}${stat('av', 'Available')}${stat('mu', 'Margin used')}${stat('op', 'Open P&L')}${stat('rl', 'Realized, net of fees')}</div>
      <div class="cols" style="grid-template-rows:1fr 1.1fr">${panel('Open positions', '<div class="pb flush" data-r="pos"></div>', `<button class="btn sm danger" data-x="flat">${fa('triangle-exclamation')}Flatten all</button>`)}<section class="panel"><div class="ph"><div class="tabs grow" data-r="tabs"></div></div><div class="pb flush" data-r="list"></div></section></div>`;
    const r = T.refs(root); let cells = {};
    async function draw() {
      const a = T.account(); if (!a) return;
      r.pos.innerHTML = a.positions.length ? `<table><thead><tr><th>Symbol</th><th>Side</th><th class="r">Size</th><th class="r">Entry</th><th class="r">Mark</th><th class="r">Value</th><th class="r">P&L</th><th class="r">Liquidation</th><th>Open for</th><th></th></tr></thead><tbody>${a.positions.map((p) => `<tr data-sym="${p.sym}" class="pick"><td><b>${p.sym}</b> <span class="mut">${esc(S.by[p.sym].n)}</span></td><td class="${p.qty > 0 ? 'up' : 'dn'}">${p.qty > 0 ? 'Long' : 'Short'}</td><td class="r">${T.qty(Math.abs(p.qty))}</td><td class="r">${T.px(S.by[p.sym], p.avg)}</td><td class="r" data-c="m"></td><td class="r" data-c="v"></td><td class="r" data-c="p"></td><td class="r" data-c="l"></td><td data-c="t"></td><td><div class="acts"><button class="btn sm" data-prot="${p.sym}">Protect</button><button class="btn sm danger" data-close="${p.sym}">Close</button></div></td></tr>`).join('')}</tbody></table>` : T.empty('briefcase', 'No open positions');
      cells = {}; $$('tr[data-sym]', r.pos).forEach((e) => { cells[e.dataset.sym] = Object.fromEntries($$('[data-c]', e).map((c) => [c.dataset.c, c])); });
      r.tabs.innerHTML = [['orders', 'Working', a.orders.length], ['history', 'Order history'], ['fills', 'Fills'], ['ledger', 'Transfers & charges']].map(([k, l, n]) => `<button data-t="${k}" class="${k === tab ? 'on' : ''}">${l}${n ? `<em>${n}</em>` : ''}</button>`).join('');
      if (tab === 'orders') r.list.innerHTML = a.orders.length ? T.ordersTable(a.orders, true) : T.empty('list', 'No working orders');
      else { if (!history) { r.list.innerHTML = T.empty('clock', 'Loading'); const res = await T.api('history', { account: S.active }); history = res.ok ? res.data : {}; }
        const h = T.rows(history[tab === 'history' ? 'orders' : tab]);
        r.list.innerHTML = tab === 'history' ? (h.length ? T.ordersTable(h) : T.empty('list', 'No past orders')) : tab === 'fills' ? T.fillsTable(h) : h.length ? `<table><thead><tr><th>Time</th><th>Type</th><th>Detail</th><th class="r">Amount</th></tr></thead><tbody>${h.map((x) => `<tr><td>${T.date(x.time)} ${T.time(x.time)}</td><td class="caps"><b>${x.type}</b></td><td>${esc(x.note)}</td><td class="r ${T.dir(x.amount)}">${T.pnl(x.amount)}</td></tr>`).join('')}</tbody></table>` : T.empty('building-columns', 'No transfers or charges'); }
      live();
    }
    function live() {
      const a = T.account(), m = T.metrics(a); if (!m) return;
      setVal(r, 'eq', T.usd(m.equity), undefined, `Day ${T.pnl(m.day)}`); setVal(r, 'av', T.usd(m.available), undefined, `Withdrawable ${T.usd(m.withdrawable, 0)}`); setVal(r, 'mu', T.usd(m.used), undefined, `Exposure ${T.usd(m.gross, 0)}`); setVal(r, 'op', T.pnl(m.open), m.open, `${a.positions.length} positions`); setVal(r, 'rl', T.pnl(a.realized - a.fees), a.realized - a.fees, `Fees ${T.usd(a.fees)}`);
      for (const p of a.positions) { const c = cells[p.sym], x = S.by[p.sym]; if (!c) continue; const k = T.mark(x), v = T.profit(x, p.avg, k, p.qty); text(c.m, T.px(x, k)); text(c.v, T.usd(T.notional(x, p.qty, k))); text(c.p, T.pnl(v)); c.p.className = 'r ' + T.dir(v); text(c.l, T.px(x, T.liqPrice(x, p.qty, p.avg, a))); text(c.t, p.opened ? T.span(S.t - p.opened) : ''); }
    }
    root.onclick = (e) => { const d = e.target.closest('button')?.dataset || {}; if (d.x) return T.panic(); if (d.t) { tab = d.t; return draw(); } if (d.prot) return T.protectModal(d.prot); if (d.close) return T.act('flatten', { symbol: d.close }); if (d.cancel) return T.act('cancel', { id: +d.cancel }); const row = e.target.closest('tr[data-sym]'); if (row) trade(row.dataset.sym); };
    draw(); return { tick: live, account() { history = null; draw(); } };
  } };

  // ── scanner ───────────────────────────────────────────────────
  T.pages.scanner = { title: 'Scanner', icon: 'magnifying-glass-chart', group: 'Trade', mount(root) {
    const gap = (m) => (m.o / m.pc - 1) * 100, spreadBps = (m) => ((m.q.ask - m.q.bid) / m.q.last) * 1e4;
    const PRESET = { gainers: ['Top gainers', 'ch', -1], losers: ['Top losers', 'ch', 1], rvol: ['Relative volume', 'rv', -1], gap: ['Gap %', 'gap', -1], spread: ['High spread', 'sp', -1], blocks: ['Block prints', 'bl', -1], halts: ['Halts', 'ha', -1] };
    const COL = { s: ['Symbol', (m) => m.s], c: ['Class', (m) => S.cfg.classes[m.c].label], last: ['Last', (m) => m.q.last, 1], ch: ['Change', T.change, 1], gap: ['Gap', gap, 1], rv: ['RVOL', T.rvol, 1], vol: ['Volume', (m) => m.q.vol, 1], rg: ['Range', (m) => (m.q.hi / m.q.lo - 1) * 100, 1], sp: ['Spread', spreadBps, 1], bl: ['Blocks', (m) => m.blocks || 0, 1], ha: ['Status', (m) => (T.halted(m) ? 1 : 0)] };
    let preset = 'gainers', key = 'ch', dir = -1, cls = 'all', min = null, cells = {}, n = 0;
    root.innerHTML = `<div class="bar"><div class="seg" data-r="pre"></div><span class="grow"></span><label class="lab">Min price</label><input class="in" data-r="min" style="width:74px" placeholder="Any"><div data-r="cls"></div></div>${panel('Results', '<div class="pb flush" data-r="tb"></div>', '<span class="chip" data-r="n"></span>', 'grow')}`;
    const r = T.refs(root);
    function draw() {
      r.pre.innerHTML = Object.entries(PRESET).map(([k, p]) => `<button data-p="${k}" class="${k === preset ? 'on' : ''}">${p[0]}</button>`).join(''); r.cls.innerHTML = seg('c', [['all', 'All'], ...Object.entries(S.cfg.classes).map(([k, c]) => [k, c.label])], cls);
      let rows = S.list.filter((m) => (cls === 'all' || m.c === cls) && (min == null || m.q.last >= min)); if (preset === 'halts') rows = rows.filter(T.halted); if (preset === 'blocks') rows = rows.filter((m) => m.blocks);
      const f = COL[key][1]; rows.sort((a, b) => { const x = f(a), y = f(b); return (typeof x === 'string' ? x.localeCompare(y) : x - y) * dir; });
      r.tb.innerHTML = rows.length ? `<table><thead><tr>${Object.entries(COL).map(([k, c]) => `<th class="sort ${c[2] ? 'r' : ''} ${k === key ? 'on' : ''}" data-s="${k}">${c[0]}${k === key ? (dir < 0 ? ' ↓' : ' ↑') : ''}</th>`).join('')}<th>Trend</th></tr></thead><tbody>${rows.map((m) => `<tr class="pick" data-sym="${m.s}"><td><b>${m.s}</b> <span class="mut">${esc(m.n)}</span></td><td>${S.cfg.classes[m.c].label}</td>${['last', 'ch', 'gap', 'rv', 'vol', 'rg', 'sp', 'bl'].map((k) => `<td class="r" data-c="${k}"></td>`).join('')}<td data-c="ha"></td><td style="width:90px;height:26px;padding:3px 10px">${T.spark(m.spark).replace('<svg', '<svg style="width:80px;height:20px;display:block"')}</td></tr>`).join('')}</tbody></table>` : T.empty('magnifying-glass', preset === 'halts' ? 'Nothing is halted right now' : 'Nothing matches');
      text(r.n, rows.length + ' symbols'); cells = {}; $$('tr[data-sym]', r.tb).forEach((e) => { cells[e.dataset.sym] = Object.fromEntries($$('[data-c]', e).map((c) => [c.dataset.c, c])); }); live();
    }
    function live() { for (const s in cells) { const m = S.by[s], c = cells[s], ch = T.change(m), g = gap(m); text(c.last, T.px(m, m.q.last)); text(c.ch, T.pct(ch)); c.ch.className = 'r ' + T.dir(ch); text(c.gap, T.pct(g)); c.gap.className = 'r ' + T.dir(g); text(c.rv, T.rvol(m).toFixed(2) + '×'); text(c.vol, T.big(m.q.vol)); text(c.rg, ((m.q.hi / m.q.lo - 1) * 100).toFixed(2) + '%'); text(c.sp, spreadBps(m).toFixed(1) + ' bps'); text(c.bl, String(m.blocks || 0)); html(c.ha, T.halted(m) ? `<span class="chip w">Halted ${T.span(m.halt - S.t)}</span>` : T.trading(m) ? '<span class="chip">Closed</span>' : '<span class="chip a">Trading</span>'); } }
    root.onclick = (e) => { const p = e.target.closest('[data-p]'), c = e.target.closest('.seg [data-c]'), s = e.target.closest('[data-s]'), row = e.target.closest('tr[data-sym]'); if (p) { preset = p.dataset.p;[, key, dir] = PRESET[preset]; draw(); } else if (c) { cls = c.dataset.c; draw(); } else if (s) { if (key === s.dataset.s) dir = -dir; else { key = s.dataset.s; dir = COL[key][2] ? -1 : 1; } draw(); } else if (row) trade(row.dataset.sym); };
    r.min.oninput = () => { min = T.num(r.min.value); draw(); }; draw();
    return { tick() { for (const s in S.newPrints || {}) for (const p of S.newPrints[s]) if (p[3] === 1) S.by[s].blocks = (S.by[s].blocks || 0) + 1; if (++n % 12 === 0) draw(); else live(); }, halt: draw };
  } };

  // ── news & calendar ───────────────────────────────────────────
  T.pages.news = { title: 'News & calendar', icon: 'newspaper', group: 'Research', mount(root) {
    let kind = 'all';
    root.innerHTML = `<div class="cols" style="grid-template-columns:1.25fr 1fr">${panel('News wire', '<div class="pb flush" data-r="w"></div>', '<div data-r="k"></div>')}${panel('Economic calendar', '<div class="pb flush" data-r="c"></div>')}</div>`;
    const r = T.refs(root), unit = (e, v) => (v == null ? '—' : e.unit === '$' ? '$' + v.toFixed(2) : v + e.unit);
    function draw() {
      r.k.innerHTML = seg('k', [['all', 'All'], ['company', 'Company'], ['earnings', 'Earnings'], ['macro', 'Macro'], ['halt', 'Halts']], kind); const l = S.news.filter((n) => kind === 'all' || n.kind === kind);
      r.w.innerHTML = l.length ? l.map((n) => { const m = S.by[n.symbol]; return `<div class="nw-i"><div class="hd"><span class="chip ${n.kind === 'halt' ? 'w' : n.impact >= 0 ? 'a' : 'd'}">${n.kind === 'halt' ? 'Halt' : n.impact >= 0 ? 'Bullish' : 'Bearish'}</span><span class="chip caps">${n.kind}</span><time>${T.ago(n.time)}</time></div><p>${esc(n.text)}</p><div class="ft">${m ? `<span>${m.s} <b class="${T.dir(T.change(m))}">${T.pct(T.change(m))}</b></span><button class="up" data-sym="${m.s}">Open chart</button>` : '<span>Broad market</span>'}</div></div>`; }).join('') : T.empty('newspaper', 'No headlines yet');
      const ev = S.calendar.slice().sort((a, b) => (a.actual != null) - (b.actual != null) || (a.actual != null ? b.at - a.at : a.at - b.at));
      r.c.innerHTML = ev.length ? `<table><thead><tr><th>When</th><th>Event</th><th>Impact</th><th class="r">Prior</th><th class="r">Expected</th><th class="r">Actual</th></tr></thead><tbody>${ev.map((e) => `<tr ${e.symbol ? `class="pick" data-sym="${e.symbol}"` : ''}><td>${e.actual != null ? T.time(e.at) : `<b class="amb" data-at="${e.at}">${T.span(e.at - S.t)}</b>`}</td><td><b>${esc(e.title)}</b></td><td><span class="bars">${[1, 2, 3].map((i) => `<i class="${i <= e.rating ? 'on' : ''}"></i>`).join('')}</span></td><td class="r">${unit(e, e.prior)}</td><td class="r">${unit(e, e.consensus)}</td><td class="r"><b class="${e.actual == null ? 'mut' : ''}">${unit(e, e.actual)}</b></td></tr>`).join('')}</tbody></table>` : T.empty('calendar', 'Nothing scheduled');
    }
    root.onclick = (e) => { const k = e.target.closest('[data-k]'), s = e.target.closest('[data-sym]'); if (k) { kind = k.dataset.k; draw(); } else if (s) trade(s.dataset.sym); };
    draw(); return { news: draw, second() { $$('[data-at]', root).forEach((x) => text(x, T.span(x.dataset.at - S.t))); } };
  } };

  // ── alerts ────────────────────────────────────────────────────
  T.pages.alerts = { title: 'Alerts', icon: 'bell', group: 'Research', mount(root) {
    const st = { kind: 'price', cond: 'above' };
    root.innerHTML = `<div class="cols" style="grid-template-columns:1fr 2fr">${panel('New alert', '<div class="pb stack" data-r="f"></div>')}${panel('Active alerts', '<div class="pb flush" data-r="l"></div>', '<span class="chip" data-r="n"></span>')}</div>`; const r = T.refs(root); let sym = S.focus;
    function form() {
      const m = S.by[sym];
      r.f.innerHTML = `<label class="f"><span class="lab">Symbol</span><select class="in" data-r="s">${symbols(sym)}</select></label><div class="f"><span class="lab">Watch</span>${seg('k', [['price', 'Price'], ['vwap', 'VWAP cross'], ['rsi', 'RSI']], st.kind)}</div><div class="f"><span class="lab">Condition</span>${seg('c', [['above', st.kind === 'vwap' ? 'Crosses above' : 'Above'], ['below', st.kind === 'vwap' ? 'Crosses below' : 'Below']], st.cond)}</div>
        ${st.kind === 'price' ? `<label class="f"><span class="lab">Price</span><input class="in" data-r="v" value="${T.raw(m, m.q.last)}"></label>` : ''}${st.kind === 'rsi' ? `<div class="two"><label class="f"><span class="lab">Level</span><input class="in" data-r="v" value="${st.cond === 'above' ? 70 : 30}"></label><label class="f"><span class="lab">Timeframe</span><select class="in" data-r="tf">${Object.keys(T.TF).map((t) => `<option ${t === '5m' ? 'selected' : ''}>${t}</option>`).join('')}</select></label></div>` : ''}
        <button class="btn primary" data-r="go">${fa('bell')}Create alert</button><p class="hint">Alerts reach you anywhere in the city, even with every device closed. Each one fires once.</p>`; Object.assign(r, T.refs(r.f)); r.s.onchange = () => { sym = r.s.value; form(); };
    }
    function draw() { text(r.n, `${S.alerts.length} of ${S.cfg.maxAlerts}`); r.l.innerHTML = S.alerts.length ? `<table><thead><tr><th>Symbol</th><th>Condition</th><th class="r">Now</th><th></th></tr></thead><tbody>${S.alerts.map((a) => { const m = S.by[a.sym]; return `<tr><td><b>${a.sym}</b></td><td>${a.kind === 'vwap' ? `Crosses ${a.cond} VWAP` : a.kind === 'rsi' ? `RSI (${a.tf}) ${a.cond} ${a.value}` : `Price ${a.cond} ${T.px(m, a.value)}`}</td><td class="r">${T.px(m, m.q.last)}</td><td><div class="acts"><button class="btn sm ico danger" data-rm="${a.id}">${fa('trash')}</button></div></td></tr>`; }).join('')}</tbody></table>` : T.empty('bell', 'No alerts set'); }
    root.onclick = async (e) => { const b = e.target.closest('button'); if (!b) return; if (b.dataset.rm) return T.removeAlert(+b.dataset.rm); if (b.dataset.k) { st.kind = b.dataset.k; return form(); } if (b.dataset.c) { st.cond = b.dataset.c; return form(); } if (b === r.go) T.addAlert({ symbol: sym, kind: st.kind, cond: st.cond, value: T.num(r.v?.value), tf: r.tf?.value }); };
    form(); draw(); return { alerts: draw };
  } };

  // ── position size calculator ──────────────────────────────────
  T.pages.calculator = { title: 'Position size', icon: 'calculator', group: 'Research', mount(root) {
    let sym = S.focus, side = 'buy', mode = '$';
    root.innerHTML = `<div class="cols" style="grid-template-columns:1fr 1.4fr">${panel('Your trade', '<div class="pb stack" data-r="f"></div>')}${panel('Size & risk', '<div class="pb stack" data-r="o"></div>')}</div>`; const r = T.refs(root);
    function form() {
      const m = S.by[sym], q = m.q.last, s = side === 'buy' ? 1 : -1;
      r.f.innerHTML = `<label class="f"><span class="lab">Symbol</span><select class="in" data-r="s">${symbols(sym)}</select></label><div class="seg big"><button data-d="buy" class="${side === 'buy' ? 'on' : ''}">Long</button><button data-d="sell" class="s ${side === 'sell' ? 'on' : ''}">Short</button></div>
        <div class="two"><label class="f"><span class="lab">Risk</span><input class="in" data-r="risk" value="${mode === '$' ? S.settings.riskCash : 1}"></label><div class="f"><span class="lab">Unit</span>${seg('m', [['$', 'Dollars'], ['%', '% of equity']], mode)}</div></div>
        <div class="three"><label class="f"><span class="lab">Entry</span><input class="in" data-r="en" value="${T.raw(m, q)}"></label><label class="f"><span class="lab">Stop</span><input class="in" data-r="st" value="${T.raw(m, T.round(m, q * (1 - s * 0.01)))}"></label><label class="f"><span class="lab">Target</span><input class="in" data-r="tg" value="${T.raw(m, T.round(m, q * (1 + s * 0.02)))}"></label></div>`;
      Object.assign(r, T.refs(r.f)); r.s.onchange = () => { sym = r.s.value; form(); }; calc();
    }
    function calc() {
      const m = S.by[sym], a = T.account(), mt = T.metrics(a), en = T.num(r.en.value), st = T.num(r.st.value), tg = T.num(r.tg.value), risk = mode === '$' ? T.num(r.risk.value) : ((T.num(r.risk.value) || 0) / 100) * (mt?.equity || 0), s = side === 'buy' ? 1 : -1;
      const bad = !en || !st || !risk ? 'Fill in risk, entry and stop.' : (en - st) * s <= 0 ? 'The stop is on the wrong side of the entry.' : null; if (bad) { r.o.innerHTML = T.empty('calculator', bad); return; }
      const per = Math.abs(T.profit(m, en, st, 1)), feeIn = T.fee(m, 1, en), feeOut = T.fee(m, 1, st), qty = T.qtyFloor(m, risk / (per + feeIn + feeOut)), lev = a ? T.leverage(a, m) : 1, margin = T.notional(m, qty, en) / lev, fees = T.fee(m, qty, en) + T.fee(m, qty, st), rw = tg && (tg - en) * s > 0 ? T.profit(m, en, tg, s * qty) : null, liq = a ? T.liqPrice(m, s * qty, en, a, fees) : null, over = a && margin > mt.available;
      r.o.innerHTML = `<div class="stats">${[['Quantity', T.qty(qty)], ['Notional', T.usd(T.notional(m, qty, en))], [`Margin at ${lev}×`, T.usd(margin)]].map(([l, v]) => `<div class="stat"><span class="lab">${l}</span><b>${v}</b></div>`).join('')}</div><div class="stats">${[['Loss at stop', `<span class="dn">${T.usd(per * qty + fees)}</span>`], ['Gain at target', rw == null ? '—' : `<span class="up">${T.usd(rw)}</span>`], ['Reward : risk', rw == null ? '—' : (rw / (per * qty + fees)).toFixed(2)]].map(([l, v]) => `<div class="stat"><span class="lab">${l}</span><b>${v}</b></div>`).join('')}</div>
        <div><div class="kv"><span>Estimated fees, in and out</span><b>${T.usd(fees)}</b></div><div class="kv"><span>Liquidation price</span><b>${T.px(m, liq)}</b></div><div class="kv"><span>Available on ${a ? T.kindName(a) : 'account'}</span><b>${T.usd(mt?.available)}</b></div></div>${over ? '<p class="err">You do not have the margin for this size.</p>' : ''}<button class="btn primary" data-r="send" ${qty > 0 ? '' : 'disabled'}>${fa('paper-plane')}Send to ticket</button>`;
      $('[data-r=send]', r.o).onclick = () => { const buyLimit = s > 0 ? en <= m.q.ask : en >= m.q.bid; T.fillTicket({ sym, side, type: buyLimit ? 'limit' : 'stop', limit: buyLimit ? en : null, stop: buyLimit ? null : en, qty, bracket: true, sl: st, tps: rw != null ? [{ price: tg, pct: 100 }] : [] }); };
    }
    root.onclick = (e) => { const d = e.target.closest('[data-d]'), m = e.target.closest('[data-m]'); if (d) { side = d.dataset.d; form(); } if (m) { mode = m.dataset.m; form(); } }; root.oninput = (e) => { if (e.target !== r.s) calc(); }; form(); return {};
  } };

  // ── replay ────────────────────────────────────────────────────
  T.pages.replay = { title: 'Replay', icon: 'clock-rotate-left', group: 'Research', mount(root) {
    let sym = S.focus, tf = '5m', bars = [], at = 0, speed = 0, timer = null, pos = null, done = [], qty = null;
    root.innerHTML = `<div class="bar" data-r="bar"></div><div class="cols" style="grid-template-columns:1fr 280px"><section class="panel"><div class="carea"><div class="grid"><div class="cell" data-r="c"><div class="leg" data-r="leg"></div></div></div></div></section>${panel('Practice fills', '<div class="pb stack" data-r="s"></div>')}</div>`; const r = T.refs(root);
    const m = () => S.by[sym], chart = new T.Chart(r.c, { replay: true, inds: ['ema', 'vwap', 'vol'].map(T.ind.create), onLegend: (k) => html(r.leg, `<b>${sym} ${tf}</b><span>${T.date(k.t)} ${T.time(k.t)}</span><span>O ${T.px(m(), k.o)}</span><span>H ${T.px(m(), k.h)}</span><span>L ${T.px(m(), k.l)}</span><span>C ${T.px(m(), k.c)}</span>`) }); chart.draw2 = null;
    const now = () => bars[at], pnl = (p, price) => T.profit(m(), p.entry, price, p.qty);
    function bar() {
      r.bar.innerHTML = `<select class="in" data-r="s2" style="width:220px">${symbols(sym)}</select>${seg('tf', Object.keys(T.TF).map((k) => [k, k]), tf)}<button class="btn sm" data-a="rand">${fa('shuffle')}Random start</button><span class="grow"></span><button class="btn sm ico" data-a="back" title="Back one bar">${fa('backward-step')}</button><button class="btn sm primary" data-a="play">${fa(timer ? 'pause' : 'play')}${timer ? 'Pause' : 'Play'}</button><button class="btn sm ico" data-a="step" title="Forward one bar">${fa('forward-step')}</button>${seg('sp', [[1, '1×'], [2, '2×'], [5, '5×'], [10, '10×']], speed || 1)}<span class="chip" data-r="prog"></span>`;
      const x = T.refs(r.bar); x.s2.onchange = () => { sym = x.s2.value; load(); }; r.prog = x.prog;
    }
    async function load() { stop(); bars = []; pos = null; done = []; const res = await T.api('replay', { symbol: sym, tf, limit: 900 }); bars = (res.ok ? T.rows(res.data) : []).map((b) => T.rows(b)); if (bars.length < 60) { bars = []; T.toast({ kind: 'warning', text: 'Not enough stored history for this chart yet. Try a shorter timeframe.' }); } at = Math.min(bars.length - 1, Math.floor(bars.length * 0.35)); qty = qty || T.qtyFloor(m(), Math.max(m().step, 10000 / T.notional(m(), 1, m().q.last))); bar(); draw(); }
    function draw() { if (bars.length) chart.setData(m(), tf, bars.slice(0, at + 1), true); chart.lines = pos ? [{ price: pos.entry, solid: true, color: pos.qty > 0 ? C.up : C.dn, label: `${pos.qty > 0 ? 'Long' : 'Short'} ${T.pnl(pnl(pos, now()[4]))}` }, ...[['sl', 'Stop', C.dn], ['tp', 'Target', C.up]].filter(([k]) => pos[k]).map(([k, l, c]) => ({ price: pos[k], color: c, label: l, drag: (v) => { pos[k] = v; draw(); } }))] : []; chart.dirty(); info(); }
    function info() {
      const wins = done.filter((d) => d.v > 0), net = done.reduce((s, d) => s + d.v, 0); text(r.prog, bars.length ? `Bar ${at + 1} of ${bars.length}` : 'No data');
      if (r.s.contains(document.activeElement) && document.activeElement.tagName === 'INPUT') return;
      r.s.innerHTML = `<label class="f"><span class="lab">Quantity</span><input class="in" data-r="q" value="${qty ?? ''}"></label><div class="two"><button class="btn primary" data-a="buy">Buy</button><button class="btn sell" data-a="sell">Sell</button></div><button class="btn" data-a="flat" ${pos ? '' : 'disabled'}>Close position</button>
        <div><div class="kv"><span>Open P&L</span><b class="${pos ? T.dir(pnl(pos, now()[4])) : ''}">${pos ? T.pnl(pnl(pos, now()[4])) : '—'}</b></div><div class="kv"><span>Net result</span><b class="${T.dir(net)}">${T.pnl(net)}</b></div><div class="kv"><span>Win rate</span><b>${done.length ? ((wins.length / done.length) * 100).toFixed(0) + '%' : '—'}</b></div></div><p class="hint">Fills are simulated on this screen only. New trades get a stop and a target you can drag on the chart.</p>
        ${done.slice().reverse().slice(0, 8).map((d) => `<div class="kv"><span>${d.side} ${T.px(m(), d.entry)} to ${T.px(m(), d.exit)}</span><b class="${T.dir(d.v)}">${T.pnl(d.v)}</b></div>`).join('')}`;
    }
    const fee = (p) => T.fee(m(), qty, p), close = (price) => { const v = pnl(pos, price) - fee(pos.entry) - fee(price); done.push({ side: pos.qty > 0 ? 'Long' : 'Short', entry: pos.entry, exit: price, v }); pos = null; T.sound(v >= 0 ? 'fill' : 'cancel'); };
    function open(side) { const b = now(), half = Math.max(m().tick, b[4] * T.cls(m()).spreadBps * 5e-5), price = T.round(m(), b[4] + side * half); if (pos) { const flip = pos.qty * side < 0; close(T.round(m(), b[4] - Math.sign(pos.qty) * half)); if (!flip) return draw(); } const w = Math.max(m().tick * 8, b[4] * 0.004); pos = { qty: side * qty, entry: price, sl: T.round(m(), price - side * w), tp: T.round(m(), price + side * w * 2) }; T.sound('submit'); draw(); }
    function step() { if (at >= bars.length - 1) { stop(); bar(); return; } at++; const b = now(); if (pos) { const l = pos.qty > 0; if (pos.sl && (l ? b[3] <= pos.sl : b[2] >= pos.sl)) close(l ? Math.min(pos.sl, b[1]) : Math.max(pos.sl, b[1])); else if (pos.tp && (l ? b[2] >= pos.tp : b[3] <= pos.tp)) close(pos.tp); } draw(); }
    function stop() { clearInterval(timer); timer = null; } const play = () => { stop(); speed = speed || 1; timer = setInterval(step, 1000 / speed); };
    root.addEventListener('click', (e) => { const b = e.target.closest('button'), d = b?.dataset; if (!d) return; if (d.tf) { tf = d.tf; return load(); } if (d.sp) { speed = +d.sp; if (timer) play(); return bar(); } if (!bars.length) return; if (d.a === 'play') { timer ? stop() : play(); bar(); info(); } if (d.a === 'step') step(); if (d.a === 'back' && !pos) { at = Math.max(30, at - 1); draw(); } if (d.a === 'rand') { pos = null; at = 40 + Math.floor(Math.random() * (bars.length - 100)); draw(); } if (d.a === 'buy') open(1); if (d.a === 'sell') open(-1); if (d.a === 'flat' && pos) { close(now()[4]); draw(); } });
    root.addEventListener('input', (e) => { if (e.target.dataset.r === 'q') qty = T.qtyFloor(m(), T.num(e.target.value) || 0) || qty; });
    load(); return { keys: () => [['Space', 'Play / pause'], ['→', 'Next bar']], key(e) { if (e.key === ' ') { if (bars.length) { timer ? stop() : play(); bar(); info(); } return true; } if (e.key === 'ArrowRight') { step(); return true; } return false; }, destroy() { stop(); chart.destroy(); } };
  } };

  // ── journal ───────────────────────────────────────────────────
  const SETUPS = ['Breakout', 'Pullback', 'Reversal', 'News fade', 'Trend follow', 'Range', 'Scalp'], MOODS = ['Calm', 'Confident', 'FOMO', 'Revenge', 'Hesitated', 'Oversized', 'Moved stop', 'Cut early'];
  T.pages.journal = { title: 'Journal', icon: 'book', group: 'Results', mount(root) {
    let rows = null, month = new Date(); month.setDate(1); const net = (t) => t.realized - t.fees;
    async function load() { const res = await T.api('journal', { account: S.active }); rows = res.ok ? T.rows(res.data) : []; draw(); }
    function draw() {
      if (!rows.length) { root.innerHTML = panel('Trades', T.empty('book', 'Closed trades are logged here automatically'), '', 'grow'); return; }
      const asc = rows.slice().reverse(), win = rows.filter((t) => net(t) > 0), lose = rows.filter((t) => net(t) <= 0), sum = (l) => l.reduce((s, t) => s + net(t), 0), W = sum(win), L = -sum(lose), avgW = win.length ? W / win.length : 0, avgL = lose.length ? L / lose.length : 0, rate = win.length / rows.length;
      let run = 0, peak = 0, worst = 0; const curve = [], dd = []; asc.forEach((t) => { run += net(t); peak = Math.max(peak, run); worst = Math.min(worst, run - peak); const label = T.date(t.closed) + ' ' + t.sym; curve.push({ v: run, label }); dd.push({ v: run - peak, label }); });
      root.innerHTML = `<div class="stats">${[['Net P&L', T.pnl(sum(rows)), T.dir(sum(rows)), `${rows.length} trades`], ['Win rate', (rate * 100).toFixed(1) + '%', '', `${win.length} won, ${lose.length} lost`], ['Profit factor', L ? (W / L).toFixed(2) : '∞', '', 'Won / lost'], ['Expectancy', T.pnl(rate * avgW - (1 - rate) * avgL), T.dir(rate * avgW - (1 - rate) * avgL), 'Per trade'], ['Avg win / loss', `${T.usd(avgW, 0)} / ${T.usd(avgL, 0)}`, '', avgL ? `Ratio ${(avgW / avgL).toFixed(2)}` : ''], ['Max drawdown', T.usd(-worst), worst ? 'dn' : '', 'Peak to trough']].map(([l, v, c, s]) => `<div class="stat"><span class="lab">${l}</span><b class="${c}">${v}</b><small>${s}</small></div>`).join('')}</div>
        <div class="cols" style="grid-template-columns:1.15fr 1fr 1fr;flex:none">${panel('Equity curve', '<div class="pb"><div class="cv" data-r="cv"></div></div>')}${panel('Drawdown', '<div class="pb"><div class="cv" data-r="dd"></div></div>')}${panel('Daily P&L', '<div class="pb" style="padding:8px"><div class="cal" data-r="cal"></div></div>', '<button class="btn sm ico" data-mo="-1">' + fa('chevron-left') + '</button><span class="lab" data-r="mo"></span><button class="btn sm ico" data-mo="1">' + fa('chevron-right') + '</button>')}</div>
        <div class="cols" style="grid-template-columns:2.15fr 1fr">${panel('Trades', '<div class="pb flush" data-r="tb"></div>')}${panel('Breakdown', '<div class="pb" data-r="bd"></div>', '<div data-r="bk"></div>')}</div>`;
      const r = T.refs(root); T.curve(r.cv, curve, (v) => T.usd(v, 0)); T.curve(r.dd, dd, (v) => T.usd(v, 0), C.dn); calendar(r); breakdown(r, 'sym');
      r.tb.innerHTML = `<table><thead><tr><th>Closed</th><th>Symbol</th><th>Side</th><th class="r">Size</th><th class="r">Entry</th><th class="r">Exit</th><th>Held</th><th class="r">Best / worst</th><th class="r">Net</th><th>Setup</th><th>Mood</th></tr></thead><tbody>${rows.map((t) => { const x = S.by[t.sym]; return x ? `<tr class="pick" data-id="${t.id}"><td>${T.date(t.closed)} ${T.time(t.closed)}</td><td><b>${t.sym}</b></td><td class="${t.side === 'long' ? 'up' : 'dn'} caps">${t.side}</td><td class="r">${T.qty(t.qty)}</td><td class="r">${T.px(x, t.entry)}</td><td class="r">${T.px(x, t.exit)}</td><td>${T.span(t.closed - t.opened)}</td><td class="r"><span class="up">${T.usd(t.mfe, 0)}</span> / <span class="dn">${T.usd(t.mae, 0)}</span></td><td class="r ${T.dir(net(t))}"><b class="${T.dir(net(t))}">${T.pnl(net(t))}</b></td><td>${t.setup ? `<span class="chip a">${esc(t.setup)}</span>` : '<span class="mut">Tag</span>'}${t.wash ? ' <span class="chip w">Wash</span>' : ''}</td><td>${t.emotion ? `<span class="chip">${esc(t.emotion)}</span>` : ''}</td></tr>` : ''; }).join('')}</tbody></table>`;
      root.onclick = (e) => { const mo = e.target.closest('[data-mo]'), k = e.target.closest('[data-bk]'), row = e.target.closest('[data-id]'); if (mo) { month.setMonth(month.getMonth() + +mo.dataset.mo); calendar(r); } if (k) breakdown(r, k.dataset.bk); if (row) detail(rows.find((t) => t.id === +row.dataset.id)); };
    }
    function calendar(r) {
      const y = month.getFullYear(), mo = month.getMonth(), days = {}; rows.forEach((t) => { const d = new Date(t.closed * 1000); if (d.getFullYear() === y && d.getMonth() === mo) days[d.getDate()] = (days[d.getDate()] || 0) + net(t); }); const max = Math.max(1, ...Object.values(days).map(Math.abs)); text(r.mo, month.toLocaleDateString('en-US', { month: 'short', year: 'numeric' }));
      r.cal.innerHTML = ['Su', 'Mo', 'Tu', 'We', 'Th', 'Fr', 'Sa'].map((d) => `<span class="lab">${d}</span>`).join('') + '<span></span>'.repeat(new Date(y, mo, 1).getDay()) + Array.from({ length: new Date(y, mo + 1, 0).getDate() }, (_, i) => { const v = days[i + 1]; return `<div class="d" ${v != null ? `style="background:${T.alpha(v >= 0 ? C.up : C.dn, 0.15 + (Math.abs(v) / max) * 0.5)}"` : ''}>${i + 1}${v != null ? `<b>${v < 0 ? '-' : ''}$${T.big(Math.abs(Math.round(v)))}</b>` : ''}</div>`; }).join('');
    }
    function breakdown(r, by) {
      r.bk.innerHTML = seg('bk', [['sym', 'Ticker'], ['setup', 'Setup'], ['time', 'Time']], by); const g = {}; rows.forEach((t) => { const h = new Date(t.opened * 1000).getHours(), a = h - (h % 3), k = by === 'sym' ? t.sym : by === 'setup' ? t.setup || 'Untagged' : `${String(a).padStart(2, '0')}–${String(a + 3).padStart(2, '0')}h`; (g[k] = g[k] || { v: 0, n: 0, w: 0 }); g[k].v += net(t); g[k].n++; if (net(t) > 0) g[k].w++; });
      const l = Object.entries(g).sort((a, b) => (by === 'time' ? a[0].localeCompare(b[0]) : b[1].v - a[1].v)), max = Math.max(1, ...l.map(([, x]) => Math.abs(x.v))); r.bd.innerHTML = l.map(([k, x]) => `<div class="hb" title="${x.n} trades, ${((x.w / x.n) * 100).toFixed(0)}% won"><span>${esc(k)}</span><div class="tr"><i style="left:${x.v >= 0 ? 50 : 50 - (Math.abs(x.v) / max) * 50}%;width:${(Math.abs(x.v) / max) * 50}%;background:${x.v >= 0 ? C.up : C.dn}"></i></div><b class="r ${T.dir(x.v)}">${T.pnl(x.v)}</b></div>`).join('');
    }
    async function detail(t) {
      const x = S.by[t.sym], opts = (l, v) => `<option value="">None</option>` + l.map((o) => `<option ${o === v ? 'selected' : ''}>${o}</option>`).join(''); let chart;
      T.modal({ title: `${t.sym} ${t.side}`, wide: true, ok: 'Save notes', body: `<div style="position:relative;height:240px" class="cell" data-r="c"></div><div class="stats">${[['Net', T.pnl(net(t))], ['Entry', T.px(x, t.entry)], ['Exit', T.px(x, t.exit)], ['Held', T.span(t.closed - t.opened)]].map(([l, v]) => `<div class="stat"><span class="lab">${l}</span><b>${v}</b></div>`).join('')}</div><div class="two"><label class="f"><span class="lab">Setup</span><select class="in" data-r="s">${opts(SETUPS, t.setup)}</select></label><label class="f"><span class="lab">Mood or mistake</span><select class="in" data-r="e">${opts(MOODS, t.emotion)}</select></label></div><label class="f"><span class="lab">Notes</span><textarea class="in" rows="3" maxlength="1000" data-r="n">${esc(t.notes || '')}</textarea></label>`,
        run: async (r) => { const res = await T.act('tagTrade', { id: t.id, setup: r.s.value, emotion: r.e.value, notes: r.n.value }); if (res.ok) { Object.assign(t, { setup: r.s.value, emotion: r.e.value, notes: r.n.value.trim() }); draw(); } return res.ok; },
        setup: async (r) => { const res = await T.api('snapshot', { account: S.active, id: t.id }); if (!r.c.isConnected) return; const s = res.ok ? res.data : {}, seen = new Set(), bars = [...T.rows(s.entryBars), ...T.rows(s.bars)].map(T.rows).filter((b) => !seen.has(b[0]) && seen.add(b[0])).sort((a, b) => a[0] - b[0]); if (!bars.length) { r.c.innerHTML = T.empty('chart-line', 'No snapshot for this trade'); return; }
          chart = new T.Chart(r.c, { replay: true }); chart.draw2 = null; chart.barW = Math.max(4, Math.min(12, 640 / bars.length)); chart.setData(x, s.tf || '1m', bars, true); chart.lines = [{ price: t.entry, solid: true, color: '#9ea5aa', label: `Entry ${T.time(t.opened)}` }, { price: t.exit, color: net(t) >= 0 ? C.up : C.dn, label: `Exit ${T.time(t.closed)}` }]; } });
    }
    root.innerHTML = T.empty('clock', 'Loading trades'); load(); return { fill(f) { if (f.flat) setTimeout(load, 300); } };
  } };

  // ── leaderboard ───────────────────────────────────────────────
  T.pages.leaderboard = { title: 'Leaderboard', icon: 'trophy', group: 'Results', mount(root) {
    let kind = T.account()?.kind || 'paper'; root.innerHTML = `${panel('Top traders by net profit', '<div class="pb flush" data-r="t"></div>', '<div data-r="k"></div>', 'grow')}`; const r = T.refs(root);
    async function draw() { r.k.innerHTML = seg('k', [['paper', 'Paper'], ['cash', 'Cash'], ['margin', 'Margin'], ['evaluation', 'Challenges']], kind); const res = await T.api('leaderboard', { kind }), l = res.ok ? T.rows(res.data) : []; r.t.innerHTML = l.length ? `<table><thead><tr><th>Rank</th><th>Trader</th><th class="r">Trades</th><th class="r">Net profit</th></tr></thead><tbody>${l.map((x, i) => `<tr class="${x.name === S.profile.name ? 'on' : ''}"><td><b class="${i < 3 ? 'up' : ''}">${i + 1}</b></td><td><b>${esc(x.name)}</b></td><td class="r">${x.trades}</td><td class="r ${T.dir(x.net)}"><b class="${T.dir(x.net)}">${T.pnl(x.net)}</b></td></tr>`).join('')}</tbody></table>` : T.empty('trophy', 'Nobody has traded this account type yet'); }
    root.onclick = (e) => { const k = e.target.closest('[data-k]'); if (k) { kind = k.dataset.k; draw(); } }; draw(); return {};
  } };

  // ── accounts ──────────────────────────────────────────────────
  T.pages.accounts = { title: 'Accounts', icon: 'wallet', group: 'Setup', mount(root) {
    let bank = null, dir = 'deposit';
    root.innerHTML = '<div class="pb stack" style="padding:0" data-r="b"></div>'; const r = T.refs(root), cfg = S.cfg;
    const bar = (label, value, pct, bad) => `<div><div class="kv" style="padding:2px 0"><span>${label}</span><b>${value}</b></div><div class="meter ${bad ? 'warn' : ''}" style="margin:0"><i style="width:${Math.max(0, Math.min(100, pct))}%"></i></div></div>`;
    // daily limits and tax come from the server; it checks them again on every transfer
    const rate = cfg.bank.profitTax || 0;
    const received = (p) => `${T.usd(p.net, 0)} is in your bank.${p.tax ? ` ${T.usd(p.tax, 0)} went to profit tax.` : ''}`;
    const limitRows = () => { const left = dir === 'deposit' ? bank.depositLeft : bank.withdrawLeft, row = (k, v) => `<div class="kv"><span>${k}</span><b>${v}</b></div>`;
      return (left == null ? '' : row(`${dir === 'deposit' ? 'Deposit' : 'Withdrawal'} limit left today`, T.usd(left, 0)) + row('Limit resets in', T.span(bank.resetsIn))) + (dir === 'withdraw' && rate ? row('Withdraw tax-free up to', T.usd(bank.untaxed, 0)) : ''); };
    const taxLine = () => { if (!r.tax) return; const n = Math.floor(T.num(r.amt?.value) || 0), tax = Math.floor(Math.max(0, n - (bank?.untaxed ?? 0)) * rate);
      text(r.tax, dir !== 'withdraw' || !rate || !bank ? '' : n > 0 && tax > 0 ? `${T.usd(tax, 0)} profit tax. You receive ${T.usd(n - tax, 0)}.` : n > 0 ? `No tax. You receive ${T.usd(n, 0)}.` : `Profit is taxed at ${(rate * 100).toFixed(0)}%. Your own deposits are not.`); };
    root.addEventListener('input', (e) => { if (e.target === r.amt) taxLine(); });
    async function draw() {
      const a = T.account(), m = T.metrics(a), l = Object.values(S.accounts), has = (k) => l.some((x) => x.kind === k && x.status === 'active'); if (!a) return; const own = a.kind === 'cash' || a.kind === 'margin', ev = a.evaluation, risk = a.risk || {};
      const card = (x) => { const q = T.metrics(x); return `<button class="card ${x.id === S.active ? 'on' : ''}" data-acc="${x.id}"><b>${esc(T.kindName(x))} ${x.status === 'failed' ? '<span class="chip d">Closed</span>' : x.evaluation?.funded ? '<span class="chip g">Funded</span>' : ''}</b><span>Equity ${T.usd(q.equity)}</span><span>Net ${T.pnl(x.realized - x.fees)} over ${x.trades} trades</span></button>`; };
      let detail = '';
      if (a.kind === 'paper') detail = `<p class="hint">Simulated money with the same rules, fees and margin as a margin account. Resetting closes everything and restores ${T.usd(cfg.accounts.paper.startingBalance, 0)}. Your journal is kept.</p><button class="btn danger" data-a="reset">${fa('rotate-left')}Reset paper account</button>`;
      if (own) detail = `<div class="two"><div class="f"><span class="lab">Transfer</span>${seg('dir', [['deposit', 'Deposit'], ['withdraw', 'Withdraw']], dir)}</div><label class="f"><span class="lab">Amount</span><input class="in" data-r="amt" placeholder="$"></label></div><button class="btn primary" data-a="move">${dir === 'deposit' ? 'Deposit from bank' : 'Withdraw to bank'}</button><p class="hint" data-r="tax"></p><div><div class="kv"><span>Bank balance</span><b>${bank ? T.usd(bank.balance) : '…'}</b></div><div class="kv"><span>Withdrawable</span><b>${T.usd(m.withdrawable)}</b></div>${bank ? limitRows() : ''}${a.kind === 'cash' ? `<div class="kv"><span>Unsettled proceeds</span><b>${T.usd(a.unsettled)}</b></div><div class="kv"><span>Good-faith violations</span><b>${a.violations} of ${cfg.accounts.cash.maxViolations}</b></div>${(a.restrictedUntil || 0) > S.t ? `<div class="kv"><span>Settled cash only for</span><b class="amb">${T.span(a.restrictedUntil - S.t)}</b></div>` : ''}` : `<div class="kv"><span>Leverage below ${T.usd(cfg.accounts.margin.minEquity, 0)}</span><b>1×</b></div>`}<div class="kv"><span>Wash-sale losses</span><b>${T.usd(a.washes)}</b></div></div>${a.kind === 'cash' ? `<p class="hint">Proceeds settle after ${cfg.accounts.cash.settlementGameDays} in-game day (${cfg.gameDay} minutes). Selling something you bought with unsettled money counts as a violation.</p>` : ''}`;
      if (ev) { const pl = ev.plan, pr = a.balance - a.startBalance, best = ev.dayTotal > 0 ? (ev.bestDay / ev.dayTotal) * 100 : 0; detail = (a.status === 'failed' ? `<p class="err">${esc(ev.failReason || 'Closed')}</p><button class="btn" data-a="close">Remove account</button>` : `${ev.funded ? `<div class="kv"><span>Profit to split</span><b class="${T.dir(pr)}">${T.pnl(pr)}</b></div><div class="kv"><span>Your share at ${(pl.split * 100).toFixed(0)}%</span><b>${T.usd(Math.max(0, pr) * pl.split)}</b></div><div class="kv"><span>Paid out so far</span><b>${T.usd(ev.paid)}</b></div><button class="btn primary" data-a="payout">Request payout</button>` : bar('Profit target', `${T.usd(pr, 0)} / ${T.usd(pl.target, 0)}`, (pr / pl.target) * 100)}
          ${bar('Room to daily limit', T.usd(m.equity - ev.dailyFloor, 0), ((m.equity - ev.dailyFloor) / pl.maxDaily) * 100, m.equity - ev.dailyFloor < pl.maxDaily * 0.35)}${bar('Room to trailing limit', T.usd(m.equity - ev.floor, 0), ((m.equity - ev.floor) / pl.trailing) * 100, m.equity - ev.floor < pl.trailing * 0.35)}<div><div class="kv"><span>Trading days</span><b>${ev.days} of ${pl.minDays}</b></div><div class="kv"><span>Best day share (max ${(pl.consistency * 100).toFixed(0)}%)</span><b class="${best > pl.consistency * 100 ? 'amb' : ''}">${best.toFixed(0)}%</b></div></div>`); }
      const num = (k, l2, h) => `<label class="f"><span class="lab">${l2}</span><input class="in" data-k="${k}" value="${risk[k] ?? ''}" placeholder="${h}" ${a.locked ? 'disabled' : ''}></label>`;
      r.b.innerHTML = `<div class="cards">${l.map(card).join('')}${cfg.funded ? ['cash', 'margin'].filter((k) => !has(k)).map((k) => `<button class="card" data-open="${k}"><b>${fa('plus')} ${cfg.accounts[k].label}</b><span>${k === 'cash' ? 'Your money, no leverage, stocks and coins.' : 'Your money with leverage, shorting, futures and FX.'}</span></button>`).join('') : ''}</div>
        <div class="cols" style="grid-template-columns:1fr 1fr;flex:none">${panel(esc(T.kindName(a)), `<div class="pb stack">${detail}</div>`, own ? '<button class="btn sm" data-a="close">Close account</button>' : '')}
        ${panel('Risk guardrails', `<div class="pb stack">${a.locked ? '<span class="chip w">Locked until next session</span>' : (a.cooldownUntil || 0) > S.t ? `<span class="chip w">Cooldown ${T.span(a.cooldownUntil - S.t)}</span>` : ''}<div class="two">${num('maxDailyLoss', 'Max daily loss $', 'Off')}${num('maxPosition', 'Max position $', 'Off')}${num('maxRisk', 'Max risk per trade $', 'Off')}${num('lossStreak', 'Losses before cooldown', 'Off')}${num('cooldownMinutes', 'Cooldown minutes', '15')}</div><button class="btn primary" data-a="risk" ${a.locked ? 'disabled' : ''}>Save limits</button><p class="hint">Reaching the daily loss closes everything and blocks entries until the next session. A risk cap also means every entry needs a stop loss. Limits cannot be changed while you are locked out.</p></div>`)}</div>
        ${cfg.funded ? panel('Trading challenges', `<div class="pb"><div class="cards">${T.rows(cfg.evaluations).map((p) => `<div class="card"><b>${esc(p.label)}</b><div><div class="kv"><span>Profit target</span><b>${T.usd(p.target, 0)}</b></div><div class="kv"><span>Daily loss limit</span><b>${T.usd(p.maxDaily, 0)}</b></div><div class="kv"><span>Trailing drawdown</span><b>${T.usd(p.trailing, 0)}</b></div><div class="kv"><span>Best day / days</span><b>${(p.consistency * 100).toFixed(0)}% / ${p.minDays}</b></div><div class="kv"><span>Your profit split</span><b>${(p.split * 100).toFixed(0)}%</b></div></div><button class="btn" data-plan="${p.id}" ${l.some((x) => x.kind === 'evaluation' && x.status === 'active') ? 'disabled' : ''}>Start for ${T.usd(p.fee, 0)}</button></div>`).join('')}</div></div>`) : ''}`;
      Object.assign(r, { amt: null, tax: null }, T.refs(r.b)); taxLine(); if (own && bank == null) { const res = await T.api('bank'); if (res.ok && S.open) { bank = res.data; draw(); } }
    }
    const reload = async (id) => { const res = await T.api('boot'); if (!res.ok) return; S.profile = res.data.profile; T.setAccounts(T.rows(res.data.accounts).map(T.fixAccount)); if (id) T.selectAccount(id); else T.refresh(); };
    root.onclick = async (e) => {
      const b = e.target.closest('button'); if (!b) return; const d = b.dataset, a = T.account();
      if (d.acc) return T.selectAccount(d.acc); if (d.dir) { dir = d.dir; return draw(); }
      if (d.open) { const res = await T.act('openAccount', { kind: d.open }); if (res.ok) { T.toast({ kind: 'success', title: 'Account opened', text: 'Deposit from your bank to start trading.' }); reload(res.data); } return; }
      if (d.plan) { const p = T.rows(cfg.evaluations).find((x) => x.id === d.plan); if (!(await T.confirm({ title: `Start the ${p.label}?`, text: `${T.usd(p.fee, 0)} is taken from your bank and is not refunded.`, ok: 'Pay and start' }))) return; const res = await T.act('startEvaluation', { plan: d.plan }); if (res.ok) reload(res.data); return; }
      if (d.a === 'reset' && (await T.confirm({ title: 'Reset the paper account?', text: 'Closes all paper positions and orders and restores the starting balance.', ok: 'Reset', kind: 'danger' }))) { if ((await T.act('resetPaper')).ok) T.toast({ kind: 'success', text: 'Paper account reset.' }); }
      if (d.a === 'move') { b.disabled = true; const n = T.num(r.amt.value), res = await T.act(dir, { amount: n }); if (res.ok) { T.sound('fill'); T.toast({ kind: 'success', text: dir === 'deposit' ? `${T.usd(res.data, 0)} added to your account.` : received(res.data) }); bank = null; } draw(); }
      if (d.a === 'risk') { const v = {}; $$('[data-k]', r.b).forEach((i) => { v[i.dataset.k] = T.num(i.value); }); if ((await T.act('risk', { risk: v })).ok) T.toast({ kind: 'success', text: 'Limits saved.' }); }
      if (d.a === 'payout') { const res = await T.act('payout'); if (res.ok) T.toast({ kind: 'success', title: 'Payout sent', text: received(res.data) }); }
      if (d.a === 'close' && (await T.confirm({ title: 'Close this account?', text: 'It disappears from your list. Its history stays on record.', ok: 'Close account', kind: 'danger' }))) { if ((await T.act('closeAccount')).ok) { delete S.accounts[a.id]; T.setAccounts(Object.values(S.accounts)); T.refresh(); } }
    };
    draw(); return { account() { if (!root.contains(document.activeElement) || document.activeElement.tagName !== 'INPUT') draw(); } };
  } };

  // ── settings ──────────────────────────────────────────────────
  T.pages.settings = { title: 'Settings', icon: 'gear', group: 'Setup', mount(root) {
    const o = (k, l, d) => `<div class="opt"><span><b>${l}</b>${d}</span><button class="sw ${S.settings[k] ? 'on' : ''}" data-k="${k}"><i></i></button></div>`, k = S.cfg.keys, name = (v) => v.replace('shift+', 'Shift ').toUpperCase();
    root.innerHTML = `<div class="cols" style="grid-template-columns:1fr 1fr 1fr"><div class="stack">${panel('Trading', `<div class="pb">${o('confirm', 'Confirm orders', 'Ask before sending an order or flattening')}${o('hotkeys', 'Hotkeys', 'Trade from the keyboard on the terminal page')}${o('magnet', 'Drawing magnet', 'Snap drawings to candle prices')}<div class="opt"><span><b>Risk per trade</b>Used by the position tool</span><input class="in" style="width:90px" data-r="risk" value="${S.settings.riskCash}"></div></div>`)}${panel('Sign-in', `<div class="pb"><div class="opt"><span><b>${esc(S.profile.name)}</b>Signed in</span><div class="acts"><button class="btn sm" data-x="pin">Change PIN</button><button class="btn sm" data-x="out">Sign out</button></div></div></div>`)}${panel('Desktop', `<div class="pb"><div class="opt"><span><b>Wallpaper</b></span>${seg('wall', Object.entries(T.desk.WALLS), S.settings.wall)}</div><div class="opt"><span><b>Windows</b>Back to their default size and place</span><button class="btn sm" data-x="wins">Reset</button></div><div class="opt"><span><b>Version</b></span><span>${esc(S.cfg.ui.version)}</span></div></div>`)}</div>
      ${panel('Sound & camera', `<div class="pb">${o('sound', 'Sound effects', 'Fills, alerts and stop-outs')}${o('keys', 'Typing sounds', 'Keyboard clicks in text fields')}<div class="opt"><span><b>Volume</b><em data-r="vv" style="font-style:normal"></em></span><input type="range" min="0" max="1" step="0.05" value="${S.settings.volume}" data-r="vol"></div>${o('sway', 'Camera sway', 'Slight breathing motion at the laptop')}</div>`)}
      ${panel('Keyboard', `<div class="pb">${[['buyAsk', 'Buy at market'], ['sellBid', 'Sell at market'], ['joinBid', 'Join the bid'], ['joinAsk', 'Join the ask'], ['reverse', 'Reverse position'], ['scale25', 'Close a quarter'], ['scale50', 'Close half'], ['cancelAll', 'Cancel entries on this symbol'], ['panic', 'Flatten and cancel everything'], ['fullscreen', 'Fullscreen (laptop)']].map(([id, l]) => `<div class="kv"><span>${l}</span><b>${name(k[id])}</b></div>`).join('')}</div>`)}</div>`;
    const r = T.refs(root), vv = () => text(r.vv, Math.round(S.settings.volume * 100) + '%'); vv();
    root.onclick = (e) => { const wall = e.target.closest('[data-wall]'); if (wall) { T.setSettings({ wall: wall.dataset.wall }); $$('[data-wall]', root).forEach((x) => x.classList.toggle('on', x === wall)); return T.sound('tick'); } const x = e.target.closest('[data-x]')?.dataset.x; if (x === 'wins') return T.desk.resetWindows(); if (x === 'pin') return changePin(); if (x === 'out') return T.signOut(); const b = e.target.closest('[data-k]'); if (!b) return; T.setSettings({ [b.dataset.k]: !S.settings[b.dataset.k] }); b.classList.toggle('on', S.settings[b.dataset.k]); T.sound('tick'); };
    r.vol.oninput = () => { T.setSettings({ volume: +r.vol.value }); vv(); }; r.vol.onchange = () => T.sound('filled'); r.risk.onchange = () => { const v = T.num(r.risk.value); if (v > 0) T.setSettings({ riskCash: v }); }; return {};
  } };
})();
