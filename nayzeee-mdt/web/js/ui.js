// Modals and the form builder.
const host = () => $('#cad:not(.hidden) .screen') || $('#tablet:not(.hidden) .screen') || document.body;

function modal({ title, body, foot = '', wide, onClose }) {
    const veil = document.createElement('div');
    veil.className = 'veil';
    veil.innerHTML = `<div class="modal ${wide ? 'wide' : ''}"><header><span class="sq"></span><h2>${esc(title)}</h2><button type="button" class="close-btn" data-x>Close</button></header><div class="mid">${body}</div>${foot ? `<footer>${foot}</footer>` : ''}</div>`;
    host().appendChild(veil);
    fillPhotos(veil);
    veil.close = () => { if (veil.isConnected) { veil.remove(); onClose?.(); } };
    veil.addEventListener('click', e => { if (e.target.closest('[data-x]')) veil.close(); });
    return veil;
}

function ask(title, text, label = 'Delete', danger = true) {
    return new Promise(done => {
        const m = modal({
            title, body: `<p class="sec">${esc(text)}</p>`, onClose: () => done(false),
            foot: `<button type="button" class="btn" data-x>Cancel</button><button type="button" class="btn ${danger ? 'danger' : 'primary'}" data-yes>${esc(label)}</button>`
        });
        $('[data-yes]', m).onclick = () => { done(true); m.close(); };
        $('[data-yes]', m).focus();
    });
}

function viewPhoto(id) {
    const v = document.createElement('div');
    v.className = 'viewer';
    v.innerHTML = photo(id) + '<p></p>';
    v.onclick = () => v.remove();
    host().appendChild(v);
    fillPhotos(v);
    photoSrc(id).then(p => { if (p?.author) $('p', v).textContent = [p.author, p.street, date(p.created)].filter(Boolean).join(', '); });
}
document.addEventListener('click', e => {
    const t = e.target.closest('[data-view]');
    if (t && !e.target.closest('[data-drop]')) viewPhoto(t.dataset.view);
});

/* form({ title, fields, submit, label, wide })
   field: { k, label, type, span, options, value, placeholder, max }
   types: text area number select toggle tags person people photos charges plates
   submit(values) returns something truthy to close the form */
