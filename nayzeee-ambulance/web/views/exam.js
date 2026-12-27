/* Examination: every region is labelled on the real body with what was found; the selected one says what to do. */
UI.view('exam', (() => {
  const t = UI.t, LEFT = ['head', 'chest', 'r_arm', 'r_leg'], RIGHT = ['neck', 'abdomen', 'l_arm', 'l_leg'];      // seen from above, face up: the patient's right side is on the left
  let root, s, pts = {}, sel, svg, at, timer;

  const of = r => s.injuries.filter(i => i.region === r).sort((a, b) => b.severity - a.severity);
  const tone = r => { const l = of(r); return !l.length ? '' : l[0].bleeding || l[0].severity > 2 ? 'bad' : 'warn'; };

  function draw() {
    const pick = of(sel || '')[0] ? sel : s.injuries.slice().sort((a, b) => (b.bleeding - a.bleeding) || b.severity - a.severity)[0]?.region || sel || 'chest';
    sel = pick;
    const label = r => { const l = of(r); return `<button class="rg ${tone(r)} ${r === sel ? 'sel' : ''}" data-r="${r}"><b>${UI.esc(t('region.' + r))}</b><span>${l.length ? l.map(i => UI.esc(t('injury.' + i.type))).join(', ') : UI.esc(t('exam.normal'))}</span></button>`; };
    root.querySelector('.l').innerHTML = LEFT.map(label).join('');
    root.querySelector('.r').innerHTML = RIGHT.map(label).join('');
    const dead = s.state === 'dead', arrest = s.state === 'arrest';
    const list = of(sel);
    root.querySelector('.card').innerHTML = `
      <div class="who"><div><b>${UI.esc(s.name)}</b><span class="${dead || arrest ? 'badt' : s.state === 'wounded' && !s.stable ? 'badt' : 'okt'}">${UI.esc(t(dead ? 'exam.dead' : arrest ? 'exam.arrest' : s.state === 'healthy' ? 'exam.awake' : s.stable ? 'exam.stable' : 'exam.bleeding'))}</span></div>${dead || s.state === 'healthy' ? '' : `<div class="num clock"></div>`}</div>
      <div class="what">${arrest || dead ? `<p>${UI.esc(t(dead ? 'exam.dead_text' : 'exam.arrest_text'))}</p>` : `<h3>${UI.esc(t('region.' + sel))}</h3>` + (list.length ? list.map(i => `
        <div class="inj"><div class="nm">${UI.esc(t('injury.' + i.type))}<span class="chip ${i.severity > 2 ? 'bad' : i.severity > 1 ? 'warn' : ''}">${UI.esc(t('severity.' + i.severity))}</span></div>
        <ol>${i.steps.map((st, n) => `<li class="${n ? '' : 'now'}">${n ? `<span>${UI.esc(t('treat.' + st.id))}</span>` : `<button class="btn sm ${st.block ? '' : 'primary'}" data-i="${i.id}" data-s="${st.id}" ${st.block ? 'disabled' : ''}>${UI.esc(t('treat.' + st.id))}</button>${st.block ? `<em>${UI.esc(st.block)}</em>` : ''}`}</li>`).join('')}</ol></div>`).join('') : `<p>${UI.esc(t('exam.nothing'))}</p>`)}</div>
      <div class="act">${s.cpr ? `<button class="btn danger" data-a="cpr">${UI.icon('heart')}${UI.esc(t('exam.cpr'))}</button>` : ''}${s.iv ? `<button class="btn" data-a="iv">${UI.icon('drop')}${UI.esc(t('exam.iv'))}</button>` : ''}${s.ivRunning ? `<span class="chip accent">${UI.esc(t('exam.iv_running'))} <b class="num iv"></b></span>` : ''}${s.helpUp ? `<button class="btn" data-a="up">${UI.icon('user')}${UI.esc(t('exam.help_up'))}</button>` : ''}<button class="btn ghost" data-a="close"><kbd>Esc</kbd>${UI.esc(t('exam.close'))}</button></div>`;
    lines(); clock();
  }
  function clock() {
    const gone = (performance.now() - at) / 1000, c = root.querySelector('.clock'), iv = root.querySelector('.iv');
    if (c) c.textContent = UI.clock(Math.max(0, s.left - gone * (s.speed || 0)));
    if (iv) iv.textContent = Math.max(0, Math.ceil(s.ivRunning - gone)) + 's';
  }
  // leader lines from each label to the body
  function lines() {
    const W = innerWidth, H = innerHeight;
    svg.setAttribute('viewBox', `0 0 ${W} ${H}`);
    svg.innerHTML = [...LEFT, ...RIGHT].map(r => {
      const p = pts[r], b = root.querySelector(`[data-r=${r}]`)?.getBoundingClientRect();
      if (!p || !b) return '';
      const left = LEFT.includes(r), x0 = left ? b.right : b.left, y0 = b.top + b.height / 2, x = p.x * W, y = p.y * H, xm = x0 + (left ? 1 : -1) * 28;
      return `<g class="${tone(r)} ${r === sel ? 'sel' : ''}"><path d="M${x0} ${y0}H${xm}L${x} ${y}"/><circle cx="${x}" cy="${y}" r="${r === sel ? 7 : 4.5}"/></g>`;
    }).join('');
  }
  return {
    open(d, r) {
      root = r; s = d; at = performance.now(); sel = null;
      root.innerHTML = '<svg class="ln"></svg><div class="col l"></div><div class="col r"></div><div class="card"></div>';
      svg = root.querySelector('.ln');
      root.addEventListener('click', e => {
        const g = e.target.closest('[data-r]'), st = e.target.closest('[data-s]'), a = e.target.closest('[data-a]')?.dataset.a;
        if (g || st || a) UI.sound.click();
        if (g) { sel = g.dataset.r; draw(); }
        if (st) UI.post('exam:treat', { injury: +st.dataset.i, step: st.dataset.s });
        if (a === 'close') UI.close('exam'); else if (a) UI.post('exam:' + a);
      });
      draw(); timer = setInterval(clock, 250); addEventListener('resize', lines);
    },
    close() { clearInterval(timer); removeEventListener('resize', lines); },
    msg: { points(p) { pts = p; lines(); }, state(d) { s = d; at = performance.now(); draw(); } },
    async preview(q) {
      const st = q.get('stage');
      await UI.open('exam', { state: st === 'arrest' ? 'arrest' : 'wounded', name: 'Alex Moreno', left: 143, speed: 1.4, stable: false, cpr: st === 'arrest', iv: true, helpUp: false, injuries: [
        { id: 1, type: 'gunshot', region: 'chest', severity: 3, bleeding: true, steps: [{ id: 'bleed' }, { id: 'extract' }, { id: 'suture' }] },
        { id: 2, type: 'fracture', region: 'l_leg', severity: 2, steps: [{ id: 'splint', block: t('err.missing_item').replace('%s', 'Splint') }, { id: 'xray' }, { id: 'cast' }] }] });
      this.msg.points({ head: { x: .5, y: .16 }, neck: { x: .5, y: .235 }, chest: { x: .5, y: .33 }, abdomen: { x: .5, y: .46 }, r_arm: { x: .43, y: .43 }, l_arm: { x: .57, y: .43 }, r_leg: { x: .475, y: .72 }, l_leg: { x: .525, y: .72 } });
    },
  };
})());
