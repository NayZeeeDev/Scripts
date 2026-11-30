/*
 * core/nui.js — the bridge to the Lua client (§8.2), Lua message intake (§8.1) and the frame relay (§8.7).
 *
 *   RES        resource name: ?res= || GetParentResourceName() || window.resourceName (lb-phone) || cfx-nui-<name> host
 *              || 'nayzeee-streamer'
 *   IS_FIVEM   true inside FiveM (cfx-nui-* host or GetParentResourceName exists)
 *   FRAME      'root' | 'phone' | 'screen' (?frame=; in FiveM a frame whose window.name is not RES is never 'root')
 *   nui(name, data)        POST https://<RES>/<name> with JSON, resolves the parsed reply. Never throws: transport
 *                          failures resolve { ok: false, error: 'network', message }.
 *   api(action, params)    nui('api', { action, params }) → resolves `data`, throws ApiError { code, message, ...extra }
 *   onMessage(action, fn)  fn(data) for Lua messages { action, data } → returns off()
 *   onAnyMessage(fn)       fn(action, data) for every message → off()
 *   dispatch(action, data) emit a message locally (used by the mock and for tests); not relayed
 *
 * The root frame relays every Lua message over BroadcastChannel('nayzeee-streamer'); phone/screen frames listen to it
 * (and to their own window 'message' events, e.g. phone push APIs).
 * Outside FiveM, nui() lazy-imports '../mock/mock.js' { handleNui(name, data), startMock({ dispatch, bus }) } and calls
 * startMock once. When that file is missing a built-in minimal mock answers 'ready' so the shell still boots.
 */
import * as bus from './bus.js';
import { errorText } from './i18n.js';

export const QUERY = new URLSearchParams(location.search);
const HOST = location.hostname || '';

function detectRes() {
  const q = QUERY.get('res');
  if (q) return q;
  try {
    if (typeof window.GetParentResourceName === 'function') {
      const r = window.GetParentResourceName();
      if (r) return r;
    }
  } catch (e) { /* not in FiveM */ }
  if (typeof window.resourceName === 'string' && window.resourceName) return window.resourceName;
  if (HOST.startsWith('cfx-nui-')) return HOST.replace(/^cfx-nui-/, '');
  return 'nayzeee-streamer';
}

export const RES = detectRes();
export const IS_FIVEM = HOST.startsWith('cfx-nui-') || typeof window.GetParentResourceName === 'function';

function detectFrame() {
  const q = QUERY.get('frame');
  let f = q === 'root' || q === 'phone' || q === 'screen' ? q : 'root';
  if (f === 'root' && IS_FIVEM && window.name !== RES) f = 'phone';
  return f;
}

export const FRAME = detectFrame();
export const IS_ROOT = FRAME === 'root';

// ── messages ──────────────────────────────────────────────────────────────────────────────────────

const handlers = new Map();
const anyHandlers = new Set();

function deliver(action, data) {
  const set = handlers.get(action);
  if (set) {
    Array.from(set).forEach((fn) => {
      try { fn(data); } catch (err) { console.error('[pulse] message handler for "' + action + '" failed', err); }
    });
  }
  Array.from(anyHandlers).forEach((fn) => {
    try { fn(action, data); } catch (err) { console.error('[pulse] message handler failed', err); }
  });
}

export function onMessage(action, fn) {
  if (typeof fn !== 'function') return () => {};
  let set = handlers.get(action);
  if (!set) { set = new Set(); handlers.set(action, set); }
  set.add(fn);
  return () => { const s = handlers.get(action); if (s) s.delete(fn); };
}

export function onAnyMessage(fn) {
  if (typeof fn !== 'function') return () => {};
  anyHandlers.add(fn);
  return () => anyHandlers.delete(fn);
}

export function dispatch(action, data) {
  deliver(String(action), data);
}

let channel = null;
try { channel = typeof BroadcastChannel === 'function' ? new BroadcastChannel('nayzeee-streamer') : null; } catch (e) { channel = null; }

window.addEventListener('message', (e) => {
  const m = e.data;
  if (!m || typeof m !== 'object' || typeof m.action !== 'string' || !m.action) return;
  deliver(m.action, m.data);
  if (IS_ROOT && channel) {
    try { channel.postMessage({ action: m.action, data: m.data === undefined ? null : m.data }); } catch (err) { /* not cloneable */ }
  }
});

if (!IS_ROOT && channel) {
  channel.onmessage = (e) => {
    const m = e.data;
    if (m && typeof m === 'object' && typeof m.action === 'string') deliver(m.action, m.data);
  };
}

// ── callbacks ─────────────────────────────────────────────────────────────────────────────────────

export class ApiError extends Error {
  constructor(code, message, extra) {
    super(message || String(code || 'unknown'));
    this.name = 'ApiError';
    this.code = String(code || 'unknown');
    if (extra && typeof extra === 'object') {
      Object.keys(extra).forEach((k) => { if (!(k in this)) this[k] = extra[k]; });
    }
  }
}

let mockPromise = null;

