/* NAYZEEE AMBULANCE · web shell                                                        window.UI

   Views load on demand: views/<name>.js (+ .css) the first time <name> opens.
     UI.view('name', {
       through: true,                 // the view lets the mouse through (HUD); default false
       open(data, root) {},           // root = fresh <div class="view v-name">
       close() {},                    // stop loops, dispose scenes; root is removed afterwards
       msg: { event(data) {} },       // EMS.UI.Send(view, 'event', data)
       key(e, down) {},               // keyboard while open (return true = handled); Esc closes unless handled
       preview(q) {},                 // browser preview: index.html?view=name&stage=… → call UI.open(name, sampleData)
     })
   3D views first need UI.need3d() → Promise (loads three.js + core/skin3d.js once).

   UI.post(name, data) → Promise      NUI callback (EMS.UI.On); in the browser UI.mock(name, fn) answers
   UI.t(key, ...args)                 locale string with %s
   UI.el(html) → element   UI.icon(name) → svg string   UI.esc(s)   UI.money(n)   UI.clock(sec) → '02:05'   UI.n(value, digits)
   UI.toast({ message, type })        UI.sound.click() .tick() .good() .bad() .beep(hz, ms)
   UI.dock(opts) → dock               the bottom card every procedure uses:
       { step, steps, title, text (HTML allowed), tone ('warn'|'bad'),
         stats: [{ k, v, u, tone }],
         gauge: { label, value, unit, pct 0..1, band: [a, b] 0..1, mark 0..1, note, tone },
         tools: [{ id, key, label, icon, state: 'on'|'off'|'next'|'', count }],   number keys / clicks call onTool(id)
         hints: [{ keys: ['LMB'], label }],
         onTool(id), onPause() → snapshot | null (P = step away; null = finish the move first), onAbort() (hold Esc) }
     dock.set(patch)  dock.flash(text, tone, ms)  dock.el  dock.remove()
   UI.game = { finish(result), stop(snapshot) }        ends the running treatment (client/core/treat.lua)
*/
(() => {
  const inGame = !!window.GetParentResourceName || !!window.invokeNative;
  const RES = window.GetParentResourceName ? window.GetParentResourceName() : 'nayzeee-ambulance';
  const views = {}, live = {}, mocks = {};
  let locale = {}, cfg = { sounds: true };
  const $ = id => document.getElementById(id);
  const UI = window.UI = { inGame, cfg };
  window.NZA = { cfg, inGame, perf: {} };           // read by core/skin3d.js

  // ── helpers ──
  UI.esc = s => String(s ?? '').replace(/[&<>"']/g, c => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));
  UI.t = (key, ...a) => { let i = 0; return (locale[key] ?? key).replace(/%%|%[sd]/g, m => m === '%%' ? '%' : String(a[i++] ?? '')); };
  UI.el = html => { const t = document.createElement('template'); t.innerHTML = html.trim(); return t.content.firstElementChild; };
  UI.money = n => '$' + Math.round(n || 0).toLocaleString('en-US');
  UI.n = (v, d = 0) => Number(v || 0).toFixed(d);
  UI.clock = s => { s = Math.max(0, Math.ceil(s)); return String(Math.floor(s / 60)).padStart(2, '0') + ':' + String(s % 60).padStart(2, '0'); };
  UI.clamp = (v, a, b) => Math.min(b, Math.max(a, v));
  UI.lerp = (a, b, t) => a + (b - a) * t;
  UI.rng = seed => { let s = (seed >>> 0) || 1; return () => { s = (s + 0x6D2B79F5) | 0; let t = Math.imul(s ^ (s >>> 15), 1 | s); t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t; return ((t ^ (t >>> 14)) >>> 0) / 4294967296; }; };

  const I = {
    drop: '<path d="M12 3s6 7 6 11a6 6 0 0 1-12 0c0-4 6-11 6-11z"/>', heart: '<path d="M20 8.5c0 5-8 11-8 11s-8-6-8-11a4 4 0 0 1 8-1.5 4 4 0 0 1 8 1.5z"/>',
    pulse: '<path d="M3 12h4l2-6 4 12 2-6h6"/>', bone: '<path d="M7 7a2 2 0 1 0-3 2.5A2 2 0 1 0 7 12l5-5a2 2 0 1 0 2.5-3A2 2 0 1 0 12 7M17 17a2 2 0 1 0 3-2.5A2 2 0 1 0 17 12l-5 5a2 2 0 1 0-2.5 3A2 2 0 1 0 12 17"/>',
    syringe: '<path d="m18 3 3 3M19.5 4.5 16 8M9 7l8 8-6 6-8-0 0-0M9 7l-4 4 8 8M7 13l3 3M3 21l4-4"/>', needle: '<path d="M4 20 18 6a2 2 0 1 1 1 1L5 21M8 16c3 3 7 1 9-2"/>',
    scissors: '<circle cx="6" cy="6" r="2.5"/><circle cx="6" cy="18" r="2.5"/><path d="M8 7.5 20 17M8 16.5 20 7"/>', square: '<rect x="4" y="5" width="16" height="14" rx="2"/><path d="M8 9h8v6H8z"/>',
    spray: '<path d="M8 10h7v11H8zM10 10V6h4v4M14 6h3M19 4v.01M21 6v.01M19 8v.01"/>', blade: '<path d="M4 20 15 9l5-5-1 6L9 20z"/>', roller: '<rect x="4" y="5" width="16" height="6" rx="3"/><path d="M12 11v9M9 20h6"/>',
    grid: '<path d="M4 4h16v16H4zM4 9.3h16M4 14.6h16M9.3 4v16M14.6 4v16"/>', staple: '<path d="M5 19V8h14v11M9 8V5h6v3"/>', scan: '<path d="M4 8V5a1 1 0 0 1 1-1h3M16 4h3a1 1 0 0 1 1 1v3M20 16v3a1 1 0 0 1-1 1h-3M8 20H5a1 1 0 0 1-1-1v-3M4 12h16"/>',
    pin: '<path d="M12 21s7-6.5 7-11.5A7 7 0 0 0 5 9.5C5 14.5 12 21 12 21z"/><circle cx="12" cy="9.5" r="2.5"/>', check: '<path d="m5 12.5 4.5 4.5L19 7.5"/>', x: '<path d="M6 6l12 12M18 6 6 18"/>', plus: '<path d="M12 5v14M5 12h14"/>', minus: '<path d="M5 12h14"/>',
    search: '<circle cx="11" cy="11" r="6.5"/><path d="m16 16 4.5 4.5"/>', cart: '<path d="M3 4h2l2.5 11h10L20 7H6"/><circle cx="9" cy="19" r="1.5"/><circle cx="16" cy="19" r="1.5"/>', trash: '<path d="M4 7h16M9 7V4h6v3M6 7l1 13h10l1-13"/>',
    clock: '<circle cx="12" cy="12" r="8.5"/><path d="M12 7.5V12l3 2"/>', box: '<path d="M4 8l8-4 8 4v8l-8 4-8-4zM4 8l8 4 8-4M12 12v8"/>', ambulance: '<path d="M3 7h11v9H3zM14 10h4l3 3v3h-7M6 11.5h4M8 9.5v4"/><circle cx="7" cy="17.5" r="1.8"/><circle cx="17" cy="17.5" r="1.8"/>',
    heli: '<path d="M4 6h14M11 6v3M5 14a6 6 0 0 1 6-5h2a5 5 0 0 1 5 5v1H8a3 3 0 0 1-3-1zM18 13l4-3M7 19h10"/>', pill: '<rect x="3" y="8.5" width="18" height="7" rx="3.5" transform="rotate(-40 12 12)"/><path d="m9.5 8.8 5 6"/>', ticket: '<path d="M4 7h16v3a2 2 0 0 0 0 4v3H4v-3a2 2 0 0 0 0-4zM14 7v10"/>',
    screen: '<rect x="3" y="5" width="18" height="12" rx="1.5"/><path d="M9 20h6"/>', bed: '<path d="M3 18V7M3 13h18v5M21 13a4 4 0 0 0-4-4h-6v4"/><circle cx="7" cy="10.5" r="1.5"/>', user: '<circle cx="12" cy="8" r="3.5"/><path d="M5 20a7 7 0 0 1 14 0"/>', users: '<circle cx="9" cy="8.5" r="3"/><path d="M3 19a6 6 0 0 1 12 0M16 6a3 3 0 0 1 0 5.5M17 14a6 6 0 0 1 4 5"/>',
    shield: '<path d="M12 3l7 3v5c0 5-3.5 8-7 10-3.5-2-7-5-7-10V6z"/>', gear: '<circle cx="12" cy="12" r="3"/><path d="M12 3v3M12 18v3M3 12h3M18 12h3M5.6 5.6l2.2 2.2M16.2 16.2l2.2 2.2M18.4 5.6l-2.2 2.2M7.8 16.2l-2.2 2.2"/>', bolt: '<path d="M13 3 5 14h6l-1 7 8-11h-6z"/>', info: '<circle cx="12" cy="12" r="8.5"/><path d="M12 11v5M12 8v.01"/>', alert: '<path d="M12 4 3 19h18zM12 10v4M12 16.5v.01"/>',
    arrow: '<path d="M5 12h14M13 6l6 6-6 6"/>', chevron: '<path d="m9 6 6 6-6 6"/>', move: '<path d="M12 3v18M3 12h18M12 3l-2.5 2.5M12 3l2.5 2.5M12 21l-2.5-2.5M12 21l2.5-2.5M3 12l2.5-2.5M3 12l2.5 2.5M21 12l-2.5-2.5M21 12l-2.5 2.5"/>', rotate: '<path d="M20 12a8 8 0 1 1-2.5-5.8M20 3v4h-4"/>', phone: '<path d="M5 4h4l1.5 5-2 1.5a12 12 0 0 0 5 5L15 13.5 20 15v4a1.5 1.5 0 0 1-1.6 1.5A15 15 0 0 1 3.5 5.6 1.5 1.5 0 0 1 5 4z"/>', pause: '<path d="M9 5v14M15 5v14"/>', wire: '<path d="M3 18c4 0 4-10 8-10s3 8 6 8 2-6 4-6"/>', edit: '<path d="M4 20h4L19 9l-4-4L4 16zM13 7l4 4"/>', bag: '<path d="M7 4h10v3H7zM6 7h12l1 13H5zM12 11v5M9.5 13.5h5"/>',
  };
  UI.icon = n => `<svg class="i" viewBox="0 0 24 24">${I[n] || I.info}</svg>`;

  // ── bridge ──
  UI.mock = (name, fn) => { mocks[name] = fn; };
  UI.post = async (name, data = {}) => {
    if (!inGame) { console.debug('[post]', name, data); return mocks[name] ? mocks[name](data) : { ok: true }; }
    try { return await (await fetch(`https://${RES}/${name}`, { method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify(data) })).json(); }
    catch (e) { return { ok: false }; }
  };
  UI.game = { finish: result => UI.post('game:finish', { result }), stop: snapshot => UI.post('game:stop', { snapshot: snapshot || null }) };

  // ── on-demand loading ──
  const loaded = {};
  const load = src => loaded[src] ||= new Promise((ok, no) => { const s = document.createElement('script'); s.src = src; s.onload = ok; s.onerror = () => { delete loaded[src]; no(new Error(src)); }; document.head.append(s); });
  const style = href => loaded[href] ||= new Promise(ok => { const l = document.createElement('link'); l.rel = 'stylesheet'; l.href = href; l.onload = l.onerror = ok; document.head.append(l); });
  UI.load = load;
  UI.need3d = () => load('vendor/three.min.js').then(() => load('core/skin3d.js'));
  UI.view = (name, def) => { views[name] = def; };
  const fetchView = async name => { if (!views[name]) await Promise.all([style(`views/${name}.css`), load(`views/${name}.js`)]); return views[name]; };

  // ── views ──
  UI.open = async (name, data = {}) => {
    UI.close(name, true);
    const token = live[name] = { early: [] };
    let def;
    try { def = await fetchView(name); } catch (e) { console.error('view', name, e); delete live[name]; UI.post('close', { view: name }); return; }
    if (live[name] !== token) return;
    token.def = def;
    token.root = UI.el(`<div class="view in v-${name}${def.through ? ' through' : ''}"></div>`);
    $('views').append(token.root);
    try { await def.open?.(data, token.root); } catch (e) { console.error(`[${name}] open`, e); }
    for (const [m, d] of token.early) def.msg?.[m]?.(d);
    token.early = null;
  };
  UI.close = (name, silent) => {
    const v = live[name];
    if (!v) return;
    delete live[name];
    try { v.def?.close?.(); } catch (e) { console.error(`[${name}] close`, e); }
    v.root?.remove();
    if (!silent) UI.post('close', { view: name });
  };
  UI.isOpen = name => !!live[name];

  const onKey = (e, down) => {
    if (down && e.repeat && !e.target.closest?.('input,textarea')) return;
    const typing = e.target.closest?.('input,textarea');
    for (const d of [...docks].reverse()) if (!typing && d.key(e, down)) { e.preventDefault(); return; }
    for (const [name, v] of Object.entries(live).reverse()) {
      if (!v.def || v.def.through) continue;
      if (v.def.key?.(e, down)) { e.preventDefault(); return; }
      if (down && e.key === 'Escape') { UI.close(name); return; }
    }
  };
  addEventListener('keydown', e => onKey(e, true));
  addEventListener('keyup', e => onKey(e, false));

  // ── dock ──
  const docks = new Set();
  UI.dock = opts => {
    const o = Object.assign({ tools: [], hints: [], stats: [] }, opts);
    const el = UI.el(`<div class="dock"><div class="d-main"><div><div class="d-steps"></div><h2></h2><p></p></div><div class="d-side"><div class="d-stats"></div><div class="d-gauge"></div></div></div><div class="d-foot"></div></div>`);
    const q = s => el.querySelector(s), last = {};
    const put = (sel, html) => { if (last[sel] !== html) { last[sel] = html; q(sel).innerHTML = html; } };
    let flashT = 0, flash = null, hold = 0, holdT = 0;
    const holding = on => {
      clearInterval(holdT);
      hold = 0;
      const h = () => q('.hold')?.style.setProperty('--h', hold);
      if (on) holdT = setInterval(() => { hold += .06; h(); if (hold >= 1) { clearInterval(holdT); hold = 0; h(); o.onAbort(); } }, 40);
      h();
    };
    const pause = () => {
      const snap = o.onPause();
      if (!snap) return d.flash(UI.t('dock.finish_move'), 'warn');
      UI.game.stop(snap);
    };
    const d = {
      el,
      set(patch) {
        Object.assign(o, patch);
        const seg = o.steps ? `<b class="num">${o.step}/${o.steps}</b><span class="d-segs">${Array.from({ length: o.steps }, (_, i) => `<i class="${i + 1 < o.step ? 'done' : i + 1 === o.step ? 'on' : ''}"></i>`).join('')}</span>` : '';
        put('.d-steps', seg);
        q('.d-steps').hidden = !seg;
        put('h2', UI.esc(o.title || ''));
        put('p', flash ? flash.text : o.text || '');
        q('p').className = flash ? flash.tone : o.tone || '';
        put('.d-stats', o.stats.map(s => `<div class="${s.tone || ''}"><span>${UI.esc(s.k)}</span><b>${UI.esc(s.v)}${s.u ? `<small>${UI.esc(s.u)}</small>` : ''}</b></div>`).join(''));
        const g = o.gauge, pc = v => (UI.clamp(v, 0, 1) * 100).toFixed(1) + '%';
        put('.d-gauge', g ? `<div class="gauge ${g.tone || ''}"><div class="g-l"><span>${UI.esc(g.label)}</span><span>${UI.esc(g.note || '')}</span></div><b>${UI.esc(g.value)}${g.unit ? `<small>${UI.esc(g.unit)}</small>` : ''}</b><div class="g-t">${g.pct != null ? `<i style="width:${pc(g.pct)}"></i>` : ''}${g.band ? `<u style="left:${pc(g.band[0])};width:${pc(g.band[1] - g.band[0])}"></u>` : ''}${g.mark != null ? `<s style="left:${pc(g.mark)}"></s>` : ''}</div></div>` : '');
        q('.d-side').hidden = !g && !o.stats.length;
        const keys = o.hints.map(h => `<span>${h.keys.map(k => `<kbd>${UI.esc(k)}</kbd>`).join('')}${UI.esc(h.label)}</span>`).join('')
          + (o.onPause ? `<span class="hold0" data-a="pause"><kbd>P</kbd>${UI.t('dock.step_away')}</span>` : '')
          + (o.onAbort ? `<span class="hold" data-a="abort"><kbd>Esc</kbd>${UI.t('dock.hold_stop')}</span>` : '');
        const foot = o.tools.map(t => `<button class="dtool ${t.state || ''}" data-t="${UI.esc(t.id)}"><kbd>${UI.esc(t.key)}</kbd>${t.icon ? UI.icon(t.icon) : ''}${UI.esc(t.label)}${t.count != null ? `<sup>${t.count}</sup>` : ''}</button>`).join('') + (keys ? `<div class="d-keys">${keys}</div>` : '');
        put('.d-foot', foot);
        q('.d-foot').hidden = !foot;
        return d;
      },
      flash(text, tone = '', ms = 2200) { flash = { text: UI.esc(text), tone }; clearTimeout(flashT); flashT = setTimeout(() => { flash = null; d.set({}); }, ms); d.set({}); },
      key(e, down) {
        if (e.key === 'Escape' && o.onAbort) { holding(down); return true; }
        if (!down) return false;
        if (e.code === 'KeyP' && o.onPause) { pause(); return true; }
        const t = o.tools.find(x => String(x.key).toLowerCase() === e.key.toLowerCase());
        if (t && o.onTool) { if (t.state !== 'off') { UI.sound.click(); o.onTool(t.id); } return true; }
        return false;
      },
      remove() { clearInterval(holdT); clearTimeout(flashT); docks.delete(d); el.remove(); },
    };
    el.addEventListener('pointerdown', e => {
      e.stopPropagation();
      const t = e.target.closest('[data-t]'), a = e.target.closest('[data-a]')?.dataset.a;
      if (t && o.onTool && !t.classList.contains('off')) { UI.sound.click(); o.onTool(t.dataset.t); }
      if (a === 'pause') pause();
      if (a === 'abort') { holding(true); addEventListener('pointerup', () => holding(false), { once: true }); }
    });
    docks.add(d);
    $('docks').append(el);
    return d.set({});
  };

  // ── prompts, progress, toasts ──
  const prompts = {};
  const prompt = (id, d) => {
    prompts[id]?.remove();
    delete prompts[id];
    if (d) { prompts[id] = UI.el(`<div class="prompt"><kbd>${UI.esc(d.key)}</kbd>${UI.esc(d.label)}${d.sub ? `<small>${UI.esc(d.sub)}</small>` : ''}</div>`); $('prompts').append(prompts[id]); }
  };
  const progress = d => {
    $('progress').replaceChildren();
    if (!d) return;
    const el = UI.el(`<div class="prog"><div>${UI.esc(d.label)}${d.cancel ? `<span><kbd>X</kbd> ${UI.t('dock.cancel')}</span>` : ''}</div><div class="bar"><i></i></div></div>`);
    $('progress').append(el);
    el.querySelector('i').animate([{ width: '0%' }, { width: '100%' }], { duration: d.ms, fill: 'forwards' });
  };
  UI.toast = d => {
    const el = UI.el(`<div class="toast ${UI.esc(d.type || 'info')}">${UI.icon(d.type === 'error' || d.type === 'warning' ? 'alert' : d.type === 'success' ? 'check' : 'info')}<div>${d.title ? `<b>${UI.esc(d.title)}</b>` : ''}${UI.esc(d.message)}</div></div>`);
    $('toasts').append(el);
    while ($('toasts').children.length > 5) $('toasts').firstChild.remove();
    setTimeout(() => { el.classList.add('out'); setTimeout(() => el.remove(), 260); }, d.duration || 4500);
  };

  // ── sound (synthesised, no files) ──
  let ac;
  const tone = (hz, ms, vol = .05, type = 'sine', to) => {
    if (!cfg.sounds) return;
    try {
      ac ||= new AudioContext();
      const o = ac.createOscillator(), g = ac.createGain(), t = ac.currentTime;
      o.type = type; o.frequency.setValueAtTime(hz, t); if (to) o.frequency.exponentialRampToValueAtTime(to, t + ms / 1000);
      g.gain.setValueAtTime(vol, t); g.gain.exponentialRampToValueAtTime(.0001, t + ms / 1000);
      o.connect(g).connect(ac.destination); o.start(t); o.stop(t + ms / 1000);
    } catch (_) { /* no audio device */ }
  };
  UI.sound = { click: () => tone(900, 40, .03), tick: () => tone(1500, 25, .02), good: () => { tone(660, 90, .04); setTimeout(() => tone(990, 140, .04), 80); }, bad: () => tone(220, 180, .05, 'triangle', 150), beep: tone };

  // ── messages from Lua ──
  let luaDock = null;
  addEventListener('message', e => {
    const m = e.data;
    if (!m || !m.t) return;
    if (m.t === 'config') { Object.assign(cfg, m.data); locale = m.data.locale || locale; document.documentElement.style.setProperty('--accent', cfg.accent || '#08AFA2'); }
    else if (m.t === 'open') UI.open(m.view, m.data);
    else if (m.t === 'close') UI.close(m.view, true);
    else if (m.t === 'msg') { const v = live[m.view]; if (v) { if (v.early) v.early.push([m.m, m.data]); else v.def.msg?.[m.m]?.(m.data); } }
    else if (m.t === 'toast') UI.toast(m.data);
    else if (m.t === 'prompt') prompt(m.id, m.data);
    else if (m.t === 'progress') progress(m.data);
    else if (m.t === 'dock') { if (!m.data) { luaDock?.remove(); luaDock = null; } else if (luaDock) luaDock.set(m.data); else luaDock = UI.dock(m.data); }
  });

  // ── start ──
  if (inGame) UI.post('ready');
  else (async () => {      // browser preview: serve the resource folder over http, open web/index.html?view=<name>&stage=<stage>
    const txt = await fetch('../locales/en.lua').then(r => r.text()).catch(() => '');
    for (const m of txt.matchAll(/\['([^']+)'\]\s*=\s*'((?:[^'\\]|\\.)*)'/g)) locale[m[1]] = m[2].replace(/\\(.)/g, '$1');
    const q = new URLSearchParams(location.search), v = q.get('view');
    document.body.style.background = q.get('bg') || '#39434a linear-gradient(160deg,#54616a,#252c31)';
    if (v) (await fetchView(v))?.preview?.(q);
  })();
})();
