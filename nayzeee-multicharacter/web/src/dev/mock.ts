// Browser-only mock bridge (loaded with a dynamic import when GetParentResourceName is undefined).
import { emit } from '../lib/nui';
import { useStore } from '../lib/store';
import type { CharacterNui, LobbyPayload, Plate, Settings, SquadNui, UiConfig } from '../lib/types';
import { adminMock, bedMock, setupAdminMock } from './adminMock';
import { forceHover } from '../components/Ornament';
import { useAdminUi } from '../screens/admin/state';
import type { AdminTab } from '../screens/admin/state';

const NAT = ['Afghan', 'Albanian', 'Algerian', 'American', 'Argentine', 'Australian', 'Austrian', 'Belgian', 'Brazilian', 'British', 'Canadian', 'Chilean', 'Chinese', 'Colombian', 'Croatian', 'Cuban', 'Czech', 'Danish', 'Dutch', 'Egyptian', 'Filipino', 'Finnish', 'French', 'German', 'Greek', 'Haitian', 'Indian', 'Irish', 'Israeli', 'Italian', 'Jamaican', 'Japanese', 'Korean', 'Lebanese', 'Mexican', 'Moroccan', 'Nigerian', 'Norwegian', 'Polish', 'Portuguese', 'Puerto Rican', 'Romanian', 'Russian', 'Scottish', 'Serbian', 'South African', 'Spanish', 'Swedish', 'Swiss', 'Thai', 'Turkish', 'Ukrainian', 'Venezuelan', 'Vietnamese', 'Welsh'];

const settings: Settings = {
  scale: 1, muted: false, uiVolume: 0.6, ambientVolume: 0.35, sway: true, dof: true, plates: true, perf: false, bars: true, overlay: true,
  accentMode: 'server', accentPreset: '', accentHex: '', personalOverHoliday: false, holidaySkin: true,
};
{
  // ?accent=<preset>|#hex previews a personal colour, ?keep=1 keeps it over holidays, ?skin=0 turns holiday styles off
  const q = new URLSearchParams(location.search);
  const a = q.get('accent');
  if (a) Object.assign(settings, a.startsWith('#') ? { accentMode: 'custom', accentHex: a } : { accentMode: 'preset', accentPreset: a });
  if (q.has('keep')) settings.personalOverHoliday = true;
  if (q.get('skin') === '0') settings.holidaySkin = false;
  if (q.has('perf')) settings.perf = true;
}

// Discord-style profile pictures as inline SVG (the preview may be offline). One is animated like a GIF,
// one points at the Discord CDN so the initials fallback shows when that fails.
function avatarSvg(c1: string, c2: string, skin: string, hair: string, animated = false) {
  const anim = animated ? `<animateTransform attributeName='gradientTransform' type='rotate' from='0 .5 .5' to='360 .5 .5' dur='4s' repeatCount='indefinite'/>` : '';
  const svg = `<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 64 64'><defs><linearGradient id='g' x1='0' y1='0' x2='1' y2='1'>${anim}<stop offset='0' stop-color='${c1}'/><stop offset='1' stop-color='${c2}'/></linearGradient></defs><rect width='64' height='64' fill='url(#g)'/><path d='M10 64c2-13 11-19 22-19s20 6 22 19z' fill='${hair}' opacity='.9'/><circle cx='32' cy='28' r='12' fill='${skin}'/><path d='M19 27c0-10 6-15 13-15s14 5 13 14c-3-5-8-7-13-7s-10 3-13 8z' fill='${hair}'/></svg>`;
  return `data:image/svg+xml,${encodeURIComponent(svg)}`;
}
const AV = {
  me: avatarSvg('#ff9a4d', '#7b2ff7', '#e8b894', '#1d1410', true),
  mia: avatarSvg('#ff7aa8', '#5b2a86', '#f1c7a4', '#6b3a1f'),
  dre: 'https://cdn.discordapp.com/embed/avatars/3.png',
  kai: avatarSvg('#3fe0ff', '#1f5fc4', '#c68e62', '#14100c'),
  lena: avatarSvg('#7ee8a2', '#0f6b3a', '#f3d2b5', '#d9a55a'),
  rhea: avatarSvg('#f3d58a', '#9c7a2e', '#a8724b', '#0e0a08'),
};

