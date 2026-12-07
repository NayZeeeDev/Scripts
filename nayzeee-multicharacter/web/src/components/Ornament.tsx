// Holiday hover ornaments (contract §14). One shared layer draws a single ornament next to whichever opted-in
// surface is hovered, so nothing is clipped by scroll containers / clip-paths and it never gets cluttered.
//
//   const orn = useOrnament('right', 'lg', 'char-1');
//   <div ref={orn.ref} className={cx('relative ...', orn.cls)} />
//
// The hook only attaches native mouseenter/leave listeners + `data-orn*` attributes; when no holiday skin is
// active the layer renders nothing and `.skin` has no styles, so opting in is free.
import { memo, useEffect, useMemo, useRef, useState, type CSSProperties, type ReactNode } from 'react';
import { create } from 'zustand';
import { useSkin } from '../lib/store';
import { SHAPES, mix, shamrockPath, transformPath } from '../lib/seasonal';
const cx = (...a: (string | false | null | undefined)[]) => a.filter(Boolean).join(' ');

export type OrnPlace = 'right' | 'left' | 'top' | 'top-right' | 'top-left';
export type OrnSize = 'sm' | 'md' | 'lg';
const PX: Record<OrnSize, number> = { sm: 30, md: 42, lg: 60 };

interface OrnState { el: HTMLElement | null; seq: number; out: boolean }
const useOrn = create<OrnState>(() => ({ el: null, seq: 0, out: false }));
let outT: number | undefined;

function blocked(el: HTMLElement) {
  return el.matches(':disabled, [aria-disabled="true"], [data-orn-off]');
}

export function ornEnter(el: HTMLElement) {
  if (blocked(el)) return;
  window.clearTimeout(outT);
  const st = useOrn.getState();
  if (st.el === el && !st.out) return;
  useOrn.setState({ el, seq: st.seq + 1, out: false });
}

export function ornLeave(el: HTMLElement) {
  const st = useOrn.getState();
  if (st.el !== el || el.classList.contains('force-hover')) return;
  useOrn.setState({ out: true });
  window.clearTimeout(outT);
  outT = window.setTimeout(() => { if (useOrn.getState().out) useOrn.setState({ el: null, out: false }); }, 170);
}

/** Opt a surface into the holiday skin + hover ornament. Stable across renders. */
export function useOrnament(place: OrnPlace = 'right', size: OrnSize = 'md', id?: string) {
  return useMemo(() => {
    let el: HTMLElement | null = null;
    const enter = () => el && ornEnter(el);
    const leave = () => el && ornLeave(el);
    const ref = (n: HTMLElement | null) => {
      if (el) {
        el.removeEventListener('mouseenter', enter);
        el.removeEventListener('mouseleave', leave);
        if (useOrn.getState().el === el) useOrn.setState({ el: null, out: false });
      }
      el = n;
      if (el) {
        el.dataset.ornPlace = place;
        el.dataset.ornSize = size;
        if (id) el.dataset.orn = id;
        el.addEventListener('mouseenter', enter);
        el.addEventListener('mouseleave', leave);
      }
    };
    return { ref, cls: 'skin' };
  }, [place, size, id]);
}

/** Dev / screenshots: pin the hover state on `[data-orn=id]` (adds `.force-hover`). */
export function forceHover(id: string): boolean {
  const el = document.querySelector<HTMLElement>(`[data-orn="${id}"]`);
  if (!el) return false;
  document.querySelectorAll('.force-hover').forEach((x) => x.classList.remove('force-hover'));
  el.classList.add('force-hover');
  useOrn.setState({ el, seq: useOrn.getState().seq + 1, out: false });
  return true;
}

// ── art ─────────────────────────────────────────────────────────────────────
interface Pal { a: string; b: string; c: string }
const P = (d: string, s: number, x = 32, y = 32, rot = 0) => transformPath(d, s, rot, x, y);
const shine = (x: number, y: number, rx: number, ry: number, rot = -30) => (
  <ellipse cx={x} cy={y} rx={rx} ry={ry} fill="#fff" opacity={0.55} transform={`rotate(${rot} ${x} ${y})`} />
);

