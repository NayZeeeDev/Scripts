// Generated holiday card art (pure SVG, no images/fonts). One illustrated scene per `decor`, composed over
// the theme palette. viewBox 160x100 with `slice`, so the same art fills a small card or the 2x2 hero.
import { memo, useId, useMemo, type ReactNode } from 'react';
import type { ThemeDef } from '../lib/types';
import { SHAPES, luminance, mix, rgba, seeded, shamrockPath } from '../lib/seasonal';

type Rng = ReturnType<typeof seeded>;
interface Ctx { id: string; a: string; b: string; c: string; r: Rng; bright: string[] }

const f = (n: number) => Math.round(n * 100) / 100;

// ── small building blocks ──────────────────────────────────────────────────
function LinGrad({ id, stops, x2 = 0, y2 = 1 }: { id: string; stops: [number, string, number?][]; x2?: number; y2?: number }) {
  return (
    <linearGradient id={id} x1="0" y1="0" x2={x2} y2={y2}>
      {stops.map(([o, c, op], i) => <stop key={i} offset={o} stopColor={c} stopOpacity={op ?? 1} />)}
    </linearGradient>
  );
}
function RadGrad({ id, stops, cx = 0.5, cy = 0.5, r = 0.5 }: { id: string; stops: [number, string, number?][]; cx?: number; cy?: number; r?: number }) {
  return (
    <radialGradient id={id} cx={cx} cy={cy} r={r}>
      {stops.map(([o, c, op], i) => <stop key={i} offset={o} stopColor={c} stopOpacity={op ?? 1} />)}
    </radialGradient>
  );
}
/** Soft light: a circle filled with a white→transparent radial in the given colour */
function Glow({ id, x, y, r, color, o = 0.6 }: { id: string; x: number; y: number; r: number; color: string; o?: number }) {
  return (
    <>
      <defs><RadGrad id={id} stops={[[0, color, o], [0.35, color, o * 0.45], [1, color, 0]]} /></defs>
      <circle cx={x} cy={y} r={r} fill={`url(#${id})`} />
    </>
  );
}
function Stars({ r, n, maxY, color = '#ffffff' }: { r: Rng; n: number; maxY: number; color?: string }) {
  return (
    <g fill={color}>
      {Array.from({ length: n }, (_, i) => {
        const s = r.range(0.18, 0.55);
        return <circle key={i} cx={f(r.range(2, 158))} cy={f(r.range(2, maxY))} r={f(s)} opacity={f(r.range(0.25, 0.85))} />;
      })}
    </g>
  );
}
const Shape = ({ d, x, y, s, rot = 0, ...p }: { d: string; x: number; y: number; s: number; rot?: number } & React.SVGProps<SVGPathElement>) => (
  <path d={d} transform={`translate(${f(x)} ${f(y)}) rotate(${f(rot)}) scale(${f(s)})`} {...p} />
);
function Glint({ x, y, s, color, o = 1 }: { x: number; y: number; s: number; color: string; o?: number }) {
  return (
    <g opacity={o}>
      <circle cx={x} cy={y} r={s * 1.6} fill={color} opacity={0.18} />
      <Shape d={SHAPES.glint} x={x} y={y} s={s} fill={color} />
      <circle cx={x} cy={y} r={s * 0.22} fill="#fff" />
    </g>
  );
}
/** Drooping wire with glowing bulbs */
function StringLights({ x1, y1, x2, y2, sag, n, colors, r }: { x1: number; y1: number; x2: number; y2: number; sag: number; n: number; colors: string[]; r: Rng }) {
  const cx = (x1 + x2) / 2; const cy = (y1 + y2) / 2 + sag;
  const at = (t: number) => ({ x: (1 - t) ** 2 * x1 + 2 * (1 - t) * t * cx + t * t * x2, y: (1 - t) ** 2 * y1 + 2 * (1 - t) * t * cy + t * t * y2 });
  return (
    <g>
      <path d={`M${x1} ${y1}Q${f(cx)} ${f(cy)} ${x2} ${y2}`} stroke="#000" strokeOpacity={0.55} strokeWidth={0.35} fill="none" />
      {Array.from({ length: n }, (_, i) => {
        const p = at((i + 0.5) / n); const col = colors[i % colors.length];
        return (
          <g key={i}>
            <circle cx={f(p.x)} cy={f(p.y + 0.9)} r={2.4} fill={col} opacity={0.16 + r.next() * 0.08} />
            <circle cx={f(p.x)} cy={f(p.y + 0.9)} r={0.75} fill={mix(col, '#ffffff', 0.45)} />
          </g>
        );
      })}
    </g>
  );
}
/** Bottom legibility fade + edge vignette, shared by every scene */
function Finish({ id }: { id: string }) {
  return (
    <>
      <defs>
        <LinGrad id={`${id}-fin`} stops={[[0, '#000', 0], [0.5, '#000', 0], [0.78, '#000', 0.38], [1, '#000', 0.78]]} />
        <RadGrad id={`${id}-vig`} r={0.75} stops={[[0.55, '#000', 0], [1, '#000', 0.5]]} />
      </defs>
      <rect width="160" height="100" fill={`url(#${id}-vig)`} />
      <rect width="160" height="100" fill={`url(#${id}-fin)`} />
    </>
  );
}

// ── scenes ─────────────────────────────────────────────────────────────────
function snowflake(x: number, y: number, s: number, o: number, key: number) {
  const arms = Array.from({ length: 6 }, (_, i) => {
    const a = (i * Math.PI) / 3; const c = Math.cos(a); const sn = Math.sin(a);
    const p = (k: number, off: number) => `${f(x + (c * k - sn * off) * s)} ${f(y + (sn * k + c * off) * s)}`;
    return `M${p(0, 0)}L${p(1, 0)}M${p(0.55, 0)}L${p(0.8, 0.22)}M${p(0.55, 0)}L${p(0.8, -0.22)}M${p(0.3, 0)}L${p(0.45, 0.15)}M${p(0.3, 0)}L${p(0.45, -0.15)}`;
  }).join('');
  return <path key={key} d={arms} stroke="#fff" strokeOpacity={o} strokeWidth={0.32} strokeLinecap="round" fill="none" />;
}

function pine(x: number, base: number, h: number, w: number, tiers: number) {
  let d = '';
  for (let i = 0; i < tiers; i++) {
    const top = base - h + (i * h) / (tiers + 0.6);
    const bot = base - h + ((i + 1.6) * h) / (tiers + 0.6);
    const hw = (w * (i + 1.2)) / (tiers + 0.2);
    d += `M${f(x)} ${f(top)}L${f(x + hw)} ${f(bot)}Q${f(x)} ${f(bot + 1.2)} ${f(x - hw)} ${f(bot)}Z`;
  }
  return d + `M${f(x - w * 0.08)} ${f(base - 1)}h${f(w * 0.16)}v2h${f(-w * 0.16)}Z`;
}

