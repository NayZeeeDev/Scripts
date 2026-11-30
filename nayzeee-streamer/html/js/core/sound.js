/*
 * core/sound.js — UI sounds synthesized with WebAudio (no audio files).
 *
 *   play('notify')   setVolume(0.6)   setEnabled(false)   SOUNDS → ['click', 'notify', ...]
 *
 * Sounds: click, notify, follow, sub (arpeggio), sparks (shimmer), raid, redeem, poll, live (riser), error.
 * The AudioContext is created on first use. Each sound is short, soft and distinct; a light synthetic room adds air.
 */

export const SOUNDS = ['click', 'notify', 'follow', 'sub', 'sparks', 'raid', 'redeem', 'poll', 'live', 'error'];

let ctx = null;
let master = null;
let room = null;
let volume = 0.6;
let enabled = true;
const lastPlayed = {};

function audio() {
  if (!ctx) {
    const C = window.AudioContext || window.webkitAudioContext;
    if (!C) return null;
    try { ctx = new C(); } catch (e) { return null; }
    master = ctx.createGain();
    master.gain.value = volume;
    const comp = ctx.createDynamicsCompressor();
    comp.threshold.value = -16; comp.knee.value = 12; comp.ratio.value = 3; comp.attack.value = 0.003; comp.release.value = 0.2;
    master.connect(comp);
    comp.connect(ctx.destination);
    room = makeRoom();
  }
  if (ctx.state === 'suspended') ctx.resume().catch(() => {});
  return ctx;
}

function makeRoom() {
  const conv = ctx.createConvolver();
  const len = Math.floor(ctx.sampleRate * 1.4);
  const buf = ctx.createBuffer(2, len, ctx.sampleRate);
  for (let ch = 0; ch < 2; ch++) {
    const d = buf.getChannelData(ch);
    for (let i = 0; i < len; i++) d[i] = (Math.random() * 2 - 1) * Math.pow(1 - i / len, 3.4);
  }
  conv.buffer = buf;
  const g = ctx.createGain();
  g.gain.value = 0.2;
  conv.connect(g);
  g.connect(master);
  return conv;
}

/**
 * One enveloped oscillator.
 * o: { type, f, f2 (glide target), at (start offset s), dur, gain, attack, filter (lowpass Hz), filter2, q, send (0..1 reverb), detune }
 */
function tone(o) {
  const t0 = ctx.currentTime + (o.at || 0);
  const dur = o.dur || 0.2;
  const osc = ctx.createOscillator();
  osc.type = o.type || 'sine';
  osc.frequency.setValueAtTime(o.f, t0);
  if (o.f2) osc.frequency.exponentialRampToValueAtTime(o.f2, t0 + (o.glide || dur));
  if (o.detune) osc.detune.value = o.detune;
  const g = ctx.createGain();
  const peak = o.gain == null ? 0.15 : o.gain;
  const att = o.attack == null ? 0.005 : o.attack;
  g.gain.setValueAtTime(0.0001, t0);
  g.gain.exponentialRampToValueAtTime(peak, t0 + att);
  g.gain.exponentialRampToValueAtTime(0.0001, t0 + dur);
  let node = osc;
  if (o.filter) {
    const lp = ctx.createBiquadFilter();
    lp.type = o.filterType || 'lowpass';
    lp.frequency.setValueAtTime(o.filter, t0);
    if (o.filter2) lp.frequency.exponentialRampToValueAtTime(o.filter2, t0 + dur * 0.8);
    lp.Q.value = o.q || 0.7;
    node.connect(lp);
    node = lp;
  }
  node.connect(g);
  g.connect(master);
  if (o.send) {
    const s = ctx.createGain();
    s.gain.value = o.send;
    g.connect(s);
    s.connect(room);
  }
  osc.start(t0);
  osc.stop(t0 + dur + 0.05);
}

