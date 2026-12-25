// Tablet: top bar, desktop icons, taskbar and the window manager.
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
            <div class="top"><span class="crest"><i class="fa-solid fa-${S.service === 'ems' ? 'star-of-life' : 'shield-halved'}"></i></span><div class="dept"><b>${esc(S.dept.short)} <em>MDT</em></b><span>${esc(S.dept.label)}</span></div>
                <button type="button" class="tbtn" data-t="grid" title="All apps"><i class="fa-solid fa-grip"></i></button>
                <div class="clock"><b></b><span></span></div>
                <div class="right"><span data-callchip></span><span class="signal" title="Connected"><i class="fa-solid fa-signal"></i></span><button type="button" class="tbtn" data-t="bell" title="Alerts"><i class="fa-solid fa-bell"></i><em class="hidden"></em></button><button type="button" class="ubtn" data-t="user"></button>
                ${Env.remote ? '<button type="button" class="btn sm" data-signout>Sign out</button>' : '<button type="button" class="close-btn" data-close>Close</button>'}</div></div>
            <div class="wall"></div><main class="desk"></main><nav class="icons"></nav>
            <div class="bar"><button type="button" class="tbtn" data-t="desktop" title="Show desktop"><i class="fa-solid fa-display"></i></button><div class="tasks"></div></div><div class="drop"></div></div></div>`;
        $('[data-close]', t)?.addEventListener('click', () => native('close'));
        $('[data-signout]', t)?.addEventListener('click', () => Remote.signOut());
        $('.screen', t).addEventListener('click', e => {
            const k = e.target.closest('[data-t]')?.dataset.t;
            if (k === 'desktop') return this.desktop();
            if (k) return this.drop(this.dropped === k ? null : k);
            if (!e.target.closest('.drop')) this.drop(null);
        });
        $('.icons', t).onclick = e => { const b = e.target.closest('[data-app]'); if (b) this.open(b.dataset.app); };
        $('.tasks', t).onclick = e => { const b = e.target.closest('[data-app]'); if (b) this.toggle(b.dataset.app); };
        $('.drop', t).onclick = e => {
            const pin = e.target.closest('[data-pin]'), b = e.target.closest('[data-app]'), st = e.target.closest('[data-st]'), act = e.target.closest('[data-a]');
            if (pin) { e.stopPropagation(); return this.pin(pin.dataset.pin); }
            if (b) this.open(b.dataset.app, b.dataset.call ? { call: +b.dataset.call } : null); else if (st) setStatus(st.dataset.st); else if (act) this.meAct(act.dataset.a); else return;
            this.drop(null);
        };
        this.desk = $('.desk', t);
        this.wins = []; this.dropped = null; this.unread = 0;
        this.nav(); this.me(); this.tick();
        const last = Prefs.get('desk-' + S.service, []).filter(w => this.allowed(Apps[w.id]));
        if (last.length) last.forEach(w => this.open(w.id, null, w)); else this.open('home');
    },
    hide() { this.save(); this.wins.forEach(w => w.app.leave?.(w)); this.wins = []; $('#tablet').classList.add('hidden'); $('#tablet').textContent = ''; },
    allowed: a => a && (!a.service || a.service === S.service) && can(a.perm) && a.when?.() !== false,

    /* desktop icons are the player's own pins, changed in the app grid */
    pins() {
        const d = S.service === 'ems' ? ['dispatch', 'chat', 'patients', 'care', 'hospital', 'xray', 'radio', 'staff'] : ['dispatch', 'chat', 'citizens', 'reports', 'evidence', 'charges', 'codes', 'staff'];
        return Prefs.get('pins-' + S.service, d).filter(id => this.allowed(Apps[id]));
    },
    pin(id) {
        const l = this.pins(), i = l.indexOf(id);
        if (i >= 0) l.splice(i, 1); else if (l.length >= 9) return toast('info', null, 'The desktop holds nine apps. Unpin one first.'); else l.push(id);
        Prefs.set('pins-' + S.service, l); this.nav(); this.drop('grid');
    },
    face: (a, n) => `<span class="face"><i class="fa-solid fa-${a.icon}"></i>${n ? `<em class="count hot">${n}</em>` : ''}</span><b>${esc(a.title)}</b>`,
    nav() {
        const icons = $('.icons'), tasks = $('.tasks');
        if (!icons) return;
        icons.innerHTML = this.pins().map(id => `<button type="button" class="ico" data-app="${id}">${this.face(Apps[id], Apps[id].badge?.())}</button>`).join('');
        tasks.innerHTML = this.wins.map(w => `<button type="button" class="task ${w === this.front && !w.min ? 'on' : ''}" data-app="${w.id}"><i class="fa-solid fa-${w.app.icon}"></i>${esc(w.app.title)}</button>`).join('');
        $('.wall').innerHTML = `<span class="lab">${esc(S.dept.label)}</span><h1>${greet()}</h1><div class="row">${chip(S.me.onDuty ? 'On duty' : 'Off duty', S.me.onDuty ? 'teal' : '')}</div><div class="nums"><div><b>${S.calls.length}</b><span>Active calls</span></div><div><b>${S.units.length}</b><span>On duty</span></div></div>`;
    },
    desktop() {
        const shown = this.wins.filter(w => !w.min);
        if (shown.length) { this.away = shown.map(w => w.id); shown.forEach(w => { w.min = true; w.el.classList.add('min'); }); this.front = null; this.nav(); this.save(); }
        else { const back = this.wins.filter(w => (this.away || []).includes(w.id)); back.forEach(w => { w.min = false; w.el.classList.remove('min'); }); if (back.length) this.focus(back[back.length - 1]); }
    },
    note(icon, title, text, call) { this.notes = [{ icon, title, text, call, at: now() }, ...(this.notes || [])].slice(0, 20); this.unread = (this.unread || 0) + 1; this.bell(); if (this.dropped === 'bell') this.drop('bell'); },
    // turns amber when the server stops answering
    signal(ok) { const e = $('.top .signal'); if (e) { e.classList.toggle('bad', !ok); e.title = ok ? 'Connected' : 'The server is not answering'; } },
    bell() { const e = $('[data-t=bell] em'); if (e) { e.textContent = this.unread; e.classList.toggle('hidden', !this.unread); } },
    drop(kind) {
        const el = $('.drop'); if (!el) return;
        this.dropped = kind; el.className = 'drop ' + (kind || '');
        $$('.top [data-t]').forEach(b => b.classList.toggle('on', b.dataset.t === kind));
        if (kind === 'grid') {
            const pins = this.pins(), groups = { Operations: [], Records: [], Medical: [], Department: [] };
            Object.values(Apps).filter(a => a.group && this.allowed(a)).forEach(a => a.id === 'home' ? groups[a.group].unshift(a) : groups[a.group].push(a));
            el.innerHTML = Object.entries(groups).filter(([, l]) => l.length).map(([g, l]) => `<div class="set"><span class="lab">${g}</span><div class="apps">${l.map(a => `<div class="cell"><button type="button" class="ico" data-app="${a.id}">${this.face(a, a.badge?.())}</button><button type="button" class="pinb ${pins.includes(a.id) ? 'on' : ''}" data-pin="${a.id}" title="${pins.includes(a.id) ? 'Take off the desktop' : 'Put on the desktop'}"><i class="fa-solid fa-thumbtack"></i></button></div>`).join('')}</div></div>`).join('');
        } else if (kind === 'bell') {
            this.unread = 0; this.bell();
            el.innerHTML = `<header><h3 class="h3">Alerts</h3></header><div class="scroll">${(this.notes || []).map(n => `<button type="button" class="item" ${n.call ? `data-app="dispatch" data-call="${n.call}"` : ''}><span class="tile"><i class="fa-solid fa-${n.icon}"></i></span><span class="grow"><b>${esc(n.title)}</b><span class="sub">${esc(n.text || '')}</span></span><time>${ago(n.at)}</time></button>`).join('') || empty('bell-slash', 'Nothing new this shift.')}</div>`;
        } else if (kind === 'user') {
            el.innerHTML = `<div class="row who">${avatar(S.me.photo, S.me.name)}<span class="grow"><b>${esc(S.me.name)}</b><span class="small sec cut" style="display:block">${esc([S.me.callsign, S.me.grade].filter(Boolean).join(', '))}</span></span></div>
                ${S.me.onDuty ? `<div class="sts">${S.cfg.statuses.map(s => `<button type="button" class="${s.id === S.me.status ? 'on' : ''}" data-st="${s.id}"><span class="dot ${s.tone}"></span>${esc(s.label)}<span class="muted small">${esc(s.code)}</span></button>`).join('')}</div>${Env.remote ? '' : `<div class="row">${btn('backup', 'Backup', 'user-plus', 'sm grow')}${btn('panic', 'Panic', 'triangle-exclamation', 'sm danger grow')}</div>`}` : ''}
                <div class="row">${btn('duty', S.me.onDuty ? 'Go off duty' : 'Go on duty', S.me.onDuty ? 'right-from-bracket' : 'right-to-bracket', 'sm grow ' + (S.me.onDuty ? '' : 'primary'))}<button type="button" class="btn sm icon" data-app="settings" title="Settings"><i class="fa-solid fa-gear"></i></button></div>`;
        } else el.textContent = '';
        fillPhotos(el);
    },
    me() {
        const el = $('.top .ubtn');
        if (!el) return;
        const st = statusOf(S.me.status);
        el.innerHTML = `${avatar(S.me.photo, S.me.name, 'sm')}<span><b>${esc(S.me.name)}</b><span class="small sec"><span class="dot ${S.me.onDuty ? st.tone : ''}"></span>${S.me.onDuty ? esc(st.label) : 'Off duty'}</span></span><i class="fa-solid fa-chevron-down"></i>`;
        fillPhotos(el); this.nav();
        const c = S.calls.find(x => x.id === S.me.call), slot = $('[data-callchip]');
        if (slot) { slot.innerHTML = c ? `<button type="button" class="chip teal"><i class="fa-solid fa-location-arrow"></i><span class="cut">${esc(c.title)}</span></button>` : ''; if (c) slot.firstChild.onclick = () => this.open('dispatch', { call: c.id }); }
        if (this.dropped === 'user') this.drop('user');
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
        const r = rect || { x: Math.max(0, dw - 1350 - n * 24), y: 12 + n * 20, w: Math.min(1340, dw - 20), h: Math.min(770, dh - 24 - n * 20), max: innerWidth < 1100 };
        w.r = { x: Math.max(0, Math.min(r.x, dw - 300)), y: Math.max(0, Math.min(r.y, dh - 120)), w: r.w, h: r.h, max: r.max };
        w.min = !!r.min;
        w.el.className = 'win' + (w.min ? ' min' : '');
        w.el.innerHTML = `<header><i class="fa-solid fa-${a.icon} wi"></i><h2>${esc(a.title)}</h2><small>${esc(a.sub || '')}</small><div class="ctl"><button type="button" data-w="min" title="Minimise"><i class="fa-solid fa-minus"></i></button><button type="button" data-w="max" title="Maximise"><i class="fa-solid fa-expand"></i></button><button type="button" data-w="close" title="Close window"><i class="fa-solid fa-xmark"></i></button></div></header><div class="body">${loading()}</div><i class="grip"></i>`;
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
    async load(w) { w.s.args = w.args; w.args = {}; await w.app.load(w, w.s.args || {}); this.nav(); },
    focus(w) {
        this.front = w;
        w.el.style.zIndex = ++this.z;
        this.wins.forEach(x => x.el.classList.toggle('front', x === w));
        this.nav(); this.save();
    },
    minimise(w) { w.min = true; w.el.classList.add('min'); const v = this.wins.filter(x => !x.min).sort((a, b) => b.el.style.zIndex - a.el.style.zIndex)[0]; this.front = null; if (v) this.focus(v); else this.nav(); this.save(); },
    close(w) { w.app.leave?.(w); w.el.remove(); this.wins = this.wins.filter(x => x !== w); const v = this.wins.filter(x => !x.min).sort((a, b) => b.el.style.zIndex - a.el.style.zIndex)[0]; this.front = null; if (v) this.focus(v); else this.nav(); this.save(); },
    save() { if (!Env.preview) Prefs.set('desk-' + S.service, [...this.wins].sort((a, b) => a.el.style.zIndex - b.el.style.zIndex).map(w => ({ id: w.id, ...w.r, min: w.min }))); },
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
            const up = () => {
                removeEventListener('pointermove', move); removeEventListener('pointerup', up); el.classList.remove('drag');
                // dropped past the edge: shrink to fit, so the resize corner stays in reach
                w.r.w = Math.max(640, Math.min(w.r.w, dw - w.r.x)); w.r.h = Math.max(380, Math.min(w.r.h, dh - w.r.y));
                this.place(w); this.save();
            };
            el.classList.add('drag');
            addEventListener('pointermove', move); addEventListener('pointerup', up);
        };
        $('header', el).addEventListener('pointerdown', e => { if (!e.target.closest('.ctl') && !w.r.max) track(e, (dx, dy, r, dw, dh) => { w.r.x = Math.max(-r.w + 200, Math.min(dw - 200, r.x + dx)); w.r.y = Math.max(0, Math.min(dh - 50, r.y + dy)); }); });
        $('.grip', el).addEventListener('pointerdown', e => track(e, (dx, dy, r, dw, dh) => { w.r.w = Math.max(640, Math.min(dw - r.x, r.w + dx)); w.r.h = Math.max(380, Math.min(dh - r.y, r.h + dy)); }));
        bind(w, w.body);
    },
    live(event, payload) {
        if (event === 'call:new') this.note(payload.panic ? 'triangle-exclamation' : 'tower-broadcast', payload.title, payload.street || payload.message, payload.id);
        if (event === 'alpr:hit') this.note('camera', 'ALPR hit ' + payload.plate, payload.reason);
        if (event === 'bolo:new') this.note('car-on', 'New BOLO', payload.title);
        if (event === 'chat' && payload.author_id !== S.me.id && this.front?.id !== 'chat') this.note('comments', payload.author + (payload.channel && payload.channel !== 'main' ? ', ' + payload.channelLabel : ''), payload.body || 'Shared something in the chat');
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
    const pos = $$('[data-s]', root).map(e => [e.dataset.s, e.scrollTop]), own = root.scrollTop, side = root.scrollLeft;
    root.innerHTML = html;
    pos.forEach(([k, y]) => { const e = $(`[data-s="${k}"]`, root); if (e) e.scrollTop = y; });
    root.scrollTop = own; root.scrollLeft = side;
    fillPhotos(root);
    if (part === 'list' && $('.split.open', w.body)) crumbs(w);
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
