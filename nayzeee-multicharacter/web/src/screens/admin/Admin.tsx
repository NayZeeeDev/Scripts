// Admin panel (contract §17): a full-screen console mounted independently of the lobby views.
// Lua → `admin { open, tabs, lobby, bed }`; Esc / close → post('adminClose'). The Beds tab can switch the panel
// into a side dock (bed editor) so the live 3D preview stays visible.
import { useEffect, useState, type ReactNode } from 'react';
import { BedDouble, CalendarRange, LayoutDashboard, Layers, RefreshCw, Stethoscope, Ticket, UserSearch, Users, X } from 'lucide-react';
import { useStore } from '../../lib/store';
import { post } from '../../lib/nui';
import { cue, shutdownAudio } from '../../lib/audio';
import { t } from '../../i18n';
import { cx, isTyping, Kbd } from '../../components/ui';
import { adminCall } from './api';
import Dashboard from './Dashboard';
import Players from './Players';
import Characters from './Characters';
import Slots from './Slots';
import Codes from './Codes';
import Beds from './Beds';
import BedEditor from './BedEditor';
import { TABS, useAdminUi, type AdminTab } from './state';
import Seasons from './Seasons';
import Tools from './Tools';


const ICON: Record<AdminTab, ReactNode> = {
  dashboard: <LayoutDashboard size={18} />, players: <Users size={18} />, characters: <UserSearch size={18} />, slots: <Layers size={18} />,
  codes: <Ticket size={18} />, beds: <BedDouble size={18} />, seasons: <CalendarRange size={18} />, tools: <Stethoscope size={18} />,
};
const CODE: Record<AdminTab, string> = {
  dashboard: 'OVERVIEW_A01', players: 'SESSIONS_A02', characters: 'RECORDS_A03', slots: 'SLOTS_A04',
  codes: 'CODES_A05', beds: 'WAKE_BEDS_A06', seasons: 'SEASONS_A07', tools: 'DOCTOR_A08',
};


export function closeAdmin() {
  if (useAdminUi.getState().editor) post('adminBed', { op: 'stop' });
  useAdminUi.setState({ editor: null });
  cue('back');
  post('adminClose');
  useStore.setState({ admin: false });
  if (useStore.getState().view === 'none') shutdownAudio(); // opened in the world: stop the audio context again
}

