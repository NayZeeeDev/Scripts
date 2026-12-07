// Browser-only admin backend (contract §17 / §17.1): realistic replies for every admin action and adminBed op.
import type { UiConfig } from '../lib/types';

const now = () => Math.floor(Date.now() / 1000);
const T0 = now();
const sleep = (ms: number) => new Promise((r) => setTimeout(r, ms));
const ok = <T,>(data?: T, msg?: string) => ({ ok: true, data, msg });
const no = (msg: string, extra: Record<string, unknown> = {}) => ({ ok: false, msg, ...extra });

let theCfg: UiConfig;
let season = { month: 12, day: 6, active: 'christmas' as string | null, available: ['christmas'] as string[] };
let override: string | null = null;

export function setupAdminMock(cfg: UiConfig, s: { month: number; day: number; active?: string | null; available: string[] }) {
  theCfg = cfg;
  season = { month: s.month, day: s.day, active: s.active ?? null, available: s.available };
}

const pic = (i: number) => `https://cdn.discordapp.com/embed/avatars/${i % 6}.png`;

const players = [
  { id: 1, name: 'nayzeee', license: 'license:9f2c41ab07e3d55c1a7e2b9d41f0c3e8a1b2c3d4', stage: 'select', char: null, ping: 18 },
  { id: 4, name: 'Kai_M', license: 'license:1a7e2b9d41f0c3e8a1b2c3d49f2c41ab07e3d55c', stage: 'playing', char: { id: 'KM55R1', name: 'Kai Moreno' }, ping: 42 },
  { id: 7, name: 'mia.laurent', license: 'license:b9d41f0c3e8a1b2c3d49f2c41ab07e3d55c1a7e2', stage: 'playing', char: { id: 'AX77P0', name: 'Mia Laurent' }, ping: 61 },
  { id: 9, name: 'Dre', license: 'license:41f0c3e8a1b2c3d49f2c41ab07e3d55c1a7e2b9d', stage: 'create', char: null, ping: 95 },
  { id: 12, name: 'RheaK', license: 'license:c3e8a1b2c3d49f2c41ab07e3d55c1a7e2b9d41f0', stage: 'playing', char: { id: 'RK31Q8', name: 'Rhea Kapoor' }, ping: 37 },
  { id: 15, name: 'leo_marsh', license: 'license:8a1b2c3d49f2c41ab07e3d55c1a7e2b9d41f0c3e', stage: 'spawning', char: { id: 'LM02T7', name: 'Leo Marsh' }, ping: 128 },
  { id: 18, name: 'Jordan', license: 'license:2c3d49f2c41ab07e3d55c1a7e2b9d41f0c3e8a1b', stage: 'playing', char: { id: 'JK88B4', name: 'Jordan Kane' }, ping: 54 },
  { id: 21, name: 'nina_h', license: 'license:d49f2c41ab07e3d55c1a7e2b9d41f0c3e8a1b2c3', stage: 'start', char: null, ping: 22 },
  { id: 23, name: 'OmarH', license: 'license:9f2c41ab07e3d55c1a7e2b9d41f0c3e8a1b2c3d5', stage: 'playing', char: { id: 'OH19C6', name: 'Omar Haddad' }, ping: 188 },
  { id: 27, name: 'jadek', license: 'license:f2c41ab07e3d55c1a7e2b9d41f0c3e8a1b2c3d49', stage: 'playing', char: { id: 'JK41D2', name: 'Jade Kim' }, ping: 31 },
  { id: 30, name: 'Lena', license: 'license:c41ab07e3d55c1a7e2b9d41f0c3e8a1b2c3d49f2', stage: 'select', char: null, ping: 49 },
  { id: 33, name: 'kaito.s', license: 'license:41ab07e3d55c1a7e2b9d41f0c3e8a1b2c3d49f2c', stage: 'playing', char: { id: 'KS70E1', name: 'Kaito Sato' }, ping: 73 },
];

