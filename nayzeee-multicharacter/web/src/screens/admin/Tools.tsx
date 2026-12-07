import { useEffect, useState } from 'react';
import { AlertTriangle, CheckCircle2, Play, ScrollText, XCircle } from 'lucide-react';
import { t } from '../../i18n';
import { Btn, cx } from '../../components/ui';
import { adminCall, useAdmin, type DoctorRow, type LogRow } from './api';
import { Card, Chip, Empty, Spinner, THead, timeAgo, TRow, type Tone } from './parts';

const LV: Record<DoctorRow['level'], { tone: Tone; icon: JSX.Element; label: string }> = {
  ok: { tone: 'ok', icon: <CheckCircle2 size={15} className="text-ok" />, label: 'adm_t_ok' },
  warn: { tone: 'warn', icon: <AlertTriangle size={15} className="text-warn" />, label: 'adm_t_warn' },
  error: { tone: 'bad', icon: <XCircle size={15} className="text-bad" />, label: 'adm_t_error' },
};

export const actionTone = (a: string): Tone => (/delete|remove|relog/.test(a) ? 'bad' : /disable|override|reset/.test(a) ? 'warn' : /create|add|set|save/.test(a) ? 'accent' : 'muted');

/** Log details arrive as text or as the table the server stored ({ amount, extra }, { from, to }, ...) */
function fmtVal(v: unknown): string {
  if (v == null) return '';
  if (typeof v === 'number') return String(Math.round(v * 100) / 100);
  if (typeof v === 'string' || typeof v === 'boolean') return String(v);
  if (Array.isArray(v)) return v.map(fmtVal).join(' ');
  if (typeof v === 'object') {
    const o = v as Record<string, unknown>;
    if ('x' in o && 'y' in o) return [o.x, o.y, o.z].filter((n) => n != null).map(fmtVal).join(' ');
    return Object.entries(o).filter(([, x]) => x != null && x !== '').map(([k, x]) => `${k} ${fmtVal(x)}`).join(' · ');
  }
  return '';
}
function fmtDetails(v: unknown): string {
  if (v && typeof v === 'object' && !Array.isArray(v)) {
    const o = v as Record<string, unknown>;
    if ('from' in o && 'to' in o) return `${fmtVal(o.from)} \u2192 ${fmtVal(o.to)}`;
  }
  return fmtVal(v);
}

export default function Tools() {
  const [doc, setDoc] = useState<DoctorRow[] | null>(null);
  const [running, setRunning] = useState(false);
  const logs = useAdmin<LogRow[]>('logs', { limit: 60 });
  const run = async () => {
    setRunning(true);
    const r = await adminCall<DoctorRow[]>('doctor');
    setRunning(false);
    if (r.ok) setDoc(r.data || []);
  };
  useEffect(() => { run(); }, []);
  const counts = { ok: 0, warn: 0, error: 0 };
  doc?.forEach((d) => { counts[d.level] = (counts[d.level] || 0) + 1; });
  return (
    <div className="absolute inset-0 grid grid-cols-[440px_1fr] gap-[8px] px-9 py-6">
      <Card title={t('adm_t_doctor')} className="flex flex-col min-h-0" right={<Btn small variant="accent" ornId="adm-doctor" disabled={running} onClick={run}>{running ? <Spinner /> : <Play size={12} />}{t('adm_t_run')}</Btn>}>
        <div className="text-[13px] text-fg-3 -mt-1">{t('adm_t_doctor_desc')}</div>
        {doc && (
          <div className="flex gap-2 mt-3">
            <Chip tone="ok" dot>{counts.ok} {t('adm_t_ok')}</Chip><Chip tone="warn" dot>{counts.warn} {t('adm_t_warn')}</Chip><Chip tone="bad" dot>{counts.error} {t('adm_t_error')}</Chip>
          </div>
        )}
        <div className="flex-1 min-h-0 scrolly mt-4 flex flex-col gap-[4px]">
          {doc?.map((d, i) => (
            <div key={i} className={cx('flex items-start gap-3 px-3 py-[10px] border a-fade', d.level === 'error' ? 'border-bad/25 bg-bad/[.06]' : d.level === 'warn' ? 'border-warn/20 bg-warn/[.05]' : 'border-white/[.05] bg-black/20')}
              style={{ animationDelay: `${i * 25}ms` }}>
              <span className="mt-[1px]">{LV[d.level]?.icon}</span>
              <span className="text-[13px] text-fg-2 leading-snug">{d.text}</span>
            </div>
          ))}
        </div>
      </Card>
      <div className="glass-dark flex flex-col min-h-0">
        <div className="flex items-center gap-2 px-4 pt-4 pb-3">
          <span className="w-[3px] h-[12px] bg-accent" /><span className="label text-[12px] text-fg">{t('adm_t_logs')}</span>
          <span className="flex-1" />{logs.loading && <Spinner />}
        </div>
        <THead cols={[[t('adm_t_when'), 'w-[90px]'], [t('adm_t_admin'), 'w-[150px]'], [t('adm_t_action'), 'w-[130px]'], [t('adm_t_target'), 'w-[180px]'], [t('adm_t_details'), 'flex-1']]} />
        <div className="flex-1 min-h-0 scrolly">
          {logs.data && logs.data.length === 0 && <Empty icon={<ScrollText size={20} />} title={t('adm_empty')} />}
          {logs.data?.map((l) => (
            <TRow key={l.id} className="!min-h-[40px]">
              <div className="w-[90px] text-[12px] text-fg-3">{timeAgo(l.at)}</div>
              <div className="w-[150px] text-[13px] text-fg truncate">{l.admin}</div>
              <div className="w-[130px]"><Chip tone={actionTone(l.action)}>{l.action}</Chip></div>
              <div className="w-[180px] font-mono text-[11px] text-fg-2 truncate">{l.target || '—'}</div>
              <div className="flex-1 min-w-0 text-[12px] text-fg-3 truncate">{fmtDetails(l.details)}</div>
            </TRow>
          ))}
        </div>
      </div>
    </div>
  );
}
