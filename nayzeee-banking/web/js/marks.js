/* ═══════════════════════════════════════════════════════════
   NAYZEEE BANKING — BANK MARKS AND ARTWORK
   Drawn for this script: one logo mark and one piece of artwork
   per site style (Config.Sites[...].style). Shared by the bank
   sites and the ATM screen. currentColor, so each takes its
   bank's colour. A site with its own `logo` file does not use
   the mark.
   ═══════════════════════════════════════════════════════════ */
const BANK_MARKS = {
  // three slanted bars, each taller than the last
  fleeca: '<path d="M4 40 9 27h9l-5 13z" opacity=".55"/><path d="M16 40 25 17h9l-9 23z" opacity=".8"/><path d="M28 40 41 8h9L37 40z" transform="translate(-3 0)"/>',
  // the sun going down into the Pacific
  pacific: '<path d="M10 27a14 14 0 0 1 28 0z"/><path d="M4 33h40M9 39h30M16 45h16" fill="none" stroke="currentColor" stroke-width="3" stroke-linecap="round"/><path d="M24 4v5M8.5 10.5l3.4 3.4M39.5 10.500l-3.4 3.4" fill="none" stroke="currentColor" stroke-width="3" stroke-linecap="round"/>',
  // two mesas under a high sun
  blaine: '<circle cx="33" cy="12" r="5.5"/><path d="M2 40 9 24h11l5 9 4-7h8l9 14z"/><path d="M2 44h44" stroke="currentColor" stroke-width="2.5" stroke-linecap="round" opacity=".6"/>',
  // a way in and a way round
  maze: '<path d="M42 42H6V6h36v28H15V15h18v10h-9" fill="none" stroke="currentColor" stroke-width="5.5" stroke-linejoin="miter"/>',
  // two rings that hold each other
  // panes of a tower with one corner cut off
  lombank: '<path d="M6 4h26l12 12v28H6zM11 9v30h10V9zm14 14 8-9 5 6-13 17zm4 16h10v-8h-3z" fill-rule="evenodd"/>',
  union: '<g fill="none" stroke="currentColor" stroke-width="5"><circle cx="17" cy="24" r="12"/><path d="M26.2 16.300A12 12 0 1 1 24.5 33.3"/></g>',
};

function bankMark(style, cls) {
  return `<svg class="bmark ${cls || ''}" viewBox="0 0 48 48" fill="currentColor" aria-hidden="true">${BANK_MARKS[style] || BANK_MARKS.fleeca}</svg>`;
}

/* ── artwork behind the sign-in page: 1440 x 820, cropped to fit ── */
const BANK_ART = {
  fleeca() {
    let s = '';
    for (let i = 0; i < 9; i++) {
      const x = -260 + i * 210, h = 220 + i * 74;
      s += `<path d="M${x} 820 L${x + h * .42} ${820 - h} h120 L${x + 120} 820z" fill="currentColor" opacity="${(.05 + i * .022).toFixed(3)}"/>`;
    }
    return s;
  },
  pacific() {
    let s = '';
    for (let i = 0; i < 13; i++) s += `<circle cx="770" cy="600" r="${120 + i * 62}" fill="none" stroke="currentColor" stroke-width="${i % 3 ? 1 : 2}" opacity="${(.42 - i * .028).toFixed(3)}"/>`;
    s += '<circle cx="770" cy="600" r="92" fill="currentColor" opacity=".32"/>';
    for (let i = 0; i < 9; i++) {
      const y = 604 + i * 25;
      let d = `M0 ${y}`;
      for (let x = 0; x < 1440; x += 120) d += ` q30 ${-9 - i} 60 0 t60 0`;
      s += `<path d="${d} V${y + 26} H0z" fill="var(--art-base)"/><path d="${d}" fill="none" stroke="currentColor" stroke-width="1.5" opacity="${(.5 - i * .04).toFixed(2)}"/>`;
    }
    return s;
  },
  blaine() {
    const ridge = (y, amp, seed, op) => {
      let d = `M0 820 V${y}`, x = 0, r = seed;
      const rnd = () => ((r = (r * 16807) % 2147483647) / 2147483647);
      while (x < 1440) {
        const flat = 60 + rnd() * 130, up = 30 + rnd() * 50, h = y - rnd() * amp;
        x += up; d += ` L${x.toFixed(0)} ${h.toFixed(0)}`;
        x += flat; d += ` L${x.toFixed(0)} ${(h + rnd() * 8).toFixed(0)}`;
        x += up; d += ` L${x.toFixed(0)} ${(y - rnd() * amp * .2).toFixed(0)}`;
      }
      return `<path d="${d} V820z" fill="var(--art-base)"/><path d="${d} V820z" fill="currentColor" opacity="${op}"/>`;
    };
    return '<circle cx="790" cy="330" r="150" fill="currentColor" opacity=".3"/><circle cx="790" cy="330" r="215" fill="currentColor" opacity=".08"/>'
      + ridge(520, 150, 11, .14) + ridge(610, 120, 29, .22) + ridge(700, 90, 71, .34);
  },
  maze() {
    // walls of a wide labyrinth, the same every time
    let r = 5, s = '';
    const rnd = () => ((r = (r * 16807) % 2147483647) / 2147483647), g = 48;
    for (let y = 0; y < 18; y++) for (let x = 0; x < 31; x++) {
      const v = rnd() > .5, X = x * g, Y = y * g;
      s += v ? `M${X} ${Y}v${g}` : `M${X} ${Y}h${g}`;
    }
    return `<path d="${s}" fill="none" stroke="currentColor" stroke-width="7" stroke-linecap="square" opacity=".17"/>`;
  },
  lombank() {
    // a skyline of cut-corner towers, their windows lit here and there
    let r = 17, s = '';
    const rnd = () => ((r = (r * 16807) % 2147483647) / 2147483647);
    for (const [base, op, wide] of [[330, .1, 150], [470, .17, 190], [620, .28, 230]]) {
      for (let x = -40; x < 1440;) {
        const w = wide * (.6 + rnd() * .6), y = base - rnd() * 230, c = w * .34;
        const d = `M${x.toFixed(0)} 820V${y.toFixed(0)}h${(w - c).toFixed(0)}l${c.toFixed(0)} ${c.toFixed(0)}V820z`;
        s += `<path d="${d}" fill="var(--art-base)"/><path d="${d}" fill="currentColor" opacity="${op}"/>`;
        if (op > .1) for (let wy = y + c + 22; wy < 780; wy += 44) for (let wx = x + 16; wx < x + w - 26; wx += 34) if (rnd() > .72 && (wx > 720 || wy < 500)) s += `<rect x="${wx.toFixed(0)}" y="${wy.toFixed(0)}" width="14" height="24" fill="currentColor" opacity="${(op * 1.5).toFixed(2)}"/>`;
        x += w + 14 + rnd() * 26;
      }
    }
    return s;
  },
  union() {
    let s = '';
    for (let y = -1; y < 8; y++) for (let x = -1; x < 13; x++) {
      const X = x * 124 + (y % 2 ? 62 : 0), Y = y * 112 + 40;
      s += `<circle cx="${X}" cy="${Y}" r="82" opacity="${(.05 + (x + 1) * .013).toFixed(3)}"/>`;
    }
    return `<g fill="none" stroke="currentColor" stroke-width="7">${s}</g>`;
  },
};

function bankArt(style) {
  const draw = BANK_ART[style] || BANK_ART.fleeca;
  return `<svg class="bart" viewBox="0 0 1440 820" preserveAspectRatio="xMidYMax slice" aria-hidden="true">${draw()}</svg>`;
}
