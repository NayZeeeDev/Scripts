// Settings → Appearance (contract §15): personal interface colour + holiday skin toggles, with a live preview.
import { useEffect, useState } from 'react';
import { Check, Pipette, RotateCcw, Snowflake } from 'lucide-react';
import { useSkin, useStore, useChar } from '../lib/store';
import { cue } from '../lib/audio';
import { t } from '../i18n';
import { computeAccent, deriveFromBase, rgbToHex, sortedPresets } from '../lib/skin';
import { hexToRgb, resolveAccent } from '../lib/format';
import { Btn, cx, Toggle } from './ui';
import type { Settings } from '../lib/types';

const css = (rgb: string) => `rgb(${rgb})`;
const grad = (set: [string, string, string]) => `linear-gradient(135deg, ${css(set[0])} 0%, ${css(set[1])} 55%, ${css(set[2])} 100%)`;

function Swatch({ bg, on, title, onClick, children }: { bg: string; on: boolean; title: string; onClick: () => void; children?: React.ReactNode }) {
  return (
    <button title={title} onMouseEnter={() => cue('hover')} onClick={() => { cue('tick'); onClick(); }}
      className={cx('relative w-[32px] h-[32px] rounded-full transition-transform duration-200', on ? 'scale-110' : 'hover:scale-105')}>
      <span className="absolute inset-0 rounded-full" style={{ background: bg, boxShadow: 'inset 0 1px 1px rgba(255,255,255,.45), inset 0 -2px 4px rgba(0,0,0,.35)' }} />
      <span className={cx('absolute -inset-[4px] rounded-full border-[1.5px] transition-colors', on ? 'border-white/90' : 'border-transparent')} />
      <span className="absolute inset-0 grid place-items-center text-black/70">{on ? <Check size={14} strokeWidth={3} /> : children}</span>
    </button>
  );
}

function Preview() {
  const cfg = useStore((s) => s.cfg)!;
  const s = useStore((st) => st.settings);
  const th = useSkin();
  const c = useChar();
  const { source } = computeAccent(cfg, s, th);
  const label = source === 'holiday' ? t('ap_src_holiday') : source === 'personal' ? t('ap_src_personal') : t('ap_src_server');
  return (
    <div className="glass-soft p-3 mt-2">
      <div className="flex items-center justify-between mb-[10px]">
        <span className="micro text-[8px] text-fg-3">{t('ap_preview')}</span>
        <span className="micro text-[8px] px-[6px] py-[2px] bg-accent/20 text-accent-hi flex items-center gap-[5px]">
          <span className="w-[5px] h-[5px] rounded-full bg-accent" />{label}
        </span>
      </div>
      <div className="relative h-[40px] accent-block cut cut-sm flex items-center px-3 gap-3 overflow-hidden">
        <span className="display text-[20px] text-white tracking-[.06em] flex-1">{t('deploy')}</span>
        <span className="micro text-[8px] text-black/55">{t('hold')}</span>
        <span className="kbd !h-[16px] !text-[8px] !border-black/25 !bg-black/15 !text-white !shadow-none">↵</span>
      </div>
      <div className="relative mt-[6px] h-[36px] flex items-center gap-2 pl-3 pr-2 border border-accent/50 bg-gradient-to-r from-accent/[.28] via-accent/[.12] to-[#0a0b0c]/70">
        <span className="absolute left-0 top-0 bottom-0 w-[3px] bg-accent shadow-[0_0_12px_rgb(var(--accent))]" />
        <span className="display text-[17px] text-white flex-1 truncate">{c?.name || 'Marcus Vance'}</span>
        <span className="display text-[15px] text-accent-hi">$184K</span>
        <span className="w-[30px] h-[16px] rounded-full bg-accent/90 relative shadow-[0_0_10px_-2px_rgb(var(--accent)/.8)]"><i className="absolute right-[2px] top-[2px] w-[12px] h-[12px] rounded-full bg-white" /></span>
      </div>
      {th && source === 'holiday' && (
        <div className="flex items-center gap-2 mt-[9px] text-[11px] text-fg-3"><Snowflake size={11} className="text-accent-hi" />{t('ap_holiday_now', th.label)}</div>
      )}
    </div>
  );
}

