// Laptop in the patrol car. The city map is the first page, every other MDT app can open in it as well.
const Cad = {
    pages: [['home', 'City', 'map'], ['stop', 'Stop', 'car-side', 'stops.use'], ['wanted', 'Wanted', 'gavel', 'warrants.view'], ['units', 'Units', 'users', 'dispatch.view'], ['lookup', 'Lookup', 'magnifying-glass', 'records.view'], ['alpr', 'ALPR', 'camera', 'alpr.use'], ['field', 'Reports', 'file-lines', 'reports.view']],
    show() {
        const el = $('#cad');
        el.classList.remove('hidden');
        el.innerHTML = '<div class="laptop"><div class="lid"><div class="screen"><div class="carbar"></div><div class="page"></div><div class="cadtabs"></div><div class="lightbar"><i></i><i></i></div></div></div><div class="base"></div></div>';
        this.w = { id: 'cad', app: this, s: { f: 'all' }, body: $('.page', el), el };
        this.tab = $('.cadtabs', el); this.bar = $('.carbar', el);
        this.tab.onclick = this.bar.onclick = async e => {
            const b = e.target.closest('[data-a]'); if (!b) return;
            if (b.dataset.a === 'page') this.go(b.dataset.v); else if (b.dataset.a === 'ask') Palette.open(); else if (b.dataset.a === 'engine') { const r = await native('engine'); if (!r.ok) return toast('warning', null, r.error); if (S.vehicle) S.vehicle.engine = r.on; this.car(); } else if (b.dataset.a === 'close') native('close'); else Shell.meAct(b.dataset.a);
        };
        this.bar.onchange = e => setStatus(e.target.value);
        bind(this.w, this.w.body);
        this.go('home');
        this.timer = setInterval(async () => { const v = await native('vehicle'); if (v && this.w) { S.vehicle = v; this.car(); } }, 1000);
    },
    hide() { clearInterval(this.timer); Palette.close(); this.clean(); $('#cad').classList.add('hidden'); $('#cad').textContent = ''; this.w = this.bar = null; },
    // leave whatever the page holds
    clean() { if (City.w) City.unmount(); if (this.sub) { this.sub.app.leave?.(this.sub); this.sub = null; } },
    me() {
        if (!this.w) return;
        this.tab.innerHTML = this.pages.filter(p => can(p[3])).map((p, i) => `<button type="button" class="tab ${p[0] === this.page ? 'on' : ''}" data-a="page" data-v="${p[0]}"><small>F${i + 1}</small><i class="fa-solid fa-${p[2]}"></i><span>${p[1]}</span></button>`).join('') + `<button type="button" class="tab ${this.page === 'app' ? 'on' : ''}" data-a="ask"><small>/</small><i class="fa-solid fa-grip"></i><span>${this.page === 'app' && this.sub ? esc(this.sub.app.title) : 'Search'}</span></button>`;
        const v = S.vehicle || {};
        this.bar.innerHTML = `<span class="plate">${esc(v.plate || '--')}</span><span class="grow"><b class="cut">${esc([S.me.callsign, v.model].filter(Boolean).join(', '))}</b></span><span class="spd"><b class="num" data-spd></b><em></em></span><span data-eng></span>${S.me.onDuty ? `<select class="in">${opts(S.cfg.statuses.map(s => [s.id, s.label]), S.me.status)}</select>${btn('backup', 'Backup', 'user-plus')}${btn('panic', 'Panic', 'triangle-exclamation', 'danger')}` : btn('duty', 'Go on duty', '', 'primary')}<button type="button" class="close-btn" data-a="close">Close</button>`;
        this.car(); const l = $('#cad .lightbar'), hot = S.calls.some(c => c.panic) || City.pursuits().length; l.className = 'lightbar ' + (hot ? 'code3' : S.me.onDuty ? statusOf(S.me.status).tone : '');
    },
    // only the numbers change, so an open status menu is left alone
    car() {
        const v = S.vehicle || {}; if (!this.bar) return;
        $('[data-spd]', this.bar).textContent = v.speed || 0; $('.spd em', this.bar).textContent = (v.unit || S.cfg.unit) === 'kmh' ? 'km/h' : 'mph';
        const e = $('[data-eng]', this.bar), k = v.engine ? 'on' : 'off';
        if (e.dataset.k !== k) { e.dataset.k = k; e.innerHTML = btn('engine', v.engine ? 'Engine on' : 'Engine off', 'power-off', v.engine ? 'eng' : ''); }
    },
    key(e) { const n = /^F([1-7])$/.exec(e.key); if (!n || $('.veil')) return; e.preventDefault(); const p = this.pages.filter(x => can(x[3]))[n[1] - 1]; if (p) this.go(p[0]); },
    async go(page, arg) {
        this.clean(); this.page = page; this.w.body.classList.toggle('onmap', page === 'home');
        if (page === 'home') { this.w.body.innerHTML = '<div class="city"></div>'; City.padding = 384; const p = City.mount($('.city', this.w.body)); this.me(); return p; }
        if (page === 'stop') return this.openApp('stops');
        this.me(); draw(this.w, loading()); await this['p_' + page](this.w, arg);
    },
    // any app of the MDT, in the laptop. People and plates use the lookup made for driving
    openApp(id, args) {
        if (S.service === 'police' && args && id === 'citizens' && args.id) return this.go('lookup', { id: args.id }); if (id === 'vehicles' && args?.plate) return this.go('lookup', { plate: args.plate });
        this.w.body.classList.remove('onmap'); this.clean(); this.page = id === 'stops' ? 'stop' : 'app';
        const w = this.sub = { id, app: Apps[id], s: {}, args: {}, el: this.w.el, body: document.createElement('div') }; w.body.className = 'fill';
        this.w.body.textContent = ''; this.w.body.appendChild(w.body); bind(w, w.body); this.me(); draw(w, loading()); w.app.load(w, args || {}); return w;
    },
    async p_field(w) {
        const r = arr(await api('reports:list', { filter: 'open' }, true)); if (this.page !== 'field') return;
        draw(w, panel('Field reports', `<div class="scroll">${r.map(x => item({ act: 'report', v: x.id, title: esc(x.title), sub: `#${x.id} ${esc([x.location || x.type, x.author].filter(Boolean).join(', '))}`, end: `<time>${ago(x.created)}</time>` })).join('') || empty('file-lines', 'No open reports.')}</div>`, { count: r.length, cls: 'fill', right: can('reports.create') ? btn('newreport', 'New report', 'plus', 'sm primary') : '' }));
    },
    async p_wanted(w) {
        const [a, b] = await Promise.all([api('warrants:list'), can('bolos.view') ? api('bolos:list') : []]); if (this.page !== 'wanted') return;
        draw(w, `<div class="grid fill" style="grid-template-columns:1fr 1fr">${panel('Active warrants', `<div class="scroll">${arr(a).map(x => item({ act: 'person', v: x.identifier, lead: avatar(x.photo, x.name), title: esc(x.name), sub: esc(x.title), end: `<time>${ago(x.created)}</time>` })).join('') || empty('gavel', 'No active warrants.')}</div>`, { count: arr(a).length })}${panel('Vehicle BOLOs', `<div class="scroll">${[...arr(b)].sort((p, q) => !!q.plate - !!p.plate).map(x => item({ act: x.plate ? 'plate' : 'person', v: x.plate || x.identifier, lead: x.plate ? `<span class="plate">${esc(x.plate)}</span>` : avatar(null, x.name), title: esc(x.title), sub: esc(x.body || x.name), end: `<time>${ago(x.created)}</time>` })).join('') || empty('car-on', 'No active BOLOs.')}</div>`, { count: arr(b).length })}</div>`);
    },
    async p_units(w) {
        const [b, r] = await Promise.all([api('dispatch:board'), can('radio.use') ? api('radio:board') : null]); if (!b || this.page !== 'units') return; S.units = arr(b.units);
        draw(w, `<div class="grid fill" style="grid-template-columns:minmax(0,1.6fr) minmax(0,1fr)">${panel('Units on shift', `<div class="scroll">${S.units.map(u => { const st = statusOf(u.status), c = S.calls.find(x => x.id === u.call); return item({ act: 'where', v: u.x ? `${u.x},${u.y}` : '', lead: avatar(u.photo, u.name), title: esc(u.name) + (u.id === S.me.id ? ' ' + chip('You', 'teal') : ''), sub: esc([u.callsign, u.grade, c?.title].filter(Boolean).join(', ')), end: chip(st.label, st.tone) }); }).join('') || empty('users', 'Nobody is on duty.')}</div>`, { count: S.units.length })}
            ${r ? panel('Radio', `<div class="scroll">${channelRows(r)}</div>`, { right: chip(r.mine ? 'On air' : 'Off air', r.mine ? 'green' : '') }) : ''}</div>`);
    },
    p_lookup(w, arg) {
        w.s.k = arg?.plate ? 'plate' : 'person';
        draw(w, `<div class="stackv fill"><section class="panel" style="flex:none"><header><span data-p="kind"></span>${find('Name, ID or plate')}</header><div class="strip" data-p="list"></div></section><div class="stackv" style="flex:1" data-p="main">${empty('magnifying-glass', 'Search for a person or a plate.')}</div></div>`);
        this.kind(w); if (arg?.plate) this.vehicle(w, arg.plate); else if (arg?.id) this.person(w, arg.id);
    },
    kind(w) { draw(w, seg('kind', [['person', 'Person'], ['plate', 'Vehicle']], w.s.k), 'kind'); },
    async person(w, id) {
        const c = await api('citizens:get', { id }); if (!c) return; const live2 = arr(c.warrants).filter(x => x.status === 'active' && (!x.expires || x.expires > now()));
        draw(w, `<div class="hero">${avatar(c.photo, c.name, 'lg')}<div class="grow"><span class="lab">Citizen record</span><div class="row"><h1>${esc(c.name)}</h1>${live2.length || c.wanted ? chip('Wanted', 'amber') : ''}</div>${kv({ Born: c.dob, Sex: c.sex, Phone: c.phone })}</div></div><div class="grid" style="flex:1;grid-template-columns:repeat(6,minmax(0,1fr));grid-template-rows:1fr 1fr">${panel('Warrants', `<div class="scroll">${live2.map(x => item({ tag: 'div', title: esc(x.title), sub: esc(x.officer), end: state('active') })).join('') || empty('gavel', 'No active warrants.')}</div>`, { count: live2.length, style: 'grid-column:span 2' })}${panel('Criminal record', `<div class="scroll">${arr(c.convictions).map(x => item({ tag: 'div', title: esc(arr(x.charges).map(h => h.label).join(', ')), sub: `${money(x.fine)}, ${x.jail} months`, end: `<time>${ago(x.created)}</time>` })).join('') || empty('scale-balanced', 'Clean record.')}</div>`, { count: arr(c.convictions).length, style: 'grid-column:span 2' })}${panel('Police status', `<div class="scroll stackv" style="padding:calc(12*var(--u))">${[['Wanted', live2.length || c.wanted ? 'Yes' : 'No', live2.length || c.wanted ? 'amber' : 'green'], ['Active BOLO', arr(c.bolos).some(b => b.status === 'active') ? 'Yes' : 'No', arr(c.bolos).some(b => b.status === 'active') ? 'amber' : 'green'], ...arr(c.licences).map(l => [l.label + ' licence', l.held ? 'Valid' : 'None', l.held ? 'green' : ''])].map(([k, v, t]) => `<div class="row"><span class="grow">${esc(k)}</span>${chip(v, t)}</div>`).join('')}${arr(c.tags).length ? `<div class="row wrap">${arr(c.tags).map(t => chip(t, 'amber')).join('')}</div>` : ''}</div>`, { style: 'grid-column:span 2' })}${panel('Vehicles', `<div class="scroll">${arr(c.vehicles).map(v => item({ act: 'plate', v: v.plate, lead: `<span class="plate">${esc(v.plate)}</span>`, title: esc(v.model) })).join('') || empty('car', 'None registered.')}</div>`, { count: arr(c.vehicles).length, style: 'grid-column:span 3' })}${panel('Reports', `<div class="scroll">${arr(c.reports).map(x => item({ tag: 'div', title: esc(x.title), sub: `#${x.id} ${esc(x.type)}`, end: state(x.status) })).join('') || empty('file-lines', 'No reports.')}</div>`, { count: arr(c.reports).length, style: 'grid-column:span 3' })}</div>`, 'main');
    },
    async vehicle(w, plate) { const v = await api('vehicles:get', { plate }); if (!v) return; draw(w, `<div class="hero"><span class="plate big">${esc(v.plate)}</span><div class="grow"><h1>${esc(v.model)}</h1><p class="sec">${esc(v.ownerName || 'No owner in the registry')}</p></div>${v.ownerId ? btn('person', 'Owner', 'user', 'sm', v.ownerId) : ''}</div>${v.flag ? `<div class="alertbar"><i class="fa-solid fa-triangle-exclamation"></i>${esc(v.flag)}</div>` : '<div class="alertbar okbar"><i class="fa-solid fa-check"></i>Nothing outstanding on this plate</div>'}${panel('Plate activity', `<div class="scroll">${arr(v.reads).map(r => readRow({ ...r, plate: null })).join('') || empty('camera', 'No plate reads yet.')}</div>`, { cls: 'grow' })}`, 'main'); },
    async p_alpr(w) {
        const [l, on] = await Promise.all([api('alpr:log', {}), native('alprstate')]); if (this.page !== 'alpr') return; w.s.reads = arr(l);
        draw(w, `<div class="stackv fill"><div class="hero"><div class="grow"><span class="lab">Plate reader</span><h1>${on === true ? 'Scanning traffic around you' : 'Scan the traffic around you'}</h1><p class="sec">Reads plates ahead of and behind your car, and warns you about BOLOs, stolen cars and wanted owners.</p></div>${on === true ? chip('Live', 'green') : ''}${btn('toggle', on === true ? 'Turn off' : 'Start plate reader', 'camera', on === true ? '' : 'primary')}</div><section class="panel" style="flex:1"><header><h3>Scanned vehicles</h3><span class="count" data-p="rn"></span></header><div class="scanhead"><span>Time</span><span>Plate</span><span>Vehicle</span><span>Speed</span><span>Direction</span><span>Street</span></div><div class="scroll" data-p="reads"></div></section></div>`);
        this.reads();
    },
    reads() {
        const w = this.w, l = w.s.reads || [], dir = s => /rear/.test(s) ? ['arrow-down', 'Rear'] : /front/.test(s) ? ['arrow-up', 'Front'] : ['video', s || ''];
        draw(w, String(l.length), 'rn');
        draw(w, l.map(x => { const [i, d] = dir(x.source); return `<button type="button" class="scanrow ${x.hit ? 'hit' : ''} ${x.fresh ? 'new' : ''}" data-a="plate" data-v="${esc(x.plate)}"><time class="num">${new Date(x.created * 1000).toLocaleTimeString('en-GB')}</time><span class="plate">${esc(x.plate)}</span><span class="cut"><b>${esc(x.model)}</b>${x.hit ? `<em class="amber cut">${esc(x.hit)}</em>` : ''}</span><b class="num">${x.speed} ${esc(S.cfg.unit)}</b><span><i class="fa-solid fa-${i} teal"></i> ${esc(d)}</span><span class="sec cut">${esc(x.street)}</span></button>`; }).join('') || empty('camera', 'No plates read yet.'), 'reads');
    },
    live(e, p) {
        const w = this.w; if (!w) return;
        if (City.w) City.live(e, p); if (/^call|pursuit/.test(e)) this.me();
        if (this.sub) { if (e !== 'refresh' || this.sub.app.refresh === p) this.sub.app.live?.(this.sub, e, p); return; }
        if (e === 'alpr:read' && this.page === 'alpr' && w.s.reads) { w.s.reads.forEach(x => x.fresh = false); w.s.reads = [{ ...p, fresh: true }, ...w.s.reads].slice(0, 80); this.reads(); }
        if (e === 'refresh' && p === 'reports' && this.page === 'field') this.p_field(w); if (e === 'refresh' && /warrants|bolos/.test(p) && this.page === 'wanted') this.p_wanted(w);
        if ((e === 'units' || e === 'radio') && this.page === 'units') this.p_units(w);
    },
    input: { async q(w, v) { if (v.length < 2) return; if (w.s.k === 'person') { const l = await api('citizens:search', { q: v }); draw(w, arr(l).map(c => item({ act: 'person', v: c.id, lead: avatar(c.photo, c.name), title: esc(c.name), sub: esc(c.dob || ''), end: c.wanted ? chip('Wanted', 'amber') : '' })).join('') || empty('user-slash', 'Nobody with that name.'), 'list'); } else { const l = arr(await api('vehicles:search', { q: v })); draw(w, (l.length ? l : [{ plate: v.toUpperCase().slice(0, 12), model: 'Check this plate anyway' }]).map(x => item({ act: 'plate', v: x.plate, lead: `<span class="plate">${esc(x.plate)}</span>`, title: esc(x.model), sub: esc(x.ownerName || '') })).join(''), 'list'); } } },
    on: {
        send: sendChat, kind(w, v) { w.s.k = v; Cad.kind(w); $('[data-i]', w.body).focus(); },
        person: (w, id) => Cad.page === 'lookup' ? Cad.person(w, id) : Cad.go('lookup', { id }), plate: (w, p) => Cad.page === 'lookup' ? Cad.vehicle(w, p) : Cad.go('lookup', { plate: p }), where(w, v) { if (v) { const [x, y] = v.split(','); waypoint(x, y); } },
        async tune(w, f) { if (await api('radio:set', { freq: +f })) setTimeout(() => Cad.page === 'units' && Cad.p_units(w), 320); },
        async toggle(w) { const r = await native('alpr'); if (!r.ok) return toast('warning', null, r.error); toast('success', 'Plate reader', r.on ? 'On. Reads show up here and on your screen.' : 'Off.'); Cad.p_alpr(w); }
    }
};
