// Seasonal ambient overlay (contract §11): a full-screen canvas drawing the CURRENT lobby theme's decor as
// light particles. Lobby view only, ≤ 120 particles, rAF only while visible, off in performance mode or when
// the player / server turned it off. prefers-reduced-motion → fewer, slower particles.
import { useEffect, useRef } from 'react';
import { useStore } from '../lib/store';
import { SHAPES, hexRgb, mix, shamrockPath } from '../lib/seasonal';

type Sprite = HTMLCanvasElement;
interface P {
  x: number; y: number; vx: number; vy: number; s: number; rot: number; vr: number;
  ph: number; fp: number; vf: number; a: number; life: number; age: number; z: number;
  col: string; col2: string; spr: Sprite | null; kind: number;
}
interface Env { W: number; H: number; k: number; slow: number; t: number }
interface System {
  max: number;
  lighter?: boolean;
  spawn: (p: P, e: Env, init: boolean) => void;
  /** return false to respawn */
  step: (p: P, dt: number, e: Env) => boolean;
  draw: (c: CanvasRenderingContext2D, p: P, e: Env) => void;
  /** per-frame hook (bats / bursts); may claim free particles via `take` */
  tick?: (dt: number, e: Env, take: () => P | null) => void;
}

const R = (lo: number, hi: number) => lo + Math.random() * (hi - lo);
const pick = <T,>(a: T[]): T => a[Math.floor(Math.random() * a.length)];
const blank = (): P => ({ x: 0, y: 0, vx: 0, vy: 0, s: 1, rot: 0, vr: 0, ph: 0, fp: 0, vf: 0, a: 1, life: 0, age: 0, z: 1, col: '#fff', col2: '#fff', spr: null, kind: 0 });

// ── sprites ──────────────────────────────────────────────────────────────
const cache = new Map<string, Sprite>();
function sprite(key: string, size: number, paint: (c: CanvasRenderingContext2D, s: number) => void): Sprite {
  const id = `${key}@${size}`;
  let s = cache.get(id);
  if (s) return s;
  s = document.createElement('canvas');
  s.width = s.height = size;
  const c = s.getContext('2d')!;
  paint(c, size);
  cache.set(id, s);
  return s;
}
function glowSprite(col: string, core = 0.9) {
  const [r, g, b] = hexRgb(col);
  return sprite(`glow${col}${core}`, 64, (c, s) => {
    const gr = c.createRadialGradient(s / 2, s / 2, 0, s / 2, s / 2, s / 2);
    gr.addColorStop(0, `rgba(255,255,255,${core})`);
    gr.addColorStop(0.18, `rgba(${r},${g},${b},${core * 0.8})`);
    gr.addColorStop(0.5, `rgba(${r},${g},${b},.18)`);
    gr.addColorStop(1, `rgba(${r},${g},${b},0)`);
    c.fillStyle = gr; c.fillRect(0, 0, s, s);
  });
}
function glintSprite(col: string) {
  const [r, g, b] = hexRgb(col);
  return sprite(`glint${col}`, 96, (c, s) => {
    const gr = c.createRadialGradient(s / 2, s / 2, 0, s / 2, s / 2, s * 0.32);
    gr.addColorStop(0, `rgba(${r},${g},${b},.55)`); gr.addColorStop(1, `rgba(${r},${g},${b},0)`);
    c.fillStyle = gr; c.fillRect(0, 0, s, s);
    c.translate(s / 2, s / 2); c.scale(s / 2.1, s / 2.1);
    c.fillStyle = `rgb(${Math.min(255, r + 90)},${Math.min(255, g + 90)},${Math.min(255, b + 90)})`;
    c.fill(new Path2D(SHAPES.glint));
    c.scale(0.5, 0.5); c.rotate(Math.PI / 4); c.globalAlpha = 0.6; c.fill(new Path2D(SHAPES.glint));
  });
}
function shapeSprite(d: string, fill: string, fill2?: string, outline?: boolean) {
  return sprite(`sh${d.length}${d.slice(0, 12)}${fill}${fill2}${outline}`, 96, (c, s) => {
    c.translate(s / 2, s / 2);
    c.scale(s / 2.3, s / 2.3);
    const p = new Path2D(d);
    if (outline) {
      c.strokeStyle = fill; c.lineWidth = 0.14; c.stroke(p);
      return;
    }
    if (fill2) {
      const gr = c.createLinearGradient(0, -1, 0, 1);
      gr.addColorStop(0, fill2); gr.addColorStop(1, fill);
      c.fillStyle = gr;
    } else c.fillStyle = fill;
    c.fill(p);
  });
}

