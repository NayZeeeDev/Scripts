// Laptop in the patrol car: one page at a time, function keys switch pages.
const Cad = {
    pages: [['home', 'Home', 'house'], ['map', 'Map', 'map-location-dot', 'dispatch.view'], ['wanted', 'Wanted', 'gavel', 'warrants.view'], ['units', 'Units', 'users', 'dispatch.view'], ['lookup', 'Lookup', 'magnifying-glass', 'records.view'], ['alpr', 'ALPR', 'camera', 'alpr.use']],
    show() {
        const el = $('#cad');
        el.classList.remove('hidden');
        el.innerHTML = '<div class="laptop"><div class="lid"><div class="screen"><div class="cadtabs"></div><div class="page"></div></div></div><div class="base"></div></div>';
        this.w = { id: 'cad', app: this, s: { f: 'all' }, body: $('.page', el), el };
        this.tab = $('.cadtabs', el);
        this.tab.onclick = async e => {
            const b = e.target.closest('[data-a]'); if (!b) return;
            if (b.dataset.a === 'page') this.go(b.dataset.v); else if (b.dataset.a === 'close') native('close'); else Shell.meAct(b.dataset.a);
        };
        this.tab.onchange = e => setStatus(e.target.value);
        bind(this.w, this.w.body);
        this.go('home');
        this.timer = setInterval(async () => { if (this.page !== 'home') return; const v = await native('vehicle'); if (v) { S.vehicle = v; this.car(); } }, 2000);
    },
    hide() { clearInterval(this.timer); this.w?.s.map?.destroy(); $('#cad').classList.add('hidden'); $('#cad').textContent = ''; this.w = null; },
    me() {
        if (!this.w) return;
        this.tab.innerHTML = this.pages.filter(p => can(p[3])).map((p, i) => { const n = { home: S.calls.length, wanted: (this.w.s.n || []).reduce((a, b) => a + b, 0), units: S.units.length }[p[0]]; return `<button type="button" class="tab ${p[0] === this.page ? 'on' : ''}" data-a="page" data-v="${p[0]}"><small>F${i + 1}</small><i class="fa-solid fa-${p[2]}"></i>${p[1]}${n ? `<em class="count hot">${n}</em>` : ''}</button>`; }).join('') + `<div class="row grow cadme">${avatar(S.me.photo, S.me.name)}<span><b>${esc(S.me.name)}</b><span class="small sec cut" style="display:block">${esc([S.me.callsign, S.me.grade].filter(Boolean).join(', '))}</span></span></div>${S.me.onDuty ? `<select class="in" style="width:calc(140*var(--u));height:calc(58*var(--u))">${opts(S.cfg.statuses.map(s => [s.id, s.label]), S.me.status)}</select>${btn('backup', 'Backup', 'user-plus')}${btn('panic', 'Panic', 'triangle-exclamation', 'danger')}` : btn('duty', 'Go on duty', '', 'primary')}<button type="button" class="close-btn" data-a="close">Close</button>`;
    },
    key(e) { const n = /^F([1-6])$/.exec(e.key); if (!n || $('.veil')) return; e.preventDefault(); const p = this.pages.filter(x => can(x[3]))[n[1] - 1]; if (p) this.go(p[0]); },
    async go(page, arg) { this.w.s.map?.destroy(); this.w.s.map = null; this.page = page; this.me(); draw(this.w, loading()); await this['p_' + page](this.w, arg); },
    map(w, opts2) { w.s.map = new GMap($('[data-map]', w.body), { style: Prefs.get('map'), ...opts2 }); this.pins(); const me = S.units.find(u => u.id === S.me.id); if (me?.x) w.s.map.go(me.x, me.y, 8); },
    pins() { this.w.s.map?.set(callPins(this.w.s.id, c => this.call(c))); },
    call(c) {
        const on = arr(c.units).some(u => u.id === S.me.id);
        const m = modal({ title: c.title, body: `<div class="stackv"><div class="row"><span class="code ${priorityCls(c)}">${esc(c.code || 'Call')}</span><span class="sec">${esc(c.street)}, ${ago(c.created)}</span></div><p class="prose">${esc(c.message || 'No details.')}</p><div><span class="lab">Units</span><span class="sec">${esc(arr(c.units).map(u => [u.callsign, u.name].filter(Boolean).join(' ')).join(', ') || 'None yet')}</span></div></div>`, foot: `${btn('w', 'Waypoint', 'location-dot')}${on ? btn('l', 'Leave call', 'right-from-bracket') : btn('r', 'Respond', 'location-arrow', 'primary')}` });
        m.onclick = async e => { const k = e.target.closest('[data-a]')?.dataset.a; if (k === 'w') waypoint(c.x, c.y); if (k === 'r' && await api('dispatch:respond', { id: c.id })) m.close(); if (k === 'l' && await api('dispatch:leave')) m.close(); };
    },
    car() { const v = S.vehicle; if (v && this.page === 'home') draw(this.w, `<span class="plate">${esc(v.plate)}</span><div class="grow"><b>${esc(v.model)}</b><span class="sec small" style="margin:0;display:block">${v.speed} ${esc(v.unit)}, ${v.aboard} aboard</span></div>${chip(v.engine ? 'Engine on' : 'Engine off', v.engine ? 'green' : '')}`, 'car'); },
    async p_home(w) {
        const r = await api('police:home'); if (!r || this.page !== 'home') return; S.calls = arr(r.calls); S.units = arr(r.units); w.s.list = arr(r.chat); w.s.n = [arr(r.warrants).length, arr(r.bolos).length];
        draw(w, `<div class="stackv fill"><div class="stats" style="grid-template-columns:1.5fr repeat(4,1fr);grid-auto-flow:row"><div class="panel cadcar" data-p="car"></div>${stat('Active calls', S.calls.length, '').replace('class="stat"', 'class="stat" data-calls')}${stat('On duty', S.units.length)}${stat('Warrants', w.s.n[0])}${stat('BOLOs', w.s.n[1])}</div>
            <div class="grid" style="flex:1;grid-template-columns:minmax(0,1fr) minmax(0,1.2fr) minmax(0,1fr)"><section class="panel"><header><h3>Calls</h3><span class="grow"></span><span data-p="seg"></span></header><div class="scroll" data-p="calls"></div></section><div class="panel"><div data-map style="flex:1"></div></div><section class="panel"><header><h3>Department</h3></header><div class="scroll chat" data-p="msgs">${w.s.list.map(chatBubble).join('') || empty('comments', 'No messages yet.')}</div>${can('chat.use') ? chatInput() : ''}</section></div></div>`);
        this.me(); this.car(); this.map(w); this.calls(); toBottom(w, 'msgs');
    },
    calls() { const w = this.w; if ($('[data-p="calls"]', w.body)) { draw(w, callSeg('filter', w.s.f), 'seg'); draw(w, callList(w.s.f), 'calls'); const n = $('[data-calls] b', w.body); if (n) n.textContent = S.calls.length; } },
    async p_map(w) {
        const [b, r] = await Promise.all([api('dispatch:board'), can('reports.view') ? api('reports:list', { filter: 'open' }) : []]); if (!b || this.page !== 'map') return; S.calls = arr(b.calls); S.units = arr(b.units);
        draw(w, `<div class="grid fill" style="grid-template-columns:minmax(0,1fr) calc(330*var(--u))"><div class="panel" style="position:relative"><div data-map style="flex:1"></div><div class="maptag">${chip('Click the map to set your GPS', 'teal')}</div></div><div class="stackv"><section class="panel" style="flex:1"><header><h3>Calls</h3><span class="grow"></span><span data-p="seg"></span></header><div class="scroll" data-p="calls"></div></section>${panel('Open reports', `<div class="scroll">${arr(r).map(x => item({ tag: 'div', title: esc(x.title), sub: `#${x.id} ${esc(x.location || x.type)}`, end: `<time>${ago(x.created)}</time>` })).join('') || empty('file-lines', 'No open reports.')}</div>`, { count: arr(r).length, cls: 'grow' })}</div></div>`);
        this.map(w, { onPick: waypoint }); this.calls();
    },
    async p_wanted(w) {
        const [a, b] = await Promise.all([api('warrants:list'), can('bolos.view') ? api('bolos:list') : []]); if (this.page !== 'wanted') return;
        draw(w, `<div class="grid fill" style="grid-template-columns:1fr 1fr">${panel('Active warrants', `<div class="scroll">${arr(a).map(x => item({ act: 'person', v: x.identifier, lead: avatar(x.photo, x.name), title: esc(x.name), sub: esc(x.title), end: `<time>${ago(x.created)}</time>` })).join('') || empty('gavel', 'No active warrants.')}</div>`, { count: arr(a).length })}${panel('BOLOs', `<div class="scroll">${arr(b).map(x => item({ act: x.plate ? 'plate' : 'person', v: x.plate || x.identifier, lead: x.plate ? `<span class="plate">${esc(x.plate)}</span>` : avatar(null, x.name), title: esc(x.title), sub: esc(x.body || x.name), end: `<time>${ago(x.created)}</time>` })).join('') || empty('car-on', 'No active BOLOs.')}</div>`, { count: arr(b).length })}</div>`);
    },
    async p_units(w) {
        const [b, r] = await Promise.all([api('dispatch:board'), can('radio.use') ? api('radio:board') : null]); if (!b || this.page !== 'units') return; S.units = arr(b.units);
        draw(w, `<div class="grid fill" style="grid-template-columns:minmax(0,1.6fr) minmax(0,1fr)">${panel('Units on duty', `<div class="scroll">${S.units.map(u => { const st = statusOf(u.status), c = S.calls.find(x => x.id === u.call); return item({ act: 'where', v: u.x ? `${u.x},${u.y}` : '', lead: avatar(u.photo, u.name), title: esc(u.name) + (u.id === S.me.id ? ' ' + chip('You', 'teal') : ''), sub: esc([u.callsign, u.grade, c?.title].filter(Boolean).join(', ')), end: chip(st.label, st.tone) }); }).join('') || empty('users', 'Nobody is on duty.')}</div>`, { count: S.units.length })}
            ${r ? panel('Radio', `<div class="scroll">${arr(r.channels).map(c => { const on = Math.abs(c.freq - r.mine) < .01; return item({ tag: 'div', on, lead: `<span class="code">${(+c.freq).toFixed(1)}</span>`, title: esc(c.label), sub: `${arr(c.members).length} on air`, end: on ? btn('tune', 'Leave', '', 'sm', 0) : btn('tune', 'Join', '', 'sm primary', c.freq) }); }).join('')}</div>`, { right: chip(r.mine ? 'On air' : 'Off air', r.mine ? 'green' : '') }) : ''}</div>`);
    },
    p_lookup(w, arg) {
        w.s.k = arg?.plate ? 'plate' : 'person';
        draw(w, `<div class="grid fill" style="grid-template-columns:calc(340*var(--u)) minmax(0,1fr)"><section class="panel"><header><span data-p="kind"></span></header><div style="padding:calc(10*var(--u));border-bottom:1px solid var(--soft)">${find('Name, ID or plate')}</div><div class="scroll" data-p="list"></div></section><div class="stackv fill" data-p="main">${empty('magnifying-glass', 'Search for a person or a plate.')}</div></div>`);
        this.kind(w); if (arg?.plate) this.vehicle(w, arg.plate); else if (arg?.id) this.person(w, arg.id);
    },
    kind(w) { draw(w, seg('kind', [['person', 'Person'], ['plate', 'Vehicle']], w.s.k), 'kind'); },
    async person(w, id) {
        const c = await api('citizens:get', { id }); if (!c) return; const live2 = arr(c.warrants).filter(x => x.status === 'active' && (!x.expires || x.expires > now()));
        draw(w, `<div class="hero">${avatar(c.photo, c.name, 'lg')}<div class="grow"><span class="lab">Citizen record</span><div class="row"><h1>${esc(c.name)}</h1>${live2.length || c.wanted ? chip('Wanted', 'amber') : ''}</div>${kv({ Born: c.dob, Sex: c.sex, Phone: c.phone })}</div><div class="row wrap">${arr(c.licences).map(l => chip(l.label, l.held ? 'green' : '')).join('')}</div></div><div class="grid" style="flex:1;grid-template-columns:1fr 1fr;grid-template-rows:1fr 1fr">${panel('Warrants', `<div class="scroll">${live2.map(x => item({ tag: 'div', title: esc(x.title), sub: esc(x.officer), end: state('active') })).join('') || empty('gavel', 'No active warrants.')}</div>`, { count: live2.length })}${panel('Criminal record', `<div class="scroll">${arr(c.convictions).map(x => item({ tag: 'div', title: esc(arr(x.charges).map(h => h.label).join(', ')), sub: `${money(x.fine)}, ${x.jail} months`, end: `<time>${ago(x.created)}</time>` })).join('') || empty('scale-balanced', 'Clean record.')}</div>`, { count: arr(c.convictions).length })}${panel('Vehicles', `<div class="scroll">${arr(c.vehicles).map(v => item({ act: 'plate', v: v.plate, lead: `<span class="plate">${esc(v.plate)}</span>`, title: esc(v.model) })).join('') || empty('car', 'None registered.')}</div>`, { count: arr(c.vehicles).length })}${panel('Reports', `<div class="scroll">${arr(c.reports).map(x => item({ tag: 'div', title: esc(x.title), sub: `#${x.id} ${esc(x.type)}`, end: state(x.status) })).join('') || empty('file-lines', 'No reports.')}</div>`, { count: arr(c.reports).length })}</div>`, 'main');
    },
    async vehicle(w, plate) { const v = await api('vehicles:get', { plate }); if (!v) return; draw(w, `<div class="hero"><span class="plate big">${esc(v.plate)}</span><div class="grow"><h1>${esc(v.model)}</h1><p class="sec">${esc(v.ownerName || 'No owner in the registry')}</p></div>${v.ownerId ? btn('person', 'Owner', 'user', 'sm', v.ownerId) : ''}</div>${v.flag ? `<div class="alertbar"><i class="fa-solid fa-triangle-exclamation"></i>${esc(v.flag)}</div>` : '<div class="alertbar okbar"><i class="fa-solid fa-check"></i>Nothing outstanding on this plate</div>'}${panel('Plate activity', `<div class="scroll">${arr(v.reads).map(r => readRow({ ...r, plate: null })).join('') || empty('camera', 'No plate reads yet.')}</div>`, { cls: 'grow' })}`, 'main'); },
    async p_alpr(w) { const [l, on] = await Promise.all([api('alpr:log', {}), native('alprstate')]); if (this.page !== 'alpr') return; draw(w, `<div class="stackv fill"><div class="hero"><div class="grow"><span class="lab">Plate reader</span><h1>Scan the traffic around you</h1><p class="sec">Reads plates ahead of and behind your car, and warns you about BOLOs, stolen cars and wanted owners.</p></div>${btn('toggle', on === true ? 'Turn off' : 'Start plate reader', 'camera', on === true ? '' : 'primary')}</div>${panel('Plate activity', `<div class="scroll">${arr(l).map(r => readRow(r).replace('data-a="vehicle"', 'data-a="plate"')).join('') || empty('camera', 'No plates read yet.')}</div>`, { count: arr(l).length, cls: 'grow' })}</div>`); },
    live(e, p) {
        const w = this.w; if (!w) return;
        if ((e === 'chat' || e === 'chat:delete') && this.page === 'home' && w.s.list) chatLive(w, e, p, w.s.list, 'msgs');
        if (/^call/.test(e)) { this.calls(); this.pins(); } if (e === 'pos') this.pins();
        if (e === 'units' && this.page === 'units') this.p_units(w); if (e === 'radio' && this.page === 'units') this.p_units(w); if (e === 'alpr:hit' && this.page === 'alpr') this.p_alpr(w);
    },
    input: { async q(w, v) { if (v.length < 2) return; if (w.s.k === 'person') { const l = await api('citizens:search', { q: v }); draw(w, arr(l).map(c => item({ act: 'person', v: c.id, lead: avatar(c.photo, c.name), title: esc(c.name), sub: esc(c.dob || ''), end: c.wanted ? chip('Wanted', 'amber') : '' })).join('') || empty('user-slash', 'Nobody with that name.'), 'list'); } else { const l = arr(await api('vehicles:search', { q: v })); draw(w, (l.length ? l : [{ plate: v.toUpperCase().slice(0, 12), model: 'Check this plate anyway' }]).map(x => item({ act: 'plate', v: x.plate, lead: `<span class="plate">${esc(x.plate)}</span>`, title: esc(x.model), sub: esc(x.ownerName || '') })).join(''), 'list'); } } },
    on: {
        filter(w, v) { w.s.f = v; Cad.calls(); }, call(w, id) { const c = S.calls.find(x => x.id === +id); if (c) { w.s.map?.go(c.x, c.y); Cad.call(c); } }, send: sendChat, kind(w, v) { w.s.k = v; Cad.kind(w); $('[data-i]', w.body).focus(); },
        person: (w, id) => Cad.page === 'lookup' ? Cad.person(w, id) : Cad.go('lookup', { id }), plate: (w, p) => Cad.page === 'lookup' ? Cad.vehicle(w, p) : Cad.go('lookup', { plate: p }), where(w, v) { if (v) { const [x, y] = v.split(','); waypoint(x, y); } },
        async tune(w, f) { if (await api('radio:set', { freq: +f })) setTimeout(() => Cad.page === 'units' && Cad.p_units(w), 320); },
        async toggle(w) { const r = await native('alpr'); if (!r.ok) return toast('warning', null, r.error); toast('success', 'Plate reader', r.on ? 'On. Close the CAD to see it.' : 'Off.'); Cad.p_alpr(w); }
    }
};
