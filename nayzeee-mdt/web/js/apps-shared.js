// Dispatch, chat, radio, codes, roster, settings: the same for police and EMS.

/* ---------------- shared pieces ---------------- */
async function setStatus(status) { if (await api('dispatch:status', { status })) { S.me.status = status; Shell.me(); Cad.me(); City.w && City.paint(); } else Shell.me(); }
async function askBackup() {
    const r = await form({
        title: 'Request backup', label: 'Send request', fields: [
            { k: 'code', label: 'Urgency', type: 'select', value: '2', options: [['1', 'Code 1, when free'], ['2', 'Code 2, urgent'], ['3', 'Code 3, lights and siren']] },
            { k: 'note', label: 'Note', placeholder: 'What do you need?', max: 240 }],
        submit: v => api('dispatch:backup', { code: +v.code, note: v.note })
    });
    if (r) toast('success', 'Backup requested', 'Your position was sent to every unit on duty.');
}
const mine = c => c.id === S.me.call;
const priorityCls = c => c.priority === 1 ? 'p1' : c.priority === 3 ? 'p3' : '';
const filterCalls = (f, list = S.calls) => list.filter(c => f === 'priority' ? c.priority === 1 : f === 'mine' ? mine(c) : true);
const callSeg = (act, f) => seg(act, [['all', 'All'], ['priority', 'Priority'], ['mine', 'Mine']], f);
const callRow = (c, on) => item({
    act: 'call', v: c.id, on, lead: `<span class="code ${priorityCls(c)}">${esc(c.code || 'Call')}</span>`, title: esc(c.title),
    sub: `${esc(c.street || 'Locating')}, ${ago(c.created)}`,
    end: `${arr(c.units).length ? `<span class="count hot">${arr(c.units).length}</span>` : chip('Unassigned', 'amber')}`
});
const callList = (f, on, list) => filterCalls(f, list).map(c => callRow(c, c.id === on)).join('') || empty('tower-broadcast', f === 'all' ? 'No active calls. New ones show up here the moment they come in.' : 'No calls in this list.');
const callPins = (on, click) => [...S.calls.map(c => callPin(c, c.id === on, () => click?.(c))), ...S.units.filter(u => u.x).map(u => unitPin(u, u.id === S.me.id))];
const chatBubble = m => {
    const own = m.author_id === S.me.id, d = m.data || {};
    const body = m.kind === 'photo' ? thumbs([d.photo]) : m.kind === 'location' ? locCard(d) : `<p class="prose">${esc(m.body)}</p>`;
    return `<div class="msg ${own ? 'own' : ''}" data-id="${m.id}">${own ? '' : avatar(null, m.author, 'sm')}<div class="bub"><div class="row"><b>${own ? 'You' : esc(m.author)}</b><time>${ago(m.created)}</time>${own || can('chat.moderate') ? `<button type="button" data-a="unsend" data-v="${m.id}" title="Delete"><i class="fa-solid fa-xmark"></i></button>` : ''}</div>${body}</div></div>`;
};
const locCard = d => {
    const [px, py] = GMap.share(d.x, d.y), W = 2600;
    return `<div class="loccard"><span class="mm"><img src="img/map-tactical.webp" alt="" style="width:calc(${W}*var(--u));height:calc(${W}*var(--u));left:calc(50% - ${(px * W).toFixed(1)}*var(--u));top:calc(50% - ${(py * W).toFixed(1)}*var(--u))"><i class="fa-solid fa-location-dot"></i></span><div class="row"><span class="grow"><span class="lab">Shared location</span><b>${esc(d.street || 'On the map')}</b></span>${btn('gps', 'Waypoint', 'location-arrow', 'sm primary', d.x + ',' + d.y)}</div></div>`;
};
const chatInput = extra => `<div class="chatbar">${extra || ''}<input class="in" data-msg data-enter="send" placeholder="Message the department" maxlength="500">${btn('send', '', 'paper-plane', 'primary')}</div>`;
async function sendChat(w) {
    const el = $('[data-msg]', w.body), text = el.value.trim();
    if (!text) return;
    el.value = '';
    if (!await api('chat:send', { text, channel: w.s.chan })) el.value = text;
}
function chatLive(w, event, p, list, box) {
    if (event === 'chat' && (p.channel || 'main') !== (w.s.chan || 'main')) return;
    if (event === 'chat') list.push(p); else { const i = list.findIndex(m => m.id === p); if (i >= 0) list.splice(i, 1); }
    draw(w, list.map(chatBubble).join('') || empty('comments', 'No messages yet.'), box);
    const el = $(`[data-p="${box}"]`, w.body); if (el) el.scrollTop = el.scrollHeight;
}
const toBottom = (w, box) => { const el = $(`[data-p="${box}"]`, w.body); if (el) el.scrollTop = el.scrollHeight; };
Common.unsend = (w, id) => api('chat:delete', { id: +id });

