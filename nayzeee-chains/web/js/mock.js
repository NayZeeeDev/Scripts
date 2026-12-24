/* ═══════════════════════════════════════════════════════════
   NAYZEEE CHAINS · browser preview
   Only loaded when window.invokeNative is missing (a normal browser).
   In game this file is never loaded and does nothing.
   Sample data for every screen, an answer for every NUI callback.
   Pick a screen with the hash: #store #craft #repair #studio #look
   #icon #convert #tester #result #tug #offer #hint #confirm
   ═══════════════════════════════════════════════════════════ */
'use strict';

(function () {
  if (window.invokeNative) return;
  const send = (action, data) => window.postMessage({ action, data }, '*');
  const later = (ms, fn) => setTimeout(fn, ms);

  /* ---------- pictures: a drawn chain per prop, so thumbnails aren't empty ---------- */
  const METAL = { gold: ['#f3d27a', '#b8862f'], silver: ['#eef2f5', '#8d989f'], iced: ['#ffffff', '#9fc8e8'], rose: ['#f3b49c', '#b56a52'] };
  const metalOf = (prop) => {
    const v = (VARIANT[prop] || '').toLowerCase();
    return METAL[v.includes('silver') ? 'silver' : v.includes('iced') ? 'iced' : v.includes('rose') ? 'rose' : 'gold'];
  };
  function chainSvg(prop, w = 200) {
    const [hi, lo] = metalOf(prop);
    const links = [];
    for (let i = 0; i <= 26; i++) {
      const t = i / 26, a = Math.PI * (0.08 + 0.84 * t);
      const x = 100 - Math.cos(a) * 70, y = 36 + Math.sin(a) * 92;
      const r = (Math.atan2(Math.cos(a) * 92, -Math.sin(a) * 70) * 180) / Math.PI;
      links.push(`<ellipse cx="${x.toFixed(1)}" cy="${y.toFixed(1)}" rx="7.2" ry="4.4" transform="rotate(${r.toFixed(1)} ${x.toFixed(1)} ${y.toFixed(1)})" fill="none" stroke="url(#m)" stroke-width="3.2"/>`);
    }
    const ice = metalOf(prop) === METAL.iced ? '<circle cx="86" cy="150" r="2" fill="#fff"/><circle cx="112" cy="160" r="1.6" fill="#fff"/><circle cx="100" cy="176" r="2.2" fill="#fff"/>' : '';
    const svg = `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 200 200" width="${w}" height="${w}">
      <defs><linearGradient id="m" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="${hi}"/><stop offset="1" stop-color="${lo}"/></linearGradient></defs>
      ${links.join('')}
      <path d="M100 136 L116 154 L100 186 L84 154 Z" fill="url(#m)" stroke="${lo}" stroke-width="1.5"/>
      <path d="M100 136 L100 186 M84 154 H116" stroke="rgba(255,255,255,.55)" stroke-width="1"/>${ice}</svg>`;
    return 'data:image/svg+xml;charset=utf-8,' + encodeURIComponent(svg);
  }
  window.imgSources = (prop) => (prop ? [chainSvg(prop)] : []);

  /* ---------- sample chains ---------- */
  const CH = [
    { key: 'drop|diamond_cuban_chain|teef_000', id: 'd1', label: 'Diamond Cuban Chain', origin: 'drop', price: 18500, v: ['Gold', 'Silver', 'Iced'], fit: { worn: true, hold: true, auto: true } },
    { key: 'drop|female_cuban_choker|teef_001', id: 'd2', label: 'Female Cuban Choker', origin: 'drop', price: 9200, v: ['Gold', 'Rose gold'], fit: { worn: false, hold: false, auto: true } },
    { key: 'drop|rope_chain|teef_002', id: 'd3', label: 'Rope Chain', origin: 'drop', price: 4800, v: ['Gold'], fit: { worn: true, hold: false, auto: true }, recipe: true },
    { key: 'drop|tennis_chain|teef_003', id: 'd4', label: 'Tennis Chain', origin: 'drop', price: 26000, v: ['Iced', 'Silver'], fit: { worn: false, hold: false, auto: true } },
    { key: 'drop|saint_medallion|teef_004', id: 'd5', label: 'Saint Medallion', origin: 'drop', price: 12750, v: ['Gold', 'Silver'], fit: { worn: false, hold: true, auto: true }, recipe: true },
    { key: 'drop|figaro_chain|teef_005', id: 'd6', label: 'Figaro Chain', origin: 'drop', price: 3600, v: ['Silver'], fit: { worn: false, hold: false, auto: true } },
    { key: 'server|bust_down_pendant', id: 's1', label: 'Bust Down Pendant', origin: 'server', price: 41000, v: ['Iced'], fit: { worn: false, hold: false, auto: false }, exclusive: true, madeFor: 'Marcus Reid' },
    { key: 'config|herringbone', id: 'c1', label: 'Herringbone Chain', origin: 'config', price: 6400, v: ['Gold', 'Silver'], fit: { worn: true, hold: false, auto: false } },
  ];
  const VARIANT = {};
  CH.forEach((c) => {
    c.variants = c.v.map((l, i) => { const letter = 'abc'[i]; const prop = `nzc_${c.id}_${letter}`; VARIANT[prop] = l; return { letter, prop, label: l }; });
  });

  /* ---------- store ---------- */
  const wallet = { currency: 'Cash', amount: 48250 };
  let repairs = [
    { slot: 4, key: CH[2].key, label: 'Rope Chain · Gold', image: 'nzc_d3_a', price: 850 },
    { slot: 7, key: CH[0].key, label: 'Diamond Cuban Chain · Iced', image: 'nzc_d1_c', price: 2400 },
  ];
  const storeItems = () => CH.filter((c) => c.origin !== 'config').map((c) => ({
    key: c.key, label: c.label, price: c.price, exclusive: !!c.exclusive, madeFor: c.madeFor,
    variants: c.variants.map(({ letter, prop, label }) => ({ letter, prop, label })),
    recipe: c.recipe ? [{ item: 'gold_bar', label: 'Gold bar', count: 2, have: 2 }, { item: 'diamond', label: 'Diamond', count: 4, have: c.id === 'd3' ? 4 : 1 }] : null,
  })).sort((a, b) => (a.exclusive !== b.exclusive ? (a.exclusive ? -1 : 1) : a.price - b.price));
  function openStore(tab) {
    send('store:open', { items: storeItems(), repairs, wallet: { ...wallet }, craft: true, title: 'Vangelico', text: {} });
    later(60, () => send('store:label', { x: 0.5, y: 0.36 }));
    if (tab) later(80, () => { const t = document.querySelector(`[data-tab="${tab}"]`); if (t) t.click(); });
  }

  /* the counter, drawn: where the game shows the real props */
  const stage = document.createElement('div');
  stage.id = 'mockStage';
  stage.style.cssText = 'position:fixed;inset:0;z-index:-1;pointer-events:none';
  document.body.prepend(stage);
  const STAGE_BG = {
    store: 'radial-gradient(60% 50% at 50% 58%,#3a2f25 0%,#1b1612 55%,#0b0908 100%)',
    studio: 'radial-gradient(45% 60% at 50% 45%,#4a4d52 0%,#24262a 55%,#0e0f11 100%)',
    tester: 'radial-gradient(50% 45% at 50% 60%,#2a1530 0%,#160b1a 55%,#060407 100%)',
    world: 'linear-gradient(180deg,#5d6f7d 0%,#39434b 45%,#2a2622 46%,#1a1714 100%)',
  };
  function setStage(kind, chains) {
    document.body.style.background = STAGE_BG[kind] || STAGE_BG.world;
    stage.innerHTML = (chains || []).map(([prop, x, y, s, o]) =>
      `<img src="${chainSvg(prop, 400)}" style="position:absolute;left:${x}%;top:${y}%;width:${s}vh;height:${s}vh;transform:translate(-50%,-50%);opacity:${o};filter:drop-shadow(0 2vh 3vh rgba(0,0,0,.6))">`).join('');
  }
  const propOf = (e) => { if (!e) return null; const c = CH.find((x) => x.key === e.key); const v = c && (c.variants.find((x) => x.letter === e.letter) || c.variants[0]); return v && v.prop; };
  let view = null;
  const drawCounter = () => view && setStage('store', [[propOf(view.prev), 26, 58, 24, 0.55], [propOf(view.cur), 50, 56, 40, 1], [propOf(view.next), 74, 58, 24, 0.55]].filter((x) => x[0]));

  /* ---------- studio ---------- */
  const BONES = [
    { id: 39317, label: 'Neck', group: 'Body' }, { id: 24818, label: 'Spine 3 · chest', group: 'Body' }, { id: 24817, label: 'Spine 2', group: 'Body' }, { id: 31086, label: 'Head', group: 'Body' },
    { id: 57005, label: 'Right hand', group: 'Right' }, { id: 28422, label: 'Right hand (prop point)', group: 'Right' }, { id: 28252, label: 'Right forearm', group: 'Right' },
    { id: 18905, label: 'Left hand', group: 'Left' }, { id: 60309, label: 'Left hand (prop point)', group: 'Left' }, { id: 61163, label: 'Left forearm', group: 'Left' },
  ];
  const PRESETS = {
    worn: [{ key: 'clothing', label: 'From clothing', from: 'clothing' }, { key: 'neck', label: 'Neck' }, { key: 'low', label: 'Long chain' }],
    hold: [{ key: 'auto', label: 'Automatic', from: 'hold' }, { key: 'hang_l', label: 'Dangle · left' }, { key: 'hang_r', label: 'Dangle · right' }, { key: 'fist_r', label: 'In the fist' }],
  };
  const SDS = {
    mode: 'worn', current: CH[0].key, variant: 'a', female: false, calibrated: true, cam: { focus: 0 }, holdAnim: 'show',
    tune: { bone: 39317, pos: { x: 0.0012, y: 0.0512, z: -0.0604 }, rot: { x: 0, y: 0, z: 180 } },
    icon: { active: false, chroma: 'green', orbit: { yaw: 180, elev: 12, zoom: 1 }, batch: null, hasScreenshot: true, size: 512 },
  };
  const owners = { [CH[6].key]: [{ license: 'license:3f9a1c0b77e2d4a1', name: 'Marcus Reid' }] };
  const stones = {};
  const studioPayload = () => ({
    chains: CH.map((c) => ({ key: c.key, label: c.label, origin: c.origin, variants: c.variants, price: c.price, forSale: true, craftable: !!c.recipe,
      exclusive: !!c.exclusive, madeFor: c.madeFor, hasCentre: c.origin === 'drop', fitted: { ...c.fit } })),
    bones: BONES, presets: PRESETS[SDS.mode], mode: SDS.mode, current: SDS.current, variant: SDS.variant, tune: SDS.tune,
    calibrated: SDS.calibrated, female: SDS.female, cam: SDS.cam, icon: { ...SDS.icon }, holdAnim: SDS.holdAnim,
    anims: [{ key: 'show', label: 'Show it off' }, { key: 'dangle', label: 'Dangle' }, { key: 'fist', label: 'In the fist' }],
  });
  const cur = () => CH.find((c) => c.key === SDS.current);
  const drawStudio = () => {
    const c = cur(); const v = c && (c.variants.find((x) => x.letter === SDS.variant) || c.variants[0]);
    setStage('studio', v ? [[v.prop, 50, SDS.icon.active ? 50 : 44, SDS.icon.active ? 46 : 30, 1]] : []);
    if (SDS.icon.active) document.body.style.background = { green: '#00b140', magenta: '#ff00ff', blue: '#0047bb' }[SDS.icon.chroma];
  };
  const refresh = () => { send('studio:refresh', studioPayload()); drawStudio(); };
  const iconState = () => { send('icon:state', { ...SDS.icon }); drawStudio(); };
  const KIT = {
    enabled: true, kit: true, platform: 'linux', running: false, chains: CH.length, found: CH.length,
    new: [{ key: 'iced_bust_down', label: 'Iced Bust Down', variants: 2 }], changed: [{ key: 'rope_chain', label: 'Rope Chain', variants: 1 }], removed: [],
    problems: [{ kind: 'heavy', label: 'Tennis Chain', reason: '92k triangles, a lighter LOD was made' }],
    folder: 'nayzeee-chains/chains', out: 'nayzeee-chainprops',
  };
  function runKit(mode) {
    const n = mode === 'scan' ? 0 : mode === 'prune' ? 1 : 4;
    KIT.running = mode;
    send('studio:kit', { kind: 'start', mode });
    let i = 0;
    const step = () => {
      if (i < n) { i++; send('studio:kit', { kind: 'progress', i, n, label: ['Iced Bust Down · A', 'Iced Bust Down · B', 'Rope Chain · A', 'Drawing icons'][i - 1] || 'Working' }); return later(700, step); }
      KIT.running = false;
      if (mode === 'build' || mode === 'rebuild') { KIT.new = []; KIT.changed = []; }
      send('studio:kit', { kind: 'done', status: { ...KIT } });
      toast(mode === 'scan' ? 'Checked: nothing new' : 'Converted 2 chains', 'success');
    };
    later(mode === 'scan' ? 600 : 300, step);
  }

  /* ---------- every NUI callback the page posts ---------- */
  const CB = {
    'store:view': (d) => { view = d; drawCounter(); },
    'store:variant': (d) => { if (view && view.cur && view.cur.key === d.key) { view.cur.letter = d.letter; drawCounter(); } },
    'store:spin': () => {},
    'store:mode': (d) => { send('store:mode', { mode: d.mode }); stage.style.opacity = d.mode === 'tryon' ? 0.15 : 1; },
    'store:buy': (d) => {
      const c = CH.find((x) => x.key === d.key);
      const ok = c && wallet.amount >= c.price;
      if (ok) wallet.amount -= c.price;
      later(450, () => send('store:result', { ok, items: storeItems(), wallet: { ...wallet } }));
    },
    'store:craft': () => { send('store:working', { ms: 2600 }); later(2700, () => send('store:result', { ok: true, items: storeItems(), wallet: { ...wallet } })); },
    'store:repair': (d) => {
      const r = repairs.find((x) => x.slot === d.slot);
      send('store:working', { ms: 2000 });
      later(2100, () => { if (r) { wallet.amount -= r.price; repairs = repairs.filter((x) => x !== r); } send('store:result', { ok: !!r, repairs, wallet: { ...wallet } }); });
    },
    'store:close': () => { send('store:close'); setStage('world'); later(1200, () => show(location.hash.slice(1) || 'store')); },

    'studio:close': () => { send('studio:close'); setStage('world'); later(1200, () => show(location.hash.slice(1) || 'studio')); },
    'studio:select': (d) => { SDS.current = d.key; SDS.variant = 'a'; refresh(); },
    'studio:variant': (d) => { SDS.variant = d.letter; refresh(); },
    'studio:mode': (d) => { SDS.mode = d.mode; SDS.tune.bone = d.mode === 'hold' ? 57005 : 39317; refresh(); },
    'studio:preset': () => refresh(),
    'studio:fitAll': () => { CH.forEach((c) => { if (c.origin === 'drop') c.fit.auto = true; }); refresh(); toast('Every unfitted chain now fits from its clothing', 'success'); },
    'studio:pose': (d) => { SDS.holdAnim = d.key; refresh(); },
    'studio:move': (d) => { const k = { r: 'x', f: 'y', u: 'z' }[d.axis]; SDS.tune.pos[k] = +(SDS.tune.pos[k] + d.amount).toFixed(4); send('studio:tune', { tune: SDS.tune }); },
    'studio:rotate': (d) => { const k = { pitch: 'x', roll: 'y', yaw: 'z' }[d.axis]; SDS.tune.rot[k] = +(((SDS.tune.rot[k] + d.deg + 540) % 360) - 180).toFixed(2); send('studio:tune', { tune: SDS.tune }); },
    'studio:pos': (d) => { SDS.tune.pos = d.pos; send('studio:tune', { tune: SDS.tune }); },
    'studio:rot': (d) => { SDS.tune.rot = d.rot; send('studio:tune', { tune: SDS.tune }); },
    'studio:bone': (d) => { SDS.tune.bone = d.bone; refresh(); },
    'studio:revert': () => refresh(),
    'studio:default': () => { SDS.tune.pos = { x: 0, y: 0.05, z: -0.06 }; SDS.tune.rot = { x: 0, y: 0, z: 180 }; refresh(); },
    'studio:cam': (d) => { if (d.focus !== undefined) SDS.cam.focus = d.focus ? 1 : 0; },
    'studio:save': () => { cur().fit[SDS.mode] = true; refresh(); toast(`${SDS.mode === 'hold' ? 'Hand' : 'Neck'} fit saved for the male body`, 'success'); },
    'studio:clearFit': () => { cur().fit[SDS.mode] = false; refresh(); toast('Saved fit forgotten', 'info'); },
    'studio:copied': () => toast('Copied for config.lua', 'info'),
    'studio:look': (d) => {
      const c = cur(); c.label = d.label || c.label; c.price = d.price;
      Object.entries(d.vlabels || {}).forEach(([l, t]) => { const v = c.variants.find((x) => x.letter === l); if (v && t) { v.label = t; VARIANT[v.prop] = t; } });
      refresh(); toast('Saved', 'success');
    },
    'studio:owners': () => later(250, () => send('studio:owners', {
      key: SDS.current, owners: owners[SDS.current] || [], stones: stones[SDS.current] || 'diamond',
      online: [{ license: 'license:aa41c09e1b2f77d0', name: 'Tasha Cole', id: 12 }, { license: 'license:5be09d71aa30c3f2', name: 'Deon Price', id: 27 }, { license: 'license:3f9a1c0b77e2d4a1', name: 'Marcus Reid', id: 31 }],
    })),
    'studio:setOwners': (d) => { owners[SDS.current] = d.owners; },
    'studio:setStones': (d) => { stones[SDS.current] = d.stones; },
    'studio:give': () => toast('A Diamond Cuban Chain is in your pockets', 'success'),
    'studio:kit': (d) => (d.mode === 'status' ? later(250, () => send('studio:kit', { kind: 'status', status: { ...KIT } })) : runKit(d.mode)),
    'icon:toggle': (d) => { SDS.icon.active = !!d.on; iconState(); },
    'icon:chroma': (d) => { SDS.icon.chroma = d.color; iconState(); },
    'icon:orbit': (d) => { const o = SDS.icon.orbit; if (d.yaw !== undefined) { o.yaw = d.yaw; o.elev = d.elev; } else { o.yaw = (o.yaw + d.dx * 0.4) % 360; o.elev = Math.max(-80, Math.min(85, o.elev - d.dy * 0.3)); } iconState(); },
    'icon:zoom': (d) => { const o = SDS.icon.orbit; o.zoom = +(d.set !== undefined ? d.set : Math.max(0.4, Math.min(3, o.zoom + d.delta))).toFixed(2); },
    'icon:capture': () => { const c = cur(); const v = c.variants.find((x) => x.letter === SDS.variant) || c.variants[0]; window.dispatchEvent(new CustomEvent('nzc:icon', { detail: { name: v.prop, png: chainSvg(v.prop) } })); toast(`Saved ${v.prop}.png`, 'success'); },
    'icon:batch': () => {
      const all = CH.flatMap((c) => c.variants);
      let i = 0;
      SDS.icon.batch = { i, n: all.length }; iconState();
      const step = () => {
        if (!SDS.icon.batch) return;
        window.dispatchEvent(new CustomEvent('nzc:icon', { detail: { name: all[i].prop, png: chainSvg(all[i].prop) } }));
        i++;
        if (i >= all.length) { SDS.icon.batch = null; iconState(); return toast(`Shot ${all.length} icons`, 'success'); }
        SDS.icon.batch = { i, n: all.length }; iconState(); later(450, step);
      };
      later(450, step);
    },
    'icon:cancel': () => { SDS.icon.batch = null; iconState(); },
  };

  const realFetch = window.fetch.bind(window);
  window.fetch = (url, opts) => {
    const pre = `https://${RES}/`;
    if (typeof url === 'string' && url.startsWith(pre)) {
      const name = url.slice(pre.length);
      let body = {};
      try { body = JSON.parse((opts && opts.body) || '{}'); } catch (e) { /* empty */ }
      if (CB[name]) CB[name](body); else console.info('[mock] no handler for', name, body);
      return Promise.resolve(new Response('{}', { headers: { 'Content-Type': 'application/json' } }));
    }
    return realFetch(url, opts);
  };

  /* ---------- tester ---------- */
  let testerRun = null;
  function openTester(result) {
    clearTimeout(testerRun);
    setStage('tester', [['nzc_d1_c', 50, 62, 44, 1]]);
    send('tester:open', { label: 'Diamond Cuban Chain · Iced', count: 4, text: {} });
    send('tester:stone', { done: 1, count: 4, bar: 10, moiss: false });
    send('tester:stone', { done: 2, count: 4, bar: 10, moiss: true });
    send('hint', { text: '<kc>LMB</kc> Hold on a stone  <kc>Mouse</kc> Aim  <kc>Scroll</kc> Lean in  <kc>Backspace</kc> Stop' });
    if (result) {
      send('tester:stone', { done: 3, count: 4, bar: 4, moiss: false });
      send('tester:stone', { done: 4, count: 4, bar: 10, moiss: false });
      later(1400, () => send('tester:result', { title: 'Moissanite', tone: 'bad', label: 'Diamond Cuban Chain · Iced' }));
      return;
    }
    send('tester:aim', { on: true });
    let p = 0;
    const tick = () => { p = (p + 0.04) % 1.0; send('tester:hold', { p }); testerRun = later(60, tick); };
    later(1400, tick);
  }

  /* ---------- tug ---------- */
  let tugRun = null;
  function openTug() {
    clearInterval(tugRun);
    setStage('world');
    send('tug:start', { role: 'victim', text: { you: 'Snatching', them: 'Holding on' }, opp: 'Tasha Cole', image: 'nzc_d1_a', label: 'Diamond Cuban Chain', key: 'SPACE', blind: true, rope: 0, duration: 4200, winAt: 100 });
    let rope = 0, t = 0;
    tugRun = setInterval(() => { t += 1; if (t % 18 === 0) send('tug:start', { role: 'victim', text: { you: 'Snatching', them: 'Holding on' }, opp: 'Tasha Cole', image: 'nzc_d1_a', label: 'Diamond Cuban Chain', key: 'SPACE', blind: true, rope, duration: 4200, winAt: 100 }); rope = Math.max(-90, Math.min(90, rope + (Math.sin(t / 3) * 9) + (Math.random() - 0.5) * 6)); send('tug:tick', { rope }); if (t % 2) send('tug:press'); }, 260);
  }

  /* ---------- screens ---------- */
  function closeAll() {
    clearTimeout(testerRun); clearInterval(tugRun);
    ['store:close', 'studio:close', 'tester:close', 'offer:hide'].forEach((a) => send(a, {}));
    send('tug:end', { cancelled: true }); send('hint', {});
    stage.style.opacity = 1; view = null;
  }
  function openStudio(tab) {
    SDS.icon.active = tab === 'icon-on';
    send('studio:open', studioPayload());
    drawStudio();
    const t = tab === 'icon-on' ? 'icon' : (tab || 'fit');
    if (t) later(60, () => { const b = document.querySelector(`[data-sd="tab"][data-v="${t}"]`); if (b) b.click(); });
  }
  const SCREENS = {
    store: () => openStore(), craft: () => openStore('craft'), repair: () => openStore('repair'),
    studio: () => openStudio(), look: () => openStudio('look'), icon: () => openStudio('icon'), 'icon-on': () => openStudio('icon-on'), convert: () => openStudio('convert'),
    tester: () => openTester(false), result: () => openTester(true),
    tug: () => openTug(),
    offer: () => { setStage('world'); send('offer:show', { kind: 'gift', image: 'nzc_d2_a', text: 'Tasha Cole wants to give you a Female Cuban Choker (Gold).', hint: '<kc>Y</kc> Accept  <kc>X</kc> Decline', timeout: 15 }); },
    hint: () => { setStage('world'); send('hint', { text: '<kc>E</kc> Place  <kc>Scroll</kc> Rotate  <kc>↑ ↓</kc> Tilt  <kc>Backspace</kc> Cancel' }); later(50, () => toast('Diamond Cuban Chain set down', 'info')); },
    confirm: () => { openStudio(); later(120, () => { const b = document.querySelector('[data-sd="clearFit"]'); if (b) b.click(); }); },
    toasts: () => { setStage('world'); toast('Yours now', 'success', 60000); toast('Prices are the same for everyone', 'info', 60000); toast('Not enough cash', 'warning', 60000); toast('The converter crashed, see the server console', 'error', 60000); },
  };
  function show(name) {
    closeAll();
    (SCREENS[name] || SCREENS.store)();
  }
  window.mock = { show, send, screens: Object.keys(SCREENS) };
  window.addEventListener('hashchange', () => show(location.hash.slice(1)));

  send('init', { scale: 1, self: 'nayzeee-chains', props: 'nayzeee-chainprops', inventory: null });
  later(30, () => show(location.hash.slice(1) || 'store'));
})();
