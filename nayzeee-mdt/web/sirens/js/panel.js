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

// the hardware style: buttons that go down, a light on each one, and a lever that slides
const HARD = {
    siren: ['siren', 'SIREN', 'volume-high'], horn: ['horn', 'HORN', 'bullhorn', 1], manual: ['manual', 'MANUAL', 'hand', 1], aux: ['aux', 'AUX', 'layer-group'], takedown: ['takedown', 'TAKE DOWN', 'lightbulb'], lock: ['lock', 'LOCK', 'lock'],
    advisorL: ['advisor', 'ADVISOR', 'arrow-left', 0, 1], advisorC: ['advisor', 'ADVISOR', 'arrows-left-right', 0, 3], advisorR: ['advisor', 'ADVISOR', 'arrow-right', 0, 2], alleyL: ['alleyL', 'ALLEY', 'angles-left'], alleyR: ['alleyR', 'ALLEY', 'angles-right'], spotlight: ['spotlight', 'SPOT', 'crosshairs'], rumbler: ['rumbler', 'RUMBLE', 'wave-square']
};
// a button of the picture: the same piece of the image again, so it can go down on its own
const at = p => `left:${p.x}%;top:${p.y}%`;
const piece = (img, p, cls) => `<span class="${cls}" style="background-image:url('img/${App.esc(img)}');background-size:${1e4 / p.w}% ${1e4 / p.h}%;background-position:${p.x / (100 - p.w) * 100}% ${p.y / (100 - p.h) * 100}%"></span>`;
const hard = ([act, label, icon, hold, arg], p, f) => `<button class="hb ${f.drawn ? 'drawn' : 'cut'}" data-act="${act}" ${hold ? 'data-hold' : ''} ${arg ? `data-arg="${arg}"` : ''} title="${label}">${f.drawn ? `<span class="cap"><span class="face"><i class="fa-solid fa-${icon}"></i><b>${label}</b></span></span>` : `<span class="cap">${piece(f.image, p, 'img')}${f.night ? piece(f.night, p, 'nite') : ''}</span>`}</button>`;
const REAL = {
    screen: () => '<div class="lcd2"><span class="big"></span><div class="wave">' + '<i></i>'.repeat(22) + '</div><span class="sig l"><i class="fa-solid fa-caret-left"></i></span><b class="sp"></b><span class="un"></span><span class="sig r"><i class="fa-solid fa-caret-right"></i></span></div>',
    switch: d => `<div class="track" style="--lw:${d.frame.lever?.width || 24}%;--ls:${d.frame.lever?.step || 24.67}%">${[0, 1, 2, 3].map(n => `<button data-act="stage" data-arg="${n}" title="${n ? 'Stage ' + n : 'Off'}"></button>`).join('')}<div class="lever">${d.frame.lever ? `<img src="img/${App.esc(d.frame.lever.image)}" alt="">` : '<em></em>'}</div></div>`
};

