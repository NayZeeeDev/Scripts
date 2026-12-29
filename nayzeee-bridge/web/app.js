const $ = (s) => document.querySelector(s);
const el = (tag, cls, text) => { const e = document.createElement(tag); if (cls) e.className = cls; if (text !== undefined) e.textContent = text; return e; };
const post = (name, data) => { if (window.GetParentResourceName) fetch(`https://${GetParentResourceName()}/${name}`, { method: 'POST', body: JSON.stringify(data || {}) }); };

/* ---------------- notifications ---------------- */
const ICON = {
    success: 'M5 12.5l4.5 4.5L19 7.5', error: 'M7 7l10 10M17 7L7 17', warning: 'M12 5v9M12 18.5v.1', info: 'M12 10.5V19M12 5.5v.1'
};
const toasts = [];

function dismiss(t) {
    const i = toasts.indexOf(t);
    if (i < 0) return;
    toasts.splice(i, 1);
    clearTimeout(t.timer);
    t.e.classList.add('out');
    setTimeout(() => t.e.remove(), 220);
}

function live(t, ms) {                  // starts, or restarts, the time a message stays
    clearTimeout(t.timer);
    t.timer = setTimeout(() => dismiss(t), ms);
    const life = el('div', 'life');
    life.style.setProperty('--life', ms + 'ms');
    t.e.querySelector('.life').replaceWith(life);
}

function notify(n) {
    const id = [n.kind, n.title, n.message].join('|');
    const same = toasts.find((t) => t.id === id);
    if (same) {                         // the same message again: count it instead of stacking it
        same.n += 1;
        let c = same.e.querySelector('.n');
        if (!c) { c = el('div', 'n num'); same.e.append(c); }
        c.textContent = 'x' + same.n;
        return live(same, n.duration);
    }
    const e = el('div', 'toast ' + n.kind), ic = el('div', 'ic'), tx = el('div', 'tx');
    ic.innerHTML = `<svg viewBox="0 0 24 24"><path d="${ICON[n.kind] || ICON.info}"/></svg>`;
    if (n.title) tx.append(el('div', 't', n.title));
    tx.append(el('div', n.title ? 'm' : 'm solo', n.message));
    e.append(ic, tx, el('div', 'life'));
    $('#stack').append(e);
    const t = { id, e, n: 1 };
    toasts.push(t);
    live(t, n.duration);
    if (toasts.length > 5) dismiss(toasts[0]);
}

// Tells other scripts how far down the notifications reach, so their own cards can move out of the way.
let area = 0;
new ResizeObserver(() => {
    const box = $('#stack').getBoundingClientRect(), now = box.height ? Math.round(box.bottom / innerHeight * 1e4) / 1e4 : 0;
    if (now !== area) post('area', { bottom: area = now });
}).observe($('#stack'));

/* ---------------- prompts ---------------- */
const prompts = {};
function prompt(p) {
    if (prompts[p.id]) prompts[p.id].remove();
    delete prompts[p.id];
    if (!p.text) return;
    const e = el('div', p.key ? 'prompt' : 'prompt nokey');
    if (p.key) e.append(el('i', 'key', p.key));
    e.append(el('span', '', p.text));
    $('#prompts').append(e);
    prompts[p.id] = e;
}

/* ---------------- progress ---------------- */
let frame, hide;
function progress(p) {
    const box = $('#progress'), bar = box.querySelector('.bar i'), num = box.querySelector('.num'), start = performance.now();
    cancelAnimationFrame(frame); clearTimeout(hide);
    box.classList.remove('hidden', 'stopped');
    box.querySelector('b').textContent = p.label || 'Working';
    box.querySelector('.cancel').classList.toggle('hidden', !p.cancel);
    if (p.cancel) box.querySelector('.cancel .key').textContent = p.cancel;
    const step = (now) => {
        const part = Math.max(0, Math.min(1, (now - start) / p.duration));
        bar.style.transform = `scaleX(${part})`;
        num.textContent = Math.floor(part * 100) + '%';
        if (part < 1) frame = requestAnimationFrame(step);
    };
    frame = requestAnimationFrame(step);
}
function progressEnd(p) {
    const box = $('#progress');
    cancelAnimationFrame(frame);
    if (p.done) return box.classList.add('hidden');
    box.classList.add('stopped');
    box.querySelector('.num').textContent = 'Cancelled';
    box.querySelector('.cancel').classList.add('hidden');
    hide = setTimeout(() => box.classList.add('hidden'), 700);
}

/* ---------------- status panel ---------------- */
const SYSTEMS = [['inventory', 'Inventory'], ['target', 'Target'], ['keys', 'Vehicle keys'], ['fuel', 'Fuel'], ['dispatch', 'Dispatch'], ['society', 'Society money'],
    ['housing', 'Housing'], ['phone', 'Phone'], ['clothing', 'Clothing'], ['notify', 'Notifications'], ['prompt', 'Prompts'], ['progress', 'Progress bar']];
const FRAMEWORK = { esx: 'ESX', qbcore: 'QBCore', qbox: 'Qbox', standalone: 'Standalone' };
const OWN = { nayzeee: 'Bridge', internal: 'Bridge', native: 'GTA', framework: 'Framework' };

function line(name, value, cls) {
    const l = el('div', 'line');
    l.append(el('span', '', name), el('b', cls || '', value));
    return l;
}
function panel(s) {
    $('#version').textContent = s.build ? `${s.version} build ${s.build}` : s.version;
    const fw = FRAMEWORK[s.framework];
    $('#systems').replaceChildren(line('Framework', fw || 'Not found', fw ? '' : 'none'),
        ...SYSTEMS.map(([k, label]) => { const v = s.systems[k]; return line(label, v ? OWN[v] || v : 'Not found', !v ? 'none' : OWN[v] ? 'own' : ''); }));
    const list = Array.isArray(s.scripts) ? s.scripts : [];
    $('#count').textContent = list.length;
    $('#scripts').replaceChildren(...(list.length ? list.map((r) => { const l = el('div', 'line'); l.append(el('b', '', r.name), el('span', 'num', r.version)); return l; })
        : [el('div', 'empty', 'No script uses the bridge yet. Add import.lua to its fxmanifest.lua.')]));
    $('#panel').classList.remove('hidden');
}
function closePanel() {
    if ($('#panel').classList.contains('hidden')) return;
    $('#panel').classList.add('hidden');
    post('close');
}
$('#close').onclick = closePanel;
addEventListener('keydown', (e) => { if (e.key === 'Escape') closePanel(); });
document.querySelectorAll('[data-test]').forEach((b) => { b.onclick = () => post('test', { what: b.dataset.test }); });

const ACTIONS = { notify, prompt, progress, progressEnd, panel, setup: (d) => { $('#stack').className = d.position; } };
addEventListener('message', (e) => { const f = ACTIONS[e.data && e.data.action]; if (f) f(e.data.data); });
