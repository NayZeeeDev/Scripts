/* ═══════════════════════════════════════════════════════════
   NAYZEEE CHAINS · core
   helpers, Font Awesome icons, key-hint bar, toasts, confirm,
   the message router
   ═══════════════════════════════════════════════════════════ */
'use strict';

const $ = (s, r = document) => r.querySelector(s);
const $$ = (s, r = document) => Array.from(r.querySelectorAll(s));
const RES = typeof GetParentResourceName === 'function' ? GetParentResourceName() : 'nayzeee-chains';
const post = (name, data = {}) =>
  fetch(`https://${RES}/${name}`, { method: 'POST', headers: { 'Content-Type': 'application/json; charset=UTF-8' }, body: JSON.stringify(data) })
    .catch(() => {});
const esc = (s) => String(s ?? '').replace(/[&<>"']/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));
const arr = (v) => Array.isArray(v) ? v : (v && typeof v === 'object' ? Object.values(v) : []);

const S = { cfg: { self: RES, props: 'nayzeee-chainprops', inventory: 'ox_inventory' }, v: Date.now() };
const VERSION = 'v1.0.0';

/* one design unit in px: the same maths as --u in app.css */
const U = () => Math.min(innerWidth / 1920, innerHeight / 1080) * (parseFloat(getComputedStyle(document.documentElement).getPropertyValue('--z')) || 1);

/* ---------------- icons: Font Awesome 6 solid ---------------- */
const FA = {
  check: 'check', x: 'xmark', alert: 'triangle-exclamation', info: 'circle-info', search: 'magnifying-glass',
  gem: 'gem', chain: 'link', hand: 'hand', up: 'arrow-up', down: 'arrow-down', left: 'arrow-left', right: 'arrow-right',
  place: 'arrow-down', off: 'power-off', rotate: 'rotate', tilt: 'arrows-up-down', lean: 'arrows-left-right',
  camera: 'camera', box: 'boxes-stacked', wand: 'wand-magic-sparkles', save: 'floppy-disk', copy: 'copy', paste: 'paste',
  undo: 'rotate-left', user: 'user', gift: 'gift', tag: 'tag', bolt: 'bolt', folder: 'folder-open', bone: 'bone',
  eye: 'eye', throw: 'hand-holding', bag: 'bag-shopping', shirt: 'shirt', store: 'store', prev: 'chevron-left',
  next: 'chevron-right', crown: 'crown', hammer: 'hammer', repair: 'screwdriver-wrench', ok: 'circle-check',
  bad: 'circle-xmark', trash: 'trash-can', clock: 'clock', fist: 'hand-fist', swap: 'right-left', image: 'image',
  palette: 'palette', cube: 'cube', ban: 'ban', layers: 'layer-group', sliders: 'sliders', target: 'crosshairs',
};
function icon(name) { return `<i class="fa-solid fa-${FA[name] || name || 'link'}" aria-hidden="true"></i>`; }
const fillIcons = (root) => $$('[data-icon]', root).forEach((el) => { el.innerHTML = icon(el.dataset.icon); });

/* ---------------- chain pictures ----------------
   ox_inventory/web/images (the real item icon) → this resource's icons/ (studio shots, after a restart)
   → nayzeee-chainprops/icons (drawn by chainkit) → an icon */
function imgSources(prop) {
  if (!prop) return [];
  const p = encodeURIComponent(prop), v = `?v=${S.v}`;
  const out = [];
  if (S.cfg.inventory) out.push(`nui://${S.cfg.inventory}/web/images/${p}.png${v}`);
  out.push(`nui://${S.cfg.self}/icons/${p}.png${v}`);
  out.push(`nui://${S.cfg.props}/icons/${p}.png${v}`);
  return out;
}
function chainImg(prop, fallback = 'chain') {
  const src = imgSources(prop);
  if (!src.length) return icon(fallback);
  return `<img src="${src[0]}" data-next="${esc(src.slice(1).join('|'))}" data-fb="${fallback}" alt="" onerror="imgNext(this)">`;
}
window.imgNext = (el) => {
  const rest = (el.dataset.next || '').split('|').filter(Boolean);
  if (!rest.length) { el.outerHTML = icon(el.dataset.fb || 'chain'); return; }
  el.dataset.next = rest.slice(1).join('|');
  el.src = rest[0];
};

/* ---------------- key hints ----------------
   "<kc>E</kc> Place  <kc>G</kc> Cancel" → [['E','Place'],['G','Cancel']] */
function parseKeys(text) {
  const out = [];
  const re = /<kc>(.*?)<\/kc>\s*([^<]*)/g;
  let m;
  while ((m = re.exec(text || ''))) out.push([m[1], m[2].trim()]);
  return out;
}
/* one hint: a bordered keycap that never shrinks, then an uppercase label. main = filled teal */
const keyCap = (k, main) => `<kbd class="kc${main ? ' main' : ''}">${esc(k)}</kbd>`;
const keyItem = (keys, label, main) =>
  `<span class="kh">${[].concat(keys).map((k) => keyCap(k, main)).join('')}${label ? `<span class="kh-l">${esc(label)}</span>` : ''}</span>`;
/* inline keycaps inside a sentence (offer prompt) */
function keyText(t) {
  return esc(t).replace(/&lt;kc&gt;(.*?)&lt;\/kc&gt;/g, (_, k) => `<kbd class="kc">${k}</kbd>`);
}

/* the bottom-centre hint bar for holding, placing, picking up; the first key is the main action */
function hint(d) {
  const el = $('#hint');
  if (!d || !d.text) { el.hidden = true; el.innerHTML = ''; return; }
  const items = parseKeys(d.text);
  el.innerHTML = items.length ? items.map(([k, l], i) => keyItem(k, l, i === 0)).join('') : `<span class="kh-l">${esc(d.text)}</span>`;
  el.hidden = false;
}

/* ---------------- toasts: top centre, coloured left border ---------------- */
const TOAST_ICON = { info: 'info', success: 'ok', warning: 'alert', error: 'bad' };
function toast(text, kind = 'info', ms = 2600) {
  const box = $('#toasts');
  const t = document.createElement('div');
  t.className = `toast ${kind}`;
  t.innerHTML = `${icon(TOAST_ICON[kind] || 'info')}<span>${esc(text)}</span>`;
  box.appendChild(t);
  while (box.children.length > 4) box.firstElementChild.remove();
  setTimeout(() => { t.classList.add('out'); setTimeout(() => t.remove(), 220); }, ms);
}

/* ---------------- confirm for anything destructive ---------------- */
let modalOpen = null;
function confirmBox({ title = 'Are you sure?', text = '', confirm = 'Confirm' } = {}) {
  return new Promise((resolve) => {
    const m = $('#modal');
    m.innerHTML = `<div class="md-win win"><div class="md-b"><span class="md-ic">${icon('alert')}</span>
      <div><b>${esc(title)}</b><p>${esc(text)}</p></div></div>
      <div class="md-f"><button class="btn" data-md="0">Cancel</button><button class="btn dng solid" data-md="1">${esc(confirm)}</button></div></div>`;
    m.hidden = false;
    const done = (v) => { m.hidden = true; m.innerHTML = ''; modalOpen = null; resolve(v); };
    modalOpen = done;
    m.onclick = (e) => { const b = e.target.closest('[data-md]'); if (b) done(b.dataset.md === '1'); else if (e.target === m) done(false); };
  });
}
/* a screen closing from Lua (a tug starting, a restart) takes its question with it */
const dismissModal = () => { if (modalOpen) modalOpen(false); };
/* while it's up, ESC / ENTER answer it and nothing underneath hears the key */
window.addEventListener('keydown', (e) => {
  if (!modalOpen) return;
  e.stopImmediatePropagation(); e.preventDefault();
  if (e.key === 'Escape') modalOpen(false);
  else if (e.key === 'Enter') modalOpen(true);
}, true);

/* ---------------- router ---------------- */
const H = {
  init(d) {
    Object.assign(S.cfg, d || {});
    document.documentElement.style.setProperty('--z', d.scale || 1);
  },
  hint,
};
window.addEventListener('message', (e) => {
  const { action, data } = e.data || {};
  const fn = H[action];
  if (fn) { try { fn(data || {}); } catch (err) { console.error(action, err); } }
});
