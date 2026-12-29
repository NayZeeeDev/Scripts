/* Laptop desktop: wallpaper, status bar, icon rail, app windows and home widgets.
   Every entry in T.pages is an app; several can be open side by side. */
(() => {
  const S = T.state, { $, $$, el, esc, fa, text, html } = T;
  const app = $('#app');
  const RAIL = ['terminal', 'portfolio', 'scanner', 'news', 'alerts', 'calculator', 'replay', 'journal', 'leaderboard', 'accounts', 'settings'];
  const SIZE = { signup: [700, 660], signin: [400, 430], portfolio: [1240, 720], scanner: [1240, 740], news: [1180, 720], alerts: [1080, 640], calculator: [1080, 700], replay: [1320, 780], journal: [1440, 820], leaderboard: [780, 620], accounts: [1240, 800], settings: [1180, 700] };
  const WALLS = { ridges: 'Ridges', diamonds: 'Diamonds', plain: 'Plain' };
  const SNAP = { left: { x: 0, y: 0, w: 0.5, h: 1 }, right: { x: 0.5, y: 0, w: 0.5, h: 1 } };
  const GATE = ['signup', 'signin'];     // shown instead of the desktop until the player is signed in
  const MIN = 0.34, KEEP = 0.12;       // smallest window and the part that must stay on screen
  const wins = {};                     // id -> { id, el, page, box, max, min }
  let stack = [], hidden = [], ui = {}, frame = null, full = false, charge = null;

  const clamp = (v, lo, hi) => Math.max(lo, Math.min(hi, v));
  const unit = () => Math.min(innerWidth / 1920, innerHeight / 1080);
  const tablet = () => S.device === 'tablet';
  const top = () => stack.map((id) => wins[id]).filter((w) => !w.min).pop();
  const round = (b) => Object.fromEntries(Object.entries(b).map(([k, v]) => [k, +v.toFixed(4)]));

  // ── screen ────────────────────────────────────────────────────
  function build(shape) {
    frame = shape || frame; stack = []; hidden = []; Object.keys(wins).forEach((id) => delete wins[id]);
    app.className = `open ${S.device === 'laptop' || tablet() ? S.device : 'panelled'}`;
    app.style.setProperty('--fw', frame?.w || 0.85); app.style.setProperty('--fh', frame?.h || 0.943);
    app.innerHTML = `<div class="frame"><section class="window"><div class="wall" data-r="wall"></div><header class="sbar" data-r="bar"></header>
      <nav class="dock" data-r="dock"></nav><main class="desk" data-r="desk"><div class="home" data-r="home"></div><div class="snap" data-r="snap"></div></main><div class="kbar" data-r="kbar"></div></section></div>`;
    ui = T.refs(app); full = false; wallpaper(); drawBar(); drawDock(); drawHome();
  }
  const wallpaper = () => { if (ui.wall) ui.wall.className = 'wall ' + (WALLS[S.settings.wall] ? S.settings.wall : 'ridges'); };

  // ── icon rail ─────────────────────────────────────────────────
  function drawDock() {
    const icon = (id, name, label, cls = '') => `<button class="${cls}" data-d="${id}" aria-label="${label}">${fa(name)}<em data-n="${id}"></em><span class="tip">${label}</span></button>`;
    ui.dock.innerHTML = (S.profile ? icon('home', 'house', 'Desktop') + RAIL.map((id) => icon(id, T.pages[id].icon, T.pages[id].title)).join('') : '') + icon('exit', S.device === 'laptop' ? 'power-off' : 'arrow-right-from-bracket', S.device === 'laptop' ? 'Power' : tablet() ? 'Put tablet away' : 'Leave', 'close');
    ui.dock.onclick = (e) => {
      const id = e.target.closest('[data-d]')?.dataset.d; if (!id) return; T.sound('tick');
      if (id === 'exit') return leaveMenu(e); if (id === 'home') return showDesktop();
      const w = wins[id]; if (w && !w.min && top() === w) minimise(w); else T.go(id);
    };
    markDock();
  }
  function leaveMenu(e) {
    if (S.device !== 'laptop') return T.shutdown();
    T.menu([{ icon: 'arrow-right-from-bracket', label: 'Leave it on', run: () => T.shutdown() }, { icon: 'laptop', label: 'Close the lid', run: () => T.shutdown('close') }, { icon: 'power-off', label: 'Shut down', run: () => T.shutdown('off') }, ...(S.profile ? [null, { icon: 'lock', label: 'Sign out', run: T.signOut }] : [])], e);
  }
  function markDock() {
    const on = top();
    $$('[data-d]', ui.dock).forEach((b) => { const id = b.dataset.d; b.classList.toggle('on', id === 'home' ? !on : on?.id === id); b.classList.toggle('run', !!wins[id]); });
  }
  const badge = (id, n) => { const e = $(`[data-n="${id}"]`, ui.dock); if (e) text(e, n ? String(Math.min(n, 99)) : ''); };

  // ── status bar ────────────────────────────────────────────────
  function drawBar() {
    const a = T.account(), cell = (id, label) => `<div class="c"><span data-r="${id}L">${label}</span><b data-r="${id}"></b></div>`;
    ui.bar.innerHTML = `${S.profile && a ? `<select class="in acc" data-r="acc" aria-label="Account">${Object.values(S.accounts).map((x) => `<option value="${x.id}" ${x.id === S.active ? 'selected' : ''}>${esc(T.kindName(x))}${x.status === 'failed' ? ' (closed)' : ''}</option>`).join('')}</select>
      ${cell('eq', 'Equity')}${cell('day', 'Day')}${cell('open', 'Open')}${cell('bp', 'Buying power')}${a.kind === 'cash' ? cell('uns', 'Unsettled') : cell('hv', 'Margin health')}` : ''}
      <div class="grow"></div><div class="c"><i class="dot" data-r="dot"></i><span data-r="ses"></span></div>
      <button data-r="snd" title="Sound"></button><i class="st" data-r="net" title="Market data"></i><i class="st" data-r="bat" title="Battery"></i><time data-r="time"></time>`;
    ui = { wall: ui.wall, bar: ui.bar, dock: ui.dock, desk: ui.desk, home: ui.home, snap: ui.snap, kbar: ui.kbar, ...T.refs(ui.bar) };
    if (ui.acc) ui.acc.onchange = () => T.selectAccount(ui.acc.value);
    ui.snd.onclick = () => { T.setSettings({ sound: !S.settings.sound }); T.sound('tick'); };
    liveBar(); second();
  }
  function liveBar() {
    const a = T.account(), m = T.metrics(a), s = S.session;
    if (ui.eq && m) {
      text(ui.eq, T.usd(m.equity)); text(ui.day, T.pnl(m.day)); ui.day.className = T.dir(m.day); text(ui.open, T.pnl(m.open)); ui.open.className = T.dir(m.open); text(ui.bp, T.usd(Math.max(0, m.available)));
      if (ui.uns) text(ui.uns, T.usd(a.unsettled));
      if (ui.hv) {
        const call = a.marginCallAt && a.marginCallAt > S.t, h = m.health;
        text(ui.hvL, call ? 'Margin call' : 'Margin health'); text(ui.hv, call ? T.span(a.marginCallAt - S.t) : h === Infinity ? '—' : Math.min(999, h * 100).toFixed(0) + '%');
        ui.hv.className = h < S.cfg.margin.warnRatio ? 'dn' : h < 2 ? 'amb' : '';
      }
      badge('portfolio', a.positions.length); badge('news', S.unread); badge('alerts', S.alerts.length);
    }
    ui.dot.className = 'dot ' + ({ open: '', pre: 'w', post: 'w', closed: 'o' }[s.code] || '');
    text(ui.ses, { open: 'Market open', pre: 'Pre-market', post: 'After hours', closed: 'Equities closed' }[s.code] + (s.next ? `, ${T.span(s.next - S.t)}` : ''));
  }
  // clock, sound, feed and battery change slowly
  function second() {
    if (!ui.time) return; const now = new Date(), live = Date.now() - (S.seen || 0) < 6000, level = charge ? Math.round(charge.level * 100) : 100;
    text(ui.time, now.toLocaleDateString('en-US', { weekday: 'short', month: 'short', day: 'numeric' }) + '  ' + now.toLocaleTimeString('en-US', { hour: 'numeric', minute: '2-digit' }));
    html(ui.snd, fa(S.settings.sound ? 'volume-high' : 'volume-xmark')); ui.net.className = `st fa-solid fa-wifi${live ? '' : ' amb'}`; ui.net.title = live ? 'Market data is live' : 'Waiting for market data';
    ui.bat.className = `st fa-solid fa-battery-${level > 60 ? 'full' : level > 25 ? 'half' : 'quarter'}`; ui.bat.title = `Battery ${level}%`;
    liveHome(true);
  }

  // ── home widgets ──────────────────────────────────────────────
  function drawHome() {
    if (!S.profile) { ui.home.innerHTML = ''; return; }
    const card = (id, title, go) => `<section class="wid"><button class="lab" data-go="${go}">${title}${fa('chevron-right')}</button><div data-r="${id}"></div></section>`;
    ui.home.innerHTML = `<div class="col"><section class="wid clock"><b data-r="hTime"></b><span data-r="hDate"></span></section>${card('hAcc', 'Account', 'accounts')}</div>
      <div class="col">${card('hPos', 'Positions', 'portfolio')}${card('hMkt', 'Markets', 'scanner')}</div><div class="col">${card('hCal', 'Up next', 'news')}${card('hNews', 'Headlines', 'news')}</div>`;
    Object.assign(ui, T.refs(ui.home));
    ui.home.onclick = (e) => { const go = e.target.closest('[data-go]'), row = e.target.closest('[data-sym]'); if (row) { S.focus = row.dataset.sym; T.go('terminal', true); } else if (go) T.go(go.dataset.go); };
    liveHome(true);
  }
  const covered = () => stack.some((id) => !wins[id].min && (wins[id].max || tablet()));
  function liveHome(slow) {
    if (!ui.hAcc || covered()) return; const a = T.account(), m = T.metrics(a); if (!m) return;
    const kv = (k, v, d) => `<div class="kv"><span>${k}</span><b class="${d === undefined ? '' : T.dir(d)}">${v}</b></div>`, none = (t) => `<p class="mut">${t}</p>`;
    html(ui.hAcc, `<div class="big">${T.usd(m.equity)}</div>${kv('Day P&L', T.pnl(m.day), m.day)}${kv('Open P&L', T.pnl(m.open), m.open)}${kv('Buying power', T.usd(Math.max(0, m.available)))}`);
    html(ui.hPos, a.positions.slice(0, 5).map((p) => { const x = S.by[p.sym], v = T.profit(x, p.avg, T.mark(x), p.qty); return `<div class="kv go" data-sym="${p.sym}"><span><b>${p.sym}</b> ${p.qty > 0 ? 'Long' : 'Short'} ${T.qty(Math.abs(p.qty))}</span><b class="${T.dir(v)}">${T.pnl(v)}</b></div>`; }).join('') || none('No open positions'));
    if (!slow) return; const now = new Date();
    text(ui.hTime, now.toLocaleTimeString('en-US', { hour: 'numeric', minute: '2-digit' })); text(ui.hDate, now.toLocaleDateString('en-US', { weekday: 'long', month: 'long', day: 'numeric' }));
    const list = [...new Set([...(S.watchlists[0]?.symbols || []), ...S.list.map((x) => x.s)])].slice(0, 6).map((s) => S.by[s]).filter(Boolean);
    html(ui.hMkt, list.map((x) => { const c = T.change(x); return `<div class="kv go mk" data-sym="${x.s}"><span><b>${x.s}</b></span>${T.spark(x.spark)}<b>${T.px(x, x.q.last)}</b><b class="${T.dir(c)}">${T.pct(c)}</b></div>`; }).join(''));
    html(ui.hCal, S.calendar.filter((c) => c.at > S.t).sort((x, y) => x.at - y.at).slice(0, 4).map((c) => `<div class="kv"><span class="cut">${esc(c.title)}</span><b>${T.span(c.at - S.t)}</b></div>`).join('') || none('Nothing scheduled'));
    html(ui.hNews, S.news.slice(0, 4).map((n) => `<p>${esc(n.text)}</p>`).join('') || none('No headlines yet'));
  }

  // ── windows ───────────────────────────────────────────────────
  const saved = () => (S.workspace.wins && !Array.isArray(S.workspace.wins) ? S.workspace.wins : (S.workspace.wins = {}));
  const remember = (w) => { if (GATE.includes(w.id)) return; saved()[w.id] = { ...round(w.box), max: w.max }; T.saveWorkspace(); };
  function place(w) {
    const full_ = w.max || (tablet() && !GATE.includes(w.id)), b = full_ ? { x: 0, y: 0, w: 1, h: 1 } : w.box;
    w.el.classList.toggle('max', full_); w.el.classList.toggle('min', w.min);
    Object.assign(w.el.style, { left: b.x * 100 + '%', top: b.y * 100 + '%', width: b.w * 100 + '%', height: b.h * 100 + '%' });
    w.el.classList.toggle('narrow', (b.w * ui.desk.clientWidth) / unit() < (w.id === 'terminal' ? 1160 : 1000));
  }
  function startBox(id) {
    const old = saved()[id]; if (old && old.w >= MIN && old.h >= MIN) return { box: { x: clamp(old.x, 0, 1 - KEEP), y: clamp(old.y, 0, 1 - KEEP), w: old.w, h: old.h }, max: !!old.max };
    const d = ui.desk.getBoundingClientRect(), u = unit(), [sw, sh] = SIZE[id] || [1300, 780], w = Math.min(0.96, (sw * u) / d.width), h = Math.min(0.96, (sh * u) / d.height), step = GATE.includes(id) ? 0 : (stack.length % 5) * 0.018;
    return { box: { x: clamp((1 - w) / 2 + step, 0, 1 - w), y: clamp((1 - h) / 2 + step, 0, 1 - h), w, h }, max: id === 'terminal' };
  }
  function mount(w) {
    w.page?.destroy?.(); const root = el('<div class="page"></div>'); $('.page', w.el).replaceWith(root);
    w.page = T.pages[w.id].mount(root) || {};
  }
  function focus(w) {
    if (w) { stack = stack.filter((id) => id !== w.id).concat(w.id); }
    const on = top(); stack.forEach((id, i) => { wins[id].el.style.zIndex = 10 + i; wins[id].el.classList.toggle('on', wins[id] === on); });
    if (on?.id === 'news') S.unread = 0;
    ui.kbar.innerHTML = T.hintBar([...(on?.page?.keys?.() || []), ['Esc', 'Close']]); markDock(); liveBar(); liveHome(true);
  }
  function openWindow(id) {
    const p = T.pages[id], fixed = GATE.includes(id);
    const w = (wins[id] = { id, min: false, ...startBox(id) });
    w.el = el(`<section class="win ${fixed ? 'gate' : ''}" data-w="${id}"><header class="wbar"><i class="sq"></i><h1>${p.title}</h1>${fixed ? '' : `<button data-c="min" aria-label="Minimise">${fa('minus')}</button>${tablet() ? '' : `<button data-c="max" aria-label="Maximise">${fa('expand')}</button>`}<button data-c="close" aria-label="Close window">${fa('xmark')}</button>`}</header><div class="page"></div>${fixed ? '' : ['l', 'r', 'b', 'c'].map((k) => `<i class="rz ${k}" data-z="${k}"></i>`).join('')}</section>`);
    ui.desk.appendChild(w.el); stack.push(id); place(w); mount(w);
    w.el.addEventListener('pointerdown', () => { if (top() !== w) focus(w); }, true);
    w.el.addEventListener('click', (e) => { const c = e.target.closest('[data-c]')?.dataset.c; if (c === 'min') minimise(w); if (c === 'max') toggleMax(w); if (c === 'close') closeWindow(id); });
    if (!fixed) { const bar = $('.wbar', w.el); bar.addEventListener('dblclick', (e) => { if (!e.target.closest('button')) toggleMax(w); }); bar.addEventListener('pointerdown', (e) => drag(w, e)); $$('.rz', w.el).forEach((z) => z.addEventListener('pointerdown', (e) => resize(w, e, z.dataset.z))); }
    return w;
  }
  function closeWindow(id) { const w = wins[id]; if (!w) return; w.page?.destroy?.(); w.el.remove(); delete wins[id]; stack = stack.filter((x) => x !== id); focus(); }
  function minimise(w) { w.min = true; place(w); focus(); }
  function toggleMax(w) { if (tablet()) return; w.max = !w.max; place(w); remember(w); }
  function showDesktop() {
    const open = stack.filter((id) => !wins[id].min);
    if (open.length) { hidden = open; open.forEach((id) => { wins[id].min = true; place(wins[id]); }); } else { hidden.filter((id) => wins[id]).forEach((id) => { wins[id].min = false; place(wins[id]); }); hidden = []; }
    focus();
  }

  // follows the pointer until release; `move` gets the pointer as a share of the desktop
  function track(e, move, done) {
    const d = ui.desk.getBoundingClientRect(), at = (ev) => ({ x: (ev.clientX - d.left) / d.width, y: (ev.clientY - d.top) / d.height }), from = at(e);
    const onMove = (ev) => move(at(ev), from), up = () => { removeEventListener('pointermove', onMove); removeEventListener('pointerup', up); app.classList.remove('dragging'); done?.(); };
    e.preventDefault(); app.classList.add('dragging'); addEventListener('pointermove', onMove); addEventListener('pointerup', up);
  }
  function drag(w, e) {
    if (tablet() || e.button || e.target.closest('button')) return; let snap = null, start = { ...w.box }, moved = false;
    track(e, (p, from) => {
      if (!moved && Math.hypot(p.x - from.x, p.y - from.y) < 0.006) return;
      if (!moved) { moved = true; if (w.max) { w.max = false; start = { ...w.box, x: from.x - w.box.w * from.x, y: 0 }; } }
      w.box.x = clamp(start.x + p.x - from.x, KEEP - w.box.w, 1 - KEEP); w.box.y = clamp(start.y + p.y - from.y, 0, 1 - 0.05); place(w);
      snap = p.y < 0.004 ? 'max' : p.x < 0.012 ? 'left' : p.x > 0.988 ? 'right' : null; ui.snap.className = 'snap ' + (snap || '');
    }, () => { ui.snap.className = 'snap'; if (!moved) return; if (snap === 'max') { w.box = start; w.max = true; } else if (snap) w.box = { ...SNAP[snap] }; place(w); remember(w); });
  }
  function resize(w, e, edge) {
    const b = { ...w.box };
    track(e, (p, from) => {
      const dx = p.x - from.x, dy = p.y - from.y;
      if (edge === 'l') { const x = clamp(b.x + dx, 0, b.x + b.w - MIN); w.box.w = b.w + b.x - x; w.box.x = x; } else if (edge !== 'b') w.box.w = clamp(b.w + dx, MIN, 1 - b.x);
      if (edge === 'b' || edge === 'c') w.box.h = clamp(b.h + dy, MIN, 1 - b.y);
      place(w);
    }, () => remember(w));
  }

  // ── used by the rest of the page ──────────────────────────────
  T.go = (id, force) => {
    if (!ui.desk) return;
    if (!S.profile) id = S.gate.name ? 'signin' : 'signup'; else if (!T.pages[id]) id = 'terminal';
    T.closeLayers(); const w = wins[id];
    if (!w) return focus(openWindow(id));
    const back = w.min; w.min = false; place(w); if (force) mount(w); else if (back) w.page.tick?.(); focus(w);
  };
  T.refresh = () => { if (!ui.bar) return; T.closeLayers(); drawBar(); drawDock(); drawHome(); stack.forEach((id) => mount(wins[id])); focus(); };
  T.desk = {
    WALLS, build, wallpaper,
    // game messages can still arrive while the screen is closing
    bar() { if (ui.bar) drawBar(); }, second,
    live() { if (!ui.bar) return; S.seen = Date.now(); liveBar(); liveHome(); },
    // calls a page method on every open window; minimised ones skip live ticks
    each(method, arg) { stack.slice().forEach((id) => { const w = wins[id]; if (w && !(method === 'tick' && w.min)) w.page?.[method]?.(arg); }); },
    top: () => top()?.page, isTop: (id) => top()?.id === id,
    destroy() { stack.forEach((id) => wins[id].page?.destroy?.()); stack = []; ui = {}; },
    toggleFull() { full = !full; app.classList.toggle('full', full); stack.forEach((id) => place(wins[id])); },
    resetWindows() { S.workspace.wins = {}; stack.forEach((id) => { Object.assign(wins[id], startBox(id)); place(wins[id]); }); T.saveWorkspace(); },
  };
  T.on('settings', () => { if (ui.snd) second(); wallpaper(); });
  navigator.getBattery?.().then((b) => { charge = b; }).catch(() => {});
})();
