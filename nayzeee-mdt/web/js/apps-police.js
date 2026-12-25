// Police: home, citizens, vehicles, reports, warrants, BOLOs, evidence, charges, CCTV, plate log.
const P = () => S.cfg.police;
const pad = html => `<div style="padding:calc(14*var(--u))" class="stackv">${html}</div>`;
const greet = () => { const h = new Date().getHours(); return h < 5 || h >= 18 ? 'Good evening' : h < 12 ? 'Good morning' : 'Good afternoon'; };
const lastName = () => (S.me.name || '').split(' ').pop();
// Records apps: a full-width card grid. Opening a record fills the window; Back and the arrows replace a side list.
const split = (listTitle, controls) => `<div class="split fill"><header class="hero tool"><h1>${listTitle}</h1><span class="count" data-p="n"></span><div class="tools" data-p="tools"></div>${controls}</header><section class="panel browse"><div class="scroll cardlist" data-p="list"></div></section><div class="stackv front" data-p="front"></div>
    <div class="row crumbs">${btn('up', 'Back to ' + listTitle.toLowerCase(), 'arrow-left', 'sm')}<span class="grow"></span><span class="small sec num" data-p="pos"></span>${btn('step', '', 'chevron-left', 'sm', -1)}${btn('step', '', 'chevron-right', 'sm', 1)}</div><div class="stackv detail" data-p="main"></div></div>`;
const browse = w => { w.s.id = w.s.plate = null; $('.split', w.body)?.classList.remove('open'); };
const near = (w, d) => { const l = $$('[data-p=list] [data-a=pick]', w.body), i = l.findIndex(x => x.dataset.v === String(w.s.id ?? w.s.plate)); return [l, i, i < 0 ? null : l[i + d]]; };
function crumbs(w) {
    const [l, i] = near(w, 0);
    draw(w, i < 0 ? '' : `${i + 1} of ${l.length}`, 'pos');
    $$('[data-a=step]', w.body).forEach(b => { b.disabled = !near(w, +b.dataset.v)[2]; });
}
function detail(w, html) {
    $('.split', w.body).classList.add('open');
    draw(w, html, 'main');
    crumbs(w);
}
Common.up = w => { browse(w); w.app.front?.(w); };
Common.step = (w, d) => near(w, +d)[2]?.click();

