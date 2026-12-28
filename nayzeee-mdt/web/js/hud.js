// On-screen parts while the tablet is closed: call alerts, patrol ALPR, camera feed, tablet camera.
const hintBar = list => list.map(h => `<span>${h.slice(0, -1).map((k, i) => `<b class="key ${h.main && !i ? 'main' : ''}">${esc(k)}</b>`).join('')}<em>${esc(h[h.length - 1])}</em></span>`).join('');
function hints(list) { const el = $('#hints'); el.classList.toggle('hidden', !list); if (list) { list = list.map(l => [...l]); el.innerHTML = hintBar(list); } }
const mainHint = (list, i) => { list[i].main = true; $('#hints').innerHTML = hintBar(list); $('#hints').classList.remove('hidden'); };

const Alerts = {
    show({ call: c, seconds, key }) {
        const el = document.createElement('div');
        el.className = `toast call ${c.priority === 1 ? 'warning' : ''} ${c.panic ? 'panic' : ''}`;
        el.dataset.call = c.id; el.style.setProperty('--life', seconds * 1000 + 'ms');
        const dist = c.distance > 950 ? (c.distance / 1000).toFixed(1) + ' km' : (c.distance || 0) + ' m';
        el.innerHTML = `<span class="ic"><i class="fa-solid fa-${c.panic ? 'triangle-exclamation' : c.service === 'ems' ? 'kit-medical' : 'tower-broadcast'}"></i></span><div class="tx"><div class="t">${esc(c.title)}</div>${c.message ? `<div class="m">${esc(c.message)}</div>` : ''}<div class="meta"><i class="fa-solid fa-location-dot teal"></i><span class="grow cut">${esc(c.street || 'Position on your map')}</span><span class="num">${dist}</span></div><div class="meta">${c.code ? `<span class="code ${priorityCls(c)}">${esc(c.code)}</span>` : ''}${c.plate ? `<span class="plate">${esc(c.plate)}</span>` : ''}${key ? `<span class="row right" style="gap:calc(6*var(--u))"><b class="key main">${esc(key)}</b>Respond</span>` : ''}</div></div><span class="life"></span>`;
        pushCard(el, seconds * 1000);
    },
    done(id) { $$(`.toast[data-call="${id}"]`).forEach(dropCard); }
};

