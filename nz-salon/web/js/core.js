// Page plumbing: messages in, requests out, elements, in-place updates, icons.
let CFG = {};
const $ = (id) => document.getElementById(id);
const money = (n) => `$${Number(n || 0).toLocaleString('en-US')}`;
const by = (list, id) => list.find((x) => x.id === id);
const cap = (s) => s[0].toUpperCase() + s.slice(1);

/** h('button.primary', { onclick }, 'Text', child). Strings become text nodes, never markup. */
function h(sel, props, ...kids) {
  const [tag, ...cls] = sel.split('.');
  const el = document.createElement(tag || 'div');
  if (cls.length) el.className = cls.filter(Boolean).join(' ');
  for (const [k, v] of Object.entries(props || {})) {
    if (v == null || v === false) continue;
    if (k === 'svg') el.innerHTML = v;            // only ever output of Art.* and icon()
    else if (k === 'style') el.style.cssText = v;
    else if (k.startsWith('on')) el[k] = v;
    else if (k in el && k !== 'list') el[k] = v;
    else el.setAttribute(k, v === true ? '' : v);
  }
  for (const c of kids.flat(4)) if (c != null && c !== false && c !== '') el.append(c);
  return el;
}

const HANDLERS = ['onclick', 'oninput', 'onchange', 'onpointerdown', 'onpointerup', 'onpointermove', 'onpointerleave', 'onpointerenter'];
/** Make `a` match `b` while keeping its nodes, so states change with a transition instead of a redraw. */
function morph(a, b) {
  if (a.nodeType !== b.nodeType || a.nodeName !== b.nodeName || (a.dataset && a.dataset.key !== b.dataset.key)) { a.replaceWith(b); return b; }
  if (a.nodeType === 3) { if (a.data !== b.data) a.data = b.data; return a; }
  if (a.namespaceURI !== 'http://www.w3.org/1999/xhtml') { if (a.outerHTML !== b.outerHTML) { a.replaceWith(b); return b; } return a; }
  for (const { name } of [...a.attributes]) if (!b.hasAttribute(name)) a.removeAttribute(name);
  for (const { name, value } of [...b.attributes]) if (a.getAttribute(name) !== value) a.setAttribute(name, value);
  for (const k of HANDLERS) a[k] = b[k];
  if ('disabled' in a) a.disabled = b.disabled;
  if ('value' in a && a !== document.activeElement && a.value !== b.value) a.value = b.value;
  const x = [...a.childNodes], y = [...b.childNodes];
  y.forEach((n, i) => (x[i] ? morph(x[i], n) : a.append(n)));
  x.slice(y.length).forEach((n) => n.remove());
  return a;
}

const inGame = typeof GetParentResourceName === 'function';
async function post(name, data) {
  if (!inGame) return window.mock ? window.mock(name, data || {}) : {};
  try {
    const r = await fetch(`https://${GetParentResourceName()}/${name}`, { method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify(data || {}) });
    return await r.json();
  } catch { return { err: 'The game did not answer. Try again.' }; }
}
/** Straight to a server request. Resolves to { res, err }. */
const rpc = (name, data) => post('rpc', { name, data });

const on = {};
window.addEventListener('message', (e) => { const m = e.data; if (m && on[m.action]) on[m.action](m.data); });