function Snow({ id, a, b, r }: Ctx) {
  const tx = 116;
  const tiers: [number, number, number][] = [[22, 40, 8], [31, 52, 13], [42, 65, 18], [54, 79, 23]];
  const bulbs = [a, '#ffd36b', '#ffffff', '#6ad1ff', a, '#ffd36b'];
  return (
    <>
      <defs>
        <LinGrad id={`${id}-sky`} stops={[[0, '#050a14'], [0.5, mix('#0a1a26', b, 0.12)], [0.85, '#1d3a48'], [1, '#2a4a58']]} />
        <LinGrad id={`${id}-tree`} x2={1} y2={0.4} stops={[[0, mix(b, '#000', 0.25)], [1, mix(b, '#000', 0.68)]]} />
        <LinGrad id={`${id}-bank`} stops={[[0, '#f4f8fc'], [0.5, '#d4e2ee'], [1, '#9fb4c6']]} />
        <LinGrad id={`${id}-bank2`} stops={[[0, '#bcd0de'], [1, '#6f879a']]} />
      </defs>
      <rect width="160" height="100" fill={`url(#${id}-sky)`} />
      <Glow id={`${id}-moon`} x={72} y={16} r={34} color="#cfe3ff" o={0.38} />
      <circle cx={72} cy={16} r={5.2} fill="#f2f7ff" />
      <circle cx={73.6} cy={14.8} r={1.1} fill="#d5e2f2" opacity={0.7} />
      <Stars r={r} n={26} maxY={48} />
      {/* far ridge of pines */}
      <path d={Array.from({ length: 22 }, (_, i) => pine(i * 7.6 + r.range(-2, 2), 76, r.range(9, 16), r.range(3.5, 5), 3)).join('')} fill="#10232d" />
      <path d={Array.from({ length: 12 }, (_, i) => pine(i * 14 + r.range(-3, 3) + 4, 80, r.range(14, 22), r.range(5, 7), 4)).join('')} fill="#0a1820" />
      {/* the tree */}
      <Glow id={`${id}-tglow`} x={tx} y={64} r={40} color="#ffcf7a" o={0.32} />
      {tiers.map(([top, bot, hw], i) => {
        const sc = 5;
        let d = `M${tx} ${top}L${tx + hw} ${bot}`;
        for (let k = 0; k < sc; k++) {
          const x0 = tx + hw - (2 * hw * k) / sc; const x1 = tx + hw - (2 * hw * (k + 1)) / sc;
          d += `Q${f((x0 + x1) / 2)} ${f(bot + 2.4)} ${f(x1)} ${bot}`;
        }
        let snow = `M${tx + hw - 0.6} ${bot - 0.8}`;
        for (let k = 0; k < sc; k++) {
          const x0 = tx + hw - (2 * hw * k) / sc; const x1 = tx + hw - (2 * hw * (k + 1)) / sc;
          snow += `Q${f((x0 + x1) / 2)} ${f(bot + 1.2)} ${f(x1 + (k === sc - 1 ? 0.6 : 0))} ${bot - 0.8}`;
        }
        return (
          <g key={i}>
            <path d={d + 'Z'} fill={`url(#${id}-tree)`} />
            <path d={`M${tx} ${top + 0.5}L${tx - hw + 1} ${bot - 1}`} stroke="#fff" strokeOpacity={0.5} strokeWidth={0.6} strokeLinecap="round" />
            <path d={snow} stroke="#f4f8fc" strokeOpacity={0.9} strokeWidth={1.1} strokeLinecap="round" fill="none" />
          </g>
        );
      })}
      {/* garlands */}
      {tiers.map(([top, bot, hw], i) => {
        const y1 = top + (bot - top) * 0.55; const half = hw * 0.62;
        return <StringLights key={i} x1={tx - half} y1={y1 - 2} x2={tx + half} y2={y1 + 2.5} sag={2.5} n={4 + i} colors={bulbs.slice(i % 3)} r={r} />;
      })}
      <rect x={tx - 2.2} y={79} width={4.4} height={5} fill="#2a1a12" />
      {/* star */}
      <Glow id={`${id}-star`} x={tx} y={20.5} r={9} color="#ffd36b" o={0.75} />
      <path d={Array.from({ length: 10 }, (_, i) => {
        const ang = -Math.PI / 2 + (i * Math.PI) / 5; const rr = i % 2 ? 1.25 : 3;
        return `${i ? 'L' : 'M'}${f(tx + Math.cos(ang) * rr)} ${f(20.5 + Math.sin(ang) * rr)}`;
      }).join('') + 'Z'} fill="#ffe08a" />
      {/* presents */}
      <rect x={tx - 16} y={80} width={6} height={4.5} fill={a} /><rect x={tx - 13.4} y={80} width={0.9} height={4.5} fill="#ffd36b" />
      <rect x={tx + 9} y={79.5} width={5} height={5} fill={mix(b, '#fff', 0.15)} /><rect x={tx + 11.1} y={79.5} width={0.8} height={5} fill="#f4f8fc" />
      {/* snowbanks */}
      <path d="M0 84C18 79 30 82 46 80C66 77 80 83 100 82C122 81 140 78 160 81V100H0Z" fill={`url(#${id}-bank2)`} />
      <path d="M0 88C14 84 28 87 44 85C64 83 76 89 98 88C120 87 138 84 160 87V100H0Z" fill={`url(#${id}-bank)`} />
      <path d="M0 88C14 84 28 87 44 85C64 83 76 89 98 88C120 87 138 84 160 87" stroke="#fff" strokeWidth={0.6} fill="none" opacity={0.9} />
      <g fill="#fff">{Array.from({ length: 14 }, (_, i) => <circle key={i} cx={f(r.range(2, 158))} cy={f(r.range(88, 97))} r={0.28} opacity={0.9} />)}</g>
      {/* falling snow */}
      <g fill="#fff">
        {Array.from({ length: 46 }, (_, i) => {
          const z = r.next();
          return <circle key={i} cx={f(r.range(0, 160))} cy={f(r.range(0, 96))} r={f(0.25 + z * 0.85)} opacity={f(0.35 + z * 0.6)} />;
        })}
      </g>
      {Array.from({ length: 5 }, (_, i) => snowflake(r.range(8, 152), r.range(6, 70), r.range(1.8, 3.4), r.range(0.55, 0.85), i))}
    </>
  );
}

function burst(id: string, k: number, cx: number, cy: number, R: number, col: string, r: Rng, rays: number) {
  const gid = `${id}-b${k}`;
  const tip = mix(col, '#ffffff', 0.55);
  return (
    <g key={k}>
      <defs>
        <radialGradient id={gid} cx={cx} cy={cy} r={R} gradientUnits="userSpaceOnUse">
          <stop offset={0} stopColor={col} stopOpacity={0} />
          <stop offset={0.25} stopColor={tip} stopOpacity={0.95} />
          <stop offset={0.8} stopColor={col} stopOpacity={0.85} />
          <stop offset={1} stopColor={col} stopOpacity={0} />
        </radialGradient>
      </defs>
      <Glow id={`${gid}g`} x={cx} y={cy} r={R * 1.3} color={col} o={0.42} />
      {Array.from({ length: rays }, (_, i) => {
        const ang = (i / rays) * Math.PI * 2 + r.range(-0.06, 0.06);
        const L = R * r.range(0.78, 1);
        const c = Math.cos(ang); const s = Math.sin(ang);
        const droop = L * 0.12;
        const ex = cx + c * L; const ey = cy + s * L + droop;
        return (
          <g key={i}>
            <path d={`M${f(cx + c * R * 0.14)} ${f(cy + s * R * 0.14)}Q${f(cx + c * L * 0.6)} ${f(cy + s * L * 0.6 + droop * 0.15)} ${f(ex)} ${f(ey)}`}
              stroke={`url(#${gid})`} strokeWidth={0.5} fill="none" strokeLinecap="round" />
            <circle cx={f(ex)} cy={f(ey)} r={0.62} fill={tip} />
            {i % 3 === 0 && <><circle cx={f(ex)} cy={f(ey + 1.6)} r={0.34} fill={tip} opacity={0.6} /><circle cx={f(ex)} cy={f(ey + 3)} r={0.24} fill={tip} opacity={0.35} /></>}
          </g>
        );
      })}
      <circle cx={cx} cy={cy} r={1.3} fill="#fff" opacity={0.95} />
    </g>
  );
}