/** Filtered noise burst. o: { at, dur, gain, type ('bandpass'|'highpass'|'lowpass'), f, f2, q, attack, send } */
function noise(o) {
  const t0 = ctx.currentTime + (o.at || 0);
  const dur = o.dur || 0.1;
  const len = Math.max(1, Math.floor(ctx.sampleRate * (dur + 0.05)));
  const buf = ctx.createBuffer(1, len, ctx.sampleRate);
  const d = buf.getChannelData(0);
  for (let i = 0; i < len; i++) d[i] = Math.random() * 2 - 1;
  const src = ctx.createBufferSource();
  src.buffer = buf;
  const f = ctx.createBiquadFilter();
  f.type = o.type || 'bandpass';
  f.frequency.setValueAtTime(o.f || 2000, t0);
  if (o.f2) f.frequency.exponentialRampToValueAtTime(o.f2, t0 + dur);
  f.Q.value = o.q || 1;
  const g = ctx.createGain();
  const peak = o.gain == null ? 0.1 : o.gain;
  const att = o.attack == null ? 0.003 : o.attack;
  g.gain.setValueAtTime(0.0001, t0);
  g.gain.exponentialRampToValueAtTime(peak, t0 + att);
  g.gain.exponentialRampToValueAtTime(0.0001, t0 + dur);
  src.connect(f); f.connect(g); g.connect(master);
  if (o.send) { const s = ctx.createGain(); s.gain.value = o.send; g.connect(s); s.connect(room); }
  src.start(t0);
  src.stop(t0 + dur + 0.05);
}

const N = { C5: 523.25, D5: 587.33, E5: 659.25, G5: 783.99, A5: 880, B5: 987.77, C6: 1046.5, D6: 1174.66, E6: 1318.51, G6: 1567.98, A4: 440, G3: 196, D4: 293.66, G4: 392, B4: 493.88 };

