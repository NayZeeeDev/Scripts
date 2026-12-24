// Tablet: top bar, sidebar and the window manager.
const Prefs = {
    all: (() => { try { return JSON.parse(localStorage.getItem('nzm') || '{}'); } catch { return {}; } })(),
    get(k, d) { return this.all[k] ?? d; },
    set(k, v) { this.all[k] = v; try { localStorage.setItem('nzm', JSON.stringify(this.all)); } catch { } }
};
const Apps = {};           // id -> { title, sub, icon, group, perm, service, load(w), on, input, live, refresh, leave }
const app = (id, def) => { def.id = id; Apps[id] = def; };   // keeps getters
const U = () => Env.remote ? Math.max(.72, Math.min(innerWidth / 1600, innerHeight / 900)) : Math.min(innerWidth / 1920, innerHeight / 1080);

const Shell = {
    wins: [], z: 10,
    show() {
        const t = $('#tablet');
        t.classList.remove('hidden');
        t.innerHTML = `<div class="device"><div class="screen">
            <div class="top"><div class="dept"><span class="sq"></span><b>${esc(S.dept.short)}</b><span>${esc(S.dept.label)}</span></div>
                <div class="clock"><b></b><span></span></div>
                <div class="right"><span data-callchip></span>${Env.remote ? '<button class="btn sm" data-signout>Sign out</button>' : '<button class="close-btn" data-close>Close</button>'}</div></div>
            <aside class="side"><nav></nav><div class="me"></div></aside><main class="desk"></main></div></div>`;
        $('[data-close]', t)?.addEventListener('click', () => native('close'));
        $('[data-signout]', t)?.addEventListener('click', () => Remote.signOut());
        $('.side nav', t).onclick = e => { const b = e.target.closest('button'); if (b) this.toggle(b.dataset.app); };
        $('.side .me', t).onclick = e => { const b = e.target.closest('[data-a]'); if (b) this.meAct(b.dataset.a); };
        $('.side .me', t).onchange = e => { if (e.target.tagName === 'SELECT') setStatus(e.target.value); };
        this.desk = $('.desk', t);
        this.wins = [];
        this.nav(); this.me(); this.tick();
        const last = Prefs.get('wins-' + S.service, []).filter(w => this.allowed(Apps[w.id]));
        if (last.length) last.forEach(w => this.open(w.id, null, w)); else this.open('home');
    },
    hide() { this.save(); this.wins.forEach(w => w.app.leave?.(w)); this.wins = []; $('#tablet').classList.add('hidden'); $('#tablet').textContent = ''; },
    allowed: a => a && (!a.service || a.service === S.service) && can(a.perm) && a.when?.() !== false,
    nav() {
        const groups = { Operations: [], Records: [], Medical: [], Department: [] };
        Object.values(Apps).filter(a => a.group && this.allowed(a)).forEach(a => a.id === 'home' ? groups[a.group].unshift(a) : groups[a.group].push(a));
        const nav = $('.side nav');
        if (!nav) return;
        nav.innerHTML = Object.entries(groups).filter(([, l]) => l.length).map(([g, l]) => `<h6>${esc(g)}<span class="count">${l.length}</span></h6>` + l.map(a => {
            const w = this.wins.find(x => x.id === a.id), n = a.badge?.();
            return `<button type="button" data-app="${a.id}" class="${w ? 'open' : ''} ${w && w === this.front && !w.min ? 'on' : ''}"><i class="fa-solid fa-${a.icon}"></i>${esc(a.title)}${n ? `<em class="count hot">${n}</em>` : ''}</button>`;
        }).join('')).join('');
    },
    me() {
        const el = $('.side .me');
        if (!el) return;
        const st = statusOf(S.me.status);
        el.innerHTML = `<div class="row">${avatar(S.me.photo, S.me.name)}<span class="grow"><b class="cut" style="display:block;font-weight:600">${esc(S.me.name)}</b><span class="small sec cut" style="display:block">${esc([S.me.callsign, S.me.grade].filter(Boolean).join(', '))}</span></span></div>
            ${S.me.onDuty ? `<div class="row"><span class="dot ${st.tone}"></span><select class="in grow">${opts(S.cfg.statuses.map(s => [s.id, s.label]), S.me.status)}</select></div>` : ''}
            <div class="row">${btn('duty', S.me.onDuty ? 'Go off duty' : 'Go on duty', S.me.onDuty ? 'right-from-bracket' : 'right-to-bracket', 'sm grow ' + (S.me.onDuty ? '' : 'primary'))}</div>
            ${S.me.onDuty && !Env.remote ? `<div class="row">${btn('backup', 'Backup', 'user-plus', 'sm grow')}${btn('panic', 'Panic', 'triangle-exclamation', 'sm danger grow')}</div>` : ''}`;
        fillPhotos(el);
        const c = S.calls.find(x => x.id === S.me.call), slot = $('[data-callchip]');
        if (slot) { slot.innerHTML = c ? `<button type="button" class="chip teal"><i class="fa-solid fa-location-arrow"></i>On call: ${esc(c.title)}</button>` : ''; if (c) slot.firstChild.onclick = () => this.open('dispatch', { call: c.id }); }
    },
    async meAct(a) {
        if (a === 'duty') { const r = await api('duty:set', { on: !S.me.onDuty }); if (r) { S.me.onDuty = r.onDuty; S.me.status = 'available'; if (!r.onDuty) S.me.call = null; this.me(); this.live('units'); } }
        if (a === 'panic') { if (await api('dispatch:panic')) toast('warning', 'Panic sent', 'Every unit on duty has your position.'); }
        if (a === 'backup') askBackup();
    },
    tick() {
        const c = $('.top .clock');
        if (!c) return;
        const d = new Date();
        c.children[0].textContent = d.toLocaleTimeString('en-GB', { hour: '2-digit', minute: '2-digit' });
        c.children[1].textContent = d.toLocaleDateString('en-US', { weekday: 'short', month: 'short', day: 'numeric' });
        clearTimeout(this.t); this.t = setTimeout(() => this.tick(), 5000);
    },

    toggle(id) {
        const w = this.wins.find(x => x.id === id);
        if (w && w === this.front && !w.min) return this.minimise(w);
        this.open(id);
    },
    open(id, args, rect) {
        const a = Apps[id];
        if (!this.allowed(a)) return toast('warning', null, 'Your rank does not have access to that.');
        let w = this.wins.find(x => x.id === id);
        if (w) { w.min = false; w.el.classList.remove('min'); this.focus(w); if (args) { w.args = args; this.load(w); } return w; }
        w = { id, app: a, s: {}, args: args || {}, el: document.createElement('section') };
        const u = U(), dw = this.desk.clientWidth / u, dh = this.desk.clientHeight / u, n = this.wins.length % 5;
        const r = rect || { x: 26 + n * 26, y: 18 + n * 22, w: Math.min(1290, dw - 60), h: Math.min(760, dh - 40), max: innerWidth < 1100 };
        w.r = { x: Math.max(0, Math.min(r.x, dw - 300)), y: Math.max(0, Math.min(r.y, dh - 120)), w: r.w, h: r.h, max: r.max };
        w.min = !!r.min;
        w.el.className = 'win' + (w.min ? ' min' : '');
        w.el.innerHTML = `<header><span class="sq"></span><h2>${esc(a.title)}</h2><small>${esc(a.sub || '')}</small><div class="ctl"><button type="button" data-w="min" title="Minimise"><i class="fa-solid fa-minus"></i></button><button type="button" data-w="max" title="Maximise"><i class="fa-solid fa-expand"></i></button><button type="button" data-w="close" title="Close window"><i class="fa-solid fa-xmark"></i></button></div></header><div class="body">${loading()}</div><i class="grip"></i>`;
        w.body = $('.body', w.el);
        this.place(w);
        this.desk.appendChild(w.el);
        this.wins.push(w);
        this.wire(w);
        if (!w.min) this.focus(w);
        this.load(w);
        return w;
    },
    place(w) {
        w.el.classList.toggle('max', !!w.r.max);
        for (const [k, v] of [['left', w.r.x], ['top', w.r.y], ['width', w.r.w], ['height', w.r.h]]) w.el.style[k] = `calc(${v.toFixed(1)} * var(--u))`;
    },
    async load(w) { w.s.args = w.args; w.args = {}; await w.app.load(w, w.s.args || {}); },
    focus(w) {
        this.front = w;
        w.el.style.zIndex = ++this.z;
        this.wins.forEach(x => x.el.classList.toggle('front', x === w));
        this.nav(); this.save();
    },
    minimise(w) { w.min = true; w.el.classList.add('min'); const v = this.wins.filter(x => !x.min).sort((a, b) => b.el.style.zIndex - a.el.style.zIndex)[0]; this.front = null; if (v) this.focus(v); else this.nav(); this.save(); },
    close(w) { w.app.leave?.(w); w.el.remove(); this.wins = this.wins.filter(x => x !== w); const v = this.wins.filter(x => !x.min).sort((a, b) => b.el.style.zIndex - a.el.style.zIndex)[0]; this.front = null; if (v) this.focus(v); else this.nav(); this.save(); },
    save() { if (!Env.preview) Prefs.set('wins-' + S.service, [...this.wins].sort((a, b) => a.el.style.zIndex - b.el.style.zIndex).map(w => ({ id: w.id, ...w.r, min: w.min }))); },
    wire(w) {
        const el = w.el;
        el.addEventListener('pointerdown', () => { if (this.front !== w) this.focus(w); }, true);
        $('header', el).addEventListener('dblclick', e => { if (!e.target.closest('.ctl')) { w.r.max = !w.r.max; this.place(w); this.save(); } });
        $('.ctl', el).onclick = e => {
            const k = e.target.closest('button')?.dataset.w;
            if (k === 'min') this.minimise(w); else if (k === 'close') this.close(w); else if (k === 'max') { w.r.max = !w.r.max; this.place(w); this.save(); }
        };
        const track = (e, fn) => {
            e.preventDefault();
            const u = U(), sx = e.clientX, sy = e.clientY, r0 = { ...w.r }, dw = this.desk.clientWidth / u, dh = this.desk.clientHeight / u;
            const move = ev => { fn((ev.clientX - sx) / u, (ev.clientY - sy) / u, r0, dw, dh); this.place(w); };
            const up = () => { removeEventListener('pointermove', move); removeEventListener('pointerup', up); el.classList.remove('drag'); this.save(); };
            el.classList.add('drag');
            addEventListener('pointermove', move); addEventListener('pointerup', up);
        };
        $('header', el).addEventListener('pointerdown', e => { if (!e.target.closest('.ctl') && !w.r.max) track(e, (dx, dy, r, dw, dh) => { w.r.x = Math.max(-r.w + 200, Math.min(dw - 200, r.x + dx)); w.r.y = Math.max(0, Math.min(dh - 50, r.y + dy)); }); });
        $('.grip', el).addEventListener('pointerdown', e => track(e, (dx, dy, r, dw, dh) => { w.r.w = Math.max(640, Math.min(dw - r.x, r.w + dx)); w.r.h = Math.max(380, Math.min(dh - r.y, r.h + dy)); }));
        bind(w, w.body);
    },
    live(event, payload) {
        if (event === 'refresh') { this.wins.forEach(w => w.app.refresh === payload && !w.min && w.app.live?.(w, 'refresh', payload)); return this.nav(); }
        this.wins.forEach(w => w.app.live?.(w, event, payload));
        this.nav();
    }
};

