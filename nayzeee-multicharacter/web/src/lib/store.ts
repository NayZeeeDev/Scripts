import { create } from 'zustand';
import type {
  CharacterNui, LobbyPayload, Plate, Section, Settings, SpawnOption, SquadNui, StartData, Toast, UiConfig, View, WakePhase,
} from './types';
import { post } from './nui';
import { configureAudio, cue, setAmbience, shutdownAudio } from './audio';
import { setLocale } from '../i18n';
import { setFormat } from './format';
import { applyAccentVars, computeAccent, skinTheme } from './skin';

export const DEFAULT_SETTINGS: Settings = {
  scale: 1, muted: false, uiVolume: 0.6, ambientVolume: 0.35, sway: true, dof: true, plates: true, perf: false, bars: true, overlay: true,
  accentMode: 'server', accentPreset: '', accentHex: '', personalOverHoliday: false, holidaySkin: true,
};

const EMPTY_SQUAD: SquadNui = { links: [], incoming: [], outgoing: [] };

export interface PhotoState {
  on: boolean; hud?: boolean; fov?: number; dof?: boolean; focus?: number; filter?: string; pose?: string | null;
  mood?: string; canShoot?: boolean; preview?: boolean; shooting?: boolean;
}

export interface TogetherState {
  id: number; state: 'forming' | 'deploying'; leader: boolean; charId?: string;
  members: { name: string; ready: boolean; leader: boolean; me: boolean; avatar?: string | null }[];
}

export type Modal =
  | null
  | { kind: 'settings' }
  | { kind: 'quit' }
  | { kind: 'delete'; slot: number }
  | { kind: 'removeLink'; id: number; name: string }
  | { kind: 'rename'; slot: number }
  | { kind: 'card'; slot: number }
  | { kind: 'gallery' };

interface State {
  cfg: UiConfig | null;
  view: View;
  prevView: View;
  start: StartData | null;
  lobby: LobbyPayload | null;
  selected: number;
  squad: SquadNui;
  plates: Plate[];
  camera: string;
  busy: { on: boolean; text?: string };
  toasts: Toast[];
  createSlot: number;
  spawn: { options: SpawnOption[]; selected?: string; favorites?: boolean } | null;
  cutscene: boolean;
  settings: Settings;
  section: Section;
  modal: Modal;
  ambience: { ambience?: string | null; url?: string; theme?: string } | null;
  /** Black UI cover for the loading-screen hand-off. On from the very first paint until Lua lifts it. */
  veil: { on: boolean; ms: number };
  /** Frozen game frame covering a scene rebuild: id of the capture request, fading = crossfading away */
  freeze: { id: number; fading: boolean; ms: number } | null;
  /** First-person wake-up eyelids (contract §13). seq bumps on every message so repeats replay. */
  wake: { phase: WakePhase; ms?: number; seq: number } | null;
  /** §24 photo mode HUD state (null = off) and the photo waiting in the preview */
  photo: PhotoState | null;
  /** §25 deploy-together group + an open invite */
  together: TogetherState | null;
  tgInvite: { from: string; target: string; at: number } | null;
  shot: { img: string; name?: string; discord?: boolean } | null;
  /** Admin panel (contract §17) — mounted independently of the lobby views */
  admin: boolean;
  adminInfo: AdminInfo;

  boot: (cfg: UiConfig) => void;
  onMessage: (action: string, data: any) => void;
  setSection: (s: Section) => void;
  setModal: (m: Modal) => void;
  toast: (type: Toast['type'], text: string) => void;
  dismissToast: (id: number) => void;
  setSettings: (patch: Partial<Settings>) => void;
  selectSlot: (slot: number) => void;
  setCamera: (mode: string) => void;
  character: () => CharacterNui | undefined;
  patchCharacter: (slot: number, c: Partial<CharacterNui>) => void;
}

/** Lua → NUI `admin { open, tabs, lobby, bed }` (contract §17) */
export interface AdminInfo { tabs?: string[]; lobby?: boolean; bed?: { getUp?: string; mattress?: number; searchRadius?: number } }

let toastId = 1;
let settingsT: number | undefined;
let settingsSeq = 0;

/** Re-resolve the interface accent: holiday palette > personal colour > server accent (contract §14/§15) */
export function refreshAccent() {
  const { cfg, settings, view, lobby } = useStore.getState();
  if (!cfg) return;
  applyAccentVars(computeAccent(cfg, settings, skinTheme(cfg, settings, view, lobby?.theme)).rgb);
}

