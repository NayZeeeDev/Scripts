// NUI protocol types — mirrors docs/CONTRACT.md §4 / §7

export interface Job { name?: string; label?: string; grade?: number; gradeLabel?: string }

export interface WeaponOpt { name: string; label: string; class?: string }

export interface Prefs {
  theme?: string; mood?: string; pose?: string; couplePose?: string;
  weapon?: string; pet?: string; petName?: string;
  /** §22 outfit id worn on deploy / §23 owned vehicle plate shown in the lobby */
  outfit?: string; vehicle?: string;
}

export interface CharacterNui {
  id: string;
  slot: number;
  firstname?: string;
  lastname?: string;
  name: string;
  dob?: string;
  age?: number;
  gender?: 'm' | 'f';
  nationality?: string;
  height?: number;
  backstory?: string;
  phone?: string;
  job?: Job;
  cash?: number;
  bank?: number;
  lastPlayed?: number;
  playtime?: number;
  createdAt?: number;
  favorite?: boolean;
  disabled?: boolean;
  locked?: boolean;
  prefs?: Prefs;
  weapon?: { name: string; label?: string; class?: string; tint?: number } | null;
  weapons?: WeaponOpt[];
  pet?: { id: string; model?: string; name?: string } | null;
  pets?: string[];
  /** Owner's Discord avatar URL (contract §18) */
  avatar?: string | null;
  /** Unix seconds when a self rename is allowed again (contract §16) */
  renameAvailableAt?: number | null;
  /** §21 today is the character's birthday (server date) */
  birthday?: boolean;
  /** §20 "Street, Area" of the last saved position (built client side) */
  location?: string | null;
  /** §22 saved outfits the character can wear */
  outfits?: { id: string; label: string }[];
  /** §23 owned vehicles that can stand in the lobby */
  vehicles?: { plate: string; label: string; model?: string; ok?: boolean }[];
}

export type LinkType = 'squad' | 'couple';

export interface SquadLink {
  id: number;
  type: LinkType;
  slot: number;
  visible: boolean;
  pendingType?: LinkType | null;
  pendingByMe?: boolean;
  other: { id: string; name: string; job?: { label?: string }; online?: boolean; gender?: 'm' | 'f'; avatar?: string | null; /** §25 owner is on the character screen */ lobby?: boolean };
}

export interface SquadReq { id: number; type: LinkType; from?: { id: string; name: string; avatar?: string | null }; to?: { id: string; name: string; avatar?: string | null }; at?: number }

export interface SquadNui { links: SquadLink[]; incoming: SquadReq[]; outgoing: SquadReq[] }

export interface LobbyPayload {
  characters: CharacterNui[];
  slots: { total: number; used: number; max: number; shown: number };
  selected: number;
  canDelete: boolean;
  theme: string;
  mood: string;
  camera: string;
  squad: SquadNui;
  online: number;
  maxPlayers: number;
  /** The player's own Discord profile (contract §18) */
  profile?: { avatar?: string | null; name?: string } | null;
  /** Server clock season (contract §11): active = in-season holiday theme id, available = pickable holiday ids */
  season?: SeasonInfo;
}

export interface SeasonInfo { month: number; day?: number; active?: string | null; available: string[] }

export type Decor =
  | 'snow' | 'fireworks' | 'hearts' | 'clover' | 'petals' | 'confetti'
  | 'rainbow' | 'sparks' | 'embers' | 'leaves' | 'bats' | 'harvest';

export type WakePhase = 'closed' | 'open' | 'blink' | 'done';

export interface Plate {
  key: string; x: number; y: number; visible: boolean;
  name: string; sub?: string; badge?: 'self' | 'partner' | 'squad' | 'pet';
  online?: boolean | null;
  avatar?: string | null;
}

export interface SpawnOption {
  id: string; kind?: string; label: string; desc?: string; icon?: string;
  /** House spawn that plays the first-person wake-up in bed (contract §13) */
  wake?: boolean;
  /** §26 stable key used for the favourite */
  key?: string;
  /** §26 job spawn point / the character's starred spawn */
  job?: boolean;
  fav?: boolean;
}

export interface Settings {
  scale: number; muted: boolean; uiVolume: number; ambientVolume: number;
  sway: boolean; dof: boolean; plates: boolean; perf: boolean; bars: boolean;
  /** Seasonal particle overlay in holiday lobbies (default on) */
  overlay?: boolean;
  /** Personal interface colour (contract §15) */
  accentMode?: 'server' | 'preset' | 'custom';
  accentPreset?: string;
  accentHex?: string;
  /** Keep the personal colour while a holiday lobby is active */
  personalOverHoliday?: boolean;
  /** Holiday button styles + hover ornaments (contract §14) */
  holidaySkin?: boolean;
}