function drawSprite(c: CanvasRenderingContext2D, spr: Sprite, x: number, y: number, w: number, h: number, rot: number, a: number) {
  c.globalAlpha = a;
  if (rot === 0) { c.drawImage(spr, x - w / 2, y - h / 2, w, h); return; }
  c.save(); c.translate(x, y); c.rotate(rot); c.drawImage(spr, -w / 2, -h / 2, w, h); c.restore();
}

// ── systems ──────────────────────────────────────────────────────────────
function tumbling(opts: { max: number; sprites: Sprite[]; size: [number, number]; vy: [number, number]; drift: number; sway: number; flip: [number, number]; alpha: [number, number]; rise?: boolean }): System {
  return {
    max: opts.max,
    spawn(p, e, init) {
      p.z = R(0.45, 1);
      p.s = R(opts.size[0], opts.size[1]) * p.z * e.k;
      p.x = R(-40, e.W + 40);
      p.y = init ? R(-20, e.H + 20) : opts.rise ? e.H + R(10, 60) : R(-80, -20);
      p.vy = R(opts.vy[0], opts.vy[1]) * p.z * e.k * (opts.rise ? -1 : 1);
      p.vx = opts.drift * R(0.6, 1.2) * p.z * e.k;
      p.rot = R(0, Math.PI * 2); p.vr = R(-1.1, 1.1);
      p.ph = R(0, 6.28); p.fp = R(0, 6.28); p.vf = R(opts.flip[0], opts.flip[1]);
      p.a = R(opts.alpha[0], opts.alpha[1]) * (0.55 + p.z * 0.45);
      p.spr = pick(opts.sprites);
    },
    step(p, dt, e) {
      p.ph += dt * 0.9 * e.slow;
      p.y += p.vy * dt * e.slow;
      p.x += (p.vx + Math.sin(p.ph) * opts.sway * p.z * e.k) * dt * e.slow;
      p.rot += p.vr * dt * e.slow;
      p.fp += p.vf * dt * e.slow;
      return opts.rise ? p.y > -60 : p.y < e.H + 60 && p.x > -120 && p.x < e.W + 120;
    },
    draw(c, p, e) {
      const flip = Math.cos(p.fp);
      let a = p.a;
      if (opts.rise) { const q = 1 - p.y / e.H; a *= Math.min(1, q * 4) * Math.min(1, (1 - q) * 2.2 + 0.05); }
      c.save(); c.translate(p.x, p.y); c.rotate(p.rot); c.scale(1, Math.max(0.12, Math.abs(flip)));
      c.globalAlpha = a * (0.7 + 0.3 * Math.abs(flip));
      c.drawImage(p.spr!, -p.s / 2, -p.s / 2, p.s, p.s);
      c.restore();
    },
  };
}

