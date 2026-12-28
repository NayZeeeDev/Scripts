// Traffic stops, impound, case boards, bulletins, insights.

const clockUp = t => { const s = Math.max(0, now() - t); return `${Math.floor(s / 60)}:${String(s % 60).padStart(2, '0')}`; };
// drag an element onto a drop target. done(target) runs when it lands on one
function dragOnto(el, e, target, done) {
    if (e.button || e.target.closest('button')) return;
    const b = el.getBoundingClientRect(), sx = e.clientX, sy = e.clientY; let ghost, over;
    const move = v => {
        if (!ghost) { if (Math.hypot(v.clientX - sx, v.clientY - sy) < 6) return; ghost = el.cloneNode(true); ghost.classList.add('ghost'); ghost.style.width = b.width + 'px'; ghost.style.margin = 0; document.body.appendChild(ghost); el.classList.add('dim'); }
        ghost.style.left = v.clientX - (sx - b.left) + 'px'; ghost.style.top = v.clientY - (sy - b.top) + 'px';
        const t = document.elementFromPoint(v.clientX, v.clientY)?.closest?.(target);
        if (t !== over) { over?.classList.remove('over'); over = t; over?.classList.add('over'); }
    };
    const up = () => { removeEventListener('pointermove', move); removeEventListener('pointerup', up); ghost?.remove(); el.classList.remove('dim'); over?.classList.remove('over'); if (ghost && over) done(over); };
    addEventListener('pointermove', move); addEventListener('pointerup', up);
}

/* ---------------- traffic stops ---------------- */
app('stops', {
    title: 'Traffic stops', sub: 'One flow from plate to outcome', icon: 'car-side', group: 'Patrol', perm: 'stops.use', service: 'police', refresh: 'stops',
    async load(w, a = {}) {
        const s = w.s; s.why = s.why || S.cfg.police.stops.reasons[0]; if (a.plate !== undefined) s.plate = a.plate;
        s.on = await api('stops:mine') || null; this.paint(w); this.list(w);
        clearInterval(s.timer); s.timer = setInterval(() => { const e = $('[data-run]', w.body); if (e && s.on) e.textContent = clockUp(s.on.started); }, 1000);
    },
    paint(w) {
        const s = w.s, x = s.on, R = S.cfg.police.stops;
        draw(w, `<div class="stackv fill">${x ? `<div class="stopcard ${x.flag ? 'hot' : ''}"><div class="row"><span class="plate big">${esc(x.plate)}</span><div class="grow"><h1>${esc(x.model)}</h1><p class="sec">${esc(x.owner ? 'Registered to ' + x.owner : 'No owner in the registry')}</p></div><div class="run"><b class="num" data-run>${clockUp(x.started)}</b><span>on this stop</span></div></div>
                ${x.flag ? `<div class="alertbar"><i class="fa-solid fa-triangle-exclamation"></i>${esc(x.flag)}</div>` : '<div class="alertbar okbar"><i class="fa-solid fa-check"></i>Nothing outstanding on this plate</div>'}
                <div class="row wrap">${btn('vehicle', 'Vehicle', 'car', '', x.plate)}${x.ownerId ? btn('citizen', 'Owner', 'user', '', x.ownerId) : ''}${can('fine.issue') ? btn('fine', 'Fine', 'receipt') : ''}${can('jail.issue') ? btn('jail', 'Arrest', 'lock') : ''}${can('impound.create') ? btn('tow', 'Impound', 'truck-pickup') : ''}${can('pursuit.start') ? btn('chase', 'They fled', 'gauge-high') : ''}<span class="grow"></span>${btn('fineok', 'I am fine', 'thumbs-up')}${btn('finish', 'Finish stop', 'flag-checkered', 'primary')}</div></div>`
            : `<div class="stopcard"><div class="stopnew"><div><span class="lab">Plate</span><div class="row"><input class="in bigplate" data-plate data-enter="start" maxlength="12" value="${esc(s.plate || '')}" placeholder="PLATE">${Env.remote ? '' : btn('near', '', 'car-side')}</div></div><div class="grow"><span class="lab">Reason</span><div class="row wrap">${R.reasons.map(r => `<button type="button" class="chip ${r === s.why ? 'on' : ''}" data-a="why" data-v="${esc(r)}">${esc(r)}</button>`).join('')}</div></div>${btn('start', 'Start stop', 'play', 'primary')}</div><p class="sec small">You are set to busy and the plate is checked right away.${R.welfareMinutes ? ` After ${R.welfareMinutes} minutes dispatch asks if you are fine. No answer sends backup.` : ''}</p></div>`}
            <section class="panel" style="flex:1"><header><h3>Past stops</h3><span class="grow"></span>${seg('who', [['all', 'Everyone'], ['mine', 'Mine']], s.f || 'all')}<div style="width:calc(240*var(--u))">${find('Plate, owner or officer', s.q)}</div></header><div class="scroll" data-p="list"></div></section></div>`);
        this.rows(w);
    },
    async list(w) { w.s.l = arr(await api('stops:list', { q: w.s.q, mine: w.s.f === 'mine' })); this.rows(w); },
    rows(w) { draw(w, arr(w.s.l).map(x => item({ act: 'vehicle', v: x.plate, lead: `<span class="plate">${esc(x.plate)}</span>`, title: esc([x.model, x.name].filter(Boolean).join(', ')), sub: esc([x.reason, x.street, x.officer, x.note].filter(Boolean).join(', ')), end: chip(x.outcome, /Arrest|Fled|impound/.test(x.outcome) ? 'amber' : /Warning|Released/.test(x.outcome) ? 'green' : 'teal') + `<time>${ago(x.started)}</time>` })).join('') || empty('car-side', 'No stops yet.'), 'list'); },
    leave(w) { clearInterval(w.s.timer); },
    live(w, e) { if (e === 'refresh') this.list(w); },
    input: { q(w, v) { w.s.q = v; w.app.list(w); } },
    on: {
        why(w, v) { w.s.plate = $('[data-plate]', w.body).value; w.s.why = v; w.app.paint(w); }, who(w, v) { w.s.f = v; if (!w.s.on) w.s.plate = $('[data-plate]', w.body).value; w.app.paint(w); w.app.list(w); },
        async near(w) { const p = await native('plate'); if (typeof p === 'string') $('[data-plate]', w.body).value = p; else toast('info', null, p?.error || 'No vehicle close enough.'); },
        async start(w) { const plate = $('[data-plate]', w.body).value, at = await native('where'), r = await api('stops:start', { plate, reason: w.s.why, street: at?.street }); if (r) { w.s.on = r; w.s.plate = ''; w.app.paint(w); if (r.flag) toast('warning', r.plate, r.flag); } },
        async fineok() { if (await api('stops:ok')) toast('success', null, 'Dispatch knows you are fine.'); },
        async fine(w) { const x = w.s.on; justice('fine', x.ownerId ? { id: x.ownerId, name: x.owner } : null); }, jail(w) { const x = w.s.on; justice('jail', x.ownerId ? { id: x.ownerId, name: x.owner } : null); },
        tow: w => newImpound(w.s.on.plate),
        async chase(w) { const x = w.s.on, at = await native('where'); if (!await api('stops:end', { outcome: 'Fled' })) return; const r = await api('pursuit:start', { plate: x.plate, reason: 'Failed to stop', street: at?.street }); w.app.load(w); if (r) { toast('warning', 'Pursuit started', 'Your route is live on every map.'); Shell.open('dispatch', { call: r.call }); } },
        async finish(w) { const R = S.cfg.police.stops; if (await form({ title: 'Finish stop', label: 'Finish stop', fields: [{ k: 'outcome', label: 'Outcome', type: 'select', options: R.outcomes }, { k: 'note', label: 'Note', type: 'area', h: 90, max: 400 }], submit: v => api('stops:end', v) })) w.app.load(w); }
    }
});

