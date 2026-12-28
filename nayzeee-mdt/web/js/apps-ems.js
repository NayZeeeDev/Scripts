// EMS: home, patients, care reports, hospital, X-ray, coverage, pharmacy, protocols, activity.
const E = () => S.cfg.ems;
const VITALS = [['hr', 'Heart rate', 'bpm'], ['bp', 'Blood pressure', 'mmHg'], ['spo2', 'SpO2', '%'], ['rr', 'Breathing', '/min'], ['temp', 'Temperature', 'C'], ['gcs', 'GCS', '/15']];
// small line of every set taken so far, the last one is marked
function trend(log, k) {
    const l = log.map(x => [parseFloat(x[k]), x.at, x[k]]).filter(x => Number.isFinite(x[0])); if (l.length < 2) return '';
    const a = Math.min(...l.map(x => x[0])), b = Math.max(...l.map(x => x[0])), X = i => 4 + i / (l.length - 1) * 112, Y = v => 24 - (v - a) / (b - a || 1) * 20;
    return `<svg class="trend" viewBox="0 0 120 28" data-tip="${esc(l.slice(-6).map(x => `${clock(x[1])} ${x[2]}`).join(', '))}"><polyline points="${l.map((x, i) => `${X(i).toFixed(1)},${Y(x[0]).toFixed(1)}`).join(' ')}"/><circle cx="116" cy="${Y(l[l.length - 1][0]).toFixed(1)}" r="3.4"/></svg>`;
}
const careRow = (r, act = 'care', on) => item({ act, v: r.id, on, lead: avatar(r.photo, r.name), title: esc(r.title), sub: `${esc(r.name)}${r.author ? ', ' + esc(r.author) : ''}`, end: state(r.status) + `<time>${ago(r.created)}</time>` });

async function newCare(patient, r) {
    if (!patient && !r) { const near = Env.remote ? [] : arr(await api('patients:nearby', {}, true)); if (near.length === 1) patient = near[0]; }
    const v0 = r?.vitals || {};
    const out = await form({
        title: r ? 'Edit draft #' + r.id : 'New care report', wide: true, label: 'Save draft', draft: r || patient ? null : 'draft-care', fields: [
            !r && { k: 'person', label: 'Patient', type: 'person', value: patient || '' },
            { k: 'title', label: 'Complaint', span: 3, value: r?.title || '', placeholder: 'Chest pain, Mile High Club site' }, { k: 'location', label: 'Location', span: 3, value: r?.location || '' },
            ...VITALS.map(([k, l]) => ({ k: 'v_' + k, label: l, span: 2, max: 10, value: v0[k] || '' })),
            { k: 'injuries', label: 'Injuries', type: 'body', value: arr(r?.injuries).map(x => ({ ...x })) },
            { k: 'narrative', label: 'Narrative', type: 'area', h: 150, max: 12000, value: r?.narrative || '', placeholder: 'What you found, what the patient told you, how they changed.' },
            { k: 'treatment', label: 'Treatment given', type: 'area', h: 80, value: r?.treatment || '' }, { k: 'disposition', label: 'Outcome', type: 'select', options: E().dispositions, value: r?.disposition },
            { k: 'photos', label: 'Photos', type: 'photos', value: [...arr(r?.photos)] }],
        submit: v => {
            if (!r && !v.person) { toast('warning', null, 'Pick a patient first.'); return null; }
            return api('care:save', { id: r?.id, identifier: v.person?.id, title: v.title, location: v.location, narrative: v.narrative, treatment: v.treatment, disposition: v.disposition, photos: v.photos, injuries: v.injuries, vitals: Object.fromEntries(VITALS.map(([k]) => [k, v['v_' + k]])) });
        }
    });
    if (out) { toast('success', null, 'Draft saved. Sign it when the call is done.'); Shell.open('care', { id: out.id }); }
    return out;
}
async function newXray(p) {
    const r = await form({
        title: 'Order X-ray', label: 'Order X-ray', fields: [{ k: 'person', label: 'Patient', type: 'person', value: p || '', fixed: !!p }, { k: 'region', label: 'Body region', type: 'select', options: E().xray.regions, span: 2 }, { k: 'side', label: 'Side', type: 'select', options: [['', 'None'], 'Left', 'Right'], span: 2 }, { k: 'view', label: 'View', type: 'select', options: [['AP', 'Front (AP)'], ['LAT', 'Side (LAT)']], span: 2 }],
        submit: v => v.person ? api('xray:create', { ...v, identifier: v.person.id }) : (toast('warning', null, 'Pick a patient first.'), null)
    });
    if (r) Shell.open('xray', { id: r.id });
    return r;
}
Common.newcare = () => newCare();

/* ---------------- the bill, used by Patients and Health coverage ---------------- */
const Cover = {
    fees: () => arr(E().fees),
    html(w) {
        const s = w.s, y = s.p.policy, bar = (l, v) => `<div><div class="row"><span class="grow">${l}</span><b class="num">${Math.round(v * 100)}%</b></div><div class="meter" style="margin-top:calc(6*var(--u))"><i style="width:${v * 100}%"></i></div></div>`;
        if (!s.svc) { s.svc = []; s.fee = this.fees().length ? 0 : E().fee; s.rx = 0; }
        return `<div class="grid cover">${panel('Policy lookup', pad(y ? `${kv({ Plan: y.label, Member: y.serial, 'Valid until': day(y.expires), Remaining: until(y.expires) })}${bar('EMS services', y.cover)}${bar('Pharmacy', y.pharmacy)}` : '<span class="sec">No active policy. This patient pays the full price. Plans are sold at the pharmacy.</span>'))}
            ${panel('Services', `${this.fees().map((f, i) => `<label class="item"><span class="grow"><b>${esc(f.label)}</b></span><b class="num">${money(f.price)}</b><span class="sw"><input type="checkbox" data-a="svc" data-id="${i}" ${s.svc.includes(i) ? 'checked' : ''}><i></i></span></label>`).join('')}${pad(`<div class="grid" style="grid-template-columns:1fr 1fr"><div><span class="lab">Other fees</span><input class="in num" type="number" min="0" data-i="fee" value="${esc(s.fee)}"></div><div><span class="lab">Pharmacy</span><input class="in num" type="number" min="0" data-i="rx" value="${esc(s.rx)}"></div></div>`)}`)}
            <section class="panel total"><header><h3>Total fee</h3></header><div data-p="sum"></div></section></div>`;
    },
    set(w, k, v) { w.s[k] = Math.max(0, +v || 0); this.sum(w); },
    sum(w) {
        const s = w.s, y = s.p.policy || { cover: 0, pharmacy: 0 }, ems = s.svc.reduce((n, i) => n + this.fees()[i].price, 0) + (+s.fee || 0), rx = +s.rx || 0, a = Math.round(ems * y.cover), b = Math.round(rx * y.pharmacy), line = (l, v, c = '') => `<div class="row"><span class="grow sec">${l}</span><span class="num ${c}">${v}</span></div>`;
        draw(w, pad(`${line('EMS services', money(ems))}${line('Pharmacy', money(rx))}${line(`Plan pays, services ${Math.round(y.cover * 100)}%`, '-' + money(a), 'green')}${line(`Plan pays, pharmacy ${Math.round(y.pharmacy * 100)}%`, '-' + money(b), 'green')}<div class="due"><span class="lab">Patient pays</span><b class="num">${money(ems + rx - a - b)}</b></div><p class="muted small">An estimate. Nobody is charged from here.</p>`), 'sum');
    }
};
Common.svc = (w, on, el) => { const i = +el.dataset.id; w.s.svc = on ? [...w.s.svc, i] : w.s.svc.filter(x => x !== i); Cover.sum(w); };

