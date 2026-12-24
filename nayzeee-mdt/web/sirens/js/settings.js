// Player settings, saved on their own computer.
const Settings = {
    list: [
        ['Siren', [['remember', 'Start on the last tone I used'], ['hornInterrupt', 'Air horn mutes the siren while held'], ['hornTap', 'Short horn tap switches tone for a few seconds'], ['antiClash', 'Pick another tone when a unit near me uses mine'], ['autoCycle', 'Change tone by itself'], ['autoCycleTime', 'Seconds per tone', 3, 20, 1], ['intersection', 'Fast tone at junctions']]],
        ['Car', [['parkKill', 'Siren off when I get out'], ['signalCancel', 'Turn signals off after the turn'], ['reminder', 'Remind me when the lights stay on']]],
        ['Panel', [['hud', 'Show the panel'], ['compact', 'Compact panel'], ['scale', 'Size', .5, 1.8, .05], ['opacity', 'Opacity', .3, 1, .05]]],
        ['Sound', [['volume', 'Button volume', 0, 1, .05]]]
    ],
    show() {
        const p = App.prefs, lock = App.locked || {};
        App.window('Siren settings', `<div class="cols">${this.list.map(([g, l]) => `<section><h3>${g}</h3>${l.filter(x => !(Panel.real && x[0] === 'compact')).map(([k, label, min, max, step]) => min === undefined
            ? `<label class="line"><span>${label}${lock[k] ? '<small>Set by the server</small>' : ''}</span><span class="sw"><input type="checkbox" data-k="${k}" ${p[k] ? 'checked' : ''} ${lock[k] ? 'disabled' : ''}><i></i></span></label>`
            : `<label class="line"><span>${label}</span><span class="rng"><input type="range" min="${min}" max="${max}" step="${step}" value="${p[k]}" data-k="${k}" ${lock[k] ? 'disabled' : ''}><b>${this.fmt(k, p[k])}</b></span></label>`).join('')}${g === 'Sound' ? `<div class="line"><span>Button sound</span></div><div class="seg">${['soft', 'heavy', 'digital', 'classic', 'off'].map(c => `<button data-c="${c}" class="${p.clicks === c ? 'on' : ''}">${c[0].toUpperCase() + c.slice(1)}</button>`).join('')}</div>` : ''}</section>`).join('')}</div>
            <p class="note">Keys: GTA settings, Key Bindings, FiveM, everything that starts with "Siren".</p>`, `<button class="btn" data-reset>Move everything back</button>`);
        const w = App.win;
        w.oninput = e => {
            const k = e.target.dataset.k; if (!k) return;
            const v = e.target.type === 'checkbox' ? e.target.checked : +e.target.value;
            App.prefs[k] = v; if (e.target.type === 'range') e.target.nextElementSibling.textContent = this.fmt(k, v);
            Panel.prefs(App.prefs); clearTimeout(this['t' + k]); this['t' + k] = setTimeout(() => App.post('pref', { k, v }), 200);
        };
        w.onclick = e => {
            const c = e.target.closest('[data-c]');
            if (c) { App.prefs.clicks = c.dataset.c; App.post('pref', { k: 'clicks', v: c.dataset.c }); w.querySelectorAll('[data-c]').forEach(x => x.classList.toggle('on', x === c)); Sound.play('on'); }
            if (e.target.closest('[data-reset]')) { App.prefs.pos = null; App.post('pref', { k: 'pos', v: false }); Panel.prefs(App.prefs); if (GAME) parent.Alpr?.reset(); }
        };
    },
    fmt: (k, v) => k === 'autoCycleTime' ? v + ' s' : Math.round(v * 100) + '%'
};
