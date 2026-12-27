/* Pharmacy: categories, product cards, cart. Prices and stock rules are checked again on the server. */
UI.view('pharmacy', (() => {
  const t = UI.t;
  let d, root, cat, find = '', cart, account, busy;
  const total = () => d.products.reduce((a, p) => a + (cart[p.id] || 0) * p.price, 0), count = () => Object.values(cart).reduce((a, b) => a + b, 0);
  const pic = p => `<img src="img/items/${encodeURIComponent(p.image)}.png" onerror="this.src='img/items/nza_unknown.png'" draggable="false" alt="">`;
  const step = (p, n) => `<div class="step"><button data-d="-1" data-id="${p.id}">${UI.icon('minus')}</button><b class="num">${n}</b><button data-d="1" data-id="${p.id}" ${n >= d.max ? 'disabled' : ''}>${UI.icon('plus')}</button></div>`;
  function draw() {
    const cats = ['all', ...d.categories.filter(c => d.products.some(p => p.category === c))];
    root.innerHTML = `<div class="win"><header><h1>${UI.esc(t('pharmacy.title'))}</h1><div class="srch">${UI.icon('search')}<input class="inp" placeholder="${UI.esc(t('pharmacy.search'))}" value="${UI.esc(find)}"></div><button class="btn sm icon ghost" data-x>${UI.icon('x')}</button></header>
      <div class="tabs">${cats.map(c => `<button class="tab ${c === cat ? 'on' : ''}" data-c="${c}">${UI.esc(t('cat.' + c))}</button>`).join('')}</div><div class="main"><div class="grid"></div><aside></aside></div></div>`;
    grid(); side();
  }
  function grid() {
    const q = find.trim().toLowerCase(), list = d.products.filter(p => (cat === 'all' || p.category === cat) && (!q || p.label.toLowerCase().includes(q)));
    root.querySelector('.grid').innerHTML = list.length ? list.map(p => { const n = cart[p.id] || 0; return `<div class="card pr ${n ? 'sel' : ''}"><div class="im">${pic(p)}${p.medic ? `<span class="chip">${UI.esc(t('pharmacy.staff'))}</span>` : ''}</div><b>${UI.esc(p.label)}</b><p>${UI.esc(p.text)}</p><footer><span class="num">${UI.money(p.price)}</span>${n ? step(p, n) : `<button class="btn sm" data-d="1" data-id="${p.id}">${UI.esc(t('pharmacy.add'))}</button>`}</footer></div>`; }).join('') : `<p class="empty">${UI.esc(t('pharmacy.none'))}</p>`;
  }
  function side() {
    const lines = d.products.filter(p => cart[p.id]), sum = total(), have = d[account] || 0;
    root.querySelector('aside').innerHTML = `<h2>${UI.esc(t('pharmacy.cart'))}<span class="num">${count() || ''}</span></h2><div class="lines">${lines.length ? lines.map(p => `<div class="ln">${pic(p)}<div><b>${UI.esc(p.label)}</b><span class="num">${UI.money(p.price * cart[p.id])}</span></div>${step(p, cart[p.id])}</div>`).join('') : `<p class="empty">${UI.icon('cart')}${UI.esc(t('pharmacy.empty'))}</p>`}</div>
      <div class="pay"><div class="acc">${d.accounts.map(a => `<button class="${a === account ? 'on' : ''}" data-acc="${a}"><span>${UI.esc(t('account.' + a))}</span><b class="num">${UI.money(d[a])}</b></button>`).join('')}</div><div class="sum"><span>${UI.esc(t('pharmacy.total'))}</span><b class="num">${UI.money(sum)}</b></div><button class="btn primary buy" ${!lines.length || have < sum || busy ? 'disabled' : ''}>${UI.esc(t(lines.length && have < sum ? 'pharmacy.short' : 'pharmacy.pay'))}</button></div>`;
  }
  return {
    open(p, r) {
      d = p; root = r; cart = {}; cat = 'all'; find = ''; account = d.accounts.find(a => d[a] > 0) || d.accounts[0]; busy = false;
      draw();
      root.addEventListener('input', e => { if (e.target.matches('.inp')) { find = e.target.value; grid(); } });
      root.addEventListener('click', async e => {
        const q = s => e.target.closest(s);
        if (q('[data-x]')) return UI.close('pharmacy');
        const c = q('[data-c]'), s = q('[data-d]'), a = q('[data-acc]');
        if (c) { cat = c.dataset.c; draw(); } if (a) { account = a.dataset.acc; side(); }
        if (s) { const id = s.dataset.id, n = UI.clamp((cart[id] || 0) + +s.dataset.d, 0, d.max); n ? cart[id] = n : delete cart[id]; UI.sound.click(); grid(); side(); }
        if (q('.buy')) {
          busy = true; side();
          const r = await UI.post('pharmacy:buy', { cart: Object.entries(cart).map(([id, n]) => ({ id, n })), account });
          busy = false;
          if (r?.ok) { cart = {}; d.cash = r.cash ?? d.cash; d.bank = r.bank ?? d.bank; UI.sound.good(); }
          if (UI.isOpen('pharmacy')) { grid(); side(); }
        }
      });
    },
    preview() {
      const P = [['bandage', 'Bandage', 'first_aid', 18, 'Elastic roll for dressing cuts and slowing a bleed.'], ['gauze', 'Gauze', 'wound_care', 12, 'Sterile gauze for packing wounds.'], ['tourniquet', 'Tourniquet', 'first_aid', 45, 'Stops heavy bleeding from a limb.'], ['medikit', 'Medkit', 'first_aid', 112, 'Complete first-aid kit for minor injuries.'], ['painkillers', 'Painkillers', 'medication', 38, 'Fast-acting pain relief tablets.'], ['splint', 'Splint', 'orthopedic', 90, 'Holds a broken arm or leg still.'], ['suture_kit', 'Suture Kit', 'wound_care', 67, 'Needle, thread and tools to close a wound.', 1], ['defibrillator', 'Defibrillator', 'equipment', 1900, 'Portable ECG monitor and defibrillator.', 1], ['iv_kit', 'IV Kit', 'fluids', 98, 'Cannula, line and fittings for a transfusion.', 1]];
      UI.mock('pharmacy:buy', () => ({ ok: true }));
      UI.open('pharmacy', { products: P.map(([id, label, category, price, text, medic]) => ({ id, label, category, price, text, medic, image: id })), categories: ['first_aid', 'medication', 'wound_care', 'fluids', 'orthopedic', 'equipment'], max: 10, accounts: ['cash', 'bank'], cash: 420, bank: 12650 }).then(() => { const b = document.querySelectorAll('.pr [data-d]'); b[0].click(); document.querySelectorAll('.pr [data-d="1"]')[0].click(); document.querySelectorAll('.pr .btn')[2].click(); });
    },
  };
})());