function Fireworks({ id, a, b, c, r, bright }: Ctx) {
  const cols = bright.length ? bright : ['#ffd86b', '#ffffff', '#7b5cff'];
  const dark = luminance(c) < 0.2 ? c : '#06070f';
  const buildings: ReactNode[] = [];
  const windows: ReactNode[] = [];
  let x = -2;
  while (x < 162) {
    const w = r.range(5, 12); const h = r.range(7, 24) * (x > 60 && x < 100 ? 1.25 : 1);
    buildings.push(<rect key={x} x={f(x)} y={f(100 - h)} width={f(w + 0.4)} height={f(h)} />);
    for (let wy = 100 - h + 2; wy < 98; wy += 2.2) for (let wx = x + 1.2; wx < x + w - 1; wx += 1.8) {
      if (r.next() < 0.22) windows.push(<rect key={`${wx}-${wy}`} x={f(wx)} y={f(wy)} width={0.7} height={0.9} opacity={f(r.range(0.35, 0.9))} />);
    }
    x += w;
  }
  return (
    <>
      <defs>
        <LinGrad id={`${id}-sky`} stops={[[0, mix(dark, '#000', 0.4)], [0.55, mix(b, dark, 0.82)], [1, mix(a, dark, 0.7)]]} />
        <LinGrad id={`${id}-trail`} stops={[[0, '#fff', 0.9], [1, '#fff', 0]]} />
      </defs>
      <rect width="160" height="100" fill={`url(#${id}-sky)`} />
      <Stars r={r} n={30} maxY={70} />
      {burst(id, 0, 112, 31, 25, cols[0], r, 30)}
      {burst(id, 1, 48, 24, 16, cols[1 % cols.length], r, 22)}
      {burst(id, 2, 76, 52, 10, cols[2 % cols.length], r, 16)}
      {burst(id, 3, 146, 64, 7, cols[1 % cols.length], r, 12)}
      {/* rockets on the way up */}
      <path d="M115 100Q113 75 112.4 58" stroke={`url(#${id}-trail)`} strokeWidth={0.5} fill="none" opacity={0.55} />
      <path d="M26 100Q28 80 30 62" stroke={`url(#${id}-trail)`} strokeWidth={0.55} fill="none" />
      <Glint x={30} y={61.5} s={1.6} color={mix(cols[0], '#fff', 0.4)} />
      {/* city */}
      <Glow id={`${id}-hz`} x={80} y={96} r={70} color={cols[0]} o={0.22} />
      <g fill="#04050a">{buildings}</g>
      <g fill="#ffd98a">{windows}</g>
    </>
  );
}

function Hearts({ id, a, b, c, r }: Ctx) {
  const light = mix(a, '#ffffff', 0.45);
  return (
    <>
      <defs>
        <LinGrad id={`${id}-sky`} stops={[[0, mix(c, '#000', 0.3)], [0.6, mix(b, c, 0.62)], [1, mix(a, c, 0.55)]]} />
        <LinGrad id={`${id}-h`} stops={[[0, light], [1, a]]} />
        <RadGrad id={`${id}-big`} stops={[[0, a, 0.55], [0.7, b, 0.25], [1, b, 0]]} />
        <LinGrad id={`${id}-sea`} stops={[[0, mix(b, '#000', 0.7)], [1, '#050205']]} />
      </defs>
      <rect width="160" height="100" fill={`url(#${id}-sky)`} />
      {Array.from({ length: 16 }, (_, i) => (
        <circle key={i} cx={f(r.range(0, 160))} cy={f(r.range(0, 72))} r={f(r.range(2.5, 9))} fill={r.pick([a, b, light])} opacity={f(r.range(0.06, 0.2))} />
      ))}
      {/* ocean */}
      <rect y={72} width={160} height={28} fill={`url(#${id}-sea)`} />
      <g stroke={light} strokeLinecap="round">
        {Array.from({ length: 12 }, (_, i) => {
          const y = 74 + i * 1.6; const w = r.range(4, 16) * (1 - i / 16);
          const x = 112 + r.range(-10, 10);
          return <line key={i} x1={f(x - w / 2)} x2={f(x + w / 2)} y1={f(y)} y2={f(y)} strokeWidth={0.35} opacity={f(0.5 - i * 0.03)} />;
        })}
      </g>
      {/* big glowing heart */}
      <Shape d={SHAPES.heart} x={114} y={40} s={30} fill={`url(#${id}-big)`} />
      <Shape d={SHAPES.heart} x={114} y={40} s={17} fill="none" stroke={light} strokeWidth={0.04} opacity={0.7} />
      <Shape d={SHAPES.heart} x={114} y={40} s={12} fill={`url(#${id}-h)`} opacity={0.95} />
      <path d="M108 33.5C109.5 31.8 111.8 31.6 113 33" stroke="#fff" strokeWidth={0.7} strokeLinecap="round" fill="none" opacity={0.75} />
      {/* floating hearts */}
      {Array.from({ length: 18 }, (_, i) => {
        const s = r.range(1.4, 4.6); const x = r.range(4, 156); const y = r.range(6, 80); const rot = r.range(-22, 22);
        const outline = i % 4 === 0;
        return outline
          ? <Shape key={i} d={SHAPES.heart} x={x} y={y} s={s} rot={rot} fill="none" stroke={light} strokeWidth={0.22 / s * 2} opacity={0.8} />
          : <Shape key={i} d={SHAPES.heart} x={x} y={y} s={s} rot={rot} fill={`url(#${id}-h)`} opacity={f(r.range(0.55, 0.95))} />;
      })}
      {/* pier rail + lights */}
      <StringLights x1={-2} y1={8} x2={70} y2={4} sag={8} n={9} colors={['#ffe0b0', light]} r={r} />
      <g fill="#090306">
        <rect y={84} width={160} height={1.2} />
        {Array.from({ length: 11 }, (_, i) => <rect key={i} x={i * 16 + 2} y={84} width={1.2} height={16} />)}
        <rect y={92} width={160} height={8} />
      </g>
    </>
  );
}

