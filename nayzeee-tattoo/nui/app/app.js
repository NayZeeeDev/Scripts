/* NAYZEEE TATTOO · app
   Messages (SendNUIMessage { action, data })
     notify   { type, title, text, duration }
     textui   { key, text, sub } | { hide = true }
     progress { label, duration, icon, canCancel }      progressCancel
     hud      { mode, title, sub, zone, workflow, design, steps, action, keys } | { hide = true }
     hudAction{ label, status, pct }                    status: idle | skin | wipe | work | wait
     menu     { title, sub, icon, design, items = [{ id, label, desc, icon, glyph, disabled, tag, tone, right, danger }] }
     confirm  { title, text, confirm, cancel, danger, icon, placement, timeout }   confirmClose
     printer  { title, sub, zones, designs, printTime, paper }            printerClose
     trace    { glyph, pass = 'light'|'dark', seconds, tolerance, label }
     reset
   Callbacks
     ready · menu { id } · confirm { ok } · close
     printer:print { key } → { ok, error, label } · printer:close
     trace:hold { hold } · trace:done · trace:cancel · cam:zoom { dir } */

NZ.addIcons({
  syringe: '<path d="m18 3 3 3M16 5l3 3M14.5 6.5l3 3-8.5 8.5H6v-3l8.5-8.5zM6 18l-3 3M9 12l3 3"/>',
  palette: '<path d="M12 3a9 9 0 1 0 0 18c1.5 0 2-1 2-2s-1-1.6-1-2.6 1-1.4 2-1.4h2a4 4 0 0 0 4-4c0-4.4-4-8-9-8z"/><path d="M7.5 11.5h.01M9.5 7.5h.01M14.5 7.5h.01"/>',
});

const $ = NZ.$, $$ = NZ.$$, esc = NZ.esc;
const glyph = (n, cls) => window.NZT_GLYPH_SVG(n || 'rose', cls);

// "Tattoo session" → TATTOO <outline>SESSION</outline>
const titleHTML = t => {
  const w = String(t || '').trim().split(/\s+/);
  return w.length < 2 ? esc(w[0] || '') : `${esc(w[0])} <span class="outline">${esc(w.slice(1).join(' '))}</span>`;
};
// MW4-style technical label: "Check the placement" → NZT_CHECK_THE_PLACEMENT
const code = t => 'NZT_' + String(t || 'panel').toUpperCase().replace(/[^A-Z0-9]+/g, '_').replace(/^_|_$/g, '').slice(0, 22);
const kbd = (k, label) => `<span><span class="kbd">${esc(k)}</span>${esc(label)}</span>`;

/* ═══════════════ NOTIFY ═══════════════ */
const TOAST_IC = { success: 'check', error: 'error', warn: 'alert', info: 'info' };
NZ.on('notify', d => {
  const type = TOAST_IC[d.type] ? d.type : 'info';
  const ms = d.duration || 5000;
  const el = document.createElement('div');
  el.className = `toast glass cut ${type}`;
  el.innerHTML = `<span class="bar"></span><span class="t-ic">${NZ.icon(TOAST_IC[type])}</span>
    <div><b>${esc(d.title || '')}</b>${d.text ? `<p>${esc(d.text)}</p>` : ''}</div>
    <i class="timer" style="animation-duration:${ms}ms"></i>`;
  const box = $('#toasts');
  box.prepend(el);
  while (box.children.length > 4) box.lastElementChild.remove();
  setTimeout(() => { el.classList.add('out'); setTimeout(() => el.remove(), 240); }, ms);
});

/* ═══════════════ KEY PROMPT ═══════════════ */
NZ.on('textui', d => {
  const host = $('#textui');
  if (d.hide) { host.innerHTML = ''; return; }
  host.innerHTML = `<div class="textui glass cut"><span class="k accent-block">${esc(d.key || 'E')}</span>
    <div><b>${esc(d.text || '')}</b>${d.sub ? `<span class="s micro">${esc(d.sub)}</span>` : ''}</div></div>`;
});