const cfg: UiConfig = {
  version: '2.0.0',
  locale: { ui: {} },
  lang: new URLSearchParams(location.search).get('lang') || 'en',
  ui: {
    serverName: 'NAYZEEE', tagline: 'Roleplay', logo: '', accent: ['#0fd4c4', '#08afa2', '#067d74'], accentKey: 'teal',
    accents: { teal: ['#0fd4c4', '#08afa2', '#067d74'], gold: ['#f3d58a', '#d8b35a', '#9c7a2e'], orange: ['#ff8a4c', '#f2622e', '#b8401a'], violet: ['#b79bff', '#8b6cf6', '#5d40c4'], red: ['#ff6b6f', '#e5484d', '#b8262b'] },
    socials: [{ icon: 'discord', label: 'Discord', url: 'https://discord.gg/your-server' }, { icon: 'website', label: 'Website', url: 'https://your-server.com' }, { icon: 'store', label: 'Store', url: 'https://your-store.tebex.io' }],
    keys: { deploy: 'Enter', switch: 'Q / E', camera: 'Tab', customize: 'C', back: 'Esc' },
    scale: 1, currency: { locale: 'en-US', code: 'USD' }, dateFormat: 'MM/DD/YYYY', showOnline: true, nameplates: true,
    holidaySkin: true,
    personalColors: {
      enabled: true, custom: true,
      presets: {
        teal: ['#0fd4c4', '#08afa2', '#067d74'], gold: ['#f3d58a', '#d8b35a', '#9c7a2e'], orange: ['#ff8a4c', '#f2622e', '#b8401a'],
        red: ['#ff6b6f', '#e5484d', '#b8262b'], pink: ['#ff9cc6', '#ff5fa2', '#c2357a'], violet: ['#b79bff', '#8b6cf6', '#5d40c4'],
        blue: ['#7fb2ff', '#3d8bff', '#1f5fc4'], green: ['#7ee8a2', '#3ddc84', '#1f9e57'], ice: ['#e6f4ff', '#b9dcff', '#7aa9d6'],
      },
    },
    discordAvatars: { enabled: true, animated: true, size: 128 },
  },
  start: { enabled: true, prompt: 'Press ENTER to continue', subtitle: 'Connected as %s', orbit: true, music: '' },
  themes: [
    { id: 'supercar', showcase: true, mood: 'moody_dusk', label: 'Supercar · City Dusk', icon: 'car', category: 'luxury', description: 'Leaning on an exotic downtown as the city lights come on.', palette: ['#ff9a4d', '#5b2a86', '#0b0d1a'], ambience: { preset: 'city' } },
    { id: 'penthouse', mood: 'golden_hour', label: 'Penthouse · Skyline', icon: 'building', category: 'luxury', description: 'A high-rise rooftop over the Vinewood skyline.', palette: ['#f5c56b', '#c2593a', '#14101c'], ambience: { preset: 'rooftop' } },
    { id: 'studio', mood: 'midnight_neon', label: 'Velvet Studio', icon: 'sparkles', category: 'fashion', description: 'Pink and violet neon — made for outfits, hair and detail.', palette: ['#ff5fa2', '#7b5cff', '#120a1a'], moods: ['midnight_neon', 'clean_studio', 'moody_dusk'], ambience: { preset: 'club' } },
    { id: 'boutique', mood: 'golden_hour', label: 'Vinewood Boutique', icon: 'shopping-bag', category: 'fashion', description: 'Outside the flagship stores on Portola Drive.', palette: ['#e8d3b0', '#8a6f4e', '#151210'], ambience: { preset: 'street' } },
    { id: 'beach', mood: 'golden_hour', label: 'Del Perro Sunset', icon: 'sun', category: 'lifestyle', description: 'End of the pier, the Pacific burning orange behind you.', palette: ['#ffb36b', '#e0576b', '#1a1430'], ambience: { preset: 'ocean' } },
    { id: 'jet', mood: 'clean_studio', label: 'Private Jet · LSIA', icon: 'plane', category: 'luxury', description: 'Wheels up from the executive apron at LSIA.', palette: ['#d9e2ec', '#5a7184', '#0c1117'], ambience: { preset: 'airport' } },
    { id: 'helipad', mood: 'moody_dusk', label: 'Tactical Helipad', icon: 'helicopter', category: 'tactical', description: 'Rotors idle, crew ready — La Puerta heliport.', palette: ['#8fb37a', '#3d4a35', '#0c0f0b'], ambience: { preset: 'helipad' } },
    { id: 'garage', showcase: true, mood: 'midnight_neon', label: 'Street Tuner Garage', icon: 'wrench', category: 'lifestyle', description: 'Underground glow, a fresh build and the engine ticking.', palette: ['#3fe0ff', '#ff3d6e', '#090b12'], ambience: { preset: 'garage' } },
    { id: 'skydive', mood: 'golden_hour', inFlight: true, pets: false, label: 'Infil · Skydive', icon: 'wind', category: 'tactical', description: 'Riding the door of an infil chopper over Los Santos. Jump when ready.', palette: ['#a9c3d9', '#2f4a63', '#070b10'], moods: ['golden_hour', 'moody_dusk', 'clean_studio'], ambience: { preset: 'skydive' } },
    // config/holidays.lua (one per month)
    { id: 'newyear', holiday: 1, decor: 'fireworks', mood: 'midnight_neon', label: "New Year's Countdown", icon: 'party-popper', category: 'holiday', description: 'Midnight at the observatory, champagne up, the whole city lighting the sky.', palette: ['#ffd86b', '#7b5cff', '#07081a'], ambience: { preset: 'rooftop' } },
    { id: 'valentine', holiday: 2, decor: 'hearts', mood: 'midnight_neon', moods: ['midnight_neon', 'golden_hour', 'moody_dusk'], label: "Valentine's on the Pier", icon: 'heart', category: 'holiday', description: 'Candlelight at the end of Del Perro Pier, the ocean dark behind you.', palette: ['#ff7aa8', '#c2185b', '#1a0710'], ambience: { preset: 'ocean' } },
    { id: 'stpatricks', holiday: 3, decor: 'clover', mood: 'moody_dusk', label: "St. Patrick's at the Yellow Jack", icon: 'clover', category: 'holiday', description: 'Green neon, cold ones and a long night outside the Yellow Jack Inn.', palette: ['#3ddc84', '#0f6b3a', '#06120b'], ambience: { preset: 'street' } },
    { id: 'spring', holiday: 4, decor: 'petals', mood: 'golden_hour', moods: ['golden_hour', 'clean_studio', 'moody_dusk'], label: 'Spring Bloom · Mirror Park', icon: 'flower', category: 'holiday', description: 'Golden-hour picnic by the Mirror Park lake, blossoms drifting past.', palette: ['#ffd1e8', '#9ad7a0', '#18221a'], ambience: { preset: 'city' } },
    { id: 'fiesta', holiday: 5, decor: 'confetti', mood: 'midnight_neon', moods: ['midnight_neon', 'golden_hour', 'moody_dusk'], label: 'Fiesta on the Pleasure Pier', icon: 'party-popper', category: 'holiday', description: 'Ferris wheel lights, music and confetti on Del Perro Pier.', palette: ['#ff6b3d', '#ffd23f', '#13a89e'], ambience: { preset: 'club' } },
    { id: 'pride', holiday: 6, decor: 'rainbow', mood: 'golden_hour', label: 'Summer Pride · Vespucci', icon: 'rainbow', category: 'holiday', description: 'Sunset on Vespucci Beach under a full rainbow of light.', palette: ['#ff5f5f', '#ffd23f', '#5b8cff'], ambience: { preset: 'ocean' } },
    { id: 'july4', holiday: 7, decor: 'fireworks', mood: 'midnight_neon', moods: ['midnight_neon', 'moody_dusk', 'golden_hour'], label: 'Fourth of July · Fireworks', icon: 'flag', category: 'holiday', description: 'Red, white and blue bursting over the Pacific from Vespucci Beach.', palette: ['#ff4d5e', '#f4f6fb', '#2b59ff'], ambience: { preset: 'ocean' } },
    { id: 'bonfire', holiday: 8, decor: 'embers', mood: 'moody_dusk', moods: ['moody_dusk', 'midnight_neon', 'golden_hour'], label: 'Summer Nights · Bonfire', icon: 'flame', category: 'holiday', description: 'A crackling beach fire on the Paleto shore, embers drifting into the dark.', palette: ['#ff9f43', '#c0392b', '#0d0a08'], ambience: { preset: 'ocean' } },
    { id: 'harvest', holiday: 9, decor: 'harvest', mood: 'golden_hour', label: 'Harvest Moon · Grapeseed', icon: 'wheat', category: 'holiday', description: 'Hay bales, pumpkins and a huge orange moon over the Grapeseed fields.', palette: ['#e8a33d', '#8a5a2b', '#140d07'], ambience: { preset: 'rooftop' } },
    { id: 'halloween', holiday: 10, decor: 'bats', mood: 'moody_dusk', moods: ['moody_dusk', 'midnight_neon'], label: 'Halloween · Hill Valley', icon: 'ghost', category: 'holiday', description: 'Jack-o-lanterns and fog between the graves of Hill Valley Church.', palette: ['#ff7a1a', '#7b2ff7', '#0a0710'], ambience: { preset: 'rooftop' } },
    { id: 'thanksgiving', holiday: 11, holidayFrom: '11-20', holidayTo: '11-30', decor: 'leaves', mood: 'golden_hour', moods: ['golden_hour', 'moody_dusk'], label: 'Thanksgiving · Forest Cabin', icon: 'utensils', category: 'holiday', description: 'Golden leaves, a fire going and supper at the cabin in Paleto Forest.', palette: ['#d9822b', '#7a3e1c', '#140b06'], ambience: { preset: 'rooftop' } },
    { id: 'christmas', holiday: 12, decor: 'snow', mood: 'moody_dusk', moods: ['moody_dusk', 'golden_hour', 'midnight_neon'], label: 'Christmas · Legion Square', icon: 'tree-pine', category: 'holiday', description: 'Fresh snow, the giant tree lit up and the city all in red and green.', palette: ['#e53935', '#2e7d32', '#f1f5f9'], ambience: { preset: 'city' } },
  ],
  moods: [
    { id: 'golden_hour', label: 'Golden Hour', icon: 'sunset', swatch: ['#ffb36b', '#e0576b'] },
    { id: 'midnight_neon', label: 'Midnight Neon', icon: 'moon', swatch: ['#ff5fa2', '#7b5cff'] },
    { id: 'clean_studio', label: 'Clean Studio', icon: 'aperture', swatch: ['#ffffff', '#9aa6b2'] },
    { id: 'moody_dusk', label: 'Moody Dusk', icon: 'cloud-moon', swatch: ['#5b6b8c', '#1d2233'] },
  ],
  poses: [
    { id: 'relaxed', label: 'Relaxed', icon: 'user', category: 'lifestyle' },
    { id: 'crossed', label: 'Arms Crossed', icon: 'shield', category: 'lifestyle' },
    { id: 'model', label: 'Model Pose', icon: 'sparkles', category: 'fashion' },
    { id: 'model2', label: 'Editorial', icon: 'camera', category: 'fashion' },
    { id: 'lean_car', label: 'Lean on Car', icon: 'car', category: 'luxury' },
    { id: 'lean_rail', label: 'Lean on Rail', icon: 'waves', category: 'lifestyle' },
    { id: 'phone', label: 'Checking Phone', icon: 'smartphone', category: 'lifestyle', prop: true, weapon: false },
    { id: 'coffee', label: 'Iced Coffee', icon: 'coffee', category: 'lifestyle', prop: true, weapon: false },
    { id: 'shopping', label: 'Shopping Bags', icon: 'shopping-bag', category: 'luxury', prop: true, weapon: false },
    { id: 'smoke', label: 'Smoking', icon: 'flame', category: 'lifestyle', weapon: false },
    { id: 'tactical', label: 'Tactical Stance', icon: 'crosshair', category: 'tactical' },
    { id: 'guard', label: 'On Guard', icon: 'shield-check', category: 'tactical' },
    { id: 'flex', label: 'Flex', icon: 'dumbbell', category: 'lifestyle', weapon: false },
    { id: 'sit', label: 'Sit Down', icon: 'armchair', category: 'lifestyle', weapon: false },
    { id: 'toast', label: 'Champagne Toast', icon: 'wine', category: 'holiday', prop: true, weapon: false },
    { id: 'warm_hands', label: 'Warming Hands', icon: 'flame', category: 'holiday', weapon: false },
    { id: 'cheer', label: 'Celebrate', icon: 'party-popper', category: 'holiday', weapon: false },
    { id: 'watch', label: 'Watch the Sky', icon: 'binoculars', category: 'holiday', weapon: false },
    { id: 'photo', label: 'Taking Photos', icon: 'camera', category: 'holiday', weapon: false },
    { id: 'beer', label: 'Cold One', icon: 'beer', category: 'holiday', prop: true, weapon: false },
    { id: 'rose', label: 'Holding a Rose', icon: 'flower', category: 'holiday', prop: true, weapon: false },
  ],
  couplePoses: [
    { id: 'embrace', label: 'Embrace', icon: 'heart' }, { id: 'kiss', label: 'Kiss', icon: 'heart-handshake' },
    { id: 'side_by_side', label: 'Side by Side', icon: 'users' }, { id: 'back_to_back', label: 'Back to Back', icon: 'repeat' },
    { id: 'lean_together', label: 'Lean Together', icon: 'car' }, { id: 'forehead', label: 'Forehead Lean', icon: 'smile' },
  ],
  pets: [
    { id: 'husky', label: 'Husky', icon: 'dog', kind: 'dog' }, { id: 'shepherd', label: 'Shepherd', icon: 'dog', kind: 'dog' },
    { id: 'rottweiler', label: 'Rottweiler', icon: 'dog', kind: 'dog' }, { id: 'retriever', label: 'Retriever', icon: 'dog', kind: 'dog' },
    { id: 'pug', label: 'Pug', icon: 'dog', kind: 'smalldog' }, { id: 'poodle', label: 'Poodle', icon: 'dog', kind: 'smalldog' },
    { id: 'westy', label: 'Westie', icon: 'dog', kind: 'smalldog' }, { id: 'cat', label: 'Cat', icon: 'cat', kind: 'cat' },
  ],
  petOptions: { enabled: true, names: true },
  weapon: { mode: 'inventory', allowNone: true, allowAuto: true, enabled: true },
  registration: {
    nameMin: 2, nameMax: 16, minAge: 18, maxAge: 90,
    height: { enabled: true, min: 150, max: 210, default: 175 },
    nationality: { enabled: true, required: true, default: 'American' },
    backstory: { enabled: false, required: false, min: 20, max: 600 },
    genders: ['m', 'f'],
    blacklist: ['admin', 'staff', 'moderator', 'owner', 'developer', 'police', 'test'],
  },
  nationalities: NAT,
  cameraModes: ['squad', 'duo', 'body', 'face'],
  squad: { enabled: true, maxLinks: 3, searchMin: 3, couples: true },
  audio: { ambience: true, uiSounds: true, volume: { ui: 0.6, ambience: 0.35 } },
  settings,
  scenePick: true,
  typeToConfirm: true,
  seasonal: { enabled: true, overlay: true, showLocked: true },
  rename: { enabled: true, cooldownDays: 30, cost: 5000, account: 'bank' },
  archive: { enabled: true, days: 7 },
  card: { enabled: true, money: true, location: true, phone: true },
  birthday: { enabled: true, banner: true },
  outfits: { enabled: true },
  vehicles: { enabled: true, default: 'first' },
  photo: { enabled: true, discord: true, gallery: 8 },
  together: { enabled: true, joinInCity: true },
};

