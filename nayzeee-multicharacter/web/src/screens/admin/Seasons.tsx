import { Check, Wand2 } from 'lucide-react';
import { useStore } from '../../lib/store';
import { cue } from '../../lib/audio';
import { t } from '../../i18n';
import HolidayArt from '../../components/HolidayArt';
import { monthShort } from '../../lib/seasonal';
import { cx } from '../../components/ui';
import { adminDo, availList, useAdmin, type SeasonData } from './api';
import { SeasonCard } from './Dashboard';
import { Card, Chip, Empty, Spinner } from './parts';

export default function Seasons() {
  const cfg = useStore((s) => s.cfg)!;
  const { data, loading, set } = useAdmin<SeasonData>('season');
  if (!data) return loading ? <div className="p-10"><Spinner /></div> : <Empty title={t('adm_empty')} />;
  const avail = availList(data.now?.available);
  const themes = [...(data.themes || [])].sort((a, b) => a.month - b.month);
  const pick = async (id: string | null) => {
    if ((data.override || null) === id) return;
    cue('confirm');
    const r = await adminDo<SeasonData>('setSeasonOverride', { theme: id }, t('adm_n_set'));
    if (r.ok) set(r.data || { ...data, override: id });
  };
  return (
    <div className="absolute inset-0 scrolly px-9 py-6">
      <div className="grid grid-cols-[400px_1fr] gap-[8px]">
        <div className="flex flex-col gap-[8px]">
          <SeasonCard season={data.now} override={data.override} compact />
          <Card title={t('adm_n_now')}>
            <div className="flex flex-wrap gap-[5px]">
              {avail.length === 0 && <span className="text-[13px] text-fg-3">{t('adm_season_none')}</span>}
              {avail.map((id) => <Chip key={id} tone="accent" dot>{cfg.themes.find((x) => x.id === id)?.label || id}</Chip>)}
            </div>
          </Card>
        </div>
        <Card title={t('adm_n_override')} right={data.override ? <Chip tone="warn" dot>{t('adm_override_on')}</Chip> : <Chip tone="ok" dot>{t('adm_auto')}</Chip>}>
          <div className="text-[13px] text-fg-3 -mt-1 mb-4">{t('adm_n_override_desc')}</div>
          <button onMouseEnter={() => cue('hover')} onClick={() => pick(null)}
              className={cx('relative w-full h-[64px] mb-[7px] cut cut-sm overflow-hidden text-left lift', !data.override ? 'accent-glow' : 'ring-1 ring-white/[.08] hover:ring-white/25')}
              style={{ background: 'radial-gradient(90% 90% at 80% 10%, rgb(var(--accent) / .35), transparent 70%), linear-gradient(160deg, #1a1f22, #0a0b0c)' }}>
              <span className="absolute left-4 top-1/2 -translate-y-1/2 flex items-center gap-4">
                <span className="w-[36px] h-[36px] rounded-full grid place-items-center bg-white/[.08] text-accent-hi"><Wand2 size={17} /></span>
                <span>
                  <span className="display block text-[22px] text-white leading-none">{t('adm_auto')}</span>
                  <span className="micro block text-[8px] text-white/55 mt-[5px]">{t('adm_server_date')} · {monthShort(data.now?.month || 1)} {data.now?.day ?? ''}</span>
                </span>
              </span>
              {!data.override && <span className="absolute right-[7px] top-[7px] w-[18px] h-[18px] rounded-full bg-accent grid place-items-center"><Check size={12} className="text-black" strokeWidth={3} /></span>}
            </button>
          <div className="grid grid-cols-4 gap-[7px] auto-rows-[100px]">
            {themes.map((x) => {
              const th = cfg.themes.find((y) => y.id === x.id);
              const on = data.override === x.id;
              const live = !data.override && data.now?.active === x.id;
              return (
                <button key={x.id} onMouseEnter={() => cue('hover')} onClick={() => pick(x.id)}
                  className={cx('group relative cut cut-sm overflow-hidden text-left lift', on ? 'accent-glow' : 'ring-1 ring-white/[.08] hover:ring-white/30')}>
                  {th ? <HolidayArt th={th} className="absolute inset-0 w-full h-full transition-transform duration-500 group-hover:scale-[1.04]" /> : <span className="absolute inset-0 bg-white/[.04]" />}
                  <span className="absolute inset-0" style={{ background: 'linear-gradient(0deg, rgba(5,6,7,.85), rgba(5,6,7,0) 70%)' }} />
                  <span className="absolute left-[8px] top-[8px] micro text-[7px] px-[5px] h-[15px] leading-[15px] bg-black/60 text-white/85">{monthShort(x.month)}</span>
                  {live && <span className="absolute left-[8px] top-[27px]"><Chip tone="accent" className="!bg-accent !text-black !ring-0">{t('in_season')}</Chip></span>}
                  {on && <span className="absolute right-[7px] top-[7px] w-[18px] h-[18px] rounded-full bg-accent grid place-items-center"><Check size={12} className="text-black" strokeWidth={3} /></span>}
                  <span className="absolute left-[9px] right-[8px] bottom-[8px] display text-[14px] leading-[1] text-white drop-shadow line-clamp-2">{x.label}</span>
                </button>
              );
            })}
          </div>
        </Card>
      </div>
    </div>
  );
}
