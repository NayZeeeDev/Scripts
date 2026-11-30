/*
 * core/dom.js — element helpers. Never put user text into innerHTML: h() turns string children into text nodes.
 *
 *   h('div.card.big', { on: { click: fn }, dataset: { id }, attrs: { 'aria-label': 'x' } }, 'text', child, [more])
 *
 * tag     'div', 'button.btn.solid', 'span#id.cls' (dots add classes, # sets the id)
 * props   class (string | array | { name: bool }), style (object, '--vars' allowed, or string), on { event: fn },
 *         attrs { name: value } (null/false skip, true = ''), dataset {}, ref (fn(el) or { current }), text (textContent),
 *         onClick / onInput ... (shorthand for `on`), any other key is set as a property when the element has it
 *         (value, checked, disabled, type, placeholder, src, href, title, tabIndex ...) or else as an attribute.
 *         `props` may be omitted: h('b', 'text').
 * children strings/numbers → text nodes, Nodes appended, arrays flattened, null/undefined/false/true skipped.
 *
 * svg(tag, attrs, ...children) builds SVG elements (attributes set verbatim, same class/style/on/dataset/ref rules).
 * icon(name, cls) → <i class="fa-solid fa-name cls">. Prefix 'b:' for brands, 'r:' for regular: icon('b:twitch').
 */

const SVG_NS = 'http://www.w3.org/2000/svg';

function isProps(v) {
  return v != null && typeof v === 'object' && !Array.isArray(v) && !(typeof Node !== 'undefined' && v instanceof Node);
}

function addClass(el, cls) {
  if (!cls) return;
  if (typeof cls === 'string') { cls.split(/\s+/).forEach((c) => { if (c) el.classList.add(c); }); return; }
  if (Array.isArray(cls)) { cls.forEach((c) => addClass(el, c)); return; }
  if (typeof cls === 'object') Object.keys(cls).forEach((k) => { if (cls[k]) addClass(el, k); });
}

function setStyle(el, style) {
  if (!style) return;
  if (typeof style === 'string') { el.style.cssText = style; return; }
  Object.keys(style).forEach((k) => {
    const v = style[k];
    if (v == null || v === false) return;
    if (k.startsWith('--') || k.indexOf('-') > 0) el.style.setProperty(k, String(v));
    else el.style[k] = typeof v === 'number' && !UNITLESS.has(k) ? v + 'px' : String(v);
  });
}

const UNITLESS = new Set(['opacity', 'zIndex', 'flex', 'flexGrow', 'flexShrink', 'fontWeight', 'lineHeight', 'order', 'zoom', 'gridColumn', 'gridRow']);

function applyProps(el, props, isSvg) {
  if (!props) return;
  Object.keys(props).forEach((key) => {
    const v = props[key];
    if (key === 'class' || key === 'className') addClass(el, v);
    else if (key === 'style') setStyle(el, v);
    else if (key === 'on') { if (v) Object.keys(v).forEach((evt) => { if (typeof v[evt] === 'function') el.addEventListener(evt, v[evt]); }); }
    else if (key === 'attrs') { if (v) Object.keys(v).forEach((a) => setAttr(el, a, v[a])); }
    else if (key === 'dataset') { if (v) Object.keys(v).forEach((d) => { if (v[d] != null) el.dataset[d] = String(v[d]); }); }
    else if (key === 'ref') { if (typeof v === 'function') v(el); else if (v && typeof v === 'object') v.current = el; }
    else if (key === 'text') { el.textContent = v == null ? '' : String(v); }
    else if (key === 'html' || key === 'innerHTML' || key === 'outerHTML') { console.warn('[pulse] h(): innerHTML is not allowed, use children'); }
    else if (/^on[A-Z]/.test(key) && typeof v === 'function') el.addEventListener(key.slice(2).toLowerCase(), v);
    else if (v === undefined) { /* skip */ }
    else if (isSvg || key.startsWith('aria-') || key.startsWith('data-') || key === 'role' || key === 'for') setAttr(el, key, v);
    else if (key in el) { try { el[key] = v; } catch (e) { setAttr(el, key, v); } }
    else setAttr(el, key, v);
  });
}

function setAttr(el, name, v) {
  if (v == null || v === false) return;
  el.setAttribute(name, v === true ? '' : String(v));
}

