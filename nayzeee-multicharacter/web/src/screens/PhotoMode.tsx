// Photo mode (contract §24): HUD over the free camera, the shot preview and the gallery modal.
import { useEffect, useState } from 'react';
import { Aperture, Camera, Download, Images, Send, Trash2, X } from 'lucide-react';
import { useStore } from '../lib/store';
import { post } from '../lib/nui';
import { cue } from '../lib/audio';
import { t } from '../i18n';
import { Btn, cx, IconBtn, Kbd, Micro, Modal } from '../components/ui';

/** Downscaled jpeg for the gallery (KVP space is small) */
function thumb(src: string, w = 640): Promise<string> {
  return new Promise((res) => {
    const img = new Image();
    img.onload = () => {
      const r = Math.min(1, w / img.width);
      const c = document.createElement('canvas');
      c.width = Math.round(img.width * r); c.height = Math.round(img.height * r);
      const g = c.getContext('2d');
      if (!g) return res('');
      g.drawImage(img, 0, 0, c.width, c.height);
      try { res(c.toDataURL('image/jpeg', 0.8)); } catch { res(''); }
    };
    img.onerror = () => res('');
    img.src = src;
  });
}

function Hint({ k, label }: { k: string; label: string }) {
  return <div className="flex items-center gap-2"><Kbd className="!h-[18px] !min-w-[22px] !text-[9px]">{k}</Kbd><span className="micro text-[9px] text-fg-2">{label}</span></div>;
}

function Chip({ label, value, on }: { label: string; value: string; on?: boolean }) {
  return (
    <div className={cx('px-4 py-[7px] min-w-[96px]', on && 'bg-accent/15')}>
      <div className="micro text-[8px] text-fg-3">{label}</div>
      <div className={cx('display text-[18px] mt-[2px] truncate', on ? 'text-accent-hi' : 'text-fg')}>{value}</div>
    </div>
  );
}

function Preview() {
  const shot = useStore((s) => s.shot)!;
  const cfg = useStore((s) => s.cfg);
  const toast = useStore((s) => s.toast);
  const [busy, setBusy] = useState<'' | 'save' | 'discord'>('');
  const [saved, setSaved] = useState(false);
  const [sent, setSent] = useState(false);
  const back = () => { cue('back'); useStore.setState({ shot: null }); post('photoResume'); };

  useEffect(() => {
    const k = (e: KeyboardEvent) => { if (e.key === 'Escape' || e.key === 'Backspace') { e.preventDefault(); back(); } };
    window.addEventListener('keydown', k);
    return () => window.removeEventListener('keydown', k);
  }, []);

  const save = async () => {
    if (busy || saved) return;
    setBusy('save');
    const small = await thumb(shot.img);
    const r = small ? await post<{ ok: boolean }>('photoSave', { thumb: small, name: shot.name }) : null;
    setBusy('');
    if (r?.ok) { cue('confirm'); setSaved(true); toast('success', t('photo_saved')); } else { cue('error'); toast('error', t('photo_save_failed')); }
  };
  const discord = async () => {
    if (busy || sent) return;
    setBusy('discord');
    const r = await post<{ ok: boolean }>('photoDiscord', { img: shot.img });
    setBusy('');
    if (r?.ok) { cue('confirm'); setSent(true); } else { cue('error'); toast('error', t('photo_post_failed')); }
  };

  return (
    <div className="absolute inset-0 z-[60] a-fade" style={{ background: 'radial-gradient(ellipse at center, rgba(4,5,6,.6) 0%, rgba(4,5,6,.88) 100%)' }}>
      <div className="absolute left-1/2 top-1/2 -translate-x-1/2 -translate-y-1/2 w-[1100px]">
        <div className="glass cut p-5 a-zoom" style={{ ['--cut' as string]: '22px' }}>
          <div className="flex items-start justify-between mb-4">
            <div>
              <Micro className="text-[9px] text-accent-hi/70">PHOTO_CAPTURE // {shot.name || 'LOBBY'}</Micro>
              <div className="display text-[30px] text-fg mt-1">{t('photo_title')}</div>
            </div>
            <IconBtn title={t('photo_back')} onClick={back}><X size={18} /></IconBtn>
          </div>
          <div className="cut overflow-hidden ring-1 ring-white/10" style={{ ['--cut' as string]: '14px' }}>
            <img src={shot.img} alt="" className="block w-full aspect-video object-cover" />
          </div>
          <div className="flex items-center gap-2 justify-end mt-5">
            <Btn onClick={back}>{t('photo_back')}</Btn>
            <Btn variant="line" disabled={!!busy || saved} onClick={save}><Download size={14} />{saved ? t('photo_saved_short') : t('photo_save')}</Btn>
            {shot.discord && cfg?.photo?.discord !== false && (
              <Btn variant="accent" ornId="photo-discord" disabled={!!busy || sent} onClick={discord}>
                <Send size={14} />{sent ? t('photo_sent') : busy === 'discord' ? t('photo_sending') : t('photo_discord')}
              </Btn>
            )}
          </div>
        </div>
      </div>
    </div>
  );
}

