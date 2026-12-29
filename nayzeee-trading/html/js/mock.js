/* Browser preview only. index.html loads this when the page is opened outside the game,
   so every screen can be designed without a server. It fakes the API with sample data;
   the real rules live in server/.   ?device=laptop|tablet|terminal   ?new=1 (first visit) */
(() => {
  const q = new URLSearchParams(location.search), now = () => Math.floor(Date.now() / 1000), S = T.state;
  const g = () => Math.sqrt(-2 * Math.log(Math.random() || 1e-9)) * Math.cos(6.283 * Math.random()), clone = (v) => JSON.parse(JSON.stringify(v)), rows = (v) => Object.values(v || {});
  const send = (action, data) => T.receive(action, clone(data));

  const hour = (n) => (new Date().getUTCHours() + 24 + n) % 24;   // the preview always opens mid-session
  const CLASS = (label, always, leverage, maintenance, spreadBps, unit, taker, maker) => ({ label, always, leverage, maintenance, spreadBps, fees: { unit, taker, maker, min: 0 } });
  const cfg = {
    ui: { version: '5.0.0' }, funded: true, gameDay: 48, maxTargets: 3, maxAlerts: 20, minPayout: 250, fundingHours: 4, sway: true,
    keys: { buyAsk: 'b', sellBid: 's', joinBid: 'shift+b', joinAsk: 'shift+s', reverse: 'r', scale25: 'q', scale50: 'w', cancelAll: 'c', panic: 'x', fullscreen: 'f' },
    sessions: { enabled: true, utcOffset: 0, dayStart: hour(-9), pre: hour(-7), open: hour(-4), close: hour(8), post: hour(10) }, margin: { warnRatio: 1.25, callSeconds: 45 },
    accounts: { paper: { label: 'Paper', startingBalance: 100000 }, cash: { label: 'Cash', classes: { equity: true, coin: true }, settlementGameDays: 1, maxViolations: 3 }, margin: { label: 'Margin', minEquity: 2000 } },
    classes: { equity: CLASS('Equities', false, 4, 0.15, 3, 'share', 0.004, -0.0015), future: CLASS('Index futures', true, 20, 0.035, 0.4, 'contract', 1.4, 0.7), fx: CLASS('FX pairs', true, 20, 0.03, 0.6, 'bps', 0.2, 0.1), commodity: CLASS('Commodities', true, 10, 0.06, 1.5, 'contract', 1.8, 0.9), coin: CLASS('Coins', true, 5, 0.1, 4, 'bps', 7.5, -1) },
    evaluations: [['eval25', '25K Challenge', 2500, 25000, 1500, 600, 1000, 0.5, 2, 0.8], ['eval50', '50K Challenge', 4500, 50000, 3000, 1200, 2000, 0.5, 2, 0.85], ['eval150', '150K Challenge', 11000, 150000, 9000, 3500, 5000, 0.4, 3, 0.9]].map(([id, label, fee, size, target, maxDaily, trailing, consistency, minDays, split]) => ({ id, label, fee, size, target, maxDaily, trailing, consistency, minDays, split })),
  };
  // symbol, name, class, sector, price, volatility, tick, multiplier, step, extra
  const M = [['FRUT', 'Fruit Computers', 'equity', 'tech', 251.49, 0.024, 0.01, 1, 1], ['WHIZ', 'Whiz Wireless', 'equity', 'tech', 341.82, 0.035, 0.01, 1, 1], ['MAZE', 'Maze Bank', 'equity', 'finance', 245, 0.02, 0.01, 1, 1], ['FLEE', 'Fleeca', 'equity', 'finance', 112.5, 0.022, 0.01, 1, 1], ['LIFE', 'LifeInvader', 'equity', 'media', 12.75, 0.07, 0.01, 1, 1], ['BURG', 'Burger Shot', 'equity', 'consumer', 41.2, 0.024, 0.01, 1, 1], ['SHRK', 'Shark Cards Ltd', 'equity', 'speculative', 42.69, 0.09, 0.01, 1, 1],
    ['GLB', 'Global 500 Future', 'future', 'index', 6581.25, 0.01, 0.25, 5, 1], ['TEK', 'Tech 100 Future', 'future', 'index', 24015.25, 0.014, 0.25, 2, 1], ['EURLSD', 'Euro / LS Dollar', 'fx', 'fx', 1.0842, 0.0055, 0.00001, 1, 1000, { pip: 0.0001 }], ['LSDYEN', 'LS Dollar / Yen', 'fx', 'fx', 148.25, 0.007, 0.001, 1, 1000, { pip: 0.01, inv: true }],
    ['CRUDE', 'Alamo Crude', 'commodity', 'energy', 74.2, 0.026, 0.01, 100, 1], ['GOLD', 'Gold', 'commodity', 'metals', 2415.3, 0.012, 0.1, 10, 1], ['BKC', 'BlockCoin', 'coin', 'coin', 68421.5, 0.035, 0.5, 1, 0.0001], ['ETRM', 'Etherium Max', 'coin', 'coin', 3845.2, 0.045, 0.05, 1, 0.0001], ['DGEN', 'DegenCoin', 'coin', 'coin', 0.42, 0.12, 0.00001, 1, 0.0001]];
  const TF = T.TF, H = 10800, rnd = (p, t) => +(Math.round(p / t) * t).toFixed(6);
  S.cfg = cfg;
  const mk = M.map(([s, n, c, sec, price, vol, tick, mult, step, x]) => {
    const per = Math.max(step, 2e5 / (price * mult)), m = { s, n, c, sec, ex: { equity: 'BAWSAQ', fx: 'FX', coin: 'COINX' }[c] || 'LSX', tick, mult, step, ...x, vol, per, k: {}, blocks: 0, halt: 0, fund: 0.0001, p: price };
    for (const tf in TF) { let l = 0; const a = []; for (let i = 0; i < 420; i++) { const o = l, sd = vol * Math.sqrt(TF[tf] / H) * 0.8; l += sd * g() - l * 0.01; a.push([T.bucket(now(), TF[tf]) - (419 - i) * TF[tf], o, Math.max(o, l) + sd * 0.4 * Math.abs(g()), Math.min(o, l) - sd * 0.4 * Math.abs(g()), l]); } m.k[tf] = a.map(([t, o, h, lo, cl]) => { const f = (z) => rnd(price * Math.exp(z - l), tick), v = rnd(per * TF[tf] * (0.5 + Math.random()), step); return [t, f(o), f(h), f(lo), f(cl), v, rnd(v * (Math.random() - 0.5), step)]; }); }
    const d = m.k['1d'], y = d[d.length - 2], td = d[d.length - 1]; Object.assign(m, { pc: y[4], ph: y[2], pl: y[3], o: td[1], hi: Math.max(td[2], price), lo: Math.min(td[3], price), v: td[5], dl: td[6], vw: price * 0.998, av: per * 80000 }); m.k['1d'][d.length - 1][4] = price; return m;
  });
  const by = Object.fromEntries(mk.map((m) => [m.s, m]));
  const half = (m) => Math.max(m.tick / 2, (m.p * cfg.classes[m.c].spreadBps) / 2e4), row = (m) => { const b = rnd(m.p - half(m), m.tick); return [m.last || m.p, b, Math.max(rnd(m.p + half(m), m.tick), rnd(b + m.tick, m.tick)), m.v, m.hi, m.lo, m.dl, m.vw]; };

  // ── sample accounts, journal and calendar ─────────────────────
  let id = 100; const acct = (kind, balance, x) => ({ id: ++id, kind, status: 'active', balance, startBalance: balance, realized: 0, fees: 0, trades: 0, dayStart: balance, unsettled: 0, violations: 0, washes: 0, risk: {}, positions: [], orders: [], resetAt: 0, ...x });
  const paper = acct('paper', 104210.4, { startBalance: 100000, realized: 4391.2, fees: 180.8, trades: 72, dayStart: 103650 }), cash = acct('cash', 18400, { unsettled: 3120, violations: 1 }), margin = acct('margin', 42000), ev = acct('evaluation', 25940, { startBalance: 25000, trades: 14, dayStart: 25510, evaluation: { plan: cfg.evaluations[0], funded: false, days: 3, bestDay: 410, dayTotal: 940, floor: 24980, dailyFloor: 24910, paid: 0 } });
  let accounts = { [paper.id]: paper, [cash.id]: cash, [margin.id]: margin, [ev.id]: ev }, bank = 184250, alerts = [{ id: 1, sym: 'FRUT', kind: 'price', cond: 'above', value: 256 }, { id: 2, sym: 'BKC', kind: 'rsi', cond: 'below', value: 30, tf: '5m' }];
  paper.positions = [{ sym: 'FRUT', qty: 80, avg: 249.9, opened: now() - 1900 }, { sym: 'CRUDE', qty: -4, avg: 74.55, opened: now() - 5200 }]; paper.orders = [{ id: ++id, sym: 'FRUT', side: 'sell', type: 'stop', role: 'sl', group: 1, qty: 80, filled: 0, stop: 247.5, tif: 'gtc', created: now() - 1900 }, { id: ++id, sym: 'FRUT', side: 'sell', type: 'limit', role: 'tp', group: 1, qty: 80, filled: 0, limit: 255.2, tif: 'gtc', created: now() - 1900 }];
  let profile = q.get('new') ? null : { name: 'Preview Trader', activeAccount: paper.id, settings: {}, workspace: {}, watchlists: [{ name: 'Main', symbols: ['GLB', 'FRUT', 'MAZE', 'SHRK', 'CRUDE', 'GOLD', 'EURLSD', 'BKC'] }, { name: 'Movers', symbols: ['LIFE', 'DGEN'] }] };
  const journal = Array.from({ length: 64 }, (_, i) => { const m = mk[Math.floor(Math.random() * mk.length)], r = Math.round((Math.random() - 0.42) * 900), t = now() - Math.floor((i / 64) * 26 * 86400) - Math.floor(Math.random() * 30000), up = Math.random() < 0.6, qty = m.step * 10; return { id: 900 - i, sym: m.s, side: up ? 'long' : 'short', qty, entry: m.p, exit: rnd(m.p * (1 + (r > 0 === up ? 0.004 : -0.004)), m.tick), opened: t - 300 - Math.floor(Math.random() * 5000), closed: t, realized: r, fees: 2.4, mfe: Math.max(r, 60), mae: Math.min(r, -45), wash: i % 19 === 7, setup: ['Breakout', 'Pullback', 'Reversal', null][i % 4], emotion: i % 5 === 0 ? 'FOMO' : null, notes: '' }; }), drawings = {}, past = [], fills = [];
  const news = [['earnings', 'FRUT', 0.05, 'Fruit Computers EPS $2.41 vs $2.10 est. (beat), guidance raised'], ['macro', null, 0.012, 'Consumer Price Index: 2.9% vs 3.1% expected'], ['company', 'LIFE', -0.06, 'Data breach exposes millions of LifeInvader customers'], ['halt', 'SHRK', 0, 'Shark Cards Ltd halted: volatility trading pause']].map(([kind, symbol, impact, text], i) => ({ id: i, kind, symbol, impact, text, time: now() - i * 900 - 60 }));
  const calendar = [{ id: 1, kind: 'macro', title: 'Central Bank Rate Decision', unit: '%', rating: 3, at: now() + 640, prior: 4.5, consensus: 4.25 }, { id: 2, kind: 'earnings', symbol: 'MAZE', title: 'Maze Bank earnings', unit: '$', rating: 2, at: now() + 1500, prior: 1.31, consensus: 1.42 }, { id: 3, kind: 'macro', title: 'Consumer Price Index', unit: '%', rating: 3, at: now() - 960, prior: 3.2, consensus: 3.1, actual: 2.9 }];

  // ── simplified fills ──────────────────────────────────────────
  const push = (a) => send('account', a);
  function fill(a, o, price) {
    const m = by[o.sym], live = S.by[o.sym], s = o.side === 'buy' ? 1 : -1, qty = o.qty - o.filled, fee = T.fee(live, qty, price); let p = a.positions.find((x) => x.sym === o.sym), realized = 0;
    if (!p) a.positions.push((p = { sym: o.sym, qty: 0, avg: price, opened: now() }));
    if (p.qty * s >= 0) { p.avg = (Math.abs(p.qty) * p.avg + qty * price) / (Math.abs(p.qty) + qty); p.qty += s * qty; } else { const c = Math.min(qty, Math.abs(p.qty)); realized = T.profit(live, p.avg, price, Math.sign(p.qty) * c); const n = +(p.qty + s * qty).toFixed(6); if (n * p.qty < 0) p.avg = price; p.qty = n; }
    a.positions = a.positions.filter((x) => Math.abs(x.qty) > 1e-9); a.balance += realized - fee; a.realized += realized; a.fees += fee; a.trades++; a.orders = a.orders.filter((x) => x.id !== o.id && !(o.group && x.group === o.group) && !(x.role && !a.positions.some((k) => k.sym === x.sym)));
    o.filled = o.qty; past.unshift({ ...o, status: 'filled', avgFill: price }); fills.unshift({ sym: o.sym, side: o.side, qty, price, fee, realized, time: now() }); const exit = o.side === 'buy' ? 'sell' : 'buy', base = { sym: o.sym, side: exit, filled: 0, group: o.id, tif: 'gtc', created: now() };
    if (o.sl) a.orders.push({ ...base, id: ++id, type: 'stop', role: 'sl', qty, stop: o.sl }); const sum = rows(o.tps).reduce((k, t) => k + t.pct, 0); rows(o.tps).forEach((t) => a.orders.push({ ...base, id: ++id, type: 'limit', role: 'tp', qty: T.qtyFloor(live, (qty * t.pct) / sum), limit: t.price }));
    m.v += qty; send('fill', { account: a.id, id: o.id, sym: o.sym, side: o.side, type: o.type, role: o.role, qty, price, fee, realized, done: true, time: now(), flat: !a.positions.some((x) => x.sym === o.sym) }); push(a);
  }
  const flat = (a, sym, f = 1) => { a.positions.filter((p) => !sym || p.sym === sym).forEach((p) => { const r = row(by[p.sym]); fill(a, { id: ++id, sym: p.sym, side: p.qty > 0 ? 'sell' : 'buy', type: 'market', role: f < 1 ? 'exit' : undefined, qty: T.qtyFloor(S.by[p.sym], Math.abs(p.qty) * f) || S.by[p.sym].step, filled: 0 }, p.qty > 0 ? r[1] : r[2]); }); };
  const fail = (err) => { throw new Error(err); };

  const API = {
    boot: () => ({ player: 'Preview Trader', cfg, t: now(), session: { code: T.sessionOf(now()), enabled: true, next: now() + 5400 }, news, calendar, profile, alerts, accounts: profile ? rows(accounts) : [], market: mk.map((m) => ({ ...m, k: undefined, spark: m.k['5m'].slice(-48).map((c) => c[4]), q: row(m) })) }),
    createProfile: (d) => { if ((d.name || '').trim().length < 3) fail('Use a display name of 3 to 24 characters'); accounts = { [paper.id]: paper }; if (d.kind !== 'paper') { const a = acct(d.kind, 0); accounts[a.id] = a; } profile = { name: d.name, activeAccount: +Object.keys(accounts).pop(), settings: {}, workspace: {}, watchlists: [{ name: 'Main', symbols: ['FRUT', 'GLB', 'BKC'] }] }; return API.boot(); },
    candles: (d) => by[d.symbol].k[d.tf], replay: (d) => by[d.symbol].k[d.tf], watch: () => true,
    order: (d, a) => { const r = row(by[d.symbol]), o = { id: ++id, sym: d.symbol, side: d.side, type: d.type, qty: d.qty, filled: 0, limit: d.join ? r[d.side === 'buy' ? 1 : 2] : d.limit, stop: d.stop, trail: d.trail, tif: d.tif, sl: d.sl, tps: d.tps, created: now() }; if (!(o.qty > 0)) fail('Enter a quantity'); if (d.type === 'market') { fill(a, o, r[d.side === 'buy' ? 2 : 1]); return { status: 'filled' }; } if (d.type === 'trail') o.stop = rnd(r[0] + (d.side === 'buy' ? 1 : -1) * (d.trail || (r[0] * d.trailPct) / 100), by[d.symbol].tick); a.orders.unshift(o); send('order', { account: a.id, kind: 'working', ...o }); push(a); return { status: 'working' }; },
    modify: (d, a) => { const o = a.orders.find((x) => x.id === d.id) || fail('Order is no longer working'); for (const k of ['limit', 'stop', 'sl', 'tps']) if (d[k]) o[k] = d[k]; push(a); return true; },
    cancel: (d, a) => { const o = a.orders.find((x) => x.id === d.id); a.orders = a.orders.filter((x) => x !== o); past.unshift({ ...o, status: 'cancelled', reason: 'Cancelled' }); send('order', { account: a.id, kind: 'cancelled', ...o }); push(a); return true; },
    cancelAll: (d, a) => { a.orders = a.orders.filter((o) => (d.symbol && o.sym !== d.symbol) || (d.keepExits && o.role)); push(a); return true; },
    flatten: (d, a) => { flat(a, d.symbol); API.cancelAll(d, a); return true; }, reduce: (d, a) => { flat(a, d.symbol, d.fraction); return true; },
    reverse: (d, a) => { const p = a.positions.find((x) => x.sym === d.symbol) || fail('No open position'), r = row(by[d.symbol]); fill(a, { id: ++id, sym: d.symbol, side: p.qty > 0 ? 'sell' : 'buy', type: 'market', qty: Math.abs(p.qty) * 2, filled: 0 }, p.qty > 0 ? r[1] : r[2]); return true; },
    protect: (d, a) => { const p = a.positions.find((x) => x.sym === d.symbol); a.orders = a.orders.filter((o) => !(o.sym === d.symbol && o.role)); const b = { sym: d.symbol, side: p.qty > 0 ? 'sell' : 'buy', qty: Math.abs(p.qty), filled: 0, tif: 'gtc', group: ++id, created: now() }; if (d.sl) a.orders.push({ ...b, id: ++id, type: 'stop', role: 'sl', stop: d.sl }); rows(d.tps).forEach((t) => a.orders.push({ ...b, id: ++id, type: 'limit', role: 'tp', limit: t.price })); push(a); return true; },
    risk: (d, a) => { a.risk = d.risk; push(a); return true; }, history: () => ({ orders: past, fills, ledger: [{ type: 'deposit', amount: 25000, note: '', time: now() - 90000 }, { type: 'funding', amount: -4.12, note: 'BKC', time: now() - 9000 }] }),
    journal: () => journal, snapshot: (d) => { const t = journal.find((x) => x.id === d.id); return { tf: '1m', bars: by[t.sym].k['1m'].slice(-70).map((c) => c.slice(0, 5)) }; }, tagTrade: (d) => { Object.assign(journal.find((x) => x.id === d.id), { setup: d.setup, emotion: d.emotion, notes: d.notes }); return true; },
    bank: () => bank, deposit: (d, a) => { if (!(d.amount >= 100)) fail('The minimum deposit is $100'); if (d.amount > bank) fail('Not enough money in your bank'); bank -= d.amount; a.balance += d.amount; a.dayStart += d.amount; push(a); return d.amount; }, withdraw: (d, a) => { if (!(d.amount > 0 && d.amount <= a.balance)) fail('Above your withdrawable cash'); bank += d.amount; a.balance -= d.amount; a.dayStart -= d.amount; push(a); return d.amount; },
    resetPaper: (d, a) => { Object.assign(a, { balance: 100000, startBalance: 100000, dayStart: 100000, realized: 0, fees: 0, trades: 0, positions: [], orders: [] }); push(a); return true; }, payout: () => fail('Only funded accounts can request payouts'),
    openAccount: (d) => { const a = acct(d.kind, 0); accounts[a.id] = a; return a.id; }, startEvaluation: () => fail('You already have an active challenge'), closeAccount: (d, a) => { delete accounts[a.id]; return true; }, selectAccount: (d) => { profile.activeAccount = d.account; return true; },
    alertAdd: (d) => { if (d.kind === 'price' && !(d.value > 0)) fail('Enter a price'); alerts.push({ id: ++id, sym: d.symbol, kind: d.kind, cond: d.cond, value: d.value || 0, tf: d.tf }); return alerts; }, alertRemove: (d) => (alerts = alerts.filter((a) => a.id !== d.id)),
    drawings: (d) => drawings[d.symbol] || [], saveDrawings: (d) => { drawings[d.symbol] = d.list; return true; }, saveSettings: () => true, saveWorkspace: () => true, saveWatchlists: (d) => d.value,
    leaderboard: () => [['Lena Ortiz', 48210, 311], ['Preview Trader', 4210, 72], ['Marcus Bell', 3920, 95], ['Dee Walker', -880, 41]].map(([name, net, trades]) => ({ name, net, trades })),
  };
  T.mock = async (name, d) => { if (name === 'close') { setTimeout(start, 1500); return true; } if (name !== 'api') return true; await new Promise((r) => setTimeout(r, 40)); try { return { ok: true, data: clone(API[d.action](d.data || {}, accounts[d.data?.account]) ?? true) }; } catch (e) { return { ok: false, err: e.message }; } };

  // ── heartbeat ─────────────────────────────────────────────────
  setInterval(() => {
    if (!S.open) return; const t = now(), d = {}, b = {};
    mk.forEach((m, i) => {
      if (T.sessionOf(t) === 'closed' && !cfg.classes[m.c].always) return; m.p *= Math.exp(m.vol * Math.sqrt(0.25 / H) * g()); const r = row(m), up = Math.random() < 0.5, block = Math.random() < 0.004, z = Math.max(m.step, rnd(m.per * (0.05 + Math.random() * 0.4) * (block ? 20 : 1), m.step)); m.last = up ? r[2] : r[1];
      m.v += z; m.dl += up ? z : -z; m.hi = Math.max(m.hi, m.last); m.lo = Math.min(m.lo, m.last); m.vw += (m.last - m.vw) * 0.0005; d[i + 1] = row(m); m.print = [m.last, z, up ? 1 : 0, block ? 1 : 0];
      for (const tf in TF) { const a = m.k[tf], k = T.bucket(t, TF[tf]); let c = a[a.length - 1]; if (c[0] < k) a.push((c = [k, m.last, m.last, m.last, m.last, 0, 0])); c[2] = Math.max(c[2], m.last); c[3] = Math.min(c[3], m.last); c[4] = m.last; c[5] += z; c[6] += up ? z : -z; }
    });
    for (const m of mk) { const r = row(m), st = Math.max(m.tick, rnd(m.p * 5e-5, m.tick)); m.sz = m.sz || Array.from({ length: 30 }, (_, i) => m.per * (6 + (i % 15))); m.sz = m.sz.map((v, i) => v * 0.85 + m.per * (6 + (i % 15)) * (0.5 + Math.random()) * 0.15); b[m.s] = { d: { b: m.sz.slice(0, 15).map((v, i) => [rnd(r[1] - i * st, m.tick), rnd(v, m.step)]), a: m.sz.slice(15).map((v, i) => [rnd(r[2] + i * st, m.tick), rnd(v, m.step)]) }, p: m.print ? [m.print] : [] }; m.print = null; }
    const seen = new Set((S.workspace.panes || []).slice(0, S.workspace.layout || 1).map((p) => p.sym).concat(S.focus)); send('tick', { t, q: d, b: Object.fromEntries(Object.entries(b).filter(([k]) => seen.has(k))) });
    for (const a of rows(accounts)) for (const o of a.orders.slice()) { const r = row(by[o.sym]), buy = o.side === 'buy', hit = o.type === 'limit' ? (buy ? r[2] <= o.limit : r[1] >= o.limit) : buy ? r[0] >= o.stop : r[0] <= o.stop; if (hit && a.orders.includes(o)) fill(a, o, o.type === 'limit' ? o.limit : r[buy ? 2 : 1]); }
    alerts.slice().forEach((a) => { const p = by[a.sym].last; if (a.kind === 'price' && p && (a.cond === 'above' ? p >= a.value : p <= a.value)) { alerts = alerts.filter((x) => x !== a); send('alert', { id: a.id, sym: a.sym, text: `${a.sym} traded ${a.cond} ${a.value}` }); } });
  }, 250);

  const start = () => { const device = q.get('device') || 'laptop'; send('open', { device, boot: API.boot(), frame: { w: 0.849, h: 0.943 } }); };
  document.body.style.background = 'linear-gradient(160deg,#2b3034,#15181a)';
  setTimeout(start, 200);
})();
