// runs in a frame inside the MDT page
const GAME = (() => { try { return !!(window.invokeNative || (parent !== window && parent.invokeNative)); } catch { return false; } })();
const App = {
    prefs: {}, locked: {}, mouse: false, win: document.getElementById('win'),
    esc: v => String(v ?? '').replace(/[&<>"']/g, c => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c])),
    async post(name, data) {
        if (!GAME) return window.Mock?.post(name, data);
        try { return await (await fetch('https://nayzeee-mdt/nzs_' + name, { method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify(data ?? {}) })).json(); } catch { return null; }
    },
    window(title, body, foot, wide) {
        const w = this.win; w.className = wide ? 'wide' : '';
        w.innerHTML = `<div class="card"><header><span class="sq"></span><h2>${this.esc(title)}</h2><button class="close-btn">Close</button></header><div class="mid">${body}</div><footer>${foot || ''}</footer></div>`;
        w.querySelector('.close-btn').onclick = e => { e.stopPropagation(); this.close(); };
    },
    shut() { this.win.classList.add('hidden'); this.win.textContent = ''; this.win.onclick = this.win.onchange = this.win.oninput = null; },
    close() { this.shut(); this.post('close'); },
    accent(hex) {
        const m = /^#?([0-9a-f]{2})([0-9a-f]{2})([0-9a-f]{2})$/i.exec(hex || ''); if (!m) return;
        const c = m.slice(1).map(x => parseInt(x, 16)), r = document.documentElement.style;
        r.setProperty('--a', c.join(' ')); r.setProperty('--al', c.map(x => Math.round(x + (255 - x) * .3)).join(' '));
    },
    toast(kind, message, ms = 4500) {
        if (GAME && parent.toast) return parent.toast(kind, null, message);        // one stack for every notification
        const el = document.createElement('div'); el.className = 'toast ' + kind; el.style.setProperty('--life', ms + 'ms');
        el.innerHTML = `<span class="ic"><i class="fa-solid fa-${{ success: 'check', warning: 'exclamation', error: 'xmark' }[kind] || 'info'}"></i></span><div class="m">${this.esc(message)}</div><span class="life"></span>`;
        document.getElementById('stack').appendChild(el);
        setTimeout(() => { el.classList.add('out'); setTimeout(() => el.remove(), 220); }, ms);
    }
};
const On = {
    show(d) { App.prefs = d.prefs; App.locked = Array.isArray(d.locked) ? {} : d.locked; App.accent(d.accent); Panel.show(d); },
    hide() { Panel.hide(); App.shut(); },
    state: d => Panel.state(d), speed: d => Panel.d && Panel.speed(d), click: k => Sound.play(k),
    mouse(on) { Panel.mouse(on); if (!on) App.shut(); },
    setup(d) { App.accent(d.accent); Setup.show(d); },
    grid: () => Panel.el.classList.toggle('showgrid'), toast: d => App.toast(d.kind, d.message)
};
addEventListener('message', e => { const m = e.data; if (m && On[m.type]) On[m.type](m.data); });
addEventListener('keydown', e => { if (e.key === 'Escape' || e.key === 'Backspace' && !/INPUT|SELECT/.test(e.target.tagName)) { if (App.win.classList.contains('hidden') || !App.mouse) App.close(); else App.shut(); } });
Panel.wire();
if (!GAME) { const s = document.createElement('script'); s.src = 'js/mock.js'; document.body.appendChild(s); }