/* ---------------- impound ---------------- */
async function newImpound(plate = '') {
    const I = S.cfg.police.impound;
    const r = await form({ title: 'Impound a vehicle', label: 'Impound', fields: [{ k: 'plate', label: 'Plate', type: 'plate', span: 3, value: plate }, { k: 'lot', label: 'Lot', type: 'select', span: 3, options: I.lots }, { k: 'fee', label: 'Fee', type: 'number', span: 3, value: 500, maxv: I.maxFee }, { k: 'days', label: 'Hold for days, 0 = none', type: 'number', span: 3, value: 0, maxv: I.maxDays }, { k: 'reason', label: 'Reason', max: 160 }], submit: v => api('impound:create', { ...v, fee: +v.fee, days: +v.days }) });
    if (r) toast('success', 'Vehicle impounded', r.form ? 'Now fill in the form of the impound lot.' : r.removed ? 'The car was towed away.' : r.script ? 'It is at the impound lot now.' : 'It is on record. The car was not next to you.');
    return r;
}
app('impound', {
    title: 'Impound', sub: 'Held vehicles', icon: 'truck-pickup', group: 'Patrol', perm: 'records.view', service: 'police', refresh: 'impound',
    load(w) { w.s.f = w.s.f || 'held'; draw(w, `<div class="stackv fill"><div class="row">${find('Plate, model or owner', w.s.q)}${seg('f', [['held', 'Held'], ['released', 'Released']], w.s.f)}${can('impound.create') && !Env.remote ? btn('new', 'Impound', 'plus', 'primary') : ''}</div><section class="panel" style="flex:1"><div class="scroll" data-p="list"></div></section></div>`); this.list(w); },
    async list(w) {
        w.s.l = arr(await api('impound:list', { q: w.s.q, filter: w.s.f }));
        draw(w, w.s.l.map(x => item({ tag: 'div', lead: `<button type="button" class="plate" data-a="vehicle" data-v="${esc(x.plate)}">${esc(x.plate)}</button>`, title: esc([x.model, x.owner].filter(Boolean).join(', ')), sub: esc([x.lot, x.reason, x.officer].filter(Boolean).join(', ')), end: `${x.status === 'held' ? x.hold_until > now() ? chip(until(x.hold_until), 'amber') : chip('Ready', 'green') : chip('By ' + x.released_by)}<b class="num" style="width:calc(80*var(--u));text-align:right">${money(x.fee)}</b><time style="width:calc(64*var(--u));text-align:right">${ago(x.created)}</time>${x.status === 'held' && can('impound.release') ? btn('out', 'Release', '', 'sm', x.id) : ''}` })).join('') || empty('truck-pickup', w.s.f === 'held' ? 'No vehicles are held.' : 'Nothing released yet.'), 'list');
    },
    live(w, e) { if (e === 'refresh') this.list(w); }, input: { q(w, v) { w.s.q = v; w.app.list(w); } },
    on: {
        f(w, v) { w.s.f = v; w.app.load(w); }, new: () => newImpound(),
        async out(w, id) { const x = w.s.l.find(q => q.id === +id), hold = x.hold_until > now(); const r = await form({ title: 'Release ' + x.plate, label: 'Release', fields: [x.owner_id && x.fee && { k: 'charge', label: `Charge ${x.owner} the ${money(x.fee)} fee`, type: 'toggle', value: true }, hold && { k: 'early', label: `The hold has ${until(x.hold_until)}. Release it early.`, type: 'toggle' }, { k: 'x', label: '', type: 'note', text: x.reason || 'No reason was written down.' }], submit: v => api('impound:release', { id: x.id, charge: v.charge, early: v.early }) }); if (r) toast('success', 'Released', r.payment === 'paid' ? 'The fee was paid.' : r.payment === 'billed' ? 'An invoice was sent.' : r.payment === 'unpaid' ? 'They could not pay the fee.' : r.script && !r.returned ? 'The MDT record is closed. The car waits at the impound lot of the garage script.' : null); }
    }
});

