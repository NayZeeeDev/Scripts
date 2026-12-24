// The controller on screen. Where each part sits comes from config/frame.lua, so a custom frame needs no code.
const PARTS = {
    display: () => '<div class="lcd"><div class="big"></div><div class="wave">' + '<i></i>'.repeat(18) + '</div><div class="low"><span class="sig l"><i class="fa-solid fa-caret-left"></i></span><b class="sp"></b><span class="un"></span><span class="code"></span><span class="sig r"><i class="fa-solid fa-caret-right"></i></span></div></div>',
    stage: () => '<div class="slide">' + [0, 1, 2, 3].map(n => `<button data-act="stage" data-arg="${n}">${n || 'OFF'}</button>`).join('') + '<i class="knob"></i></div>',
    tones: d => `<div class="tones n${Math.min(9, d.tones.length)}">` + d.tones.map((t, i) => `<button class="key" data-act="tone" data-arg="${i + 1}" data-tone="${t.id}" title="${App.esc(t.label)}"><small>${i + 1}</small><b>${App.esc(t.short)}</b></button>`).join('') + '</div>',
    siren: () => key('siren', 'SIREN', 'volume-high'), aux: () => key('aux', 'AUX', 'layer-group'), manual: () => key('manual', 'MAN', 'hand', 1), horn: () => key('horn', 'HORN', 'bullhorn', 1),
    takedown: () => key('takedown', 'TKDN', 'lightbulb'), alleyL: () => key('alleyL', 'ALY L', 'angles-left'), alleyR: () => key('alleyR', 'ALY R', 'angles-right'), spotlight: () => key('spotlight', 'SPOT', 'crosshairs'),
    rumbler: d => d.rumbler ? key('rumbler', 'RMBL', 'wave-square') : '', lock: () => key('lock', 'LOCK', 'lock'),
    advisor: d => d.advisor ? `<div class="adv"><button data-act="advisor" data-arg="1"><i class="fa-solid fa-chevron-left"></i></button><button data-act="advisor" data-arg="3" class="mid"><span class="bulbs">${'<i></i>'.repeat(8)}</span></button><button data-act="advisor" data-arg="2"><i class="fa-solid fa-chevron-right"></i></button></div>` : ''
};
const key = (act, label, icon, hold) => `<button class="key ico" data-act="${act}" ${hold ? 'data-hold' : ''}><i class="fa-solid fa-${icon}"></i><b>${label}</b></button>`;

