/* Browser preview. index.html loads this ONLY when window.invokeNative is missing
   (a normal browser), so in game it never runs. It answers the NUI callbacks
   with sample data and opens a screen, picked with the address bar hash:
     index.html#studio   index.html#store   index.html#outfit
     index.html#tag      index.html#prompt  index.html#world
   Keys 1-6 switch screens. */
(function () {
  if (window.invokeNative) return;
  const RES = 'nayzeee-backpack';
  window.GetParentResourceName = window.GetParentResourceName || (() => RES);

  /* ---------- sample data ---------- */
  const v = (label, id, model) => ({ id, label, model });
  const BAGS = [
    { key: 'nayzeee_backpack_drip', label: 'Drip Backpack', model: 'nayzeee_backpack_drip', category: 'backpack', theme: 'realistic', price: 3200, slots: 10, weight: 12000,
      variants: [v('Black Drip', 1, 'nayzeee_backpack_drip'), v('Red Drip', 2, 'nayzeee_backpack_drip_2'), v('Purple Drip', 3, 'nayzeee_backpack_drip_3'), v('Teal Drip', 4, 'nayzeee_backpack_drip_4'), v('Chrome Drip', 5, 'nayzeee_backpack_drip_5')], saved: true },
    { key: 'nayzeee_backpack_graffiti', label: 'Graffiti Backpack', model: 'nayzeee_backpack_graffiti', category: 'backpack', theme: 'realistic', price: 3000, slots: 10, weight: 12000, variants: [v('Blackout', 1), v('Teal Tag', 4)], tuned: true },
    { key: 'nayzeee_backpack_polarbear', label: 'Polar Bear Backpack', model: 'nayzeee_backpack_polarbear', category: 'backpack', theme: 'animal', price: 2500, slots: 8, weight: 10000, variants: [] },
    { key: 'nayzeee_bag_croc', label: 'Croc Top-Handle', model: 'nayzeee_bag_croc', category: 'pocketbook', theme: 'realistic', price: 2800, slots: 6, weight: 6000, variants: [v('Lavender', 1), v('Black', 2), v('Red', 3)], carry: 'purse' },
    { key: 'nayzeee_bag_weekender', label: 'Velvet Weekender', model: 'nayzeee_bag_weekender', category: 'duffel', theme: 'realistic', price: 4200, slots: 16, weight: 30000, variants: [], carry: 'duffel' },
    { key: 'duffel_bag', label: 'Duffel Bag', model: 'hei_p_m_bag_var22_arm_s', category: 'duffel', theme: 'realistic', price: 4500, slots: 20, weight: 40000, variants: [], carry: 'duffel' },
    { key: 'medic_bag', label: 'Medic Bag', model: 'prop_ld_health_pack', category: 'duffel', theme: 'realistic', price: null, slots: 20, weight: 30000, variants: [], job: 'ambulance' },
  ];
  const STUDIO = {
    bags: BAGS, current: 'nayzeee_backpack_drip', variant: 4, pose: null, admin: true, calibrated: true, cam: { focus: 1 },
    bones: [{ id: 24818, label: 'Spine 3', group: 'Back' }, { id: 24817, label: 'Spine 2', group: 'Back' }, { id: 57005, label: 'Right hand', group: 'Hands' }, { id: 18905, label: 'Left hand', group: 'Hands' }],
    presets: [{ key: 'back', label: 'Back' }, { key: 'low', label: 'Low back' }, { key: 'chest', label: 'Chest' }, { key: 'rhand', label: 'Right hand' }, { key: 'lhand', label: 'Left hand' }, { key: 'hip', label: 'Hip' }],
    styles: [{ key: 'none', label: 'Worn' }, { key: 'purse', label: 'Purse in hand' }, { key: 'duffel', label: 'Duffel in hand' }],
    poses: [{ key: 'carry', label: 'Carry' }],
    tune: { bone: 24818, pos: { x: -0.27, y: 0.01, z: -0.02 }, rot: { x: 0, y: 90, z: 175 } },
    icon: { hasScreenshot: true, size: 512, active: false, chroma: 'green', orbit: { zoom: 1 } },
  };
  const SHOP = {
    title: 'Bag Store', wallet: 18450, currency: 'Cash', canSell: true, sellRate: 0.5, useJobTab: true, jobTabLabel: 'Issued',
    owned: { nayzeee_backpack_drip: true }, current: { key: 'nayzeee_backpack_polarbear', slots: 8, weight: 10000 },
    themes: [['all', 'All'], ['realistic', 'Realistic'], ['cartoon', 'Cartoon'], ['animal', 'Animal'], ['halloween', 'Halloween']].map(([key, label]) => ({ key, label })),
    categories: [['all', 'All'], ['backpack', 'Backpacks'], ['pocketbook', 'Pocketbooks'], ['shoulder', 'Shoulder bags'], ['duffel', 'Duffels']].map(([key, label]) => ({ key, label })),
    items: BAGS.map((b) => ({ ...b, price: b.job ? 0 : b.price, variants: b.variants.length ? b.variants : [v('Default', 0)] })),
  };
  const TAGS = [{ key: 'casual', label: 'Casual', color: '#08afa2' }, { key: 'work', label: 'Work', color: '#58a6ff' }, { key: 'formal', label: 'Formal', color: '#a855f7' },
    { key: 'night', label: 'Night', color: '#ec4899' }, { key: 'sport', label: 'Sport', color: '#f0b43c' }];
  const OUTFIT = {
    outfits: {
      a: { label: 'Night Out', tag: 'night', fav: true, outfit: { torso2: 1, pants: 1, shoes: 1, hat: 1, glasses: 1 } },
      b: { label: 'Work Fit', tag: 'work', outfit: { torso2: 1, pants: 1, shoes: 1, arms: 1 } },
      c: { label: 'Gym Day', tag: 'sport', outfit: { torso2: 1, pants: 1, shoes: 1 } },
      d: { label: 'Street Casual', tag: 'casual', fav: true, outfit: { torso2: 1, 't-shirt': 1, pants: 1, shoes: 1, hat: 1, bag: 1, neck: 1 } },
      e: { label: 'Wedding Suit', tag: 'formal', outfit: { torso2: 1, pants: 1, shoes: 1, neck: 1, watch: 1 } },
    },
    tags: TAGS, canSave: true, canCopy: true, canShare: true, canImport: true, isOwner: true, public: false, undo: true, maxOutfits: 12, maxLabel: 30,
  };
  const FONTS = [['clean', 'Clean', 'Lexend', 700], ['marker', 'Marker', 'Permanent Marker'], ['script', 'Script', 'Pacifico'], ['bold', 'Bold', 'Bebas Neue'],
    ['hand', 'Handwritten', 'Caveat', 600], ['retro', 'Retro', 'Righteous'], ['pixel', 'Pixel', 'Press Start 2P'], ['neon', 'Neon', 'Monoton'],
    ['tech', 'Tech', 'Orbitron', 600], ['spooky', 'Spooky', 'Creepster'], ['bubbly', 'Bubbly', 'Fredoka', 500], ['classic', 'Classic', 'Lobster']]
    .map(([key, label, family, weight]) => ({ key, label, family, weight }));
  const opts = (l) => l.map(([key, label]) => ({ key, label }));
  const TAG_CFG = {
    fonts: FONTS, customColors: true, maxLength: 18,
    colors: ['#ffffff', '#f2f4f5', '#111111', '#08afa2', '#0fd4c4', '#3b82f6', '#a855f7', '#ec4899', '#e5484d', '#f97316', '#f5a524', '#ffd60a', '#22c55e'],
    styles: opts([['classic', 'Outline'], ['3d', '3D'], ['chrome', 'Chrome'], ['neon', 'Neon'], ['sticker', 'Sticker'], ['soft', 'Soft']]),
    effects: opts([['none', 'None'], ['glow', 'Glow'], ['shimmer', 'Shimmer'], ['rainbow', 'Rainbow'], ['wave', 'Wave'], ['float', 'Float'], ['pulse', 'Pulse'], ['neon', 'Flicker'], ['glitch', 'Glitch']]),
    particles: opts([['none', 'None'], ['sparkles', 'Sparkles'], ['hearts', 'Hearts'], ['stars', 'Stars'], ['snow', 'Snow'], ['embers', 'Embers'], ['bubbles', 'Bubbles'], ['money', 'Money'], ['notes', 'Music']]),
  };
  const TAG = { t: 'NayZeee', f: 'clean', s: 'neon', c: '#0fd4c4', c2: null, e: 'glow', p: 'sparkles' };

  /* ---------- NUI callbacks ---------- */
  const send = (action, data) => window.postMessage({ action, data }, '*');
  const reply = {
    'ob:share': () => ({ code: 'NZO1-8QW2-PREVIEW-7KD3' }),
    'ob:wardrobe': () => ({ outfits: [{ id: 1, name: 'Saved at Ponsonbys' }, { id: 2, name: 'Beach Day' }, { id: 3, name: 'Racing Suit' }] }),
    'studio:select': (d) => { STUDIO.current = d.key; STUDIO.variant = null; send('studioRefresh', STUDIO); return {}; },
    'studio:variant': (d) => { STUDIO.variant = d.id; send('studioRefresh', STUDIO); return {}; },
    'studio:pose': (d) => { STUDIO.pose = d.key; send('studioRefresh', STUDIO); return {}; },
    'icon:toggle': (d) => { STUDIO.icon.active = !!d.on; send('iconState', STUDIO.icon); return {}; },
    'icon:chroma': (d) => { STUDIO.icon.chroma = d.color; send('iconState', STUDIO.icon); return {}; },
    'shopBuy': () => { setTimeout(() => send('shopResult', { ok: true, wallet: 15250 }), 300); return {}; },
    'studio:close': () => { send('studioClose'); return {}; },
    'shopClose': () => { send('shopClose'); return {}; },
    'ob:close': () => { send('obClose'); return {}; },
    'tag:close': () => { send('tagEditClose'); return {}; },
  };
  const realFetch = window.fetch.bind(window);
  window.fetch = (url, init) => {
    const m = String(url).match(/^https:\/\/nayzeee-backpack\/(.+)$/);
    if (!m) return realFetch(url, init);
    let body = {};
    try { body = JSON.parse((init && init.body) || '{}'); } catch (e) { /* not JSON */ }
    const out = reply[m[1]] ? reply[m[1]](body) : {};
    return Promise.resolve(new Response(JSON.stringify(out || {}), { headers: { 'Content-Type': 'application/json' } }));
  };

  /* ---------- screens ---------- */
  const screens = {
    studio: () => send('studioOpen', STUDIO),
    store: () => send('shopOpen', SHOP),
    outfit: () => send('obOpen', OUTFIT),
    tag: () => send('tagEdit', { bag: 'Drip Backpack', tag: TAG, free: true, cfg: TAG_CFG }),
    prompt: () => send('prompt', { items: [{ k: 'E', label: 'Place' }, { k: 'Scroll', label: 'Rotate' }, { k: 'G', label: 'Cancel' }] }),
    world: () => {
      send('tagInit', { fonts: FONTS });
      send('tagSet', [{ k: 'p1', tag: TAG, l: true }, { k: 'p2', tag: { t: 'Lil Teal', f: 'bold', s: 'chrome', c: '#58a6ff', e: 'shimmer', p: 'stars' }, l: false }]);
      const tick = () => { send('tagPos', { p1: [0.42, 0.45, 1.2, 1], p2: [0.62, 0.55, 0.9, 1] }); };
      tick(); setInterval(tick, 500);
    },
  };
  const order = ['studio', 'store', 'outfit', 'tag', 'prompt', 'world'];
  function show(name) {
    if (!screens[name]) name = 'studio';
    if (location.hash.slice(1) !== name) history.replaceState(null, '', '#' + name);
    location.reload();
  }
  window.addEventListener('keydown', (e) => {
    const n = Number(e.key);
    if (!e.ctrlKey && !e.altKey && n >= 1 && n <= order.length && !/^(INPUT|TEXTAREA|SELECT)$/.test((document.activeElement || {}).tagName || '')) show(order[n - 1]);
  });
  window.addEventListener('load', () => {
    // a game-like backdrop so the see-through panels read as they do in game
    document.documentElement.style.background = 'radial-gradient(120% 90% at 40% 30%,#26313a 0%,#12171c 55%,#07080a 100%)';
    const name = location.hash.slice(1) || 'studio';
    (screens[name] || screens.studio)();
  });
})();