/* ═══════════════ TIMED PROGRESS ═══════════════ */
let prog = null;
function endProgress(cancelled) {
  if (!prog) return;
  cancelAnimationFrame(prog.raf);
  const el = $('#progress .progress');
  if (el) { el.classList.add(cancelled ? 'cancelled' : 'out'); setTimeout(() => { if (!prog) $('#progress').innerHTML = ''; }, cancelled ? 450 : 220); }
  prog = null;
}
NZ.on('progress', d => {
  if (prog) endProgress(false);
  const ms = d.duration || 3000;
  $('#progress').innerHTML = `<div class="progress glass cut cut-edge">
    <div class="top"><div><span class="p-ic">${NZ.icon(d.icon || 'timer')}</span><span class="display p-l">${esc(d.label || 'Working')}</span></div>
      <span class="display p-pct"><span id="pg-pct">0</span><small>%</small></span></div>
    <div class="track"><div class="fill" id="pg-fill"></div></div>
    <div class="foot"><div class="hints">${d.canCancel !== false ? kbd('X', 'Cancel') : ''}</div><b class="brand-word">NAYZEEE</b></div></div>`;
  const start = performance.now();
  prog = { raf: 0 };
  const step = now => {
    if (!prog) return;
    const p = Math.min(1, (now - start) / ms);
    $('#pg-fill').style.width = p * 100 + '%';
    $('#pg-pct').textContent = Math.floor(p * 100);
    if (p < 1) prog.raf = requestAnimationFrame(step); else endProgress(false);
  };
  prog.raf = requestAnimationFrame(step);
});
NZ.on('progressCancel', () => endProgress(true));

/* ═══════════════ SESSION HUD ═══════════════ */
const STATUS_SUB = { idle: 'Machine idle', skin: 'Needle on skin', wipe: 'Wipe & vaseline', work: 'Working', wait: 'Waiting' };
let hudGlyph = null;

function renderAct(a, keys) {
  const act = $('#act');
  if (!a) { act.hidden = true; return; }
  act.hidden = false;
  const status = a.status || 'work';
  act.dataset.status = status;
  // "Needle on skin · Left arm (1/3)" → title + sub line
  const [main, ...rest] = String(a.label || '').split(' · ');
  $('#act-label').textContent = main;
  $('#act-sub').textContent = rest.length ? rest.join(' · ') : STATUS_SUB[status] || '';
  const hasPct = typeof a.pct === 'number';
  act.classList.toggle('no-pct', !hasPct);
  if (hasPct) {
    const p = Math.max(0, Math.min(100, a.pct));
    $('#act-pct').innerHTML = `${Math.floor(p)}<small>%</small>`;
    $('#act-fill').style.width = p + '%';
    $('#act-line').style.width = p + '%';
    if (hudGlyph) hudGlyph.style.strokeDashoffset = 100 - p;
    const ink = $('#hud-ink');
    if (ink) ink.textContent = Math.floor(p) + '%';
  }
  if (keys) $('#act-keys').innerHTML = keys.map(k => kbd(k.key, k.label)).join('');
}

NZ.on('hud', d => {
  const hud = $('#hud');
  if (d.hide) { hud.hidden = true; $('#act').hidden = true; hudGlyph = null; return; }
  hud.hidden = false;
  const customer = d.mode === 'customer';
  const des = d.design;
  const steps = d.steps || [];
  // zone text from Lua: "Back + Left arm · Medium tone"
  const [zones = '', tone] = String(d.zone || '').split(' · ');
  const areaCount = zones ? zones.split(' + ').length : 0;

  $('#hud-card').className = `hud-card cut ${customer ? 'is-customer' : 'is-accent'}`;
  $('#hud-art').innerHTML = des ? glyph(des.glyph, 'g-base') + glyph(des.glyph, 'g-fill') : `<div class="hd-empty">${NZ.icon('file')}</div>`;
  $('#hud-kicker').textContent = `${d.workflow || 'Tattoo'} // ${customer ? 'Your session' : 'Artist'}`;
  $('#hud-name').textContent = des ? des.label : 'Design pending';
  $('#hud-sub').textContent = [d.sub, des && des.collection].filter(Boolean).join(' // ');

  const at = steps.findIndex(s => s.state === 'active' || s.state === 'next');
  const done = steps.filter(s => s.state === 'done').length;
  $('#hud-step').textContent = String(at < 0 ? steps.length : at + 1).padStart(2, '0');
  $('#hud-count').textContent = `${String(done).padStart(2, '0')}/${String(steps.length).padStart(2, '0')}`;

  const pct = d.action && typeof d.action.pct === 'number' ? Math.floor(d.action.pct) + '%' : '—';
  $('#hud-stats').innerHTML = `
    <div><span class="micro">${areaCount > 1 ? 'Areas' : 'Zone'}</span><b>${esc(areaCount > 1 ? `${areaCount} areas` : zones || '—')}</b></div>
    <div><span class="micro">${tone ? 'Tone' : 'Type'}</span><b>${esc(tone ? tone.replace(/ tone$/i, '') : des ? (des.type === 'addon' ? 'Pack' : 'Overlay') : '—')}</b></div>
    <div><span class="micro">Ink</span><b class="a" id="hud-ink">${pct}</b></div>
    <div><span class="micro">Role</span><b>${customer ? 'Client' : 'Artist'}</b></div>`;

  hudGlyph = $('#hud-art .g-fill path');
  if (hudGlyph) { hudGlyph.setAttribute('pathLength', '100'); hudGlyph.style.strokeDashoffset = 100 - ((d.action && d.action.pct) || 0); }

  $('#hud-steps').innerHTML = steps.map((s, i) => `<li class="st glass-dark cut ${s.state}">
      <span class="n">${s.state === 'done' ? NZ.icon('check') : String(i + 1).padStart(2, '0')}</span>
      <span class="l">${esc(s.label)}</span>
      <span class="s">${s.state === 'done' ? 'Done' : s.state === 'active' ? 'Now' : s.state === 'next' ? 'Next' : 'Locked'}</span></li>`).join('');
  renderAct(d.action, d.keys || []);
});
NZ.on('hudAction', d => renderAct(d));

