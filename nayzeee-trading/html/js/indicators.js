/* Technical indicators. Pure functions over candles { t, o, h, l, c, v, d }. */
(() => {
  const nul = (n) => new Array(n).fill(null);
  const col = (cs, k) => cs.map((c) => c[k]);
  const typical = (c) => (c.h + c.l + c.c) / 3;

  const sma = (v, n) => { const out = nul(v.length); let sum = 0, seen = 0; for (let i = 0; i < v.length; i++) { if (v[i] == null) continue; sum += v[i]; seen++; if (seen > n) sum -= v[i - n]; if (seen >= n) out[i] = sum / n; } return out; };
  const ema = (v, n) => { const out = nul(v.length), k = 2 / (n + 1); let prev = null, sum = 0, seen = 0; for (let i = 0; i < v.length; i++) { if (v[i] == null) continue; seen++; if (seen < n) sum += v[i]; else { prev = seen === n ? (sum + v[i]) / n : v[i] * k + prev * (1 - k); out[i] = prev; } } return out; };
  const wma = (v, n) => { const out = nul(v.length), w = (n * (n + 1)) / 2; for (let i = n - 1; i < v.length; i++) { let s = 0; for (let k = 0; k < n; k++) s += v[i - k] * (n - k); out[i] = s / w; } return out; };
  const wilder = (v, n) => { const out = nul(v.length); let prev = null, sum = 0, seen = 0; for (let i = 0; i < v.length; i++) { if (v[i] == null) continue; seen++; if (seen < n) sum += v[i]; else { prev = seen === n ? (sum + v[i]) / n : (prev * (n - 1) + v[i]) / n; out[i] = prev; } } return out; };
  const stdev = (v, n, mid) => v.map((_, i) => { if (mid[i] == null) return null; let s = 0; for (let k = i - n + 1; k <= i; k++) s += (v[k] - mid[i]) ** 2; return Math.sqrt(s / n); });
  const trueRange = (cs) => cs.map((c, i) => (i ? Math.max(c.h - c.l, Math.abs(c.h - cs[i - 1].c), Math.abs(c.l - cs[i - 1].c)) : c.h - c.l));
  const atr = (cs, n) => wilder(trueRange(cs), n);
  const highest = (cs, n) => cs.map((_, i) => { if (i < n - 1) return null; let x = -Infinity; for (let k = i - n + 1; k <= i; k++) x = Math.max(x, cs[k].h); return x; });
  const lowest = (cs, n) => cs.map((_, i) => { if (i < n - 1) return null; let x = Infinity; for (let k = i - n + 1; k <= i; k++) x = Math.min(x, cs[k].l); return x; });
  const map2 = (a, b, f) => a.map((x, i) => (x == null || b[i] == null ? null : f(x, b[i])));
  const rsi = (v, n) => {
    const out = nul(v.length); let g = 0, l = 0;
    for (let i = 1; i < v.length; i++) {
      const d = v[i] - v[i - 1], up = Math.max(d, 0), dn = Math.max(-d, 0);
      if (i <= n) { g += up / n; l += dn / n; } else { g = (g * (n - 1) + up) / n; l = (l * (n - 1) + dn) / n; }
      if (i >= n) out[i] = l === 0 ? (g === 0 ? 50 : 100) : 100 - 100 / (1 + g / l);
    }
    return out;
  };
  const macd = (v, f, s, g) => { const line = map2(ema(v, f), ema(v, s), (a, b) => a - b); const sig = ema(line, g); return { line, sig, hist: map2(line, sig, (a, b) => a - b) }; };
  const stoch = (cs, n, s) => { const hi = highest(cs, n), lo = lowest(cs, n); const k = cs.map((c, i) => (hi[i] == null ? null : hi[i] === lo[i] ? 50 : ((c.c - lo[i]) / (hi[i] - lo[i])) * 100)); return { k, d: sma(k, s) }; };
  const vwap = (cs) => {
    const mid = nul(cs.length), dev = nul(cs.length); let day = null, pv = 0, v = 0, p2 = 0;
    cs.forEach((c, i) => {
      const d = T.day(c.t); if (d !== day) { day = d; pv = v = p2 = 0; }
      const p = typical(c), q = c.v || 1e-9; pv += p * q; v += q; p2 += p * p * q;
      mid[i] = pv / v; dev[i] = Math.sqrt(Math.max(0, p2 / v - mid[i] ** 2));
      if (i && T.day(cs[i - 1].t) !== d) mid[i] = null;   // break the line where a new session starts
    });
    return { mid, dev };
  };
  const adx = (cs, n) => {
    const plus = nul(cs.length), minus = nul(cs.length);
    for (let i = 1; i < cs.length; i++) { const u = cs[i].h - cs[i - 1].h, d = cs[i - 1].l - cs[i].l; plus[i] = u > d && u > 0 ? u : 0; minus[i] = d > u && d > 0 ? d : 0; }
    const tr = trueRange(cs); tr[0] = null;
    const a = wilder(tr, n), p = map2(wilder(plus, n), a, (x, y) => (y ? (x / y) * 100 : 0)), m = map2(wilder(minus, n), a, (x, y) => (y ? (x / y) * 100 : 0));
    return { p, m, adx: wilder(map2(p, m, (x, y) => (x + y ? (Math.abs(x - y) / (x + y)) * 100 : 0)), n) };
  };
  const psar = (cs, step, cap) => {
    const out = nul(cs.length); if (cs.length < 3) return out;
    let up = cs[1].c >= cs[0].c, af = step, ep = up ? cs[0].h : cs[0].l, sar = up ? cs[0].l : cs[0].h;
    for (let i = 1; i < cs.length; i++) {
      sar += af * (ep - sar);
      const a = cs[i - 1], b = cs[i - 2] || a;
      sar = up ? Math.min(sar, a.l, b.l) : Math.max(sar, a.h, b.h);
      if (up ? cs[i].l < sar : cs[i].h > sar) { up = !up; sar = ep; ep = up ? cs[i].h : cs[i].l; af = step; } else if (up ? cs[i].h > ep : cs[i].l < ep) { ep = up ? cs[i].h : cs[i].l; af = Math.min(cap, af + step); }
      out[i] = sar;
    }
    return out;
  };
  const running = (cs, f) => { let s = 0; return cs.map((c, i) => (s += f(c, i))); };
  const cci = (cs, n) => { const tp = cs.map(typical), m = sma(tp, n); return tp.map((x, i) => { if (m[i] == null) return null; let d = 0; for (let k = i - n + 1; k <= i; k++) d += Math.abs(tp[k] - m[i]); return d ? (x - m[i]) / (0.015 * (d / n)) : 0; }); };

  // colours used by default; every one can be changed per chart
  const W = '#F4F6F8', TEAL = '#08afa2', RED = '#e5484d', AMB = '#f0b43c', BLU = '#58a6ff', GRY = '#8b9097', PUR = '#b48cff';
  const L = (v, color, o = {}) => ({ v, color, ...o });
  const P = (k, label, v, min = 1, max = 400, step = 1) => ({ k, label, v, min, max, step });

  // compute(candles, params, colours, instrument) -> { lines, fills, dots, hist, box, levels, range }
  const DEF = {
    sma: { name: 'SMA', params: [P('n', 'Period', 20)], colors: [BLU], compute: (cs, p, c) => ({ lines: [L(sma(col(cs, 'c'), p.n), c[0])] }) },
    ema: { name: 'EMA', params: [P('n', 'Period', 9)], colors: [W], compute: (cs, p, c) => ({ lines: [L(ema(col(cs, 'c'), p.n), c[0])] }) },
    wma: { name: 'WMA', params: [P('n', 'Period', 21)], colors: [PUR], compute: (cs, p, c) => ({ lines: [L(wma(col(cs, 'c'), p.n), c[0])] }) },
    vwap: { name: 'VWAP bands', params: [], colors: [TEAL, GRY], compute: (cs, p, c) => { const { mid, dev } = vwap(cs); const b = (k) => map2(mid, dev, (m, d) => m + d * k); return { lines: [L(mid, c[0], { w: 1.6 }), L(b(1), c[1], { dash: 1 }), L(b(-1), c[1], { dash: 1 }), L(b(2), c[1], { dash: 1, a: 0.6 }), L(b(-2), c[1], { dash: 1, a: 0.6 })] }; } },
    bb: { name: 'Bollinger Bands', params: [P('n', 'Period', 20), P('k', 'Width', 2, 0.5, 5, 0.1)], colors: [BLU], compute: (cs, p, c) => { const v = col(cs, 'c'), m = sma(v, p.n), s = stdev(v, p.n, m), u = map2(m, s, (a, b) => a + b * p.k), l = map2(m, s, (a, b) => a - b * p.k); return { lines: [L(u, c[0]), L(m, c[0], { dash: 1, a: 0.7 }), L(l, c[0])], fills: [{ a: u, b: l, color: c[0], alpha: 0.06 }] }; } },
    kc: { name: 'Keltner Channels', params: [P('n', 'Period', 20), P('k', 'ATR multiple', 2, 0.5, 6, 0.1)], colors: [AMB], compute: (cs, p, c) => { const m = ema(col(cs, 'c'), p.n), s = atr(cs, p.n), u = map2(m, s, (a, b) => a + b * p.k), l = map2(m, s, (a, b) => a - b * p.k); return { lines: [L(u, c[0]), L(m, c[0], { dash: 1, a: 0.7 }), L(l, c[0])], fills: [{ a: u, b: l, color: c[0], alpha: 0.05 }] }; } },
    dc: { name: 'Donchian Channels', params: [P('n', 'Period', 20)], colors: [PUR], compute: (cs, p, c) => { const u = highest(cs, p.n), l = lowest(cs, p.n); return { lines: [L(u, c[0]), L(map2(u, l, (a, b) => (a + b) / 2), c[0], { dash: 1, a: 0.6 }), L(l, c[0])], fills: [{ a: u, b: l, color: c[0], alpha: 0.05 }] }; } },
    ichi: { name: 'Ichimoku Cloud', params: [P('a', 'Conversion', 9), P('b', 'Base', 26), P('s', 'Span B', 52)], colors: [BLU, RED, TEAL, AMB], compute: (cs, p, c) => {
      const mid = (n) => map2(highest(cs, n), lowest(cs, n), (x, y) => (x + y) / 2), t = mid(p.a), k = mid(p.b), sb = mid(p.s);
      const ahead = (v) => nul(p.b).concat(v);   // spans are drawn `base` bars into the future
      const a = ahead(map2(t, k, (x, y) => (x + y) / 2)), b = ahead(sb);
      return { lines: [L(t, c[0]), L(k, c[1]), L(a, c[2], { a: 0.7 }), L(b, c[3], { a: 0.7 }), L(col(cs, 'c').slice(p.b), GRY, { a: 0.6 })], fills: [{ a, b, color: c[2], color2: c[3], alpha: 0.1 }] };
    } },
    psar: { name: 'Parabolic SAR', params: [P('s', 'Step', 0.02, 0.005, 0.2, 0.005), P('m', 'Maximum', 0.2, 0.05, 1, 0.05)], colors: [AMB], compute: (cs, p, c) => ({ dots: [L(psar(cs, p.s, p.m), c[0])] }) },
    pd: { name: 'Previous day H / L / C', params: [], colors: [TEAL, RED, GRY], compute: (cs, p, c, m) => ({ levels2: [{ p: m.ph, color: c[0], label: 'PDH' }, { p: m.pl, color: c[1], label: 'PDL' }, { p: m.pc, color: c[2], label: 'PDC' }] }) },
    orb: { name: 'Opening range box', params: [P('m', 'Minutes', 30, 5, 240, 5)], colors: [BLU], compute: (cs, p, c) => {
      const boxes = []; let cur = null, prev = null;
      cs.forEach((k, i) => {
        const open = T.sessionOf(k.t) === 'open';
        if (open && (prev !== 'open' || (cur && T.day(k.t) !== cur.day))) { cur = { day: T.day(k.t), from: i, t0: k.t, hi: k.h, lo: k.l, to: i }; boxes.push(cur); } else if (open && cur) { if (k.t < cur.t0 + p.m * 60) { cur.hi = Math.max(cur.hi, k.h); cur.lo = Math.min(cur.lo, k.l); } cur.to = i; }
        prev = open ? 'open' : 'other';
      });
      return { boxes: boxes.map((b) => ({ ...b, color: c[0] })) };
    } },
    vol: { name: 'Volume', pane: true, params: [P('n', 'Average', 20)], colors: [TEAL, RED, AMB], compute: (cs, p, c) => ({ hist: { v: col(cs, 'v'), color: cs.map((k) => (k.c >= k.o ? c[0] : c[1])) }, lines: [L(sma(col(cs, 'v'), p.n), c[2])], zero: true, fmt: T.big }) },
    rsi: { name: 'RSI', pane: true, params: [P('n', 'Period', 14)], colors: [PUR], compute: (cs, p, c) => ({ lines: [L(rsi(col(cs, 'c'), p.n), c[0])], levels: [30, 70], range: [0, 100], digits: 1 }) },
    macd: { name: 'MACD', pane: true, params: [P('f', 'Fast', 12), P('s', 'Slow', 26), P('g', 'Signal', 9)], colors: [BLU, AMB, TEAL, RED], compute: (cs, p, c) => { const x = macd(col(cs, 'c'), p.f, p.s, p.g); return { hist: { v: x.hist, color: x.hist.map((v) => (v >= 0 ? c[2] : c[3])) }, lines: [L(x.line, c[0]), L(x.sig, c[1])], levels: [0], signed: true }; } },
    stoch: { name: 'Stochastic', pane: true, params: [P('n', 'Period', 14), P('d', 'Smoothing', 3)], colors: [BLU, AMB], compute: (cs, p, c) => { const x = stoch(cs, p.n, p.d); return { lines: [L(x.k, c[0]), L(x.d, c[1])], levels: [20, 80], range: [0, 100], digits: 1 }; } },
    atr: { name: 'ATR', pane: true, params: [P('n', 'Period', 14)], colors: [W], compute: (cs, p, c) => ({ lines: [L(atr(cs, p.n), c[0])] }) },
    adx: { name: 'ADX', pane: true, params: [P('n', 'Period', 14)], colors: [W, TEAL, RED], compute: (cs, p, c) => { const x = adx(cs, p.n); return { lines: [L(x.adx, c[0], { w: 1.6 }), L(x.p, c[1]), L(x.m, c[2])], levels: [25], digits: 1 }; } },
    obv: { name: 'OBV', pane: true, params: [], colors: [BLU], compute: (cs, p, c) => ({ lines: [L(running(cs, (k, i) => (i ? Math.sign(k.c - cs[i - 1].c) * k.v : 0)), c[0])], fmt: T.big }) },
    cci: { name: 'CCI', pane: true, params: [P('n', 'Period', 20)], colors: [AMB], compute: (cs, p, c) => ({ lines: [L(cci(cs, p.n), c[0])], levels: [-100, 100], digits: 0 }) },
    cvd: { name: 'Cumulative volume delta', pane: true, params: [], colors: [TEAL], compute: (cs, p, c) => ({ lines: [L(running(cs, (k) => k.d || 0), c[0])], fmt: T.big }) },
  };

  const heikin = (cs) => { let po, pc; return cs.map((c) => { const k = { ...c }; k.c = (c.o + c.h + c.l + c.c) / 4; k.o = po == null ? (c.o + c.c) / 2 : (po + pc) / 2; k.h = Math.max(c.h, k.o, k.c); k.l = Math.min(c.l, k.o, k.c); po = k.o; pc = k.c; return k; }); };

  T.ind = { DEF, sma, ema, wma, rsi, atr, macd, stoch, vwap, heikin, stdev,
    create: (id) => ({ id, p: Object.fromEntries(DEF[id].params.map((x) => [x.k, x.v])), c: DEF[id].colors.slice() }),
    // saved settings come back from Lua in any key order, so read them in the defined one
    label: (x) => [DEF[x.id].name, ...DEF[x.id].params.map((q) => x.p[q.k])].join(' ') };
})();
