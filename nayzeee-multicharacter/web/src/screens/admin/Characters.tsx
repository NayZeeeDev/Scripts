import { useEffect, useMemo, useState } from 'react';
import { Archive as ArchiveIcon, ArchiveRestore, Ban, Check, Heart, PencilLine, RotateCcw, Search, ShieldCheck, Trash2, UserSearch, Users, X } from 'lucide-react';
import { useStore } from '../../lib/store';
import { cue } from '../../lib/audio';
import { t } from '../../i18n';
import { dateDisplay, money, playtime } from '../../lib/format';
import { capitalize, nameError, regOpts } from '../../lib/validate';
import { Avatar, Btn, cx, Dot, Modal, Segmented, Toggle } from '../../components/ui';
import { adminCall, adminDo, jobLabel, useDebounced, type ArchiveData, type CharDetail, type CharRow, type LinkRow } from './api';
import { ArmButton } from './Players';
import { Card, Chip, Empty, FieldLabel, KV, Spinner, timeAgo, TRow } from './parts';

function linksOf(d: CharDetail): LinkRow[] {
  const l = d.links;
  return Array.isArray(l) ? l : l?.links || [];
}

function RenameForm({ d, onDone }: { d: CharDetail; onDone: (name: string) => void }) {
  const cfg = useStore((s) => s.cfg)!;
  const R = useMemo(() => regOpts(cfg), [cfg]);
  const parts = (d.name || '').split(' ');
  const [f, setF] = useState({ firstname: d.firstname || parts[0] || '', lastname: d.lastname || parts.slice(1).join(' ') });
  const [errs, setErrs] = useState<Record<string, string | undefined>>({});
  const [busy, setBusy] = useState(false);
  const live = { firstname: nameError(f.firstname, R), lastname: nameError(f.lastname, R) };
  const save = async () => {
    if (busy) return;
    if (live.firstname || live.lastname) { setErrs(live); cue('error'); return; }
    setBusy(true);
    const r = await adminDo<{ name: string }>('rename', { id: d.id, firstname: capitalize(f.firstname.trim()), lastname: capitalize(f.lastname.trim()) }, t('renamed'));
    setBusy(false);
    if (r.ok) onDone(r.data?.name || `${capitalize(f.firstname.trim())} ${capitalize(f.lastname.trim())}`);
    else if (r.errors) setErrs(r.errors);
  };
  return (
    <div className="glass-soft p-4 mt-3 a-down">
      <div className="text-[12px] text-fg-3 mb-3">{t('adm_c_rename_desc')}</div>
      <div className="grid grid-cols-2 gap-3">
        {(['firstname', 'lastname'] as const).map((k) => (
          <div key={k}>
            <FieldLabel>{t(k)}</FieldLabel>
            <input className={cx('field !h-[40px] !text-[14px]', errs[k] && 'err')} value={f[k]} onChange={(e) => { setF({ ...f, [k]: e.target.value }); setErrs({ ...errs, [k]: undefined }); }}
              onKeyDown={(e) => { if (e.key === 'Enter') save(); }} />
            <div className="micro text-[8px] text-bad h-[12px] mt-[4px] normal-case tracking-[.04em]">{errs[k] || ''}</div>
          </div>
        ))}
      </div>
      <div className="flex justify-end gap-2 mt-1">
        <Btn small variant="accent" ornId="adm-rename" disabled={busy} onClick={save}><Check size={13} />{t('rename_submit')}</Btn>
      </div>
    </div>
  );
}