/* ═══════════════ MENU ═══════════════ */
let menu = null;
function menuSelect(i) {
  if (!menu) return;
  const it = menu.items[i];
  if (!it || it.disabled) return;
  closeMenu(it.id);
}
function closeMenu(id) {
  if (!menu) return;
  menu = null;
  $('#menu').hidden = true;
  NZ.post('menu', { id: id ?? null });
}
function paintMenuFocus() {
  $$('.mi', $('#menu-list')).forEach((el, i) => el.classList.toggle('focus', !!menu && i === menu.at));
  const f = $('.mi.focus', $('#menu-list'));
  if (f) f.scrollIntoView({ block: 'nearest' });
}
NZ.on('menu', d => {
  menu = { items: d.items || [], at: Math.max(0, (d.items || []).findIndex(i => !i.disabled)) };
  $('#menu-code').textContent = code(d.title);
  $('#menu-title').innerHTML = titleHTML(d.title);
  $('#menu-sub').textContent = d.sub || '';
  const des = d.design;
  $('#menu-design').innerHTML = des ? `<div class="md-art">${glyph(des.glyph, 'g-paper')}</div>
    <div><div class="micro a">Design</div><b>${esc(des.label)}</b><div class="micro">${esc(des.collection || '')}</div></div>` : '';
  $('#menu-design').hidden = !des;
  const live = menu.items.filter(i => !i.disabled).length;
  $('#menu-count').textContent = `${String(live).padStart(2, '0')}/${String(menu.items.length).padStart(2, '0')}`;
  $('#menu-list').innerHTML = menu.items.map((it, i) => {
    const done = it.tone === 'ok';
    const chip = it.tag ? `<span class="chip ${done ? 'accent' : it.disabled ? 'bad' : ''}">${esc(it.tag)}</span>` : '';
    return `<button class="mi glass-dark cut ${it.disabled ? 'off' : ''} ${done ? 'done' : ''} ${it.danger ? 'danger' : ''}" data-i="${i}" ${it.disabled ? 'aria-disabled="true"' : ''}>
      <span class="mi-n ${it.glyph ? 'paper' : ''}">${it.glyph ? glyph(it.glyph, 'g-paper') : NZ.icon(done ? 'check' : it.icon || 'chev-r')}</span>
      <span class="mi-tx"><b>${esc(it.label)}</b>${it.desc ? `<span>${esc(it.desc)}</span>` : ''}</span>
      ${chip}
      ${it.right ? `<span class="mi-r">${esc(it.right)}</span>` : ''}
      <span class="mi-go">${NZ.icon('chev-r')}</span>
    </button>`;
  }).join('');
  $$('.mi', $('#menu-list')).forEach(b => {
    b.onclick = () => menuSelect(+b.dataset.i);
    b.onmouseenter = () => { if (menu && !menu.items[+b.dataset.i].disabled) { menu.at = +b.dataset.i; paintMenuFocus(); } };
  });
  $('#menu').hidden = false;
  paintMenuFocus();
});
$('#menu-close').onclick = () => closeMenu(null);