function snow(): System {
  const dot = sprite('snowdot', 32, (c, s) => {
    const gr = c.createRadialGradient(s / 2, s / 2, 0, s / 2, s / 2, s / 2);
    // bright core + faint cool shadow rim so flakes still read over bright, foggy scenes
    gr.addColorStop(0, 'rgba(255,255,255,1)'); gr.addColorStop(0.32, 'rgba(244,249,255,.92)'); gr.addColorStop(0.5, 'rgba(214,228,245,.45)');
    gr.addColorStop(0.72, 'rgba(40,60,90,.10)'); gr.addColorStop(1, 'rgba(40,60,90,0)');
    c.fillStyle = gr; c.fillRect(0, 0, s, s);
  });
  const bokeh = sprite('snowbokeh', 64, (c, s) => {
    const gr = c.createRadialGradient(s / 2, s / 2, s * 0.3, s / 2, s / 2, s / 2);
    gr.addColorStop(0, 'rgba(235,245,255,.35)'); gr.addColorStop(0.8, 'rgba(235,245,255,.18)'); gr.addColorStop(1, 'rgba(235,245,255,0)');
    c.fillStyle = gr; c.fillRect(0, 0, s, s);
  });
  return {
    max: 120,
    spawn(p, e, init) {
      const r = Math.random();
      p.kind = r < 0.06 ? 2 : r < 0.45 ? 0 : 1; // 0 far, 1 mid, 2 near (out of focus)
      p.z = p.kind === 0 ? R(0.3, 0.5) : p.kind === 1 ? R(0.6, 0.9) : R(1.4, 1.9);
      p.s = (p.kind === 2 ? R(26, 40) : R(8, 15) * p.z) * e.k;
      p.x = R(0, e.W); p.y = init ? R(0, e.H) : R(-30, -8);
      p.vy = R(26, 46) * p.z * e.k; p.vx = 0;
      p.ph = R(0, 6.28); p.vf = R(0.4, 0.9);
      p.a = p.kind === 2 ? R(0.3, 0.45) : R(0.6, 1) * (0.55 + p.z * 0.45);
      p.spr = p.kind === 2 ? bokeh : dot;
    },
    step(p, dt, e) {
      const wind = Math.sin(e.t * 0.06) * 14 + Math.sin(e.t * 0.23) * 5;
      p.ph += p.vf * dt * e.slow;
      p.y += p.vy * dt * e.slow;
      p.x += (wind * p.z + Math.sin(p.ph) * 12 * p.z) * e.k * dt * e.slow;
      if (p.x < -30) p.x += e.W + 60; else if (p.x > e.W + 30) p.x -= e.W + 60;
      return p.y < e.H + 30;
    },
    draw(c, p) { drawSprite(c, p.spr!, p.x, p.y, p.s, p.s, 0, p.a); },
  };
}

function rising(opts: { max: number; cols: string[]; vy: [number, number]; life: [number, number]; size: [number, number]; spread: 'center' | 'full'; twinkle?: boolean }): System {
  const sprites = opts.cols.map((c) => glowSprite(c));
  return {
    max: opts.max, lighter: true,
    spawn(p, e, init) {
      p.x = opts.spread === 'center' ? e.W * (0.5 + (Math.random() + Math.random() + Math.random() - 1.5) * 0.42) : R(0, e.W);
      p.life = R(opts.life[0], opts.life[1]);
      p.age = init ? R(0, p.life) : 0;
      p.y = e.H + R(0, 40) * e.k;
      p.vy = -R(opts.vy[0], opts.vy[1]) * e.k;
      p.y += p.vy * p.age;
      p.s = R(opts.size[0], opts.size[1]) * e.k;
      p.ph = R(0, 6.28); p.vf = R(0.8, 2.2); p.fp = R(0, 6.28);
      p.kind = Math.floor(Math.random() * sprites.length);
      p.spr = sprites[p.kind];
    },
    step(p, dt, e) {
      p.age += dt * e.slow;
      p.ph += p.vf * dt * e.slow;
      p.y += p.vy * dt * e.slow;
      p.x += Math.sin(p.ph) * 18 * e.k * dt * e.slow;
      return p.age < p.life && p.y > -20;
    },
    draw(c, p) {
      const q = p.age / p.life;
      const fade = Math.min(1, q * 6) * (1 - q) ** 0.8;
      const flick = opts.twinkle ? 0.55 + 0.45 * Math.sin(p.fp + p.age * 9) : 0.75 + 0.25 * Math.sin(p.fp + p.age * 17);
      const sz = p.s * (1 - q * 0.45) * 6;
      // stretched along travel for a soft streak
      c.globalAlpha = fade * flick;
      c.save(); c.translate(p.x, p.y); c.rotate(Math.cos(p.ph) * 0.35); c.drawImage(p.spr!, -sz / 2, -sz * 0.8, sz, sz * 1.6); c.restore();
    },
  };
}

