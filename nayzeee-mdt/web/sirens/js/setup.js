// Vehicle editor for admins: pick tones, click through the extras and give them a job.
const Setup = {
    jobs: [['1', 'Stage 1'], ['2', 'Stage 2'], ['3', 'Stage 3'], ['left', 'Advisor left'], ['center', 'Advisor center'], ['right', 'Advisor right'], ['takedown', 'Takedown'], ['alleyL', 'Left alley'], ['alleyR', 'Right alley']],
    show(d) {
        this.d = d;
        const s = d.setup, arr = v => Array.isArray(v) ? v : [];
        this.tones = [...s.tones]; this.one = { horn: s.horn, manual: s.manual, aux: s.aux, fast: s.fast };
        this.has = {}; this.board = s.advisor === false ? 'none' : s.advisor ? 'extras' : 'drawn';
        const st = s.stages || {}, put = (list, job) => arr(list).forEach(e => (this.has[e] = this.has[e] || new Set()).add(job));
        ['1', '2', '3'].forEach(n => put((Array.isArray(st) ? st[n - 1] : st[n])?.on, n));
        ['left', 'center', 'right'].forEach(k => put(s.advisor?.[k], k)); ['takedown', 'alleyL', 'alleyR'].forEach(k => put(s[k], k));
        App.window(`${d.name && d.name !== 'NULL' ? d.name : d.model}`, '<div class="body"></div>', `${d.saved ? '<button class="btn danger" data-x="reset">Remove setup</button>' : ''}<span class="gap"></span><button class="btn primary" data-x="save">Save for this model</button>`, true);
        this.draw();
        App.win.onclick = e => this.click(e); App.win.onchange = e => { if (e.target.dataset.one) this.one[e.target.dataset.one] = e.target.value; }; App.win.oninput = null;
    },
    draw() {
        const d = this.d, name = id => d.tones.find(t => t.id === id)?.label || id, sel = (k, label) => `<label class="fld"><span>${label}</span><select class="in" data-one="${k}">${d.tones.map(t => `<option value="${t.id}" ${this.one[k] === t.id ? 'selected' : ''}>${App.esc(t.label)}</option>`).join('')}</select></label>`;
        App.win.querySelector('.body').innerHTML = `<div class="two"><section><h3>Siren buttons <small>${this.tones.length} of 9</small></h3><div class="picked">${this.tones.map((t, i) => `<button class="pick on" data-rm="${i}"><b>${i + 1}</b>${App.esc(name(t))}<i class="fa-solid fa-xmark"></i></button>`).join('') || '<p class="note">Pick at least one tone.</p>'}</div>
            <div class="all">${d.tones.filter(t => !this.tones.includes(t.id)).map(t => `<span class="pick"><button data-hear="${t.id}" title="Listen"><i class="fa-solid fa-play"></i></button><button data-add="${t.id}">${App.esc(t.label)}</button></span>`).join('')}</div><div class="flds">${sel('horn', 'Air horn')}${sel('manual', 'Manual')}${sel('aux', 'Second siren')}${sel('fast', 'Junction tone')}</div></section>
            <section><h3>Extras <small>${d.extras.length} on this car</small></h3>${d.extras.length ? `<div class="ex"><div class="exh"><span></span>${this.jobs.map(j => `<span>${j[1]}</span>`).join('')}</div>${d.extras.map(x => `<div class="exr"><button class="try ${x.on ? 'on' : ''}" data-try="${x.id}">${x.id}</button>${this.jobs.map(j => `<button class="cel ${this.has[x.id]?.has(j[0]) ? 'on' : ''}" data-cell="${x.id}|${j[0]}" title="Extra ${x.id}: ${j[1]}"></button>`).join('')}</div>`).join('')}</div><p class="note">Click a number to switch that extra on the car. Click a square to use it there.</p>` : '<p class="note">This car has no extras. The stages switch its normal lights.</p>'}
            <h3>Traffic advisor</h3><div class="seg">${[['drawn', 'Drawn arrow board'], ['extras', 'Use extras'], ['none', 'None']].map(([k, l]) => `<button data-board="${k}" class="${this.board === k ? 'on' : ''}">${l}</button>`).join('')}</div></section></div>`;
    },
    click(e) {
        const t = e.target.closest('button'); if (!t) return; const v = t.dataset;
        if (v.rm) this.tones.splice(+v.rm, 1); else if (v.add) { if (this.tones.length < 9) this.tones.push(v.add); }
        else if (v.hear) return App.post('listen', { id: v.hear });
        else if (v.try) { const x = this.d.extras.find(q => q.id === +v.try); x.on = !x.on; App.post('extra', { id: x.id, on: x.on }); }
        else if (v.cell) { const [id, j] = v.cell.split('|'), s = this.has[id] = this.has[id] || new Set(); s.has(j) ? s.delete(j) : s.add(j); if (['left', 'center', 'right'].includes(j) && s.has(j)) this.board = 'extras'; }
        else if (v.board) this.board = v.board;
        else if (v.x === 'reset') { App.post('savesetup', { model: this.d.model }); App.toast('success', 'Setup removed. The config file is used again.'); return App.close(); }
        else if (v.x === 'save') { if (!this.tones.length) return App.toast('warning', 'Pick at least one tone.'); App.post('savesetup', { model: this.d.model, setup: this.collect() }); App.toast('success', 'Saved for every ' + this.d.model + ' on the server.'); return App.close(); }
        else return;
        this.draw();
    },
    collect() {
        const by = j => this.d.extras.filter(x => this.has[x.id]?.has(j)).map(x => x.id), out = { tones: this.tones, ...this.one, stages: {} };
        const all = [...new Set(['1', '2', '3'].flatMap(by))];
        if (all.length) for (const n of ['1', '2', '3']) { const on = by(n); out.stages[n] = { on, off: all.filter(x => !on.includes(x)) }; }
        if (this.board === 'none') out.advisor = false; else if (this.board === 'extras') out.advisor = { left: by('left'), right: by('right'), center: by('center') };
        for (const k of ['takedown', 'alleyL', 'alleyR']) if (by(k).length) out[k] = by(k);
        return out;
    }
};
