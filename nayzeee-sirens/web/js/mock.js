// Preview in a normal browser. In game this file is never loaded. Keys: Q J ALT R E 1-6 arrows K O. Add ?flat, ?setup or ?settings to the address.
window.Mock = {
    prefs: { hornInterrupt: true, parkKill: true, remember: false, autoCycle: false, autoCycleTime: 7, hornTap: true, intersection: false, antiClash: true, signalCancel: true, clicks: 'soft', volume: .5, reminder: true, hud: true, scale: 1.5, opacity: 1, compact: false, pos: { x: .72, y: .7 } },
    st: { l: 2, s: 'wail', a: false, h: false, t: 1, d: true, al: false, ar: false, i: 2, r: false, p: false, locked: false, pa: false },
    tones: [['wail', 'Wail', 'WAIL'], ['yelp', 'Yelp', 'YELP'], ['priority', 'Priority', 'PRTY'], ['wail2', 'Wail 2', 'WL 2'], ['yelp2', 'Yelp 2', 'YP 2'], ['power', 'Power call', 'PWR']].map(([id, label, short]) => ({ id, label, short })),
    parts: { display: [3, 9, 30, 48], stage: [3, 65, 30, 26], tones: [35.5, 9, 38.5, 48], siren: [35.5, 65, 9, 26], aux: [45.3, 65, 9, 26], manual: [55.1, 65, 9, 26], horn: [64.9, 65, 9, 26], takedown: [76.5, 9, 6.6, 22], alleyL: [83.7, 9, 6.6, 22], alleyR: [90.9, 9, 6.6, 22], spotlight: [76.5, 35, 6.6, 22], rumbler: [83.7, 35, 6.6, 22], lock: [90.9, 35, 6.6, 22], advisor: [76.5, 65, 21, 26] },
    push(c) { const s = this.st, t = this.tones.find(x => x.id === s.s); s.horn = s.h === 'horn'; s.manual = s.h === 'yelp'; s.label = s.h ? (s.horn ? 'Air horn' : 'Yelp') : t?.label || (s.a ? 'Power call' : null); if (c) On.click(c); On.state({ ...s }); },
    post(name, d) {
        const s = this.st;
        if (name === 'close') { On.mouse(false); setTimeout(() => On.mouse(true), 400); return true; }
        if (name !== 'act') return true;
        const n = d.name, a = d.arg;
        if (s.locked && n !== 'lock') return On.click('deny');
        if (n === 'stage') { s.l = a ?? s.l % 3 + 1; if (!s.l) s.s = s.a = false; } else if (n === 'lights') { s.l = s.l ? 0 : 2; if (!s.l) s.s = s.a = false; }
        else if (n === 'siren') { if (!s.l) return On.click('deny'); s.s = s.s ? false : 'wail'; } else if (n === 'tone') { if (!s.l) return On.click('deny'); const t = this.tones[a - 1]?.id; s.s = s.s === t ? false : t; }
        else if (n === 'aux') { if (!s.l) return On.click('deny'); s.a = s.a ? false : 'power'; } else if (n === 'horn') s.h = a ? 'horn' : false; else if (n === 'manual') { if (a && s.s) { const i = this.tones.findIndex(t => t.id === s.s); s.s = this.tones[(i + 1) % this.tones.length].id; } else s.h = a ? 'yelp' : false; }
        else if (n === 'advisor') s.t = s.t === a ? 0 : a; else if (n === 'signal') s.i = s.i === a ? 0 : a; else { const k = { takedown: 'd', alleyL: 'al', alleyR: 'ar', spotlight: 'p', rumbler: 'r', lock: 'locked' }[n]; s[k] = !s[k]; }
        this.push(n === 'horn' ? null : n === 'stage' || n === 'lights' ? 'on' : 'up');
    },
    real: { screen: [31.6, 11.2, 62.3, 15.6], stageLed: [5, 38.5, 22, 9], switch: [5.4, 54, 21.2, 28.4], siren: [31.2, 34, 14.6, 27], horn: [47.4, 34, 14.6, 27], manual: [63.6, 34, 14.6, 27], aux: [79.8, 34, 14.6, 27], takedown: [31.2, 64, 14.6, 27], advisorL: [47.4, 64, 14.6, 27], advisorR: [63.6, 64, 14.6, 27], lock: [79.8, 64, 14.6, 27] },
    start() {
        const q = new URLSearchParams(location.search), parts = {}, real = !q.has('flat'), src = real ? this.real : this.parts; for (const k in src) { const [x, y, w, h] = src[k]; parts[k] = { x, y, w, h }; }
        document.body.classList.add('preview');
        On.show({ style: real ? 'real' : 'flat', frame: real ? { image: 'sentry.webp', ratio: 2.703, width: 520, led: '#ff2b1f', parts } : { image: false, ratio: 3.1, width: 560, parts }, accent: '#08afa2', unit: 'mph', prefs: this.prefs, locked: {}, tones: this.tones, advisor: true, rumbler: true, state: {} });
        this.push(); On.speed({ v: 64, night: q.has('night') }); On.mouse(!q.has('hud'));
        if (q.has('settings')) Settings.show();
        if (q.has('setup')) On.setup({ model: 'police3', name: 'Police Cruiser', saved: true, accent: '#08afa2', extras: [1, 2, 3, 4, 5, 7, 8, 9, 11].map(id => ({ id, on: id < 4 })), tones: [...this.tones, { id: 'horn', label: 'Air horn', short: 'HORN' }, { id: 'wail3', label: 'Wail 3' }, { id: 'yelp3', label: 'Yelp 3' }, { id: 'firehorn', label: 'Fire horn' }], setup: { tones: ['wail', 'yelp', 'priority', 'wail2'], horn: 'horn', manual: 'yelp', aux: 'power', fast: 'yelp', stages: { 1: { on: [1] }, 2: { on: [1, 2] }, 3: { on: [1, 2, 3] } }, advisor: { left: [7], center: [8], right: [9] }, takedown: [11] } });
        setInterval(() => On.speed({ v: 58 + Math.floor(Math.random() * 9), night: q.has('night') }), 900);
        const map = { q: ['lights'], j: ['stage'], Alt: ['siren'], k: ['takedown'], ArrowUp: ['aux'], ArrowLeft: ['advisor', 1], ArrowRight: ['advisor', 2], ArrowDown: ['advisor', 3] };
        addEventListener('keydown', e => { if (e.repeat) return; if (map[e.key]) { e.preventDefault(); this.post('act', { name: map[e.key][0], arg: map[e.key][1] }); } else if (+e.key) this.post('act', { name: 'tone', arg: +e.key }); else if (e.key === 'e' || e.key === 'r') this.post('act', { name: e.key === 'e' ? 'horn' : 'manual', arg: true }); });
        addEventListener('keyup', e => { if (e.key === 'e' || e.key === 'r') this.post('act', { name: e.key === 'e' ? 'horn' : 'manual', arg: false }); });
    }
};
Mock.start();
