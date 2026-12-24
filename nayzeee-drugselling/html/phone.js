// The burner phone's system: lock screen, home, status bar, quick panel, notifications, app switcher, calls and dialogs.
// The apps live in phone-apps.js and register themselves in Phone.apps.
(() => {
    const S = { open: false, evidence: false, locked: false, contacts: [], info: {}, data: null, stack: [], recent: [], notes: [], call: null, sheet: null, torch: false, heat: 0, heatMax: 100, dirty: null, number: '', sim: '', world: {}, levels: true, calls: true };
    const APPS = {};
    const DEFAULTS = { wall: 0, size: 100, bright: 100, sound: true, dnd: false, air: false, h24: false, lock: true, best: 0, best2: 0 };

    /* ---------- helpers ---------- */
    const money = (n) => '$' + Math.floor(Number(n) || 0).toLocaleString('en-US');
    const fa = (i) => `<i class="fa-solid fa-${i}"></i>`;
    const go = (act, ...args) => ` data-p="${act}" data-a="${esc(JSON.stringify(args))}"`;
    const map = (o) => (o && !Array.isArray(o) ? o : {});               // an empty Lua table arrives as []
    const list = (o) => (Array.isArray(o) ? o : []);
    const fmt = (n) => { n = String(n || ''); return n.length > 6 ? `(${n.slice(0, 3)}) ${n.slice(3, 6)}-${n.slice(6)}` : n.length > 3 ? `(${n.slice(0, 3)}) ${n.slice(3)}` : n; };
    const time = (t) => (t ? new Date(t * 1000) : new Date()).toLocaleTimeString('en-US', { hour: 'numeric', minute: '2-digit', hour12: !S.data.settings.h24 });
    const day = (t) => { const d = new Date(t * 1000), n = new Date(); return d.toDateString() === n.toDateString() ? time(t) : d.toLocaleDateString('en-US', { month: 'short', day: 'numeric' }); };
    const mmss = (s) => { s = Math.max(0, Math.floor(s)); return s >= 3600 ? `${Math.floor(s / 3600)}:${String(Math.floor((s % 3600) / 60)).padStart(2, '0')}:${String(s % 60).padStart(2, '0')}` : `${Math.floor(s / 60)}:${String(s % 60).padStart(2, '0')}`; };
    const nameOf = (num) => S.data.names[num] || fmt(num);
    const contact = (id) => S.contacts.find((c) => c.id === id);
    const labelOf = (c) => (c.player ? nameOf(c.sim) : c.label);
    const face = (c, cls = '') => `<div class="ph-avatar ${cls}${c.offline ? ' dark' : ''}">${c.player && !S.data.names[c.sim] ? fa('user') : esc(initials(labelOf(c)))}</div>`;
    const empty = (icon, t) => `<div class="ph-empty">${fa(icon)}${esc(t)}</div>`;
    const preview = (b) => (String(b || '').startsWith('geo:') ? 'Shared a location' : b);
    const call = (fn, ...args) => post('phoneCall', { fn, args }).then((r) => r || { ok: false });
    const cur = () => S.stack[S.stack.length - 1];
    const save = (key) => { if (!S.evidence) call('save', key, S.data[key]); };

    /* ---------- screens ---------- */
    function views() {
        $('phLock').classList.toggle('hidden', !S.locked);
        $('phHome').classList.toggle('hidden', S.locked || S.stack.length > 0);
        $('phApp').classList.toggle('hidden', S.locked || !S.stack.length);
        $('phNav').classList.toggle('hidden', S.locked);
        $('phScreen').classList.toggle('in-app', !S.locked && S.stack.length > 0);
    }
    function status() {
        const s = S.data.settings;
        $('phClock').textContent = time();
        $('phIcons').innerHTML = [s.dnd && 'moon', !s.sound && 'volume-xmark', S.torch && 'lightbulb', s.air ? 'plane' : 'signal', 'battery-three-quarters'].filter(Boolean).map(fa).join('');
        const talking = S.call && S.call.state === 'talking' && S.call.min;
        $('phPill').classList.toggle('hidden', !talking);
        if (talking) $('phPill').innerHTML = `${fa('phone')} ${mmss((Date.now() - S.call.from) / 1000)}`;
        $('phWall').className = 'ph-wall w' + s.wall;
        $('phDim').style.opacity = ((100 - s.bright) / 100) * 0.85;
        $('phApp').style.setProperty('--u', `calc(min(calc(100vw / 1920), calc(100vh / 1080)) * ${s.size / 100})`);
    }
    const unread = () => S.contacts.reduce((a, c) => a + (c.unread || 0), 0);
    const dateLine = () => new Date().toLocaleDateString('en-US', { weekday: 'long', month: 'long', day: 'numeric' });
    const WX = { Rain: 'cloud-rain', Storm: 'cloud-bolt', Snow: 'snowflake', 'Light snow': 'snowflake', Blizzard: 'snowflake', Fog: 'smog', Smog: 'smog', Cloudy: 'cloud', Overcast: 'cloud', Clearing: 'cloud-sun', Sunny: 'sun' };
    const wx = () => { const w = S.world, night = w.hour != null && (w.hour < 6 || w.hour > 20); return (night && ['Clear', 'Sunny', 'Dark'].includes(w.weather)) ? 'moon' : WX[w.weather] || 'sun'; };
    const icon = (id) => { const a = APPS[id], b = a.badge ? a.badge() : 0; return `<button class="ph-ico"${go('open', id)}><span class="ph-tile ${a.color}">${fa(a.icon)}${b ? `<b>${b > 99 ? '99+' : b}</b>` : ''}</span><em>${esc(a.name)}</em></button>`; };
    function home() {
        const ids = Object.keys(APPS).filter((id) => (!S.evidence || APPS[id].evidence) && (id !== 'levels' || S.levels)), dock = S.evidence ? [] : ['phone', 'messages', 'maps', 'wallet'];
        const pct = Math.min(100, (S.heat / S.heatMax) * 100);
        $('phHome').innerHTML = `${S.evidence ? `<div class="ph-ev">${fa('box-archive')}<b>Seized phone</b><span>Texts, contacts and notes can be read. Nothing can be changed.</span></div>` : `<div class="ph-widget big"><div><b>${time()}</b><span>${dateLine()}</span></div><div class="r">${fa(wx())}<span>${esc(S.world.weather || '')}</span><small>${esc(S.world.area || '')}</small></div></div>
            <div class="ph-w2"><button class="ph-widget"${go('open', 'levels')}><span>Heat</span><b class="${pct >= 60 ? 'hot' : ''}">${Math.round(S.heat)}<small> / ${S.heatMax}</small></b><i class="ph-prog"><i class="${pct >= 60 ? 'hot' : ''}" style="width:${pct}%"></i></i></button><button class="ph-widget"${go('open', 'wallet')}><span>Dirty money</span><b>${money(S.dirty)}</b><small>Open Wallet</small></button></div>`}
            <div class="ph-grid">${ids.filter((id) => !dock.includes(id)).map(icon).join('')}</div>${dock.length ? `<div class="ph-dock">${dock.map(icon).join('')}</div>` : ''}`;
    }
    function lock() {
        $('phLock').innerHTML = `<div class="ph-lk">${fa('lock')}<b>${time().replace(/ [AP]M/, '')}</b><span>${dateLine()}</span></div><div class="ph-ln">${S.notes.slice(0, 4).map(noteRow).join('')}</div><div class="ph-up">${fa('angles-up')}<span>Tap to unlock</span></div>`;
    }
    const noteRow = (n) => `<button class="ph-note"${go('note', n.id)}><span class="ph-tile ${n.color || 'teal'}">${fa(n.icon)}</span><div><b>${esc(n.title)}</b><p>${esc(n.body)}</p></div><time>${day(n.at)}</time></button>`;

    async function app(fresh) {
        const c = cur();
        if (!c) { home(); return views(); }
        const a = APPS[c.app], box = $('phApp');
        if (fresh) box.innerHTML = '';
        views();
        const title = typeof a.title === 'function' ? a.title(c.args) : a.title || a.name;
        if (!box.firstChild) box.innerHTML = `${a.bare && a.bare(c.args) ? '' : `<div class="ph-head"><div class="ph-title">${esc(title)}</div><div class="ph-extra"></div></div>`}<div class="ph-body"></div>`;
        const token = (c.token = {});
        await a.render(box.querySelector('.ph-body'), c.args, box.querySelector('.ph-extra'));
        return token === c.token;
    }
    function leave() { const c = cur(); if (c && APPS[c.app].leave) APPS[c.app].leave(c.args); }
    function open(id, ...args) {
        if (!APPS[id] || (S.evidence && !APPS[id].evidence)) return;
        leave(); shade(false); recents(false); S.locked = false;
        if (!args.length) S.stack = [];
        S.stack.push({ app: id, args });
        S.recent = [id, ...S.recent.filter((x) => x !== id)].slice(0, 6);
        return app(true);
    }
    function goHome() { leave(); S.stack = []; shade(false); recents(false); home(); views(); }
    function back() {
        if (S.sheet) return sheet(null);
        if (!$('phShade').classList.contains('hidden')) return shade(false);
        if (!$('phRecents').classList.contains('hidden')) return recents(false);
        if (S.call && !S.call.min) { if (S.call.state === 'talking') { S.call.min = true; drawCall(); status(); } else hangup(); return; }
        if (S.locked || !S.stack.length) return close();
        leave(); S.stack.pop(); app(true);
    }

    /* ---------- quick panel, recents, banner ---------- */
    function shade(on) {
        const el = $('phShade');
        if (on === false) { el.classList.add('hidden'); return; }
        const s = S.data.settings, t = (id, i, l, v) => `<button class="${v ? 'on' : ''}"${go('toggle', id)}><span>${fa(i)}</span>${l}</button>`;
        el.innerHTML = `<div class="ph-sh"><div class="ph-shh"><div><b>${time()}</b><span>${dateLine()}</span></div>${S.evidence ? '' : `<button class="ph-round"${go('open', 'settings')}>${fa('gear')}</button>`}</div>
            ${S.evidence ? '' : `<div class="ph-tg">${t('sound', s.sound ? 'volume-high' : 'volume-xmark', 'Sound', s.sound)}${t('dnd', 'moon', 'Do not disturb', s.dnd)}${t('air', 'plane', 'Airplane', s.air)}${t('torch', 'lightbulb', 'Torch', S.torch)}</div>
            <div class="ph-br">${fa('sun')}<input type="range" min="25" max="100" value="${s.bright}" data-set="bright"></div>`}</div>
            <div class="ph-nl">${S.notes.length ? S.notes.map(noteRow).join('') + `<button class="pb"${go('clearNotes')}>Clear all</button>` : empty('bell', 'No notifications.')}</div>`;
        el.classList.remove('hidden');
    }
    function recents(on) {
        const el = $('phRecents');
        if (on === false) { el.classList.add('hidden'); return; }
        const ids = S.recent.filter((id) => APPS[id]);
        el.innerHTML = `<div class="ph-rc">${ids.length ? ids.map((id) => `<div class="ph-rcard"><button${go('open', id)}><span class="ph-tile ${APPS[id].color}">${fa(APPS[id].icon)}</span><b>${esc(APPS[id].name)}</b></button><button class="ph-round"${go('drop', id)}>${fa('xmark')}</button></div>`).join('') : empty('layer-group', 'No recent apps.')}</div>${ids.length ? `<button class="pb"${go('dropAll')}>Close all</button>` : ''}`;
        el.classList.remove('hidden');
    }
    let noteNo = 0, bannerT = null;
    function notify(n, quiet) {
        n = { id: ++noteNo, at: Date.now() / 1000, ...n };
        if (n.key) S.notes = S.notes.filter((x) => x.key !== n.key);
        S.notes.unshift(n); S.notes = S.notes.slice(0, 20);
        if (!S.open) return;
        if (S.locked) lock();
        else if (!quiet) {
            const b = $('phBanner');
            b.innerHTML = noteRow(n); b.classList.remove('hidden'); b.style.animation = 'none'; void b.offsetWidth; b.style.animation = '';
            clearTimeout(bannerT); bannerT = setTimeout(() => b.classList.add('hidden'), 3800);
        }
        if (!$('phShade').classList.contains('hidden')) shade();
    }
    const forget = (key) => { S.notes = S.notes.filter((n) => n.key !== key); };

    /* ---------- dialogs ---------- */
    // { title, text, ok, danger, fields: [{ k, label, value, max }], fn }  or  { title, rows: [[icon, label, fn, danger]] }
    function sheet(d) {
        S.sheet = d;
        const el = $('phSheet');
        el.classList.toggle('hidden', !d);
        if (!d) { el.innerHTML = ''; return; }
        el.innerHTML = `<div class="ph-sheet-card"><div class="ph-sheet-title">${esc(d.title)}</div>${d.text ? `<div class="ph-sheet-text">${esc(d.text)}</div>` : ''}${(d.fields || []).map((f) => `<input class="ph-in" id="ps_${f.k}" placeholder="${esc(f.label)}" maxlength="${f.max || 40}" value="${esc(f.value || '')}">`).join('')}
            ${d.rows ? `<div class="ph-menu">${d.rows.map((r, i) => `<button class="${r[3] ? 'bad' : ''}"${go('row', i)}>${fa(r[0])}${esc(r[1])}</button>`).join('')}</div>` : ''}
            <div class="ph-sheet-btns"><button class="pb"${go('sheetNo')}>${d.ok ? 'Cancel' : 'Close'}</button>${d.ok ? `<button class="pb ${d.danger ? 'burn' : 'hot'}"${go('sheetOk')}>${esc(d.ok)}</button>` : ''}</div></div>`;
        const f = el.querySelector('input'); if (f) f.focus();
    }

    /* ---------- calls ---------- */
    let ringToast = null, typing = null;
    const ringOff = () => { if (ringToast) { ringToast.remove(); ringToast = null; } };
    function drawCall() {
        const c = S.call, el = $('phCall');
        el.classList.toggle('hidden', !c || !!c.min);
        if (!c || c.min) return;
        const d = c.dealer ? contact(c.dealer) : null, name = d ? d.label : nameOf(c.number);
        const sub = { dialing: 'Calling', outgoing: 'Calling', incoming: 'Incoming call', talking: mmss((Date.now() - c.from) / 1000), over: c.msg || 'Call ended' }[c.state];
        el.innerHTML = `<div class="ph-cl"><div class="ph-avatar xl">${d || S.data.names[c.number] ? esc(initials(name)) : fa('user')}</div><b>${esc(name)}</b><span id="phCallT">${esc(sub)}</span>
            ${c.state === 'talking' && !d && c.voice === false ? '<small>Connected. Voice is not set up on this server.</small>' : ''}${c.line ? `<p id="phLine">${esc(c.line)}</p>` : ''}</div>
            ${c.state === 'talking' && d ? `<div class="ph-cq">${dealerAsks(d).map((x) => `<button class="pb${x.hot ? ' hot' : ''}"${x.off ? ' disabled' : ''}${go('askCall', x.a)}>${esc(x.label)}</button>`).join('')}</div>` : ''}
            <div class="ph-cb">${c.state === 'incoming' ? `<button class="end"${go('hangup')}>${fa('phone-slash')}</button><button class="take"${go('answer')}>${fa('phone')}</button>` : c.state === 'over' ? '' : `${c.state === 'talking' ? `<button${go('minCall')}>${fa('compress')}</button>` : ''}<button class="end"${go('hangup')}>${fa('phone-slash')}</button>`}</div>`;
    }
    function overCall(msg) { stopVoice(); S.call = { ...S.call, state: 'over', msg, min: false, line: null }; drawCall(); status(); const c = S.call; setTimeout(() => { if (S.call === c) { S.call = null; drawCall(); } }, 1600); }
    async function dial(target) {
        if (S.call || S.evidence) return;
        const d = contact(target);
        if (d && !d.player) {
            S.call = { state: 'dialing', dealer: target }; drawCall();
            const c = S.call, [r] = await Promise.all([call('dial', target), new Promise((ok) => { setTimeout(ok, 1900); })]);
            if (S.call !== c) return;
            if (!r.ok) return overCall(r.b || 'No answer');
            Object.assign(c, { state: 'talking', from: Date.now(), line: r.b.line, owes: r.b.owes }); playVoice(r.b.voice, r.b.volume); drawCall();
            const t = (await post('phoneThread', { id: target })) || {};       // what he can do for you (drops, driver)
            if (S.call === c) { S.info = map(t.info); drawCall(); }
            return;
        }
        const num = d ? d.sim : String(target).replace(/\D/g, '');
        if (num.length !== 10) return say('Type all 10 digits.');
        S.call = { state: 'outgoing', number: num }; drawCall();
        const c = S.call, r = await call('call', num);
        if (S.call === c && !r.ok) overCall(r.b || 'No answer');
    }
    function hangup() { if (!S.call || S.call.state === 'over') return; if (!S.call.dealer) call('hangup'); overCall('Call ended'); }
    function onCall(d) {
        if (d.state === 'incoming') {
            S.call = { state: 'incoming', number: d.number };
            if (S.open && !S.evidence) drawCall();
            else if (!d.quiet) { ringOff(); ringToast = toast({ type: 'info', icon: 'phone-volume', title: `${d.label} is calling`, message: 'Open your burner to answer.', duration: 0 }); }
        } else if (d.state === 'talking') { ringOff(); S.call = { ...S.call, state: 'talking', number: d.number, from: Date.now(), voice: d.voice }; drawCall(); } else if (d.state === 'ended') {
            ringOff();
            if (d.missed) { notify({ key: 'miss' + d.number, icon: 'phone-slash', color: 'amber', title: 'Missed call', body: S.data ? nameOf(d.number) : fmt(d.number), open: ['phone', 'recents'] }); }
            if (S.data) S.data.calls.unshift({ n: d.number, at: Date.now() / 1000, dir: d.missed ? 'missed' : S.call && S.call.state === 'incoming' ? 'in' : 'out', dur: S.call && S.call.from ? (Date.now() - S.call.from) / 1000 : 0 });
            if (S.call && S.call.state !== 'over') { if (S.open) overCall({ declined: 'Call declined', noanswer: 'No answer' }[d.why] || 'Call ended'); else S.call = null; }
        }
        if (S.open) status();
    }

    /* what you can ask a dealer, by text or on the phone */
    function dealerAsks(c) {
        const i = S.info, out = [{ a: 'rates', label: 'Rates?' }, { a: 'location', label: 'Where you at?' }, { a: 'owed', label: 'We square?' }];
        if (i.canDrop) out.push({ a: 'drop', label: 'Got a drop spot?' });
        if (c.pickup) {
            const ok = (i.deals || 0) >= (i.required || 0);
            if (!i.pickup) out.push({ a: 'pickup', label: ok ? 'Send your driver' : `Driver: ${i.requiredName || 'Trusted'}`, hot: ok, off: !ok }); else if (i.pickup === 'open') out.push({ a: 'ready', label: 'Bags are in', hot: true });
        }
        return out;
    }

    /* ---------- texts ---------- */
    function onText(t) {
        let c = contact(t.contact);
        if (!c && String(t.contact).startsWith('p:')) { const sim = t.contact.slice(2); c = { id: t.contact, player: true, sim, number: fmt(sim), label: t.label, about: '', unread: 0 }; S.contacts.push(c); }
        if (c) { c.last = t.body; c.time = t.time; S.contacts.sort((a, b) => (b.time || 0) - (a.time || 0)); }
        if (S.open && S.evidence) return;
        const v = cur(), here = S.open && !S.locked && v && v.app === 'messages' && v.args[0] === t.contact && !(S.call && !S.call.min);
        if (v && v.app === 'messages' && v.args[0] === t.contact) APPS.messages.incoming(t, c);
        if (t.fromMe) { if (S.open && v && v.app === 'messages' && !v.args.length) app(); return; }
        if (here) { if (c && c.player) post('phoneThread', { id: c.id }); return; }       // read right away
        if (c) c.unread = (c.unread || 0) + 1;
        const title = c ? (S.data ? labelOf(c) : c.label) : t.label;
        notify({ key: 'txt' + t.contact, icon: 'message', title, body: preview(t.body), open: ['messages', t.contact] }, t.quiet);
        if (S.open) { if (!S.stack.length) home(); else if (v.app === 'messages' && !v.args.length) app(); } else if (!t.quiet) toast({ type: 'info', icon: 'message', title, message: preview(t.body), duration: 7100 });
    }

    /* ---------- open / close ---------- */
    let tick = null;
    const say = (m) => notifyLine(m);
    function notifyLine(m) { const b = $('phBanner'); b.innerHTML = `<div class="ph-say">${esc(m)}</div>`; b.classList.remove('hidden'); clearTimeout(bannerT); bannerT = setTimeout(() => b.classList.add('hidden'), 2200); }
    function openPhone(d) {
        const x = map(d.data);
        const seen = S.sim === d.sim;
        Object.assign(S, { open: true, evidence: !!d.evidence, contacts: list(d.contacts), sim: d.sim || '', number: d.number || '', heat: d.heat || 0, heatMax: d.heatMax || 100, dirty: d.dirty, levels: d.levels !== false, calls: d.calls !== false, torch: !!d.torch, stack: [], sheet: null, info: {} });
        S.data = { names: map(x.names), blocked: map(x.blocked), notes: list(x.notes), calls: list(x.calls), settings: { ...DEFAULTS, ...map(x.settings) } };
        if (!seen) { S.recent = []; S.notes = []; }
        S.notes = S.notes.filter((n) => !String(n.key).startsWith('txt'));
        if (S.evidence) { S.notes = []; S.call = null; } else {
            [...S.contacts].reverse().forEach((c) => { if (c.unread > 0) S.notes.unshift({ id: ++noteNo, key: 'txt' + c.id, icon: 'message', title: labelOf(c), body: preview(c.last), at: c.time, open: ['messages', c.id] }); });
            if (!d.call && !(S.call && S.call.dealer)) S.call = null; else if (d.call && !S.call) S.call = { state: d.call.state, number: d.call.number, from: Date.now(), voice: d.call.voice };
        }
        ringOff();
        S.locked = !S.evidence && S.data.settings.lock && !S.call;
        document.body.classList.add('phone-open');
        const el = $('phone');
        el.classList.toggle('evidence', S.evidence);
        el.classList.remove('hidden', 'out');
        $('phEvidence').classList.toggle('hidden', !S.evidence);
        $('phEvidence').textContent = `Evidence · ${S.number} · read only`;
        ['phShade', 'phRecents', 'phSheet', 'phBanner'].forEach((id) => $(id).classList.add('hidden'));
        status(); home(); lock(); views(); drawCall();
        clearInterval(tick);
        tick = setInterval(() => { status(); if (S.call && S.call.state === 'talking' && !S.call.min && $('phCallT')) $('phCallT').textContent = mmss((Date.now() - S.call.from) / 1000); }, 1000);
        post('phoneInfo').then((w) => { if (w && w.weather) { S.world = w; if (S.open && !S.stack.length) home(); } });
    }
    function close(tell = true) {
        if (!S.open) return;
        leave();
        S.open = false;
        clearInterval(tick);
        if (S.call && S.call.dealer) { stopVoice(); S.call = null; }
        document.body.classList.remove('phone-open');
        $('phone').classList.add('out');
        setTimeout(() => { if (!S.open) $('phone').classList.add('hidden'); }, 250);
        if (tell) post('phoneClose');
    }

    /* ---------- input ---------- */
    const ACT = {
        open, home: goHome, back, recents: () => ($('phRecents').classList.contains('hidden') ? recents() : recents(false)), hangup, dial,
        drop: (id) => { S.recent = S.recent.filter((x) => x !== id); recents(); }, dropAll: () => { S.recent = []; goHome(); },
        clearNotes: () => { S.notes = []; shade(); },
        note: (id) => { const n = S.notes.find((x) => x.id === id); if (!n) return; S.notes = S.notes.filter((x) => x !== n); $('phBanner').classList.add('hidden'); S.stack = []; if (n.open) open(...n.open); },
        toggle: (k) => { if (k === 'torch') { S.torch = !S.torch; post('phoneTorch', { on: S.torch }); } else { S.data.settings[k] = !S.data.settings[k]; save('settings'); } status(); shade(); },
        sheetNo: () => sheet(null),
        sheetOk: () => { const d = S.sheet, v = {}; (d.fields || []).forEach((f) => { v[f.k] = $('ps_' + f.k).value.trim(); }); sheet(null); d.fn(v); },
        row: (i) => { const f = S.sheet.rows[i][2]; sheet(null); f(); },
        answer: () => call('answer'), minCall: () => { S.call.min = true; drawCall(); status(); },
        askCall: async (a) => { const c = S.call; await post('phoneAction', { id: c.dealer, action: a }); if (S.call === c) { overCall('He will text you'); } },
    };
    const root = $('phone');
    root.addEventListener('click', (e) => {
        if (S.locked && !e.target.closest('.ph-note, .ph-calling')) { S.locked = false; home(); views(); return; }
        const el = e.target.closest('[data-p]');
        if (el) { const c = cur(), a = c && APPS[c.app].act, fn = ACT[el.dataset.p] || (a && a[el.dataset.p]); if (fn) fn(...JSON.parse(el.dataset.a || '[]')); return; }
        if (e.target.closest('#phPill')) { S.call.min = false; drawCall(); status(); return; }
        if (e.target.closest('#phStatus')) { if ($('phShade').classList.contains('hidden')) shade(); else shade(false); return; }
        if (e.target.id === 'phShade') shade(false);
        if (e.target.id === 'phSheet') sheet(null);
        if (e.target.id === 'phRecents') recents(false);
    });
    root.addEventListener('input', (e) => { const d = e.target.dataset; if (d.set) { S.data.settings[d.set] = Number(e.target.value); status(); } const c = cur(); if (c && APPS[c.app].input) APPS[c.app].input(e.target, c.args); });
    root.addEventListener('change', (e) => { const d = e.target.dataset; if (d.set) save('settings'); });
    window.addEventListener('keydown', (e) => {
        if (!S.open) return;
        const el = document.activeElement, typingIn = el && ['INPUT', 'TEXTAREA'].includes(el.tagName) && el.type !== 'range', c = cur();
        if (e.key === 'Enter' && S.sheet && S.sheet.ok) { e.preventDefault(); ACT.sheetOk(); return; }
        if (c && !S.sheet && !S.locked && APPS[c.app].key && APPS[c.app].key(e, typingIn, c.args)) { e.preventDefault(); return; }
        if (e.key === 'Escape' || (e.key === 'Backspace' && !typingIn)) { e.preventDefault(); back(); } else if (S.locked && (e.key === 'Enter' || e.key === ' ')) { S.locked = false; home(); views(); }
    });

    window.Phone = {
        S, apps: APPS, money, fa, go, map, list, fmt, time, day, mmss, nameOf, contact, labelOf, face, empty, preview, call, save, sheet, say, notify, forget, open, refresh: () => app(), home: goHome, close, status, dial, dealerAsks, unread, cur,
        handle(action, data) {
            switch (action) {
                case 'phone': openPhone(data); return true;
                case 'phoneClose': close(false); return true;
                case 'text': onText(data); return true;
                case 'call': onCall(data); return true;
                case 'pickupState': S.info = { ...S.info, pickup: data || null }; { const v = cur(); if (S.open && v && v.app === 'messages' && v.args[0]) APPS.messages.quick(contact(v.args[0])); } return true;
            }
            return false;
        },
    };
})();
