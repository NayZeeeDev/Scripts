// Dispatch, chat, radio, codes, roster, settings: the same for police and EMS.

/* ---------------- shared pieces ---------------- */
async function setStatus(status) { if (await api('dispatch:status', { status })) { S.me.status = status; Shell.me(); Cad.me(); } else Shell.me(); }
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
app('dispatch', {
    title: 'Dispatch', sub: 'Calls and live map', icon: 'tower-broadcast', group: 'Operations', perm: 'dispatch.view', badge: () => S.calls.length,
    async load(w, a) {
        const s = w.s;
        s.f = s.f || 'all';
        if (!s.map) {
            draw(w, `<div class="grid fill" style="grid-template-columns:calc(330*var(--u)) minmax(0,1fr) calc(290*var(--u))">
                <section class="panel"><header><h3>Calls</h3><span class="count" data-p="n"></span><span class="grow"></span><span data-p="seg"></span></header><div class="scroll" data-p="list"></div></section>
                <div class="panel" style="position:relative"><div data-map style="flex:1"></div><div class="mapbar">${can('dispatch.create') ? btn('new', 'New call', 'plus', 'primary') : ''}</div></div>
                <div class="stackv fill"><div data-p="side" class="stackv" style="flex:1"></div>${can('radio.use') ? '<div data-p="radio" class="quickradio"></div>' : ''}</div></div>`);
            this.radio(w);
            s.map = new GMap($('[data-map]', w.body), { style: Prefs.get('map'), onPick: (x, y) => s.placing && (s.placing = false, newCall({ x, y })) });
        }
        const r = await api('dispatch:board');
        if (!r) return;
        S.calls = arr(r.calls); S.units = arr(r.units); s.others = arr(r.others);
        if (a.call) { s.id = a.call; }
        this.paint(w);
        const c = S.calls.find(x => x.id === s.id);
        if (c && a.call) s.map.go(c.x, c.y, 9);
    },
    async radio(w) { if (!can('radio.use')) return; const r = await api('radio:board', {}, true); if (r) draw(w, panel('Radio', `<div class="scroll">${channelRows(r)}</div>`, { right: chip(r.mine ? freq(r.mine) + ' MHz' : 'Off air', r.mine ? 'green' : '') }), 'radio'); },
    paint(w) {
        const s = w.s;
        const c = S.calls.find(x => x.id === s.id);
        if (!c) s.id = null;
        draw(w, String(S.calls.length), 'n');
        draw(w, callSeg('filter', s.f), 'seg');
        draw(w, callList(s.f, s.id), 'list');
        const on = arr(c?.units).some(u => u.id === S.me.id);
        const free = S.units.filter(u => !arr(c?.units).some(x => x.id === u.id));
        const units = S.units.map(u => { const st = statusOf(u.status); return item({ tag: 'div', lead: avatar(u.photo, u.name, 'sm'), title: esc(u.name), sub: esc([u.callsign, u.grade].filter(Boolean).join(', ')), end: chip(st.label, st.tone) }); }).join('') || empty('users', 'Nobody is on duty.');
        draw(w, c ? `<section class="panel" style="flex:1"><header><span class="code ${priorityCls(c)}">${esc(c.code || 'Call')}</span><span class="grow"></span>${btn('call', '', 'xmark', 'sm', '')}</header><div class="scroll in-pad stackv" style="padding:calc(14*var(--u))" data-s="call">
                <div><b style="font-size:calc(15*var(--u));font-weight:700">${esc(c.title)}</b><div class="small sec">${esc(c.street || '')}</div></div>
                ${c.message ? `<p class="prose">${esc(c.message)}</p>` : ''}
                ${kv({ Priority: ['', 'High', 'Normal', 'Low'][c.priority], Received: ago(c.created), Caller: c.caller })}
                ${c.plate ? `<button type="button" class="plate" style="align-self:flex-start" data-a="vehicle" data-v="${esc(c.plate)}">${esc(c.plate)}</button>` : ''}
                <div class="row">${on ? btn('leave', 'Leave call', 'right-from-bracket', 'grow') : btn('respond', 'Respond', 'location-arrow', 'primary grow', c.id)}${btn('gps', '', 'location-dot', '', c.x + ',' + c.y)}</div>
                <div><span class="lab">Units on this call</span>${arr(c.units).map(u => `<div class="row" style="padding:calc(4*var(--u)) 0"><span class="dot ${statusOf(u.status).tone}"></span><span class="grow cut">${esc([u.callsign, u.name].filter(Boolean).join(' '))}</span><span class="small sec">${esc(statusOf(u.status).label)}</span>${can('dispatch.assign') && u.id !== S.me.id ? btn('assign', '', 'xmark', 'sm', u.id) : ''}</div>`).join('') || '<span class="sec">None yet.</span>'}
                ${can('dispatch.assign') && free.length ? `<select class="in" style="margin-top:calc(8*var(--u))" data-a="assign">${opts([['', 'Assign a unit'], ...free.map(u => [u.id, [u.callsign, u.name].filter(Boolean).join(' ')])], '')}</select>` : ''}</div>
                <div><span class="lab">Notes</span>${arr(c.notes).map(n => `<p style="margin-bottom:calc(6*var(--u))"><b style="font-weight:600">${esc(n.by)}</b> <span class="muted small">${clock(n.at)}</span><br><span class="sec">${esc(n.text)}</span></p>`).join('')}<div class="row"><input class="in" data-note data-enter="note" placeholder="Add a note" maxlength="240">${btn('note', '', 'plus')}</div></div>
                ${can('dispatch.close') ? btn('close', 'Close call', 'check', 'block') : ''}</div></section>`
            : panel('Units on duty', `<div class="scroll" data-s="units">${units}</div>`, { count: S.units.length, cls: 'grow' }) + (arr(s.others).length ? panel(S.service === 'police' ? 'EMS' : 'Police', `<div class="scroll" style="max-height:calc(200*var(--u))">${arr(s.others).map(u => item({ tag: 'div', title: esc(u.name), sub: esc(u.grade), end: chip(statusOf(u.status).label, statusOf(u.status).tone) })).join('')}</div>`, { count: s.others.length }) : ''), 'side');
        s.map.set(callPins(s.id, c => { s.id = c.id; this.paint(w); }));
    },
    leave(w) { w.s.map?.destroy(); },
    live(w, e) {
        if (!w.s.map) return;
        if (e === 'radio') return this.radio(w);
        if (e === 'pos') w.s.map.set(callPins(w.s.id, c => { w.s.id = c.id; this.paint(w); }));
        else if (/^call|^units/.test(e) && !w.body.querySelector('input:focus')) this.paint(w);
    },
    on: {
        filter(w, v) { w.s.f = v; w.app.paint(w); },
        call(w, v) { w.s.id = +v || null; w.app.paint(w); const c = S.calls.find(x => x.id === w.s.id); if (c) w.s.map.go(c.x, c.y); },
        new(w) { w.s.placing = true; toast('info', 'New call', 'Click the map where it is happening.'); },
        async respond(w, id) { if (await api('dispatch:respond', { id: +id })) w.app.paint(w); },
        async tune(w, f) { if (await api('radio:set', { freq: +f })) setTimeout(() => w.app.radio(w), 320); },
        leave: () => api('dispatch:leave'),
        assign(w, unit) { if (unit) api('dispatch:assign', { id: w.s.id, unit }); },
        async note(w) { const el = $('[data-note]', w.body); if (await api('dispatch:note', { id: w.s.id, text: el.value })) { el.blur(); w.app.paint(w); } },
        async close(w) { if (await ask('Close call', 'Units on it go back to available.', 'Close call', false)) api('dispatch:close', { id: w.s.id }); }
    }
});

