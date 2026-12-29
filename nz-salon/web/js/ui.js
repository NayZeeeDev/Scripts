// Building blocks shared by every screen: elements, in-place updates, icons, small components.
const $ = (id) => document.getElementById(id);
const by = (list, id) => list.find((x) => x.id === id);
const cap = (s) => s[0].toUpperCase() + s.slice(1);
const clamp = (v, a, b) => Math.min(b, Math.max(a, v));
const money = (n) => `$${Math.round(Number(n) || 0).toLocaleString('en-US')}`;
const clock = (s) => [s / 3600, (s / 60) % 60, s % 60].map((v) => String(Math.floor(v)).padStart(2, '0')).join(':');

/**
 * h('button.primary', { onclick }, 'Text', child)
 * Strings become text nodes. `svg` takes a drawing from Art and is the only place markup is parsed.
 */
function h(sel, props, ...kids) {
  const [tag, ...cls] = sel.split('.');
  const el = document.createElement(tag || 'div');
  if (cls.length) el.className = cls.filter(Boolean).join(' ');
  for (const [k, v] of Object.entries(props || {})) {
    if (v == null || v === false) continue;
    if (k === 'svg') el.append(document.createRange().createContextualFragment(v));
    else if (k === 'vars') for (const [n, x] of Object.entries(v)) el.style.setProperty(`--${n}`, x);
    else if (k === 'style') el.style.cssText = v;
    else if (k.startsWith('on')) el[k] = v;
    else if (k in el && k !== 'list') el[k] = v;
    else el.setAttribute(k, v === true ? '' : v);
  }
  for (const c of kids.flat(5)) if (c != null && c !== false && c !== '') el.append(c);
  return el;
}
/** SVG elements, for charts and rings. */
function s(tag, attrs, ...kids) {
  const el = document.createElementNS('http://www.w3.org/2000/svg', tag);
  for (const [k, v] of Object.entries(attrs || {})) if (v != null) el.setAttribute(k, v);
  el.append(...kids.flat());
  return el;
}

