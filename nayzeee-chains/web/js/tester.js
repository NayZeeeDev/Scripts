/* ═══════════════════════════════════════════════════════════
   NAYZEEE CHAINS · diamond tester: the loupe, the readings, the verdict
   ═══════════════════════════════════════════════════════════ */
'use strict';

const tsEl = $('#tester');
const TS = { count: 0, done: 0, slipT: null, text: {}, rows: [] };

const tsAimText = () => TS.text.tester_aim || 'Put the probe on a marked stone and hold it steady';
const tsCells = (n, moiss, cls = '') => Array.from({ length: 10 }, (_, i) =>
  `<i class="${i < n ? (i < 3 ? 'lo' : i < 7 ? 'mid' : 'hi') : ''}"></i>`).join('') + `<b class="ts-moiss ${moiss ? 'on' : ''}">MOISS</b>`;

function tsList() {
  return Array.from({ length: TS.count }, (_, i) => {
    const r = TS.rows[i];
    const say = !r ? '' : r.moiss ? (TS.text.tester_r_moiss || 'Moissanite') : r.bar >= 10 ? (TS.text.tester_r_diamond || 'Diamond') : r.bar > 0 ? (TS.text.tester_r_low || 'Low') : (TS.text.tester_r_none || 'None');
    const tone = !r ? '' : r.moiss || (r.bar > 0 && r.bar < 10) ? 'bad' : r.bar >= 10 ? 'ok' : 'meh';
    return `<div class="ts-row ${r ? 'done ' + tone : i === TS.done ? 'next' : ''}">
      <span class="ts-n">${String(i + 1).padStart(2, '0')}</span>
      <span class="ts-cells">${tsCells(r ? r.bar : 0, r && r.moiss)}</span>
      <span class="ts-r">${esc(say || (i === TS.done ? (TS.text.tester_next || 'Next') : '—'))}</span></div>`;
  }).join('');
}

H['tester:open'] = (d) => {
  TS.count = d.count || 3; TS.done = 0; TS.rows = []; TS.text = d.text || {};
  const t = TS.text;
  tsEl.innerHTML = `<div class="ts-vig"></div>
    <div class="ts-card win">
      <div class="hd sm"><span class="mk"></span><h1>${esc(t.tester_title || 'Diamond tester')}</h1><span class="badge" id="tsCount">0/${TS.count}</span></div>
      <div class="ts-body">
        <div class="ts-chain"><span class="lbl">Chain</span><b>${esc(d.label || 'Chain')}</b></div>
        <div class="ts-live"><span class="lbl">Reading</span><span class="ts-cells" id="tsLive">${tsCells(0, false)}</span></div>
        <div class="meter ts-bar"><i id="tsHold"></i></div>
        <div class="ts-say" id="tsSay">${esc(tsAimText())}</div>
        <div class="ts-table">
          <div class="ts-row ts-h"><span class="ts-n">#</span><span class="ts-cells-h">Meter</span><span class="ts-r">Result</span></div>
          <div class="ts-list" id="tsList">${tsList()}</div>
        </div>
      </div>
    </div>
    <div class="ts-result" id="tsResult" hidden></div>`;
  tsEl.hidden = false;
};
H['tester:aim'] = (d) => { tsEl.classList.toggle('on', !!d.on); };
H['tester:hold'] = (d) => {
  const p = Math.max(0, Math.min(1, d.p || 0));
  const b = $('#tsHold'); if (b) b.style.transform = `scaleX(${p})`;
  const live = $('#tsLive'); if (live && !TS.showing) live.innerHTML = tsCells(Math.floor(p * 3), false);
};
H['tester:slip'] = () => {
  const s = $('#tsSay'); if (!s) return;
  s.textContent = TS.text.tester_slip || 'Keep it on the stone'; s.classList.add('bad');
  clearTimeout(TS.slipT);
  TS.slipT = setTimeout(() => { s.textContent = tsAimText(); s.classList.remove('bad'); }, 1400);
};
H['tester:stone'] = (d) => {
  TS.rows[(d.done || 1) - 1] = { bar: d.bar || 0, moiss: !!d.moiss };
  TS.done = d.done || 0;
  const list = $('#tsList'); if (list) list.innerHTML = tsList();
  const c = $('#tsCount'); if (c) c.textContent = `${TS.done}/${TS.count}`;
  // the live meter runs up like the tester's own LEDs
  const live = $('#tsLive');
  if (live) {
    TS.showing = true;
    let n = 0;
    const step = () => {
      n += 1; live.innerHTML = tsCells(Math.min(n, d.bar || 0), !!d.moiss && n >= (d.bar || 0) + 3);
      if (n < (d.bar || 0) + 3) TS.anim = setTimeout(step, 55); else TS.anim = setTimeout(() => { TS.showing = false; live.innerHTML = tsCells(0, false); }, 1100);
    };
    clearTimeout(TS.anim); step();
  }
  const s = $('#tsSay');
  if (s) {
    s.classList.remove('bad');
    s.textContent = d.moiss ? (TS.text.tester_say_moiss || 'Full bar… and the MOISS light')
      : d.bar >= 10 ? (TS.text.tester_say_full || 'Full bar') : d.bar > 0 ? (TS.text.tester_say_low || 'The bar stalls low') : (TS.text.tester_say_none || 'Nothing at all');
  }
  H['tester:hold']({ p: 0 });
};
H['tester:result'] = (d) => {
  const r = $('#tsResult'); if (!r) return;
  r.className = `ts-result ${d.tone || 'meh'}`;
  const sub = d.tone === 'ok' ? (TS.text.tester_sub_ok || 'Every stone conducts like diamond.')
    : d.tone === 'bad' ? (TS.text.tester_sub_bad || 'Not what it looks like.') : (TS.text.tester_sub_none || 'There’s nothing in it to test.');
  r.innerHTML = `<div class="win"><span class="ts-seal">${icon(d.tone === 'ok' ? 'gem' : d.tone === 'bad' ? 'alert' : 'ban')}</span>
    <span class="lbl">${esc(d.label || '')}</span><b>${esc(d.title)}</b><span class="ts-sub">${esc(sub)}</span></div>`;
  r.hidden = false;
};
H['tester:close'] = () => {
  tsEl.hidden = true; tsEl.innerHTML = ''; tsEl.classList.remove('on');
  clearTimeout(TS.slipT); clearTimeout(TS.anim); TS.showing = false;
};