/* ---------------- patients ---------------- */
app('patients', {
    title: 'Patients', sub: 'Identity and medical history', icon: 'hospital-user', group: 'Medical', perm: 'patients.view', service: 'ems', refresh: 'care',
    async load(w, a) { if (a.id) return this.show(w, a.id); if (w.s.id) return; this.front(w); },
    async front(w) {
        const r = await api('patients:recent'); if (!r) return; w.s.id = null;
        draw(w, `<div class="stackv fill"><div class="hero"><span class="tile"><i class="fa-solid fa-hospital-user"></i></span><div class="grow"><h1>Patient records</h1><p class="sec">Find a patient by name or citizen ID.</p></div><div style="width:calc(420*var(--u))">${find('Name or citizen ID')}</div></div>
            <div class="grid" style="flex:1;grid-template-columns:minmax(0,1.5fr) minmax(0,1fr)"><section class="panel"><header><h3 data-p="t">Recent patients</h3></header><div class="scroll" data-p="list"></div></section>${panel('Recent care', `<div class="scroll">${arr(r.care).map(x => careRow(x)).join('') || empty('notes-medical', 'No care reports yet.')}</div>`)}</div></div>`);
        this.list(w, arr(r.patients).map(p => ({ ...p, sub: `Last care ${ago(p.last)}, ${p.reports} report${p.reports === 1 ? '' : 's'}` })));
    },
    list(w, l) { draw(w, l.map(p => item({ act: 'pick', v: p.id, lead: avatar(p.photo, p.name), title: esc(p.name), sub: esc(p.sub || [p.dob, p.sex].filter(Boolean).join(', ')), end: '<i class="fa-solid fa-chevron-right muted small"></i>' })).join('') || empty('user-slash', 'No patient with that name.'), 'list'); },
    async show(w, id) {
        const p = await api('patients:get', { id }); if (!p) return; if (w.s.id !== id) { w.s.t = 'file'; w.s.svc = null; } w.s.id = id; w.s.p = p;
        const care = arr(p.care), last = care[0];
        draw(w, `<div class="stackv fill"><div class="hero">${avatar(p.photo, p.name, 'lg')}<div class="grow"><div class="row wrap"><h1>${esc(p.name)}</h1>${p.policy ? chip(p.policy.label, 'teal') : chip('No insurance')}${p.condition ? chip(p.condition, 'amber') : p.online ? chip('In the city', 'green') : ''}${p.allergies ? chip('Allergies: ' + p.allergies, 'amber') : ''}</div>${kv({ Born: p.dob, Sex: p.sex, Phone: p.phone, 'Blood group': p.blood })}</div>${btn('back', 'Back', 'arrow-left', 'sm')}${can('patients.edit') ? btn('edit', 'Medical file', 'pen', 'sm') : ''}${can('care.create') ? btn('new', 'New care report', 'plus', 'sm primary') : ''}</div>
            <div class="row">${seg('ptab', [['file', 'Medical record'], ['cover', 'Health coverage']], w.s.t || 'file')}</div>${w.s.t === 'cover' ? Cover.html(w) + '</div>' : `<div class="stats">${stat('Encounters', care.length, `${care.filter(c => c.status === 'draft').length} awaiting signature`)}${stat('Signed reports', care.filter(c => c.status === 'signed').length)}${stat('X-ray studies', arr(p.xrays).length)}${stat('Clinical events', arr(p.events).length, arr(p.events)[0] ? 'Last ' + ago(p.events[0].created) : '')}</div>
            <div class="grid" style="flex:1;grid-template-columns:minmax(0,1.15fr) minmax(0,1fr)"><div class="stackv">${panel('Encounters', `<div class="scroll">${care.map(c => careRow({ ...c, name: c.author, author: c.disposition })).join('') || empty('notes-medical', 'No care reports yet.')}</div>`, { count: care.length, cls: 'grow' })}${last?.narrative ? panel('Latest encounter', pad(`<p class="prose" style="max-height:calc(110*var(--u));overflow:auto">${esc(last.narrative)}</p>`), { style: 'flex:none' }) : ''}</div>
            <div class="stackv scroll">${homesPanel(p.homes)}${p.notes ? panel('Medical notes', pad(`<p class="prose">${esc(p.notes)}</p>`), { style: 'flex:none' }) : ''}${panel('Clinical timeline', arr(p.events).map(e => item({ tag: 'div', lead: '<span class="tile"><i class="fa-solid fa-syringe"></i></span>', title: esc(e.action), sub: esc(e.text || e.by), end: `<time>${ago(e.created)}</time>` })).join('') || '<div class="item muted">Treatments from the field show up here.</div>', { style: 'flex:none' })}
                ${panel('X-ray studies', arr(p.xrays).map(x => item({ act: 'xray', v: x.id, title: esc([x.side, x.region].filter(Boolean).join(' ')), sub: esc(x.finding || 'Not read yet'), end: state(x.status) })).join('') || '<div class="item muted">No studies.</div>', { right: can('xray.create') ? btn('film', '', 'plus', 'sm') : '', style: 'flex:none' })}
                ${panel('Coverage', pad(p.policy ? `${kv({ Plan: p.policy.label, 'Valid until': day(p.policy.expires), 'EMS fees': Math.round(p.policy.cover * 100) + '% covered', Pharmacy: Math.round(p.policy.pharmacy * 100) + '% off' })}` : '<span class="sec">No active policy.</span>'), { right: btn('ptab', 'Calculator', '', 'sm', 'cover'), style: 'flex:none' })}</div></div></div>`}`);
        if (w.s.t === 'cover') Cover.sum(w);
    },
    live(w, e) { if (e === 'refresh') w.s.id ? w.s.t === 'cover' || this.show(w, w.s.id) : this.front(w); },
    input: { fee: (w, v) => Cover.set(w, 'fee', v), rx: (w, v) => Cover.set(w, 'rx', v), async q(w, v) { if (v.length < 2) return; const l = await api('citizens:search', { q: v }); if (l) { draw(w, 'Search results', 't'); w.app.list(w, arr(l)); } } },
    on: {
        pick: (w, id) => w.app.show(w, id), back: w => w.app.front(w), new: w => newCare(w.s.p), film: w => newXray(w.s.p), ptab(w, t) { w.s.t = t; w.app.show(w, w.s.id); },
        async edit(w) { const p = w.s.p; if (await form({ title: 'Medical file', fields: [{ k: 'blood', label: 'Blood group', type: 'select', span: 2, options: [['', 'Unknown'], 'O-', 'O+', 'A-', 'A+', 'B-', 'B+', 'AB-', 'AB+'], value: p.blood || '' }, { k: 'allergies', label: 'Allergies', span: 4, value: p.allergies || '', max: 250 }, { k: 'notes', label: 'Conditions and notes', type: 'area', h: 150, max: 3000, value: p.notes || '' }], submit: v => api('patients:save', { id: p.id, ...v }) })) w.app.show(w, p.id); }
    }
});

