/* Wounded HUD: the clock, what is wrong, and the keys that work right now. Bottom centre, the view stays free. */
UI.view('downed', (() => {
  const t = UI.t;
  let root, s, at, raf, el;
  const digits = v => UI.clock(v).split('').map(ch => ch === ':' ? '<u>:</u>' : `<i>${ch}</i>`).join('');
  function tick() {
    raf = setTimeout(tick, 200);
    if (!s) return;
    const gone = (performance.now() - at) / 1000;
    const left = Math.max(0, s.left - gone * s.speed), dead = s.s === 'dead', wait = Math.max(0, s.respawn - gone);
    const show = dead ? wait : left, html = digits(show), c = el.querySelector('.clk');
    if (c.dataset.v !== html) { c.dataset.v = html; c.innerHTML = html; }
    el.classList.toggle('low', !dead && s.run && left < 45);
    const give = Math.max(0, s.giveUp - gone), call = Math.max(0, s.call - gone);
    const g = el.querySelector('[data-k=give]'), k = el.querySelector('[data-k=call]');
    if (g) { g.classList.toggle('off', dead ? wait > 0 : give > 0); g.querySelector('em').textContent = !dead && give > 0 ? Math.ceil(give) + 's' : ''; }
    if (k) { k.classList.toggle('off', call > 0); k.querySelector('em').textContent = call > 0 ? Math.ceil(call) + 's' : ''; }
  }
  const key = (k, label, id = '') => `<span class="k" data-k="${id}">${[].concat(k).map(x => `<kbd>${UI.esc(x)}</kbd>`).join('')}${UI.esc(label)}<em class="num"></em></span>`;
  function draw() {
    const dead = s.s === 'dead', arrest = s.s === 'arrest';
    const head = dead ? t('downed.dead') : arrest ? t(s.cpr ? 'downed.cpr' : 'downed.arrest') : s.stable ? t('downed.stable') : t('downed.bleeding');
    const inj = (s.injuries || []).map(i => `<span class="chip ${i.severity > 2 ? 'bad' : i.severity > 1 ? 'warn' : ''}">${UI.esc(t('region.' + i.region))} · ${UI.esc(t('injury.' + i.type))}</span>`).join('');
    el.className = `dn ${s.s} ${s.stable && !arrest && !dead ? 'ok' : ''}`;
    el.innerHTML = `<div class="top"><div class="clk" data-v=""></div><div class="tx"><b>${UI.esc(head)}</b><p>${UI.esc(t(dead ? 'downed.dead_text' : arrest ? 'downed.arrest_text' : s.on ? 'downed.carried' : s.stable ? 'downed.stable_text' : 'downed.bleeding_text'))}</p></div></div>
      ${inj && !dead ? `<div class="in">${inj}</div>` : ''}
      <div class="ks">${s.crawl ? key('W', t('downed.crawl')) + key('S', t('downed.stop')) + key(['A', 'D'], t('downed.turn')) : ''}${dead ? '' : key(s.keys.call, t('downed.call'), 'call')}${key(s.keys.give, dead ? t('downed.respawn', UI.money(s.fee)) : t('downed.give_up'), 'give')}</div><div class="hold"><i></i></div>`;
    clearTimeout(raf); tick();
  }
  return {
    through: true,
    open(_, r) { root = r; el = UI.el('<div class="dn"></div>'); root.append(el); },
    close() { clearTimeout(raf); s = null; },
    msg: { state(d) { s = d; at = performance.now(); draw(); }, hold(p) { const h = el.querySelector('.hold i'); if (h) h.style.width = UI.clamp(p, 0, 1) * 100 + '%'; } },
    async preview(q) {
      await UI.open('downed');
      const st = q.get('stage') || 'wounded';
      this.msg.state({ s: st === 'stable' ? 'wounded' : st, left: 154, speed: st === 'wounded' ? 1.6 : 0, run: st === 'wounded', stable: st === 'stable', crawl: st === 'wounded' || st === 'stable', respawn: 73, giveUp: 24, call: 0, fee: 500, keys: { call: 'G', give: 'E' }, injuries: [{ region: 'chest', type: 'gunshot', severity: 3 }, { region: 'l_leg', type: 'fracture', severity: 2 }] });
    },
  };
})());
