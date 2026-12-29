// Every illustration in the interface: nails, designs, hands and hairstyles.
// Pure functions that return SVG markup, so previews are always live.
const Art = (() => {
  const rgb = (c, k = 1) => `rgb(${c.map((v) => Math.round(Math.min(255, v * k))).join(',')})`;
  const mixTo = (c, t, k) => c.map((v, i) => v + (t[i] - v) * k);
  let uid = 0;

  // Same table as Logic.nailProfile, so a preview matches the nail drawn in game.
  const V = [0, 0.12, 0.4, 0.6, 0.78, 0.92, 1];
  const PROFILE = {
    square: [0.8, 1, 1, 1, 1, 0.99, 0.94],
    round: [0.8, 1, 1, 1, 0.93, 0.66, 0.22],
    almond: [0.8, 1, 1, 0.9, 0.68, 0.4, 0.08],
    coffin: [0.8, 1, 1, 0.86, 0.68, 0.54, 0.46],
    stiletto: [0.8, 1, 0.94, 0.7, 0.42, 0.17, 0.02],
  };

  /** Outline with the cuticle at y = 0 and the tip at y = -h, centred on x = 0. */
  function nailPath(shape, w, h) {
    const p = PROFILE[shape] || PROFILE.round;
    const pt = (i, side) => [side * (w / 2) * p[i], -h * V[i]];
    const left = V.map((_, i) => pt(i, -1));
    const right = V.map((_, i) => pt(i, 1)).reverse();
    const smooth = (pts) => {
      let d = '';
      for (let i = 1; i < pts.length; i++) {
        const [x0, y0] = pts[Math.max(0, i - 2)], [x1, y1] = pts[i - 1], [x2, y2] = pts[i], [x3, y3] = pts[Math.min(pts.length - 1, i + 1)];
        d += `C${x1 + (x2 - x0) / 6},${y1 + (y2 - y0) / 6} ${x2 - (x3 - x1) / 6},${y2 - (y3 - y1) / 6} ${x2},${y2}`;
      }
      return d;
    };
    const tip = right[0];
    return `M${left[0]}${smooth(left)}L${tip}${smooth(right)}Q0,${h * 0.07} ${left[0]}Z`;
  }

  // Designs are drawn in a 100 x 200 box, tip at the top. The PNGs used on the
  // in-game nails are rendered from these same functions (tools/textures.mjs).
  const heart = (x, y, s, f) => `<path transform="translate(${x} ${y}) scale(${s})" d="M0,6C-10,-2 -9,-10 -4,-10C-1,-10 0,-7 0,-6C0,-7 1,-10 4,-10C9,-10 10,-2 0,6Z" fill="${f}"/>`;
  const star = (x, y, r, f, n = 5) => {
    let d = '';
    for (let i = 0; i < n * 2; i++) { const a = -Math.PI / 2 + (i * Math.PI) / n, q = i % 2 ? r * 0.42 : r; d += `${i ? 'L' : 'M'}${(x + Math.cos(a) * q).toFixed(1)},${(y + Math.sin(a) * q).toFixed(1)}`; }
    return `<path d="${d}Z" fill="${f}"/>`;
  };
  const petals = (x, y, r, n, f, c) => Array.from({ length: n }, (_, i) => `<ellipse cx="${x}" cy="${y - r}" rx="${r * 0.48}" ry="${r * 0.82}" fill="${f}" transform="rotate(${(360 / n) * i} ${x} ${y})"/>`).join('') + `<circle cx="${x}" cy="${y}" r="${r * 0.5}" fill="${c}"/>`;
  const rand = (seed) => () => ((seed = (seed * 16807) % 2147483647) / 2147483647);
  const DESIGN = {
    none: () => '',
    french: () => '<path d="M-5,-5H105V52Q50,84 -5,52Z" fill="#fffaf5"/><path d="M-5,52Q50,84 105,52" fill="none" stroke="#e7d9cc" stroke-width="2"/>',
    glitter: () => { const r = rand(7); return Array.from({ length: 210 }, () => { const y = Math.pow(r(), 1.8) * 170; const s = 1.5 + r() * 4.2; return `<rect width="${s.toFixed(1)}" height="${s.toFixed(1)}" transform="translate(${(r() * 100).toFixed(1)} ${y.toFixed(1)}) rotate(${(r() * 90).toFixed(0)})" fill="${['#ffe39a', '#e0a83a', '#fff4cf', '#c98a22'][Math.floor(r() * 4)]}"/>`; }).join(''); },
    hearts: () => heart(50, 48, 2.3, '#fff') + heart(26, 96, 1.4, '#ffd7e2') + heart(74, 110, 1.7, '#fff') + heart(44, 150, 1.5, '#ffd7e2'),
    starry: () => star(50, 50, 19, '#fff3c4') + star(24, 98, 10, '#fff') + star(76, 94, 8, '#fff') + star(58, 136, 13, '#fff3c4') + star(26, 158, 7, '#fff') + '<circle cx="82" cy="28" r="3" fill="#fff"/><circle cx="18" cy="40" r="3" fill="#fff"/><circle cx="82" cy="160" r="3" fill="#fff"/>',
    daisies: () => petals(52, 52, 18, 8, '#fff', '#f5b82e') + petals(26, 112, 13, 8, '#fff', '#f5b82e') + petals(74, 138, 15, 8, '#fff', '#f5b82e'),
    butterfly: () => '<g transform="translate(50 78)"><path d="M0,0C-14,-40 -46,-36 -40,-10C-38,2 -16,4 0,2ZM0,0C14,-40 46,-36 40,-10C38,2 16,4 0,2Z" fill="#8fd4f2" stroke="#1b2a3a" stroke-width="4"/><path d="M0,2C-18,4 -34,14 -26,30C-20,40 -4,24 0,6ZM0,2C18,4 34,14 26,30C20,40 4,24 0,6Z" fill="#cdeefc" stroke="#1b2a3a" stroke-width="4"/><path d="M0,-12V24" stroke="#1b2a3a" stroke-width="5" stroke-linecap="round"/><path d="M0,-12Q-4,-28 -12,-32M0,-12Q4,-28 12,-32" fill="none" stroke="#1b2a3a" stroke-width="2.5"/></g>',
    cherries: () => '<path d="M34,100Q40,60 62,42Q66,72 68,106" fill="none" stroke="#2e6b34" stroke-width="4.5"/><path d="M62,42Q84,30 92,48Q74,58 62,42Z" fill="#4c9a4f"/><circle cx="33" cy="112" r="17" fill="#d5162c"/><circle cx="69" cy="120" r="17" fill="#d5162c"/><circle cx="27" cy="106" r="5" fill="#ff9aa6"/><circle cx="63" cy="114" r="5" fill="#ff9aa6"/>',
    smiley: () => '<circle cx="50" cy="78" r="31" fill="#ffd447" stroke="#3a2a10" stroke-width="3.5"/><ellipse cx="39" cy="70" rx="4" ry="7" fill="#3a2a10"/><ellipse cx="61" cy="70" rx="4" ry="7" fill="#3a2a10"/><path d="M32,84Q50,106 68,84" fill="none" stroke="#3a2a10" stroke-width="4" stroke-linecap="round"/>',
    polka: () => { let o = ''; for (let r = 0; r < 8; r++) for (let c = 0; c < 4; c++) o += `<circle cx="${c * 30 + (r % 2 ? 20 : 5)}" cy="${r * 26 + 12}" r="6.5" fill="#fff"/>`; return o; },
    leopard: () => { const r = rand(23); let o = ''; for (let y = 0; y < 8; y++) for (let x = 0; x < 4; x++) { const cx = x * 30 + (y % 2 ? 18 : 4) + r() * 6, cy = y * 26 + 10 + r() * 6, a = r() * 360; o += `<g transform="translate(${cx.toFixed(1)} ${cy.toFixed(1)}) rotate(${a.toFixed(0)})"><ellipse rx="8" ry="6.5" fill="#b5713a"/><path d="M-9,-2A9.5,8 0 0 1 4,-8M9,1A9.5,8 0 0 1 -4,8" fill="none" stroke="#24140d" stroke-width="5" stroke-linecap="round"/></g>`; } return o; },
    checkerboard: () => { let o = ''; for (let y = 0; y < 10; y++) for (let x = 0; x < 5; x++) if ((x + y) % 2) o += `<rect x="${x * 20}" y="${y * 20}" width="20" height="20" fill="#fff"/>`; return o; },
    swirl: () => [-20, 18, 56, 94].map((x) => `<path d="M${x},-10C${x + 46},30 ${x - 34},70 ${x + 14},112S${x - 20},170 ${x + 26},214" fill="none" stroke="#fff" stroke-width="9"/>`).join(''),
  };

  /** One nail in its own coordinates: cuticle at the origin, tip up. */
  function nail({ shape, colour, design = 'none', w, h, gloss = true }) {
    const id = `n${++uid}`, path = nailPath(shape, w, h);
    return `<clipPath id="${id}"><path d="${path}"/></clipPath><path d="${path}" fill="${rgb(colour)}"/>`
      + `<g clip-path="url(#${id})">${design !== 'none' ? `<svg x="${-w / 2}" y="${-h}" width="${w}" height="${h * 1.04}" viewBox="0 0 100 ${(100 * h) / w}" preserveAspectRatio="xMidYMin slice">${DESIGN[design]()}</svg>` : ''}`
      + (gloss ? `<path d="M${-w * 0.3},${-h * 0.1}C${-w * 0.42},${-h * 0.4} ${-w * 0.36},${-h * 0.66} ${-w * 0.2},${-h * 0.8}" fill="none" stroke="#fff" stroke-opacity=".5" stroke-width="${w * 0.1}" stroke-linecap="round"/>` : '')
      + `<path d="${path}" fill="none" stroke="#000" stroke-opacity=".18" stroke-width="${w * 0.08}"/></g>`;
  }

  /** A single nail as a stand-alone picture, for pickers and cards. */
  function chip(o, cls = '') {
    return `<svg class="${cls}" viewBox="-30 -96 60 104" aria-hidden="true">${nail({ w: 44, h: 88, ...o })}</svg>`;
  }

  // Back of a right hand, thumb on the left. [x, y, angle, length, base, tip width]
  const FINGERS = [[92, 262, -44, 112, 47, 35], [116, 196, -11, 128, 41, 31], [156, 184, -2, 146, 42, 32], [195, 190, 6, 132, 40, 30], [229, 212, 17, 102, 35, 26]];
  /**
   * opts: shape, colour, design, len (mm), skin, mirror, bare
   */
  function hand(opts, cls = '') {
    const o = { shape: 'round', colour: [236, 36, 122], design: 'none', len: 16, skin: [226, 172, 138], ...opts };
    const s = o.skin, id = `h${++uid}`;
    const dark = rgb(mixTo(s, [120, 60, 40], 0.42)), mid = rgb(s), light = rgb(mixTo(s, [255, 236, 220], 0.55));
    const grad = `<linearGradient id="${id}f" x1="0" x2="1"><stop offset="0" stop-color="${dark}"/><stop offset=".26" stop-color="${mid}"/><stop offset=".52" stop-color="${light}"/><stop offset=".78" stop-color="${mid}"/><stop offset="1" stop-color="${dark}"/></linearGradient>`
      + `<linearGradient id="${id}p" x1="0" x2="1" y1=".1" y2="0"><stop offset="0" stop-color="${dark}"/><stop offset=".2" stop-color="${mid}"/><stop offset=".5" stop-color="${light}"/><stop offset=".82" stop-color="${mid}"/><stop offset="1" stop-color="${dark}"/></linearGradient>`
      + `<linearGradient id="${id}m" y1="0" y2="1" x2="0"><stop offset=".72" stop-color="#fff"/><stop offset="1" stop-color="#fff" stop-opacity="0"/></linearGradient><mask id="${id}k"><rect width="320" height="420" fill="url(#${id}m)"/></mask><filter id="${id}b"><feGaussianBlur stdDeviation="5"/></filter>`;
    const crease = (y, w) => `<path d="M${-w * 0.3},${y}Q0,${y - 4} ${w * 0.3},${y}M${-w * 0.24},${y + 5}Q0,${y + 1} ${w * 0.24},${y + 5}" stroke="${dark}" stroke-opacity=".55" stroke-width="1.6" fill="none" stroke-linecap="round"/>`;
    const fingers = FINGERS.map(([x, y, a, l, b, t], i) => {
      const r = t / 2, path = `M${-b / 2},26C${-b / 2 - 1},${-l * 0.3} ${-t / 2 - 2},${-l * 0.45} ${-r},${-l + r}A${r},${r} 0 0 1 ${r},${-l + r}C${t / 2 + 2},${-l * 0.45} ${b / 2 + 1},${-l * 0.3} ${b / 2},26Z`;
      const w = t * 0.74, bed = t * 0.86, h = Math.max(bed * 0.9, (o.len / 16) * bed * 1.42);
      return `<g transform="translate(${x} ${y}) rotate(${a})"><path d="${path}" fill="url(#${id}f)"/>${crease(-l * 0.62, t)}${i ? crease(-l * 0.3, b) : ''}<g transform="translate(0 ${-l + bed + 2})">${o.bare ? nail({ shape: 'round', colour: mixTo(s, [250, 190, 180], 0.6), w, h: bed }) : nail({ shape: o.shape, colour: o.colour, design: o.design, w, h })}</g></g>`;
    });
    const palm = 'M96,206C92,176 108,180 126,184L240,198C256,202 254,226 250,250C244,296 232,322 228,352L226,420H112L110,356C104,330 74,304 70,272C68,248 84,236 96,206Z';
    return `<svg class="${cls}" viewBox="0 0 320 420" aria-hidden="true"><defs>${grad}</defs><g ${o.mirror ? 'transform="translate(320 0) scale(-1 1)"' : ''} mask="url(#${id}k)">`
      + fingers[0] + `<path d="${palm}" fill="url(#${id}p)"/>`
      + `<g filter="url(#${id}b)" opacity=".5"><path d="M128,226L142,330M160,216L164,330M198,220L188,330M230,236L208,330" stroke="${light}" stroke-width="9" fill="none" stroke-linecap="round"/><path d="M144,232L154,320M180,226L177,320M214,234L198,320" stroke="${dark}" stroke-width="6" stroke-opacity=".55" fill="none" stroke-linecap="round"/></g>`
      + fingers.slice(1).join('')
      + '</g></svg>';
  }

  // Hairstyles from behind. len = [left, middle, right] in cm below ear level.
  const STYLE = { daphne: { wave: 5 }, alana: { wave: 7 }, fluffy: { pony: true, wave: 3 }, sienna: { wave: 2 }, short_bob: { tuck: true } };
  function look({ id, len, colour = [70, 46, 34], bg = ['#23282b', '#0e1011'] }, cls = '') {
    const k = `l${++uid}`, st = STYLE[id] || {}, w = st.wave || 0;
    const dark = rgb(colour, 0.5), mid = rgb(colour), light = rgb(mixTo(colour, [255, 226, 200], 0.34));
    const y = (cm) => 104 + cm * 2.75;
    const yl = y(len[0]), ym = y(len[1]), yr = y(len[2]);
    const wob = (t, s) => Math.sin(t * 9 + s) * w;
    const edge = (x, y0, y1, s) => { let d = ''; for (let i = 1; i <= 8; i++) { const t = i / 8; d += `L${(x + wob(t, s)).toFixed(1)},${(y0 + (y1 - y0) * t).toFixed(1)}`; } return d; };
    const inn = st.tuck ? 7 : 0;
    const body = `M100,24C62,24 50,56 51,92${edge(50 + inn, 92, yl, 0)}Q${64 + inn},${yl + 7} 78,${(yl + ym) / 2 + 5}Q100,${ym + 8} 122,${(yr + ym) / 2 + 5}Q${136 - inn},${yr + 7} ${150 - inn},${yr}${edge(150 - inn, yr, 92, 2)}C150,56 138,24 100,24Z`;
    let strands = '';
    for (let i = 0; i <= 22; i++) {
      const t = i / 22, x0 = 100 + (t - 0.5) * 34, x1 = 52 + t * 96, end = t < 0.34 ? yl : t > 0.66 ? yr : ym;
      strands += `<path d="M${x0.toFixed(1)},27C${(x1 * 0.55 + x0 * 0.45).toFixed(1)},44 ${x1.toFixed(1)},64 ${x1.toFixed(1)},96${edge(x1, 96, end - 3, i * 0.35)}" fill="none" stroke="${i % 3 ? dark : light}" stroke-opacity="${i % 3 ? 0.42 : 0.4}" stroke-width="${i % 3 ? 1.5 : 2}"/>`;
    }
    const pony = st.pony ? `<path d="M88,74C70,92 72,128 84,${ym + 26}Q100,${ym + 40} 116,${ym + 26}C128,128 130,92 112,74Z" fill="url(#${k}h)"/>${[-14, -8, -2, 4, 10, 15].map((q, i) => `<path d="M${100 + q * 0.6},80C${100 + q * 1.8},104 ${100 + q * 1.6},128 ${100 + q},${ym + 28 - Math.abs(q)}" fill="none" stroke="${i % 2 ? dark : light}" stroke-opacity=".5" stroke-width="2"/>`).join('')}<rect x="86" y="70" width="28" height="9" rx="4.5" fill="#08AFA2"/>` : '';
    return `<svg class="${cls}" viewBox="0 0 200 270" preserveAspectRatio="xMidYMin slice" aria-hidden="true"><defs><linearGradient id="${k}b" x2="0" y2="1"><stop stop-color="${bg[0]}"/><stop offset="1" stop-color="${bg[1]}"/></linearGradient><linearGradient id="${k}h" x1="0" x2="1"><stop stop-color="${dark}"/><stop offset=".32" stop-color="${mid}"/><stop offset=".5" stop-color="${light}"/><stop offset=".7" stop-color="${mid}"/><stop offset="1" stop-color="${dark}"/></linearGradient><linearGradient id="${k}s" x1="0" x2="1"><stop stop-color="#9c6a4c"/><stop offset=".5" stop-color="#d9a481"/><stop offset="1" stop-color="#9c6a4c"/></linearGradient></defs>`
      + `<rect width="200" height="270" fill="url(#${k}b)"/><path d="M78,104H122V146C126,158 172,160 184,196L190,270H10L16,196C28,160 74,158 78,146Z" fill="url(#${k}s)"/><path d="M12,226C40,214 66,218 100,222S160,214 188,226L192,270H8Z" fill="#2a2f32"/>`
      + `<path d="${body}" fill="url(#${k}h)"/>${strands}${pony}<ellipse cx="88" cy="48" rx="26" ry="9" fill="#fff" opacity=".1" transform="rotate(-18 88 48)"/></svg>`;
  }

  /** A lock of hair in a shade, for colour previews. */
  function lock(colour, cls = '') {
    const k = `c${++uid}`, dark = rgb(colour, 0.55), light = rgb(mixTo(colour, [255, 240, 225], 0.42));
    const lines = Array.from({ length: 17 }, (_, i) => `<path d="M${i * 14 - 40},-10C${i * 14 - 10},50 ${i * 14 - 40},90 ${i * 14 - 4},170" stroke="${i % 3 ? dark : light}" stroke-opacity=".45" stroke-width="${i % 2 ? 2.4 : 3.6}" fill="none"/>`).join('');
    return `<svg class="${cls}" viewBox="0 0 160 160" preserveAspectRatio="xMidYMid slice" aria-hidden="true"><defs><linearGradient id="${k}" x1="0" y1="0" x2="1" y2="1"><stop stop-color="${dark}"/><stop offset=".45" stop-color="${rgb(colour)}"/><stop offset=".56" stop-color="${light}"/><stop offset=".68" stop-color="${rgb(colour)}"/><stop offset="1" stop-color="${dark}"/></linearGradient></defs><rect width="160" height="160" fill="url(#${k})"/>${lines}</svg>`;
  }

  /** Closed-eyed face from above, for lash, brow and facial previews. brow: [[out, up] x3] in mm. */
  function face({ brow, mask, skin = [226, 176, 146] }, cls = '') {
    const k = `f${++uid}`, dark = rgb(mixTo(skin, [120, 62, 44], 0.45)), mid = rgb(skin), light = rgb(mixTo(skin, [255, 238, 226], 0.6));
    const P = brow || [[13, 24], [35, 30], [52, 24]], m = 1.18, bx = (x) => x * m, by = (y) => 150 - y * m;
    const b = (sd) => { const [h, a, t] = P; return `<path d="M${100 + sd * bx(h[0])},${by(h[1]) + 4}Q${100 + sd * bx((h[0] + a[0]) / 2)},${by(a[1]) + 1} ${100 + sd * bx(a[0])},${by(a[1])}Q${100 + sd * bx((a[0] + t[0]) / 2 + 3)},${by(a[1]) + 1} ${100 + sd * bx(t[0])},${by(t[1])}Q${100 + sd * bx((a[0] + t[0]) / 2)},${by(a[1]) + 7} ${100 + sd * bx(a[0])},${by(a[1]) + 6}Q${100 + sd * bx((h[0] + a[0]) / 2)},${by(a[1]) + 9} ${100 + sd * bx(h[0])},${by(h[1]) + 11}Z" fill="#4a2e22" opacity=".9"/>`; };
    const lash = (sd) => { let d = ''; for (let i = 0; i <= 11; i++) { const t = i / 11, x = 100 + sd * (22 + 38 * t), y = 141 + Math.sin(t * Math.PI) * 7; d += `M${x},${y}q${sd * (1 + 3 * t)},${4 + 3 * Math.sin(t * Math.PI)} ${sd * (2 + 6 * t)},${4 + 4 * Math.sin(t * Math.PI)}`; } return `<path d="M${100 + sd * 21},141Q${100 + sd * 42},155 ${100 + sd * 62},141" fill="none" stroke="#2b1a14" stroke-width="2.6" stroke-linecap="round"/><path d="${d}" fill="none" stroke="#2b1a14" stroke-width="1.3" stroke-linecap="round"/><path d="M${100 + sd * 22},133Q${100 + sd * 42},122 ${100 + sd * 61},134" fill="none" stroke="${dark}" stroke-opacity=".5" stroke-width="1.6"/>`; };
    return `<svg class="${cls}" viewBox="0 0 200 250" preserveAspectRatio="xMidYMid slice" aria-hidden="true"><defs><radialGradient id="${k}a" cx=".5" cy=".42" r=".62"><stop stop-color="${light}"/><stop offset=".6" stop-color="${mid}"/><stop offset="1" stop-color="${dark}"/></radialGradient><linearGradient id="${k}b" x2="0" y2="1"><stop stop-color="#23282b"/><stop offset="1" stop-color="#0e1011"/></linearGradient><filter id="${k}s"><feGaussianBlur stdDeviation="5"/></filter></defs><rect width="200" height="250" fill="url(#${k}b)"/>`
      + `<path d="M100,14C38,14 16,66 20,122C8,150 14,214 30,250H170C186,214 192,150 180,122C184,66 162,14 100,14Z" fill="#3a251c"/><path d="M82,214H118V250H82Z" fill="${mid}"/><path d="M100,44C54,44 38,82 40,126C42,172 68,226 100,228C132,226 158,172 160,126C162,82 146,44 100,44Z" fill="url(#${k}a)"/>`
      + (mask ? `<path d="M100,56C62,56 50,84 50,108Q74,98 100,112Q126,98 150,108C150,84 138,56 100,56ZM50,158C56,186 76,216 100,218C124,216 144,186 150,158Q132,166 118,160Q114,182 100,182Q86,182 82,160Q68,166 50,158Z" fill="#5f9f97" opacity=".92"/><path d="M62,72Q100,58 138,72M60,176Q78,206 100,210" stroke="#8fc6be" stroke-width="3" fill="none" opacity=".5" stroke-linecap="round"/>` : `<ellipse cx="62" cy="172" rx="15" ry="9" fill="#e07f72" opacity=".28" filter="url(#${k}s)"/><ellipse cx="138" cy="172" rx="15" ry="9" fill="#e07f72" opacity=".28" filter="url(#${k}s)"/>`)
      + b(-1) + b(1) + lash(-1) + lash(1)
      + `<path d="M94,132Q90,158 88,168Q92,177 100,176Q108,177 112,168" fill="none" stroke="${dark}" stroke-opacity=".6" stroke-width="2" stroke-linecap="round"/><path d="M82,195Q92,189 100,192Q108,189 118,195Q110,206 100,206Q90,206 82,195Z" fill="#b9574f"/><path d="M83,195Q100,199 117,195" stroke="#7d322d" stroke-width="1.5" fill="none"/><path d="M93,201Q100,203 107,201" stroke="#fff" stroke-opacity=".4" stroke-width="2" fill="none" stroke-linecap="round"/></svg>`;
  }

  /** Take-home product bottle. */
  function bottle(colour, i = 0, cls = '') {
    const k = `b${++uid}`, d = rgb(colour, 0.6), l = rgb(mixTo(colour, [255, 255, 255], 0.45));
    const shape = ['M32,58Q32,46 44,44H56Q68,46 68,58V130Q68,138 60,138H40Q32,138 32,130Z', 'M28,74Q28,64 38,64H62Q72,64 72,74V130Q72,138 64,138H36Q28,138 28,130Z', 'M36,62Q36,52 46,50H54Q64,52 64,62V130Q64,138 56,138H44Q36,138 36,130Z'][i % 3], top = [44, 64, 50][i % 3];
    return `<svg class="${cls}" viewBox="0 0 100 150" aria-hidden="true"><defs><linearGradient id="${k}" x2="1"><stop stop-color="${d}"/><stop offset=".3" stop-color="${l}"/><stop offset=".55" stop-color="${rgb(colour)}"/><stop offset="1" stop-color="${d}"/></linearGradient><linearGradient id="${k}c" x2="1"><stop stop-color="#7d5c33"/><stop offset=".35" stop-color="#f1d6a4"/><stop offset="1" stop-color="#8a6637"/></linearGradient></defs><ellipse cx="50" cy="139" rx="30" ry="4" fill="#000" opacity=".35"/><rect x="42" y="${top - 26}" width="16" height="28" rx="3" fill="url(#${k}c)"/><path d="${shape}" fill="url(#${k})"/><rect x="38" y="88" width="24" height="30" rx="2" fill="#fbf8f3" opacity=".94"/><path d="M42,96H58M42,102H53M42,112H50" stroke="${d}" stroke-width="2" stroke-linecap="round"/></svg>`;
  }

  /** Nail file kit: a zip case with two files and a buffer. */
  const kit = () => { const k = `k${++uid}`; return `<svg viewBox="0 0 100 150" aria-hidden="true"><defs><linearGradient id="${k}" x2="1" y2="1"><stop stop-color="#2ccabd"/><stop offset=".5" stop-color="#08afa2"/><stop offset="1" stop-color="#046b63"/></linearGradient></defs><ellipse cx="50" cy="139" rx="33" ry="4" fill="#000" opacity=".35"/><rect x="28" y="22" width="13" height="60" rx="6" fill="#c9b6a6"/><rect x="28" y="22" width="13" height="60" rx="6" fill="none" stroke="#8d7a6b"/><rect x="45" y="30" width="13" height="52" rx="6" fill="#e6a7ad"/><rect x="62" y="26" width="13" height="56" rx="3" fill="#f3f1ec"/><rect x="18" y="58" width="64" height="80" rx="9" fill="url(#${k})"/><path d="M24,68H76" stroke="#f1d6a4" stroke-width="2.500" stroke-dasharray="3 2"/><rect x="66" y="64" width="9" height="14" rx="2" fill="#e2bd80"/><rect x="33" y="88" width="34" height="26" rx="3" fill="#fbf8f3" opacity=".94"/><path d="M39,97H61M39,105H54" stroke="#046b63" stroke-width="2" stroke-linecap="round"/></svg>`; };

  /** Five fingertips side by side, thumb first, for trying polish and shape. */
  function fingers(opts, cls = '') {
    const o = { shape: 'round', colour: [236, 36, 122], design: 'none', len: 16, skin: [222, 168, 134], ...opts }, s = o.skin, id = `g${++uid}`;
    const dark = rgb(mixTo(s, [104, 52, 34], 0.5)), mid = rgb(s), light = rgb(mixTo(s, [255, 238, 222], 0.6));
const row = [[120, 142, 108, -8], [288, 112, 100, -3], [456, 92, 102, 0], [622, 108, 98, 3], [778, 148, 86, 7]];
    const crease = (y, w) => `<path d="M${-w * 0.34},${y}Q0,${y - 6} ${w * 0.34},${y}M${-w * 0.28},${y + 8}Q0,${y + 2} ${w * 0.28},${y + 8}" stroke="${dark}" stroke-opacity=".4" stroke-width="2.2" fill="none" stroke-linecap="round"/>`;
    const one = ([x, y, w, a]) => {
      const r = w / 2, bed = w * 0.8, nw = w * 0.68, h = Math.max(bed, (o.len / 16) * bed * 1.38);
      return `<g transform="translate(${x} ${y}) rotate(${a} 0 220)"><path d="M${-r - 3},320V${r}A${r},${r * 1.12} 0 0 1 ${r},${r}V320Z" fill="url(#${id}f)"/><path d="M${-r * 0.5},${r * 0.5}Q0,${-r * 0.02} ${r * 0.5},${r * 0.5}" stroke="${light}" stroke-width="5" stroke-opacity=".45" fill="none" stroke-linecap="round" filter="url(#${id}b)"/>${crease(w * 1.62, w)}`
        + `<g transform="translate(0 ${bed + 4})"><ellipse cx="0" cy="2" rx="${nw * 0.52}" ry="7" fill="${dark}" opacity=".35" filter="url(#${id}b)"/>${nail({ shape: o.shape, colour: o.colour, design: o.design, w: nw, h })}</g></g>`;
    };
    return `<svg class="${cls}" viewBox="0 0 900 300" preserveAspectRatio="xMidYMin slice" aria-hidden="true"><defs><linearGradient id="${id}f" x2="1"><stop stop-color="${dark}"/><stop offset=".24" stop-color="${mid}"/><stop offset=".5" stop-color="${light}"/><stop offset=".78" stop-color="${mid}"/><stop offset="1" stop-color="${dark}"/></linearGradient><radialGradient id="${id}g" cx=".5" cy=".3" r=".8"><stop stop-color="#2b343c"/><stop offset="1" stop-color="#0d1115"/></radialGradient><filter id="${id}b"><feGaussianBlur stdDeviation="3"/></filter></defs><rect width="900" height="300" fill="url(#${id}g)"/>${row.map(one).join('')}</svg>`;
  }

  /** Back of a head with one section of the hair lit: 0 left, 1 middle, 2 right. */
  function section(at, colour = [150, 104, 72], cls = '') {
    const id = `s${++uid}`, d = rgb(colour, 0.55), l = rgb(mixTo(colour, [255, 232, 210], 0.4)), body = 'M60,8C28,8 20,34 20,60V104Q40,114 60,114T100,104V60C100,34 92,8 60,8Z', x = [18, 46, 74][at];
    const lines = Array.from({ length: 13 }, (_, i) => `<path d="M${60 + (i - 6) * 2.4},12C${60 + (i - 6) * 5},34 ${60 + (i - 6) * 6.4},60 ${60 + (i - 6) * 6.5},112" stroke="${i % 3 ? d : l}" stroke-opacity=".45" stroke-width="1.6" fill="none"/>`).join('');
    return `<svg class="${cls}" viewBox="0 0 120 122" aria-hidden="true"><defs><linearGradient id="${id}" x2="1"><stop stop-color="${d}"/><stop offset=".5" stop-color="${l}"/><stop offset="1" stop-color="${d}"/></linearGradient><clipPath id="${id}c"><rect x="${x}" width="28" height="122"/></clipPath></defs><g opacity=".22"><path d="${body}" fill="#94a3b8"/></g><g clip-path="url(#${id}c)"><path d="${body}" fill="url(#${id})"/>${lines}</g></svg>`;
  }

  // The same picture for the same input, so an unchanged preview is never redrawn.
  const memo = (fn) => { const seen = new Map(); return (...a) => { const k = JSON.stringify(a); if (!seen.has(k)) { if (seen.size > 400) seen.clear(); seen.set(k, fn(...a)); } return seen.get(k); }; };
  return { rgb, nail, chip: memo(chip), hand: memo(hand), look: memo(look), lock: memo(lock), face: memo(face), bottle: memo(bottle), kit: memo(kit), fingers: memo(fingers), section: memo(section), mixTo, DESIGN, nailPath };
})();