// Pretend season: ?month=1-12 (default December → Christmas in season, everything else locked)
const Q = new URLSearchParams(location.search);
const MONTH = Math.min(12, Math.max(1, Number(Q.get('month')) || 12));
const ACTIVE = cfg.themes.find((x) => x.holiday === MONTH)?.id;
// ?unlock = every holiday pickable (art preview)
const season = { month: MONTH, day: 7, active: ACTIVE, available: Q.has('unlock') ? cfg.themes.filter((x) => x.holiday).map((x) => x.id) : ACTIVE ? [ACTIVE] : [] };

const now = Math.floor(Date.now() / 1000);
const chars: CharacterNui[] = [
  {
    id: 'NZ4KQ2', slot: 1, firstname: 'Marcus', lastname: 'Vance', name: 'Marcus Vance', dob: '1994-03-16', age: 32, gender: 'm', nationality: 'American', height: 184,
    job: { name: 'police', label: 'LSPD', grade: 3, gradeLabel: 'Sergeant' }, cash: 2450, bank: 184300, lastPlayed: now - 3600 * 5, playtime: 3600 * 212, favorite: true,
    prefs: { theme: 'supercar', mood: 'moody_dusk', pose: 'crossed', couplePose: 'side_by_side', weapon: 'auto', pet: 'husky', petName: 'Ghost' },
    weapons: [{ name: 'WEAPON_CARBINERIFLE', label: 'Carbine Rifle', class: 'rifle' }, { name: 'WEAPON_COMBATPISTOL', label: 'Combat Pistol', class: 'pistol' }, { name: 'WEAPON_NIGHTSTICK', label: 'Nightstick', class: 'melee' }],
    pets: ['husky', 'shepherd', 'pug', 'cat'], avatar: AV.me,
    birthday: Q.has('bday'),   // ?bday = Marcus's birthday is today
    vehicles: [{ plate: 'NZ 4K Q2', label: 'Pegassi Zentorno', model: 'zentorno', ok: true }, { plate: 'LSPD 214', label: 'Police Cruiser', model: 'police3', ok: true }, { plate: 'HAUL 01', label: 'Phantom', model: 'phantom', ok: false }],
    outfits: [{ id: 'po:11', label: 'Patrol Uniform' }, { id: 'po:12', label: 'Off Duty' }, { id: 'po:15', label: 'Gala Night' }, { id: 'po:19', label: 'Gym' }],
    phone: '555-0142', createdAt: now - 86400 * 240, location: 'Vespucci Blvd, Mission Row',
    backstory: 'Grew up in Strawberry, enlisted at 19, came home and pinned on an LSPD badge. Eleven years in, he still takes the night shift nobody wants.',
  },
  {
    id: 'NZ8LM1', slot: 2, firstname: 'Sofia', lastname: 'Reyes', name: 'Sofia Reyes', dob: '1999-11-02', age: 27, gender: 'f', nationality: 'Mexican',
    job: { name: 'realestate', label: 'Dynasty 8', grade: 1, gradeLabel: 'Agent' }, cash: 830, bank: 46250, lastPlayed: now - 86400 * 3, playtime: 3600 * 64,
    prefs: { theme: 'penthouse', mood: 'golden_hour', pose: 'phone', weapon: 'none' }, weapons: [], pets: ['poodle', 'cat'], avatar: AV.me,
    renameAvailableAt: now + 86400 * 12 - 600,
    phone: '555-0199', createdAt: now - 86400 * 90, location: 'Eclipse Blvd, Rockford Hills',
  },
  {
    id: 'NZ2TX9', slot: 3, firstname: 'Dmitri', lastname: 'Volkov', name: 'Dmitri Volkov', dob: '1988-07-21', age: 38, gender: 'm', nationality: 'Russian',
    job: { name: 'mechanic', label: 'Benny\'s', grade: 2, gradeLabel: 'Lead Tech' }, cash: 12900, bank: 2310000, lastPlayed: now - 86400 * 21, playtime: 3600 * 401,
    prefs: { theme: 'garage', mood: 'midnight_neon', pose: 'lean_car', weapon: 'WEAPON_BAT' }, weapons: [{ name: 'WEAPON_BAT', label: 'Baseball Bat', class: 'melee' }, { name: 'WEAPON_PUMPSHOTGUN', label: 'Pump Shotgun', class: 'shotgun' }], pets: ['rottweiler'], avatar: AV.me,
  },
];