/* ═══════════════ CONFIRM ═══════════════ */
let confirmOpen = false;
function answerConfirm(ok) {
  if (!confirmOpen) return;
  confirmOpen = false;
  $('#confirm').hidden = true;
  NZ.post('confirm', { ok });
}
NZ.on('confirm', d => {
  confirmOpen = true;
  const host = $('#confirm');
  host.classList.toggle('dock', !!d.placement);
  const secs = d.timeout || 0;
  host.innerHTML = `<div class="dlg glass cut cut-edge ${d.danger ? 'danger' : ''}">
    <div class="hd"><div class="d-ic">${NZ.icon(d.icon || 'help')}</div>
      <div><div class="micro code">${esc(code(d.title))}</div><h3 class="display">${titleHTML(d.title || 'Confirm')}</h3><p>${esc(d.text || '')}</p></div></div>
    ${secs ? `<div class="dlg-timer"><i style="animation-duration:${secs}s"></i></div>` : ''}
    <div class="ft"><div class="hints">${kbd('Enter', 'Yes')}${kbd('Esc', 'No')}</div>
      <button class="btn ghost" data-a="0">${esc(d.cancel || 'Cancel')}</button>
      <button class="btn ${d.danger ? 'danger' : 'accent'}" data-a="1">${esc(d.confirm || 'Confirm')}</button></div></div>`;
  $$('[data-a]', host).forEach(b => b.onclick = () => answerConfirm(b.dataset.a === '1'));
  host.hidden = false;
});
NZ.on('confirmClose', () => { confirmOpen = false; $('#confirm').hidden = true; });

/* ═══════════════ PRINTER ═══════════════ */
const pr = { open: false, designs: [], zones: [], zone: 'all', type: 'all', q: '', sel: null, busy: false, printTime: 3500 };
const MAX_ROWS = 160;

// multi-area pieces list every GTA zone they cover
const inZone = (d, z) => z === 'all' || (d.zones || [d.zone]).includes(z);

function prFiltered() {
  const q = pr.q.trim().toLowerCase();
  return pr.designs.filter(d =>
    inZone(d, pr.zone) &&
    (pr.type === 'all' || d.type === pr.type) &&
    (!q || d.label.toLowerCase().includes(q) || (d.collection || '').toLowerCase().includes(q)));
}

function prRenderZones() {
  const count = z => pr.designs.filter(d => inZone(d, z)).length;
  $('#pr-zones').innerHTML = [{ id: 'all', label: 'All', icon: 'grid' }, ...pr.zones].map(z =>
    `<button class="rz ${pr.zone === z.id ? 'on' : ''}" data-z="${esc(z.id)}">${NZ.icon(z.icon || 'grid')}<span>${esc(z.label)}</span><em>${count(z.id)}</em></button>`).join('');
  $$('.rz').forEach(b => b.onclick = () => { pr.zone = b.dataset.z; prRenderZones(); prRenderList(); });
}

function prRenderList() {
  const rows = prFiltered();
  const shown = rows.slice(0, MAX_ROWS);
  $('#pr-list').innerHTML = shown.length ? shown.map(d => `
    <button class="dr glass-dark cut ${pr.sel && pr.sel.key === d.key ? 'on' : ''}" data-k="${esc(d.key)}">
      <span class="dr-art">${glyph(d.glyph, 'g-paper')}</span>
      <span class="dr-tx"><b>${esc(d.label)}</b><span>${esc(d.collection || '')}</span></span>
      <span class="dr-tags">${d.areas ? `<span class="chip">${d.areas} areas</span>` : ''}${d.tones ? `<span class="chip">${d.tones} tones</span>` : ''}${d.type === 'addon' ? '<span class="chip">Pack</span>' : ''}${d.freehand ? '<span class="chip accent">Freehand</span>' : ''}
        <span class="sx ${d.m ? '' : 'no'}">M</span><span class="sx ${d.f ? '' : 'no'}">F</span></span>
      <span class="dr-p">${NZ.money(d.price)}</span>
    </button>`).join('')
    : `<div class="nz-empty">${NZ.icon('search')}<b>No designs</b><span>Try another zone, type or search.</span></div>`;
  $('#pr-count').textContent = rows.length > MAX_ROWS ? `${MAX_ROWS}/${rows.length} · refine` : `${String(rows.length).padStart(2, '0')}/${String(pr.designs.length).padStart(2, '0')}`;
  $$('.dr').forEach(b => b.onclick = () => { pr.sel = pr.designs.find(x => x.key === b.dataset.k); prRenderList(); prRenderCard(); });
}

