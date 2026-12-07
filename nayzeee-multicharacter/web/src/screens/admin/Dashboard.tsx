import { Activity, BedDouble, Gamepad2, Link2, Ticket, UserRound, Users } from 'lucide-react';
import { useStore } from '../../lib/store';
import { t } from '../../i18n';
import HolidayArt from '../../components/HolidayArt';
import { monthShort, holidayWindow } from '../../lib/seasonal';
import { cx } from '../../components/ui';
import { availList, useAdmin, type LogRow, type Overview } from './api';
import { Card, Chip, Empty, Spinner, Stat, stageTone, timeAgo } from './parts';
import { actionTone } from './Tools';
import { useAdminUi } from './state';

const STAGE_COL: Record<string, string> = { playing: '#3ddc84', select: 'rgb(var(--accent))', lobby: 'rgb(var(--accent))', create: '#7fb2ff', spawning: '#f5b84b', start: '#ff5f8f' };

export function SeasonCard({ season, override, compact }: { season?: Overview['season']; override?: string | null; compact?: boolean }) {
  const cfg = useStore((s) => s.cfg)!;
  const th = cfg.themes.find((x) => x.id === (override || season?.active));
  const avail = availList(season?.available);
  return (
    <div className={cx('relative overflow-hidden cut ring-1 ring-white/10', compact ? 'h-[190px]' : 'h-full min-h-[260px]')} style={{ ['--cut' as string]: '16px' }}>
      {th ? <HolidayArt th={th} className="absolute inset-0 w-full h-full" /> : <div className="absolute inset-0" style={{ background: 'linear-gradient(155deg, #1b2024, #0a0b0c)' }} />}
      <div className="absolute inset-0" style={{ background: 'linear-gradient(0deg, rgba(5,6,7,.92) 0%, rgba(5,6,7,.35) 55%, rgba(5,6,7,.1) 100%)' }} />
      <div className="absolute left-5 top-4 flex items-center gap-2">
        <Chip tone="muted" className="!bg-black/55">{t('adm_season')}</Chip>
        {season && <Chip tone="muted" className="!bg-black/55">{t('adm_server_date')} · {monthShort(season.month)} {season.day ?? ''}</Chip>}
      </div>
      {override && <div className="absolute right-4 top-4"><Chip tone="warn" dot>{t('adm_override_on')}</Chip></div>}
      <div className="absolute left-5 right-5 bottom-4">
        <div className="micro text-[8px] text-white/60">{th ? (override ? t('adm_override') : t('adm_season_active')) : t('adm_season')}</div>
        <div className="display text-[34px] text-white leading-[.95] mt-[6px] drop-shadow-[0_1px_2px_rgba(0,0,0,.8)]">{th ? th.label : t('adm_season_none')}</div>
        {th && <div className="micro text-[8px] text-white/60 mt-[6px]">{holidayWindow(th)} · {avail.length} {t('adm_n_in_window')}</div>}
      </div>
    </div>
  );
}

export default function Dashboard() {
  const { data, loading } = useAdmin<Overview>('overview');
  const logs = useAdmin<LogRow[]>('logs', { limit: 6 });
  if (!data) return loading ? <div className="p-10"><Spinner /></div> : <Empty title={t('adm_empty')} />;
  const stages = Object.entries(data.stages || {}).filter(([, n]) => n > 0).sort((a, b) => b[1] - a[1]);
  const total = stages.reduce((n, [, v]) => n + v, 0) || 1;
  const goto = (tab: 'players' | 'codes' | 'beds' | 'characters') => useAdminUi.setState({ tab });
  return (
    <div className="absolute inset-0 flex flex-col px-9 py-7">
      <div className="grid grid-cols-4 gap-[8px]">
        <Stat label={t('adm_online')} value={data.online} icon={<Users size={15} />} tone="ok" sub={`${data.inLobby} ${t('adm_in_lobby').toLowerCase()} · ${data.playing} ${t('adm_playing').toLowerCase()}`} />
        <Stat label={t('adm_in_lobby')} value={data.inLobby} icon={<Gamepad2 size={15} />} style={{ animationDelay: '40ms' }} />
        <Stat label={t('adm_playing')} value={data.playing} icon={<Activity size={15} />} tone="ok" style={{ animationDelay: '80ms' }} />
        <Stat label={t('adm_characters_n')} value={data.characters.toLocaleString()} icon={<UserRound size={15} />} style={{ animationDelay: '120ms' }} />
      </div>
      <div className="grid grid-cols-[1fr_1.25fr] gap-[8px] mt-[8px] flex-1 min-h-0">
        <div className="flex flex-col gap-[8px]">
          <div className="grid grid-cols-3 gap-[8px]">
            <button onClick={() => goto('characters')} className="text-left"><Stat label={t('adm_links')} value={data.links} icon={<Link2 size={15} />} tone="love" className="lift" /></button>
            <button onClick={() => goto('codes')} className="text-left"><Stat label={t('adm_codes_n')} value={data.codes} icon={<Ticket size={15} />} tone="warn" className="lift" /></button>
            <button onClick={() => goto('beds')} className="text-left"><Stat label={t('adm_beds_n')} value={data.beds} icon={<BedDouble size={15} />} className="lift" /></button>
          </div>
          <Card title={t('adm_stages')} right={<button onClick={() => goto('players')} className="micro text-[8px] text-accent-hi hover:text-white">{t('adm_players')} →</button>}>
            <div className="flex h-[10px] gap-[2px] mt-1">
              {stages.map(([k, n]) => <span key={k} className="h-full first:rounded-l-[2px] last:rounded-r-[2px]" style={{ width: `${(n / total) * 100}%`, background: STAGE_COL[k] || '#6b757b' }} />)}
              {!stages.length && <span className="flex-1 bg-white/[.06] rounded-[2px]" />}
            </div>
            <div className="grid grid-cols-2 gap-x-6 gap-y-[10px] mt-5">
              {stages.map(([k, n]) => (
                <div key={k} className="flex items-center gap-3">
                  <Chip tone={stageTone(k)} dot>{k}</Chip>
                  <span className="flex-1 divider opacity-40" />
                  <span className="display text-[22px] text-fg">{n}</span>
                </div>
              ))}
            </div>
          </Card>
          <Card title={t('adm_t_logs')} className="flex-1 min-h-0 flex flex-col" right={<button onClick={() => useAdminUi.setState({ tab: 'tools' })} className="micro text-[8px] text-accent-hi hover:text-white">{t('adm_tools')} →</button>}>
            <div className="flex flex-col min-h-0 overflow-hidden">
              {(logs.data || []).map((l) => (
                <div key={l.id} className="flex items-center gap-3 h-[38px] border-b border-white/[.04] last:border-0">
                  <span className="w-[130px]"><Chip tone={actionTone(l.action)}>{l.action}</Chip></span>
                  <span className="flex-1 min-w-0 font-mono text-[11px] text-fg-2 truncate">{l.target || '—'}</span>
                  <span className="text-[12px] text-fg-3 w-[90px] truncate">{l.admin}</span>
                  <span className="text-[12px] text-fg-4 w-[70px] text-right">{timeAgo(l.at)}</span>
                </div>
              ))}
              {logs.data && logs.data.length === 0 && <div className="text-[13px] text-fg-3">{t('adm_empty')}</div>}
            </div>
          </Card>
        </div>
        <SeasonCard season={data.season} override={data.override} />
      </div>
    </div>
  );
}