function bats(cols: string[]): System {
  const [rr, rg, rb] = hexRgb(cols[0]);
  const batSpr = sprite(`bat${cols[0]}`, 160, (c, s) => {
    c.translate(s / 2, s / 2);
    // moonlit rim: a palette-tinted halo baked into the sprite so the silhouette reads over dark scenes
    c.shadowColor = `rgba(${rr},${rg},${rb},.75)`; c.shadowBlur = 9;
    c.scale(s / 2.6, s / 2.6);
    const path = new Path2D(SHAPES.bat);
    c.fillStyle = '#100a16'; c.fill(path);
    c.shadowColor = 'rgba(0,0,0,0)'; c.fill(path);
  });
  const rim = glowSprite(cols[0], 0.35);
  const motes = cols.map((c) => glowSprite(c, 0.7));
  const fog = sprite(`fog${cols[1] || cols[0]}`, 128, (c, s) => {
    const [r, g, b] = hexRgb(cols[1] || cols[0]);
    const gr = c.createRadialGradient(s / 2, s / 2, 0, s / 2, s / 2, s / 2);
    gr.addColorStop(0, `rgba(${r},${g},${b},.5)`); gr.addColorStop(1, `rgba(${r},${g},${b},0)`);
    c.fillStyle = gr; c.fillRect(0, 0, s, s);
  });
  let next = 0.8;
  return {
    max: 70,
    spawn(p, e, init) {
      // ambient motes / spores (kind 0), low fog banks (kind 2); bats are claimed in tick (kind 1)
      p.kind = Math.random() < 0.16 ? 2 : 0;
      p.ph = R(0, 6.28); p.vf = R(0.3, 0.9); p.life = 1;
      if (p.kind === 2) {
        p.x = init ? R(-200, e.W) : -300 * e.k; p.y = e.H * R(0.72, 1.02);
        p.vx = R(10, 24) * e.k; p.vy = 0; p.s = R(380, 620) * e.k; p.a = R(0.07, 0.13); p.spr = fog;
        return;
      }
      p.x = R(0, e.W); p.y = init ? R(0, e.H) : e.H + 10;
      p.vy = -R(6, 18) * e.k; p.vx = R(-6, 6) * e.k;
      p.s = R(5, 11) * e.k; p.a = R(0.3, 0.6);
      p.spr = pick(motes);
    },
    step(p, dt, e) {
      if (p.kind === 1) {
        p.age += dt * e.slow;
        p.x += p.vx * dt * e.slow;
        p.ph += p.vf * dt * e.slow;
        p.y = p.life + Math.sin(p.ph) * p.z * 34 * e.k + Math.sin(p.age * 0.7) * 20 * e.k;
        return p.x > -200 && p.x < e.W + 200;
      }
      p.ph += p.vf * dt * e.slow;
      if (p.kind === 2) { p.x += p.vx * dt * e.slow; return p.x < e.W + 340 * e.k; }
      p.y += p.vy * dt * e.slow; p.x += (p.vx + Math.sin(p.ph) * 8 * e.k) * dt * e.slow;
      return p.y > -20;
    },
    draw(c, p) {
      if (p.kind === 2) { drawSprite(c, p.spr!, p.x, p.y, p.s * 1.8, p.s * 0.6, 0, p.a); return; }
      if (p.kind !== 1) { drawSprite(c, p.spr!, p.x, p.y, p.s * 3, p.s * 3, 0, p.a * (0.6 + 0.4 * Math.sin(p.ph * 2))); return; }
      const flap = Math.sin(p.age * p.fp);
      const sy = 0.3 + 0.7 * Math.abs(flap);
      const w = p.s; const tilt = Math.atan2(Math.cos(p.ph) * 0.25, 1) * Math.sign(p.vx);
      drawSprite(c, rim, p.x, p.y, w * 1.6, w * 1.2, 0, 0.3);
      c.save(); c.translate(p.x, p.y); c.rotate(tilt); c.scale(p.vx < 0 ? -1 : 1, flap < 0 ? -sy * 0.55 : sy);
      c.globalAlpha = 0.92; c.drawImage(batSpr, -w / 2, -w / 2, w, w); c.restore();
    },
    tick(dt, e, take) {
      next -= dt * e.slow;
      if (next > 0) return;
      next = R(3, 7) / Math.max(0.4, e.slow);
      const group = Math.random() < 0.35 ? Math.floor(R(2, 4)) : 1;
      const fromLeft = Math.random() < 0.5;
      const baseY = R(0.12, 0.5) * e.H;
      for (let i = 0; i < group; i++) {
        const p = take(); if (!p) return;
        p.kind = 1; p.age = 0;
        p.z = R(0.5, 1.2);
        p.s = R(46, 84) * p.z * e.k;
        p.x = fromLeft ? -60 - i * R(30, 70) : e.W + 60 + i * R(30, 70);
        p.vx = (fromLeft ? 1 : -1) * R(170, 290) * e.k * (0.7 + p.z * 0.3);
        p.life = baseY + R(-40, 40) * e.k;
        p.ph = R(0, 6.28); p.vf = R(1.4, 2.6); p.fp = R(16, 24);
      }
    },
  };
}