function DeleteModal({ d, onClose, onDeleted }: { d: CharDetail; onClose: () => void; onDeleted: () => void }) {
  const arch = useStore((s) => s.cfg?.archive);
  const archiving = !!arch?.enabled && (arch.days ?? 0) > 0;
  const [v, setV] = useState('');
  const [busy, setBusy] = useState(false);
  const [forever, setForever] = useState(false);
  const ok = v.trim().toLowerCase() === d.name.trim().toLowerCase();
  const go = async () => {
    if (!ok || busy) return;
    setBusy(true);
    const r = await adminDo('delete', { id: d.id, permanent: archiving && forever }, archiving && !forever ? t('adm_ar_moved', arch?.days ?? 7) : t('saved'));
    setBusy(false);
    if (r.ok) { onClose(); onDeleted(); }
  };
  useEffect(() => {
    const k = (e: KeyboardEvent) => { if (e.key === 'Escape') { e.stopImmediatePropagation(); onClose(); } };
    window.addEventListener('keydown', k, true);
    return () => window.removeEventListener('keydown', k, true);
  }, []);
  return (
    <div data-admin-modal>
      <Modal onClose={onClose} width={500} title={t('adm_c_delete_title', d.name)} code={`ADMIN_PURGE // ${d.id}`}>
        <div className="px-7 pb-7">
          <div className="flex gap-3 p-4 bg-bad/[.08] border border-bad/25 text-[13px] text-fg-2 leading-snug">
            <Trash2 size={18} className="text-bad shrink-0 mt-[1px]" />{d.online ? t('adm_c_delete_playing') : archiving && !forever ? t('adm_ar_delete_desc', arch?.days ?? 7) : t('adm_c_delete_desc')}
          </div>
          {archiving && (
            <label className="flex items-center gap-3 mt-4 cursor-pointer select-none text-[13px] text-fg-2">
              <Toggle on={forever} onChange={(v) => { cue('tick'); setForever(v); }} />{t('adm_ar_forever')}
            </label>
          )}
          <div className="micro text-[9px] text-fg-3 mt-5 mb-2">{t('delete_type', '\u0000').split('\u0000').map((part, i) => (
            <span key={i}>{i > 0 && <span className="text-fg normal-case tracking-normal font-body text-[12px] mx-1">{d.name}</span>}{part}</span>
          ))}</div>
          <input autoFocus className={cx('field', v && !ok && 'err')} value={v} onChange={(e) => setV(e.target.value)} placeholder={d.name} onKeyDown={(e) => { if (e.key === 'Enter') go(); }} />
          <div className="flex gap-2 justify-end mt-6">
            <Btn onClick={onClose}>{t('cancel')}</Btn>
            <Btn variant="danger" disabled={!ok || busy} onClick={go}><Trash2 size={15} />{t('delete_confirm')}</Btn>
          </div>
        </div>
      </Modal>
    </div>
  );
}

