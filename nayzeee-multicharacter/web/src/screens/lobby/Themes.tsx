import { useEffect, useState, type CSSProperties } from 'react';
import { Check, Lock } from 'lucide-react';
import { useStore, useChar } from '../../lib/store';
import { post } from '../../lib/nui';
import { cue } from '../../lib/audio';
import { Icon } from '../../lib/icons';
import { t } from '../../i18n';
import { cx, Micro, SectionHead, Segmented } from '../../components/ui';
import HolidayArt, { holidaySwatch } from '../../components/HolidayArt';
import { useOrnament } from '../../components/Ornament';
import { holidayMonth, holidayWindow, isHoliday, monthShort, themeAvailable } from '../../lib/seasonal';
import type { ThemeDef } from '../../lib/types';

export function themeArt(p?: string[]): CSSProperties {
  const [a = '#3fe0ff', b = '#2a3340', c = '#0b0d10'] = p || [];
  return {
    background: [
      'repeating-linear-gradient(120deg, rgba(255,255,255,.045) 0 1px, transparent 1px 14px)',
      `linear-gradient(180deg, transparent 52%, ${c}ee 100%)`,
      `radial-gradient(80% 70% at 82% 18%, ${a}d0 0%, ${a}00 62%)`,
      `radial-gradient(70% 60% at 10% 100%, ${b}cc 0%, ${b}00 70%)`,
      `linear-gradient(155deg, ${b} 0%, ${c} 78%)`,
    ].join(','),
  };
}

export async function savePref(slot: number, key: string, value: unknown) {
  const r = await post<{ ok: boolean; msg?: string }>('setPref', { slot, key, value });
  if (!r || r.ok === false) {
    cue('error');
    if (r?.msg) useStore.getState().toast('error', r.msg);
    return false;
  }
  return true;
}

function ThemeCard({ th, active, onHover, onPick }: { th: ThemeDef; active: boolean; onHover: () => void; onPick: () => void }) {
  const orn = useOrnament('top-right', 'md', `theme-${th.id}`);
  return (
    <button
      ref={orn.ref}
      onMouseEnter={() => { cue('hover'); onHover(); }}
      onClick={onPick}
      className={cx('group relative h-[98px] overflow-hidden cut cut-sm text-left lift', orn.cls, active ? 'accent-glow' : 'ring-1 ring-white/[.07] hover:ring-white/25')}
      style={themeArt(th.palette as string[])}
    >
      {/* horizon + geometry */}
      <span className="absolute left-0 right-0 top-[58%] h-px bg-white/15" />
      <span className="absolute -right-3 -top-2 text-white/[.16] group-hover:text-white/25 transition-colors">
        <Icon name={th.icon} size={68} strokeWidth={1.1} />
      </span>
      <span className="absolute left-[9px] top-[8px] micro text-[7px] px-[5px] py-[2px] bg-black/45 text-white/80">{th.category && t(`cat_${th.category}`)}</span>
      {active && (
        <span className="absolute right-[7px] top-[7px] w-[18px] h-[18px] rounded-full bg-accent grid place-items-center shadow-[0_0_10px_rgb(var(--accent))]">
          <Check size={12} className="text-black" strokeWidth={3} />
        </span>
      )}
      <span className="absolute left-[9px] right-2 bottom-[8px] display text-[15px] leading-[1] text-white drop-shadow-[0_1px_2px_rgba(0,0,0,.8)]">
        {th.label}
      </span>
    </button>
  );
}

