import { useState } from 'react';
import { BedDouble, Crosshair, Pencil, Plus, Search } from 'lucide-react';
import { post } from '../../lib/nui';
import { useStore } from '../../lib/store';
import { cue } from '../../lib/audio';
import { t } from '../../i18n';
import { Btn, cx } from '../../components/ui';
import { useAdmin, type BedRow, type Vec } from './api';
import { Card, Chip, Empty, FieldLabel, Spinner, THead, timeAgo, TRow } from './parts';
import { useAdminUi } from './state';

const MODEL_RE = /^[A-Za-z0-9_]{1,64}$/;
const f2 = (n: number) => (n >= 0 ? '+' : '') + n.toFixed(2);
export const fmtOffset = (o?: Vec | null) => (o ? `${f2(o.x)}  ${f2(o.y)}  ${f2(o.z)}` : '');

interface Nearest { ok: boolean; msg?: string; model?: string; label?: string; source?: 'config' | 'custom'; offset?: Vec | null; heading?: number | null; distance?: number }

/** adminBed nearest → open the editor on the bed next to the admin */
export async function editNearest() {
  cue('click');
  const r = await post<Nearest>('adminBed', { op: 'nearest' });
  if (!r || !r.ok || !r.model) { cue('error'); useStore.getState().toast('error', r?.msg || t('adm_b_nearest_none')); return; }
  useAdminUi.setState({ editor: { seq: Date.now(), model: r.model, label: r.label, offset: r.offset ?? null, heading: r.heading ?? null, source: r.source, isNew: !r.source } });
}

