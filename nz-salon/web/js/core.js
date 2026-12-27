// Page plumbing: messages in, requests out, element helper, toasts, one modal.
let CFG = {};
const $ = (id) => document.getElementById(id);
const money = (n) => `$${Number(n || 0).toLocaleString('en-US')}`;
const by = (list, id) => list.find((x) => x.id === id);

/** h('button.primary', { onclick }, 'Text', child). Strings become text nodes, never markup. */
function h(sel, props, ...kids) {
  const [tag, ...cls] = sel.split('.');
  const el = document.createElement(tag || 'div');
  if (cls.length) el.className = cls.join(' ');
  for (const [k, v] of Object.entries(props || {})) {
    if (v == null || v === false) continue;
    if (k === 'svg') el.innerHTML = v;            // only ever output of Art.*
    else if (k === 'style') el.style.cssText = v;
    else if (k.startsWith('on')) el[k] = v;
    else if (k in el && k !== 'list') el[k] = v;
    else el.setAttribute(k, v === true ? '' : v);
  }
  for (const c of kids.flat(3)) if (c != null && c !== false) el.append(c);
  return el;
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

function toast(text, kind = 'info') {
  const el = h(`div.toast.${kind}`, null, text);
  $('toasts').append(el);
  while ($('toasts').children.length > 4) $('toasts').firstChild.remove();
  setTimeout(() => { el.classList.add('out'); setTimeout(() => el.remove(), 250); }, 2600 + text.length * 45);
}
on.toast = (d) => toast(d.text, d.kind);

// One panel at a time. close() is what Esc and the close button both run.
let closer = null;
function open(el, onclose) {
  $('stage').replaceChildren(el);
  closer = onclose;
  el.querySelector('[autofocus]')?.focus();
}
function shut() { $('stage').replaceChildren(); closer = null; }
window.addEventListener('keydown', (e) => { if (e.key === 'Escape' && closer) { e.preventDefault(); closer(); } });

/** Runs an async action once, with the button disabled while it is pending. */
async function busy(btn, fn) {
  if (btn.disabled) return;
  btn.disabled = true;
  try { await fn(); } finally { btn.disabled = false; }
}
/** Two-step button for things that cannot be undone. */
function confirmButton(sel, label, sure, fn) {
  let armed = null;
  const b = h(sel, { onclick: () => {
    if (!armed) { b.textContent = sure; b.classList.add('armed'); armed = setTimeout(() => { b.textContent = label; b.classList.remove('armed'); armed = null; }, 3000); return; }
    clearTimeout(armed); armed = null;
    busy(b, fn);
  } }, label);
  return b;
}

const swatch = (c, cls = '') => h(`span.swatch${cls}`, { style: `background:${Art.rgb(c)}` });
const mood = (p) => (p >= 80 ? 'Excited' : p >= 60 ? 'Happy' : p >= 40 ? 'Normal' : p >= 20 ? 'Annoyed' : 'Angry');
const face = { Excited: 'M7,13Q12,20 17,13Z', Happy: 'M7.5,14Q12,18.5 16.5,14', Normal: 'M8,15.5H16', Annoyed: 'M8,16.5Q12,13.5 16,16.5', Angry: 'M7.5,17.5Q12,12.5 16.5,17.5M6,7L9.5,8.8M18,7L14.5,8.8' };
const moodIcon = (m) => `<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.7" stroke-linecap="round"><circle cx="12" cy="12" r="9.5"/><path d="${face[m]}"/><path d="M9,9.5v.8M15,9.5v.8" stroke-width="2.2"/></svg>`;

/** Plain-language summary of a request. */
function describe(kind, req) {
  if (kind === 'cut') return by(CFG.cuts, req.cut).name;
  if (kind === 'dye') return by(CFG.shades, req.shade).name;
  return `${by(CFG.shapes, req.shape).name}, ${req.length} mm, ${by(CFG.polishes, req.polish).name}`;
}
const KIND = { cut: 'Haircut', dye: 'Hair colour', nails: 'Manicure' };
const lookArt = (cut, cls) => (cut.photo ? h('img', { src: `img/looks/${cut.photo}`, className: cls, alt: cut.name }) : h('span', { svg: Art.look(cut), className: cls }));

post('ready').then((c) => { if (c && c.brand) { CFG = c; document.title = c.brand.name; } });
