#!/usr/bin/env python3
"""
╔══════════════════════════════════════════════════════════════════════════╗
║  NAYZEEE · TATTOO — procedural sound kit                                  ║
║  Regenerates every .ogg in nui/sounds/ (numpy + ffmpeg w/ libvorbis).     ║
║                                                                           ║
║    python3 tools/gen_sounds.py            → writes nui/sounds/*.ogg       ║
║    python3 tools/gen_sounds.py --wav      → also keeps .wav copies        ║
║                                                                           ║
║  Looping sounds (machine_idle, machine_buzz_skin, marker_draw, shave)     ║
║  are built to be sample-exact periodic: tones use integer cycle counts    ║
║  and noise is synthesised in the frequency domain (irfft ⇒ periodic),     ║
║  so the WebAudio loop is seamless. Swap any file for your own recording   ║
║  with the same name if you prefer.                                        ║
╚══════════════════════════════════════════════════════════════════════════╝
"""
import os
import subprocess
import sys
import wave

import numpy as np

SR = 44100
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'nui', 'sounds')
rng = np.random.default_rng(1977)


# ─── building blocks ───────────────────────────────────────────────────────

def t_axis(sec):
    return np.arange(int(round(sec * SR))) / SR


def shaped_noise(n, lo, hi, tilt=0.0, periodic=True):
    """Band-limited noise. Built in the frequency domain, so it is exactly
    periodic over n samples (perfect for loops)."""
    f = np.fft.rfftfreq(n, 1 / SR)
    mag = ((f >= lo) & (f <= hi)).astype(float)
    # soft band edges
    edge = 0.15
    mag += np.exp(-((f - lo) / (lo * edge + 1)) ** 2) * (f < lo)
    mag += np.exp(-((f - hi) / (hi * edge + 1)) ** 2) * (f > hi)
    if tilt:
        mag *= np.power(np.maximum(f, 20) / 1000.0, tilt)
    spec = mag * np.exp(1j * rng.uniform(0, 2 * np.pi, len(f)))
    x = np.fft.irfft(spec, n)
    return x / (np.max(np.abs(x)) + 1e-9)


def onepole_lp(x, fc):
    a = np.exp(-2 * np.pi * fc / SR)
    y = np.empty_like(x)
    acc = 0.0
    for i, v in enumerate(x):
        acc = (1 - a) * v + a * acc
        y[i] = acc
    return y


def env_adsr(n, a, d, s, r, sustain=0.7):
    """a/d/r in seconds, s = sustain length in seconds"""
    seg = lambda sec: max(1, int(sec * SR))
    e = np.concatenate([
        np.linspace(0, 1, seg(a)) ** 1.5,
        np.linspace(1, sustain, seg(d)),
        np.full(seg(s), sustain),
        np.linspace(sustain, 0, seg(r)) ** 2,
    ])
    out = np.zeros(n)
    out[:min(n, len(e))] = e[:n]
    return out


def burst(n, start, length, attack=0.01, release=0.08, curve=2.0):
    """smooth one-off envelope inside an n-sample buffer"""
    e = np.zeros(n)
    s0 = int(start * SR)
    L = int(length * SR)
    a = max(1, int(attack * SR))
    r = max(1, int(release * SR))
    body = np.ones(L)
    body[:a] = np.linspace(0, 1, a) ** curve
    body[-r:] *= np.linspace(1, 0, r) ** curve
    end = min(n, s0 + L)
    e[s0:end] = body[:end - s0]
    return e


def resonator(n, f0, decay, at=0):
    t = np.arange(n - at) / SR
    out = np.zeros(n)
    out[at:] = np.sin(2 * np.pi * f0 * t) * np.exp(-t / decay)
    return out


def norm(x, peak_db=-1.0):
    x = x - np.mean(x)
    return x / (np.max(np.abs(x)) + 1e-9) * 10 ** (peak_db / 20)


def fade(x, fin=0.004, fout=0.02):
    a, b = int(fin * SR), int(fout * SR)
    if a:
        x[:a] *= np.linspace(0, 1, a)
    if b:
        x[-b:] *= np.linspace(1, 0, b)
    return x


# ─── tattoo machine (coil) ─────────────────────────────────────────────────

