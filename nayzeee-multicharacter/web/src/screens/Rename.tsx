// Lobby rename (contract §16): first / last name with the Create rules, cooldown + cost shown up front.
import { useEffect, useMemo, useState } from 'react';
import { Clock, PencilLine, Wallet } from 'lucide-react';
import { useStore } from '../lib/store';
import { post } from '../lib/nui';
import { cue } from '../lib/audio';
import { t } from '../i18n';
import { money } from '../lib/format';
import { capitalize, nameError, regOpts } from '../lib/validate';
import { Avatar, Btn, cx, Modal } from '../components/ui';
import { Field } from './Create';
import type { CharacterNui } from '../lib/types';

type Errors = Partial<Record<'firstname' | 'lastname', string>>;

export function cooldownLeft(at?: number | null): string | null {
  if (!at) return null;
  const ms = (at < 1e12 ? at * 1000 : at) - Date.now();
  if (ms <= 0) return null;
  const h = ms / 3600000;
  if (h < 24) return t('rename_cooldown_hours', Math.max(1, Math.ceil(h)));
  const d = Math.ceil(h / 24);
  return d === 1 ? t('rename_cooldown_day') : t('rename_cooldown_days', d);
}

/** Splits "First Last" when the payload lacks firstname/lastname */
export function nameParts(c: Pick<CharacterNui, 'name' | 'firstname' | 'lastname'>): [string, string] {
  if (c.firstname || c.lastname) return [c.firstname || '', c.lastname || ''];
  const p = (c.name || '').trim().split(/\s+/);
  return [p[0] || '', p.slice(1).join(' ')];
}

export default function RenameModal({ slot, onClose }: { slot: number; onClose: () => void }) {
  const cfg = useStore((s) => s.cfg)!;
  const c = useStore((s) => s.lobby?.characters.find((x) => x.slot === slot));
  const toast = useStore((s) => s.toast);
  const R = useMemo(() => regOpts(cfg), [cfg]);
  const [first0, last0] = c ? nameParts(c) : ['', ''];
  const [f, setF] = useState({ firstname: first0, lastname: last0 });
  const [touched, setTouched] = useState<Record<string, boolean>>({});
  const [errors, setErrors] = useState<Errors>({});
  const [busy, setBusy] = useState(false);
  const [, tick] = useState(0);
  useEffect(() => { const i = window.setInterval(() => tick((n) => n + 1), 30000); return () => window.clearInterval(i); }, []);
  if (!c) return null;

  const rn = cfg.rename || {};
  const cost = Math.max(0, Number(rn.cost) || 0);
  const account = rn.account === 'cash' ? 'cash' : 'bank';
  const balance = account === 'cash' ? c.cash : c.bank;
  const short = cost > 0 && balance != null && balance < cost;
  const wait = cooldownLeft(c.renameAvailableAt);

  const live: Errors = {};
  for (const k of ['firstname', 'lastname'] as const) { const e = nameError(f[k], R); if (e) live[k] = e; }
  const same = capitalize(f.firstname.trim()) === first0 && capitalize(f.lastname.trim()) === last0;
  const shown: Errors = {};
  for (const k of ['firstname', 'lastname'] as const) shown[k] = errors[k] || (touched[k] ? live[k] : undefined);
  const blocked = !!wait || short || busy || same || Object.keys(live).length > 0;

  const set = (k: 'firstname' | 'lastname', v: string) => { setF((p) => ({ ...p, [k]: v })); if (errors[k]) setErrors((p) => ({ ...p, [k]: undefined })); };

  const submit = async () => {
    setTouched({ firstname: true, lastname: true });
    if (Object.keys(live).length) { cue('error'); return; }
    if (blocked) return;
    setBusy(true);
    const r = await post<{ ok: boolean; msg?: string; errors?: Errors }>('rename', { slot, firstname: capitalize(f.firstname.trim()), lastname: capitalize(f.lastname.trim()) });
    setBusy(false);
    if (r?.ok) { cue('confirm'); toast('success', r.msg || t('renamed')); onClose(); }
    else { cue('error'); if (r?.errors) setErrors(r.errors); toast('error', r?.msg || t('v_fix')); }
  };

  return (
    <Modal onClose={onClose} width={560} title={t('rename_title')} code={`RECORD_EDIT // SLOT_${String(slot).padStart(2, '0')}`}>
      <div className="px-7 pb-7">
        <div className="glass-soft flex items-center gap-3 px-4 py-3">
          <Avatar name={c.name} src={c.avatar} size={40} ring="accent" />
          <div className="min-w-0 flex-1">
            <div className="micro text-[8px] text-fg-3">{t('rename_current')}</div>
            <div className="display text-[24px] text-fg truncate mt-[2px]">{c.name}</div>
          </div>
          <PencilLine size={18} className="text-accent-hi/70" />
        </div>

        <div className="grid grid-cols-2 gap-4 mt-5">
          <Field label={t('firstname')} error={shown.firstname}>
            <input autoFocus className={cx('field', shown.firstname && 'err')} maxLength={R.nameMax + 4} placeholder={t('firstname_ph')} value={f.firstname}
              onChange={(e) => set('firstname', e.target.value)} onBlur={() => setTouched((p) => ({ ...p, firstname: true }))}
              onKeyDown={(e) => { if (e.key === 'Enter') submit(); }} />
          </Field>
          <Field label={t('lastname')} error={shown.lastname}>
            <input className={cx('field', shown.lastname && 'err')} maxLength={R.nameMax + 4} placeholder={t('lastname_ph')} value={f.lastname}
              onChange={(e) => set('lastname', e.target.value)} onBlur={() => setTouched((p) => ({ ...p, lastname: true }))}
              onKeyDown={(e) => { if (e.key === 'Enter') submit(); }} />
          </Field>
        </div>

        <div className="grid grid-cols-2 gap-[6px] mt-1">
          <div className={cx('glass-dark px-4 py-3 flex items-center gap-3', wait && 'border-warn/30')}>
            <Clock size={16} className={wait ? 'text-warn' : 'text-fg-3'} />
            <div className="min-w-0">
              <div className="micro text-[8px] text-fg-3">{(rn.cooldownDays ?? 0) > 0 ? t('rename_every', rn.cooldownDays!) : t('rename')}</div>
              <div className={cx('text-[13px] font-medium mt-[2px] truncate', wait ? 'text-warn' : 'text-fg')}>{wait ? t('rename_cooldown', wait) : t('rename_ready')}</div>
            </div>
          </div>
          <div className={cx('glass-dark px-4 py-3 flex items-center gap-3', short && 'border-bad/30')}>
            <Wallet size={16} className={short ? 'text-bad' : 'text-fg-3'} />
            <div className="min-w-0">
              <div className="micro text-[8px] text-fg-3">{cost > 0 ? `${t(account === 'cash' ? 'cash' : 'bank')} · ${money(balance)}` : t('rename_free')}</div>
              <div className={cx('text-[13px] font-medium mt-[2px] truncate', short ? 'text-bad' : 'text-fg')}>
                {cost > 0 ? (short ? t('rename_short', t(`acc_${account}`)) : t('rename_cost', money(cost), t(`acc_${account}`))) : t('rename_free')}
              </div>
            </div>
          </div>
        </div>

        <div className="flex gap-2 justify-end mt-6">
          <Btn onClick={onClose}>{t('cancel')}</Btn>
          <Btn variant="accent" ornId="rename-submit" disabled={blocked} onClick={submit}><PencilLine size={15} />{busy ? t('working') : t('rename_submit')}</Btn>
        </div>
      </div>
    </Modal>
  );
}
