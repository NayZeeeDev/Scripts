/* ═══════════════════════════════════════════════════════════
   NAYZEEE CHAINS · someone offers you a chain
   ═══════════════════════════════════════════════════════════ */
'use strict';

const ofEl = $('#offer');

H['offer:show'] = (o) => {
  const title = o.kind === 'swap' ? 'Swap chains' : o.kind === 'puton' ? 'Put it on you' : 'A gift';
  const keys = parseKeys(o.hint || '<kc>Y</kc> Accept  <kc>X</kc> Decline');
  ofEl.innerHTML = `<div class="win of-win">
    <div class="hd sm"><span class="mk"></span><h1>${esc(title)}</h1><span class="chip acc">${icon(o.kind === 'swap' ? 'swap' : 'gift')}${o.kind === 'swap' ? 'Swap' : 'Offer'}</span></div>
    <div class="of-b"><span class="th">${chainImg(o.image, 'gem')}</span>
      <div class="of-tx"><p>${esc(o.text)}</p>${o.theirs ? `<span class="lbl">For your ${esc(o.theirs)}</span>` : ''}</div></div>
    <div class="meter of-prog"><i class="prog"></i></div>
    <div class="of-f">${keys.length ? keys.map(([k, l], i) => keyItem(k, l, i === 0)).join('') : `<span class="kh-l">${keyText(o.hint)}</span>`}</div>
  </div>`;
  ofEl.hidden = false;
  $('.prog', ofEl).animate([{ transform: 'scaleX(1)' }, { transform: 'scaleX(0)' }], { duration: (o.timeout || 15) * 1000, easing: 'linear', fill: 'forwards' });
};
H['offer:hide'] = () => { ofEl.hidden = true; ofEl.innerHTML = ''; };