interface MChar {
  id: string; name: string; firstname: string; lastname: string; owner: string; slot: number; job: { name: string; label: string; grade: number; gradeLabel: string };
  disabled: boolean; online: boolean; onlineId?: number; lastPlayed: number; playtime: number; dob: string; gender: 'm' | 'f'; nationality: string; height: number;
  phone: string; cash: number; bank: number; createdAt: number; renamedAt: number | null; avatar: string | null; prefs: Record<string, unknown>;
  links: { id: number; type: 'squad' | 'couple'; other: { id: string; name: string; online?: boolean; avatar?: string | null } }[];
}
const mk = (id: string, first: string, last: string, owner: string, slot: number, job: [string, string, string], o: Partial<MChar> = {}): MChar => ({
  id, name: `${first} ${last}`, firstname: first, lastname: last, owner, slot,
  job: { name: job[0], label: job[1], grade: 1, gradeLabel: job[2] }, disabled: false, online: false,
  lastPlayed: T0 - 3600 * (slot * 7 + id.charCodeAt(2)), playtime: 3600 * (40 + id.charCodeAt(3)), dob: '1994-03-16', gender: 'm', nationality: 'American', height: 180,
  phone: `555-${(1000 + id.charCodeAt(1) * 37) % 9000}`, cash: 1200 + id.charCodeAt(4) * 40, bank: 24000 + id.charCodeAt(2) * 900, createdAt: T0 - 86400 * 140,
  renamedAt: null, avatar: pic(id.charCodeAt(0)), prefs: { theme: 'supercar', mood: 'moody_dusk', pose: 'crossed', weapon: 'auto' }, links: [], ...o,
});
const chars: MChar[] = [
  mk('NZ4KQ2', 'Marcus', 'Vance', 'license:9f2c41ab07e3d55c1a7e2b9d41f0c3e8a1b2c3d4', 1, ['police', 'LSPD', 'Sergeant'], {
    online: false, cash: 2450, bank: 184300, playtime: 3600 * 212, renamedAt: T0 - 86400 * 44,
    prefs: { theme: 'supercar', mood: 'moody_dusk', pose: 'crossed', couplePose: 'side_by_side', weapon: 'WEAPON_CARBINERIFLE', pet: 'husky', petName: 'Ghost' },
    links: [{ id: 11, type: 'couple', other: { id: 'AX77P0', name: 'Mia Laurent', online: true, avatar: pic(1) } }, { id: 12, type: 'squad', other: { id: 'BQ11Z2', name: 'Dre Walker', online: false, avatar: pic(3) } }],
  }),
  mk('NZ8LM1', 'Sofia', 'Reyes', 'license:9f2c41ab07e3d55c1a7e2b9d41f0c3e8a1b2c3d4', 2, ['realestate', 'Dynasty 8', 'Agent'], { gender: 'f', nationality: 'Mexican' }),
  mk('NZ2TX9', 'Dmitri', 'Volkov', 'license:9f2c41ab07e3d55c1a7e2b9d41f0c3e8a1b2c3d4', 3, ['mechanic', "Benny's", 'Lead Tech'], { nationality: 'Russian', disabled: true }),
  mk('KM55R1', 'Kai', 'Moreno', 'license:1a7e2b9d41f0c3e8a1b2c3d49f2c41ab07e3d55c', 1, ['taxi', 'Downtown Cab Co.', 'Driver'], { online: true, onlineId: 4 }),
  mk('AX77P0', 'Mia', 'Laurent', 'license:b9d41f0c3e8a1b2c3d49f2c41ab07e3d55c1a7e2', 1, ['ambulance', 'Pillbox EMS', 'Paramedic'], { gender: 'f', online: true, onlineId: 7, nationality: 'French' }),
  mk('MK20V5', 'Marcus', 'King', 'license:41f0c3e8a1b2c3d49f2c41ab07e3d55c1a7e2b9d', 2, ['unemployed', 'Unemployed', 'Freelancer'], {}),
  mk('RK31Q8', 'Rhea', 'Kapoor', 'license:c3e8a1b2c3d49f2c41ab07e3d55c1a7e2b9d41f0', 1, ['lawyer', 'Kapoor & Ross', 'Partner'], { gender: 'f', online: true, onlineId: 12, nationality: 'Indian' }),
  mk('MV09L3', 'Maria', 'Vasquez', 'license:8a1b2c3d49f2c41ab07e3d55c1a7e2b9d41f0c3e', 2, ['bahama', 'Bahama Mamas', 'Bartender'], { gender: 'f' }),
  mk('JK88B4', 'Jordan', 'Kane', 'license:2c3d49f2c41ab07e3d55c1a7e2b9d41f0c3e8a1b', 1, ['police', 'BCSO', 'Deputy'], { online: true, onlineId: 18 }),
  mk('LM02T7', 'Leo', 'Marsh', 'license:8a1b2c3d49f2c41ab07e3d55c1a7e2b9d41f0c3e', 1, ['news', 'Weazel News', 'Reporter'], { online: true, onlineId: 15 }),
];

