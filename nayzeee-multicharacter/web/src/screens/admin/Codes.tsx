import { useState } from 'react';
import { Check, Copy, Plus, Ticket, Trash2, Wand2 } from 'lucide-react';
import { t } from '../../i18n';
import { cue } from '../../lib/audio';
import { useStore } from '../../lib/store';
import { Btn, cx } from '../../components/ui';
import { adminDo, useAdmin, type CodeRow } from './api';
import { ArmButton } from './Players';
import { Card, Chip, Empty, FieldLabel, NumField, Spinner, THead, timeAgo, TRow } from './parts';

function copy(text: string) {
  // NUI has no async clipboard permission: use the textarea + execCommand path
  const ta = document.createElement('textarea');
  ta.value = text; ta.style.position = 'fixed'; ta.style.opacity = '0';
  document.body.appendChild(ta); ta.select();
  try { document.execCommand('copy'); } catch { /* ignore */ }
  ta.remove();
}

function CopyBtn({ code }: { code: string }) {
  const [done, setDone] = useState(false);
  return (
    <button title={t('adm_k_copy')} onClick={(e) => { e.stopPropagation(); copy(code); cue('tick'); setDone(true); useStore.getState().toast('info', `${t('adm_k_copied')} · ${code}`); window.setTimeout(() => setDone(false), 1400); }}
      className={cx('w-[30px] h-[30px] grid place-items-center rounded-[4px] transition-colors', done ? 'bg-ok/15 text-ok' : 'bg-white/[.05] text-fg-2 hover:text-fg hover:bg-white/10')}>
      {done ? <Check size={14} /> : <Copy size={14} />}
    </button>
  );
}

export default function Codes() {
  const { data, loading, reload } = useAdmin<CodeRow[]>('codes');
  const [code, setCode] = useState('');
  const [slots, setSlots] = useState(1);
  const [uses, setUses] = useState(1);
  const [busy, setBusy] = useState(false);
  const [fresh, setFresh] = useState<string | null>(null);

  const createCode = async () => {
    if (busy) return;
    setBusy(true);
    const r = await adminDo<CodeRow>('createCode', { code: code.trim().toUpperCase() || undefined, slots, uses });
    setBusy(false);
    if (r.ok) {
      const c = r.data?.code || code.trim().toUpperCase();
      setFresh(c); setCode('');
      useStore.getState().toast('success', t('adm_k_made', c));
      reload();
    }
  };

  return (
    <div className="absolute inset-0 grid grid-cols-[380px_1fr] gap-[8px] px-9 py-6">
      <Card title={t('adm_k_create')} className="self-start">
        <FieldLabel hint="A–Z 0–9 -">{t('adm_k_code')}</FieldLabel>
        <input className="field font-mono !text-[14px] tracking-[.12em] uppercase" maxLength={32} placeholder={t('adm_k_code_ph')} value={code}
          onChange={(e) => setCode(e.target.value.replace(/[^a-z0-9-]/gi, ''))} />
        <div className="grid grid-cols-2 gap-3 mt-4">
          <div><FieldLabel hint="1–5">{t('adm_k_slots')}</FieldLabel><NumField value={slots} min={1} max={5} onChange={setSlots} width={160} /></div>
          <div><FieldLabel hint="1–10000">{t('adm_k_uses')}</FieldLabel><NumField value={uses} min={1} max={10000} onChange={setUses} width={160} /></div>
        </div>
        <Btn variant="accent" ornId="adm-code" className="w-full mt-5" disabled={busy} onClick={createCode}>{code.trim() ? <Plus size={15} /> : <Wand2 size={15} />}{t('adm_k_create')}</Btn>
        {fresh && (
          <div className="mt-4 flex items-center gap-3 p-3 border border-accent/40 bg-accent/[.08] a-down">
            <Ticket size={16} className="text-accent-hi" />
            <span className="flex-1 font-mono text-[16px] tracking-[.14em] text-white">{fresh}</span>
            <CopyBtn code={fresh} />
          </div>
        )}
      </Card>
      <div className="glass-dark flex flex-col min-h-0">
        <THead cols={[[t('adm_k_code'), 'flex-1'], [t('adm_k_slots'), 'w-[70px]'], [t('adm_k_used'), 'w-[150px]'], [t('adm_k_created'), 'w-[110px]'], ['', 'w-[150px]']]} />
        <div className="flex-1 min-h-0 scrolly">
          {loading && !data && <div className="p-6"><Spinner /></div>}
          {data && data.length === 0 && <Empty icon={<Ticket size={20} />} title={t('adm_k_none')} />}
          {data?.map((c) => {
            const used = c.used ?? 0;
            const pct = c.uses ? Math.min(1, used / c.uses) : 0;
            const spent = used >= c.uses;
            return (
              <TRow key={c.code} className={c.code === fresh ? 'bg-accent/[.06]' : ''}>
                <div className="flex-1 min-w-0 flex items-center gap-3">
                  <span className={cx('font-mono text-[15px] tracking-[.12em] truncate', spent ? 'text-fg-3 line-through decoration-white/20' : 'text-fg')}>{c.code}</span>
                  {spent && <Chip>{t('adm_k_spent')}</Chip>}
                </div>
                <div className="w-[70px] display text-[20px] text-accent-hi">+{c.slots}</div>
                <div className="w-[150px]">
                  <div className="flex items-baseline justify-between"><span className="font-mono text-[12px] text-fg-2">{used} / {c.uses}</span></div>
                  <div className="h-[3px] bg-white/[.07] mt-[5px]"><div className="h-full bg-accent" style={{ width: `${pct * 100}%` }} /></div>
                </div>
                <div className="w-[110px] text-[12px] text-fg-3">{timeAgo(c.createdAt)}</div>
                <div className="w-[150px] flex justify-end gap-2">
                  <CopyBtn code={c.code} />
                  <ArmButton label="" armed={t('confirm')} danger icon={<Trash2 size={13} />}
                    onFire={async () => { const r = await adminDo('deleteCode', { code: c.code }, t('saved')); if (r.ok) reload(); }} />
                </div>
              </TRow>
            );
          })}
        </div>
      </div>
    </div>
  );
}
