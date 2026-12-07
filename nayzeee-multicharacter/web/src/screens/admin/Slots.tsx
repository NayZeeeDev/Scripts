import { useEffect, useRef, useState } from 'react';
import { BadgeCheck, Gem, KeyRound, Layers, MessageCircle, Plus, Search, Ticket } from 'lucide-react';
import { t } from '../../i18n';
import { Btn, cx } from '../../components/ui';
import { adminCall, adminDo, type SlotInfo } from './api';
import { Card, Chip, Empty, FieldLabel, NumField, Spinner } from './parts';

const SRC: { k: string; label: string; icon: JSX.Element }[] = [
  { k: 'ace', label: 'adm_s_src_ace', icon: <KeyRound size={15} /> },
  { k: 'license', label: 'adm_s_src_license', icon: <BadgeCheck size={15} /> },
  { k: 'discord', label: 'adm_s_src_discord', icon: <MessageCircle size={15} /> },
  { k: 'codes', label: 'adm_s_src_codes', icon: <Ticket size={15} /> },
];

export default function Slots() {
  const [target, setTarget] = useState(() => new URLSearchParams(location.search).get('target') || '');
  const [info, setInfo] = useState<SlotInfo | null>(null);
  const [busy, setBusy] = useState(false);
  const [extra, setExtra] = useState(0);
  const [add, setAdd] = useState(1);
  const used = target.trim();

  const lookup = async () => {
    if (!used || busy) return;
    setBusy(true);
    const r = await adminCall<SlotInfo>('slots', { target: used });
    setBusy(false);
    if (r.ok && r.data) { setInfo(r.data); setExtra(r.data.extra); } else setInfo(null);
  };
  const writing = useRef(false);
  const [saving, setSaving] = useState(false);
  const write = async (action: 'setSlots' | 'addSlots', data: Record<string, unknown>) => {
    if (writing.current) return;
    writing.current = true; setSaving(true);
    try {
      const r = await adminDo<SlotInfo>(action, { target: used, ...data }, t('saved'));
      if (r.ok && r.data) { setInfo(r.data); setExtra(r.data.extra); }
    } finally { writing.current = false; setSaving(false); }
  };
  // dev: ?target=… looks up on open
  useEffect(() => { if (used) lookup(); }, []);

  const max = info?.max ?? 0;
  const total = info?.total ?? 0;
  const seg = Math.max(max, total, 1);
  return (
    <div className="absolute inset-0 scrolly px-9 py-6">
      <div className="flex items-end gap-3 max-w-[720px]">
        <div className="flex-1">
          <FieldLabel>{t('adm_s_target')}</FieldLabel>
          <div className="relative">
            <Search size={16} className="absolute left-[14px] top-1/2 -translate-y-1/2 text-fg-3" />
            <input className="field !pl-[40px] font-mono !text-[14px]" placeholder="12 · license:a1b2c3…" value={target}
              onChange={(e) => setTarget(e.target.value)} onKeyDown={(e) => { if (e.key === 'Enter') lookup(); }} />
          </div>
        </div>
        <Btn variant="accent" ornId="adm-slots" disabled={!used || busy} onClick={lookup} className="!h-[46px]">{busy ? <Spinner /> : <Search size={15} />}{t('adm_s_lookup')}</Btn>
      </div>

      {!info && <Empty icon={<Layers size={22} />} title={t('adm_slots')} sub={t('adm_s_hint')} />}
      {info && (
        <div className="grid grid-cols-[1.15fr_1fr] gap-[8px] mt-6 a-up">
          <Card title={info.name || info.owner || used} right={info.online ? <Chip tone="ok" dot>{t('adm_online')}</Chip> : <Chip>{t('adm_offline')}</Chip>}>
            <div className="font-mono text-[11px] text-fg-4 -mt-1 mb-4 truncate">{info.owner}</div>
            <div className="flex items-end gap-8">
              <div><div className="micro text-[8px] text-fg-3">{t('adm_s_base')}</div><div className="display text-[48px] leading-none mt-2 text-fg">{info.base}</div></div>
              <div className="display text-[30px] text-fg-4 pb-1">+</div>
              <div><div className="micro text-[8px] text-fg-3">{t('adm_s_extra')}</div><div className="display text-[48px] leading-none mt-2 text-accent-hi">{info.extra}</div></div>
              <div className="display text-[30px] text-fg-4 pb-1">=</div>
              <div><div className="micro text-[8px] text-fg-3">{t('adm_s_total')}</div><div className="display text-[48px] leading-none mt-2 text-white">{total}</div></div>
              {max > 0 && <div className="ml-auto text-right"><div className="micro text-[8px] text-fg-3">{t('adm_s_max')}</div><div className="display text-[28px] leading-none mt-2 text-fg-3">{max}</div></div>}
            </div>
            <div className="flex gap-[3px] mt-6">
              {Array.from({ length: seg }, (_, i) => (
                <span key={i} className={cx('flex-1 h-[8px]', i < info.base ? 'bg-white/55' : i < total ? 'bg-accent shadow-[0_0_8px_rgb(var(--accent)/.6)]' : 'bg-white/[.07]')} />
              ))}
            </div>
            <div className="divider my-5 opacity-50" />
            <div className="grid grid-cols-2 gap-5">
              <div>
                <FieldLabel>{t('adm_s_set')}</FieldLabel>
                <div className="flex gap-2"><NumField value={extra} min={0} max={50} onChange={setExtra} /><Btn disabled={saving} onClick={() => write('setSlots', { extra })}>{t('adm_s_set_btn')}</Btn></div>
              </div>
              <div>
                <FieldLabel>{t('adm_s_add')}</FieldLabel>
                <div className="flex gap-2"><NumField value={add} min={1} max={20} onChange={setAdd} /><Btn variant="accent" ornId="adm-addslots" disabled={saving} onClick={() => write('addSlots', { amount: add })}><Plus size={14} />{t('adm_s_add')}</Btn></div>
              </div>
            </div>
          </Card>
          <Card title={t('adm_s_sources')} right={info.source && <Chip tone="accent"><Gem size={9} />{info.source} · {t('adm_s_winner')}</Chip>}>
            <div className="flex flex-col gap-[5px]">
              {SRC.map((s) => {
                const v = info.sources?.[s.k];
                const win = info.source === s.k;
                return (
                  <div key={s.k} className={cx('flex items-center gap-3 px-3 h-[50px] border', win ? 'border-accent/40 bg-accent/[.08]' : 'border-white/[.05] bg-black/25')}>
                    <span className={win ? 'text-accent-hi' : 'text-fg-3'}>{s.icon}</span>
                    <span className="flex-1 text-[14px] text-fg-2">{t(s.label)}</span>
                    <span className={cx('display text-[24px]', v ? 'text-fg' : 'text-fg-4')}>{v ?? '—'}</span>
                  </div>
                );
              })}
            </div>
          </Card>
        </div>
      )}
    </div>
  );
}