function Heart({ pal, uid }: { pal: Pal; uid: string }) {
  return (
    <svg viewBox="0 0 64 64">
      <defs>
        <linearGradient id={`${uid}h`} x1="0" y1="0" x2=".4" y2="1">
          <stop offset="0" stopColor={mix(pal.a, '#ffffff', 0.45)} />
          <stop offset=".5" stopColor={pal.a} />
          <stop offset="1" stopColor={pal.b} />
        </linearGradient>
      </defs>
      <path d={P(SHAPES.heart, 27, 32, 33)} fill={`url(#${uid}h)`} stroke={mix(pal.a, '#ffffff', 0.6)} strokeOpacity=".55" strokeWidth="1" />
      {shine(20, 20, 6, 3.2, -38)}
      <circle cx="44" cy="18" r="1.6" fill="#fff" opacity=".7" />
    </svg>
  );
}

function Bauble({ pal, uid }: { pal: Pal; uid: string }) {
  const red = pal.a; const green = pal.b;
  return (
    <svg viewBox="0 0 64 64">
      <defs>
        <radialGradient id={`${uid}b`} cx=".36" cy=".32" r=".75">
          <stop offset="0" stopColor={mix(red, '#ffffff', 0.5)} />
          <stop offset=".45" stopColor={red} />
          <stop offset="1" stopColor={mix(red, '#000000', 0.55)} />
        </radialGradient>
        <linearGradient id={`${uid}c`} x1="0" x2="1"><stop offset="0" stopColor="#8a6a24" /><stop offset=".5" stopColor="#f3d58a" /><stop offset="1" stopColor="#8a6a24" /></linearGradient>
      </defs>
      <line x1="32" y1="0" x2="32" y2="16" stroke="#e8edf2" strokeOpacity=".55" strokeWidth=".9" />
      <path d="M29 16.5a3 3 0 0 1 6 0" fill="none" stroke="#f3d58a" strokeWidth="1.2" />
      <rect x="27.5" y="17" width="9" height="5" rx="1" fill={`url(#${uid}c)`} />
      <circle cx="32" cy="39" r="18" fill={`url(#${uid}b)`} />
      <path d="M14.6 36.5q17.4 6 34.8 0" fill="none" stroke={green} strokeWidth="2.4" opacity=".9" />
      <path d="M15 42.4q17 6 34 0" fill="none" stroke="#f3d58a" strokeWidth="1" opacity=".8" />
      {[19, 25, 32, 39, 45].map((x, i) => <circle key={i} cx={x} cy={39.6 + Math.sin(i) * 0.6 + (i % 2 ? 1.6 : 0.2)} r=".9" fill="#fff" opacity=".85" />)}
      {shine(25, 31, 5, 2.6, -35)}
    </svg>
  );
}

function Snowflake({ color = '#eaf4ff' }: { color?: string }) {
  return (
    <svg viewBox="-10 -10 20 20">
      <g stroke={color} strokeWidth="1.3" strokeLinecap="round" fill="none">
        {[0, 60, 120].map((r) => <path key={r} d="M0-8V8M-2.6-5.8 0-3.6 2.6-5.8M-2.6 5.8 0 3.6 2.6 5.8" transform={`rotate(${r})`} />)}
      </g>
    </svg>
  );
}

function Burst({ pal }: { pal: Pal }) {
  const cols = [pal.a, mix(pal.a, '#ffffff', 0.5), pal.b];
  return (
    <svg viewBox="0 0 64 64">
      <circle cx="32" cy="32" r="16" fill={pal.a} opacity=".16" />
      <g strokeLinecap="round">
        {Array.from({ length: 12 }, (_, i) => {
          const an = (i / 12) * Math.PI * 2; const r1 = 8; const r2 = i % 2 ? 20 : 26;
          return <line key={i} className="orn-ray" style={{ animationDelay: `${i * 12}ms` }} x1={32 + Math.cos(an) * r1} y1={32 + Math.sin(an) * r1} x2={32 + Math.cos(an) * r2} y2={32 + Math.sin(an) * r2} stroke={cols[i % 3]} strokeWidth={i % 2 ? 1.6 : 2.2} />;
        })}
      </g>
      {Array.from({ length: 12 }, (_, i) => {
        const an = ((i + 0.5) / 12) * Math.PI * 2;
        return <circle key={i} cx={32 + Math.cos(an) * 29} cy={32 + Math.sin(an) * 29} r="1.1" fill={cols[(i + 1) % 3]} />;
      })}
      <path d={P(SHAPES.glint, 7)} fill="#fff" />
    </svg>
  );
}