const Alpr = {
    rect: null,
    // where the player put it, saved on their computer: { x, y } = bottom right corner as a share of the screen, scale
    own() { return Prefs.get('alpr', {}); },
    save(o) { Prefs.set('alpr', { ...this.own(), ...o }); this.place(); },
    reset() { Prefs.set('alpr', {}); this.place(); },
    // no own spot: on top of the siren controller, with room for the buttons that appear above it. Below it when there is no space
    place() {
        const el = $('#alpr'), r = this.rect, s = el.style, o = this.own(), u = U();
        s.right = s.bottom = s.top = s.left = '';
        s.setProperty('--u', `calc(min(calc(100vw / 1920), calc(100vh / 1080)) * ${o.scale || 1})`);
        if (el.classList.contains('hidden') || !el.firstChild) return;
        const w = el.offsetWidth, h = el.offsetHeight, fit = (v, max) => Math.max(0, Math.min(max, v));
        if (o.x !== undefined) {
            s.left = 'auto'; s.right = fit(innerWidth * (1 - o.x), innerWidth - w) + 'px'; s.bottom = fit(innerHeight * (1 - o.y), innerHeight - h) + 'px';
            return;
        }
        if (!r || !el.classList.contains('siren')) return;
        const gap = 48 * u;
        s.right = Math.max(8 * u, Math.min(innerWidth - w - 8 * u, innerWidth - r.right)) + 'px';
        if (r.top - gap - h > 8 * u) s.bottom = innerHeight - r.top + gap + 'px';
        else { s.bottom = 'auto'; s.top = r.bottom + 14 * u + 'px'; }
    },
    hit(x, y) { const el = $('#alpr'); if (el.classList.contains('hidden')) return false; const b = el.getBoundingClientRect(); return x >= b.left && x <= b.right && y >= b.top && y <= b.bottom; },
    // the siren frame lies over the whole screen while the mouse is out, so it calls these too
    grab(x, y) { const b = $('#alpr').getBoundingClientRect(); this.held = { x: b.right - x, y: b.bottom - y, sx: x, sy: y, moved: false }; },
    drag(x, y) {
        const g = this.held; if (!g || (!g.moved && Math.hypot(x - g.sx, y - g.sy) < 4)) return;
        g.moved = true; const el = $('#alpr');
        this.save({ x: Math.max(el.offsetWidth, Math.min(innerWidth, x + g.x)) / innerWidth, y: Math.max(el.offsetHeight, Math.min(innerHeight, y + g.y)) / innerHeight });
    },
    drop() { this.held = null; },
    size(up) { this.save({ scale: Math.round(Math.max(.6, Math.min(1.8, (this.own().scale || 1) + (up ? .05 : -.05))) * 100) / 100 }); },
    // /alprmove: works without the siren controller and with the reader off
    edit(on) {
        const el = $('#alpr');
        if (on && !el.firstChild) { this.sample = true; this.draw({ ...on, speed: 42, limit: 40, x: 420, y: -985, heading: 40, front: { plate: '46LNT702', speed: 38 }, rear: { plate: '08QJH641', speed: 41 } }); }
        this.editing = !!on; el.classList.toggle('edit', !!on);
        if (!on && this.sample) { this.sample = false; this.draw(false); }
        if (on) mainHint([['DRAG', 'Move'], ['WHEEL', 'Resize'], ['DOUBLE CLICK', 'Default spot'], ['ESC', 'Done']], 3); else hints(false);
    },
    draw(d) {
        const el = $('#alpr');

        if (!d) { el.classList.add('hidden'); el.textContent = ''; this.locked = false; this.shape = null; return; }
        el.classList.toggle('hidden', !!d.hidden);
        if (!el.firstChild) { el.className = d.position; el.innerHTML = `<div class="data"></div><div class="mini"><img class="mapimg" src="img/map-tactical.webp" alt=""><div class="marks"></div><i class="fa-solid fa-location-arrow"></i><span class="lock"></span></div><div class="why hidden"></div>`; }
        const read = (l, r) => `<div class="read"><div><span class="lab">${l}</span><b>${r ? r.speed : '--'}</b></div><span class="plate sa ${r ? r.hit ? 'hit' : '' : 'none'}"><small>San Andreas</small>${esc(r?.plate || '')}${r?.locked ? '<i class="fa-solid fa-lock"></i>' : ''}</span></div>`;
        $('.data', el).innerHTML = `<div class="sp"><div><span class="lab">Patrol</span><b class="${d.speed > d.limit ? 'over' : ''}">${d.speed}</b></div><div><span class="lab">Limit ${esc(d.unit)}</span><b>${d.limit}</b></div></div>${read('Front', d.front)}${read('Rear', d.rear)}`;
        const m = S.cfg.map || Alpr.map, size = 3600 * U() * (this.own().scale || 1), box = $('.mini', el);
        if (m) $('.mapimg', el).style.cssText = `width:${size}px;height:${size}px;max-width:none;left:0;top:0;transform:translate(${box.clientWidth / 2 - (d.x * m.sx + m.ox) * size}px,${box.clientHeight / 2 - (m.oy - d.y * m.sy) * size}px)`;
        // places where any unit just read a wanted plate
        $('.marks', el).innerHTML = m ? arr(d.pins).map(p => `<b style="left:${box.clientWidth / 2 + (p.x - d.x) * m.sx * size}px;top:${box.clientHeight / 2 - (p.y - d.y) * m.sy * size}px"></b>`).join('') : '';
        $('.mini i', el).style.transform = `translate(-50%,-50%) rotate(${-45 - d.heading}deg)`;
        const hit = d.front?.hit || d.rear?.hit, why = $('.why', el);
        const shape = d.hidden + '|' + !!hit; why.classList.toggle('hidden', !hit); why.textContent = hit || '';
        if (shape !== this.shape) { this.shape = shape; this.place(); }
    },
    // position maths of the shipped map, used until the MDT was opened once
    map: { sx: .02072 / 256, ox: 117.3 / 256, sy: .0206 / 256, oy: 172.8 / 256 },
    lock(on) { const l = $('#alpr .lock'); if (l) l.innerHTML = on ? chip('Locked', 'amber') : ''; }
};

