'use strict';
// Shared helpers: DOM, formatting, requests, notifications, modals, dropdowns, tooltips.

const UI = { config: {}, me: { permissions: {} }, job: null, mode: null };
const Pages = {};
const IN_GAME = Boolean(window.invokeNative);

const $ = (selector, root = document) => root.querySelector(selector);
const $$ = (selector, root = document) => [...root.querySelectorAll(selector)];
const esc = (value) => String(value ?? '').replace(/[&<>"']/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));
const icon = (name) => `<i class="fa-solid fa-${name}"></i>`;
const can = (key) => UI.me.permissions[key] === true;

/** Finds clicks on [data-do] inside an element and calls handlers[name](element, event). */
function onAction(root, handlers) {
  root.addEventListener('click', (event) => {
    const target = event.target.closest('[data-do]');
    if (!target || !root.contains(target) || target.disabled) return;
    handlers[target.dataset.do]?.(target, event);
  });
}

/* Formatting ------------------------------------------------------------- */

const fmt = {
  number: (value) => Math.round(Number(value) || 0).toLocaleString('en-US'),
  money: (value) => `${value < 0 ? '-' : ''}${UI.config.currency || '$'}${fmt.number(Math.abs(value || 0))}`,
  signed: (value) => `${value < 0 ? '-' : '+'}${UI.config.currency || '$'}${fmt.number(Math.abs(value || 0))}`,
  short(value) {
    const size = Math.abs(value);
    const text = size >= 1e6 ? `${+(size / 1e6).toFixed(1)}M` : size >= 1e3 ? `${+(size / 1e3).toFixed(1)}k` : String(size);
    return `${UI.config.currency || '$'}${text}`;
  },
  hours: (seconds) => `${((seconds || 0) / 3600).toFixed(1)}h`,
  date: (unix) => new Date(unix * 1000).toLocaleDateString('en-GB', { day: '2-digit', month: 'short' }),
  time: (unix) => new Date(unix * 1000).toLocaleTimeString('en-GB', { hour: '2-digit', minute: '2-digit' }),
  stamp: (unix) => `${fmt.date(unix)}, ${fmt.time(unix)}`,
  day: (iso) => new Date(`${iso}T12:00:00`).toLocaleDateString('en-US', { month: 'short', day: 'numeric' }),
  duration(seconds) {
    const total = Math.max(0, Math.round(seconds));
    const hours = Math.floor(total / 3600);
    const pad = (value) => String(value).padStart(2, '0');
    return `${hours ? `${hours}:` : ''}${pad(Math.floor(total / 60) % 60)}:${pad(total % 60)}`;
  },
  eta(minutes) {
    if (!minutes) return 'Instant';
    if (minutes < 60) return `${minutes}m`;
    return minutes % 60 ? `${Math.floor(minutes / 60)}h ${minutes % 60}m` : `${minutes / 60}h`;
  },
  initials: (name) => String(name || '?').split(/\s+/).slice(0, 2).map((part) => part[0]).join('').toUpperCase(),
};

/** Reads what someone typed into a money or amount field: "$5,000" becomes 5000. */
const parseAmount = (text) => {
  const clean = String(text).replace(/[^\d]/g, '');
  return clean ? Number(clean) : NaN;
};

const matches = (search, ...fields) => {
  const needle = search.trim().toLowerCase();
  return !needle || fields.some((field) => String(field ?? '').toLowerCase().includes(needle));
};

const plural = (count, word, many = `${word}s`) => `${fmt.number(count)} ${count === 1 ? word : many}`;

/* Requests --------------------------------------------------------------- */

/** Calls a client callback. Resolves to { ok, data } or { ok: false, error }. */
async function post(name, data = {}) {
  if (!IN_GAME) return window.Mock ? window.Mock.handle(name, data) : { ok: false, error: 'Preview data is not loaded.' };
  try {
    const response = await fetch(`https://${GetParentResourceName()}/${name}`, {
      method: 'POST', headers: { 'Content-Type': 'application/json; charset=UTF-8' }, body: JSON.stringify(data),
    });
    return await response.json();
  } catch {
    return { ok: false, error: 'The game did not answer.' };
  }
}

/** Client call that shows its own error. Returns the data, or null when it failed. */
async function local(name, data) {
  const result = await post(name, data);
  if (result.ok) return result.data;
  Toast.show({ type: 'error', message: result.error });
  return null;
}

/** Server request. Shows errors, and the success message when the server sends one. */
async function api(name, data = {}) {
  const result = await local('request', { name, data });
  if (result?.message) Toast.show({ type: 'success', message: result.message });
  return result;
}

/** Runs an action once: the button stays disabled until it is done. */
async function busy(button, action) {
  if (button.disabled) return null;
  button.disabled = true;
  try { return await action(); } finally { button.disabled = false; }
}

/* Theme ------------------------------------------------------------------ */

const Theme = {
  luminance(rgb) {
    const [r, g, b] = rgb.map((value) => {
      const channel = value / 255;
      return channel <= 0.03928 ? channel / 12.92 : ((channel + 0.055) / 1.055) ** 2.4;
    });
    return 0.2126 * r + 0.7152 * g + 0.0722 * b;
  },
  contrast(a, b) {
    const [high, low] = [Theme.luminance(a), Theme.luminance(b)].sort((x, y) => y - x);
    return (high + 0.05) / (low + 0.05);
  },
  fromHex(hex) {
    const clean = String(hex).replace('#', '');
    if (!/^[\da-f]{6}$/i.test(clean)) return null;
    return [0, 2, 4].map((start) => parseInt(clean.slice(start, start + 2), 16)).join(' ');
  },
  /** Applies a company accent. Dark picks are lightened until they read on the panel. */
  apply(triplet) {
    let rgb = String(triplet || UI.config.defaultAccent || '8 175 162').split(' ').map(Number);
    for (let step = 0; step < 20 && Theme.contrast(rgb, [12, 12, 15]) < 4.5; step++) {
      rgb = rgb.map((value) => Math.round(value + (255 - value) * 0.1));
    }
    const dark = [4, 18, 15];
    const root = document.documentElement.style;
    root.setProperty('--a', rgb.join(' '));
    root.setProperty('--on-a', Theme.contrast(rgb, dark) >= Theme.contrast(rgb, [255, 255, 255]) ? 'rgb(4 18 15)' : '#fff');
  },
};

/* Notifications ---------------------------------------------------------- */

const Toast = {
  ICONS: { info: 'info', success: 'check', warning: 'exclamation', error: 'xmark' },
  MAX: 5,

  /** life in ms; 0 keeps it until it is clicked. */
  show({ type = 'info', title, message, life = 6000, icon: name }) {
    const kind = Toast.ICONS[type] ? type : 'info';
    const element = document.createElement('div');
    element.className = `toast ${kind}`;
    element.style.setProperty('--life', `${life}ms`);
    element.innerHTML = `<span class="ic">${icon(name || Toast.ICONS[kind])}</span><div class="tx">${title ? `<div class="t">${esc(title)}</div>` : ''}<div class="m">${esc(message)}</div></div>${life > 0 ? '<span class="life"></span>' : ''}`;
    const column = $('#toasts');
    column.append(element);
    const open = $$('.toast:not(.out)', column);
    if (open.length > Toast.MAX) Toast.hide(open[0]);
    element.addEventListener('click', () => Toast.hide(element));
    if (life > 0) setTimeout(() => Toast.hide(element), life);
    return element;
  },

  hide(element) {
    if (!element.isConnected || element.classList.contains('out')) return;
    element.classList.add('out');
    setTimeout(() => element.remove(), 220);
  },
};

/** Job invite: an on-screen card in the same column as the notifications. */
const Invite = {
  element: null,
  timer: null,
  show(data) {
    Invite.hide();
    const rows = [['Rank', data.rank], ['Pay', `${data.currency}${fmt.number(data.salary)} per paycheck`], ['Invited by', data.by]];
    if (data.leaving) rows.push(['You would leave', data.leaving]);
    const card = document.createElement('div');
    card.className = 'invite';
    card.style.setProperty('--life', `${data.seconds * 1000}ms`);
    if (data.accent) card.style.setProperty('--a', data.accent);
    card.innerHTML = `
      <div class="row"><span class="ic info">${icon('briefcase')}</span>
        <div class="grow"><div class="label">Job invite</div><div class="name clip">${esc(data.company)}</div></div><div class="left">${data.seconds}</div></div>
      <div class="meter"><span></span></div>
      <div class="col">${rows.map(([key, value]) => `<div class="kv"><span>${key}</span><b>${esc(value)}</b></div>`).join('')}</div>
      <div class="keys"><div class="hint-item"><kbd class="main">${esc(data.acceptKey)}</kbd><span>Accept</span></div><div class="hint-item"><kbd>${esc(data.declineKey)}</kbd><span>Decline</span></div></div>`;
    $('#toasts').prepend(card);
    Invite.element = card;
    const end = Date.now() + data.seconds * 1000;
    Invite.timer = setInterval(() => { $('.left', card).textContent = Math.max(0, Math.ceil((end - Date.now()) / 1000)); }, 200);
  },
  hide() {
    clearInterval(Invite.timer);
    const card = Invite.element;
    if (!card) return;
    Invite.element = null;
    card.classList.add('out');
    setTimeout(() => card.remove(), 220);
  },
};

/* Key hints -------------------------------------------------------------- */

const Hints = {
  render(hints) {
    $('#hints').innerHTML = hints.map((hint) => {
      const keys = Array.isArray(hint.key) ? hint.key : [hint.key];
      return `<div class="hint-item">${keys.map((key) => `<kbd class="${hint.primary ? 'main' : ''}">${esc(key)}</kbd>`).join('')}<span>${esc(hint.label)}</span></div>`;
    }).join('');
  },
};

/* Dropdowns and menus ---------------------------------------------------- */

const Popup = {
  element: null,
  close() {
    Popup.element?.remove();
    Popup.element = null;
    $$('.input.open').forEach((field) => field.classList.remove('open'));
  },
  /** entries: [{ label, value, icon, bad, disabled, on }]. Opens next to the anchor and stays on screen. */
  open(anchor, entries, onPick, { fit = false, focus = true } = {}) {
    Popup.close();
    const box = document.createElement('div');
    box.className = 'options';
    box.innerHTML = entries.map((entry, index) => `<button data-index="${index}" class="${entry.on ? 'on' : ''} ${entry.bad ? 'bad' : ''}" ${entry.disabled ? 'disabled' : ''}>${entry.item ? itemThumb(entry.item) : entry.icon ? icon(entry.icon) : ''}<span class="grow clip">${esc(entry.label)}</span>${entry.note ? `<span class="muted num">${esc(entry.note)}</span>` : ''}</button>`).join('');
    document.body.append(box);
    const spot = anchor.getBoundingClientRect();
    box.style[fit ? 'width' : 'minWidth'] = `${fit ? spot.width : Math.max(spot.width, box.offsetWidth)}px`;
    const below = window.innerHeight - spot.bottom - 8;
    const top = box.offsetHeight > below && spot.top > below ? spot.top - box.offsetHeight - 4 : spot.bottom + 4;
    box.style.top = `${Math.max(4, top)}px`;
    box.style.left = `${Math.max(4, Math.min(fit ? spot.left : spot.right - box.offsetWidth, window.innerWidth - box.offsetWidth - 4))}px`;
    box.addEventListener('mousedown', (event) => event.preventDefault());
    box.addEventListener('click', (event) => {
      const button = event.target.closest('button');
      if (!button) return;
      Popup.close();
      onPick(entries[button.dataset.index]);
    });
    if (focus) $('.on', box)?.scrollIntoView({ block: 'nearest' });
    Popup.element = box;
  },
};

document.addEventListener('mousedown', (event) => {
  if (Popup.element && !Popup.element.contains(event.target) && !event.target.closest('.select, [data-menu]')) Popup.close();
});
window.addEventListener('resize', () => Popup.close());
document.addEventListener('scroll', (event) => { if (event.target !== Popup.element) Popup.close(); }, true);

/** Markup for a dropdown. The chosen value lives in data-value and a change event fires on the element. */
function select(name, options, value, { prefix = '', placeholder = 'Choose' } = {}) {
  const current = options.find((option) => String(option.value) === String(value));
  return `<button type="button" class="input select" data-select="${name}" data-prefix="${esc(prefix)}" data-value="${esc(current ? current.value : '')}" data-options="${esc(JSON.stringify(options))}">
    <span class="val clip ${current ? '' : 'muted'}">${esc(current ? prefix + current.label : placeholder)}</span>${icon('chevron-down')}</button>`;
}

document.addEventListener('click', (event) => {
  const field = event.target.closest('[data-select]');
  if (!field) return;
  if (field.classList.contains('open')) return Popup.close();
  const options = JSON.parse(field.dataset.options);
  if (!options.length) return;
  Popup.open(field, options.map((option) => ({ ...option, on: String(option.value) === field.dataset.value })), (option) => {
    field.dataset.value = option.value;
    const text = $('.val', field);
    text.textContent = field.dataset.prefix + option.label;
    text.classList.remove('muted');
    field.dispatchEvent(new Event('change', { bubbles: true }));
  }, { fit: true });
  field.classList.add('open');
});

/* Form pieces ------------------------------------------------------------ */

const field = (label, control, hint = '') => `<div class="field"><span class="label">${label}</span>${control}${hint ? `<span class="hint">${hint}</span>` : ''}</div>`;

function input(name, value = '', { icon: name2, pre, type = 'text', placeholder = '', max = 120, disabled = false } = {}) {
  return `<label class="input ${disabled ? 'disabled' : ''}">${name2 ? icon(name2) : ''}${pre ? `<span class="pre">${esc(pre)}</span>` : ''}<input data-field="${name}" type="${type}" value="${esc(value)}" placeholder="${esc(placeholder)}" maxlength="${max}" spellcheck="false" autocomplete="off" ${disabled ? 'disabled' : ''}></label>`;
}

const searchBox = (placeholder) => `<label class="input">${icon('magnifying-glass')}<input data-search type="text" placeholder="${esc(placeholder)}" maxlength="60" spellcheck="false" autocomplete="off"></label>`;

const toggleRow = (key, label, hint, isOn, disabled = false) => `<button type="button" class="toggle-row" data-toggle="${key}" ${disabled ? 'disabled' : ''}><div class="grow"><div class="t">${esc(label)}</div>${hint ? `<div class="m">${esc(hint)}</div>` : ''}</div><span class="switch ${isOn ? 'on' : ''}"></span></button>`;

document.addEventListener('click', (event) => {
  const row = event.target.closest('[data-toggle]');
  if (row && !row.disabled) $('.switch', row).classList.toggle('on');
});

/** Collects a form: text fields, dropdowns and switches by name. */
function readForm(root) {
  const values = {};
  $$('[data-field]', root).forEach((element) => { values[element.dataset.field] = element.value; });
  $$('[data-select]', root).forEach((element) => { values[element.dataset.select] = element.dataset.value; });
  $$('[data-toggle]', root).forEach((element) => { values[element.dataset.toggle] = $('.switch', element).classList.contains('on'); });
  return values;
}

const empty = (name, text) => `<div class="empty">${icon(name)}<span>${esc(text)}</span></div>`;

/** Image with an icon behind it. A broken link falls back to the icon. */
const picture = (url, fallback) => (url ? `<img src="${esc(url)}" data-fallback="${fallback}" draggable="false">` : icon(fallback));
document.addEventListener('error', (event) => {
  const image = event.target;
  if (image.tagName === 'IMG' && image.dataset.fallback) image.outerHTML = icon(image.dataset.fallback);
}, true);

/** Item pictures from the server's inventory. The game sends a few possible links per item, best guess first. */
const ItemImages = {
  links: {},
  /** Call before drawing items, so pictures are there on the first paint. Known items are not asked for again. */
  async prepare(names) {
    const missing = [...new Set(names)].filter((name) => name && !ItemImages.links[name]);
    if (!missing.length) return;
    const result = await post('itemImages', { names: missing });
    missing.forEach((name) => { ItemImages.links[name] = [...(result.data?.[name] || [])]; });
  },
};
const itemPicture = (name) => {
  const link = ItemImages.links[name]?.[0];
  return link ? `<img src="${esc(link)}" data-item="${esc(name)}" draggable="false">` : icon('box');
};
const itemThumb = (name) => `<span class="ic sm plain">${itemPicture(name)}</span>`;
/** Small pictures with amounts, for orders and templates. lines: [{ item, label, qty }] */
const itemStrip = (lines) => `<div class="strip">${lines.map((line) => `<span class="strip-item" title="${esc(line.label)}">${itemPicture(line.item)}<b class="num">${line.qty}x</b><span class="clip">${esc(line.label)}</span></span>`).join('')}</div>`;
document.addEventListener('error', (event) => {
  const image = event.target;
  if (image.tagName !== 'IMG' || !image.dataset.item) return;
  // forget the dead link, so the next draw goes straight to one that works
  const name = image.dataset.item;
  ItemImages.links[name] = ItemImages.links[name].filter((link) => link !== image.getAttribute('src'));
  image.outerHTML = itemPicture(name);
}, true);

const gradeOptions = (grades) => grades.map((grade) => ({ value: grade.grade, label: `${grade.label} (${grade.grade})` }));

/* Modals ----------------------------------------------------------------- */

const Modal = {
  stack: [],
  get top() { return Modal.stack[Modal.stack.length - 1]; },

  /** submit: { label, kind, run(values, modal) }. Returning true keeps the modal open. */
  open({ title, icon: name, tone = 'info', body, size = '', submit, onOpen, cancel = 'Cancel' }) {
    Popup.close();
    const veil = document.createElement('div');
    veil.className = 'veil';
    veil.innerHTML = `<div class="modal ${size}">
      <div class="modal-head"><span class="ic sm ${tone}">${icon(name)}</span><span class="head grow clip">${esc(title)}</span><button class="btn icon sm" data-close>${icon('xmark')}</button></div>
      <div class="modal-body scroll">${body}</div>
      <div class="modal-foot"><button class="btn" data-close>${submit ? cancel : 'Done'}</button>${submit ? `<button class="btn ${submit.kind || 'primary'}" data-submit>${submit.label}</button>` : ''}</div></div>`;
    $('#modals').append(veil);
    const modal = {
      element: veil, body: $('.modal-body', veil), canSave: submit?.kind !== 'danger' && Boolean(submit),
      close() {
        Popup.close();
        veil.remove();
        Modal.stack = Modal.stack.filter((entry) => entry !== modal);
        App.updateHints();
      },
      async submit() {
        const button = $('[data-submit]', veil);
        if (!submit || !button) return;
        const keepOpen = await busy(button, () => submit.run(readForm(veil), modal));
        if (keepOpen !== true && veil.isConnected) modal.close();
      },
    };
    veil.addEventListener('click', (event) => {
      if (event.target.closest('[data-close]')) modal.close();
      if (event.target.closest('[data-submit]')) modal.submit();
    });
    Modal.stack.push(modal);
    onOpen?.(modal);
    App.updateHints();
    $('.modal-body [data-field]:not([disabled])', veil)?.focus();
    return modal;
  },

  closeAll() { [...Modal.stack].forEach((modal) => modal.close()); },

  /** Red confirm for anything destructive. run returns a server result, or null when it failed. */
  confirm({ title, text, label, icon: name = 'trash', body = '', run, onOpen }) {
    return Modal.open({
      title, icon: name, tone: 'error', size: 'slim', onOpen,
      body: `<p class="soft">${esc(text)}</p>${body}`,
      submit: { label, kind: 'danger', run: async (values) => !(await run(values)) },
    });
  },
};

/* Tooltips and clipboard ------------------------------------------------- */

const Tip = {
  show(event, html) {
    const tip = $('#tip');
    tip.innerHTML = html;
    tip.hidden = false;
    const x = Math.min(event.clientX + 14, window.innerWidth - tip.offsetWidth - 8);
    const y = Math.max(8, event.clientY - tip.offsetHeight - 12);
    tip.style.left = `${x}px`;
    tip.style.top = `${y}px`;
  },
  hide() { $('#tip').hidden = true; },
  /** Shows a tooltip for every element that matches, built from its data-index. */
  bind(root, selector, build) {
    root.addEventListener('mousemove', (event) => {
      const target = event.target.closest(selector);
      if (target) Tip.show(event, build(Number(target.dataset.index)));
      else Tip.hide();
    });
    root.addEventListener('mouseleave', Tip.hide);
  },
};

/** execCommand on purpose: the async clipboard API is blocked inside the game. */
function copyText(text) {
  const area = document.createElement('textarea');
  area.value = text;
  area.style.cssText = 'position:fixed;opacity:0';
  document.body.append(area);
  area.select();
  const done = document.execCommand('copy');
  area.remove();
  return done;
}

/** Click handling and arrows for sortable column headers. */
function sortHeader(columns, sort) {
  return columns.map((column) => {
    if (!column.key) return `<th class="${column.right ? 'right' : ''}">${column.label}</th>`;
    const isActive = sort.key === column.key;
    return `<th class="sort ${isActive ? 'sorted' : ''} ${column.right ? 'right' : ''}" data-sort="${column.key}">${column.label}${icon(isActive ? (sort.dir > 0 ? 'arrow-up' : 'arrow-down') : 'sort')}</th>`;
  }).join('');
}

function sortRows(rows, sort) {
  return [...rows].sort((a, b) => {
    const [x, y] = [a[sort.key], b[sort.key]];
    const order = typeof x === 'string' ? x.localeCompare(y, undefined, { sensitivity: 'base' }) : Number(x ?? 0) - Number(y ?? 0);
    return (order || String(a.name).localeCompare(String(b.name))) * sort.dir;
  });
}