function Shamrock({ pal, uid }: { pal: Pal; uid: string }) {
  return (
    <svg viewBox="0 0 64 64">
      <defs>
        <linearGradient id={`${uid}s`} x1="0" y1="0" x2=".3" y2="1">
          <stop offset="0" stopColor={mix(pal.a, '#ffffff', 0.35)} />
          <stop offset="1" stopColor={pal.b} />
        </linearGradient>
      </defs>
      <path d={P(shamrockPath(3), 26, 32, 30)} fill={`url(#${uid}s)`} stroke={mix(pal.a, '#ffffff', 0.55)} strokeOpacity=".45" strokeWidth=".8" />
      {shine(24, 15, 3.6, 1.8, -30)}
    </svg>
  );
}

function Blossom({ pal }: { pal: Pal }) {
  const pink = pal.a;
  return (
    <svg viewBox="0 0 64 64">
      {[0, 72, 144, 216, 288].map((r) => (
        <path key={r} d={transformPath(SHAPES.petal, 12, (r * Math.PI) / 180, 32 + Math.sin((r * Math.PI) / 180) * 13, 32 - Math.cos((r * Math.PI) / 180) * 13)}
          fill={mix(pink, '#ffffff', 0.25)} stroke={mix(pink, '#c2357a', 0.4)} strokeOpacity=".5" strokeWidth=".7" />
      ))}
      <circle cx="32" cy="32" r="5.5" fill={mix(pink, '#c2357a', 0.55)} />
      {[0, 60, 120, 180, 240, 300].map((r) => <circle key={r} cx={32 + Math.cos((r * Math.PI) / 180) * 6.5} cy={32 + Math.sin((r * Math.PI) / 180) * 6.5} r="1.2" fill="#ffe27a" />)}
    </svg>
  );
}

function Petal({ color }: { color: string }) {
  return <svg viewBox="-10 -10 20 20"><path d={transformPath(SHAPES.petal, 8, 0.4)} fill={color} /></svg>;
}

function Popper({ pal, uid }: { pal: Pal; uid: string }) {
  return (
    <svg viewBox="0 0 64 64">
      <defs>
        <linearGradient id={`${uid}p`} x1="0" x2="1"><stop offset="0" stopColor={mix(pal.a, '#000000', 0.25)} /><stop offset=".5" stopColor={mix(pal.a, '#ffffff', 0.2)} /><stop offset="1" stopColor={mix(pal.a, '#000000', 0.3)} /></linearGradient>
        <clipPath id={`${uid}k`}><path d="M10 56 22 22 44 44Z" /></clipPath>
      </defs>
      <path d="M10 56 22 22 44 44Z" fill={`url(#${uid}p)`} />
      <g clipPath={`url(#${uid}k)`} stroke={pal.b} strokeWidth="3.2" opacity=".9">
        <line x1="4" y1="34" x2="34" y2="64" /><line x1="10" y1="24" x2="44" y2="58" />
      </g>
      <ellipse cx="33" cy="33" rx="15.6" ry="4" transform="rotate(45 33 33)" fill={mix(pal.a, '#000000', 0.45)} />
      {[[44, 14, pal.b, 20], [52, 24, pal.c, -30], [36, 8, '#ffffff', 50], [55, 9, pal.a, 10]].map(([x, y, c, r], i) => (
        <rect key={i} x={(x as number) - 2.4} y={(y as number) - 1.2} width="4.8" height="2.4" rx=".6" fill={c as string} transform={`rotate(${r} ${x} ${y})`} />
      ))}
    </svg>
  );
}