// Icons: one 24px grid, one stroke weight ------------------------------------------
const ICON = {
  cut: 'M6.5 8.5 19 17M6.5 15.5 19 7M6.6 8.4a2.6 2.6 0 1 1-4.2-3 2.6 2.6 0 0 1 4.2 3ZM6.6 15.6a2.6 2.6 0 1 0-4.2 3 2.6 2.6 0 0 0 4.2-3Z',
  dye: 'M12 3s6.5 6.7 6.5 11.2A6.5 6.5 0 0 1 5.500 14.200C5.500 9.700 12 3 12 3ZM8.800 14.500a3.300 3.300 0 0 0 3.200 3.200',
  nails: 'M8 21v-9.500C8 6 9.500 3 12 3s4 3 4 8.500V21M8 14.500h8M10.300 8.500c.2-1.500.8-2.500 1.700-2.500',
  lash: 'M3 11c3 4 6 5.500 9 5.500S18 15 21 11M5.500 14l-1.800 2.600M9 16l-.9 3M12 16.500V20M15 16l.9 3M18.500 14l1.800 2.600M4 7.500C6.500 5.300 9.200 4.500 12 4.500s5.500.8 8 3',
  facial: 'M12 21c-4 0-7-4.200-7-9.500S8 3 12 3s7 3.200 7 8.500S16 21 12 21ZM8.800 11h.1M15.100 11h.1M9.500 15.500c1.500 1.200 3.500 1.200 5 0',
  bundle: 'M4 9h16v11H4zM12 9v11M3 6.500h18V9H3zM12 6.500C10 2 5.500 3 7 6.500M12 6.500C14 2 18.500 3 17 6.500',
  queue: 'M5 20v-1.500A3.500 3.500 0 0 1 8.500 15h2a3.500 3.500 0 0 1 3.500 3.500V20M9.500 11.500a3 3 0 1 0 0-6 3 3 0 0 0 0 6ZM15.500 5.800a3 3 0 0 1 0 5.400M17 15.200a3.500 3.500 0 0 1 2.500 3.300V20',
  book: 'M5 4.500h14v15H5zM5 9h14M9 2.500v4M15 2.500v4M9 14l2 2 4-4',
  gallery: 'M4 5h16v14H4zM4 15.500l4.500-4.500 4 4 2.500-2.500 5 5M15.500 9.500h.1',
  stock: 'M9.500 3h5v3.500l2 2.500v11.500h-9V9l2-2.500zM7.500 13h9M9.500 6.500h5',
  team: 'M12 11.500a3.500 3.500 0 1 0 0-7 3.500 3.500 0 0 0 0 7ZM5 20c.5-3.500 3.300-5.500 7-5.500s6.500 2 7 5.500',
  hire: 'M10 11.500a3.500 3.500 0 1 0 0-7 3.500 3.500 0 0 0 0 7ZM3.500 20c.5-3.500 3-5.500 6.500-5.500 1.300 0 2.500.3 3.500.8M17.500 14v6M14.500 17h6',
  chart: 'M4 20h16M7 20v-7M12 20V6M17 20v-10',
  work: 'M4 8h16v11H4zM9 8V5.500h6V8M4 13h16',
  bag: 'M6 8h12l1 12H5zM9 10V7a3 3 0 0 1 6 0v3',
  close: 'M6 6l12 12M18 6 6 18', plus: 'M12 5v14M5 12h14', minus: 'M5 12h14', check: 'M5 12.500l4.500 4.500L19 7.500', camera: 'M4 8h3.500L9 5.500h6L16.500 8H20v11H4zM12 16.500a3.200 3.200 0 1 0 0-6.400 3.200 3.200 0 0 0 0 6.400Z',
  clean: 'M4 20h9M14.500 4 9 14M7 13l5 3-1.500 4H6zM18 13v5M15.500 15.500h5', star: 'M12 4l2.400 5 5.600.7-4.100 3.800 1.100 5.500-5-2.800L7 19l1.100-5.500L4 9.700 9.600 9z', clock: 'M12 20.500a8.500 8.500 0 1 0 0-17 8.500 8.500 0 0 0 0 17ZM12 7.500V12l3 2', cash: 'M3.500 6.500h17v11h-17zM12 14.500a2.500 2.500 0 1 0 0-5 2.500 2.500 0 0 0 0 5ZM6.500 9.500h.1M17.500 14.500h.1',
  blowdry: 'M4 8.500a4 4 0 0 1 4-4h7l5-1.500v11l-5-1.500H8a4 4 0 0 1-4-4ZM9 12.500 10.500 20h3L12.500 12.500', silk: 'M8 3v12M12 3v12M7 15h6v3.500a3 3 0 0 1-6 0zM16.500 5c2 2-2 4 0 6s-2 4 0 6', waves: 'M7 21C3 17 11 14 7 10s4-5 1-8M13 21c-4-4 4-7 0-11s4-5 1-8M19 21c-4-4 4-7 0-11s4-5 1-8', arrow: 'M5 12h14M13 6l6 6-6 6', gift: 'M4 9h16v11H4zM12 9v11M3 6.500h18V9H3z', weigh: 'M5 7h14l1.500 13h-17zM9 7a3 3 0 0 1 6 0M12 12v4',
};
const icon = (n) => `<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="${ICON[n]}"/></svg>`;
const ico = (n, cls = '') => h(`i.ico${cls}`, { svg: icon(n) });

function toast(text, kind = 'info') {
  const el = h(`div.toast.${kind}`, null, text);
  $('toasts').append(el);
  while ($('toasts').children.length > 4) $('toasts').firstChild.remove();
  setTimeout(() => { el.classList.add('out'); setTimeout(() => el.remove(), 260); }, 2600 + text.length * 45);
}
on.toast = (d) => toast(d.text, d.kind);

// One panel at a time. close() is what Esc and the close button both run.
let closer = null;
function open(el, onclose) {
  const now = $('stage').firstElementChild;
  closer = onclose;
  document.body.classList.add('busy');
  if (now && !now.classList.contains('leaving') && now.dataset.panel === el.dataset.panel) { morph(now, el); return; }
  $('stage').replaceChildren(el);
  el.classList.add('entering');
  el.querySelector('[autofocus]')?.focus();
}
function shut() {
  closer = null;
  document.body.classList.remove('busy');
  const el = $('stage').firstElementChild;
  if (!el) return;
  el.classList.add('leaving');
  setTimeout(() => el.remove(), 190);
}
window.addEventListener('keydown', (e) => { if (e.key === 'Escape' && closer) { e.preventDefault(); closer(); } });

