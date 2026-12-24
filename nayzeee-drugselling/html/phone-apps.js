// The burner's apps. Each one: { name, icon, color, render(body, args, extra), act: { button handlers } }.
// render draws into `body`; args[0] is the page inside the app (a thread, a tab, a note).
(() => {
    const P = window.Phone, S = P.S, A = P.apps, { money, fa, go, fmt, time, day, mmss, empty } = P;
    const tab = (name) => post('phoneTab', { tab: name });
    const alive = (body) => body.isConnected && S.open;
    const seg = (list, cur, act = 'seg') => `<div class="ph-seg">${list.map(([v, l]) => `<button class="${v === cur ? 'on' : ''}"${go(act, v)}>${esc(l)}</button>`).join('')}</div>`;
    const num = (n) => Math.floor(n || 0).toLocaleString('en-US');
    const swap = (...args) => { P.cur().args = args; P.refresh(); };
    let timers = [];
    const every = (ms, fn) => timers.push(setInterval(fn, ms));
    const stopTimers = () => { timers.forEach(clearInterval); timers = []; };

    /* ================= Phone ================= */
    let typed = '';
    A.phone = {
        name: 'Phone', icon: 'phone', color: 'green', evidence: true, title: 'Phone', badge: () => S.notes.filter((n) => String(n.key).startsWith('miss')).length,
        render(body, [page]) {
            page = page || (S.evidence ? 'contacts' : 'keypad');
            let html = '';
            if (page === 'keypad') html = `<div class="ph-dial"><b id="phTyped">${esc(fmt(typed)) || '<i>Enter a number</i>'}</b><span id="phWho">${esc(S.data.names[typed] || '')}</span></div><div class="ph-keys">${['1', '2', '3', '4', '5', '6', '7', '8', '9', '', '0', 'del'].map((k) => (k ? `<button${go('key', k)}>${k === 'del' ? fa('delete-left') : k}</button>` : '<span></span>')).join('')}</div><div class="ph-keyrow"><button class="pb"${go('textTyped')}>${fa('message')} Text</button><button class="ph-callb"${go('callTyped')}>${fa('phone')}</button><button class="pb"${go('saveTyped')}>${fa('user-plus')} Save</button></div>`;
            if (page === 'recents') { P.forget('miss'); S.notes = S.notes.filter((n) => !String(n.key).startsWith('miss')); html = S.data.calls.length ? S.data.calls.map((c) => `<div class="ph-li"><span class="ph-dir d-${c.dir}">${fa(c.dir === 'out' ? 'arrow-up' : c.dir === 'in' ? 'arrow-down' : 'phone-slash')}</span><div><b>${esc(P.nameOf(c.n))}</b><small>${{ out: 'Outgoing', in: 'Incoming', missed: 'Missed' }[c.dir]}${c.dur ? `, ${mmss(c.dur)}` : ''} · ${day(c.at)}</small></div>${S.evidence ? '' : `<button class="ph-round"${go('text', c.n)}>${fa('message')}</button><button class="ph-round g"${go('dial', c.n)}>${fa('phone')}</button>`}</div>`).join('') : empty('phone', 'No calls yet.'); }
            if (page === 'contacts') {
                const names = Object.entries(S.data.names).sort((a, b) => a[1].localeCompare(b[1])), dealers = S.contacts.filter((c) => !c.player).sort((a, b) => a.label.localeCompare(b.label));
                html = (S.evidence ? '' : `<div class="ph-me"><div class="ph-avatar">${fa('user')}</div><div><b>My number</b><small>${esc(S.number)}</small></div><button class="ph-round"${go('copy', S.number)}>${fa('copy')}</button></div>`) +
                    `<div class="ph-cap">Saved</div>${names.length ? names.map(([n, l]) => `<div class="ph-li"><div class="ph-avatar">${esc(initials(l))}</div><div><b>${esc(l)}</b><small>${fmt(n)}${S.data.blocked[n] ? ' · blocked' : ''}</small></div>${S.evidence ? '' : `<button class="ph-round"${go('more', n)}>${fa('ellipsis-vertical')}</button><button class="ph-round g"${go('dial', n)}>${fa('phone')}</button>`}</div>`).join('') : '<p class="ph-p">Nobody saved yet.</p>'}
                    ${S.evidence ? '' : `<button class="pb wide"${go('add')}>${fa('user-plus')} New contact</button><div class="ph-cap">Dealers</div>${dealers.map((d) => `<div class="ph-li">${P.face(d)}<div><b>${esc(d.label)}</b><small>${esc(d.number)}${d.offline ? ' · dark' : ''}</small></div><button class="ph-round"${go('open', 'messages', d.id)}>${fa('message')}</button><button class="ph-round g"${go('dial', d.id)}>${fa('phone')}</button></div>`).join('')}`}`;
            }
            body.innerHTML = `<div class="ph-list">${html}</div>${seg([...(S.evidence ? [] : [['keypad', 'Keypad']]), ['recents', 'Recents'], ['contacts', 'Contacts']], page)}`;
        },
        key(e, typingIn, [page]) {
            if (typingIn || (page && page !== 'keypad') || S.evidence || S.call) return false;
            if (/^\d$/.test(e.key)) { A.phone.act.key(e.key); return true; }
            if (e.key === 'Backspace' && typed) { A.phone.act.key('del'); return true; }
            if (e.key === 'Enter' && typed) { A.phone.act.callTyped(); return true; }
            return false;
        },
        act: {
            seg: (v) => swap(v),
            key: (k) => { typed = k === 'del' ? typed.slice(0, -1) : (typed + k).slice(0, 10); $('phTyped').innerHTML = esc(fmt(typed)) || '<i>Enter a number</i>'; $('phWho').textContent = S.data.names[typed] || ''; },
            callTyped: () => P.dial(typed), textTyped: () => (typed.length === 10 ? newThread(typed) : P.say('Type all 10 digits.')), saveTyped: () => editContact(typed),
            text: (n) => newThread(n), add: () => editContact(''), more: (n) => contactMenu(n), copy: (t) => copy(t),
        },
    };
    const copy = (t) => { post('phoneCopy', { text: t }); P.say('Copied.'); };
    function newThread(sim) {
        if (sim === S.sim) return P.say('That is your own number.');
        const id = 'p:' + sim;
        if (!P.contact(id)) S.contacts.push({ id, player: true, sim, number: fmt(sim), label: fmt(sim), about: '', unread: 0, time: 0 });
        P.open('messages', id);
    }
    function editContact(n) {
        P.sheet({ title: S.data.names[n] ? 'Edit contact' : 'New contact', ok: 'Save', fields: [{ k: 'name', label: 'Name', value: S.data.names[n], max: 24 }, { k: 'num', label: 'Number', value: n ? fmt(n) : '', max: 16 }], fn: (v) => {
            const d = v.num.replace(/\D/g, '');
            if (d.length !== 10 || !v.name) return P.say('A name and all 10 digits, please.');
            if (n && n !== d) delete S.data.names[n];
            S.data.names[d] = v.name; P.save('names'); P.say('Contact saved.'); P.refresh();
        } });
    }
    function contactMenu(n) {
        const bl = S.data.blocked[n];
        P.sheet({ title: P.nameOf(n), rows: [['message', 'Text', () => newThread(n)], ['pen', S.data.names[n] ? 'Edit contact' : 'Save contact', () => editContact(n)], ['copy', 'Copy number', () => copy(fmt(n))],
            ['ban', bl ? 'Unblock' : 'Block', () => { if (bl) delete S.data.blocked[n]; else S.data.blocked[n] = true; P.save('blocked'); P.say(bl ? 'Unblocked.' : 'Blocked. Their texts and calls no longer reach you.'); P.refresh(); }, !bl],
            ...(S.data.names[n] ? [['trash', 'Delete contact', () => { delete S.data.names[n]; P.save('names'); P.refresh(); }, true]] : [])] });
    }

    /* ================= Messages ================= */
    let q = '', typingEl = null;
    const bubble = (m) => { const el = document.createElement('div'); el.className = 'msg ' + (m.fromMe ? 'out' : 'in'); const g = /^geo:(-?[\d.]+),(-?[\d.]+)\|(.*)$/.exec(m.body); el.innerHTML = (g ? `<button class="ph-geo"${go('gps', Number(g[1]), Number(g[2]))}>${fa('location-dot')}<span><b>${esc(g[3] || 'Shared location')}</b>Tap to set GPS</span></button>` : esc(m.body)) + `<time>${day(m.time)}</time>`; return el; };
    const threads = () => S.contacts.filter((c) => !q || `${P.labelOf(c)} ${c.number} ${c.last || ''}`.toLowerCase().includes(q.toLowerCase()));
    const rows = () => { const l = threads(); return l.length ? l.map((c) => `<button class="ph-contact"${go('open', 'messages', c.id)}>${P.face(c)}<div class="ph-c-mid"><div class="ph-c-name">${esc(P.labelOf(c))}${c.offline ? '<i class="ph-dark">dark</i>' : ''}</div><div class="ph-c-last${c.unread ? ' new' : ''}">${esc(P.preview(c.last) || c.about || c.number)}</div></div><div class="ph-c-side">${c.time ? `<span>${day(c.time)}</span>` : ''}${c.unread > 0 ? `<span class="ph-badge">${c.unread}</span>` : ''}</div></button>`).join('') : empty('message', q ? 'No match.' : 'No messages on this SIM.'); };
    A.messages = {
        name: 'Messages', icon: 'message', color: 'teal', evidence: true, badge: P.unread, bare: ([id]) => !!id,
        async render(body, [id], extra) {
            if (!id) {
                if (extra && !S.evidence) extra.innerHTML = `<button class="ph-round"${go('new')}>${fa('pen-to-square')}</button>`;
                if (!body.querySelector('#phQ')) { body.innerHTML = `<div class="ph-find">${fa('magnifying-glass')}<input id="phQ" placeholder="Search" value="${esc(q)}"></div><div class="ph-list" id="phRows">${rows()}</div>`; if (!S.evidence) tab('contacts').then((l) => { if (!Array.isArray(l) || !alive(body)) return; const drafts = S.contacts.filter((c) => c.player && !c.time && !l.find((x) => x.id === c.id)); S.contacts = [...l, ...drafts]; const r = body.querySelector('#phRows'); if (r) r.innerHTML = rows(); }); } else body.querySelector('#phRows').innerHTML = rows();
                return;
            }
            const c = P.contact(id);
            if (!c) return P.home();
            c.unread = 0; P.forget('txt' + id);
            body.innerHTML = `<div class="ph-bar"><button class="ph-back" data-p="back">${fa('chevron-left')}</button>${P.face(c, 'sm')}<div class="ph-who"><div class="ph-who-name">${esc(P.labelOf(c))}</div><div class="ph-who-num" id="phWhoNum">${esc(c.number)}</div></div>${S.evidence ? '' : `<button class="ph-round"${go('dial', c.id)}>${fa('phone')}</button><button class="ph-round"${go('menu', c.id)}>${fa('ellipsis-vertical')}</button>`}</div><div class="ph-msgs" id="phMsgs"></div><div id="phFoot"></div>`;
            foot(c);
            const d = (await post('phoneThread', { id })) || {}, box = body.querySelector('#phMsgs');
            if (!box || !alive(body)) return;
            S.info = P.map(d.info);
            if (S.info.rep) $('phWhoNum').textContent = `${c.number} · ${S.info.rep}`;
            const l = P.list(d.messages);
            if (!l.length) box.innerHTML = `<div class="ph-day">${esc(c.about || 'No texts yet. Say something.')}</div>`;
            l.forEach((m) => box.appendChild(bubble(m)));
            box.scrollTop = box.scrollHeight;
            if (!c.player) foot(c);
        },
        input: (el) => { if (el.id === 'phQ') { q = el.value; $('phRows').innerHTML = rows(); } },
        leave: () => { q = ''; typingEl = null; },
        key(e, typingIn, [id]) { if (e.key === 'Enter' && id && document.activeElement.id === 'phText') { A.messages.act.send(id); return true; } return false; },
        quick: (c) => foot(c),
        incoming(t, c) {
            const box = $('phMsgs');
            if (!box) return;
            const d = box.querySelector('.ph-day'); if (d) d.remove();
            if (typingEl) { typingEl.remove(); typingEl = null; }
            box.appendChild(bubble(t));
            if (t.fromMe && c && !c.player) { const w = typingEl = document.createElement('div'); w.className = 'msg in typing'; w.innerHTML = '<i></i><i></i><i></i>'; box.appendChild(w); setTimeout(() => { w.remove(); if (typingEl === w) typingEl = null; }, 4000); }
            box.scrollTop = box.scrollHeight;
        },
        act: {
            gps: (x, y) => { post('jobWaypoint', { x, y }); P.say('GPS set.'); },
            new: () => P.sheet({ title: 'New message', text: 'Type a burner number.', ok: 'Next', fields: [{ k: 'n', label: '(555) 000-0000', max: 16 }], fn: (v) => { const d = v.n.replace(/\D/g, ''); if (d.length !== 10) return P.say('Type all 10 digits.'); newThread(d); } }),
            ask: async (id, a) => { document.querySelectorAll('#phFoot .pb').forEach((b) => { b.disabled = true; }); await post('phoneAction', { id, action: a }); setTimeout(() => { const v = P.cur(); if (v && v.args[0] === id) foot(P.contact(id)); }, 1500); },
            send: async (id) => { const el = $('phText'), body = el.value.trim(); if (!body) return; el.value = ''; const r = await P.call('send', id.slice(2), body); if (!r.ok) { P.say(r.b || 'Not sent.'); if ($('phText') && !$('phText').value) $('phText').value = body; } },
            loc: async (id) => { const r = await post('phoneLocation', { number: id.slice(2) }); if (!r || !r.ok) P.say((r && r.b) || 'Not sent.'); },
            menu: (id) => { const c = P.contact(id); if (c.player) { contactMenu(c.sim); S.sheet.rows.push(['trash', 'Delete chat', () => wipe(id), true]); P.sheet(S.sheet); } else P.sheet({ title: c.label, text: c.about, rows: [['phone', 'Call', () => P.dial(id)], ['trash', 'Delete chat', () => wipe(id), true]] }); },
        },
    };
    const wipe = (id) => P.sheet({ title: 'Delete this chat?', text: 'Every text in it is gone from this SIM.', ok: 'Delete', danger: true, fn: async () => { await P.call('clear', id); const c = P.contact(id); if (c) { c.last = ''; c.time = 0; if (c.player) S.contacts = S.contacts.filter((x) => x !== c); } P.open('messages'); } });
    function foot(c) {
        const f = $('phFoot');
        if (!f || S.evidence) return;
        if (c.player) { if (!$('phText')) { f.innerHTML = `<div class="ph-send"><button class="ph-round"${go('loc', c.id)} title="Share where you are">${fa('location-dot')}</button><input class="ph-in" id="phText" maxlength="300" placeholder="Text message"><button class="ph-round g"${go('send', c.id)}>${fa('paper-plane')}</button></div>`; $('phText').focus(); } } else f.innerHTML = `<div class="ph-quick">${P.dealerAsks(c).map((x) => `<button class="pb${x.hot ? ' hot' : ''}"${x.off ? ' disabled' : ''}${go('ask', c.id, x.a)}>${esc(x.label)}</button>`).join('')}</div>`;
    }

    /* ================= Maps ================= */
    let zmap = null, spot = null;
    A.maps = {
        name: 'Maps', icon: 'location-dot', color: 'blue', bare: () => true,
        async render(body) {
            body.innerHTML = `<div class="ph-map" id="phMap"><div class="ph-mz"><button${go('zoom', 1.6)}>${fa('plus')}</button><button${go('zoom', 0.625)}>${fa('minus')}</button><button${go('me')}>${fa('location-crosshairs')}</button></div><div class="ph-mc" id="phMC"></div></div>`;
            const [m, jobs] = await Promise.all([post('phoneMap'), tab('jobs')]);
            if (!alive(body) || !m || !m.cal) return;
            zmap = zmap || window.createZoneMap();
            const pins = P.list(m.pins).map((p) => ({ ...p, kind: 'dealer' })), drop = jobs && jobs.drop;
            if (drop && drop.state === 'open') pins.push({ x: drop.x, y: drop.y, label: 'Dead drop', kind: 'drop' });
            Object.assign(zmap.S, { cal: m.cal, me: m.me, zones: P.list(m.zones), sel: null, base: pins, pins });
            zmap.S.on.pick = (id, at) => { const z = zmap.S.zones.find((x) => x.id === id); zmap.S.sel = id; spot = { ...at, label: z ? z.label : 'Dropped pin', sub: z ? `Hood zone${z.hotspot ? ', double XP' : ''}` : '' }; zmap.S.pins = [...zmap.S.base, { x: at.x, y: at.y, kind: 'mine' }]; zmap.paint(); info(); };
            zmap.mount($('phMap'));
            spot = null; info(pins.length);
            zmap.focus([m.me], 1, 1300);
        },
        act: { zoom: (f) => zmap && zmap.zoom(f), me: async () => { const m = await post('phoneMap'); if (m && zmap) { zmap.S.me = m.me; zmap.focus([m.me], 1, 1300); } }, gps: () => { post('jobWaypoint', { x: spot.x, y: spot.y }); P.say('GPS set.'); }, unspot: () => { spot = null; zmap.S.pins = zmap.S.base; zmap.S.sel = null; zmap.paint(); info(zmap.S.base.length); } },
    };
    function info(pins) { $('phMC').innerHTML = spot ? `<div><b>${esc(spot.label)}</b><small>${esc(spot.sub || `${Math.round(spot.x)}, ${Math.round(spot.y)}`)}</small></div><button class="pb"${go('unspot')}>Clear</button><button class="pb hot"${go('gps')}>Set GPS</button>` : `<div><small>${pins ? 'Tap the map to drop a pin.' : 'Tap the map to drop a pin. Text a dealer "Where you at?" and he shows up here.'}</small></div>`; }

    /* ================= Wallet ================= */
    const KIND = { sale: ['Dealer sale', 'handshake'], drop: ['Drop', 'box'], pickup: ['Driver', 'truck'], bonus: ['Order bonus', 'gift'], launder: ['Laundering', 'soap'], street: ['Street', 'road'], turf: ['Turf', 'flag'] };
    A.wallet = {
        name: 'Wallet', icon: 'wallet', color: 'amber',
        async render(body, [f]) {
            body.innerHTML = `<div class="ph-list">${empty('spinner', 'Loading')}</div>`;
            const [l0, lv, jobs] = await Promise.all([tab('ledger'), tab('levels'), tab('jobs')]);
            if (!alive(body)) return;
            const l = P.list(l0), t0 = new Date(); t0.setHours(0, 0, 0, 0);
            const today = l.filter((x) => x.time * 1000 >= t0.getTime()).reduce((a, x) => a + x.amount, 0), owes = P.list(jobs && jobs.fronts).reduce((a, x) => a + x.owes, 0), kinds = [...new Set(l.map((x) => x.kind))];
            if (lv && lv.dirty != null) S.dirty = lv.dirty;
            const days = Array.from({ length: 7 }, (_, i) => { const a = t0.getTime() - (6 - i) * 864e5; return { d: new Date(a).toLocaleDateString('en-US', { weekday: 'narrow' }), v: l.filter((x) => x.time * 1000 >= a && x.time * 1000 < a + 864e5).reduce((s, x) => s + x.amount, 0) }; }), max = Math.max(1, ...days.map((d) => d.v));
            body.innerHTML = `<div class="ph-list"><div class="ph-bal"><span>Dirty money</span><b>${money(S.dirty)}</b><div><i>Today <em>+${money(today)}</em></i>${owes ? `<i>You owe <em class="hot">${money(owes)}</em></i>` : ''}</div></div>
                ${l.length ? `<div class="ph-chart">${days.map((d) => `<div title="${money(d.v)}"><i style="height:${d.v ? Math.max(3, (d.v / max) * 100) : 0}%"></i><span>${d.d}</span></div>`).join('')}</div>` : ''}
                <div class="ph-chips"><button class="${f ? '' : 'on'}"${go('filter')}>All</button>${kinds.map((k) => `<button class="${f === k ? 'on' : ''}"${go('filter', k)}>${esc((KIND[k] || [k])[0])}</button>`).join('')}</div>
                ${l.filter((x) => !f || x.kind === f).map((x) => `<div class="ph-li"><span class="ph-dir d-in">${fa((KIND[x.kind] || ['', 'coins'])[1])}</span><div><b>${esc(x.label || (KIND[x.kind] || [x.kind])[0])}</b><small>${esc((KIND[x.kind] || [x.kind])[0])}${x.detail ? ` · ${esc(x.detail)}` : ''}</small></div><div class="ph-row-r"><span class="ph-amt">+${money(x.amount)}</span><small>${day(x.time)}</small></div></div>`).join('') || empty('receipt', 'Every payout lands here.')}</div>`;
        },
        act: { filter: (k) => swap(...(k ? [k] : [])) },
    };

    /* ================= Street ================= */
    A.street = {
        name: 'Street', icon: 'road', color: 'teal',
        async render(body) {
            body.innerHTML = `<div class="ph-list">${empty('spinner', 'Loading')}</div>`;
            const [r, lv] = await Promise.all([post('phoneStreet', { act: 'menu' }), tab('levels')]);
            if (!alive(body)) return;
            const m = r && r.menu, s = (lv && lv.session) || {}, t = m && m.turf;
            body.innerHTML = `<div class="ph-list"><div class="ph-t2"><div><span>Sold</span><b>${num(s.sold)}</b></div><div><span>Made</span><b>${money(s.earned)}</b></div><div><span>Today</span><b>${money(lv && lv.today)}</b></div></div>
                ${r && r.selling ? `<div class="ph-card"><div class="ph-card-top"><b>You are selling</b><span class="ph-tag on-air">Live</span></div><p class="ph-p2">Stay close to your spot. Buyers walk up to you.</p><button class="pb burn ph-save"${go('stop')}>Stop selling</button></div>` : ''}
                ${m ? `${t ? `<div class="ph-card"><div class="ph-card-top"><b>${esc(t.zone || m.zone || '')}</b><span class="ph-tag">${t.mine ? 'Your turf' : esc(t.owner)}</span></div><p class="ph-p2">${t.mine ? `You make ${t.bonus}% more here.` : `The owners take ${t.cut}% of every sale.`}</p></div>` : m.zone ? `<div class="ph-card"><div class="ph-card-top"><b>${esc(m.zone)}</b><span class="ph-tag">Free zone</span></div></div>` : ''}
                    ${r.selling ? '' : `<div class="ph-cap">What are you selling?</div>${m.drugs.map((d) => `<button class="ph-li"${go('start', d.name)}><span class="ph-dir d-in">${fa('cannabis')}</span><div><b>${esc(d.label)}</b><small>${d.count} on you · ${money(d.min)} to ${money(d.max)} each</small></div>${fa('chevron-right')}</button>`).join('')}${m.drugs.length > 1 ? `<button class="pb hot wide"${go('start', '*')}>${fa('shuffle')} Sell whatever they want</button>` : ''}`}` : r && r.selling ? '' : empty('road', (r && r.err) || 'Go to a hood zone with something to sell.')}</div>`;
        },
        act: { start: (d) => { P.close(false); post('phoneStreet', { act: 'start', drug: d }); }, stop: () => { P.close(false); post('phoneStreet', { act: 'stop' }); } },
    };

    /* ================= Jobs ================= */
    const jobCount = { n: 0 };
    A.jobs = {
        name: 'Jobs', icon: 'briefcase', color: 'blue', badge: () => jobCount.n,
        async render(body) {
            body.innerHTML = `<div class="ph-list">${empty('spinner', 'Loading')}</div>`;
            const d = (await tab('jobs')) || {}, reqs = P.list(d.requests), fronts = P.list(d.fronts), drop = d.drop, t0 = Date.now();
            if (!alive(body)) return;
            jobCount.n = reqs.length + fronts.length + (drop ? 1 : 0);
            const timer = (s) => `<span class="ph-timer" data-left="${s}">${s > 0 ? mmss(s) : 'late'}</span>`;
            body.innerHTML = `<div class="ph-list">${!jobCount.n ? empty('briefcase', 'Nothing open. Dealers text you orders once you\'re known with them. Trusted dealers front product, and known ones give you drop spots.') : ''}
                ${drop ? `<div class="ph-card"><div class="ph-card-top"><b>Dead drop</b><span class="ph-tag">${esc(drop.label)}</span></div><div class="ph-card-main">${drop.state === 'open' ? `Leave the bag ${drop.street ? 'on ' + esc(drop.street) : 'at the spot'}` : `Waiting for pickup · ${money(drop.total || 0)}`}</div><div class="ph-card-foot"><span>${drop.state === 'open' ? 'Drop it before' : 'Money in'}</span>${timer(drop.left)}</div>${drop.state === 'open' ? `<button class="pb hot ph-save"${go('gps', drop.x, drop.y)}>Set GPS</button>` : ''}</div>` : ''}
                ${fronts.map((f) => `<div class="ph-card${f.late ? ' late' : ''}"><div class="ph-card-top"><b>${esc(f.label)}</b><span class="ph-tag${f.late ? ' hot' : ''}">${f.late ? 'Late' : 'Fronted'}</span></div><div class="ph-card-main">You owe ${money(f.owes)}</div><div class="ph-prog"><i style="width:${(1 - f.owes / Math.max(1, f.owed)) * 100}%"></i></div><div class="ph-card-foot"><span>${f.qty}x ${esc(f.item)} · pay him in person</span>${f.late ? '<span class="ph-timer">late</span>' : timer(f.left)}</div></div>`).join('')}
                ${reqs.map((j) => `<div class="ph-card"><div class="ph-card-top"><b>${esc(j.label)}</b><span class="ph-mult">${j.mult.toFixed(1)}x</span></div><div class="ph-card-main">${j.qty - j.done}x ${esc(j.itemLabel)}</div><div class="ph-prog"><i style="width:${(j.done / j.qty) * 100}%"></i></div><div class="ph-card-foot"><span>${j.done} of ${j.qty} delivered</span>${timer(j.left)}</div><button class="pb ph-save"${go('open', 'messages', j.fence)}>Text ${esc(j.label)}</button></div>`).join('')}</div>`;
            stopTimers();
            every(1000, () => body.querySelectorAll('.ph-timer[data-left]').forEach((el) => { const s = el.dataset.left - (Date.now() - t0) / 1000; el.textContent = s > 0 ? mmss(s) : 'expired'; el.closest('.ph-card').classList.toggle('late', s < 300); }));
        },
        leave: stopTimers,
        act: { gps: (x, y) => { post('jobWaypoint', { x, y }); P.say('GPS set.'); } },
    };

    /* ================= Market ================= */
    A.market = {
        name: 'Market', icon: 'chart-line', color: 'green',
        async render(body) {
            body.innerHTML = `<div class="ph-list">${empty('spinner', 'Loading')}</div>`;
            const r = await P.call('market'), m = P.map(r.a), l = P.list(m.dealers);
            if (!alive(body)) return;
            const up = l.filter((d) => d.known && !d.dark), cats = up.length ? up[0].rates.map((x) => x.id) : [];
            const best = cats.map((c) => { let b = null; up.forEach((d) => { const x = d.rates.find((y) => y.id === c); if (x && (!b || x.m > b.x.m)) b = { d, x }; }); return b; }).filter(Boolean);
            body.innerHTML = `<div class="ph-list">${best.length ? `<div class="ph-cap">Best right now</div><div class="ph-t2">${best.map((b) => `<div><span>${esc(b.x.label)}</span><b class="sm">${esc(b.d.label)}</b><small>${esc(b.x.word)}</small></div>`).join('')}</div>` : ''}<div class="ph-cap">Dealers</div>
                ${l.map((d) => `<div class="ph-card${d.known ? '' : ' locked'}"><div class="ph-card-top"><b>${esc(d.label)}</b>${d.dark ? '<span class="ph-tag hot">Dark</span>' : `<span class="ph-tag">${esc(d.tier)}</span>`}</div>${d.known ? d.rates.map((x) => `<div class="ph-rt"><span>${fa(x.icon || 'box')} ${esc(x.label)}${d.wants === x.id ? ' <em>wants it</em>' : ''}</span><b class="${x.word.toLowerCase().replace(' ', '')}">${esc(x.word)}</b></div>`).join('') : `<p class="ph-p2">${fa('lock')} Get to ${esc(m.known)} with him to see his prices.</p>`}</div>`).join('')}</div>`;
        },
    };

    /* ================= Rep + Levels ================= */
    const prog = (o) => (o.nextAt ? Math.max(0, Math.min(100, ((o.points - o.floor) / Math.max(1, o.nextAt - o.floor)) * 100)) : 100);
    A.rep = {
        name: 'Rep', icon: 'star', color: 'amber', title: 'Reputation',
        async render(body) {
            body.innerHTML = `<div class="ph-list">${empty('spinner', 'Loading')}</div>`;
            const l = P.list(await tab('rep'));
            if (!alive(body)) return;
            body.innerHTML = `<div class="ph-list">${l.map((r) => `<div class="ph-card"><div class="ph-card-top"><b>${esc(r.label)}</b><span class="ph-tier t${r.tierIndex}">${esc(r.tier)}</span></div><div class="ph-prog"><i style="width:${prog(r)}%"></i></div><div class="ph-card-foot"><span>${num(r.points)} pts · ${r.deals} deals</span><span>${r.next ? `${num(r.nextAt - r.points)} to ${esc(r.next)}` : 'Max'}</span></div><div class="ph-perks">${r.bonus > 0 ? `<i>+${Math.round(r.bonus * 100)}% price</i>` : ''}${r.cooldown < 1 ? `<i>${Math.round((1 - r.cooldown) * 100)}% shorter wait</i>` : ''}${!r.bonus && r.cooldown >= 1 ? '<i>No perks yet</i>' : ''}</div></div>`).join('') || empty('star', 'No dealers yet.')}</div>`;
        },
    };
    A.levels = {
        name: 'Levels', icon: 'ranking-star', color: 'teal',
        async render(body) {
            body.innerHTML = `<div class="ph-list">${empty('spinner', 'Loading')}</div>`;
            const d = (await tab('levels')) || {}, t = d.turf;
            if (!alive(body)) return;
            const card = (title, l, what) => `<div class="ph-card"><div class="ph-eyebrow">${title}</div><div class="ph-card-top"><b>${esc(l.label || '')}</b><span class="ph-tier t${Math.min(4, (l.index || 0) + 1)}">Lv ${l.index || 0}</span></div><div class="ph-prog"><i style="width:${prog(l)}%"></i></div><div class="ph-card-foot"><span>${num(l.points)} pts</span><span>${l.next ? `${num(l.nextAt - l.points)} to ${esc(l.next)}` : 'Max level'}</span></div><div class="ph-perks"><i>+${l.percent || 0}% money</i><i>${l.speed > 0 ? `${l.speed}% ${what}` : `normal ${what}`}</i></div></div>`;
            body.innerHTML = `<div class="ph-list">${card('Street selling', d.street || {}, 'quicker buyers')}${card('Stash bags', d.bag || {}, 'faster deals')}<div class="ph-card"><div class="ph-card-top"><b>Heat</b><span class="ph-tag${S.heat >= S.heatMax * 0.6 ? ' hot' : ''}">${Math.round(S.heat)} / ${S.heatMax}</span></div><div class="ph-prog"><i class="${S.heat >= S.heatMax * 0.6 ? 'hot' : ''}" style="width:${(S.heat / S.heatMax) * 100}%"></i></div><p class="ph-p2">Goes up with sales and police calls. Lie low and it cools off.</p></div>
                ${t ? `<div class="ph-card"><div class="ph-eyebrow">${esc(t.crew)} turf</div>${t.zones.map((z) => `<div class="ph-rt"><span>${esc(z.label)} <em>${t.op ? `${z.percent || 0}% loyalty, ` : ''}outsiders pay ${z.cut}%</em></span>${t.op ? '' : `<b>${money(z.balance)}</b>`}</div>`).join('')}${t.op ? '<p class="ph-p2">Your cut goes into the gang\'s dirty money (crime tablet).</p>' : `<button class="pb hot ph-save" id="phCollect"${t.canCollect && t.total > 0 ? '' : ' disabled'}${go('collect')}>${t.total > 0 ? `Collect ${money(t.total)}` : 'Nothing to collect'}</button>`}</div>` : ''}</div>`;
        },
        act: { collect: async () => { $('phCollect').disabled = true; const r = await post('turfCollect'); P.say(r && r.ok ? r.msg || 'Collected.' : (r && r.msg) || 'Could not collect.'); P.refresh(); } },
    };

    /* ================= Notes ================= */
    let noteT = null;
    const flushNote = () => { if (noteT) { clearTimeout(noteT); noteT = null; P.save('notes'); } };
    A.notes = {
        name: 'Notes', icon: 'note-sticky', color: 'amber', evidence: true, bare: ([i]) => i != null,
        render(body, [i], extra) {
            const n = S.data.notes;
            if (i != null) { const x = n[i] || { t: '', b: '' }, ro = S.evidence ? ' readonly' : ''; body.innerHTML = `<div class="ph-bar"><button class="ph-back" data-p="back">${fa('chevron-left')}</button><input class="ph-nt" id="phNT" maxlength="60" placeholder="Title" value="${esc(x.t)}"${ro}>${ro ? '' : `<button class="ph-round"${go('del', i)}>${fa('trash')}</button>`}</div><textarea class="ph-nb" id="phNB" maxlength="1000" placeholder="Write something"${ro}>${esc(x.b)}</textarea>`; if (!ro && !x.b) $('phNB').focus(); return; }
            if (extra && !S.evidence) extra.innerHTML = `<button class="ph-round"${go('new')}>${fa('plus')}</button>`;
            body.innerHTML = `<div class="ph-list">${n.length ? n.map((x, k) => `<button class="ph-card ph-nc"${go('open', 'notes', k)}><b>${esc(x.t || 'No title')}</b><p>${esc(x.b.slice(0, 90))}</p><small>${day(x.at)}</small></button>`).join('') : empty('note-sticky', S.evidence ? 'No notes on this phone.' : 'No notes. Whoever takes this phone can read what you write.')}</div>`;
        },
        input(el, [i]) { if (i == null || S.evidence || !S.data.notes[i]) return; Object.assign(S.data.notes[i], { t: $('phNT').value, b: $('phNB').value, at: Math.floor(Date.now() / 1000) }); clearTimeout(noteT); noteT = setTimeout(flushNote, 800); },
        leave([i]) { const x = i != null && S.data.notes[i]; if (x && !x.t.trim() && !x.b.trim() && !S.evidence) { S.data.notes.splice(i, 1); noteT = noteT || 1; } flushNote(); },
        act: { new: () => { if (S.data.notes.length >= 30) return P.say('30 notes is the most this phone holds.'); S.data.notes.unshift({ t: '', b: '', at: Math.floor(Date.now() / 1000) }); P.open('notes', 0); }, del: (i) => P.sheet({ title: 'Delete this note?', ok: 'Delete', danger: true, fn: () => { S.data.notes.splice(i, 1); clearTimeout(noteT); noteT = null; P.save('notes'); S.stack = []; P.open('notes'); } }) },
    };

    /* ================= Clock ================= */
    const W = { run: null, acc: 0, laps: [] }, T = { end: null, left: 0, set: 300, id: null };
    const swNow = () => W.acc + (W.run ? Date.now() - W.run : 0), swFmt = (ms) => `${mmss(ms / 1000)}.${String(Math.floor(ms / 10) % 100).padStart(2, '0')}`;
    function ring() { T.end = null; T.id = null; T.left = 0; P.notify({ key: 'timer', icon: 'stopwatch', color: 'amber', title: 'Timer', body: 'Time is up.', open: ['clock', 'timer'] }); if (!S.open) toast({ type: 'info', icon: 'stopwatch', title: 'Timer', message: 'Time is up.', duration: 6000 }); else if (P.cur() && P.cur().app === 'clock') P.refresh(); }
    A.clock = {
        name: 'Clock', icon: 'clock', color: 'grey',
        render(body, [page = 'clock']) {
            stopTimers();
            const w = S.world, pad = (n) => String(n).padStart(2, '0');
            const html = { clock: () => `<div class="ph-big"><b id="ck1"></b><span>${new Date().toLocaleDateString('en-US', { weekday: 'long', month: 'long', day: 'numeric' })}</span></div><div class="ph-card"><div class="ph-card-top"><b>Los Santos</b><b id="ck2">${w.hour != null ? `${pad(w.hour)}:${pad(w.minute)}` : '-'}</b></div><p class="ph-p2">${esc([w.weather, w.street].filter(Boolean).join(', '))}</p></div>`,
                stopwatch: () => `<div class="ph-big"><b id="ck1">${swFmt(swNow())}</b></div><div class="ph-keyrow"><button class="pb"${go(W.run ? 'lap' : 'swReset')}>${W.run ? 'Lap' : 'Reset'}</button><button class="pb ${W.run ? 'burn' : 'hot'}"${go('sw')}>${W.run ? 'Stop' : 'Start'}</button></div>${W.laps.map((l, i) => `<div class="ph-rt"><span>Lap ${W.laps.length - i}</span><b>${swFmt(l)}</b></div>`).join('')}`,
                timer: () => `<div class="ph-big"><b id="ck1">${mmss(T.end ? (T.end - Date.now()) / 1000 : T.left || T.set)}</b></div>${T.end || T.left ? '' : `<div class="ph-chips c">${[60, 300, 600, 900, 1800, 3600].map((s) => `<button class="${T.set === s ? 'on' : ''}"${go('tset', s)}>${s / 60} min</button>`).join('')}</div>`}<div class="ph-keyrow"><button class="pb"${go('tcancel')}>Cancel</button><button class="pb ${T.end ? 'burn' : 'hot'}"${go('tgo')}>${T.end ? 'Pause' : 'Start'}</button></div><p class="ph-p">Keeps running when you put the phone away.</p>` }[page]();
            body.innerHTML = `<div class="ph-list">${html}</div>${seg([['clock', 'Clock'], ['stopwatch', 'Stopwatch'], ['timer', 'Timer']], page)}`;
            const draw = () => { const el = $('ck1'); if (!el) return; if (page === 'clock') el.textContent = new Date().toLocaleTimeString('en-US', { hour12: !S.data.settings.h24 }); else if (page === 'stopwatch') el.textContent = swFmt(swNow()); else if (T.end) el.textContent = mmss(Math.ceil((T.end - Date.now()) / 1000)); };
            draw(); every(page === 'stopwatch' ? 50 : 500, draw);
            if (page === 'clock') every(4000, () => post('phoneInfo').then((x) => { if (x && x.hour != null && $('ck2')) { S.world = x; $('ck2').textContent = `${pad(x.hour)}:${pad(x.minute)}`; } }));
        },
        leave: stopTimers,
        act: { seg: (v) => swap(v), sw: () => { if (W.run) { W.acc += Date.now() - W.run; W.run = null; } else W.run = Date.now(); P.refresh(); }, lap: () => { W.laps.unshift(swNow()); W.laps.length = Math.min(20, W.laps.length); P.refresh(); }, swReset: () => { W.acc = 0; W.laps = []; P.refresh(); },
            tset: (s) => { T.set = s; P.refresh(); }, tcancel: () => { clearTimeout(T.id); T.end = null; T.left = 0; P.refresh(); }, tgo: () => { if (T.end) { T.left = (T.end - Date.now()) / 1000; T.end = null; clearTimeout(T.id); } else { const s = T.left || T.set; T.left = 0; T.end = Date.now() + s * 1000; T.id = setTimeout(ring, s * 1000); } P.refresh(); } },
    };

    /* ================= Calculator ================= */
    const C = { cur: '0', prev: null, op: null, fresh: true };
    const eq = () => { const a = C.prev, b = Number(C.cur), r = { '+': a + b, '-': a - b, x: a * b, '/': b === 0 ? NaN : a / b }[C.op]; return Number.isFinite(r) ? String(Math.round(r * 1e8) / 1e8) : 'Error'; };
    const shown = () => { const [i, d] = C.cur.split('.'); return C.cur === 'Error' || C.cur.includes('e') ? C.cur : Number(i).toLocaleString('en-US') + (d != null ? '.' + d : ''); };
    A.calc = {
        name: 'Calculator', icon: 'calculator', color: 'grey',
        render(body) { body.innerHTML = `<div class="ph-calc"><div class="ph-cd"><small>${C.op ? `${num(C.prev)} ${C.op}` : ''}</small><b>${esc(shown())}</b></div><div class="ph-ck">${['C', 'del', '%', '/', '7', '8', '9', 'x', '4', '5', '6', '-', '1', '2', '3', '+', '00', '0', '.', '='].map((k) => `<button class="${'/x-+='.includes(k) ? (k === '=' ? 'eq' : 'op') : ''}"${go('k', k)}>${k === 'del' ? fa('delete-left') : k}</button>`).join('')}</div></div>`; },
        key(e) { const k = { Enter: '=', '*': 'x', Backspace: 'del', c: 'C' }[e.key] || e.key; if (/^(\d|[+\-x/.%=C]|del)$/.test(k)) { A.calc.act.k(k); return true; } return false; },
        act: { k(k) {
            if (C.cur === 'Error' && k !== 'C') { C.cur = '0'; C.fresh = true; }
            if (/^\d+$/.test(k)) { C.cur = C.fresh || C.cur === '0' ? String(Number(k)) : (C.cur + k).slice(0, 13); C.fresh = false; } else if (k === '.') { if (C.fresh) C.cur = '0.'; else if (!C.cur.includes('.')) C.cur += '.'; C.fresh = false; } else if (k === 'C') Object.assign(C, { cur: '0', prev: null, op: null, fresh: true }); else if (k === 'del') { C.cur = C.fresh ? '0' : C.cur.slice(0, -1) || '0'; if (C.cur === '-') C.cur = '0'; } else if (k === '%') { C.cur = String(Number(C.cur) / 100); C.fresh = true; } else if (k === '=') { if (C.op) { C.cur = eq(); C.op = null; C.prev = null; } C.fresh = true; } else { if (C.op && !C.fresh) C.cur = eq(); if (C.cur !== 'Error') { C.prev = Number(C.cur); C.op = k; } C.fresh = true; }
            P.refresh();
        } },
    };

    /* ================= Snake + 2048 ================= */
    const G = { n: 15, s: [], d: [1, 0], next: [1, 0], f: null, on: false, score: 0 };
    const food = () => { do G.f = [Math.floor(Math.random() * G.n), Math.floor(Math.random() * G.n)]; while (G.s.some((p) => p[0] === G.f[0] && p[1] === G.f[1])); };
    const best = (k, v) => { if (v > S.data.settings[k]) { S.data.settings[k] = v; P.save('settings'); } };
    function snakeDraw() { const c = $('phSnake'); if (!c) return; const x = c.getContext('2d'), k = c.width / G.n; x.clearRect(0, 0, c.width, c.width); x.fillStyle = '#f0b43c'; if (G.f) x.fillRect(G.f[0] * k + 3, G.f[1] * k + 3, k - 6, k - 6); G.s.forEach((p, i) => { x.fillStyle = i ? '#08afa2' : '#5fe3d8'; x.fillRect(p[0] * k + 1, p[1] * k + 1, k - 2, k - 2); }); $('phScore').textContent = G.score; $('phBest').textContent = S.data.settings.best; }
    function snakeStep() { if (!G.on) return; G.d = G.next; const h = [G.s[0][0] + G.d[0], G.s[0][1] + G.d[1]], ate = h[0] === G.f[0] && h[1] === G.f[1], tail = ate ? G.s : G.s.slice(0, -1); if (h[0] < 0 || h[1] < 0 || h[0] >= G.n || h[1] >= G.n || tail.some((p) => p[0] === h[0] && p[1] === h[1])) { G.on = false; stopTimers(); best('best', G.score); $('phSnakeB').classList.remove('hidden'); $('phSnakeB').innerHTML = `<b>Game over</b><button class="pb hot"${go('play')}>Play again</button>`; return snakeDraw(); } G.s = [h, ...tail]; if (ate) { G.score += 10; food(); } snakeDraw(); }
    const DIR = { ArrowUp: [0, -1], ArrowDown: [0, 1], ArrowLeft: [-1, 0], ArrowRight: [1, 0], w: [0, -1], s: [0, 1], a: [-1, 0], d: [1, 0] };
    const pad = () => `<div class="ph-dpad"><button${go('turn', 'ArrowUp')}>${fa('caret-up')}</button><button${go('turn', 'ArrowLeft')}>${fa('caret-left')}</button><button${go('turn', 'ArrowDown')}>${fa('caret-down')}</button><button${go('turn', 'ArrowRight')}>${fa('caret-right')}</button></div>`;
    const board = '<div class="ph-t2"><div><span>Score</span><b id="phScore">0</b></div><div><span>Best</span><b id="phBest">0</b></div></div>';
    A.snake = {
        name: 'Snake', icon: 'worm', color: 'green',
        render(body) { body.innerHTML = `<div class="ph-game">${board}<div class="ph-canvas"><canvas id="phSnake" width="450" height="450"></canvas><div id="phSnakeB" class="ph-gb"><b>Snake</b><button class="pb hot"${go('play')}>Play</button></div></div>${pad()}</div>`; G.on = false; snakeDraw(); },
        key(e) { if (DIR[e.key]) { A.snake.act.turn(e.key); return true; } if ((e.key === 'Enter' || e.key === ' ') && !G.on) { A.snake.act.play(); return true; } return false; },
        leave: () => { G.on = false; stopTimers(); best('best', G.score); },
        act: { play: () => { Object.assign(G, { s: [[7, 7], [6, 7], [5, 7]], d: [1, 0], next: [1, 0], on: true, score: 0 }); food(); $('phSnakeB').classList.add('hidden'); stopTimers(); every(125, snakeStep); snakeDraw(); }, turn: (k) => { const d = DIR[k]; if (d[0] !== -G.d[0] || d[1] !== -G.d[1]) G.next = d; } },
    };
    const B = { g: null, score: 0 };
    const spawn = () => { const e = []; B.g.forEach((v, i) => { if (!v) e.push(i); }); if (e.length) B.g[e[Math.floor(Math.random() * e.length)]] = Math.random() < 0.9 ? 2 : 4; };
    const newBoard = () => { B.g = Array(16).fill(0); B.score = 0; spawn(); spawn(); };
    function slide(k, test) {
        const v = DIR[k], g = [...B.g]; let pts = 0;
        for (let l = 0; l < 4; l++) {
            const idx = [0, 1, 2, 3].map((i) => (v[0] ? l * 4 + (v[0] > 0 ? 3 - i : i) : (v[1] > 0 ? 3 - i : i) * 4 + l)), t = idx.map((i) => g[i]).filter(Boolean), out = [];
            while (t.length) { const a = t.shift(); if (t[0] === a) { t.shift(); out.push(a * 2); pts += a * 2; } else out.push(a); }
            idx.forEach((i, n) => { g[i] = out[n] || 0; });
        }
        const moved = g.some((x, i) => x !== B.g[i]);
        if (moved && !test) { B.g = g; B.score += pts; spawn(); best('best2', B.score); }
        return moved;
    }
    A.blocks = {
        name: '2048', icon: 'table-cells-large', color: 'blue',
        render(body) { if (!B.g) newBoard(); const over = !['ArrowUp', 'ArrowDown', 'ArrowLeft', 'ArrowRight'].some((k) => slide(k, true)); body.innerHTML = `<div class="ph-game">${board}<div class="ph-canvas"><div class="ph-2048">${B.g.map((v) => `<div class="v${Math.min(v, 2048)}">${v || ''}</div>`).join('')}</div>${over ? `<div class="ph-gb"><b>No moves left</b><button class="pb hot"${go('again')}>Play again</button></div>` : ''}</div>${pad()}<button class="pb"${go('again')}>New game</button></div>`; $('phScore').textContent = num(B.score); $('phBest').textContent = num(S.data.settings.best2); },
        key(e) { if (DIR[e.key]) { A.blocks.act.turn(e.key); return true; } return false; },
        act: { turn: (k) => { if (slide(k)) P.refresh(); }, again: () => { newBoard(); P.refresh(); } },
    };

    /* ================= Settings ================= */
    A.settings = {
        name: 'Settings', icon: 'gear', color: 'grey',
        render(body) {
            const s = S.data.settings, sw = (k, i, l, h) => `<button class="ph-li"${go('flip', k)}><span class="ph-dir">${fa(i)}</span><div><b>${l}</b>${h ? `<small>${h}</small>` : ''}</div><span class="sw"><input type="checkbox"${s[k] ? ' checked' : ''} tabindex="-1"><i></i></span></button>`, box = body.querySelector('.ph-list'), top = box ? box.scrollTop : 0;
            body.innerHTML = `<div class="ph-list"><div class="ph-me"><div class="ph-avatar">${fa('sim-card')}</div><div><b>${esc(S.number)}</b><small>This SIM</small></div><button class="ph-round"${go('copy', S.number)}>${fa('copy')}</button></div>
                <div class="ph-cap">Sound</div>${sw('sound', 'volume-high', 'Sound', 'Ringtone and text tone')}${sw('dnd', 'moon', 'Do not disturb', 'Texts arrive without a pop-up or sound')}${sw('air', 'plane', 'Airplane mode', 'No calls or texts out. Texts still wait on the SIM')}
                <div class="ph-cap">Display</div><div class="ph-li"><span class="ph-dir">${fa('sun')}</span><div><b>Brightness</b><input type="range" min="25" max="100" value="${s.bright}" data-set="bright"></div></div><div class="ph-li"><span class="ph-dir">${fa('text-height')}</span><div><b>Size</b></div><div class="ph-seg inl">${[[90, 'S'], [100, 'M'], [110, 'L'], [120, 'XL']].map(([v, l]) => `<button class="${s.size === v ? 'on' : ''}"${go('size', v)}>${l}</button>`).join('')}</div></div>${sw('h24', 'clock', '24-hour clock')}${sw('lock', 'lock', 'Lock screen', 'Shows when you take the phone out')}
                <div class="ph-cap">Wallpaper</div><div class="ph-walls">${Array.from({ length: 8 }, (_, i) => `<button class="ph-wall w${i}${s.wall === i ? ' on' : ''}"${go('wall', i)}></button>`).join('')}</div>
                <div class="ph-cap">Blocked numbers</div>${Object.keys(S.data.blocked).map((n) => `<div class="ph-li"><span class="ph-dir">${fa('ban')}</span><div><b>${esc(P.nameOf(n))}</b></div><button class="pb"${go('unblock', n)}>Unblock</button></div>`).join('') || '<p class="ph-p">None.</p>'}
                <div class="ph-cap">SIM</div><p class="ph-p">Burning it destroys the phone, every text, contact and note. Your next burner gets a new number.</p><button class="ph-burn"${go('burn')}>Burn SIM</button></div>`;
            body.querySelector('.ph-list').scrollTop = top;
        },
        act: {
            flip: (k) => { S.data.settings[k] = !S.data.settings[k]; P.save('settings'); P.status(); P.refresh(); }, size: (v) => { S.data.settings.size = v; P.save('settings'); P.status(); P.refresh(); }, wall: (i) => { S.data.settings.wall = i; P.save('settings'); P.status(); P.refresh(); },
            copy, unblock: (n) => { delete S.data.blocked[n]; P.save('blocked'); P.refresh(); },
            burn: () => P.sheet({ title: 'Burn this SIM?', text: 'The phone is destroyed and everything on it is gone for good. Your next burner gets a new number.', ok: 'Burn it', danger: true, fn: () => { P.close(false); post('phoneBurn'); } }),
        },
    };

    // the order on the home screen
    const order = ['street', 'jobs', 'market', 'rep', 'levels', 'notes', 'clock', 'calc', 'snake', 'blocks', 'settings', 'phone', 'messages', 'maps', 'wallet'], copyOf = { ...A };
    Object.keys(A).forEach((k) => delete A[k]);
    order.forEach((k) => { A[k] = copyOf[k]; });
})();