function RainbowArc() {
  const cols = ['#ff5f5f', '#ff9f43', '#ffd23f', '#3ddc84', '#3d8bff', '#8b6cf6'];
  return (
    <svg viewBox="0 0 64 64">
      {cols.map((c, i) => {
        const r = 26 - i * 3.4;
        return <path key={c} className="orn-arc" style={{ animationDelay: `${i * 30}ms` }} d={`M${32 - r} 46A${r} ${r} 0 0 1 ${32 + r} 46`} fill="none" stroke={c} strokeWidth="3" strokeLinecap="round" pathLength={1} />;
      })}
      <ellipse cx="8" cy="47" rx="7" ry="3.6" fill="#fff" opacity=".85" /><ellipse cx="56" cy="47" rx="7" ry="3.6" fill="#fff" opacity=".85" />
      <path d={P(SHAPES.glint, 4.5, 50, 16)} fill="#fff" />
    </svg>
  );
}

function Flame({ pal, uid }: { pal: Pal; uid: string }) {
  return (
    <svg viewBox="0 0 64 64">
      <defs>
        <radialGradient id={`${uid}g`} cx=".5" cy=".7" r=".5"><stop offset="0" stopColor={pal.a} stopOpacity=".55" /><stop offset="1" stopColor={pal.a} stopOpacity="0" /></radialGradient>
        <linearGradient id={`${uid}f`} x1="0" y1="1" x2="0" y2="0"><stop offset="0" stopColor={pal.b} /><stop offset=".6" stopColor={pal.a} /><stop offset="1" stopColor="#ffe7a8" /></linearGradient>
      </defs>
      <circle cx="32" cy="42" r="26" fill={`url(#${uid}g)`} />
      <g className="orn-flicker">
        <path d="M32 6C40 20 48 26 47 40a15 15 0 0 1-30 0c0-8 5-11 6-18 3 5 5 6 7 6-2-8 0-15 2-22Z" fill={`url(#${uid}f)`} />
        <path d="M32 28c4 6 8 9 7 15a7 7 0 0 1-14 0c0-4 3-6 4-9 1 2 2 3 3 3-1-3-1-6 0-9Z" fill="#fff3c8" opacity=".9" />
      </g>
    </svg>
  );
}

function Star({ pal }: { pal: Pal }) {
  return (
    <svg viewBox="0 0 64 64">
      <circle cx="32" cy="32" r="14" fill={pal.a} opacity=".2" />
      <path d={P(SHAPES.glint, 24)} fill={mix(pal.a, '#ffffff', 0.55)} />
      <path d={P(SHAPES.glint, 12, 32, 32, Math.PI / 4)} fill="#fff" opacity=".8" />
      <circle cx="32" cy="32" r="3" fill="#fff" />
    </svg>
  );
}

function Leaf({ color, uid }: { color: string; uid: string }) {
  return (
    <svg viewBox="0 0 64 64">
      <defs>
        <linearGradient id={`${uid}l`} x1="0" y1="0" x2="1" y2="1"><stop offset="0" stopColor={mix(color, '#ffe0a0', 0.35)} /><stop offset="1" stopColor={mix(color, '#5a1f0a', 0.35)} /></linearGradient>
      </defs>
      <path d={P(SHAPES.maple, 27, 32, 31)} fill={`url(#${uid}l)`} stroke={mix(color, '#3a1406', 0.5)} strokeOpacity=".5" strokeWidth=".8" />
      <path d="M32 31V58M32 40 22 30M32 40 42 30M32 48 18 44M32 48 46 44" stroke={mix(color, '#3a1406', 0.55)} strokeOpacity=".55" strokeWidth=".9" fill="none" />
    </svg>
  );
}