function form({ title, fields, submit, label = 'Save', wide, danger, draft }) {
    return new Promise(done => {
        const val = {}, F = {};
        fields = fields.filter(Boolean);
        fields.forEach(f => { F[f.k] = f; val[f.k] = f.value ?? (['tags', 'people', 'photos', 'charges', 'body'].includes(f.type) ? [] : f.type === 'toggle' ? false : f.type === 'select' ? (f.options[0]?.[0] ?? f.options[0]) : ''); });
        // an unfinished form is kept on this computer until it is sent
        const kept = draft && Prefs.get(draft); if (kept) { for (const k in kept) if (F[k]) val[k] = kept[k]; toast('info', null, 'Your unfinished text is back.'); }
        let keepT; const keep = () => { if (draft) { clearTimeout(keepT); keepT = setTimeout(() => result || Prefs.set(draft, val), 400); } };
        let result = null;
        const m = modal({
            title, wide, onClose: () => done(result),
            body: `<form class="fields" autocomplete="off">${fields.map(f => `<div class="${f.span ? 'f' + f.span : ''}" data-f="${f.k}"></div>`).join('')}</form>`,
            foot: `<span class="grow small muted" data-note></span>${draft ? '<button type="button" class="btn" data-clearall>Clear</button>' : ''}<button type="button" class="btn" data-x>Cancel</button><button type="button" class="btn ${danger ? 'danger' : 'primary'}" data-ok>${esc(label)}</button>`
        });
        const draw = k => { const el = $(`[data-f="${k}"]`, m); el.innerHTML = field(F[k], val[k]); fillPhotos(el); if (F[k].type === 'charges') totals(); };
        const totals = () => {
            const red = +val.reduction || 0;
            const list = val[fields.find(f => f.type === 'charges').k];
            const sum = key => Math.floor(list.reduce((n, c) => n + c[key] * c.count, 0) * (1 - red / 100));
            $('[data-note]', m).textContent = list.length ? `Total ${money(sum('fine'))}${title === 'Issue a fine' ? '' : `, ${sum('jail')} months`}` : '';
        };
        fields.forEach(f => draw(f.k));

        const keyOf = el => el.closest('[data-f]')?.dataset.f;
        let timer;
        m.addEventListener('input', e => {
            const k = keyOf(e.target), f = F[k];
            if (!f) return;
            keep();
            if (e.target.dataset.btype) return void (val[k][+e.target.dataset.btype].type = e.target.value);
            if (e.target.hasAttribute('data-search')) {
                if (f.type === 'item') val[k] = { label: e.target.value.trim() };
                clearTimeout(timer);
                timer = setTimeout(() => search(k, e.target.value.trim()), 250);
            } else if (e.target.dataset.count) { val[k][+e.target.dataset.count].count = Math.max(1, Math.min(10, +e.target.value || 1)); totals(); }
            else if (e.target.dataset.role) val[k][+e.target.dataset.role].role = e.target.value;
            else if (e.target.dataset.link) return;
            else val[k] = e.target.type === 'checkbox' ? e.target.checked : e.target.value;
            if (k === 'reduction') totals();
            f.change?.(val, draw);
        });
        async function search(k, q) {
            const box = $(`[data-f="${k}"] .list`, m), f = F[k];
            if (f.type === 'charges') { box.innerHTML = chargeList(q, val[k]); return; }
            if (q.length < 2) { box.innerHTML = ''; return; }
            if (f.type === 'item') {
                const l = arr(await api('items:search', { q, weapons: !!f.weapons }, true));
                box.innerHTML = l.map(x => `<button type="button" class="item" data-pick="${esc(JSON.stringify(x))}">${pic(x.pics, f.weapons ? 'gun' : 'box', f.weapons ? 'wide' : '')}<span class="grow"><b>${esc(x.label)}</b></span></button>`).join('');
                return;
            }
            const list = await api('citizens:search', { q }, true);
            box.innerHTML = arr(list).map(p => `<button type="button" class="item" data-pick="${esc(JSON.stringify({ id: p.id, name: p.name, photo: p.photo }))}">${avatar(p.photo, p.name, 'sm')}<span class="grow"><b>${esc(p.name)}</b></span><span class="muted small">${esc(p.dob || '')}</span></button>`).join('') || '<div class="item muted">Nobody found.</div>';
            fillPhotos(box);
        }
        m.addEventListener('click', async e => {
            const k = keyOf(e.target), f = F[k], t = e.target.closest('button'), fig = e.target.closest('[data-fig]');
            if (fig && f && val[k].length < 24) { const r = fig.getBoundingClientRect(), x = Math.round((e.clientX - r.left) / r.width * 100), y = Math.round((e.clientY - r.top) / r.height * 100), part = Body.part(x, y, fig.dataset.fig); if (part) { const last = val[k][val[k].length - 1]; val[k].push({ x, y, side: fig.dataset.fig, part, type: last?.type || E().injuries[0], sev: 1 }); draw(k); } return keep(); }
            if (!t) return;
            if (t.hasAttribute('data-ok')) return send();
            if (t.hasAttribute('data-clearall')) { Prefs.set(draft, undefined); result = null; draft = null; return m.close(); }
            if (!f) return;
            keep();
            if (t.dataset.tpl) { const o = f.options[+t.dataset.tpl]; Object.entries(o.set).forEach(([q, v]) => { if (q === 'body' && val.body && !val.body.includes(v)) v = val.body + '\n\n' + v; val[q] = v; draw(q); }); return; }
            if (t.dataset.bsev) { const x = val[k][+t.dataset.bsev]; x.sev = x.sev % 3 + 1; return draw(k); }
            if (t.dataset.tag) { const i = val[k].indexOf(t.dataset.tag); i < 0 ? val[k].push(t.dataset.tag) : val[k].splice(i, 1); draw(k); }
            else if (t.dataset.pick) {
                const p = JSON.parse(t.dataset.pick);
                if (f.type === 'person' || f.type === 'item') val[k] = p; else if (!val[k].some(x => x.id === p.id)) val[k].push({ ...p, role: f.roles?.[0] });
                draw(k);
            } else if (t.dataset.charge) {
                const c = arr(S.cfg.police?.charges).find(x => x.id === t.dataset.charge), had = val[k].find(x => x.id === c.id);
                had ? had.count = Math.min(10, had.count + 1) : val[k].push({ ...c, count: 1 });
                const q = $('[data-search]', t.closest('[data-f]')).value;
                draw(k);
                const inp = $(`[data-f="${k}"] [data-search]`, m); inp.value = q; search(k, q); inp.focus();
            } else if (t.dataset.drop) { val[k].splice(+t.dataset.drop, 1); draw(k); }
            else if (t.hasAttribute('data-clear')) { val[k] = ''; draw(k); }
            else if (t.hasAttribute('data-addphoto')) { const p = await pickPhoto(title); if (p && val[k].length < 8) { val[k].push(p); draw(k); } }
            else if (t.hasAttribute('data-near')) { const p = await native('plate'); if (typeof p === 'string') { val[k] = p; draw(k); } else toast('info', null, p?.error || 'No vehicle close enough.'); }
        });
        async function send() {
            const b = $('[data-ok]', m);
            b.disabled = true;
            const r = await submit(val);
            if (!m.isConnected) return;
            b.disabled = false;
            if (r) { result = r; clearTimeout(keepT); if (draft) Prefs.set(draft, undefined); m.close(); }
        }
        $('form', m).addEventListener('submit', e => { e.preventDefault(); send(); });
        setTimeout(() => $('.in:not([type=number])', m)?.focus(), 30);
    });
}