const RECIPES = {
  click() {
    tone({ type: 'sine', f: 2100, f2: 1400, dur: 0.045, gain: 0.07, attack: 0.002 });
    noise({ type: 'highpass', f: 5000, dur: 0.018, gain: 0.025 });
  },
  notify() {
    tone({ type: 'sine', f: N.A5, dur: 0.22, gain: 0.13, send: 0.25 });
    tone({ type: 'triangle', f: N.A5 * 2, dur: 0.12, gain: 0.025 });
    tone({ type: 'sine', f: N.E6, at: 0.09, dur: 0.42, gain: 0.12, send: 0.35 });
    tone({ type: 'triangle', f: N.E6 * 2, at: 0.09, dur: 0.18, gain: 0.018 });
  },
  follow() {
    tone({ type: 'triangle', f: N.G5, dur: 0.16, gain: 0.11, filter: 4200, send: 0.2 });
    tone({ type: 'triangle', f: N.C6, at: 0.075, dur: 0.2, gain: 0.11, filter: 4200, send: 0.25 });
    tone({ type: 'sine', f: N.G6, at: 0.15, dur: 0.38, gain: 0.07, send: 0.4 });
  },
  sub() {
    const notes = [N.C5, N.E5, N.G5, N.C6, N.E6, N.G6];
    notes.forEach((f, i) => {
      tone({ type: 'triangle', f, at: i * 0.065, dur: 0.5 - i * 0.03, gain: 0.09, filter: 5200, send: 0.3 });
      tone({ type: 'sine', f: f * 2, at: i * 0.065, dur: 0.22, gain: 0.02 });
    });
    [N.C6, N.E6, N.G6].forEach((f) => tone({ type: 'sine', f, at: 0.42, dur: 0.9, gain: 0.04, attack: 0.04, send: 0.5 }));
  },
  sparks() {
    tone({ type: 'sine', f: 1200, f2: 2600, dur: 0.32, gain: 0.05, attack: 0.02, send: 0.4 });
    for (let i = 0; i < 16; i++) {
      tone({ type: 'sine', f: 2200 + Math.random() * 4800, at: 0.02 + Math.random() * 0.5, dur: 0.14 + Math.random() * 0.2, gain: 0.022 + Math.random() * 0.02, attack: 0.004, send: 0.6 });
    }
    noise({ type: 'highpass', f: 7000, at: 0.02, dur: 0.5, gain: 0.012, attack: 0.08, send: 0.4 });
  },
  raid() {
    tone({ type: 'sine', f: 150, f2: 42, dur: 0.32, gain: 0.32, attack: 0.003 });
    noise({ type: 'lowpass', f: 900, dur: 0.12, gain: 0.08 });
    [N.G3, N.D4, N.G4].forEach((f, i) => {
      tone({ type: 'sawtooth', f, at: 0.06, dur: 1.0, gain: 0.05, attack: 0.06, filter: 380, filter2: 2600, q: 2, detune: (i - 1) * 6, send: 0.25 });
      tone({ type: 'sawtooth', f: f * 1.5, at: 0.5, dur: 0.7, gain: 0.03, attack: 0.04, filter: 1400, filter2: 600, send: 0.3 });
    });
  },
  redeem() {
    tone({ type: 'square', f: N.B5, dur: 0.09, gain: 0.05, filter: 4200 });
    tone({ type: 'square', f: N.E6, at: 0.075, dur: 0.38, gain: 0.05, filter: 5200, filter2: 2400, send: 0.3 });
    tone({ type: 'sine', f: N.E6 * 2, at: 0.075, dur: 0.25, gain: 0.025, send: 0.3 });
  },
  poll() {
    tone({ type: 'sine', f: 1250, f2: 860, dur: 0.07, gain: 0.16, attack: 0.002 });
    tone({ type: 'triangle', f: 620, dur: 0.06, gain: 0.05, attack: 0.002 });
    tone({ type: 'sine', f: 1500, f2: 1040, at: 0.11, dur: 0.08, gain: 0.14, attack: 0.002, send: 0.15 });
    tone({ type: 'triangle', f: 760, at: 0.11, dur: 0.07, gain: 0.045, attack: 0.002 });
  },
  live() {
    noise({ type: 'bandpass', f: 280, f2: 3600, dur: 1.05, gain: 0.07, attack: 0.9, q: 1.4 });
    tone({ type: 'sawtooth', f: 110, f2: 440, glide: 1.0, dur: 1.05, gain: 0.04, attack: 0.9, filter: 300, filter2: 2400 });
    tone({ type: 'sine', f: 150, f2: 45, at: 1.0, dur: 0.35, gain: 0.3, attack: 0.003 });
    [N.C5, N.E5, N.G5, N.B5, N.E6].forEach((f, i) => {
      tone({ type: i % 2 ? 'sine' : 'triangle', f, at: 1.0 + i * 0.012, dur: 1.1, gain: 0.05, attack: 0.008, filter: 6000, send: 0.45 });
    });
  },
  error() {
    tone({ type: 'square', f: 233, dur: 0.12, gain: 0.05, filter: 900 });
    tone({ type: 'square', f: 185, at: 0.11, dur: 0.22, gain: 0.05, filter: 800, filter2: 400 });
    tone({ type: 'sine', f: 93, at: 0.11, dur: 0.22, gain: 0.08 });
  },
};

/** Play a named sound. Rapid repeats of the same sound within 60 ms are dropped. */
export function play(name) {
  if (!enabled || volume <= 0) return;
  const recipe = RECIPES[name];
  if (!recipe) return;
  const now = Date.now();
  if (lastPlayed[name] && now - lastPlayed[name] < 60) return;
  lastPlayed[name] = now;
  if (!audio()) return;
  try { recipe(); } catch (err) { /* audio graph unavailable */ }
}

export function setVolume(v) {
  volume = Math.min(1, Math.max(0, Number(v) || 0));
  if (master && ctx) master.gain.setTargetAtTime(volume, ctx.currentTime, 0.03);
}

export function getVolume() {
  return volume;
}

export function setEnabled(on) {
  enabled = !!on;
}