addEventListener('resize', () => Alpr.place());
addEventListener('pointerdown', e => { if (Alpr.editing && Alpr.hit(e.clientX, e.clientY)) Alpr.grab(e.clientX, e.clientY); });
addEventListener('pointermove', e => Alpr.drag(e.clientX, e.clientY));
addEventListener('pointerup', () => Alpr.drop());
addEventListener('dblclick', e => { if (Alpr.editing && Alpr.hit(e.clientX, e.clientY)) Alpr.reset(); });
addEventListener('wheel', e => { if (Alpr.editing && Alpr.hit(e.clientX, e.clientY)) Alpr.size(e.deltaY < 0); }, { passive: true });
addEventListener('keydown', e => { if (Alpr.editing && e.key === 'Escape') native('alprmoved'); });
window.Alpr = Alpr;        // the siren controller reaches it from its own frame
window.Dock = r => { Alpr.rect = r; Alpr.place(); };        // called by the siren controller

/* The game picture, straight from the renderer. This texture setup is what makes the game fill it. */
class GameView {
    constructor(canvas) {
        const gl = this.gl = canvas.getContext('webgl', { antialias: false, depth: false, stencil: false, alpha: false, preserveDrawingBuffer: true });
        this.c = canvas; this.zoom = 1;
        const sh = (t, s) => { const o = gl.createShader(t); gl.shaderSource(o, s); gl.compileShader(o); return o; };
        const p = gl.createProgram();
        gl.attachShader(p, sh(gl.VERTEX_SHADER, 'attribute vec2 a;uniform float z;varying vec2 v;void main(){v=vec2(a.x,-a.y)/z*.5+.5;gl_Position=vec4(a,0.,1.);}'));
        gl.attachShader(p, sh(gl.FRAGMENT_SHADER, 'precision mediump float;varying vec2 v;uniform sampler2D t;void main(){gl_FragColor=vec4(texture2D(t,vec2(v.x,1.-v.y)).rgb,1.);}'));
        gl.linkProgram(p); gl.useProgram(p);
        const b = gl.createBuffer(); gl.bindBuffer(gl.ARRAY_BUFFER, b); gl.bufferData(gl.ARRAY_BUFFER, new Float32Array([-1, -1, 1, -1, -1, 1, 1, 1]), gl.STATIC_DRAW);
        const a = gl.getAttribLocation(p, 'a'); gl.enableVertexAttribArray(a); gl.vertexAttribPointer(a, 2, gl.FLOAT, false, 0, 0);
        this.uz = gl.getUniformLocation(p, 'z');
        gl.bindTexture(gl.TEXTURE_2D, gl.createTexture());
        gl.texImage2D(gl.TEXTURE_2D, 0, gl.RGBA, 1, 1, 0, gl.RGBA, gl.UNSIGNED_BYTE, new Uint8Array([40, 60, 70, 255]));
        const P2 = (k, v) => gl.texParameterf(gl.TEXTURE_2D, k, v);
        P2(gl.TEXTURE_MAG_FILTER, gl.NEAREST); P2(gl.TEXTURE_MIN_FILTER, gl.NEAREST); P2(gl.TEXTURE_WRAP_S, gl.CLAMP_TO_EDGE);
        for (const v of [gl.CLAMP_TO_EDGE, gl.MIRRORED_REPEAT, gl.REPEAT, gl.CLAMP_TO_EDGE]) P2(gl.TEXTURE_WRAP_T, v);
    }
    frame() { const { gl, c } = this; gl.viewport(0, 0, c.width, c.height); gl.uniform1f(this.uz, this.zoom); gl.drawArrays(gl.TRIANGLE_STRIP, 0, 4); }
    run() { this.on = true; const f = () => { if (!this.on) return; this.frame(); requestAnimationFrame(f); }; f(); }
    stop() { this.on = false; this.gl.getExtension('WEBGL_lose_context')?.loseContext(); }
    shot(q) { this.frame(); return this.c.toDataURL('image/jpeg', q); }
}
const upload = async (data, street) => { const r = await native('upload', { data, street }); if (r.ok) return r.data.id; toast('warning', null, r.error); return null; };