function Clover({ id, a, b, c, r }: Ctx) {
  const leafA = mix(a, '#ffffff', 0.25);
  const sham3 = shamrockPath(3);
  const sham4 = shamrockPath(4);
  return (
    <>
      <defs>
        <LinGrad id={`${id}-sky`} stops={[[0, mix(c, '#000', 0.2)], [0.65, mix(b, c, 0.55)], [1, mix(b, '#000', 0.25)]]} />
        <LinGrad id={`${id}-leaf`} x2={0.6} y2={1} stops={[[0, leafA], [1, mix(a, b, 0.55)]]} />
        <LinGrad id={`${id}-ray`} x2={1} y2={1} stops={[[0, a, 0.22], [1, a, 0]]} />
      </defs>
      <rect width="160" height="100" fill={`url(#${id}-sky)`} />
      {/* light rays */}
      <path d="M0 0L34 0L90 100L56 100Z" fill={`url(#${id}-ray)`} opacity={0.55} />
      <path d="M22 0L40 0L120 100L96 100Z" fill={`url(#${id}-ray)`} opacity={0.35} />
      <Glow id={`${id}-g`} x={118} y={40} r={40} color={a} o={0.38} />
      {/* far shamrocks */}
      {Array.from({ length: 9 }, (_, i) => (
        <Shape key={i} d={sham3} x={r.range(4, 156)} y={r.range(6, 70)} s={r.range(2.2, 4.4)} rot={r.range(-40, 40)} fill={a} opacity={f(r.range(0.18, 0.4))} />
      ))}
      {/* hills */}
      <path d="M0 78C30 70 60 74 90 76C120 78 140 70 160 72V100H0Z" fill={mix(b, '#000', 0.5)} />
      <path d="M0 86C26 80 56 84 84 86C112 88 136 82 160 84V100H0Z" fill={mix(b, '#000', 0.72)} />
      <g stroke={mix(a, '#000', 0.35)} strokeWidth={0.4} strokeLinecap="round">
        {Array.from({ length: 60 }, (_, i) => {
          const x = i * 2.7 + r.range(-1, 1); const y = 85.5 - Math.sin(x / 26) * 1.6;
          return <line key={i} x1={f(x)} y1={f(y)} x2={f(x + r.range(-1, 1))} y2={f(y - r.range(1.2, 3))} />;
        })}
      </g>
      {/* hero four-leaf */}
      <Shape d={sham4} x={118} y={40} s={20} rot={-12} fill={`url(#${id}-leaf)`} />
      <g transform="translate(118 40) rotate(-12)" stroke={mix(a, '#ffffff', 0.6)} strokeWidth={0.45} strokeLinecap="round" opacity={0.65}>
        {[45, -45, 135, -135].map((d) => {
          const ang = ((d - 90) * Math.PI) / 180;
          return <line key={d} x1={0} y1={0} x2={f(Math.cos(ang) * 9)} y2={f(Math.sin(ang) * 9)} />;
        })}
      </g>
      {/* mid shamrocks */}
      {Array.from({ length: 10 }, (_, i) => (
        <Shape key={i} d={sham3} x={r.range(4, 156)} y={r.range(8, 86)} s={r.range(3.2, 7)} rot={r.range(-50, 50)} fill={`url(#${id}-leaf)`} opacity={f(r.range(0.7, 1))} />
      ))}
      {Array.from({ length: 8 }, (_, i) => <Glint key={i} x={r.range(6, 154)} y={r.range(6, 82)} s={r.range(0.8, 1.8)} color="#ffd36b" o={r.range(0.6, 1)} />)}
    </>
  );
}

function blossom(x: number, y: number, s: number, col: string, id: string, key: number, rot: number) {
  return (
    <g key={key} transform={`translate(${f(x)} ${f(y)}) rotate(${f(rot)}) scale(${f(s)})`}>
      {Array.from({ length: 5 }, (_, i) => (
        <path key={i} d={SHAPES.petal} transform={`rotate(${i * 72}) translate(0 -0.55) scale(0.52)`} fill={`url(#${id}-pt)`} />
      ))}
      <circle r={0.28} fill="#ffd36b" />
      {Array.from({ length: 6 }, (_, i) => {
        const ang = (i / 6) * Math.PI * 2;
        return <circle key={i} cx={f(Math.cos(ang) * 0.42)} cy={f(Math.sin(ang) * 0.42)} r={0.07} fill={mix(col, '#a0204a', 0.4)} />;
      })}
    </g>
  );
}

function Petals({ id, a, b, c, r }: Ctx) {
  const pink = a; const deep = mix(a, '#c2185b', 0.45);
  return (
    <>
      <defs>
        <LinGrad id={`${id}-sky`} stops={[[0, mix(c, '#1a1430', 0.55)], [0.45, mix('#c97a9a', c, 0.5)], [0.72, mix('#ffcf9a', '#e8a0b4', 0.4)], [0.74, mix(b, c, 0.55)], [1, mix(c, '#000', 0.2)]]} />
        <RadGrad id={`${id}-pt`} stops={[[0, '#ffffff'], [0.55, pink], [1, deep]]} />
        <LinGrad id={`${id}-lake`} stops={[[0, mix('#ffcf9a', c, 0.55)], [1, mix(c, '#000', 0.3)]]} />
      </defs>
      <rect width="160" height="100" fill={`url(#${id}-sky)`} />
      <Glow id={`${id}-sun`} x={42} y={70} r={46} color="#ffd6a0" o={0.6} />
      <circle cx={42} cy={70} r={5} fill="#fff1d6" opacity={0.95} />
      {/* tree line + lake */}
      <path d={'M0 74' + Array.from({ length: 33 }, (_, i) => `Q${f(i * 5 + 2.5)} ${f(74 - r.range(2, 7))} ${f(i * 5 + 5)} 74`).join('') + 'V76H0Z'} fill={mix(b, '#000', 0.62)} />
      <rect y={75.5} width={160} height={24.5} fill={`url(#${id}-lake)`} />
      <g stroke="#ffe6c4" strokeLinecap="round">
        {Array.from({ length: 10 }, (_, i) => {
          const y = 77.5 + i * 1.9; const w = (14 - i) * r.range(0.8, 1.4);
          return <line key={i} x1={f(42 - w / 2)} x2={f(42 + w / 2)} y1={f(y)} y2={f(y)} strokeWidth={0.4} opacity={f(0.7 - i * 0.06)} />;
        })}
      </g>
      {/* branch */}
      <g stroke="#2a1a1f" strokeLinecap="round" fill="none">
        <path d="M168 -4C150 6 132 10 112 14C100 16 92 22 84 30" strokeWidth={2.4} />
        <path d="M128 11C124 20 118 26 110 30" strokeWidth={1.2} />
        <path d="M146 6C146 16 142 22 136 28" strokeWidth={1} />
        <path d="M104 17C98 12 92 10 86 11" strokeWidth={0.8} />
      </g>
      {[[112, 14, 4.6], [100, 19, 4], [88, 27, 3.6], [126, 13, 3.8], [118, 25, 3.4], [110, 30, 3], [136, 28, 3.6], [143, 15, 4.2], [88, 11, 3], [94, 24, 2.6], [152, 6, 3.6], [131, 20, 2.6]].map(([x, y, s], i) =>
        blossom(x, y, s, pink, id, i, r.range(0, 72)))}
      {Array.from({ length: 6 }, (_, i) => <circle key={i} cx={f(r.range(86, 150))} cy={f(r.range(8, 30))} r={0.9} fill={deep} />)}
      {/* falling petals */}
      {Array.from({ length: 20 }, (_, i) => (
        <Shape key={i} d={SHAPES.petal} x={r.range(4, 156)} y={r.range(18, 94)} s={r.range(0.9, 2.1)} rot={r.range(0, 360)} fill={`url(#${id}-pt)`} opacity={f(r.range(0.6, 0.95))} />
      ))}
    </>
  );
}