const Panel = {
    el: document.getElementById('panel'),
    show(d) {
        this.d = d;
        const f = d.frame, el = this.el;
        const real = this.real = d.style === 'real', make = (k, p) => real ? REAL[k] ? REAL[k](d) : HARD[k] && !(k === 'rumbler' && !d.rumbler) ? hard(HARD[k], p, f) : '' : PARTS[k]?.(d) || '';
        this.l = null;
        el.className = `${real ? 'real' : ''} ${f.image ? 'pic' : 'own'} ${f.glow ? 'glow' : ''}`;
        el.style.setProperty('--led', f.led || '#ff2b1f');
        el.innerHTML = `<div class="tools"><span class="grab"><i class="fa-solid fa-up-down-left-right"></i>Drag to move, scroll to resize</span><button class="btn" data-open="settings"><i class="fa-solid fa-sliders"></i>Settings</button><button class="close-btn" data-open="close">Close</button></div>
            <div class="box" style="aspect-ratio:${f.ratio}">${f.image ? `<img class="frame" src="img/${App.esc(f.image)}" alt="">` : ''}${Object.entries(f.parts).filter(([k, p]) => p && (real ? REAL[k] || HARD[k] : PARTS[k])).map(([k, p]) => `<div class="part p-${k}" style="left:${p.x}%;top:${p.y}%;width:${p.w}%;height:${p.h}%">${make(k, p)}</div>`).join('')}${real ? Object.entries(f.parts).filter(([k, p]) => HARD[k] && p?.led).map(([k, p]) => `<u class="led" data-act="${HARD[k][0]}" ${HARD[k][4] ? `data-arg="${HARD[k][4]}"` : ''} style="${at(p.led)}"></u>`).join('') + Object.values(f.parts.leds || {}).map(q => `<u class="led st" style="${at(q)}"></u>`).join('') : ''}<div class="grid"></div></div>`;
        this.prefs(d.prefs); this.state(d.state);
    },
    // tells the MDT where the panel is, the plate reader sits on top of it
    dock() {
        if (!GAME || !parent.Dock) return;
        const e = this.el, shown = this.d && !e.classList.contains('hidden');
        parent.Dock(shown ? { left: e.offsetLeft, top: e.offsetTop, right: e.offsetLeft + e.offsetWidth, bottom: e.offsetTop + e.offsetHeight } : null);
    },
    hide() { this.el.classList.add('hidden'); this.el.textContent = ''; this.d = null; this.dock(); },
    prefs(p) {
        if (!this.d) return;
        const el = this.el, w = this.d.frame.width * p.scale;
        el.style.width = `calc(${w} * var(--u))`; el.style.setProperty('--k', p.scale); el.style.opacity = p.opacity;
        el.classList.toggle('hidden', !p.hud && !App.mouse); el.classList.toggle('compact', !!p.compact && !this.real && !this.d.frame.image);
        const pos = p.pos || { x: .984, y: .69 }        // center right, room for the plate reader above;
        el.style.right = (1 - pos.x) * 100 + 'vw'; el.style.bottom = (1 - pos.y) * 100 + 'vh';        // share of the screen, of the bottom right corner
        this.dock();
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
        const track = $('.track');
        if (track && this.l !== s.l) {
            // the lights come on one after the other while the lever passes them
            const from = this.l ?? s.l, steps = Math.abs(s.l - from), time = steps ? 110 + steps * 75 : 0;
            track.style.setProperty('--n', s.l); track.style.setProperty('--t', time + 'ms');
            const up = s.l > from, L = track.querySelector('.lever'); L.classList.remove('up', 'down'); if (steps) { void L.offsetWidth; L.classList.add(up ? 'up' : 'down'); }
            el.querySelectorAll('.led.st').forEach((x, i) => { const at = steps ? time * Math.max(0, up ? i + 1 - from : from - i - 1) / steps * .85 : 0; clearTimeout(x.t); x.t = setTimeout(() => x.classList.toggle('on', i < s.l), at); });
            if (steps) Sound.slide(steps, time, up);
        }
        this.l = s.l;
        const c = $('.code'); if (c) c.textContent = s.l ? 'STAGE ' + s.l : 'OFF';
        on('.sig.l', s.i === 1 || s.i === 3); on('.sig.r', s.i === 2 || s.i === 3);
        const lcd = $('.lcd, .lcd2'); if (lcd) { lcd.classList.toggle('loud', !!(s.s || s.a || s.h)); lcd.classList.toggle('lit', s.l > 0); }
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
    // the plate reader belongs to the MDT page under this frame: pass the mouse on while it is over it
    reader() {
        const R = () => App.mouse && App.win.classList.contains('hidden') && GAME && parent.Alpr, over = e => !this.el.contains(e.target) && R() && R().hit(e.clientX, e.clientY);
        let on = false;
        addEventListener('pointerdown', e => { if (!e.button && over(e)) { on = true; R().grab(e.clientX, e.clientY); } });
        addEventListener('pointermove', e => { document.documentElement.style.cursor = on || over(e) ? 'grab' : ''; if (on) parent.Alpr.drag(e.clientX, e.clientY); });
        addEventListener('pointerup', () => { if (on) { on = false; parent.Alpr.drop(); } });
        addEventListener('dblclick', e => { if (over(e)) R().reset(); });
        addEventListener('wheel', e => { if (over(e)) R().size(e.deltaY < 0); }, { passive: true });
    },
    wire() {
        this.reader();
        const el = this.el;
        addEventListener('resize', () => this.dock());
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