const Panel = {
    el: document.getElementById('panel'),
    show(d) {
        this.d = d;
        const f = d.frame, el = this.el;
        el.className = `${f.image ? 'pic' : 'own'} ${f.glow ? 'glow' : ''}`;
        el.innerHTML = `<div class="tools"><span class="grab"><i class="fa-solid fa-up-down-left-right"></i>Drag to move, scroll to resize</span><button class="btn" data-open="settings"><i class="fa-solid fa-sliders"></i>Settings</button><button class="close-btn" data-open="close">Close</button></div>
            <div class="box" style="aspect-ratio:${f.ratio}">${f.image ? `<img class="frame" src="img/${App.esc(f.image)}" alt="">` : ''}${Object.entries(f.parts).filter(([k, p]) => p && PARTS[k]).map(([k, p]) => `<div class="part p-${k}" style="left:${p.x}%;top:${p.y}%;width:${p.w}%;height:${p.h}%">${PARTS[k](d)}</div>`).join('')}<div class="grid"></div></div>`;
        this.prefs(d.prefs); this.state(d.state);
    },
    hide() { this.el.classList.add('hidden'); this.el.textContent = ''; this.d = null; },
    prefs(p) {
        if (!this.d) return;
        const el = this.el, w = this.d.frame.width * p.scale;
        el.style.width = `calc(${w} * var(--u))`; el.style.setProperty('--k', p.scale); el.style.opacity = p.opacity;
        el.classList.toggle('hidden', !p.hud && !App.mouse); el.classList.toggle('compact', !!p.compact && !this.d.frame.image);
        const pos = p.pos || { x: .985, y: .965 };        // share of the screen, of the panel's bottom right corner
        el.style.right = (1 - pos.x) * 100 + 'vw'; el.style.bottom = (1 - pos.y) * 100 + 'vh';
    },
    state(s) {
        if (!this.d) return;
        this.s = s;
        const el = this.el, $ = q => el.querySelector(q), on = (q, v) => el.querySelectorAll(q).forEach(x => x.classList.toggle('on', !!v));
        for (const [a, v] of [['siren', s.s], ['aux', s.a], ['manual', s.manual], ['horn', s.horn], ['takedown', s.d], ['alleyL', s.al], ['alleyR', s.ar], ['spotlight', s.p], ['rumbler', s.r], ['lock', s.locked]]) on(`[data-act=${a}]`, v);
        el.querySelectorAll('[data-tone]').forEach(b => b.classList.toggle('on', b.dataset.tone === s.s));
        el.querySelectorAll('[data-act=advisor]').forEach(b => b.classList.toggle('on', +b.dataset.arg === s.t));
        el.querySelectorAll('[data-act=stage]').forEach(b => b.classList.toggle('on', +b.dataset.arg === s.l));
        const sl = $('.slide'); if (sl) sl.style.setProperty('--n', s.l);
        const big = $('.big'); if (big) big.textContent = s.locked ? 'Locked' : s.pa ? 'Loudspeaker' : s.label || (s.l ? 'Lights on' : 'Standby');
        const c = $('.code'); if (c) c.textContent = s.l ? 'STAGE ' + s.l : 'OFF';
        on('.sig.l', s.i === 1 || s.i === 3); on('.sig.r', s.i === 2 || s.i === 3);
        const lcd = $('.lcd'); if (lcd) { lcd.classList.toggle('loud', !!(s.s || s.a || s.h)); lcd.classList.toggle('lit', s.l > 0); }
        const adv = $('.adv'); if (adv) adv.dataset.t = s.t;
        el.classList.toggle('live', s.l > 0); el.classList.toggle('locked', s.locked);
    },
    speed(d) { const b = this.el.querySelector('.sp'); if (b) { b.textContent = d.v; this.el.querySelector('.un').textContent = this.d.unit; } this.el.classList.toggle('night', !!d.night); },
    mouse(on) {
        App.mouse = on; this.el.classList.toggle('mouse', on);
        if (this.d) this.prefs(App.prefs);
        if (!on) this.up();
    },
    up() { if (this.held) { App.post('act', { name: this.held, arg: false }); this.held = null; } },
    wire() {
        const el = this.el;
        el.addEventListener('pointerdown', e => {
            if (!App.mouse || e.button) return;
            const o = e.target.closest('[data-open]'), b = e.target.closest('[data-act]');
            if (o) { if (o.dataset.open === 'close') App.close(); else Settings.show(); return; }
            if (b) {
                if (b.hasAttribute('data-hold')) { this.held = b.dataset.act; App.post('act', { name: b.dataset.act, arg: true }); }
                else App.post('act', { name: b.dataset.act, arg: b.dataset.arg ? +b.dataset.arg : undefined });
                return;
            }
            const r = el.getBoundingClientRect(), ox = r.right - e.clientX, oy = r.bottom - e.clientY;
            const move = v => { const x = Math.min(innerWidth, Math.max(r.width * .3, v.clientX + ox)), y = Math.min(innerHeight, Math.max(60, v.clientY + oy)); App.prefs.pos = { x: x / innerWidth, y: y / innerHeight }; this.prefs(App.prefs); };
            const done = () => { removeEventListener('pointermove', move); removeEventListener('pointerup', done); App.post('pref', { k: 'pos', v: App.prefs.pos }); };
            addEventListener('pointermove', move); addEventListener('pointerup', done);
        });
        addEventListener('pointerup', () => this.up());
        let t;
        el.addEventListener('wheel', e => { if (!App.mouse) return; App.prefs.scale = Math.round(Math.max(.5, Math.min(1.8, App.prefs.scale + (e.deltaY < 0 ? .05 : -.05))) * 100) / 100; this.prefs(App.prefs); clearTimeout(t); t = setTimeout(() => App.post('pref', { k: 'scale', v: App.prefs.scale }), 300); }, { passive: true });
    }
};
