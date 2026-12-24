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
    // on top of the siren controller, with room for the buttons that appear above it. Below it when there is no space
    place() {
        const el = $('#alpr'), r = this.rect, s = el.style;
        s.right = s.bottom = s.top = '';
        if (!r || !el.classList.contains('siren') || el.classList.contains('hidden')) return;
        const u = U(), gap = 48 * u;
        s.right = Math.max(8 * u, Math.min(innerWidth - el.offsetWidth - 8 * u, innerWidth - r.right)) + 'px';
        if (r.top - gap - el.offsetHeight > 8 * u) s.bottom = innerHeight - r.top + gap + 'px';
        else { s.bottom = 'auto'; s.top = r.bottom + 14 * u + 'px'; }
    },
    locked: false,
    draw(d) {
        const el = $('#alpr');
        if (!d) { el.classList.add('hidden'); el.textContent = ''; this.locked = false; this.shape = null; return; }
        el.classList.toggle('hidden', !!d.hidden);
        if (!el.firstChild) { el.className = d.position; el.innerHTML = `<div class="data"></div><div class="mini"><img class="mapimg" src="img/map-tactical.webp" alt=""><i class="fa-solid fa-location-arrow"></i><span class="lock"></span></div><div class="why hidden"></div>`; }
        const read = (l, r) => `<div class="read"><div><span class="lab">${l}</span><b>${r ? r.speed : '--'}</b></div><span class="plate ${r ? r.hit ? 'hit' : '' : 'none'}">${esc(r?.plate || '')}</span></div>`;
        $('.data', el).innerHTML = `<div class="sp"><div><span class="lab">Patrol</span><b class="${d.speed > d.limit ? 'over' : ''}">${d.speed}</b></div><div><span class="lab">Limit ${esc(d.unit)}</span><b>${d.limit}</b></div></div>${read('Front', d.front)}${read('Rear', d.rear)}`;
        const m = S.cfg.map || Alpr.map, size = 3600 * U(), box = $('.mini', el);
        if (m) $('.mapimg', el).style.cssText = `width:${size}px;height:${size}px;max-width:none;left:0;top:0;transform:translate(${box.clientWidth / 2 - (d.x * m.sx + m.ox) * size}px,${box.clientHeight / 2 - (m.oy - d.y * m.sy) * size}px)`;
        $('.mini i', el).style.transform = `translate(-50%,-50%) rotate(${-45 - d.heading}deg)`;
        const hit = d.front?.hit || d.rear?.hit, why = $('.why', el);
        const shape = d.hidden + '|' + !!hit; why.classList.toggle('hidden', !hit); why.textContent = hit || '';
        if (shape !== this.shape) { this.shape = shape; this.place(); }
    },
    // position maths of the shipped map, used until the MDT was opened once
    map: { sx: .02072 / 256, ox: 117.3 / 256, sy: .0206 / 256, oy: 172.8 / 256 },
    lock(on) { const l = $('#alpr .lock'); if (l) l.innerHTML = on ? chip('Locked', 'amber') : ''; }
};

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
        back.classList.add('hidden'); this.d = d; el.classList.remove('hidden');
        el.innerHTML = `<div class="device"><div class="lens"><canvas width="${d.width}" height="${Math.round(d.width * 9 / 16)}"></canvas><h2>${esc(d.label)}</h2><div class="zooms">${arr(d.zooms).map(z => `<span data-z="${z}">${z}x</span>`).join('')}</div><div class="bar"><i></i></div><div class="flash"></div></div></div>`;
        this.view = new GameView($('canvas', el)); this.view.run(); this.zoom(d.zoom); mainHint([['LMB', 'Take photo'], ['WHEEL', 'Zoom'], ['BACK', 'Back']], 0);
    },
    zoom(z) { if (this.view) this.view.zoom = z; $$('#camera .zooms span').forEach(s => s.classList.toggle('on', +s.dataset.z === z)); },
    async shoot() {
        if (!this.view || this.busy) return;
        this.busy = true; $('#camera .flash').classList.add('go'); $('#camera .bar').classList.add('busy');
        const id = await upload(this.view.shot(this.d.quality)); this.busy = false;
        $('#camera .bar')?.classList.remove('busy'); $('#camera .flash')?.classList.remove('go');
        if (id) { toast('success', null, 'Photo captured.'); const f = this.done; this.done = null; native('camerastop'); f?.(id); }
    }
};

const Feed = {
    set(d) {
        const el = $('#feed');
        if (!d) { el.classList.add('hidden'); el.textContent = ''; hints(false); if (S.open) $('#tablet').classList.remove('hidden'); return; }
        this.d = d; $('#tablet').classList.add('hidden'); el.classList.remove('hidden');
        el.innerHTML = `<div class="tags"></div><div class="cross"></div><div class="info"><div class="live"><span class="dot"></span><span class="lab" style="margin:0">Live, ${esc(d.id)}</span></div><h2>${esc(d.label)}</h2><div class="row"><span data-t></span></div></div><div class="scan hidden"></div>`;
        mainHint([['E', 'Scan plates'], ['MOUSE', 'Look'], ['WHEEL', 'Zoom'], ['F', 'Snapshot'], ['BACK', 'Exit']], 0);
    },
    tags(d) {
        const el = $('#feed .tags'); if (!el) return;
        el.innerHTML = arr(d.tags).map(t => `<div class="tag" style="left:${t.x * 100}%;top:${t.y * 100}%"><span>${esc(t.plate)}</span><span class="sec">${t.speed} ${esc(S.cfg.unit)}</span></div>`).join('');
        $('#feed [data-t]').textContent = `${d.clock}   ${d.zoom.toFixed(1)}x   ${['N', 'NE', 'E', 'SE', 'S', 'SW', 'W', 'NW'][Math.round(d.heading / 45) % 8]} ${d.heading}`;
    },
    scan(d) {
        const el = $('#feed .scan'); if (!el) return;
        if (d.error) return toast('warning', null, d.error);
        const l = arr(d); el.classList.remove('hidden');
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
