/* Drawing tools. Anchors are [time, price], so drawings stay put on every timeframe. */
(() => {
  const S = T.state, C = T.chartColors;
  const FIB = [0, 0.236, 0.382, 0.5, 0.618, 0.786, 1], EXT = [0, 0.618, 1, 1.272, 1.618, 2.618];
  T.DRAW_COLORS = ['#08afa2', '#58a6ff', '#f0b43c', '#e5484d', '#b48cff', '#F4F6F8'];

  const mid = (a, b) => ({ x: (a.x + b.x) / 2, y: (a.y + b.y) / 2 });
  // Extends the line a->b to the chart edges on one or both sides.
  const extend = (ch, a, b, both) => { const W = ch.plotW, dx = b.x - a.x || 1e-6, at = (x) => a.y + ((b.y - a.y) * (x - a.x)) / dx; const far = dx > 0 ? W : 0, near = dx > 0 ? 0 : W; return [both ? near : a.x, both ? at(near) : a.y, far, at(far)]; };

  // shape(points in pixels, drawing, chart) -> { segs, polys, texts }
  const TOOLS = {
    trend: { name: 'Trend line', icon: 'slash', n: 2, shape: (p) => ({ segs: [[p[0].x, p[0].y, p[1].x, p[1].y]] }) },
    ray: { name: 'Ray', icon: 'arrow-right-long', n: 2, shape: (p, d, ch) => ({ segs: [extend(ch, p[0], p[1])] }) },
    ext: { name: 'Extended line', icon: 'arrows-left-right', n: 2, shape: (p, d, ch) => ({ segs: [extend(ch, p[0], p[1], true)] }) },
    hline: { name: 'Horizontal level', icon: 'minus', n: 1, shape: (p, d, ch) => ({ segs: [[0, p[0].y, ch.plotW, p[0].y]], texts: [{ x: ch.plotW - 6 * ch.U, y: p[0].y - 7 * ch.U, s: T.px(ch.m, d.p[0][1]), right: true }] }) },
    hray: { name: 'Horizontal ray', icon: 'right-long', n: 1, shape: (p, d, ch) => ({ segs: [[p[0].x, p[0].y, ch.plotW, p[0].y]] }) },
    vline: { name: 'Vertical line', icon: 'grip-lines-vertical', n: 1, shape: (p, d, ch) => ({ segs: [[p[0].x, 0, p[0].x, ch.priceBottom]] }) },
    channel: { name: 'Parallel channel', icon: 'bars', n: 3, shape: (p) => {
      if (p.length < 3) return { segs: [[p[0].x, p[0].y, p[1].x, p[1].y]] };
      const [a, b, c] = p, k = c.y - (a.y + ((b.y - a.y) * (c.x - a.x)) / (b.x - a.x || 1e-6));
      return { segs: [[a.x, a.y, b.x, b.y], [a.x, a.y + k, b.x, b.y + k], [a.x, a.y + k / 2, b.x, b.y + k / 2, 1]], polys: [[[a.x, a.y], [b.x, b.y], [b.x, b.y + k], [a.x, a.y + k]]] };
    } },
    fork: { name: 'Pitchfork', icon: 'code-fork', n: 3, shape: (p, d, ch) => {
      if (p.length < 3) return { segs: [[p[0].x, p[0].y, p[1].x, p[1].y]] };
      const [a, b, c] = p, m = mid(b, c), v = { x: m.x - a.x, y: m.y - a.y }, from = (q) => extend(ch, q, { x: q.x + v.x, y: q.y + v.y });
      return { segs: [extend(ch, a, m), from(b), from(c), [b.x, b.y, c.x, c.y, 1]] };
    } },
    fib: { name: 'Fib retracement', icon: 'align-left', n: 2, levels: FIB, shape: (p, d, ch) => {
      const [a, b] = p, x = Math.min(a.x, b.x), w = Math.max(a.x, b.x), out = { segs: [[a.x, a.y, b.x, b.y, 1]], texts: [], polys: [] }; let prev = null;
      for (const l of d.lv || FIB) { const y = b.y + (a.y - b.y) * l, price = d.p[1][1] + (d.p[0][1] - d.p[1][1]) * l; out.segs.push([x, y, w, y]); out.texts.push({ x: x + 4 * ch.U, y: y - 6 * ch.U, s: `${l} (${T.px(ch.m, price)})` }); if (prev != null) out.polys.push([[x, prev], [w, prev], [w, y], [x, y]]); prev = y; }
      return out;
    } },
    fibext: { name: 'Trend-based fib extension', icon: 'align-right', n: 3, levels: EXT, shape: (p, d, ch) => {
      if (p.length < 3) return { segs: [[p[0].x, p[0].y, p[1].x, p[1].y]] };
      const [a, b, c] = p, x = Math.min(b.x, c.x), w = Math.max(b.x, c.x) + 60 * ch.U, out = { segs: [[a.x, a.y, b.x, b.y, 1], [b.x, b.y, c.x, c.y, 1]], texts: [] };
      for (const l of d.lv || EXT) { const y = c.y + (b.y - a.y) * l, price = d.p[2][1] + (d.p[1][1] - d.p[0][1]) * l; out.segs.push([x, y, w, y]); out.texts.push({ x: x + 4 * ch.U, y: y - 6 * ch.U, s: `${l} (${T.px(ch.m, price)})` }); }
      return out;
    } },
    rect: { name: 'Supply / demand zone', icon: 'vector-square', n: 2, shape: ([a, b]) => ({ segs: [[a.x, a.y, b.x, a.y], [b.x, a.y, b.x, b.y], [b.x, b.y, a.x, b.y], [a.x, b.y, a.x, a.y]], polys: [[[a.x, a.y], [b.x, a.y], [b.x, b.y], [a.x, b.y]]] }) },
    brush: { name: 'Brush', icon: 'paintbrush', n: 0, shape: (p) => ({ segs: p.slice(1).map((q, i) => [p[i].x, p[i].y, q.x, q.y]) }) },
    text: { name: 'Text callout', icon: 'font', n: 1, shape: ([a], d, ch) => ({ segs: [], texts: [{ x: a.x, y: a.y, s: d.txt || 'Text', box: true }] }) },
    ruler: { name: 'Price & bar range', icon: 'ruler-combined', n: 2, shape: ([a, b], d, ch) => {
      const dp = d.p[1][1] - d.p[0][1], bars = Math.round(ch.iOf(d.p[1][0]) - ch.iOf(d.p[0][0])), m = mid(a, b);
      return { segs: [[a.x, a.y, b.x, a.y, 1], [a.x, b.y, b.x, b.y, 1], [m.x, a.y, m.x, b.y], [a.x, m.y, b.x, m.y]], polys: [[[a.x, a.y], [b.x, a.y], [b.x, b.y], [a.x, b.y]]], texts: [{ x: m.x, y: Math.min(a.y, b.y) - 12 * ch.U, center: true, box: true, s: `${dp > 0 ? '+' : ''}${T.px(ch.m, dp)} (${T.pct((dp / d.p[0][1]) * 100)})  ${bars} bars, ${T.span(Math.abs(d.p[1][0] - d.p[0][0]))}` }] };
    } },
    long: { name: 'Long position', icon: 'arrow-trend-up', n: 1, side: 1 },
    short: { name: 'Short position', icon: 'arrow-trend-down', n: 1, side: -1 },
  };
  // Position tools: anchors are entry, target (with right edge) and stop.
  for (const k of ['long', 'short']) TOOLS[k].shape = ([e, t, s], d, ch) => {
    const x = e.x, w = t.x, info = T.positionPlan(ch.m, d);
    return { segs: [[x, e.y, w, e.y]], polys: [], zones: [[x, e.y, w, t.y, C.up], [x, e.y, w, s.y, C.dn]], texts: [
      { x: (x + w) / 2, y: t.y + (t.y < e.y ? -11 : 11) * ch.U, s: `Target ${T.px(ch.m, d.p[1][1])}  ${T.pnl(info.reward)}`, center: true, box: true, color: C.up },
      { x: (x + w) / 2, y: s.y + (s.y < e.y ? -11 : 11) * ch.U, s: `Stop ${T.px(ch.m, d.p[2][1])}  ${T.pnl(-info.risk)}`, center: true, box: true, color: C.dn },
      { x: (x + w) / 2, y: e.y, s: `R:R ${info.rr.toFixed(2)}  Qty ${T.qty(info.qty)}`, center: true, box: true, color: C.t1 }] };
  };
  T.TOOLS = TOOLS;
  T.TOOL_GROUPS = [['trend', 'ray', 'ext', 'hline', 'hray', 'vline'], ['channel', 'fork'], ['fib', 'fibext'], ['rect', 'brush', 'text'], ['ruler'], ['long', 'short']];

  // Size from the trader's dollar risk; the same numbers go into the order ticket.
  T.positionPlan = (m, d) => {
    const [e, t, s] = d.p.map((x) => x[1]), per = Math.abs(T.profit(m, e, s, 1)) || 1e-9, qty = T.qtyFloor(m, (S.settings.riskCash || 100) / per);
    return { entry: e, target: t, stop: s, qty, risk: per * qty, reward: Math.abs(T.profit(m, e, t, 1)) * qty, rr: Math.abs(t - e) / (Math.abs(e - s) || 1e-9), side: d.k === 'long' ? 'buy' : 'sell' };
  };

  // ── store: one list per symbol, shared by every chart ─────────
  const history = {};
  const listOf = (sym) => (S.drawings[sym] = S.drawings[sym] || []);
  T.loadDrawings = async (sym) => { if (S.drawings[sym]) return; S.drawings[sym] = []; const r = await T.api('drawings', { symbol: sym }); if (r.ok && Array.isArray(r.data)) { S.drawings[sym] = r.data.filter((d) => TOOLS[d.k] && Array.isArray(d.p)); T.emit('drawings', sym); } };
  const remember = (sym) => { const h = (history[sym] = history[sym] || { undo: [], redo: [] }); h.undo.push(JSON.stringify(listOf(sym))); if (h.undo.length > 50) h.undo.shift(); h.redo = []; };
  const changed = (sym) => { T.emit('drawings', sym); T.later('draw' + sym, 800, async () => { const r = await T.api('saveDrawings', { symbol: sym, list: listOf(sym) }); if (!r.ok) T.toast({ kind: 'warning', text: r.err }); }); };
  T.undoDrawing = (sym, redo) => { const h = history[sym], from = redo ? h?.redo : h?.undo, to = redo ? h?.undo : h?.redo; if (!from?.length) return; to.push(JSON.stringify(listOf(sym))); S.drawings[sym] = JSON.parse(from.pop()); changed(sym); };
  T.clearDrawings = (sym) => { if (!listOf(sym).length) return; remember(sym); S.drawings[sym] = listOf(sym).filter((d) => d.lock); changed(sym); };

  // ── controller, one per chart ─────────────────────────────────
  T.Drawing = class {
    constructor(chart) { this.ch = chart; this.tool = null; this.live = null; this.sel = null; }
    get sym() { return this.ch.m?.s; }
    get list() { return listOf(this.sym); }
    selected() { return this.list.find((d) => d.id === this.sel) || null; }
    select(id) { if (this.sel === id) return; this.sel = id; this.ch.o.onSelect?.(this.selected()); this.ch.dirty(); }
    setTool(t) { this.tool = t; this.live = null; if (t) this.select(null); this.ch.dirty(); }
    cancel() { if (!this.live && !this.tool) return false; this.setTool(null); this.ch.o.onTool?.(null); return true; }

    px(p) { return { x: this.ch.x(this.ch.iOf(p[0])), y: this.ch.y(p[1]) }; }
    anchor(pt, free) {
      const ch = this.ch, i = Math.round(ch.i(pt.x)); let price = ch.p(pt.y);
      const c = ch.cs[i];
      if (S.settings.magnet && !free && c) { const near = [c.o, c.h, c.l, c.c].reduce((a, b) => (Math.abs(b - price) < Math.abs(a - price) ? b : a)); if (Math.abs(ch.y(near) - pt.y) < 22 * ch.U) price = near; }
      return [ch.tOf(i), T.round(ch.m, price)];
    }

    down(pt, e) {
      if (S.hideDrawings) return false;
      if (this.tool) {
        const def = TOOLS[this.tool], a = this.anchor(pt, this.tool === 'brush');
        if (!this.live) {
          this.live = { id: Date.now().toString(36) + Math.random().toString(36).slice(2, 5), k: this.tool, p: [a], c: def.side ? undefined : S.workspace.drawColor || T.DRAW_COLORS[0], w: 1.5 };
          if (def.levels) this.live.lv = (S.workspace['lv_' + this.tool] || def.levels).slice();
          if (def.side) { const cs = this.ch.cs, span = T.ind.atr(cs, 14).filter((x) => x != null).pop() || this.ch.m.tick * 20, t2 = this.ch.tOf(this.ch.i(pt.x) + 28); this.live.p.push([t2, T.round(this.ch.m, a[1] + def.side * span * 3)], [t2, T.round(this.ch.m, a[1] - def.side * span * 1.5)]); this.commit(); return true; }
          if (def.n === 1) { this.commit(); return true; }
          if (def.n > 1) this.live.p.push(a);
          this.stage = 1; this.pressed = pt;
        } else { this.live.p[this.live.p.length - 1] = a; this.advance(); }
        return true;
      }
      const hit = this.hit(pt);
      if (!hit) { this.select(null); return false; }
      this.select(hit.d.id);
      if (!hit.d.lock && !S.lockDrawings) this.grab = { d: hit.d, h: hit.h, from: this.anchor(pt, true), orig: JSON.stringify(hit.d.p), before: JSON.stringify(this.list), moved: false };
      return true;
    }
    advance() { const def = TOOLS[this.live.k]; if (this.live.p.length >= def.n) this.commit(); else this.live.p.push(this.live.p[this.live.p.length - 1]); }
    hover(pt) { if (this.live && TOOLS[this.live.k].n > 1) { this.live.p[this.live.p.length - 1] = this.anchor(pt); this.ch.dirty(); } }
    move(pt) {
      if (this.live) { if (this.live.k === 'brush') { const l = this.px(this.live.p[this.live.p.length - 1]); if (Math.hypot(l.x - pt.x, l.y - pt.y) > 4 * this.ch.U && this.live.p.length < 240) this.live.p.push([this.ch.tOf(this.ch.i(pt.x)), T.round(this.ch.m, this.ch.p(pt.y))]); } else this.hover(pt); return; }
      const g = this.grab; if (!g) return;
      const orig = JSON.parse(g.orig), to = this.anchor(pt, g.h == null); g.moved = true;
      if (g.h != null) {
        if (TOOLS[g.d.k].side) { const s = TOOLS[g.d.k].side, i = g.h, e = orig[0][1]; if (i === 0) g.d.p[0] = [Math.min(to[0], orig[1][0] - this.ch.sec), to[1]]; else { const dir = i === 1 ? s : -s; if ((to[1] - e) * dir > 0) g.d.p[i] = [orig[i][0], to[1]]; const t2 = Math.max(to[0], orig[0][0] + this.ch.sec * 2); g.d.p[1][0] = g.d.p[2][0] = t2; } } else g.d.p[g.h] = to;
      } else { const di = this.ch.iOf(to[0]) - this.ch.iOf(g.from[0]), dp = to[1] - g.from[1]; g.d.p = orig.map(([t, p]) => [this.ch.tOf(this.ch.iOf(t) + di), T.round(this.ch.m, p + dp)]); }
    }
    up(pt) {
      if (this.live) { if (this.live.k === 'brush') { if (this.live.p.length > 2) this.commit(); else this.live = null; } else if (this.pressed && Math.hypot(pt.x - this.pressed.x, pt.y - this.pressed.y) > 8 * this.ch.U && this.stage === 1) { this.stage = 2; this.advance(); } return; }
      if (this.grab?.moved) { const h = (history[this.sym] = history[this.sym] || { undo: [], redo: [] }); h.undo.push(this.grab.before); h.redo = []; changed(this.sym); this.ch.o.onSelect?.(this.selected()); }
      this.grab = null;
    }
    commit() {
      const d = this.live; this.live = null; remember(this.sym); this.list.push(d); this.tool = null; this.ch.o.onTool?.(null); this.select(d.id); changed(this.sym);
      if (d.k === 'text') this.ch.o.onText?.(d);
    }
    edit(patch) { const d = this.selected(); if (!d) return; remember(this.sym); Object.assign(d, patch); if (patch.lv) { S.workspace['lv_' + d.k] = patch.lv; T.saveWorkspace(); } if (patch.c) { S.workspace.drawColor = patch.c; T.saveWorkspace(); } changed(this.sym); this.ch.dirty(); }
    remove() { const d = this.selected(); if (!d || d.lock) return; remember(this.sym); S.drawings[this.sym] = this.list.filter((x) => x !== d); this.select(null); changed(this.sym); }

    shape(d) { return TOOLS[d.k].shape(d.p.map((p) => this.px(p)), d, this.ch); }
    hit(pt) {
      const R = 6 * this.ch.U;
      for (const d of this.list.slice().reverse()) {
        if (d.k !== 'brush') { const h = d.p.findIndex((p) => { const q = this.px(p); return Math.hypot(q.x - pt.x, q.y - pt.y) < R * 1.3; }); if (h >= 0 && (this.sel === d.id || TOOLS[d.k].n > 1)) return { d, h: TOOLS[d.k].n === 1 && !TOOLS[d.k].side ? null : h }; }
        const s = this.shape(d);
        const near = (s.segs || []).some(([x1, y1, x2, y2]) => { const L = (x2 - x1) ** 2 + (y2 - y1) ** 2, t = L ? Math.max(0, Math.min(1, ((pt.x - x1) * (x2 - x1) + (pt.y - y1) * (y2 - y1)) / L)) : 0; return Math.hypot(pt.x - x1 - t * (x2 - x1), pt.y - y1 - t * (y2 - y1)) < R; });
        const boxed = (s.zones || []).some(([x1, y1, x2, y2]) => pt.x > Math.min(x1, x2) && pt.x < Math.max(x1, x2) && pt.y > Math.min(y1, y2) && pt.y < Math.max(y1, y2));
        const label = d.k === 'text' && Math.abs(pt.y - this.px(d.p[0]).y) < 11 * this.ch.U && pt.x > this.px(d.p[0]).x - R && pt.x < this.px(d.p[0]).x + (d._w || 60);
        if (near || boxed || label) return { d, h: null };
      }
      return null;
    }
    cursor(pt) { if (this.tool) return 'crosshair'; const h = !S.hideDrawings && this.hit(pt); return h ? (h.h != null ? 'grab' : 'pointer') : null; }

    render(g) {
      if (S.hideDrawings || !this.sym) return;
      const U = this.ch.U;
      for (const d of this.list.concat(this.live ? [this.live] : [])) {
        if (d.p.length < 1) continue;
        const s = this.shape(d), color = d.c || C.t2;
        for (const [x1, y1, x2, y2, c] of s.zones || []) { g.fillStyle = T.alpha(c, 0.13); g.fillRect(x1, y1, x2 - x1, y2 - y1); g.strokeStyle = T.alpha(c, 0.5); g.lineWidth = 1; g.strokeRect(x1, y1, x2 - x1, y2 - y1); }
        g.fillStyle = T.alpha(color.startsWith('#') ? color : '#ffffff', 0.08); for (const poly of s.polys || []) { g.beginPath(); poly.forEach(([x, y], i) => (i ? g.lineTo(x, y) : g.moveTo(x, y))); g.fill(); }
        g.strokeStyle = color; g.lineWidth = (d.k === 'brush' ? d.w * 2 : d.w) * U; g.lineCap = 'round'; g.globalAlpha = d.k === 'brush' ? 0.7 : 1;
        for (const [x1, y1, x2, y2, dash] of s.segs || []) { g.setLineDash(dash ? [4 * U, 4 * U] : []); g.beginPath(); g.moveTo(x1, y1); g.lineTo(x2, y2); g.stroke(); }
        g.setLineDash([]); g.globalAlpha = 1; g.lineCap = 'butt'; g.font = this.ch.font(9.5, 600); g.textBaseline = 'middle';
        for (const t of s.texts || []) { const w = g.measureText(t.s).width, x = t.center ? t.x - w / 2 : t.right ? t.x - w : t.x; if (t.box) { g.fillStyle = 'rgba(12,12,15,.92)'; this.ch.box(g, x - 6 * U, t.y - 9 * U, w + 12 * U, 18 * U, 3 * U); g.fill(); if (d.k === 'text') d._w = w + 8 * U; } g.fillStyle = t.color || color; g.textAlign = 'left'; g.fillText(t.s, x, t.y); }
        if (this.sel === d.id && !d.lock && d.k !== 'brush') for (const p of d.p) { const q = this.px(p); g.beginPath(); g.arc(q.x, q.y, 4 * U, 0, 7); g.fillStyle = C.page; g.fill(); g.strokeStyle = C.t1; g.lineWidth = 1.4 * U; g.stroke(); }
      }
    }
  };
})();
