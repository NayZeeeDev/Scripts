/* ═══════════════════════════════════════════════════════════
   RADIO LIST · browser preview (mock.js)
   Loaded by app.js only when window.invokeNative is missing, i.e. in a
   normal browser. It answers every NUI callback the page makes with
   realistic sample data and sends the same messages Lua would, so every
   screen can be previewed without the game. Never loaded in game.

   URL options: ?panel=general|style|colours|size|roster|activity|sound|profiles|channel|admin
                ?layout=bar|list|both ?skin= ?avatarShape= ?barStyle= ?listStyle= ?talkStyle=
                ?talk=7,31 ?shoot=12 ?panic=1 ?req=1 ?locked=1 ?toasts=1 ?clean=1
   ═══════════════════════════════════════════════════════════ */
(() => {
  'use strict';
  const RES = 'nayzeee-radiolist';
  const KEY = '77.7';
  const send = (d) => window.postMessage(d, '*');
  const qs = new URLSearchParams(location.search);
  const ME = 22;

  const pfp = (seed, animated) => {
    const h1 = (seed * 67) % 360, h2 = (h1 + 50) % 360;
    const spin = animated ? '<animateTransform attributeName="gradientTransform" type="rotate" from="0 .5 .5" to="360 .5 .5" dur="3s" repeatCount="indefinite"/>' : '';
    const svg = `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64"><defs><linearGradient id="g" x1="0" y1="0" x2="1" y2="1">${spin}<stop offset="0" stop-color="hsl(${h1},70%,55%)"/><stop offset="1" stop-color="hsl(${h2},75%,30%)"/></linearGradient></defs><rect width="64" height="64" fill="url(#g)"/><circle cx="32" cy="25" r="11" fill="rgba(255,255,255,.85)"/><path d="M12 64c2-14 10-21 20-21s18 7 20 21z" fill="rgba(255,255,255,.85)"/></svg>`;
    return 'data:image/svg+xml;utf8,' + encodeURIComponent(svg);
  };

  const people = [
    { id: 12, name: 'Horatio Carlin', tag: 'LSPD', color: '#3b82f6', act: 'car', actx: 'Police Cruiser', spd: 85, sir: 3, job: 'police' },
    { id: 7, name: 'Wrench', cs: 'W-01', tag: 'LSPD', color: '#3b82f6', act: 'run', btag: 'K9', bicon: 'dog', bcolor: '#3b82f6', job: 'police' },
    { id: 31, name: 'Sitara Dhawan', tag: 'LSPD', color: '#3b82f6', act: 'heli', actx: 'Maverick', actp: true, btag: 'AIR-1', bicon: 'heli', bcolor: '#3b82f6', job: 'police' },
    { id: 4, name: 'Josh Sauchak', act: 'phone' },
    { id: ME, name: 'Marcus Holloway', cs: 'RTN-1', act: 'walk', job: 'police' },
    { id: 45, name: 'Ray Kenney', tag: 'LSPD', color: '#3b82f6', act: 'emerg', actx: 'Police Cruiser', spd: 110, sir: 3, btag: 'SUPERVISOR', bicon: 'star', bcolor: '#3b82f6', job: 'police' },
    { id: 51, name: 'Amy Walsh', cs: '2-L-04', tag: 'EMS', color: '#e5a50a', act: 'drink' },
  ];
  people.forEach((p, i) => { if (i % 3 !== 2) { p.dav = pfp(p.id, false); if (i % 2 === 0) p.dava = pfp(p.id, true); } });
  const guns = [['WEAPON_CARBINERIFLE', 'Carbine Rifle', 'rifle'], ['WEAPON_PISTOL', 'Pistol', 'pistol'], ['WEAPON_SMG', 'SMG', 'smg'], ['WEAPON_PUMPSHOTGUN', 'Pump Shotgun', 'shotgun'], ['WEAPON_HEAVYSNIPER', 'Heavy Sniper', 'sniper']];
  const acts = ['walk', 'run', 'sprint', 'swim', 'car', 'moto', 'boat', 'heli', 'plane', 'eat', 'drink', 'phone', 'aim', 'idle', 'cycle', 'dive', 'parachute'];
  const onChannel = new Set(people.slice(0, 5).map((p) => p.id));
  const talking = new Set();
  let settings = {};
  let lock = qs.get('locked') ? 'approve' : null;
  let watching = false;
  const profiles = {};

  const adminList = () => [
    { key: '1', ch: 1, freq: '1.00 MHz', label: 'LSPD Dispatch', short: 'LSPD', color: '#3b82f6', count: 3, members: [people[5], { id: 9, name: 'Lena Cruz', cs: '1-A-12' }, { id: 18, name: 'Tom Price', cs: '1-A-15' }] },
    { key: '3', ch: 3, freq: '3.00 MHz', label: 'EMS Dispatch', short: 'EMS', color: '#e5a50a', count: 1, members: [people[6]] },
    { key: KEY, ch: 77.7, freq: '77.70 MHz', label: 'Night Shift', short: 'SHIFT', color: '#08afa2', custom: true, count: onChannel.size, members: people.filter((p) => onChannel.has(p.id)) },
  ];
  const stats = () => ({
    players: [{ id: 7, name: 'Wrench', talk: 742, tx: 61, online: true }, { id: 12, name: 'Horatio Carlin', talk: 515, tx: 40, online: true }, { id: 31, name: 'Sitara Dhawan', talk: 300, tx: 22, online: true }, { id: false, name: 'Lena Cruz', talk: 120, tx: 9, online: false }],
    channels: [{ key: '1', label: 'LSPD Dispatch', talk: 1820, tx: 140 }, { key: KEY, label: 'Night Shift', talk: 1557, tx: 123 }],
  });
  const chaninfo = () => send({ a: 'chaninfo', d: { key: KEY, isOwner: true, lock: lock || false, lockable: true, ownerName: 'Marcus Holloway', requests: reqs.map((r) => ({ id: r.id, name: r.name, left: 45 })) } });
  const reqs = [];

  // ── NUI callbacks (what Lua would answer) ──
  const callbacks = {
    ready: () => { boot(); return 1; },
    close: () => 1,
    save: (d) => { settings = d; return d; },
    reset: () => { settings = {}; return {}; },
    profiles: () => profiles,
    profile: (d) => {
      const k = String(d.slot);
      if (d.op === 'save') profiles[k] = { name: d.name, s: { ...settings } };
      if (d.op === 'delete') delete profiles[k];
      if (d.op === 'load' && profiles[k]) { settings = { ...profiles[k].s }; config(); }
      return profiles;
    },
    import: (d) => { try { settings = { ...settings, ...JSON.parse(d.code) }; config(); return { ok: true }; } catch (e) { return { ok: false }; } },
    admin: (d) => {
      if (d.op === 'watch') watching = d.key || false;
      if (d.op === 'kick' || d.op === 'move') send({ a: 'notify', type: 'success', msg: `Player #${d.id} ${d.op === 'kick' ? 'removed from the radio' : 'moved to ' + d.ch}` });
      if (d.op === 'rename') send({ a: 'notify', type: 'success', msg: d.name ? `Channel renamed to ${d.name}` : 'Channel name reset' });
      send({ a: 'admin', admin: adminList(), watching });
      send({ a: 'stats', d: stats() });
      return 1;
    },
    chan: (d) => {
      if (d.op === 'lock') {
        lock = d.mode === 'off' ? null : d.mode;
        send({ a: 'meta', key: KEY, d: meta() });
        send({ a: 'notify', type: 'info', msg: lock ? `Night Shift is now ${lock === 'password' ? 'password protected' : 'locked'}` : 'Night Shift is open again' });
      }
      if (d.op === 'accept' || d.op === 'deny') { const i = reqs.findIndex((r) => r.id === d.id); if (i >= 0) reqs.splice(i, 1); }
      if (d.op === 'kick') leave(d.id);
      chaninfo();
      return 1;
    },
    tag: (d) => {
      const p = people.find((x) => x.id === d.id);
      if (p) { p.btag = d.text ? String(d.text).toUpperCase() : undefined; p.bicon = d.icon || 'badge'; p.bcolor = '#3b82f6'; send({ a: 'upd', key: KEY, m: { ...p } }); }
      send({ a: 'notify', type: 'success', msg: d.text ? `Tagged ${String(d.text).toUpperCase()} on ${p ? p.name : '#' + d.id}` : 'Tag cleared' });
      return 1;
    },
    mute: () => 1,
  };

  const realFetch = window.fetch.bind(window);
  window.fetch = (url, opts) => {
    const m = typeof url === 'string' && url.match(new RegExp(`^https://${RES}/([\\w-]+)`));
    if (!m) return realFetch(url, opts);
    let data = {};
    try { data = JSON.parse((opts && opts.body) || '{}'); } catch (e) { /* empty */ }
    const fn = callbacks[m[1]];
    const out = fn ? fn(data) : 1;
    return Promise.resolve({ json: () => Promise.resolve(out) });
  };

  const meta = () => ({ key: KEY, label: 'Night Shift', short: 'SHIFT', color: '#08afa2', freq: '77.70 MHz', hidden: false, configured: false, lock });
  const config = () => send({
    a: 'config', s: settings, key: 'HOME', allow: true, holdMs: 450, weaponImg: '', activities: true, shooting: true,
    speedUnit: 'MPH', distUnit: 'm', features: { distance: true, ping: true, panic: true, locks: true, tags: true },
    commands: { accept: 'radioaccept', deny: 'radiodeny' },
    viewer: { job: 'police', tagger: true, admin: true, source: 'pma', presets: [['K9', 'dog'], ['AIR-1', 'heli'], ['SUPERVISOR', 'star'], ['SWAT', 'shield']] },
  });
  const leave = (id) => { if (!onChannel.has(id)) return; onChannel.delete(id); talking.delete(id); send({ a: 'del', key: KEY, id }); };
  const join = (p) => { if (onChannel.has(p.id)) return; onChannel.add(p.id); send({ a: 'add', key: KEY, m: { ...p } }); };
  const talk = (id, on) => { if (on) talking.add(id); else talking.delete(id); send({ a: 'talk', key: KEY, id, on }); };
  const shoot = (id, gi) => { const g = guns[gi || 0]; send({ a: 'shot', key: KEY, id, w: g[0], label: g[1], class: g[2], n: 3 }); };
  const panic = () => send({ a: 'panic', id: 45, name: 'Ray Kenney', cs: '1-ADAM-12', tag: 'LSPD', label: 'LSPD Dispatch', d: 640, a: 35, ttl: 60 });
  const request = () => { if (!reqs.find((r) => r.id === 51)) reqs.push({ id: 51, name: 'Amy Walsh' }); send({ a: 'req', key: KEY, r: { id: 51, name: 'Amy Walsh', ttl: 60 } }); };
  const toasts = () => {
    send({ a: 'notify', type: 'info', title: 'Radio', msg: 'You joined Night Shift on 77.70 MHz.' });
    send({ a: 'notify', type: 'success', msg: 'Your radio name is now Ghost.' });
    send({ a: 'notify', type: 'warning', title: 'Channel locked', msg: 'Night Shift is locked, the owner got your request.' });
    send({ a: 'notify', type: 'error', msg: 'You do not have permission.' });
  };

  let timer = null;
  const loop = () => {
    const ids = [...onChannel];
    const pick = () => ids[(Math.random() * ids.length) | 0];
    const r = Math.random();
    if (r < 0.35 && talking.size < 3) talk(pick(), true);
    else if (r < 0.6 && talking.size) talk([...talking][(Math.random() * talking.size) | 0], false);
    else if (r < 0.8) shoot(pick(), (Math.random() * guns.length) | 0);
    else { const a = acts[(Math.random() * acts.length) | 0]; send({ a: 'act', key: KEY, id: pick(), code: a, label: ({ car: 'Sultan', moto: 'Bati 801', boat: 'Speeder', heli: 'Maverick', plane: 'Luxor', cycle: 'BMX' })[a] }); }
    timer = setTimeout(loop, 700 + Math.random() * 1200);
  };

  let booted = false;
  function boot() {
    if (booted) return;
    booted = true;
    document.body.style.background = 'radial-gradient(1200px 600px at 60% 30%,#3c5d86,#16263f 60%,#0a111d)';
    ['layout', 'skin', 'avatarShape', 'barStyle', 'listStyle', 'talkStyle', 'ringColor'].forEach((k) => { if (qs.get(k)) settings[k] = qs.get(k); });
    config();
    send({ a: 'self', id: ME });
    send({ a: 'sync', key: KEY, me: ME, d: { ...meta(), count: onChannel.size, members: people.filter((p) => onChannel.has(p.id)).map((p) => ({ ...p })), viewer: { job: 'police', tagger: true, admin: true, source: 'pma' } } });
    send({ a: 'dist', key: KEY, list: [[12, 320, 40], [7, 85, 300], [31, 1450, 180], [4, 42, 95]] });
    if (qs.get('talk')) qs.get('talk').split(',').forEach((id) => talk(Number(id), true));
    if (qs.get('shoot')) { const id = Number(qs.get('shoot')); shoot(id, 1); setInterval(() => shoot(id, 1), 1500); }
    if (qs.get('panic')) panic();
    if (qs.get('req')) request();
    if (qs.get('toasts')) setTimeout(toasts, 400);
    if (!qs.get('talk') && !qs.get('shoot')) loop();
    const tab = qs.get('panel');
    if (tab) setTimeout(() => send({ a: 'panel', tab: tab === '1' ? 'general' : tab, admin: adminList(), watching }), 150);
    if (tab === 'admin') setTimeout(() => send({ a: 'stats', d: stats() }), 200);
    controls();
  }

  function controls() {
    const ctl = document.getElementById('demo');
    if (!ctl || qs.get('clean')) return;
    ctl.hidden = false;
    ctl.innerHTML = '<b>BROWSER PREVIEW</b>';
    const btn = (label, fn) => { const b = document.createElement('button'); b.className = 'btn sm'; b.textContent = label; b.onclick = fn; ctl.appendChild(b); };
    let next = 0;
    btn('Join', () => join(people.slice(5)[next++ % 2]));
    btn('Leave', () => { const ids = [...onChannel].filter((i) => i !== ME); if (ids.length) leave(ids[ids.length - 1]); });
    btn('You talk', () => talk(ME, !talking.has(ME)));
    btn('You shoot', () => shoot(ME, 0));
    btn('Down', () => send({ a: 'act', key: KEY, id: 7, code: 'down' }));
    btn('Panic', panic);
    btn('Ping', () => send({ a: 'ping', key: KEY, id: 7, d: 210, a: 60 }));
    btn('Request', request);
    btn('Info', () => send({ a: 'notify', type: 'info', title: 'Radio', msg: 'You joined Night Shift on 77.70 MHz.' }));
    btn('Success', () => send({ a: 'notify', type: 'success', msg: 'Your radio name is now Ghost.' }));
    btn('Warning', () => send({ a: 'notify', type: 'warning', title: 'Channel locked', msg: 'Night Shift is locked, the owner got your request.' }));
    btn('Error', () => send({ a: 'notify', type: 'error', msg: 'You do not have permission.' }));
    btn('Tap key', () => send({ a: 'expand' }));
    btn('Stop demo', () => clearTimeout(timer));
    btn('Settings', () => send({ a: 'panel', tab: 'general', admin: adminList(), watching }));
    btn('Edit HUD', () => send({ a: 'panel', tab: 'general', admin: adminList(), watching, edit: true }));
  }

  callbacks.ready();
})();
