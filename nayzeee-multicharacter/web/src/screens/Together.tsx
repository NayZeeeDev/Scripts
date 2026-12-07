// Deploy together (contract §25): the group strip above Deploy and the invite card.
import { useEffect, useState } from 'react';
import { Check, Crown, Rocket, X } from 'lucide-react';
import { useStore, useChar } from '../lib/store';
import { post } from '../lib/nui';
import { cue } from '../lib/audio';
import { t } from '../i18n';
import { Avatar, Btn, cx, Micro } from '../components/ui';

export function TogetherBar() {
  const g = useStore((s) => s.together);
  const char = useChar();
  const selected = useStore((s) => s.selected);
  const toast = useStore((s) => s.toast);
  const [busy, setBusy] = useState(false);
  const me = g?.members.find((m) => m.me);

  // switching character while ready un-readies (the readied character is the one that deploys)
  useEffect(() => { if (g && me?.ready && g.state === 'forming') post('tgReady', { on: false }); }, [selected]);

  if (!g) return null;
  const readyN = g.members.filter((m) => m.ready).length;
  const toggle = async () => {
    if (busy || !char || g.state !== 'forming') return;
    setBusy(true);
    cue(me?.ready ? 'back' : 'confirm');
    const r = await post<{ ok: boolean; msg?: string }>('tgReady', { on: !me?.ready });
    setBusy(false);
    if (r && r.ok === false && r.msg) toast('error', r.msg);
  };
  const leave = async () => { cue('back'); await post('tgLeave'); };

  return (
    <div className="glass-dark a-up" style={{ borderLeft: '3px solid rgb(var(--accent))' }}>
      <div className="flex items-center gap-3 px-4 pt-3">
        <Rocket size={14} className="text-accent-hi" />
        <Micro className="text-[9px] text-fg-2 flex-1">{g.state === 'deploying' ? t('tg_deploying') : t('tg_group', readyN, g.members.length)}</Micro>
        {g.state === 'forming' && (
          <button onClick={leave} onMouseEnter={() => cue('hover')} className="micro text-[8px] text-fg-3 hover:text-bad flex items-center gap-1">
            <X size={11} />{t('tg_leave')}
          </button>
        )}
      </div>
      <div className="flex items-center gap-2 px-4 py-3">
        <div className="flex-1 flex items-center gap-[6px] min-w-0">
          {g.members.map((m, i) => (
            <div key={i} title={m.name} className={cx('relative flex items-center gap-2 h-[34px] pl-[3px] pr-3 rounded-full min-w-0',
              m.ready ? 'bg-accent/20 ring-1 ring-accent/50' : 'bg-white/[.05] ring-1 ring-white/10')}>
              <Avatar name={m.name} src={m.avatar} size={28} />
              <span className={cx('font-mono text-[12px] truncate max-w-[84px]', m.me ? 'text-white' : 'text-fg-2')}>{m.name.split(' ')[0]}</span>
              {m.leader && <Crown size={11} className="text-warn shrink-0" />}
              {m.ready && <Check size={12} strokeWidth={3} className="text-accent-hi shrink-0" />}
            </div>
          ))}
        </div>
        {g.state === 'forming' && (
          <Btn small variant={me?.ready ? 'line' : 'accent'} ornId="tg-ready" disabled={busy || !char || !!char.disabled || !!char.locked} onClick={toggle}>
            {me?.ready ? t('tg_unready') : t('tg_ready')}
          </Btn>
        )}
      </div>
      {g.leader && g.state === 'forming' && <div className="px-4 pb-3 -mt-1 micro text-[8px] text-fg-3">{t('tg_leader_hint')}</div>}
    </div>
  );
}

export function TogetherInvite() {
  const inv = useStore((s) => s.tgInvite);
  const lobby = useStore((s) => s.lobby);
  const [, tick] = useState(0);
  useEffect(() => {
    if (!inv) return;
    const i = window.setInterval(() => tick((n) => n + 1), 1000);
    return () => window.clearInterval(i);
  }, [inv]);
  if (!inv) return null;
  const left = Math.max(0, 60 - Math.floor((Date.now() - inv.at) / 1000));
  if (left <= 0) { window.setTimeout(() => useStore.setState({ tgInvite: null }), 0); return null; }
  const target = lobby?.characters.find((c) => c.id === inv.target);
  const answer = async (accept: boolean) => {
    useStore.setState({ tgInvite: null });
    cue(accept ? 'confirm' : 'back');
    const r = await post<{ ok: boolean; msg?: string }>('tgRespond', { accept });
    if (r && r.ok === false && r.msg) useStore.getState().toast('error', r.msg);
  };
  return (
    <div className="absolute left-1/2 -translate-x-1/2 top-[86px] z-[55]">
      <div className="a-down glass cut w-[460px] px-5 py-4 border border-accent/40 shadow-[0_0_30px_-10px_rgb(var(--accent))]" style={{ ['--cut' as string]: '14px' }}>
        <div className="flex items-start gap-3">
          <span className="w-[38px] h-[38px] cut cut-sm grid place-items-center bg-accent text-black skin-solid shrink-0"><Rocket size={19} /></span>
          <div className="flex-1 min-w-0">
            <Micro className="text-[8px] text-accent-hi/80">DEPLOY_TOGETHER // {left}s</Micro>
            <div className="display text-[22px] text-white leading-tight mt-[2px]">{t('tg_invite_title', inv.from)}</div>
            <div className="text-[12px] text-fg-2 mt-1">{t('tg_invite_desc', target?.name || '—')}</div>
          </div>
        </div>
        <div className="flex gap-2 justify-end mt-4">
          <Btn small onClick={() => answer(false)}>{t('tg_decline')}</Btn>
          <Btn small variant="accent" ornId="tg-accept" onClick={() => answer(true)}>{t('tg_accept')}</Btn>
        </div>
      </div>
    </div>
  );
}