const ZONE_NAME = z => String(z || '').replace('ZONE_', '').replace(/_/g, ' ').toLowerCase();
function prRenderCard(state) {
  const d = pr.sel;
  const card = $('#pr-card');
  card.classList.toggle('empty', !d);
  $('#pr-go-sub').textContent = `Thermal transfer · ${(pr.printTime / 1000).toFixed(1)}s`;
  if (!d) {
    $('#pr-meta').innerHTML = `<div class="nz-empty">${NZ.icon('file')}<b>Pick a design</b><span>The stencil prints on thermal paper, ready to press onto skin.</span></div>`;
    $('#pr-go').disabled = true; $('#pr-art').innerHTML = ''; $('#pr-paper-label').textContent = '';
    return;
  }
  $('#pr-art').innerHTML = glyph(d.glyph, 'g-carbon');
  $('#pr-paper-label').textContent = d.label.toUpperCase();
  $('#pr-meta').innerHTML = `
    <div class="pm-top"><div><div class="micro">${esc(d.collection || '')}</div><h2 class="display">${esc(d.label)}</h2></div><b class="pm-p">${NZ.money(d.price)}</b></div>
    <div class="pm-grid">
      <div><span class="micro">Type</span><b>${d.type === 'addon' ? 'Clothing pack' : 'Overlay'}</b></div>
      <div><span class="micro">${d.areas ? 'Areas' : 'Zone'}</span><b>${esc(d.areaLabels || ZONE_NAME(d.zone))}</b></div>
      <div><span class="micro">Fits</span><b>${d.m && d.f ? 'Male · Female' : d.m ? 'Male only' : 'Female only'}</b></div>
      <div><span class="micro">${d.tones ? 'Skin tones' : 'Freehand'}</span><b>${d.tones ? `${d.tones} · client picks` : d.freehand ? 'Yes' : 'Catalog only'}</b></div>
    </div>`;
  $('#pr-go').disabled = pr.busy;
  if (state !== 'keep') { $('#pr-msg').textContent = ''; $('#pr-msg').className = 'pr-msg'; card.classList.remove('printing', 'printed'); }
}

async function prPrint() {
  if (!pr.sel || pr.busy) return;
  pr.busy = true;
  const card = $('#pr-card');
  card.classList.remove('printed');
  void card.offsetWidth;
  card.style.setProperty('--print', pr.printTime + 'ms');
  card.classList.add('printing');
  $('#pr-go').disabled = true;
  $('#pr-msg').className = 'pr-msg';
  $('#pr-msg').innerHTML = `${NZ.icon('timer')}Feeding thermal paper`;
  const res = NZ.inGame ? await NZ.post('printer:print', { key: pr.sel.key })
    : await new Promise(r => setTimeout(() => r({ ok: true, label: pr.sel.label }), pr.printTime));
  pr.busy = false;
  card.classList.remove('printing');
  if (res && res.ok) {
    card.classList.add('printed');
    $('#pr-msg').className = 'pr-msg ok';
    $('#pr-msg').innerHTML = `${NZ.icon('check')}Stencil added to your pockets`;
  } else {
    $('#pr-msg').className = 'pr-msg err';
    $('#pr-msg').innerHTML = `${NZ.icon('error')}${esc((res && res.error) || 'Print failed')}`;
  }
  $('#pr-go').disabled = false;
}

function prClose(notify = true) {
  if (!pr.open) return;
  pr.open = false;
  $('#printer').hidden = true;
  if (notify) NZ.post('printer:close');
}

NZ.on('printer', d => {
  Object.assign(pr, { open: true, designs: d.designs || [], zones: d.zones || [], zone: 'all', type: 'all', q: '', sel: null, busy: false, printTime: d.printTime || 3500 });
  $('#pr-title').innerHTML = titleHTML(d.title || 'Stencil printer');
  $('#pr-sub').textContent = d.sub || '';
  $('#pr-total').textContent = pr.designs.length.toLocaleString('en-US');
  $('#pr-search').value = '';
  $$('#pr-type button').forEach(b => b.classList.toggle('on', b.dataset.t === 'all'));
  prRenderZones(); prRenderList(); prRenderCard();
  $('#printer').hidden = false;
});
NZ.on('printerClose', () => prClose(false));
$('#pr-close').onclick = () => prClose();
$('#pr-go').onclick = prPrint;
$('#pr-search').oninput = e => { pr.q = e.target.value; prRenderList(); };
$$('#pr-type button').forEach(b => b.onclick = () => {
  pr.type = b.dataset.t;
  $$('#pr-type button').forEach(x => x.classList.toggle('on', x === b));
  prRenderList();
});

