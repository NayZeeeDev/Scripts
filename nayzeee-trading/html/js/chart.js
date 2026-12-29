/* Canvas chart: candles, panes, overlays, order lines, crosshair. Draws only when something changed. */
(() => {
  const S = T.state;
  const C = { up: '#08afa2', dn: '#e5484d', warn: '#f0b43c', t1: '#F4F6F8', t2: 'rgba(255,255,255,.62)', t3: 'rgba(255,255,255,.38)', grid: 'rgba(255,255,255,.04)', line: 'rgba(255,255,255,.09)', page: '#07080A', tag: '#22222a' };
  T.chartColors = C;
  T.CHART_TYPES = [['candles', 'Candles'], ['hollow', 'Hollow candles'], ['heikin', 'Heikin-Ashi'], ['bars', 'OHLC bars'], ['line', 'Line'], ['area', 'Area']];
  const RIGHT_PAD = 6, MIN_BAR = 1.5, MAX_BAR = 60, KEEP = 1500;

  const nice = (range, target) => { const raw = range / target, mag = 10 ** Math.floor(Math.log10(raw)), n = raw / mag; return (n < 1.5 ? 1 : n < 3 ? 2 : n < 7 ? 5 : 10) * mag; };
  const alpha = (hex, a) => { const n = parseInt(hex.slice(1), 16); return `rgba(${n >> 16},${(n >> 8) & 255},${n & 255},${a})`; };
  T.alpha = alpha;

  class Chart {
    constructor(host, opts = {}) {
      this.host = host; this.o = opts;
      this.base = host.appendChild(document.createElement('canvas')); this.g = this.base.getContext('2d');
      this.over = host.appendChild(document.createElement('canvas')); this.og = this.over.getContext('2d');
      this.cs = []; this.m = null; this.tf = '5m'; this.type = opts.type || 'candles'; this.inds = opts.inds || [];
      this.barW = 8; this.offset = 0; this.auto = true; this.lo = 0; this.hi = 1; this.lines = []; this.cross = null; this.version = 0; this.memo = {};
      this.draw2 = T.Drawing ? new T.Drawing(this) : null;
      this.ro = new ResizeObserver(() => this.resize()); this.ro.observe(host);
      this.bind();
    }

    destroy() { this.ro.disconnect(); cancelAnimationFrame(this.raf); this.off.forEach((f) => f()); this.base.remove(); this.over.remove(); }

    resize() {
      const w = this.host.clientWidth, h = this.host.clientHeight; if (!w || !h) return;
      const k = window.devicePixelRatio || 1;
      this.W = w; this.H = h; this.U = T.u(); this.k = k;
      for (const cv of [this.base, this.over]) { cv.width = Math.round(w * k); cv.height = Math.round(h * k); }
      this.render();
    }

    dirty() { if (!this.raf) this.raf = requestAnimationFrame(() => { this.raf = 0; this.render(); }); }

    // ── data ────────────────────────────────────────────────
    setData(m, tf, rows, keepView) {
      this.m = m; this.tf = tf; this.sec = T.TF[tf];
      this.cs = rows.map((r) => (Array.isArray(r) ? { t: r[0], o: r[1], h: r[2], l: r[3], c: r[4], v: r[5] || 0, d: r[6] || 0 } : r));
      if (!keepView) { this.offset = 0; this.auto = true; }
      this.version++; this.lastVol = m.q.vol; this.lastDelta = m.q.delta;
      this.dirty();
    }

    // Applies the newest trade; volume and delta arrive as day totals.
    update(t) {
      const m = this.m, n = this.cs.length; if (!m || !n) return;
      const p = m.q.last, dv = Math.max(0, m.q.vol - this.lastVol), dd = m.q.vol < this.lastVol ? 0 : m.q.delta - this.lastDelta;
      this.lastVol = m.q.vol; this.lastDelta = m.q.delta;
      if (!m.q.fresh || (!dv && this.cs[n - 1].c === p)) return this.dirty();   // the countdown still moves
      const b = T.bucket(t, this.sec), c = this.cs[n - 1];
      if (b > c.t) {
        this.cs.push({ t: b, o: p, h: p, l: p, c: p, v: dv, d: dd });
        if (this.offset > 0) this.offset++;
        if (this.cs.length > KEEP) this.cs.shift();
      } else { c.h = Math.max(c.h, p); c.l = Math.min(c.l, p); c.c = p; c.v += dv; c.d += dd; }
      this.version++; this.dirty();
    }

    computed(x) {
      const key = x.id + JSON.stringify(x.p) + x.c, hit = this.memo[key];
      if (hit && hit.v === this.version && hit.m === this.m) return hit.r;
      const r = T.ind.DEF[x.id].compute(this.cs, x.p, x.c, this.m);
      this.memo[key] = { v: this.version, m: this.m, r };
      return r;
    }

    // ── geometry ────────────────────────────────────────────
    get plotW() { return this.W - 62 * this.U; }
    get bar() { return this.barW * this.U; }
    x(i) { return this.plotW - (RIGHT_PAD + 0.5) * this.bar - (this.cs.length - 1 - this.offset - i) * this.bar; }
    i(x) { return this.cs.length - 1 - this.offset - (this.plotW - (RIGHT_PAD + 0.5) * this.bar - x) / this.bar; }
    y(p) { return this.top + ((this.hi - p) / (this.hi - this.lo)) * (this.bot - this.top); }
    p(y) { return this.hi - ((y - this.top) / (this.bot - this.top)) * (this.hi - this.lo); }
    // time <-> bar index; extrapolates past both ends so drawings can live in the future
    iOf(t) {
      const cs = this.cs, n = cs.length; if (!n) return 0;
      if (t >= cs[n - 1].t) return n - 1 + (t - cs[n - 1].t) / this.sec;
      if (t <= cs[0].t) return (t - cs[0].t) / this.sec;
      let a = 0, b = n - 1; while (b - a > 1) { const k = (a + b) >> 1; if (cs[k].t <= t) a = k; else b = k; }
      return a + (t - cs[a].t) / (cs[b].t - cs[a].t);
    }
    tOf(i) { const cs = this.cs, n = cs.length, k = Math.round(i); if (!n) return 0; if (k > n - 1) return cs[n - 1].t + (k - n + 1) * this.sec; if (k < 0) return cs[0].t + k * this.sec; return cs[k].t; }

    at(e) { const r = this.base.getBoundingClientRect(); return { x: e.clientX - r.left, y: e.clientY - r.top }; }
    lineAt(y) { return this.lines.find((l) => l.drag && Math.abs(this.y(l.price) - y) < 5 * this.U); }

    // ── input ───────────────────────────────────────────────
    bind() {
      let act = null;
      const cv = this.base, on = (el, ev, fn, o) => { el.addEventListener(ev, fn, o); (this.off = this.off || []).push(() => el.removeEventListener(ev, fn, o)); };
      on(cv, 'wheel', (e) => {
        e.preventDefault();
        const { x } = this.at(e), i = this.i(x);
        this.barW = Math.max(MIN_BAR, Math.min(MAX_BAR, this.barW * (e.deltaY < 0 ? 1.13 : 1 / 1.13)));
        if (this.offset > 0 || x < this.plotW * 0.6) this.offset = this.clampOffset(this.offset + this.i(x) - i);
        this.offset = this.clampOffset(this.offset);
        this.dirty();
      }, { passive: false });
      on(cv, 'mousedown', (e) => {
        this.o.onActive?.();
        if (e.button) return;
        const p = this.at(e);
        if (p.x > this.plotW) { act = { k: 'scale', y: p.y, lo: this.lo, hi: this.hi }; return; }
        const inPrice = p.y < this.priceBottom;
        if (inPrice && this.draw2?.down(p, e)) { act = { k: 'draw' }; return; }
        const line = inPrice && this.lineAt(p.y);
        if (line) { act = { k: 'line', line, from: line.price }; return; }
        act = { k: 'pan', x: p.x, y: p.y, off: this.offset, lo: this.lo, hi: this.hi };
      });
      on(window, 'mousemove', (e) => {
        if (!act) return;
        const p = this.at(e);
        if (act.k === 'scale') { const f = Math.exp((p.y - act.y) / (180 * this.U)), mid = (act.lo + act.hi) / 2, half = ((act.hi - act.lo) / 2) * f; this.auto = false; this.lo = mid - half; this.hi = mid + half; this.o.onAuto?.(); }
        if (act.k === 'pan') {
          this.offset = this.clampOffset(act.off + (p.x - act.x) / this.bar);
          if (!this.auto) { const d = ((p.y - act.y) / (this.bot - this.top)) * (act.hi - act.lo); this.lo = act.lo + d; this.hi = act.hi + d; }
        }
        if (act.k === 'line') { act.line.price = T.round(this.m, this.p(p.y)); act.line.moving = true; }
        if (act.k === 'draw') this.draw2.move(p, e);
        this.dirty();
      });
      on(window, 'mouseup', (e) => {
        if (!act) return;
        const a = act; act = null;
        if (a.k === 'line') { a.line.moving = false; if (a.line.price !== a.from) a.line.drag(a.line.price, a.from); }
        if (a.k === 'draw') this.draw2.up(this.at(e), e);
        this.dirty();
      });
      on(cv, 'mousemove', (e) => {
        const p = this.at(e); this.hover = p;
        if (!act) {
          this.draw2?.hover(p, e);
          cv.style.cursor = p.x > this.plotW ? 'ns-resize' : p.y < this.priceBottom && this.lineAt(p.y) ? 'ns-resize' : this.draw2?.cursor(p) || 'crosshair';
        }
        this.cross = { t: this.tOf(this.i(Math.min(p.x, this.plotW))), y: p.y }; this.o.onCross?.(this.cross.t, p.y < this.priceBottom ? this.p(p.y) : null);
        this.renderOver();
      });
      on(cv, 'mouseleave', () => { this.hover = this.cross = null; this.o.onCross?.(null); this.renderOver(); this.legend(); });
      on(cv, 'dblclick', (e) => { const p = this.at(e); if (p.x > this.plotW || !this.draw2?.tool) { this.auto = true; if (p.x <= this.plotW) { this.offset = 0; } this.o.onAuto?.(); this.dirty(); } });
      on(cv, 'contextmenu', (e) => { e.preventDefault(); const p = this.at(e); if (this.draw2?.cancel()) return this.dirty(); if (p.x < this.plotW && p.y < this.priceBottom) this.o.onContext?.(T.round(this.m, this.p(p.y)), e); });
    }
    clampOffset(v) { return Math.max(-40, Math.min(Math.max(0, this.cs.length - 10), v)); }
    // crosshair mirrored from another chart
    mirror(t, price) { this.cross = t == null ? null : { t, price }; this.renderOver(); }

    // ── rendering ───────────────────────────────────────────
    font(size, weight = 500) { return `${weight} ${size * this.U}px LexendDigits, Lexend, sans-serif`; }

    render() {
      const { g, W, H, U, cs } = this; if (!W) return;
      g.setTransform(this.k, 0, 0, this.k, 0, 0); g.clearRect(0, 0, W, H);
      const PW = this.plotW, axisY = H - 20 * U;
      const panes = this.inds.filter((x) => T.ind.DEF[x.id].pane);
      const paneH = panes.length ? Math.min(92 * U, (axisY * 0.52) / panes.length) : 0;
      this.priceBottom = axisY - paneH * panes.length; this.top = 24 * U; this.bot = this.priceBottom - 10 * U;
      if (!cs.length || !this.m) return this.renderOver();

      const shown = this.type === 'heikin' ? T.ind.heikin(cs) : cs;
      const i0 = Math.max(0, Math.floor(this.i(0))), i1 = Math.min(cs.length - 1, Math.ceil(this.i(PW)));
      this.i0 = i0; this.i1 = i1;
      if (this.auto && !this.lines.some((l) => l.moving)) {
        let lo = Infinity, hi = -Infinity;
        for (let i = i0; i <= i1; i++) { if (shown[i].h > hi) hi = shown[i].h; if (shown[i].l < lo) lo = shown[i].l; }
        // keep nearby order lines visible without squashing the candles
        const reach = (hi - lo) * 0.7, top = hi + reach, low = lo - reach;
        for (const l of this.lines) if (l.price <= top && l.price >= low) { hi = Math.max(hi, l.price); lo = Math.min(lo, l.price); }
        if (hi > -Infinity) { const pad = Math.max((hi - lo) * 0.1, this.m.tick * 4); this.lo = lo - pad; this.hi = hi + pad; }
      }

      g.save(); g.beginPath(); g.rect(0, 0, PW, this.priceBottom); g.clip();
      this.shade(i0, i1);
      this.gridLines(PW);
      const over = this.inds.filter((x) => !T.ind.DEF[x.id].pane).map((x) => this.computed(x));
      for (const r of over) this.under(r, i0, i1);
      this.price(shown, i0, i1);
      for (const r of over) this.overlay(r, i0, i1, (p) => this.y(p));
      this.draw2?.render(g);
      g.restore();

      this.tags = [];
      this.priceAxis(PW);
      for (const r of over) for (const l of r.levels2 || []) this.level(l.p, l.color, l.label, [2 * U, 3 * U]);
      this.orderLines();
      this.lastPrice(cs[cs.length - 1]);
      this.paneList = [];
      panes.forEach((x, n) => this.pane(x, this.priceBottom + n * paneH, paneH, i0, i1));
      this.timeAxis(i0, i1, axisY);
      this.paintTags();
      this.legend();
      this.renderOver();
    }

    shade(i0, i1) {
      if (this.sec > 3600 || T.cls(this.m).always || !S.cfg.sessions.enabled) return;
      const { g } = this, b = this.bar;
      for (let i = i0; i <= i1; i++) { const s = T.sessionOf(this.cs[i].t); if (s === 'open') continue; g.fillStyle = s === 'pre' ? 'rgba(240,180,60,.045)' : 'rgba(88,166,255,.05)'; g.fillRect(this.x(i) - b / 2, 0, b + 0.5, this.priceBottom); }
    }

    gridLines(PW) {
      const { g } = this; this.stepP = Math.max(this.m.tick, nice(this.hi - this.lo, Math.max(3, (this.bot - this.top) / (52 * this.U))));
      g.strokeStyle = C.grid; g.lineWidth = 1; g.beginPath();
      for (let p = Math.ceil(this.lo / this.stepP) * this.stepP; p < this.hi; p += this.stepP) { const y = Math.round(this.y(p)) + 0.5; g.moveTo(0, y); g.lineTo(PW, y); }
      g.stroke();
    }

    price(cs, i0, i1) {
      const { g } = this, w = Math.max(1, Math.floor(this.bar * 0.68)), type = this.type;
      if (type === 'line' || type === 'area') {
        g.beginPath(); for (let i = i0; i <= i1; i++) { const x = this.x(i), y = this.y(cs[i].c); i === i0 ? g.moveTo(x, y) : g.lineTo(x, y); }
        g.strokeStyle = C.up; g.lineWidth = 1.6 * this.U; g.stroke();
        if (type === 'area') { const f = g.createLinearGradient(0, this.top, 0, this.priceBottom); f.addColorStop(0, alpha(C.up, 0.28)); f.addColorStop(1, alpha(C.up, 0)); g.lineTo(this.x(i1), this.priceBottom); g.lineTo(this.x(i0), this.priceBottom); g.closePath(); g.fillStyle = f; g.fill(); }
        return;
      }
      for (const up of [true, false]) {
        g.strokeStyle = g.fillStyle = up ? C.up : C.dn; g.lineWidth = 1;
        g.beginPath();
        for (let i = i0; i <= i1; i++) {
          const c = cs[i];
          // hollow candles colour by close-to-close and fill by open-to-close
          const rising = type === 'hollow' ? c.c >= (cs[i - 1] || c).c : c.c >= c.o; if (rising !== up) continue;
          const x = Math.round(this.x(i)), o = Math.round(this.y(c.o)), k = Math.round(this.y(c.c)), top = Math.min(o, k), h = Math.max(1, Math.abs(o - k)), left = x - Math.floor(w / 2);
          if (type === 'bars') { const t = Math.max(2, w / 2); g.moveTo(x + 0.5, this.y(c.h)); g.lineTo(x + 0.5, this.y(c.l)); g.moveTo(x - t, o + 0.5); g.lineTo(x + 0.5, o + 0.5); g.moveTo(x + 0.5, k + 0.5); g.lineTo(x + t, k + 0.5); continue; }
          g.moveTo(x + 0.5, this.y(c.h)); g.lineTo(x + 0.5, top); g.moveTo(x + 0.5, top + h); g.lineTo(x + 0.5, this.y(c.l));
          if (type === 'hollow' && c.c >= c.o && w > 2) g.rect(left + 0.5, top + 0.5, w - 1, Math.max(1, h - 1)); else g.fillRect(left, top, w, h);
        }
        g.stroke();
      }
    }

    path(v, i0, i1, y) { const { g } = this; let pen = false; g.beginPath(); for (let i = i0; i <= i1; i++) { if (v[i] == null) { pen = false; continue; } const X = this.x(i), Y = y(v[i]); pen ? g.lineTo(X, Y) : g.moveTo(X, Y); pen = true; } }

    under(r, i0, i1) {
      const { g } = this, end = i1 + 40;
      for (const f of r.fills || []) for (let i = i0; i < end; i++) {
        if (f.a[i] == null || f.b[i] == null || f.a[i + 1] == null || f.b[i + 1] == null) continue;
        g.fillStyle = alpha(f.color2 && f.a[i] < f.b[i] ? f.color2 : f.color, f.alpha);
        g.beginPath(); g.moveTo(this.x(i), this.y(f.a[i])); g.lineTo(this.x(i + 1) + 0.4, this.y(f.a[i + 1])); g.lineTo(this.x(i + 1) + 0.4, this.y(f.b[i + 1])); g.lineTo(this.x(i), this.y(f.b[i])); g.fill();
      }
      for (const b of r.boxes || []) { if (b.to < i0 || b.from > i1) continue; const x = this.x(b.from), w = this.x(b.to) - x, y = this.y(b.hi), h = this.y(b.lo) - y; g.fillStyle = alpha(b.color, 0.07); g.fillRect(x, y, w, h); g.strokeStyle = alpha(b.color, 0.55); g.strokeRect(x, y, w, h); }
    }

    overlay(r, i0, i1, y) {
      const { g, U } = this;
      for (const l of r.lines || []) { g.globalAlpha = l.a || 1; g.strokeStyle = l.color; g.lineWidth = (l.w || 1.2) * U; g.setLineDash(l.dash ? [4 * U, 3 * U] : []); this.path(l.v, i0, Math.min(l.v.length - 1, i1 + 40), y); g.stroke(); }
      g.globalAlpha = 1; g.setLineDash([]);
      for (const d of r.dots || []) { g.fillStyle = d.color; for (let i = i0; i <= i1; i++) if (d.v[i] != null) { g.beginPath(); g.arc(this.x(i), y(d.v[i]), Math.max(1, Math.min(2.2, this.barW / 4)) * U, 0, 7); g.fill(); } }
    }

    pane(x, y0, h, i0, i1) {
      const { g, U } = this, r = this.computed(x), PW = this.plotW;
      let lo = r.range ? r.range[0] : Infinity, hi = r.range ? r.range[1] : -Infinity;
      if (!r.range) for (const v of [...(r.lines || []).map((l) => l.v), r.hist?.v].filter(Boolean)) for (let i = i0; i <= i1; i++) if (v[i] != null) { lo = Math.min(lo, v[i]); hi = Math.max(hi, v[i]); }
      if (r.zero) lo = 0;
      if (r.signed) { hi = Math.max(Math.abs(lo), Math.abs(hi)); lo = -hi; }
      if (!Number.isFinite(lo) || hi === lo) { lo = (Number.isFinite(lo) ? lo : 0) - 1; hi = lo + 2; }
      const a = y0 + 16 * U, b = y0 + h - 5 * U, Y = (v) => a + ((hi - v) / (hi - lo)) * (b - a);
      g.strokeStyle = C.line; g.lineWidth = 1; g.beginPath(); g.moveTo(0, Math.round(y0) + 0.5); g.lineTo(this.W, Math.round(y0) + 0.5); g.stroke();
      g.save(); g.beginPath(); g.rect(0, y0, PW, h); g.clip();
      g.strokeStyle = 'rgba(255,255,255,.12)'; g.setLineDash([3 * U, 3 * U]); for (const l of r.levels || []) { g.beginPath(); g.moveTo(0, Y(l)); g.lineTo(PW, Y(l)); g.stroke(); } g.setLineDash([]);
      if (r.hist) { const w = Math.max(1, this.bar * 0.68), z = Y(Math.max(lo, 0)); g.globalAlpha = 0.6; for (let i = i0; i <= i1; i++) if (r.hist.v[i] != null) { const k = Y(r.hist.v[i]); g.fillStyle = r.hist.color[i]; g.fillRect(this.x(i) - w / 2, Math.min(k, z), w, Math.max(1, Math.abs(z - k))); } g.globalAlpha = 1; }
      this.overlay(r, i0, i1, Y);
      const fmt = r.fmt || ((v) => (r.digits != null ? v.toFixed(r.digits) : T.px(this.m, v)));
      const j = Math.max(i0, Math.min(this.cs.length - 1, this.cross ? Math.round(this.iOf(this.cross.t)) : this.cs.length - 1));
      g.font = this.font(9.5); g.textBaseline = 'middle'; g.textAlign = 'left'; g.fillStyle = C.t3; let tx = 9 * U; const name = T.ind.label(x); g.fillText(name, tx, y0 + 9 * U); tx += g.measureText(name).width + 8 * U;
      const vals = (r.hist ? [{ v: r.hist.v, color: C.t2 }] : []).concat(r.lines || []);
      for (const l of vals) { if (l.v[j] == null) continue; const s = fmt(l.v[j]); g.fillStyle = l.color; g.fillText(s, tx, y0 + 9 * U); tx += g.measureText(s).width + 8 * U; }
      g.restore();
      g.fillStyle = C.t3; g.font = this.font(9); g.fillText(fmt(hi), PW + 7 * U, a + 2 * U); if (h > 50 * U) g.fillText(fmt(lo), PW + 7 * U, b - 3 * U);
      this.paneList.push({ y0, h, inv: (y) => fmt(hi - ((y - a) / (b - a)) * (hi - lo)) });
    }

    priceAxis(PW) {
      const { g, U } = this; g.font = this.font(9.5); g.fillStyle = C.t3; g.textAlign = 'left'; g.textBaseline = 'middle';
      for (let p = Math.ceil(this.lo / this.stepP) * this.stepP; p < this.hi; p += this.stepP) { const y = this.y(p); if (y > 8 * U && y < this.priceBottom - 6 * U) g.fillText(T.px(this.m, p), PW + 7 * U, y); }
      g.strokeStyle = C.line; g.beginPath(); g.moveTo(Math.round(PW) + 0.5, 0); g.lineTo(Math.round(PW) + 0.5, this.H); g.stroke();
    }

    timeAxis(i0, i1, y) {
      const { g, U } = this, step = Math.max(1, Math.ceil((74 * U) / this.bar)), units = [1, 2, 3, 5, 6, 10, 12, 15, 20, 30, 48, 60, 72, 120, 240, 480]; const every = units.find((u) => u >= step) || step;
      g.strokeStyle = C.line; g.beginPath(); g.moveTo(0, Math.round(y) + 0.5); g.lineTo(this.W, Math.round(y) + 0.5); g.stroke();
      g.font = this.font(9.5); g.fillStyle = C.t3; g.textAlign = 'center'; g.textBaseline = 'middle'; let last = -99;
      for (let i = i0; i <= i1; i++) {
        const t = this.cs[i].t, slot = Math.floor((t + T.shift()) / this.sec), x = this.x(i); if (slot % every && !(i && T.day(t) !== T.day(this.cs[i - 1].t) && this.sec < 86400)) continue; if (x - last < 56 * U || x < 20 * U || x > this.plotW - 20 * U) continue; last = x;
        const fresh = i && T.day(t) !== T.day(this.cs[i - 1].t);
        g.fillStyle = fresh ? C.t2 : C.t3; g.fillText(this.sec >= 14400 || fresh ? T.date(t) : T.time(t), x, y + 10 * U);
      }
    }

    level(p, color, label, dash, opts = {}) {
      if (p == null || p > this.hi || p < this.lo) return; const { g, U } = this, y = Math.round(this.y(p)) + 0.5;
      g.strokeStyle = color; g.lineWidth = opts.w || 1; g.setLineDash(dash || []); g.globalAlpha = 0.85; g.beginPath(); g.moveTo(0, y); g.lineTo(this.plotW, y); g.stroke(); g.globalAlpha = 1; g.setLineDash([]);
      if (label) {
        g.font = this.font(9.5, 600); const w = g.measureText(label).width + 12 * U; let x = (opts.right ? this.plotW - w - 6 * U : 8 * U);
        for (const s of this.slots || []) if (Math.abs(s.y - y) < 17 * U && x < s.x + s.w + 4 * U && x + w > s.x) x = s.x + s.w + 4 * U;
        (this.slots = this.slots || []).push({ x, y, w });
        g.fillStyle = C.page; g.strokeStyle = color; this.box(g, x, y - 8 * U, w, 16 * U, 3 * U); g.fill(); g.stroke(); g.fillStyle = color; g.textAlign = 'left'; g.textBaseline = 'middle'; g.fillText(label, x + 6 * U, y);
      }
      this.tags.push({ y, text: T.px(this.m, p), bg: color, fg: opts.fg || '#050607' });
    }

    orderLines() { this.slots = []; for (const l of this.lines) this.level(l.price, l.color, l.label + (l.moving ? '  ' + T.px(this.m, l.price) : ''), l.solid ? [] : [6 * this.U, 4 * this.U], { fg: l.fg, w: l.moving ? 2 : 1 }); }

    lastPrice(c) {
      const { g, U } = this, y = Math.round(this.y(c.c)) + 0.5, col = c.c >= c.o ? C.up : C.dn;
      if (y > 0 && y < this.priceBottom) { g.strokeStyle = col; g.setLineDash([2 * U, 3 * U]); g.beginPath(); g.moveTo(0, y); g.lineTo(this.plotW, y); g.stroke(); g.setLineDash([]); }
      if (y < 8 * U || y > this.priceBottom - 8 * U) return;
      const left = this.o.replay ? null : c.t + this.sec - S.t;
      this.tags.push({ y, text: T.px(this.m, c.c), sub: left > 0 && this.sec < 86400 ? T.span(left) : null, bg: col, fg: col === C.up ? '#02110f' : '#fff', top: true });
    }

    paintTags() {
      const { g, U } = this; g.textAlign = 'left'; g.textBaseline = 'middle';
      this.tags.sort((a, b) => (a.top ? 1 : 0) - (b.top ? 1 : 0));
      for (const t of this.tags) { const h = (t.sub ? 28 : 16) * U; g.fillStyle = t.bg; this.box(g, this.plotW + 2 * U, t.y - 8 * U, 58 * U, h, 2 * U); g.fill(); g.fillStyle = t.fg; g.font = this.font(9.5, 600); g.fillText(t.text, this.plotW + 7 * U, t.y); if (t.sub) { g.font = this.font(8.5, 500); g.fillText(t.sub, this.plotW + 7 * U, t.y + 11 * U); } }
    }

    renderOver() {
      const { og: g, U } = this; if (!this.W) return;
      g.setTransform(this.k, 0, 0, this.k, 0, 0); g.clearRect(0, 0, this.W, this.H);
      const c = this.cross; if (!c || !this.cs.length) return;
      const x = Math.round(this.x(Math.round(this.iOf(c.t)))) + 0.5, y = c.y != null ? c.y : c.price != null ? this.y(c.price) : null, axisY = this.H - 20 * U;
      g.strokeStyle = 'rgba(255,255,255,.3)'; g.lineWidth = 1; g.setLineDash([3 * U, 3 * U]); g.beginPath(); if (x < this.plotW) { g.moveTo(x, 0); g.lineTo(x, axisY); } if (y != null && y < axisY) { g.moveTo(0, Math.round(y) + 0.5); g.lineTo(this.plotW, Math.round(y) + 0.5); } g.stroke(); g.setLineDash([]);
      g.font = this.font(9.5, 600); g.textBaseline = 'middle';
      if (y != null && y < axisY) { const pane = (this.paneList || []).find((p) => y >= p.y0 && y < p.y0 + p.h), text = pane ? pane.inv(y) : T.px(this.m, this.p(y)); g.fillStyle = C.tag; this.box(g, this.plotW + 2 * U, y - 8 * U, 58 * U, 16 * U, 2 * U); g.fill(); g.fillStyle = C.t1; g.textAlign = 'left'; g.fillText(text, this.plotW + 7 * U, y); }
      if (x < this.plotW) { const text = this.sec >= 14400 ? T.date(c.t) + ' ' + T.time(c.t) : T.time(c.t), w = g.measureText(text).width + 12 * U; g.fillStyle = C.tag; this.box(g, x - w / 2, axisY + 2 * U, w, 16 * U, 2 * U); g.fill(); g.fillStyle = C.t1; g.textAlign = 'center'; g.fillText(text, x, axisY + 10 * U); }
      if (this.hover) this.legend();
    }

    legend() {
      if (!this.o.onLegend || !this.cs.length) return;
      const j = this.cross ? Math.max(0, Math.min(this.cs.length - 1, Math.round(this.iOf(this.cross.t)))) : this.cs.length - 1;
      const vals = this.inds.filter((x) => !T.ind.DEF[x.id].pane).map((x) => { const r = this.computed(x); return { name: T.ind.label(x), parts: [...(r.lines || []), ...(r.dots || [])].slice(0, 3).map((l) => ({ v: l.v[j], color: l.color })) }; });
      this.o.onLegend(this.cs[j], this.cs[j - 1], vals);
    }

    box(g, x, y, w, h, r) { g.beginPath(); g.roundRect ? g.roundRect(x, y, w, h, r) : g.rect(x, y, w, h); }
  }
  T.Chart = Chart;

  // ── small charts ──────────────────────────────────────────────
  T.spark = (v) => { if (!v || v.length < 2) return '<svg></svg>'; const lo = Math.min(...v), hi = Math.max(...v), s = hi - lo || 1; return `<svg viewBox="0 0 100 40" preserveAspectRatio="none"><polyline fill="none" stroke="${v[v.length - 1] >= v[0] ? C.up : C.dn}" stroke-width="1.5" vector-effect="non-scaling-stroke" points="${v.map((x, i) => `${((i / (v.length - 1)) * 100).toFixed(1)},${(37 - ((x - lo) / s) * 34).toFixed(1)}`).join(' ')}"/></svg>`; };

  // Line with zero baseline and hover readout. series: [{ v, label }]
  T.curve = (host, series, fmt, color = C.up) => {
    host.innerHTML = '<canvas></canvas>'; const cv = host.firstChild; let hover = null;
    const draw = () => {
      const w = host.clientWidth, h = host.clientHeight, k = devicePixelRatio || 1, U = T.u(), g = cv.getContext('2d'); if (!w || !series.length) return; cv.width = w * k; cv.height = h * k; g.scale(k, k);
      const v = series.map((s) => s.v); let lo = Math.min(0, ...v), hi = Math.max(0, ...v); if (hi === lo) hi = lo + 1; const pad = (hi - lo) * 0.1; lo -= lo < 0 ? pad : 0; hi += hi > 0 ? pad : 0;
      const R = 58 * U, X = (i) => (v.length > 1 ? (i / (v.length - 1)) * (w - R) : (w - R) / 2), Y = (p) => 4 * U + ((hi - p) / (hi - lo)) * (h - 8 * U);
      g.strokeStyle = C.line; g.beginPath(); g.moveTo(0, Y(0)); g.lineTo(w - R, Y(0)); g.stroke(); g.font = `500 ${9.5 * U}px LexendDigits, Lexend`; g.fillStyle = C.t3; g.textBaseline = 'middle'; [hi, 0, lo].forEach((p, i, a) => { if (a.indexOf(p) === i && (p === 0 || Math.abs(Y(p) - Y(0)) > 12 * U)) g.fillText(fmt(p), w - R + 7 * U, Math.max(7 * U, Math.min(h - 7 * U, Y(p)))); });
      g.beginPath(); v.forEach((p, i) => (i ? g.lineTo(X(i), Y(p)) : g.moveTo(X(i), Y(p)))); g.strokeStyle = color; g.lineWidth = 1.7 * U; g.stroke(); g.lineTo(X(v.length - 1), Y(0)); g.lineTo(X(0), Y(0)); g.fillStyle = alpha(color, 0.12); g.fill();
      if (hover != null) { const i = Math.max(0, Math.min(v.length - 1, Math.round((hover / (w - R)) * (v.length - 1)))), t = `${series[i].label}  ${fmt(v[i])}`; g.fillStyle = color; g.beginPath(); g.arc(X(i), Y(v[i]), 3 * U, 0, 7); g.fill(); g.font = `600 ${10 * U}px LexendDigits, Lexend`; const tw = g.measureText(t).width + 12 * U, tx = Math.min(w - tw, Math.max(0, X(i) - tw / 2)), ty = Y(v[i]) > h / 2 ? 2 * U : h - 20 * U; g.fillStyle = C.tag; g.fillRect(tx, ty, tw, 18 * U); g.fillStyle = C.t1; g.fillText(t, tx + 6 * U, ty + 9 * U); }
    };
    cv.onmousemove = (e) => { hover = e.clientX - cv.getBoundingClientRect().left; draw(); }; cv.onmouseleave = () => { hover = null; draw(); };
    requestAnimationFrame(draw); return draw;
  };
})();