/** fake photo: a scene-ish gradient rendered to a jpeg data URI */
export function fakePhoto(hue = 190): string {
  const c = document.createElement('canvas'); c.width = 1280; c.height = 720;
  const g = c.getContext('2d')!;
  const bg = g.createLinearGradient(0, 0, 0, 720); bg.addColorStop(0, `hsl(${hue} 45% 22%)`); bg.addColorStop(1, '#0b0d10');
  g.fillStyle = bg; g.fillRect(0, 0, 1280, 720);
  const sun = g.createRadialGradient(900, 260, 10, 900, 260, 420); sun.addColorStop(0, `hsla(${hue + 160} 90% 65% / .7)`); sun.addColorStop(1, 'transparent');
  g.fillStyle = sun; g.fillRect(0, 0, 1280, 720);
  g.fillStyle = '#06080a'; for (let i = 0; i < 18; i++) g.fillRect(i * 74, 470 - (i * 37 % 180), 60, 300);
  g.fillStyle = '#111'; g.beginPath(); g.ellipse(640, 560, 46, 120, 0, 0, Math.PI * 2); g.fill();
  return c.toDataURL('image/jpeg', 0.85);
}
const mockGallery: { img: string; at?: number; name?: string }[] = [];

let squad: SquadNui = {
  links: [
    { id: 11, type: 'couple', slot: 2, visible: true, other: { id: 'AX77P0', name: 'Mia Laurent', job: { label: 'Pillbox EMS' }, online: false, lobby: true, avatar: AV.mia } },
    { id: 12, type: 'squad', slot: 3, visible: true, other: { id: 'BQ11Z2', name: 'Dre Walker', job: { label: 'Unemployed' }, online: false, avatar: AV.dre } },
  ],
  incoming: [{ id: 21, type: 'squad', from: { id: 'KM55R1', name: 'Kai Moreno', avatar: AV.kai }, at: now - 1800 }],
  outgoing: [{ id: 22, type: 'squad', to: { id: 'LO90C3', name: 'Lena Ortiz', avatar: AV.lena }, at: now - 7200 }],
};

