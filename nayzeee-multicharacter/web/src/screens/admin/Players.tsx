import { useState } from 'react';
import { RotateCcw, Search, Users } from 'lucide-react';
import { t } from '../../i18n';
import { cue } from '../../lib/audio';
import { cx } from '../../components/ui';
import { adminDo, useAdmin, type PlayerRow } from './api';
import { Chip, Empty, Spinner, stageTone, THead, TRow } from './parts';

/** Two-step destructive-ish button: first click arms it for 3 s */
export function ArmButton({ label, armed: armedLabel, onFire, danger, icon, className }: {
  label: string; armed: string; onFire: () => void; danger?: boolean; icon?: React.ReactNode; className?: string;
}) {
  const [armed, setArmed] = useState(false);
  return (
    <button onMouseEnter={() => cue('hover')}
      onClick={(e) => {
        e.stopPropagation();
        if (!armed) { cue('tick'); setArmed(true); window.setTimeout(() => setArmed(false), 3000); return; }
        setArmed(false); onFire();
      }}
      className={cx('label inline-flex items-center gap-[6px] h-[28px] px-3 rounded-[4px] text-[11px] transition-all duration-200 whitespace-nowrap',
        armed ? (danger ? 'bg-bad text-white' : 'bg-warn text-black') : 'bg-white/[.06] text-fg-2 hover:text-fg hover:bg-white/[.1] border border-white/[.06]', className)}>
      {icon}{armed ? armedLabel : label}
    </button>
  );
}

const pingTone = (p?: number) => (p == null ? 'text-fg-3' : p < 80 ? 'text-ok' : p < 160 ? 'text-warn' : 'text-bad');

export default function Players() {
  const { data, loading, reload } = useAdmin<PlayerRow[]>('players');
  const [q, setQ] = useState('');
  const s = q.trim().toLowerCase();
  const rows = (data || []).filter((p) => !s || p.name.toLowerCase().includes(s) || String(p.id) === s || p.license?.toLowerCase().includes(s) || p.char?.name.toLowerCase().includes(s));
  return (
    <div className="absolute inset-0 flex flex-col px-9 py-6">
      <div className="flex items-center gap-3">
        <div className="relative w-[360px]">
          <Search size={15} className="absolute left-[13px] top-1/2 -translate-y-1/2 text-fg-3" />
          <input className="field !h-[40px] !pl-[38px] !text-[14px]" placeholder={t('adm_filter')} value={q} onChange={(e) => setQ(e.target.value)} />
        </div>
        <span className="micro text-[9px] text-fg-3">{t('adm_players_count', (data || []).length)}</span>
        {loading && <Spinner />}
      </div>
      <div className="glass-dark mt-4 flex-1 min-h-0 flex flex-col">
        <THead cols={[[t('adm_p_id'), 'w-[48px]'], [t('adm_p_name'), 'flex-1'], [t('adm_p_stage'), 'w-[110px]'], [t('adm_p_char'), 'w-[230px]'], [t('adm_p_ping'), 'w-[64px] text-right'], ['', 'w-[130px]']]} />
        <div className="flex-1 min-h-0 scrolly">
          {data && rows.length === 0 && <Empty icon={<Users size={20} />} title={t('adm_empty')} />}
          {rows.map((p) => (
            <TRow key={p.id}>
              <div className="w-[48px] font-mono text-[13px] text-fg-2">{p.id}</div>
              <div className="flex-1 min-w-0">
                <div className="text-[14px] font-medium text-fg truncate">{p.name}</div>
                {p.license && <div className="font-mono text-[10px] text-fg-4 truncate mt-[1px]">{p.license}</div>}
              </div>
              <div className="w-[110px]"><Chip tone={stageTone(p.stage)} dot>{p.stage || 'none'}</Chip></div>
              <div className="w-[230px] min-w-0">
                {p.char ? (
                  <><div className="display text-[17px] text-fg truncate">{p.char.name}</div><div className="font-mono text-[10px] text-fg-4">{p.char.id}</div></>
                ) : <span className="text-fg-4">—</span>}
              </div>
              <div className={cx('w-[64px] text-right font-mono text-[13px]', pingTone(p.ping))}>{p.ping ?? '—'}</div>
              <div className="w-[130px] flex justify-end">
                {p.stage === 'playing' && (
                  <ArmButton label={t('adm_relog')} armed={t('confirm')} icon={<RotateCcw size={12} />}
                    onFire={async () => { const r = await adminDo('relog', { id: p.id }, t('adm_relog_sent')); if (r.ok) window.setTimeout(reload, 600); }} />
                )}
              </div>
            </TRow>
          ))}
        </div>
      </div>
    </div>
  );
}
