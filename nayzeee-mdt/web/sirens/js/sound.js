// Button sounds, made in code: no sound files to load.
const Sound = {
    kinds: { soft: [1500, .022, .5], heavy: [520, .05, 1], digital: [0, 0, 0], classic: [2600, .014, .8] },
    ctx: null,
    hit(freq, len, vol, at = 0) {                      // a short filtered noise burst: the sound of a real switch
        const c = this.ctx, n = Math.floor(c.sampleRate * len), b = c.createBuffer(1, n, c.sampleRate), d = b.getChannelData(0);
        for (let i = 0; i < n; i++) d[i] = (Math.random() * 2 - 1) * Math.pow(1 - i / n, 3);
        const s = c.createBufferSource(), f = c.createBiquadFilter(), g = c.createGain();
        s.buffer = b; f.type = 'bandpass'; f.frequency.value = freq; f.Q.value = 1.1; g.gain.value = vol;
        s.connect(f).connect(g).connect(c.destination); s.start(c.currentTime + at);
    },
    beep(freq, len, vol, at = 0) {
        const c = this.ctx, o = c.createOscillator(), g = c.createGain(), t = c.currentTime + at;
        o.type = 'square'; o.frequency.value = freq; g.gain.setValueAtTime(vol, t); g.gain.exponentialRampToValueAtTime(.0001, t + len);
        o.connect(g).connect(c.destination); o.start(t); o.stop(t + len);
    },
    // the lever: a click at every stop, a harder one at the end
    slide(steps, time, up) {
        const p = App.prefs, v = (p.volume ?? .5) * .8;
        if (p.clicks === 'off' || v <= 0) return;
        try { this.ctx = this.ctx || new AudioContext(); this.ctx.resume(); } catch { return; }
        this.hit(3200, time / 1000 * .8, v * .10);
        for (let i = 1; i <= steps; i++) { const at = time / 1000 * i / steps * .85, end = i === steps; this.hit(up ? 1150 : 900, .024, v * (end ? 1 : .55), at); this.hit(330, .045, v * (end ? .95 : .4), at + .006); }
    },
    play(kind) {
        if (Panel.real && (kind === 'on' || kind === 'off')) return;          // the lever makes its own sound
        const p = App.prefs, scheme = p.clicks || 'soft', v = (p.volume ?? .5) * .8;
        if (scheme === 'off' || v <= 0) return;
        try { this.ctx = this.ctx || new AudioContext(); this.ctx.resume(); } catch { return; }
        if (kind === 'deny') { this.beep(210, .09, v * .1); this.beep(170, .12, v * .1, .1); return; }
        if (kind === 'remind') { this.beep(1250, .07, v * .06); this.beep(1250, .07, v * .06, .14); return; }
        if (kind === 'lock') { this.hit(900, .05, v); this.hit(420, .06, v, .07); return; }
        if (kind === 'tick' || kind === 'tock') { this.hit(kind === 'tick' ? 1900 : 1300, .02, v * .7); return; }
        const up = { on: 1.25, up: 1.12, down: .85, off: .7 }[kind] || 1;
        if (scheme === 'digital') { this.beep(900 * up, .05, v * .09); if (kind === 'on') this.beep(1350, .06, v * .09, .06); return; }
        const [f, l, g] = this.kinds[scheme] || this.kinds.soft;
        this.hit(f * up, l, v * g); this.hit(f * up * .45, l * 1.5, v * g * .6, .012);
        if (kind === 'on' || kind === 'off') this.hit(f * .6 * up, l * 1.4, v * g * .8, .055);
    }
};
