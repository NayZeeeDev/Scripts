/*
 * core/store.js — app state with change listeners.
 *
 *   get('me')  set('live', {...})  patch('me', { sparks: 120 })  const off = on('device', (value, prev) => ...)
 *
 * Keys (contract §8.4 plus shell keys):
 *   init           the init payload (§8.3) as received
 *   me             Me | null (§2.1)
 *   isAdmin        boolean (init.isAdmin)
 *   device         'laptop' | 'tablet' | 'phone'
 *   network        { ok, server, settings, reason? }
 *   live           null | { stream: StreamCard, startedAt, scene, gearId, capture, mic, vertical, stats? } — kept in sync
 *                  with stream:start / stream:stop by main.js; the engine may patch it (e.g. stats)
 *   watching       null | { streamId, mode, stream? }
 *   wallet         null | wallet.get result
 *   settings       per-player preferences, persisted to localStorage (see SETTINGS_DEFAULTS)
 *   open           boolean, the app window is visible
 *   followingLive  StreamCard[] of followed channels that are live (sidebar "Live now"), refreshed by the shell
 *   notifications  [{ id, icon, tone, title, body, at, read, route?, params? }] shown under the bell
 * on('*', fn) is called for every key as fn(value, prev, key).
 */

const STORAGE_KEY = 'nayzeee-streamer:settings';

export const SETTINGS_DEFAULTS = {
  theme: null,            // null = server default (init.config.theme, else 'dark') | 'dark' | 'light'
  reduceMotion: false,    // true turns off animations (the OS setting is honoured too)
  sounds: true,
  volume: 0.6,            // UI sounds 0..1
  playerVolume: 0.8,      // stream audio 0..1
  chatTimestamps: false,
  chatFontSize: 14,
  miniPlayer: true,
  notifications: true,
  autoplay: true,
};

function loadSettings() {
  let saved = null;
  try {
    const raw = window.localStorage.getItem(STORAGE_KEY);
    if (raw) saved = JSON.parse(raw);
  } catch (e) { saved = null; }
  return Object.assign({}, SETTINGS_DEFAULTS, saved && typeof saved === 'object' ? saved : {});
}

function saveSettings(value) {
  try { window.localStorage.setItem(STORAGE_KEY, JSON.stringify(value || {})); } catch (e) { /* storage blocked */ }
}

const state = {
  init: null,
  me: null,
  isAdmin: false,
  device: 'laptop',
  network: { ok: true, server: null, settings: null },
  live: null,
  watching: null,
  wallet: null,
  settings: loadSettings(),
  open: false,
  followingLive: [],
  notifications: [],
};

const subs = new Map();

function notify(key, value, prev) {
  const run = (set) => {
    if (!set) return;
    Array.from(set).forEach((fn) => {
      try { fn(value, prev, key); } catch (err) { console.error('[pulse] store listener for "' + key + '" failed', err); }
    });
  };
  run(subs.get(key));
  run(subs.get('*'));
}

/** Read one key, or the whole state object when called without a key (treat it as read-only). */
export function get(key) {
  return key === undefined ? state : state[key];
}

export function set(key, value) {
  const prev = state[key];
  state[key] = value;
  if (key === 'settings') saveSettings(value);
  notify(key, value, prev);
  return value;
}

/** Shallow-merge `partial` into an object key (creates it when null). */
export function patch(key, partial) {
  const cur = state[key];
  const next = Object.assign({}, cur && typeof cur === 'object' && !Array.isArray(cur) ? cur : {}, partial || {});
  return set(key, next);
}

export function on(key, fn) {
  if (typeof fn !== 'function') return () => {};
  let s = subs.get(key);
  if (!s) { s = new Set(); subs.set(key, s); }
  s.add(fn);
  return () => { const x = subs.get(key); if (x) x.delete(fn); };
}

/** Read one setting with its default. */
export function setting(name) {
  const s = state.settings || {};
  return s[name] === undefined ? SETTINGS_DEFAULTS[name] : s[name];
}

/** Change settings (persisted). */
export function setSetting(name, value) {
  return patch('settings', { [name]: value });
}