/* ---------------- care reports ---------------- */
app('care', {
    title: 'Care reports', sub: 'Drafts, signatures and addenda', icon: 'file-medical', group: 'Medical', perm: 'patients.view', service: 'ems', refresh: 'care', badge: () => 0,
    async load(w, a) {
        if (!w.s.ready) { w.s.ready = true; w.s.f = 'all'; draw(w, split('Reports', can('care.create') ? btn('newcare', 'New', 'plus', 'sm primary') : '')); this.tools(w); }
        await this.list(w); if (a.id) this.show(w, a.id);
    },
    tools(w) { draw(w, find('Patient or complaint', w.s.q) + seg('filter', [['all', 'All'], ['draft', 'Drafts'], ['signed', 'Signed'], ['mine', 'Mine']], w.s.f, 'full'), 'tools'); },
    async list(w) { const l = arr(await api('care:list', { q: w.s.q, filter: w.s.f })); draw(w, String(l.length), 'n'); draw(w, l.map(r => item({ act: 'pick', v: r.id, on: r.id === w.s.id, title: esc(r.title), sub: `${esc(r.name)}, ${ago(r.created)}`, end: state(r.status) })).join('') || empty('file-medical', 'No reports here.'), 'list'); },
    async show(w, id) {
        const r = await api('care:get', { id: +id }); if (!r) return; w.s.id = +id; w.s.r = r; this.list(w); const v = r.vitals || {};
        detail(w, `<div class="hero"><div class="grow"><div class="row"><span class="lab" style="margin:0">Care report #${r.id}</span>${state(r.status)}</div><h1>${esc(r.title)}</h1><p class="sec small">${esc(r.author)}, ${date(r.created)}${r.location ? ', ' + esc(r.location) : ''}</p></div>${btn('citizen', r.name, 'user', 'sm', r.identifier)}${r.canEdit ? btn('vitals', 'Vitals', 'heart-pulse', 'sm') + btn('edit', 'Edit', 'pen', 'sm') + btn('del', '', 'trash', 'sm danger') : ''}${r.canSign ? btn('sign', 'Sign report', 'file-signature', 'sm primary') : ''}${r.status === 'signed' && can('care.create') ? btn('add', 'Addendum', 'plus', 'sm primary') : ''}</div>
            ${r.status === 'signed' ? `<div class="alertbar okbar"><i class="fa-solid fa-lock"></i>Signed by ${esc(r.signed_by)}, ${date(r.signed_at)}. Changes are added as addenda.</div>` : ''}
            <div class="stats vit">${VITALS.map(([k, l, u]) => `<div class="stat"><span class="lab">${l}</span><b>${esc(v[k] || '-')}</b><span>${v[k] ? u : ''}</span>${trend(arr(r.vlog), k)}</div>`).join('')}</div>
            <div class="grid" style="flex:1;grid-template-columns:minmax(0,1.5fr) minmax(0,1fr)">${panel('Narrative', `<div class="scroll">${pad(`<p class="prose">${esc(r.narrative || 'Nothing written yet.')}</p>${r.treatment ? `<div><span class="lab">Treatment given</span><p class="prose">${esc(r.treatment)}</p></div>` : ''}${kv({ Outcome: r.disposition })}${arr(r.photos).length ? thumbs(r.photos) : ''}`)}</div>`)}
            <div class="stackv">${arr(r.injuries).length ? panel('Injuries', `<div class="scroll"><div class="bodyform">${Body.html(r.injuries)}<div class="stackv">${arr(r.injuries).map((x, i) => `<div class="row"><span class="mk s${x.sev}">${i + 1}</span><span class="grow"><b>${esc(x.type)}</b><br><span class="sec small">${esc(x.part)}</span></span></div>`).join('')}</div></div></div>`, { count: arr(r.injuries).length, style: 'flex:1.6' }) : ''}${panel('Addenda', `<div class="scroll">${arr(r.addenda).map(a => `<div style="padding:calc(12*var(--u)) calc(14*var(--u));border-bottom:1px solid var(--soft)"><div class="row small"><b style="font-weight:600">${esc(a.author)}</b><span class="muted">${date(a.created)}</span></div><p class="prose" style="margin-top:calc(4*var(--u))">${esc(a.body)}</p></div>`).join('') || empty('comment-medical', r.status === 'signed' ? 'No addenda.' : 'Possible after signing.')}</div>`, { count: arr(r.addenda).length, cls: 'grow' })}${arr(r.xrays).length ? panel('X-rays', arr(r.xrays).map(x => item({ act: 'xray', v: x.id, title: esc([x.side, x.region].filter(Boolean).join(' ')), sub: esc(x.finding || 'Not read yet'), end: state(x.status) })).join(''), { style: 'flex:none' }) : ''}</div></div>`);
    },
    live(w, e) { if (e === 'refresh') this.list(w); }, input: { q(w, v) { w.s.q = v; w.app.list(w); } },
    on: {
        filter(w, v) { w.s.f = v; w.app.tools(w); w.app.list(w); }, pick: (w, id) => w.app.show(w, id), edit: w => newCare(null, w.s.r),
        async vitals(w) { if (await form({ title: 'New set of vitals', label: 'Add', fields: VITALS.map(([k, l, u]) => ({ k, label: `${l}, ${u}`, span: 2, max: 10 })), submit: v => api('care:vitals', { id: w.s.id, vitals: v }) })) w.app.show(w, w.s.id); },
        async sign(w) { if (await ask('Sign report', 'It locks for good. Later changes can only be added as addenda.', 'Sign and lock', false) && await api('care:sign', { id: w.s.id })) { toast('success', null, 'Report signed.'); w.app.show(w, w.s.id); } },
        async add(w) { if (await form({ title: 'Addendum', label: 'Add addendum', fields: [{ k: 'text', label: 'What changed or was missing', type: 'area', h: 150, max: 3000 }], submit: v => api('care:addendum', { id: w.s.id, text: v.text }) })) w.app.show(w, w.s.id); },
        async del(w) { if (await ask('Delete draft', 'The draft is removed for good.') && await api('care:delete', { id: w.s.id })) { w.s.id = null; browse(w); w.app.list(w); } }
    }
});

