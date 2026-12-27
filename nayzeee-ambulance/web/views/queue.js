/* The medics' side of the waiting room. */
UI.view('queue', (() => {
  const t = UI.t, PR = ['', 'critical', 'urgent', 'standard'];
  let d, root, room = 1, at, timer;
  const wait = s => UI.clock(s + (performance.now() - at) / 1000);
  function draw() {
    if (!d?.ok) return UI.close('queue');
    const row = k => `<tr class="${k.status}"><td class="num no">${UI.esc(k.no)}</td><td><span class="chip ${k.priority === 1 ? 'bad' : k.priority === 2 ? 'warn' : ''}">${UI.esc(t('priority.' + PR[k.priority]))}</span></td><td><b>${UI.esc(k.name)}</b><small>${UI.esc(t('reason.' + k.reason))}${k.medic ? ' · ' + UI.esc(k.medic) : ''}</small></td><td class="num w" data-w="${k.wait}"></td>
      <td class="a">${k.status === 'called' ? `<button class="btn sm ghost" data-a="noshow" data-id="${k.id}">${UI.esc(t('queue.noshow'))}</button><button class="btn sm primary" data-a="done" data-id="${k.id}">${UI.esc(t('queue.done'))}</button>` : `<button class="btn sm primary" data-a="call" data-id="${k.id}">${UI.esc(t('queue.call'))}</button>`}</td></tr>`;
    root.innerHTML = `<div class="win"><header><h1>${UI.esc(t('queue.title'))}</h1><span class="chip accent num">${d.list.filter(k => k.status === 'waiting').length} ${UI.esc(t('queue.waiting'))}</span>${d.beds.total ? `<span class="chip num">${d.beds.free}/${d.beds.total} ${UI.esc(t('queue.beds'))}</span>` : ''}<div class="room">${UI.esc(t('queue.room'))}<button class="btn sm icon" data-m="-1">${UI.icon('minus')}</button><b class="num">${room}</b><button class="btn sm icon" data-m="1">${UI.icon('plus')}</button></div><button class="btn sm icon ghost" data-x>${UI.icon('x')}</button></header>
      <div class="body">${d.list.length ? `<table>${d.list.map(row).join('')}</table>` : `<p class="empty">${UI.esc(t('queue.empty'))}</p>`}</div></div>`;
    tick();
  }
  const tick = () => root.querySelectorAll('[data-w]').forEach(e => { e.textContent = wait(+e.dataset.w); });
  const set = l => { d = l; at = performance.now(); draw(); };
  return {
    open(p, r) {
      root = r; set(p); timer = setInterval(tick, 1000);
      root.addEventListener('click', async e => {
        if (e.target.closest('[data-x]')) return UI.close('queue');
        const m = e.target.closest('[data-m]'), a = e.target.closest('[data-a]');
        if (m) { room = UI.clamp(room + +m.dataset.m, 1, 20); draw(); }
        if (a) { UI.sound.click(); const l = await UI.post('queue:action', { id: +a.dataset.id, action: a.dataset.a, room }); if (UI.isOpen('queue')) set(l); }
      });
    },
    close() { clearInterval(timer); },
    msg: { list(l) { set(l); } },
    preview() { const p = { ok: true, beds: { total: 6, free: 4 }, list: [{ id: 1, no: 'A-012', name: 'Dana Whitlock', reason: 'burn', priority: 1, status: 'called', wait: 412, medic: 'Dr. Reyes' }, { id: 2, no: 'A-014', name: 'Marcus Hale', reason: 'injury', priority: 2, status: 'waiting', wait: 236 }, { id: 3, no: 'A-013', name: 'Ivy Tran', reason: 'checkup', priority: 3, status: 'waiting', wait: 301 }] }; UI.mock('queue:action', () => p); UI.open('queue', p); },
  };
})());