const Camera = {
    async take(label) { const r = await native('camera', { label }); if (!r.ok) { toast('warning', null, r.error); return null; } return new Promise(done => { this.done = done; }); },
    set(d) {
        const el = $('#camera'), back = $(S.service && '#tablet');
        if (!d) { this.view?.stop(); this.view = null; el.classList.add('hidden'); el.textContent = ''; hints(false); if (S.open) back.classList.remove('hidden'); const f = this.done; this.done = null; f?.(null); return; }
        this.cursor = false; back.classList.add('hidden'); this.d = d; el.classList.remove('hidden');
        el.innerHTML = `<div class="device"><div class="lens"><canvas width="${d.width}" height="${Math.round(d.width * 9 / 16)}"></canvas><h2>${esc(d.label)}</h2><div class="zooms">${arr(d.zooms).map(z => `<span data-z="${z}">${z}x</span>`).join('')}</div><button type="button" class="back" data-cam="stop" title="Back"><i class="fa-solid fa-arrow-left"></i></button><div class="bar"><button type="button" class="side" data-cam="mode"><i class="fa-solid fa-image"></i><span>Photo</span></button><button type="button" class="shut" data-cam="shoot" title="Take photo"></button><button type="button" class="side" data-cam="flip"><i class="fa-solid fa-camera-rotate"></i><span>Flip</span></button></div><div class="flash"></div></div></div>`;
        this.view = new GameView($('canvas', el)); this.view.run(); this.zoom(d.zoom); this.keys();
        el.onclick = e => { const k = e.target.closest('[data-cam]')?.dataset.cam; if (k === 'shoot') this.shoot(); else if (k) native('camera' + k); };
    },
    zoom(z) { if (this.view) this.view.zoom = z; $$('#camera .zooms span').forEach(s => s.classList.toggle('on', +s.dataset.z === z)); },
    keys() { mainHint(this.cursor ? [['CLICK', 'Use the buttons'], ['ALT', 'Back to aiming']] : [['LMB', 'Take photo'], ['WHEEL', 'Zoom'], ['E', 'Flip'], ['Q', 'Mode'], ['ALT', 'Mouse'], ['BACK', 'Back']], 0); },
    state(d) {
        const b = $('#camera [data-cam=mode]'); if (!b) return;
        const M = { photo: ['image', 'Photo'], flash: ['bolt', 'Flash'], night: ['moon', 'Night'] }[d.mode] || ['image', 'Photo'];
        b.innerHTML = `<i class="fa-solid fa-${M[0]}"></i><span>${M[1]}</span>`; b.classList.toggle('on', d.mode !== 'photo');
        $('#camera [data-cam=flip]').classList.toggle('on', !!d.front); this.cursor = d.cursor; this.keys();
    },
    async shoot() {
        if (!this.view || this.busy) return;
        this.busy = true; await native('cameraflash'); if (!this.view) { this.busy = false; return; } $('#camera .flash').classList.add('go'); $('#camera .bar').classList.add('busy');
        const id = await upload(this.view.shot(this.d.quality)); this.busy = false;
        $('#camera .bar')?.classList.remove('busy'); $('#camera .flash')?.classList.remove('go');
        if (id) { toast('success', null, 'Photo captured.'); const f = this.done; this.done = null; native('camerastop'); f?.(id); }
    }
};