/* ---------------- hospital ---------------- */
app('hospital', {
    title: 'Hospital', sub: 'Beds, waiting room and arrivals', icon: 'hospital', group: 'Medical', perm: 'hospital.view', service: 'ems', refresh: 'hospital',
    async load(w) { const r = await api('hospital:board'); if (!r) return; w.s.r = r; w.s.id = w.s.id || arr(r.hospitals)[0]?.id; this.paint(w); },
    paint(w) {
        const all = arr(w.s.r.hospitals).map(x => ({ ...x, beds: arr(x.beds), waiting: arr(x.waiting), incoming: arr(x.incoming), tickets: arr(x.tickets) })), h = all.find(x => x.id === w.s.id), n = (x, s) => x.beds.filter(b => b.status === s).length, edit = can('hospital.manage');
        if (!h) return draw(w, empty('hospital', 'No hospitals in the config.'));
        w.s.h = h; const used = Math.round(n(h, 'occupied') / h.beds.length * 100), waiting = h.waiting.length + h.tickets.length, load = w.s.r.medics ? all.reduce((s, x) => s + n(x, 'occupied'), 0) / w.s.r.medics : 0;
        draw(w, `<div class="stackv fill"><div class="sites">${all.map(x => item({ act: 'pick', v: x.id, on: x.id === h.id, lead: '<span class="tile"><i class="fa-solid fa-hospital"></i></span>', title: esc(x.label), sub: `${n(x, 'available')} of ${x.beds.length} beds open`, end: x.waiting.length + x.tickets.length ? chip(x.waiting.length + x.tickets.length + ' waiting', 'amber') : '' })).join('')}
            <div class="item"><span class="grow"><b>Shift load</b><span class="sub">${w.s.r.medics} on duty, ${load.toFixed(1)} patients each</span></span><div class="meter ${load > 2 ? 'amber' : ''}" style="width:calc(80*var(--u))"><i style="width:${Math.min(100, load * 33)}%"></i></div></div></div>
            <div class="hero"><div class="grow"><span class="lab">${esc(h.sub || '')}</span><h1>${esc(h.label)}</h1></div>${btn('gps', '', 'location-dot', 'sm', h.x + ',' + h.y)}<div class="stats" style="width:calc(480*var(--u))">${stat('Open', n(h, 'available'))}${stat('Occupied', n(h, 'occupied'))}${stat('Reserved', n(h, 'reserved'))}${stat('Waiting', waiting)}</div></div>
            <div class="grid" style="flex:1;grid-template-columns:minmax(0,1.5fr) minmax(0,1fr)"><section class="panel"><header><h3>Bed board</h3><span class="grow"></span><span class="small sec">${used}% occupied</span><div class="meter ${used > 75 ? 'amber' : ''}" style="width:calc(90*var(--u))"><i style="width:${used}%"></i></div></header><div class="scroll beds">${h.beds.map(b => `<button type="button" class="bed ${b.status}" ${edit ? `data-a="bed" data-v="${b.bed}"` : ''}><span class="tile"><i class="fa-solid fa-bed-pulse"></i></span><span class="grow"><b>Bed ${b.bed}</b><br><span class="sec small cut" style="display:block">${esc(b.name || (b.status === 'available' ? 'Ready' : b.status === 'reserved' ? 'Incoming' : 'Admitted'))}</span></span>${state(b.status)}</button>`).join('')}</div></section>
            <div class="stackv">${panel('Waiting room', `<div class="scroll">${[...h.waiting.map(q => item({ tag: 'div', lead: `<span class="code">${q.number}</span>`, title: esc(q.name), sub: esc([q.note, ago(q.created)].filter(Boolean).join(', ')), end: edit ? btn('admit', 'Admit', '', 'sm', q.id) + btn('done', '', 'xmark', 'sm', q.id) : '' })), ...h.tickets.map(t => item({ tag: 'div', lead: `<span class="code ${t.triage === 1 ? 'p1' : ''}">${esc(t.prefix)}-${t.number}</span>`, title: esc(t.name || 'Walk-in'), sub: `Check-in desk, ${ago(t.issued)}` }))].join('') || empty('chair', 'Nobody is waiting.')}</div>`, { count: waiting, cls: 'grow', right: edit ? btn('add', '', 'plus', 'sm') : '' })}
                ${panel('Incoming transports', `<div class="scroll">${h.incoming.map(q => item({ tag: 'div', lead: '<span class="tile"><i class="fa-solid fa-truck-medical"></i></span>', title: esc(q.name), sub: esc(q.note || ''), end: chip(q.eta > now() ? Math.ceil((q.eta - now()) / 60) + ' min' : 'Arriving', 'amber') + (edit ? btn('admit', 'Admit', '', 'sm', q.id) + btn('done', '', 'xmark', 'sm', q.id) : '') })).join('') || empty('truck-medical', 'Nothing on the way.')}</div>`, { count: h.incoming.length, cls: 'grow', right: edit ? btn('incoming', '', 'plus', 'sm') : '' })}${panel('On-shift team', `<div class="scroll">${arr(w.s.r.team).map(u => { const st = statusOf(u.status); return item({ tag: 'div', lead: avatar(u.photo, u.name, 'sm'), title: esc(u.name), sub: esc([u.callsign, u.grade].filter(Boolean).join(', ')), end: chip(st.label, st.tone) }); }).join('') || empty('users', 'Nobody is on duty.')}</div>`, { count: w.s.r.medics, cls: 'grow' })}</div></div></div>`);
    },
    live(w, e) { if (e === 'refresh' || e === 'units') this.load(w); },
    on: {
        pick(w, id) { w.s.id = id; w.app.paint(w); },
        bed(w, n) { const b = w.s.h.beds.find(x => x.bed === +n); w.app.setBed(w, b.bed, b); },
        async admit(w, id) { const free = w.s.h.beds.filter(b => b.status !== 'occupied'); const q = [...w.s.h.waiting, ...w.s.h.incoming].find(x => x.id === +id); if (!free.length) return toast('warning', null, 'No free bed in this hospital.'); await form({ title: 'Admit ' + q.name, label: 'Admit', fields: [{ k: 'bed', label: 'Bed', type: 'select', options: free.map(b => [b.bed, `Bed ${b.bed}${b.status === 'reserved' ? ', reserved' : ''}`]) }], submit: v => api('hospital:bed', { hospital: w.s.id, bed: +v.bed, status: 'occupied', identifier: q.identifier, name: q.name, queue: q.id }) }); },
        done: (w, id) => api('hospital:done', { id: +id }), add: w => w.app.queue(w, 'waiting'), incoming: w => w.app.queue(w, 'incoming')
    },
    setBed(w, bed, b) { return form({ title: 'Bed ' + bed, label: 'Save bed', fields: [{ k: 'status', label: 'Status', type: 'select', options: [['available', 'Available'], ['occupied', 'Occupied'], ['reserved', 'Reserved']], value: b.status === 'available' ? 'occupied' : b.status }, { k: 'person', label: 'Patient', type: 'person', value: b.identifier ? { id: b.identifier, name: b.name } : '' }, { k: 'name', label: 'Or a description', value: b.identifier ? '' : b.name || '', placeholder: 'Unidentified male, 40s', max: 80 }], submit: v => api('hospital:bed', { hospital: w.s.id, bed, status: v.status, identifier: v.person?.id, name: v.name }) }); },
    queue(w, kind) { return form({ title: kind === 'incoming' ? 'Announce transport' : 'Add to waiting room', label: 'Add', fields: [{ k: 'person', label: 'Patient', type: 'person' }, { k: 'name', label: 'Or a description', placeholder: 'Unidentified male, 40s', max: 80 }, { k: 'note', label: 'Condition', span: kind === 'incoming' ? 4 : 6, max: 120 }, kind === 'incoming' && { k: 'eta', label: 'Minutes', type: 'number', span: 2, value: 5, maxv: 60 }], submit: v => api('hospital:queue', { hospital: w.s.id, kind, identifier: v.person?.id, name: v.name, note: v.note, eta: +v.eta }) }); }
});

