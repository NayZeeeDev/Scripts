/* Notifications, dialogs, menus, keyboard and game messages. The desktop itself is in desktop.js. */
(() => {
  const S = T.state, { $, el, esc, fa, html } = T;
  const app = $('#app');
  let modal = null, menu = null, clock = null;

  // ── notifications ─────────────────────────────────────────────
  const ICON = { info: 'info', success: 'check', warning: 'exclamation', error: 'xmark' };
  T.toast = ({ kind = 'info', title, text: message, icon, life = 5000 }) => {
    const k = ICON[kind] ? kind : 'info', box = $('#toasts');
    const card = el(`<div class="toast ${k}" style="--life:${life}ms"><span class="ic">${fa(icon || ICON[k])}</span><div class="tx">${title ? `<div class="t">${esc(title)}</div>` : ''}${message ? `<div class="m ${title ? '' : 'solo'}">${esc(message)}</div>` : ''}</div><span class="life"></span></div>`);
    box.appendChild(card);
    while (box.children.length > 5) box.firstChild.remove();
    setTimeout(() => { card.classList.add('out'); setTimeout(() => card.remove(), 220); }, life);
  };

  // ── dialogs & menus ───────────────────────────────────────────
  const layer = () => $('.window', app) || document.body;
  const closeModal = () => { if (modal) { modal.el.remove(); const m = modal; modal = null; m.done?.(false); } };
  T.modal = ({ title, body, ok, wide, kind = 'primary', run, setup, cancel = 'Close' }) => {
    closeModal();
    const m = el(`<div class="shade"><div class="modal ${wide ? 'wide' : ''}"><div class="ph"><h2>${esc(title)}</h2></div><div class="pb">${body}</div><div class="pf"><button class="btn" data-x>${cancel}</button>${ok ? `<button class="btn ${kind}" data-ok>${esc(ok)}</button>` : ''}</div></div></div>`), r = T.refs(m);
    layer().appendChild(m); modal = { el: m };
    const submit = async () => { const b = $('[data-ok]', m); if (b) b.disabled = true; const good = await run?.(r); if (b) b.disabled = false; if (good && modal?.el === m) { modal = null; m.remove(); } };
    m.addEventListener('mousedown', (e) => { if (e.target === m) closeModal(); });
    $('[data-x]', m).onclick = closeModal; if (ok) { $('[data-ok]', m).onclick = submit; m.onkeydown = (e) => { if (e.key === 'Enter' && e.target.tagName === 'INPUT') submit(); }; }
    setup?.(r, m); $('input:not([type=color])', m)?.focus();
    return m;
  };
  T.confirm = ({ title, text: message, ok, kind = 'primary' }) => new Promise((resolve) => {
    T.modal({ title, body: `<p class="hint">${esc(message)}</p>`, ok, kind, cancel: 'Cancel', run: () => { if (modal) modal.done = null; resolve(true); return true; } });
    modal.done = resolve;
  });
  const closeMenu = () => { menu?.remove(); menu = null; };
  T.menu = (items, e) => {
    closeMenu(); const host = layer(), b = host.getBoundingClientRect();
    menu = el(`<div class="menu">${items.map((x, i) => (x ? `<button data-i="${i}" class="${x.on ? 'on' : ''}">${fa(x.icon)}${esc(x.label)}</button>` : '<hr>')).join('')}</div>`); host.appendChild(menu);
    menu.style.left = Math.min(e.clientX - b.left, b.width - menu.offsetWidth - 8) + 'px'; menu.style.top = Math.min(e.clientY - b.top, b.height - menu.offsetHeight - 8) + 'px';
    menu.onclick = (ev) => { const k = ev.target.closest('[data-i]'); if (k) { closeMenu(); items[k.dataset.i].run(); } };
  };
  T.closeLayers = () => { closeMenu(); closeModal(); };
  document.addEventListener('mousedown', (e) => { if (menu && !menu.contains(e.target)) closeMenu(); });

  T.hintBar = (keys) => `<div class="keys">${keys.map(([k, l, main], i) => `<span><kbd class="${main || (i === 0 && k !== 'Esc') ? 'main' : ''}">${esc(k)}</kbd>${esc(l)}</span>`).join('')}</div>`;

  // ── alerts & accounts shared by pages ─────────────────────────
  T.addAlert = async (d) => { const r = await T.api('alertAdd', d); if (!r.ok) { T.sound('reject'); T.toast({ kind: 'error', title: 'Alert not saved', text: r.err }); return false; } S.alerts = T.rows(r.data); T.sound('tick'); T.emit('alerts'); return true; };
  T.removeAlert = async (id) => { const r = await T.api('alertRemove', { id }); if (r.ok) { S.alerts = T.rows(r.data); T.emit('alerts'); } };
  T.selectAccount = (id) => { if (!S.accounts[id]) return; S.active = +id; T.api('selectAccount', { account: S.active }); T.refresh(); };

  // ── opening & closing ─────────────────────────────────────────
  // fresh data from the server: right after opening, signing in or signing out
  T.enter = (boot, shape) => {
    T.load(boot); Object.values(S.accounts).forEach(T.fixAccount); S.news = T.rows(S.news); S.calendar = T.rows(S.calendar); S.alerts = T.rows(S.alerts);
    S.seen = Date.now(); T.closeLayers(); T.desk.build(shape); T.go('terminal');
    T.post('camera', { sway: S.settings.sway });
  };
  function open(d) {
    S.open = true; S.device = d.device; T.enter(d.boot, d.frame);
    clearInterval(clock); clock = setInterval(() => { if (S.open) { T.desk.second(); T.desk.each('second'); } }, 1000);
  }
  // power: undefined leaves the laptop on, 'close' shuts the lid, 'off' turns it off
  async function shutdown(power) {
    if (!S.open) return; S.open = false; clearInterval(clock); app.classList.add('closing', ...(power === 'off' ? ['poweroff'] : [])); T.closeLayers(); T.desk.destroy();
    await new Promise((res) => setTimeout(res, power === 'off' ? 420 : 200)); app.className = ''; app.innerHTML = ''; T.post('close', { power });
  }
  T.signOut = async () => { const res = await T.api('signOut'); if (res.ok) T.enter(res.data); };
  T.shutdown = shutdown;

  document.addEventListener('keydown', (e) => {
    if (!S.open) return;
    if (e.key === 'Escape') { e.preventDefault(); if (modal) return closeModal(); if (menu) return closeMenu(); if (/INPUT|TEXTAREA/.test(document.activeElement?.tagName)) return document.activeElement.blur(); if (T.desk.top()?.escape?.()) return; return shutdown(); }
    if (modal || /INPUT|SELECT|TEXTAREA/.test(e.target.tagName) || e.altKey) return;
    if (S.device === 'laptop' && !e.ctrlKey && e.key.toLowerCase() === S.cfg.keys.fullscreen) return T.desk.toggleFull();
    if (e.repeat && !e.key.startsWith('Arrow')) return;
    if (T.desk.top()?.key?.(e)) e.preventDefault();
  });

  // ── messages from the game client ─────────────────────────────
  const name = (id) => (S.accounts[id] ? T.kindName(S.accounts[id]) : 'Account'), px = (d) => (S.by[d.sym] ? T.px(S.by[d.sym], d.price) : d.price.toLocaleString('en-US', { maximumFractionDigits: 5 }));
  const ON = {
    open, shutdown: () => shutdown(), sound: (name) => T.sound(name),
    batch: (l) => T.rows(l).forEach((x) => ON[x.a]?.(x.d)),
    hint(d) { html($('#hints'), d ? T.hintBar(T.rows(d).map((k) => T.rows(k))) : ''); },
    notice(d) { if (d.kind !== 'info') T.sound(d.kind === 'success' ? 'fill' : 'alert'); T.toast({ ...d, life: 7000 }); },
    tick(d) { T.onTick(d); T.desk.each('tick'); T.desk.live(); },
    account(d) { if (!S.profile) return; const known = S.accounts[d.id], n = known?.positions.length; S.accounts[d.id] = T.fixAccount(d); if (!known || n !== d.positions.length) T.desk.bar(); if (d.id === S.active) T.desk.each('account'); T.emit('accounts'); },
    fill(d) {
      if (d.done) {
        const stop = d.role === 'sl'; T.sound(stop ? 'buzz' : 'filled');
        T.toast({ kind: stop ? 'warning' : 'success', title: stop ? 'Stopped out' : d.role === 'tp' ? 'Target hit' : 'Order filled', text: `${d.side === 'buy' ? 'Bought' : 'Sold'} ${T.qty(d.qty)} ${d.sym} at ${px(d)}${d.realized ? `. P&L ${T.pnl(d.realized)}` : ''}` });
      }
      if (d.account === S.active) T.desk.each('fill', d);
    },
    order(d) {
      const what = `${d.side === 'buy' ? 'Buy' : 'Sell'} ${T.qty(d.qty)} ${d.sym}`;
      if (d.kind === 'cancelled') { T.sound('cancel'); T.toast({ title: 'Order cancelled', text: d.reason && d.reason !== 'Cancelled' ? `${what}. ${d.reason}` : what, life: 3000 }); }
      if (d.kind === 'rejected') { T.sound('reject'); T.toast({ kind: 'error', title: 'Order rejected', text: `${what}. ${d.reason || ''}` }); }
      if (d.kind === 'working' && !d.filled) T.toast({ title: 'Order working', text: what, life: 3000 });
    },
    alert(d) { S.alerts = S.alerts.filter((a) => a.id !== d.id); if (!d.silent) { T.sound('alert'); T.toast({ kind: 'warning', icon: 'bell', title: 'Price alert', text: d.text, life: 8000 }); } T.emit('alerts'); T.desk.each('alerts'); },
    margin(d) {
      T.sound('buzz');
      if (d.stage === 'call') T.toast({ kind: 'warning', icon: 'triangle-exclamation', title: 'Margin call', text: `Add ${T.usd(d.need)} or reduce your positions within ${S.cfg ? S.cfg.margin.callSeconds : 45} seconds.`, life: 12000 });
      else T.toast({ kind: 'error', title: 'Position liquidated', text: `${d.sym} on ${name(d.account)}: ${d.reason}.`, life: 9000 });
    },
    news(d) { S.news.unshift(d); S.news.length = Math.min(S.news.length, 60); if (!T.desk.isTop('news')) S.unread++; const mine = d.symbol && (d.symbol === S.focus || T.position(d.symbol)); if (mine || d.kind === 'macro' || d.kind === 'earnings') { T.sound('news'); T.toast({ icon: d.kind === 'halt' ? 'pause' : 'newspaper', kind: d.kind === 'halt' ? 'warning' : 'info', title: d.symbol || 'Market news', text: d.text, life: 7000 }); } T.desk.each('news'); },
    calendar(d) { S.calendar = T.rows(d); T.desk.each('news'); },
    session(d) { S.session = d; T.toast({ text: { open: 'The equity market is open.', pre: 'Pre-market trading has started.', post: 'After-hours trading has started.', closed: 'The equity market is closed.' }[d.code] }); T.desk.each('halt'); },
    halt(d) { const m = S.by[d.sym]; if (m) { m.halt = d.until; T.desk.each('halt'); } },
    rollover(d) { T.rows(d).forEach((x, i) => { const m = S.list[i]; if (m) [m.pc, m.ph, m.pl, m.o] = T.rows(x); }); },
  };
  T.receive = (action, data) => ON[action]?.(data);
  addEventListener('message', (e) => { if (e.data?.action) T.receive(e.data.action, e.data.data); });
  T.on('alerts', () => T.desk.each('alerts'));
  T.on('settings', () => T.post('camera', { sway: S.settings.sway }));
})();
