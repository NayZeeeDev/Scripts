// Character card (contract §20): the full profile of a character, opened from the lobby header or the I key.
import type { ReactNode } from 'react';
import { Briefcase, Cake, CalendarDays, Clock, Flag, Hourglass, Landmark, MapPin, PencilLine, Phone, Ruler, UserRound, Wallet } from 'lucide-react';
import { useStore } from '../lib/store';
import { cue } from '../lib/audio';
import { t } from '../i18n';
import { dateDisplay, money, playtime, relTime, two } from '../lib/format';
import { Avatar, Btn, cx, Micro, Modal } from '../components/ui';

function Cell({ icon, label, value, cls, wide }: { icon: ReactNode; label: string; value: ReactNode; cls?: string; wide?: boolean }) {
  return (
    <div className={cx('glass-soft px-4 py-[11px] min-w-0', wide && 'col-span-3')}>
      <div className="flex items-center gap-[6px] text-fg-3">
        <span className="text-accent-hi/80">{icon}</span>
        <Micro className="text-[8px]">{label}</Micro>
      </div>
      <div className={cx('display text-[21px] mt-[4px] truncate', cls || 'text-fg')}>{value}</div>
    </div>
  );
}

const absDate = (ts?: number) => {
  if (!ts) return '—';
  const d = new Date(ts < 1e12 ? ts * 1000 : ts);
  const iso = `${d.getFullYear()}-${String(d.getMonth() + 1).padStart(2, '0')}-${String(d.getDate()).padStart(2, '0')}`;
  return dateDisplay(iso);
};

export default function CharCardModal({ slot, onClose }: { slot: number; onClose: () => void }) {
  const c = useStore((s) => s.lobby?.characters.find((x) => x.slot === slot));
  const cfg = useStore((s) => s.cfg);
  const setModal = useStore((s) => s.setModal);
  if (!c) return null;
  const card = cfg?.card || {};
  const canRename = !!cfg?.rename?.enabled && !c.locked && !c.disabled;
  const bday = !!c.birthday && cfg?.birthday?.enabled !== false;
  const gender = c.gender === 'f' ? t('gender_f') : c.gender === 'm' ? t('gender_m') : '—';

  return (
    <Modal onClose={onClose} width={720} title={t('card_title')} code={`CHARACTER_FILE // SLOT_${two(slot)}`}>
      <div className="px-7 pb-7">
        {/* identity strip */}
        <div className="relative accent-block cut overflow-hidden flex items-center gap-4 px-5 py-4" style={{ ['--cut' as string]: '16px' }}>
          <Avatar name={c.name} src={c.avatar} size={56} className="ring-2 ring-white/75 shadow-[0_2px_10px_rgba(0,0,0,.35)] !text-black/70" />
          <div className="min-w-0 flex-1">
            <div className="micro text-[9px] text-black/55 font-semibold">{t('slot_n', two(slot))} · {c.job?.label || t('unemployed')}</div>
            <div className="display text-[40px] leading-[.95] mt-[4px] text-white truncate drop-shadow-[0_1px_1px_rgba(0,0,0,.25)]">{c.name}</div>
            <div className="micro text-[10px] text-white/75 mt-[4px] truncate">{c.job?.gradeLabel || '—'}<span className="text-black/40 mx-2">//</span>ID {c.id}</div>
          </div>
          {bday && (
            <div className="shrink-0 flex items-center gap-2 px-3 h-[34px] rounded-full bg-black/25 text-white">
              <Cake size={16} /><span className="micro text-[9px] font-semibold">{t('bday_today')}</span>
            </div>
          )}
        </div>

        <Micro className="text-[9px] text-fg-3 mt-5 mb-2">{t('card_identity')}</Micro>
        <div className="grid grid-cols-3 gap-[6px]">
          <Cell icon={<UserRound size={12} />} label={t('age')} value={c.age != null ? String(c.age) : '—'} />
          <Cell icon={<CalendarDays size={12} />} label={t('dob')} value={dateDisplay(c.dob)} cls={bday ? 'text-accent-hi' : undefined} />
          <Cell icon={<UserRound size={12} />} label={t('gender')} value={gender} />
          <Cell icon={<Ruler size={12} />} label={t('height')} value={c.height ? `${c.height} cm` : '—'} />
          <Cell icon={<Flag size={12} />} label={t('nationality')} value={c.nationality || '—'} />
          {card.phone !== false
            ? <Cell icon={<Phone size={12} />} label={t('phone')} value={c.phone || '—'} />
            : <Cell icon={<Briefcase size={12} />} label={t('job')} value={c.job?.label || t('unemployed')} />}
        </div>

        {card.money !== false && (
          <>
            <Micro className="text-[9px] text-fg-3 mt-5 mb-2">{t('card_finances')}</Micro>
            <div className="grid grid-cols-3 gap-[6px]">
              <Cell icon={<Wallet size={12} />} label={t('cash')} value={money(c.cash)} cls="text-ok" />
              <Cell icon={<Landmark size={12} />} label={t('bank')} value={money(c.bank)} cls="text-accent-hi" />
              <Cell icon={<Wallet size={12} />} label={t('card_total')} value={money((c.cash || 0) + (c.bank || 0))} />
            </div>
          </>
        )}

        <Micro className="text-[9px] text-fg-3 mt-5 mb-2">{t('card_activity')}</Micro>
        <div className="grid grid-cols-3 gap-[6px]">
          <Cell icon={<Hourglass size={12} />} label={t('card_playtime')} value={playtime(c.playtime)} />
          <Cell icon={<CalendarDays size={12} />} label={t('card_created')} value={absDate(c.createdAt)} />
          <Cell icon={<Clock size={12} />} label={t('last_played')} value={relTime(c.lastPlayed)} />
          {card.location !== false && (
            <Cell wide icon={<MapPin size={12} />} label={t('card_last_seen')} value={c.location || t('card_unknown_loc')} cls={c.location ? undefined : 'text-fg-3'} />
          )}
        </div>

        {c.backstory && (
          <>
            <Micro className="text-[9px] text-fg-3 mt-5 mb-2">{t('backstory')}</Micro>
            <div className="glass-soft px-4 py-3 text-[13px] leading-relaxed text-fg-2 max-h-[96px] overflow-y-auto whitespace-pre-line">{c.backstory}</div>
          </>
        )}

        <div className="flex gap-2 justify-end mt-6">
          {canRename && (
            <Btn onClick={() => { cue('click'); setModal({ kind: 'rename', slot }); }}>
              <PencilLine size={14} />{t('rename')}
            </Btn>
          )}
          <Btn variant="accent" ornId="card-close" onClick={onClose}>{t('close')}</Btn>
        </div>
      </div>
    </Modal>
  );
}