def machine(rate, sec, skin=False):
    """Coil machine: per armature stroke a hard tick + frame resonances,
    a buzzing coil hum, and (on skin) needle-drag scratch. rate * sec must
    be an integer so the loop is seamless."""
    n = int(round(sec * SR))
    cycles = int(round(rate * sec))
    period = n / cycles
    out = np.zeros(n)

    # one armature stroke, rendered once then tiled (periodic by design)
    plen = int(period)
    tt = np.arange(plen) / SR
    tick = np.zeros(plen)
    tick[:24] = rng.normal(0, 1, 24) * np.linspace(1, 0, 24)
    stroke = (
        tick * (0.55 if skin else 0.8)
        + 0.55 * np.sin(2 * np.pi * (820 if skin else 960) * tt) * np.exp(-tt / (0.0026 if skin else 0.0036))
        + 0.32 * np.sin(2 * np.pi * (2310 if skin else 2640) * tt) * np.exp(-tt / 0.0016)
        + 0.18 * np.sin(2 * np.pi * 4870 * tt) * np.exp(-tt / 0.0009)
        # contact-screw release halfway through the cycle
        + 0.22 * np.sin(2 * np.pi * 1480 * (tt - tt[plen // 2])) * np.exp(-np.maximum(tt - tt[plen // 2], 0) / 0.0012) * (tt >= tt[plen // 2])
    )
    for c in range(cycles):
        s = int(round(c * period))
        e = min(n, s + plen)
        out[s:e] += stroke[:e - s] * (1 + rng.normal(0, 0.035))

    t = np.arange(n) / SR
    # coil hum: fundamental + odd harmonics (integer cycles ⇒ periodic)
    hum = sum((0.5 / k) * np.sin(2 * np.pi * rate * k * t + k) for k in (1, 2, 3, 5, 7))
    out += hum * (0.34 if skin else 0.26)
    # bright electrical fizz, periodic noise gated by the stroke rate
    fizz = shaped_noise(n, 3500, 11000) * (0.5 + 0.5 * np.sin(2 * np.pi * rate * t)) ** 4
    out += fizz * (0.05 if skin else 0.08)

    if skin:
        # needle dragging through skin: mid-band scratch pumped by the stroke
        scratch = shaped_noise(n, 600, 5200, tilt=-0.4)
        pump = (0.5 + 0.5 * np.sin(2 * np.pi * rate * t - 1.1)) ** 2
        drag = 0.85 + 0.15 * np.sin(2 * np.pi * (1 / sec) * 2 * t)   # slow integer wobble
        out += scratch * pump * 0.42 * drag
        # load: slight amplitude wobble as the hand presses
        out *= 0.9 + 0.1 * np.sin(2 * np.pi * (1 / sec) * t)
    return norm(out, -1.5)


# ─── loops ─────────────────────────────────────────────────────────────────

def marker_draw(sec=3.0):
    n = int(sec * SR)
    t = np.arange(n) / SR
    felt = shaped_noise(n, 900, 7500, tilt=-0.6)
    squeak = shaped_noise(n, 2400, 4200)
    # stroke rhythm made of integer-cycle sinusoids ⇒ periodic
    strokes = np.clip(
        0.55 + 0.3 * np.sin(2 * np.pi * (4 / sec) * t)
        + 0.2 * np.sin(2 * np.pi * (7 / sec) * t + 1.3)
        + 0.12 * np.sin(2 * np.pi * (13 / sec) * t + 0.4), 0, None)
    grain = 0.8 + 0.2 * shaped_noise(n, 8, 60)
    out = felt * strokes * grain + 0.12 * squeak * strokes ** 3
    return norm(out, -3)


def shave(sec=2.4):
    n = int(sec * SR)
    t = np.arange(n) / SR
    rasp = shaped_noise(n, 1800, 12000, tilt=0.25)
    body = shaped_noise(n, 300, 1800, tilt=-0.5)
    # 4 strokes per loop; each a short swell with a crackle of stubble
    k = 4
    phase = (t * k / sec) % 1.0
    stroke = np.sin(np.pi * np.clip(phase / 0.72, 0, 1)) ** 1.4
    crackle = (shaped_noise(n, 40, 400) > 0.55).astype(float)
    crackle = np.convolve(crackle, np.ones(30) / 30, mode='same')
    out = (rasp * (0.6 + 0.8 * crackle) * 0.75 + body * 0.35) * stroke
    return norm(out, -2)


# ─── one-shots ─────────────────────────────────────────────────────────────

def spray():
    sec = 1.9
    n = int(sec * SR)
    hiss = shaped_noise(n, 2500, 12500, tilt=0.2, periodic=False)
    out = np.zeros(n)
    for start, length in ((0.06, 0.42), (0.62, 0.40), (1.18, 0.55)):
        e = burst(n, start, length, attack=0.012, release=0.16, curve=1.6)
        out += hiss * e
        # trigger click + pump gurgle
        s = int(start * SR)
        out += resonator(n, 1900, 0.004, s) * 0.5
        out += resonator(n, 340, 0.02, s) * 0.25
    return fade(norm(out, -2))


def gel():
    sec = 1.3
    n = int(sec * SR)
    t = np.arange(n) / SR
    squish = onepole_lp(shaped_noise(n, 80, 2400, tilt=-0.8, periodic=False), 1600)
    out = squish * burst(n, 0.03, 0.55, 0.04, 0.3) * 1.2
    # wet bubbles: short pitch-swept blips
    for i in range(9):
        at = 0.06 + i * 0.07 + rng.uniform(0, 0.03)
        s = int(at * SR)
        L = int(0.035 * SR)
        f = rng.uniform(380, 900)
        tt = np.arange(L) / SR
        blip = np.sin(2 * np.pi * (f + 5200 * tt) * tt) * np.exp(-tt / 0.009)
        out[s:s + L] += blip[:max(0, min(L, n - s))] * rng.uniform(0.2, 0.45)
    # spread / rub
    out += shaped_noise(n, 400, 3500, periodic=False) * burst(n, 0.66, 0.55, 0.08, 0.3) * 0.35
    return fade(norm(out, -2))


def peel():
    sec = 1.45
    n = int(sec * SR)
    rip = shaped_noise(n, 1200, 9000, tilt=0.1, periodic=False)
    # crackle density rises then thins out as the sheet comes away
    dens = burst(n, 0.04, 1.25, 0.25, 0.5, 1.2)
    clicks = (rng.random(n) < 0.012 * dens).astype(float)
    clicks = np.convolve(clicks, np.exp(-np.arange(60) / 9), mode='same')
    out = rip * dens * 0.35 + clicks * rip * 1.2
    # sticky release pop at the end
    out += resonator(n, 620, 0.012, int(1.22 * SR)) * 0.55
    return fade(norm(out, -2))


def wipe():
    sec = 1.35
    n = int(sec * SR)
    cloth = onepole_lp(shaped_noise(n, 150, 6500, tilt=-0.5, periodic=False), 3800)
    out = cloth * (burst(n, 0.02, 0.5, 0.12, 0.25, 1.3) + 0.85 * burst(n, 0.62, 0.62, 0.12, 0.3, 1.3))
    return fade(norm(out, -3))


def gloves():
    sec = 1.75
    n = int(sec * SR)
    out = np.zeros(n)
    for start in (0.05, 0.85):
        s = int(start * SR)
        # latex stretch squeak (rising, wobbly)
        L = int(0.42 * SR)
        tt = np.arange(L) / SR
        f = 520 + 900 * (tt / tt[-1]) ** 1.6 + 25 * np.sin(2 * np.pi * 31 * tt)
        sq = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.sin(np.pi * tt / tt[-1]) ** 1.2
        sq += 0.25 * shaped_noise(L, 1500, 6000, periodic=False) * np.sin(np.pi * tt / tt[-1])
        out[s:s + L] += sq * 0.32
        # snap against the wrist
        k = s + L
        if k < n:
            snap = np.zeros(n)
            snap[k:k + 40] = rng.normal(0, 1, min(40, n - k)) * np.linspace(1, 0, min(40, n - k))
            out += snap * 1.1 + resonator(n, 210, 0.03, k) * 0.7 + resonator(n, 1250, 0.006, k) * 0.4
    return fade(norm(out, -1.5))


def printer():
    sec = 3.45
    n = int(sec * SR)
    t = np.arange(n) / SR
    out = np.zeros(n)
    # warm-up beep
    out += np.sin(2 * np.pi * 2093 * t) * burst(n, 0.02, 0.09, 0.005, 0.03) * 0.25
    # stepper motor: rapid steps with a tonal whine, line by line
    feed = burst(n, 0.25, 2.75, 0.06, 0.12)
    step_rate = 410
    steps = (0.5 + 0.5 * np.sign(np.sin(2 * np.pi * step_rate * t))) * feed
    steps = np.diff(steps, prepend=0)
    clack = np.convolve(np.abs(steps), np.exp(-np.arange(90) / 14), mode='same')
    whine = sum(np.sin(2 * np.pi * step_rate * k * t) / k for k in (1, 2, 3, 4))
    lines = 0.75 + 0.25 * (np.sin(2 * np.pi * 7.5 * t) > 0)    # head energising per line
    out += (clack * 0.45 + whine * 0.08) * feed * lines
    # paper sliding out
    out += shaped_noise(n, 700, 7000, tilt=-0.4, periodic=False) * feed * 0.16
    # thermal head fizz
    out += shaped_noise(n, 6000, 14000, periodic=False) * feed * lines * 0.05
    # tear-off at the end
    tear = burst(n, 3.08, 0.26, 0.004, 0.12, 1.0)
    out += shaped_noise(n, 1500, 10000, periodic=False) * tear * 0.7
    return fade(norm(out, -2))


def complete():
    """NAYZEEE UI chime — two soft bell notes (E5 → B5) with a shimmer."""
    sec = 1.6
    n = int(sec * SR)
    t = np.arange(n) / SR
    out = np.zeros(n)
    for at, f0, g in ((0.0, 659.25, 0.8), (0.14, 987.77, 1.0)):
        s = int(at * SR)
        tt = t[:n - s]
        bell = (np.sin(2 * np.pi * f0 * tt) * np.exp(-tt / 0.55)
                + 0.35 * np.sin(2 * np.pi * f0 * 2.0 * tt) * np.exp(-tt / 0.28)
                + 0.12 * np.sin(2 * np.pi * f0 * 3.01 * tt) * np.exp(-tt / 0.14)
                + 0.06 * np.sin(2 * np.pi * f0 * 4.2 * tt) * np.exp(-tt / 0.07))
        bell *= np.minimum(1, tt / 0.004)
        out[s:] += bell * g
    out += 0.05 * shaped_noise(n, 6000, 12000, periodic=False) * np.exp(-t / 0.08)
    return fade(norm(out, -3), 0.0, 0.1)


# ─── output ────────────────────────────────────────────────────────────────

SOUNDS = {
    'machine_idle':      lambda: machine(120, 1.0, skin=False),
    'machine_buzz_skin': lambda: machine(105, 2.0, skin=True),
    'marker_draw':       marker_draw,
    'shave':             shave,
    'spray':             spray,
    'gel':               gel,
    'peel':              peel,
    'wipe':              wipe,
    'gloves':            gloves,
    'printer':           printer,
    'complete':          complete,
}
LOOPS = {'machine_idle', 'machine_buzz_skin', 'marker_draw', 'shave'}


def write_wav(path, x):
    pcm = (np.clip(x, -1, 1) * 32767).astype('<i2')
    with wave.open(path, 'wb') as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(pcm.tobytes())


def main():
    keep_wav = '--wav' in sys.argv
    os.makedirs(OUT, exist_ok=True)
    for name, fn in SOUNDS.items():
        x = fn()
        if name in LOOPS:
            # sanity: the jump across the loop seam must be no bigger than
            # the largest sample-to-sample step inside the loop (no click)
            seam = abs(x[0] - x[-1])
            inner = np.max(np.abs(np.diff(x)))
            assert seam <= inner, f'{name} seam {seam:.3f} > {inner:.3f}'
        wav = os.path.join(OUT, name + '.wav')
        ogg = os.path.join(OUT, name + '.ogg')
        write_wav(wav, x)
        subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-i', wav,
                        '-c:a', 'libvorbis', '-q:a', '5', ogg], check=True)
        if not keep_wav:
            os.remove(wav)
        print(f'  {name:<18} {len(x) / SR:5.2f}s  {"loop" if name in LOOPS else "one-shot"}')


if __name__ == '__main__':
    main()