function Confetti({ id, a, b, c, r }: Ctx) {
  const cols = [a, b, c, '#ffffff', '#ff5fa2', '#7b5cff'];
  const cx = 118; const cy = 46; const R = 30;
  return (
    <>
      <defs>
        <LinGrad id={`${id}-sky`} stops={[[0, '#120a26'], [0.6, mix('#3a1a4a', a, 0.25)], [1, mix(a, '#2a1030', 0.45)]]} />
      </defs>
      <rect width="160" height="100" fill={`url(#${id}-sky)`} />
      <Stars r={r} n={14} maxY={50} />
      <Glow id={`${id}-wg`} x={cx} y={cy} r={46} color={b} o={0.3} />
      {/* ferris wheel */}
      <g stroke="#ffe2b0" fill="none" strokeLinecap="round">
        <circle cx={cx} cy={cy} r={R} strokeWidth={0.7} opacity={0.65} />
        <circle cx={cx} cy={cy} r={R * 0.84} strokeWidth={0.35} opacity={0.45} />
        <circle cx={cx} cy={cy} r={R * 0.2} strokeWidth={0.5} opacity={0.6} />
        {Array.from({ length: 16 }, (_, i) => {
          const ang = (i / 16) * Math.PI * 2;
          return <line key={i} x1={cx} y1={cy} x2={f(cx + Math.cos(ang) * R)} y2={f(cy + Math.sin(ang) * R)} strokeWidth={0.25} opacity={0.4} />;
        })}
        <path d={`M${cx} ${cy}L${cx - 13} 100M${cx} ${cy}L${cx + 13} 100`} stroke="#1a0f24" strokeWidth={1.4} opacity={1} />
      </g>
      {Array.from({ length: 32 }, (_, i) => {
        const ang = (i / 32) * Math.PI * 2; const col = cols[i % 3];
        return (
          <g key={i}>
            <circle cx={f(cx + Math.cos(ang) * R)} cy={f(cy + Math.sin(ang) * R)} r={1.8} fill={col} opacity={0.22} />
            <circle cx={f(cx + Math.cos(ang) * R)} cy={f(cy + Math.sin(ang) * R)} r={0.55} fill={mix(col, '#fff', 0.5)} />
          </g>
        );
      })}
      {Array.from({ length: 8 }, (_, i) => {
        const ang = (i / 8) * Math.PI * 2 + 0.2; const gx = cx + Math.cos(ang) * R; const gy = cy + Math.sin(ang) * R;
        return <rect key={i} x={f(gx - 1.6)} y={f(gy + 0.6)} width={3.2} height={2.6} rx={0.6} fill={cols[(i + 1) % 3]} opacity={0.9} />;
      })}
      {/* garlands */}
      <StringLights x1={-2} y1={6} x2={84} y2={10} sag={10} n={11} colors={[a, b, c, '#ffffff']} r={r} />
      <StringLights x1={-2} y1={22} x2={64} y2={18} sag={7} n={8} colors={[b, '#ff5fa2', c]} r={r} />
      {/* pier */}
      <g fill="#0b0614">
        <rect y={88} width={160} height={12} />
        <rect y={83} width={160} height={0.9} />
        {Array.from({ length: 14 }, (_, i) => <rect key={i} x={i * 12} y={83} width={0.9} height={6} />)}
      </g>
      {/* confetti */}
      {Array.from({ length: 46 }, (_, i) => {
        const x = r.range(0, 160); const y = r.range(0, 92); const rot = r.range(0, 180); const col = r.pick(cols);
        if (i % 7 === 0) {
          return <path key={i} d={`M${f(x)} ${f(y)}q1 -1.2 2 0t2 0t2 0`} stroke={col} strokeWidth={0.55} fill="none" strokeLinecap="round" transform={`rotate(${f(rot)} ${f(x)} ${f(y)})`} />;
        }
        const w = r.range(1.1, 2.2); const h = r.range(0.6, 1.2);
        return <rect key={i} x={f(x)} y={f(y)} width={f(w)} height={f(h)} fill={col} opacity={f(r.range(0.75, 1))} transform={`rotate(${f(rot)} ${f(x + w / 2)} ${f(y + h / 2)})`} />;
      })}
    </>
  );
}

function Rainbow({ id, r }: Ctx) {
  const bands = ['#ff4d4d', '#ff9a3d', '#ffd23f', '#3ddc84', '#4d8cff', '#9b5cff'];
  const cx = 100; const cy = 92; const R0 = 60;
  return (
    <>
      <defs>
        <LinGrad id={`${id}-sky`} stops={[[0, '#16123a'], [0.38, '#4a2a6a'], [0.62, '#c0507a'], [0.74, '#ffb070'], [0.745, '#3a2350'], [1, '#0c0a1e']]} />
        <linearGradient id={`${id}-fade`} x1="0" y1="0" x2="0" y2="100" gradientUnits="userSpaceOnUse">
          <stop offset={0.3} stopColor="#fff" stopOpacity={1} /><stop offset={0.74} stopColor="#fff" stopOpacity={0.15} />
        </linearGradient>
        <mask id={`${id}-m`}><rect width="160" height="100" fill={`url(#${id}-fade)`} /></mask>
      </defs>
      <rect width="160" height="100" fill={`url(#${id}-sky)`} />
      <Stars r={r} n={16} maxY={34} />
      <g mask={`url(#${id}-m)`} fill="none">
        <path d={`M${cx - R0 + 8} ${cy}A${R0 - 8} ${R0 - 8} 0 0 1 ${cx + R0 - 8} ${cy}`} stroke="#fff" strokeWidth={26} opacity={0.07} />
        {bands.map((col, i) => {
          const R = R0 - i * 3.3;
          return <path key={i} d={`M${cx - R} ${cy}A${R} ${R} 0 0 1 ${cx + R} ${cy}`} stroke={col} strokeWidth={3.45} opacity={0.7} />;
        })}
        <path d={`M${cx - R0 - 1.7} ${cy}A${R0 + 1.7} ${R0 + 1.7} 0 0 1 ${cx + R0 + 1.7} ${cy}`} stroke="#fff" strokeWidth={0.4} opacity={0.35} />
      </g>
      <Glow id={`${id}-sun`} x={34} y={74} r={42} color="#ffcf8a" o={0.75} />
      <path d="M25 74.5A9 9 0 0 1 43 74.5Z" fill="#fff4d8" />
      <g stroke="#ffd6a0" strokeLinecap="round">
        {Array.from({ length: 12 }, (_, i) => {
          const y = 76.5 + i * 1.7; const w = (18 - i) * r.range(0.6, 1.3);
          return <line key={i} x1={f(34 - w / 2)} x2={f(34 + w / 2)} y1={f(y)} y2={f(y)} strokeWidth={0.42} opacity={f(0.75 - i * 0.05)} />;
        })}
      </g>
      <path d="M0 92C30 89 70 90 100 91C126 92 144 90 160 89V100H0Z" fill="#1a1028" />
      {Array.from({ length: 12 }, (_, i) => <Glint key={i} x={r.range(50, 156)} y={r.range(10, 70)} s={r.range(0.6, 1.4)} color={bands[i % 6]} o={0.85} />)}
    </>
  );
}

function flame(x: number, base: number, w: number, h: number, lean: number) {
  return `M${f(x - w)} ${f(base)}C${f(x - w * 1.05)} ${f(base - h * 0.42)} ${f(x - w * 0.3 + lean * 0.4)} ${f(base - h * 0.62)} ${f(x + lean)} ${f(base - h)}`
    + `C${f(x + w * 0.38 + lean * 0.3)} ${f(base - h * 0.6)} ${f(x + w * 1.05)} ${f(base - h * 0.4)} ${f(x + w)} ${f(base)}Z`;
}