setupAdminMock(cfg, season);

let selected = 1;
{
  const th = Q.get('theme');
  if (th && cfg.themes.some((x) => x.id === th)) chars[0].prefs = { ...chars[0].prefs, theme: th, mood: cfg.themes.find((x) => x.id === th)!.mood };
}
const slots = { total: 4, used: 3, max: 8, shown: 5 };
let camera = 'squad';

const charOf = (slot: number) => chars.find((c) => c.slot === slot);
const payload = (): LobbyPayload => {
  const c = charOf(selected);
  return {
    characters: chars, slots: { ...slots, used: chars.length }, selected, canDelete: true,
    theme: c?.prefs?.theme || 'supercar', mood: c?.prefs?.mood || 'golden_hour', camera, squad, online: 87, maxPlayers: 128,
    season, profile: { avatar: AV.me, name: 'nayzeee' },
  };
};
const pushData = () => emit('data', payload());
const pushSquad = () => { emit('squad', squad); };
const pushAudio = () => {
  const th = cfg.themes.find((x) => x.id === payload().theme);
  emit('audio', { ambience: th?.ambience?.preset ?? null, theme: th?.id, url: th?.ambience?.url ?? null, muted: settings.muted, volume: settings.ambientVolume });
};

// moving nameplates
let plateT = 0;
let plateTimer: number | undefined;
function startPlates() {
  window.clearInterval(plateTimer);
  plateTimer = window.setInterval(() => {
    if (useStore.getState().view !== 'lobby') return;
    plateT += 0.05;
    const c = charOf(selected);
    const sway = Math.sin(plateT) * 0.003;
    const items: Plate[] = [];
    if (c) items.push({ key: 'self', x: 0.5 + sway, y: 0.25, visible: true, name: c.name, sub: c.job?.label, badge: 'self', avatar: c.avatar });
    for (const l of squad.links) {
      if (!l.visible) continue;
      const x = l.slot === 2 ? 0.635 : l.slot === 3 ? 0.375 : 0.72;
      items.push({ key: `l${l.id}`, x: x + sway, y: 0.29, visible: true, name: l.other.name, sub: l.type === 'couple' ? 'Partner' : 'Squad', badge: l.type === 'couple' ? 'partner' : 'squad', online: !!l.other.online, avatar: l.other.avatar });
    }
    if (c?.prefs?.pet && c.prefs.pet !== 'none') items.push({ key: 'pet', x: 0.565 + sway, y: 0.66, visible: true, name: c.prefs.petName || 'Pet', badge: 'pet' });
    emit('plates', { items });
  }, 100);
}