/* ---------------- X-ray films, drawn from the study ---------------- */
const Film = {
    // every region: bones as thick lines [x1,y1,x2,y2,width] on a 300 x 420 plate, `at` = where a finding sits
    R: {
        'Lower leg': { b: [[132, 30, 126, 390, 34], [172, 50, 176, 380, 15]], j: [[140, 28, 46, 24], [140, 396, 38, 20]], skin: 78, at: [128, 235] },
        'Upper leg': { b: [[172, 60, 146, 390, 38], [172, 60, 132, 36, 28]], j: [[122, 30, 30, 30], [146, 396, 50, 24]], skin: 104, at: [160, 220] },
        'Upper arm': { b: [[150, 50, 152, 380, 30]], j: [[146, 40, 36, 34], [152, 392, 44, 20]], skin: 74, at: [151, 205] },
        Forearm: { b: [[128, 40, 122, 385, 20], [172, 36, 178, 385, 22]], j: [[150, 30, 44, 22], [150, 398, 44, 16]], skin: 72, at: [124, 240] },
        Hand: { b: [[96, 190, 74, 70, 13], [128, 182, 118, 34, 13], [158, 182, 160, 26, 13], [188, 188, 202, 46, 13], [212, 260, 262, 170, 14], [110, 270, 98, 200, 15], [134, 268, 130, 194, 15], [160, 268, 160, 194, 15], [184, 270, 190, 200, 15], [138, 330, 136, 410, 24], [174, 330, 178, 410, 20]], j: [[126, 296, 20, 17], [158, 296, 20, 17], [188, 300, 16, 15]], skin: 40, at: [160, 232] },
        Foot: { b: [[120, 60, 122, 160, 15], [146, 52, 146, 160, 14], [170, 58, 168, 162, 14], [192, 70, 188, 166, 13], [214, 86, 206, 174, 12], [122, 170, 130, 250, 18], [148, 170, 148, 250, 16], [170, 172, 166, 250, 16], [190, 176, 182, 252, 14], [152, 330, 152, 390, 50]], j: [[136, 270, 26, 18], [170, 274, 24, 18], [152, 312, 36, 24]], skin: 46, at: [148, 212] },
        Pelvis: { b: [[60, 110, 130, 210, 40], [240, 110, 170, 210, 40], [110, 230, 100, 300, 24], [190, 230, 200, 300, 24], [106, 300, 150, 276, 20], [194, 300, 150, 276, 20], [66, 280, 48, 410, 34], [234, 280, 252, 410, 34]], j: [[150, 170, 32, 46], [80, 256, 26, 26], [220, 256, 26, 26]], skin: 70, spine: [20, 130], at: [96, 256] },
        'Chest / ribs': { ribs: true, spine: [20, 400], j: [], b: [[60, 58, 142, 74, 12], [240, 58, 158, 74, 12]], skin: 0, at: [226, 220] },
        'Cervical spine': { b: [], j: [[150, 40, 62, 40]], spine: [84, 330], neck: true, skin: 66, at: [150, 205] },
        Skull: { skull: true, b: [], j: [], spine: [330, 420], skin: 0, at: [206, 118] }
    },
    svg(x) {
        const r = this.R[x.region] || this.R['Lower leg'], id = 'f' + x.id, broken = /racture/.test(x.finding || ''), shift = /Displaced|Dislocation/.test(x.finding || '') ? 13 : 0, [ax, ay] = r.at, L = [];
        const bone = (a, off = 0) => { const [x1, y1, x2, y2, w] = a; return `<line x1="${x1 + off}" y1="${y1}" x2="${x2 + off}" y2="${y2}" stroke="#d5dadd" stroke-width="${w}" stroke-linecap="round"/><line x1="${x1 + off}" y1="${y1}" x2="${x2 + off}" y2="${y2}" stroke="#8d969c" stroke-width="${w * .42}" stroke-linecap="round" opacity=".6"/>`; };
        const near = b => broken && Math.min(b[0], b[2]) - b[4] / 2 - 4 <= ax && Math.max(b[0], b[2]) + b[4] / 2 + 4 >= ax && Math.min(b[1], b[3]) < ay && Math.max(b[1], b[3]) > ay;
        r.b.forEach(b => {
            if (!near(b)) return L.push(bone(b));
            const t = (ay - b[1]) / (b[3] - b[1]), mx = b[0] + (b[2] - b[0]) * t;
            L.push(`<g clip-path="url(#${id}u)">${bone(b)}</g><g clip-path="url(#${id}d)">${bone(b, shift)}</g><path d="M${mx - b[4] * .75} ${ay - 9} l${b[4] * .5} 9 l${b[4] * .3} -3 l${b[4] * .75} 12" stroke="#0a0c0d" stroke-width="3.2" fill="none"/>`);
        });
        (r.j || []).forEach(([cx, cy, rx, ry]) => L.push(`<ellipse cx="${cx}" cy="${cy}" rx="${rx}" ry="${ry}" fill="#c3cacd"/><ellipse cx="${cx}" cy="${cy}" rx="${rx * .7}" ry="${ry * .65}" fill="#99a2a7" opacity=".7"/>`));
        if (r.spine) for (let y = r.spine[0]; y < r.spine[1]; y += 26) L.push(`<rect x="${r.neck ? 128 : 134}" y="${y}" width="${r.neck ? 44 : 32}" height="20" rx="5" fill="#c9cfd2"/><ellipse cx="150" cy="${y + 10}" rx="6" ry="5" fill="#868f94"/>`);
        if (r.ribs) { for (let i = 0; i < 9; i++) { const y = 82 + i * 30, w = 70 + Math.sin((i + 1.4) / 3.3) * 34; for (const s of [-1, 1]) L.push(`<path d="M${150 + s * 14} ${y} C${150 + s * w * .8} ${y - 26},${150 + s * (w + 18)} ${y + 12},${150 + s * w * .86} ${y + 46}" stroke="#aeb6ba" stroke-width="9" fill="none" opacity=".85"/>`); } L.push('<ellipse cx="170" cy="250" rx="46" ry="58" fill="#aab2b6" opacity=".45"/>'); if (broken) L.push(`<path d="M${ax - 8} ${ay - 12} l7 10 l-3 6 l12 12" stroke="#06080a" stroke-width="4" fill="none"/>`); }
        if (r.skull) L.push(`<ellipse cx="150" cy="150" rx="98" ry="112" fill="#7f898e"/><ellipse cx="150" cy="150" rx="98" ry="112" fill="none" stroke="#dde2e4" stroke-width="11"/><path d="M84 215 Q96 330 150 336 Q204 330 216 215" fill="#a9b1b5"/><ellipse cx="112" cy="190" rx="27" ry="23" fill="#3a4246"/><ellipse cx="188" cy="190" rx="27" ry="23" fill="#3a4246"/><path d="M150 196 l-15 44 h30 z" fill="#3f474b"/><path d="M106 272 h88 M112 286 h76" stroke="#e6eaec" stroke-width="10" stroke-dasharray="7 2.5"/>${broken ? `<path d="M${ax - 20} ${ay - 48} l12 26 l-7 16 l18 24 l-3 20" stroke="#0a0c0d" stroke-width="3.6" fill="none"/>` : ''}`);
        if (/Foreign/.test(x.finding || '')) L.push(`<path d="M${ax + 16} ${ay - 12} l16 -5 l7 14 l-13 12 l-13 -7 z" fill="#fff"/>`);
        const flip = x.side === 'Left' ? 'transform="translate(300 0) scale(-1 1)"' : '';
        return `<svg viewBox="0 0 300 420" preserveAspectRatio="xMidYMid meet"><defs><radialGradient id="${id}g"><stop offset="0" stop-color="#39434a"/><stop offset="1" stop-color="#090c0e"/></radialGradient><filter id="${id}b" x="-10%" y="-10%" width="120%" height="120%"><feGaussianBlur stdDeviation="1.5"/></filter><filter id="${id}s"><feGaussianBlur stdDeviation="9"/></filter><clipPath id="${id}u"><path d="M0 0H300V${ay + 8}L0 ${ay - 8}Z"/></clipPath><clipPath id="${id}d"><path d="M0 ${ay - 8}L300 ${ay + 8}V420H0Z"/></clipPath></defs><rect width="300" height="420" fill="url(#${id}g)"/><g ${flip}>${r.skin ? `<path d="M${150 - r.skin} -10 Q${140 - r.skin} 210 ${150 - r.skin * .8} 430 H${150 + r.skin * .8} Q${160 + r.skin} 210 ${150 + r.skin} -10 Z" fill="#56626a" opacity=".55" filter="url(#${id}s)"/>` : ''}<g filter="url(#${id}b)">${L.join('')}</g></g></svg>`;
    }
};
app('xray', {
    title: 'X-ray', sub: 'Studies and findings', icon: 'x-ray', group: 'Medical', perm: 'xray.view', service: 'ems', refresh: 'xray',
    async load(w, a) { if (!w.s.ready) { w.s.ready = true; draw(w, split('Studies', can('xray.create') ? btn('new', 'Order', 'plus', 'sm primary') : '')); draw(w, find('Patient or region'), 'tools'); } await this.list(w); if (a.id) this.show(w, a.id); },
    async list(w) { const l = arr(await api('xray:list', { q: w.s.q })); draw(w, String(l.length), 'n'); draw(w, l.map(x => item({ act: 'pick', v: x.id, on: x.id === w.s.id, title: esc(x.name), sub: esc(`${[x.side, x.region].filter(Boolean).join(' ')}, ${x.view}`), end: state(x.status) })).join('') || empty('x-ray', 'No studies here.'), 'list'); },
    async show(w, id) {
        const x = await api('xray:get', { id: +id }); if (!x) return; w.s.id = +id; w.s.x = x; w.s.z = 1; w.s.px = w.s.py = 0; this.list(w); const edit = can('xray.create') && x.status !== 'reviewed';
        detail(w, `<div class="hero"><span class="tile"><i class="fa-solid fa-x-ray"></i></span><div class="grow"><span class="lab">Study XR-${String(x.id).padStart(5, '0')}</span><h1>${esc(x.name)}</h1></div>${btn('citizen', 'Patient record', 'user', 'sm', x.identifier)}${edit ? btn('read', x.status === 'issued' ? 'Record finding' : 'Review', 'pen', 'sm primary') : ''}</div>
            <div class="grid" style="flex:1;grid-template-columns:minmax(0,1fr) calc(290*var(--u))"><section class="panel"><header><h3>${esc([x.side, x.region].filter(Boolean).join(' '))}</h3><span class="grow"></span>${btn('zoom', '', 'minus', 'sm', -1)}${btn('zoom', '', 'plus', 'sm', 1)}${btn('invert', '', 'circle-half-stroke', 'sm')}</header><div class="film" data-film>${Film.svg(x)}<small>${esc(x.view)}, ${day(x.created)}</small>${x.side ? `<span class="side">${x.side[0]}</span>` : ''}</div></section>
            <div class="stackv scroll">${arr(x.others).length ? panel('Other films', `<div class="films">${arr(x.others).map(o => `<button type="button" data-a="pick" data-v="${o.id}" title="${esc(o.finding || 'Not read yet')}"><span class="film">${Film.svg(o)}</span><span class="cut">${esc([o.side, o.region].filter(Boolean).join(' '))}</span></button>`).join('')}</div>`, { count: arr(x.others).length, style: 'flex:none' }) : ''}${panel('Study record', pad(`<div class="row wrap">${['issued', 'completed', 'reviewed'].map((s, i) => { const at = ['issued', 'completed', 'reviewed'].indexOf(x.status); return `<span class="chip ${i <= at ? 'teal' : ''}">${i <= at ? '<i class="fa-solid fa-check"></i>' : ''}${cap(s)}</span>`; }).join('')}</div><div><span class="lab">Finding</span><b style="font-size:calc(16*var(--u))">${esc(x.finding || 'Not read yet')}</b></div>${x.severity ? `<div><span class="lab">Severity ${x.severity} of 4</span><div class="meter ${x.severity > 2 ? 'amber' : ''}"><i style="width:${x.severity * 25}%"></i></div></div>` : ''}${x.note ? `<p class="prose">${esc(x.note)}</p>` : ''}${kv({ Taken: date(x.created), 'Taken by': x.medic, 'Reviewed by': x.reviewed_by })}`), { style: 'flex:none' })}
                ${panel('Care report', x.care_id ? item({ act: 'care', v: x.care_id, title: esc(x.care_title || 'Report #' + x.care_id), sub: 'Attached to this report' }) : pad(arr(x.cases).length && can('xray.create') ? `<select class="in" data-a="attach">${opts([['', 'Attach to a report'], ...arr(x.cases).map(c => [c.id, c.title])], '')}</select>` : '<span class="sec">This patient has no care report yet.</span>'), { style: 'flex:none' })}</div></div>`);
        const f = $('[data-film]', w.body), set = () => { $('svg', f).style.transform = `translate(${w.s.px}px,${w.s.py}px) scale(${w.s.z})`; }; w.s.set = set;
        f.addEventListener('wheel', e => { e.preventDefault(); w.s.z = Math.max(1, Math.min(5, w.s.z * (e.deltaY < 0 ? 1.15 : .87))); if (w.s.z === 1) w.s.px = w.s.py = 0; set(); }, { passive: false });
        f.addEventListener('pointerdown', e => { const sx = e.clientX - w.s.px, sy = e.clientY - w.s.py, mv = v => { w.s.px = v.clientX - sx; w.s.py = v.clientY - sy; set(); }, up = () => { removeEventListener('pointermove', mv); removeEventListener('pointerup', up); }; addEventListener('pointermove', mv); addEventListener('pointerup', up); });
    },
    live(w, e) { if (e === 'refresh') this.list(w); }, input: { q(w, v) { w.s.q = v; w.app.list(w); } },
    on: {
        pick: (w, id) => w.app.show(w, id), new: () => newXray(), zoom(w, d) { w.s.z = Math.max(1, Math.min(5, w.s.z * (d > 0 ? 1.3 : .77))); if (w.s.z === 1) w.s.px = w.s.py = 0; w.s.set(); }, invert: w => $('[data-film]', w.body).classList.toggle('inv'),
        async attach(w, id) { if (id && await api('xray:update', { id: w.s.id, care: +id })) w.app.show(w, w.s.id); },
        async read(w) { const x = w.s.x; if (await form({ title: 'Film finding', label: 'Save finding', fields: [{ k: 'finding', label: 'Finding', type: 'select', span: 4, options: E().xray.findings, value: x.finding || undefined }, { k: 'severity', label: 'Severity', type: 'select', span: 2, options: [['1', '1, minor'], ['2', '2, moderate'], ['3', '3, serious'], ['4', '4, critical']], value: String(x.severity || 1) }, { k: 'note', label: 'Notes', type: 'area', max: 1500, value: x.note || '' }, { k: 'review', label: 'Final review. The study locks after this.', type: 'toggle', value: x.status === 'completed' }], submit: v => api('xray:update', { id: x.id, ...v, severity: +v.severity }) })) w.app.show(w, x.id); }
    }
});