const codes = [
  { code: 'WINTER-2026', slots: 1, uses: 500, used: 212, createdAt: T0 - 86400 * 6 },
  { code: 'VIP', slots: 1, uses: 100, used: 41, createdAt: T0 - 86400 * 40 },
  { code: 'STREAMER-KAI', slots: 2, uses: 1, used: 1, createdAt: T0 - 86400 * 18 },
  { code: '7QH4-M2XK', slots: 1, uses: 25, used: 3, createdAt: T0 - 3600 * 9 },
  { code: 'LAUNCH-WEEK', slots: 3, uses: 1000, used: 1000, createdAt: T0 - 86400 * 210 },
  { code: 'BOOSTER', slots: 1, uses: 10000, used: 1873, createdAt: T0 - 86400 * 95 },
];

const CONFIG_BEDS = ['v_res_d_bed', 'v_res_mbbed', 'v_res_mbbed_mess', 'v_res_mdbed', 'v_res_msonbed', 'v_res_msonbed_s', 'v_res_tre_bed1', 'v_res_tre_bed1_messy', 'v_res_tre_bed2',
  'v_res_tt_bed', 'p_v_res_tt_bed_s', 'v_res_lestersbed', 'p_lestersbed_s', 'p_mbbed_s', 'apa_mp_h_bed_double_08', 'apa_mp_h_bed_double_09', 'apa_mp_h_bed_wide_05',
  'apa_mp_h_bed_with_table_02', 'hei_heist_bed_double_08', 'apa_mp_h_yacht_bed_01', 'apa_mp_h_yacht_bed_02', 'h4_mp_h_yacht_bed_01', 'h4_mp_h_yacht_bed_02',
  'sf_mp_h_yacht_bed_01', 'sf_mp_h_yacht_bed_02', 'sum_mp_h_yacht_bed_01', 'sum_mp_h_yacht_bed_02', 'ex_prop_exec_bed_01', 'gr_prop_bunker_bed_01',
  'gr_prop_gr_campbed_01', 'bkr_prop_biker_campbed_01', 'imp_prop_impexp_campbed_01', 'm25_1_prop_m51_bed_01a', 'm25_1_prop_m51_bed_02a',
  'imp_prop_impexp_sofabed_01a', 'm24_2_prop_m42_bunkerbed_01a', 'm25_1_prop_m51_bunkerbed_01a', 'm23_2_int4_m232_int_sub_bed'];
type Bed = { model: string; label?: string; offset?: { x: number; y: number; z: number } | null; heading?: number | null; source: 'config' | 'custom'; author?: string; updatedAt?: number; inConfig?: boolean };
const beds: Bed[] = [
  { model: 'lux_furn_bed_king_01', label: 'Luxe King (Nolag)', offset: { x: 0.02, y: 0.18, z: 0.71 }, heading: 180, source: 'custom', author: 'nayzeee', updatedAt: T0 - 3600 * 3 },
  { model: 'bzzz_bed_canopy_02', label: 'Canopy bed (bzzz)', offset: { x: -0.35, y: 0.1, z: 0.84 }, heading: 178, source: 'custom', author: 'RheaK', updatedAt: T0 - 86400 * 2 },
  { model: 'k4mb1_bed_loft', label: 'K4MB1 loft bed', offset: null, heading: 90, source: 'custom', author: 'nayzeee', updatedAt: T0 - 86400 * 9 },
  { model: 'apa_mp_h_bed_double_08', label: 'Apartment double', offset: { x: 0, y: 0.12, z: 0.62 }, heading: 180, source: 'custom', author: 'nayzeee', updatedAt: T0 - 86400 * 14, inConfig: true },
  ...CONFIG_BEDS.filter((m) => m !== 'apa_mp_h_bed_double_08').map((m): Bed => ({ model: m, source: 'config', offset: null, heading: null })),
];