/* ---------------- forms used from many places ---------------- */
async function newReport(preset = {}) {
    const r = await form({
        title: preset.id ? 'Edit report #' + preset.id : 'New report', wide: true, label: preset.id ? 'Save changes' : 'Create report', fields: [
            { k: 'title', label: 'Title', span: 4, value: preset.title || '', placeholder: 'Armed robbery, Fleeca Hawick' }, { k: 'type', label: 'Type', type: 'select', span: 2, options: P().reportTypes, value: preset.type },
            { k: 'location', label: 'Location', span: 3, value: preset.location || '' }, { k: 'vehicles', label: 'Plates, separated by commas', span: 3, value: arr(preset.vehicles).join(', '), max: 110 },
            { k: 'body', label: 'Report', type: 'area', h: 190, max: 12000, value: preset.body || '', placeholder: 'What happened, who was there, what was done.' },
            { k: 'citizens', label: 'People involved', type: 'people', roles: P().roles, value: arr(preset.citizens).map(c => ({ ...c })) },
            { k: 'officers', label: 'Officers, separated by commas', span: 3, value: preset.id ? arr(preset.officers).join(', ') : S.me.name, max: 400 }, { k: 'linked', label: 'Linked reports, by number', span: 3, value: arr(preset.linked).join(', '), placeholder: '12, 15' },
            { k: 'tags', label: 'Tags', type: 'tags', options: P().tags, value: [...arr(preset.tags)] }, { k: 'photos', label: 'Scene photos', type: 'photos', value: [...arr(preset.photos)] }],
        submit: v => api('reports:save', { ...v, id: preset.id, vehicles: v.vehicles.split(',').map(x => x.trim()), officers: v.officers.split(',').map(x => x.trim()), linked: v.linked.split(/[,\s#]+/).map(Number).filter(Boolean), citizens: v.citizens.map(c => ({ id: c.id, role: c.role })) })
    });
    if (r) { toast('success', null, preset.id ? 'Report saved.' : `Report #${r.id} created.`); Shell.open('reports', { id: r.id }); }
    return r;
}
async function justice(kind, person, report) {
    const T = { record: ['Add criminal record', 'Save record'], fine: ['Issue a fine', 'Issue fine'], jail: ['Send to jail', 'Send to jail'] }[kind];
    const r = await form({
        title: T[0], label: T[1], wide: true, danger: kind === 'jail', fields: [
            { k: 'person', label: 'Citizen', type: 'person', value: person || '', fixed: !!person },
            { k: 'charges', label: 'Charges', type: 'charges' },
            { k: 'reduction', label: `Reduction, up to ${P().maxReduction}%`, type: 'number', span: 2, value: 0, maxv: P().maxReduction }, { k: 'report', label: 'Report number', type: 'number', span: 2, value: report || '' }, { k: 'note', label: 'Note', span: 2, max: 250 },
            kind !== 'fine' && { k: 'serve', label: 'Mark their open warrants as served', type: 'toggle' }],
        submit: v => v.person ? api('justice:apply', { kind, identifier: v.person.id, charges: v.charges.map(c => ({ id: c.id, count: c.count })), reduction: +v.reduction, report: +v.report, note: v.note, serve: v.serve }) : (toast('warning', null, 'Pick a citizen first.'), null)
    });
    if (!r) return null;
    const pay = { paid: 'The fine was paid from their bank.', billed: 'An invoice was sent.', unpaid: 'They could not pay. The fine is on record as unpaid.', recorded: '' }[r.payment] || '';
    toast(kind === 'jail' && !r.jailed && r.jail ? 'warning' : 'success', T[0], kind === 'jail' && r.jail && !r.jailed ? `Sentence recorded, but no jail script took them in. ${pay}` : `${money(r.fine)}${r.jail ? `, ${r.jail} months` : ''}. ${pay}`);
    return r;
}
async function newWarrant(person, report) {
    const r = await form({
        title: 'New warrant', label: 'Issue warrant', wide: true, fields: [
            { k: 'person', label: 'Citizen', type: 'person', value: person || '', fixed: !!person }, { k: 'title', label: 'Title', placeholder: 'Armed robbery, getaway driver' }, { k: 'charges', label: 'Charges', type: 'charges' },
            { k: 'body', label: 'Reason and instructions', type: 'area', max: 3000 }, { k: 'flags', label: 'Flags', type: 'tags', options: P().tags }, { k: 'photos', label: 'Photos', type: 'photos' }],
        submit: v => v.person ? api('warrants:create', { ...v, identifier: v.person.id, report, charges: v.charges.map(c => ({ id: c.id, count: c.count })) }) : (toast('warning', null, 'Pick a citizen first.'), null)
    });
    if (r) { toast('success', null, 'Warrant issued.'); Shell.open('warrants', { id: r.id }); }
    return r;
}
async function newBolo(preset = {}) {
    const r = await form({
        title: preset.kind === 'person' ? 'New person BOLO' : 'New vehicle BOLO', label: 'Issue BOLO', wide: true, fields: [
            preset.kind === 'person' ? { k: 'person', label: 'Citizen', type: 'person', value: preset.person || '', span: 3 } : { k: 'plate', label: 'Plate', type: 'plate', span: 2, value: preset.plate || '' },
            { k: 'title', label: 'Title', span: preset.kind === 'person' ? 3 : 4, placeholder: 'Used in a shooting on Grove Street' }, { k: 'body', label: 'Description', type: 'area', max: 2000, placeholder: 'Colour, damage, last seen, how to approach.' },
            { k: 'tags', label: 'Tags', type: 'tags', options: P().tags }, { k: 'photos', label: 'Photos', type: 'photos' }],
        submit: v => api('bolos:create', { ...v, kind: preset.kind || 'vehicle', identifier: v.person?.id, report: preset.report })
    });
    if (r) { toast('success', null, 'BOLO issued. Every patrol plate reader now looks for it.'); Shell.open('bolos', { id: r.id }); }
    return r;
}
Object.assign(Common, {
    newreport: () => newReport(), newfine: () => justice('fine'), newjail: () => justice('jail'), newwarrant: () => newWarrant(), newbolo: () => newBolo(), newpersonbolo: () => newBolo({ kind: 'person' })
});

/* ---------------- home ---------------- */
app('home', {
    title: 'Home', sub: 'Shift overview', icon: 'house', group: 'Operations',
    async load(w) { return S.service === 'ems' ? EmsHome.load(w) : this.police(w); },
    async police(w) {
        const r = await api('police:home');
        if (!r) return;
        const s = w.s;
        S.calls = arr(r.calls); S.units = arr(r.units); s.warrants = arr(r.warrants); s.bolos = arr(r.bolos); s.list = arr(r.chat); s.f = s.f || 'all'; s.t = s.t || 'warrants';
        s.map?.destroy();
        draw(w, `<div class="stackv fill"><div class="hero" style="padding:calc(10*var(--u)) calc(12*var(--u)) calc(10*var(--u)) calc(18*var(--u))"><h1 class="grow" style="font-size:calc(17*var(--u))">${greet()}, ${esc(S.me.grade)} ${esc(lastName())}</h1>
            ${can('reports.create') ? btn('newreport', 'New report', 'file-pen', 'primary') : ''}${can('fine.issue') ? btn('newfine', 'Fine', 'receipt') : ''}${can('jail.issue') ? btn('newjail', 'Jail', 'lock') : ''}${can('warrants.create') ? btn('newwarrant', 'Warrant', 'gavel') : ''}${can('bolos.create') ? btn('newbolo', 'BOLO', 'car-on') : ''}</div>
            <div class="stats" data-p="stats"></div>
            <div class="grid" style="flex:1;grid-template-columns:minmax(0,1fr) minmax(0,1.1fr) minmax(0,.95fr)">
                <section class="panel"><header><h3>Calls</h3><span class="grow"></span><span data-p="seg"></span></header><div class="scroll" data-p="calls"></div></section>
                <div class="stackv"><div class="panel" style="flex:1.05;position:relative"><div data-map style="flex:1"></div><div class="maptag" data-p="tag"></div><div class="mapbar" style="justify-content:flex-end;right:calc(12*var(--u))">${btn('app', 'Open dispatch', 'tower-broadcast', 'primary sm', 'dispatch')}</div></div>
                    <section class="panel" style="flex:1"><header><h3>Wanted</h3><span class="grow"></span><span data-p="wseg"></span></header><div class="scroll" data-p="wanted"></div></section></div>
                <section class="panel"><header><h3>Department</h3><span class="grow"></span>${btn('app', 'Team chat', '', 'sm', 'chat')}</header><div class="scroll chat" data-p="msgs">${s.list.map(chatBubble).join('') || empty('comments', 'No messages yet.')}</div>${can('chat.use') ? chatInput() : ''}</section></div></div>`);
        s.map = new GMap($('[data-map]', w.body), { style: Prefs.get('map') });
        toBottom(w, 'msgs');
        this.paint(w);
    },
    paint(w) {
        const s = w.s, onCall = S.units.filter(u => u.call).length;
        draw(w, stat('Active calls', S.calls.length, `${S.calls.filter(c => !arr(c.units).length).length} unassigned`) + stat('Priority', S.calls.filter(c => c.priority === 1).length, 'High priority') + stat('On shift', S.units.length, `${onCall} on a call`) + stat('Wanted', s.warrants.length + s.bolos.length, `${s.warrants.length} warrants, ${s.bolos.length} BOLOs`), 'stats');
        draw(w, callSeg('filter', s.f), 'seg'); draw(w, callList(s.f), 'calls');
        draw(w, chip(S.units.length + ' units', 'teal') + chip(S.calls.length + ' calls', 'blue'), 'tag');
        draw(w, seg('wtab', [['warrants', `Warrants ${s.warrants.length}`], ['bolos', `BOLOs ${s.bolos.length}`]], s.t), 'wseg');
        draw(w, s.t === 'warrants' ? s.warrants.map(x => item({ act: 'warrant', v: x.id, lead: avatar(x.photo, x.name), title: esc(x.name), sub: esc(x.title), end: `<time>${ago(x.created)}</time>` })).join('') || empty('gavel', 'No active warrants.')
            : s.bolos.map(x => item({ act: 'bolo', v: x.id, lead: x.plate ? `<span class="plate">${esc(x.plate)}</span>` : avatar(null, x.name), title: esc(x.title), sub: esc(x.name || x.body), end: `<time>${ago(x.created)}</time>` })).join('') || empty('car-on', 'No active BOLOs.'), 'wanted');
        s.map.set(callPins(null, c => Shell.open('dispatch', { call: c.id })));
    },
    leave(w) { w.s.map?.destroy(); },
    live(w, e, p) {
        if (S.service === 'ems') return EmsHome.live(w, e, p);
        if (!w.s.map) return;
        if (e === 'chat' || e === 'chat:delete') chatLive(w, e, p, w.s.list, 'msgs');
        else if (e === 'pos') w.s.map.set(callPins(null, c => Shell.open('dispatch', { call: c.id })));
        else if (/^call|^units/.test(e)) this.paint(w);
        else if (e === 'bolo:new') this.load(w);
    },
    on: {
        filter(w, v) { w.s.f = v; S.service === 'ems' ? EmsHome.paint(w) : w.app.paint(w); }, wtab(w, v) { w.s.t = v; w.app.paint(w); },
        call(w, id) { Shell.open('dispatch', { call: +id }); }, send: sendChat, newcare: () => newCare()
    }
});

// one report on a citizen's page: what happened, who else was in it, the pictures
const incident = (x, self) => `<div class="incident"><div class="row"><b class="grow cut">${esc(x.title)}</b>${state(x.status)}<time class="muted small">${ago(x.created)}</time></div><span class="sec small">${esc([x.type + ' #' + x.id, x.location, x.author].filter(Boolean).join(', '))}</span>
    ${x.body ? `<p class="prose">${esc(x.body)}${x.body.length >= 700 ? '...' : ''}</p>` : ''}${arr(x.photos).length ? thumbs(arr(x.photos).slice(0, 4)) : ''}
    <div class="row wrap">${arr(x.citizens).filter(p => p.id !== self).map(p => `<button type="button" class="chip amber" data-a="citizen" data-v="${esc(p.id)}"><i class="fa-solid fa-user"></i>${esc(p.name || p.id)}${p.role ? ', ' + esc(p.role) : ''}</button>`).join('')}${arr(x.officers).map(o => `<span class="chip blue"><i class="fa-solid fa-shield-halved"></i>${esc(o)}</span>`).join('')}<span class="grow"></span>${btn('report', 'Open report', 'file-lines', 'sm', x.id)}</div></div>`;

/* ---------------- citizens ---------------- */
app('citizens', {
    title: 'Citizens', sub: 'Identity and records', icon: 'address-card', group: 'Records', perm: 'records.view', service: 'police',
    async load(w, a) {
        if (!w.s.ready) { w.s.ready = true; draw(w, split('Citizens', '')); draw(w, find('Name, ID or phone number'), 'tools'); browse(w); this.list(w, arr(await api('citizens:recent')), true); }
        if (a.id) this.show(w, a.id);
    },
    list(w, l, recent) { w.s.l = l; w.s.recent = recent; draw(w, String(l.length), 'n'); draw(w, l.map(c => item({ act: 'pick', v: c.id, on: c.id === w.s.id, lead: avatar(c.photo, c.name), title: esc(c.name), sub: esc([c.dob, c.sex].filter(Boolean).join(', ')), end: c.wanted ? chip('Wanted', 'amber') : '' })).join('') || empty('user-slash', recent ? 'Nobody viewed yet.' : 'Nobody with that name.'), 'list'); },
    async show(w, id) {
        const c = await api('citizens:get', { id });
        if (!c) return;
        ['tags', 'convictions', 'warrants', 'reports', 'vehicles', 'bolos', 'evidence'].forEach(k => c[k] = arr(c[k]));
        w.s.id = id; w.s.c = c; w.s.t = w.s.t || 'all';
        this.list(w, w.s.l || [], w.s.recent); this.paint(w);
    },
    paint(w) {
        const c = w.s.c, live = c.warrants.filter(x => x.status === 'active' && (!x.expires || x.expires > now()));
        const hist = [...c.warrants.map(x => ({ k: 'warrants', at: x.created, html: item({ act: 'warrant', v: x.id, lead: '<span class="tile"><i class="fa-solid fa-gavel"></i></span>', title: esc(x.title), sub: `Warrant, ${esc(x.officer)}`, end: state(x.status === 'active' && x.expires && x.expires < now() ? 'expired' : x.status) + `<time>${ago(x.created)}</time>` }) })),
            ...c.convictions.map(x => ({ k: x.kind === 'fine' ? 'fines' : 'records', at: x.created, html: item({ tag: 'div', lead: `<span class="tile"><i class="fa-solid fa-${x.kind === 'fine' ? 'receipt' : x.kind === 'jail' ? 'lock' : 'scale-balanced'}"></i></span>`, title: esc(arr(x.charges).map(h => (h.count > 1 ? h.count + 'x ' : '') + h.label).join(', ')), sub: `${{ fine: 'Fine', jail: 'Sentence', record: 'Record' }[x.kind]}, ${esc(x.officer)}${x.note ? ', ' + esc(x.note) : ''}`, end: `${x.jail ? chip(x.jail + ' months') : ''}<b class="num">${money(x.fine)}</b>${x.kind !== 'record' ? state(x.payment) : ''}<time>${ago(x.created)}</time>` }) })),
            ...c.reports.map(x => ({ k: 'reports', at: x.created, html: w.s.t === 'reports' ? incident(x, c.id) : item({ act: 'report', v: x.id, lead: '<span class="tile"><i class="fa-solid fa-file-lines"></i></span>', title: esc(x.title), sub: `${esc(x.type)} #${x.id}, ${esc(x.author)}`, end: state(x.status) + `<time>${ago(x.created)}</time>` }) }))].sort((a, b) => b.at - a.at).filter(h => w.s.t === 'all' || h.k === w.s.t);
        const edit = can('records.edit');
        detail(w, `<div class="hero"><button type="button" ${edit ? 'data-a="mug" title="Change mugshot"' : ''}>${avatar(c.photo, c.name, 'lg')}</button><div class="grow"><div class="row wrap"><h1>${esc(c.name)}</h1>${live.length || c.wanted ? chip('Wanted', 'amber') : ''}${c.online ? chip('In the city', 'green') : ''}${c.tags.map(t => chip(t, 'blue')).join('')}</div>${kv({ 'Citizen ID': c.id.length > 24 ? c.id.slice(0, 10) + '...' + c.id.slice(-5) : c.id, Born: c.dob, Sex: c.sex, Nationality: c.nationality, Phone: c.phone, Job: c.job })}</div>
            <div class="stackv" style="gap:calc(8*var(--u))">${can('charges.apply') ? btn('record', 'New record', 'plus', 'primary sm') : ''}${can('fine.issue') ? btn('fine', 'Fine', 'receipt', 'sm') : ''}${can('jail.issue') ? btn('jail', 'Jail', 'lock', 'sm') : ''}</div></div>
            <div class="stats">${stat('Records', c.convictions.length, c.convictions[0] ? 'Latest ' + ago(c.convictions[0].created) : 'None')}${stat('Warrants', live.length, live[0] ? 'Issued ' + ago(live[0].created) : 'None active')}${stat('Fines', money(c.convictions.filter(x => x.kind !== 'record').reduce((n, x) => n + x.fine, 0)), 'In total')}${stat('Exhibits', c.exhibits || 0, 'In evidence')}</div>
            <div class="grid" style="flex:1;grid-template-columns:minmax(0,1fr) calc(290*var(--u))"><section class="panel"><header><h3>History</h3><span class="grow"></span>${seg('tab', [['all', 'All'], ['records', 'Records'], ['warrants', 'Warrants'], ['fines', 'Fines'], ['reports', 'Incidents']], w.s.t)}</header><div class="scroll" data-s="h">${hist.map(h => h.html).join('') || empty('folder-open', 'Nothing on file.')}</div></section>
            <div class="stackv scroll" data-s="r">${panel('Status', pad(`<label class="row"><span class="grow">Wanted flag</span><span class="sw"><input type="checkbox" data-a="wanted" ${c.wanted ? 'checked' : ''} ${edit ? '' : 'disabled'}><i></i></span></label>${c.licences ? arr(c.licences).map(l => `<label class="row"><span class="grow">${esc(l.label)} licence</span><span class="sw"><input type="checkbox" data-a="lic" data-id="${l.id}" ${l.held ? 'checked' : ''} ${can('licences.edit') ? '' : 'disabled'}><i></i></span></label>`).join('') : ''}<div class="row">${can('warrants.create') ? btn('warrantnew', 'Warrant', 'gavel', 'sm grow') : ''}${can('bolos.create') ? btn('bolonew', 'BOLO', 'user-tag', 'sm grow') : ''}</div>`), { style: 'flex:none' })}
                ${c.evidence.length ? panel('Evidence', `<div class="exhibits">${c.evidence.map(x => `<button type="button" class="exh" data-a="exhibit" data-v="${x.id}" title="${esc(x.label)}"><span class="thumb"><i class="fa-solid fa-box-archive"></i>${arr(x.photos)[0] ? photo(arr(x.photos)[0]) : ''}</span><span class="cut">${esc(x.label)}</span></button>`).join('')}</div>`, { count: c.exhibits, style: 'flex:none' }) : ''}
                ${panel('Vehicles', c.vehicles.map(v => item({ act: 'vehicle', v: v.plate, lead: `<span class="plate">${esc(v.plate)}</span>`, title: esc(v.model) })).join('') || '<div class="item muted">None registered.</div>', { count: c.vehicles.length, style: 'flex:none' })}
                ${panel('Notes', pad(c.notes ? `<p class="prose">${esc(c.notes)}</p>` : '<span class="muted">No notes.</span>'), { right: edit ? btn('notes', '', 'pen', 'sm') : '', style: 'flex:none' })}</div></div>`);
    },
    input: { async q(w, v) { if (v.length < 2) return; const l = await api('citizens:search', { q: v }); if (l) w.app.list(w, arr(l)); } },
    on: {
        pick: (w, id) => w.app.show(w, id), tab(w, v) { w.s.t = v; w.app.paint(w); },
        async record(w) { if (await justice('record', w.s.c)) w.app.show(w, w.s.id); }, async fine(w) { if (await justice('fine', w.s.c)) w.app.show(w, w.s.id); }, async jail(w) { if (await justice('jail', w.s.c)) w.app.show(w, w.s.id); },
        warrantnew: w => newWarrant(w.s.c), bolonew: w => newBolo({ kind: 'person', person: w.s.c }),
        async mug(w) { const p = await pickPhoto('Mugshot'); if (p && await api('citizens:save', { id: w.s.id, photo: p })) w.app.show(w, w.s.id); },
        async wanted(w, on) { await api('citizens:save', { id: w.s.id, wanted: on }); w.app.show(w, w.s.id); },
        async lic(w, on, el) { await api('citizens:licence', { id: w.s.id, licence: el.dataset.id, on }); w.app.show(w, w.s.id); },
        async notes(w) { const c = w.s.c; if (await form({ title: 'Notes and tags', fields: [{ k: 'notes', label: 'Notes', type: 'area', h: 180, value: c.notes || '' }, { k: 'tags', label: 'Tags', type: 'tags', options: P().tags, value: [...c.tags] }], submit: v => api('citizens:save', { id: c.id, ...v }) })) w.app.show(w, c.id); }
    }
});

/* ---------------- vehicles ---------------- */
app('vehicles', {
    title: 'Vehicles', sub: 'Registry and BOLOs', icon: 'car', group: 'Records', perm: 'records.view', service: 'police', refresh: 'bolos',
    async load(w, a) {
        if (!w.s.ready) { w.s.ready = true; draw(w, split('Vehicles', Env.remote ? '' : btn('near', '', 'car-side', 'sm'))); draw(w, find('Plate, model or owner'), 'tools'); }
        const h = await api('vehicles:home'); if (!h) return;
        w.s.count = h.count; if (!w.s.l) this.list(w, arr(h.recent));
        if (a.plate) return this.show(w, a.plate);
        if (!w.s.plate) this.front(w);
    },
    list(w, l) { w.s.l = l; draw(w, String(w.s.count || l.length), 'n'); draw(w, l.map(v => item({ act: 'pick', v: v.plate, on: v.plate === w.s.plate, lead: `<span class="plate">${esc(v.plate)}</span>`, title: esc(v.model), sub: esc(v.ownerName || '') })).join('') || empty('car', 'Search by plate, model or owner.'), 'list'); },
    async front(w) {
        const l = can('bolos.view') ? arr(await api('bolos:list')).filter(b => b.kind === 'vehicle') : [];
        draw(w, panel('Active BOLOs', `<div class="scroll cards">${l.map(boloCard).join('') || empty('car-on', 'No vehicle BOLOs right now.')}</div>`, { count: l.length, right: can('bolos.create') ? btn('newbolo', 'New BOLO', 'plus', 'sm primary') : '', cls: 'grow' }), 'front');
    },
    async show(w, plate) {
        const v = await api('vehicles:get', { plate });
        if (!v) return;
        w.s.plate = v.plate; w.s.v = v; this.list(w, w.s.l || []);
        const edit = can('records.edit');
        detail(w, `<div class="hero"><button type="button" class="plate big" data-a="back" title="Back to the registry">${esc(v.plate)}</button><div class="grow"><div class="row wrap"><h1>${esc(v.model)}</h1>${v.stolen ? chip('Stolen', 'amber') : ''}${arr(v.tags).map(t => chip(t, 'blue')).join('')}</div><p class="sec">${v.ownerName ? 'Registered to ' + esc(v.ownerName) : v.unregistered ? 'No owner in the registry' : ''}</p></div>${v.ownerId ? btn('citizen', 'Owner', 'user', 'sm', v.ownerId) : ''}${can('bolos.create') ? btn('bolonew', 'BOLO', 'car-on', 'sm primary') : ''}</div>
            ${v.flag ? `<div class="alertbar"><i class="fa-solid fa-triangle-exclamation"></i>${esc(v.flag)}</div>` : '<div class="alertbar okbar"><i class="fa-solid fa-check"></i>Nothing outstanding on this plate</div>'}
            <div class="grid" style="flex:1;grid-template-columns:minmax(0,1fr) calc(300*var(--u))">${panel('Activity', `<div class="scroll">${arr(v.reads).map(readRow).join('') || empty('camera', 'No plate reads yet.')}</div>`, { count: arr(v.reads).length })}
            <div class="stackv scroll">${panel('Record', pad(`<label class="row"><span class="grow">Reported stolen</span><span class="sw"><input type="checkbox" data-a="stolen" ${v.stolen ? 'checked' : ''} ${edit ? '' : 'disabled'}><i></i></span></label>${v.photo ? thumbs([v.photo]) : ''}${v.notes ? `<p class="prose">${esc(v.notes)}</p>` : '<span class="muted">No notes.</span>'}`), { right: edit ? btn('edit', '', 'pen', 'sm') : '', style: 'flex:none' })}
                ${panel('BOLOs and reports', [...arr(v.bolos).map(b => item({ act: 'bolo', v: b.id, title: esc(b.title), sub: 'BOLO, ' + ago(b.created), end: state(b.status) })), ...arr(v.reports).map(r => item({ act: 'report', v: r.id, title: esc(r.title), sub: `${esc(r.type)} #${r.id}`, end: state(r.status) }))].join('') || '<div class="item muted">None.</div>', { style: 'flex:none' })}</div></div>`);
    },
    live(w, e) { if (e === 'refresh' && !w.s.plate) this.front(w); },
    input: { async q(w, v) { if (v.length < 2) return; const l = await api('vehicles:search', { q: v }); if (l) w.app.list(w, arr(l).length ? arr(l) : [{ plate: v.toUpperCase().slice(0, 12), model: 'Check this plate anyway' }]); } },
    on: {
        pick: (w, p) => w.app.show(w, p), back: w => Common.up(w), bolonew: w => newBolo({ plate: w.s.plate }),
        async near(w) { const p = await native('plate'); typeof p === 'string' ? w.app.show(w, p) : toast('info', null, p?.error || 'No vehicle close enough.'); },
        async stolen(w, on) { await api('vehicles:save', { plate: w.s.plate, stolen: on }); w.app.show(w, w.s.plate); },
        async edit(w) { const v = w.s.v; if (await form({ title: 'Vehicle ' + v.plate, fields: [{ k: 'notes', label: 'Notes', type: 'area', value: v.notes || '' }, { k: 'tags', label: 'Tags', type: 'tags', options: P().tags, value: [...arr(v.tags)] }, { k: 'photos', label: 'Photo', type: 'photos', value: v.photo ? [v.photo] : [] }], submit: x => api('vehicles:save', { plate: v.plate, notes: x.notes, tags: x.tags, photo: x.photos[x.photos.length - 1] }) })) w.app.show(w, v.plate); }
    }
});
const boloCard = b => `<button type="button" class="card" data-a="bolo" data-v="${b.id}"><span class="grow"><span class="row">${b.plate ? `<span class="plate">${esc(b.plate)}</span>` : chip('Person', 'blue')}<span class="muted small">${ago(b.created)}</span></span><b>${esc(b.title)}</b><p>${esc(b.body || b.name || '')}</p><span class="muted small">By ${esc(b.officer)}</span></span>${arr(b.photos)[0] ? `<span class="thumb">${photo(arr(b.photos)[0])}</span>` : ''}</button>`;
const readRow = r => item({ act: 'vehicle', v: r.plate || '', tag: r.plate ? 'button' : 'div', lead: r.plate ? `<span class="plate">${esc(r.plate)}</span>` : '<span class="tile"><i class="fa-solid fa-camera"></i></span>', title: esc(r.model ? `${r.model}, ${r.speed} ${S.cfg.unit}` : `${r.speed} ${S.cfg.unit}`), sub: esc([r.source, r.street, r.officer].filter(Boolean).join(', ')), end: `${r.hit ? chip(r.hit.length > 34 ? r.hit.slice(0, 33) + '...' : r.hit, 'amber') : ''}<time>${ago(r.created)}</time>` });

/* ---------------- reports ---------------- */
app('reports', {
    title: 'Reports', sub: 'Cases and investigations', icon: 'file-lines', group: 'Records', perm: 'reports.view', service: 'police', refresh: 'reports',
    async load(w, a) {
        const s = w.s;
        if (!s.ready) { s.ready = true; s.f = 'all'; draw(w, split('Reports', can('reports.create') ? btn('newreport', 'New', 'plus', 'sm primary') : '')); this.tools(w); }
        await this.list(w);
        if (a.id) this.show(w, a.id);
    },
    tools(w) { draw(w, find('Title, person, tag, plate or #number', w.s.q) + seg('filter', [['all', 'All'], ['open', 'Open'], ['mine', 'Mine'], ['closed', 'Closed']], w.s.f, 'full'), 'tools'); },
    async list(w) { const l = arr(await api('reports:list', { q: w.s.q, filter: w.s.f })); draw(w, String(l.length), 'n'); draw(w, l.map(r => item({ act: 'pick', v: r.id, on: r.id === w.s.id, title: esc(r.title), sub: `#${r.id} ${esc(r.type)}, ${esc(r.author)}`, end: r.status === 'open' ? `<span class="dot teal"></span>` : '<i class="fa-solid fa-lock muted small"></i>' })).join('') || empty('file-lines', 'No reports here.'), 'list'); },
    async show(w, id) {
        const r = await api('reports:get', { id: +id });
        if (!r) return;
        w.s.id = +id; w.s.r = r; this.list(w);
        detail(w, `<div class="hero"><div class="grow"><div class="row wrap"><span class="lab" style="margin:0">${esc(r.type)} #${r.id}</span>${state(r.status)}${arr(r.tags).map(t => chip(t, 'blue')).join('')}</div><h1>${esc(r.title)}</h1><p class="sec small">${esc(r.author)}, ${date(r.created)}${r.location ? ', ' + esc(r.location) : ''}</p></div>
            ${r.canEdit ? btn('edit', 'Edit', 'pen', 'sm') : ''}${r.canClose ? btn('status', r.status === 'open' ? 'Close case' : 'Reopen', r.status === 'open' ? 'lock' : 'lock-open', 'sm') : ''}${can('reports.delete') ? btn('del', '', 'trash', 'sm danger') : ''}</div>
            <div class="grid" style="flex:1;grid-template-columns:minmax(0,1fr) calc(300*var(--u))"><section class="panel"><header><h3>Report</h3></header><div class="scroll" data-s="b"><div style="padding:calc(16*var(--u))" class="stackv">${r.body ? `<p class="prose">${esc(r.body)}</p>` : '<span class="muted">Nothing written yet.</span>'}${arr(r.photos).length ? `<div><span class="lab">Scene photos</span>${thumbs(r.photos)}</div>` : ''}${arr(r.officers).length ? `<div><span class="lab">Officers</span><span class="sec">${esc(arr(r.officers).join(', '))}</span></div>` : ''}</div></div></section>
            <div class="stackv scroll" data-s="r">
                ${panel('People', arr(r.citizens).map(c => item({ act: 'citizen', v: c.id, lead: avatar(null, c.name, 'sm'), title: esc(c.name), sub: esc(c.role) })).join('') || '<div class="item muted">Nobody added.</div>', { count: arr(r.citizens).length, style: 'flex:none' })}
                ${arr(r.vehicles).length ? panel('Vehicles', arr(r.vehicles).map(p => item({ act: 'vehicle', v: p, lead: `<span class="plate">${esc(p)}</span>`, title: 'Open record' })).join(''), { style: 'flex:none' }) : ''}
                ${panel('Charges and orders', [...arr(r.convictions).map(c => item({ tag: 'div', title: esc(c.name), sub: esc(arr(c.charges).map(x => x.label).join(', ')), end: `<b class="num">${money(c.fine)}</b>` })), ...arr(r.warrants).map(x => item({ act: 'warrant', v: x.id, title: esc(x.name), sub: 'Warrant: ' + esc(x.title), end: state(x.status) })), ...arr(r.bolos).map(x => item({ act: 'bolo', v: x.id, title: esc(x.title), sub: 'BOLO ' + esc(x.plate || ''), end: state(x.status) }))].join('') + `<div class="row wrap" style="padding:calc(10*var(--u))">${can('charges.apply') ? btn('charge', 'Charge', 'scale-balanced', 'sm') : ''}${can('warrants.create') ? btn('warrantnew', 'Warrant', 'gavel', 'sm') : ''}${can('bolos.create') ? btn('bolonew', 'BOLO', 'car-on', 'sm') : ''}</div>`, { style: 'flex:none' })}
                ${panel('Evidence', arr(r.evidence).map(e => item({ act: 'exhibit', v: e.id, title: esc(e.label), sub: `#${e.id} ${esc(e.type)}`, end: state(e.status) })).join('') || '<div class="item muted">No exhibits.</div>', { count: arr(r.evidence).length, right: can('evidence.create') ? btn('evidence', '', 'plus', 'sm') : '', style: 'flex:none' })}
                ${arr(r.linkedReports).length ? panel('Linked cases', arr(r.linkedReports).map(x => item({ act: 'pick', v: x.id, title: esc(x.title), sub: '#' + x.id, end: state(x.status) })).join(''), { style: 'flex:none' }) : ''}</div></div>`);
    },
    live(w, e) { if (e === 'refresh') this.list(w); },
    input: { q(w, v) { w.s.q = v; w.app.list(w); } },
    on: {
        filter(w, v) { w.s.f = v; w.app.tools(w); w.app.list(w); }, pick: (w, id) => w.app.show(w, id), edit: w => newReport(w.s.r),
        async status(w) { if (await api('reports:status', { id: w.s.id, status: w.s.r.status === 'open' ? 'closed' : 'open' })) w.app.show(w, w.s.id); },
        async del(w) { if (await ask('Delete report', `Report #${w.s.id} is removed for good.`) && await api('reports:delete', { id: w.s.id })) { w.s.id = null; browse(w); w.app.list(w); } },
        async charge(w) { const s = arr(w.s.r.citizens).find(c => c.role === P().roles[0]); if (await justice('record', s, w.s.id)) w.app.show(w, w.s.id); },
        warrantnew: w => newWarrant(arr(w.s.r.citizens).find(c => c.role === P().roles[0]), w.s.id), bolonew: w => newBolo({ report: w.s.id, plate: arr(w.s.r.vehicles)[0] }),
        async evidence(w) { if (await newEvidence(w.s.id)) w.app.show(w, w.s.id); }
    }
});

/* ---------------- warrants ---------------- */
app('warrants', {
    title: 'Warrants', sub: 'Judicial orders', icon: 'gavel', group: 'Records', perm: 'warrants.view', service: 'police', refresh: 'warrants',
    async load(w, a) {
        if (!w.s.ready) { w.s.ready = true; w.s.f = 'active'; draw(w, split('Warrants', can('warrants.create') ? btn('newwarrant', 'New', 'plus', 'sm primary') : '')); this.tools(w); }
        await this.list(w);
        if (a.id) this.show(w, a.id);
    },
    tools(w) { draw(w, find('Name or charge') + seg('filter', [['active', 'Active'], ['mine', 'Mine'], ['closed', 'Closed']], w.s.f, 'full'), 'tools'); },
    async list(w) { w.s.l = arr(await api('warrants:list', { filter: w.s.f })); this.rows(w); },
    rows(w) { const q = (w.s.q || '').toLowerCase(), l = w.s.l.filter(x => (x.name + x.title).toLowerCase().includes(q)); draw(w, String(l.length), 'n'); draw(w, l.map(x => item({ act: 'pick', v: x.id, on: x.id === w.s.id, lead: avatar(x.photo, x.name), title: esc(x.name), sub: esc(x.title), end: `<time>${ago(x.created)}</time>` })).join('') || empty('gavel', 'No warrants here.'), 'list'); },
    async show(w, id) {
        const x = await api('warrants:get', { id: +id });
        if (!x) return;
        w.s.id = +id; w.s.x = x; this.rows(w);
        detail(w, `<div class="hero">${avatar(x.photo, x.name, 'lg')}<div class="grow"><span class="lab">Warrant #${x.id}</span><div class="row"><h1>${esc(x.name)}</h1>${state(x.status)}</div><p class="sec">${esc(x.title)}</p></div>${btn('citizen', 'View profile', 'user', 'sm', x.identifier)}${x.status === 'active' && can('warrants.manage') ? btn('serve', 'Mark served', 'check', 'sm primary') + btn('cancel', '', 'ban', 'sm danger') : ''}</div>
            <div class="grid" style="flex:1;grid-template-columns:minmax(0,1fr) calc(270*var(--u))">${panel('Charges and instructions', `<div class="scroll"><div class="stackv" style="padding:calc(16*var(--u))">${arr(x.charges).map(c => `<div class="row"><span class="dot amber"></span><b style="font-weight:600">${c.count > 1 ? c.count + 'x ' : ''}${esc(c.label)}</b><span class="sec small">${cap(c.class)}, ${money(c.fine)}, ${c.jail} months</span></div>`).join('')}<p class="prose">${esc(x.body || 'No further instructions.')}</p></div></div>`)}
            ${panel('Details', `<div class="scroll">${pad(kv({ Issued: date(x.created), 'Issued by': x.officer, Expires: x.status === 'active' ? (x.expires ? until(x.expires) : 'Never') : '', 'Closed by': x.closed_by }) + (arr(x.flags).length ? `<div><span class="lab">Flags</span><div class="row wrap">${arr(x.flags).map(f => chip(f, 'amber')).join('')}</div></div>` : '') + (arr(x.photos).length ? `<div><span class="lab">Photos</span>${thumbs(x.photos)}</div>` : '') + (x.report_id ? btn('report', 'Report #' + x.report_id, 'file-lines', 'sm', x.report_id) : ''))}</div>`)}</div>`);
    },
    live(w, e) { if (e === 'refresh') this.list(w); },
    input: { q(w, v) { w.s.q = v; w.app.rows(w); } },
    on: {
        filter(w, v) { w.s.f = v; w.app.tools(w); w.app.list(w); }, pick: (w, id) => w.app.show(w, id),
        async serve(w) { if (await api('warrants:close', { id: w.s.id, status: 'served' })) { toast('success', null, 'Warrant served.'); w.app.show(w, w.s.id); } },
        async cancel(w) { if (await ask('Cancel warrant', 'The citizen is no longer wanted for this.', 'Cancel warrant') && await api('warrants:close', { id: w.s.id, status: 'cancelled' })) w.app.show(w, w.s.id); }
    }
});

/* ---------------- BOLOs ---------------- */
app('bolos', {
    title: 'BOLOs', sub: 'Be on the lookout', icon: 'car-on', group: 'Records', perm: 'bolos.view', service: 'police', refresh: 'bolos',
    async load(w, a) {
        const l = arr(await api('bolos:list'));
        draw(w, panel('Active BOLOs', `<div class="scroll cards" data-s="l">${l.map(boloCard).join('') || empty('car-on', 'Nothing to look out for right now.')}</div>`, { count: l.length, cls: 'fill', right: can('bolos.create') ? btn('newpersonbolo', 'Person', 'user-plus', 'sm') + btn('newbolo', 'Vehicle', 'plus', 'sm primary') : '' }));
        if (a.id) this.on.bolo(w, a.id);
    },
    live(w, e) { if (e === 'refresh' || e === 'bolo:new') this.load(w, {}); },
    on: {
        async bolo(w, id) {
            const b = await api('bolos:get', { id: +id });
            if (!b) return;
            const pics = arr(b.photos).length ? arr(b.photos) : [b.carPhoto].filter(Boolean);
            const m = modal({
                title: b.title, wide: true, body: `<div class="stackv"><div class="bolopic" ${pics[0] ? `data-view="${esc(pics[0])}"` : ''}><i class="fa-solid fa-${b.plate ? 'car-side' : 'user'}"></i>${pics[0] ? photo(pics[0]) : '<span>No photo on file</span>'}</div>${pics.length > 1 ? thumbs(pics.slice(1)) : ''}<div class="row wrap">${b.plate ? `<span class="plate big">${esc(b.plate)}</span><h1 class="grow">${esc(b.model)}</h1>` : `<h1 class="grow">${esc(b.name)}</h1>`}${state(b.status)}${arr(b.tags).map(t => chip(t, 'amber')).join('')}</div><p class="prose">${esc(b.body || 'No description.')}</p>${kv({ 'Issued by': b.officer, Issued: date(b.created), Owner: b.ownerName, Expires: b.status === 'active' && b.expires ? until(b.expires) : '' })}</div>`,
                foot: `${b.plate ? btn('v', 'Vehicle record', 'car') : btn('c', 'Citizen record', 'user')}${b.status === 'active' ? btn('r', 'Resolve', 'check', 'primary') : ''}`
            });
            m.onclick = async e => {
                const k = e.target.closest('[data-a]')?.dataset.a;
                if (k === 'v') { m.close(); Shell.open('vehicles', { plate: b.plate }); } if (k === 'c') { m.close(); Shell.open('citizens', { id: b.identifier }); }
                if (k === 'r' && await api('bolos:close', { id: b.id })) { m.close(); toast('success', null, 'BOLO resolved.'); }
            };
        }
    }
});

/* ---------------- evidence ---------------- */
async function newEvidence(report) {
    const r = await form({
        title: 'Log evidence', label: 'Log evidence', fields: [{ k: 'label', label: 'Exhibit', placeholder: 'Pistol, serial number filed off' }, { k: 'type', label: 'Type', type: 'select', span: 3, options: P().evidenceTypes }, { k: 'locker', label: 'Locker', type: 'select', span: 3, options: P().lockers },
            { k: 'report', label: 'Report number', type: 'number', span: 3, value: report || '', maxv: 999999 }, { k: 'body', label: 'Details', type: 'area', h: 90, max: 2000 }, { k: 'photos', label: 'Photos', type: 'photos' }],
        submit: v => api('evidence:create', { ...v, report: +v.report })
    });
    if (r) toast('success', null, `Exhibit #${r.id} logged.`);
    return r;
}
app('evidence', {
    title: 'Evidence locker', sub: 'Exhibits and custody', icon: 'box-archive', group: 'Records', perm: 'evidence.view', service: 'police', refresh: 'evidence',
    async load(w, a) {
        if (!w.s.ready) { w.s.ready = true; draw(w, split('Exhibits', can('evidence.create') ? btn('new', 'Log', 'plus', 'sm primary') : '')); draw(w, find('Exhibit, locker or #report'), 'tools'); }
        await this.list(w);
        if (a.id) this.show(w, a.id);
    },
    async list(w) { const l = arr(await api('evidence:list', { q: w.s.q })); draw(w, String(l.length), 'n'); draw(w, l.map(e => item({ act: 'pick', v: e.id, on: e.id === w.s.id, title: esc(e.label), sub: `#${e.id} ${esc(e.type)}, ${esc(e.locker)}`, end: e.status === 'out' ? chip('Out', 'amber') : '' })).join('') || empty('box-archive', 'No exhibits here.'), 'list'); },
    async show(w, id) {
        const e = await api('evidence:get', { id: +id });
        if (!e) return;
        w.s.id = +id; w.s.e = e; this.list(w);
        detail(w, `<div class="hero"><span class="tile"><i class="fa-solid fa-box-archive"></i></span><div class="grow"><span class="lab">Exhibit #${e.id}</span><div class="row"><h1>${esc(e.label)}</h1>${state(e.status)}</div><p class="sec small">${esc(e.type)}, ${esc(e.locker)}, logged by ${esc(e.officer)}</p></div>${e.report_id ? btn('report', 'Report #' + e.report_id, 'file-lines', 'sm', e.report_id) : ''}${can('evidence.manage') ? btn('del', '', 'trash', 'sm danger') : ''}</div>
            <div class="grid" style="flex:1;grid-template-columns:minmax(0,1fr) minmax(0,1fr)">${panel('Details', `<div class="scroll">${pad(`<p class="prose">${esc(e.body || 'No details.')}</p>${arr(e.photos).length ? thumbs(e.photos) : ''}`)}</div>`)}
            ${panel('Chain of custody', `<div class="scroll">${arr(e.custody).slice().reverse().map(c => item({ tag: 'div', lead: '<span class="dot teal"></span>', title: esc(c.text), sub: esc(c.by), end: `<time>${date(c.at)}</time>` })).join('')}</div>${can('evidence.create') ? `<div class="row" style="padding:calc(10*var(--u));border-top:1px solid var(--soft)"><select class="in" data-a="move">${opts([['', 'Move to a locker'], ...P().lockers.map(l => [l, l])], '')}</select>${e.status !== 'out' ? btn('out', 'Check out', 'arrow-up-from-bracket') : ''}</div>` : ''}`)}</div>`);
    },
    live(w, e) { if (e === 'refresh') this.list(w); },
    input: { q(w, v) { w.s.q = v; w.app.list(w); } },
    on: {
        pick: (w, id) => w.app.show(w, id), async new(w) { const r = await newEvidence(); if (r) w.app.load(w, { id: r.id }); },
        async move(w, to) { if (to && await api('evidence:move', { id: w.s.id, to })) w.app.show(w, w.s.id); },
        async out(w) { if (await form({ title: 'Check out exhibit', label: 'Check out', fields: [{ k: 'note', label: 'Reason', placeholder: 'Court hearing, lab test' }], submit: v => api('evidence:move', { id: w.s.id, to: 'out', note: v.note }) })) w.app.show(w, w.s.id); },
        async del(w) { if (await ask('Destroy exhibit', 'It is removed from evidence for good.', 'Destroy') && await api('evidence:delete', { id: w.s.id })) { w.s.id = null; browse(w); w.app.list(w); } }
    }
});

/* ---------------- charges ---------------- */
app('charges', {
    title: 'Charges', sub: 'Penal code', icon: 'scale-balanced', group: 'Records', service: 'police',
    load(w) { w.s.f = w.s.f || 'All'; w.s.pick = w.s.pick || []; draw(w, `<div class="grid fill" style="grid-template-columns:minmax(0,1fr) calc(310*var(--u))"><section class="panel"><header>${find('Find a charge')}<span data-p="cat"></span></header><div class="scroll" data-p="list" data-s="l"></div></section><div data-p="calc" class="stackv"></div></div>`); this.paint(w); },
    paint(w) {
        const all = arr(P().charges), q = (w.s.q || '').toLowerCase();
        draw(w, `<select class="in" style="width:calc(150*var(--u))" data-a="cat">${opts(['All', ...new Set(all.map(c => c.category))], w.s.f)}</select>`, 'cat');
        draw(w, all.filter(c => (w.s.f === 'All' || c.category === w.s.f) && c.label.toLowerCase().includes(q)).map(c => item({ act: 'add', v: c.id, title: esc(c.label), sub: esc(c.category), end: `${chip(cap(c.class), CLASS[c.class])}<span class="num" style="width:calc(70*var(--u));text-align:right">${money(c.fine)}</span><span class="num sec" style="width:calc(80*var(--u));text-align:right">${c.jail} months</span>` })).join('') || empty('scale-balanced', 'No charge with that name.'), 'list');
        const p = w.s.pick;
        draw(w, panel('Sentence calculator', `<div class="scroll">${p.map((c, i) => item({ act: 'drop', v: i, title: esc(c.label), sub: `${money(c.fine)}, ${c.jail} months`, end: '<i class="fa-solid fa-xmark muted"></i>' })).join('') || empty('calculator', 'Click charges to add them up.')}</div><div style="padding:calc(14*var(--u));border-top:1px solid var(--soft)"><div class="stats">${stat('Fine', money(p.reduce((n, c) => n + c.fine, 0)))}${stat('Months', p.reduce((n, c) => n + c.jail, 0))}</div></div>`, { cls: 'grow' }), 'calc');
    },
    input: { q(w, v) { w.s.q = v; w.app.paint(w); } },
    on: { cat(w, v) { w.s.f = v; w.app.paint(w); }, add(w, id) { w.s.pick.push(P().charges.find(c => c.id === id)); w.app.paint(w); }, drop(w, i) { w.s.pick.splice(+i, 1); w.app.paint(w); } }
});

/* ---------------- CCTV ---------------- */
app('cctv', {
    title: 'CCTV', sub: 'Camera network', icon: 'video', group: 'Operations', perm: 'cctv.view', service: 'police', refresh: 'cctv',
    async load(w) {
        const s = w.s;
        if (!s.map) {
            s.area = 'All areas';
            draw(w, `<div class="stackv fill"><div class="grid" style="flex:1;grid-template-columns:minmax(0,1fr) calc(310*var(--u))"><div class="panel"><div data-map style="flex:1"></div></div><div data-p="side" class="stackv fill"></div></div>
                <section class="panel" style="flex:none"><header><h3>Cameras</h3><span class="count" data-p="n"></span><span class="grow"></span><div style="width:calc(250*var(--u))">${find('Street, name or camera ID')}</div><div data-p="area" style="width:calc(160*var(--u))"></div>${btn('all', 'Entire network', 'globe')}${can('cctv.manage') && !Env.remote ? btn('add', 'Add', 'plus', 'primary') : ''}</header><div class="strip" data-p="list"></div></section></div>`);
            s.map = new GMap($('[data-map]', w.body), { style: Prefs.get('map') }); s.map.zoomTo(2.2);
        }
        s.l = arr(await api('cctv:list')); s.id = s.id || s.l[0]?.id; this.paint(w); this.street(w);
    },
    // the street name comes from the game, so it is missing in a browser
    async street(w) {
        const s = w.s, c = s.l.find(x => x.id === s.id); s.streets = s.streets || {};
        if (!c || Env.remote || s.streets[c.id] !== undefined) return;
        s.streets[c.id] = ''; const t = await native('street', { x: c.x, y: c.y });
        if (typeof t === 'string' && t) { s.streets[c.id] = t; if (s.id === c.id && !w.body.querySelector('input:focus')) this.paint(w); }
    },
    paint(w) {
        const s = w.s, q = (s.q || '').toLowerCase(), fav = Prefs.get('cams', []), l = s.l.filter(c => (s.area === 'All areas' || (s.area === 'Favorites' ? fav.includes(c.id) : c.area === s.area)) && [c.id, c.label, c.area, (s.streets || {})[c.id]].join(' ').toLowerCase().includes(q)), c = s.l.find(x => x.id === s.id);
        const cov = S.cfg.cctv || {};
        draw(w, String(s.l.length), 'n'); draw(w, `<select class="in" data-a="area">${opts(['All areas', 'Favorites', ...new Set(s.l.map(x => x.area))], s.area)}</select>`, 'area');
        draw(w, l.map(x => item({ act: 'pick', v: x.id, on: x.id === s.id, lead: `<span class="tile num">${s.l.indexOf(x) + 1}</span>`, title: esc(x.label), sub: `${esc(x.id)}, ${esc(x.area)}`, end: (fav.includes(x.id) ? '<i class="fa-solid fa-star amber small"></i>' : '') + (x.enabled ? '' : chip('Off')) })).join('') || empty('video-slash', s.area === 'Favorites' && !q ? 'No favorites yet. Star a camera to keep it here.' : 'No camera with that name.'), 'list');
        $('.strip .on', w.body)?.scrollIntoView({ block: 'nearest', inline: 'nearest' });
        s.map.set(s.l.map((x, i) => ({ x: x.x, y: x.y, text: String(i + 1), cls: 'cam ' + (x.id === s.id ? 'on' : ''), tip: x.label, click: () => { s.id = x.id; s.scan = null; this.paint(w); this.street(w); } })));
        draw(w, c ? `<section class="panel" style="flex:1"><header><h3 class="cut">${esc(c.label)}</h3><span class="grow"></span><button type="button" class="btn sm icon ${fav.includes(c.id) ? 'faved' : ''}" data-a="fav" title="Favorite"><i class="fa-solid fa-star"></i></button></header><div class="scroll stackv" style="padding:calc(14*var(--u))"><div class="row">${chip(c.enabled ? 'Feed online' : 'Offline', c.enabled ? 'green' : '')}${c.grade ? chip('Rank ' + c.grade + '+', 'blue') : ''}${arr(c.jobs).map(j => chip(arr(S.cfg.jobs).find(x => x.id === j)?.label || j, 'blue')).join('')}</div>
            ${btn('feed', 'Open live feed', 'eye', 'primary block')}${btn('scan', 'Scan vehicles', 'car-side', 'block')}
            ${kv({ Camera: c.id, District: c.area, Location: (s.streets || {})[c.id], Facing: ['North', 'Northwest', 'West', 'Southwest', 'South', 'Southeast', 'East', 'Northeast'][Math.round((((c.rz % 360) + 360) % 360) / 45) % 8], Coverage: cov.pan ? Math.min(360, cov.pan * 2 + cov.fov) + ' degrees' : '', Range: cov.range ? cov.range + ' m' : '' })}
            ${can('cctv.manage') ? `<div class="row">${btn('edit', 'Edit access', 'sliders', 'sm grow')}${c.custom ? btn('del', '', 'trash', 'sm danger') : ''}</div>` : ''}
            <div><span class="lab">Vehicle scan</span>${s.scan ? s.scan.map(v => `<button type="button" class="item" style="padding-left:0;padding-right:0" data-a="vehicle" data-v="${esc(v.plate)}"><span class="plate">${esc(v.plate)}</span><span class="grow"><b>${esc(v.model)}</b><span class="sub ${v.flag ? 'amber' : ''}">${esc(v.flag || v.ownerName || 'No owner on file')}</span></span><span class="small sec num">${v.speed} ${esc(S.cfg.unit)}</span></button>`).join('') || '<span class="sec">No vehicles in view.</span>' : '<span class="sec">Reads every plate in front of the camera.</span>'}</div></div></section>` : panel('Camera', empty('video', 'Pick a camera.'), { cls: 'grow' }), 'side');
    },
    leave(w) { w.s.map?.destroy(); },
    live(w, e) { if (e === 'refresh') this.load(w); },
    input: { q(w, v) { w.s.q = v; w.app.paint(w); } },
    on: {
        area(w, v) { w.s.area = v; w.app.paint(w); const c = v !== 'Favorites' && w.s.l.find(x => x.area === v); if (c) w.s.map.go(c.x, c.y, v === 'Blaine County' ? 5 : 7); else w.s.map.zoomTo(2.2); },
        all(w) { w.s.area = 'All areas'; w.s.q = ''; const i = $('[data-i=q]', w.body); if (i) i.value = ''; w.app.paint(w); w.s.map.cx = .47; w.s.map.cy = .5; w.s.map.zoomTo(1.4); },
        fav(w) { const l = Prefs.get('cams', []), id = w.s.id; Prefs.set('cams', l.includes(id) ? l.filter(x => x !== id) : [...l, id]); w.app.paint(w); },
        pick(w, id) { w.s.id = id; w.s.scan = null; w.app.paint(w); w.app.street(w); const c = w.s.l.find(x => x.id === id); w.s.map.go(c.x, c.y, 8); },
        async feed(w) { const r = await native('feed', { id: w.s.id }); if (!r.ok) toast('warning', null, r.error); },
        async scan(w) { const r = await api('cctv:scan', { id: w.s.id }); if (r) { w.s.scan = arr(r); w.app.paint(w); } },
        async add(w) { const p = await native('viewpoint'); if (p?.pos) editCamera(w, { label: p.street, pos: p.pos, rot: p.rot, jobs: [], enabled: true }); },
        edit: w => editCamera(w, w.s.l.find(x => x.id === w.s.id)),
        async del(w) { if (await ask('Remove camera', 'A camera from the config goes back to its original settings.', 'Remove') && await api('cctv:delete', { id: w.s.id })) { w.s.id = null; w.app.load(w); } }
    }
});
async function editCamera(w, c) {
    const r = await form({
        title: c.id ? 'Camera ' + c.id : 'New camera', label: c.id ? 'Save camera' : 'Add camera', fields: [{ k: 'label', label: 'Name', span: 4, value: c.label, max: 80 }, { k: 'area', label: 'Area', span: 2, value: c.area || 'Other', max: 40 },
            { k: 'jobs', label: 'Departments that can view it, none = all', type: 'tags', options: arr(S.cfg.jobs).map(j => [j.id, j.label]), value: [...arr(c.jobs)] }, { k: 'grade', label: 'Lowest rank that can view it', type: 'number', span: 3, value: c.grade || 0, maxv: 50 }, { k: 'enabled', label: 'Camera is online', type: 'toggle', value: c.enabled }],
        submit: v => api('cctv:save', { id: c.id, ...v, grade: +v.grade, pos: c.pos, rot: c.rot })
    });
    if (r) { w.s.id = r.id; w.app.load(w); toast('success', null, c.id ? 'Camera saved.' : 'Camera added where you are looking.'); }
}

/* ---------------- plate log ---------------- */
app('plates', {
    title: 'Plate log', sub: 'ALPR and camera reads', icon: 'magnifying-glass-chart', group: 'Operations', perm: 'alpr.use', service: 'police',
    async load(w) { w.s.h = w.s.h || 'all'; draw(w, `<div class="stackv fill"><div class="row">${find('Plate', w.s.q)}<span data-p="seg"></span>${btn('reload', '', 'arrows-rotate')}</div><section class="panel" style="flex:1"><div class="scroll" data-p="list"></div></section></div>`); this.list(w); },
    async list(w) { draw(w, seg('hits', [['all', 'All reads'], ['hits', 'Hits only']], w.s.h), 'seg'); draw(w, arr(await api('alpr:log', { q: w.s.q, hits: w.s.h === 'hits' })).map(readRow).join('') || empty('magnifying-glass-chart', 'No reads yet. Turn on the plate reader in a patrol car.'), 'list'); },
    live(w, e) { if (e === 'alpr:hit') this.list(w); },
    input: { q(w, v) { w.s.q = v; w.app.list(w); } },
    on: { hits(w, v) { w.s.h = v; w.app.list(w); }, reload: w => w.app.list(w) }
});
