'use strict';
(() => {
  const live = 'invokeNative' in window || typeof window.GetParentResourceName === 'function';
  const stage = document.querySelector('#stage'),
    view = document.querySelector('#view');
  const screens = {
    shift: 'Shift HUD',
    consult: 'Consultation',
    manicure: 'Manicure',
    mix: 'Dye mixing',
    cut: 'Haircut',
    results: 'Results',
    desk: 'Reception',
    kiosk: 'Nail Art Studio',
    colour: 'Wash and paint',
  };
  const services = ['Manicure', 'Haircut', 'Hair Colour'];
  const tabs = ['The Look Book', 'The Colour Studio', 'The Nail Studio', 'Work Here', 'Hire', 'Inventory', 'Front Desk'];
  const shapes = ['Square', 'Round', 'Almond', 'Coffin', 'Stiletto'];
  const lengths = ['Short', 'Medium', 'Long'];
  const styles = [
    'Short Bob',
    'Daphne',
    'Medium Length',
    'Alana',
    'Metsi',
    'Short Fluffy Ponytail',
    'Sienna',
  ];
  const cuts = [0, 0, 1, 1, 2, 0, 2];
  const shades = [
    'Classic Red',
    'Burgundy',
    'Blush',
    'Rose',
    'Nude',
    'Coral',
    'Pearl',
    'Midnight',
    'Lavender',
    'Ocean',
    'Plum',
    'Mint',
  ];
  const polish = [
    '#be1028',
    '#701a33',
    '#efb9bc',
    '#d25a80',
    '#ca926f',
    '#ff795d',
    '#fffaf0',
    '#18151b',
    '#b194df',
    '#4980ba',
    '#6b4079',
    '#86ccaf',
  ];
  const pigments = [
    'Black',
    'Ash',
    'Copper',
    'Gold',
    'Lightener',
    'Chestnut',
    'Honey',
    'Espresso',
    'Cherry',
    'Rose',
    'Violet',
    'Indigo',
    'Teal',
  ];
  const dyes = [
    '#171418',
    '#aaa395',
    '#c96533',
    '#e5af47',
    '#f7eada',
    '#824631',
    '#c58b44',
    '#482920',
    '#ab2035',
    '#de7599',
    '#8e5bb8',
    '#43438a',
    '#258d86',
  ];
  const art = [
    'French Tip',
    'Gold Glitter',
    'Love Hearts',
    'Starry',
    'Daisies',
    'Butterfly',
    'Cherries',
    'Smiley',
    'Polka Dots',
    'Leopard',
    'Checkerboard',
    'Swirl',
  ];
  // Prices and limits. In game the resource sends its own over these, and over the lists above.
  const prices = {
    cuts: [220, 240, 230, 245, 260, 250, 265],
    dyes: [340, 420, 420, 430, 460, 370, 400, 350, 420, 460, 450, 440, 450],
    shapes: [210, 215, 230, 240, 250],
    plain: 150,
    design: 250,
    custom: 400,
    pictureHosts: ['i.imgur.com'],
    dyePrice: 45,
    polishPrice: 25,
    maxOrder: 60,
    commission: [10, 90],
    noteLength: 420,
  };
  const steps = [
    'Prep',
    'Glue & Tips',
    'UV Lamp',
    'Cut to Length',
    'Pick Polish',
    'Paint',
    'File Shape',
    'Finish',
  ];
  const moods = ['Excited', 'Happy', 'Normal', 'Annoyed', 'Angry'];
  const sides = ['Left', 'Middle', 'Right'];
  const names = ['Thumb', 'Index', 'Middle', 'Ring', 'Pinky'];
  const initial = { shape: 2, shade: 0, design: -1, length: 1, style: 0, dye: 2, own: false };
  const sample = {
    shift: { clean: 86, served: 12, rating: 4.8, revenue: 1840, seconds: 1122, running: true },
    request: { ...initial, service: 0, mood: 0, client: 'Camille Brooks' },
    mani: { step: 5, count: 7 },
    remaining: [46, 72, 12],
    stock: [5, 3, 4, 2, 0, 5, 4, 3, 3, 2, 4, 1, 5, 4, 5, 3, 1, 4, 2, 5, 0, 3, 4, 2, 5],
    bowl: { drops: [2, 2, 3], whisked: false, test: null },
    result: {
      service: 0,
      score: 94,
      grade: 'A',
      base: 250,
      percent: 96,
      tip: 45,
      nails: [100, 92, 96, 100, 90, 95, 100, 81, 88, 98],
      sections: [96, 98, 88],
      mixed: '#bd6234',
      share: 100,
    },
    applicants: [
      {
        id: 1,
        name: 'Evelyn Blake',
        portrait: 7,
        commission: 35,
        note: 'Three years behind the chair. I specialise in lived-in colour and soft layers.',
      },
      {
        id: 2,
        name: 'Imani Lewis',
        portrait: 8,
        commission: 40,
        note: 'I do detailed nail art and protective styles. Available evenings and weekends.',
      },
    ],
    owner: true,
    portrait: 7,
    submitted: false,
    price: 230,
    progress: { label: 'Rinsed', value: 60 },
    spare: [1, 0, 2, 1, 1, 0, 1, 1, 2, 1, 0, 1, 1, 1, 0, 1, 1, 2, 1, 1, 0, 1, 1, 2, 1],
    front: {
      staff: true,
      duty: true,
      open: true,
      hasOwner: true,
      onDuty: 2,
      bank: 18420,
      percent: 100,
      canOrder: true,
      deliveries: { road: 6, kerb: 0 },
      booking: false,
      bookings: [
        { id: 7, name: 'Nadia Frost', price: 420, request: { service: 2, dye: 2 } },
        { id: 9, name: 'Theo Marsh', price: 220, request: { service: 1, style: 0 } },
      ],
      team: [
        { name: 'Camille Brooks', owner: true, you: true, percent: 100, served: 64, duty: true, portrait: 7, skills: [[4, 30], [6, 72], [5, 10], [3, 55]] },
        { name: 'Imani Lewis', percent: 40, served: 38, duty: true, portrait: 8, identifier: 'demo', skills: [[2, 80], [1, 40], [2, 5], [7, 35]] },
      ],
    },
    report: {
      today: '2026-03-14',
      days: [820, 640, 0, 1120, 1480, 960, 1310, 720, 1540, 1890, 1260, 0, 1730, 940].map((amount, i) => ({ day: `2026-03-${String(i + 1).padStart(2, '0')}`, amount })).filter((d) => d.amount),
      pay: [
        { name: 'You', share: 6240, tips: 1105, n: 27 },
        { name: 'Imani Lewis', share: 2180, tips: 860, n: 21 },
      ],
      log: [
        { name: 'You', kind: 'owner', service: 'nails', amount: 138, paid: 1, at: '14 Mar 18:20' },
        { name: 'Imani Lewis', kind: 'service', service: 'nails', amount: 92, paid: 1, at: '14 Mar 18:20' },
        { name: 'Imani Lewis', kind: 'tip', service: 'nails', amount: 64, paid: 1, at: '14 Mar 18:20' },
        { name: 'You', kind: 'machine', amount: 125, paid: 1, at: '14 Mar 17:52' },
        { name: 'You', kind: 'service', service: 'cut', amount: 238, paid: 1, at: '14 Mar 17:31' },
        { name: 'You', kind: 'tip', service: 'cut', amount: 71, paid: 1, at: '14 Mar 17:31' },
      ],
    },
  };
  const state = JSON.parse(JSON.stringify(sample));
  if (live) {
    Object.assign(state, {
      applicants: [],
      owner: false,
      portrait: null,
      stock: Array(25).fill(0),
      spare: Array(25).fill(0),
      front: {},
      report: null,
      price: 0,
      progress: { label: '', value: 0 },
      bowl: { drops: [], whisked: false, test: null },
      shift: { clean: 0, served: 0, rating: 0, revenue: 0, seconds: 0, running: false },
      mani: { step: 0, count: 0 },
    });
    state.request.client = 'Client';
    state.remaining = [100, 100, 100];
    state.result = {
      service: 0,
      score: 0,
      grade: 'F',
      base: 0,
      percent: 60,
      tip: 0,
      nails: Array(10).fill(0),
      sections: [0, 0, 0],
      mixed: '#827363',
      share: 100,
    };
  }
  let screen = live ? '' : 'kiosk',
    shiftOn = false,
    start = Date.now(),
    selection = { ...initial },
    tab = 0,
    filter = -1;
  let zoom = false,
    devOpen = false,
    cart = false,
    commission = 35,
    note = '',
    portrait = state.portrait,
    busy = false,
    hireTab = 0,
    picks = Array(25).fill(0),
    pressing = false,
    stale = false,
    toastId;
  let uid = 0;
  const money = (n) => '$' + Number(n).toLocaleString('en-US', { maximumFractionDigits: 2 });
  const clamp = (n, a, b) => Math.max(a, Math.min(b, Number(n) || 0));
  const esc = (s) =>
    String(s ?? '').replace(
      /[&<>"']/g,
      (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' })[c],
    );
  const color = (s) => (/^#[a-f0-9]{6}$/i.test(s) ? s : '#827363');
  const times = (n, fn) => Array.from({ length: n }, (_, i) => fn(i)).join('');
  const paths = {
    close: 'M6 6L18 18M6 18L18 6',
    reset: 'M3 11a9 9 0 1 1 2 7M3 4v7h7',
    zoom: 'M16 16l6 6M6 10h8m-4-4v8M18 10a8 8 0 1 1-16 0 8 8 0 1 1 16 0',
    print: 'M6 8V3h12v5M6 17H3V8h18v9h-3M6 14h12v7H6zM17 11h1',
    check: 'M4 12l5 5L20 6',
    arrow: 'M3 12h18m-7-7 7 7-7 7',
    grid: 'M3 3h7v7H3zM14 3h7v7h-7zM3 14h7v7H3zM14 14h7v7h-7z',
    cut: 'M4 4a3.5 3.5 0 1 0 5 5 3.5 3.5 0 1 0-5-5M4 15a3.5 3.5 0 1 0 5 5 3.5 3.5 0 1 0-5-5M9 9l12 11M9 15L21 4',
    drop: 'M12 2C9 7 5 10 5 14a7 7 0 0 0 14 0C19 10 15 7 12 2ZM9 14q0 3 3 3',
    nail: 'M6 19V8a6 6 0 0 1 12 0v11M6 9q6 7 12 0M4 22h16',
    bag: 'M3 7h18v13H3zM9 7V4h6v3M3 12q9 4 18 0M12 13v3',
    people: 'M15 21v-2a6 6 0 0 0-12 0v2M13 7a4 4 0 1 1-8 0 4 4 0 1 1 8 0M17 4q6 3 0 7m1 3q4 1 4 6',
    box: 'M12 2L2 7v11l10 5 10-5V7zM2 7l10 5 10-5M12 12v11M7 5l10 5',
    star: 'M12 2l3 6 7 1-5 5 1 7-6-3-6 3 1-7-5-5 7-1z',
    clock: 'M22 12a10 10 0 1 1-20 0 10 10 0 1 1 20 0M12 6v6l4 2',
    coin: 'M22 12a10 10 0 1 1-20 0 10 10 0 1 1 20 0M15 8h-5a2 2 0 0 0 0 4h4a2 2 0 0 1 0 4H9M12 6v12',
    sparkle: 'M10 4Q10 13 2 13Q10 13 10 22Q10 13 18 13Q10 13 10 4M19 2v6M16 5h6',
    cart: 'M2 4h3l3 12h11l3-9H6M10 20a1 1 0 1 1-2 0 1 1 0 1 1 2 0M20 20a1 1 0 1 1-2 0 1 1 0 1 1 2 0',
    camera: 'M3 7h4l2-3h6l2 3h4v13H3zM16 13a4 4 0 1 1-8 0 4 4 0 1 1 8 0',
  };
  const icon = (k) =>
    `<svg aria-hidden="true" class="icon ${k}" viewBox="0 0 24 24"><path d="${paths[k]}"/></svg>`;
  const leaf = '<svg class="leaf" aria-hidden="true"><use href="#sprig"/></svg>';
  const corners = times(4, (i) => `<svg aria-hidden="true" class="corner c${i}"><use href="#corner"/></svg>`);
  function btn(action, label, cls = '', value = '', title = '') {
    return `<button type="button" class="${cls}" data-action="${action}" data-val="${esc(value)}" ${title ? 'title="' + esc(title) + '" aria-label="' + esc(title) + '"' : ''}>${label}</button>`;
  }
  const close = () => btn('close', icon('close'), 'round', '', 'Close');
  const frame = (cls, body) => `<section class="frame ${cls}">${corners}${body}</section>`;
  const pic = (n, cls = '') => `<div class="photo ${cls} pic${Number(n)}"></div>`;
  const swatch = (hex, label) =>
    `<div class="swatch"><i style="background:${color(hex)}"></i>${esc(label)}</div>`;
  const meter = (n, warn = false) =>
    `<div class="meter ${warn ? 'warn' : ''}"><i style="width:${clamp(n, 0, 100)}%"></i></div>`;

  // Each motif uses the same 50 by 90 coordinate system for thumbnails and the hand.
  function motif(i) {
    const sparkle = (x, y, s) =>
      `<path transform="translate(${x} ${y}) scale(${s})" fill="#fff6ce" d="M0-14Q1-1 10 0Q1 1 0 14Q-1 1-10 0Q-1-1 0-14"/>`;
    const dot = (x, y, r, c) => `<circle cx="${x}" cy="${y}" r="${r}" fill="${c}"/>`;
    const flower = (x, y) =>
      `<g transform="translate(${x} ${y})">${times(6, (j) => `<ellipse cy="-8" rx="3.6" ry="7" fill="#fffef8" transform="rotate(${j * 60})"/>`)}${dot(0, 0, 4, '#f6ba26')}</g>`;
    switch (i) {
      case 0:
        return '<path d="M-2 34Q25 2 52 34V-1H-2Z" fill="ivory"/>';
      case 1:
        return times(240, (j) =>
          dot(
            (j * 38.4988) % 51,
            (j * 50.1459) % 88,
            1 + (j % 4) * 0.43,
            ['#ab691c', '#ffd556', '#fff6be', '#dc9936', '#ffeb86'][j % 5],
          ),
        );
      case 2:
        return times(
          3,
          (j) =>
            `<path transform="translate(${[17, 34, 17][j]} ${18 + j * 24})" d="M0 12C-25-5-6-15 0-5C6-15 25-5 0 12" fill="#ffeff3" stroke="#b30c3b" stroke-width="2"/>`,
        );
      case 3:
        return (
          sparkle(15, 23, 0.8) +
          sparkle(32, 43, 1.35) +
          sparkle(13, 64, 0.85) +
          sparkle(39, 18, 0.5) +
          dot(34, 69, 2, '#fff')
        );
      case 4:
        return flower(11, 24) + flower(38, 45) + flower(15, 68);
      case 5:
        return times(
          2,
          (j) =>
            `<g transform="translate(25 45) scale(${j ? -1 : 1} 1)"><path fill="#8359be" stroke="#45235f" stroke-width="2" d="M0 0Q27-39 21-10Q20-3 9 1Q24 4 13 17Q4 25 0 0L-4-14"/>${dot(15, -10, 3, '#f9bdff')}${dot(10, 10, 3, '#ffd4ff')}</g>`,
        );
      case 6:
        return times(
          2,
          (j) =>
            `<g transform="translate(${j ? 9 : 0} ${j ? 38 : 5})"><path d="M10 22Q22 10 22 3L30 22M22 5Q33-3 37 7Z" stroke="#3d733b" stroke-width="2" fill="#5c9348"/>${dot(11, 24, 8, '#b40829')}${dot(29, 24, 8, '#df1235')}${dot(26, 20, 2, 'white')}</g>`,
        );
      case 7:
        return (
          dot(25, 44, 20, '#ffcd25') +
          dot(18, 39, 2.7, '#231713') +
          dot(32, 39, 2.7, '#231713') +
          '<path d="M14 48Q25 62 36 48" fill="none" stroke="#231713" stroke-width="3"/>'
        );
      case 8:
        return times(18, (j) => dot(6 + (j % 3) * 19, 7 + Math.floor(j / 3) * 15, 4, '#fff'));
      case 9:
        return times(
          12,
          (j) =>
            `<g transform="translate(${10 + 27 * (j % 2) + 5 * Math.sin(j)} ${6 + Math.floor(j / 2) * 16}) rotate(${j * 51})">${dot(0, 0, 7, '#ad602a')}<path d="M-7 3Q-11-8 2-6M6-4Q11 4 1 6" fill="none" stroke="#231511" stroke-width="4"/></g>`,
        );
      case 10:
        return times(
          16,
          (j) =>
            `<rect x="${(j % 2) * 25 + (Math.floor(j / 2) % 2) * 12.5}" y="${Math.floor(j / 2) * 12}" width="12.5" height="12" fill="#231919"/>`,
        );
      case 11:
        return '<path d="M-8 67C-4 31 57 59 42-5M13 100C-11 50 66 75 52 16" fill="none" stroke="white" stroke-width="7"/><path d="M-8 77C2 37 55 63 50-5" fill="none" stroke="#eaa453" stroke-width="4"/>';
      default:
        return '';
    }
  }
  const tips = [
    'L1 4Q1 1 5 1H45Q49 1 49 4L49 63',
    'L1 27C1-8 49-8 49 27L49 63',
    'L1 47Q3 13 25 0Q47 13 49 47L49 63',
    'L1 46L9 1H41L49 46L49 63',
    'L1 44L25 0L49 44L49 63',
  ];
  function nail(shape, hex, design = -1, own = '') {
    const path = 'M1 63' + tips[shape] + 'C49 97 1 97 1 63Z',
      id = 'tip' + ++uid;
    return `<svg class="tip" viewBox="0 0 50 90" preserveAspectRatio="none" aria-hidden="true"><defs><clipPath id="${id}"><path d="${path}"/></clipPath></defs><g clip-path="url(#${id})"><rect width="50" height="90" fill="${hex}"/>${own ? `<image href="${own}" width="50" height="90" preserveAspectRatio="none"/>` : motif(design)}<path d="${path}" fill="url(#gloss)" stroke="#391211" stroke-opacity=".24"/><path d="M9 42Q8 53 10 64" fill="none" stroke="white" stroke-opacity=".55" stroke-width="2.8" stroke-linecap="round"/></g></svg>`;
  }
  // Nail anchors in the source 1024px hand, measured at the centre of each cuticle.
  const anchors = [
    [307, 473, 56, -26],
    [435, 199, 45, -2],
    [548, 151, 48, 2],
    [640, 206, 44, 3],
    [724, 319, 35, 5],
  ];
  function hand(s, marks = null, mirror = false) {
    return `<div class="hand-photo ${mirror ? 'mirror' : ''}">${anchors
      .map(([x, y, w, r], i) => {
        const height = w * ([1.65, 1.99, 2.32][s.length] + [0, 0, 0.22, 0.1, 0.4][s.shape]);
        return `<div class="overlay" style="left:${x / 10.24}%;top:${y / 10.24}%;width:${w / 10.24}%;height:${height / 10.24}%;transform:translate(-50%,-100%) rotate(${r}deg)">${nail(s.shape, marks ? gradeColor(marks[i]) : polish[s.shade], s.design, s.own && !marks ? Studio.thumb(i) : '')}${marks ? `<b title="${names[i]}">${marks[i]}</b>` : ''}</div>`;
      })
      .join('')}</div>`;
  }
  const active = (a, b) => (a === b ? 'on' : '');
  const shapeGrid = () =>
    `<div class="shapes">${shapes.map((name, i) => btn('shape', nail(i, '#efb9ac') + name, active(i, selection.shape), i)).join('')}</div>`;
  const shadeGrid = () =>
    `<div class="shades">${polish.map((hex, i) => btn('shade', `<i style="background-color:${hex}">${selection.shade === i ? icon('check') : ''}</i>`, active(i, selection.shade), i, shades[i])).join('')}</div>`;
  function kiosk() {
    const { shape, shade, design, own } = selection;
    const bases = [
      '#efbcb2',
      '#dda644',
      '#df7190',
      '#242043',
      '#e79872',
      '#e1b2e2',
      '#f6c8b6',
      '#ffb1c1',
      '#b11737',
      '#ebb679',
      '#fff7ef',
      '#ce618d',
    ];
    const heading = (title, description) =>
      `<div class="row sub"><h2>${title}</h2><span>${description}</span></div>`;
    return `<section class="kiosk center">
 <header class="row"><h1>${leaf} Nail Art Studio</h1><div class="row">${btn('reset', icon('reset') + ' Reset', 'resetBtn')}${close()}</div></header>
 <div class="worktop">
 <div class="preview ${zoom ? 'zoomed' : ''}"><span class="live"><i></i>Live preview</span>${btn('zoom', icon(zoom ? 'reset' : 'zoom'), 'round', '', 'Toggle zoom')}<div class="botanical">${leaf}</div>${hand(selection)}</div>
 <div class="choices">
 <div>${heading('Nail shape', shapes[shape])}${shapeGrid()}</div>
 <div>${heading('Polish colour', shades[shade])}${shadeGrid()}</div>
 <div><div class="row sub"><div class="artHead"><h2>Nail art</h2>${prices.custom ? btn('studio', icon('sparkle') + (own ? 'Edit your design' : 'Design your own'), 'ownArt ' + active(own, true)) : ''}</div><span>${design < 0 && !own ? 'Optional &nbsp; · &nbsp; +' + money(prices.design - prices.plain) : btn('clearArt', 'Remove design ' + icon('close'), 'remove')}</span></div>
 <div class="designs">${art.map((name, i) => btn('design', nail(1, bases[i], i) + name, active(i, design), i)).join('')}</div></div>
 </div></div>
 <footer class="row"><div class="summary">${icon('sparkle')}<span>${shapes[shape]} <em>·</em> ${shades[shade]} <em>·</em> ${own ? 'Your own design' : art[design] || 'Colour only'}</span></div>
 <div class="row"><span>Total</span><strong>${money(own ? prices.custom : design < 0 ? prices.plain : prices.design)}</strong>${btn('print', icon('print') + 'Print Nails', 'primary')}</div></footer>
 </section>`;
  }
  function timeText() {
    const s = Math.floor(state.shift.seconds + (state.shift.running ? (Date.now() - start) / 1000 : 0));
    return [Math.floor(s / 60), s % 60].map((n) => String(n).padStart(2, '0')).join(':');
  }
  function hud() {
    const { clean, served, rating, revenue } = state.shift;
    const metric = (k, name, val) => `<div>${icon(k)}<small>${name}</small><b>${val}</b></div>`;
    return frame(
      'hud',
      metric('sparkle', 'Cleanliness', meter(clean, clean < 30) + clean + '%') +
        metric('people', 'Customers served', served) +
        metric('star', 'Star rating', rating.toFixed(1)) +
        metric('coin', 'Shift revenue', money(revenue)) +
        metric('clock', 'Shift timer', '<time>' + timeText() + '</time>'),
    );
  }
  function target(service) {
    const r = state.request;
    if (service === 1) return `<div class="reference">${pic(r.style)}<h2>${styles[r.style]}</h2></div>`;
    if (service === 2) return `<div class="cream colourTarget">${swatch(dyes[r.dye], pigments[r.dye])}</div>`;
    return `<div class="cream target">${nail(r.shape, polish[r.shade])}<div><h2>${shapes[r.shape]}</h2><p>${lengths[r.length]} length</p>${swatch(polish[r.shade], shades[r.shade])}</div></div>`;
  }
  function consult() {
    const r = state.request;
    const mouth = [
      'M6 13Q12 23 18 13Z',
      'M7 14Q12 19 17 14',
      'M8 15h8',
      'M7 16Q12 12 17 16',
      'M7 17Q12 12 17 17M6 7l4 2M18 7l-4 2',
    ][r.mood];
    return frame(
      'left consultation',
      `<small>Client consultation</small><h1>${esc(r.client)}</h1>
 <div class="cream mood ${r.mood > 2 ? 'bad' : ''}"><svg class="icon" viewBox="0 0 24 24"><circle cx="12" cy="12" r="10"/><path d="M9 10v1M15 10v1${mouth}"/></svg>${moods[r.mood]}</div>
 <div class="row request"><span>Requested service</span><b>${services[r.service]}</b></div>${target(r.service)}
 <div class="row fee"><span>Service price</span><b>${money(state.price)}</b></div>
 <div class="actions">${btn('decline', 'Decline')}${btn('accept', 'Accept ' + icon('check'), 'primary')}</div>`,
    );
  }
  function manicure() {
    const { count, step } = state.mani;
    return (
      frame('left mani', `<small>Manicure</small><h1>Client request</h1>${target(0)}`) +
      frame(
        'strip',
        `<div class="row"><small>Step ${step + 1} of 8</small><b>${icon('nail')} ${count}/10 nails</b></div>
 <div class="steps">${steps.map((s, i) => `<div class="${i < step ? 'done' : active(i, step)}"><span>${i < step ? icon('check') : i + 1}</span>${s}</div>`).join('')}</div>`,
      )
    );
  }
  function cut() {
    return frame(
      'left cutcard',
      `<small>Haircut target</small>${target(1)}${sides
        .map((name, i) => {
          const n = state.remaining[i];
          return `<div class="section"><div class="row"><b>${name}</b><span class="${n < 16 ? 'danger' : ''}">${n ? n + '% left' : 'Stop cutting'}</span></div>${meter(n, n < 16)}</div>`;
        })
        .join('')}`,
    );
  }
  // Washing and painting: her target colour and how much of the hair is done.
  function colour() {
    const { label, value } = state.progress;
    return frame(
      'left cutcard',
      `<small>Hair colour target</small><div class="wanted">${target(2)}</div><div class="section"><div class="row"><b>${esc(label)}</b><span>${value}%</span></div>${meter(value)}</div>`,
    );
  }
  function blend() {
    const { drops, colour } = state.bowl;
    if (colour) return colour;
    if (!drops.length) return '#dbcebe';
    return (
      '#' +
      [1, 3, 5]
        .map((p) =>
          Math.round(drops.reduce((n, i) => n + parseInt(dyes[i].slice(p, p + 2), 16), 0) / drops.length)
            .toString(16)
            .padStart(2, '0'),
        )
        .join('')
    );
  }
  function mix() {
    const { drops, whisked, test } = state.bowl,
      dye = state.request.dye;
    return frame(
      'tray',
      `<div class="row"><h2>${icon('drop')} Dye mixing tray</h2>${btn('restock', icon('box') + ' Emergency Restock', 'emergency')}</div>
 <div class="bottles">${pigments
   .map((name, i) => {
     const n = state.stock[i];
     return btn(
       n ? 'add' : 'swap',
       `<i class="bottle" style="--fill:${n * 20}%;--dye:${dyes[i]}"></i>${name}<b>${n}/5</b>${n ? '' : '<span>Swap Bottle</span>'}`,
       n ? '' : 'empty',
       i,
     );
   })
   .join('')}</div>
 <div class="row mixing"><div class="row"><i class="bowl" style="background:${blend()}"></i><div><b>${whisked ? 'Whisked' : 'Unblended'}</b><p>${drops.length} doses</p></div>${btn('empty', 'Clear')}${btn('whisk', 'Whisk', 'primary')}</div>
 <div class="row">${swatch(dyes[dye], 'Target')}${swatch(test || '#8c7868', 'Strand test')}${test ? `<b class="${test === dyes[dye] ? 'good' : 'danger'}">${test === dyes[dye] ? 'Matched' : 'Adjust'}</b>` : ''}${btn('test', 'Test strand')}${btn('apply', 'Apply colour', 'primary')}</div></div>`,
    );
  }
  const gradeColor = (n) => (n >= 90 ? '#78b185' : n >= 75 ? '#dfa95a' : '#e26477');
  const options = (labels, action, v) =>
    `<div class="options">${labels.map((label, i) => btn(action, label, active(i, v), i)).join('')}</div>`;
  const line = (label, value, cls = '') => `<div class="row ${cls}"><span>${label}</span>${value}</div>`;
  // What the stylist takes home, after the owner's share if there is one.
  function pay(r, total) {
    const mine = r.share < 100 ? r.earned : total;
    return (
      line('Base pay', money(r.base)) +
      line(`Earned · ${r.percent}%`, money(total)) +
      (r.share < 100 ? line(`Your commission · ${r.share}%`, money(mine)) : '') +
      line('Tip', '+' + money(r.tip)) +
      line('<b>Payout</b>', money(mine + r.tip), 'payout')
    );
  }
  function customerSheet(r) {
    return (
      line('Booked at', money(r.base)) +
      line('Returned to you', money(r.refund)) +
      line('<b>You paid</b>', money(r.paid), 'payout') +
      (r.tips
        ? `<p class="tipping">Leave a tip</p><div class="options">${r.tips.map((n) => btn('tip', money(n), '', n)).join('')}</div>`
        : r.tip
          ? line('Tip', money(r.tip))
          : '')
    );
  }
  function results() {
    const r = state.result,
      total = (r.base * r.percent) / 100;
    const diagrams = times(
      2,
      (i) =>
        `<div class="diagram"><h3>${i ? 'Right' : 'Left'} hand</h3>${hand({ ...state.request, design: -1, length: 1 }, r.nails.slice(i * 5, i * 5 + 5), !i)}</div>`,
    );
    const sections = sides
      .map(
        (name, i) =>
          `<div class="part"><h3>${name}</h3><strong>${r.sections[i]}%</strong>${meter(r.sections[i], r.sections[i] < 75)}</div>`,
      )
      .join('');
    const comparison = [dyes[state.request.dye], r.mixed]
      .map(
        (c, i) =>
          `<div class="part"><div class="sample" style="background:${color(c)}"></div><h3>${i ? 'Mixed bowl' : 'Requested'}</h3>${color(c).toUpperCase()}</div>`,
      )
      .join('');
    return frame(
      'center results',
      `<header>${leaf}<h1>Your Finishing Touch</h1>${close()}</header>
 <div class="evaluation"><div class="grade"><div class="medal">${r.grade}</div><h2>${r.score} / 100</h2>${r.paid ? customerSheet(r) : pay(r, total)}</div>
 <div class="report">${live ? `<h2 class="did">${services[r.service]}${r.wrongShade ? '<small>Wrong polish shade</small>' : ''}</h2>` : options(services, 'result', r.service)}<div class="compare cream">${[diagrams, sections, comparison][r.service]}</div></div></div>
 ${btn('close', 'Continue ' + icon('arrow'), 'primary')}`,
    );
  }
  function lookBook() {
    const filters = ['All', ...lengths];
    return `<div class="row bookHead"><h2>The Look Book</h2>${options(filters, 'filter', filter + 1)}</div><div class="gallery">${styles.map((name, i) => (filter === -1 || cuts[i] === filter ? btn('style', pic(i) + `<span>${name}</span>`, active(i, selection.style), i) : '')).join('')}</div>`;
  }
  function bookButton() {
    const f = state.front;
    if (f.booking) return `<p>You are booked in for ${services[f.booking.request.service].toLowerCase()}. A stylist will call you over.</p>${btn('cancelBooking', 'Cancel booking')}`;
    if (live && !f.open) return '<p>The salon is closed right now.</p>';
    if (live && f.onDuty - (f.duty ? 1 : 0) < 1) return '<p>No stylist is free to take bookings right now.</p>';
    return btn('request', 'Request service ' + icon('arrow'), 'primary');
  }
  function catalog() {
    const { style, shape, dye, shade, length } = selection;
    const colour = `<h2>The Colour Studio</h2><div class="tiles">${pigments.map((name, i) => btn('dye', `<div class="sample" style="background:${dyes[i]}"></div>${name}`, active(i, dye), i)).join('')}</div>`;
    const nails = `<h2>Nail shape</h2>${shapeGrid()}<h2>Length</h2>${options(lengths, 'length', length)}<h2>Polish colour</h2>${shadeGrid()}`;
    const previews = [
      pic(style),
      `<div class="sample" style="background:${dyes[dye]}"></div>`,
      `<div class="nailshot">${hand({ ...selection, design: -1 })}</div>`,
    ];
    const cost = [prices.cuts[style], prices.dyes[dye], prices.shapes[shape]][tab];
    return `<div class="catalog"><div class="chooser">${[lookBook(), colour, nails][tab]}</div>
 <div class="cream chosen"><small>Selected look</small>${previews[tab]}<h2>${[styles[style], pigments[dye], shapes[shape]][tab]}</h2>
 <p>${[lengths[cuts[style]] + ' length', 'Hair colour', lengths[length] + ' · ' + shades[shade]][tab]}</p>
 <strong class="cost">${money(cost)}</strong>${bookButton()}</div></div>`;
  }
  function portraitCard(p) {
    const safe = typeof p === 'string' && /^(https:\/\/|data:image\/(jpeg|png|webp);base64,)/i.test(p);
    return safe
      ? `<img class="photo" alt="Studio portrait" src="${esc(p)}">`
      : Number.isInteger(p) && p >= 0 && p <= 8
        ? pic(p)
        : `<div class="photo placeholder">${icon('camera')}Studio portrait</div>`;
  }
  function work() {
    if (live && !state.front.hasOwner)
      return `<div class="confirmation">${leaf}<h1>Not hiring yet</h1><p>This salon has no owner to read applications.</p></div>`;
    if (state.submitted)
      return `<div class="confirmation">${leaf}<h1>Application submitted</h1><p>The salon owner can now review your application.</p></div>`;
    return `<div class="work"><div class="cream">${portraitCard(portrait)}${btn('portrait', icon('camera') + ' Take portrait', 'primary')}</div>
 <div><h1>Work Here</h1><label class="row" for="rate">Requested commission <b id="percent">${commission}%</b></label>
 <input id="rate" type="range" min="${prices.commission[0]}" max="${prices.commission[1]}" value="${commission}">
 <label for="note">Experience</label><textarea id="note" maxlength="${prices.noteLength}" placeholder="Tell us about your experience and specialties…">${esc(note)}</textarea>
 <p>Tips are always yours in full.</p>${btn('submit', 'Submit application ' + icon('arrow'), 'primary')}</div></div>`;
  }
  function hire() {
    const heads = [state.applicants.length + ' pending', (state.front.team || []).length + ' on the team', 'Last 14 days'];
    return `<div class="row"><h2>${['Applications', 'The Team', 'Earnings'][hireTab]}</h2><div class="row"><span>${heads[hireTab]}</span>${options(['Applications', 'Team', 'Earnings'], 'hireTab', hireTab)}</div></div>${[applications, team, earnings][hireTab]()}`;
  }
  function applications() {
    return `<div class="applicants">${state.applicants.map((a, i) => `<article class="cream">${portraitCard(a.portrait)}<div><h2>${esc(a.name)}</h2><b>${esc(a.commission)}% commission</b><p>${esc(a.note)}</p><div class="actions">${btn('reject', 'Decline', '', i)}${btn('hire', 'Hire ' + icon('check'), 'primary', i)}</div></div></article>`).join('') || '<p>No pending applications.</p>'}</div>`;
  }
  const skillNames = ['Colouring', 'Cutting', 'Styling', 'Manicure'];
  const skillBars = (list) =>
    `<div class="skills">${skillNames.map((n, k) => `<div><span>${n}</span>${meter(list[k][1])}<b>Lv ${list[k][0]}</b></div>`).join('')}</div>`;
  function team() {
    return `<div class="applicants team">${(state.front.team || [])
      .map(
        (m, i) =>
          `<article class="cream">${portraitCard(m.portrait)}<div><h2>${esc(m.name)}</h2><p>${m.owner ? 'Owner' : esc(m.percent) + '% commission'} · ${esc(m.served)} served · ${m.duty ? 'On shift' : 'Off shift'}</p>${skillBars(m.skills)}${m.owner ? '' : `<div class="actions">${btn('fire', 'Let go', '', i)}</div>`}</div></article>`,
      )
      .join('')}</div>`;
  }
  // Fourteen days ending today. Days without income arrive as gaps.
  function earnings() {
    const r = state.report;
    if (!r) return '<p class="wait">Opening the books…</p>';
    const by = Object.fromEntries(r.days.map((d) => [d.day, Number(d.amount)])),
      end = Date.parse(r.today + 'T12:00:00Z');
    const days = Array.from({ length: 14 }, (_, i) => new Date(end - (13 - i) * 864e5).toISOString().slice(0, 10));
    const max = Math.max(1, ...days.map((d) => by[d] || 0)),
      total = days.reduce((n, d) => n + (by[d] || 0), 0);
    const top = days.findIndex((d) => (by[d] || 0) === max);
    const kinds = { service: 'Service', tip: 'Tip', owner: "Owner's share", machine: 'Nail Art Studio' };
    return `<div class="books"><div class="takings"><div class="row"><strong>${money(total)}</strong><p>Paid to you, tips included</p></div>
 <div class="bars">${days.map((d, i) => `<div title="${d.slice(8)}/${d.slice(5, 7)} · ${money(by[d] || 0)}"><u><i style="height:${((by[d] || 0) / max) * 100}%">${i === top && max > 1 ? `<b>${money(max)}</b>` : ''}</i></u><span>${d.slice(8)}</span></div>`).join('')}</div>
 <table><tr><th>Staff</th><th>Services</th><th>Commission</th><th>Tips</th></tr>${r.pay.map((p) => `<tr><td>${esc(p.name)}</td><td>${esc(p.n)}</td><td>${money(p.share)}</td><td>${money(p.tips)}</td></tr>`).join('')}</table></div>
 <div class="log"><h3>Ledger</h3>${r.log.map((l) => `<div class="row"><div><b>${esc(l.name)}</b><p>${kinds[l.kind] || ''}${l.service ? ' · ' + { nails: 'Manicure', cut: 'Haircut', dye: 'Hair colour' }[l.service] : ''}</p></div><div><b>${money(l.amount)}</b><p>${Number(l.paid) ? esc(l.at) : 'Waiting for login'}</p></div></div>`).join('') || '<p>Nothing yet.</p>'}</div></div>`;
  }
  // Staff start here: clock in, take bookings, see your skills.
  function frontDesk() {
    const f = state.front,
      me = (f.team || []).find((m) => m.you);
    const wants = (q) => [`${shapes[q.shape]} nails, ${shades[q.shade]}`, styles[q.style], pigments[q.dye] + ' hair'][q.service];
    return `<div class="catalog"><div class="chooser"><div class="row"><h2>Bookings</h2><span>${(f.bookings || []).length} waiting</span></div>
 <div class="queue">${(f.bookings || []).map((b, i) => `<div class="product booking"><div><b>${esc(b.name)}</b><p>${services[b.request.service]} · ${esc(wants(b.request))}</p></div><strong>${money(b.price)}</strong>${btn('acceptBooking', 'Take booking ' + icon('arrow'), 'primary', i)}</div>`).join('') || `<p>${f.duty ? 'No bookings right now. Walk-ins wait in the seats by the door.' : 'Clock in to see who is waiting.'}</p>`}</div></div>
 <div class="cream chosen shiftCard"><small>${f.duty ? 'On shift' : 'Off shift'}</small><h2>${me ? esc(me.name) : 'Welcome'}</h2><p>${f.percent === 100 ? 'You keep your services in full' : esc(f.percent) + '% commission, plus all of your tips'}</p>
 ${me ? skillBars(me.skills) : ''}<p>The sign on the door says ${f.open ? 'OPEN' : 'CLOSED'}. ${f.onDuty === 1 ? '1 person is' : esc(f.onDuty) + ' people are'} on shift.</p>${btn('clock', f.duty ? 'Clock out' : 'Clock in ' + icon('arrow'), f.duty ? '' : 'primary')}</div></div>`;
  }
  const bottleCost = (i) => (i < 13 ? prices.dyePrice : prices.polishPrice);
  function inventory() {
    const products = [...pigments, ...shades],
      colors = [...dyes, ...polish],
      f = state.front,
      d = f.deliveries;
    const count = picks.reduce((a, n) => a + n, 0),
      total = picks.reduce((a, n, i) => a + n * bottleCost(i), 0);
    const coming = d && (d.kerb ? `${d.kerb} bottles are outside by the door` : d.road ? `${d.road} bottles are on the road` : '');
    return `<div class="row"><h2>Inventory</h2><div class="row"><span>${coming || (f.canOrder ? 'Click a product to add a bottle' : 'Only the owner can order')}</span>${f.canOrder ? btn('low', 'Add what is low') + btn('cart', icon('cart') + ' Order Supply Truck' + (count ? ` · ${count}` : ''), 'primary') : ''}</div></div>
 <div class="products">${products
   .map((p, i) => {
     const n = state.stock[i],
       body = `<i style="background:${colors[i]}"></i><div><small>${i < 13 ? 'Dye' : 'Polish'}</small>${p}${meter(n * 20, n < 2)}</div><b class="${n ? '' : 'danger'}">${n}/5<em>${state.spare[i]} spare</em>${picks[i] ? `<mark>+${picks[i]}</mark>` : ''}</b>`;
     return f.canOrder ? btn('pick', body, 'product', i) : `<div class="product">${body}</div>`;
   })
   .join('')}</div>
 ${cart ? `<div class="scrim"><div class="cream confirm"><h2>Vanity Salon Supply</h2><p>${count ? `${count} ${count === 1 ? 'bottle' : 'bottles'} for ${money(total)}. The truck leaves the crate by your door.` : 'Nothing picked yet. Click products to add bottles.'}</p><div class="actions">${btn('cart', 'Back')}${count ? btn('emptyCart', 'Clear') + btn('order', 'Confirm order', 'primary') : ''}</div></div></div>` : ''}`;
  }
  // Staff see the front desk and stock instead of the application form. Hire is the owner's.
  function tabOpen(i) {
    const staff = !!state.front.staff;
    return i < 3 || (i === 3 ? !staff || !live : i === 4 ? state.owner : staff);
  }
  function desk() {
    return frame(
      'center desk',
      `<header class="row"><h1>${leaf} Reception</h1>${close()}</header>
 <nav>${[6, 0, 1, 2, 3, 4, 5].map((i) => (tabOpen(i) ? btn('tab', icon(['cut', 'drop', 'nail', 'bag', 'people', 'box', 'clock'][i]) + tabs[i], active(i, tab), i) : '')).join('')}</nav>
 <div class="page">${[catalog, catalog, catalog, work, hire, inventory, frontDesk][tab]()}</div>`,
    );
  }
  function dev() {
    let extra = '';
    if (screen === 'consult')
      extra =
        options(services, 'service', state.request.service) +
        btn('mood', 'Mood · ' + moods[state.request.mood]);
    if (screen === 'manicure') extra = btn('nextStep', 'Advance step') + btn('count', 'Next nail');
    if (screen === 'cut')
      extra = btn('nextCut', 'Next style') + sides.map((n, i) => btn('trim', 'Trim ' + n, '', i)).join('');
    if (screen === 'colour') extra = btn('progress', 'Next: ' + (state.progress.label === 'Rinsed' ? 'mix' : 'reveal')) + btn('brush', 'Do some more');
    if (screen === 'desk') extra = btn('demoReset', 'Reset applications & stock');
    if (screen === 'results') extra = btn('grade', 'Next grade');
    return `<aside class="dev">${
      devOpen
        ? `<div class="devMenu">${Object.entries(screens)
            .map(([key, label], i) => btn('screen', `<kbd>${i + 1}</kbd>${label}`, active(screen, key), key))
            .join('')}${extra ? '<div class="extra">' + extra + '</div>' : ''}</div>`
        : ''
    }${btn('menu', icon(devOpen ? 'close' : 'grid') + ' Preview', 'toggle')}</aside>`;
  }
  function resize() {
    stage.style.setProperty('--scale', Math.min(innerWidth / 1920, innerHeight / 1080));
  }
  function render() {
    uid = 0;
    const scrolled = [...view.querySelectorAll('.applicants,.log,.queue')].map((e) => e.scrollTop);
    const pages = { shift: hud, consult, manicure, mix, cut, results, desk, kiosk, colour };
    view.innerHTML =
      (shiftOn && ['consult', 'cut', 'mix', 'colour'].includes(screen) ? hud() : '') + (pages[screen]?.() || '');
    view.querySelectorAll('.applicants,.log,.queue').forEach((e, i) => (e.scrollTop = scrolled[i] || 0));
    document.body.classList.toggle('focus', ['kiosk', 'results', 'desk'].includes(screen));
    if (!live) {
      window.dispatchEvent(new CustomEvent('salon:screen', { detail: screen }));
      stage.querySelector('.dev')?.remove();
      stage.insertAdjacentHTML('beforeend', dev());
    }
  }
  function show(key) {
    screen = key;
    zoom = cart = devOpen = false;
    document.querySelector('#toast').classList.remove('show');
    render();
  }
  function toast(message) {
    const node = document.querySelector('#toast');
    node.textContent = message;
    node.classList.add('show');
    clearTimeout(toastId);
    toastId = setTimeout(() => node.classList.remove('show'), 2800);
  }
  // NUI callbacks return {ok:true, data?:<state patch>, message?:string} or {ok:false,error:string}.
  let epoch = 0;
  async function send(action, payload = {}, success = '', demo = () => {}) {
    if (busy) return;
    if (!live) {
      demo();
      render();
      if (success) toast(success);
      return;
    }
    const version = epoch;
    busy = true;
    const controller = new AbortController(),
      timeout = setTimeout(() => controller.abort(), 9000);
    try {
      const res = await fetch('https://' + GetParentResourceName() + '/' + action, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json; charset=UTF-8' },
        body: JSON.stringify(payload),
        signal: controller.signal,
      });
      if (!res.ok) throw Error('Salon request failed.');
      const reply = await res.json();
      if (version !== epoch) return;
      if (!reply || reply.ok === false) throw Error(reply?.error || 'Request declined.');
      if (reply.data) patch(reply.data);
      if (action === 'close') show('');
      else {
        render();
        if (reply.message || success) toast(reply.message || success);
      }
    } catch (e) {
      if (version === epoch) toast(e.name === 'AbortError' ? 'No response from the salon.' : e.message);
    } finally {
      clearTimeout(timeout);
      if (version === epoch) busy = false;
    }
  }
  function cleanNum(v, cap) {
    return Math.round(clamp(v, 0, cap));
  }
  function patch(data) {
    if (!data || typeof data !== 'object') return;
    const list = (v, n, cap) => (Array.isArray(v) && v.length === n ? v.map((x) => cleanNum(x, cap)) : null);
    const fields = (obj, src, rules) => {
      for (const [key, cap] of Object.entries(rules))
        if (src?.[key] != null) obj[key] = cleanNum(src[key], cap);
    };
    const r = state.result,
      h = state.shift,
      b = state.bowl;
    if (data.shift) {
      const now = Math.floor(h.seconds + (h.running ? (Date.now() - start) / 1000 : 0));
      h.seconds = now;
      start = Date.now();
      fields(h, data.shift, { seconds: 1e8, served: 1e6, clean: 100 });
      if (data.shift.rating != null) h.rating = clamp(data.shift.rating, 0, 5);
      if (data.shift.revenue != null) h.revenue = clamp(data.shift.revenue, 0, 1e9);
      if (typeof data.shift === 'object' && 'running' in data.shift) h.running = !!data.shift.running;
    }
    const limits = { shape: 4, shade: 11, style: 6, length: 2, dye: 12, service: 2, mood: 4 };
    fields(state.request, data.request, limits);
    fields(selection, data.selection, limits);
    if (data.selection) selection.own = false;
    if (data.selection?.design != null) selection.design = Math.round(clamp(data.selection.design, -1, 11));
    if (data.request?.client != null) state.request.client = String(data.request.client).slice(0, 50);
    fields(state.mani, data.mani, { step: 7, count: 10 });
    state.stock = list(data.stock, 25, 5) || state.stock;
    state.remaining = list(data.remaining, 3, 100) || state.remaining;
    if (data.bowl && typeof data.bowl === 'object') {
      if (Array.isArray(data.bowl.drops)) b.drops = data.bowl.drops.map((i) => cleanNum(i, 12));
      if ('colour' in data.bowl) b.colour = data.bowl.colour ? color(data.bowl.colour) : null;
      if ('test' in data.bowl) b.test = data.bowl.test ? color(data.bowl.test) : null;
      if ('whisked' in data.bowl) b.whisked = !!data.bowl.whisked;
    }
    if (data.result) {
      const o = data.result;
      fields(r, o, { service: 2, score: 100 });
      if (o.percent != null) r.percent = clamp(o.percent, 60, 100);
      for (const k of ['base', 'tip']) if (o[k] != null) r[k] = clamp(o[k], 0, 1e9);
      if (o.score != null)
        r.grade = r.score >= 90 ? 'A' : r.score >= 80 ? 'B' : r.score >= 70 ? 'C' : r.score >= 60 ? 'D' : 'F';
      if (typeof o.grade === 'string' && /^[A-F]$/.test(o.grade)) r.grade = o.grade;
      r.sections = list(o.sections, 3, 100) || r.sections;
      r.nails = list(o.nails, 10, 100) || r.nails;
      if (o.mixed) r.mixed = color(o.mixed);
      for (const k of ['share', 'earned', 'refund', 'paid']) if (k in o) r[k] = clamp(o[k], 0, 1e9);
      if ('tips' in o) r.tips = Array.isArray(o.tips) ? o.tips.map((n) => clamp(n, 0, 1e6)) : null;
      if ('wrongShade' in o) r.wrongShade = !!o.wrongShade;
    }
    if ('owner' in data) state.owner = !!data.owner;
    if ('portrait' in data) portrait = data.portrait === false ? null : data.portrait;
    if ('submitted' in data) state.submitted = !!data.submitted;
    if (Array.isArray(data.applicants))
      state.applicants = data.applicants.filter((a) => a && typeof a === 'object');
    if ('shiftOn' in data) shiftOn = !!data.shiftOn;
    if (data.tab != null) tab = cleanNum(data.tab, 6);
    if (data.front && typeof data.front === 'object') state.front = data.front;
    if (data.report && typeof data.report === 'object') state.report = data.report;
    if (data.price != null) state.price = clamp(data.price, 0, 1e9);
    if (data.progress) state.progress = { label: String(data.progress.label || ''), value: cleanNum(data.progress.value, 100) };
    state.spare = list(data.spare, 25, 1e6) || state.spare;
    if (!tabOpen(tab)) tab = 0;
    if (filter !== -1 && cuts[selection.style] !== filter) filter = -1;
  }
  window.addEventListener('message', ({ data: m }) => {
    if (!m || !['open', 'update', 'close', 'toast'].includes(m.action)) return;
    if (m.action === 'toast') return toast(String(m.message || ''));
    if (m.action === 'close') {
      epoch++;
      busy = false;
      shiftOn = false;
      return show('');
    }
    if (m.action === 'open' && !Object.prototype.hasOwnProperty.call(screens, m.screen)) return;
    if (m.action === 'open') {
      epoch++;
      busy = false;
      if (m.screen === 'desk') {
        tab = hireTab = 0;
        picks.fill(0);
        state.report = null;
        filter = -1;
      }
    }
    patch(m.data);
    if (m.action === 'open') show(m.screen);
    else {
      // A redraw between press and release would swallow the click, so it waits.
      if (pressing) return void (stale = true);
      // Preserve keyboard focus and cursor during background updates.
      const el = document.activeElement,
        pos = el.selectionStart;
      render();
      if (el.id === 'note' || el.id === 'rate') {
        const replacement = document.getElementById(el.id);
        replacement?.focus();
        if (el.id === 'note') replacement?.setSelectionRange(pos, pos);
      }
    }
  });

  /** The custom designer draws over this screen and hands back ten nails. */
  function designer() {
    const { shape, shade } = selection,
      again = () => screen === 'kiosk' && render();
    Studio.open({
      outline: 'M1 63' + tips[shape] + 'C49 97 1 97 1 63Z', colour: polish[shade], hosts: prices.pictureHosts, pictures: prices.pictureHosts.length > 0,
      nail: (picture) => nail(shape, polish[shade], -1, picture), late: again,
      closed: (ok) => {
        if (ok) Object.assign(selection, { own: Studio.any(), design: -1 });
        again();
      },
    });
  }
  let packing = false;
  async function printNails() {
    if (packing) return;
    const { shape, shade, design, own } = selection, version = epoch;
    packing = true;
    try {
      const sheet = own ? await Studio.sheet(polish[shade]) : undefined;
      if (version === epoch) await send('printNails', { shape, shade, design, own: sheet }, 'Hands in. Printing now.');
    } catch (e) {
      if (version === epoch) toast(e.message);
    } finally {
      packing = false;
    }
  }
  function closeView() {
    if (cart) {
      cart = false;
      return render();
    }
    if (!live) return show('');
    epoch++;
    busy = false;
    send('close', { screen });
  }
  window.addEventListener('pointerdown', () => (pressing = true), true);
  for (const type of ['pointerup', 'pointercancel', 'blur'])
    window.addEventListener(type, () => {
      pressing = false;
      if (stale) setTimeout(() => ((stale = false), render()));
    });
  stage.addEventListener('input', ({ target: t }) => {
    if (t.id === 'rate') {
      commission = Number(t.value);
      document.querySelector('#percent').textContent = commission + '%';
    }
    if (t.id === 'note') note = t.value;
  });
  stage.addEventListener('click', (event) => {
    const button = event.target.closest('button[data-action]');
    if (!button) return;
    const { action: a, val } = button.dataset,
      i = Number(val),
      r = state.request,
      b = state.bowl;
    if (a === 'close') return closeView();
    if (busy) return;
    if (Object.prototype.hasOwnProperty.call(initial, a)) {
      selection[a] = a === 'design' && selection.design === i ? -1 : i;
      if (a === 'design') selection.own = false;
      return render();
    }
    switch (a) {
      case 'menu':
        devOpen = !devOpen;
        break;
      case 'screen':
        return show(val);
      case 'service':
        r.service = i;
        break;
      case 'mood':
        r.mood = (r.mood + 1) % 5;
        break;
      case 'nextStep':
        state.mani.step = (state.mani.step + 1) % 8;
        state.mani.count = 0;
        break;
      case 'count':
        state.mani.count = (state.mani.count + 1) % 11;
        break;
      case 'brush':
        state.progress.value = Math.min(100, state.progress.value + 20);
        break;
      case 'progress':
        if (state.progress.label !== 'Rinsed') return show('results');
        state.progress = { label: 'Covered', value: 0 };
        return show('mix');
      case 'nextCut':
        r.style = (r.style + 1) % 7;
        state.remaining = [80, 90, 70];
        break;
      case 'trim':
        state.remaining[i] = Math.max(0, state.remaining[i] - 10);
        break;
      case 'grade': {
        const score = state.result.score <= 50 ? 100 : state.result.score - 10;
        patch({ result: { score, percent: Math.max(60, score) } });
        break;
      }
      case 'demoReset':
        state.applicants = structuredClone(sample.applicants);
        state.stock = [...sample.stock];
        state.submitted = false;
        break;
      case 'reset':
        selection = { ...initial };
        zoom = false;
        break;
      case 'clearArt':
        selection.design = -1;
        selection.own = false;
        break;
      case 'studio':
        return designer();
      case 'zoom':
        zoom = !zoom;
        break;
      case 'print':
        return printNails();
      case 'accept':
        return send('accept', {}, '', () => show(['manicure', 'cut', 'colour'][r.service]));
      case 'decline':
        return send('decline', {}, 'Consultation declined', () => show('shift'));
      case 'result':
        state.result.service = i;
        break;
      case 'tab':
        tab = i;
        cart = false;
        // The headshot is taken as soon as the form opens.
        if (live && i === 3 && portrait == null && !state.submitted && state.front.hasOwner) send('takePortrait');
        break;
      case 'hireTab':
        hireTab = i;
        if (live && i === 2) send('report');
        break;
      case 'tip':
        return send('tip', { amount: i }, 'Thank you', () => Object.assign(state.result, { tips: null, tip: i }));
      case 'clock':
        return send('clock', {}, '', () => (state.front.duty = !state.front.duty));
      case 'acceptBooking':
        return send('acceptBooking', { id: state.front.bookings[i].id }, '', () => {
          Object.assign(r, initial, state.front.bookings[i].request);
          show(['manicure', 'cut', 'colour'][r.service]);
        });
      case 'cancelBooking':
        return send('cancelBooking', {}, 'Booking cancelled and refunded', () => (state.front.booking = false));
      case 'fire':
        return send('fire', { id: state.front.team[i].identifier }, '', () => state.front.team.splice(i, 1));
      case 'pick':
        if (picks.reduce((a, n) => a + n, 0) >= prices.maxOrder) return toast(`One truck holds ${prices.maxOrder} bottles.`);
        picks[i]++;
        break;
      case 'low':
        state.stock.forEach((n, k) => (picks[k] = Math.max(picks[k], n < 3 && !state.spare[k] ? 1 : 0)));
        if (!picks.some(Boolean)) return toast('Everything low already has a spare.');
        break;
      case 'emptyCart':
        picks.fill(0);
        break;
      case 'filter':
        filter = i - 1;
        if (filter !== -1 && cuts[selection.style] !== filter) selection.style = cuts.indexOf(filter);
        break;
      case 'request': {
        const request = { ...selection, design: -1, service: [1, 2, 0][tab] };
        return send('requestService', request, 'Service requested', () => {
          state.front.booking = { price: 0, request };
        });
      }
      case 'portrait':
        return send('takePortrait', {}, 'Portrait captured', () => (portrait = portrait === 7 ? 8 : 7));
      case 'submit':
        if (portrait == null) return toast('Take a studio portrait first.');
        if (!note.trim()) return toast('Add a short experience note.');
        return send('applyJob', { commission, note: note.trim() }, 'Application submitted', () => {
          state.submitted = true;
          state.applicants.unshift({ id: 3, name: 'You', commission, note, portrait });
        });
      case 'hire':
      case 'reject':
        return send(
          a === 'hire' ? 'hire' : 'declineApplicant',
          { id: state.applicants[i].id },
          a === 'hire' ? 'Applicant hired' : 'Application declined',
          () => state.applicants.splice(i, 1),
        );
      case 'cart':
        cart = !cart;
        break;
      case 'order': {
        cart = false;
        const quantities = [...picks];
        picks.fill(0);
        return send('orderSupply', { quantities }, 'Supply truck ordered', () => {
          state.front.deliveries = { road: quantities.reduce((a, n) => a + n, 0), kerb: 0 };
        });
      }
      case 'add':
        return send('addPigment', { id: i }, '', () => {
          state.stock[i]--;
          b.drops.push(i);
          b.whisked = false;
          b.test = null;
        });
      case 'swap':
        return send('swapBottle', { id: i }, 'Bottle replaced', () => (state.stock[i] = 5));
      case 'restock':
        return send('restock', {}, 'Pigments restocked', () => state.stock.fill(5, 0, 13));
      case 'empty':
        return send('clearBowl', {}, '', () => Object.assign(b, { drops: [], whisked: false, test: null }));
      case 'whisk':
        if (!b.drops.length) return toast('Add pigment to the bowl first.');
        return send('whisk', {}, '', () => (b.whisked = true));
      case 'test':
        if (!b.whisked) return toast('Whisk the bowl before testing.');
        return send('strandTest', {}, '', () => (b.test = blend()));
      case 'apply':
        if (!b.test) return toast('Test a strand first.');
        return send('applyColour', {}, '', () => {
          patch({ result: { mixed: b.test, service: 2, score: b.test === dyes[r.dye] ? 100 : 83 } });
          state.progress = { label: 'Covered', value: 0 };
          show('colour');
        });
    }
    render();
  });
  window.addEventListener('keydown', (e) => {
    if (e.key === 'Escape' && screen) {
      e.preventDefault();
      closeView();
    }
    if (!live && !e.target.matches('input,textarea') && /^[1-9]$/.test(e.key))
      show(Object.keys(screens)[Number(e.key) - 1]);
  });
  window.addEventListener('resize', resize);
  if (!live) document.body.classList.add('browser');
  setInterval(() => {
    const t = view.querySelector('time');
    if (t) t.textContent = timeText();
  }, 500);
  if (!live)
    setInterval(() => {
      if (screen === 'consult' && !devOpen) {
        state.request.mood = (state.request.mood + 1) % 5;
        render();
      }
    }, 6000);
  // In game the resource decides every name, colour and price. Sent once, at the start.
  function loadCatalog(c) {
    const fill = (list, from) => list.splice(0, list.length, ...from);
    const names = (from) => from.map((x) => String(x.name));
    fill(pigments, names(c.dyes));
    fill(dyes, c.dyes.map((x) => color(x.hex)));
    fill(shades, names(c.polishes));
    fill(polish, c.polishes.map((x) => color(x.hex)));
    fill(styles, names(c.cuts));
    fill(cuts, c.cuts.map((x) => x.size));
    fill(shapes, names(c.shapes));
    fill(art, names(c.designs));
    for (const [to, from] of [['cuts', c.cuts], ['dyes', c.dyes], ['shapes', c.shapes]]) fill(prices[to], from.map((x) => x.price));
    prices.custom = c.custom || 0;
    prices.pictureHosts = Array.isArray(c.pictureHosts) ? c.pictureHosts : [];
    for (const k of ['plain', 'design', 'dyePrice', 'polishPrice', 'maxOrder', 'commission', 'noteLength']) prices[k] = c[k];
  }
  async function hello() {
    for (;;) {
      try {
        const res = await fetch('https://' + GetParentResourceName() + '/ready', { method: 'POST', body: '{}' });
        return loadCatalog((await res.json()).data.catalog);
      } catch {
        await new Promise((next) => setTimeout(next, 500));
      }
    }
  }
  if (live) hello();
  resize();
  render();
})();