export default function PhotoMode() {
  const p = useStore((s) => s.photo);
  const shot = useStore((s) => s.shot);
  if (!p) return null;
  if (shot) return <Preview />;
  if (p.shooting || p.hud === false) {
    return p.hud === false && !p.shooting
      ? <div className="absolute right-8 bottom-6 micro text-[9px] text-white/40">H {t('photo_show_hints')}</div>
      : null;
  }
  return (
    <div className="absolute inset-0 pointer-events-none">
      {/* rule of thirds */}
      <div className="absolute inset-0 opacity-[.18]">
        <span className="absolute left-1/3 top-0 bottom-0 w-px bg-white" /><span className="absolute left-2/3 top-0 bottom-0 w-px bg-white" />
        <span className="absolute top-1/3 left-0 right-0 h-px bg-white" /><span className="absolute top-2/3 left-0 right-0 h-px bg-white" />
      </div>
      {/* badge */}
      <div className="absolute left-1/2 -translate-x-1/2 top-7"><div className="a-down">
        <div className="glass cut flex items-center gap-3 pl-3 pr-5 h-[46px]" style={{ ['--cut' as string]: '12px' }}>
          <span className="w-[30px] h-[30px] cut cut-sm grid place-items-center bg-accent text-black skin-solid"><Aperture size={17} /></span>
          <span className="display text-[24px] text-white leading-none">{t('photo_mode')}</span>
        </div>
      </div></div>
      {/* controls */}
      <div className="absolute left-9 top-8 glass-dark px-5 py-4 flex flex-col gap-[7px] a-left">
        <Micro className="text-[8px] text-accent-hi/70 mb-1">CONTROLS</Micro>
        <Hint k="WASD" label={t('photo_k_move')} />
        <Hint k="Q / E" label={t('photo_k_updown')} />
        <Hint k="Mouse" label={t('photo_k_look')} />
        <Hint k="Scroll" label={t('photo_k_zoom')} />
        <Hint k="Shift" label={t('photo_k_fast')} />
        <div className="divider my-1" />
        <Hint k="F" label={t('photo_k_filter')} />
        <Hint k="R" label={t('photo_k_dof')} />
        <Hint k="↑ / ↓" label={t('photo_k_focus')} />
        <Hint k="Z / X" label={t('photo_k_pose')} />
        <Hint k="C" label={t('photo_k_mood')} />
        <Hint k="H" label={t('photo_k_hide')} />
        <div className="divider my-1" />
        <Hint k="Esc" label={t('photo_k_exit')} />
      </div>
      {/* status + shutter */}
      <div className="absolute left-1/2 -translate-x-1/2 bottom-9"><div className="flex flex-col items-center gap-3 a-up">
        <div className="glass-dark flex divide-x divide-white/[.06]">
          <Chip label={t('photo_filter')} value={p.filter || '—'} on={!!p.filter && p.filter !== 'None'} />
          <Chip label={t('photo_fov')} value={`${p.fov ?? 50}°`} />
          <Chip label={t('photo_dof')} value={p.dof ? `${(p.focus ?? 0).toFixed(1)} m` : t('photo_off')} on={p.dof} />
          <Chip label={t('photo_pose')} value={p.pose || t('photo_pose_saved')} />
        </div>
        {p.canShoot ? (
          <div className="flex items-center gap-3 h-[44px] pl-2 pr-5 rounded-full bg-accent text-black skin-solid shadow-[0_0_24px_-6px_rgb(var(--accent))]">
            <span className="w-[32px] h-[32px] rounded-full bg-black/15 grid place-items-center"><Camera size={17} /></span>
            <span className="label text-[13px]">{t('photo_take')}</span>
            <Kbd className="!h-[20px] !text-[9px] !bg-black/20 !text-black !border-black/20">Space</Kbd>
          </div>
        ) : (
          <div className="micro text-[9px] text-fg-3 max-w-[460px] text-center">{t('photo_no_capture')}</div>
        )}
      </div></div>
    </div>
  );
}