function Detail({ id, onClose, onChanged }: { id: string; onClose: () => void; onChanged: (patch: Partial<CharRow> | null) => void }) {
  const cfg = useStore((s) => s.cfg)!;
  const [d, setD] = useState<CharDetail | null>(null);
  const [renaming, setRenaming] = useState(false);
  const [del, setDel] = useState(false);
  const load = () => adminCall<CharDetail>('character', { id }).then((r) => { if (r.ok && r.data) setD(r.data); });
  useEffect(() => {
    let live = true;
    setD(null); setRenaming(false); setDel(false);
    adminCall<CharDetail>('character', { id }).then((r) => { if (live && r.ok && r.data) setD(r.data); });
    return () => { live = false; };
  }, [id]);

  if (!d) return <div className="p-8"><Spinner /></div>;
  const links = linksOf(d);
  const job = typeof d.job === 'object' ? d.job : undefined;
  const prefs = d.prefs || {};
  const label = (kind: 'themes' | 'moods' | 'poses' | 'couplePoses' | 'pets', v: unknown) => {
    const list = (cfg[kind] || []) as { id: string; label: string }[];
    return list.find((x) => x.id === v)?.label || (v ? String(v) : '—');
  };
  const prefRows: [string, string][] = [
    [t('adm_c_pref_theme'), label('themes', prefs.theme)], [t('adm_c_pref_mood'), label('moods', prefs.mood)],
    [t('adm_c_pref_pose'), label('poses', prefs.pose)], [t('adm_c_pref_couple'), label('couplePoses', prefs.couplePose)],
    [t('adm_c_pref_weapon'), prefs.weapon ? String(prefs.weapon) : '—'], [t('adm_c_pref_pet'), prefs.pet ? `${label('pets', prefs.pet)}${prefs.petName ? ` · ${prefs.petName}` : ''}` : '—'],
  ];

  return (
    <div key={d.id} className="absolute inset-0 flex flex-col a-right">
      {/* header */}
      <div className="relative px-6 pt-5 pb-5 overflow-hidden" style={{ background: 'linear-gradient(100deg, rgb(var(--accent) / .22), rgb(var(--accent) / .04) 60%, transparent)' }}>
        <span className="absolute left-0 top-0 bottom-0 w-[3px] bg-accent shadow-[0_0_12px_rgb(var(--accent))]" />
        <button onClick={() => { cue('back'); onClose(); }} className="absolute right-4 top-4 w-[30px] h-[30px] grid place-items-center rounded-full text-fg-3 hover:text-fg hover:bg-white/[.06]"><X size={16} /></button>
        <div className="flex items-center gap-4">
          <Avatar name={d.name} src={d.avatar} size={56} ring="accent" />
          <div className="min-w-0">
            <div className="flex items-center gap-2">
              <Chip tone="muted">{d.id}</Chip>
              {d.online && <Chip tone="ok" dot>{t('adm_c_online')}{d.onlineId != null ? ` · #${d.onlineId}` : ''}</Chip>}
              {d.disabled && <Chip tone="bad">{t('adm_c_disabled')}</Chip>}
            </div>
            <div className="display text-[38px] text-white leading-none mt-[8px] truncate">{d.name}</div>
            <div className="micro text-[9px] text-fg-2 mt-[6px]">{job?.label || jobLabel(d.job)}{job?.gradeLabel ? ` · ${job.gradeLabel}` : ''}</div>
          </div>
        </div>
      </div>

      <div className="flex-1 min-h-0 scrolly px-6 py-5 flex flex-col gap-4">
        <div className="grid grid-cols-4 gap-x-4 gap-y-4 glass-soft p-4">
          <KV k={t('adm_c_owner')} v={d.owner} mono className="col-span-2" />
          <KV k={t('adm_c_slot')} v={d.slot ?? '—'} />
          <KV k={t('adm_c_phone')} v={d.phone || '—'} mono />
          <KV k={t('adm_c_dob')} v={dateDisplay(d.dob)} />
          <KV k={t('adm_c_gender')} v={d.gender === 'f' ? t('gender_f') : d.gender === 'm' ? t('gender_m') : '—'} />
          <KV k={t('nationality')} v={d.nationality || '—'} />
          <KV k={t('height')} v={d.height ? `${d.height} cm` : '—'} />
          <KV k={t('cash')} v={<span className="text-ok">{money(d.cash)}</span>} />
          <KV k={t('bank')} v={<span className="text-accent-hi">{money(d.bank)}</span>} />
          <KV k={t('playtime')} v={playtime(d.playtime)} />
          <KV k={t('last_played')} v={timeAgo(d.lastPlayed)} />
          <KV k={t('adm_c_created')} v={timeAgo(d.createdAt)} />
          <KV k={t('adm_c_renamed')} v={timeAgo(d.renamedAt)} />
        </div>

        <Card title={t('adm_c_prefs')} right={
          <ArmButton label={t('adm_c_reset')} armed={t('confirm')} icon={<RotateCcw size={12} />}
            onFire={async () => { const r = await adminDo('resetPrefs', { id: d.id }, t('saved')); if (r.ok) load(); }} />
        }>
          <div className="grid grid-cols-3 gap-[6px]">
            {prefRows.map(([k, v]) => (
              <div key={k} className="bg-black/25 border border-white/[.05] px-3 py-[8px] min-w-0">
                <div className="micro text-[7px] text-fg-4">{k}</div>
                <div className="text-[13px] text-fg-2 truncate mt-[3px]">{v}</div>
              </div>
            ))}
          </div>
        </Card>

        <Card title={t('adm_c_links')} right={<span className="micro text-[9px] text-fg-3">{links.length}</span>}>
          {links.length === 0 && <div className="text-[13px] text-fg-3 py-2">{t('adm_c_no_links')}</div>}
          <div className="flex flex-col gap-[5px]">
            {links.map((l) => (
              <div key={l.id} className="flex items-center gap-3 bg-black/25 border border-white/[.05] px-3 py-[8px]">
                <Avatar name={l.other?.name || '?'} src={l.other?.avatar} size={30} ring={l.type === 'couple' ? 'love' : null} />
                <div className="flex-1 min-w-0">
                  <div className="text-[14px] text-fg font-medium truncate flex items-center gap-2">{l.other?.name || '—'}<Dot online={l.other?.online} /></div>
                  <div className="font-mono text-[10px] text-fg-4">{l.other?.id} · #{l.id}</div>
                </div>
                <Chip tone={l.type === 'couple' ? 'love' : 'muted'}>{l.type === 'couple' ? <Heart size={9} className="fill-current" /> : <Users size={9} />}{l.type === 'couple' ? t('type_couple') : t('type_squad')}</Chip>
                <ArmButton label={t('adm_c_unlink')} armed={t('confirm')} danger icon={<X size={12} />}
                  onFire={async () => { const r = await adminDo('removeLink', { linkId: l.id }, t('saved')); if (r.ok) load(); }} />
              </div>
            ))}
          </div>
        </Card>

        <Card title={t('adm_c_actions')}>
          <div className="flex flex-wrap gap-2">
            <Btn small variant={renaming ? 'line' : 'ghost'} onClick={() => setRenaming(!renaming)}><PencilLine size={13} />{t('rename')}</Btn>
            <Btn small onClick={async () => {
              const r = await adminDo<{ disabled: boolean }>('disable', { id: d.id, value: !d.disabled }, t('saved'));
              if (r.ok) { const v = r.data?.disabled ?? !d.disabled; setD({ ...d, disabled: v }); onChanged({ disabled: v }); }
            }}>{d.disabled ? <><ShieldCheck size={13} />{t('adm_c_enable')}</> : <><Ban size={13} />{t('adm_c_disable')}</>}</Btn>
            <span className="flex-1" />
            <Btn small variant="danger" onClick={() => setDel(true)}><Trash2 size={13} />{t('adm_c_delete')}</Btn>
          </div>
          {d.online && <div className="micro text-[8px] text-warn mt-3 normal-case tracking-[.04em]">{t('adm_c_delete_playing')}</div>}
          {renaming && <RenameForm d={d} onDone={(name) => { setRenaming(false); setD({ ...d, name }); onChanged({ name }); }} />}
        </Card>
      </div>
      {del && <DeleteModal d={d} onClose={() => setDel(false)} onDeleted={() => { onChanged(null); onClose(); }} />}
    </div>
  );
}

