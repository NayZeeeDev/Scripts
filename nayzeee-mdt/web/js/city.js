// The live city map behind everything: calls, units, zones, pursuits, plate trails. Used by the tablet and the CAD.
const City = {
    id: 'city', w: null,
    mount(root) {
        const w = this.w = { id: 'city', app: this, body: root, el: root, s: { f: 'all', t: 'call', layers: Prefs.get('layers', { units: true, calls: true, zones: true }), zones: [], pursuits: [], news: [], unread: 0 } };
        root.innerHTML = `<div data-map class="citymap"></div><div class="vig"></div><div class="readout" data-p="read"></div><div class="layers" data-p="layers"></div>
            <aside class="side"><nav data-p="tabs"></nav><div class="sidebody stackv" data-p="side"></div></aside><section class="ribbon"><header data-p="rhead"></header><div class="strip" data-p="calls"></div></section>`;
        w.s.map = new GMap($('[data-map]', root), { style: Prefs.get('map'), onPick: (x, y) => this.picked(x, y) });
        w.s.map.pad = (this.padding || 384) * U(); w.s.map.zoomTo(3.8);
        if (!root.dataset.bound) { root.dataset.bound = 1; bind({ get app() { return City; }, get s() { return City.w.s; }, get body() { return City.w.body; } }, root); root.addEventListener('pointermove', e => this.hover(e)); }
        return this.load();
    },
    unmount() { this.w?.s.map.destroy(); this.w = null; },
    pad(n) { this.padding = n; const m = this.w?.s.map; if (m) { m.pad = n * U(); m.draw(); } },
    pursuits() { return this.w?.s.pursuits || []; },
    async load() {
        const w = this.w; this.paint();
        if (!can('dispatch.view')) return;
        const [r, x] = await Promise.all([api(S.service === 'ems' ? 'ems:home' : 'police:home'), api('city:extra', {}, true)]);
        if (!r || this.w !== w) return;
        const s = w.s;
        S.calls = arr(r.calls); S.units = arr(r.units); s.warrants = arr(r.warrants); s.bolos = arr(r.bolos); s.drafts = arr(r.drafts); s.recent = arr(r.recent); s.list = r.chat ? arr(r.chat) : null;
        if (x) { s.zones = arr(x.zones); s.pursuits = arr(x.pursuits).map(p => ({ ...p, trail: arr(p.trail) })); s.news = arr(x.bulletins); }
        const me = S.units.find(u => u.id === S.me.id); if (me?.x) { s.map.go(me.x, me.y, 3.8); }
        s.id = s.id || S.me.call; this.paint(); this.pane(); Shell.nav();
    },
    paint() {
        const w = this.w, s = w.s, free = S.calls.filter(c => !arr(c.units).length).length, ems = S.service === 'ems';
        const big = [[S.calls.length, 'Active calls', free ? free + ' unassigned' : 'All covered'], [S.calls.filter(c => c.priority === 1).length, 'Priority', ''], [S.units.length, 'On shift', `${S.units.filter(u => u.call).length} on a call`], ems ? [arr(s.drafts).length, 'To sign', ''] : [arr(s.warrants).length + arr(s.bolos).length, 'Wanted', '']];
        draw(w, big.map(([n, l, t]) => `<div><b>${n}</b><span>${l}</span>${t ? `<em>${t}</em>` : ''}</div>`).join(''), 'read');
        const L = [['units', 'Units', 'location-arrow'], ['calls', 'Calls', 'phone'], ['zones', 'Zones', 'draw-polygon'], !ems && can('cctv.view') && ['cams', 'Cameras', 'video'], ['heat', 'Hot spots', 'fire']].filter(Boolean);
        draw(w, L.map(([k, l, i]) => `<button type="button" class="ly ${s.layers[k] ? 'on' : ''}" data-a="layer" data-v="${k}"><i class="fa-solid fa-${i}"></i>${l}</button>`).join('') + (can('map.draw') ? `<button type="button" class="ly add" data-a="zone"><i class="fa-solid fa-plus"></i>Draw zone</button>` : ''), 'layers');
        draw(w, `<b>Calls</b>${callSeg('filter', s.f)}<span class="grow"></span>${can('dispatch.create') ? btn('newcall', 'New call', 'plus', 'sm') : ''}`, 'rhead');
        draw(w, filterCalls(s.f).map(c => `<button type="button" class="cc ${c.priority === 1 ? 'hot' : ''} ${c.id === s.id ? 'on' : ''} ${c.id === S.me.call ? 'mine' : ''}" data-a="call" data-v="${c.id}"><span class="row"><span class="code ${priorityCls(c)}">${esc(c.code || 'Call')}</span><time>${ago(c.created)}</time><span class="grow"></span>${arr(c.units).length ? `<span class="us"><i class="fa-solid fa-user"></i>${arr(c.units).length}</span>` : '<span class="us amber">Unassigned</span>'}</span><b class="cut">${esc(c.title)}</b><span class="sec small cut">${esc(c.street || 'Locating')}</span></button>`).join('') || `<p class="none">${s.f === 'all' ? 'No active calls. The city is quiet.' : 'No calls in this list.'}</p>`, 'calls');
        const news = s.news.filter(b => !b.seen).length;
        const T = [['call', 'Call', 'tower-broadcast'], ems ? ['drafts', 'To sign', 'file-signature'] : ['wanted', 'Wanted', 'gavel'], can('chat.use') && ['chat', 'Chat', 'comments', s.unread], can('radio.use') && ['radio', 'Radio', 'walkie-talkie'], ['news', 'Briefing', 'bullhorn', news]].filter(Boolean);
        draw(w, T.map(([k, l, i, n]) => `<button type="button" class="${s.t === k ? 'on' : ''}" data-a="tab" data-v="${k}" title="${l}"><i class="fa-solid fa-${i}"></i><span>${l}</span>${n ? `<em class="count hot">${n}</em>` : ''}</button>`).join(''), 'tabs');
        this.pins(); Shell.light();
    },
    pins() {
        const w = this.w, s = w?.s; if (!s) return;
        const L = s.layers, m = s.map, pick = c => this.select(c.id), l = [];
        if (L.cams && s.cams) s.cams.forEach(c => l.push({ x: c.x, y: c.y, icon: 'video', cls: 'cam dotted', tip: c.label, click: () => Shell.open('cctv', { id: c.id }) }));
        arr(s.trail).forEach((p, i) => l.push({ x: p.x, y: p.y, cls: 'step' + (i ? '' : ' last'), text: i ? '' : 'Last seen', tip: [p.plate, p.street, ago(p.created)].filter(Boolean).join(', ') }));
        if (L.units) S.units.filter(u => u.x).forEach(u => l.push(unitPin(u, u.id === S.me.id)));
        if (L.calls) S.calls.forEach(c => l.push(callPin(c, c.id === s.id, () => pick(c))));
        m.zones = L.zones ? s.zones : [];
        m.lines = [...(arr(s.trail).length > 1 ? [{ pts: s.trail.map(p => [p.x, p.y]), cls: 'trail' }] : []), ...s.pursuits.map(p => ({ pts: p.trail, cls: 'chase' }))];
        m.heat = L.heat ? s.heat : null; m.set(l);
    },
    /* the panel on the right: a call, wanted list, chat, radio, briefing */
    async pane() {
        const w = this.w, s = w.s;
        if (s.t === 'call') return this.callPane();
        if (s.t === 'wanted') return draw(w, `<div class="scroll">${[...s.warrants.map(x => item({ act: 'warrant', v: x.id, lead: avatar(x.photo, x.name), title: esc(x.name), sub: esc(x.title), end: `<time>${ago(x.created)}</time>` })), ...s.bolos.map(x => item({ act: 'bolo', v: x.id, lead: x.plate ? `<span class="plate">${esc(x.plate)}</span>` : avatar(null, x.name), title: esc(x.title), sub: esc(x.name || x.body), end: `<time>${ago(x.created)}</time>` }))].join('') || empty('gavel', 'Nobody is wanted right now.')}</div>`, 'side');
        if (s.t === 'drafts') return draw(w, `<div class="scroll">${s.drafts.map(x => careRow(x)).join('') || empty('file-signature', 'Every report is signed.')}</div>`, 'side');
        if (s.t === 'chat') {
            s.unread = 0; if (!s.list) s.list = arr((await api('chat:history', {}, true))?.messages); if (this.w !== w || s.t !== 'chat') return;
            draw(w, `<div class="scroll chat" data-p="msgs">${s.list.map(chatBubble).join('') || empty('comments', 'No messages yet.')}</div>${chatInput(Env.remote ? '' : btn('loc', '', 'location-dot'))}`, 'side'); return toBottom(w, 'msgs');
        }
        if (s.t === 'radio') { const r = await api('radio:board', {}, true); if (r && s.t === 'radio') draw(w, `<div class="freq"><b>${r.mine ? freq(r.mine) : '---.-'}</b><span>MHz</span></div><div class="scroll">${channelRows(r)}</div>${btn('app', 'Radio board', 'walkie-talkie', 'sm block', 'radio')}`, 'side'); return; }
        draw(w, `<div class="scroll">${s.news.map(b => `<button type="button" class="nb ${b.seen ? '' : 'new'} ${esc(b.kind)}" data-a="news" data-v="${b.id}"><b>${esc(b.title)}</b><p>${esc(b.body)}</p><span class="muted small">${esc(b.author)}, ${ago(b.created)}</span></button>`).join('') || empty('bullhorn', 'No bulletins.')}</div>${btn('app', 'All bulletins', 'bullhorn', 'sm block', 'bulletins')}`, 'side');
    },
    callPane() {
        const w = this.w, s = w.s, c = S.calls.find(x => x.id === s.id);
        if (!c) {
            s.id = null;
            return draw(w, `<div class="scroll"><span class="lab in">Units on shift</span>${S.units.map(u => { const st = statusOf(u.status), k = S.calls.find(x => x.id === u.call); return item({ act: 'unit', v: u.id, lead: avatar(u.photo, u.name, 'sm'), title: esc(u.name), sub: esc([u.callsign, k?.title || u.grade].filter(Boolean).join(', ')), end: chip(st.label, st.tone) }); }).join('') || empty('users', 'Nobody is on duty.')}</div>`, 'side');
        }
        const on = arr(c.units).some(u => u.id === S.me.id), free = S.units.filter(u => !arr(c.units).some(x => x.id === u.id)), p = s.pursuits.find(x => x.call === c.id);
        draw(w, `<div class="scroll callv" data-s="call"><div class="row"><span class="code ${priorityCls(c)}">${esc(c.code || 'Call')}</span><span class="small sec grow">${ago(c.created)}${c.caller ? ', ' + esc(c.caller) : ''}</span>${btn('call', '', 'xmark', 'sm', '')}</div>
            <h2>${esc(c.title)}</h2><p class="sec">${esc([c.street, c.phone && 'Tel. ' + c.phone, c.reports > 1 && 'reported ' + c.reports + ' times'].filter(Boolean).join(', '))}</p>${c.message ? `<p class="prose">${esc(c.message)}</p>` : ''}
            ${p ? this.chase(p) : ''}
            ${c.plate ? `<button type="button" class="plate" style="align-self:flex-start" data-a="vehicle" data-v="${esc(c.plate)}">${esc(c.plate)}</button>` : ''}
            <div class="row">${on ? btn('leave', 'Leave call', 'right-from-bracket', 'grow') : btn('respond', 'Respond', 'location-arrow', 'primary grow', c.id)}${btn('gps', '', 'location-dot', '', c.x + ',' + c.y)}${can('dispatch.close') ? btn('close', '', 'check', '', c.id) : ''}</div>
            <div><span class="lab">Units</span>${arr(c.units).map(u => `<div class="row line"><span class="dot ${statusOf(u.status).tone}"></span><span class="grow cut">${esc([u.callsign, u.name].filter(Boolean).join(' '))}</span><span class="small sec">${esc(statusOf(u.status).label)}</span>${can('dispatch.assign') && u.id !== S.me.id ? btn('assign', '', 'xmark', 'sm', u.id) : ''}</div>`).join('') || '<span class="sec">Nobody yet.</span>'}
            ${can('dispatch.assign') && free.length ? `<select class="in" style="margin-top:calc(8*var(--u))" data-a="assign">${opts([['', 'Assign a unit'], ...free.map(u => [u.id, [u.callsign, u.name].filter(Boolean).join(' ')])], '')}</select>` : ''}</div>
            <div><span class="lab">Log</span>${arr(c.notes).map(n => `<p class="logline"><b>${esc(n.by)}</b> <span class="muted small">${clock(n.at)}</span><br><span class="sec">${esc(n.text)}</span></p>`).join('')}<div class="row"><input class="in" data-note data-enter="note" placeholder="Add a note" maxlength="240">${btn('note', '', 'plus')}</div>
            ${c.canReply ? `<div class="row" style="margin-top:calc(8*var(--u))"><input class="in" data-reply data-enter="reply" placeholder="Answer the caller" maxlength="240">${btn('reply', '', 'paper-plane', 'primary')}</div>` : ''}</div></div>`, 'side');
    },
    chase(p) {
        const t = p.seconds || 0, km = p.unit === 'kmh';
        return `<div class="chase"><div class="row"><div><b class="num">${p.speed}</b><span>${km ? 'km/h' : 'mph'} now</span></div><div><b class="num">${p.top}</b><span>top speed</span></div><div><b class="num">${Math.floor(t / 60)}:${String(t % 60).padStart(2, '0')}</b><span>running</span></div><div><b class="num">${(p.distance / (km ? 1000 : 1609)).toFixed(1)}</b><span>${km ? 'km' : 'miles'}</span></div></div>
            <p class="sec small">Lead unit: ${esc(p.leadName)}</p>${can('pursuit.start') ? `<div class="row">${p.lead !== S.me.id && arr(p.units).some(u => u.id === S.me.id) ? btn('lead', 'Take the lead', 'flag', 'sm grow', p.id) : ''}${p.lead === S.me.id || can('dispatch.close') ? btn('endchase', 'End pursuit', 'flag-checkered', 'sm grow', p.id) : ''}</div>` : ''}</div>`;
    },
    select(id) {
        if (!this.w) return; const s = this.w.s; s.id = +id || null; if (s.id) s.t = 'call'; this.paint(); this.pane();
        const c = S.calls.find(x => x.id === s.id); s.map.touched = false; if (c) s.map.go(c.x, c.y, 5.5);
        $('.ribbon .on', this.w.body)?.scrollIntoView({ block: 'nearest', inline: 'nearest' });
    },
    /* a sheet can put its record on the map: where a plate was read, for example */
    track(w, pts) { w.trail = arr(pts).filter(p => p.x && p.y); if (w === Shell.front) this.follow(w); },
    follow(w) { if (!this.w) return; const s = this.w.s, t = w?.trail; if (!t?.length && !s.trail?.length) return; s.trail = t || []; this.pins(); if (s.trail.length) s.map.fit(s.trail); },
    /* drawing on the map */
    async place(what) {
        if (Cad.w && !this.w) await Cad.go('home'); if (!this.w) return; Shell.toMap?.(); const s = this.w.s;
        if (what === 'call') { s.placing = { call: true }; return toast('info', 'New call', 'Click the map where it is happening.'); }
        const K = arr(S.cfg.zones), v = await form({ title: 'Draw a zone', label: 'Place on the map', fields: [{ k: 'kind', label: 'Kind', type: 'select', span: 3, options: K.map(z => [z.id, z.label]) }, { k: 'r', label: 'Radius in metres', type: 'number', span: 3, value: K[0]?.radius, min: 20, maxv: 1500 }, { k: 'label', label: 'Name, optional', max: 40, placeholder: 'Fleeca perimeter' }], submit: x => ({ ...x }) });
        if (!v || !this.w) return;
        const k = K.find(z => z.id === v.kind); s.placing = { zone: { kind: v.kind, r: +v.r || k.radius, label: v.label, tone: k.tone } }; toast('info', k.label, 'Click the map to place it.');
    },
    hover(e) { const s = this.w?.s, z = s?.placing?.zone; if (!z) return; const [x, y] = s.map.at(e); s.map.ghost = { x, y, r: z.r, tone: z.tone + ' ghost' }; cancelAnimationFrame(this.raf); this.raf = requestAnimationFrame(() => this.w?.s.map.draw()); },
    async picked(x, y) {
        const s = this.w.s, p = s.placing; if (!p) return; s.placing = null; s.map.ghost = null;
        if (p.call) return newCall({ x, y });
        await api('map:zone', { ...p.zone, x, y }); s.map.draw();
    },
    live(e, p) {
        const w = this.w; if (!w) return; const s = w.s;
        if (e === 'chat' || e === 'chat:delete') {
            if ((p?.channel || 'main') !== 'main' || !s.list) return;
            if (s.t === 'chat') return chatLive(w, e, p, s.list, 'msgs');
            if (e === 'chat') { s.list.push(p); if (p.author_id !== S.me.id) s.unread++; return this.paint(); } return;
        }
        if (e === 'pos') return this.pins();
        if (e === 'zones') { s.zones = arr(p); return this.pins(); }
        if (e === 'pursuit') {
            const o = s.pursuits.find(x => x.id === p.id), t = arr(p.trail), last = t[t.length - 1];
            if (o) { const q = o.trail[o.trail.length - 1]; if (last && (!q || q[0] !== last[0] || q[1] !== last[1])) o.trail.push(last); Object.assign(o, p, { trail: o.trail }); } else s.pursuits.push({ ...p, trail: t });
            const c = S.calls.find(x => x.id === p.call); if (c) { c.x = p.x; c.y = p.y; }
            this.pins(); Shell.light();
            if (s.id === p.call && s.t === 'call') { if (!s.map.touched) s.map.fit((o || s.pursuits[s.pursuits.length - 1]).trail.slice(-14).map(q => ({ x: q[0], y: q[1] }))); if (!this.typing()) this.callPane(); } return;
        }
        if (e === 'pursuit:end') { s.pursuits = s.pursuits.filter(x => x.id !== p.id); this.pins(); return Shell.light(); }
        if (e === 'radio') { if (s.t === 'radio') this.pane(); return; }
        if (e === 'bulletin' || (e === 'refresh' && p === 'bulletins')) return api('city:extra', {}, true).then(x => { if (x && this.w === w) { s.news = arr(x.bulletins); this.paint(); if (s.t === 'news') this.pane(); } });
        if (e === 'refresh' && /warrants|bolos|care/.test(p) || e === 'bolo:new') return this.records();
        if (/^call|^units/.test(e)) { this.paint(); if (s.t === 'call' && !this.typing()) this.callPane(); }
    },
    typing() { return !!this.w.body.querySelector('.side input:focus, .side select:focus'); },
    async records() { const w = this.w, r = await api(S.service === 'ems' ? 'ems:home' : 'police:home', {}, true); if (!r || this.w !== w) return; Object.assign(w.s, { warrants: arr(r.warrants), bolos: arr(r.bolos), drafts: arr(r.drafts) }); this.paint(); if (/wanted|drafts/.test(w.s.t)) this.pane(); },
    on: {
        filter(w, v) { w.s.f = v; City.paint(); }, call: (w, id) => City.select(id), tab(w, v) { w.s.t = v; if (v === 'chat') w.s.unread = 0; City.paint(); City.pane(); },
        async layer(w, k) {
            const s = w.s; s.layers = { ...s.layers, [k]: !s.layers[k] }; Prefs.set('layers', s.layers);
            if (k === 'cams' && !s.cams) s.cams = arr(await api('cctv:list', {}, true)); if (k === 'heat' && !s.heat) s.heat = arr(await api('map:heat', { days: 7 }, true));
            if (City.w) City.paint();
        },
        zone: () => City.place('zone'), newcall: () => City.place('call'),
        unit(w, id) { const u = S.units.find(x => x.id === id); if (u?.x) w.s.map.go(u.x, u.y, 9); },
        async respond(w, id) { if (await api('dispatch:respond', { id: +id })) City.callPane(); }, leave: () => api('dispatch:leave'),
        assign(w, unit) { if (unit) api('dispatch:assign', { id: w.s.id, unit }); },
        async note(w) { const el = $('[data-note]', w.body); if (await api('dispatch:note', { id: w.s.id, text: el.value })) { el.blur(); City.callPane(); } },
        async reply(w) { const el = $('[data-reply]', w.body); if (await api('dispatch:reply', { id: w.s.id, text: el.value })) { el.blur(); toast('success', null, 'Sent to the caller.'); City.callPane(); } },
        async close(w) { if (await ask('Close call', 'Units on it go back to available.', 'Close call', false)) api('dispatch:close', { id: w.s.id }); },
        lead: (w, id) => api('pursuit:lead', { id: +id }), endchase: (w, id) => endPursuit(+id), send: sendChat,
        async loc() { const p = await native('where'); if (p?.street !== undefined) api('chat:send', { location: true, street: p.street }); },
        async tune(w, f) { if (await api('radio:set', { freq: +f })) setTimeout(() => City.w && City.pane(), 320); },
        async news(w, id) { const b = w.s.news.find(x => x.id === +id); readBulletin(b); }
    }
};