function Embers({ id, a, b, r }: Ctx) {
  const fx = 122; const base = 78;
  return (
    <>
      <defs>
        <LinGrad id={`${id}-sky`} stops={[[0, '#050409'], [0.45, '#0f0a0e'], [0.56, mix(b, '#0f0a0e', 0.75)], [0.57, '#0a0708'], [1, '#120a07']]} />
        <LinGrad id={`${id}-sand`} stops={[[0, mix(b, '#140d0a', 0.7)], [1, '#080504']]} />
      </defs>
      <rect width="160" height="100" fill={`url(#${id}-sky)`} />
      <Stars r={r} n={30} maxY={50} />
      <line x1={0} x2={160} y1={56.5} y2={56.5} stroke={a} strokeOpacity={0.18} strokeWidth={0.4} />
      <g stroke={a} strokeLinecap="round">
        {Array.from({ length: 8 }, (_, i) => {
          const y = 58 + i * 1.6; const w = (10 - i) * 1.4;
          return <line key={i} x1={f(fx - w / 2 + r.range(-3, 3))} x2={f(fx + w / 2 + r.range(-3, 3))} y1={f(y)} y2={f(y)} strokeWidth={0.4} opacity={f(0.35 - i * 0.035)} />;
        })}
      </g>
      <path d="M0 70C36 67 70 68 104 69C130 70 146 67 160 68V100H0Z" fill={`url(#${id}-sand)`} />
      <Glow id={`${id}-fg`} x={fx} y={base - 6} r={62} color={a} o={0.42} />
      <Glow id={`${id}-fg2`} x={fx} y={base - 4} r={22} color="#ffcf6b" o={0.45} />
      {/* rocks + logs */}
      {[[-13, 1.5, 4], [12, 1.2, 3.5], [-6, 2.6, 3], [6, 2.8, 3.2]].map(([dx, dy, s], i) => (
        <ellipse key={i} cx={fx + dx} cy={base + dy} rx={s} ry={s * 0.6} fill="#1a1210" stroke={a} strokeOpacity={0.25} strokeWidth={0.3} />
      ))}
      <rect x={fx - 12} y={base - 2.6} width={24} height={2.8} rx={1.4} fill="#2a170e" transform={`rotate(-14 ${fx} ${base})`} />
      <rect x={fx - 12} y={base - 2.6} width={24} height={2.8} rx={1.4} fill="#331c10" transform={`rotate(16 ${fx} ${base})`} />
      <path d={`M${fx - 10} ${base - 4}L${fx + 10} ${base + 1}`} stroke="#ffb86b" strokeOpacity={0.5} strokeWidth={0.3} transform={`rotate(-2 ${fx} ${base})`} />
      {/* flames */}
      <path d={flame(fx - 4, base - 1, 5.5, 20, -3) + flame(fx + 4, base - 1, 5, 17, 3) + flame(fx, base - 1, 7, 27, 1)} fill={mix(b, a, 0.25)} opacity={0.92} />
      <path d={flame(fx - 3, base - 1.4, 4, 15, -2) + flame(fx + 3.5, base - 1.4, 3.6, 13, 2) + flame(fx, base - 1.4, 5, 21, 0.5)} fill={a} />
      <path d={flame(fx - 1, base - 1.8, 3, 11, -1) + flame(fx + 1.6, base - 1.8, 2.6, 9, 1)} fill="#ffd36b" />
      <path d={flame(fx, base - 2, 1.8, 6.5, 0)} fill="#fff4cc" />
      {/* embers */}
      {Array.from({ length: 30 }, (_, i) => {
        const h = r.next(); const y = base - 18 - h * 60; const x = fx - 6 + r.range(-12, 12) * (1 + h * 1.8) + Math.sin(h * 9) * 4;
        const col = h < 0.3 ? '#ffe08a' : h < 0.65 ? a : mix(a, b, 0.6);
        const o = 0.95 - h * 0.7;
        return (
          <g key={i} opacity={f(o)}>
            <circle cx={f(x)} cy={f(y)} r={f(1.6 - h)} fill={col} opacity={0.25} />
            <circle cx={f(x)} cy={f(y)} r={f(0.55 - h * 0.25)} fill={mix(col, '#fff', 0.3)} />
            {i % 3 === 0 && <path d={`M${f(x)} ${f(y)}q${f(r.range(-1.5, 1.5))} 2 0 ${f(3.2)}`} stroke={col} strokeWidth={0.3} fill="none" opacity={0.6} />}
          </g>
        );
      })}
    </>
  );
}

function wheat(x: number, base: number, h: number, lean: number, s: number, key: number, fill: string, stroke: string) {
  const hx = x + lean; const hy = base - h;
  const grains: ReactNode[] = [];
  for (let i = 0; i < 7; i++) {
    const t = i / 7; const gx = hx - lean * 0.08 * t; const gy = hy + t * 9 * s;
    grains.push(<Shape key={`l${i}`} d={SHAPES.grain} x={gx - 0.9 * s} y={gy} s={1.25 * s} rot={-28} fill={fill} />);
    grains.push(<Shape key={`r${i}`} d={SHAPES.grain} x={gx + 0.9 * s} y={gy + 0.6 * s} s={1.25 * s} rot={28} fill={fill} />);
  }
  return (
    <g key={key}>
      <path d={`M${f(x)} ${base}Q${f(x + lean * 0.2)} ${f(base - h * 0.6)} ${f(hx)} ${f(hy + 9 * s)}`} stroke={stroke} strokeWidth={0.45 * s} fill="none" />
      <path d={`M${f(hx)} ${f(hy - 1)}L${f(hx + lean * 0.05)} ${f(hy + 8 * s)}`} stroke={stroke} strokeWidth={0.3 * s} />
      <path d={Array.from({ length: 5 }, (_, i) => `M${f(hx)} ${f(hy + i * 2 * s)}l${f(-3.6 * s)} ${f(-4.6 * s)}M${f(hx)} ${f(hy + i * 2 * s)}l${f(3.6 * s)} ${f(-4.6 * s)}`).join('')} stroke={stroke} strokeWidth={0.12 * s} opacity={0.8} />
      {grains}
    </g>
  );
}

