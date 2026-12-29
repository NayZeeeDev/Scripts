// nayzeee-drugselling NUI: conversation, burner phone, stash bag card, notifications.
const RES = typeof GetParentResourceName === 'function' ? GetParentResourceName() : 'nayzeee-drugselling';
const $ = (id) => document.getElementById(id);
const PREVIEW = !window.invokeNative;      // opened in a normal browser: mock.js answers instead of the game
let mockReady = null;
const post = (name, data = {}) => (PREVIEW
    ? mockReady.then(() => window.Mock.handle(name, data))
    : fetch(`https://${RES}/${name}`, {
        method: 'POST', headers: { 'Content-Type': 'application/json; charset=UTF-8' }, body: JSON.stringify(data),
    }).then((r) => r.json())).catch(() => null);
const esc = (s) => String(s ?? '').replace(/[&<>"']/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));
const initials = (name) => name.split(/\s+/).filter(Boolean).slice(0, 2).map((w) => w[0]).join('').toUpperCase();
const clock = (t) => { const d = t ? new Date(t * 1000) : new Date(); return d.toLocaleTimeString([], { hour: 'numeric', minute: '2-digit' }); };

/* ---------------- notifications ---------------- */
const TOAST_ICONS = { info: 'info', success: 'check', warning: 'exclamation', error: 'xmark' };
function toast(d) {
    const type = d.type === 'inform' ? 'info' : TOAST_ICONS[d.type] ? d.type : 'info';
    const el = document.createElement('div');
    const icon = /^[a-z0-9-]+$/.test(d.icon || '') ? d.icon : TOAST_ICONS[type];
    el.className = 'toast ' + type;
    if (d.duration !== 0) el.style.setProperty('--life', (d.duration || 3000) + 'ms');
    el.innerHTML = `<span class="ic"><i class="fa-solid fa-${icon}"></i></span><div class="tx">${d.title
        ? `<div class="t">${esc(d.title)}</div><div class="m">${esc(d.message)}</div>` : `<div class="m solo">${esc(d.message)}</div>`}</div>${d.duration !== 0 ? '<span class="life"></span>' : ''}`;
    $('toasts').appendChild(el);
    if (d.duration !== 0) setTimeout(() => { el.classList.add('out'); setTimeout(() => el.remove(), 220); }, d.duration || 3000);
    return el;
}

/* ---------------- conversation ---------------- */
const dialog = { open: false, options: [], typing: null };

/* voice lines (html/voices/index.json is written by tools/fish-voices.js) */
const voice = { have: new Set(), audio: null };
if (!PREVIEW) fetch('voices/index.json').then((r) => (r.ok ? r.json() : [])).then((l) => { voice.have = new Set(Array.isArray(l) ? l : []); }).catch(() => {});
function stopVoice() {
    if (voice.audio) { voice.audio.pause(); voice.audio.src = ''; voice.audio = null; }
}
function playVoice(file, vol) {
    stopVoice();
    if (!file || !voice.have.has(file)) return;
    const a = new Audio(file);
    a.volume = Math.max(0, Math.min(1, vol ?? 0.85));
    a.play().catch(() => {});
    voice.audio = a;
}

function typeText(el, text, done) {
    clearInterval(dialog.typing);
    el.innerHTML = '';
    let i = 0;
    const cursor = '<span class="cursor">▍</span>';
    dialog.typing = setInterval(() => {
        i += 2;
        el.innerHTML = esc(text.slice(0, i)) + (i < text.length ? cursor : '');
        if (i >= text.length) { clearInterval(dialog.typing); dialog.typing = null; done && done(); }
    }, 18);
}

function showDialog(d) {
    dialog.open = true;
    $('dialog').classList.remove('hidden');
    $('dlgEyebrow').textContent = d.eyebrow || '';
    $('dlgName').textContent = d.name || '';
    const box = $('dlgOptions');
    box.innerHTML = '';
    dialog.options = d.options || [];
    $('dlgKeys').textContent = dialog.options.length > 1 ? `1-${Math.min(9, dialog.options.length)}` : '1';
    playVoice(d.voice, d.volume);
    typeText($('dlgText'), d.text || '', () => {
        dialog.options.forEach((o, i) => {
            const b = document.createElement('button');
            b.className = 'dlg-opt' + (o.danger ? ' danger' : '') + (o.money ? ' money' : '');
            b.style.animationDelay = `${i * 60}ms`;
            b.innerHTML = `<span class="key">${i + 1}</span><span class="ol">${esc(o.label)}${o.note ? `<small>${esc(o.note)}</small>` : ''}</span>${o.money ? `<em>${esc(o.money)}</em>` : ''}`;
            b.onclick = () => pick(i);
            box.appendChild(b);
        });
    });
}

function pick(i) {
    const o = dialog.options[i];
    if (!o || dialog.typing) return;
    dialog.options = [];
    $('dlgOptions').innerHTML = '';
    post('dialogPick', { id: o.id });
}

function hideDialog() {
    stopVoice();
    dialog.open = false;
    clearInterval(dialog.typing);
    dialog.typing = null;
    $('dialog').classList.add('hidden');
}

/* ---------------- bag bar ---------------- */
let lastUnits = 0;
function bag(d) {
    const bar = $('bagbar');
    if (!d) { bar.classList.add('hidden'); lastUnits = 0; return; }
    bar.classList.remove('hidden');
    bar.classList.toggle('full', !!d.full);
    const cap = Math.max(1, d.capacity);
    const cellsN = Math.min(cap, 30);
    const cells = $('bbCells');
    if (cells.children.length !== cellsN) cells.innerHTML = '<span></span>'.repeat(cellsN);
    const lit = Math.round((Math.min(d.units, cap) / cap) * cellsN);
    [...cells.children].forEach((c, i) => {
        const on = i < lit;
        if (on && !c.classList.contains('on') && i >= Math.round((lastUnits / cap) * cellsN)) {
            c.classList.remove('pop'); void c.offsetWidth; c.classList.add('pop');
        }
        c.classList.toggle('on', on);
    });
    lastUnits = d.units;
    $('bbCount').textContent = `${d.units} / ${cap}`;
    $('bbValue').textContent = '$' + Number(d.value || 0).toLocaleString('en-US');
    $('bbState').textContent = d.full ? 'Full. Load it in a trunk' : d.units === 0 ? 'Empty' : `${Math.round((d.units / cap) * 100)}%`;
    if (d.added) {
        d.added.forEach((a) => {
            const el = document.createElement('div');
            el.innerHTML = `<b>+${a.qty}</b>${esc(a.label)}`;
            $('bbAdded').appendChild(el);
            setTimeout(() => el.remove(), 3100);
        });
    }
}

/* ---------------- XP bar ---------------- */
let xpTimer = null, xpStep = null;
function xpBar(d) {
    const el = $('xpbar'), cells = $('xpCells');
    const n = d.segments || 15;
    el.style.setProperty('--xp', d.color || '#08afa2');
    el.style.setProperty('--gain', d.xpColor || '#ffd02e');
    $('xpLabel').textContent = d.label || '';
    $('xpFrom').textContent = d.level;
    $('xpTo').textContent = d.nextLevel != null ? d.nextLevel : 'MAX';
    $('xpGain').textContent = d.levelUp ? 'LEVEL UP' : `+${d.gained} XP`;
    $('xpGain').classList.toggle('up', !!d.levelUp);
    if (cells.children.length !== n) cells.innerHTML = '<i></i>'.repeat(n);
    const from = Math.floor((d.from || 0) * n), to = d.nextLevel != null ? Math.floor((d.to || 0) * n) : n;
    [...cells.children].forEach((c, i) => { c.className = i < from ? 'on' : ''; });
    el.classList.remove('hidden', 'out');
    clearInterval(xpStep);
    let i = from;
    xpStep = setInterval(() => {                 // newly earned segments light up one by one
        if (i >= to) { clearInterval(xpStep); return; }
        cells.children[i].className = 'on new';
        i++;
    }, 90);
    clearTimeout(xpTimer);
    xpTimer = setTimeout(() => { el.classList.add('out'); setTimeout(() => el.classList.add('hidden'), 400); }, d.duration || 4500);
}

/* ---------------- wiring ---------------- */
window.addEventListener('message', (e) => {
    const { action, data } = e.data || {};
    switch (action) {
        case 'dialog': showDialog(data); break;
        case 'dialogClose': hideDialog(); break;
        case 'bag': bag(data); break;
        case 'xp': xpBar(data); break;
        case 'notify': toast(data); break;
        default:
            if (window.Phone && Phone.handle(action, data)) break;
            if (window.Admin) Admin.handle(action, data);
    }
});

window.addEventListener('keydown', (e) => {
    if (dialog.open) {
        const n = parseInt(e.key, 10);
        if (n >= 1 && n <= 9) { pick(n - 1); return; }
        if (e.key === 'Escape' || e.key === 'Backspace') { post('dialogClose'); return; }
    }
});

/* browser preview: sample data for every page, never loaded in game */
if (PREVIEW) {
    mockReady = new Promise((done) => {
        const el = document.createElement('script');
        el.src = 'mock.js';
        el.onload = done;
        document.body.appendChild(el);
    });
}