export function MoodChips({ size = 34, showLabel = true, align = 'end' }: { size?: number; showLabel?: boolean; align?: 'start' | 'end' }) {
  const cfg = useStore((s) => s.cfg)!;
  const mood = useStore((s) => s.lobby?.mood);
  const theme = useStore((s) => s.lobby?.theme);
  const selected = useStore((s) => s.selected);
  const char = useChar();
  const th = cfg.themes.find((x) => x.id === theme);
  const moods = th?.moods?.length ? cfg.moods.filter((m) => th.moods!.includes(m.id)) : cfg.moods;
  const [hover, setHover] = useState<string | null>(null);
  const shown = cfg.moods.find((m) => m.id === (hover || mood));

  const pick = async (id: string) => {
    if (!char || id === mood || cfg.scenePick === false) return;
    cue('click');
    const st = useStore.getState();
    const prev = st.lobby?.mood;
    if (st.lobby) useStore.setState({ lobby: { ...st.lobby, mood: id } });
    if (!(await savePref(selected, 'mood', id))) {
      const now = useStore.getState().lobby;
      if (now && now.mood === id) useStore.setState({ lobby: { ...now, mood: prev as string } });
    }
  };

  return (
    <div>
      {showLabel && (
        <div className="flex items-baseline gap-3 mb-[10px] justify-end">
          <Micro className="text-[9px]">{t('mood')}</Micro>
          <span className="display text-[20px] text-fg">{shown?.label || '—'}</span>
        </div>
      )}
      <div className={cx('flex gap-[12px]', align === 'end' ? 'justify-end' : 'justify-start pl-1')}>
        {moods.map((m) => {
          const [a = '#fff', b = '#888'] = m.swatch || [];
          const on = m.id === mood;
          return (
            <button key={m.id} title={m.label}
              onMouseEnter={() => { cue('hover'); setHover(m.id); }} onMouseLeave={() => setHover(null)}
              onClick={() => pick(m.id)}
              className={cx('relative rounded-full transition-all duration-200', on ? 'scale-110' : 'opacity-75 hover:opacity-100 hover:scale-105')}
              style={{ width: size, height: size }}
            >
              <span className="absolute inset-0 rounded-full" style={{ background: `linear-gradient(135deg, ${a} 0%, ${b} 100%)`, boxShadow: 'inset 0 1px 1px rgba(255,255,255,.4), inset 0 -2px 4px rgba(0,0,0,.35)' }} />
              <span className={cx('absolute -inset-[4px] rounded-full border transition-colors', on ? 'border-accent shadow-[0_0_12px_rgb(var(--accent)/.7)]' : 'border-white/0')} />
              <span className="absolute inset-0 grid place-items-center text-black/55"><Icon name={m.icon} size={size * 0.42} strokeWidth={2} /></span>
            </button>
          );
        })}
      </div>
    </div>
  );
}

/** Month badge: JAN … DEC with a palette tick */
function MonthBadge({ th, className }: { th: ThemeDef; className?: string }) {
  const m = holidayMonth(th);
  if (!m) return null;
  const tick = (th.palette as string[] | undefined)?.[0] || 'rgb(var(--accent))';
  return (
    <span className={cx('absolute flex items-stretch h-[17px] bg-black/60 ring-1 ring-white/10', className)}>
      <i className="w-[2px]" style={{ background: tick, boxShadow: `0 0 6px ${tick}` }} />
      <span className="micro text-[8px] leading-[17px] pl-[5px] pr-[6px] text-white/90 tracking-[.18em]">{monthShort(m)}</span>
    </span>
  );
}

function HolidayCard({ th, active, hero, inSeason, locked, onHover, onPick }: {
  th: ThemeDef; active: boolean; hero?: boolean; inSeason?: boolean; locked: boolean; onHover: () => void; onPick: () => void;
}) {
  const [nudge, setNudge] = useState(0);
  const orn = useOrnament('top-right', 'md', `theme-${th.id}`);
  return (
    <button
      ref={orn.ref}
      data-orn-off={locked || undefined}
      onMouseEnter={() => { cue('hover'); onHover(); }}
      onClick={() => { if (locked) { cue('error'); setNudge((n) => n + 1); return; } onPick(); }}
      className={cx('group relative h-full w-full overflow-hidden cut text-left', !locked && orn.cls, hero ? '' : 'cut-sm', locked ? 'cursor-not-allowed' : 'lift',
        active ? 'accent-glow' : locked ? 'ring-1 ring-white/[.05]' : inSeason ? 'ring-1 ring-white/25 hover:ring-white/45' : 'ring-1 ring-white/[.08] hover:ring-white/30')}
      style={hero ? { ['--cut' as string]: '14px' } : undefined}
    >
      <span key={nudge} className={cx('absolute inset-0', nudge > 0 && 'a-nudge')}>
        <span className={cx('absolute inset-0 transition-[filter,transform] duration-500 ease-out', !locked && 'group-hover:scale-[1.04]')}
          style={locked ? { filter: 'grayscale(.72) brightness(.68) contrast(.92)' } : undefined}>
          <HolidayArt th={th} className="absolute inset-0 w-full h-full" />
        </span>
        <span className="absolute inset-0 pointer-events-none" style={{ background: 'repeating-linear-gradient(120deg, rgba(255,255,255,.018) 0 1px, transparent 1px 14px)' }} />
        {locked && <span className="absolute inset-0 pointer-events-none bg-[#07080a]/30" />}
        <span className="absolute inset-0 pointer-events-none shadow-[inset_0_1px_0_rgba(255,255,255,.12)]" />
        <MonthBadge th={th} className="left-[8px] top-[8px]" />
        {inSeason && !locked && (
          <span className={cx('absolute left-[8px] flex items-center gap-[5px] h-[17px] px-[6px] bg-accent text-black shadow-[0_0_14px_-2px_rgb(var(--accent))]', hero ? 'top-[29px]' : 'top-[29px]')}>
            <span className="w-[5px] h-[5px] rounded-full bg-black/80 a-pulse" />
            <span className="micro text-[8px] font-medium tracking-[.16em]">{t('in_season')}</span>
          </span>
        )}
        {active && (
          <span className="absolute right-[7px] top-[7px] w-[18px] h-[18px] rounded-full bg-accent grid place-items-center shadow-[0_0_10px_rgb(var(--accent))]">
            <Check size={12} className="text-black" strokeWidth={3} />
          </span>
        )}
        {locked && (
          <span className="absolute right-[7px] top-[7px] w-[20px] h-[20px] rounded-full bg-black/65 ring-1 ring-white/15 grid place-items-center">
            <Lock size={10} className="text-white/75" strokeWidth={2.4} />
          </span>
        )}
        <span className={cx('absolute left-[9px] right-[9px]', hero ? 'bottom-[12px] left-[13px]' : 'bottom-[8px]')}>
          {hero && <span className="micro block text-[8px] text-white/60 mb-[5px] tracking-[.2em]">{holidayWindow(th)}</span>}
          <span className={cx('display block leading-[.95] drop-shadow-[0_1px_2px_rgba(0,0,0,.85)]', locked ? 'text-white/55' : 'text-white',
            hero ? 'text-[27px] max-w-[85%]' : 'text-[14px] line-clamp-2')}>{th.label}</span>
          {locked && <span className="micro block text-[7px] text-white/50 mt-[4px] tracking-[.14em] truncate">{t('in_season_window', holidayWindow(th))}</span>}
        </span>
      </span>
    </button>
  );
}