/** §19: characters deleted in the last N days. Restore puts them back in their slot (or the first free one). */
function ArchiveView() {
  const [q, setQ] = useState('');
  const dq = useDebounced(q.trim(), 320);
  const [data, setData] = useState<ArchiveData | null>(null);
  const [busy, setBusy] = useState<number | null>(null);
  const [tick, setTick] = useState(0);
  useEffect(() => {
    let live = true;
    adminCall<ArchiveData>('archive', { query: dq }).then((r) => { if (live) setData(r.ok && r.data ? r.data : { enabled: false, days: 0, rows: [] }); });
    return () => { live = false; };
  }, [dq, tick]);
  const restore = async (id: number) => {
    if (busy) return;
    setBusy(id);
    const r = await adminDo('restore', { id });
    setBusy(null);
    if (r.ok) setTick((n) => n + 1);
  };
  const purge = async (id: number) => {
    if (busy) return;
    setBusy(id);
    const r = await adminDo('purge', { id }, t('saved'));
    setBusy(null);
    if (r.ok) setTick((n) => n + 1);
  };
  const daysLeft = (ts: number) => Math.max(0, Math.ceil((ts - Date.now() / 1000) / 86400));
  return (
    <div className="flex-1 min-h-0 flex flex-col">
      <div className="relative">
        <Search size={16} className="absolute left-[14px] top-1/2 -translate-y-1/2 text-fg-3" />
        <input className="field !pl-[40px]" placeholder={t('adm_ar_search_ph')} value={q} onChange={(e) => setQ(e.target.value)} />
        {!data && <Spinner className="absolute right-[14px] top-1/2 -translate-y-1/2" />}
      </div>
      <div className="micro text-[8px] text-fg-4 mt-2">{data && (data.enabled ? t('adm_ar_hint', data.days) : t('adm_ar_off'))}</div>
      <div className="flex-1 min-h-0 scrolly mt-3 -mr-2 pr-2">
        {data && data.rows.length === 0 && <Empty icon={<ArchiveIcon size={20} />} title={t('adm_ar_empty')} sub={data.enabled ? t('adm_ar_hint', data.days) : t('adm_ar_off')} />}
        <div className="flex flex-col gap-[4px]">
          {data?.rows.map((r) => (
            <TRow key={r.id} className="!px-3 border border-white/[.05] bg-[#0a0b0c]/60 !min-h-[58px]">
              <Avatar name={r.name} size={34} />
              <div className="flex-1 min-w-0">
                <div className="flex items-center gap-2">
                  <span className="display text-[19px] text-fg truncate">{r.name}</span>
                  <Chip tone={daysLeft(r.purgeAt) <= 1 ? 'bad' : 'warn'}>{t('adm_ar_left', daysLeft(r.purgeAt))}</Chip>
                </div>
                <div className="micro text-[8px] text-fg-3 mt-[3px] truncate normal-case tracking-[.06em]">
                  <span className="font-mono">{r.originalId}</span><span className="mx-[6px] text-fg-4">·</span>{r.job || t('unemployed')}<span className="mx-[6px] text-fg-4">·</span>{t('slot_n', r.slot ?? '?')}
                </div>
              </div>
              <div className="text-right w-[150px]"><div className="micro text-[8px] text-fg-4">{t('adm_ar_deleted')}</div><div className="text-[13px] text-fg-2 mt-[2px]">{timeAgo(r.deletedAt)}</div></div>
              <div className="w-[170px] font-mono text-[10px] text-fg-4 truncate" title={r.deletedBy}>{r.deletedBy === 'player' ? t('adm_ar_by_player') : r.deletedBy}</div>
              <div className="w-[230px] flex justify-end gap-2">
                <Btn small variant="accent" ornId="adm-restore" disabled={busy != null} onClick={() => restore(r.id)}><ArchiveRestore size={13} />{t('adm_ar_restore')}</Btn>
                <ArmButton label="" armed={t('adm_ar_purge')} danger icon={<Trash2 size={13} />} onFire={() => purge(r.id)} />
              </div>
            </TRow>
          ))}
        </div>
      </div>
    </div>
  );
}