const Feed = {
    set(d) {
        const el = $('#feed');
        if (!d) { el.classList.add('hidden'); el.textContent = ''; hints(false); if (S.open) $('#tablet').classList.remove('hidden'); return; }
        this.d = d; this.flags = {}; $('#tablet').classList.add('hidden'); el.classList.remove('hidden');
        el.innerHTML = `<div class="tags"></div><div class="cross"></div><div class="info"><div class="live"><span class="dot"></span><span class="lab" style="margin:0">Live, ${esc(d.id)}</span></div><h2>${esc(d.label)}</h2><div class="row"><span data-t></span></div></div><div class="scan hidden"></div>`;
        mainHint([['E', 'Scan plates'], ['MOUSE', 'Look'], ['WHEEL', 'Zoom'], ['F', 'Snapshot'], ['BACK', 'Exit']], 0);
    },
    tags(d) {
        const el = $('#feed .tags'); if (!el) return;
        el.innerHTML = arr(d.tags).map(t => `<div class="tag ${this.flags?.[t.plate] ? 'hit' : ''}" style="left:${t.x * 100}%;top:${t.y * 100}%"><span class="plate">${esc(t.plate)}</span><span class="num">${t.speed} ${esc(S.cfg.unit)}</span></div>`).join('');
        $('#feed [data-t]').textContent = `${d.clock}   ${d.zoom.toFixed(1)}x   ${['N', 'NE', 'E', 'SE', 'S', 'SW', 'W', 'NW'][Math.round(d.heading / 45) % 8]} ${d.heading}`;
    },
    scan(d) {
        const el = $('#feed .scan'); if (!el) return;
        if (d.error) return toast('warning', null, d.error);
        const l = arr(d); this.flags = Object.fromEntries(l.filter(v => v.flag).map(v => [v.plate, true])); el.classList.remove('hidden');
        el.innerHTML = `<header class="row"><h3 class="h3 grow">Vehicle scan</h3><span class="count">${l.length}</span></header>${l.map(v => `<div class="item"><span class="plate">${esc(v.plate)}</span><span class="grow"><b>${esc(v.model)}</b><span class="sub ${v.flag ? 'amber' : ''}">${esc(v.flag || v.ownerName || 'No owner on file')}</span></span><span class="small sec num">${v.speed}</span></div>`).join('') || '<div class="item muted">No vehicles in view.</div>'}`;
        clearTimeout(this.t); this.t = setTimeout(() => el.classList.add('hidden'), 9000);
    },
    async shot(d) {
        const c = document.createElement('canvas'); c.width = 1280; c.height = 720;
        const v = new GameView(c); v.run(); await new Promise(r => setTimeout(r, 120));
        const id = await upload(v.shot(.82), d.street); v.stop();
        if (id) toast('success', 'Snapshot saved', 'Find it under your last photos when you add a photo.');
    }
};

// pursuit and welfare cards while the MDT is closed
const Field = {
    pursuit(p) {
        const old = $(`.toast[data-chase="${p.over?.id || p.id}"]`);
        if (p.over) { dropCard(old); if (!S.open) toast('info', 'Pursuit over', [p.over.plate, p.over.outcome].filter(Boolean).join(', ')); return; }
        if (S.open) return old?.remove();
        const el = old || document.createElement('div'), t = p.seconds;
        el.innerHTML = `<span class="ic"><i class="fa-solid fa-gauge-high"></i></span><div class="tx"><div class="t">Pursuit ${esc(p.plate || '')}</div><div class="m">${esc(p.reason)}</div><div class="meta"><i class="fa-solid fa-flag teal"></i><span class="grow cut">${esc(p.leadName)}</span><span>${arr(p.units).length} units</span></div></div><div class="spd"><b class="num">${p.speed}</b><em>${p.unit === 'kmh' ? 'km/h' : 'mph'}</em><span class="num">${Math.floor(t / 60)}:${String(t % 60).padStart(2, '0')}</span></div>`;
        if (!old) { el.className = 'toast warning chasecard'; el.dataset.chase = p.id; pushCard(el); }
    },
    welfare(d) {
        dropCard($('.toast.welfare')); if (!d) return;
        const el = document.createElement('div'); el.className = 'toast warning welfare'; el.style.setProperty('--life', d.seconds * 1000 + 'ms');
        el.innerHTML = `<span class="ic"><i class="fa-solid fa-hand"></i></span><div class="tx"><div class="t">Dispatch: are you fine?</div><div class="m">No answer sends backup to your stop.</div><div class="meta"><b class="key main">${esc(d.key || 'MDT')}</b>I am fine</div></div><span class="life"></span>`;
        el.onclick = () => S.open && native('welfareok'); if (S.open) el.style.pointerEvents = 'auto'; pushCard(el, d.seconds * 1000);
    }
};