function fireflies(cols: string[]): System {
  const spr = cols.map((c) => glowSprite(c, 0.95));
  const chaff = shapeSprite(SHAPES.grain, '#e8b04a', '#ffe0a0');
  return {
    max: 46, lighter: true,
    spawn(p, e) {
      p.kind = Math.random() < 0.22 ? 1 : 0;
      p.x = R(0, e.W); p.y = p.kind ? R(-20, e.H * 0.6) : R(e.H * 0.25, e.H);
      p.vx = p.kind ? R(30, 60) * e.k : R(-10, 10) * e.k; p.vy = p.kind ? R(8, 20) * e.k : R(-8, 8) * e.k;
      p.s = p.kind ? R(6, 10) * e.k : R(4, 7) * e.k;
      p.ph = R(0, 6.28); p.vf = R(0.3, 0.8); p.fp = R(0, 6.28); p.vr = R(-2, 2); p.rot = R(0, 6.28);
      p.spr = p.kind ? chaff : pick(spr); p.a = R(0.5, 1);
    },
    step(p, dt, e) {
      p.ph += p.vf * dt * e.slow; p.fp += dt * e.slow; p.rot += p.vr * dt * e.slow;
      p.x += (p.vx + Math.cos(p.ph * 1.3) * 14 * e.k) * dt * e.slow;
      p.y += (p.vy + Math.sin(p.ph) * 10 * e.k) * dt * e.slow;
      return p.x > -40 && p.x < e.W + 40 && p.y > -40 && p.y < e.H + 40;
    },
    draw(c, p) {
      if (p.kind) { c.save(); c.globalCompositeOperation = 'source-over'; drawSprite(c, p.spr!, p.x, p.y, p.s, p.s * 1.6, p.rot, 0.5); c.restore(); return; }
      const blink = Math.max(0, Math.sin(p.fp * 1.7 + p.ph)) ** 2;
      drawSprite(c, p.spr!, p.x, p.y, p.s * 4, p.s * 4, 0, p.a * (0.15 + 0.85 * blink));
    },
  };
}

