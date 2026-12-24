// Preview in a normal browser. In game this file is never loaded. Keys: Q J ALT R E 1-6 arrows K O. Add ?flat, ?setup or ?settings to the address.
window.Mock = {
    prefs: { hornInterrupt: true, parkKill: true, remember: false, autoCycle: false, autoCycleTime: 7, hornTap: true, intersection: false, antiClash: true, signalCancel: true, clicks: 'soft', volume: .5, reminder: true, hud: true, scale: 1.5, opacity: 1, compact: false, pos: { x: .72, y: .7 } },
    st: { l: 2, s: 'wail', a: false, h: false, t: 1, d: true, al: false, ar: false, i: 2, r: false, p: false, locked: false, pa: false },
    tones: [['wail', 'Wail', 'WAIL'], ['yelp', 'Yelp', 'YELP'], ['priority', 'Priority', 'PRTY'], ['wail2', 'Wail 2', 'WL 2'], ['yelp2', 'Yelp 2', 'YP 2'], ['power', 'Power call', 'PWR']].map(([id, label, short]) => ({ id, label, short })),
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
    frames: {"real":{"led":"#ff2015","parts":{"aux":{"x":79.48,"y":39.13,"w":14.7,"led":{"x":86.78,"y":34.78},"h":20.9},"siren":{"x":31.65,"y":39.13,"w":14.8,"led":{"x":38.8,"y":34.78},"h":20.9},"takedown":{"x":31.65,"y":69.57,"w":14.8,"led":{"x":39.0,"y":65.22},"h":21.18},"horn":{"x":47.78,"y":39.13,"w":14.55,"led":{"x":54.67,"y":34.78},"h":20.9},"advisorL":{"x":47.78,"y":69.57,"w":14.55,"led":{"x":54.82,"y":65.22},"h":21.18},"screen":{"x":32.9,"y":11.8,"h":13.7,"w":60.1},"leds":[{"x":13.12,"y":41.94},{"x":19.04,"y":41.94},{"x":24.86,"y":41.94}],"switch":{"x":5.92,"y":52.73,"h":29.45,"w":21.85},"lock":{"x":79.48,"y":69.57,"w":14.7,"led":{"x":86.88,"y":65.22},"h":21.18},"advisorR":{"x":63.6,"y":69.57,"w":14.75,"led":{"x":70.9,"y":65.22},"h":21.18},"manual":{"x":63.6,"y":39.13,"w":14.75,"led":{"x":70.7,"y":34.78},"h":20.9}},"night":"sentry-night.webp","drawn":false,"lever":{"step":23.83,"image":"lever.webp","width":28.5},"ratio":2.747,"image":"sentry.webp","width":560},"flat":{"parts":{"display":{"x":3.0,"y":9,"h":48,"w":30.0},"aux":{"x":45.3,"y":65,"h":26,"w":9.0},"siren":{"x":35.5,"y":65,"h":26,"w":9.0},"takedown":{"x":76.5,"y":9,"h":22,"w":6.6},"advisor":{"x":76.5,"y":65,"h":26,"w":21.0},"manual":{"x":55.1,"y":65,"h":26,"w":9.0},"tones":{"x":35.5,"y":9,"h":48,"w":38.5},"lock":{"x":90.9,"y":35,"h":22,"w":6.6},"horn":{"x":64.9,"y":65,"h":26,"w":9.0},"stage":{"x":3.0,"y":65,"h":26,"w":30.0},"spotlight":{"x":76.5,"y":35,"h":22,"w":6.6},"alleyR":{"x":90.9,"y":9,"h":22,"w":6.6},"alleyL":{"x":83.7,"y":9,"h":22,"w":6.6},"rumbler":{"x":83.7,"y":35,"h":22,"w":6.6}},"glow":false,"ratio":3.1,"image":false,"width":560}},
    start() {
        const q = new URLSearchParams(location.search), style = q.has('flat') ? 'flat' : 'real';
        document.body.classList.add('preview');
        On.show({ style, frame: this.frames[style], accent: '#08afa2', unit: 'mph', prefs: this.prefs, locked: {}, tones: this.tones, advisor: true, rumbler: true, state: {} });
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