async function newCall(pos) {
    const r = await form({
        title: 'New call', label: 'Send to units', fields: [
            { k: 'code', label: 'Code', span: 2, max: 12, placeholder: '10-31' }, { k: 'title', label: 'What is happening', span: 4, max: 90 },
            { k: 'priority', label: 'Priority', type: 'select', span: 3, value: '2', options: [['1', 'High'], ['2', 'Normal'], ['3', 'Low']] },
            { k: 'service', label: 'Send to', type: 'select', span: 3, value: S.service, options: [['police', 'Police'], ['ems', 'EMS'], ['all', 'Police and EMS']] },
            { k: 'message', label: 'Details', type: 'area', max: 400, h: 90 }],
        submit: v => api('dispatch:create', { ...v, priority: +v.priority, x: pos?.x, y: pos?.y })
    });
    if (r) toast('success', 'Call created', pos ? 'Placed where you clicked on the map.' : 'Placed at your position.');
}

/* ---------------- dispatch ---------------- */
app('chat', {
    title: 'Team chat', sub: 'Department messages', icon: 'comments', group: 'Operations', perm: 'chat.use',
    async load(w) {
        const s = w.s, r = await api('chat:history', { channel: s.chan || 'main' });
        if (!r) { if (s.chan && s.chan !== 'main') { s.chan = 'main'; return this.load(w); } return; }
        s.chan = r.channel || 'main'; s.chans = arr(r.channels); s.list = arr(r.messages); s.online = arr(r.online); (s.unread = s.unread || {})[s.chan] = 0;
        const ch = s.chans.find(c => c.id === s.chan) || { label: 'Department' };
        draw(w, `<div class="grid fill" style="grid-template-columns:calc(260*var(--u)) minmax(0,1fr)"><div class="stackv"><section class="panel" style="flex:none"><header><h3>Channels</h3></header><div data-p="chans" style="padding-bottom:calc(2*var(--u))"></div></section>${panel('On shift', `<div class="scroll">${s.online.map(u => item({ tag: 'div', lead: avatar(u.photo, u.name, 'sm'), title: esc(u.name), sub: esc(u.grade), end: `<span class="dot ${statusOf(u.status).tone}"></span>` })).join('') || empty('users', 'Nobody is on duty.')}</div>`, { count: s.online.length, cls: 'grow' })}</div>
            <section class="panel"><header><h3>${esc(ch.label)}</h3><span class="grow"></span><span class="small muted">${ch.grade ? `Rank ${ch.grade} and up` : 'Everyone in your service can read this'}</span></header><div class="scroll chat" data-p="msgs">${s.list.map(chatBubble).join('') || empty('comments', 'No messages yet.')}</div>
            ${chatInput(Env.remote ? '' : btn('snap', '', 'camera') + btn('loc', '', 'location-dot'))}</section></div>`);
        this.chans(w); toBottom(w, 'msgs');
    },
    chans(w) { draw(w, w.s.chans.map(c => item({ act: 'chan', v: c.id, on: c.id === w.s.chan, lead: `<span class="tile"><i class="fa-solid fa-${esc(c.icon || 'hashtag')}"></i></span>`, title: esc(c.label), end: (w.s.unread[c.id] ? `<em class="count hot">${w.s.unread[c.id]}</em>` : '') + (c.grade ? '<i class="fa-solid fa-lock muted small"></i>' : '') })).join(''), 'chans'); },
    live(w, e, p) {
        if (!w.s.list || (e !== 'chat' && e !== 'chat:delete')) return;
        const ch = p?.channel || 'main';
        if (e === 'chat' && ch !== w.s.chan) { w.s.unread[ch] = (w.s.unread[ch] || 0) + 1; return this.chans(w); }
        chatLive(w, e, p, w.s.list, 'msgs');
    },
    on: {
        send: sendChat,
        chan(w, id) { w.s.chan = id; w.app.load(w); },
        async snap(w) { const chan = w.s.chan, p = await pickPhoto('Chat photo'); if (p) api('chat:send', { photo: p, channel: chan }); },
        async loc(w) { const p = await native('where'); if (p?.street !== undefined) api('chat:send', { location: true, street: p.street, channel: w.s.chan }); }
    }
});