function fireworks(cols: string[]): System {
  const glints = cols.map((c) => glintSprite(c));
  const dots = cols.map((c) => glowSprite(c));
  let next = 1.5;
  return {
    max: 110, lighter: true,
    spawn(p, e, init) {
      // kind 0: twinkling glint
      p.kind = 0;
      p.x = R(0, e.W); p.y = R(0, e.H * 0.72);
      p.life = R(2.2, 4.5); p.age = init ? R(0, p.life) : 0;
      p.s = R(16, 34) * e.k; p.rot = R(0, 0.8);
      const i = Math.floor(Math.random() * cols.length);
      p.spr = glints[i]; p.col = cols[i];
    },
    step(p, dt, e) {
      p.age += dt * e.slow;
      if (p.kind === 1) {
        const drag = Math.exp(-1.6 * dt * e.slow);
        p.vx *= drag; p.vy = p.vy * drag + 34 * e.k * dt * e.slow;
        p.x += p.vx * dt * e.slow; p.y += p.vy * dt * e.slow;
      }
      return p.age < p.life;
    },
    draw(c, p) {
      const q = p.age / p.life;
      if (p.kind === 1) {
        const a = (1 - q) ** 1.3 * (0.7 + 0.3 * Math.sin(p.age * 30 + p.ph));
        const sp = Math.hypot(p.vx, p.vy);
        const len = p.s * 5 + sp * 0.09;
        drawSprite(c, p.spr!, p.x, p.y, p.s * 5.5, len * 1.2, Math.atan2(p.vy, p.vx) - Math.PI / 2, a);
        return;
      }
      if (p.kind === 2) { drawSprite(c, p.spr!, p.x, p.y, p.s * (1 + q * 2), p.s * (1 + q * 2), 0, (1 - q) ** 2 * 0.8); return; }
      const a = Math.sin(Math.PI * q) ** 3;
      drawSprite(c, p.spr!, p.x, p.y, p.s * (0.6 + 0.4 * a), p.s * (0.6 + 0.4 * a), p.rot, a * 0.9);
    },
    tick(dt, e, take) {
      next -= dt * e.slow;
      if (next > 0) return;
      next = R(2.6, 5.5) / Math.max(0.4, e.slow);
      const cx = R(0.3, 0.8) * e.W; const cy = R(0.1, 0.38) * e.H;
      const i = Math.floor(Math.random() * cols.length);
      const n = Math.round(R(22, 34) * (e.slow < 1 ? 0.6 : 1));
      const flash = take();
      if (flash) { flash.kind = 2; flash.x = cx; flash.y = cy; flash.vx = flash.vy = 0; flash.age = 0; flash.life = 0.5; flash.s = 60 * e.k; flash.spr = dots[i]; }
      const R0 = R(120, 190);
      for (let k = 0; k < n; k++) {
        const p = take(); if (!p) return;
        const ang = (k / n) * Math.PI * 2 + R(-0.12, 0.12);
        const sp = R0 * (k % 3 === 0 ? R(0.45, 0.65) : R(0.85, 1.05)) * e.k;
        p.kind = 1; p.x = cx; p.y = cy; p.vx = Math.cos(ang) * sp; p.vy = Math.sin(ang) * sp;
        p.age = 0; p.life = R(1.4, 2.3); p.s = R(1.6, 2.6) * e.k; p.ph = R(0, 6.28);
        p.spr = Math.random() < 0.2 ? dots[(i + 1) % dots.length] : dots[i];
      }
    },
  };
}

function motes(): System {
  const hues = ['#ff4d4d', '#ff9a3d', '#ffd23f', '#3ddc84', '#4d8cff', '#9b5cff'];
  const spr = hues.map((c) => glowSprite(c, 0.55));
  const gl = hues.map((c) => glintSprite(c));
  return {
    max: 60,
    spawn(p, e, init) {
      p.kind = Math.random() < 0.2 ? 1 : 0;
      p.x = R(0, e.W); p.y = init ? R(0, e.H) : e.H + 20;
      p.vy = -R(8, 22) * e.k; p.vx = R(-6, 6) * e.k;
      p.s = p.kind ? R(14, 26) * e.k : R(10, 30) * e.k;
      p.ph = R(0, 6.28); p.vf = R(0.3, 0.8); p.a = p.kind ? R(0.5, 0.9) : R(0.12, 0.32);
      const i = Math.min(5, Math.max(0, Math.floor((p.x / e.W) * 6 + R(-0.6, 0.6))));
      p.spr = p.kind ? gl[i] : spr[i];
    },
    step(p, dt, e) {
      p.ph += p.vf * dt * e.slow;
      p.y += p.vy * dt * e.slow; p.x += (p.vx + Math.sin(p.ph) * 10 * e.k) * dt * e.slow;
      return p.y > -40;
    },
    draw(c, p) {
      const tw = 0.6 + 0.4 * Math.sin(p.ph * 2.3);
      drawSprite(c, p.spr!, p.x, p.y, p.s, p.s, p.kind ? p.ph * 0.3 : 0, p.a * tw);
    },
  };
}

