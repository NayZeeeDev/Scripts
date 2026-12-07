import { Heart, PawPrint, Users } from 'lucide-react';
import { useStore } from '../lib/store';
import { useStage } from '../App';
import { Avatar, cx } from '../components/ui';
import type { Plate } from '../lib/types';

function Tag({ p }: { p: Plate }) {
  if (p.badge === 'pet') {
    return (
      <div className="flex items-center gap-[6px] px-2 h-[22px] rounded-full bg-black/55 border border-white/10">
        <PawPrint size={11} className="text-fg-2" />
        <span className="font-display font-semibold text-[13px] uppercase tracking-[.06em] text-fg">{p.name}</span>
      </div>
    );
  }
  const self = p.badge === 'self';
  const partner = p.badge === 'partner';
  // ring = presence: accent (you), green (online), grey (offline), pink (partner, unknown presence)
  const ring = self ? '0 0 0 2px rgb(var(--accent)), 0 0 14px -2px rgb(var(--accent))'
    : p.online === true ? '0 0 0 2px #3ddc84, 0 0 10px -2px rgba(61,220,132,.9)'
      : p.online === false ? '0 0 0 2px #454c51' : partner ? '0 0 0 2px #ff5f8f' : '0 0 0 2px rgba(255,255,255,.3)';
  return (
    <div className="flex flex-col items-center">
      <div className="flex items-center">
      <span className="relative z-[1] -mr-[8px]">
        <Avatar name={p.name} src={p.avatar} size={34} className="!text-[13px]"
          style={{ background: 'linear-gradient(145deg, #2a2f33, #121416)', boxShadow: `${ring}, 0 2px 8px rgba(0,0,0,.5)` }} />
        {partner && <Heart size={12} className="absolute -bottom-[2px] -right-[2px] text-love fill-love drop-shadow-[0_1px_2px_rgba(0,0,0,.8)]" />}
      </span>
      <div className={cx('flex items-center gap-[7px] pl-[16px] pr-[11px] h-[28px] border',
        self ? 'bg-gradient-to-r from-accent/70 to-accent/35 border-accent/80 shadow-[0_0_18px_-4px_rgb(var(--accent))]'
          : 'bg-black/60 border-white/[.12]')}
        style={{ clipPath: 'polygon(0 0, 100% 0, 100% calc(100% - 7px), calc(100% - 7px) 100%, 0 100%)' }}>
        {p.badge === 'squad' && <Users size={11} className="text-fg-2" />}
        <span className="font-display font-bold text-[16px] uppercase tracking-[.04em] text-white whitespace-nowrap">{p.name}</span>
      </div>
      </div>
      {p.sub && (
        <div className={cx('micro text-[8px] mt-[3px] ml-[26px] px-[6px] py-[2px] whitespace-nowrap', partner ? 'text-love' : 'text-fg-2', 'bg-black/45')}>{p.sub}</div>
      )}
      <span className={cx('w-px h-[10px] mt-[2px] ml-[26px]', self ? 'bg-accent' : 'bg-white/30')} />
    </div>
  );
}

export default function Plates() {
  const plates = useStore((s) => s.plates);
  const show = useStore((s) => s.settings.plates && s.cfg?.ui?.nameplates !== false);
  const modal = useStore((s) => s.modal);
  const { W, H } = useStage();
  if (!show || modal) return null;
  return (
    <div className="absolute inset-0 pointer-events-none z-[5]">
      {plates.filter((p) => p.visible).map((p) => (
        <div key={p.key} className="absolute left-0 top-0"
          style={{ transform: `translate3d(${p.x * W}px, ${p.y * H}px, 0) translate(-50%, -100%)`, transition: 'transform 60ms linear' }}>
          <Tag p={p} />
        </div>
      ))}
    </div>
  );
}