const logs = [
  { action: 'saveBed', target: 'lux_furn_bed_king_01', details: { offset: { x: 0.02, y: 0.18, z: 0.71 }, heading: 180, label: 'Luxe King (Nolag)' }, admin: 'nayzeee', ago: 3600 * 3 },
  { action: 'relog', target: '#23 OmarH', details: 'forced relog', admin: 'nayzeee', ago: 3600 * 5 },
  { action: 'createCode', target: '7QH4-M2XK', details: { slots: 1, uses: 25 }, admin: 'RheaK', ago: 3600 * 9 },
  { action: 'rename', target: 'NZ4KQ2', details: { from: 'Marcus Vane', to: 'Marcus Vance' }, admin: 'nayzeee', ago: 86400 + 1200 },
  { action: 'disable', target: 'NZ2TX9', details: 'disabled', admin: 'RheaK', ago: 86400 * 2 },
  { action: 'addSlots', target: 'license:41f0c3e8…', details: '+1 (support ticket #4412)', admin: 'nayzeee', ago: 86400 * 3 },
  { action: 'setSeasonOverride', target: 'halloween', details: 'event night', admin: 'nayzeee', ago: 86400 * 38 },
  { action: 'setSeasonOverride', target: 'auto', details: 'cleared', admin: 'nayzeee', ago: 86400 * 37 },
  { action: 'deleteCode', target: 'BETA-TEST', details: '', admin: 'RheaK', ago: 86400 * 50 },
  { action: 'removeLink', target: '#88', details: 'couple · NZ8LM1 ↔ PL09F2', admin: 'nayzeee', ago: 86400 * 61 },
  { action: 'resetPrefs', target: 'JK88B4', details: '', admin: 'RheaK', ago: 86400 * 64 },
  { action: 'delete', target: 'OLD771', details: 'Test Character', admin: 'nayzeee', ago: 86400 * 80 },
].map((l, i) => ({ id: 400 - i, admin: l.admin, action: l.action, target: l.target, details: l.details, at: T0 - l.ago }));

const seasonPayload = () => {
  const active = override || season.active;
  return { month: season.month, day: season.day, active, available: override ? [...new Set([...season.available, override])] : season.available };
};
const seasonData = () => ({
  now: seasonPayload(), override,
  themes: theCfg.themes.filter((x) => typeof x.holiday === 'number').map((x) => ({ id: x.id, label: x.label, month: x.holiday as number })),
});

const slotInfo = (target: string, extra = 1) => ({
  owner: target.startsWith('license:') ? target : 'license:9f2c41ab07e3d55c1a7e2b9d41f0c3e8a1b2c3d4', online: !target.startsWith('license:'), name: target.startsWith('license:') ? undefined : 'nayzeee',
  base: 3, source: 'discord', extra, total: 3 + extra, max: 8, sources: { ace: 2, license: null, discord: 3, codes: 1 },
});
const slotStore: Record<string, number> = {};