function Harvest({ id, a, b, r }: Ctx) {
  const mx = 108; const my = 36; const MR = 19;
  return (
    <>
      <defs>
        <LinGrad id={`${id}-sky`} stops={[[0, '#0b0912'], [0.5, mix('#2a1a16', a, 0.12)], [0.8, mix(a, '#2a1a14', 0.55)], [1, mix(a, '#2a1a14', 0.4)]]} />
        <RadGrad id={`${id}-moon`} cx={0.42} cy={0.4} r={0.62} stops={[[0, '#fff0c8'], [0.55, mix('#ffd88a', a, 0.35)], [1, mix(a, b, 0.25)]]} />
      </defs>
      <rect width="160" height="100" fill={`url(#${id}-sky)`} />
      <Stars r={r} n={24} maxY={50} />
      <Glow id={`${id}-halo`} x={mx} y={my} r={56} color={a} o={0.42} />
      <circle cx={mx} cy={my} r={MR} fill={`url(#${id}-moon)`} />
      <g fill={b} opacity={0.16}>
        <circle cx={mx - 6} cy={my - 5} r={3.6} /><circle cx={mx + 7} cy={my + 3} r={4.6} /><circle cx={mx - 2} cy={my + 9} r={2.4} />
        <circle cx={mx + 4} cy={my - 9} r={2} /><circle cx={mx - 11} cy={my + 4} r={1.8} />
      </g>
      {/* birds */}
      <g stroke="#140c08" strokeWidth={0.5} fill="none" strokeLinecap="round">
        <path d="M96 30q2 -1.6 4 0q2 -1.6 4 0" /><path d="M110 24q1.5 -1.2 3 0q1.5 -1.2 3 0" /><path d="M118 33q1.2 -1 2.4 0q1.2 -1 2.4 0" />
      </g>
      {/* hills + bales */}
      <path d="M0 70C28 64 56 68 82 69C110 70 136 63 160 66V100H0Z" fill="#24150d" />
      {[[36, 67.2, 2.6], [44, 67.6, 2.2], [130, 64.8, 2.4]].map(([x, y, s], i) => (
        <g key={i}><circle cx={x} cy={y} r={s} fill={mix(a, '#24150d', 0.45)} /><circle cx={x} cy={y} r={s * 0.55} fill="none" stroke={mix(a, '#24150d', 0.2)} strokeWidth={0.3} /></g>
      ))}
      <path d="M0 78C32 73 66 76 96 77C124 78 144 74 160 75V100H0Z" fill="#160c07" />
      {/* lit wheat (back) */}
      {Array.from({ length: 18 }, (_, i) => wheat(i * 9 + r.range(-2, 2), 104, r.range(26, 34), r.range(-3, 4), 0.75, i, mix(a, '#8a5a2b', 0.35), mix(a, '#5a3a1a', 0.5)))}
      {/* silhouettes (front) */}
      {Array.from({ length: 12 }, (_, i) => wheat(i * 14 + r.range(-3, 3) - 4, 106, r.range(18, 30), r.range(-4, 5), 1.05, 100 + i, '#0b0603', '#0b0603'))}
    </>
  );
}

function deadTree(r: Rng, x: number, y: number) {
  const segs: ReactNode[] = [];
  const grow = (x0: number, y0: number, ang: number, len: number, w: number, depth: number) => {
    const x1 = x0 + Math.cos(ang) * len; const y1 = y0 + Math.sin(ang) * len;
    const mxp = (x0 + x1) / 2 + r.range(-len, len) * 0.18; const myp = (y0 + y1) / 2 + r.range(-len, len) * 0.18;
    segs.push(<path key={segs.length} d={`M${f(x0)} ${f(y0)}Q${f(mxp)} ${f(myp)} ${f(x1)} ${f(y1)}`} strokeWidth={f(w)} />);
    if (depth <= 0 || len < 2) return;
    const n = depth > 3 ? 2 : r.next() < 0.6 ? 2 : 3;
    for (let i = 0; i < n; i++) grow(x1, y1, ang + r.range(-0.75, 0.75) - (i === 0 ? 0.25 : -0.25), len * r.range(0.62, 0.78), w * 0.62, depth - 1);
  };
  grow(x, y, -Math.PI / 2 - 0.12, 20, 3.6, 5);
  grow(x, y - 12, -Math.PI + 0.55, 14, 1.8, 4);
  return <g stroke="#050308" fill="none" strokeLinecap="round">{segs}</g>;
}

function Bats({ id, a, b, r }: Ctx) {
  const mx = 98; const my = 32;
  return (
    <>
      <defs>
        <LinGrad id={`${id}-sky`} stops={[[0, mix(b, '#000', 0.82)], [0.5, mix(b, '#000', 0.6)], [0.85, mix(a, '#2a0f30', 0.55)], [1, mix(a, '#1a0a20', 0.45)]]} />
        <RadGrad id={`${id}-moon`} cx={0.4} cy={0.38} r={0.65} stops={[[0, '#fff3dc'], [0.6, '#ffd9a0'], [1, mix(a, '#ffd9a0', 0.4)]]} />
        <RadGrad id={`${id}-pump`} cx={0.4} cy={0.35} r={0.7} stops={[[0, mix(a, '#fff', 0.25)], [1, mix(a, '#5a1a00', 0.45)]]} />
        <LinGrad id={`${id}-fog`} x2={1} y2={0} stops={[[0, '#c9b6ff', 0], [0.5, '#c9b6ff', 0.22], [1, '#c9b6ff', 0]]} />
      </defs>
      <rect width="160" height="100" fill={`url(#${id}-sky)`} />
      <Stars r={r} n={22} maxY={60} />
      <Glow id={`${id}-halo`} x={mx} y={my} r={52} color={a} o={0.4} />
      <circle cx={mx} cy={my} r={17} fill={`url(#${id}-moon)`} />
      <g fill={mix(a, '#8a4a1a', 0.5)} opacity={0.18}><circle cx={mx - 5} cy={my - 4} r={3} /><circle cx={mx + 6} cy={my + 4} r={3.8} /><circle cx={mx - 3} cy={my + 8} r={1.8} /></g>
      <ellipse cx={mx + 6} cy={my + 6} rx={26} ry={2.2} fill={mix(b, '#000', 0.65)} opacity={0.55} />
      <ellipse cx={mx - 10} cy={my + 11} rx={18} ry={1.6} fill={mix(b, '#000', 0.65)} opacity={0.45} />
      {/* bats */}
      {[[92, 30, 5.2, -8], [112, 22, 3.4, 10], [76, 18, 2.6, -14], [126, 40, 2.2, 6], [60, 30, 1.8, 12], [104, 46, 1.6, -6], [138, 14, 2, -10], [48, 14, 1.3, 8]].map(([x, y, s, rot], i) => (
        <Shape key={i} d={SHAPES.bat} x={x} y={y} s={s} rot={rot} fill="#07040b" />
      ))}
      {/* ground, graves, tree */}
      <path d="M0 80C30 74 64 77 90 79C118 81 140 76 160 77V100H0Z" fill="#0b0712" />
      <g fill="#120c1a" stroke={mix(b, '#fff', 0.2)} strokeOpacity={0.25} strokeWidth={0.3}>
        <path d="M22 84V77a4 4 0 0 1 8 0V84Z" /><path d="M38 82V76.5a3.2 3.2 0 0 1 6.4 0V82Z" />
        <path d="M86 84v-9h-2.5v-2h2.5v-2.4h2v2.4h2.5v2h-2.5v9Z" /><path d="M120 82V77a3.4 3.4 0 0 1 6.8 0V82Z" />
      </g>
      {deadTree(r, 148, 84)}
      <path d="M0 86C30 82 70 85 100 86C130 87 146 83 160 84V100H0Z" fill="#06040a" />
      <rect y={78} width={160} height={6} fill={`url(#${id}-fog)`} />
      <rect x={-30} y={84} width={130} height={5} fill={`url(#${id}-fog)`} opacity={0.8} />
      {/* jack-o-lantern */}
      <Glow id={`${id}-jg`} x={128} y={84} r={18} color={a} o={0.5} />
      <g transform="translate(128 84)">
        <ellipse cx={-2.6} cy={0} rx={3.6} ry={4} fill={`url(#${id}-pump)`} />
        <ellipse cx={2.6} cy={0} rx={3.6} ry={4} fill={`url(#${id}-pump)`} />
        <ellipse cx={0} cy={0} rx={3.8} ry={4.3} fill={`url(#${id}-pump)`} />
        <path d="M-0.4 -4C-0.5 -5.6 0.4 -6.4 1.4 -6.6" stroke="#3a4a1a" strokeWidth={0.8} fill="none" strokeLinecap="round" />
        <path d="M-3.4 -1.2L-1.6 -2.4L-1.2 -0.6ZM3.4 -1.2L1.6 -2.4L1.2 -0.6ZM-3.6 1L-2.4 1.6L-1.4 1.1L-0.4 1.8L0.6 1.1L1.6 1.7L2.6 1.1L3.6 1L2.2 3.1L-2.2 3.1Z" fill="#ffd36b" />
      </g>
    </>
  );
}