const opts = (list, v) => arr(list).map(o => { const [id, l] = Array.isArray(o) ? o : [o, o]; return `<option value="${esc(id)}" ${String(id) === String(v) ? 'selected' : ''}>${esc(l)}</option>`; }).join('');
function field(f, v) {
    const lab = `<span class="lab">${esc(f.label)}</span>`, ph = esc(f.placeholder || '');
    switch (f.type) {
        case 'area': return `${lab}<textarea class="in" style="height:calc(${f.h || 120}*var(--u))" placeholder="${ph}" maxlength="${f.max || 4000}">${esc(v)}</textarea>`;
        case 'number': return `${lab}<input class="in num" type="number" min="${f.min ?? 0}" max="${f.maxv ?? 9999}" value="${esc(v)}" placeholder="${ph}">`;
        case 'select': return `${lab}<select class="in">${opts(f.options, v)}</select>`;
        case 'toggle': return `<label class="row" style="min-height:calc(34*var(--u));cursor:pointer"><span class="sw"><input type="checkbox" ${v ? 'checked' : ''}><i></i></span><span>${esc(f.label)}</span></label>`;
        case 'tags': return `${lab}<div class="row wrap">${arr(f.options).map(o => { const [id, l] = Array.isArray(o) ? o : [o, o]; return `<button type="button" class="chip ${v.includes(id) ? 'on' : ''}" data-tag="${esc(id)}">${esc(l)}</button>`; }).join('')}</div>`;
        case 'tpl': return `${lab}<div class="row wrap">${f.options.map((o, i) => `<button type="button" class="chip" data-tpl="${i}">${esc(o.label)}</button>`).join('')}</div>`;
        case 'note': return `<p class="sec">${esc(f.text)}</p>`;
        case 'body': return `${lab}<div class="bodyform">${Body.html(v, true)}<div class="stackv">${v.map((x, i) => `<div class="row"><span class="mk s${x.sev}">${i + 1}</span><span class="grow cut">${esc(x.part)}</span><select class="in" style="width:calc(130*var(--u))" data-btype="${i}">${opts(E().injuries, x.type)}</select><button type="button" class="btn sm" data-bsev="${i}" title="Severity">${['', 'Minor', 'Serious', 'Critical'][x.sev]}</button><button type="button" class="btn sm icon" data-drop="${i}"><i class="fa-solid fa-xmark"></i></button></div>`).join('') || '<p class="muted">Click the body where the patient is hurt.</p>'}</div></div>`;
        case 'plate': return `${lab}<div class="row"><input class="in" style="text-transform:uppercase" maxlength="12" value="${esc(v)}" placeholder="${ph}"><button type="button" class="btn icon" data-near title="Closest vehicle"><i class="fa-solid fa-car-side"></i></button></div>`;
        case 'photos': return `${lab}<div class="stackv">${v.length ? thumbs(v, true) : ''}<button type="button" class="btn sm" data-addphoto style="align-self:flex-start"><i class="fa-solid fa-camera"></i>Add photo</button></div>`;
        case 'item': return v?.name ? `${lab}<div class="pickbox"><div class="item">${pic(v.pics, f.weapons ? 'gun' : 'box', f.weapons ? 'wide' : '')}<span class="grow"><b>${esc(v.label)}</b></span><button type="button" class="btn sm" data-clear>Change</button></div></div>`
            : `${lab}<div class="pickbox"><input class="in" style="border:0" data-search="1" placeholder="${esc(f.placeholder || '')}" value="${esc(v?.label || '')}" maxlength="${f.max || 60}"><div class="list"></div></div>`;
        case 'person': return v ? `${lab}<div class="pickbox"><div class="item">${avatar(v.photo, v.name, 'sm')}<span class="grow"><b>${esc(v.name)}</b></span>${f.fixed ? '' : '<button type="button" class="btn sm" data-clear>Change</button>'}</div></div>`
            : `${lab}<div class="pickbox"><input class="in" style="border:0" data-search="1" placeholder="Type a name"><div class="list"></div></div>`;
        case 'people': return `${lab}<div class="pickbox">${v.map((p, i) => `<div class="item">${avatar(p.photo, p.name, 'sm')}<span class="grow"><b>${esc(p.name)}</b></span>${f.roles ? `<select class="in" style="width:calc(130*var(--u))" data-role="${i}">${opts(f.roles, p.role)}</select>` : ''}<button type="button" class="btn sm icon" data-drop="${i}"><i class="fa-solid fa-xmark"></i></button></div>`).join('')}<input class="in" style="border:0" data-search="1" placeholder="Type a name to add"><div class="list"></div></div>`;
        case 'charges': return `${lab}<div class="pickbox">${v.map((c, i) => `<div class="item"><span class="grow"><b>${esc(c.label)}</b><span class="sub">${money(c.fine)}, ${c.jail} months each</span></span><input class="in num" type="number" min="1" max="10" style="width:calc(60*var(--u))" data-count="${i}" value="${c.count}"><button type="button" class="btn sm icon" data-drop="${i}"><i class="fa-solid fa-xmark"></i></button></div>`).join('')}<input class="in" style="border:0" data-search="1" placeholder="Find a charge"><div class="list">${chargeList('', v)}</div></div>`;
        default: return `${lab}<input class="in" value="${esc(v)}" placeholder="${ph}" maxlength="${f.max || 120}">`;
    }
}
const CLASS = { infraction: 'teal', misdemeanor: 'blue', felony: 'amber' };
const chargeList = (q, picked) => arr(S.cfg.police?.charges).filter(c => (c.label + c.category + c.class).toLowerCase().includes(q.toLowerCase())).map(c => `<button type="button" class="item" data-charge="${esc(c.id)}"><span class="grow"><b>${esc(c.label)}</b></span>${picked.some(p => p.id === c.id) ? '<i class="fa-solid fa-check teal"></i>' : ''}${chip(cap(c.class), CLASS[c.class])}<span class="sec small num">${money(c.fine)}</span><span class="muted small num">${c.jail} mo</span></button>`).join('') || '<div class="item muted">No charge with that name.</div>';