/* ---------------- coverage, pharmacy ---------------- */
app('coverage', {
    title: 'Health coverage', sub: 'Policies, benefits and the bill', icon: 'shield-heart', group: 'Medical', perm: 'patients.view', service: 'ems',
    async load(w, a) {
        if (!w.s.ready) { w.s.ready = true; draw(w, split('Patients', '')); draw(w, find('Name or citizen ID'), 'tools'); const r = await api('patients:recent'); this.list(w, arr(r?.patients)); }
        if (a.id) this.show(w, a.id);
    },
    list(w, l) { w.s.l = l; draw(w, String(l.length), 'n'); draw(w, l.map(p => item({ act: 'pick', v: p.id, on: p.id === w.s.id, lead: avatar(p.photo, p.name), title: esc(p.name) })).join('') || empty('user-slash', 'No patients here.'), 'list'); },
    async show(w, id) { const p = await api('patients:get', { id }); if (!p) return; w.s.svc = null; w.s.id = id; w.s.p = p; this.list(w, w.s.l); this.paint(w); },
    paint(w) {
        const p = w.s.p, y = p.policy;
        detail(w, `<div class="hero">${avatar(p.photo, p.name)}<div class="grow"><h1>${esc(p.name)}</h1><p class="sec">${y ? `${esc(y.label)}, valid until ${day(y.expires)}` : 'No active policy'}</p></div>${btn('citizen', 'Patient record', 'user', 'sm', p.id)}</div>
            ${Cover.html(w)}`); Cover.sum(w);
    },
    input: { async q(w, v) { if (v.length < 2) return; const l = await api('citizens:search', { q: v }); if (l) w.app.list(w, arr(l)); }, fee: (w, v) => Cover.set(w, 'fee', v), rx: (w, v) => Cover.set(w, 'rx', v) },
    on: { pick: (w, id) => w.app.show(w, id) }
});
app('pharmacy', {
    title: 'Pharmacy', sub: 'Dispense to a patient', icon: 'prescription-bottle-medical', group: 'Medical', perm: 'pharmacy.dispense', service: 'ems', when: () => !Env.remote,
    load(w) { w.s.f = w.s.f || 'All'; draw(w, `<div class="stackv fill"><div class="row">${find('Find a product')}<span data-p="cat"></span></div><section class="panel" style="flex:1"><div class="scroll rx" data-p="list"></div></section></div>`); this.paint(w); },
    paint(w) {
        const all = arr(E().pharmacy), cats = [...new Set(all.map(p => p.category))], q = (w.s.q || '').toLowerCase();
        draw(w, seg('cat', ['All', ...cats].map(c => [c, c]), w.s.f), 'cat');
        draw(w, cats.filter(c => w.s.f === 'All' || c === w.s.f).map(c => [c, all.filter(p => p.category === c && (p.label + p.category).toLowerCase().includes(q))]).filter(([, l]) => l.length).map(([c, l]) => `<div class="set"><span class="lab">${esc(c)}</span><div class="prods">${l.map(p => `<div class="prod"><span class="tile"><i class="fa-solid fa-${esc(p.icon)}"></i></span><span class="grow"><b class="cut">${esc(p.label)}</b><span class="num">${money(p.price)}</span></span>${btn('give', 'Dispense', '', 'sm primary', p.item)}</div>`).join('')}</div></div>`).join('') || empty('prescription-bottle-medical', 'Nothing with that name.'), 'list');
    },
    input: { q(w, v) { w.s.q = v; w.app.paint(w); } },
    on: {
        cat(w, v) { w.s.f = v; w.app.paint(w); },
        async give(w, key) {
            const near = arr(await api('patients:nearby')), p = arr(E().pharmacy).find(x => x.item === key);
            if (!near.length) return toast('info', null, 'No patient is standing next to you.');
            const r = await form({ title: p.label, label: 'Dispense', fields: [{ k: 'identifier', label: 'Patient', type: 'select', span: 4, options: near.map(n => [n.id, n.name]) }, { k: 'count', label: 'Amount', type: 'number', span: 2, value: 1, min: 1, maxv: 5 }], submit: v => api('pharmacy:dispense', { item: key, identifier: v.identifier, count: +v.count }) });
            if (r) toast('success', r.name, `${p.label} handed over, ${money(r.total)}${r.payment === 'unpaid' ? ' not paid' : ''}.`);
        }
    }
});

