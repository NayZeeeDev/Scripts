// Live bed editor (contract §17.1). The panel becomes a side dock; the rest of the screen is the game's preview
// (bed prop + a clone of the admin lying on it). Every change streams to client/admin.lua via adminBed ops.
import { useEffect, useMemo, useRef, useState, type PointerEvent as RPE } from 'react';
import { ArrowUpDown, BedDouble, Compass, Crosshair, FlipHorizontal2, Mouse, Save, Sparkles, Trash2, UserRound, X } from 'lucide-react';
import { post } from '../../lib/nui';
import { useStore } from '../../lib/store';
import { cue } from '../../lib/audio';
import { t } from '../../i18n';
import { Btn, cx } from '../../components/ui';
import { adminCall, adminDo, throttle, type Vec } from './api';
import { editNearest } from './Beds';
import { ArmButton } from './Players';
import { Chip, FieldLabel, Spinner } from './parts';
import { useAdminUi, type EditTarget } from './state';

interface Cam { yaw: number; pitch: number; zoom: number }
interface StartReply { ok: boolean; msg?: string; auto?: { offset: Vec; heading: number }; offset?: Vec; heading?: number; dims?: Vec; cam?: Cam; getUp?: string }

const r2 = (n: number) => Math.round(n * 100) / 100;
const norm = (h: number) => ((h % 360) + 360) % 360;
const clamp = (v: number, lo: number, hi: number) => Math.max(lo, Math.min(hi, v));
const DEF_DIMS: Vec = { x: 1.6, y: 2.1, z: 0.6 };

// ── controls ───────────────────────────────────────────────────────────────
function AxisRow({ axis, label, value, min, max, onChange }: { axis: string; label: string; value: number; min: number; max: number; onChange: (v: number) => void }) {
  const [txt, setTxt] = useState(value.toFixed(2));
  useEffect(() => setTxt(value.toFixed(2)), [value]);
  const p = ((value - min) / (max - min)) * 100;
  const nudge = (d: number) => { cue('tick'); onChange(r2(clamp(value + d, min, max))); };
  const col = axis === 'X' ? '#ff6b6f' : axis === 'Y' ? '#3ddc84' : '#3d8bff';
  return (
    <div className="py-[4px]">
      <div className="flex items-center gap-2">
        <span className="w-[18px] h-[18px] grid place-items-center font-mono text-[10px] font-bold text-black rounded-[3px]" style={{ background: col }}>{axis}</span>
        <span className="micro text-[8px] text-fg-3 flex-1">{label}</span>
        {[-0.05, -0.01].map((d) => (
          <button key={d} onClick={() => nudge(d)} className="h-[22px] px-[6px] rounded-[3px] bg-white/[.05] hover:bg-white/[.1] font-mono text-[10px] text-fg-2">{d * 100}</button>
        ))}
        <input className="w-[70px] h-[24px] rounded-[3px] bg-black/40 border border-white/[.08] text-center font-mono text-[12px] text-fg focus:border-accent/60" value={txt}
          onChange={(e) => setTxt(e.target.value)} onBlur={() => { const n = Number(txt); if (Number.isFinite(n)) onChange(r2(clamp(n, min, max))); else setTxt(value.toFixed(2)); }}
          onKeyDown={(e) => { if (e.key === 'Enter') (e.target as HTMLInputElement).blur(); }} />
        {[0.01, 0.05].map((d) => (
          <button key={d} onClick={() => nudge(d)} className="h-[22px] px-[6px] rounded-[3px] bg-white/[.05] hover:bg-white/[.1] font-mono text-[10px] text-fg-2">+{d * 100}</button>
        ))}
      </div>
      <input type="range" className="range mt-[5px]" min={min} max={max} step={0.01} value={value}
        style={{ ['--p' as string]: `${p}%` }} onChange={(e) => onChange(r2(parseFloat(e.target.value)))} />
    </div>
  );
}

