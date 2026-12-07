import { useEffect, useRef, useState } from 'react';
import { BedDouble, Briefcase, ChevronLeft, ChevronRight, Eye, History, House, MapPin, Moon, Plane, Star } from 'lucide-react';
import { useStore, uiBlocked } from '../lib/store';
import { post } from '../lib/nui';
import { cue } from '../lib/audio';
import { iconFor } from '../lib/icons';
import { t } from '../i18n';
import { cx, HoldButton, isTyping, Micro } from '../components/ui';
import { useOrnament } from '../components/Ornament';
import { useStage } from '../App';
import { Steps } from './Create';
import type { SpawnOption } from '../lib/types';

const CARD_W = 236;

/** Ref-carrying wrapper so each carousel card can opt into the holiday skin */
function SkinCard({ id, className, children, ...p }: { id: string; className: string; children: React.ReactNode } & React.ButtonHTMLAttributes<HTMLButtonElement>) {
  const orn = useOrnament('top-right', 'md', `spawn-${id}`);
  return <button ref={orn.ref} className={cx(className, orn.cls)} {...p}>{children}</button>;
}
const GAP = 14;

function spawnIcon(o: SpawnOption) {
  if (o.wake) return BedDouble;
  if (o.icon) return iconFor(o.icon, MapPin);
  if (o.kind === 'last') return History;
  if (o.kind === 'house') return House;
  if (o.kind === 'first') return Plane;
  return MapPin;
}

