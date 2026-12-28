// Start: in game, in the browser with a code, or as a preview with sample data.
const Remote = {
    timer: null, seq: 0,
    login(msg) {
        const el = $('#login');
        el.classList.remove('hidden');
        el.innerHTML = `<form><h1><span class="sq"></span>Mobile data terminal</h1><p>In the city, open your MDT, go to Settings and get a browser code.</p><input class="in" placeholder="XXXX-XXXX" maxlength="9" autocomplete="off" autofocus>${msg ? `<p class="err">${esc(msg)}</p>` : ''}<button class="btn primary">Sign in</button></form>`;
        $('form', el).onsubmit = async e => {
            e.preventDefault();
            const r = await post('login', { code: $('.in', el).value }).catch(() => ({ error: 'No connection to the server.' }));
            if (!r.ok) return this.login(r.error);
            token = r.token; try { sessionStorage.setItem('mdt', token); } catch { }
            this.start();
        };
    },
    async start() {
        const d = await api('boot', {}, true);
        if (!d) return this.login();
        $('#login').classList.add('hidden');
        openUI({ ...d, mode: 'tablet' });
        this.seq = 0; clearInterval(this.timer);
        let first = true, busy = false;
        const poll = async () => {
            if (busy) return;
            busy = true;
            try {
                const res = await fetch('events?since=' + this.seq, { headers: { Authorization: 'Bearer ' + token } });
                if (res.status === 401) return this.signOut('You left the city or were signed out.');
                const r = await res.json();
                this.seq = r.seq;
                if (!first) arr(r.events).forEach(([, ev, p]) => live(ev, p));
                first = false;
            } catch { } finally { busy = false; }
        };
        poll(); this.timer = setInterval(poll, 2500);
    },
    signOut(msg) {
        clearInterval(this.timer);
        if (token) post('logout', {}, { Authorization: 'Bearer ' + token }).catch(() => { });
        token = null; try { sessionStorage.removeItem('mdt'); } catch { }
        closeUI(); this.login(msg);
    }
};

function accent(hex) {
    const m = /^#?([0-9a-f]{2})([0-9a-f]{2})([0-9a-f]{2})$/i.exec(hex || '');
    if (!m) return;
    const c = m.slice(1).map(x => parseInt(x, 16)), up = c.map(x => Math.round(x + (255 - x) * .28));
    document.documentElement.style.setProperty('--a', c.join(' '));
    document.documentElement.style.setProperty('--al', up.join(' '));       // lighter shade: text and the top of raised buttons
}

function openUI(d) {
    S.me = d.me; S.perms = d.perms; S.cfg = d.cfg; S.service = d.service; S.dept = d.dept; S.vehicle = d.vehicle; S.open = true; document.body.classList.add('busy');
    S.calls = []; S.units = [];
    GMap.style = Prefs.get('map', S.cfg.map.default);
    accent(S.cfg.accent);
    if (d.mode === 'cad') Cad.show(); else Shell.show();
}
function closeUI() {
    if (!S.open) return;
    S.open = false; document.body.classList.remove('busy');
    $$('.veil, .viewer').forEach(v => v.close ? v.close() : v.remove());
    if (!$('#cad').classList.contains('hidden')) Cad.hide(); else Shell.hide();
}

// live updates keep S.calls / S.units right, then every open window gets the event
function live(event, p) {
    if (event === 'call:new') S.calls.unshift(p);
    else if (event === 'call') { const i = S.calls.findIndex(c => c.id === p.id); if (i >= 0) S.calls[i] = p; }
    else if (event === 'call:close') { S.calls = S.calls.filter(c => c.id !== p.id); if (S.me.call === p.id) { S.me.call = null; S.me.status = 'available'; } }
    else if (event === 'pos') p.forEach(u => { const o = S.units.find(x => x.id === u.id); o ? Object.assign(o, u) : S.units.push(u); });
    else if (event === 'units') return refreshUnits();
    if (Env.remote && event === 'call:new') toast('info', p.title, p.street || p.message);
    if (Env.remote && event === 'alpr:hit') toast('warning', 'ALPR hit ' + p.plate, p.reason);
    if (Env.remote && event === 'toast') toast(p.kind, p.title, p.message);
    spread(event, p);
}
function spread(event, p) { if (!$('#cad').classList.contains('hidden')) Cad.live(event, p); else { Shell.live(event, p); if (/^call/.test(event)) Shell.me(); } }
let unitTimer;
function refreshUnits() {
    clearTimeout(unitTimer);
    unitTimer = setTimeout(async () => {
        if (!S.open || !can('dispatch.view')) return;
        const l = await api('dispatch:units', {}, true);
        if (!l) return;
        S.units = arr(l);
        const me = S.units.find(u => u.id === S.me.id);
        if (me) { S.me.status = me.status; S.me.call = me.call; Shell.me(); Cad.me(); }
        spread('units');
    }, 200);
}