const sleep = (ms: number) => new Promise((r) => setTimeout(r, ms));
const people = ['Kai Moreno', 'Kaito Sato', 'Kaila Brooks', 'Jordan Kane', 'Jade Kim', 'Leo Marsh', 'Lena Ortiz', 'Rhea Kapoor', 'Nina Hayes', 'Omar Haddad'];

async function handler(name: string, d: any): Promise<unknown> {
  await sleep(60);
  switch (name) {
    case 'ready': return cfg;
    case 'startContinue': setTimeout(() => { emit('lobby', payload()); pushAudio(); }, 2300); return true; // glide (3200) - interfaceLead (900)
    case 'select': {
      selected = d.slot;
      const c = charOf(selected);
      if (c) {
        emit('busy', { on: true, text: 'Loading scene' });
        setTimeout(() => { pushData(); pushSquad(); pushAudio(); emit('busy', { on: false }); }, 450);
      } else { pushData(); setTimeout(() => emit('create', { slot: d.slot }), 300); }
      return true;
    }
    case 'camera': camera = d.mode; setTimeout(() => emit('camera', { mode: camera }), 50); return true;
    case 'previewPref': return true;
    case 'setPref': {
      const c = charOf(d.slot);
      if (!c) return { ok: false, msg: 'No character' };
      if (d.key === 'theme') {
        const th = cfg.themes.find((x) => x.id === d.value);
        if (th?.holiday && !season.available.includes(th.id)) return { ok: false, msg: 'This lobby is out of season' };
      }
      if (d.key === 'favorite') c.favorite = !!d.value;
      else c.prefs = { ...(c.prefs || {}), [d.key]: d.value };
      pushData();
      if (d.key === 'theme') pushAudio();
      return { ok: true };
    }
    case 'play':
      emit('busy', { on: true, text: 'Loading character' });
      setTimeout(() => {
        emit('busy', { on: false });
        emit('spawn', {
          options: [
            { id: 'last', key: 'last', kind: 'last', label: 'Last location', desc: 'Where you logged off' },
            { id: 'house:1', key: 'house@whispy', kind: 'house', label: '3671 Whispymound Dr', desc: 'Your property · Vinewood Hills', icon: 'home', wake: true },
            { id: 'house:2', key: 'house@rockford', kind: 'house', label: '0112 S Rockford Dr', desc: 'Apartment · Rockford Hills', icon: 'home', wake: true },
            { id: 'point:mrpd', key: 'point:mrpd', kind: 'city', label: 'Mission Row PD', desc: 'On duty', icon: 'shield', job: true },
            { id: 'point:lsia', key: 'point:lsia', kind: 'city', label: 'Los Santos Airport', desc: 'Arrivals terminal', icon: 'plane' },
            { id: 'point:legion', key: 'point:legion', kind: 'city', label: 'Legion Square', desc: 'Downtown Los Santos', icon: 'city', fav: true },
            { id: 'point:pier', key: 'point:pier', kind: 'city', label: 'Del Perro Pier', desc: 'Beachfront, Del Perro', icon: 'beach' },
            { id: 'point:vinewood', key: 'point:vinewood', kind: 'city', label: 'Vinewood Boulevard', desc: 'Uptown Vinewood', icon: 'star' },
            { id: 'point:sandy', key: 'point:sandy', kind: 'city', label: 'Sandy Shores', desc: 'Blaine County', icon: 'sun' },
            { id: 'point:paleto', key: 'point:paleto', kind: 'city', label: 'Paleto Bay', desc: 'Northern coast', icon: 'tree' },
          ],
          favorites: true,
          selected: Q.get('spawn') || 'point:legion',
        });
      }, 900);
      return true;
    case 'spawnHover': return true;
    case 'tgInvite': return { ok: true, msg: 'Invite sent' };
    case 'tgRespond': return { ok: true };
    case 'tgReady':
      emit('together', { id: 1, state: 'forming', leader: true, members: [
        { name: 'Marcus Vance', ready: !!d.on, leader: true, me: true, avatar: AV.me },
        { name: 'Mia Laurent', ready: true, leader: false, me: false, avatar: AV.mia },
        { name: 'Dre Walker', ready: false, leader: false, me: false, avatar: AV.dre }] });
      return { ok: true };
    case 'tgLeave': emit('together', { off: true }); return { ok: true };
    case 'photoStart':
      emit('photo', { on: true, hud: true, fov: 42, dof: true, focus: 3.4, filter: 'Film II', pose: 'Arms Crossed', mood: 'moody_dusk', canShoot: true });
      return { ok: true };
    case 'photoResume': emit('photo', { on: true, preview: false }); return true;
    case 'photoExit': emit('photo', { on: false }); return true;
    case 'photoSave': mockGallery.unshift({ img: d.thumb, at: Math.floor(Date.now() / 1000), name: d.name }); return { ok: true };
    case 'photoDiscord': setTimeout(() => emit('photoPosted', { ok: true, msg: 'Photo posted to Discord' }), 900); return { ok: true };
    case 'photoGallery': return { list: mockGallery };
    case 'photoDelete': mockGallery.splice(Number(d.i) - 1, 1); return { ok: true };
    case 'spawnFav': return { ok: true, key: d.key };
    case 'spawnConfirm':
      emit('cutscene', { on: true });
      setTimeout(() => { emit('close', {}); }, 4000);
      setTimeout(() => { emit('lobby', payload()); pushAudio(); }, 5500);
      return { ok: true };
    case 'createStart': setTimeout(() => emit('create', { slot: d.slot }), 200); return { ok: true };
    case 'createGender': return true;
    case 'createCancel': setTimeout(() => emit('lobby', payload()), 200); return true;
    case 'createSubmit': {
      await sleep(500);
      const f = d.form;
      if (`${f.firstname} ${f.lastname}`.toLowerCase() === 'john doe') return { ok: false, errors: { lastname: 'Someone already uses this name' }, msg: 'Someone already uses this name' };
      emit('hide', {});
      setTimeout(() => emit('toast', { type: 'success', text: 'Character created' }), 300);
      setTimeout(() => handler('play', {}), 2500);
      return { ok: true };
    }
    case 'delete': {
      const i = chars.findIndex((c) => c.slot === d.slot);
      if (i < 0) return { ok: false, msg: 'Not found' };
      if (d.confirm.toLowerCase() !== chars[i].name.toLowerCase()) return { ok: false, msg: 'The name does not match' };
      chars.splice(i, 1);
      if (selected === d.slot) selected = chars[0]?.slot || 1;
      pushData();
      return { ok: true, msg: 'Character deleted' };
    }
    case 'squadSearch': {
      const q = String(d.query).toLowerCase();
      await sleep(250);
      const pics = [AV.kai, null, AV.rhea, AV.lena, null];
      return { results: people.filter((p) => p.toLowerCase().includes(q)).map((p, i) => ({ id: `C${(i * 7919).toString(36).toUpperCase().padStart(5, '0')}`, name: p, online: i % 2 === 0, avatar: pics[i % pics.length] })) };
    }
    case 'squadRequest': {
      const p = people.find((_x, i) => `C${(i * 7919).toString(36).toUpperCase().padStart(5, '0')}` === d.target) || 'Player';
      squad = { ...squad, outgoing: [...squad.outgoing, { id: Date.now(), type: d.type, to: { id: d.target, name: p }, at: Math.floor(Date.now() / 1000) }] };
      pushSquad();
      return { ok: true, msg: `Request sent to ${p}` };
    }
    case 'squadRespond': {
      const inc = squad.incoming.find((r) => r.id === d.id);
      if (inc) {
        squad = { ...squad, incoming: squad.incoming.filter((r) => r.id !== d.id) };
        if (d.accept) squad.links = [...squad.links, { id: inc.id, type: inc.type, slot: 4, visible: true, other: { id: inc.from!.id, name: inc.from!.name, online: true, job: { label: 'Civilian' } } }];
      } else {
        squad = { ...squad, links: squad.links.map((l) => (l.id === d.id ? { ...l, type: d.accept && l.pendingType ? l.pendingType : l.type, pendingType: null } : l)) };
      }
      pushSquad();
      return { ok: true, msg: d.accept ? 'You are now linked' : 'Declined' };
    }
    case 'squadRemove':
      squad = { links: squad.links.filter((l) => l.id !== d.id), incoming: squad.incoming.filter((l) => l.id !== d.id), outgoing: squad.outgoing.filter((l) => l.id !== d.id) };
      pushSquad();
      return { ok: true };
    case 'squadSwitch':
      squad = { ...squad, links: squad.links.map((l) => (l.id === d.id ? { ...l, pendingType: d.type, pendingByMe: true } : l)) };
      pushSquad();
      return { ok: true, msg: 'Switch requested' };
    case 'squadSlot': {
      const me = squad.links.find((l) => l.id === d.id);
      squad = { ...squad, links: squad.links.map((l) => (l.id === d.id ? { ...l, slot: d.slot } : l.slot === d.slot && me ? { ...l, slot: me.slot } : l)) };
      pushSquad();
      return { ok: true };
    }
    case 'squadVisible':
      squad = { ...squad, links: squad.links.map((l) => (l.id === d.id ? { ...l, visible: d.visible } : l)) };
      return { ok: true };
    case 'settings': Object.assign(settings, d.settings); return { ...settings };
    case 'sound': return true;
    case 'redeem': return String(d.code).toUpperCase() === 'VIP' ? { ok: true, msg: '1 slot(s) added' } : { ok: false, msg: 'Code not found or already used' };
    case 'quit': emit('toast', { type: 'info', text: 'See you soon.' }); return true;
    case 'rename': {
      await sleep(350);
      const c = charOf(d.slot);
      if (!c) return { ok: false, msg: 'No character' };
      if (c.renameAvailableAt && c.renameAvailableAt > Date.now() / 1000) return { ok: false, msg: 'You renamed this character recently' };
      const full = `${d.firstname} ${d.lastname}`;
      if (full.toLowerCase() === 'john doe') return { ok: false, msg: 'Someone already uses this name', errors: { lastname: 'Someone already uses this name' } };
      if ((c.bank ?? 0) < (cfg.rename?.cost ?? 0)) return { ok: false, msg: 'Not enough money in the bank' };
      Object.assign(c, { firstname: d.firstname, lastname: d.lastname, name: full, bank: (c.bank ?? 0) - (cfg.rename?.cost ?? 0), renameAvailableAt: Math.floor(Date.now() / 1000) + 86400 * (cfg.rename?.cooldownDays ?? 0) });
      pushData();
      return { ok: true, msg: `Renamed to ${full}` };
    }
    case 'admin': return adminMock(d.action, d.data || {});
    case 'adminBed': return bedMock(d);
    case 'adminClose': setTimeout(() => emit('admin', { open: false }), 30); return { ok: true };
  }
  return true;
}