export default function Characters() {
  const [mode, setMode] = useState<'search' | 'archive'>(() => (new URLSearchParams(location.search).get('archive') ? 'archive' : 'search'));
  const [q, setQ] = useState(() => (new URLSearchParams(location.search).get('q') || ''));
  const dq = useDebounced(q.trim(), 320);
  const [res, setRes] = useState<CharRow[] | null>(null);
  const [loading, setLoading] = useState(false);
  const [sel, setSel] = useState<string | null>(null);

  useEffect(() => {
    if (dq.length < 2) { setRes(null); setLoading(false); return; }
    let live = true;
    setLoading(true);
    adminCall<CharRow[]>('search', { query: dq }).then((r) => { if (!live) return; setLoading(false); setRes(r.ok ? r.data || [] : []); });
    return () => { live = false; };
  }, [dq]);

  // dev deep-link: ?char=<id> opens the drawer on the first result
  useEffect(() => { const c = new URLSearchParams(location.search).get('char'); if (c && res?.length && !sel) setSel(c === '1' ? res[0].id : c); }, [res]);

  return (
    <div className="absolute inset-0 flex">
      <div className={cx('flex flex-col py-6 pl-9 transition-[width] duration-300', sel && mode === 'search' ? 'w-[470px] pr-5' : 'flex-1 pr-9')}>
        <Segmented className="mb-4 self-start" value={mode} onChange={(v) => { cue('tick'); setMode(v); setSel(null); }}
          items={[{ id: 'search', label: <span className="inline-flex items-center gap-2"><UserSearch size={13} />{t('adm_ar_tab_search')}</span> }, { id: 'archive', label: <span className="inline-flex items-center gap-2"><ArchiveIcon size={13} />{t('adm_ar_tab')}</span> }]} />
        {mode === 'archive' ? <ArchiveView /> : (<>
        <div className="relative">
          <Search size={16} className="absolute left-[14px] top-1/2 -translate-y-1/2 text-fg-3" />
          <input autoFocus className="field !pl-[40px]" placeholder={t('adm_c_search_ph')} value={q} onChange={(e) => setQ(e.target.value)} />
          {loading && <Spinner className="absolute right-[14px] top-1/2 -translate-y-1/2" />}
        </div>
        <div className="micro text-[8px] text-fg-4 mt-2">{q.trim().length < 2 ? t('adm_c_hint') : res ? t('adm_c_results', res.length) : ''}</div>
        <div className="flex-1 min-h-0 scrolly mt-3 -mr-2 pr-2">
          {!res && <Empty icon={<UserSearch size={22} />} title={t('adm_characters')} sub={t('adm_c_search_ph')} />}
          {res && res.length === 0 && !loading && <Empty icon={<Search size={20} />} title={t('adm_c_none')} />}
          <div className="flex flex-col gap-[4px]">
            {res?.map((c) => (
              <TRow key={c.id} active={c.id === sel} onClick={() => { cue('click'); setSel(c.id); }} className="!px-3 border border-white/[.05] bg-[#0a0b0c]/60 !min-h-[58px]">
                <Avatar name={c.name} src={c.avatar} size={34} ring={c.online ? 'ok' : null} />
                <div className="flex-1 min-w-0">
                  <div className="flex items-center gap-2">
                    <span className="display text-[19px] text-fg truncate">{c.name}</span>
                    {c.disabled && <Chip tone="bad">{t('adm_c_disabled')}</Chip>}
                    {c.online && <Chip tone="ok" dot>#{c.onlineId ?? ''}</Chip>}
                  </div>
                  <div className="micro text-[8px] text-fg-3 mt-[3px] truncate normal-case tracking-[.06em]">
                    <span className="font-mono">{c.id}</span><span className="mx-[6px] text-fg-4">·</span>{jobLabel(c.job)}<span className="mx-[6px] text-fg-4">·</span>{t('slot_n', c.slot ?? '?')}
                  </div>
                </div>
                {!sel && <div className="text-right w-[120px]"><div className="micro text-[8px] text-fg-4">{t('last_played')}</div><div className="text-[13px] text-fg-2 mt-[2px]">{timeAgo(c.lastPlayed)}</div></div>}
                {!sel && <div className="text-right w-[90px]"><div className="micro text-[8px] text-fg-4">{t('playtime')}</div><div className="text-[13px] text-fg-2 mt-[2px]">{playtime(c.playtime)}</div></div>}
                {!sel && <div className="w-[260px] font-mono text-[10px] text-fg-4 truncate">{c.owner}</div>}
              </TRow>
            ))}
          </div>
        </div>
        </>)}
      </div>
      {sel && mode === 'search' && (
        <div className="relative flex-1 min-w-0 border-l border-white/[.06] bg-black/20">
          <Detail id={sel} onClose={() => setSel(null)}
            onChanged={(patch) => setRes((r) => patch ? r?.map((x) => (x.id === sel ? { ...x, ...patch } : x)) || r : r?.filter((x) => x.id !== sel) || r)} />
        </div>
      )}
    </div>
  );
}