/** Runs an async action once, with the button disabled while it is pending. */
async function busy(btn, fn) {
  if (!btn || btn.disabled) return;
  btn.disabled = true;
  try { await fn(); } finally { btn.disabled = false; }
}
const press = (fn) => (e) => busy(e.currentTarget, fn);
/** Two-step button for things that cannot be undone. */
function confirmButton(sel, label, sure, fn) {
  return h(sel, { onclick: (e) => {
    const b = e.currentTarget;
    if (!b.dataset.armed) { b.dataset.armed = 1; b.textContent = sure; setTimeout(() => { if (b.isConnected) { delete b.dataset.armed; b.textContent = label; } }, 3000); return; }
    delete b.dataset.armed; b.textContent = label;
    busy(b, fn);
  } }, label);
}

/** Polish as a lacquered drop, never a flat square. */
const gloss = (c) => `background:radial-gradient(circle at 32% 24%,#ffffffa8 0,#ffffff2e 18%,transparent 36%),radial-gradient(circle at 70% 82%,#0000004d,transparent 60%),${Art.rgb(c)}`;
const swatch = (c, cls = '') => h(`span.swatch${cls}`, { style: gloss(c) });
const mood = (p) => (p >= 80 ? 'Excited' : p >= 60 ? 'Happy' : p >= 40 ? 'Normal' : p >= 20 ? 'Annoyed' : 'Angry');
const face = { Excited: 'M7,13Q12,20 17,13Z', Happy: 'M7.500,14Q12,18.500 16.500,14', Normal: 'M8,15.500H16', Annoyed: 'M8,16.500Q12,13.500 16,16.500', Angry: 'M7.500,17.500Q12,12.500 16.500,17.500M6,7L9.500,8.800M18,7L14.500,8.800' };
const moodIcon = (m) => `<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.6" stroke-linecap="round"><circle cx="12" cy="12" r="9.500"/><path d="${face[m]}"/><path d="M9,9.500v.8M15,9.500v.8" stroke-width="2.200"/></svg>`;
const ticks = (n, on_, of = CFG.uses) => h('div.ticks', { title: `${n} of ${of} left` }, Array.from({ length: of }, (_, i) => h(`i${on_ && i < n ? '.on' : ''}`)));

const KIND = { cut: 'Haircut', dye: 'Hair colour', nails: 'Manicure', lash: 'Lash and brow', facial: 'Facial' };
/** Plain-language summary of one service. */
function describe(kind, req) {
  if (kind === 'cut') return by(CFG.cuts, req.cut).name;
  if (kind === 'dye') return by(CFG.shades, req.shade).name;
  if (kind === 'lash') return by(CFG.brows, req.brow).name;
  if (kind === 'facial') return by(CFG.facials, req.facial).name;
  return `${by(CFG.shapes, req.shape).name}, ${req.length} mm, ${by(CFG.polishes, req.polish).name}`;
}
const extras = (req) => (req.addons || []).map((a) => by(CFG.addons, a).name);
const lookArt = (cut) => (cut.photo ? h('img', { src: `img/looks/${cut.photo}`, alt: cut.name }) : h('span', { svg: Art.look({ id: cut.id, len: cut.len }) }));
/** The picture that stands for a request, whatever the service. */
function preview(kind, req) {
  if (kind === 'cut') return lookArt(by(CFG.cuts, req.cut));
  if (kind === 'dye') return h('span', { svg: Art.look({ id: 'alana', len: [42, 46, 42], colour: by(CFG.shades, req.shade).rgb }) });
  if (kind === 'lash') return h('span', { svg: Art.face({ brow: by(CFG.brows, req.brow).points }) });
  if (kind === 'facial') return h('span', { svg: Art.face({ mask: true }) });
  return h('span.handpic', { svg: Art.hand({ shape: req.shape, colour: by(CFG.polishes, req.polish).rgb, len: req.length }) });
}

/** Composes a transparent in-game headshot onto a studio backdrop. */
async function studio(txd, url) {
  const blob = await (await fetch(url || `https://nui-img/${txd}/${txd}?t=${Date.now()}`)).blob();
  const bmp = await createImageBitmap(blob), c = h('canvas', { width: 320, height: 320 }), g = c.getContext('2d');
  const bg = g.createRadialGradient(160, 120, 20, 160, 160, 240);
  bg.addColorStop(0, '#b58a72'); bg.addColorStop(1, '#3a2a24');
  g.fillStyle = bg; g.fillRect(0, 0, 320, 320); g.drawImage(bmp, 0, 0, 320, 320);
  return c.toDataURL('image/jpeg', 0.88);
}

post('ready').then((c) => { if (c && c.cuts) CFG = c; });