function Bat({ pal, small, uid = 'bat' }: { pal: Pal; small?: boolean; uid?: string }) {
  return (
    <svg viewBox="0 0 64 64">
      {!small && (
        <>
          <defs>
            <radialGradient id={`${uid}m`} cx=".42" cy=".38" r=".62">
              <stop offset="0" stopColor={mix(pal.a, '#fff3d0', 0.55)} /><stop offset=".7" stopColor={pal.a} /><stop offset="1" stopColor={mix(pal.a, '#7a2a00', 0.4)} />
            </radialGradient>
          </defs>
          <circle cx="36" cy="27" r="19" fill={`url(#${uid}m)`} />
          <circle cx="29" cy="22" r="2.6" fill="#000" opacity=".08" /><circle cx="42" cy="33" r="3.6" fill="#000" opacity=".07" /><circle cx="40" cy="19" r="1.6" fill="#000" opacity=".08" />
        </>
      )}
      <g className="orn-flap">
        <path d={P(SHAPES.bat, small ? 28 : 31, 32, small ? 34 : 38)} fill="#0d0714" stroke={small ? pal.b : '#000'} strokeOpacity=".8" strokeWidth=".9" />
      </g>
      {!small && <><circle cx="30.4" cy="34.6" r="1" fill={pal.a} /><circle cx="33.6" cy="34.6" r="1" fill={pal.a} /></>}
    </svg>
  );
}

const TINY_HEART = <svg viewBox="-10 -10 20 20"><path d={transformPath(SHAPES.heart, 9, 0)} fill="currentColor" /></svg>;
const TINY_GLINT = <svg viewBox="-10 -10 20 20"><path d={transformPath(SHAPES.glint, 9, 0)} fill="currentColor" /></svg>;

/** Floating particle: CSS animation `orn-<kind>` with per-particle offsets */
function Pt({ kind, x, y, s, d = 0, dx = 0, dy = 0, r = 0, color, children }: {
  kind: string; x: number; y: number; s: number; d?: number; dx?: number; dy?: number; r?: number; color?: string; children: ReactNode;
}) {
  return (
    <span className={`orn-p orn-${kind}`}
      style={{ left: `${x}%`, top: `${y}%`, width: s, height: s, color, animationDelay: `${d}ms`, ['--dx' as string]: `${dx}px`, ['--dy' as string]: `${dy}px`, ['--r' as string]: `${r}deg` } as CSSProperties}>
      {children}
    </span>
  );
}