const Msg = {
    open: openUI, close: closeUI,
    live: d => S.open && live(d.event, d.payload),
    toast: d => toast(d.kind, d.title, d.message),
    status: d => { S.me.status = d.status; S.me.call = d.call?.id || null; if (S.open) { Shell.me(); Cad.me(); } },
    duty: d => { if (S.open) { S.me.onDuty = !!d; Shell.me(); } },
    chatping: m => toast('info', m.author, m.kind === 'photo' ? 'Sent a photo' : m.kind === 'location' ? 'Shared a location' : m.body),
    hints: d => hints(d),
    alert: d => Alerts.show(d), alertdone: id => Alerts.done(id),
    alpr: d => Alpr.draw(d), alprlock: d => Alpr.lock(d), alpredit: d => Alpr.edit(d),
    feed: d => Feed.set(d), feedtags: d => Feed.tags(d), feedscan: d => Feed.scan(d), feedshot: d => Feed.shot(d),
    pursuit: d => Field.pursuit(d), welfare: d => Field.welfare(d),
    camera: d => Camera.set(d), camerazoom: d => Camera.zoom(d), camerastate: d => Camera.state(d), shutter: () => Camera.shoot()
};
// The siren panel lives in its own frame. It lets the mouse through unless the player is using it.
const SirenUI = {
    el: null, ready: false, queue: [],
    start() {
        const f = this.el = document.createElement('iframe');
        f.id = 'sirens'; f.src = 'sirens/index.html'; f.title = 'Siren controller';
        f.onload = () => { this.ready = true; this.queue.forEach(m => this.send(m)); this.queue = []; };
        document.body.prepend(f);
    },
    send(m) {
        if (!this.el) this.start();
        if (!this.ready) return this.queue.push(m);
        if (m.type === 'mouse' || m.type === 'setup') { const on = m.type === 'setup' || !!m.data; this.el.classList.toggle('use', on); on ? this.el.contentWindow.focus() : window.focus(); }
        this.el.contentWindow.postMessage({ type: m.type, data: m.data }, '*');
    }
};
addEventListener('message', e => { const m = e.data; if (m && m.nzs) return SirenUI.send(m); if (m && Msg[m.type]) Msg[m.type](m.data); });

addEventListener('wheel', e => { const s = e.target.closest?.('.strip'); if (s && !e.deltaX) s.scrollLeft += e.deltaY; }, { passive: true });

addEventListener('keydown', e => {
    if (!S.open) return;
    if (Camera.cursor && (e.key === 'Alt' || e.key === 'Escape')) { e.preventDefault(); return native('cameraaim'); }
    if (Palette.el) { if (e.key === 'Escape') { e.preventDefault(); Palette.close(); } return; }
    const typing = document.activeElement?.matches?.('input, textarea, select');
    if (((e.ctrlKey && e.key.toLowerCase() === 'k') || (e.key === '/' && !typing)) && !$('.veil')) { e.preventDefault(); return Palette.open(); }
    if (e.key === 'Escape') {
        if (City.w?.s.placing) { City.w.s.placing = null; City.w.s.map.ghost = null; return City.w.s.map.draw(); }
        const v = $$('.viewer').pop() || $$('.veil').pop();
        if (v) return v.close ? v.close() : v.remove();
        if (document.activeElement?.matches?.('input, textarea')) return document.activeElement.blur();
        if (!Env.remote) native('close');
    }
    if (!$('#cad').classList.contains('hidden')) Cad.key(e);
});

(async () => {
    if (Env.game) return;
    if (location.protocol !== 'file:') try { const r = await fetch('ping'); Env.remote = (await r.json()).mdt === true; } catch { }
    if (Env.remote) { document.body.classList.add('remote'); return token ? Remote.start() : Remote.login(); }
    Env.preview = true;
    document.body.classList.add('preview');
    const s = document.createElement('script');
    s.src = 'js/mock.js'; s.onload = () => Mock.start();
    document.body.appendChild(s);
})();