function makeSystem(decor: string, pal: string[]): System | null {
  const [a = '#ffffff', b = '#cccccc', c = '#999999'] = pal;
  switch (decor) {
    case 'snow': return snow();
    case 'petals': {
      const pink = a; const deep = mix(a, '#c2185b', 0.35);
      return tumbling({ max: 40, sprites: [shapeSprite(SHAPES.petal, deep, '#ffffff'), shapeSprite(SHAPES.petal, pink, '#fff6fa'), shapeSprite(SHAPES.petal, mix(pink, deep, 0.5), pink)], size: [12, 22], vy: [24, 48], drift: 26, sway: 34, flip: [1.4, 3.2], alpha: [0.6, 0.95] });
    }
    case 'leaves': {
      const cols = [a, b, '#e8b04a', '#b8401a', '#f2c46b'];
      return tumbling({ max: 26, sprites: cols.map((x) => shapeSprite(SHAPES.maple, x, mix(x, '#ffe6a0', 0.3))), size: [20, 38], vy: [30, 58], drift: 18, sway: 60, flip: [0.8, 2], alpha: [0.75, 1] });
    }
    case 'hearts': {
      const light = mix(a, '#ffffff', 0.45);
      return tumbling({ max: 34, sprites: [shapeSprite(SHAPES.heart, a, light), shapeSprite(SHAPES.heart, b, a), shapeSprite(SHAPES.heart, light, undefined, true)], size: [10, 24], vy: [14, 30], drift: 0, sway: 22, flip: [0.2, 0.6], alpha: [0.45, 0.85], rise: true });
    }
    case 'clover': {
      const d = shamrockPath(3);
      const sys = tumbling({ max: 30, sprites: [shapeSprite(d, a, mix(a, '#ffffff', 0.35)), shapeSprite(d, mix(a, b, 0.5), a), shapeSprite(shamrockPath(4), a, mix(a, '#ffffff', 0.4))], size: [14, 26], vy: [26, 50], drift: 12, sway: 30, flip: [0.8, 2], alpha: [0.6, 0.9] });
      return sys;
    }
    case 'confetti': {
      const cols = [a, b, c, '#ffffff', '#ff5fa2', '#7b5cff'];
      return {
        max: 100,
        spawn(p, e, init) {
          p.x = R(0, e.W); p.y = init ? R(0, e.H) : R(-60, -10);
          p.z = R(0.5, 1); p.s = R(5, 9) * p.z * e.k;
          p.vy = R(46, 92) * p.z * e.k; p.vx = R(-12, 12) * e.k;
          p.rot = R(0, 6.28); p.vr = R(-4, 4); p.fp = R(0, 6.28); p.vf = R(5, 10); p.ph = R(0, 6.28);
          p.col = pick(cols); p.col2 = mix(p.col, '#000000', 0.35); p.kind = Math.random() < 0.15 ? 1 : 0;
        },
        step(p, dt, e) {
          p.ph += dt * 1.2 * e.slow;
          p.y += p.vy * dt * e.slow; p.x += (p.vx + Math.sin(p.ph) * 26 * e.k) * dt * e.slow;
          p.rot += p.vr * dt * e.slow; p.fp += p.vf * dt * e.slow;
          return p.y < e.H + 20;
        },
        draw(cx, p) {
          const fl = Math.cos(p.fp);
          cx.save(); cx.translate(p.x, p.y); cx.rotate(p.rot); cx.scale(1, Math.max(0.08, Math.abs(fl)));
          cx.globalAlpha = 0.9; cx.fillStyle = fl > 0 ? p.col : p.col2;
          if (p.kind) { cx.beginPath(); cx.arc(0, 0, p.s * 0.45, 0, Math.PI * 2); cx.fill(); } else cx.fillRect(-p.s * 0.35, -p.s * 0.6, p.s * 0.7, p.s * 1.2);
          cx.restore();
        },
      };
    }
    case 'embers': return rising({ max: 70, cols: ['#ffd36b', a, mix(a, b, 0.5), '#ffb347'], vy: [40, 110], life: [3, 7], size: [1.2, 3], spread: 'center' });
    case 'sparks': return rising({ max: 60, cols: [a, '#ffffff', b, mix(a, '#ffffff', 0.5)], vy: [20, 60], life: [3, 6], size: [1, 2.4], spread: 'full', twinkle: true });
    case 'bats': return bats([a, b]);
    case 'harvest': return fireflies(['#ffd36b', '#e8e070', a]);
    case 'fireworks': return fireworks([a, b, c].filter((x) => { const [r, g, bb] = hexRgb(x); return (r + g + bb) / 3 > 70; }).concat(['#ffffff']));
    case 'rainbow': return motes();
  }
  return null;
}

