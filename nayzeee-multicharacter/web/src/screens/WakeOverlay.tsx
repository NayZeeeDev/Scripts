// First-person wake-up eyelids (contract §13). Independent of `view` (keeps running through `close`), driven
// only by `wake` messages: closed → open (two slow blinks over ms) → blink (quick shut, stays shut) →
// open (plain open) → done (open quickly from wherever, then unmount). No backdrop-filter.
import { useEffect, useLayoutEffect, useRef, useState } from 'react';
import { useStore } from '../lib/store';

type Key = [number, number]; // [time 0..1, openness 0..1]

/** Natural first opening: half-open, close, open wider, close briefly, fully open */
const FIRST_OPEN: Key[] = [
  [0, 0], [0.16, 0.34], [0.27, 0.3], [0.36, 0.02], [0.43, 0.02],
  [0.6, 0.66], [0.69, 0.63], [0.75, 0.1], [0.79, 0.1], [1, 1],
];

const smooth = (x: number) => x * x * (3 - 2 * x);

function sample(keys: Key[], t: number) {
  if (t <= keys[0][0]) return keys[0][1];
  for (let i = 1; i < keys.length; i++) {
    const [t1, v1] = keys[i];
    if (t <= t1) {
      const [t0, v0] = keys[i - 1];
      return v0 + (v1 - v0) * smooth((t - t0) / Math.max(1e-6, t1 - t0));
    }
  }
  return keys[keys.length - 1][1];
}

export default function WakeOverlay() {
  const wake = useStore((s) => s.wake);
  const [mounted, setMounted] = useState(false);
  const top = useRef<HTMLDivElement>(null);
  const bot = useRef<HTMLDivElement>(null);
  const vig = useRef<HTMLDivElement>(null);
  const tint = useRef<HTMLDivElement>(null);
  const root = useRef<HTMLDivElement>(null);
  const open = useRef(0);       // current openness
  const opened = useRef(false); // first 'open' already played since 'closed'
  const raf = useRef(0);

  const paint = (o: number, vigK = 1) => {
    const H = window.innerHeight;
    const Rv = 0.42 * H;                       // lens radius (see the lid gradients)
    const ot = Math.max(0, Math.min(1, o));
    const ob = ot ** 1.35;                     // the lower lid travels less on partial opens
    const closedT = H / 2 + Rv * 1.1; const openT = -H * 0.03;
    const closedB = H / 2 - Rv * 1.1; const openB = H * 1.03;
    const tBottom = closedT + (openT - closedT) * ot; // bottom edge of the top lid
    const bTop = closedB + (openB - closedB) * ob;    // top edge of the bottom lid
    if (top.current) top.current.style.transform = `translate3d(0, ${(tBottom - H).toFixed(1)}px, 0)`;
    if (bot.current) bot.current.style.transform = `translate3d(0, ${bTop.toFixed(1)}px, 0)`;
    if (vig.current) vig.current.style.opacity = String((0.45 + (1 - ot) * 0.55) * vigK);
    if (tint.current) tint.current.style.opacity = String((1 - ot) ** 2 * 0.55 * vigK);
  };

  const animate = (keys: Key[], ms: number, then?: () => void) => {
    cancelAnimationFrame(raf.current);
    const t0 = performance.now();
    const step = (now: number) => {
      const k = Math.min(1, (now - t0) / Math.max(1, ms));
      open.current = sample(keys, k);
      paint(open.current);
      if (k < 1) raf.current = requestAnimationFrame(step);
      else then?.();
    };
    raf.current = requestAnimationFrame(step);
  };

  useEffect(() => {
    if (!wake) return;
    setMounted(true);
  }, [wake?.seq]);

  useLayoutEffect(() => {
    if (!wake || !mounted) return;
    if (root.current) { root.current.style.transition = 'none'; root.current.style.opacity = '1'; }
    const o = open.current;
    switch (wake.phase) {
      case 'closed':
        cancelAnimationFrame(raf.current);
        opened.current = false;
        open.current = 0;
        paint(0);
        break;
      case 'open':
        if (!opened.current) {
          opened.current = true;
          const ms = wake.ms ?? 2600;
          animate(o < 0.05 ? FIRST_OPEN : [[0, o], [1, 1]], o < 0.05 ? ms : Math.min(ms, 900));
        } else {
          animate([[0, o], [0.7, 0.92], [0.82, 0.86], [1, 1]], Math.min(Math.max(wake.ms ?? 900, 300), 1600));
        }
        break;
      case 'blink':
        opened.current = true;
        animate([[0, o], [1, 0]], 450);
        break;
      case 'done':
        animate([[0, o], [1, 1]], o > 0.98 ? 1 : 400, () => {
          if (root.current) { root.current.style.transition = 'opacity .45s ease'; root.current.style.opacity = '0'; }
          window.setTimeout(() => {
            if (useStore.getState().wake?.phase !== 'done') return;
            useStore.setState({ wake: null });
            setMounted(false);
            open.current = 0; opened.current = false;
          }, 480);
        });
        break;
    }
  }, [wake?.seq, mounted]);

  useEffect(() => {
    const on = () => paint(open.current);
    window.addEventListener('resize', on);
    return () => { window.removeEventListener('resize', on); cancelAnimationFrame(raf.current); };
  }, []);

  if (!mounted) return null;
  // Lids: solid black with a transparent, feathered half-ellipse cut into the inner edge. The lens is wider
  // than the screen, so the edge curves gently and the two lids meet as an almond-shaped opening.
  const lid = (at: 'top' | 'bottom') =>
    `radial-gradient(ellipse 52% 42% at 50% ${at === 'top' ? '100%' : '0%'}, rgba(0,0,0,0) 0%, rgba(0,0,0,0) 52%, rgba(10,3,3,.38) 64%, rgba(6,2,2,.78) 78%, rgba(2,1,1,.96) 90%, #000 100%)`;
  return (
    <div ref={root} className="fixed inset-0 pointer-events-none overflow-hidden" style={{ zIndex: 2147482000 }} aria-hidden>
      <div ref={tint} className="absolute inset-0" style={{ background: '#050203', opacity: 0.55 }} />
      <div ref={vig} className="absolute inset-0" style={{ background: 'radial-gradient(ellipse 72% 66% at 50% 50%, rgba(0,0,0,0) 38%, rgba(0,0,0,.45) 72%, rgba(0,0,0,.92) 100%)' }} />
      <div ref={top} className="absolute left-[-15vw] top-0 w-[130vw] h-[100vh] will-change-transform" style={{ background: lid('top'), transform: 'translate3d(0,0,0)' }} />
      <div ref={bot} className="absolute left-[-15vw] top-0 w-[130vw] h-[100vh] will-change-transform" style={{ background: lid('bottom'), transform: 'translate3d(0,0,0)' }} />
    </div>
  );
}