/* ═══════════════ TRACE (freehand) ═══════════════ */
const tr = { on: false };
function traceEnd(done) {
  if (!tr.on) return;
  tr.on = false;
  cancelAnimationFrame(tr.raf);
  if (tr.holding) NZ.post('trace:hold', { hold: false });
  $('#trace').hidden = true;
  NZ.post(done ? 'trace:done' : 'trace:cancel');
}
NZ.on('trace', d => {
  const d0 = window.NZT_GLYPH(d.glyph);
  const pass = d.pass === 'dark' ? 'dark' : 'light';
  const sec = $('#trace');
  sec.dataset.pass = pass;
  $('#tr-pass').textContent = pass === 'dark' ? 'Dark marker · detail pass' : 'Light marker · rough sketch';
  $('#tr-pass').className = `chip ${pass === 'dark' ? '' : 'carbon'}`;
  $('#tr-label').textContent = d.label || '';
  ['#tr-guide', '#tr-base', '#tr-ink'].forEach(s => $(s).setAttribute('d', d0));
  const ink = $('#tr-ink');
  const total = ink.getTotalLength();
  ink.style.strokeDasharray = `${total} ${total}`;
  ink.style.strokeDashoffset = total;
  Object.assign(tr, {
    on: true, total, t: 0, speed: total / Math.max(3, d.seconds || 14), tol: d.tolerance || 34,
    mouse: null, down: false, holding: false, last: performance.now(),
  });
  sec.hidden = false;
  const step = now => {
    if (!tr.on) return;
    const dt = Math.min(0.05, (now - tr.last) / 1000);
    tr.last = now;
    const pt = ink.getPointAtLength(tr.t);
    const m = $('#tr-svg').getScreenCTM();
    const sx = pt.x * m.a + m.e, sy = pt.y * m.d + m.f;
    const near = tr.mouse ? Math.hypot(tr.mouse.x - sx, tr.mouse.y - sy) <= tr.tol : false;
    const active = tr.down && near;
    if (active !== tr.holding) { tr.holding = active; NZ.post('trace:hold', { hold: active }); }
    if (active) tr.t = Math.min(total, tr.t + tr.speed * dt);
    ink.style.strokeDashoffset = total - tr.t;
    const p2 = ink.getPointAtLength(tr.t);
    ['#tr-dot', '#tr-ring'].forEach(s => { $(s).setAttribute('cx', p2.x); $(s).setAttribute('cy', p2.y); });
    sec.classList.toggle('slip', tr.down && !near);
    sec.classList.toggle('inking', active);
    const pct = Math.floor(tr.t / total * 100);
    $('#tr-fill').style.width = pct + '%';
    $('#tr-pct').textContent = pct + '%';
    $('#tr-state').textContent = active ? 'Ink flowing - keep on the guide'
      : tr.down ? 'Off the line - move back onto the guide' : 'Hold Left-Click on the guide and follow it';
    if (tr.t >= total) {
      // finished: stop the marker sound, flash the stage, then report done
      if (tr.holding) { tr.holding = false; NZ.post('trace:hold', { hold: false }); }
      sec.classList.remove('inking', 'slip');
      sec.classList.add('done');
      setTimeout(() => { sec.classList.remove('done'); traceEnd(true); }, 450);
      return;
    }
    tr.raf = requestAnimationFrame(step);
  };
  tr.raf = requestAnimationFrame(step);
});
const trStage = $('#trace');
trStage.addEventListener('mousemove', e => {
  tr.mouse = { x: e.clientX, y: e.clientY };
  $('#tr-cursor').style.transform = `translate(${e.clientX}px, ${e.clientY}px)`;
});
trStage.addEventListener('mousedown', e => { if (e.button === 0) tr.down = true; });
window.addEventListener('mouseup', e => { if (e.button === 0) tr.down = false; });
trStage.addEventListener('wheel', e => { if (tr.on) NZ.post('cam:zoom', { dir: e.deltaY > 0 ? 1 : -1 }); }, { passive: true });

/* ═══════════════ KEYS ═══════════════ */
window.addEventListener('keydown', e => {
  if (e.key === 'Escape') {
    if (tr.on) return traceEnd(false);
    if (confirmOpen) return answerConfirm(false);
    if (menu) return closeMenu(null);
    if (pr.open) return prClose();
  }
  if (menu) {
    const n = menu.items.length;
    const move = dir => {
      for (let k = 1; k <= n; k++) {
        const i = (menu.at + dir * k + n) % n;
        if (!menu.items[i].disabled) { menu.at = i; break; }
      }
      paintMenuFocus();
    };
    if (e.key === 'ArrowDown') { e.preventDefault(); move(1); }
    if (e.key === 'ArrowUp') { e.preventDefault(); move(-1); }
    if (e.key === 'Enter') { e.preventDefault(); menuSelect(menu.at); }
  } else if (confirmOpen && e.key === 'Enter') answerConfirm(true);
  else if (pr.open && e.key === 'Enter' && !e.repeat) { e.preventDefault(); prPrint(); }
});

