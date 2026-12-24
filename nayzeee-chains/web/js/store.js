/* ═══════════════════════════════════════════════════════════
   NAYZEEE CHAINS · Jewelry store
   Over the counter: header row up top (page, tabs, wallet, Close),
   the name and price floating above the chain, arrows either side,
   finishes + actions + the key-hint bar along the bottom.
   ═══════════════════════════════════════════════════════════ */
'use strict';

(function () {
  const el = $('#store');
  const money = (n) => '$' + Math.floor(n || 0).toLocaleString('en-US');
  let D = null;
  let tab = 'buy', index = 0, mode = 'counter', busy = false;
  let list = [];
  const chosen = {}; // key -> texture letter

  el.innerHTML = `
    <div class="veil"></div>
    <div class="st-spin" id="stSpin"></div>
    <header class="s-top">
      <div class="s-title"><span class="mk"></span><div><span class="lbl" id="stTitle">Jewelry Store</span><h1 id="stPage">Buy</h1></div></div>
      <nav class="tabs s-tabs" id="stTabs"></nav>
      <div class="s-right">
        <div class="stat s-wallet"><span class="lbl" id="stCur">Cash</span><b id="stWallet">$0</b></div>
        <span class="ver">${VERSION}</span>
        <button class="x-close" id="stClose">Close</button>
      </div>
    </header>
    <div class="s-label" id="stLabel">
      <div id="stExcl"></div>
      <div class="l-theme" id="stTheme"></div>
      <div class="l-name" id="stName"></div>
      <div class="l-price" id="stPrice"></div>
      <div class="l-tags" id="stTags"></div>
    </div>
    <button class="btn ic s-arrow l" id="stPrev">${icon('prev')}</button>
    <button class="btn ic s-arrow r" id="stNext">${icon('next')}</button>
    <div class="s-bottom">
      <div class="win s-repairs hide" id="stRepairs"></div>
      <div class="s-swatches" id="stSwatches"></div>
      <div class="s-actions" id="stActions">
        <button class="btn lg" id="stTry"></button>
        <button class="btn lg pri" id="stBuy"></button>
      </div>
      <div class="meter s-work hide" id="stWork"><i></i></div>
      <div class="s-dots" id="stDots"></div>
      <div class="keys s-keys" id="stMeta"></div>
    </div>`;
  el.hidden = true;

  const q = (id) => document.getElementById(id);
  const cur = () => list[index] || null;
  const letterOf = (it) => (it ? chosen[it.key] || (arr(it.variants)[0] || {}).letter : null);
  const entry = (it) => (it ? { key: it.key, letter: letterOf(it) } : null);

  function filtered() {
    const items = arr(D && D.items);
    return tab === 'craft' ? items.filter((i) => i.recipe) : items;
  }

  /* ---------- tell Lua what should be on the counter ---------- */
  function sendView(dir) {
    const n = list.length;
    const at = (o) => (n === 0 ? null : list[((index + o) % n + n) % n]);
    const prev = n > 2 ? at(-1) : (n === 2 && index === 1 ? at(-1) : null);
    const next = n > 2 ? at(1) : (n === 2 && index === 0 ? at(1) : null);
    post('store:view', { prev: entry(prev), cur: entry(at(0)), next: entry(next), dir: dir || 0 });
  }

  function go(dir) {
    if (list.length < 2 || busy || tab === 'repair') return;
    index = (index + dir + list.length) % list.length;
    sendView(list.length > 2 ? dir : 0);
    renderItem(true);
  }

  /* ---------- the chips up top: Buy · Craft · Repair ---------- */
  function renderTabs() {
    const repairs = arr(D.repairs).length;
    const tabs = [['buy', 'Buy'], ...(D.craft ? [['craft', 'Craft']] : []), ['repair', repairs ? `Repair <span class="badge">${repairs}</span>` : 'Repair']];
    q('stTabs').innerHTML = tabs.map(([k, l]) => `<button class="tab ${tab === k ? 'on' : ''}" data-tab="${k}" ${busy ? 'disabled' : ''}>${l}</button>`).join('');
    q('stPage').textContent = ({ buy: 'Buy', craft: 'Craft', repair: 'Repair' })[tab];
  }

  function setTab(t) {
    if (busy || t === tab) return;
    tab = t;
    if (mode === 'tryon') post('store:mode', { mode: 'counter' });
    list = filtered();
    index = 0;
    renderTabs();
    sendView(0);
    renderItem(true);
  }

  /* ---------- the featured chain ---------- */
  let swapTimer = null;
  function renderItem(animate) {
    const it = cur();
    const repairing = tab === 'repair';
    const letter = letterOf(it);
    const v = it && arr(it.variants).find((x) => x.letter === letter);

    const fill = () => {
      q('stExcl').innerHTML = it && it.exclusive && !repairing
        ? `<span class="chip acc solid st-excl">${icon('crown')}Made for ${esc(it.madeFor || 'you')}</span>` : '';
      if (repairing) {
        q('stTheme').textContent = 'Repairs';
        q('stName').textContent = arr(D.repairs).length ? 'Broken chains' : 'Nothing to repair';
        q('stPrice').innerHTML = '<span class="l-sub">Chains that snapped in a snatch</span>';
        q('stTags').innerHTML = '';
        return;
      }
      if (!it) {
        q('stTheme').textContent = '';
        q('stName').textContent = 'Nothing here';
        q('stPrice').innerHTML = `<span class="l-sub">${tab === 'craft' ? 'Nothing can be crafted' : 'Nothing for sale'}</span>`;
        q('stTags').innerHTML = '';
        return;
      }
      q('stTheme').textContent = it.exclusive ? 'Exclusive' : (v && v.label) || 'Jewellery';
      q('stName').textContent = it.label;
      if (tab === 'craft') {
        q('stPrice').innerHTML = '<span class="l-sub">Crafted from materials</span>';
        q('stTags').innerHTML = arr(it.recipe).map((m) => `<span class="chip ${m.have >= m.count ? 'ok' : 'warn'}">${icon(m.have >= m.count ? 'check' : 'x')}${esc(m.label)} <b>${m.have}/${m.count}</b></span>`).join('');
      } else {
        q('stPrice').innerHTML = `<em>${money(it.price)}</em>`;
        q('stTags').innerHTML = [
          arr(it.variants).length > 1 ? `<span class="chip">${icon('palette')}${arr(it.variants).length} finishes</span>` : '',
          it.recipe ? `<span class="chip">${icon('hammer')}Craftable</span>` : '',
        ].join('');
      }
    };

    clearTimeout(swapTimer);
    if (animate) {
      q('stLabel').classList.add('swap');
      swapTimer = setTimeout(() => { fill(); q('stLabel').classList.remove('swap'); }, 200);
    } else {
      fill();
    }

    // repairs list
    const rp = q('stRepairs');
    rp.classList.toggle('hide', !repairing);
    const rps = arr(D.repairs);
    rp.innerHTML = !repairing ? '' : `<div class="sec-h"><span class="lbl">Broken chains</span><span class="badge">${rps.length}</span></div>
      ${rps.length ? `<div class="list">${rps.map((r) => `<div class="row s-repair">
        <span class="th">${chainImg(r.image, 'gem')}</span>
        <div class="row-t"><b>${esc(r.label)}</b><span class="chip warn">${icon('alert')}Broken</span></div>
        <span class="num">${money(r.price)}</span>
        <button class="btn sm pri" data-repair="${r.slot}" ${busy || (D.wallet && D.wallet.amount < r.price) ? 'disabled' : ''}>${icon('repair')}Repair</button>
      </div>`).join('')}</div>` : `<div class="empty">${icon('repair')}<span>Nothing to repair. Chains that snap in a snatch show up here.</span></div>`}`;

    // textures
    const sw = q('stSwatches');
    sw.innerHTML = !repairing && it && arr(it.variants).length > 1
      ? arr(it.variants).map((x) => `<button class="tog ${x.letter === letter ? 'on' : ''}" data-letter="${x.letter}">${esc(x.label || 'Finish ' + x.letter.toUpperCase())}</button>`).join('')
      : '';

    // try on + buy / craft
    q('stActions').classList.toggle('hide', repairing);
    const buy = q('stBuy');
    if (tab === 'craft') {
      const ready = it && arr(it.recipe).every((m) => m.have >= m.count);
      buy.innerHTML = `${icon('hammer')}${ready ? 'Craft it' : 'Missing materials'}`;
      buy.disabled = !it || !ready || busy;
    } else {
      buy.innerHTML = it ? `${icon('bag')}Buy <span class="btn-num">${money(it.price)}</span>` : 'Nothing selected';
      buy.disabled = !it || busy || (D.wallet && it.price > D.wallet.amount);
    }
    q('stTry').innerHTML = mode === 'tryon' ? `${icon('store')}Back to counter` : `${icon('shirt')}Try on`;
    q('stTry').classList.toggle('on', mode === 'tryon');

    // position dots
    const dots = q('stDots');
    if (repairing) dots.innerHTML = '';
    else if (list.length > 1 && list.length <= 16) dots.innerHTML = list.map((_, i) => `<i class="${i === index ? 'on' : ''}"></i>`).join('');
    else dots.innerHTML = list.length > 16 ? `<span class="s-count">${index + 1} / ${list.length}</span>` : '';

    q('stMeta').innerHTML = repairing ? keyItem('ESC', 'Close')
      : [keyItem('ENTER', tab === 'craft' ? 'Craft' : 'Buy', true), keyItem(['A', 'D'], 'Browse'), keyItem('DRAG', 'Spin'), keyItem('T', mode === 'tryon' ? 'Counter' : 'Try on'), keyItem('ESC', 'Close')].join('');

    q('stPrev').classList.toggle('hide', list.length < 2 || repairing);
    q('stNext').classList.toggle('hide', list.length < 2 || repairing);
  }

  /* ---------- actions ---------- */
  // if the server never answers, free the buttons again; cancelled when the store closes or reopens
  let fallback = null;
  function later(ms) {
    clearTimeout(fallback);
    fallback = setTimeout(() => { fallback = null; if (busy && D) { busy = false; renderTabs(); renderItem(false); } }, ms);
  }

  function buy() {
    const it = cur();
    if (!it || busy || q('stBuy').disabled || tab === 'repair') return;
    busy = true;
    renderItem(false);
    post(tab === 'craft' ? 'store:craft' : 'store:buy', { key: it.key, letter: letterOf(it) });
    later(tab === 'craft' ? 12000 : 4000);
  }

  function toggleTry() {
    if (!cur() || tab === 'repair') return;
    post('store:mode', { mode: mode === 'tryon' ? 'counter' : 'tryon' });
  }

  const sToast = (text, bad) => toast(text, bad ? 'warning' : 'success', 1800);

  function close() { post('store:close'); }

  q('stPrev').onclick = () => go(-1);
  q('stNext').onclick = () => go(1);
  q('stBuy').onclick = buy;
  q('stTry').onclick = toggleTry;
  q('stClose').onclick = close;
  el.addEventListener('click', (e) => {
    const t = e.target.closest('[data-tab]');
    if (t) return setTab(t.dataset.tab);
    const s = e.target.closest('[data-letter]');
    if (s) {
      const it = cur();
      chosen[it.key] = s.dataset.letter;
      post('store:variant', { key: it.key, letter: s.dataset.letter });
      return renderItem(false);
    }
    const r = e.target.closest('[data-repair]');
    if (r && !r.disabled && !busy) {
      busy = true;
      renderItem(false);
      post('store:repair', { slot: +r.dataset.repair });
      later(10000);
    }
  });

  /* drag to spin, wheel to browse */
  (function () {
    const c = q('stSpin');
    let drag = false, lx = 0, acc = 0, raf = null, lastWheel = 0;
    const flush = () => { raf = null; if (acc) { post('store:spin', { delta: acc * 0.45 }); acc = 0; } };
    c.addEventListener('pointerdown', (e) => { drag = true; lx = e.clientX; c.classList.add('drag'); c.setPointerCapture(e.pointerId); });
    c.addEventListener('pointerup', () => { drag = false; c.classList.remove('drag'); });
    c.addEventListener('pointermove', (e) => {
      if (!drag) return;
      acc += e.clientX - lx; lx = e.clientX;
      if (!raf) raf = requestAnimationFrame(flush);
    });
    c.addEventListener('wheel', (e) => {
      e.preventDefault();
      const now = Date.now();
      if (now - lastWheel < 280 || mode === 'tryon') return;
      lastWheel = now;
      go(e.deltaY > 0 ? 1 : -1);
    }, { passive: false });
  })();

  document.addEventListener('keydown', (e) => {
    if (!D || el.hidden) return;
    const k = e.key.toLowerCase();
    if (k === 'escape' || k === 'backspace') { e.preventDefault(); close(); }
    else if ((k === 'a' || k === 'arrowleft') && mode === 'counter') go(-1);
    else if ((k === 'd' || k === 'arrowright') && mode === 'counter') go(1);
    else if (k === 'enter') { e.preventDefault(); if (document.activeElement) document.activeElement.blur(); buy(); }
    else if (k === 't') toggleTry();
  });

  function setWallet(w) {
    if (!w) return;
    D.wallet = w;
    q('stCur').textContent = w.currency || 'Cash';
    q('stWallet').textContent = money(w.amount);
  }

  /* ---------- from Lua ---------- */
  H['store:open'] = (d) => {
    D = d;
    tab = 'buy'; index = 0; busy = false; mode = 'counter';
    clearTimeout(fallback); fallback = null;
    q('stWork').classList.add('hide'); // a craft / repair left running by an earlier visit
    q('stTitle').textContent = d.title || (d.text && d.text.store_title) || 'Jewelry Store';
    setWallet(d.wallet);
    list = filtered();
    el.classList.remove('tryon');
    renderTabs();
    renderItem(false);
    q('stLabel').style.left = '50%';
    q('stLabel').style.top = '34%';
    el.hidden = false;
    sendView(0);
  };
  H['store:label'] = (p) => {
    // never let the label ride up into the chips
    const u = U();
    q('stLabel').style.left = Math.min(Math.max(p.x * innerWidth, 320 * u), innerWidth - 320 * u) + 'px';
    q('stLabel').style.top = Math.max(p.y * innerHeight, 230 * u) + 'px';
  };
  H['store:mode'] = (d) => {
    mode = d.mode;
    el.classList.toggle('tryon', mode === 'tryon');
    renderItem(false);
  };
  H['store:working'] = (d) => {
    busy = true;
    const w = q('stWork');
    w.classList.remove('hide');
    w.firstElementChild.animate([{ width: '0%' }, { width: '100%' }], { duration: d.ms || 3000, easing: 'linear', fill: 'forwards' });
    renderTabs();
    renderItem(false);
  };
  H['store:result'] = (d) => {
    busy = false;
    q('stWork').classList.add('hide');
    if (d.items) {
      const key = cur() && cur().key;
      D.items = d.items;
      list = filtered();
      const i = list.findIndex((x) => x.key === key);
      index = i >= 0 ? i : Math.min(index, Math.max(0, list.length - 1));
    }
    if (d.repairs) D.repairs = d.repairs;
    setWallet(d.wallet);
    sToast(d.ok ? (tab === 'repair' ? 'Good as new' : 'Yours now') : 'Not this time', !d.ok);
    renderTabs();
    renderItem(false);
  };
  H['store:close'] = () => { dismissModal(); el.hidden = true; D = null; };
})();