function CustomPicker({ value, onPick }: { value: string; onPick: (hex: string) => void }) {
  const [hex, setHex] = useState(value);
  useEffect(() => setHex(value), [value]);
  const set = deriveFromBase(value || '#08afa2');
  const commit = (v: string) => {
    const s = v.trim().startsWith('#') ? v.trim() : `#${v.trim()}`;
    const rgb = hexToRgb(s);
    if (rgb) onPick(rgbToHex(rgb));
    else setHex(value);
  };
  return (
    <div className="flex items-center gap-2 mt-3">
      <label className="relative w-[46px] h-[40px] shrink-0 cut cut-sm cursor-pointer overflow-hidden ring-1 ring-white/15 hover:ring-white/35 transition-shadow"
        style={{ ['--cut' as string]: '8px', background: set ? grad(set) : '#08afa2' }} onMouseEnter={() => cue('hover')}>
        <input type="color" value={/^#[0-9a-f]{6}$/i.test(value) ? value : '#08afa2'} onChange={(e) => onPick(e.target.value)}
          className="absolute inset-0 w-full h-full opacity-0 cursor-pointer" aria-label={t('ap_custom_colour')} />
        <Pipette size={14} className="absolute right-[5px] bottom-[5px] text-white/85 drop-shadow pointer-events-none" />
      </label>
      <div className="relative flex-1">
        <span className="absolute left-3 top-1/2 -translate-y-1/2 micro text-[8px] text-fg-4">{t('ap_hex')}</span>
        <input className="field !h-[40px] !pl-[46px] font-mono !text-[13px] tracking-[.08em] uppercase" value={hex} maxLength={7}
          placeholder="#08AFA2" onChange={(e) => setHex(e.target.value)} onBlur={(e) => commit(e.target.value)}
          onKeyDown={(e) => { if (e.key === 'Enter') commit((e.target as HTMLInputElement).value); }} />
      </div>
      {set && (
        <div className="flex gap-[3px]">
          {set.map((c, i) => <span key={i} className="w-[10px] h-[40px]" style={{ background: css(c) }} />)}
        </div>
      )}
    </div>
  );
}

export default function Appearance() {
  const cfg = useStore((s) => s.cfg)!;
  const s = useStore((st) => st.settings);
  const set = useStore((st) => st.setSettings);
  const pc = cfg.ui?.personalColors;
  const personal = !!pc && pc.enabled !== false;
  const custom = personal && pc!.custom !== false;
  const skinOn = cfg.ui?.holidaySkin !== false && cfg.themes.some((x) => x.decor);
  const presets = sortedPresets(pc?.presets);
  const mode: Settings['accentMode'] = !personal ? 'server' : s.accentMode === 'custom' && !custom ? 'server' : s.accentMode || 'server';
  const server = resolveAccent(cfg.ui?.accent, cfg.ui?.accents);
  const row = (title: string, desc: string, on: boolean, k: keyof Settings, disabled = false) => (
    <div className={cx('flex items-center gap-6 py-[11px] border-b border-white/[.05] last:border-0 transition-opacity', disabled && 'opacity-40 pointer-events-none')}>
      <div className="flex-1 min-w-0">
        <div className="text-[14px] font-medium text-fg">{title}</div>
        <div className="text-[12px] text-fg-3 mt-[1px]">{desc}</div>
      </div>
      <Toggle on={on} onChange={(v) => set({ [k]: v } as Partial<Settings>)} />
    </div>
  );

  return (
    <div>
      <Preview />
      {personal && (
        <div className="py-[13px] border-b border-white/[.05]">
          <div className="flex items-baseline justify-between">
            <div className="text-[14px] font-medium text-fg">{t('ap_colour')}</div>
            <div className="micro text-[8px] text-fg-4">{t('ap_colour_desc')}</div>
          </div>
          <div className="flex flex-wrap gap-[11px] mt-[13px] pl-1">
            <Swatch bg={grad(server)} on={mode === 'server'} title={t('ap_server')} onClick={() => set({ accentMode: 'server' })}>
              <span className="micro text-[8px] font-bold">S</span>
            </Swatch>
            {presets.map(([name, v]) => (
              <Swatch key={name} bg={grad(resolveAccent(v))} title={name} on={mode === 'preset' && s.accentPreset === name}
                onClick={() => set({ accentMode: 'preset', accentPreset: name })} />
            ))}
            {custom && (
              <Swatch bg="conic-gradient(from 200deg, #ff5f5f, #ffd23f, #3ddc84, #3fe0ff, #3d8bff, #b79bff, #ff5fa2, #ff5f5f)" title={t('ap_custom')}
                on={mode === 'custom'} onClick={() => set({ accentMode: 'custom', accentHex: s.accentHex || '#08afa2' })}>
                <Pipette size={13} className="text-white drop-shadow" />
              </Swatch>
            )}
          </div>
          {custom && mode === 'custom' && <CustomPicker value={s.accentHex || '#08afa2'} onPick={(hex) => set({ accentMode: 'custom', accentHex: hex })} />}
          <div className="mt-3 flex">
            <Btn small variant="line" disabled={mode === 'server'} onClick={() => set({ accentMode: 'server' })}><RotateCcw size={12} />{t('ap_reset')}</Btn>
          </div>
        </div>
      )}
      {personal && skinOn && row(t('ap_keep'), t('ap_keep_desc'), !!s.personalOverHoliday, 'personalOverHoliday', mode === 'server')}
      {skinOn && row(t('ap_skin'), t('ap_skin_desc'), s.holidaySkin !== false, 'holidaySkin')}
    </div>
  );
}