export function installMock() {
  window.__nzMock = handler;
  // so the in-game cfg.settings stays the source of truth on mock reloads
  (window as any).__nzEmit = emit;
}

/** Open a view from the URL: ?view=start|lobby|create|spawn|cutscene&section=lobby|customize|squad&modal=settings&tab=pet */
export function afterBoot() {
  const q = new URLSearchParams(location.search);
  const view = q.get('view') || 'start';
  startPlates();
  go(view);
  // Lift the boot veil like Lua's Main.Reveal (?veil=<ms>, default: slow reveal on the title screen)
  const veilMs = Number(q.get('veil') ?? (view === 'start' ? 1800 : 0));
  setTimeout(() => emit('veil', { on: false, ms: veilMs }), 150);
  const st = useStore.getState();
  const section = q.get('section');
  if (section) setTimeout(() => st.setSection(section as any), 50);
  const modal = q.get('modal');
  if (modal === 'settings' || modal === 'quit') setTimeout(() => st.setModal({ kind: modal }), 80);
  if (modal === 'delete') setTimeout(() => st.setModal({ kind: 'delete', slot: 2 }), 80);
  if (modal === 'rename') setTimeout(() => st.setModal({ kind: 'rename', slot: Number(q.get('slot')) || selected }), 80);
  if (modal === 'gallery') setTimeout(() => {
    [190, 20, 280, 120, 330].forEach((h, i) => mockGallery.push({ img: fakePhoto(h), at: Math.floor(Date.now() / 1000) - i * 3600, name: 'Marcus Vance' }));
    st.setModal({ kind: 'gallery' });
  }, 80);
  // ?together=1 = in a deploy group, ?tginvite=1 = an open invite
  if (q.has('together')) setTimeout(() => handler('tgReady', { on: false }), 200);
  if (q.has('tginvite')) setTimeout(() => emit('togetherInvite', { from: 'Mia Laurent', target: 'NZ8LM1' }), 300);
  // ?photo=1 = photo mode HUD, ?photo=shot = the capture preview
  const ph = q.get('photo');
  if (ph) setTimeout(() => { handler('photoStart', {}); if (ph === 'shot') emit('photoShot', { img: fakePhoto(), name: 'Marcus Vance', discord: true }); }, 300);
  if (modal === 'card') setTimeout(() => st.setModal({ kind: 'card', slot: Number(q.get('slot')) || selected }), 80);
  // ?hover=<data-orn id> (or 1 = the second character row) pins a hover ornament for screenshots
  const hover = q.get('hover');
  if (hover) {
    const id = hover === '1' ? 'char-2' : hover;
    let n = 0;
    const tryHover = () => { if (!forceHover(id) && n++ < 40) setTimeout(tryHover, 100); };
    setTimeout(tryHover, Number(q.get('hoverAt')) || 700);
  }
}

