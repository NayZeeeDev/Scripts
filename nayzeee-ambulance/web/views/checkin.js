/* Reception kiosk: say what is wrong, get a paper ticket. */
UI.view('checkin', (() => {
  const t = UI.t, REASONS = [['injury', 'alert'], ['pain', 'bolt'], ['burn', 'spray'], ['breathing', 'pulse'], ['checkup', 'heart'], ['visit', 'users']], PR = ['', 'critical', 'urgent', 'standard'];
  let d, root, busy;
  function start() {
    root.innerHTML = `<div class="kio"><header><i>${UI.icon('plus')}</i><div><b>${UI.esc(d.dept)}</b><span>${UI.esc(t('checkin.title'))}</span></div><button class="btn sm icon ghost" data-x>${UI.icon('x')}</button></header>
      ${d.ticket ? `<div class="have"><p>${UI.esc(t('checkin.have'))}</p><b class="num">${UI.esc(d.ticket.no)}</b><p>${UI.esc(t(d.ticket.status === 'called' ? 'checkin.called' : 'checkin.wait_called'))}</p></div>`
      : `<h2>${UI.esc(t('checkin.reason'))}</h2><div class="rs">${REASONS.map(([k, i]) => `<button data-r="${k}">${UI.icon(i)}<span>${UI.esc(t('reason.' + k))}</span></button>`).join('')}</div>
        <footer>${d.ai ? `<p>${UI.esc(t('checkin.desk', UI.money(d.fee)))}</p>` : `<p><b class="num">${d.waiting}</b> ${UI.esc(t('checkin.ahead'))}</p><p><b class="num">${d.medics}</b> ${UI.esc(t('checkin.staff'))}</p>`}</footer>`}</div>`;
  }
  function ticket(k) {
    const code = Array.from(k.no + k.time).flatMap((c, i) => { const v = c.charCodeAt(0) * 7 + i; return [1 + v % 3, 1 + (v >> 2) % 2, 1 + (v >> 3) % 3, 2]; });
    let x = 0; const bars = code.map((w, i) => { const r = i % 2 ? '' : `<rect x="${x}" width="${w}" height="30"/>`; x += w; return r; }).join('');
    root.innerHTML = `<div class="slot"><div class="paper"><b>${UI.esc(k.dept)}</b><small>${UI.esc(t('checkin.your_number'))}</small><div class="no num">${UI.esc(k.no)}</div><dl><dt>${UI.esc(t('checkin.for'))}</dt><dd>${UI.esc(t('reason.' + k.reason))}</dd><dt>${UI.esc(t('checkin.triage'))}</dt><dd>${UI.esc(t('priority.' + PR[k.priority]))}</dd><dt>${UI.esc(t('checkin.before'))}</dt><dd class="num">${k.ahead}</dd></dl><svg viewBox="0 0 ${x} 30" preserveAspectRatio="none">${bars}</svg><small class="num">${UI.esc(k.date)}  ${UI.esc(k.time)}</small><p>${UI.esc(t('checkin.watch'))}</p></div></div><button class="btn primary take" data-x>${UI.esc(t('checkin.take'))}</button>`;
    for (let i = 0; i < 7; i++) setTimeout(() => UI.sound.beep(240 + i % 2 * 60, 70, .02, 'square'), i * 110);
  }
  return {
    open(p, r) {
      d = p; root = r; busy = false; start();
      root.addEventListener('click', async e => {
        if (e.target.closest('[data-x]')) return UI.close('checkin');
        const b = e.target.closest('[data-r]');
        if (!b || busy) return;
        busy = true; UI.sound.click();
        const res = await UI.post('checkin:take', { reason: b.dataset.r });
        busy = false;
        if (res?.ok && res.ticket) ticket(res.ticket);
        else if (!res?.ok) UI.toast({ type: 'error', message: UI.t(res?.err || 'err.request', ...(res?.args || [])) });
      });
    },
    preview(q) {
      UI.mock('checkin:take', o => ({ ok: true, ticket: { no: 'A-014', priority: 2, ahead: 3, dept: 'Pillbox Medical', reason: o.reason, time: '14:52', date: '25.12.2026' } }));
      UI.open('checkin', { dept: 'Pillbox Medical', medics: 3, waiting: 4, fee: 250, ai: q.has('ai') }).then(() => q.get('stage') === 'ticket' && document.querySelector('[data-r]').click());
    },
  };
})());