export default function Spawn() {
  const spawn = useStore((s) => s.spawn)!;
  const { W } = useStage();
  const options = spawn.options;
  const [idx, setIdx] = useState(() => Math.max(0, options.findIndex((o) => o.id === spawn.selected)));
  const [busy, setBusy] = useState(false);
  const [fav, setFav] = useState<string | null>(() => options.find((o) => o.fav)?.key || null);
  const favBusy = useRef(false);
  const hoverT = useRef<number>();
  const cur = options[idx];
  const canFav = (o?: SpawnOption) => !!spawn.favorites && !!o?.key && o.kind !== 'first';

  const toggleFav = async (o?: SpawnOption) => {
    if (!o || !canFav(o) || favBusy.current || busy) return;
    favBusy.current = true;
    const prev = fav;
    const next = fav === o.key ? '' : o.key!;
    setFav(next || null);
    cue('tick');
    const r = await post<{ ok: boolean }>('spawnFav', { key: next });
    favBusy.current = false;
    if (!r || r.ok === false) { setFav(prev); cue('error'); }
  };

  useEffect(() => () => window.clearTimeout(hoverT.current), []);

  const focus = (i: number, sound = true) => {
    if (busy) return;
    const n = (i + options.length) % options.length;
    if (n === idx) return;
    setIdx(n);
    if (sound) cue('tick');
    window.clearTimeout(hoverT.current);
    hoverT.current = window.setTimeout(() => post('spawnHover', { id: options[n].id }), 140);
  };

  useEffect(() => {
    const k = (e: KeyboardEvent) => {
      if (isTyping() || uiBlocked()) return;
      const key = e.key.toLowerCase();
      if (key === 'arrowleft' || key === 'q' || key === 'a') { e.preventDefault(); focus(idx - 1); post('sound', { name: 'nav' }); }
      if (key === 'arrowright' || key === 'e' || key === 'd') { e.preventDefault(); focus(idx + 1); post('sound', { name: 'nav' }); }
      if (key === 'f') { e.preventDefault(); toggleFav(options[idx]); }
    };
    window.addEventListener('keydown', k);
    return () => window.removeEventListener('keydown', k);
  }, [idx, options, fav, busy]);

  const confirm = async () => {
    if (!cur || busy) return;
    window.clearTimeout(hoverT.current);
    setBusy(true);
    post('sound', { name: 'deploy' });
    const r = await post<{ ok: boolean }>('spawnConfirm', { id: cur.id });
    if (!r || r.ok === false) { setBusy(false); cue('error'); }
  };

  const offset = W / 2 - CARD_W / 2 - idx * (CARD_W + GAP);

  return (
    <div className="absolute inset-0">
      <div className="absolute inset-0 pointer-events-none" style={{
        background: 'linear-gradient(0deg, rgba(4,5,6,.86) 0%, rgba(4,5,6,.55) 22%, rgba(4,5,6,0) 46%), linear-gradient(180deg, rgba(4,5,6,.6) 0%, rgba(4,5,6,0) 20%)',
      }} />

      {/* title */}
      <div className="absolute left-12 top-10 flex items-center gap-4 a-down">
        <div className="w-[52px] h-[52px] grid place-items-center cut accent-block" style={{ ['--cut' as string]: '12px' }}>
          <MapPin size={24} className="text-white" />
        </div>
        <div>
          <div className="display text-[42px] text-white text-shadow leading-none">{t('spawn_title')}</div>
          <div className="micro text-[10px] text-fg-2 mt-[6px]">{t('spawn_sub')}</div>
        </div>
      </div>
      <div className="absolute right-12 top-12 w-[420px] a-down">
        <Steps active={2} />
      </div>

      {/* carousel */}
      <div className="absolute left-0 right-0 bottom-[150px] h-[176px] overflow-visible">
        <div className="absolute top-0 flex items-end gap-[14px]" style={{ transform: `translateX(${offset}px)`, transition: 'transform .38s cubic-bezier(.22,.8,.26,1)' }}>
          {options.map((o, i) => {
            const Ic = spawnIcon(o);
            const on = i === idx;
            const dist = Math.abs(i - idx);
            const home = o.kind === 'house';
            const bg = home
              ? (on
                ? 'radial-gradient(70% 60% at 82% 6%, rgba(190,210,255,.30), transparent 70%), radial-gradient(100% 80% at 85% 0%, rgb(var(--accent) / .32), transparent 65%), linear-gradient(165deg, rgba(20,24,36,.95), rgba(8,9,13,.95))'
                : 'radial-gradient(70% 60% at 82% 6%, rgba(190,210,255,.12), transparent 70%), linear-gradient(165deg, rgba(18,21,30,.9), rgba(8,9,12,.9))')
              : (on
                ? 'radial-gradient(100% 80% at 85% 0%, rgb(var(--accent) / .45), transparent 65%), linear-gradient(165deg, rgba(24,28,30,.94), rgba(9,10,11,.94))'
                : 'radial-gradient(100% 80% at 85% 0%, rgba(255,255,255,.08), transparent 65%), linear-gradient(165deg, rgba(20,23,25,.88), rgba(9,10,11,.88))');
            return (
              <SkinCard key={o.id} id={o.id}
                onMouseEnter={() => focus(i)}
                onClick={() => focus(i)}
                className={cx('relative shrink-0 text-left cut overflow-hidden transition-all duration-300 ease-out',
                  on ? 'h-[176px] accent-glow' : 'h-[150px] ring-1 ring-white/[.08] hover:ring-white/25')}
                style={{ width: CARD_W, ['--cut' as string]: '16px', opacity: on ? 1 : Math.max(0.55, 0.92 - dist * 0.12), background: bg }}>
                <span className="absolute inset-0" style={{ background: 'repeating-linear-gradient(120deg, rgba(255,255,255,.03) 0 1px, transparent 1px 12px)' }} />
                {home && (
                  /* moonlight falling through a window: two soft skewed beams + a faint sill glow */
                  <span className={cx('absolute inset-0 pointer-events-none transition-opacity duration-300', on ? 'opacity-100' : 'opacity-45')}>
                    <span className="absolute top-[-20px] right-[34px] w-[30px] h-[220px] origin-top"
                      style={{ transform: 'rotate(32deg)', background: 'linear-gradient(180deg, rgba(200,216,255,.16), rgba(200,216,255,0) 85%)' }} />
                    <span className="absolute top-[-20px] right-[74px] w-[16px] h-[200px] origin-top"
                      style={{ transform: 'rotate(32deg)', background: 'linear-gradient(180deg, rgba(200,216,255,.10), rgba(200,216,255,0) 80%)' }} />
                  </span>
                )}
                <span className={cx('absolute transition-colors', home ? 'right-[-16px] top-[22px]' : 'right-[-10px] top-[-8px]', on ? (home ? 'text-[#c8d8ff]/[.16]' : 'text-white/25') : 'text-white/[.07]')}>
                  <Ic size={home ? 104 : 110} strokeWidth={1} />
                </span>
                <span className={cx('absolute left-4 top-4 w-[36px] h-[36px] rounded-full grid place-items-center', on ? 'bg-accent text-black' : 'bg-white/[.07] text-fg-2')}>
                  <Ic size={17} />
                </span>
                {o.wake ? (
                  <span className={cx('absolute right-3 top-3 flex items-center gap-[5px] h-[18px] px-[7px] micro text-[8px] tracking-[.14em]',
                    on ? 'bg-[#c8d8ff] text-[#0b1020] shadow-[0_0_16px_-4px_rgba(200,216,255,.9)]' : 'bg-black/55 text-[#c8d8ff]/80 ring-1 ring-[#c8d8ff]/20')}>
                    <Moon size={9} strokeWidth={2.4} fill="currentColor" />{t('spawn_wake')}
                  </span>
                ) : o.job ? (
                  <span className={cx('absolute right-3 top-3 flex items-center gap-[5px] h-[18px] px-[7px] micro text-[8px] tracking-[.14em]',
                    on ? 'bg-accent text-black' : 'bg-black/55 text-accent-hi ring-1 ring-accent/25')}>
                    <Briefcase size={9} strokeWidth={2.4} />{t('spawn_job')}
                  </span>
                ) : o.kind && o.kind !== 'city' && (
                  <span className="absolute right-3 top-3 micro text-[8px] px-[6px] py-[2px] bg-black/50 text-fg-2">{home ? t('spawn_home') : o.kind === 'last' ? t('spawn_last') : o.kind === 'squad' ? t('spawn_squad') : o.kind}</span>
                )}
                {canFav(o) && (fav === o.key || on) && (
                  <span role="button" title={`${fav === o.key ? t('spawn_unfav') : t('spawn_fav')} (F)`}
                    onClick={(e) => { e.stopPropagation(); toggleFav(o); }}
                    className={cx('absolute right-3 w-[26px] h-[26px] grid place-items-center rounded-full transition-colors z-[2]',
                      (o.wake || o.job || (o.kind && o.kind !== 'city')) ? 'top-[34px]' : 'top-3',
                      fav === o.key ? 'bg-warn/90 text-black' : 'bg-black/45 text-fg-2 hover:text-white hover:bg-black/70')}>
                    <Star size={13} strokeWidth={2.2} className={fav === o.key ? 'fill-black' : ''} />
                  </span>
                )}
                <span className="absolute left-4 right-4 bottom-4">
                  <span className={cx('display block truncate', on ? 'text-[26px] text-white' : 'text-[21px] text-fg')}>{o.label}</span>
                  {o.desc && <span className="micro text-[9px] text-fg-3 block mt-[4px] truncate">{o.desc}</span>}
                  {o.wake && (
                    <span className={cx('flex items-center gap-[6px] mt-[7px] text-[11px] font-medium transition-colors', on ? 'text-[#c8d8ff]' : 'text-fg-3')}>
                      <Eye size={12} strokeWidth={2} />{t('spawn_wake_desc')}
                    </span>
                  )}
                </span>
              </SkinCard>
            );
          })}
        </div>
      </div>

      {/* controls */}
      <div className="absolute left-0 right-0 bottom-[44px] flex justify-center">
      <div className="flex items-center gap-4 a-up">
        <button onMouseEnter={() => cue('hover')} onClick={() => focus(idx - 1)}
          className="w-[54px] h-[54px] grid place-items-center glass-dark rounded-full text-fg-2 hover:text-white hover:border-white/25 transition-colors">
          <ChevronLeft size={22} />
        </button>
        <div className="w-[440px]">
          <HoldButton ornId="spawn-confirm" ornPlace="top-right" label={cur?.wake ? t('spawn_wake_now') : t('spawn_now')}
            sub={cur ? `${cur.wake ? t('spawn_wake') : cur.label} // ${t('spawn_of', String(idx + 1).padStart(2, '0'), String(options.length).padStart(2, '0'))}` : ''}
            busy={busy} onComplete={confirm} size="md" />
        </div>
        <button onMouseEnter={() => cue('hover')} onClick={() => focus(idx + 1)}
          className="w-[54px] h-[54px] grid place-items-center glass-dark rounded-full text-fg-2 hover:text-white hover:border-white/25 transition-colors">
          <ChevronRight size={22} />
        </button>
      </div>
      </div>
      <Micro className="absolute left-12 bottom-[34px] text-[9px]">← → {t('key_browse')} · {t('hold')} Enter {t('key_confirm')}{spawn.favorites ? <> · F {t('spawn_fav')}</> : null}</Micro>
    </div>
  );
}