/* ---------------- firearms ---------------- */
async function editWeapon(x = {}) {
    const r = await form({ title: x.serial && x.author ? 'Firearm ' + x.serial : 'Register a firearm', label: 'Save', fields: [
        { k: 'serial', label: 'Serial number', span: 3, max: 32, value: x.serial || '' }, { k: 'item', label: 'Model', type: 'item', weapons: true, span: 3, max: 60, value: x.label ? { label: x.label, name: x.model, pics: x.pics } : '', placeholder: 'Combat Pistol' },
        { k: 'person', label: 'Registered to', type: 'person', span: 3, value: x.identifier ? { id: x.identifier, name: x.name } : '' }, { k: 'status', label: 'Status', type: 'select', span: 3, options: WS.map(s => [s, cap(s)]), value: WS.includes(x.status) ? x.status : 'registered' },
        { k: 'note', label: 'Note', type: 'area', max: 400, value: x.note || '' }], submit: v => api('weapons:save', { serial: v.serial, label: v.item?.label || '', model: v.item?.name, status: v.status, note: v.note, identifier: v.person?.id || false }) });
    if (r) toast('success', null, 'Saved in the firearms registry.');
    return r;
}
const WS = ['registered', 'stolen', 'seized', 'destroyed'];
const GUN = { sold: 'cart-shopping', registered: 'file-circle-check', owner: 'user-pen', stolen: 'triangle-exclamation', seized: 'handcuffs', destroyed: 'fire', found: 'magnifying-glass', note: 'pen', evidence: 'box-archive', report: 'file-lines' };
const gunStep = h => { const act = { evidence: 'exhibit', report: 'report' }[h.kind]; return item({ ...(act ? { act, v: h.open } : { tag: 'div' }), lead: `<span class="tile ${h.kind === 'stolen' ? 'amber' : ''}"><i class="fa-solid fa-${GUN[h.kind] || 'circle'}"></i></span>`, title: esc(h.text), sub: esc([h.by, date(h.at)].filter(Boolean).join(', ')) }); };
const weaponRow = x => item({ act: 'pick', v: x.serial, lead: pic(x.pics, 'gun', 'wide'), title: esc(x.serial), sub: esc([x.label, x.name || 'No owner'].filter(Boolean).join(', ')), end: state(x.status) + `<time>${ago(x.updated)}</time>` });
app('weapons', {
    title: 'Firearms', sub: 'Serial numbers and owners', icon: 'gun', group: 'Records', perm: 'records.view', service: 'police', refresh: 'weapons',
    load(w, a) { if (a.serial) return this.show(w, a.serial); if (!w.s.id) this.front(w); },
    front(w) {
        w.s.id = null; w.s.f = w.s.f || 'all';
        draw(w, `<div class="stackv fill"><div class="row">${find('Serial number, owner or model', w.s.q)}${seg('f', [['all', 'All'], ...WS.map(s => [s, cap(s)])], w.s.f)}${Env.remote ? '' : btn('scan', 'Check a person', 'magnifying-glass')}${can('records.edit') ? btn('new', 'Register', 'plus', 'primary') : ''}</div><section class="panel" style="flex:1"><div class="scroll" data-p="list"></div></section></div>`); this.list(w);
    },
    async list(w) {
        const q = w.s.q || '', l = arr(await api('weapons:list', { q, filter: w.s.f === 'all' ? '' : w.s.f })); if (w.s.id) return;
        draw(w, l.map(weaponRow).join('') || (q.length > 2 ? `${empty('gun', 'Nothing in the registry.')}<div class="row" style="justify-content:center">${btn('pick', 'Look up ' + q.toUpperCase(), 'magnifying-glass', 'sm', q)}</div>` : empty('gun', 'No firearms on file yet.')), 'list');
    },
    async show(w, serial) {
        const x = await api('weapons:get', { serial }); if (!x) return; w.s.id = x.serial; w.s.x = x;
        const unknown = x.status === 'unknown';
        draw(w, `<div class="stackv fill"><div class="hero">${pic(x.pics, 'gun', 'big')}<div class="grow"><span class="lab">${esc(x.label || 'Firearm')}</span><div class="row wrap"><h1 class="num">${esc(x.serial)}</h1>${unknown ? chip('Not registered', 'amber') : state(x.status)}${x.department ? chip('Department weapon', 'teal') : ''}</div></div>${btn('back', 'Back', 'arrow-left', 'sm')}${can('records.edit') ? btn('edit', unknown ? 'Register' : 'Edit', unknown ? 'plus' : 'pen', 'sm') : ''}${can('records.edit') && !unknown && x.status === 'registered' ? btn('mark', 'Seized', 'box-archive', 'sm', 'seized') + btn('mark', 'Stolen', 'triangle-exclamation', 'sm', 'stolen') : ''}</div>
            <div class="grid" style="flex:1;grid-template-columns:calc(320*var(--u)) minmax(0,1.25fr) minmax(0,1fr)"><div class="stackv">${panel('Owner', x.identifier ? item({ act: 'citizen', v: x.identifier, lead: avatar(x.photo, x.name), title: esc(x.name), sub: 'Registered owner', end: x.wanted ? chip('Wanted', 'amber') : '' }) : `<div class="item muted">${unknown ? 'This serial number is not on file.' : 'Nobody is registered for it.'}</div>`, { style: 'flex:none' })}
            ${panel('Details', pad(kv({ Registered: x.created && date(x.created), 'Last change': x.updated && date(x.updated), By: x.author, Source: x.source }) + (x.note ? `<p class="prose">${esc(x.note)}</p>` : '')), { cls: 'grow' })}</div>
            ${panel('History', `<div class="scroll trail" data-s="hist">${arr(x.history).map(gunStep).join('') || empty('clock-rotate-left', 'Nothing has happened with it yet.')}</div>`, { count: arr(x.history).length })}
            <div class="stackv">${panel('In evidence', `<div class="scroll">${arr(x.evidence).map(e => item({ act: 'exhibit', v: e.id, lead: e.item ? pic(e.pics, 'box-archive') : '', title: esc(e.label), sub: `#${e.id} ${esc(e.type)}, ${esc(e.officer)}`, end: state(e.status) + `<time>${ago(e.created)}</time>` })).join('') || empty('box-archive', 'No exhibit names this serial number.')}</div>`, { count: arr(x.evidence).length, cls: 'grow' })}
            ${panel('In reports', `<div class="scroll">${arr(x.reports).map(r => item({ act: 'report', v: r.id, title: esc(r.title), sub: `${esc(r.type)} #${r.id}`, end: state(r.status) + `<time>${ago(r.created)}</time>` })).join('') || empty('file-lines', 'No report names this serial number.')}</div>`, { count: arr(x.reports).length, cls: 'grow' })}</div></div></div>`);
    },
    live(w, e) { if (e === 'refresh') w.s.id ? this.show(w, w.s.id) : this.list(w); }, input: { q(w, v) { w.s.q = v; w.app.list(w); } },
    on: {
        f(w, v) { w.s.f = v; w.app.front(w); }, pick: (w, v) => w.app.show(w, v), back: w => w.app.front(w),
        async new(w) { const r = await editWeapon({ serial: w.s.q && w.s.q.length > 2 ? w.s.q.toUpperCase() : '' }); if (r) w.app.show(w, r.serial); },
        async edit(w) { const r = await editWeapon(w.s.x); if (r) w.app.show(w, r.serial); },
        async mark(w, status) { if (await api('weapons:save', { serial: w.s.id, status })) { toast('success', null, `Marked as ${status}.`); w.app.show(w, w.s.id); } },
        async scan(w) {
            const r = await api('weapons:scan'); if (!r) return; const l = arr(r.weapons);
            draw(w, `<div class="stackv fill"><div class="hero"><span class="tile"><i class="fa-solid fa-magnifying-glass"></i></span><div class="grow"><span class="lab">Weapons on this person</span><h1>${esc(r.name || 'Unknown')}</h1></div>${btn('back', 'Back', 'arrow-left', 'sm')}${r.id ? btn('citizen', 'View profile', 'user', 'sm', r.id) : ''}</div>
                <section class="panel" style="flex:1"><div class="scroll">${l.map(x => item({ ...(x.serial ? { act: 'pick', v: x.serial } : { tag: 'div' }), lead: pic(x.pics, 'gun', 'wide'), title: esc(x.label), sub: esc([x.serial || 'No serial number', x.owner && 'registered to ' + x.owner].filter(Boolean).join(', ')), end: x.status === 'unknown' ? chip('Not registered', 'amber') : x.status === 'no serial' ? chip('No serial', 'amber') : state(x.status) })).join('') || empty('gun', 'They carry no weapons.')}</div></section></div>`);
            w.s.id = 'scan';
        }
    }
});