type Tab = 'scenes' | 'seasonal';

export default function Themes() {
  const cfg = useStore((s) => s.cfg)!;
  const active = useStore((s) => s.lobby?.theme);
  const season = useStore((s) => s.lobby?.season);
  const selected = useStore((s) => s.selected);
  const char = useChar();
  const [hover, setHover] = useState<string | null>(null);
  const all = cfg.themes;
  const showLocked = cfg.seasonal?.showLocked !== false;
  const scenes = all.filter((x) => !isHoliday(x));
  const holidays = all.filter(isHoliday)
    .filter((x) => showLocked || themeAvailable(x, season))
    .sort((p, q) => (holidayMonth(p)! - holidayMonth(q)!));
  const activeHoliday = season?.active ? holidays.find((x) => x.id === season.active && themeAvailable(x, season)) : undefined;
  const hasTabs = holidays.length > 0 && scenes.length > 0;
  const [tab, setTab] = useState<Tab>(() => (isHoliday(all.find((x) => x.id === active)) ? 'seasonal' : 'scenes'));
  useEffect(() => { if (!hasTabs) setTab(scenes.length ? 'scenes' : 'seasonal'); }, [hasTabs]);
  const info = all.find((x) => x.id === (hover || active)) || all[0];
  const locked = cfg.scenePick === false;

  const pick = async (id: string) => {
    if (!char || locked) { cue('error'); return; }
    if (id === active) return;
    const th = all.find((x) => x.id === id);
    if (th && !themeAvailable(th, season)) { cue('error'); return; }
    cue('confirm');
    post('sound', { name: 'select' });
    const st = useStore.getState();
    const prev = st.lobby?.theme;
    if (st.lobby) useStore.setState({ lobby: { ...st.lobby, theme: id } });
    if (!(await savePref(selected, 'theme', id))) {
      const now = useStore.getState().lobby;
      if (now && now.theme === id) useStore.setState({ lobby: { ...now, theme: prev as string } });
    }
  };

  const others = activeHoliday ? holidays.filter((x) => x.id !== activeHoliday.id) : holidays;
  const bento = !!activeHoliday && others.length >= 2;
  const nAvail = holidays.filter((x) => themeAvailable(x, season)).length;
  const infoHoliday = info && isHoliday(info);
  const infoLocked = info && !themeAvailable(info, season);

  return (
    <div className="flex flex-col h-full min-h-0 a-left">
      <div>
        <Micro className="text-[9px] text-accent-hi/70">SCENE_SELECT_C02</Micro>
        <div className="display text-[44px] text-fg mt-1">{t('lobby_title')}</div>
      </div>
      {!locked && (<>
      {hasTabs && (
        <Segmented<Tab> className="mt-4" value={tab} onChange={(v) => { cue('tick'); setTab(v); setHover(null); }} items={[
          { id: 'scenes', label: <span className="inline-flex items-center gap-2">{t('tab_scenes')}<span className="micro text-[9px] text-fg-4">{scenes.length}</span></span> },
          { id: 'seasonal', label: (
            <span className="inline-flex items-center gap-2">
              {t('tab_seasonal')}
              {activeHoliday
                ? <span className="inline-flex items-center gap-[5px] micro text-[8px] px-[5px] py-[1px] bg-accent/20 text-accent-hi"><span className="w-[5px] h-[5px] rounded-full bg-accent a-pulse" />{monthShort(holidayMonth(activeHoliday)!)}</span>
                : <span className="micro text-[9px] text-fg-4">{holidays.length}</span>}
            </span>
          ) },
        ]} />
      )}
      {(!hasTabs ? scenes.length > 0 : tab === 'scenes') && (<>
        <SectionHead className="mt-4" title={t('lobby_scene')} right={t('scenes_count', scenes.length)} />
        <div className="grid grid-cols-3 gap-[7px] mt-3" onMouseLeave={() => setHover(null)}>
          {scenes.map((th) => (
            <ThemeCard key={th.id} th={th} active={th.id === active} onHover={() => setHover(th.id)} onPick={() => pick(th.id)} />
          ))}
        </div>
      </>)}
      {(!hasTabs ? scenes.length === 0 : tab === 'seasonal') && (<>
        <SectionHead className="mt-4" title={t('cat_seasonal')} right={activeHoliday ? t('seasonal_count', nAvail) : t('holidays_count', holidays.length)} />
        <div className="grid grid-cols-3 gap-[7px] mt-3 auto-rows-[86px] a-fade" onMouseLeave={() => setHover(null)}>
          {activeHoliday && (
            <div className={bento ? 'col-span-2 row-span-2' : 'col-span-3 row-span-2'}>
              <HolidayCard th={activeHoliday} hero inSeason active={activeHoliday.id === active} locked={false}
                onHover={() => setHover(activeHoliday.id)} onPick={() => pick(activeHoliday.id)} />
            </div>
          )}
          {others.map((th) => {
            const ok = themeAvailable(th, season);
            return (
              <div key={th.id}>
                <HolidayCard th={th} active={th.id === active} locked={!ok} inSeason={ok && th.id === season?.active}
                  onHover={() => setHover(th.id)} onPick={() => pick(th.id)} />
              </div>
            );
          })}
        </div>
      </>)}
      {info && (
        <div key={info.id} className="glass-dark mt-[10px] px-4 py-3 flex gap-4 items-center a-fade">
          <span className={cx('relative w-[42px] h-[42px] shrink-0 grid place-items-center cut cut-sm overflow-hidden', infoLocked && 'grayscale opacity-70')}
            style={infoHoliday ? holidaySwatch(info.palette as string[]) : themeArt(info.palette as string[])}>
            <Icon name={info.icon} size={20} className="text-white" />
          </span>
          <div className="min-w-0">
            <div className="flex items-center gap-2">
              <span className="display text-[20px] text-fg truncate">{info.label}</span>
              {info.id === active && <span className="micro text-[8px] px-[5px] py-[2px] bg-accent/20 text-accent-hi shrink-0">{t('theme_active')}</span>}
              {infoHoliday && info.id !== active && (infoLocked
                ? <span className="micro text-[8px] px-[5px] py-[2px] bg-white/[.06] text-fg-3 shrink-0 inline-flex items-center gap-1"><Lock size={8} />{t('season_locked')}</span>
                : info.id === season?.active && <span className="micro text-[8px] px-[5px] py-[2px] bg-accent/20 text-accent-hi shrink-0">{t('in_season')}</span>)}
            </div>
            {infoHoliday && <div className="micro text-[8px] text-fg-3 mt-[3px] tracking-[.16em]">{t('in_season_window', holidayWindow(info))}</div>}
            <div className="text-[13px] text-fg-2 leading-snug mt-[2px] line-clamp-2">{info.description}</div>
          </div>
        </div>
      )}
      </>)}
      <SectionHead className="mt-6" title={t('mood')} />
      <div className="mt-4">
        <MoodChips size={38} showLabel={false} align="start" />
      </div>
    </div>
  );
}