/* camera, recent photos or a link. Resolves to a photo reference or null */
function pickPhoto(label) {
    return new Promise(async done => {
        const recent = arr(await api('photo:recent', {}, true));
        let out = null;
        const m = modal({
            title: 'Add photo', onClose: () => done(out),
            body: `<div class="stackv">${Env.remote ? '' : '<button type="button" class="btn primary block" data-cam><i class="fa-solid fa-camera"></i>Use the tablet camera</button>'}
                ${recent.length ? `<div><span class="lab">Your last photos</span><div class="thumbs">${recent.map(r => `<button type="button" class="thumb" data-use="${esc(r.id)}">${photo(r.id)}</button>`).join('')}</div></div>` : ''}
                ${S.cfg.photos?.links ? '<div><span class="lab">Image link</span><div class="row"><input class="in" data-url placeholder="https://"><button type="button" class="btn" data-add>Add</button></div></div>' : ''}</div>`
        });
        const use = id => { out = id; m.close(); };
        m.addEventListener('click', async e => {
            const t = e.target.closest('button');
            if (t?.dataset.use) use(t.dataset.use);
            else if (t?.hasAttribute('data-add')) { const u = $('[data-url]', m).value.trim(); /^https:\/\//.test(u) ? use(u) : toast('warning', null, 'The link has to start with https://'); }
            else if (t?.hasAttribute('data-cam')) { const id = await Camera.take(label); if (id) use(id); }
        });
    });
}

/* injuries on a front and a back figure. x and y are percent of the picture */
const Body = {
    part(x, y, side) {
        const l = side === 'front' ? x > 50 : x < 50, s = l ? 'Left ' : 'Right ', off = Math.abs(x - 50);
        if (y < 14) return off < 11 ? 'Head' : ''; if (y < 18) return off < 9 ? 'Neck' : '';
        if (off > 17 && y < 57) return off > 44 ? '' : s + (y < 33 ? 'upper arm' : y < 48 ? 'forearm' : 'hand');
        if (y < 32) return side === 'front' ? 'Chest' : 'Upper back'; if (y < 43) return side === 'front' ? 'Abdomen' : 'Lower back'; if (y < 51) return 'Pelvis';
        return off > 24 ? '' : s + (y < 71 ? 'thigh' : y < 92 ? 'lower leg' : 'foot');
    },
    // half a silhouette, mirrored
    shape: 'M50 2c-6 0-9 5-9 11 0 7 4 13 6 15l0 5c-5 3-14 3-18 8-4 6-4 16-5 25-1 9-4 17-6 26-1 6-1 12 1 15 2 2 5 0 5-3 0-6 2-10 4-16 3-8 5-15 6-23l2-10c1 8 2 14 2 20-1 7-3 13-3 21 0 14 3 25 4 37 1 13-1 25 0 37 0 8-3 13-4 17-1 3 1 5 5 5 5 0 7-1 7-5 0-7 1-14 2-22 1-14 1-26 1-40V103',
    fig(side, list) { return `<div class="fig" data-fig="${side}"><svg viewBox="0 0 100 200" preserveAspectRatio="none"><path d="${this.shape}"/><path d="${this.shape}" transform="translate(100 0) scale(-1 1)"/></svg>${list.map(([x, i]) => `<span class="mk s${x.sev}" style="left:${x.x}%;top:${x.y}%" title="${esc(x.part + ', ' + x.type)}">${i + 1}</span>`).join('')}<small>${cap(side)}</small></div>`; },
    html(list, edit) { const l = arr(list).map((x, i) => [x, i]); return `<div class="figs ${edit ? 'edit' : ''}">${['front', 'back'].map(k => this.fig(k, l.filter(([x]) => x.side === k))).join('')}</div>`; }
};
