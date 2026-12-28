// Helpers, requests and photos.
const RES = 'nayzeee-mdt';
const $ = (q, el = document) => el.querySelector(q);
const $$ = (q, el = document) => [...el.querySelectorAll(q)];
const esc = v => String(v ?? '').replace(/[&<>"']/g, c => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));
const arr = v => Array.isArray(v) ? v : v && typeof v === 'object' ? Object.values(v) : [];
const has = v => v !== null && v !== undefined && v !== '';
const cap = s => String(s || '').charAt(0).toUpperCase() + String(s || '').slice(1);

const Env = { game: !!window.invokeNative, remote: false, preview: false };
const S = { me: {}, perms: {}, cfg: {}, service: 'police', open: false, calls: [], units: [] };
const can = p => !p || S.perms[p] === true;

const money = n => (S.cfg.currency || '$') + Number(n || 0).toLocaleString('en-US');
const now = () => Math.floor(Date.now() / 1000);
function ago(t) {
    if (!t) return '';
    const s = Math.max(0, now() - t);
    if (s < 60) return 'now';
    if (s < 3600) return Math.floor(s / 60) + 'm ago';
    if (s < 86400) return Math.floor(s / 3600) + 'h ago';
    return Math.floor(s / 86400) + 'd ago';
}
const date = t => t ? new Date(t * 1000).toLocaleString('en-US', { month: 'short', day: 'numeric', year: 'numeric', hour: '2-digit', minute: '2-digit' }) : '';
const day = t => t ? new Date(t * 1000).toLocaleDateString('en-US', { month: 'short', day: 'numeric', year: 'numeric' }) : '';
const clock = t => new Date(t * 1000).toLocaleTimeString('en-GB', { hour: '2-digit', minute: '2-digit' });
const until = t => { const s = t - now(); return s <= 0 ? 'expired' : s < 86400 ? Math.ceil(s / 3600) + 'h left' : Math.ceil(s / 86400) + 'd left'; };

/* ---------------- requests ---------------- */
let token = null;
try { token = sessionStorage.getItem('mdt'); } catch { }

async function post(url, body, headers) {
    const r = await fetch(url, { method: 'POST', headers: { 'Content-Type': 'application/json', ...headers }, body: JSON.stringify(body ?? {}) });
    return r.json();
}
// server request: returns the data, or null after showing the error
async function api(action, data, quiet) {
    let r;
    try {
        if (Env.game) r = await post(`https://${RES}/api`, { action, data });
        else if (Env.remote) {
            r = await post('api', { action, data }, { Authorization: 'Bearer ' + token });
            if (/^Signed out/.test(r.error || '')) { Remote.signOut(r.error); return null; }
        } else r = await Mock.api(action, data || {});
    } catch { r = { ok: false, error: 'No connection to the server.' }; }
    Shell.signal(!/did not answer|No connection/.test(r.error || ''));
    if (r.ok) return r.data;
    if (!quiet) toast('warning', null, r.error);
    return null;
}
// things only the game itself can do
async function native(name, data) {
    if (Env.game) return post(`https://${RES}/${name}`, data);
    if (Env.preview) return Mock.native(name, data || {});
    return { ok: false, error: 'This only works in game.' };
}
const waypoint = (x, y) => api('util:waypoint', { x: +x, y: +y });

/* ---------------- photos ---------------- */
const photoCache = new Map();
function photoSrc(id) {
    if (!photoCache.has(id)) photoCache.set(id, /^https:|^data:|^img\//.test(id) ? Promise.resolve({ data: id }) : api('photo:get', { id }, true));
    return photoCache.get(id);
}
function fillPhotos(root) {
    $$('img[data-photo]', root).forEach(async img => {
        const id = img.dataset.photo;
        img.removeAttribute('data-photo');
        const p = await photoSrc(id);
        if (p) img.src = p.data; else img.remove();
        img.onerror = () => img.remove();
    });
}
// picture of an item from the inventory script, the icon stays when there is none. The browser MDT gets it through the server.
const pic = (pics, icon, cls = '') => {
    const l = arr(pics).map(u => Env.remote && /^nui:/.test(u) ? 'item/' + u.split('/').pop() : u).filter(u => /^(nui|https):\/\/|^(item|img)\//.test(u));
    return `<span class="tile ${cls}"><i class="fa-solid fa-${esc(icon)}"></i>${l.length ? `<img class="ipic" src="${esc(l[0])}" data-next="${esc(l.slice(1).join('|'))}" alt="" draggable="false">` : ''}</span>`;
};
document.addEventListener('load', e => e.target.classList?.contains('ipic') && e.target.parentElement?.classList.add('has'), true);
document.addEventListener('error', e => { const i = e.target; if (!i.classList?.contains('ipic')) return; const [n, ...rest] = i.dataset.next.split('|'); if (!n) return i.remove(); i.dataset.next = rest.join('|'); i.src = n; }, true);
const photo = id => `<img data-photo="${esc(id)}" alt="">`;
const initials = n => String(n || '?').split(/\s+/).map(w => w[0]).slice(0, 2).join('').toUpperCase();
const avatar = (p, n, cls = '') => `<span class="av ${cls}">${esc(initials(n))}${p ? photo(p) : ''}</span>`;
const thumbs = (list, edit) => `<div class="thumbs">${arr(list).map((p, i) => `<div class="thumb" data-view="${esc(p)}"><i class="fa-solid fa-image"></i>${photo(p)}${edit ? `<button type="button" class="x" data-drop="${i}"><i class="fa-solid fa-xmark"></i></button>` : ''}</div>`).join('')}</div>`;

/* ---------------- notifications ---------------- */
const ICONS = { info: 'info', success: 'check', warning: 'exclamation', error: 'xmark' };
function toast(kind, title, message, ms) {
    kind = ICONS[kind] ? kind : 'info';
    ms = ms || Math.min(9000, 3200 + String(message || title || '').length * 35);
    const el = document.createElement('div');
    el.className = 'toast ' + kind;
    el.style.setProperty('--life', ms + 'ms');
    el.innerHTML = `<span class="ic"><i class="fa-solid fa-${ICONS[kind]}"></i></span><div class="tx">${title ? `<div class="t">${esc(title)}</div>` : ''}${message ? `<div class="m ${title ? '' : 'solo'}">${esc(message)}</div>` : ''}</div><span class="life"></span>`;
    pushCard(el, ms);
}
function pushCard(el, ms) {
    const stack = $('#stack');
    stack.appendChild(el);
    while (stack.children.length > 5) stack.firstElementChild.remove();
    if (ms) setTimeout(() => dropCard(el), ms);
}
function dropCard(el) {
    if (!el?.isConnected || el.classList.contains('out')) return;
    el.classList.add('out');
    setTimeout(() => el.remove(), 220);
}

/* ---------------- snippets every app uses ---------------- */
const empty = (icon, text) => `<div class="empty"><i class="fa-solid fa-${icon}"></i><span>${esc(text)}</span></div>`;
const loading = () => '<div class="load"><i class="fa-solid fa-circle-notch"></i></div>';
const chip = (t, tone = '') => `<span class="chip ${tone}">${esc(t)}</span>`;
const btn = (act, label, icon, cls = '', v = '') => `<button type="button" class="btn ${cls} ${label ? '' : 'icon'}" data-a="${act}" data-v="${esc(v)}">${icon ? `<i class="fa-solid fa-${icon}"></i>` : ''}${esc(label || '')}</button>`;
const find = (ph, v = '', part = 'q') => `<div class="find grow"><i class="fa-solid fa-magnifying-glass"></i><input class="in" data-i="${part}" placeholder="${esc(ph)}" value="${esc(v)}" maxlength="60" spellcheck="false"></div>`;
const seg = (act, list, on, cls = '') => `<div class="seg ${cls}">${list.map(([v, l]) => `<button type="button" class="${v === on ? 'on' : ''}" data-a="${act}" data-v="${esc(v)}">${esc(l)}</button>`).join('')}</div>`;
const panel = (title, body, { count, right = '', cls = '', style = '' } = {}) => `<section class="panel ${cls}" style="${style}"><header><h3>${esc(title)}</h3>${has(count) ? `<span class="count">${count}</span>` : ''}<span class="grow"></span>${right}</header>${body}</section>`;
const stat = (label, n, sub) => `<div class="stat"><span class="lab">${esc(label)}</span><b>${n}</b><span>${esc(sub || '')}</span></div>`;
const kv = o => `<div class="kv">${Object.entries(o).filter(([, v]) => has(v)).map(([k, v]) => `<div><span class="lab">${esc(k)}</span><span>${esc(v)}</span></div>`).join('')}</div>`;
const TONE = { registered: 'green', stolen: 'amber', seized: 'teal', active: 'amber', open: 'teal', draft: 'amber', signed: 'green', served: 'green', closed: '', resolved: 'green', cancelled: '', expired: '', issued: 'blue', completed: 'teal', reviewed: 'green', stored: 'teal', out: 'amber', paid: 'green', billed: 'teal', unpaid: 'amber', recorded: '', available: 'green', occupied: 'amber', reserved: 'blue' };
const state = s => chip(s === 'out' ? 'Checked out' : cap(s), TONE[s] || '');
const freq = f => (+f).toFixed(1);
const channelRows = r => arr(r.channels).map(c => { const on = Math.abs(c.freq - r.mine) < .01, n = arr(c.members).length; return item({ tag: 'div', on, lead: `<span class="code">${freq(c.freq)}</span>`, title: esc(c.label), sub: `${n} on air`, end: on ? btn('tune', 'Leave', '', 'sm', 0) : btn('tune', 'Join', '', 'sm primary', c.freq) }); }).join('') || empty('walkie-talkie', 'No channels in the config.');
// where somebody lives, from the housing script. A click sets the route.
const homesPanel = l => arr(l).length ? panel('Addresses', arr(l).map(h => item({ ...(h.x ? { act: 'gps', v: h.x + ',' + h.y } : { tag: 'div' }), lead: '<span class="tile"><i class="fa-solid fa-house"></i></span>', title: esc(h.label), sub: esc([h.role, h.address].filter(Boolean).join(', ')), end: h.x ? '<i class="fa-solid fa-location-dot muted" title="Set a route"></i>' : '' })).join(''), { count: arr(l).length, style: 'flex:none' }) : '';
const statusOf = id => arr(S.cfg.statuses).find(s => s.id === id) || { label: id || 'Off duty', tone: 'muted', code: '' };
const item = ({ act, v, on, lead = '', title, sub, end = '', tag = 'button' }) => `<${tag} class="item ${on ? 'on' : ''}" ${act ? `data-a="${act}" data-v="${esc(v)}"` : ''} ${tag === 'button' ? 'type="button"' : ''}>${lead}<span class="grow"><b>${title}</b>${sub ? `<span class="sub">${sub}</span>` : ''}</span>${end}</${tag}>`;
