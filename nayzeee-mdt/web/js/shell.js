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
    // Sheets sit beside the live map: one ("side"), one over everything ("full") or two next to each other ("split")
    wins: [], front: null, mate: null, mode: 'side',
    show() {
        const t = $('#tablet');
        t.classList.remove('hidden');
        t.innerHTML = `<div class="device"><div class="screen">
            <div class="city"></div>
            <header class="top"><span class="crest"><i class="fa-solid fa-${S.service === 'ems' ? 'star-of-life' : 'shield-halved'}"></i></span><div class="dept"><b>${esc(S.dept.short)}</b><span>${esc(S.dept.label)}</span></div>
                <button type="button" class="ask" data-t="ask"><i class="fa-solid fa-magnifying-glass"></i><span>Search a name, plate, case or command</span><b class="key">Ctrl K</b></button>
                <div class="right"><span class="signal" title="Connected"><i class="fa-solid fa-signal"></i></span><div class="clock"><b></b><span></span></div><button type="button" class="tbtn" data-t="bell" title="Alerts"><i class="fa-solid fa-bell"></i><em class="hidden"></em></button>
                ${Env.remote ? '<button type="button" class="btn sm" data-signout>Sign out</button>' : '<button type="button" class="close-btn" data-close>Close</button>'}</div></header>
            <section class="stage hidden"><i class="edge" title="Drag to resize"></i><header><nav class="stabs"></nav><div class="ctl"><button type="button" data-w="split" title="Two sheets"><i class="fa-solid fa-table-columns"></i></button><button type="button" data-w="full" title="Whole screen"><i class="fa-solid fa-expand"></i></button><button type="button" data-w="map" title="Back to the map"><i class="fa-solid fa-map"></i></button></div></header><div class="panes"></div></section>
            <footer class="console"><div class="mebox"></div><nav class="dock"></nav><div class="acts"></div></footer><div class="lightbar"><i></i><i></i></div><div class="drop"></div></div></div>`;
        $('[data-close]', t)?.addEventListener('click', () => native('close'));
        $('[data-signout]', t)?.addEventListener('click', () => Remote.signOut());
        $('.screen', t).addEventListener('click', e => {
            const k = e.target.closest('[data-t]')?.dataset.t;
            if (k === 'ask') return Palette.open();
            if (k) return this.drop(this.dropped === k ? null : k);
            if (!e.target.closest('.drop')) this.drop(null);
        });
        $('.dock', t).onclick = e => { const b = e.target.closest('[data-app]'); if (b) this.toggle(b.dataset.app); else if (e.target.closest('[data-all]')) Palette.open(); };
        $('.console', t).addEventListener('click', e => { const st = e.target.closest('[data-st]'), a = e.target.closest('[data-a]'); if (st) setStatus(st.dataset.st); else if (a) this.meAct(a.dataset.a); });
        $('.stage header', t).onclick = e => {
            const x = e.target.closest('[data-x]'), b = e.target.closest('[data-tab]'), k = e.target.closest('[data-w]')?.dataset.w;
            if (x) return this.close(this.wins.find(w => w.id === x.dataset.x));
            if (b) { const w = this.wins.find(q => q.id === b.dataset.tab); return w === this.front ? this.toMap() : this.focus(w); }
            if (k === 'map') this.toMap(); else if (k === 'full') this.setMode(this.mode === 'full' ? 'side' : 'full'); else if (k === 'split') this.setMode(this.mode === 'split' ? 'side' : 'split');
        };
        $('.edge', t).addEventListener('pointerdown', e => {
            e.preventDefault(); const u = U(), sx = e.clientX, w0 = Prefs.get('sheetw', 1080);
            const mv = v => { Prefs.all.sheetw = Math.round(Math.max(820, Math.min(1500, w0 + (sx - v.clientX) / u))); this.layout(); }, up = () => { removeEventListener('pointermove', mv); removeEventListener('pointerup', up); Prefs.set('sheetw', Prefs.all.sheetw); };
            addEventListener('pointermove', mv); addEventListener('pointerup', up);
        });
        $('.drop', t).onclick = e => {
            const b = e.target.closest('[data-app]'), act = e.target.closest('[data-a]');
            if (b) this.open(b.dataset.app, b.dataset.call ? { call: +b.dataset.call } : null); else if (act) this.meAct(act.dataset.a); else return;
            this.drop(null);
        };
        this.wins = []; this.front = this.mate = null; this.dropped = null; this.unread = 0; this.mode = Prefs.get('mode', 'side');
        City.mount($('.city', t));
        this.me(); this.tick();
        // the tabs of last time come back, each one loads when it is opened
        Prefs.get('tabs-' + S.service, []).filter(id => this.allowed(Apps[id])).forEach(id => this.make(id));
        this.layout(); this.nav();
    },
    hide() { Palette.close(); this.wins.forEach(w => w.loaded && w.app.leave?.(w)); this.wins = []; this.front = this.mate = null; City.unmount(); $('#tablet').classList.add('hidden'); $('#tablet').textContent = ''; },
    allowed: a => a && (!a.service || a.service === S.service) && can(a.perm) && a.when?.() !== false,

    /* the dock holds the player's own apps, picked in the command bar */
    pins() {
        const d = S.service === 'ems' ? ['patients', 'care', 'hospital', 'triage', 'xray', 'pharmacy', 'chat', 'staff'] : ['citizens', 'vehicles', 'stops', 'reports', 'cases', 'evidence', 'cctv', 'chat'];
        return Prefs.get('dock-' + S.service, d).filter(id => this.allowed(Apps[id]));
    },
    pin(id) {
        const l = this.pins(), i = l.indexOf(id);
        if (i >= 0) l.splice(i, 1); else if (l.length >= 8) return toast('info', null, 'The dock holds eight apps. Unpin one first.'); else l.push(id);
        Prefs.set('dock-' + S.service, l); this.nav();
    },
    nav() {
        const dock = $('.dock'); if (!dock) return;
        const pins = this.pins(), more = this.wins.map(w => w.id).filter(id => !pins.includes(id)).slice(-2);
        dock.innerHTML = [...pins, ...more].map(id => { const a = Apps[id], n = a.badge?.(); return `<button type="button" class="dk ${this.front?.id === id || (this.mode === 'split' && this.mate?.id === id) ? 'on' : ''} ${this.wins.some(w => w.id === id) ? 'open' : ''}" data-app="${id}"><i class="fa-solid fa-${a.icon}"></i><span>${esc(a.title)}</span>${n ? `<em class="count hot">${n}</em>` : ''}</button>`; }).join('') + '<button type="button" class="dk" data-all><i class="fa-solid fa-grip"></i><span>All apps</span></button>';
        $('.stabs').innerHTML = this.wins.map(w => `<span class="stab ${w === this.front ? 'on' : ''} ${this.mode === 'split' && w === this.mate ? 'mate' : ''}"><button type="button" data-tab="${w.id}"><i class="fa-solid fa-${w.app.icon}"></i>${esc(w.app.title)}</button><button type="button" data-x="${w.id}" title="Close sheet"><i class="fa-solid fa-xmark"></i></button></span>`).join('');
        this.light();
    },
    // the strip along the top edge shows your status, and flashes when somebody needs you
    light() {
        const el = $('.lightbar'); if (!el) return;
        const hot = S.calls.some(c => c.panic) || City.pursuits().length > 0;
        el.className = 'lightbar ' + (hot ? 'code3' : S.me.onDuty ? statusOf(S.me.status).tone : '');
    },
    // turns amber when the server stops answering
    signal(ok) { const e = $('.top .signal'); if (e) { e.classList.toggle('bad', !ok); e.title = ok ? 'Connected' : 'The server is not answering'; } },
    note(icon, title, text, call) { this.notes = [{ icon, title, text, call, at: now() }, ...(this.notes || [])].slice(0, 20); this.unread = (this.unread || 0) + 1; this.bell(); if (this.dropped === 'bell') this.drop('bell'); },
    bell() { const e = $('[data-t=bell] em'); if (e) { e.textContent = this.unread; e.classList.toggle('hidden', !this.unread); } },
    drop(kind) {
        const el = $('#tablet .drop'); if (!el) return;
        this.dropped = kind; el.className = 'drop ' + (kind || '');
        $$('.screen [data-t]').forEach(b => b.classList.toggle('on', b.dataset.t === kind));
        if (kind === 'bell') {
            this.unread = 0; this.bell();
            el.innerHTML = `<header><h3 class="h3">Alerts</h3></header><div class="scroll">${(this.notes || []).map(n => `<button type="button" class="item" ${n.call ? `data-app="dispatch" data-call="${n.call}"` : ''}><span class="tile"><i class="fa-solid fa-${n.icon}"></i></span><span class="grow"><b>${esc(n.title)}</b><span class="sub">${esc(n.text || '')}</span></span><time>${ago(n.at)}</time></button>`).join('') || empty('bell-slash', 'Nothing new this shift.')}</div>`;
        } else if (kind === 'user') {
            el.innerHTML = `<div class="row who">${avatar(S.me.photo, S.me.name)}<span class="grow"><b>${esc(S.me.name)}</b><span class="small sec cut" style="display:block">${esc([S.me.callsign, S.me.grade].filter(Boolean).join(', '))}</span></span></div>
                <div class="stackv" style="gap:calc(8*var(--u))">${can('staff.view') ? btn('file', 'My file', 'id-badge', 'sm block') : ''}${btn('settings', 'Settings', 'gear', 'sm block')}${btn('duty', S.me.onDuty ? 'Go off duty' : 'Go on duty', S.me.onDuty ? 'right-from-bracket' : 'right-to-bracket', 'sm block ' + (S.me.onDuty ? '' : 'primary'))}</div>`;
        } else el.textContent = '';
        fillPhotos(el);
    },
    me() {
        const el = $('.mebox');
        if (!el) return;
        el.innerHTML = `<button type="button" class="ubtn" data-t="user">${avatar(S.me.photo, S.me.name)}<span><b class="cut">${esc(S.me.callsign || S.me.name)}</b><span class="small sec cut">${esc(S.me.callsign ? S.me.name.split(' ').pop() : S.me.grade)}</span></span></button>
            ${S.me.onDuty ? `<div class="keys">${S.cfg.statuses.map(s => `<button type="button" class="sk ${s.tone} ${s.id === S.me.status ? 'on' : ''}" data-st="${s.id}"><b>${esc(s.code)}</b><span>${esc(s.label)}</span></button>`).join('')}</div>` : btn('duty', 'Go on duty', 'right-to-bracket', 'primary')}`;
        $('.acts').innerHTML = !S.me.onDuty || Env.remote ? '' : `${can('stops.use') ? '<button type="button" class="ak" data-a="stop"><i class="fa-solid fa-car-side"></i><span>Stop</span></button>' : ''}<button type="button" class="ak" data-a="backup"><i class="fa-solid fa-user-plus"></i><span>Backup</span></button><button type="button" class="ak panic" data-a="panic"><i class="fa-solid fa-triangle-exclamation"></i><span>Panic</span></button>`;
        fillPhotos(el); this.nav();
        if (this.dropped === 'user') this.drop('user');
    },
    async meAct(a) {
        if (a === 'duty') { const r = await api('duty:set', { on: !S.me.onDuty }); if (r) { S.me.onDuty = r.onDuty; S.me.status = 'available'; if (!r.onDuty) S.me.call = null; this.me(); Cad.me(); this.live('units'); } }
        if (a === 'panic') { if (await api('dispatch:panic')) toast('warning', 'Panic sent', 'Every unit on duty has your position.'); }
        if (a === 'backup') askBackup();
        if (a === 'stop') { const p = await native('plate'); this.open('stops', { plate: typeof p === 'string' ? p : '' }); }
        if (a === 'file') this.open('staff', { id: S.me.id });
        if (a === 'settings') this.open('settings');
    },
    tick() {
        const c = $('.top .clock');
        if (!c) return;
        const d = new Date();
        c.children[0].textContent = d.toLocaleTimeString('en-GB', { hour: '2-digit', minute: '2-digit' });
        c.children[1].textContent = d.toLocaleDateString('en-US', { weekday: 'short', month: 'short', day: 'numeric' });
        clearTimeout(this.t); this.t = setTimeout(() => this.tick(), 5000);
    },

    toggle(id) { const w = this.wins.find(x => x.id === id); w && w === this.front ? this.toMap() : this.open(id); },
    make(id) {
        const a = Apps[id], w = { id, app: a, s: {}, args: {}, min: true, loaded: false, el: document.createElement('section') };
        w.el.className = 'win min'; w.el.innerHTML = `<div class="body">${loading()}</div>`; w.body = $('.body', w.el);
        $('.panes').appendChild(w.el); this.wins.push(w);
        w.el.addEventListener('pointerdown', () => { if (this.front !== w && this.mode === 'split') { this.mate = this.front; this.front = w; this.layout(); this.nav(); } }, true);
        bind(w, w.body);
        return w;
    },
    open(id, args) {
        if (id === 'home' || id === 'dispatch') { if (Cad.w) Cad.go('home').then(() => City.select(args?.call)); else { this.toMap(); City.select(args?.call); } return; }
        const a = Apps[id];
        if (!this.allowed(a)) return toast('warning', null, 'Your rank does not have access to that.');
        if (Cad.w) return Cad.openApp(id, args);
        let w = this.wins.find(x => x.id === id);
        if (!w) { if (this.wins.length >= 8) this.close(this.wins.find(x => x !== this.front && x !== this.mate)); w = this.make(id); }
        w.args = args || {};
        const fresh = !w.loaded;
        this.focus(w, true);
        if (fresh || args) this.load(w);
        return w;
    },
    async load(w) { w.loaded = true; w.stale = false; const a = w.args || {}; w.args = {}; await w.app.load(w, a); this.nav(); },
    focus(w, quiet) {
        if (!w) return;
        if (this.front && this.front !== w) this.mate = this.front;
        this.front = w;
        this.layout(); this.nav(); this.save(); City.follow(w);
        if (!quiet && !w.loaded) this.load(w);
        else if (w.stale) { w.stale = false; w.app.live?.(w, 'refresh', w.app.refresh); }
    },
    toMap() { this.front = null; this.layout(); this.nav(); City.follow(null); },
    setMode(m) {
        if (m === 'split') { this.mate = this.mate && this.wins.includes(this.mate) && this.mate !== this.front ? this.mate : this.wins.find(w => w !== this.front); if (!this.mate) return toast('info', null, 'Open a second app first.'); if (!this.mate.loaded) this.load(this.mate); }
        this.mode = m; Prefs.set('mode', m === 'split' ? 'side' : m); this.layout(); this.nav();
    },
    layout() {
        const st = $('.stage'); if (!st) return;
        const on = !!this.front; if (this.mode === 'split' && (!this.mate || this.mate === this.front)) this.mode = 'side';
        this.wins.forEach(w => { w.min = !on || (w !== this.front && !(this.mode === 'split' && w === this.mate)); w.el.className = 'win' + (w.min ? ' min' : '') + (w === this.front ? ' front' : ''); });
        const sw = Prefs.get('sheetw', 1080);
        st.className = 'stage at-' + this.mode + (on ? '' : ' hidden'); st.style.setProperty('--sw', sw);
        $$('[data-w=split], [data-w=full]', st).forEach(b => b.classList.toggle('on', b.dataset.w === this.mode));
        $('#tablet .screen').classList.toggle('sheet', on);
        City.pad(on && this.mode === 'side' ? sw + 24 : 384);
    },
    close(w) {
        if (!w) return;
        if (w.loaded) w.app.leave?.(w);
        w.el.remove(); this.wins = this.wins.filter(x => x !== w); if (this.mate === w) this.mate = null;
        if (this.front === w) { this.front = this.mate; this.mate = null; City.follow(this.front); if (this.front && !this.front.loaded) this.load(this.front); }
        this.layout(); this.nav(); this.save();
    },
    save() { Prefs.set('tabs-' + S.service, this.wins.map(w => w.id)); },
    live(event, payload) {
        if (event === 'call:new') this.note(payload.panic ? 'triangle-exclamation' : 'tower-broadcast', payload.title, payload.street || payload.message, payload.id);
        if (event === 'alpr:hit') this.note('camera', 'ALPR hit ' + payload.plate, payload.reason);
        if (event === 'bolo:new') this.note('car-on', 'New BOLO', payload.title);
        if (event === 'bulletin') this.note('bullhorn', payload.title, 'Bulletin by ' + payload.by);
        if (event === 'chat' && payload.author_id !== S.me.id && this.front?.id !== 'chat') this.note('comments', payload.author + (payload.channel && payload.channel !== 'main' ? ', ' + payload.channelLabel : ''), payload.body || 'Shared something in the chat');
        City.live(event, payload);
        this.wins.forEach(w => {
            if (!w.loaded) return;
            if (event !== 'refresh') return w.app.live?.(w, event, payload);
            if (w.app.refresh !== payload) return;
            if (w.min) w.stale = true; else w.app.live?.(w, 'refresh', payload);
        });
        this.nav();
    }
};