/* ═══════════════ RESET / READY ═══════════════ */
NZ.on('reset', () => {
  if (tr.on) { tr.on = false; cancelAnimationFrame(tr.raf); }
  menu = null; confirmOpen = false; pr.open = false;
  ['#menu', '#confirm', '#printer', '#trace', '#hud', '#act'].forEach(s => { $(s).hidden = true; });
  $('#textui').innerHTML = ''; endProgress(false);
});

NZ.post('ready');

/* ═══════════════ BROWSER PREVIEW ═══════════════ */
NZ.preview(() => {
  const demoDesigns = [
    { key: 'n:1', label: 'Cranial Rose', collection: 'mpbiker_overlays', type: 'native', zone: 'ZONE_LEFT_ARM', price: 450, glyph: 'rose', freehand: true, m: true, f: true },
    { key: 'a:3', label: 'City Suit', collection: 'NAYZEEE Ink Pack', type: 'addon', zone: 'ZONE_TORSO', zones: ['ZONE_TORSO', 'ZONE_LEFT_ARM', 'ZONE_RIGHT_ARM'], areas: 3, tones: 3, areaLabels: 'Back + Left arm + Right arm', price: 6500, glyph: 'eagle', m: true, f: true },
    { key: 'n:2', label: 'Lady Mortality', collection: 'mpbiker_overlays', type: 'native', zone: 'ZONE_RIGHT_ARM', price: 500, glyph: 'skull', freehand: true, m: true, f: true },
    { key: 'a:1', label: 'Koi Sleeve', collection: 'NAYZEEE Ink Pack', type: 'addon', zone: 'ZONE_LEFT_ARM', price: 1200, glyph: 'koi', freehand: true, m: true, f: true },
    { key: 'a:2', label: 'Eagle Back Piece', collection: 'NAYZEEE Ink Pack', type: 'addon', zone: 'ZONE_TORSO', price: 1800, glyph: 'eagle', freehand: true, m: true, f: true },
    { key: 'n:3', label: 'Floral Dagger', collection: 'mpchristmas2_overlays', type: 'native', zone: 'ZONE_RIGHT_LEG', price: 420, glyph: 'dagger', m: true, f: true },
    { key: 'n:4', label: 'Tribal Hammerhead', collection: 'mpbeach_overlays', type: 'native', zone: 'ZONE_TORSO', price: 350, glyph: 'tribal', m: true, f: false },
    { key: 'n:5', label: 'Surfs Up', collection: 'mpbeach_overlays', type: 'native', zone: 'ZONE_HEAD', price: 350, glyph: 'wave', m: true, f: false },
    { key: 'n:6', label: 'Nautical Star', collection: 'mphipster_overlays', type: 'native', zone: 'ZONE_LEFT_ARM', price: 350, glyph: 'star', m: true, f: true },
    { key: 'n:7', label: 'Serpent Wrap', collection: 'NAYZEEE Ink Pack', type: 'addon', zone: 'ZONE_RIGHT_LEG', price: 950, glyph: 'snake', m: true, f: true },
    { key: 'n:8', label: 'Mum', collection: 'mpbiker_overlays', type: 'native', zone: 'ZONE_RIGHT_ARM', price: 350, glyph: 'heart', m: true, f: true },
  ];
  const zones = [
    { id: 'ZONE_LEFT_ARM', label: 'Left arm', icon: 'hand' }, { id: 'ZONE_RIGHT_ARM', label: 'Right arm', icon: 'hand' },
    { id: 'ZONE_TORSO', label: 'Torso', icon: 'shirt' }, { id: 'ZONE_HEAD', label: 'Head & neck', icon: 'face' },
    { id: 'ZONE_LEFT_LEG', label: 'Left leg', icon: 'walk' }, { id: 'ZONE_RIGHT_LEG', label: 'Right leg', icon: 'walk' },
  ];
  const steps = active => ['Sanitize & shave', 'Stencil gel', 'Press & peel stencil', 'Needle work'].map((l, i) =>
    ({ label: l, state: i < active ? 'done' : i === active ? 'active' : 'locked' }));
  const post = (action, data) => window.postMessage({ action, data }, '*');
  const views = {
    hud: () => post('hud', {
      mode: 'artist', title: 'Tattoo session', sub: 'Customer · Jordan Vale', zone: 'Back + Left arm + Right arm · Medium tone', workflow: 'Thermal stencil',
      design: { label: 'City Suit', glyph: 'eagle', collection: 'NAYZEEE Ink Pack', type: 'addon' }, steps: steps(3),
      action: { label: 'Needle on skin · Left arm (2/3)', status: 'skin', pct: 46 },
      keys: [{ key: 'LMB', label: 'Hold to tattoo' }, { key: 'Mouse', label: 'Look' }, { key: 'Wheel', label: 'Zoom' }, { key: 'X', label: 'Pause' }],
    }),
    idle: () => { views.hud(); post('hudAction', { label: 'Hovering · hold Left-Click to ink', status: 'idle', pct: 46 }); },
    customer: () => post('hud', {
      mode: 'customer', title: 'Your tattoo', sub: 'Artist · Maya Reyes', zone: 'Left arm', workflow: 'Freehand',
      design: { label: 'Cranial Rose', glyph: 'rose', collection: 'mpbiker_overlays', type: 'native' }, steps: steps(2).map((s, i) => ({ ...s, label: ['Sanitize & shave', 'Light sketch', 'Dark detail', 'Needle work'][i] })),
      action: { label: 'Dark detail · stay still', status: 'work' },
      keys: [{ key: 'G', label: 'Change pose' }, { key: 'X', label: 'Stand up' }],
    }),
    printer: () => post('printer', { title: 'Stencil printer', sub: 'Blazing Tattoo · Vinewood', zones, designs: demoDesigns, printTime: 3000 }),
    menu: () => post('menu', { title: 'Tattoo session', sub: 'Jordan Vale · Left arm · Thermal stencil', icon: 'syringe',
      design: { label: 'Cranial Rose', glyph: 'rose', collection: 'mpbiker_overlays' },
      items: [
        { id: 'prep', label: 'Sanitize & shave', icon: 'drop', desc: 'Green soap · razor', tag: 'Done', tone: 'ok', disabled: true },
        { id: 'gel', label: 'Stencil gel', icon: 'flask', desc: 'Transfer gel', tag: 'Done', tone: 'ok', disabled: true },
        { id: 'stencil', label: 'Press & peel stencil', icon: 'file', desc: 'Approved by the customer', tag: 'Done', tone: 'ok', disabled: true },
        { id: 'needle', label: 'Needle work', icon: 'syringe', desc: 'Gloves · ink caps · needle · vaseline', right: '$450' },
        { id: '__cancel', label: 'End session', icon: 'x', desc: 'Stop and release the customer', danger: true },
      ] }),
    tone: () => post('menu', { title: 'Pick your skin tone', sub: 'City Suit is drawn in 3 tones', icon: 'palette',
      items: [{ id: 1, label: 'Light', icon: 'user', desc: 'City Suit · skin tone' }, { id: 2, label: 'Medium', icon: 'user', desc: 'City Suit · skin tone' }, { id: 3, label: 'Dark', icon: 'user', desc: 'City Suit · skin tone' }] }),
    confirm: () => post('confirm', { title: 'Pay for your tattoo', text: 'Cranial Rose · $450 from your bank. Maya Reyes starts the needle once you agree.', confirm: 'Pay $450', cancel: 'Not now', icon: 'card', timeout: 30 }),
    placement: () => post('confirm', { title: 'Check the placement', text: 'Here is Cranial Rose on your left arm. Happy with where it sits?', confirm: 'Looks good', cancel: 'Move it', icon: 'eye', timeout: 60, placement: true }),
    trace: () => post('trace', { glyph: 'rose', pass: 'light', seconds: 12, tolerance: 34, label: 'Cranial Rose' }),
    toast: () => {
      post('notify', { type: 'success', title: 'Stencil printed', text: 'Cranial Rose - use it on your customer during a session' });
      post('notify', { type: 'error', title: 'Not yet', text: 'Do "Stencil gel" first' });
      post('progress', { label: 'Spraying green soap', duration: 3500, icon: 'drop' });
      post('textui', { key: 'G', text: 'Change pose', sub: 'X · Stand up' });
    },
  };
  const bar = document.createElement('div');
  bar.className = 'demo';
  bar.innerHTML = '<b>Preview</b>' + Object.keys(views).map(k => `<button class="btn line sm" data-v="${k}">${k}</button>`).join('');
  bar.onclick = e => {
    const b = e.target.closest('button');
    if (!b) return;
    NZ.on && window.postMessage({ action: 'reset' }, '*');
    setTimeout(() => views[b.dataset.v](), 30);
  };
  document.body.appendChild(bar);
  const want = new URLSearchParams(location.search).get('view');
  if (want === 'all') { views.hud(); views.toast(); } else (views[want] || views.hud)();
});
