/* Window shell: navigation, notifications, dialogs, keyboard and game messages. */
(() => {
  const S = T.state, { $, $$, el, esc, fa, text, html } = T;
  const app = $('#app');
  let page = null, pageId = null, frame = null, modal = null, menu = null, side = {}, clock = null, full = false;
  const NAV = [['Trade', ['terminal', 'portfolio', 'scanner']], ['Research', ['news', 'alerts', 'calculator', 'replay']], ['Results', ['journal', 'leaderboard']], ['Setup', ['accounts', 'settings']]];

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
  document.addEventListener('mousedown', (e) => { if (menu && !menu.contains(e.target)) closeMenu(); });

  T.hintBar = (keys) => `<div class="keys">${keys.map(([k, l, main], i) => `<span><kbd class="${main || (i === 0 && k !== 'Esc') ? 'main' : ''}">${esc(k)}</kbd>${esc(l)}</span>`).join('')}</div>`;

  // ── alerts & accounts shared by pages ─────────────────────────
  T.addAlert = async (d) => { const r = await T.api('alertAdd', d); if (!r.ok) { T.sound('reject'); T.toast({ kind: 'error', title: 'Alert not saved', text: r.err }); return false; } S.alerts = T.rows(r.data); T.sound('tick'); T.emit('alerts'); return true; };
  T.removeAlert = async (id) => { const r = await T.api('alertRemove', { id }); if (r.ok) { S.alerts = T.rows(r.data); T.emit('alerts'); } };
  T.selectAccount = (id) => { if (!S.accounts[id]) return; S.active = +id; T.api('selectAccount', { account: S.active }); drawSide(); T.go(pageId, true); };

  // ── frame & sidebar ───────────────────────────────────────────
  function build() {
    app.className = `open ${S.device === 'laptop' || S.device === 'tablet' ? S.device : 'panelled'}${full && S.device === 'laptop' ? ' full' : ''}${S.settings.mini ? ' mini' : ''}`;
    app.style.setProperty('--fw', frame?.w || 0.85); app.style.setProperty('--fh', frame?.h || 0.943);
    app.innerHTML = `<div class="frame"><section class="window"><header class="top"><i class="sq"></i><h1 data-r="title"></h1><span class="chip">v${esc(S.cfg.ui.version)}</span><button class="close" data-r="close">Close</button></header>
      <div class="body"><nav class="side" data-r="side"></nav><main class="main"><div class="page" data-r="page"></div><div class="kbar" data-r="kbar"></div></main></div></section></div>`;
    side = T.refs(app); side.close.onclick = shutdown; drawSide();
  }
  function drawSide() {
    const n = side.side; if (!n) return; if (!S.profile) { n.style.display = 'none'; return; } n.style.display = '';
    const a = T.account();
    n.innerHTML = `<div class="acct"><select class="in" data-r="acc">${Object.values(S.accounts).map((x) => `<option value="${x.id}" ${x.id === S.active ? 'selected' : ''}>${esc(T.kindName(x))}${x.status === 'failed' ? ' (closed)' : ''}</option>`).join('')}</select>
        <div class="eq" data-r="eq"></div><div class="row"><span>Day P&L</span><b data-r="day"></b></div><div class="row"><span>Open P&L</span><b data-r="open"></b></div><div class="row"><span>Buying power</span><b data-r="bp"></b></div>
        ${a?.kind === 'cash' ? `<div class="row"><span>Unsettled</span><b data-r="uns"></b></div>` : `<div class="row"><span data-r="hl">Margin health</span><b data-r="hv"></b></div><div class="meter" data-r="hm"><i></i></div>`}</div>
      <div class="scroll">${NAV.map(([g, ids]) => `<div class="grp"><span class="lab">${g}</span>${g === 'Trade' && a?.positions.length ? `<em>${a.positions.length}</em>` : ''}</div>${ids.filter((id) => T.pages[id]).map((id) => `<button class="nav ${id === pageId ? 'on' : ''}" data-go="${id}" title="${T.pages[id].title}">${fa(T.pages[id].icon)}<span>${T.pages[id].title}</span><em data-n="${id}"></em></button>`).join('')}`).join('')}</div>
      <div class="foot"><div class="ses"><span class="dot" data-r="dot"></span><span class="grow" data-r="ses"></span></div><button class="ses" data-r="mini" title="Collapse sidebar">${fa(S.settings.mini ? 'angles-right' : 'angles-left')}<span class="grow">Collapse</span></button></div>`;
    Object.assign(side, { hl: null, hv: null, hm: null, uns: null }, T.refs(n));
    side.acc.onchange = () => T.selectAccount(side.acc.value);
    side.mini.onclick = () => { T.setSettings({ mini: !S.settings.mini }); app.classList.toggle('mini', S.settings.mini); drawSide(); };
    n.onclick = (e) => { const b = e.target.closest('[data-go]'); if (b) { T.sound('tick'); T.go(b.dataset.go); } };
    liveSide();
  }
  function liveSide() {
    const a = T.account(), m = T.metrics(a); if (!side.eq || !m) return;
    text(side.eq, T.usd(m.equity)); text(side.day, T.pnl(m.day)); side.day.className = T.dir(m.day); text(side.open, T.pnl(m.open)); side.open.className = T.dir(m.open); text(side.bp, T.usd(Math.max(0, m.available)));
    if (side.uns) text(side.uns, T.usd(a.unsettled));
    if (side.hv) {
      const call = a.marginCallAt && a.marginCallAt > S.t, h = m.health; text(side.hl, call ? 'Margin call' : 'Margin health'); text(side.hv, call ? T.span(a.marginCallAt - S.t) : h === Infinity ? '—' : Math.min(999, h * 100).toFixed(0) + '%');
      side.hm.className = 'meter ' + (h < S.cfg.margin.warnRatio ? 'bad' : h < 2 ? 'warn' : ''); side.hm.firstChild.style.width = Math.min(100, h === Infinity ? 100 : ((h - 1) / 3) * 100) + '%';
    }
    const s = S.session, label = { open: 'Market open', pre: 'Pre-market', post: 'After hours', closed: 'Equities closed' }[s.code]; side.dot.className = 'dot ' + ({ open: '', pre: 'w', post: 'w', closed: 'o' }[s.code] || ''); text(side.ses, label + (s.next ? `, ${T.span(s.next - S.t)}` : ''));
    badge('news', S.unread); badge('alerts', S.alerts.length);
  }
  const badge = (id, n) => { const e = $(`[data-n="${id}"]`, side.side); if (e) text(e, n ? String(n) : ''); };

  // ── navigation ────────────────────────────────────────────────
  T.go = (id, force) => {
    if (!S.profile) id = 'welcome'; if (id === pageId && page && !force) return;
    page?.destroy?.(); closeMenu(); closeModal(); const p = T.pages[id] || T.pages.terminal; pageId = T.pages[id] ? id : 'terminal'; if (id === 'news') S.unread = 0;
    text(side.title, p.title); $$('.nav', app).forEach((b) => b.classList.toggle('on', b.dataset.go === pageId)); side.page.innerHTML = ''; page = p.mount(side.page) || {};
    const keys = page.keys ? page.keys() : []; side.kbar.innerHTML = T.hintBar([...keys, ['Esc', 'Close']]); liveSide();
  };
  T.refresh = () => { drawSide(); T.go(pageId, true); };

  // ── opening & closing ─────────────────────────────────────────
  function open(d) {
    T.load(d.boot); Object.values(S.accounts).forEach(T.fixAccount); S.news = T.rows(S.news); S.calendar = T.rows(S.calendar); S.alerts = T.rows(S.alerts);
    S.open = true; S.device = d.device; frame = d.frame; full = false; pageId = null; build(); T.go('terminal', true);
    clearInterval(clock); clock = setInterval(() => { if (S.open) page?.second?.(); }, 1000);
    T.post('camera', { sway: S.settings.sway });
  }
  async function shutdown() {
    if (!S.open) return; S.open = false; clearInterval(clock); app.classList.add('closing'); page?.destroy?.(); page = null; closeModal(); closeMenu();
    await new Promise((res) => setTimeout(res, 200)); app.className = ''; app.innerHTML = ''; side = {}; T.post('close');
  }

  document.addEventListener('keydown', (e) => {
    if (!S.open) return;
    if (e.key === 'Escape') { e.preventDefault(); if (modal) return closeModal(); if (menu) return closeMenu(); if (/INPUT|TEXTAREA/.test(document.activeElement?.tagName)) return document.activeElement.blur(); if (page?.escape?.()) return; return shutdown(); }
    if (modal || /INPUT|SELECT|TEXTAREA/.test(e.target.tagName) || e.altKey) return;
    if (S.device === 'laptop' && !e.ctrlKey && e.key.toLowerCase() === S.cfg.keys.fullscreen) { full = !full; app.classList.toggle('full', full); return; }
    if (e.repeat && !e.key.startsWith('Arrow')) return;
    if (page?.key?.(e)) e.preventDefault();
  });

  // ── messages from the game client ─────────────────────────────
  const name = (id) => (S.accounts[id] ? T.kindName(S.accounts[id]) : 'Account'), px = (d) => (S.by[d.sym] ? T.px(S.by[d.sym], d.price) : d.price.toLocaleString('en-US', { maximumFractionDigits: 5 }));
  const ON = {
    open, shutdown,
    batch: (l) => T.rows(l).forEach((x) => ON[x.a]?.(x.d)),
    hint(d) { html($('#hints'), d ? T.hintBar(T.rows(d).map((k) => T.rows(k))) : ''); },
    notice(d) { if (d.kind !== 'info') T.sound(d.kind === 'success' ? 'fill' : 'alert'); T.toast({ ...d, life: 7000 }); },
    tick(d) { T.onTick(d); page?.tick?.(); liveSide(); },
    account(d) { const known = S.accounts[d.id], n = known?.positions.length; S.accounts[d.id] = T.fixAccount(d); if (!known || n !== d.positions.length) drawSide(); if (d.id === S.active) page?.account?.(); T.emit('accounts'); },
    fill(d) {
      if (d.done) {
        const stop = d.role === 'sl'; T.sound(stop ? 'buzz' : 'fill');
        T.toast({ kind: stop ? 'warning' : 'success', title: stop ? 'Stopped out' : d.role === 'tp' ? 'Target hit' : 'Order filled', text: `${d.side === 'buy' ? 'Bought' : 'Sold'} ${T.qty(d.qty)} ${d.sym} at ${px(d)}${d.realized ? `. P&L ${T.pnl(d.realized)}` : ''}` });
      }
      if (d.account === S.active) page?.fill?.(d);
    },
    order(d) {
      const what = `${d.side === 'buy' ? 'Buy' : 'Sell'} ${T.qty(d.qty)} ${d.sym}`;
      if (d.kind === 'cancelled') { T.sound('cancel'); T.toast({ title: 'Order cancelled', text: d.reason && d.reason !== 'Cancelled' ? `${what}. ${d.reason}` : what, life: 3000 }); }
      if (d.kind === 'rejected') { T.sound('reject'); T.toast({ kind: 'error', title: 'Order rejected', text: `${what}. ${d.reason || ''}` }); }
      if (d.kind === 'working' && !d.filled) T.toast({ title: 'Order working', text: what, life: 3000 });
    },
    alert(d) { S.alerts = S.alerts.filter((a) => a.id !== d.id); if (!d.silent) { T.sound('alert'); T.toast({ kind: 'warning', icon: 'bell', title: 'Price alert', text: d.text, life: 8000 }); } T.emit('alerts'); page?.alerts?.(); },
    margin(d) {
      T.sound('buzz');
      if (d.stage === 'call') T.toast({ kind: 'warning', icon: 'triangle-exclamation', title: 'Margin call', text: `Add ${T.usd(d.need)} or reduce your positions within ${S.cfg ? S.cfg.margin.callSeconds : 45} seconds.`, life: 12000 });
      else T.toast({ kind: 'error', title: 'Position liquidated', text: `${d.sym} on ${name(d.account)}: ${d.reason}.`, life: 9000 });
    },
    news(d) { S.news.unshift(d); S.news.length = Math.min(S.news.length, 60); if (pageId !== 'news') S.unread++; const mine = d.symbol && (d.symbol === S.focus || T.position(d.symbol)); if (mine || d.kind === 'macro' || d.kind === 'earnings') { T.sound('news'); T.toast({ icon: d.kind === 'halt' ? 'pause' : 'newspaper', kind: d.kind === 'halt' ? 'warning' : 'info', title: d.symbol || 'Market news', text: d.text, life: 7000 }); } page?.news?.(); },
    calendar(d) { S.calendar = T.rows(d); page?.news?.(); },
    session(d) { S.session = d; T.toast({ text: { open: 'The equity market is open.', pre: 'Pre-market trading has started.', post: 'After-hours trading has started.', closed: 'The equity market is closed.' }[d.code] }); page?.halt?.(); },
    halt(d) { const m = S.by[d.sym]; if (m) { m.halt = d.until; page?.halt?.(); } },
    rollover(d) { T.rows(d).forEach((x, i) => { const m = S.list[i]; if (m) [m.pc, m.ph, m.pl, m.o] = T.rows(x); }); },
  };
  T.receive = (action, data) => ON[action]?.(data);
  addEventListener('message', (e) => { if (e.data?.action) T.receive(e.data.action, e.data.data); });
  T.on('alerts', () => page?.alerts?.());
  T.on('settings', () => T.post('camera', { sway: S.settings.sway }));
})();
