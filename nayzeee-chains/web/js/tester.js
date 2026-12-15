/* ═══════════════════════════════════════════════════════════
   NAYZEEE CHAINS · diamond tester: the panel and the verdict
   ═══════════════════════════════════════════════════════════ */
'use strict';

const tsEl = $('#tester');
const TS = { count: 0, done: 0, slipT: null };

function tsDots() {
  return Array.from({ length: TS.count }, (_, i) => `<i class="${i < TS.done ? 'on' : ''}"></i>`).join('');
}

H['tester:open'] = (d) => {
  TS.count = d.count || 3; TS.done = 0;
  const t = d.text || {};
  tsEl.innerHTML = `<div class="ts-card ch-frame"><div class="ch-in">
      <div class="ts-top"><span class="ts-ic">${icon('gem')}</span>
        <div class="ts-tx"><small>${esc(t.tester_title || 'Diamond tester')}</small><b>${esc(d.label || 'Chain')}</b></div>
        <div class="ts-dots" id="tsDots">${tsDots()}</div></div>
      <div class="ts-bar"><i id="tsHold"></i></div>
      <div class="ts-say" id="tsSay">${esc(t.tester_aim || 'Put the probe on a marked stone and hold it steady')}</div>
    </div></div>
    <div class="ts-result" id="tsResult" hidden></div>`;
  tsEl.hidden = false;
};
H['tester:aim'] = (d) => { tsEl.classList.toggle('on', !!d.on); };
H['tester:hold'] = (d) => { const b = $('#tsHold'); if (b) b.style.transform = `scaleX(${Math.max(0, Math.min(1, d.p || 0))})`; };
H['tester:slip'] = () => {
  const s = $('#tsSay'); if (!s) return;
  s.textContent = 'Keep it on the stone'; s.classList.add('bad');
  clearTimeout(TS.slipT);
  TS.slipT = setTimeout(() => { s.textContent = 'Put the probe on a marked stone and hold it steady'; s.classList.remove('bad'); }, 1400);
};
H['tester:stone'] = (d) => {
  TS.done = d.done || 0;
  const dots = $('#tsDots'); if (dots) dots.innerHTML = tsDots();
  const s = $('#tsSay');
  if (s) {
    s.classList.remove('bad');
    s.textContent = d.moiss ? 'Full bar… and the MOISS light' : d.bar >= 10 ? 'Full bar' : d.bar > 0 ? 'The bar stalls low' : 'Nothing at all';
  }
  H['tester:hold']({ p: 0 });
};
H['tester:result'] = (d) => {
  const r = $('#tsResult'); if (!r) return;
  r.className = `ts-result ${d.tone || 'meh'}`;
  r.innerHTML = `<div class="ch-frame"><div class="ch-in"><small>${esc(d.label || '')}</small><b>${esc(d.title)}</b>
    <span>${d.tone === 'ok' ? 'Every stone conducts like diamond.' : d.tone === 'bad' ? 'Not what it looks like.' : 'There’s nothing in it to test.'}</span></div></div>`;
  r.hidden = false;
};
H['tester:close'] = () => { tsEl.hidden = true; tsEl.innerHTML = ''; tsEl.classList.remove('on'); clearTimeout(TS.slipT); };