/* ---------------- radio ---------------- */
app('radio', {
    title: 'Radio', get sub() { return S.service === 'ems' ? 'Channels and medics on air' : 'Channels and officers on air'; }, icon: 'walkie-talkie', group: 'Operations', perm: 'radio.use', refresh: 'radio',
    async load(w) {
        const r = await api('radio:board');
        if (!r) return;
        r.channels = arr(r.channels).map(c => ({ ...c, members: arr(c.members) })); r.idle = arr(r.idle);
        w.s.r = r;
        const q = w.s.q || '';
        draw(w, `<div class="grid fill" style="grid-template-columns:calc(250*var(--u)) minmax(0,1fr)"><section class="panel"><header><h3>Radio</h3><span class="grow"></span>${chip(r.mine ? 'On air' : 'Off air', r.mine ? 'green' : '')}</header><div class="scroll stackv" style="padding:calc(14*var(--u))">
            <div class="freq"><b>${r.mine ? (+r.mine).toFixed(1) : '---.-'}</b><span>MHz</span><p class="small sec">${r.mine ? esc(r.channels.find(c => Math.abs(c.freq - r.mine) < .01)?.label || '') : 'Join a channel to go on air'}</p>${r.mine ? btn('tune', 'Leave channel', 'right-from-bracket', 'sm block', 0) : ''}</div>
            <div class="stats">${stat('Channels', r.channels.length)}${stat('On air', r.onAir)}</div>
            <div><span class="lab">Your authority</span><b>${esc(r.boss ? 'Command' : r.grade)}</b><p class="sec small">${r.boss ? 'You can move anyone.' : r.canMove ? 'You can move ranks below yours.' : 'You can move yourself.'}</p></div>
            ${r.canMove || r.boss ? '<p class="sec small" style="line-height:1.6">Drag someone onto a channel to move them, or use the arrows. A lock means they hold your rank or higher.</p>' : ''}
            ${r.provider === 'none' ? '<p class="amber small">No radio script is running on this server.</p>' : ''}</div></section>
            <section class="panel"><header><h3>Channels</h3><span class="count">${r.channels.length}</span><span class="grow"></span><div style="width:calc(230*var(--u))">${find(S.service === 'ems' ? 'Find a medic' : 'Find an officer', q)}</div></header><div class="scroll chans" data-s="ch" data-p="chans"></div></section></div>`);
        this.paint(w);
    },
    paint(w) {
        const { r } = w.s, q = (w.s.q || '').toLowerCase();
        const person = m => `<div class="item hover ${m.locked ? '' : 'drag'} ${q && !m.name.toLowerCase().includes(q) ? 'dim' : ''}" data-id="${esc(m.id)}">${avatar(m.photo, m.name, 'sm')}<span class="grow"><b>${esc(m.name)}</b><span class="sub">${esc([m.callsign, m.grade].filter(Boolean).join(', '))}</span></span>${m.you ? chip('You', 'teal') : ''}${m.locked ? '<i class="fa-solid fa-lock muted" title="Above your authority"></i>' : btn('pick', '', 'right-left', 'sm', m.id)}</div>
            ${w.s.pick === m.id ? `<div class="moveto"><span class="lab">Move to</span><div class="row wrap">${r.channels.map(c => `<button type="button" class="chip" data-a="move" data-v="${esc(m.id)}|${c.freq}">${esc(c.label)}</button>`).join('')}<button type="button" class="chip" data-a="move" data-v="${esc(m.id)}|0">Off air</button></div></div>` : ''}`;
        draw(w, r.channels.map(c => { const on = Math.abs(c.freq - r.mine) < .01; return `<div class="chan ${on ? 'on' : ''}" data-freq="${c.freq}"><header><span class="tile num" style="width:auto;min-width:calc(46*var(--u));padding:0 calc(6*var(--u));font-weight:700;font-size:calc(13*var(--u))">${(+c.freq).toFixed(1)}</span><span class="grow"><b class="cut" style="display:block">${esc(c.label)}</b><span class="small sec">${c.members.length} on air</span></span>${on ? chip('Connected', 'teal') : btn('tune', 'Join', '', 'sm primary', c.freq)}</header>${c.members.map(person).join('') || '<div class="item muted">Nobody here</div>'}</div>`; }).join('')
            + (r.idle.length ? `<div class="chan" data-freq="0"><header><span class="tile" style="filter:grayscale(1)"><i class="fa-solid fa-volume-xmark"></i></span><span class="grow"><b>Off air</b><br><span class="small sec">${r.idle.length} on duty</span></span></header>${r.idle.map(person).join('')}</div>` : ''), 'chans');
        $$('.item.drag', w.body).forEach(el => el.addEventListener('pointerdown', e => this.grab(w, el, e)));
    },
    grab(w, el, e) {
        if (e.target.closest('button')) return;
        e.preventDefault();
        let ghost, over; const sx = e.clientX, sy = e.clientY, b = el.getBoundingClientRect();
        const move = ev => {
            if (!ghost) { if (Math.hypot(ev.clientX - sx, ev.clientY - sy) < 5) return; ghost = el.cloneNode(true); ghost.classList.add('ghost'); ghost.style.width = b.width + 'px'; document.body.appendChild(ghost); el.classList.add('dim'); }
            ghost.style.left = ev.clientX - (sx - b.left) + 'px'; ghost.style.top = ev.clientY - (sy - b.top) + 'px';
            const t = document.elementFromPoint(ev.clientX, ev.clientY)?.closest?.('.chan');
            if (t !== over) { over?.classList.remove('over'); over = t; over?.classList.add('over'); }
        };
        const up = () => {
            removeEventListener('pointermove', move); removeEventListener('pointerup', up);
            ghost?.remove(); el.classList.remove('dim'); over?.classList.remove('over');
            if (ghost && over && w.el?.contains(over) && over !== el.closest('.chan')) this.on.move(w, el.dataset.id + '|' + over.dataset.freq);
        };
        addEventListener('pointermove', move); addEventListener('pointerup', up);
    },
    live(w, e) { if (e === 'radio' || e === 'units') this.load(w); },
    input: { q(w, v) { w.s.q = v; w.app.paint(w); } },
    on: {
        async tune(w, f) { if (await api('radio:set', { freq: +f })) setTimeout(() => w.app.load(w), 320); },
        pick(w, id) { w.s.pick = w.s.pick === id ? null : id; w.app.paint(w); },
        async move(w, v) { const i = v.lastIndexOf('|'), r = await api('radio:set', { id: v.slice(0, i), freq: +v.slice(i + 1) }); w.s.pick = null; if (r) toast('success', null, r.label ? 'Moved to ' + r.label + '.' : 'Taken off the radio.'); setTimeout(() => w.app.load(w), 320); }
    }
});