// ── component ────────────────────────────────────────────────────────────
export default function SeasonalOverlay() {
  const cfg = useStore((s) => s.cfg);
  const themeId = useStore((s) => s.lobby?.theme);
  const perf = useStore((s) => s.settings.perf);
  const on = useStore((s) => s.settings.overlay !== false);
  const th = cfg?.themes.find((x) => x.id === themeId);
  const enabled = !!th?.decor && !perf && on && cfg?.seasonal?.overlay !== false && cfg?.seasonal?.enabled !== false;
  const decor = enabled ? th!.decor! : '';
  const pal = ((th?.palette as string[]) || []).join(',');
  const ref = useRef<HTMLCanvasElement>(null);

  useEffect(() => {
    const cv = ref.current;
    if (!decor || !cv) return;
    const sys = makeSystem(decor, pal.split(','));
    if (!sys) return;
    const ctx = cv.getContext('2d');
    if (!ctx) return;
    const reduced = window.matchMedia?.('(prefers-reduced-motion: reduce)').matches;
    const env: Env = { W: 0, H: 0, k: 1, slow: reduced ? 0.5 : 1, t: 0 };
    let dpr = 1;
    const resize = () => {
      dpr = Math.min(2, window.devicePixelRatio || 1);
      env.W = window.innerWidth; env.H = window.innerHeight; env.k = Math.max(0.5, env.H / 1080);
      cv.width = Math.round(env.W * dpr); cv.height = Math.round(env.H * dpr);
    };
    resize();
    const max = Math.min(120, Math.round(sys.max * (reduced ? 0.4 : 1)));
    // pool: ambient particles + room for bats / bursts claimed by tick()
    const ambient = sys.tick ? Math.round(max * (decor === 'fireworks' ? 0.22 : 0.55)) : max;
    const pool: P[] = Array.from({ length: max }, blank);
    const live: boolean[] = pool.map((_, i) => i < ambient);
    pool.forEach((p, i) => { if (live[i]) sys.spawn(p, env, true); });
    const take = () => {
      for (let i = ambient; i < max; i++) if (!live[i]) { live[i] = true; return pool[i]; }
      return null;
    };

    let raf = 0; let last = performance.now(); let fade = 0;
    const frame = (now: number) => {
      const dt = Math.min(0.05, (now - last) / 1000);
      last = now; env.t += dt;
      fade = Math.min(1, fade + dt / 1.4);
      sys.tick?.(dt, env, take);
      ctx.setTransform(dpr, 0, 0, dpr, 0, 0);
      ctx.clearRect(0, 0, env.W, env.H);
      ctx.globalCompositeOperation = sys.lighter ? 'lighter' : 'source-over';
      for (let i = 0; i < max; i++) {
        if (!live[i]) continue;
        const p = pool[i];
        if (!sys.step(p, dt, env)) {
          if (i < ambient) sys.spawn(p, env, false); else { live[i] = false; continue; }
        }
        sys.draw(ctx, p, env);
      }
      ctx.globalAlpha = 1;
      cv.style.opacity = String(fade);
      raf = requestAnimationFrame(frame);
    };
    const start = () => { cancelAnimationFrame(raf); last = performance.now(); raf = requestAnimationFrame(frame); };
    const vis = () => { if (document.hidden) cancelAnimationFrame(raf); else start(); };
    start();
    window.addEventListener('resize', resize);
    document.addEventListener('visibilitychange', vis);
    return () => {
      cancelAnimationFrame(raf);
      window.removeEventListener('resize', resize);
      document.removeEventListener('visibilitychange', vis);
      ctx.setTransform(1, 0, 0, 1, 0, 0);
      ctx.clearRect(0, 0, cv.width, cv.height);
      cv.style.opacity = '0';
    };
  }, [decor, pal]);

  if (!decor) return null;
  return <canvas ref={ref} className="absolute inset-0 w-full h-full pointer-events-none" style={{ opacity: 0 }} aria-hidden />;
}