/** Append children (strings become text nodes). Returns el. */
export function append(el, ...children) {
  const add = (c) => {
    if (c == null || c === false || c === true) return;
    if (Array.isArray(c)) { c.forEach(add); return; }
    if (typeof Node !== 'undefined' && c instanceof Node) { el.appendChild(c); return; }
    el.appendChild(document.createTextNode(String(c)));
  };
  children.forEach(add);
  return el;
}

function parseTag(tag) {
  const m = String(tag || 'div').match(/^[a-zA-Z0-9-]+/);
  const name = m ? m[0] : 'div';
  const rest = String(tag || '').slice(name.length);
  const classes = [];
  let id = null;
  rest.replace(/([.#])([^.#]+)/g, (all, kind, val) => { if (kind === '.') classes.push(val); else id = val; return all; });
  return { name, classes, id };
}

export function h(tag, props, ...children) {
  const p = parseTag(tag);
  const el = document.createElement(p.name);
  if (p.id) el.id = p.id;
  p.classes.forEach((c) => el.classList.add(c));
  if (isProps(props)) applyProps(el, props, false);
  else if (props !== undefined) children.unshift(props);
  return append(el, children);
}

export function svg(tag, props, ...children) {
  const p = parseTag(tag);
  const el = document.createElementNS(SVG_NS, p.name);
  if (p.id) el.setAttribute('id', p.id);
  p.classes.forEach((c) => el.classList.add(c));
  if (isProps(props)) applyProps(el, props, true);
  else if (props !== undefined) children.unshift(props);
  return append(el, children);
}

export function icon(name, cls) {
  const i = document.createElement('i');
  let n = String(name || 'circle');
  let style = 'fa-solid';
  const ix = n.indexOf(':');
  if (ix > 0) {
    const pre = n.slice(0, ix);
    n = n.slice(ix + 1);
    if (pre === 'b' || pre === 'brands') style = 'fa-brands';
    else if (pre === 'r' || pre === 'regular') style = 'fa-regular';
  }
  i.className = style + ' fa-' + n.replace(/^fa-/, '') + (cls ? ' ' + cls : '');
  i.setAttribute('aria-hidden', 'true');
  return i;
}

export function clear(el) {
  if (el) while (el.firstChild) el.removeChild(el.firstChild);
  return el;
}

/** clear(el) then append(el, ...children). */
export function replace(el, ...children) {
  return append(clear(el), children);
}

export function qs(sel, root) {
  return (root || document).querySelector(sel);
}

export function qsa(sel, root) {
  return Array.from((root || document).querySelectorAll(sel));
}

/** addEventListener that returns its own remover. */
export function listen(target, evt, fn, opts) {
  target.addEventListener(evt, fn, opts);
  return () => target.removeEventListener(evt, fn, opts);
}

export function frag(...children) {
  return append(document.createDocumentFragment(), children);
}

// ── tiny utilities ────────────────────────────────────────────────────────────────────────────────

export function debounce(fn, ms) {
  let tm = null;
  const d = function (...args) { clearTimeout(tm); tm = setTimeout(() => fn.apply(this, args), ms); };
  d.cancel = () => clearTimeout(tm);
  return d;
}

export function clamp(v, lo, hi) {
  return Math.min(hi, Math.max(lo, v));
}

/** Stable 32-bit hash of a string (FNV-1a). */
export function hash(str) {
  let x = 0x811c9dc5;
  const s = String(str || '');
  for (let i = 0; i < s.length; i++) { x ^= s.charCodeAt(i); x = Math.imul(x, 0x01000193); }
  return x >>> 0;
}

/** '#08afa2' (or '#0fa') + alpha → 'rgba(8,175,162,a)'. Invalid colours fall back to teal. */
export function alpha(hex, a) {
  const rgb = hexRgb(hex) || [8, 175, 162];
  return 'rgba(' + rgb[0] + ',' + rgb[1] + ',' + rgb[2] + ',' + a + ')';
}

export function hexRgb(hex) {
  let s = String(hex || '').trim().replace(/^#/, '');
  if (s.length === 3) s = s.split('').map((c) => c + c).join('');
  if (!/^[0-9a-fA-F]{6}$/.test(s)) return null;
  return [parseInt(s.slice(0, 2), 16), parseInt(s.slice(2, 4), 16), parseInt(s.slice(4, 6), 16)];
}

/** A safe colour string for inline styles: valid hex or the fallback. */
export function safeColor(c, fallback) {
  return hexRgb(c) ? '#' + String(c).trim().replace(/^#/, '') : (fallback || '#08afa2');
}