/* ---------------- case boards ---------------- */
const CK = { person: ['user', 'Person'], vehicle: ['car', 'Vehicle'], report: ['file-lines', 'Report'], evidence: ['box-archive', 'Evidence'], warrant: ['gavel', 'Warrant'], photo: ['image', 'Photo'], note: ['note-sticky', 'Note'], place: ['location-dot', 'Place'] };
async function newCase(node) {
    const r = await form({ title: 'New case board', label: 'Open case', fields: [{ k: 'title', label: 'Title', placeholder: 'Fleeca crew', max: 120 }, { k: 'summary', label: 'What is it about', type: 'area', h: 90, max: 2000 }], submit: v => api('cases:save', { ...v, board: node ? { nodes: [{ ...node, id: 'n1', x: 80, y: 80 }], links: [] } : null }) });
    if (r) Shell.open('cases', { id: r.id }); return r;
}
// "Add to case" on people, cars and reports
async function toCase(node) {
    const l = arr(await api('cases:list')); if (!l.length) return newCase(node);
    const v = await form({ title: 'Add to case', label: 'Add', fields: [{ k: 'id', label: 'Case', type: 'select', options: [...l.map(c => [c.id, c.title]), ['new', 'New case']] }], submit: x => ({ ...x }) }); if (!v) return;
    if (v.id === 'new') return newCase(node);
    const c = await api('cases:get', { id: +v.id }); if (!c) return; const b = { nodes: arr(c.board.nodes), links: arr(c.board.links) };
    if (node.ref && b.nodes.some(n => n.kind === node.kind && n.ref === String(node.ref))) { toast('info', null, 'Already on that board.'); return Shell.open('cases', { id: c.id }); }
    b.nodes.push({ ...node, id: 'n' + Date.now().toString(36), x: 60 + b.nodes.length % 6 * 230, y: 60 + Math.floor(b.nodes.length / 6) * 200 });
    if (await api('cases:board', { id: c.id, rev: c.rev, board: b })) { toast('success', null, 'Added to ' + c.title + '.'); Shell.open('cases', { id: c.id }); }
}
app('cases', {
    title: 'Case boards', sub: 'Connect people, cars and evidence', icon: 'diagram-project', group: 'Records', perm: 'cases.view', service: 'police', refresh: 'cases',
    async load(w, a = {}) {
        if (!w.s.ready) { w.s.ready = true; w.s.f = 'open'; draw(w, split('Cases', can('cases.edit') ? btn('new', 'New', 'plus', 'sm primary') : '')); this.tools(w); }
        await this.list(w); if (a.id) this.show(w, a.id);
    },
    tools(w) { draw(w, find('Title or lead', w.s.q) + seg('filter', [['open', 'Open'], ['closed', 'Closed']], w.s.f, 'full'), 'tools'); },
    async list(w) { const l = arr(await api('cases:list', { q: w.s.q, filter: w.s.f })); draw(w, String(l.length), 'n'); draw(w, l.map(c => item({ act: 'pick', v: c.id, on: c.id === w.s.id, lead: '<span class="tile"><i class="fa-solid fa-diagram-project"></i></span>', title: esc(c.title), sub: `${esc(c.lead_name)}, ${c.items} on the board`, end: `<time>${ago(c.updated)}</time>` })).join('') || empty('diagram-project', 'No cases here.'), 'list'); },
    async show(w, id) {
        const c = await api('cases:get', { id: +id }); if (!c) return; const s = w.s, same = s.id === +id; s.id = +id; s.c = c; s.b = { nodes: arr(c.board.nodes), links: arr(c.board.links) }; if (!same) { s.z = 1; s.px = s.py = 0; s.sel = null; }
        const e = c.canEdit;
        detail(w, `<div class="hero"><div class="grow"><div class="row"><span class="lab" style="margin:0">Case #${c.id}</span>${state(c.status)}</div><h1>${esc(c.title)}</h1><p class="sec small">${esc([c.lead_name, c.summary].filter(Boolean).join('. '))}</p></div>${can('cases.edit') ? btn('edit', 'Edit', 'pen', 'sm') + btn('status', c.status === 'open' ? 'Close case' : 'Reopen', c.status === 'open' ? 'lock' : 'lock-open', 'sm') : ''}${can('cases.delete') ? btn('del', '', 'trash', 'sm danger') : ''}</div>
            <div class="boardwrap">${e ? `<div class="btools">${['person', 'vehicle', 'report', 'evidence', 'photo', 'place', 'note'].map(k => btn('add', CK[k][1], CK[k][0], 'sm', k)).join('')}</div>` : ''}<div class="board" data-board><div class="space"><svg viewBox="0 0 6000 4000"></svg><div data-nodes></div></div></div><div class="bzoom">${btn('zoom', '', 'minus', 'sm', -1)}${btn('zoom', '', 'plus', 'sm', 1)}${btn('fit', '', 'expand', 'sm')}</div><p class="bhint">${e ? 'Drag cards to move them. Drag from the pin of one card to another to tie a string.' : 'This board can only be viewed.'}</p></div>`);
        this.board(w); if (!same) this.fit(w); this.wire(w);
    },
    board(w) {
        const s = w.s, n = $('[data-nodes]', w.body); if (!n) return;
        n.innerHTML = s.b.nodes.map(x => `<div class="node ${x.kind} ${s.sel === x.id ? 'on' : ''}" data-n="${x.id}" style="left:calc(${x.x}*var(--u));top:calc(${x.y}*var(--u))"><i class="pin2"></i>${x.photo ? `<div class="nph">${photo(x.photo)}</div>` : ''}<div class="row"><i class="fa-solid fa-${CK[x.kind][0]} teal"></i>${x.kind === 'vehicle' ? `<span class="plate">${esc(x.title)}</span>` : `<b class="grow">${esc(x.title)}</b>`}${s.c.canEdit && s.sel === x.id ? `<button type="button" data-kill="${x.id}" title="Take off the board"><i class="fa-solid fa-xmark"></i></button>` : ''}</div>${x.sub ? `<p>${esc(x.sub)}</p>` : ''}</div>`).join('');
        fillPhotos(n); this.strings(w); this.view(w);
    },
    strings(w) {
        const s = w.s, at = id => { const x = s.b.nodes.find(n => n.id === id); return [x.x + 95, x.y + 4]; };
        $('.space svg', w.body).innerHTML = s.b.links.map((l, i) => { const [a, b] = at(l.a), [c, d] = at(l.b), mx = (a + c) / 2, my = (b + d) / 2 + Math.min(60, Math.hypot(c - a, d - b) * .12); return `<g data-l="${i}"><path class="hit" d="M${a} ${b} Q${mx} ${my} ${c} ${d}"/><path d="M${a} ${b} Q${mx} ${my} ${c} ${d}"/>${l.label ? `<text x="${mx}" y="${(b + d) / 4 + my / 2 - 6}">${esc(l.label)}</text>` : ''}</g>`; }).join('') + (s.line ? `<path class="temp" d="M${s.line.join(' ')}"/>` : '');
    },
    view(w) { const s = w.s; $('.space', w.body).style.transform = `translate(${s.px}px,${s.py}px) scale(${s.z})`; },
    fit(w) { const s = w.s, b = $('[data-board]', w.body), u = U(), l = s.b.nodes; if (!l.length) return this.view(w); const x0 = Math.min(...l.map(n => n.x)) - 40, y0 = Math.min(...l.map(n => n.y)) - 90, x1 = Math.max(...l.map(n => n.x)) + 240, y1 = Math.max(...l.map(n => n.y)) + 200; s.z = Math.max(.35, Math.min(1.1, b.clientWidth / ((x1 - x0) * u), b.clientHeight / ((y1 - y0) * u))); s.px = -x0 * u * s.z; s.py = -y0 * u * s.z; this.view(w); },
    save(w) {
        const s = w.s; clearTimeout(s.t); s.dirty = true;
        s.t = setTimeout(async () => { const id = s.id, r = await api('cases:board', { id, rev: s.c.rev, board: s.b }); s.dirty = false; if (r) s.c.rev = r.rev; else if (s.id === id) this.show(w, id); }, 600);
    },
    wire(w) {
        const s = w.s, b = $('[data-board]', w.body), edit = s.c.canEdit, pt = e => { const r = b.getBoundingClientRect(), k = U() * s.z; return [(e.clientX - r.left - s.px) / k, (e.clientY - r.top - s.py) / k]; };
        b.addEventListener('wheel', e => { e.preventDefault(); const r = b.getBoundingClientRect(), mx = e.clientX - r.left, my = e.clientY - r.top, z = Math.max(.3, Math.min(2, s.z * (e.deltaY < 0 ? 1.12 : .89))); s.px = mx - (mx - s.px) * z / s.z; s.py = my - (my - s.py) * z / s.z; s.z = z; this.view(w); }, { passive: false });
        b.addEventListener('pointerdown', e => {
            const kill = e.target.closest('[data-kill]'), el = e.target.closest('.node'), l = e.target.closest('[data-l]'), pin = e.target.closest('.pin2'); if (e.button) return;
            if (kill) { s.b.nodes = s.b.nodes.filter(n => n.id !== kill.dataset.kill); s.b.links = s.b.links.filter(x => x.a !== kill.dataset.kill && x.b !== kill.dataset.kill); s.sel = null; this.board(w); return this.save(w); }
            if (l && edit) return this.tie(w, +l.dataset.l);
            const x = el && s.b.nodes.find(n => n.id === el.dataset.n), [ax, ay] = pt(e), sx = e.clientX, sy = e.clientY, px = s.px, py = s.py, ox = x?.x, oy = x?.y; let moved = false;
            const mv = v => {
                if (!moved && Math.hypot(v.clientX - sx, v.clientY - sy) < 4) return; moved = true; const [cx, cy] = pt(v);
                if (pin && edit) { s.line = [ox + 95, oy + 4, cx, cy]; this.strings(w); } else if (x && edit) { x.x = Math.round(Math.max(0, Math.min(5800, ox + cx - ax))); x.y = Math.round(Math.max(0, Math.min(3850, oy + cy - ay))); el.style.left = `calc(${x.x}*var(--u))`; el.style.top = `calc(${x.y}*var(--u))`; this.strings(w); } else { s.px = px + v.clientX - sx; s.py = py + v.clientY - sy; this.view(w); }
            }, up = v => {
                removeEventListener('pointermove', mv); removeEventListener('pointerup', up); s.line = null;
                if (pin && edit) { const t = document.elementFromPoint(v.clientX, v.clientY)?.closest?.('.node')?.dataset.n; if (t && t !== x.id && !s.b.links.some(q => (q.a === x.id && q.b === t) || (q.b === x.id && q.a === t))) { s.b.links.push({ a: x.id, b: t, label: '' }); this.board(w); this.save(w); return this.tie(w, s.b.links.length - 1); } return this.strings(w); }
                if (moved) { if (x && edit) this.save(w); return; }
                const sel = x ? x.id : null; if (sel !== s.sel) { s.sel = sel; this.board(w); }
            };
            addEventListener('pointermove', mv); addEventListener('pointerup', up);
        });
        b.addEventListener('dblclick', e => { const x = s.b.nodes.find(n => n.id === e.target.closest('.node')?.dataset.n); if (!x) return; const go = { person: () => Common.citizen(w, x.ref), vehicle: () => Common.vehicle(w, x.ref), report: () => Common.report(w, x.ref), evidence: () => Common.exhibit(w, x.ref), warrant: () => Common.warrant(w, x.ref), photo: () => viewPhoto(x.photo) }[x.kind]; if (go && (x.ref || x.photo)) go(); else if (edit) this.note(w, x); });
    },
    async tie(w, i) { const s = w.s, l = s.b.links[i]; if (!l) return; const r = await form({ title: 'String', label: 'Save', fields: [{ k: 'label', label: 'What connects them', value: l.label, max: 40, placeholder: 'Bought the car from' }, { k: 'cut', label: 'Cut this string', type: 'toggle' }], submit: v => ({ ...v }) }); if (!r) return; if (r.cut) s.b.links.splice(i, 1); else l.label = r.label; this.board(w); this.save(w); },
    async note(w, x) { const r = await form({ title: x ? 'Edit card' : 'Note', label: 'Save', fields: [{ k: 'title', label: 'Title', value: x?.title || '', max: 90 }, { k: 'sub', label: 'Text', type: 'area', h: 100, max: 400, value: x?.sub || '' }], submit: v => v.title.trim() ? { ...v } : null }); if (!r) return; if (x) { Object.assign(x, r); this.board(w); this.save(w); } return r; },
    drop(w, n) { const s = w.s, b = $('[data-board]', w.body), k = U() * s.z, i = s.b.nodes.length; s.b.nodes.push({ sub: '', ...n, id: 'n' + Date.now().toString(36), x: Math.round(Math.max(0, (b.clientWidth / 2 - s.px) / k - 95 + i % 5 * 26)), y: Math.round(Math.max(0, (b.clientHeight / 2 - s.py) / k - 60 + i % 5 * 26)) }); this.board(w); this.save(w); },
    live(w, e, p) { if (e === 'refresh') this.list(w); if (e === 'case' && p.id === w.s.id && p.by !== S.me.id && !w.s.dirty) { this.show(w, w.s.id); toast('info', null, p.name + ' changed this board.'); } },
    input: { q(w, v) { w.s.q = v; w.app.list(w); } },
    on: {
        filter(w, v) { w.s.f = v; w.app.tools(w); w.app.list(w); }, pick: (w, id) => w.app.show(w, id), new: () => newCase(), fit: w => w.app.fit(w), zoom(w, d) { w.s.z = Math.max(.3, Math.min(2, w.s.z * (d > 0 ? 1.2 : .83))); w.app.view(w); },
        async edit(w) { const c = w.s.c; if (await form({ title: 'Edit case', fields: [{ k: 'title', label: 'Title', value: c.title, max: 120 }, { k: 'summary', label: 'What is it about', type: 'area', h: 110, max: 2000, value: c.summary || '' }], submit: v => api('cases:save', { id: c.id, status: c.status, ...v }) })) w.app.show(w, c.id); },
        async status(w) { const c = w.s.c; if (await api('cases:save', { id: c.id, title: c.title, summary: c.summary, status: c.status === 'open' ? 'closed' : 'open' })) w.app.show(w, c.id); },
        async del(w) { if (await ask('Delete case', 'The board and its strings are removed for good. Records stay.') && await api('cases:delete', { id: w.s.id })) { browse(w); w.app.list(w); } },
        async add(w, k) {
            const A = w.app;
            if (k === 'note' || k === 'place') { const r = await A.note(w); if (r) A.drop(w, { kind: k, ...r }); return; }
            if (k === 'photo') { const p = await pickPhoto('Case photo'); if (p) A.drop(w, { kind: k, title: 'Photo', photo: p }); return; }
            if (k === 'person') { const v = await form({ title: 'Add a person', label: 'Add', fields: [{ k: 'p', label: 'Citizen', type: 'person' }, { k: 'sub', label: 'Role or note', max: 120 }], submit: x => x.p ? { ...x } : null }); if (v) A.drop(w, { kind: k, ref: v.p.id, title: v.p.name, sub: v.sub, photo: v.p.photo }); return; }
            if (k === 'vehicle') { const v = await form({ title: 'Add a vehicle', label: 'Add', fields: [{ k: 'p', label: 'Plate', type: 'plate' }], submit: async x => x.p ? api('vehicles:get', { plate: x.p }) : null }); if (v) A.drop(w, { kind: k, ref: v.plate, title: v.plate, sub: [v.model, v.ownerName].filter(Boolean).join(', '), photo: v.photo }); return; }
            const l = arr(await api(k === 'report' ? 'reports:list' : 'evidence:list')); if (!l.length) return toast('info', null, 'Nothing to add yet.');
            const v = await form({ title: k === 'report' ? 'Add a report' : 'Add evidence', label: 'Add', fields: [{ k: 'id', label: 'Pick one', type: 'select', options: l.map(x => [x.id, `#${x.id} ${x.title || x.label}`]) }], submit: x => ({ ...x }) }); if (v) { const x = l.find(q => q.id === +v.id); A.drop(w, { kind: k, ref: x.id, title: x.title || x.label, sub: `#${x.id} ${x.type || ''}` }); }
        }
    }
});
Common.tocase = (w, v) => { const [kind, ref, title, sub] = JSON.parse(v); toCase({ kind, ref, title, sub }); };
const caseBtn = (kind, ref, title, sub = '') => can('cases.edit') ? btn('tocase', 'Case', 'diagram-project', 'sm', JSON.stringify([kind, ref, title, sub])) : '';