function Dial({ value, onChange, size = 112 }: { value: number; onChange: (v: number) => void; size?: number }) {
  const ref = useRef<SVGSVGElement>(null);
  const drag = (e: RPE<SVGSVGElement>) => {
    const r = ref.current!.getBoundingClientRect();
    const a = (Math.atan2(e.clientX - (r.left + r.width / 2), -(e.clientY - (r.top + r.height / 2))) * 180) / Math.PI;
    onChange(Math.round(norm(a)));
  };
  const R = size / 2 - 8;
  const a = (value * Math.PI) / 180;
  return (
    <svg ref={ref} width={size} height={size} viewBox={`${-size / 2} ${-size / 2} ${size} ${size}`} className="shrink-0 cursor-grab active:cursor-grabbing touch-none"
      onPointerDown={(e) => { (e.target as Element).setPointerCapture?.(e.pointerId); drag(e); }}
      onPointerMove={(e) => { if (e.buttons & 1) drag(e); }}>
      <circle r={R + 4} fill="rgba(0,0,0,.35)" stroke="rgba(255,255,255,.08)" />
      {Array.from({ length: 72 }, (_, i) => {
        const big = i % 18 === 0; const mid = i % 6 === 0;
        const an = (i * 5 * Math.PI) / 180; const r1 = R - (big ? 9 : mid ? 6 : 3);
        return <line key={i} x1={Math.sin(an) * r1} y1={-Math.cos(an) * r1} x2={Math.sin(an) * R} y2={-Math.cos(an) * R} stroke={big ? 'rgba(255,255,255,.55)' : 'rgba(255,255,255,.18)'} strokeWidth={big ? 1.4 : 1} />;
      })}
      <path d={`M0 0L${Math.sin(a) * (R - 12)} ${-Math.cos(a) * (R - 12)}`} stroke="rgb(var(--accent-hi))" strokeWidth="2.2" strokeLinecap="round" />
      <circle cx={Math.sin(a) * (R - 12)} cy={-Math.cos(a) * (R - 12)} r="5" fill="rgb(var(--accent))" stroke="#fff" strokeWidth="1.5" style={{ filter: 'drop-shadow(0 0 6px rgb(var(--accent)))' }} />
      <circle r="3" fill="#fff" />
      <text y={-R + 20} textAnchor="middle" className="font-mono" fontSize="8" fill="rgba(255,255,255,.45)">0</text>
    </svg>
  );
}

/** Top view: bed footprint from dims, the lying character at offset.x/y facing `heading`; drag to move. */
function Plan({ dims, offset, heading, onMove }: { dims: Vec; offset: Vec; heading: number; onMove: (x: number, y: number) => void }) {
  const ref = useRef<SVGSVGElement>(null);
  const W = 448; const H = 172;
  const span = Math.max(dims.x + 1.2, (dims.y + 1.2) * (W / H) * 0.5, 2.6);
  const k = W / span / 1.0;
  const sc = Math.min(k, H / (Math.max(dims.y, dims.x) + 0.9));
  const toSvg = (x: number, y: number) => [W / 2 + x * sc, H / 2 - y * sc];
  const move = (e: RPE<SVGSVGElement>) => {
    const r = ref.current!.getBoundingClientRect();
    const sx = ((e.clientX - r.left) / r.width) * W; const sy = ((e.clientY - r.top) / r.height) * H;
    onMove(r2((sx - W / 2) / sc), r2(-(sy - H / 2) / sc));
  };
  const [px, py] = toSvg(offset.x, offset.y);
  const body = 1.75 * sc;
  return (
    <svg ref={ref} viewBox={`0 0 ${W} ${H}`} className="w-full h-[172px] cursor-crosshair touch-none bg-black/30 border border-white/[.06]"
      onPointerDown={(e) => { (e.target as Element).setPointerCapture?.(e.pointerId); move(e); }} onPointerMove={(e) => { if (e.buttons & 1) move(e); }}>
      <defs>
        <pattern id="bedgrid" width={sc * 0.25} height={sc * 0.25} patternUnits="userSpaceOnUse" x={W / 2} y={H / 2}>
          <path d={`M${sc * 0.25} 0H0V${sc * 0.25}`} fill="none" stroke="rgba(255,255,255,.05)" />
        </pattern>
      </defs>
      <rect width={W} height={H} fill="url(#bedgrid)" />
      <line x1={W / 2} y1={0} x2={W / 2} y2={H} stroke="rgba(61,220,132,.25)" strokeDasharray="3 4" />
      <line x1={0} y1={H / 2} x2={W} y2={H / 2} stroke="rgba(255,107,111,.25)" strokeDasharray="3 4" />
      {/* bed */}
      <rect x={W / 2 - (dims.x / 2) * sc} y={H / 2 - (dims.y / 2) * sc} width={dims.x * sc} height={dims.y * sc} rx="4"
        fill="rgba(255,255,255,.05)" stroke="rgba(255,255,255,.35)" strokeWidth="1.2" />
      <rect x={W / 2 - (dims.x / 2) * sc + 6} y={H / 2 - (dims.y / 2) * sc + 6} width={dims.x * sc - 12} height={Math.min(16, dims.y * sc * 0.14)} rx="3" fill="rgba(255,255,255,.08)" />
      <text x={W / 2 + (dims.x / 2) * sc + 6} y={H / 2 - (dims.y / 2) * sc + 10} fontSize="9" fill="rgba(255,255,255,.4)" className="font-mono">{dims.x.toFixed(2)} × {dims.y.toFixed(2)} m</text>
      {/* forward arrow of the prop */}
      <path d={`M${W - 22} 30L${W - 22} 12M${W - 26} 17L${W - 22} 11L${W - 18} 17`} stroke="rgba(61,220,132,.7)" fill="none" strokeWidth="1.3" />
      <text x={W - 22} y={42} fontSize="7" fill="rgba(61,220,132,.7)" textAnchor="middle" className="font-mono">FWD</text>
      {/* character */}
      <g transform={`translate(${px} ${py}) rotate(${heading})`} style={{ filter: 'drop-shadow(0 0 6px rgb(var(--accent) / .7))' }}>
        <rect x={-0.22 * sc} y={-body / 2 + 0.24 * sc} width={0.44 * sc} height={body - 0.3 * sc} rx={0.2 * sc} fill="rgb(var(--accent) / .35)" stroke="rgb(var(--accent-hi))" strokeWidth="1.4" />
        <circle cy={-body / 2 + 0.12 * sc} r={0.13 * sc} fill="rgb(var(--accent-hi))" />
        <path d={`M0 ${-body / 2 - 0.12 * sc}l-4 6h8Z`} fill="#fff" />
      </g>
      <circle cx={px} cy={py} r="2.4" fill="#fff" />
    </svg>
  );
}