/* ---------------- pursuits ---------------- */
async function newPursuit() {
    const near = Env.remote ? '' : await native('plate'), P1 = S.cfg.police.pursuit;
    const r = await form({ title: 'Start a pursuit', label: 'Start pursuit', fields: [{ k: 'plate', label: 'Plate, if you have it', type: 'plate', span: 3, value: typeof near === 'string' ? near : '' }, { k: 'reason', label: 'Reason', type: 'select', span: 3, options: P1.reasons }], submit: async v => { const w = await native('where'); return api('pursuit:start', { ...v, street: w?.street }); } });
    if (r) { toast('warning', 'Pursuit started', 'Your route is live on every map. Drive safe.'); Shell.open('dispatch', { call: r.call }); }
}
async function endPursuit(id) {
    const r = await form({ title: 'End pursuit', label: 'End pursuit', fields: [{ k: 'outcome', label: 'How it ended', type: 'select', options: S.cfg.police.pursuit.outcomes }, { k: 'note', label: 'Note', type: 'area', h: 80, max: 400 }, { k: 'report', label: 'Write the report now', type: 'toggle', value: true }], submit: async v => { const x = await api('pursuit:end', { id, ...v }); return x && { ...x, report: v.report, note: v.note }; } });
    if (!r) return; const km = r.unit === 'kmh', t = r.seconds;
    toast('success', 'Pursuit ended', r.outcome);
    if (r.report && can('reports.create')) newReport({ type: 'Incident', title: `Pursuit${r.plate ? ', ' + r.plate : ''}`, vehicles: r.plate ? [r.plate] : [], officers: arr(r.officers), location: r.street || '', body: `Reason: ${r.reason}\nVehicle: ${[r.model, r.plate].filter(Boolean).join(', ') || 'unknown'}\nLead unit: ${r.leadName}\nDuration: ${Math.floor(t / 60)} min ${t % 60} s\nDistance: ${(r.distance / (km ? 1000 : 1609)).toFixed(1)} ${km ? 'km' : 'miles'}\nTop speed: ${r.top} ${km ? 'km/h' : 'mph'}\nOutcome: ${r.outcome}${r.note ? '\n\n' + r.note : ''}\n` });
}
