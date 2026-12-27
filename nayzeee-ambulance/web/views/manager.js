/* Department Manager: departments on the left; overview, ranks and points of the selected one on the right. */
UI.view('manager', (() => {
  const t = UI.t, PAGES = ['points', 'ranks', 'general'];
  let d, root, cur, page, draft, rank, busy, show;
  const dept = () => d.departments.find(x => x.id === cur), of = id => d.points.filter(p => p.department === id), type = k => d.types.find(x => x.key === k);
  const load = () => { const x = dept(); draft = x ? JSON.parse(JSON.stringify(x)) : null; rank = 0; };
  const dirty = () => draft && JSON.stringify(draft) !== JSON.stringify(dept());
  function draw() {
    const x = dept();
    root.innerHTML = `<div class="win"><header><h1>${UI.esc(t('manager.title'))}</h1><button class="btn sm ${show ? 'primary' : ''}" data-a="show">${UI.icon('pin')}${UI.esc(t('manager.show'))}</button><button class="btn sm icon ghost" data-a="close">${UI.icon('x')}</button></header>
      <div class="main"><nav>${d.departments.map(q => `<button class="dp ${q.id === cur ? 'on' : ''}" data-d="${q.id}"><b>${UI.esc(q.label)}</b><span>${UI.esc(q.job || '-')} · ${of(q.id).length} ${UI.esc(t('manager.points_n'))}</span></button>`).join('')}${d.admin ? `<button class="btn add" data-a="new">${UI.icon('plus')}${UI.esc(t('manager.new'))}</button>` : ''}</nav>
      <section>${draft ? `<div class="hd"><div><h2>${UI.esc(draft.label || t('manager.new'))}</h2></div>${x ? `<div class="tabs">${PAGES.map(p => `<button class="tab ${p === page ? 'on' : ''}" data-p="${p}">${UI.esc(t('manager.' + p))}</button>`).join('')}</div>` : ''}</div><div class="pg ${x ? page : 'general'}">${({ points, ranks, general })[x ? page : 'general']()}</div>${page !== 'points' || !x ? `<div class="save ${dirty() || !x ? 'on' : ''}"><span>${UI.esc(t('manager.unsaved'))}</span><button class="btn sm ghost" data-a="reset">${UI.esc(t('manager.discard'))}</button><button class="btn sm primary" data-a="save" ${busy ? 'disabled' : ''}>${UI.esc(t(x ? 'manager.save' : 'manager.create'))}</button></div>` : ''}` : `<p class="empty">${UI.esc(t(d.departments.length ? 'manager.pick' : 'manager.none'))}</p>`}</section></div></div>`;
  }
  const points = () => `<div class="types">${d.types.map(k => `<button class="card tp" data-new="${k.key}">${UI.icon(k.icon)}<b>${UI.esc(t('point.' + k.key))}</b><span class="num">${of(cur).filter(p => p.type === k.key).length || ''}</span></button>`).join('')}</div>
      <h3>${UI.esc(t('manager.placed'))}</h3>${of(cur).length ? `<table>${of(cur).map(p => { const k = type(p.type); return `<tr><td class="ic">${UI.icon(k?.icon)}</td><td><input class="inp nm" data-pid="${p.id}" value="${UI.esc(p.label || '')}" placeholder="${UI.esc(t('point.' + p.type))}"></td>${k?.vehicles ? `<td><input class="inp vh" data-vid="${p.id}" value="${UI.esc((p.data.vehicles || k.vehicles).join(', '))}"></td>` : k?.key === 'xray' || k?.key === 'procedure' ? `<td class="rm"><button class="tog ${p.data.noRoom ? '' : 'on'}" data-room="${p.id}"></button>${UI.esc(t('manager.room'))}</td>` : `<td class="num xyz">${[p.x, p.y, p.z].map(v => v.toFixed(1)).join('  ')}</td>`}
        <td class="ac">${k?.vehicles ? `<button class="btn sm" data-spawn="${p.id}">${UI.esc(t(p.data.spawn ? 'manager.spawn_ok' : 'manager.spawn_set'))}</button>` : ''}<button class="btn sm" data-move="${p.id}">${UI.icon('move')}${UI.esc(t('manager.move'))}</button>${d.admin ? `<button class="btn sm icon" title="${UI.esc(t('manager.goto'))}" data-go="${p.id}">${UI.icon('arrow')}</button>` : ''}<button class="btn sm icon danger" title="${UI.esc(t('manager.delete'))}" data-del="${p.id}">${UI.icon('trash')}</button></td></tr>`; }).join('')}</table>` : `<p class="empty">${UI.esc(t('manager.no_points'))}</p>`}`;
  const ranks = () => { const r = draft.ranks[rank]; return `<div class="rl">${draft.ranks.map((q, i) => `<button class="rk ${i === rank ? 'on' : ''}" data-rk="${i}"><b class="num">${q.grade}</b><span>${UI.esc(q.name)}</span><small>${q.perms.length}/${d.permissions.length}</small></button>`).join('')}<button class="btn sm add" data-a="rank">${UI.icon('plus')}${UI.esc(t('manager.add_rank'))}</button></div>
      ${r ? `<div class="re"><div class="two"><label><span class="lbl">${UI.esc(t('manager.rank_name'))}</span><input class="inp" data-f="rname" value="${UI.esc(r.name)}"></label><label><span class="lbl">${UI.esc(t('manager.grade'))}</span><input class="inp num" data-f="rgrade" value="${r.grade}"></label></div><div class="pm">${d.permissions.map(p => `<div><div><b>${UI.esc(t('perm.' + p))}</b><p>${UI.esc(t('perm.' + p + '_text'))}</p></div><button class="tog ${r.perms.includes(p) ? 'on' : ''}" data-perm="${p}"></button></div>`).join('')}</div>${draft.ranks.length > 1 ? `<button class="btn sm danger" data-a="unrank">${UI.icon('trash')}${UI.esc(t('manager.remove_rank'))}</button>` : ''}</div>` : ''}`; };
  const general = () => `<label><span class="lbl">${UI.esc(t('manager.label'))}</span><input class="inp" data-f="label" value="${UI.esc(draft.label)}" placeholder="Pillbox Medical"></label>${d.admin ? `<label><span class="lbl">${UI.esc(t('manager.name'))}</span><input class="inp num" data-f="name" value="${UI.esc(draft.name)}" placeholder="pillbox"></label><label><span class="lbl">${UI.esc(t('manager.job'))}</span><div class="jobs">${d.jobs.map(j => `<button class="tab ${draft.job === j ? 'on' : ''}" data-job="${j}">${UI.esc(j)}</button>`).join('')}</div></label>` : ''}${draft.id && d.admin ? `<div class="dz"><p>${UI.esc(t('manager.delete_text'))}</p><button class="btn danger" data-a="delete">${UI.icon('trash')}${UI.esc(t('manager.delete_dept'))}</button></div>` : ''}`;

  async function send(name, data) {
    busy = true;
    const r = await UI.post(name, data);
    busy = false;
    if (r?.ok) { Object.assign(d, { departments: r.departments || d.departments, points: r.points || d.points }); } else UI.toast({ type: 'error', message: t(r?.err || 'err.request') });
    return r;
  }
  const pt = id => d.points.find(p => p.id === +id), save = p => send('manager:rename', p);
  let armed = 0;
  const sure = b => { if (b.dataset.sure) return true; b.dataset.sure = 1; b.textContent = t('manager.sure'); b.classList.remove('icon'); clearTimeout(armed); armed = setTimeout(() => root?.isConnected && draw(), 2600); return false; };
  async function click(e) {
    const b = e.target.closest('button'), s = b?.dataset;
    if (!b) return;
    UI.sound.click();
    if (s.d) { cur = +s.d; load(); return draw(); }
    if (s.p) { page = s.p; return draw(); }
    if (s.new) return UI.post('manager:place', { department: cur, type: s.new });
    if (s.move) { const p = pt(s.move); return UI.post('manager:place', { ...p, spawnOnly: false }); }
    if (s.spawn) { const p = pt(s.spawn); return UI.post('manager:place', { ...p, spawnOnly: true }); }
    if (s.go) return UI.post('manager:goto', { id: +s.go });
    if (s.del) { if (!sure(b)) return; await send('manager:deletePoint', { id: +s.del }); return draw(); }
    if (s.room) { const p = pt(s.room); p.data.noRoom = !p.data.noRoom || undefined; await save(p); return draw(); }
    if (s.rk) { rank = +s.rk; return draw(); }
    if (s.perm) { const l = draft.ranks[rank].perms, i = l.indexOf(s.perm); i < 0 ? l.push(s.perm) : l.splice(i, 1); return draw(); }
    if (s.job) { draft.job = s.job; return draw(); }
    switch (s.a) {
      case 'close': return UI.close('manager');
      case 'show': show = !show; UI.post('manager:show', { on: show }); return draw();
      case 'new': cur = null; draft = { name: '', label: '', job: d.jobs[0], ranks: JSON.parse(JSON.stringify(d.defaultRanks)), settings: {} }; page = 'general'; return draw();
      case 'reset': if (!draft.id) { cur = d.departments[0]?.id; } load(); return draw();
      case 'rank': draft.ranks.push({ grade: Math.max(-1, ...draft.ranks.map(r => r.grade)) + 1, name: t('manager.new_rank'), perms: ['firstaid'] }); rank = draft.ranks.length - 1; return draw();
      case 'unrank': draft.ranks.splice(rank, 1); rank = 0; return draw();
      case 'delete': if (!sure(b)) return; if ((await send('manager:deleteDept', { id: cur }))?.ok) { cur = d.departments[0]?.id; page = 'points'; load(); } return draw();
      case 'save': {
        if (!draft.id && !draft.name) draft.name = draft.label.toLowerCase().replace(/[^a-z0-9]+/g, '_').replace(/^_|_$/g, '');
        const fresh = !draft.id, r = await send('manager:dept', draft);
        if (r?.ok) { cur = r.id; if (fresh) page = 'points'; const k = rank; load(); rank = Math.min(k, draft.ranks.length - 1); UI.toast({ type: 'success', message: t('manager.saved') }); }
        return draw();
      }
    }
  }
  function input(e) {
    const f = e.target.dataset.f, v = e.target.value;
    if (!f) return;
    if (f === 'rname') draft.ranks[rank].name = v; else if (f === 'rgrade') draft.ranks[rank].grade = UI.clamp(parseInt(v, 10) || 0, 0, 50); else draft[f] = v;
    root.querySelector('.save')?.classList.toggle('on', !draft.id || dirty());
  }
  async function change(e) {
    const s = e.target.dataset;
    if (s.pid) { const p = pt(s.pid); p.label = e.target.value; await save(p); }
    if (s.vid) { const p = pt(s.vid); p.data.vehicles = e.target.value.split(/[\s,]+/).filter(Boolean); await save(p); draw(); }
  }
  return {
    open(p, r) {
      d = p; root = r; root.addEventListener('click', click); root.addEventListener('input', input); root.addEventListener('change', change);
      d.points.forEach(q => { if (!q.data || Array.isArray(q.data)) q.data = {}; });
      cur = p.tab?.dept || d.departments[0]?.id; page = p.tab?.view || 'points'; load(); draw();
    },
    close() { clearTimeout(armed); },
    msg: { state(r) { Object.assign(d, { departments: r.departments, points: r.points }); } },
    preview(q) {
      const pm = ['firstaid', 'procedure', 'transport', 'garage', 'helipad', 'stash', 'queue', 'manage'], R = [[0, 'Trainee', 2], [1, 'EMT', 4], [2, 'Paramedic', 6], [3, 'Doctor', 7], [4, 'Chief', 8]].map(([grade, name, n]) => ({ grade, name, perms: pm.slice(0, n) }));
      UI.mock('manager:dept', x => ({ ok: true, id: x.id || 3, departments: [x] }));
      UI.open('manager', { admin: true, jobs: ['ambulance', 'ems'], permissions: pm, defaultRanks: R, tab: { dept: 1, view: q.get('stage') || 'points' },
        types: [['duty', 'clock'], ['garage', 'ambulance', 1], ['helipad', 'heli', 1], ['pharmacy', 'pill'], ['checkin', 'ticket'], ['board', 'screen'], ['exam', 'bed'], ['xray', 'bone'], ['procedure', 'scan'], ['donation', 'drop'], ['stash', 'box'], ['recovery', 'heart']].map(([key, icon, v]) => ({ key, icon, vehicles: v && ['ambulance'] })),
        departments: [{ id: 1, name: 'pillbox', label: 'Pillbox Medical', job: 'ambulance', ranks: R, settings: {} }, { id: 2, name: 'sandy', label: 'Sandy Shores Clinic', job: 'ambulance', ranks: R, settings: {} }],
        points: [{ id: 1, department: 1, type: 'duty', x: 307.3, y: -595.3, z: 43.3, h: 0, data: {} }, { id: 2, department: 1, type: 'garage', x: 294.5, y: -574.1, z: 43.2, h: 0, data: { vehicles: ['ambulance'], spawn: { x: 1 } } }, { id: 3, department: 1, type: 'checkin', x: 308.1, y: -589.4, z: 43.3, h: 0, data: {} }, { id: 4, department: 1, type: 'xray', x: 313, y: -580.4, z: 43.3, h: 0, data: {}, label: 'X-ray room 1' }] });
    },
  };
})());