export interface Social { icon: string; label: string; url?: string }

export interface ThemeDef {
  id: string; label: string; description?: string; icon?: string; category?: string;
  palette?: [string, string, string] | string[];
  mood?: string;
  moods?: string[] | null;
  inFlight?: boolean;
  pets?: boolean;
  /** §23 has a showcase car spot (the character's own car can stand there) */
  showcase?: boolean;
  ambience?: { preset?: string; url?: string };
  /** Holiday month 1-12 (or the raw Lua table { month, from = 'MM-DD', to = 'MM-DD' }) */
  holiday?: number | { month: number; from?: string; to?: string } | null;
  /** In-season window 'MM-DD' (nil = the whole month) */
  holidayFrom?: string | null;
  holidayTo?: string | null;
  /** Overlay + card art style */
  decor?: Decor | string;
}

export interface UiConfig {
  version?: string;
  veil?: boolean;
  locale?: Record<string, unknown>;
  ui: {
    serverName?: string; tagline?: string; logo?: string;
    accent?: string | string[]; accentKey?: string; accents?: Record<string, string[]>;
    socials?: Social[]; keys?: Record<string, string>;
    scale?: number; currency?: { locale?: string; code?: string };
    dateFormat?: string; showOnline?: boolean; nameplates?: boolean;
    holidaySkin?: boolean;
    personalColors?: { enabled?: boolean; custom?: boolean; presets?: Record<string, string[]> };
    discordAvatars?: { enabled?: boolean; animated?: boolean; size?: number };
  };
  start?: { enabled?: boolean; prompt?: string; subtitle?: string; orbit?: boolean; music?: string };
  themes: ThemeDef[];
  moods: { id: string; label: string; icon?: string; swatch?: string[] }[];
  poses: { id: string; label: string; icon?: string; category?: string; prop?: boolean; weapon?: boolean }[];
  couplePoses: { id: string; label: string; icon?: string }[];
  pets: { id: string; label: string; icon?: string; kind?: string }[];
  petOptions?: { enabled?: boolean; names?: boolean };
  weapon: { mode?: string; allowNone?: boolean; allowAuto?: boolean; enabled?: boolean };
  registration: {
    nameMin: number; nameMax: number; minAge: number; maxAge: number;
    height: { enabled: boolean; min: number; max: number; default: number } | false;
    nationality: { enabled: boolean; required?: boolean; default?: string } | false;
    backstory: { enabled: boolean; required?: boolean; min?: number; max?: number } | false;
    genders: string[];
    blacklist?: string[];
  };
  nationalities: string[];
  cameraModes: string[];
  squad: { enabled: boolean; maxLinks: number; searchMin: number; couples: boolean };
  audio: { ambience: boolean; uiSounds: boolean; volume?: { ui?: number; ambience?: number } };
  settings: Settings;
  scenePick?: boolean;
  typeToConfirm?: boolean;
  seasonal?: { enabled?: boolean; overlay?: boolean; showLocked?: boolean };
  rename?: { enabled?: boolean; cooldownDays?: number; cost?: number; account?: string };
  /** §19 deleted characters kept for `days` (admin restore) */
  archive?: { enabled?: boolean; days?: number };
  /** §20 character card / §21 birthday */
  card?: { enabled?: boolean; money?: boolean; location?: boolean; phone?: boolean };
  birthday?: { enabled?: boolean; banner?: boolean };
  /** §22 outfit picker */
  outfits?: { enabled?: boolean };
  /** §23 the character's own car in the lobby */
  vehicles?: { enabled?: boolean; default?: 'first' | 'theme' };
  /** §24 photo mode */
  photo?: { enabled?: boolean; discord?: boolean; gallery?: number };
  /** §25 deploy together */
  together?: { enabled?: boolean; joinInCity?: boolean };
  /** §26 job spawns / favourite spawn */
  spawnFavorites?: boolean;
  /** language code of the active locale (UI strings ship per language) */
  lang?: string;
}

export interface StartData { serverName?: string; playerName?: string; avatar?: string | null; logo?: string; prompt?: string; socials?: Social[]; subtitle?: string; tagline?: string; version?: string }

export type View = 'none' | 'start' | 'lobby' | 'create' | 'spawn' | 'cutscene' | 'hidden';
export type Section = 'characters' | 'lobby' | 'customize' | 'squad';

export interface Toast { id: number; type: 'success' | 'error' | 'info' | 'warning'; text: string }

export interface CreateForm {
  firstname: string; lastname: string; dob: string; nationality: string;
  height: number; backstory: string; gender: 'm' | 'f';
}