const nameOk = (s: string) => /^[A-Za-z][A-Za-z\s'-]{1,15}$/.test(s);

const archive = [
  { id: 3, charId: 'NZ7RQ1', originalId: 'NZ7RQ1', owner: 'license:9b2c41e07a3d', name: 'Tyler Brooks', slot: 3, job: 'Mechanic', deletedBy: 'player', deletedAt: now() - 3600 * 5, purgeAt: now() - 3600 * 5 + 7 * 86400 },
  { id: 2, charId: 'NZ1PL0', originalId: 'NZ1PL0', owner: 'license:41f0c3e8b7aa', name: 'Mia Lopez', slot: 2, job: 'Paramedic', deletedBy: 'license:a11ce0ffee42', deletedAt: now() - 86400 * 4, purgeAt: now() - 86400 * 4 + 7 * 86400 },
  { id: 1, charId: 'NZ0KX9', originalId: 'NZ0KX9', owner: 'license:41f0c3e8b7aa', name: 'Old Test', slot: 4, deletedBy: 'player', deletedAt: now() - 86400 * 6.5, purgeAt: now() - 86400 * 6.5 + 7 * 86400 },
];

export async function adminMock(action: string, d: Record<string, any>): Promise<unknown> {
  await sleep(action === 'search' ? 180 : action === 'doctor' ? 500 : 90);
  switch (action) {
    case 'perms': return ok({ tabs: { dashboard: true, players: true, characters: true, slots: true, codes: true, beds: true, seasons: true, tools: true } });
    case 'overview':
      return ok({ online: 87, inLobby: 9, playing: 74, stages: { playing: 74, select: 6, start: 4, create: 2, spawning: 1 }, characters: 1284, links: 213,
        codes: codes.filter((c) => c.used < c.uses).length, beds: beds.filter((b) => b.source === 'custom').length, season: seasonPayload(), override });
    case 'players': return ok(players);
    case 'relog': {
      const p = players.find((x) => x.id === d.id);
      if (!p) return no('Player not found');
      p.stage = 'select'; p.char = null;
      return ok(undefined, `${p.name} was sent back to character select`);
    }
    case 'search': {
      const q = String(d.query || '').toLowerCase().trim();
      if (q.length < 2) return no('Type at least 2 characters');
      return ok(chars.filter((c) => c.name.toLowerCase().includes(q) || c.id.toLowerCase().includes(q) || c.owner.includes(q) || String(c.onlineId) === q)
        .map((c) => ({ id: c.id, name: c.name, owner: c.owner, slot: c.slot, job: c.job.label, disabled: c.disabled, online: c.online, onlineId: c.onlineId, lastPlayed: c.lastPlayed, playtime: c.playtime, avatar: c.avatar })));
    }
    case 'character': {
      const c = chars.find((x) => x.id === d.id);
      return c ? ok({ ...c, renameAvailableAt: c.renamedAt ? c.renamedAt + 86400 * 30 : null }) : no('Character not found');
    }
    case 'rename': {
      const c = chars.find((x) => x.id === d.id);
      if (!c) return no('Character not found');
      const errors: Record<string, string> = {};
      if (!nameOk(d.firstname)) errors.firstname = 'Invalid name';
      if (!nameOk(d.lastname)) errors.lastname = 'Invalid name';
      if (Object.keys(errors).length) return no('Check the highlighted fields', { errors });
      Object.assign(c, { firstname: d.firstname, lastname: d.lastname, name: `${d.firstname} ${d.lastname}`, renamedAt: now() });
      return ok({ id: c.id, name: c.name }, `Renamed to ${c.name}`);
    }
    case 'delete': {
      const i = chars.findIndex((x) => x.id === d.id);
      if (i < 0) return no('Character not found');
      if (chars[i].online) return no('That character is being played — force a relog first');
      chars.splice(i, 1);
      return ok(undefined, 'Character deleted');
    }
    case 'archive': {
      const q = String(d.query || '').toLowerCase();
      return ok({ enabled: true, days: 7, rows: archive.filter((r) => !q || r.name.toLowerCase().includes(q) || r.owner.includes(q)) });
    }
    case 'restore': { const i = archive.findIndex((r) => r.id === d.id); const r = archive[i]; if (i >= 0) archive.splice(i, 1); return ok(r, `${r?.name} restored to slot ${r?.slot ?? 1}`); }
    case 'purge': { const i = archive.findIndex((r) => r.id === d.id); if (i >= 0) archive.splice(i, 1); return ok(undefined, 'Done'); }
    case 'disable': {
      const c = chars.find((x) => x.id === d.id);
      if (!c) return no('Character not found');
      c.disabled = !!d.value;
      return ok({ id: c.id, disabled: c.disabled }, c.disabled ? 'Character disabled' : 'Character enabled');
    }
    case 'resetPrefs': {
      const c = chars.find((x) => x.id === d.id);
      if (!c) return no('Character not found');
      c.prefs = {};
      return ok(undefined, 'Lobby preferences reset');
    }
    case 'removeLink': {
      for (const c of chars) c.links = c.links.filter((l) => l.id !== d.linkId);
      return ok({ sender: 'NZ4KQ2', target: 'AX77P0', type: 'squad', status: 'removed' }, 'Link removed');
    }
    case 'slots': {
      const t = String(d.target || '').trim();
      if (!t) return no('Enter a server id or license');
      if (!/^\d+$/.test(t) && !t.startsWith('license:')) return no('No player with that id / license');
      return ok(slotInfo(t, slotStore[t] ?? 1));
    }
    case 'setSlots': slotStore[d.target] = Math.max(0, Number(d.extra) || 0); return ok(slotInfo(d.target, slotStore[d.target]), 'Extra slots set');
    case 'addSlots': slotStore[d.target] = (slotStore[d.target] ?? 1) + (Number(d.amount) || 1); return ok(slotInfo(d.target, slotStore[d.target]), `+${d.amount} slot(s)`);
    case 'codes': return ok(codes);
    case 'createCode': {
      const code = String(d.code || '').toUpperCase() || Array.from({ length: 8 }, (_, i) => (i === 4 ? '-' : 'ABCDEFGHJKMNPQRSTUVWXYZ23456789'[Math.floor(Math.random() * 31)])).join('');
      if (codes.some((c) => c.code === code)) return no('That code already exists');
      codes.unshift({ code, slots: d.slots, uses: d.uses, used: 0, createdAt: now() });
      return ok({ code, slots: d.slots, uses: d.uses });
    }
    case 'deleteCode': { const i = codes.findIndex((c) => c.code === d.code); if (i >= 0) codes.splice(i, 1); return ok(undefined, 'Code deleted'); }
    case 'beds': return ok(beds);
    case 'saveBed': {
      const model = String(d.model || '').toLowerCase();
      if (!/^[a-z0-9_]{1,64}$/.test(model)) return no('Invalid model name');
      const b = beds.find((x) => x.model === model);
      const row: Bed = { model, label: d.label, offset: d.offset ?? null, heading: d.heading ?? null, source: 'custom', author: 'nayzeee', updatedAt: now(), inConfig: !!b && (b.source === 'config' || !!b.inConfig) };
      if (b) Object.assign(b, row); else beds.unshift(row);
      return ok({ model, label: d.label, offset: row.offset, heading: row.heading }, 'Bed saved');
    }
    case 'deleteBed': {
      const i = beds.findIndex((x) => x.model === d.model);
      if (i < 0) return no('Bed not found');
      if (beds[i].inConfig) beds[i] = { model: beds[i].model, source: 'config', offset: null, heading: null };
      else beds.splice(i, 1);
      return ok(undefined, 'Bed removed');
    }
    case 'season': return ok(seasonData());
    case 'setSeasonOverride': override = d.theme || null; return ok(seasonData());
    case 'doctor':
      return ok([
        { level: 'ok', text: 'oxmysql 2.11.2 connected · 7 tables present' },
        { level: 'ok', text: 'Framework: qbx_core 1.21.0 detected' },
        { level: 'ok', text: 'illenium-appearance started (skin export ok)' },
        { level: 'ok', text: 'ox_lib 3.30.0 · lib.callback available' },
        { level: 'warn', text: 'ServerConfig.DiscordToken convar is empty — Discord roles and avatars fall back to defaults' },
        { level: 'ok', text: 'Config.UI.accent "teal" found in accents' },
        { level: 'warn', text: 'Config.WakeUp.bedProps: 2 custom beds have no label' },
        { level: 'error', text: 'Config.Housing.enter["qs-housing"]: resource qs-housing is not started' },
        { level: 'ok', text: '21 lobby themes · 12 holidays · season Dec active (christmas)' },
        { level: 'ok', text: 'NUI build web/dist present (2.0.0)' },
      ]);
    case 'logs': return ok(logs.slice(0, d.limit || 50));
  }
  return no(`Unknown action ${action}`);
}

// ── bed editor ───────────────────────────────────────────────────────────────
let cur: { model: string; offset: { x: number; y: number; z: number }; heading: number } | null = null;
export async function bedMock(d: Record<string, any>): Promise<unknown> {
  await sleep(d.op === 'start' ? 600 : 20);
  const auto = { offset: { x: 0, y: 0.06, z: 0.62 }, heading: 180 };
  switch (d.op) {
    case 'start': {
      if (!/^[a-z0-9_]{1,64}$/i.test(d.model || '') || /^bad/.test(d.model)) return { ok: false, msg: `Unknown model "${d.model}"` };
      cur = { model: d.model, offset: d.offset || auto.offset, heading: d.heading ?? auto.heading };
      return { ok: true, model: d.model, hash: 1863437018, auto, offset: cur.offset, heading: cur.heading, dims: { x: 1.86, y: 2.24, z: 0.58 }, cam: { yaw: 35, pitch: 28, zoom: 3.4 }, getUp: 'blink' };
    }
    case 'set': if (cur) { cur.offset = d.offset; cur.heading = d.heading; } return { ok: true, offset: d.offset, heading: d.heading };
    case 'orbit': return { ok: true, yaw: d.yaw, pitch: Math.max(-10, Math.min(80, d.pitch)), zoom: Math.max(1.5, Math.min(8, d.zoom)) };
    case 'preview': return { ok: true, what: d.what, getUp: 'blink' };
    case 'auto': if (cur) Object.assign(cur, auto); return { ok: true, auto, offset: auto.offset, heading: auto.heading };
    case 'nearest': return { ok: true, model: 'apa_mp_h_bed_double_08', hash: -1180372946, label: 'Apartment double', source: 'custom', offset: { x: 0, y: 0.12, z: 0.62 }, heading: 180, distance: 1.7, current: null };
    case 'stop': cur = null; return { ok: true };
  }
  return { ok: false, msg: 'Unknown op' };
}