/** ?view=admin&tab=<tab>[&edit=1] — the admin panel over the lobby */
function openAdmin(q: URLSearchParams) {
  const tab = (q.get('tab') || 'dashboard') as AdminTab;
  useAdminUi.setState({ tab, editor: null });
  emit('admin', { open: true, tabs: ['dashboard', 'players', 'characters', 'slots', 'codes', 'beds', 'seasons', 'tools'], lobby: true, bed: { getUp: 'blink', mattress: 0.6, searchRadius: 30 } });
  if (q.has('edit')) {
    setTimeout(() => useAdminUi.setState({ tab: 'beds', editor: { model: 'lux_furn_bed_king_01', label: 'Luxe King (Nolag)', offset: { x: 0.02, y: 0.18, z: 0.71 }, heading: 180, source: 'custom' } }), 150);
  }
}

export function go(view: string) {
  switch (view) {
    case 'start': emit('start', { serverName: 'NAYZEEE', tagline: 'Roleplay', playerName: 'nayzeee', avatar: AV.me, subtitle: 'Connected as %s', prompt: 'Press ENTER to continue', logo: '', socials: cfg.ui.socials }); emit('audio', { ambience: 'city', theme: 'supercar', muted: settings.muted }); break;
    case 'lobby': emit('lobby', payload()); emit('select', { slot: selected }); break;
    case 'create': emit('create', { slot: 4 }); break;
    case 'spawn': emit('data', payload()); handler('play', {}); break;
    case 'cutscene': emit('lobby', payload()); setTimeout(() => emit('cutscene', { on: true }), 100); break;
    case 'wake': wakeDemo(); break;
    case 'admin': emit('lobby', payload()); emit('select', { slot: selected }); setTimeout(() => openAdmin(new URLSearchParams(location.search)), 120); break;
  }
}

/** ?view=wake — the client's sequence: closed, closed, open 2600, (look around), blink, open 900, done. Loops. */
let wakeT: number[] = [];
function wakeDemo() {
  wakeT.forEach((x) => clearTimeout(x));
  wakeT = [];
  const at = (ms: number, data: unknown) => wakeT.push(window.setTimeout(() => emit('wake', data), ms));
  emit('close', {});
  at(0, { phase: 'closed' });
  at(300, { phase: 'closed' });
  at(1200, { phase: 'open', ms: 2600 });
  at(5800, { phase: 'blink' });
  at(6900, { phase: 'open', ms: 900 });
  at(9000, { phase: 'done' });
  if (Q.has('loop')) wakeT.push(window.setTimeout(wakeDemo, 11000));
}