/* ---------------- reference and department ---------------- */
app('codes', {
    title: 'Radio codes', sub: 'Quick reference', icon: 'list-ol', group: 'Department',
    load(w) { draw(w, `<div class="stackv fill"><div class="row">${find('Code or meaning')}</div><div class="scroll codes" data-p="list"></div></div>`); this.input.q(w, ''); },
    input: { q(w, v) { draw(w, arr(S.cfg.codes).filter(c => c.join(' ').toLowerCase().includes(v.toLowerCase())).map(c => `<div class="stat row"><span class="code">${esc(c[0])}</span><span>${esc(c[1])}</span></div>`).join('') || empty('list-ol', 'No code with that text.'), 'list'); } }
});

app('staff', {
    get title() { return S.service === 'ems' ? 'Medics' : 'Officers'; }, sub: 'Roster and personal files', icon: 'id-badge', group: 'Department', perm: 'staff.view',
    async load(w, a = {}) {
        if (!w.s.ready) { w.s.ready = true; draw(w, split(this.title, '')); draw(w, find('Name, callsign or rank'), 'tools'); }
        await this.pull(w); if (a.id) this.show(w, a.id);
    },
    async pull(w) { w.s.l = arr(await api('staff:list')); this.rows(w); },
    rows(w) {
        const q = (w.s.q || '').toLowerCase(), l = w.s.l.filter(p => [p.name, p.callsign, p.grade, p.short].join(' ').toLowerCase().includes(q)).sort((a, b) => b.onDuty - a.onDuty);
        draw(w, String(l.length), 'n');
        draw(w, l.map(p => { const st = statusOf(p.status); return item({ act: 'pick', v: p.id, on: p.id === w.s.id, lead: avatar(p.photo, p.name), title: esc(p.name), sub: esc([p.callsign, p.short, p.grade].filter(Boolean).join(', ')), end: p.onDuty ? chip(st.label, st.tone) : `<span class="muted small">${p.online ? 'Off duty' : ago(p.seen)}</span>` }); }).join('') || empty('users', 'Nobody with that name.'), 'list');
    },
    async show(w, id) {
        const p = await api('staff:get', { id }); if (!p) return; w.s.id = id; w.s.p = p; this.rows(w); const st = statusOf(p.status), K = { commendation: ['award', 'Commendation', 'green'], training: ['graduation-cap', 'Training', 'blue'], warning: ['triangle-exclamation', 'Warning', 'amber'] };
        detail(w, `<div class="hero">${avatar(p.photo, p.name, 'lg')}<div class="grow"><div class="row wrap"><h1>${esc(p.name)}</h1>${p.onDuty ? chip(st.label, st.tone) : chip('Off duty')}</div>${kv({ Callsign: p.callsign, Rank: p.grade, Department: p.dept, 'Last seen': p.onDuty ? '' : ago(p.seen) })}</div>${id === S.me.id || can('staff.manage') ? btn('edit', 'Callsign and photo', 'pen', 'sm') : ''}</div>
            <div class="stats">${stat('Hours in total', Math.floor(p.minutes / 60))}${stat('Last 14 days', Math.floor(p.twoWeeks / 60) + ' h')}${arr(p.work).map(([l, n]) => stat(l, n, '30 days')).join('')}</div>
            <div class="grid" style="flex:1;grid-template-columns:minmax(0,1.2fr) minmax(0,1fr)"><div class="stackv"><section class="panel" style="flex:none"><header><h3>Hours on shift</h3></header>${columns(arr(p.days).map(m => Math.round(m / 6) / 10), i => i % 2 ? '' : new Date(Date.now() - (13 - i) * 864e5).toLocaleDateString('en-US', { day: 'numeric' }), i => new Date(Date.now() - (13 - i) * 864e5).toLocaleDateString('en-US', { month: 'short', day: 'numeric' }))}</section>
                ${panel('Certificates', pad(`<div class="row wrap">${arr(S.cfg.certs).map(c => { const on = arr(p.certs).includes(c); return p.canFile ? `<button type="button" class="chip ${on ? 'on' : ''}" data-a="cert" data-v="${esc(c)}">${esc(c)}</button>` : on ? chip(c, 'teal') : ''; }).join('') || '<span class="muted">None yet.</span>'}</div>`), { cls: 'grow' })}</div>
                ${panel('File', `<div class="scroll">${arr(p.notes).map(n => { const [i, l, t] = K[n.kind] || K.training; return `<div class="note1"><span class="tile ${t}"><i class="fa-solid fa-${i}"></i></span><div class="grow"><div class="row"><b class="grow">${l}</b><time class="muted small">${ago(n.created)}</time></div><p class="prose">${esc(n.text)}</p><span class="muted small">${esc(n.author)}</span></div></div>`; }).join('') || empty('award', 'Nothing in this file yet.')}</div>`, { count: arr(p.notes).length, right: p.canFile ? btn('add', 'Add', 'plus', 'sm') : '' })}</div>`);
    },
    live(w, e) { if (e === 'units' && w.s.l && !w.body.contains(document.activeElement)) this.pull(w); },
    input: { q(w, v) { w.s.q = v; w.app.rows(w); } },
    on: {
        pick: (w, id) => w.app.show(w, id),
        async edit(w) { if (await editStaff(w.s.p)) { await w.app.pull(w); w.app.show(w, w.s.id); } },
        async cert(w, c) { const p = w.s.p, l = arr(p.certs); if (await api('staff:file', { id: p.id, certs: l.includes(c) ? l.filter(x => x !== c) : [...l, c] })) w.app.show(w, p.id); },
        async add(w) { if (await form({ title: 'Add to file', label: 'Add', fields: [{ k: 'kind', label: 'Kind', type: 'select', options: [['commendation', 'Commendation, everyone sees it'], ['training', 'Training'], ['warning', 'Warning']] }, { k: 'text', label: 'Text', type: 'area', h: 120, max: 1000 }], submit: v => api('staff:file', { id: w.s.p.id, ...v }) })) w.app.show(w, w.s.id); }
    }
});
async function editStaff(p) {
    const r = await form({
        title: p.name, fields: [{ k: 'callsign', label: 'Callsign', value: p.callsign || '', max: 12, placeholder: '2-L-14' }, { k: 'photos', label: 'Profile photo', type: 'photos', value: p.photo ? [p.photo] : [] }],
        submit: v => api('staff:update', { id: p.id, callsign: v.callsign, photo: v.photos[v.photos.length - 1] })
    });
    if (r && p.id === S.me.id) { const me = arr(await api('staff:list', {}, true)).find(x => x.id === p.id); if (me) { S.me.callsign = me.callsign; S.me.photo = me.photo; Shell.me(); } }
    return r;
}

