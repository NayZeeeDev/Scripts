// Stand-in for the game, used only when the page is opened in a browser.
// A toolbar shows every screen with sample data; buttons and sliders all work.
// Inside FiveM this file does nothing.
const Mock = typeof GetParentResourceName === 'function' ? null : (() => {
  // Written by tests/ui_config.py from config.lua
  const CONFIG = /* config:start */ {"dyes": [{"name": "Black", "id": "black", "code": "1.0", "strength": 1.4, "rgb": [24, 21, 22]}, {"name": "Dark Natural", "id": "dark_natural", "code": "2N", "strength": 1.1, "rgb": [58, 41, 33]}, {"name": "Natural", "id": "natural", "code": "N", "strength": 1.0, "rgb": [112, 79, 54]}, {"name": "Ash", "id": "ash", "code": ".1", "strength": 1.0, "rgb": [122, 117, 116]}, {"name": "Violet", "id": "violet", "code": ".2", "strength": 1.0, "rgb": [104, 62, 132]}, {"name": "Red", "id": "red", "code": ".6", "strength": 1.0, "rgb": [186, 30, 36]}, {"name": "Dark Red", "id": "dark_red", "code": "3.6", "strength": 1.1, "rgb": [98, 24, 28]}, {"name": "Mahogany", "id": "mahogany", "code": ".5", "strength": 1.0, "rgb": [122, 46, 40]}, {"name": "Copper", "id": "copper", "code": ".4", "strength": 1.0, "rgb": [190, 92, 40]}, {"name": "Gold", "id": "gold", "code": ".3", "strength": 1.0, "rgb": [214, 162, 74]}, {"name": "Silver Toner", "id": "silver", "code": ".12", "strength": 1.0, "rgb": [190, 192, 200]}, {"name": "Clear", "id": "clear", "code": "0.0", "strength": 0.5, "rgb": [214, 198, 176]}, {"name": "Lightener", "id": "lightener", "code": "B", "strength": 1.3, "rgb": [246, 230, 194]}], "loyalty": {"every": 5, "off": 0.2}, "cuts": [{"f": 7, "name": "Short Bob", "id": "short_bob", "price": 220, "m": 11, "size": "short", "len": [12, 12, 12]}, {"f": 15, "name": "Daphne", "id": "daphne", "price": 240, "m": 12, "size": "medium", "len": [30, 34, 30]}, {"f": 10, "name": "Medium Length", "id": "medium", "price": 230, "m": 8, "size": "medium", "len": [26, 26, 26]}, {"f": 11, "name": "Alana", "id": "alana", "price": 260, "m": 14, "size": "long", "len": [42, 46, 42]}, {"f": 4, "name": "Metsi", "id": "metsi", "price": 260, "m": 7, "size": "long", "len": [52, 52, 52]}, {"f": 14, "name": "Short Fluffy Ponytail", "id": "fluffy", "price": 250, "m": 15, "size": "short", "len": [8, 18, 8]}, {"f": 2, "name": "Sienna", "id": "sienna", "price": 245, "m": 9, "size": "medium", "len": [34, 30, 26]}], "ownVisit": {"off": 0.1, "name": "Your visit"}, "stock": {"livery": 0, "dyePrice": 45, "lowAt": 1, "courier": "s_m_m_postal_01", "travelTimeout": 120, "plate": "SALON", "truck": "benson", "startRack": 1, "maxOrder": 60, "polishPrice": 25, "emergencyMultiplier": 2.0}, "shades": [{"recipe": {"black": 3, "clear": 1}, "id": "jet", "price": 340, "name": "Jet Black", "rgb": [30, 27, 27]}, {"recipe": {"dark_natural": 3, "ash": 1}, "id": "espresso", "price": 350, "name": "Espresso", "rgb": [69, 52, 44]}, {"recipe": {"gold": 1, "dark_red": 1, "dark_natural": 1, "clear": 1}, "id": "mocha", "price": 370, "name": "Mocha", "rgb": [115, 63, 49]}, {"recipe": {"natural": 2, "gold": 1, "mahogany": 1}, "id": "chestnut", "price": 370, "name": "Chestnut", "rgb": [135, 83, 54]}, {"recipe": {"mahogany": 3, "dark_red": 1}, "id": "mahogany", "price": 380, "name": "Mahogany", "rgb": [115, 39, 36]}, {"recipe": {"gold": 1, "copper": 3, "clear": 1}, "id": "copper", "price": 420, "name": "Copper", "rgb": [198, 114, 54]}, {"recipe": {"red": 3, "dark_red": 1}, "id": "cherry", "price": 420, "name": "Cherry", "rgb": [157, 28, 34]}, {"recipe": {"dark_red": 2, "red": 1, "violet": 1}, "id": "burgundy", "price": 420, "name": "Burgundy", "rgb": [116, 32, 43]}, {"recipe": {"gold": 3, "clear": 1, "natural": 1}, "id": "honey", "price": 400, "name": "Honey", "rgb": [185, 141, 76]}, {"recipe": {"lightener": 2, "clear": 1, "gold": 1}, "id": "champagne", "price": 440, "name": "Champagne", "rgb": [234, 207, 152]}, {"recipe": {"lightener": 3, "silver": 2}, "id": "platinum", "price": 480, "name": "Platinum", "rgb": [225, 216, 196]}, {"recipe": {"silver": 2, "ash": 2}, "id": "smoke", "price": 460, "name": "Smoke", "rgb": [152, 150, 152]}, {"recipe": {"lightener": 1, "silver": 2, "violet": 1}, "id": "lilac", "price": 480, "name": "Lilac", "rgb": [179, 156, 180]}], "dye": {"max": 6, "strands": 3}, "staff": {"max": 90, "min": 10, "maxLevel": 10, "note": 300}, "nailRange": [12, 22], "facials": [{"name": "Express glow", "id": "glow", "price": 170}, {"name": "Deep cleanse", "id": "deep", "price": 210}, {"name": "Calm and cool", "id": "calm", "price": 190}], "retail": [{"name": "Gloss Shampoo", "id": "shampoo", "cost": 14, "item": "salon_shampoo", "price": 38, "rgb": [36, 128, 122]}, {"name": "Repair Mask", "id": "conditioner", "cost": 16, "item": "salon_mask", "price": 42, "rgb": [214, 160, 120]}, {"name": "Argan Hair Oil", "id": "hair_oil", "cost": 20, "item": "salon_hair_oil", "price": 55, "rgb": [226, 190, 96]}, {"name": "Cuticle Serum", "id": "cuticle_serum", "cost": 9, "item": "salon_cuticle_serum", "price": 24, "rgb": [190, 92, 110]}, {"name": "Lash Serum", "id": "lash_serum", "cost": 24, "item": "salon_lash_serum", "price": 68, "rgb": [88, 96, 150]}, {"name": "Nail File Kit", "id": "file_kit", "cost": 12, "price": 32, "item": "salon_file_kit", "prop": "file_kit", "rgb": [8, 175, 162]}], "facialSteps": [{"tool": "steamer", "name": "Open the pores", "id": "steam", "hint": "Hold left click and keep the steam moving. It gets too hot in one place"}, {"tool": "mask_brush", "name": "Cleanse", "id": "cleanse", "hint": "Hold left click and make small circles over each area"}, {"tool": "mask_brush", "name": "Brush on the mask", "id": "mask", "hint": "Hold left click and cover the whole face"}, {"name": "Peel it off", "id": "peel", "hint": "Hold left click at the chin and pull up at a steady pace"}, {"tool": false, "name": "Moisturise", "id": "moisturise", "hint": "Hold left click and smooth it in"}], "designs": [{"id": "none", "name": "Just polish"}, {"id": "french", "name": "French Tip"}, {"id": "glitter", "name": "Gold Glitter"}, {"id": "hearts", "name": "Love Hearts"}, {"id": "starry", "name": "Starry"}, {"id": "daisies", "name": "Daisies"}, {"id": "butterfly", "name": "Butterfly"}, {"id": "cherries", "name": "Cherries"}, {"id": "smiley", "name": "Smiley"}, {"id": "polka", "name": "Polka Dots"}, {"id": "leopard", "name": "Leopard"}, {"id": "checkerboard", "name": "Checkerboard"}, {"id": "swirl", "name": "Swirl"}], "keys": {"use": "E", "back": "F", "alt": "G"}, "bundles": [{"off": 0.1, "name": "New look", "id": "new_look", "kinds": ["cut", "dye"]}, {"off": 0.1, "name": "Glow up", "id": "glow_up", "kinds": ["facial", "lash"]}, {"off": 0.1, "name": "Polished", "id": "polished", "kinds": ["nails", "lash"]}, {"off": 0.15, "name": "The full day", "id": "full_day", "kinds": ["cut", "dye", "nails", "facial"]}], "kiosk": {"secondsPerNail": 0.8, "plain": 150, "length": 16, "ownerShare": 0.5, "design": 250}, "minShare": 0.6, "brows": [{"points": [[13, 24], [35, 30], [52, 24]], "name": "Soft and natural", "id": "soft", "price": 160}, {"points": [[13, 23], [37, 34], [53, 24]], "name": "High arch", "id": "arched", "price": 180}, {"points": [[12, 26], [34, 28], [53, 25]], "name": "Straight", "id": "straight", "price": 170}], "uses": 5, "boost": 10, "shapes": [{"name": "Square", "id": "square", "price": 160, "angle": 0, "note": "Clean, straight edges"}, {"name": "Round", "id": "round", "price": 165, "angle": 18, "note": "Soft and natural"}, {"name": "Almond", "id": "almond", "price": 180, "angle": 36, "note": "Slender and tapered"}, {"name": "Coffin", "id": "coffin", "price": 190, "angle": 54, "note": "Sculpted, flat tips"}, {"name": "Stiletto", "id": "stiletto", "price": 200, "angle": 72, "note": "Sharp and dramatic"}], "addons": [{"kind": "dye", "name": "Conditioning mask", "id": "mask", "price": 35}, {"kind": "dye", "name": "Foil highlights", "id": "foils", "price": 95}, {"kind": "cut", "name": "Styled finish", "id": "finish", "price": 40}, {"kind": "nails", "name": "Cuticle oil", "id": "oil", "price": 15}], "finishes": [{"tool": "blow_dryer", "name": "Blow-dry", "id": "blowdry", "note": "Round brush, soft volume"}, {"tool": "flat_iron", "name": "Silk press", "id": "silk", "note": "Flat iron, mirror shine"}, {"tool": "curl_wand", "name": "Loose waves", "id": "waves", "note": "Curling wand, movement"}], "polishes": [{"name": "Classic Red", "id": "classic_red", "rgb": [196, 22, 38]}, {"name": "Wine", "id": "wine", "rgb": [104, 20, 40]}, {"name": "Coral", "id": "coral", "rgb": [244, 108, 92]}, {"name": "Hot Pink", "id": "hot_pink", "rgb": [236, 36, 122]}, {"name": "Baby Pink", "id": "baby_pink", "rgb": [244, 172, 196]}, {"name": "Nude", "id": "nude", "rgb": [214, 166, 140]}, {"name": "Milk White", "id": "milk_white", "rgb": [244, 238, 230]}, {"name": "Jet Black", "id": "jet_black", "rgb": [22, 21, 24]}, {"name": "Navy", "id": "navy", "rgb": [26, 42, 92]}, {"name": "Violet", "id": "violet_pop", "rgb": [134, 76, 178]}, {"name": "Sky Blue", "id": "sky_blue", "rgb": [118, 182, 224]}, {"name": "Mint", "id": "mint", "rgb": [150, 214, 190]}]} /* config:end */;

  const send = (action, data) => window.postMessage({ action, data }, '*');
  const copy = (x) => JSON.parse(JSON.stringify(x));
  const calls = [];

  // Sample data ------------------------------------------------------------------------------
  const stock = {};
  CONFIG.dyes?.forEach((d, i) => { stock[`dye_${d.id}`] = [i === 7 ? 0 : 5 - (i % 5), 1, i === 4 ? 0 : i % 3]; });
  CONFIG.polishes?.forEach((d, i) => { stock[`polish_${d.id}`] = i === 2 ? [0, 0, 1] : [5 - (i % 5), 1, i % 2]; });
  CONFIG.retail?.forEach((d, i) => { stock[`retail_${d.id}`] = i === 4 ? [0, 0, 2] : [5 - i, 1, i]; });
  const levels = (...v) => Object.fromEntries(['cutting', 'colouring', 'styling', 'manicure', 'esthetics'].map((k, i) => [k, v[i]]));
  const manicure = { shape: 'almond', polish: 'coral', length: 18, addons: ['oil'] };
  /** A plain head and shoulders, standing in for the game's headshot. */
  function headshot(hair, top) {
    const c = Object.assign(document.createElement('canvas'), { width: 128, height: 128 }), g = c.getContext('2d');
    const oval = (x, y, a, b, f) => { g.fillStyle = f; g.beginPath(); g.ellipse(x, y, a, b, 0, 0, 7); g.fill(); };
    oval(64, 50, 30, 36, hair); oval(64, 132, 48, 40, top); g.fillStyle = '#c99574'; g.fillRect(54, 74, 20, 24); oval(64, 56, 21, 27, '#dba987'); g.fillStyle = hair; g.beginPath(); g.ellipse(64, 36, 24, 14, 0, Math.PI, 0); g.fill();
    return c.toDataURL('image/png');
  }
  const FACES = { ana: headshot('#3a2419', '#8f2f3b'), ben: headshot('#1b1714', '#2c4a63'), kim: headshot('#b8894a', '#4c3a5e'), after: headshot('#a2502a', '#8f2f3b') };

  const desk = () => ({
    owner: true, staff: true, duty: true, hasOwner: true, ownerName: 'Ana Ruiz', open: true, onDuty: 2, bank: 4750, canOrder: true, percent: 100, stock, booking: null, application: null,
    visits: 3, every: 5, loyaltyOff: 0.2, serving: true, deliveries: { road: 0, kerb: 6, boxes: 1 },
    team: [{ identifier: 'a', name: 'Ana Ruiz', owner: true, percent: 100, served: 41, duty: true, portrait: FACES.ana, skills: levels(6, 4, 5, 7, 3), xp: levels(0.4, 0.7, 0.2, 0.9, 0.5) }, { identifier: 'b', name: 'Ben Okafor', percent: 35, served: 9, duty: true, portrait: FACES.ben, skills: levels(2, 1, 2, 3, 1), xp: levels(0.6, 0.3, 0.1, 0.5, 0.2) }, { identifier: 'd', name: 'Priya Nair', percent: 45, served: 22, duty: false, skills: levels(4, 5, 3, 2, 4), xp: levels(0.1, 0.8, 0.5, 0.4, 0.6) }],
    apps: [{ identifier: 'c', name: 'Kim Sato', percent: 24, note: '4 years experience, evenings and weekends', portrait: FACES.kim }, { identifier: 'e', name: '<img src=x onerror=alert(1)>', percent: 55, note: '' }],
    queue: [{ id: 3, name: 'Leila Moreau', patience: 84, price: 195, items: [{ kind: 'nails', req: manicure, price: 195 }] }, { id: 4, name: 'Mei Tanaka', patience: 31, price: 315, items: [{ kind: 'facial', req: { facial: 'glow', addons: [] }, price: 153 }, { kind: 'lash', req: { brow: 'arched', addons: [] }, price: 162 }] }, { id: 6, name: 'Rosa Lind', patience: 52, price: 420, items: [{ kind: 'dye', req: { shade: 'copper', addons: [] }, price: 420 }] }],
    bookings: [{ id: 5, name: 'Cleo Park', bundle: 'New look', price: 612, items: [{ kind: 'cut', req: { cut: 'daphne', addons: ['finish'] }, price: 252 }, { kind: 'dye', req: { shade: 'honey', addons: ['foils'] }, price: 360 }] }],
  });
  const guest = () => ({ ...desk(), owner: false, staff: false, duty: false, canOrder: false, queue: [], bookings: [], apps: [], visits: 4, deliveries: null });
  const day = (n) => new Date(Date.now() - n * 864e5).toISOString().slice(0, 10);
  const report = () => ({
    today: day(0), away: { amount: 1284, at: '27 Dec 22:14' }, days: [0, 1, 2, 4, 5, 6, 8, 9, 10, 11, 12, 13].map((n) => ({ day: day(n), taken: String(620 + ((n * 733) % 1900)), owner: String(260 + ((n * 311) % 800)), served: 2 + (n % 7) })),
    kinds: [['dye', 4120], ['cut', 3310], ['nails', 2480], ['facial', 960], ['lash', 720], ['kiosk', 650], ['retail', 304]].map(([kind, taken]) => ({ kind, taken: String(taken), n: 5 })),
    pay: [{ name: 'Ana Ruiz', n: 22, score: '91.2', cut: '4120', tips: '880' }, { name: 'Priya Nair', n: 14, score: '84', cut: '1490', tips: '402' }, { name: 'Ben Okafor', n: 9, score: '71', cut: '640', tips: '210' }],
    log: Array.from({ length: 14 }, (_, i) => ({ at: `28 Dec 1${i % 10}:2${i % 6}`, kind: ['dye', 'cut', 'retail', 'nails', 'kiosk'][i % 5], name: i % 5 === 4 ? '' : ['Ben Okafor', 'Priya Nair'][i % 2], gross: 220 + i * 7, tip: i * 3, owner_cut: 143 + i })),
  });
  const gallery = () => ({ page: 0, more: true, cards: ['cut', 'dye', 'nails', 'cut', 'lash'].map((kind, i) => ({ id: i + 1, customer: ['Cleo Park', 'Mo Diaz', '<b>x</b>', 'Ivy Chen', 'Rosa Lind'][i], stylist: 'Ana Ruiz', kind, req: { cut: { cut: i ? 'sienna' : 'short_bob' }, dye: { shade: 'lilac', addons: ['foils'] }, nails: manicure, lash: { brow: 'arched' } }[kind], score: 96 - i * 9, letter: 'AABCD'[i], before: i === 2 ? null : FACES.ana, after: FACES.after, mine: i === 0 })) });

  // Answers to callbacks ----------------------------------------------------------------------
  const live = { desk: null, mix: {} };
  const ANSWERS = {
    ready: () => CONFIG,
    'desk:refresh': () => live.desk || desk(),
    portrait: () => ({ txd: 'x', url: FACES.kim }),
    'mix:pour': (d) => { live.mix[d.id] = (live.mix[d.id] || 0) + 1; stock[`dye_${d.id}`][0] -= 1; send('mixStock', stock); return { mix: { ...live.mix } }; },
    'mix:discard': () => { live.mix = {}; return { ok: true }; },
    'mix:whisk': () => { const all = Object.entries(live.mix).flatMap(([id, n]) => Array.from({ length: n }, () => CONFIG.dyes.find((x) => x.id === id).rgb)); return { rgb: [0, 1, 2].map((k) => Math.round(all.reduce((a, c) => a + c[k], 0) / all.length)) }; },
    'mix:strand': () => ({ match: 91, left: 2 }),
    'stock:emergency': (d) => { const [kind] = d.product.split('_'); stock[d.product] = [5, 1, stock[d.product][2]]; return { price: (kind === 'dye' ? CONFIG.stock.dyePrice : CONFIG.stock.polishPrice) * CONFIG.stock.emergencyMultiplier, stock }; },
    'retail:buy': (d) => { const p = CONFIG.retail.find((x) => `retail_${x.id}` === d.product); stock[d.product][0] -= 1; return { name: p.name, price: p.price, stock }; },
    rpc: ({ name, data }) => ({ 'owner:report': report, 'gallery:list': gallery }[name] ? { res: { 'owner:report': report, 'gallery:list': gallery }[name]() } : name === 'staff:clock' ? (live.desk && (live.desk.duty = !live.desk.duty), { res: { duty: live.desk?.duty } }) : name === 'stock:order' ? { res: { count: Object.values(data.items).reduce((a, b) => a + b, 0) } } : { res: {} }),
  };
  async function answer(name, data) {
    calls.push([name, copy(data)]);
    if (name !== 'ready') console.info('[nui]', name, data);
    return copy(ANSWERS[name] ? ANSWERS[name](data) : { ok: true, res: {} });
  }

  // Screens -------------------------------------------------------------------------------------
  const STEPS = [['Prep the nails', 'Hold left click and buff every nail'], ['Coat with glue', 'Hold left click on each nail'], ['Press the tips on', 'Click a tip in the tray, then a glued nail'], ['Dry under the lamp', 'Pull the lamp over both hands and wait'], ['Cut the tips to length', 'Move along a tip to read its length, click to cut there'], ['Pick her polish', 'Walk to the polish wall'], ['Paint the nails', 'Brush every nail smoothly'], ['File to shape', 'Scroll to change the file angle']];
  const shift = { show: true, clean: 87.5, served: 5, rating: 4.4, revenue: 1213, elapsed: 4354 };
  const service = (kind, req, name, patience) => send('svcOpen', { kind, req, name, patience, decay: 0.1 });
  const openDesk = (tab, who = desk) => { live.desk = who(); send('desk', live.desk); setTimeout(() => Desk.go(tab), 0); };
  const result = (x) => send('results', { gross: 162, full: 165, earned: 162, tip: 41, total: 203, percent: 100, level: 3, rating: [4.38, 4.41], every: 5, ...x });
  const nails = (bad) => Array.from({ length: 10 }, (_, i) => (i === bad ? { score: 50, letter: 'D', length: 100, shape: 0, len: 16 } : i === 7 ? { score: 82, letter: 'B', length: 82, shape: 100, len: 17 } : { score: 100, letter: 'A', length: 100, shape: 100, len: 16 }));
  const cutting = (len) => { service('cut', { cut: 'fluffy', addons: ['finish'] }, 'Naomi Reed', 45); send('svc', { step: 1, steps: 1, title: 'Cut each section to length', hint: 'Click to snip at the blade line. Enter when you are done', bars: { len, target: [8, 18, 8] }, section: 2, strip: [['Blade', '18.2 cm'], ['Target', '18 cm']] }); };
  let nailStep = 5, nailDone = 3;
  const manicureStep = () => { const [title, hint] = STEPS[nailStep - 1]; send('svc', { step: nailStep, steps: 8, title, hint, done: nailDone, total: 10, dots: '1'.repeat(nailDone).padEnd(10, '0'), strip: nailStep === 5 ? [['Length', '18.4 mm'], ['Target', '16 mm']] : nailStep === 8 ? [['File angle', '42°'], ['Gives', 'Almond']] : false }); };
  let painted = 0.42;

  const VIEWS = {
    'Shift HUD': () => { send('shift', shift); send('prompt', { tag: 'Door sign', title: 'Close Salon', sub: 'Flip the sign', key: 'E' }); },
    Consultation: () => send('consult', { id: 3, name: 'Leila Moreau', quote: 'I have a wedding on Saturday.', items: [{ kind: 'nails', req: manicure, price: 195 }], patience: 85, price: 195 }),
    'Consultation, bundle': () => send('consult', { id: 4, name: 'Mei Tanaka', quote: 'Just treating myself today.', items: [{ kind: 'cut', req: { cut: 'sienna', addons: ['finish'] }, price: 257 }, { kind: 'dye', req: { shade: 'burgundy', addons: ['foils', 'mask'] }, price: 495 }, { kind: 'lash', req: { brow: 'arched', addons: [] }, price: 162 }], patience: 35, price: 914 }),
    Manicure: () => { nailStep = 5; nailDone = 3; service('nails', { shape: 'round', polish: 'baby_pink', length: 16, addons: ['oil'] }, 'Leila Moreau', 78); manicureStep(); },
    'Polish wall': () => send('polishPick', { stock, want: 'coral' }),
    'Wash basin': () => { service('dye', { shade: 'copper', addons: ['mask'] }, 'Mei Tanaka', 90); send('svc', { view: 'basin', step: 1, steps: 3, title: 'Rinse the hair', hint: 'Hold and steer the spray over the crown', done: 5, total: 12 }); },
    'Colour shelf': () => { live.mix = {}; service('dye', { shade: 'mocha', addons: ['foils'] }, 'Mei Tanaka', 72); send('svc', { view: 'mix', step: 2, steps: 3, title: 'Mix the formula', hint: 'Pour pigments, then whisk. Nothing blends until you stir', done: 0, total: 0 }); send('mix', { stock, shade: 'mocha' }); },
    'Hair painting': () => { service('dye', { shade: 'copper', addons: [] }, 'Mei Tanaka', 60); send('svc', { view: 'paint', step: 3, steps: 3, title: 'Paint it through', hint: 'Hold left click and brush every part. Enter finishes early', done: 42, total: 100, cover: painted }); },
    Haircut: () => cutting([8, 34, 6]),
    'Heat finish': () => { cutting([8, 18, 8]); send('svc', { strip: false }); send('finishPick', { wanted: true }); },
    'Lash lift': () => { service('lash', { brow: 'arched', addons: [] }, 'Mei Tanaka', 88); send('svc', { step: 2, steps: 3, title: 'Set the lift', hint: 'Click when the marker is centred, one eye at a time', done: 1, total: 2, sweep: 22, strip: [['Eye', 'Second']] }); },
    'Facial steam': () => { service('facial', { facial: 'glow', addons: [] }, 'Mei Tanaka', 88); send('svc', { step: 1, steps: 5, title: 'Open the pores', hint: 'Keep the wand moving over the face', done: 3, total: 9, gauge: 0.8 }); },
    Vacuum: () => { send('shift', shift); send('prompt', { tag: 'Vacuum', title: 'Hold to vacuum', sub: '6 on the floor, 3 on the chairs', key: 'LMB', also: { key: 'G', text: 'Take off the extension' } }); },
    'Vacuum, handheld': () => { send('shift', shift); send('prompt', { tag: 'Vacuum', title: 'Hold at a chair seat', sub: '3 on the chairs', key: 'LMB', also: { key: 'G', text: 'Attach the extension' } }); },
    'Manicure result': () => result({ kind: 'nails', req: { shape: 'round', polish: 'baby_pink', length: 16 }, score: 93, letter: 'A', detail: { nails: nails(4), rightShade: true }, bought: { name: 'Cuticle Serum', price: 24 } }),
    'Haircut result': () => result({ kind: 'cut', req: { cut: 'sienna' }, score: 67, letter: 'C', detail: { sections: [{ score: 100, letter: 'A', len: 34, target: 34 }, { score: 82, letter: 'B', len: 27, target: 30 }, { score: 19, letter: 'F', len: 16, target: 26 }] }, paid: 213, refund: 32, visits: 4, customer: true, stylist: 'Ana Ruiz', tips: [25, 50, 100] }),
    'Colour result': () => result({ kind: 'dye', req: { shade: 'copper', addons: ['foils'] }, score: 88, letter: 'B', detail: { match: 86, coverage: 97, target: CONFIG.shades[5].rgb, mix: [170, 88, 46], shade: 'Copper' }, gross: 400, full: 420, earned: 140, tip: 92, total: 232, percent: 35, level: 4, more: true, visits: 2 }),
    'Facial result': () => result({ kind: 'facial', req: { facial: 'glow' }, score: 83, letter: 'B', detail: { parts: CONFIG.facialSteps.map((f, i) => ({ name: f.name, score: 98 - i * 9, letter: 'AABBC'[i] })) } }),
    'Look Book': () => openDesk('cut', guest), 'Colour Studio': () => openDesk('dye', guest), 'Nail Studio': () => openDesk('nails', guest), 'Lash and Facial': () => openDesk('beauty', guest), Gallery: () => openDesk('gallery', guest), 'Retail Shelf': () => openDesk('shop', guest), 'Work Here': () => openDesk('work', guest),
    Queue: () => openDesk('queue'), 'Hire and Roster': () => openDesk('team'), Analytics: () => openDesk('analytics'), Inventory: () => openDesk('stock'),
    'Reveal booth': () => { send('photo', { slot: 'before', url: FACES.ana }); setTimeout(() => send('reveal', { url: FACES.after, kind: 'cut', req: { cut: 'daphne' }, score: 96, stylist: 'Ana Ruiz' }), 150); },
    'Nail machine': () => send('kiosk', { bank: 4750, wearing: { s: 'square', c: 'hot_pink', d: 'glitter' } }),
  };
  /** In-service screens move on when you press Next, the way the game would. */
  const NEXT = {
    Manicure: () => { nailDone += 1; if (nailDone > 10) { nailDone = 0; nailStep = (nailStep % 8) + 1; } manicureStep(); },
    'Hair painting': () => { painted = painted >= 1 ? 0 : Math.min(1, painted + 0.12); send('svc', { cover: painted, done: Math.round(painted * 100) }); },
    Haircut: () => send('svc', { bars: { len: [8, 18, 8], target: [8, 18, 8] }, section: 3 }),
    'Shift HUD': () => { shift.served += 1; shift.revenue += 214; shift.rating = Math.max(1, shift.rating - 0.5); shift.clean -= 9; send('shift', shift); },
  };

  let now = null;
  function clear() {
    for (const a of ['prompt', 'hint', 'mix', 'finishPick']) send(a, null);
    send('svcClose'); send('shift', { show: false });
    Panel.close(); $('stage').replaceChildren(); $('toasts').replaceChildren();
  }
  function show(name) {
    now = name;
    clear();
    setTimeout(() => VIEWS[name](), 30);
    document.querySelectorAll('#bar button[data-view]').forEach((b) => b.classList.toggle('on', b.dataset.view === name));
    const next = document.querySelector('#bar .next');
    if (next) next.disabled = !NEXT[name];
  }

  function start() {
    const bare = new URLSearchParams(location.search).has('bare');
    document.body.classList.add('mock');
    if (!bare) {
      document.body.classList.add('with-bar');
      document.documentElement.classList.add('preview');
      document.body.prepend(h('div', { id: 'bar' }, h('button.next', { onclick: () => NEXT[now] && NEXT[now]() }, 'Next step'), h('div', null, Object.keys(VIEWS).map((v) => h('button', { 'data-view': v, onclick: () => show(v) }, v)))));
      show('Shift HUD');
    }
  }
  return { answer, start, show, send, calls, views: Object.keys(VIEWS), next: () => NEXT[now]() };
})();