function loadMock() {
  if (!mockPromise) {
    mockPromise = import('../mock/mock.js')
      .then((m) => {
        if (!m || typeof m.handleNui !== 'function') throw new Error('mock.js has no handleNui export');
        if (typeof m.startMock === 'function') {
          try { m.startMock({ dispatch, bus }); } catch (err) { console.error('[pulse] startMock failed', err); }
        }
        return m.handleNui;
      })
      .catch((err) => {
        console.warn('[pulse] mock/mock.js not available, using the built-in minimal mock.', err && err.message ? err.message : err);
        return miniMock;
      });
  }
  return mockPromise;
}

export async function nui(name, data) {
  const payload = data === undefined ? {} : data;
  if (!IS_FIVEM) {
    const handle = await loadMock();
    try {
      const r = await handle(name, payload);
      return r === undefined ? { ok: true } : r;
    } catch (err) {
      console.error('[pulse] mock ' + name + ' failed', err);
      return { ok: false, error: 'internal', message: err && err.message ? err.message : String(err) };
    }
  }
  try {
    const res = await fetch('https://' + RES + '/' + name, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json; charset=UTF-8' },
      body: JSON.stringify(payload),
    });
    const text = await res.text();
    if (!text) return { ok: res.ok };
    try { return JSON.parse(text); } catch (e) { return { ok: res.ok, raw: text }; }
  } catch (err) {
    return { ok: false, error: 'network', message: errorText('network') };
  }
}

export async function api(action, params) {
  const r = await nui('api', { action, params: params || {} });
  if (r && r.ok) return r.data == null ? {} : r.data;
  const code = (r && r.error) || 'unknown';
  const extra = {};
  if (r && typeof r === 'object') Object.keys(r).forEach((k) => { if (k !== 'ok' && k !== 'error' && k !== 'message' && k !== 'data') extra[k] = r[k]; });
  throw new ApiError(code, (r && r.message) || errorText(code), extra);
}

// ── built-in minimal mock (only when mock/mock.js cannot be loaded) ───────────────────────────────

const MINI_CATEGORIES = [
  { id: 'just-chatting', label: 'Just Chatting', icon: 'comments' },
  { id: 'street-racing', label: 'Street Racing', icon: 'flag-checkered' },
  { id: 'police', label: 'Police & EMS', icon: 'shield-halved' },
  { id: 'crime', label: 'Crime', icon: 'mask' },
  { id: 'business', label: 'Business', icon: 'briefcase' },
  { id: 'music', label: 'Music', icon: 'music' },
  { id: 'events', label: 'Events', icon: 'calendar-days' },
  { id: 'irl', label: 'IRL', icon: 'person-walking' },
  { id: 'gaming', label: 'Arcade', icon: 'gamepad' },
  { id: 'creative', label: 'Creative', icon: 'palette' },
  { id: 'talk-show', label: 'Talk Shows', icon: 'microphone-lines' },
  { id: 'news', label: 'News', icon: 'newspaper' },
];

function miniMock(name) {
  if (name === 'ready') {
    const server = { id: 'srv-local', slug: 'nayzeee-rp', tag: 'NZRP', name: 'NayZeee RP', color: '#08afa2' };
    const wantMe = QUERY.get('me') !== '0';
    const now = new Date().toISOString();
    const me = wantMe ? {
      id: 'acc-me', ref: 'char:DEMO01', handle: 'tlayjones', name: 'Tlay Jones', avatar: 'img/avatar-1.svg', banner: null,
      accent: '#08afa2', verified: true, partner: false, followers: 1284, live: false, stream: null, server, lastLiveAt: null,
      bio: '', socials: {}, panels: [], schedule: [], tags: [], language: 'en', mature: false, pointsName: 'Charge',
      pointsIcon: 'bolt', subBadges: {}, chatSettings: {}, goals: [], stats: { followers: 1284, subs: 37, totalStreams: 42, totalMinutes: 6120 },
      createdAt: now, sparks: 2450, earnings: 860, cashoutable: 600, handleChangedAt: null, notificationsOn: true,
    } : null;
    return {
      resource: RES,
      locale: {},
      brand: { name: 'Pulse', currency: 'Sparks', points: 'Charge', accent: '#08afa2', tagline: 'Live from Los Santos.' },
      config: {
        categories: MINI_CATEGORIES, cameras: {}, mics: {}, scenes: {}, packages: [{ sparks: 100, price: 1000 }, { sparks: 500, price: 4750 }],
        cashoutRate: 7, currencySymbol: '$', keys: { deck: 'F7', chat: 'U' }, languages: ['en'], miniPlayer: true, screens: true, theme: 'dark',
      },
      me,
      isAdmin: true,
      network: { ok: true, server, settings: { categories: MINI_CATEGORIES, subPrices: { 1: 500, 2: 1000, 3: 2500 }, revenueShare: 0.7 } },
      live: null,
      watching: null,
      device: QUERY.get('device') || 'laptop',
      playerName: 'Tlay Jones',
    };
  }
  if (name === 'api') return { ok: false, error: 'network', message: errorText('network') };
  return { ok: true };
}