function Leaves({ id, a, b, r }: Ctx) {
  const cols = [a, b, '#e8b04a', '#b8401a', '#f2c46b', mix(a, '#8a2a10', 0.4)];
  return (
    <>
      <defs>
        <LinGrad id={`${id}-sky`} stops={[[0, '#160c08'], [0.42, mix(a, '#1a0f0a', 0.62)], [0.68, mix('#ffcf8a', a, 0.35)], [1, mix(a, '#1a0f0a', 0.5)]]} />
      </defs>
      <rect width="160" height="100" fill={`url(#${id}-sky)`} />
      <Glow id={`${id}-sun`} x={46} y={66} r={58} color="#ffd59a" o={0.6} />
      {/* back canopy */}
      <g fill={mix(b, '#000', 0.48)}>
        {Array.from({ length: 22 }, (_, i) => <circle key={i} cx={f(i * 7.6 + r.range(-2, 2))} cy={f(70 - r.range(0, 7))} r={f(r.range(5, 8))} />)}
        <rect y={68} width={160} height={10} />
      </g>
      {/* front pines */}
      <path d={Array.from({ length: 9 }, (_, i) => pine(i * 19 + r.range(-4, 4) + (i > 4 ? 18 : 0), 86, r.range(20, 30), r.range(6, 8), 4)).join('')} fill="#0c0705" />
      {/* cabin */}
      <g transform="translate(110 66)">
        <path d="M-12 20V6L0 -3L12 6V20Z" fill="#0f0806" />
        <path d="M-14 7L0 -4.5L14 7" stroke="#1a0f0a" strokeWidth={1.6} fill="none" strokeLinejoin="round" />
        <rect x={6} y={-6} width={3} height={7} fill="#0f0806" />
        <Glow id={`${id}-win`} x={-4} y={11} r={10} color="#ffc56b" o={0.6} />
        <rect x={-7} y={8} width={6} height={5.5} fill="#ffd27a" />
        <path d="M-4 8v5.5M-7 10.75h6" stroke="#5a2a10" strokeWidth={0.5} />
        <rect x={3} y={10} width={4} height={10} fill="#1a0e08" />
        {[0, 1, 2, 3].map((i) => <circle key={i} cx={7.5 + i * 1.6 + Math.sin(i) * 1.2} cy={-9 - i * 4} r={1.6 + i * 0.9} fill="#d8c8b8" opacity={0.12 - i * 0.02} />)}
      </g>
      <path d="M0 88C36 85 70 87 104 87C130 87 146 85 160 86V100H0Z" fill="#090403" />
      {/* leaves */}
      {Array.from({ length: 20 }, (_, i) => {
        const s = r.range(2.2, 5.4); const x = r.range(4, 156); const y = r.range(4, 92); const rot = r.range(-60, 60);
        const col = r.pick(cols);
        return (
          <g key={i} opacity={f(r.range(0.78, 1))}>
            <Shape d={SHAPES.maple} x={x} y={y} s={s} rot={rot} fill={col} />
            <Shape d="M0 0.95L0-0.7M0 0.1L0.55-0.3M0 0.1L-0.55-0.3M0 0.35L0.5 0.12M0 0.35L-0.5 0.12" x={x} y={y} s={s} rot={rot} stroke={mix(col, '#000', 0.4)} strokeWidth={0.07} fill="none" />
          </g>
        );
      })}
      <Shape d={SHAPES.maple} x={8} y={14} s={10} rot={-30} fill={a} opacity={0.32} />
      <Shape d={SHAPES.maple} x={150} y={90} s={9} rot={40} fill={b} opacity={0.4} />
    </>
  );
}

function Sparks({ id, a, b, c, r, bright }: Ctx) {
  const cols = bright.length ? bright : [a, '#ffffff'];
  return (
    <>
      <defs><LinGrad id={`${id}-sky`} stops={[[0, mix(c, '#000', 0.5)], [0.6, mix(b, '#05060a', 0.75)], [1, mix(a, '#05060a', 0.7)]]} /></defs>
      <rect width="160" height="100" fill={`url(#${id}-sky)`} />
      <Stars r={r} n={30} maxY={90} />
      {Array.from({ length: 5 }, (_, i) => {
        const y = r.range(10, 80);
        return <line key={i} x1={-10} y1={f(y + 20)} x2={170} y2={f(y - 20)} stroke={cols[i % cols.length]} strokeWidth={0.35} opacity={0.18} />;
      })}
      <Glow id={`${id}-g`} x={112} y={40} r={42} color={cols[0]} o={0.4} />
      {Array.from({ length: 16 }, (_, i) => <Glint key={i} x={r.range(6, 154)} y={r.range(6, 90)} s={i === 0 ? 7 : r.range(0.8, 2.6)} color={cols[i % cols.length]} o={r.range(0.6, 1)} />)}
    </>
  );
}

const SCENES: Record<string, (c: Ctx) => ReactNode> = {
  snow: Snow, fireworks: Fireworks, hearts: Hearts, clover: Clover, petals: Petals, confetti: Confetti,
  rainbow: Rainbow, embers: Embers, harvest: Harvest, bats: Bats, leaves: Leaves, sparks: Sparks,
};

function HolidayArt({ th, className }: { th: ThemeDef; className?: string }) {
  const uid = useId().replace(/[^a-zA-Z0-9]/g, '');
  const pal = (th.palette as string[]) || [];
  const [a = '#3fe0ff', b = '#2a3340', c = '#0b0d10'] = pal;
  const body = useMemo(() => {
    const Scene = SCENES[th.decor || ''] || Sparks;
    const bright = [a, b, c].filter((x) => luminance(x) > 0.22);
    return <Scene id={uid} a={a} b={b} c={c} r={seeded(`${th.id}:${th.decor}`)} bright={bright} />;
  }, [th.id, th.decor, a, b, c, uid]);
  return (
    <svg viewBox="0 0 160 100" preserveAspectRatio="xMidYMid slice" className={className} aria-hidden>
      {body}
      <Finish id={uid} />
    </svg>
  );
}

/** Dark, palette-tinted backdrop for holiday swatches (some palettes are light, e.g. Christmas' white) */
export function holidaySwatch(p?: string[]) {
  const [a = '#3fe0ff', b = '#2a3340'] = p || [];
  return {
    background: `radial-gradient(90% 80% at 75% 20%, ${rgba(a, 0.75)} 0%, ${rgba(a, 0)} 62%), linear-gradient(155deg, ${mix(b, '#05060a', 0.55)} 0%, #05060a 85%)`,
  };
}

export default memo(HolidayArt);