/* ---------------- bulletins ---------------- */
async function readBulletin(b) {
    if (!b) return; if (!b.seen) { b.seen = now(); api('bulletins:read', { id: b.id }, true); City.w && City.paint(); }
    const who = can('bulletins.post') ? arr(await api('bulletins:readers', { id: b.id }, true)) : null;
    const m = modal({ title: b.title, body: `<div class="stackv"><p class="prose">${esc(b.body)}</p>${kv({ 'Posted by': b.author, Posted: date(b.created), Expires: b.expires ? until(b.expires) : 'Never' })}${who ? `<div><span class="lab">Read by ${who.length}</span><p class="sec">${esc(who.map(x => x.name).join(', '))}</p></div>` : ''}</div>`, foot: who ? btn('kill', 'Delete', 'trash', 'danger') : '' });
    m.onclick = async e => { if (e.target.closest('[data-a=kill]') && await ask('Delete bulletin', 'It is removed for everyone.') && await api('bulletins:delete', { id: b.id })) m.close(); };
}
app('bulletins', {
    title: 'Bulletins', sub: 'Notices from command', icon: 'bullhorn', group: 'Department', refresh: 'bulletins',
    async load(w) { w.s.l = arr(await api('bulletins:list')); draw(w, `<div class="stackv fill"><div class="row"><h1 class="grow ttl">Bulletins</h1>${can('bulletins.post') ? btn('post', 'Post bulletin', 'plus', 'primary') : ''}</div><div class="scroll news">${w.s.l.map(b => `<button type="button" class="nb ${b.seen ? '' : 'new'} ${esc(b.kind)}" data-a="read" data-v="${b.id}"><b>${esc(b.title)}</b><p>${esc(b.body)}</p><span class="muted small">${esc(b.author)}, ${ago(b.created)}, read by ${b.readers}</span></button>`).join('') || empty('bullhorn', 'No bulletins yet.')}</div></div>`); },
    live(w, e) { if (e === 'refresh' || e === 'bulletin') this.load(w); },
    on: {
        read(w, id) { readBulletin(w.s.l.find(b => b.id === +id)); setTimeout(() => w.app.load(w), 300); },
        async post(w) { if (await form({ title: 'Post bulletin', label: 'Post', fields: [{ k: 'title', label: 'Title', span: 4, max: 120 }, { k: 'kind', label: 'Kind', type: 'select', span: 2, options: [['info', 'Notice'], ['urgent', 'Urgent'], ['training', 'Training']] }, { k: 'body', label: 'Text', type: 'area', h: 160, max: 4000 }, { k: 'days', label: 'Days online, 0 = no end', type: 'number', span: 3, value: 7, maxv: 60 }], submit: v => api('bulletins:post', { ...v, days: +v.days }) })) w.app.load(w); }
    }
});