const HANDLERS = ['onclick', 'oninput', 'onchange', 'onpointerdown', 'onpointerup', 'onpointermove', 'onpointerleave', 'onpointerenter'];
/** Make `a` match `b` but keep its nodes, so a change of state is a transition and not a redraw. */
function morph(a, b) {
  if (a.nodeType !== b.nodeType || a.nodeName !== b.nodeName || (a.dataset && a.dataset.key !== b.dataset.key)) { a.replaceWith(b); return b; }
  if (a.nodeType === 3) { if (a.data !== b.data) a.data = b.data; return a; }
  if (a.classList.contains('glide')) return a;     // placed by glide()
  if (a.nodeName === 'svg') { if (a.outerHTML !== b.outerHTML) { a.replaceWith(b); return b; } return a; }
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
/** Put children into a fixed element, updating in place, and show it. */
function fill(id, ...kids) {
  const el = $(id), next = h('div', null, ...kids), x = [...el.childNodes], y = [...next.childNodes];
  y.forEach((n, i) => (x[i] ? morph(x[i], n) : el.append(n)));
  x.slice(y.length).forEach((n) => n.remove());
  el.hidden = false;
  glide(el);
  return el;
}
function hide(...ids) { for (const id of ids) { $(id).hidden = true; $(id).replaceChildren(); } }

/** Slide every highlight to the selected item of its group. */
function glide(root) {
  for (const g of root.querySelectorAll('.glide')) {
    const on = g.parentElement.querySelector('.on');
    g.style.opacity = on ? 1 : 0;
    if (!on) continue;
    const first = !g.style.transform;
    if (first) g.style.transition = 'none';
    Object.assign(g.style, { width: `${on.offsetWidth}px`, height: `${on.offsetHeight}px`, transform: `translate(${on.offsetLeft}px, ${on.offsetTop}px)` });
    if (first) { g.getBoundingClientRect(); g.style.transition = ''; }
  }
}

// Panels: one at a time. onclose is what Esc and the close button both run. -------------------
const Panel = {
  onclose: null,
  open(el, onclose) {
    const now = $('stage').firstElementChild;
    this.onclose = onclose;
    if (now && !now.classList.contains('leaving') && now.dataset.panel === el.dataset.panel) morph(now, el);
    else { $('stage').replaceChildren(el); el.classList.add('entering'); }
    $('app').classList.add('has-panel');
    glide($('stage'));
  },
  close() {
    const el = $('stage').firstElementChild;
    this.onclose = null;
    $('app').classList.remove('has-panel');
    if (!el) return;
    el.classList.add('leaving');
    setTimeout(() => el.remove(), 200);
  },
};

function toast(text, kind = 'info') {
  const el = h(`div.toast.${kind}`, null, text), box = $('toasts');
  box.append(el);
  while (box.children.length > 3) box.firstChild.remove();
  setTimeout(() => { el.classList.add('out'); setTimeout(() => el.remove(), 240); }, 2600 + text.length * 45);
}

/** Runs an async action once; the button stays disabled until it is done. */
const press = (fn) => async (e) => {
  const b = e.currentTarget;
  if (b.disabled) return;
  b.disabled = true;
  try { await fn(); } finally { b.disabled = false; }
};
/** Asks for a second click before anything that cannot be undone. */
function twice(sel, label, sure, fn) {
  return h(sel, { onclick: (e) => {
    const b = e.currentTarget;
    if (!b.dataset.armed) {
      b.dataset.armed = 1; b.textContent = sure;
      setTimeout(() => { if (b.isConnected) { delete b.dataset.armed; b.textContent = label; } }, 3000);
      return;
    }
    delete b.dataset.armed; b.textContent = label;
    press(fn)(e);
  } }, label);
}

// Icons: 24 px grid, one stroke weight --------------------------------------------------------
const ICON = {
  cut: 'M6.5 8.5 19 17M6.5 15.500 19 7M6.600 8.400a2.600 2.600 0 1 1-4.200-3 2.600 2.600 0 0 1 4.200 3ZM6.600 15.600a2.600 2.600 0 1 0-4.200 3 2.600 2.600 0 0 0 4.200-3Z',
  dye: 'M12 3s6.500 6.700 6.500 11.200a6.500 6.500 0 0 1-13 0C5.500 9.700 12 3 12 3ZM8.800 14.500a3.300 3.300 0 0 0 3.200 3.200',
  nails: 'M8 21v-9.500C8 6 9.500 3 12 3s4 3 4 8.500V21M8 14.500h8M10.300 8.500c.2-1.500.8-2.500 1.700-2.500',
  lash: 'M3 11c3 4 6 5.500 9 5.500S18 15 21 11M5.500 14l-1.800 2.600M9 16l-.9 3M12 16.500V20M15 16l.9 3M18.500 14l1.800 2.600M4 7.500C6.500 5.300 9.200 4.500 12 4.500s5.500.8 8 3',
  facial: 'M12 21c-4 0-7-4.200-7-9.500S8 3 12 3s7 3.200 7 8.500S16 21 12 21ZM8.800 11h.1M15.100 11h.1M9.500 15.500c1.500 1.200 3.500 1.200 5 0',
  queue: 'M5 20v-1.500A3.500 3.500 0 0 1 8.500 15h2a3.500 3.500 0 0 1 3.500 3.500V20M9.500 11.500a3 3 0 1 0 0-6 3 3 0 0 0 0 6ZM15.500 5.800a3 3 0 0 1 0 5.400M17 15.200a3.500 3.500 0 0 1 2.500 3.300V20',
  gallery: 'M4 5h16v14H4zM4 15.500 8.500 11l4 4 2.500-2.500 5 5M15.500 9.500h.1',
  retail: 'M6 8h12l1 12H5zM9 10V7a3 3 0 0 1 6 0v3',
  stock: 'M9.500 3h5v3.500l2 2.500v11.500h-9V9l2-2.500zM7.500 13h9M9.500 6.500h5',
  team: 'M12 11.500a3.500 3.500 0 1 0 0-7 3.500 3.500 0 0 0 0 7ZM5 20c.5-3.500 3.300-5.500 7-5.500s6.500 2 7 5.500',
  chart: 'M4 4v16h16M8 15l3.500-4 3 2.500L20 7',
  work: 'M4 8h16v11H4zM9 8V5.500h6V8M4 13h16',
  close: 'M6 6l12 12M18 6 6 18', plus: 'M12 5v14M5 12h14', minus: 'M5 12h14', check: 'M5 12.500l4.500 4.500L19 7.500',
  camera: 'M4 8h3.500L9 5.500h6L16.500 8H20v11H4zM12 16.500a3.200 3.200 0 1 0 0-6.400 3.200 3.200 0 0 0 0 6.400Z',
  clean: 'M4 20h9M14.500 4 9 14M7 13l5 3-1.500 4H6zM18 13v5M15.500 15.500h5',
  cash: 'M3.500 6.500h17v11h-17zM12 14.500a2.500 2.500 0 1 0 0-5 2.500 2.500 0 0 0 0 5ZM6.500 9.500h.1M17.500 14.500h.1',
  time: 'M12 20.500a8.500 8.500 0 1 0 0-17 8.500 8.500 0 0 0 0 17ZM12 7.500V12l3 2',
  blowdry: 'M4 8.500a4 4 0 0 1 4-4h7l5-1.500v11l-5-1.500H8a4 4 0 0 1-4-4ZM9 12.500 10.500 20h3L12.500 12.500',
  silk: 'M8 3v12M12 3v12M7 15h6v3.500a3 3 0 0 1-6 0zM16.500 5c2 2-2 4 0 6s-2 4 0 6',
  waves: 'M7 21C3 17 11 14 7 10s4-5 1-8M13 21c-4-4 4-7 0-11s4-5 1-8M19 21c-4-4 4-7 0-11s4-5 1-8',
  gift: 'M4 9h16v11H4zM12 9v11M3 6.500h18V9H3zM12 6.500C10 2 5.500 3 7 6.500M12 6.500C14 2 18.500 3 17 6.500',
  truck: 'M3 6h11v10H3zM14 9.500h4l3 3.500v3h-7M7 19a2 2 0 1 0 0-4 2 2 0 0 0 0 4ZM17 19a2 2 0 1 0 0-4 2 2 0 0 0 0 4Z',
  box: 'M4 8l8-4 8 4v8l-8 4-8-4zM4 8l8 4 8-4M12 12v8',
  scale: 'M5 7h14l1.500 13h-17zM9 7a3 3 0 0 1 6 0M12 12v4',
  Excited: 'M12 21a9 9 0 1 0 0-18 9 9 0 0 0 0 18ZM7.500 13.500c1 3 2.700 4 4.500 4s3.500-1 4.500-4ZM9 9v.8M15 9v.8',
  Happy: 'M12 21a9 9 0 1 0 0-18 9 9 0 0 0 0 18ZM8 14.200c1 1.500 2.400 2.200 4 2.200s3-.7 4-2.200M9 9.200v.8M15 9.200v.8',
  Normal: 'M12 21a9 9 0 1 0 0-18 9 9 0 0 0 0 18ZM8.500 15.200h7M9 9.500v.8M15 9.500v.8',
  Annoyed: 'M12 21a9 9 0 1 0 0-18 9 9 0 0 0 0 18ZM8.500 16.200c1-1.200 2.200-1.700 3.500-1.700s2.500.5 3.500 1.700M9 9.800v.8M15 9.800v.8',
  Angry: 'M12 21a9 9 0 1 0 0-18 9 9 0 0 0 0 18ZM8 17c1-1.900 2.400-2.700 4-2.700s3 .8 4 2.700M7.500 8.300l2.800 1.500M16.500 8.300l-2.800 1.500M9.500 11.200v.5M14.500 11.200v.5',
};
const ico = (name, cls = '') => h(`i.ico${cls}`, null, s('svg', { viewBox: '0 0 24 24', fill: 'none', stroke: 'currentColor', 'stroke-width': 1.5, 'stroke-linecap': 'round', 'stroke-linejoin': 'round', 'aria-hidden': 'true' }, s('path', { d: ICON[name] })));

// Small components ------------------------------------------------------------------------------
const num = (v, cls = '') => h(`b.num${cls}`, null, v);
const pic = (markup, cls = '') => h(`span.pic${cls}`, { svg: markup });
const closeButton = (fn) => h('button.round', { onclick: fn, 'aria-label': 'Close' }, ico('close'));
const chips = (list, value, set) => h('div.seg', null, h('i.glide'), list.map(([id, name]) => h(`button${id === value ? '.on' : ''}`, { onclick: () => set(id) }, name)));
const empty = (i, text) => h('div.void', null, ico(i), h('p', null, text));
/** Polish as wet lacquer: base, highlight, shade and a hard window reflection. */
const lacquer = (c) => ({ c: Art.rgb(c), hi: Art.rgb(Art.mixTo(c, [255, 255, 255], 0.5)), lo: Art.rgb(c, 0.55) });
const drop = (c, cls = '') => h(`span.drop${cls}`, { vars: lacquer(c) });
/** Progress ring. part is 0..1. */
function ring(part, cls, ...inside) {
  const r = 46, len = 2 * Math.PI * r;
  return h(`div.ring${cls}`, null, s('svg', { viewBox: '0 0 100 100', 'aria-hidden': 'true' }, s('circle', { cx: 50, cy: 50, r, class: 'track' }), s('circle', { cx: 50, cy: 50, r, class: 'arc', 'stroke-dasharray': `${(len * clamp(part, 0, 1)).toFixed(1)} ${len}`, transform: 'rotate(-90 50 50)' })), h('div', null, inside));
}
const pips = (n, on = true, of = Nui.cfg.uses) => h('span.pips', { title: `${n} of ${of} uses left` }, Array.from({ length: of }, (_, i) => h(`i${on && i < n ? '.on' : ''}`)));
/** Five stars, filled to the nearest half. */
function stars(value) {
  const id = `st${Math.round(value * 2)}`, w = (Math.round(value * 2) / 2) * 24, d = 'M12 2.800l2.800 5.900 6.400.8-4.700 4.500 1.200 6.400L12 17.300l-5.700 3.100 1.200-6.400L2.800 9.500l6.400-.8z';
  const row = (cls) => s('g', { class: cls }, [0, 1, 2, 3, 4].map((i) => s('path', { d, transform: `translate(${i * 24} 0)` })));
  const on = row('lit'); on.setAttribute('clip-path', `url(#${id})`);
  return h('span.stars', { title: `${value.toFixed(1)} of 5` }, s('svg', { viewBox: '0 0 120 24', 'aria-hidden': 'true' }, s('clipPath', { id }, s('rect', { width: w, height: 24 })), row('dim'), on));
}
const stepper = (n, label, set, max) => h('div.step', null, h('button', { 'aria-label': `One less ${label}`, disabled: !n, onclick: () => set(n - 1) }, ico('minus')), num(n), h('button', { 'aria-label': `One more ${label}`, disabled: max, onclick: () => set(n + 1) }, ico('plus')));

// Salon vocabulary ------------------------------------------------------------------------------
const MOODS = ['Excited', 'Happy', 'Normal', 'Annoyed', 'Angry'];
const moodOf = (p) => (p >= 80 ? 'Excited' : p >= 60 ? 'Happy' : p >= 40 ? 'Normal' : p >= 20 ? 'Annoyed' : 'Angry');
const letterOf = (n) => (n >= 90 ? 'A' : n >= 75 ? 'B' : n >= 60 ? 'C' : n >= 45 ? 'D' : 'F');
const KIND = { cut: 'Haircut', dye: 'Hair colour', nails: 'Manicure', lash: 'Lash and brow', facial: 'Express facial' };
const FINGERS = ['Thumb', 'Index', 'Middle', 'Ring', 'Little'];
const cutOf = (id) => by(Nui.cfg.cuts, id), shadeOf = (id) => by(Nui.cfg.shades, id), polishOf = (id) => by(Nui.cfg.polishes, id), shapeOf = (id) => by(Nui.cfg.shapes, id);
const addonNames = (req) => (req.addons || []).map((a) => by(Nui.cfg.addons, a).name);
/** One line that says what was asked for. */
function describe(kind, req) {
  if (kind === 'cut') return cutOf(req.cut).name;
  if (kind === 'dye') return shadeOf(req.shade).name;
  if (kind === 'lash') return by(Nui.cfg.brows, req.brow).name;
  if (kind === 'facial') return by(Nui.cfg.facials, req.facial).name;
  return `${shapeOf(req.shape).name}, ${req.length} mm, ${polishOf(req.polish).name}`;
}
const cutPhoto = (c) => (c.photo ? h('img.pic', { src: `img/looks/${c.photo}`, alt: c.name }) : pic(Art.look({ id: c.id, len: c.len })));
/** The picture that stands for a request, whatever the service. */
function portraitOf(kind, req) {
  if (kind === 'cut') return cutPhoto(cutOf(req.cut));
  if (kind === 'dye') return pic(Art.look({ id: 'alana', len: [42, 46, 42], colour: shadeOf(req.shade).rgb }));
  if (kind === 'lash') return pic(Art.face({ brow: by(Nui.cfg.brows, req.brow).points }));
  if (kind === 'facial') return pic(Art.face({ mask: true }));
  return pic(Art.hand({ shape: req.shape, colour: polishOf(req.polish).rgb, len: req.length }), '.whole');
}
const productArt = (p, i) => pic(p.prop ? Art.kit() : Art.bottle(p.rgb, i), '.whole');

/** Puts a transparent in-game headshot on a studio backdrop. */
async function studio(shot) {
  const blob = await (await fetch(shot.url || `https://nui-img/${shot.txd}/${shot.txd}?t=${Date.now()}`)).blob();
  const bmp = await createImageBitmap(blob), c = h('canvas', { width: 320, height: 320 }), g = c.getContext('2d');
  const bg = g.createRadialGradient(160, 110, 20, 160, 160, 240);
  bg.addColorStop(0, '#4a5a66'); bg.addColorStop(1, '#12181e');
  g.fillStyle = bg; g.fillRect(0, 0, 320, 320); g.drawImage(bmp, 0, 0, 320, 320);
  return c.toDataURL('image/jpeg', 0.88);
}