function audioFrom(cfg: UiConfig | null, s: Settings) {
  configureAudio({
    muted: s.muted,
    uiVolume: s.uiVolume,
    ambVolume: s.ambientVolume,
    uiEnabled: cfg?.audio?.uiSounds !== false,
    ambEnabled: cfg?.audio?.ambience !== false,
  });
}

export const useStore = create<State>((set, get) => ({
  cfg: null,
  view: 'none',
  prevView: 'none',
  start: null,
  lobby: null,
  selected: 1,
  squad: EMPTY_SQUAD,
  plates: [],
  camera: 'squad',
  busy: { on: false },
  toasts: [],
  createSlot: 0,
  spawn: null,
  cutscene: false,
  settings: DEFAULT_SETTINGS,
  section: 'characters',
  modal: null,
  ambience: null,
  veil: { on: true, ms: 0 },
  freeze: null,
  wake: null,
  photo: null,
  shot: null,
  together: null,
  tgInvite: null,
  admin: false,
  adminInfo: {},

  boot: (cfg) => {
    setLocale(cfg.locale, cfg.lang);
    setFormat(cfg.ui?.currency, cfg.ui?.dateFormat);
    const settings = { ...DEFAULT_SETTINGS, ...(cfg.settings || {}) };
    audioFrom(cfg, settings);
    set({ cfg, settings, ...(cfg.veil === false ? { veil: { on: false, ms: 0 } } : {}) });
    refreshAccent();
  },

  onMessage: (action, d) => {
    const s = get();
    switch (action) {
      case 'start':
        set({ start: d || {}, view: 'start', cutscene: false, modal: null });
        break;
      case 'photo':
        if (d?.on) set({ photo: { ...(s.photo || {}), ...d } as PhotoState, modal: null });
        else set({ photo: null, shot: null });
        break;
      case 'together':
        set({ together: d && !d.off ? d as TogetherState : null });
        break;
      case 'togetherInvite':
        if (d?.from) { set({ tgInvite: { from: d.from, target: d.target, at: Date.now() } }); cue('whoosh'); }
        break;
      case 'photoShot':
        set({ shot: d?.img ? { img: d.img, name: d.name, discord: d.discord !== false } : null });
        break;
      case 'photoPosted':
        if (d?.msg) get().toast(d.ok ? 'success' : 'error', d.msg);
        break;
      case 'lobby': {
        const p = d as LobbyPayload;
        set({
          lobby: p, selected: p.selected ?? s.selected, squad: p.squad || EMPTY_SQUAD, camera: p.camera || s.camera,
          view: 'lobby', cutscene: false, section: 'characters', busy: { on: false },
        });
        cue('whoosh');
        break;
      }
      case 'data': {
        const p = d as LobbyPayload;
        set({ lobby: p, selected: p.selected ?? s.selected, squad: p.squad || s.squad, camera: p.camera || s.camera });
        break;
      }
      case 'select':
        set({ selected: d?.slot ?? s.selected });
        break;
      case 'squad':
        set({ squad: { ...EMPTY_SQUAD, ...(d || {}) } });
        break;
      case 'plates':
        set({ plates: d?.items || [] });
        break;
      case 'camera':
        set({ camera: d?.mode || s.camera });
        break;
      case 'busy':
        set({ busy: { on: !!d?.on, text: d?.text } });
        break;
      case 'toast':
        if (d?.text) get().toast(d.type || 'info', d.text);
        break;
      case 'create':
        set({ createSlot: d?.slot ?? s.createSlot, view: 'create', modal: null, busy: { on: false }, plates: [] });
        cue('whoosh');
        break;
      case 'spawn':
        set({ spawn: { options: d?.options || [], selected: d?.selected, favorites: d?.favorites === true }, view: 'spawn', modal: null, busy: { on: false }, plates: [] });
        cue('whoosh');
        break;
      case 'cutscene':
        if (d?.on) set({ cutscene: true, prevView: s.view === 'cutscene' ? s.prevView : s.view, view: 'cutscene', modal: null, busy: { on: false }, plates: [] });
        else set({ cutscene: false, view: s.prevView === 'cutscene' ? 'none' : s.prevView });
        break;
      case 'hide':
        set({ view: 'hidden', modal: null, busy: { on: false }, plates: [] });
        break;
      case 'close':
        set({ view: 'none', modal: null, busy: { on: false }, plates: [], cutscene: false, toasts: [], section: 'characters', freeze: null, veil: { on: false, ms: 0 }, photo: null, shot: null, together: null, tgInvite: null });
        shutdownAudio();
        break;
      case 'audio': {
        // ambience = procedural preset key ('city', 'skydive' ...), theme = theme id, url = optional audio file
        const amb = { ambience: d?.ambience ?? null, url: d?.url || undefined, theme: d?.theme };
        set({ ambience: amb });
        const muted = typeof d?.muted === 'boolean' ? d.muted || s.settings.muted : s.settings.muted;
        setAmbience({ ...amb, muted }, s.cfg?.themes);
        break;
      }
      case 'veil':
        set({ veil: { on: !!d?.on, ms: Math.max(0, Number(d?.ms) || 0) } });
        break;
      case 'freeze':
        set({ freeze: { id: Number(d?.id) || 0, fading: false, ms: 0 } });
        break;
      case 'unfreeze':
        if (s.freeze) set({ freeze: { ...s.freeze, fading: true, ms: Math.max(0, Number(d?.ms) || 900) } });
        break;
      case 'wake': {
        const phase = d?.phase as WakePhase;
        if (phase !== 'closed' && phase !== 'open' && phase !== 'blink' && phase !== 'done') break;
        if (phase === 'done' && !s.wake) break;
        const ms = Number(d?.ms);
        set({ wake: { phase, ms: ms > 0 ? ms : undefined, seq: (s.wake?.seq ?? 0) + 1 } });
        break;
      }
      case 'settings': {
        const settings = { ...s.settings, ...(d || {}) };
        set({ settings });
        audioFrom(s.cfg, settings);
        break;
      }
      case 'admin':
        set({ admin: !!d?.open, ...(d?.open ? { adminInfo: { tabs: Array.isArray(d.tabs) ? d.tabs : undefined, lobby: !!d.lobby, bed: d.bed || undefined } } : {}) });
        if (!d?.open && get().view === 'none') shutdownAudio();
        if (d?.open) cue('whoosh');
        break;
    }
  },

  setSection: (section) => {
    if (section === get().section) return;
    set({ section });
  },

  setModal: (modal) => set({ modal }),

  toast: (type, text) => {
    const id = toastId++;
    set({ toasts: [...get().toasts.slice(-3), { id, type, text }] });
    if (type === 'error') cue('error');
    window.setTimeout(() => get().dismissToast(id), type === 'error' ? 5200 : 3800);
  },
  dismissToast: (id) => set({ toasts: get().toasts.filter((x) => x.id !== id) }),

  setSettings: (patch) => {
    const settings = { ...get().settings, ...patch };
    set({ settings });
    audioFrom(get().cfg, settings);
    if ('muted' in patch && get().ambience) setAmbience({ ...get().ambience!, muted: settings.muted }, get().cfg?.themes);
    // Debounced (sliders fire every tick); only the reply to the latest save is applied
    window.clearTimeout(settingsT);
    settingsT = window.setTimeout(() => {
      const seq = ++settingsSeq;
      post<Settings>('settings', { settings: get().settings }).then((r) => {
        if (seq === settingsSeq && r && typeof r === 'object' && 'scale' in r) set({ settings: { ...get().settings, ...r } });
      });
    }, 150);
  },

  selectSlot: (slot) => {
    if (slot === get().selected) return;
    set({ selected: slot });
    cue('tick');
    post('select', { slot });
  },

  setCamera: (mode) => {
    if (mode === get().camera) return;
    set({ camera: mode });
    cue('tick');
    post('camera', { mode });
  },

  character: () => {
    const { lobby, selected } = get();
    return lobby?.characters.find((c) => c.slot === selected);
  },

  patchCharacter: (slot, c) => {
    const lobby = get().lobby;
    if (!lobby) return;
    set({ lobby: { ...lobby, characters: lobby.characters.map((x) => (x.slot === slot ? { ...x, ...c } : x)) } });
  },
}));

export const useChar = () => useStore((s) => s.lobby?.characters.find((c) => c.slot === s.selected));

// Keep the accent in sync with everything it depends on (settings preview is live)
useStore.subscribe((s, p) => {
  if (s.cfg !== p.cfg || s.settings !== p.settings || s.view !== p.view || s.lobby?.theme !== p.lobby?.theme) refreshAccent();
});

/** Holiday theme whose UI skin is active (contract §14), undefined otherwise */
export const useSkin = () => useStore((s) => skinTheme(s.cfg, s.settings, s.view, s.lobby?.theme));

/** Keyboard owned by something above the lobby (modal / admin panel) */
export const uiBlocked = () => { const s = useStore.getState(); return !!s.modal || s.admin || !!s.photo; };