export default function Beds() {
  const { data, loading } = useAdmin<BedRow[]>('beds');
  const [q, setQ] = useState('');
  const [model, setModel] = useState('');
  const [label, setLabel] = useState('');
  const s = q.trim().toLowerCase();
  const rows = (data || [])
    .filter((b) => !s || b.model.toLowerCase().includes(s) || b.label?.toLowerCase().includes(s))
    .sort((a, b) => (a.source === b.source ? a.model.localeCompare(b.model) : a.source === 'custom' ? -1 : 1));
  const nCustom = (data || []).filter((b) => b.source === 'custom').length;
  const valid = MODEL_RE.test(model.trim());
  const open = (b: BedRow) => { cue('click'); useAdminUi.setState({ editor: { seq: Date.now(), model: b.model, label: b.label, offset: b.offset ?? null, heading: b.heading ?? null, source: b.source } }); };
  const add = () => {
    if (!valid) return;
    const m = model.trim().toLowerCase();
    const known = data?.find((b) => b.model.toLowerCase() === m);
    cue('confirm');
    useAdminUi.setState({ editor: known ? { seq: Date.now(), model: known.model, label: label || known.label, offset: known.offset ?? null, heading: known.heading ?? null, source: known.source } : { seq: Date.now(), model: m, label: label.trim() || undefined, isNew: true } });
  };

  return (
    <div className="absolute inset-0 grid grid-cols-[380px_1fr] gap-[8px] px-9 py-6">
      <div className="flex flex-col gap-[8px] self-start">
        <Card title={t('adm_b_add')}>
          <div className="text-[13px] text-fg-3 -mt-1 mb-4 leading-snug">{t('adm_b_hint')}</div>
          <FieldLabel hint="A–Z 0–9 _">{t('adm_b_model')}</FieldLabel>
          <input className={cx('field font-mono !text-[14px]', model && !valid && 'err')} maxLength={64} placeholder={t('adm_b_model_ph')} value={model}
            onChange={(e) => setModel(e.target.value.trim())} onKeyDown={(e) => { if (e.key === 'Enter') add(); }} />
          <div className="mt-3"><FieldLabel>{t('adm_b_label')}</FieldLabel>
            <input className="field !text-[14px]" maxLength={64} placeholder={t('adm_b_label_ph')} value={label} onChange={(e) => setLabel(e.target.value)} />
          </div>
          <Btn variant="accent" ornId="adm-bed-add" className="w-full mt-5" disabled={!valid} onClick={add}><Plus size={15} />{t('adm_b_start')}</Btn>
        </Card>
        <button onMouseEnter={() => cue('hover')} onClick={editNearest}
          className="group glass-dark cut cut-sm flex items-center gap-4 px-4 h-[68px] text-left lift hover:border-accent/40">
          <span className="w-[40px] h-[40px] rounded-full grid place-items-center bg-accent/15 text-accent-hi group-hover:bg-accent group-hover:text-black transition-colors"><Crosshair size={18} /></span>
          <span className="flex-1">
            <span className="display block text-[20px] text-fg">{t('adm_b_nearest')}</span>
            <span className="micro block text-[8px] text-fg-3 mt-[3px]">adminBed · nearest</span>
          </span>
        </button>
      </div>

      <div className="glass-dark flex flex-col min-h-0">
        <div className="flex items-center gap-3 px-4 pt-4 pb-3">
          <div className="relative w-[300px]">
            <Search size={14} className="absolute left-[12px] top-1/2 -translate-y-1/2 text-fg-3" />
            <input className="field !h-[36px] !pl-[34px] !text-[13px] font-mono" placeholder={t('adm_b_search')} value={q} onChange={(e) => setQ(e.target.value)} />
          </div>
          <span className="flex-1" />
          {loading && <Spinner />}
          <Chip tone="accent">{nCustom} {t('adm_b_custom')}</Chip>
          <Chip>{t('adm_b_count', (data || []).length)}</Chip>
        </div>
        <THead cols={[[t('adm_b_model'), 'flex-1'], [t('adm_b_label'), 'w-[200px]'], ['', 'w-[92px]'], [t('adm_e_offset'), 'w-[200px]'], [t('adm_k_created'), 'w-[120px]'], ['', 'w-[80px]']]} />
        <div className="flex-1 min-h-0 scrolly">
          {data && rows.length === 0 && <Empty icon={<BedDouble size={20} />} title={t('adm_b_none')} />}
          {rows.map((b) => {
            const tuned = !!b.offset || b.heading != null;
            return (
              <TRow key={b.model} onClick={() => open(b)} className="group">
                <div className="flex-1 min-w-0 flex items-center gap-3">
                  <BedDouble size={15} className={b.source === 'custom' ? 'text-accent-hi' : 'text-fg-4'} />
                  <span className="font-mono text-[13px] text-fg truncate">{b.model}</span>
                </div>
                <div className="w-[200px] text-[13px] text-fg-2 truncate">{b.label || '—'}</div>
                <div className="w-[92px]"><Chip tone={b.source === 'custom' ? 'accent' : 'muted'}>{b.source === 'custom' ? t('adm_b_custom') : t('adm_b_config')}</Chip></div>
                <div className="w-[200px] min-w-0">
                  {tuned ? (
                    <div className="flex items-center gap-2"><Chip tone="ok">{t('adm_b_tuned')}</Chip>
                      <span className="font-mono text-[10px] text-fg-3 truncate">{b.heading != null ? `${Math.round(b.heading)}°` : ''}</span></div>
                  ) : <Chip>{t('adm_b_auto')}</Chip>}
                  {b.offset && <div className="font-mono text-[10px] text-fg-4 mt-[3px] whitespace-pre">{fmtOffset(b.offset)}</div>}
                </div>
                <div className="w-[120px] text-[12px] text-fg-3 truncate">{b.updatedAt ? `${timeAgo(b.updatedAt)}${b.author ? ` · ${b.author}` : ''}` : '—'}</div>
                <div className="w-[80px] flex justify-end">
                  <span className="label inline-flex items-center gap-[6px] h-[28px] px-3 rounded-[4px] text-[11px] bg-white/[.06] text-fg-2 group-hover:bg-accent group-hover:text-black transition-colors"><Pencil size={12} />{t('adm_b_edit')}</span>
                </div>
              </TRow>
            );
          })}
        </div>
      </div>
    </div>
  );
}