/* ---------------- insights ---------------- */
// one measure, one colour. Values show on hover, the highest one is written on the chart
function columns(list, label, name) {
    const top = Math.max(1, ...list), i0 = list.indexOf(Math.max(...list));
    return `<div class="cols">${list.map((v, i) => `<div class="col" data-tip="${esc(name(i))}: ${v}">${i === i0 && v ? `<b class="num">${v}</b>` : ''}<i style="height:${v / top * 100}%"></i><span>${esc(label(i))}</span></div>`).join('')}</div>`;
}
const mins = s => s === null || s === undefined ? '-' : s < 60 ? s + ' s' : `${Math.floor(s / 60)}:${String(s % 60).padStart(2, '0')}`;
app('insights', {
    title: 'Insights', sub: 'How the department is doing', icon: 'chart-column', group: 'Department', perm: 'stats.view',
    async load(w) {
        const s = w.s; s.d = s.d || 7; const r = await api('stats:overview', { days: s.d }); if (!r) return;
        const days = arr(r.days), hours = arr(r.hours), kinds = arr(r.kinds), dayOf = i => new Date(Date.now() - (days.length - 1 - i) * 864e5), top = Math.max(1, ...kinds.map(k => k[1]));
        draw(w, `<div class="stackv fill"><div class="row"><h1 class="grow ttl">Last ${r.span} days</h1>${seg('days', [['7', '7 days'], ['14', '14 days'], ['30', '30 days']], String(s.d))}</div>
            <div class="stats">${stat('Calls', r.calls)}${stat('First response', mins(r.response), 'on average')}${stat('Time to scene', mins(r.arrival), 'on average')}${arr(r.tiles).slice(0, 3).map(([l, n]) => stat(l, n)).join('')}</div>
            <div class="scroll ins"><section class="panel"><header><h3>Calls per day</h3></header>${columns(days, i => days.length > 14 && i % 3 ? '' : dayOf(i).toLocaleDateString('en-US', days.length > 7 ? { day: 'numeric' } : { weekday: 'short' }), i => dayOf(i).toLocaleDateString('en-US', { month: 'short', day: 'numeric' }))}</section>
            <section class="panel"><header><h3>Time of day</h3></header>${columns(hours, i => i % 4 ? '' : String(i).padStart(2, '0'), i => `${String(i).padStart(2, '0')}:00`)}</section>
            <section class="panel"><header><h3>What we are called for</h3></header><div class="hbars">${kinds.map(k => `<div data-tip="${esc(k[2] || k[0])}: ${k[1]}"><span class="code">${esc(k[0])}</span><span class="grow"><span class="cut">${esc(k[2] || '')}</span><i style="width:${k[1] / top * 100}%"></i></span><b class="num">${k[1]}</b></div>`).join('') || empty('chart-column', 'No calls in this time.')}</div></section>
            <section class="panel"><header><h3>${S.service === 'ems' ? 'Medics' : 'Officers'}</h3></header><table class="tab"><thead><tr><th>Name</th>${arr(r.cols).map(c => `<th>${esc(c)}</th>`).join('')}</tr></thead><tbody>${arr(r.board).map(p => `<tr><td>${esc(p.name)}</td><td>${p.a}</td><td>${p.b}</td><td>${p.c}</td></tr>`).join('') || `<tr><td colspan="4" class="muted">Nothing filed in this time.</td></tr>`}</tbody></table></section></div></div>`);
    },
    on: { days(w, v) { w.s.d = +v; w.app.load(w); } }
});
document.addEventListener('pointermove', e => {
    const t = e.target.closest?.('[data-tip]'); let el = $('#tip'); if (!t) return el?.remove();
    if (!el) { el = document.createElement('div'); el.id = 'tip'; document.body.appendChild(el); }
    el.textContent = t.dataset.tip; el.style.left = e.clientX + 'px'; el.style.top = e.clientY + 'px';
});