export default function Admin() {
  const info = useStore((s) => s.adminInfo);
  const cfg = useStore((s) => s.cfg);
  const tab = useAdminUi((s) => s.tab);
  const editor = useAdminUi((s) => s.editor);
  const reload = useAdminUi((s) => s.reload);
  const [perms, setPerms] = useState<Record<string, boolean> | null>(null);

  useEffect(() => {
    adminCall<{ tabs?: Record<string, boolean> }>('perms', {}, true).then((r) => { if (r.ok && r.data?.tabs) setPerms(r.data.tabs); });
  }, []);

  const tabs = TABS.filter((x) => (!info.tabs || info.tabs.includes(x)) && (!perms || perms[x] !== false));
  useEffect(() => { if (tabs.length && !tabs.includes(tab)) useAdminUi.setState({ tab: tabs[0] }); }, [tabs.join(), tab]);

  useEffect(() => {
    const k = (e: KeyboardEvent) => {
      if (e.key !== 'Escape') return;
      if (document.querySelector('[data-admin-modal]')) return; // the modal's own listener closes it
      e.preventDefault(); e.stopImmediatePropagation();
      if (isTyping()) { (document.activeElement as HTMLElement).blur(); return; }
      if (useAdminUi.getState().editor) { post('adminBed', { op: 'stop' }); useAdminUi.setState({ editor: null }); cue('back'); return; }
      closeAdmin();
    };
    window.addEventListener('keydown', k, true);
    return () => window.removeEventListener('keydown', k, true);
  }, []);

  // stop the preview if the panel goes away while editing (Lua close, resource restart of the UI)
  useEffect(() => () => { if (useAdminUi.getState().editor) { post('adminBed', { op: 'stop' }); useAdminUi.setState({ editor: null }); } }, []);

  if (editor) return <BedEditor key={`${editor.model}:${editor.seq ?? 0}`} target={editor} />;

  const go = (x: AdminTab) => { if (x === tab) return; cue('tick'); useAdminUi.setState({ tab: x }); };
  const body: Record<AdminTab, ReactNode> = {
    dashboard: <Dashboard />, players: <Players />, characters: <Characters />, slots: <Slots />,
    codes: <Codes />, beds: <Beds />, seasons: <Seasons />, tools: <Tools />,
  };

  return (
    <div className="absolute inset-0 z-[75] a-fade" style={{ background: 'radial-gradient(ellipse at 50% 40%, rgba(5,6,8,.72) 0%, rgba(3,4,5,.9) 100%)' }}>
      <div className="absolute inset-[34px] glass cut cut-lg cut-edge flex a-zoom" style={{ ['--cut' as string]: '26px', background: 'linear-gradient(180deg, rgba(255,255,255,.03) 0%, rgba(255,255,255,0) 38%), linear-gradient(160deg, rgba(19,21,23,.975) 0%, rgba(10,11,12,.975) 60%, rgba(8,9,10,.98) 100%)' }}>
        {/* tab rail */}
        <div className="w-[232px] shrink-0 flex flex-col border-r border-white/[.06]" style={{ background: 'linear-gradient(90deg, rgba(0,0,0,.28), rgba(0,0,0,.12))' }}>
          <div className="px-6 pt-7 pb-6">
            <div className="micro text-[8px] text-accent-hi/70">{t('adm_code')}</div>
            <div className="flex items-end gap-2 mt-2">
              <span className="display text-[34px] italic text-white leading-none">{cfg?.ui?.serverName || 'NAYZEEE'}</span>
            </div>
            <div className="flex items-center gap-2 mt-3">
              <span className="h-[18px] px-[7px] accent-block micro text-[8px] text-white flex items-center tracking-[.2em]">{t('adm_title')}</span>
              {info.lobby && <span className="micro text-[8px] text-fg-3">· {t('rail_lobby')}</span>}
            </div>
          </div>
          <div className="flex flex-col gap-[2px] px-3">
            {tabs.map((x) => (
              <button key={x} onMouseEnter={() => cue('hover')} onClick={() => go(x)}
                className={cx('group relative h-[44px] flex items-center gap-3 px-3 rounded-[6px] transition-all duration-200 text-left',
                  x === tab ? 'bg-gradient-to-r from-accent/25 to-accent/[.04] text-white shadow-[inset_0_1px_0_rgba(255,255,255,.06)]' : 'text-fg-3 hover:text-fg hover:bg-white/[.04]')}>
                <span className={cx('absolute left-0 top-1/2 -translate-y-1/2 w-[3px] rounded-r-[2px] bg-accent transition-all duration-300', x === tab ? 'h-[22px] shadow-[0_0_12px_rgb(var(--accent))]' : 'h-0')} />
                <span className={x === tab ? 'text-accent-hi' : ''}>{ICON[x]}</span>
                <span className="label text-[13px]">{t(`adm_${x}`)}</span>
              </button>
            ))}
          </div>
          <div className="flex-1" />
          <div className="px-5 pb-6">
            <button onMouseEnter={() => cue('hover')} onClick={closeAdmin}
              className="w-full h-[42px] flex items-center gap-3 px-3 rounded-[6px] border border-white/[.08] text-fg-2 hover:text-white hover:border-white/20 hover:bg-white/[.04] transition-colors">
              <X size={16} /><span className="label text-[12px] flex-1 text-left">{t('adm_close')}</span><Kbd className="!h-[18px] !text-[9px]">Esc</Kbd>
            </button>
          </div>
        </div>

        {/* content */}
        <div className="flex-1 min-w-0 flex flex-col">
          <div className="flex items-end justify-between px-9 pt-7 pb-5">
            <div>
              <div className="micro text-[9px] text-accent-hi/70">{CODE[tab]}</div>
              <div className="display text-[46px] text-fg mt-1 leading-none">{t(`adm_${tab}`)}</div>
            </div>
            <button title={t('adm_refresh')} onMouseEnter={() => cue('hover')} onClick={() => { cue('click'); useAdminUi.setState({ reload: reload + 1 }); }}
              className="h-[34px] px-3 rounded-full flex items-center gap-2 text-fg-2 hover:text-fg hover:bg-white/[.06] transition-colors">
              <RefreshCw size={14} /><span className="label text-[11px]">{t('adm_refresh')}</span>
            </button>
          </div>
          <div className="mx-9 divider opacity-70" />
          <div key={`${tab}-${reload}`} className="flex-1 min-h-0 relative">
            {body[tab]}
          </div>
        </div>
      </div>
    </div>
  );
}