/* ---------------- protocols, activity ---------------- */
app('protocols', {
    title: 'Protocols', sub: 'How we do it', icon: 'book-medical', group: 'Department', perm: 'protocols.view', service: 'ems',
    async load(w) { w.s.l = arr(await api('protocols:list')); if (!w.s.l.some(p => p.id === w.s.id)) w.s.id = w.s.l[0]?.id; this.paint(w); },
    paint(w) { const p = w.s.l.find(x => x.id === w.s.id), e = can('protocols.edit'); draw(w, `<div class="stackv fill"><div class="row wrap">${w.s.l.map(x => `<button type="button" class="chip ${x.id === w.s.id ? 'on' : ''}" data-a="pick" data-v="${x.id}">${esc(x.title)}</button>`).join('')}<span class="grow"></span>${e ? btn('new', 'New protocol', 'plus', 'sm primary') : ''}</div>${p ? panel(p.title, `<div class="scroll"><p class="prose" style="padding:calc(18*var(--u));font-size:calc(14*var(--u));line-height:1.9">${esc(p.body)}</p></div><p class="muted small" style="padding:calc(10*var(--u)) calc(18*var(--u));border-top:1px solid var(--soft)">Last changed by ${esc(p.author)}, ${day(p.updated)}</p>`, { right: e ? btn('edit', 'Edit', 'pen', 'sm') + btn('del', '', 'trash', 'sm danger') : '', cls: 'grow' }) : panel('Protocol', empty('book-medical', 'No protocols yet.'), { cls: 'grow' })}</div>`); },
    async edit(w, p = {}) { const r = await form({ title: p.id ? 'Edit protocol' : 'New protocol', wide: true, fields: [{ k: 'title', label: 'Title', value: p.title || '' }, { k: 'body', label: 'Steps', type: 'area', h: 300, max: 8000, value: p.body || '' }], submit: v => api('protocols:save', { id: p.id, ...v }) }); if (r) { w.s.id = r.id; this.load(w); } },
    on: { pick(w, id) { w.s.id = +id; w.app.paint(w); }, new: w => w.app.edit(w), edit: w => w.app.edit(w, w.s.l.find(x => x.id === w.s.id)), async del(w) { if (await ask('Delete protocol', 'It is removed for every medic.') && await api('protocols:delete', { id: w.s.id })) w.app.load(w); } }
});
app('activity', {
    title: 'Activity log', sub: 'Who did what', icon: 'clock-rotate-left', group: 'Department', perm: 'activity.view', service: 'ems',
    async load(w) { const l = arr(await api('log:list')); draw(w, panel('Last actions', `<div class="scroll">${l.map(x => item({ tag: 'div', title: esc(x.action), sub: esc(x.subject), end: `<span class="sec small">${esc(x.author)}</span><time style="width:calc(70*var(--u));text-align:right">${ago(x.created)}</time>` })).join('') || empty('clock-rotate-left', 'Nothing yet.')}</div>`, { count: l.length, cls: 'fill', right: btn('reload', '', 'arrows-rotate', 'sm') })); },
    on: { reload: w => w.app.load(w) }
});