app('settings', {
    title: 'Settings', sub: 'This device', icon: 'gear', group: 'Department',
    load(w) {
        const c = w.s.code;
        draw(w, `<div class="grid" style="grid-template-columns:1fr 1fr;align-items:start">
            ${panel('Your profile', `<div style="padding:calc(16*var(--u))" class="stackv"><div class="row">${avatar(S.me.photo, S.me.name)}<span class="grow"><b>${esc(S.me.name)}</b><br><span class="sec small">${esc(S.me.grade)}</span></span>${can('staff.view') ? btn('me', 'Edit', 'pen', 'sm') : ''}</div>
                <div><span class="lab">Map</span>${seg('map', S.cfg.map.styles.map(s => [s.id, s.label]), Prefs.get('map', S.cfg.map.default))}</div><div>${btn('reset', 'Reset layout', 'arrow-rotate-left', 'sm')}</div></div>`)}
            ${S.cfg.remote && !Env.remote ? panel('Browser access', `<div style="padding:calc(16*var(--u))" class="stackv"><p class="sec" style="line-height:1.6">Use this MDT in a normal browser, on a second screen or your phone, while you stay in the city.</p>
                ${c ? `<div><span class="lab">Open this address</span><p class="prose teal">${esc(c.url || 'http://your-server-ip:30120/' + RES + '/')}</p></div><div><span class="lab">One-time code, ${c.minutes} minutes</span><b class="num" style="font-size:calc(30*var(--u));letter-spacing:.1em">${esc(c.code)}</b></div>` : ''}
                <div class="row">${btn('code', c ? 'New code' : 'Get a code', 'key', 'primary')}${btn('revoke', 'Sign out browsers', 'right-from-bracket', 'danger')}</div></div>`) : ''}</div>`);
    },
    on: {
        map(w, v) { Prefs.set('map', v); GMap.style = v; w.app.load(w); },
        reset() { for (const k of ['dock-' + S.service, 'tabs-' + S.service, 'sheetw', 'mode', 'layers', 'recent-' + S.service]) Prefs.set(k, undefined); [...Shell.wins].forEach(x => Shell.close(x)); Shell.mode = 'side'; Shell.nav(); City.w && (City.w.s.layers = { units: true, calls: true, zones: true }, City.paint()); },
        me() { editStaff(S.me); },
        async code(w) { const r = await api('remote:code'); if (r) { w.s.code = r; w.app.load(w); } },
        async revoke(w) { if (await api('remote:revoke')) { w.s.code = null; w.app.load(w); toast('success', null, 'Every browser is signed out.'); } }
    }
});
