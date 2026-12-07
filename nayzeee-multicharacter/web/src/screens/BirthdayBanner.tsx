// Birthday banner (contract §21): shown over the lobby while a character whose birthday is today is selected.
import { useEffect, useMemo, useState } from 'react';
import { Cake } from 'lucide-react';
import { useStore, useChar } from '../lib/store';
import { cue } from '../lib/audio';
import { t } from '../i18n';
import { cx } from '../components/ui';

const COLORS = ['rgb(var(--accent-hi))', 'rgb(var(--accent))', '#ffd166', '#ff6b9a', '#ffffff', '#8ecbff'];

function Confetti({ seed }: { seed: string }) {
  const bits = useMemo(() => Array.from({ length: 34 }, (_, i) => {
    const r = (n: number) => { const x = Math.sin((i + 1) * 9301 + n * 49297 + seed.length * 233) * 10000; return x - Math.floor(x); };
    return {
      left: `${4 + r(1) * 92}%`,
      bg: COLORS[Math.floor(r(2) * COLORS.length)],
      dx: `${(r(3) - 0.5) * 120}px`,
      rot: `${(r(4) - 0.5) * 900}deg`,
      dur: `${1.6 + r(5) * 1.4}s`,
      delay: `${r(6) * 0.5}s`,
      w: 4 + Math.round(r(7) * 4),
    };
  }), [seed]);
  return (
    <div className="absolute inset-x-0 top-0 h-[170px] pointer-events-none overflow-visible">
      {bits.map((b, i) => (
        <span key={i} className="bday-bit" style={{ left: b.left, background: b.bg, width: b.w, ['--dx' as string]: b.dx, ['--rot' as string]: b.rot, ['--dur' as string]: b.dur, ['--delay' as string]: b.delay }} />
      ))}
    </div>
  );
}

export default function BirthdayBanner() {
  const c = useChar();
  const on = useStore((s) => s.cfg?.birthday?.enabled !== false && s.cfg?.birthday?.banner !== false);
  const modal = useStore((s) => s.modal);
  const [phase, setPhase] = useState<'in' | 'out' | 'gone'>('gone');
  const show = on && !!c?.birthday;

  useEffect(() => {
    if (!show) { setPhase('gone'); return; }
    setPhase('in');
    cue('confirm');
    const a = window.setTimeout(() => setPhase('out'), 9000);
    const b = window.setTimeout(() => setPhase('gone'), 9500);
    return () => { window.clearTimeout(a); window.clearTimeout(b); };
  }, [show, c?.id]);

  if (!show || phase === 'gone' || modal) return null;
  const first = c!.firstname || c!.name.split(' ')[0];
  return (
    <div className="absolute left-1/2 -translate-x-1/2 top-[22px] z-[5] pointer-events-none">
      <div key={c!.id} className={cx('relative', phase === 'out' ? 'bday-out' : 'a-down')}>
        <Confetti seed={c!.id} />
        <div className="relative glass cut flex items-center gap-4 pl-4 pr-6 py-3 border border-accent/40 shadow-[0_0_30px_-8px_rgb(var(--accent))]" style={{ ['--cut' as string]: '14px' }}>
          <div className="w-[42px] h-[42px] cut cut-sm grid place-items-center bg-accent text-black skin-solid">
            <Cake size={22} strokeWidth={2.2} />
          </div>
          <div>
            <div className="display text-[28px] leading-none text-white whitespace-nowrap">{t('bday_banner', first)}</div>
            {c!.age != null && <div className="micro text-[9px] text-accent-hi mt-[5px]">{t('bday_sub', c!.age)}</div>}
          </div>
        </div>
      </div>
    </div>
  );
}