/** The ornament art for one decor: [main motion class, main art, particles] */
function art(decor: string, pal: Pal, uid: string, S: number): [string, ReactNode, ReactNode] {
  const k = S / 60;
  switch (decor) {
    case 'hearts':
      return ['orn-pop', <Heart pal={pal} uid={uid} />, <>
        <Pt kind="float" x={18} y={18} s={11 * k} d={260} dx={-10} color={mix(pal.a, '#ffffff', 0.3)}>{TINY_HEART}</Pt>
        <Pt kind="float" x={66} y={8} s={8 * k} d={700} dx={12} color={pal.a}>{TINY_HEART}</Pt>
        <Pt kind="float" x={44} y={-4} s={6 * k} d={1150} dx={-4} color="#ffd1e2">{TINY_HEART}</Pt>
      </>];
    case 'snow':
      return ['orn-swing', <Bauble pal={pal} uid={uid} />, <>
        <Pt kind="fall" x={-14} y={6} s={10 * k} d={200} dx={-6} r={160}><Snowflake /></Pt>
        <Pt kind="fall" x={92} y={24} s={7 * k} d={900} dx={6} r={-140}><Snowflake /></Pt>
      </>];
    case 'fireworks':
      return ['orn-burst', <Burst pal={pal} />, <>
        <Pt kind="twinkle" x={-6} y={-4} s={10 * k} d={300} color={mix(pal.a, '#ffffff', 0.4)}>{TINY_GLINT}</Pt>
        <Pt kind="twinkle" x={88} y={70} s={8 * k} d={800} color={pal.b}>{TINY_GLINT}</Pt>
        <Pt kind="twinkle" x={86} y={-10} s={6 * k} d={1300} color="#fff">{TINY_GLINT}</Pt>
      </>];
    case 'clover':
      return ['orn-spin', <Shamrock pal={pal} uid={uid} />, <>
        <Pt kind="twinkle" x={82} y={0} s={9 * k} d={350} color="#ffd86b">{TINY_GLINT}</Pt>
        <Pt kind="twinkle" x={-4} y={66} s={7 * k} d={1000} color="#ffe9a8">{TINY_GLINT}</Pt>
      </>];
    case 'petals': {
      const c1 = mix(pal.a, '#ffffff', 0.15); const c2 = mix(pal.a, '#ff8fc0', 0.4);
      return ['orn-bloom', <Blossom pal={pal} />, <>
        <Pt kind="drift" x={60} y={40} s={10 * k} d={250} dx={36 * k} dy={30 * k} r={220} color={c1}><Petal color={c1} /></Pt>
        <Pt kind="drift" x={30} y={60} s={8 * k} d={850} dx={30 * k} dy={42 * k} r={-200}><Petal color={c2} /></Pt>
        <Pt kind="drift" x={70} y={10} s={7 * k} d={1400} dx={44 * k} dy={18 * k} r={260}><Petal color={c1} /></Pt>
      </>];
    }
    case 'confetti': {
      const cols = [pal.a, pal.b, pal.c, '#ffffff', mix(pal.a, pal.b, 0.5)];
      return ['orn-pop', <Popper pal={pal} uid={uid} />, <>
        {Array.from({ length: 8 }, (_, i) => {
          const an = -Math.PI / 4 + (i / 7 - 0.5) * 1.6;
          const dist = (34 + (i % 3) * 10) * k;
          return (
            <Pt key={i} kind="confetti" x={56} y={30} s={(5 + (i % 2) * 2) * k} d={120 + (i % 4) * 60} dx={Math.cos(an) * dist} dy={Math.sin(an) * dist} r={(i % 2 ? 1 : -1) * (180 + i * 40)}>
              <i className="block w-full h-[55%] rounded-[1px]" style={{ background: cols[i % cols.length] }} />
            </Pt>
          );
        })}
      </>];
    }
    case 'rainbow':
      return ['orn-pop', <RainbowArc />, <Pt kind="twinkle" x={-6} y={20} s={8 * k} d={500} color="#fff">{TINY_GLINT}</Pt>];
    case 'embers':
      return ['orn-rise', <Flame pal={pal} uid={uid} />, null];
    case 'sparks':
      return ['orn-spin', <Star pal={pal} />, null];
    case 'leaves':
    case 'harvest': {
      const col = decor === 'harvest' ? mix(pal.a, '#e8a33d', 0.4) : mix(pal.a, '#d9562b', 0.35);
      return ['orn-tumble', <Leaf color={col} uid={uid} />, (
        <Pt kind="fall" x={-18} y={-10} s={18 * k} d={500} dx={-8} r={260}>
          <span className="block w-full h-full opacity-80"><Leaf color={mix(col, '#ffcf6b', 0.3)} uid={`${uid}2`} /></span>
        </Pt>
      )];
    }
    case 'bats':
      return ['orn-flyout', <Bat pal={pal} uid={uid} />, (
        <Pt kind="flit" x={90} y={-20} s={20 * k} d={300} dx={26 * k} dy={-22 * k}><Bat pal={pal} small /></Pt>
      )];
  }
  return ['orn-pop', <Star pal={pal} />, null];
}

/** Rising embers / sparks along the top edge of the hovered surface */
function EdgeRise({ decor, w, pal }: { decor: string; w: number; pal: Pal }) {
  const n = Math.max(4, Math.min(8, Math.round(w / 70)));
  const sparks = decor === 'sparks';
  return (
    <>
      {Array.from({ length: n }, (_, i) => {
        const x = ((i + 0.5) / n) * 100 + Math.sin(i * 7.3) * 6;
        return (
          <span key={i} className={cx('orn-p orn-ember', sparks && 'orn-spark')}
            style={{ left: `${x}%`, top: 0, animationDelay: `${(i * 377) % 1400}ms`, ['--dx' as string]: `${Math.sin(i * 3.1) * 14}px`,
              background: sparks ? '#fff' : i % 2 ? pal.a : mix(pal.a, '#ffe7a8', 0.5), color: pal.a } as CSSProperties} />
        );
      })}
    </>
  );
}

export const Ornament = memo(function Ornament({ decor, palette, size, place, out }: {
  decor: string; palette: string[]; size: number; place: OrnPlace; out?: boolean;
}) {
  const uid = useMemo(() => `o${Math.random().toString(36).slice(2, 8)}`, []);
  const pal: Pal = { a: palette[0] || '#ffffff', b: palette[1] || palette[0] || '#888888', c: palette[2] || '#222222' };
  const [motion, main, parts] = art(decor, pal, uid, size);
  return (
    <div className={cx('orn', `orn-d-${decor}`, `orn-at-${place}`, out && 'orn-out')} style={{ width: size, height: size }}>
      <div className={cx('orn-main', motion)}>{main}</div>
      {parts}
    </div>
  );
});