/* ---------------- department chat ---------------- */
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
    get title() { return S.service === 'ems' ? 'Medics' : 'Officers'; }, sub: 'Department roster', icon: 'id-badge', group: 'Department', perm: 'staff.view',
    async load(w) { w.s.list = arr(await api('staff:list')); draw(w, `<div class="stackv fill"><div class="row">${find('Name, callsign or rank')}</div>${`<section class="panel" style="flex:1"><div class="scroll" data-p="list"></div></section>`}</div>`); this.input.q(w, ''); },
    input: {
        q(w, v) {
            w.s.q = v;
            draw(w, w.s.list.filter(p => [p.name, p.callsign, p.grade, p.short].join(' ').toLowerCase().includes(v.toLowerCase())).map(p => { const st = statusOf(p.status); return item({
                tag: 'div', lead: avatar(p.photo, p.name), title: esc(p.name), sub: esc([p.short, p.grade].filter(Boolean).join(', ')),
                end: `<span class="sec small num" style="width:calc(110*var(--u))">${Math.floor(p.minutes / 60)}h on duty</span><span style="width:calc(80*var(--u))">${p.callsign ? chip(p.callsign, 'teal') : ''}</span><span style="width:calc(110*var(--u));text-align:right">${p.onDuty ? chip(st.label, st.tone) : `<span class="muted small">${p.online ? 'Off duty' : ago(p.seen)}</span>`}</span>${p.id === S.me.id || can('staff.manage') ? btn('edit', '', 'pen', 'sm', p.id) : ''}`
            }); }).join('') || empty('users', 'Nobody with that name.'), 'list');
        }
    },
    live(w, e) { if (e === 'units' && w.s.list && !w.body.contains(document.activeElement)) this.load(w); },
    on: { edit(w, id) { editStaff(w.s.list.find(p => p.id === id)).then(r => r && w.app.load(w)); } }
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
                <div><span class="lab">Map</span>${seg('map', S.cfg.map.styles.map(s => [s.id, s.label]), Prefs.get('map', S.cfg.map.default))}</div><div>${btn('reset', 'Reset desktop', 'arrow-rotate-left', 'sm')}</div></div>`)}
            ${S.cfg.remote && !Env.remote ? panel('Browser access', `<div style="padding:calc(16*var(--u))" class="stackv"><p class="sec" style="line-height:1.6">Use this MDT in a normal browser, on a second screen or your phone, while you stay in the city.</p>
                ${c ? `<div><span class="lab">Open this address</span><p class="prose teal">${esc(c.url || 'http://your-server-ip:30120/' + RES + '/')}</p></div><div><span class="lab">One-time code, ${c.minutes} minutes</span><b class="num" style="font-size:calc(30*var(--u));letter-spacing:.1em">${esc(c.code)}</b></div>` : ''}
                <div class="row">${btn('code', c ? 'New code' : 'Get a code', 'key', 'primary')}${btn('revoke', 'Sign out browsers', 'right-from-bracket', 'danger')}</div></div>`) : ''}</div>`);
    },
    on: {
        map(w, v) { Prefs.set('map', v); GMap.style = v; w.app.load(w); },
        reset() { Prefs.set('pins-' + S.service, undefined); const l = [...Shell.wins]; l.forEach(x => Shell.close(x)); Shell.open('home'); },
        me() { editStaff(S.me); },
        async code(w) { const r = await api('remote:code'); if (r) { w.s.code = r; w.app.load(w); } },
        async revoke(w) { if (await api('remote:revoke')) { w.s.code = null; w.app.load(w); toast('success', null, 'Every browser is signed out.'); } }
    }
});
