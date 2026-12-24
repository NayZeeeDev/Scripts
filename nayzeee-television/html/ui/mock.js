/* ═══════════════════════════════════════════════════════════
   Browser preview — sample data for every NUI callback.
   Only loaded when window.invokeNative is missing (a normal browser).
   In game this file is never loaded, and it bails out if it ever is.
   Pages: ?view=panel (&v=browse|queue|history|favorites|display|access|links)
          ?view=remote (&kbd=1) · ?view=admin (&tab=…) · ?view=hud · ?view=toasts · ?view=settings · ?view=modal
   ═══════════════════════════════════════════════════════════ */
(function () {
  'use strict';
  if (typeof window.invokeNative === 'function') return;

  const q = new URLSearchParams(location.search);
  const now = Date.now();
  const brand = { name: 'NAYZEEE', product: 'Television', version: '1.0.0', accent: '8 175 162' };

  // offline thumbnails: soft gradient art, no network needed
  const art = (h1, h2, glyph) => 'data:image/svg+xml;utf8,' + encodeURIComponent(
    `<svg xmlns="http://www.w3.org/2000/svg" width="320" height="180" viewBox="0 0 320 180"><defs><linearGradient id="g" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="hsl(${h1},62%,34%)"/><stop offset="1" stop-color="hsl(${h2},58%,12%)"/></linearGradient>` +
    `<radialGradient id="r" cx=".72" cy=".28" r=".7"><stop offset="0" stop-color="#fff" stop-opacity=".22"/><stop offset="1" stop-color="#fff" stop-opacity="0"/></radialGradient></defs>` +
    `<rect width="320" height="180" fill="url(#g)"/><rect width="320" height="180" fill="url(#r)"/>${glyph || ''}</svg>`);
  const hills = '<path d="M0 150 L70 104 L120 132 L190 78 L260 122 L320 96 L320 180 L0 180Z" fill="#000" opacity=".35"/>';
  const sun = '<circle cx="230" cy="70" r="30" fill="#fff" opacity=".22"/>';
  const grid = '<path d="M0 140 H320 M0 158 H320 M60 120 L20 180 M160 120 V180 M260 120 L300 180" stroke="#fff" stroke-opacity=".15"/>';
  const T = {
    synth: art(285, 230, sun + grid), racing: art(200, 220, hills), premiere: art(25, 350, sun), pier: art(18, 260, sun + hills),
    vinewood: art(330, 280, grid), radio: art(160, 200, sun), news: art(210, 230, grid), bunny: art(95, 150, hills), steel: art(190, 250, grid),
    lofi: art(265, 300, sun), docs: art(40, 15, hills), city: art(175, 215, hills + sun),
  };

  const tv = {
    id: 'a1b2c3d4', label: 'Living Room TV', power: true, volume: 0.62, muted: false, loop: false, group: 'g1', locked: false, style: 'flat', model: 'prop_tv_flat_01', kind: 'prop', permanent: false, remote: true, channel: 0,
    settings: { picture: 'standard', fit: 'contain', ambient: true, osd: true },
    media: { key: 'k', kind: 'youtube', url: 'https://youtu.be/x', title: 'Midnight Drive: 3 Hour Synthwave Mix for Late Night Cruising', by: 'Maya Reyes', startedAt: now - 1394000, duration: 10800, paused: false, thumb: T.synth },
    queue: [
      { url: 'https://twitch.tv/racing', title: 'Late Night Racing League: Finals', kind: 'twitch', by: 'Theo Kane', thumb: T.racing },
      { url: 'https://x/premiere.mp4', title: 'Vinewood Premiere Trailer', kind: 'video', by: 'John Doe', thumb: T.premiere },
      { url: 'https://soundcloud.com/a/b', title: 'Vinewood Nights (Live Set)', kind: 'soundcloud', by: 'Sam Brooks', thumb: T.vinewood },
    ],
    history: [
      { url: 'https://youtu.be/x', title: 'Midnight Drive: 3 Hour Synthwave Mix', kind: 'youtube', by: 'Maya Reyes', pos: 1394, dur: 10800, thumb: T.synth },
      { url: 'https://www.tiktok.com/@x/video/1', title: 'Pier sunset drift compilation', kind: 'tiktok', by: 'Theo Kane', thumb: T.pier },
      { url: 'https://soundcloud.com/a/b', title: 'Vinewood Nights (Live Set)', kind: 'soundcloud', by: 'Sam Brooks', pos: 600, dur: 3600, thumb: T.vinewood },
      { url: 'https://kick.com/cityradio', title: 'city_radio', kind: 'kick', by: 'Sam Brooks', thumb: T.radio },
    ],
  };
  const channels = [
    { number: 1, name: 'City News', url: 'https://www.twitch.tv/citynews', thumb: T.news, group: 'News' },
    { number: 2, name: 'Lo-fi Radio', url: 'https://www.youtube.com/watch?v=jfKfPfyJRdk', thumb: T.lofi, group: 'Music' },
    { number: 3, name: 'Pluto Movies', url: 'https://stitcher.pluto.tv/movies/master.m3u8', brand: 'pluto', thumb: T.premiere, group: 'Movies' },
    { number: 4, name: 'Docs 24/7', url: 'https://stitcher.pluto.tv/docs/master.m3u8', brand: 'pluto', thumb: T.docs, group: 'Documentary' },
  ];
  const data = {
    tv, canManage: true, isOwner: true, isAdmin: false, me: 'John Doe', search: true, plex: true,
    favorites: [{ url: 'https://youtu.be/x', title: 'Midnight Drive: 3 Hour Synthwave Mix', kind: 'youtube', thumb: T.synth }, { url: 'https://kick.com/cityradio', title: 'city_radio', kind: 'kick', thumb: T.radio }],
    library: [{ file: 'intro.mp4', title: 'City Intro', subtitle: 'Server media', thumb: T.city }],
    channels, pictures: ['standard', 'vivid', 'movie', 'game', 'night'], sleepOptions: [0, 15, 30, 60, 90],
    collections: [
      { kind: 'movie', category: 'Animation', title: 'Big Buck Bunny', url: 'https://x/BigBuckBunny.mp4', thumb: T.bunny },
      { kind: 'movie', category: 'Sci-Fi', title: 'Tears of Steel', url: 'https://x/TearsOfSteel.mp4', thumb: T.steel },
      { kind: 'music', category: 'Chill', title: 'Lofi Radio', url: 'https://www.youtube.com/watch?v=jfKfPfyJRdk', thumb: T.lofi },
    ],
    perms: { public: false, jobs: { police: 0 }, gangs: {}, allowed: [{ key: 'license:abc', name: 'Maya Reyes' }] },
    linkable: [{ id: 'b', label: 'Bar Screen Left', linked: true }, { id: 'c', label: 'Bar Screen Right', linked: false }, { id: 'd', label: 'Garage Monitor', linked: false, group: 'g2' }],
  };
  const results = [
    { url: 'https://www.youtube.com/watch?v=1', title: 'lofi hip hop radio: beats to relax/study to', channel: 'Lofi Girl', kind: 'youtube', live: true, thumb: T.lofi },
    { url: 'https://www.youtube.com/watch?v=2', title: 'Rainy Night in the City: Chill Lofi Mix', channel: 'Chillhop Music', kind: 'youtube', thumb: T.vinewood },
    { url: 'https://www.youtube.com/watch?v=3', title: 'Synthwave Sunset Drive', channel: 'NewRetroWave', kind: 'youtube', thumb: T.synth },
    { url: 'https://www.youtube.com/watch?v=4', title: 'Coffee Shop Jazz: 2 Hours', channel: 'Cafe Music BGM', kind: 'youtube', thumb: T.docs },
  ];
  const plex = [
    { url: 'https://plex.local:32400/a?X-Plex-Token=x', title: 'The Long Night', sub: 'Movie · 2021', thumb: T.premiere, duration: 6300 },
    { url: 'https://plex.local:32400/b?X-Plex-Token=x', title: 'Harbor Lights', sub: 'S2 · E4', thumb: T.pier, duration: 2700 },
    { url: 'https://plex.local:32400/c?X-Plex-Token=x', title: 'Desert Run', sub: 'Movie · 2019', thumb: T.racing, duration: 5900 },
    { url: 'https://plex.local:32400/d?X-Plex-Token=x', title: 'Night Market', sub: 'Documentary', thumb: T.city, duration: 3100 },
  ];

  // ── admin sample data
  const screens = [
    { id: 'a1b2c3d4', label: 'Living Room TV', model: 'prop_tv_flat_01', kind: 'prop', owner: 'John Doe', permanent: false, power: true, playing: 'Midnight Drive: Synthwave Mix', thumb: T.synth, source: 'youtube', watchers: 3, range: 20, group: null, perms: { public: false, jobs: {}, gangs: {} } },
    { id: 'cin00001', label: 'Vinewood Cinema', model: 'v_ilev_cin_screen', kind: 'existing', owner: 'Server', permanent: true, power: true, playing: 'Friday Night Premiere', thumb: T.premiere, live: false, watchers: 14, range: 100, alwaysOn: true, perms: { public: true, jobs: {}, gangs: {} } },
    { id: 'bar00001', label: 'Bahama Bar: Left', model: 'prop_tv_flat_michael', kind: 'prop', owner: 'Server', permanent: true, power: true, playing: 'Late Night Racing League', thumb: T.racing, live: true, watchers: 6, range: 26, group: 'g1', perms: { public: true, jobs: {}, gangs: {} } },
    { id: 'bar00002', label: 'Bahama Bar: Right', model: 'prop_tv_flat_michael', kind: 'prop', owner: 'Server', permanent: true, power: true, playing: 'Late Night Racing League', thumb: T.racing, live: true, watchers: 4, range: 26, group: 'g1', perms: { public: true, jobs: {}, gangs: {} } },
    { id: 'drv00001', label: "Greasy Joe's Drive-In", model: 'mxc_drive-in_buildingscreen', kind: 'existing', owner: 'Server', permanent: true, power: true, playing: 'Tears of Steel', thumb: T.steel, watchers: 9, range: 120, alwaysOn: true, carRadio: true, perms: { public: true, jobs: {}, gangs: {} } },
    { id: 'mrpd0001', label: 'MRPD Briefing Wall', kind: 'wall', owner: 'Server', permanent: true, power: false, watchers: 0, range: 30, locked: true, perms: { public: false, jobs: { police: 0 }, gangs: {} } },
  ];
  const props = [['prop_tv_flat_01', 'Flat Screen TV', 'flat', 20], ['prop_tv_flat_michael', 'Large Flat TV', 'flat', 26], ['prop_tv_flat_02', 'Flat Screen TV 02', 'flat', 20], ['prop_tv_03', 'Classic CRT TV', 'crt', 16],
    ['prop_tv_06', 'Retro CRT', 'crt', 14], ['v_ilev_cin_screen', 'Cinema Screen', 'cinema', 100], ['prop_laptop_01a', 'Laptop', 'laptop', 8], ['ch_prop_arcade_street_01a', 'Cabinet: Street', 'arcade', 9],
    ['xm_prop_x17_tv_scrn_01', 'Facility Panel 01', 'facility', 35], ['prop_monitor_w_large', 'Wide Monitor', 'monitor', 12], ['xs_prop_arena_bigscreen_01', 'Arena Big Screen', 'cinema', 140], ['prop_tv_flat_03b', 'Wall TV', 'flat', 22]]
    .map(([model, label, cat, range], i) => ({ model, label, cat, range, available: i !== 10 }));
  const cats = [{ id: 'flat', label: 'Flat Screens' }, { id: 'crt', label: 'Retro CRT' }, { id: 'cinema', label: 'Cinema & Walls' }, { id: 'laptop', label: 'Laptops' }, { id: 'monitor', label: 'Monitors' }, { id: 'arcade', label: 'Arcade & Casino' }, { id: 'facility', label: 'Facility' }];
  const stats = () => ({ total: screens.length, playing: screens.filter((s) => s.playing && s.power).length, viewers: screens.reduce((a, s) => a + (s.power ? s.watchers : 0), 0), groups: new Set(screens.filter((s) => s.group).map((s) => s.group)).size, permanent: screens.filter((s) => s.permanent).length, players: 48 });
  const adminData = () => ({ screens, stats: stats(), storage: 'oxmysql', framework: 'qbx', calibration: { prop_tv_flat_michael: { w: 1.9, h: 1.07, face: '-y' }, v_ilev_cin_screen: { w: 14.2, h: 6.0, face: '+y' } } });
  const t0 = Math.floor(now / 1000);
  const logs = [
    { at: t0 - 40, who: 'Maya Reyes', kind: 'media', title: 'Played on Living Room TV', text: 'Midnight Drive: 3 Hour Synthwave Mix', tv: 'a1b2c3d4' },
    { at: t0 - 320, who: 'Admin Nay', kind: 'admin', title: 'Linked 2 screens', text: 'Bahama Bar: Left, Bahama Bar: Right', tv: 'bar00001' },
    { at: t0 - 900, who: 'John Doe', kind: 'place', title: 'Placed Flat Screen TV', text: 'Mirror Park', tv: 'a1b2c3d4' },
    { at: t0 - 1500, who: 'Theo Kane', kind: 'danger', title: 'Blocked word stopped playback', text: 'Title matched the blocked words list', tv: 'cin00001' },
    { at: t0 - 2600, who: 'Admin Nay', kind: 'admin', title: 'Created Vinewood Cinema', text: 'v_ilev_cin_screen · always on', tv: 'cin00001' },
  ];

  const say = (text, kind, title) => toast(text, kind || 'success', title);
  const rerender = () => { if (P.open) renderPanel(); if (R.open) renderRemote(); };
  const cur = () => (P.open ? P.tv : R.open ? R.tv : tv);
  const startItem = (it) => { const t = cur(); t.power = true; t.media = Object.assign({ key: String(Date.now()), kind: (detect(it.url) || {}).kind || 'video', startedAt: Date.now() - (it.start || 0) * 1000, paused: false, by: 'John Doe', duration: it.duration || 0 }, it); };

  const control = (a, v) => {
    const t = cur();
    switch (a) {
      case 'toggle': if (t.media) { t.media.paused = !t.media.paused; t.media.pausedAt = (Date.now() - t.media.startedAt) / 1000; if (!t.media.paused) t.media.startedAt = Date.now() - t.media.pausedAt * 1000; } break;
      case 'pause': if (t.media) t.media.paused = true; break;
      case 'resume': if (t.media) t.media.paused = false; break;
      case 'volume': t.volume = clamp(+v, 0, 1); break;
      case 'volStep': t.volume = clamp(t.volume + (v > 0 ? 0.05 : -0.05), 0, 1); break;
      case 'mute': t.muted = !t.muted; break;
      case 'loop': t.loop = !t.loop; break;
      case 'power': t.power = !t.power; break;
      case 'stop': t.media = null; break;
      case 'seek': if (t.media) t.media.startedAt = Date.now() - v * 1000; break;
      case 'next': case 'prev': { const n = t.queue.shift(); if (n) startItem(n); else say('Nothing else is queued.', 'info'); break; }
      case 'play': startItem({ url: v.url, title: v.title || Utils_title(v.url), thumb: v.thumb, start: v.start, duration: v.duration }); say('Now playing on ' + t.label + '.'); break;
      case 'queue': t.queue.push({ url: v.url, title: v.title || Utils_title(v.url), kind: (detect(v.url) || {}).kind, by: 'John Doe' }); say('Added to the queue.'); break;
      case 'qRemove': t.queue.splice(v - 1, 1); break;
      case 'qMove': { const i = v.i - 1, j = i + v.dir; if (j >= 0 && j < t.queue.length) { const x = t.queue[i]; t.queue[i] = t.queue[j]; t.queue[j] = x; } break; }
      case 'qPlay': { const [n] = t.queue.splice(v - 1, 1); if (n) startItem(n); break; }
      case 'qClear': t.queue = []; say('Queue cleared.'); break;
      case 'histClear': t.history = []; break;
      case 'channel': { const n = channels.length; t.channel = ((t.channel || 0) - 1 + (v > 0 ? 1 : -1) + n) % n + 1; const c = channels[t.channel - 1]; startItem({ url: c.url, title: c.name, thumb: c.thumb, brand: c.brand, live: true }); break; }
      case 'sleep': t.sleepAt = v ? Date.now() + v * 60000 : null; say(v ? `Sleep timer set for ${v} minutes.` : 'Sleep timer off.', 'info'); break;
      case 'setting': t.settings[v.key] = v.value; break;
    }
    rerender();
    return { ok: true };
  };
  const Utils_title = (u) => { const d = detect(u); return d ? d.label : u; };

  window.NZMock = {
    post: async (name, d) => {
      switch (name) {
        case 'control': return control(d.action, d.data);
        case 'key': return { ok: true };
        case 'type': say('Sent to the TV.', 'info'); return { ok: true };
        case 'favorite': {
          const list = data.favorites;
          if (d.op === 'add') list.unshift(Object.assign({ kind: (detect(d.item.url) || {}).kind }, d.item)); else data.favorites = list.filter((f) => f.url !== d.item.url);
          say(d.op === 'add' ? 'Saved to favorites.' : 'Removed from favorites.', d.op === 'add' ? 'success' : 'info');
          return { list: data.favorites };
        }
        case 'search': await new Promise((r) => setTimeout(r, 500)); return { results };
        case 'plex': await new Promise((r) => setTimeout(r, 400)); return { items: plex };
        case 'manage':
          if (d.op === 'rename') { tv.label = d.data; say('Screen renamed.'); }
          if (d.op === 'lock') { tv.locked = !tv.locked; say(tv.locked ? 'Screen locked.' : 'Screen unlocked.', 'info'); }
          if (d.op === 'perms') { data.perms = Object.assign(data.perms, d.data); say('Access saved.'); }
          if (d.op === 'allow') say('Player ' + d.data + ' can now use this screen.');
          if (d.op === 'disallow') { data.perms.allowed = data.perms.allowed.filter((a) => a.key !== d.data); say('Access removed.', 'info'); }
          if (d.op === 'link') { data.linkable.forEach((l) => { l.linked = d.data.includes(l.id); }); tv.group = d.data.length ? 'g1' : null; say(d.data.length ? `Linked ${d.data.length + 1} screens.` : 'Links removed.'); }
          if (d.op === 'unlink') { data.linkable.forEach((l) => { l.linked = false; }); tv.group = null; say('This screen is no longer linked.', 'info'); }
          rerender();
          return { ok: true };
        case 'panelRefresh': return data;
        case 'pickup': say('Flat Screen TV went back into your inventory.'); return { ok: true };
        case 'openRemote': setTimeout(() => openRemote({ tv: data.tv, now: Date.now(), physical: true, channels, brand }), 50); return { ok: true };
        case 'openPanel': setTimeout(() => openPanel({ data, now: Date.now(), brand }), 50); return { ok: true };
        case 'remotePutDown': say('You put the remote down.', 'info'); return { ok: true };
        case 'remotePlace': renderPlacement({ show: true, title: 'Place remote', sub: data.tv.label, valid: true, keys: [{ key: 'E', label: 'Place' }, { key: '⌫', label: 'Cancel' }] }); return { ok: true };
        case 'personal': return { ok: true };
        case 'close': return { ok: true };
        // admin
        case 'adminRefresh': return adminData();
        case 'admin': {
          const s = screens.find((x) => x.id === (d.data && d.data.id ? d.data.id : d.data));
          switch (d.op) {
            case 'logs': return { res: logs };
            case 'stop': if (s) { s.playing = null; s.live = false; } say('Playback stopped.'); break;
            case 'stopAll': screens.forEach((x) => { x.playing = null; }); say('Stopped every screen.', 'warning'); break;
            case 'power': if (s) s.power = !s.power; break;
            case 'lock': if (s) s.locked = !s.locked; say(s && s.locked ? 'Screen locked.' : 'Screen unlocked.', 'info'); break;
            case 'delete': screens.splice(screens.indexOf(s), 1); say('Screen deleted.', 'warning'); break;
            case 'play': if (s) { s.playing = Utils_title(d.data.url); s.power = true; } say('Playing on ' + (s ? s.label : 'the screen') + '.'); break;
            case 'update': if (s) Object.assign(s, d.data); say('Screen saved.'); break;
            case 'group': d.data.forEach((id) => { const x = screens.find((y) => y.id === id); if (x) x.group = 'g' + Date.now(); }); say(`Linked ${d.data.length} screens.`); break;
            case 'ungroup': screens.forEach((x) => { if (x.group === d.data) x.group = null; }); say('Group unlinked.', 'info'); break;
          }
          return { ok: true };
        }
        case 'adminPlace': say(d.mode === 'wall' ? 'Aim at a wall and scroll to size the screen.' : d.mode === 'existing' ? 'Aim at a TV prop in this MLO.' : 'Move to place the screen.', 'info', 'Placement'); return { ok: true };
        case 'adminTp': say('Teleported to the screen.', 'info'); return { ok: true };
        case 'adminMove': say('Move the screen, then press E.', 'info'); return { ok: true };
        case 'calibStart': return { id: 'a1b2c3d4', label: 'Living Room TV', model: 'prop_tv_flat_01', screen: { x: 0, y: -0.06, z: 1.02, w: 1.22, h: 0.686, face: '-y', tilt: 0 }, auto: { x: 0, y: -0.05, z: 1, w: 1.2, h: 0.675, face: '-y', tilt: 0 }, saved: false };
        case 'calibPreview': return { ok: true };
        case 'calibSave': say('Calibration saved for every player.'); return { ok: true };
        case 'calibReset': say('Calibration reset to auto-fit.', 'info'); return { ok: true };
        case 'calibStop': return { ok: true };
      }
      return { ok: true };
    },
  };

  // ── open a page automatically
  document.body.style.background = 'radial-gradient(1200px 700px at 60% 0%,#1f2a2c 0%,transparent 60%),linear-gradient(160deg,#2a3134,#0d1011)';
  const view = q.get('view') || 'panel';
  if (view === 'panel') { openPanel({ data, now, brand }); if (q.get('v')) { P.view = q.get('v'); renderPanel(); } }
  if (view === 'remote') { openRemote({ tv: data.tv, now, physical: true, channels, brand }); if (q.get('kbd')) { R.kbd = { value: 'lofi beats', hint: 'Search YouTube or paste a link' }; renderRemote(); } }
  if (view === 'settings') { PS.open = true; PS.volume = 0.8; PS.streamer = false; renderSettings(); }
  if (view === 'modal') { openPanel({ data, now, brand }); PanelActs.pickup(); }
  if (view === 'hud') {
    renderPrompt({ show: true, title: 'Living Room TV', sub: 'Playing · Midnight Drive: Synthwave Mix', keys: [{ key: 'E', label: 'Media panel' }, { key: 'G', label: 'Use remote' }, { key: 'H', label: 'Pick up' }] });
    renderPlacement({ show: true, title: 'Place screen', sub: 'Flat Screen TV', valid: true, snap: true, keys: [{ key: 'E', label: 'Place' }, { key: '⇅', label: 'Scroll · rotate' }, { key: 'PgUp', label: 'Raise' }, { key: 'PgDn', label: 'Lower' }, { key: 'Alt', label: 'Wall snap' }, { key: '⌫', label: 'Cancel' }] });
    toast('Flat Screen TV placed.', 'success');
  }
  if (view === 'toasts') {
    renderPrompt({ show: true, title: 'Living Room TV', sub: 'Playing · Midnight Drive: Synthwave Mix', keys: [{ key: 'E', label: 'Media panel' }, { key: 'G', label: 'Use remote' }] });
    const life = +q.get('life') || 60000;
    toast('Linked 3 screens: Bahama Bar Left, Right and Patio.', 'success', 'Screens linked', life);
    toast('Flat Screen TV placed.', 'success', null, life);
    toast('The sleep timer turns this screen off in 15 minutes.', 'info', 'Sleep timer', life);
    toast('Connected to Living Room TV.', 'info', null, life);
    toast('That link is from a blocked site, so it can\'t play here.', 'warning', 'Blocked link', life);
    toast('You are not allowed to control this screen.', 'error', null, 0);
    if (q.get('all')) toast('Pick up the remote first.', 'warning', null, life), toast('Couldn\'t reach the Plex server. Check the URL and token in config_server.lua.', 'error', 'Plex', life);
  }
  if (view === 'admin') {
    openAdmin({ data: adminData(), props, categories: cats, now, brand, me: 'Admin Nay', tab: q.get('tab') || 'dashboard' });
    if (q.get('tab') === 'calibrator' && q.get('cal')) AdminActs.calStart();
    if (q.get('edit')) { A.edit = q.get('edit'); renderAdmin(); }
    if (q.get('sel')) { A.sel = q.get('sel'); renderAdmin(); }
  }
})();