function AutoTag({ on, onAuto }: { on: boolean; onAuto: () => void }) {
  return on
    ? <Chip tone="accent"><Sparkles size={9} />{t('adm_b_auto')}</Chip>
    : <button onClick={onAuto} title={t('adm_e_auto')}><Chip tone="ok" className="hover:brightness-125">{t('adm_b_tuned')}</Chip></button>;
}

// ── editor ─────────────────────────────────────────────────────────────────
export default function BedEditor({ target }: { target: EditTarget }) {
  const info = useStore((s) => s.adminInfo);
  const [phase, setPhase] = useState<'starting' | 'ready'>('starting');
  const [label, setLabel] = useState(target.label || '');
  const [offset, setOffset] = useState<Vec>(target.offset || { x: 0, y: 0, z: 0.6 });
  const [heading, setHeading] = useState<number>(target.heading ?? 0);
  const [autoOff, setAutoOff] = useState(!target.offset);
  const [autoHead, setAutoHead] = useState(target.heading == null);
  const [dims, setDims] = useState<Vec>(DEF_DIMS);
  const [cam, setCam] = useState<Cam>({ yaw: 35, pitch: 28, zoom: 3.4 });
  const [getUp, setGetUp] = useState<string | undefined>(info.bed?.getUp);
  const [pose, setPose] = useState<'lie' | 'getup' | 'stand'>('lie');
  const [busy, setBusy] = useState(false);
  const stopped = useRef(false);

  const sendSet = useMemo(() => throttle((o: Vec, h: number) => post('adminBed', { op: 'set', offset: o, heading: h }), 50), []);
  const sendOrbit = useMemo(() => throttle((c: Cam) => post('adminBed', { op: 'orbit', ...c }), 33), []);

  const stop = () => { if (stopped.current) return; stopped.current = true; sendSet.cancel(); sendOrbit.cancel(); post('adminBed', { op: 'stop' }); };
  const leave = () => { stop(); cue('back'); useAdminUi.setState({ editor: null }); };

  useEffect(() => {
    let live = true;
    stopped.current = false;
    post<StartReply>('adminBed', { op: 'start', model: target.model, offset: target.offset || undefined, heading: target.heading ?? undefined }).then((r) => {
      if (!live) { if (r?.ok) post('adminBed', { op: 'stop' }); return; }
      if (!r || !r.ok) { cue('error'); useStore.getState().toast('error', r?.msg || t('adm_failed')); stopped.current = true; useAdminUi.setState({ editor: null }); return; }
      if (r.offset) setOffset({ x: r2(r.offset.x), y: r2(r.offset.y), z: r2(r.offset.z) });
      else if (r.auto?.offset) setOffset(r.auto.offset);
      if (r.heading != null) setHeading(Math.round(norm(r.heading)));
      else if (r.auto?.heading != null) setHeading(Math.round(norm(r.auto.heading)));
      if (r.dims) setDims(r.dims);
      if (r.cam) setCam(r.cam);
      if (r.getUp) setGetUp(r.getUp);
      setPhase('ready');
    });
    return () => { live = false; stop(); };
  }, [target.model, target.seq]);

  const update = (o: Vec, h: number, which: 'offset' | 'heading') => {
    setOffset(o); setHeading(h);
    if (which === 'offset') setAutoOff(false); else setAutoHead(false);
    sendSet(o, h);
  };
  const setAxis = (k: keyof Vec, v: number) => update({ ...offset, [k]: v }, heading, 'offset');
  const setHead = (h: number) => update(offset, Math.round(norm(h) * 10) / 10, 'heading');

  const auto = async () => {
    cue('click');
    const r = await post<{ ok: boolean; msg?: string; auto?: { offset: Vec; heading: number }; offset?: Vec; heading?: number }>('adminBed', { op: 'auto' });
    if (!r?.ok) { useStore.getState().toast('error', r?.msg || t('adm_failed')); return; }
    const o = r.offset || r.auto?.offset; const h = r.heading ?? r.auto?.heading;
    if (o) setOffset({ x: r2(o.x), y: r2(o.y), z: r2(o.z) });
    if (h != null) setHeading(Math.round(norm(h)));
    setAutoOff(true); setAutoHead(true);
  };
  const preview = (what: 'lie' | 'getup' | 'stand') => { cue('tick'); setPose(what); post('adminBed', { op: 'preview', what }); };

  const save = async () => {
    if (busy) return;
    setBusy(true);
    const r = await adminDo('saveBed', { model: target.model, label: label.trim() || undefined, offset: autoOff ? null : offset, heading: autoHead ? null : heading }, t('adm_e_saved'));
    setBusy(false);
    if (r.ok) leave();
  };
  const del = async () => {
    if (busy) return;
    setBusy(true);
    const r = await adminCall('deleteBed', { model: target.model });
    setBusy(false);
    if (r.ok) { useStore.getState().toast('success', r.msg || t('adm_e_deleted')); leave(); }
  };

  // orbit: drag on the free screen area, wheel to zoom (absolute yaw / pitch / zoom)
  const camRef = useRef(cam); camRef.current = cam;
  const last = useRef<{ x: number; y: number } | null>(null);
  const orbit = (c: Cam) => { setCam(c); sendOrbit(c); };
  const onDown = (e: RPE<HTMLDivElement>) => { if (e.button !== 0 && e.button !== 2) return; last.current = { x: e.clientX, y: e.clientY }; (e.target as Element).setPointerCapture?.(e.pointerId); };
  const onMove = (e: RPE<HTMLDivElement>) => {
    if (!last.current) return;
    const dx = e.clientX - last.current.x; const dy = e.clientY - last.current.y;
    last.current = { x: e.clientX, y: e.clientY };
    const c = camRef.current;
    orbit({ yaw: Math.round(norm(c.yaw - dx * 0.35) * 10) / 10, pitch: Math.round(clamp(c.pitch + dy * 0.25, -10, 80) * 10) / 10, zoom: c.zoom });
  };
  const onUp = () => { last.current = null; sendOrbit.flush(); };
  const onWheel = (e: React.WheelEvent) => {
    const c = camRef.current;
    orbit({ ...c, zoom: Math.round(clamp(c.zoom * (1 + Math.sign(e.deltaY) * 0.08), 1.5, 8) * 100) / 100 });
  };

  const lim = { x: Math.max(1.2, dims.x / 2 + 0.6), y: Math.max(1.5, dims.y / 2 + 0.6) };
  const custom = target.source === 'custom';

  return (
    <div className="absolute inset-0 z-[75]">
      {/* free area: the game preview — drag to orbit */}
      <div className="absolute left-0 top-0 bottom-0 cursor-grab active:cursor-grabbing" style={{ right: 520 }}
        onPointerDown={onDown} onPointerMove={onMove} onPointerUp={onUp} onPointerCancel={onUp} onWheel={onWheel} onContextMenu={(e) => e.preventDefault()}>
        <div className="absolute left-9 top-8 flex items-center gap-3 pointer-events-none a-down">
          <span className="w-[46px] h-[46px] grid place-items-center cut accent-block" style={{ ['--cut' as string]: '10px' }}><BedDouble size={22} className="text-white" /></span>
          <div>
            <div className="micro text-[9px] text-accent-hi/80 text-shadow">{t('adm_e_title')} · LIVE</div>
            <div className="font-mono text-[18px] text-white text-shadow mt-[3px]">{target.model}</div>
          </div>
        </div>
        {/* camera HUD */}
        <div className="absolute left-9 bottom-8 flex items-center gap-4 pointer-events-none a-up">
          <div className="glass-dark rounded-full h-[40px] pl-2 pr-4 flex items-center gap-3">
            <span className="w-[28px] h-[28px] rounded-full grid place-items-center bg-white/[.06] text-fg-2"><Mouse size={14} /></span>
            <span className="micro text-[9px] text-fg-2">{t('adm_e_camera')}</span>
          </div>
          <div className="glass-dark rounded-full h-[40px] px-4 flex items-center gap-4 font-mono text-[11px] text-fg-2">
            <span className="flex items-center gap-[6px]"><Compass size={13} className="text-accent-hi" style={{ transform: `rotate(${cam.yaw}deg)` }} />{Math.round(cam.yaw)}°</span>
            <span className="flex items-center gap-[6px]"><ArrowUpDown size={13} className="text-fg-3" />{Math.round(cam.pitch)}°</span>
            <span>{cam.zoom.toFixed(1)} m</span>
          </div>
        </div>
        {phase === 'starting' && (
          <div className="absolute left-1/2 top-1/2 -translate-x-1/2 -translate-y-1/2 glass-dark rounded-full h-[40px] px-5 flex items-center gap-3 pointer-events-none">
            <Spinner /><span className="label text-[12px] text-fg">{t('adm_e_starting')}</span>
          </div>
        )}
      </div>

      {/* dock */}
      <div className="absolute right-6 top-6 bottom-6 w-[496px] glass cut cut-lg cut-edge flex flex-col a-right" style={{ ['--cut' as string]: '22px', background: 'linear-gradient(180deg, rgba(255,255,255,.03) 0%, rgba(255,255,255,0) 38%), linear-gradient(160deg, rgba(19,21,23,.975) 0%, rgba(10,11,12,.975) 60%, rgba(8,9,10,.98) 100%)' }}>
        <div className="px-6 pt-5 pb-4 flex items-start gap-3">
          <div className="flex-1 min-w-0">
            <div className="micro text-[8px] text-accent-hi/70">BED_EDITOR_A06{target.isNew ? ' · NEW' : ''}</div>
            <div className="font-mono text-[19px] text-fg mt-[6px] truncate">{target.model}</div>
            <div className="flex items-center gap-2 mt-2">
              <Chip tone={custom ? 'accent' : 'muted'}>{target.isNew ? t('adm_e_new') : custom ? t('adm_b_custom') : t('adm_b_config')}</Chip>
              {getUp && <Chip>{t('adm_e_getup_mode', getUp)}</Chip>}
              <Chip>{t('adm_e_dims')} {dims.x.toFixed(2)}×{dims.y.toFixed(2)}×{dims.z.toFixed(2)}</Chip>
            </div>
          </div>
          <button onMouseEnter={() => cue('hover')} onClick={leave} title={t('adm_e_cancel')} className="w-[32px] h-[32px] grid place-items-center rounded-full text-fg-3 hover:text-fg hover:bg-white/[.07]"><X size={17} /></button>
        </div>
        <div className="mx-6 divider opacity-60" />

        <div className={cx('flex-1 min-h-0 scrolly px-6 py-3 flex flex-col gap-3 transition-opacity', phase !== 'ready' && 'opacity-40 pointer-events-none')}>
          <div>
            <FieldLabel>{t('adm_b_label')}</FieldLabel>
            <input className="field !h-[38px] !text-[14px]" maxLength={64} placeholder={t('adm_b_label_ph')} value={label} onChange={(e) => setLabel(e.target.value)} />
          </div>

          <div>
            <div className="flex items-center gap-2 mb-2">
              <span className="w-[3px] h-[12px] bg-accent" /><span className="label text-[12px] text-fg flex-1">{t('adm_e_offset')}</span>
              <AutoTag on={autoOff} onAuto={auto} />
            </div>
            <Plan dims={dims} offset={offset} heading={heading} onMove={(x, y) => update({ ...offset, x: clamp(x, -lim.x, lim.x), y: clamp(y, -lim.y, lim.y) }, heading, 'offset')} />
            <AxisRow axis="X" label={t('adm_e_axis_x')} value={offset.x} min={-lim.x} max={lim.x} onChange={(v) => setAxis('x', v)} />
            <AxisRow axis="Y" label={t('adm_e_axis_y')} value={offset.y} min={-lim.y} max={lim.y} onChange={(v) => setAxis('y', v)} />
            <AxisRow axis="Z" label={t('adm_e_axis_z')} value={offset.z} min={-0.5} max={2} onChange={(v) => setAxis('z', v)} />
          </div>

          <div>
            <div className="flex items-center gap-2 mb-2">
              <span className="w-[3px] h-[12px] bg-accent" /><span className="label text-[12px] text-fg flex-1">{t('adm_e_heading')}</span>
              <AutoTag on={autoHead} onAuto={auto} />
            </div>
            <div className="flex items-center gap-4">
              <Dial value={heading} onChange={setHead} size={104} />
              <div className="flex-1">
                <div className="flex items-baseline gap-2"><span className="display text-[44px] text-white leading-none">{Math.round(heading)}</span><span className="display text-[22px] text-fg-3">°</span></div>
                <div className="grid grid-cols-4 gap-[4px] mt-3">
                  {[-15, -1, 1, 15].map((d) => (
                    <button key={d} onClick={() => { cue('tick'); setHead(heading + d); }} className="h-[28px] rounded-[3px] bg-white/[.05] hover:bg-white/[.1] font-mono text-[11px] text-fg-2">{d > 0 ? `+${d}` : d}°</button>
                  ))}
                </div>
                <input type="range" className="range mt-2" min={0} max={359} step={1} value={Math.round(heading)} style={{ ['--p' as string]: `${(heading / 359) * 100}%` }} onChange={(e) => setHead(Number(e.target.value))} />
                <button onClick={() => { cue('click'); setHead(heading + 180); }}
                  className="mt-2 w-full h-[30px] rounded-[4px] border border-white/10 text-fg-2 hover:text-white hover:border-white/25 label text-[11px] flex items-center justify-center gap-2"><FlipHorizontal2 size={13} />{t('adm_e_flip')}</button>
              </div>
            </div>
          </div>

          <div className="grid grid-cols-2 gap-[6px]">
            <Btn onClick={auto}><Sparkles size={14} />{t('adm_e_auto')}</Btn>
            <Btn onClick={editNearest}><Crosshair size={14} />{t('adm_b_nearest')}</Btn>
          </div>

          <div>
            <div className="flex items-center gap-2 mb-2"><span className="w-[3px] h-[12px] bg-accent" /><span className="label text-[12px] text-fg">{t('adm_e_preview')}</span></div>
            <div className="flex p-[3px] gap-[2px] rounded-[6px] bg-black/40 border border-white/[.06]">
              {(['lie', 'getup', 'stand'] as const).map((w) => (
                <button key={w} onMouseEnter={() => cue('hover')} onClick={() => preview(w)}
                  className={cx('flex-1 h-[34px] rounded-[4px] label text-[12px] flex items-center justify-center gap-2 transition-all',
                    pose === w ? 'bg-white/[.1] text-fg shadow-[inset_0_1px_0_rgba(255,255,255,.08),0_0_0_1px_rgb(var(--accent)/.35)]' : 'text-fg-3 hover:text-fg-2')}>
                  {w === 'lie' ? <BedDouble size={14} /> : <UserRound size={14} />}{t(w === 'lie' ? 'adm_e_lie' : w === 'getup' ? 'adm_e_getup' : 'adm_e_stand')}
                </button>
              ))}
            </div>
          </div>
          <div className="micro text-[8px] text-fg-4 normal-case tracking-[.06em]">{autoOff && autoHead ? t('adm_e_auto_note') : t('adm_e_manual_note')}</div>
        </div>

        <div className="px-6 pb-6 pt-3 flex items-center gap-2 border-t border-white/[.06]">
          {custom && <ArmButton label={t('adm_e_delete')} armed={t('confirm')} danger icon={<Trash2 size={13} />} onFire={del} />}
          <span className="flex-1" />
          <Btn onClick={leave}>{t('adm_e_cancel')}</Btn>
          <Btn variant="accent" ornId="adm-bed-save" disabled={busy || phase !== 'ready'} onClick={save}><Save size={15} />{t('adm_e_save')}</Btn>
        </div>
      </div>
    </div>
  );
}