export function GalleryModal({ onClose }: { onClose: () => void }) {
  const [list, setList] = useState<{ img: string; at?: number; name?: string }[] | null>(null);
  const [open, setOpen] = useState<number | null>(null);
  const load = async () => { const r = await post<{ list: { img: string; at?: number; name?: string }[] }>('photoGallery'); setList(r?.list || []); };
  useEffect(() => { load(); }, []);
  const del = async (i: number) => { cue('click'); const r = await post<{ ok: boolean }>('photoDelete', { i: i + 1 }); if (r?.ok) { setOpen(null); load(); } };
  const cur = open != null && list ? list[open] : null;
  return (
    <Modal onClose={onClose} width={980} title={t('gallery_title')} code="PHOTO_GALLERY">
      <div className="px-7 pb-7">
        {cur ? (
          <div>
            <div className="cut overflow-hidden ring-1 ring-white/10" style={{ ['--cut' as string]: '14px' }}><img src={cur.img} alt="" className="block w-full aspect-video object-cover" /></div>
            <div className="flex items-center justify-between mt-4">
              <div className="micro text-[9px] text-fg-3">{cur.name || ''}{cur.at ? ` · ${new Date(cur.at * 1000).toLocaleString()}` : ''}</div>
              <div className="flex gap-2">
                <Btn onClick={() => setOpen(null)}>{t('back')}</Btn>
                <Btn variant="danger" onClick={() => del(open!)}><Trash2 size={14} />{t('photo_delete')}</Btn>
              </div>
            </div>
          </div>
        ) : list && list.length === 0 ? (
          <div className="py-12 text-center">
            <Images size={30} className="mx-auto text-fg-4" />
            <div className="text-[13px] text-fg-3 mt-3">{t('gallery_empty')}</div>
          </div>
        ) : (
          <div className="grid grid-cols-4 gap-[8px]">
            {(list || []).map((p, i) => (
              <button key={i} onMouseEnter={() => cue('hover')} onClick={() => { cue('click'); setOpen(i); }}
                className="relative cut cut-sm overflow-hidden ring-1 ring-white/[.08] hover:ring-accent/60 lift">
                <img src={p.img} alt="" className="block w-full aspect-video object-cover" />
                {p.name && <span className="absolute left-0 right-0 bottom-0 px-2 py-[5px] micro text-[8px] text-white/80 bg-gradient-to-t from-black/70 to-transparent text-left truncate">{p.name}</span>}
              </button>
            ))}
          </div>
        )}
      </div>
    </Modal>
  );
}