// ── layer ───────────────────────────────────────────────────────────────────
interface Box { x: number; y: number; w: number; h: number }

function measure(el: HTMLElement, layer: HTMLElement): Box | null {
  if (!el.isConnected) return null;
  const L = layer.getBoundingClientRect();
  const r = el.getBoundingClientRect();
  if (!r.width || !L.width) return null;
  const s = L.width / layer.offsetWidth;
  return { x: (r.left - L.left) / s, y: (r.top - L.top) / s, w: r.width / s, h: r.height / s };
}

function placeAt(b: Box, place: OrnPlace, S: number): { left: number; top: number } {
  const gap = 10;
  switch (place) {
    case 'left': return { left: b.x - gap - S, top: b.y + b.h / 2 - S / 2 };
    case 'top': return { left: b.x + b.w / 2 - S / 2, top: b.y - S * 0.78 };
    case 'top-right': return { left: b.x + b.w - S * 0.62, top: b.y - S * 0.5 };
    case 'top-left': return { left: b.x - S * 0.38, top: b.y - S * 0.5 };
    default: return { left: b.x + b.w + gap, top: b.y + b.h / 2 - S / 2 };
  }
}

/** Mount once inside the skinned stage root. Renders nothing unless a holiday skin is active. */
export function OrnamentLayer() {
  const th = useSkin();
  const el = useOrn((s) => s.el);
  const seq = useOrn((s) => s.seq);
  const out = useOrn((s) => s.out);
  const layer = useRef<HTMLDivElement>(null);
  const [box, setBox] = useState<Box | null>(null);

  useEffect(() => {
    if (!el || !th || !layer.current) { setBox(null); return; }
    // Follow the element every frame while its hover transition runs, then settle to a slow check (no permanent rAF)
    let raf = 0, iv = 0;
    let last = '';
    const until = performance.now() + 600;
    const check = () => {
      if (!layer.current) return;
      const b = measure(el, layer.current);
      const k = b ? `${b.x | 0},${b.y | 0},${b.w | 0},${b.h | 0}` : '';
      if (k !== last) { last = k; setBox(b); }
    };
    const tick = () => { check(); if (performance.now() < until) raf = requestAnimationFrame(tick); else iv = window.setInterval(check, 200); };
    tick();
    return () => { cancelAnimationFrame(raf); clearInterval(iv); };
  }, [el, th, seq]);

  if (!th || !el || !box) return <div ref={layer} className="absolute inset-0 pointer-events-none" />;
  const place = (el.dataset.ornPlace as OrnPlace) || 'right';
  const decor = String(th.decor);
  const S = Math.round(PX[(el.dataset.ornSize as OrnSize) || 'md'] * (decor === 'snow' ? 1.25 : 1));
  const pos = placeAt(box, place, S);
  const palette = (th.palette as string[]) || [];
  const rise = decor === 'embers' || decor === 'sparks';
  return (
    <div ref={layer} className="absolute inset-0 pointer-events-none z-[76]">
      {rise && (
        <div key={`e${seq}`} className={cx('orn-edge', out && 'orn-out')} style={{ left: box.x, top: box.y, width: box.w, height: box.h }}>
          <EdgeRise decor={decor} w={box.w} pal={{ a: palette[0] || '#ff9f43', b: palette[1] || '#c0392b', c: palette[2] || '#000' }} />
        </div>
      )}
      <div className="absolute" style={{ left: pos.left, top: pos.top }}>
        <Ornament key={seq} decor={decor} palette={palette} size={S} place={place} out={out} />
      </div>
    </div>
  );
}

/** Settings preview / docs: a static ornament for a decor */
export function OrnamentPreview({ decor, palette, size = 42 }: { decor: string; palette: string[]; size?: number }) {
  return <Ornament decor={decor} palette={palette} size={size} place="right" />;
}