/* ---------------- mass casualty triage ---------------- */
const TRI = [['red', 'Immediate', 'Cannot wait'], ['yellow', 'Delayed', 'Serious, but stable'], ['green', 'Minor', 'Can walk'], ['black', 'Expectant', 'No signs of life']];
app('triage', {
    title: 'Triage', sub: 'Mass casualty scenes', icon: 'tags', group: 'Medical', perm: 'triage.use', service: 'ems', refresh: 'triage',
    async load(w) {
        const r = await api('triage:board', { id: w.s.id }); if (!r) return; const s = w.s; s.r = r; s.id = r.id || null; const list = arr(r.incidents), i = list.find(x => x.id === s.id), all = arr(r.patients), on = i?.status === 'open', here = all.filter(p => p.status === 'scene'), sent = all.filter(p => p.status !== 'scene');
        draw(w, `<div class="stackv fill"><div class="hero"><div class="grow">${i ? `<span class="lab">${on ? 'Open scene' : 'Closed scene'}, ${ago(i.created)}</span><h1>${esc(i.title)}</h1><p class="sec">${esc(i.street || '')}</p>` : '<h1>No open scene</h1><p class="sec">Open one when there are more patients than medics.</p>'}</div>${list.length ? `<select class="in" style="width:calc(230*var(--u))" data-a="scene">${opts([!i && ['', 'Past scenes'], ...list.map(x => [x.id, `${x.title}, ${x.patients}`])].filter(Boolean), s.id)}</select>` : ''}${on ? btn('add', 'Tag patient', 'plus', 'primary') + btn('close', 'Close scene', 'check') : btn('open', 'Open a scene', 'plus', 'primary')}</div>
            ${i ? `<div class="tri">${TRI.map(([k, l, t]) => { const p = here.filter(x => x.colour === k); return `<section class="tcol t-${k}" data-col="${k}"><header><b>${l}</b><span class="sec small grow">${t}</span><b class="num">${p.length}</b></header><div class="scroll">${p.map(x => `<div class="tag1" data-p1="${x.id}"><b class="num">${x.tag}</b><div class="grow"><b class="cut">${esc(x.name || 'Unknown patient')}</b><span class="sec small">${esc([x.note, x.place].filter(Boolean).join(', ') || x.medic)}</span></div>${on ? btn('send', '', 'truck-medical', 'sm', x.id) : ''}</div>`).join('')}</div></section>`; }).join('')}</div>
            ${panel('Taken to hospital', `<div class="strip">${sent.map(x => item({ tag: 'div', lead: `<span class="code">${x.tag}</span>`, title: esc(x.name || 'Unknown patient'), sub: esc(x.hospital) })).join('') || '<span class="muted">Nobody yet.</span>'}</div>`, { count: sent.length, style: 'flex:none' })}` : `<section class="panel" style="flex:1">${empty('tags', 'Every medic sees the same board, live.')}</section>`}</div>`);
        if (on) $$('.tag1', w.body).forEach(el => el.addEventListener('pointerdown', e => dragOnto(el, e, '.tcol', t => api('triage:move', { id: +el.dataset.p1, colour: t.dataset.col }))));
    },
    live(w, e) { if (e === 'refresh' && !$('.ghost')) this.load(w); },
    on: {
        scene(w, v) { w.s.id = +v; w.app.load(w); },
        async open(w) { const at = await native('where'), r = await form({ title: 'Open a scene', label: 'Open scene', fields: [{ k: 'title', label: 'What happened', placeholder: 'Bus crash on Route 68', max: 120 }], submit: v => api('triage:open', { ...v, street: at?.street }) }); if (r) { w.s.id = r.id; w.app.load(w); } },
        add: w => form({ title: 'Tag patient', label: 'Tag', fields: [{ k: 'colour', label: 'Colour', type: 'select', options: TRI.map(([k, l, t]) => [k, `${cap(k)}: ${l}. ${t}`]) }, { k: 'person', label: 'Patient, if known', type: 'person' }, { k: 'name', label: 'Or a description', max: 80, span: 3, placeholder: 'Woman, 30s, blue coat' }, { k: 'place', label: 'Where', max: 80, span: 3 }, { k: 'note', label: 'Injury', max: 200 }], submit: v => api('triage:add', { incident: w.s.id, colour: v.colour, identifier: v.person?.id, name: v.name, place: v.place, note: v.note }) }),
        send: (w, id) => form({ title: 'Send to hospital', label: 'Send', fields: [{ k: 'hospital', label: 'Hospital', type: 'select', span: 4, options: E().hospitals }, { k: 'eta', label: 'Minutes', type: 'number', span: 2, value: 5, min: 1, maxv: 60 }], submit: v => api('triage:send', { id: +id, hospital: v.hospital, eta: +v.eta }) }),
        async close(w) { if (await ask('Close scene', 'The board stays readable. Nobody can be added any more.', 'Close scene', false)) api('triage:close', { id: w.s.id }); }
    }
});