/* One box for everything: people, plates, records, apps, radio codes and orders like "10-6" or "backup" */
const Palette = {
    KIND: { person: ['Person', id => Common.citizen(null, id)], vehicle: ['Vehicle', id => Shell.open('vehicles', { plate: id })], report: ['Report', id => Shell.open('reports', { id })], weapon: ['Firearm', serial => Shell.open('weapons', { serial })], case: ['Case', id => Shell.open('cases', { id })], warrant: ['Warrant', id => Shell.open('warrants', { id })], bolo: ['BOLO', id => Shell.open('bolos', { id })], evidence: ['Evidence', id => Shell.open('evidence', { id })], care: ['Care report', id => Shell.open('care', { id })], staff: ['Colleague', id => Shell.open('staff', { id })] },
    orders() {
        const o = [], add = (perm, icon, title, words, run) => can(perm) && o.push({ icon, title, words, tag: 'Order', run });
        if (S.me.onDuty) S.cfg.statuses.forEach(s => add('dispatch.view', 'signal', 'Status ' + s.label, s.code + ' status', () => setStatus(s.id)));
        add(null, 'power-off', S.me.onDuty ? 'Go off duty' : 'Go on duty', 'duty clock shift', () => Shell.meAct('duty'));
        if (!Env.remote) { add('dispatch.view', 'user-plus', 'Request backup', 'help units', () => askBackup()); add('dispatch.view', 'triangle-exclamation', 'Panic', '10-99', () => Shell.meAct('panic')); add('stops.use', 'car-side', 'Traffic stop', '10-11 pull over', () => Shell.meAct('stop')); add('pursuit.start', 'gauge-high', 'Start a pursuit', '10-80 chase', () => newPursuit()); }
        add('dispatch.create', 'plus', 'New call', 'dispatch', () => City.place('call')); add('map.draw', 'draw-polygon', 'Draw a zone', 'perimeter roadblock staging map', () => City.place('zone'));
        if (S.service === 'police') { add('reports.create', 'file-pen', 'New report', 'write', () => newReport()); add('fine.issue', 'receipt', 'Issue a fine', 'ticket', () => justice('fine')); add('jail.issue', 'lock', 'Send to jail', 'arrest', () => justice('jail')); add('warrants.create', 'gavel', 'New warrant', '', () => newWarrant()); add('bolos.create', 'car-on', 'New BOLO', '', () => newBolo()); add('cases.edit', 'diagram-project', 'New case board', 'investigation', () => newCase()); }
        else { add('care.create', 'file-medical', 'New care report', 'write', () => newCare()); add('xray.create', 'x-ray', 'Order X-ray', '', () => newXray()); }
        return o;
    },
    apps: () => Object.values(Apps).filter(a => a.group && Shell.allowed(a)),
    open(q = '') {
        this.close();
        const el = this.el = document.createElement('div');
        el.className = 'palette';
        el.innerHTML = `<div class="pbox"><div class="pin1"><i class="fa-solid fa-magnifying-glass"></i><input placeholder="Search a name, plate, case or command" maxlength="60" spellcheck="false" value="${esc(q)}"><b class="key">Esc</b></div><div class="plist scroll"></div></div>`;
        host().appendChild(el);
        const i = this.i = $('input', el);
        i.oninput = () => this.type(i.value.trim());
        el.onkeydown = e => { const n = this.rows?.length || 0; if (e.key === 'ArrowDown' || e.key === 'ArrowUp') { e.preventDefault(); if (n) { this.at = (this.at + (e.key === 'ArrowDown' ? 1 : n - 1)) % n; this.mark(); } } if (e.key === 'Enter' && n) { e.preventDefault(); this.go(this.rows[this.at]); } };
        el.onclick = e => {
            const p = e.target.closest('[data-pin]'), a = e.target.closest('[data-app]'), r = e.target.closest('[data-row]');
            if (p) { Shell.pin(p.dataset.pin); return this.type(''); }
            if (a) { this.close(); return Shell.open(a.dataset.app); }
            if (r) return this.go(this.rows[+r.dataset.row]);
            if (e.target === el) this.close();
        };
        this.type(q); i.focus(); setTimeout(() => this.el && i.focus(), 10);
    },
    close() { clearTimeout(this.t); this.el?.remove(); this.el = null; },
    go(r) { this.close(); if (!r) return; if (r.kind) { const k = 'recent-' + S.service; Prefs.set(k, [{ kind: r.kind, id: r.id, title: r.title, sub: r.sub, icon: r.icon }, ...Prefs.get(k, []).filter(x => x.kind !== r.kind || x.id !== r.id)].slice(0, 6)); this.KIND[r.kind][1](r.id); } else r.run?.(); },
    row: (r, i) => `<button type="button" class="prow" data-row="${i}"><span class="tile"><i class="fa-solid fa-${r.icon}"></i></span><span class="grow"><b>${esc(r.title)}</b>${r.sub ? `<span class="sub">${esc(r.sub)}</span>` : ''}</span><span class="small muted">${esc(r.tag || Palette.KIND[r.kind]?.[0] || '')}</span></button>`,
    mark() { $$('.prow', this.el).forEach((b, i) => { b.classList.toggle('on', i === this.at); if (i === this.at) b.scrollIntoView({ block: 'nearest' }); }); },
    paint(rows, extra = '') { this.rows = rows; this.at = 0; $('.plist', this.el).innerHTML = rows.map(this.row).join('') + extra || empty('magnifying-glass', 'Nothing found.'); this.mark(); },
    type(q) {
        clearTimeout(this.t);
        if (!q) {
            const pins = Shell.pins(), g = {};
            this.apps().forEach(a => (g[a.group] = g[a.group] || []).push(a));
            return this.paint(Prefs.get('recent-' + S.service, []), `<div class="pgrid">${Object.entries(g).map(([n, l]) => `<div><span class="lab">${n}</span><div class="papps">${l.map(a => `<div class="papp"><button type="button" data-app="${a.id}"><i class="fa-solid fa-${a.icon}"></i><span>${esc(a.title)}</span></button>${Cad.w ? '' : `<button type="button" class="pinb ${pins.includes(a.id) ? 'on' : ''}" data-pin="${a.id}" title="${pins.includes(a.id) ? 'Take out of the dock' : 'Put in the dock'}"><i class="fa-solid fa-thumbtack"></i></button>`}</div>`).join('')}</div></div>`).join('')}</div>`);
        }
        const w = q.toLowerCase(), hit = t => t.toLowerCase().includes(w);
        const near = [...this.orders().filter(o => hit(o.title + ' ' + o.words)), ...this.apps().filter(a => hit(a.title + ' ' + (a.sub || ''))).map(a => ({ icon: a.icon, title: a.title, sub: a.sub, tag: 'App', run: () => Shell.open(a.id) }))].slice(0, 7);
        const codes = arr(S.cfg.codes).filter(c => hit(c.join(' '))).slice(0, 3).map(c => ({ icon: 'list-ol', title: c[0], sub: c[1], tag: 'Radio code', run: () => Shell.open('codes') }));
        this.paint([...near, ...codes]);
        if (q.length > 1) this.t = setTimeout(async () => { const r = arr(await api('search:all', { q }, true)); if (this.el && this.i.value.trim() === q) this.paint([...r, ...near, ...codes]); }, 200);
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
    weapon: (w, serial) => Shell.open('weapons', { serial }),
    app: (w, id) => Shell.open(id),
    gps: (w, v) => { const [x, y] = v.split(','); waypoint(x, y); }
};