// clicks, typing and changes inside a window or CAD page go to app.on[name] / app.input[name]
function bind(w, root) {
    root.addEventListener('click', e => { const t = e.target.closest('[data-a]'); if (t && root.contains(t) && !t.disabled && t.tagName !== 'SELECT' && t.type !== 'checkbox') (w.app.on?.[t.dataset.a] || Common[t.dataset.a])?.(w, t.dataset.v, t, e); });
    root.addEventListener('change', e => { const t = e.target; if (t.dataset.a) (w.app.on?.[t.dataset.a] || Common[t.dataset.a])?.(w, t.type === 'checkbox' ? t.checked : t.value, t, e); });
    let timer;
    root.addEventListener('input', e => { const k = e.target.dataset.i; if (k && w.app.input?.[k]) { clearTimeout(timer); timer = setTimeout(() => w.app.input[k](w, e.target.value.trim()), 260); } });
    root.addEventListener('keydown', e => { if (e.key === 'Enter' && !e.shiftKey && e.target.dataset.enter) { e.preventDefault(); w.app.on[e.target.dataset.enter](w); } });
}
// redraw a window, or one [data-p] part of it, keeping scroll positions
function draw(w, html, part) {
    const root = part ? $(`[data-p="${part}"]`, w.body) : w.body;
    if (!root) return;
    const pos = $$('[data-s]', root).map(e => [e.dataset.s, e.scrollTop]), own = root.scrollTop;
    root.innerHTML = html;
    pos.forEach(([k, y]) => { const e = $(`[data-s="${k}"]`, root); if (e) e.scrollTop = y; });
    root.scrollTop = own;
    fillPhotos(root);
}
const Common = {
    citizen: (w, id) => id && Shell.open(S.service === 'ems' ? 'patients' : 'citizens', { id }),
    vehicle: (w, plate) => Shell.open('vehicles', { plate }),
    report: (w, id) => Shell.open('reports', { id: +id }),
    warrant: (w, id) => Shell.open('warrants', { id: +id }),
    bolo: (w, id) => Shell.open('bolos', { id: +id }),
    care: (w, id) => Shell.open('care', { id: +id }),
    xray: (w, id) => Shell.open('xray', { id: +id }),
    exhibit: (w, id) => Shell.open('evidence', { id: +id }),
    app: (w, id) => Shell.open(id),
    gps: (w, v) => { const [x, y] = v.split(','); waypoint(x, y); }
};
