'use strict';
// Stickers and patterns for the custom nail designer. Everything is drawn here as
// SVG. In a sticker "$" is the colour the player picked; the others keep their own.
window.NailArt = (() => {
  const times = (n, fn) => Array.from({ length: n }, (_, i) => fn(i)).join('');
  const P = (d, more = 'fill="$"') => `<path d="${d}" ${more}/>`;
  const L = (d, w = 7, c = '$') => P(d, `fill="none" stroke="${c}" stroke-width="${w}" stroke-linecap="round" stroke-linejoin="round"`);
  const O = (x, y, r, c = '$', more = '') => `<circle cx="${x}" cy="${y}" r="${r}" fill="${c}" ${more}/>`;
  const E = (x, y, a, b, c = '$', turn = 0) => `<ellipse cx="${x}" cy="${y}" rx="${a}" ry="${b}" fill="${c}" transform="rotate(${turn} ${x} ${y})"/>`;
  const G = (t, body) => `<g transform="${t}">${body}</g>`;
  const around = (n, body, from = 0) => times(n, (i) => G(`rotate(${from + (360 / n) * i} 50 50)`, body));
  const spikes = (n, R, r, x = 50, y = 50, turn = -90) => 'M' + Array.from({ length: n * 2 }, (_, i) => { const a = ((turn + (180 / n) * i) * Math.PI) / 180, k = i % 2 ? r : R; return `${(x + Math.cos(a) * k).toFixed(1)} ${(y + Math.sin(a) * k).toFixed(1)}`; }).join('L') + 'Z';
  const twinkle = (x, y, s) => `M${x} ${y - s}Q${x + s * 0.12} ${y - s * 0.12} ${x + s} ${y}Q${x + s * 0.12} ${y + s * 0.12} ${x} ${y + s}Q${x - s * 0.12} ${y + s * 0.12} ${x - s} ${y}Q${x - s * 0.12} ${y - s * 0.12} ${x} ${y - s}Z`;

  const HEART = 'M50 88C-14 46 14 8 34 12Q46 14 50 28Q54 14 66 12C86 8 114 46 50 88Z';
  const MOON = 'M62 8A43 43 0 1 0 92 66A36 36 0 1 1 62 8Z';
  const CLOUD = 'M24 74A17 17 0 0 1 22 41A25 25 0 0 1 69 32A21 21 0 0 1 78 74Z';
  const LEAF = 'M50 94Q14 62 50 6Q86 62 50 94Z';
  const BOLT = 'M58 4L20 56H45L36 96L80 40H54Z';
  const petals = (n, a, b, c, d = 24) => around(n, E(50, 50 - d, a, b, c));
  const outline = (d) => P(d, 'fill="none" stroke="$" stroke-width="7" stroke-linejoin="round"');

  const stickers = {
    Hearts: [
      P(HEART), outline(HEART),
      outline(HEART) + G('translate(25 25) scale(.5)', P(HEART)),
      G('translate(-4 18) scale(.68)', P(HEART)) + G('translate(48 -2) scale(.52)', P(HEART)),
      P('M46 82C-14 44 14 8 34 12Q44 14 48 24L38 42L54 54L44 68Z') + P('M56 82C114 44 86 8 66 12Q58 14 55 22L48 40L64 53L54 68Z'),
      P(HEART) + L('M4 70L96 30M84 26L97 29L91 41M5 60L4 70L14 74', 5),
      G('translate(8 14) scale(.8)', P(HEART)) + P(twinkle(84, 18, 16)) + P(twinkle(16, 86, 11)),
      P(HEART, 'fill="#e0263f"') + P(HEART, 'fill="none" stroke="#8d0f26" stroke-width="3"') + L('M24 42Q22 26 34 23', 6, '#ffd2da'),
      P(HEART, 'fill="#f49ab4"') + L('M20 38Q50 58 80 38M26 58Q50 74 74 58', 4, '#fff') + O(50, 34, 4, '#fff'),
    ],
    Sky: [
      P(spikes(5, 46, 19, 50, 53)), outline(spikes(5, 42, 18, 50, 53)),
      P(spikes(5, 38, 20, 50, 53), 'fill="$" stroke="$" stroke-width="14" stroke-linejoin="round"'),
      P(twinkle(50, 50, 46)), P(twinkle(40, 56, 38)) + P(twinkle(81, 24, 16)) + O(82, 78, 5),
      P(spikes(8, 46, 8)), P(spikes(5, 25, 11, 68, 34)) + L('M46 44L8 62M50 56L18 82M40 32L14 38', 6),
      P(MOON), G('translate(-4 6) scale(.9)', P(MOON)) + P(spikes(5, 16, 7, 78, 26)),
      O(50, 50, 21) + around(12, P('M46 22L50 4L54 22Z')),
      around(12, P('M44 24L50 2L56 24Z', 'fill="#f6a51f"')) + O(50, 50, 25, '#ffd34d') + O(43, 43, 9, '#ffeeb0'),
      P(MOON, 'fill="#f7d774"') + P(MOON, 'fill="none" stroke="#c99a2c" stroke-width="2"') + P(twinkle(76, 32, 11), 'fill="#fff6d0"'),
      O(50, 50, 45, '#20285e') + P(spikes(5, 14, 6, 38, 40), 'fill="#ffd34d"') + P(twinkle(66, 32, 11), 'fill="#fff"') + P(twinkle(60, 68, 14), 'fill="#ffe9a3"') + O(30, 66, 3, '#fff') + O(78, 54, 3, '#fff'),
    ],
    Weather: [
      P(CLOUD), outline(CLOUD),
      G('translate(0 -14)', P(CLOUD)) + L('M30 70L24 88M50 70L44 88M70 70L64 88', 6),
      P(BOLT), P('M50 6Q82 48 80 64A30 30 0 0 1 20 64Q18 48 50 6Z'),
      around(6, L('M50 50V8M50 22L40 13M50 22L60 13', 5)),
      P('M8 52A42 42 0 0 1 92 52Q82 42 72 52Q61 42 50 52Q39 42 28 52Q18 42 8 52Z') + L('M50 48V80Q50 92 61 90Q68 88 67 80', 6),
      times(5, (i) => `<path d="M${8 + i * 7} 74A${42 - i * 7} ${42 - i * 7} 0 0 1 ${92 - i * 7} 74" fill="none" stroke="${['#e5484d', '#f59b32', '#f7d44c', '#58b368', '#4a8fe0'][i]}" stroke-width="7.4"/>`),
      G('translate(-14 -14) scale(.9)', around(10, P('M45 24L50 4L55 24Z', 'fill="#f6a51f"')) + O(50, 50, 24, '#ffd34d')) + G('translate(16 22) scale(.8)', P(CLOUD, 'fill="#fff" stroke="#b9cfe4" stroke-width="3"')),
      G('translate(0 -14)', P(CLOUD, 'fill="#6d7a90"')) + G('translate(24 40) scale(.55)', P(BOLT, 'fill="#ffd34d"')),
    ],
    Flowers: [
      petals(8, 9, 21, '$', 26) + O(50, 50, 10, '#f6c445'),
      petals(5, 17, 20, '$', 25) + O(50, 50, 9, '#fff') + around(5, O(50, 38, 2.5, '#fff')),
      P('M22 20Q36 26 38 36Q42 18 50 10Q58 18 62 36Q64 26 78 20Q86 62 50 64Q14 62 22 20Z') + L('M50 62V96M50 88Q30 86 26 66M50 88Q70 86 74 66', 5, '#4c8a50'),
      O(50, 44, 36) + L('M50 44Q58 34 64 46Q64 62 48 60Q32 54 38 36Q50 20 68 32M22 40Q26 72 54 72M44 14Q74 10 80 40', 4, '#0004') + P('M62 78Q88 66 94 84Q76 96 62 78ZM38 78Q12 66 6 84Q24 96 38 78Z', 'fill="#4c8a50"'),
      P(LEAF) + L('M50 90V24M50 70L36 56M50 70L64 56M50 50L40 40M50 50L60 40', 3, '#fff8'),
      L('M50 96Q46 50 56 6', 4) + [[34, 74, 50], [66, 62, -50], [34, 48, 50], [68, 36, -46], [40, 24, 40]].map(([x, y, r]) => E(x, y, 8, 17, '$', -r)).join(''),
      around(16, E(50, 18, 7, 17, '#f6b42c')) + O(50, 50, 21, '#5b3518') + times(18, (i) => O((50 + Math.cos(i * 2.4) * Math.sqrt(i) * 4.2).toFixed(1), (50 + Math.sin(i * 2.4) * Math.sqrt(i) * 4.2).toFixed(1), 1.8, '#a0682e')),
      petals(5, 18, 22, '#f7a8c4', 26) + around(5, L('M50 44V22', 2.5, '#d9517f')) + O(50, 50, 7, '#c23467') + around(5, O(50, 38, 2.6, '#ffe08a')),
      petals(8, 8.5, 21, '#fff', 26) + around(8, L('M50 34V14', 1.5, '#d9dfe8')) + O(50, 50, 12, '#f7c531') + O(46, 46, 4, '#ffe693'),
      petals(5, 17, 22, '#d8453e', 25) + O(50, 50, 8, '#2b1810') + around(9, O(50, 37, 1.8, '#f3ce91')),
    ],
    Cute: [
      P('M50 50Q14 14 8 32Q4 50 8 68Q14 86 50 50ZM50 50Q86 14 92 32Q96 50 92 68Q86 86 50 50Z') + O(50, 50, 11) + L('M44 58L32 92M56 58L68 92', 7),
      [1, -1].map((s) => G(`translate(50 50) scale(${s} 1)`, P('M3 0Q12-42 38-38Q50-30 38-8Q26 4 3 0Z') + P('M3 3Q30 2 34 18Q34 38 20 36Q8 30 3 3Z'))).join('') + E(50, 52, 4, 24) + L('M49 30Q44 16 36 14M51 30Q56 16 64 14', 3),
      E(50, 66, 24, 20) + E(20, 46, 9, 13, '$', -20) + E(40, 26, 9, 14) + E(62, 26, 9, 14) + E(81, 46, 9, 13, '$', 20),
      P('M14 10L36 26Q50 22 64 26L86 10Q92 40 88 58Q80 88 50 88Q20 88 12 58Q8 40 14 10Z') + O(34, 54, 5, '#fff') + O(66, 54, 5, '#fff') + P('M45 64H55L50 70Z', 'fill="#fff"') + L('M50 70Q44 78 38 73M50 70Q56 78 62 73', 3, '#fff'),
      E(36, 26, 10, 25, '$', -8) + E(64, 26, 10, 25, '$', 8) + E(50, 66, 31, 27) + O(39, 62, 4, '#fff') + O(61, 62, 4, '#fff') + P('M46 72H54L50 77Z', 'fill="#fff"'),
      P('M16 92V46A34 34 0 0 1 84 46V92L70 80L60 92L50 80L40 92L30 80Z') + O(38, 46, 6, '#fff') + O(62, 46, 6, '#fff') + E(50, 62, 5, 7, '#fff'),
      O(50, 50, 44, '#ffcd25') + E(35, 42, 5, 8, '#231713') + E(65, 42, 5, 8, '#231713') + L('M26 58Q50 88 74 58', 6, '#231713'),
      O(24, 24, 15, '#8a5a3a') + O(76, 24, 15, '#8a5a3a') + O(24, 24, 7, '#e5b28d') + O(76, 24, 7, '#e5b28d') + O(50, 54, 38, '#a66f49') + E(50, 66, 18, 14, '#f0cfae') + O(36, 48, 5, '#231713') + O(64, 48, 5, '#231713') + E(50, 60, 6, 4, '#231713') + L('M50 64V69Q44 76 39 71M50 69Q56 76 61 71', 2.5, '#231713'),
      P('M34 52H66Q64 74 70 90H30Q36 74 34 52Z', 'fill="#f6ead9"') + P('M6 56Q8 10 50 10Q92 10 94 56Q50 66 6 56Z', 'fill="#d8363c"') + E(34, 32, 9, 7, '#fff') + E(66, 28, 8, 6, '#fff') + E(50, 48, 8, 5, '#fff') + E(80, 48, 5, 4, '#fff') + E(19, 48, 5, 4, '#fff'),
    ],
    Gems: [
      P('M24 14H76L96 40L50 92L4 40Z') + L('M4 40H96M24 14L34 40L50 92L66 40L76 14M34 40L50 14L66 40', 3, '#fff9'),
      O(50, 50, 42) + P(spikes(4, 40, 28, 50, 50, -90), 'fill="#fff4"') + P(spikes(4, 22, 16, 50, 50, -45), 'fill="#fff6"') + O(36, 34, 5, '#fffc'),
      P('M30 6H70L90 26V74L70 94H30L10 74V26Z') + P('M36 24H64L74 34V66L64 76H36L26 66V34Z', 'fill="#fff4"') + L('M30 6L36 24M70 6L64 24M90 26L74 34M90 74L74 66M70 94L64 76M30 94L36 76M10 74L26 66M10 26L26 34', 2, '#fff8'),
      P('M50 4Q86 46 86 62A36 34 0 0 1 14 62Q14 46 50 4Z') + P('M50 24Q70 50 70 62A20 20 0 0 1 30 62Q30 50 50 24Z', 'fill="#fff4"') + O(38, 60, 5, '#fffb'),
      P(HEART) + P('M50 72C14 46 26 24 38 26Q46 28 50 40Q54 28 62 26C74 24 86 46 50 72Z', 'fill="#fff4"') + O(30, 32, 5, '#fffc'),
      '<defs><radialGradient id="p" cx=".36" cy=".3"><stop stop-color="#fff"/><stop offset=".45" stop-color="#f7efe6"/><stop offset="1" stop-color="#bfae9f"/></radialGradient></defs>' + O(50, 50, 42, 'url(#p)'),
      '<defs><radialGradient id="g" cx=".36" cy=".3"><stop stop-color="#fff6cf"/><stop offset=".4" stop-color="#eebf55"/><stop offset="1" stop-color="#94651c"/></radialGradient></defs>' + O(50, 50, 42, 'url(#g)'),
      times(5, (i) => G(`translate(${50 + Math.cos(i * 1.257 - 1.571) * 28 - 13} ${50 + Math.sin(i * 1.257 - 1.571) * 28 - 13}) scale(.26)`, O(50, 50, 48) + O(38, 36, 14, '#fffa'))) + O(50, 50, 13, '#f3ce91'),
      L('M4 24Q50 96 96 24', 3, '#c79551') + times(7, (i) => { const t = (i + 0.5) / 7, x = 4 + 92 * t, y = 24 + 2 * t * (1 - t) * 72; return O(x.toFixed(1), y.toFixed(1), i === 3 ? 10 : 7) + O((x - 2).toFixed(1), (y - 2).toFixed(1), 2, '#fffb'); }),
    ],
    Fruit: [
      L('M32 62Q36 26 62 10Q66 34 72 60', 4, '#4c7a37') + P('M62 10Q84 4 94 22Q74 32 62 10Z', 'fill="#5c9348"') + O(30, 72, 19, '#c81534') + O(72, 72, 19, '#df1f40') + O(24, 65, 5, '#ff9fb0') + O(66, 65, 5, '#ff9fb0'),
      P('M50 94C16 74 8 42 22 30Q50 18 78 30C92 42 84 74 50 94Z', 'fill="#e22c3c"') + P(spikes(6, 26, 10, 50, 24, 90), 'fill="#4f8d3f"') + times(9, (i) => E(28 + (i % 3) * 22 + (i > 5 ? 0 : 0), 46 + Math.floor(i / 3) * 15, 2, 3.4, '#ffe08a')),
      E(50, 50, 40, 29, '#f8d63c', -24) + P('M84 26L96 22L90 40Z', 'fill="#f8d63c"') + E(38, 42, 12, 5, '#fff3a8', -30) + P('M16 58Q4 44 16 30Q28 40 16 58Z', 'fill="#5c9348"'),
      P('M4 34H96A46 46 0 0 1 4 34Z', 'fill="#3f8a45"') + P('M11 34H89A39 39 0 0 1 11 34Z', 'fill="#eaf4d8"') + P('M17 34H83A33 33 0 0 1 17 34Z', 'fill="#ef4c59"') + [[34, 44], [50, 42], [66, 44], [42, 54], [58, 54]].map(([x, y]) => E(x, y, 2.4, 4, '#2b1810')).join(''),
      O(50, 54, 38, '#f9a26c') + P('M50 18Q40 56 52 91A38 38 0 0 1 50 16Z', 'fill="#f47e58aa"') + L('M50 18Q42 54 52 90', 3, '#d8603f') + P('M50 18Q62-2 86 10Q74 30 50 18Z', 'fill="#5c9348"'),
      O(50, 50, 44, '#f08a1d') + O(50, 50, 38, '#fff1d6') + around(8, P('M50 47L39 20Q50 12 61 20Z', 'fill="#f79a2b"')),
      O(50, 50, 44, '#7a5a2c') + O(50, 50, 40, '#8cc152') + O(50, 50, 16, '#eef5cf') + around(14, E(50, 27, 1.8, 4, '#231713')),
      [[30, 38], [50, 38], [70, 38], [40, 55], [60, 55], [50, 72]].map(([x, y]) => O(x, y, 12.5, '#7a3f98') + O(x - 4, y - 4, 3, '#c9a0de')).join('') + P('M50 26Q52 4 74 8Q72 28 50 26Z', 'fill="#5c9348"'),
    ],
    Holidays: [
      E(30, 58, 22, 30, '#e8761b') + E(70, 58, 22, 30, '#e8761b') + E(50, 58, 22, 32, '#f58a2a') + P('M46 28Q44 14 54 8L60 14Q54 20 55 28Z', 'fill="#4f7a3a"') + P('M28 50L38 42L42 54ZM72 50L62 42L58 54ZM26 64L36 68L42 64L50 70L58 64L64 68L74 64Q66 84 50 84Q34 84 26 64Z', 'fill="#2b1810"'),
      P('M42 80H58V96H42Z', 'fill="#6b422d"') + P('M50 12L74 42H64L82 62H70L90 84H10L30 62H18L36 42H26Z', 'fill="#2f7d46"') + P(spikes(5, 11, 5, 50, 11), 'fill="#ffd34d"') + O(42, 48, 4, '#e5484d') + O(60, 58, 4, '#ffd34d') + O(36, 74, 4, '#7ab8f0') + O(62, 76, 4, '#e5484d'),
      L('M36 92V34Q36 12 54 12Q72 12 72 30', 15, '#fff') + `<path d="M36 92V34Q36 12 54 12Q72 12 72 30" fill="none" stroke="#d8263f" stroke-width="15" stroke-dasharray="9 10"/>`,
      P('M10 40H90V92H10Z', 'fill="#c8283e"') + P('M6 28H94V44H6Z', 'fill="#df3a50"') + P('M43 28H57V92H43Z', 'fill="#f3ce91"') + P('M50 28Q22 26 26 10Q42 4 50 28Q58 4 74 10Q78 26 50 28Z', 'fill="none" stroke="#f3ce91" stroke-width="6"'),
      O(50, 70, 24, '#fff', 'stroke="#c3d5e6" stroke-width="3"') + O(50, 34, 17, '#fff', 'stroke="#c3d5e6" stroke-width="3"') + P('M32 22H68V17H60V2H40V17H32Z', 'fill="#2b1810"') + O(44, 32, 2.5, '#2b1810') + O(56, 32, 2.5, '#2b1810') + P('M50 36L64 40L50 41Z', 'fill="#f08a1d"') + L('M36 50Q50 58 64 50', 6, '#d8263f') + O(50, 66, 2.5, '#2b1810') + O(50, 78, 2.5, '#2b1810'),
      '<defs><clipPath id="e"><path d="M50 6C76 6 88 44 88 60A38 34 0 0 1 12 60C12 44 24 6 50 6Z"/></clipPath></defs><g clip-path="url(#e)"><path d="M0 0H100V100H0Z" fill="#b9e0f2"/>' + P('M0 34H100V48H0Z', 'fill="#f9b3cb"') + P('M0 64L12 54L25 64L38 54L50 64L62 54L75 64L88 54L100 64V78L88 68L75 78L62 68L50 78L38 68L25 78L12 68L0 78Z', 'fill="#fff3a8"') + times(5, (i) => O(14 + i * 18, 41, 3, '#fff')) + '</g>',
      around(4, G('rotate(45 50 50)', P('M50 50C22 34 34 4 50 20C66 4 78 34 50 50Z'))) + L('M50 50Q54 78 66 94', 5),
      P('M50 34L56 26L60 36Q74 30 96 30Q86 44 88 58Q76 52 70 62Q60 58 50 76Q40 58 30 62Q24 52 12 58Q14 44 4 30Q26 30 40 36L44 26Z'),
      [[50, 50, 12], [50, 50, 20]].map(([x, y, n], i) => `<g>${times(n, (k) => G(`rotate(${(360 / n) * k + i * 9} ${x} ${y})`, L(i ? `M${x} ${y - 38}V${y - 44}` : `M${x} ${y - 12}V${y - 30}`, 4)))}</g>`).join(''),
    ],
    Symbols: [
      outline('M50 8A42 42 0 1 0 50 92A42 42 0 1 0 50 8') + L('M50 8V92M50 50L20 80M50 50L80 80'),
      L('M50 50Q30 22 16 34Q4 50 16 66Q30 78 50 50Q70 22 84 34Q96 50 84 66Q70 78 50 50', 9),
      P('M8 78L4 26L28 48L50 14L72 48L96 26L92 78Z') + P('M8 83H92V92H8Z') + O(4, 24, 5) + O(50, 12, 6) + O(96, 24, 5),
      E(30, 80, 15, 11, '$', -20) + E(76, 70, 15, 11, '$', -20) + P('M39 78V20L91 8V70H84V28L46 37V78Z'),
      O(50, 50, 45, '#fff') + P('M50 5A45 45 0 0 1 50 95A22.5 22.5 0 0 1 50 50A22.5 22.5 0 0 0 50 5Z') + O(50, 27, 7) + O(50, 72, 7, '#fff') + P('M50 5A45 45 0 1 0 50 95A45 45 0 1 0 50 5Z', 'fill="none" stroke="$" stroke-width="4"'),
      P('M4 50Q50 4 96 50Q50 96 4 50Z', 'fill="#fff" stroke="$" stroke-width="6"') + O(50, 50, 19) + O(50, 50, 8, '#231713') + O(44, 43, 4, '#fff'),
      P('M52 4Q82 34 78 48Q86 46 84 38Q98 72 68 94Q74 76 58 62Q56 78 44 80Q40 86 42 95Q6 84 18 48Q24 58 32 56Q26 26 52 4Z'),
      outline('M50 22A9 9 0 1 0 50 4A9 9 0 1 0 50 22') + L('M50 22V92M30 36H70M10 62Q14 92 50 92Q86 92 90 62M4 70L10 60L20 68M96 70L90 60L80 68'),
      P('M38 6H62V38H94V62H62V94H38V62H6V38H38Z'), L('M16 16L84 84M84 16L16 84', 14),
      P('M50 4L96 50L50 96L4 50Z'), outline('M50 8A42 42 0 1 0 50 92A42 42 0 1 0 50 8'),
      times(9, (i) => O(18 + (i % 3) * 32, 18 + Math.floor(i / 3) * 32, 10)), L('M4 50Q16 20 27 50T50 50T73 50T96 50', 9),
    ],
    Letters: [...'ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789&!?'],
  };

  // Patterns fill the whole nail. The sheet is 300 by 450, and the numbers come from a
  // fixed sequence so that everyone sees the same drawing.
  const random = (seed) => () => ((seed = (seed * 16807) % 2147483647) - 1) / 2147483646;
  const R = (c) => `<path d="M0 0H300V450H0Z" fill="${c}"/>`;
  const scatter = (seed, n, gap, fn) => {
    const r = random(seed), at = [];
    for (let k = 0; at.length < n && k < 4000; k++) {
      const x = r() * 320 - 10, y = r() * 470 - 10;
      if (at.every(([a, b]) => Math.hypot(a - x, b - y) > gap)) at.push([x, y]);
    }
    return at.map(([x, y], i) => fn(x.toFixed(1), y.toFixed(1), r, i)).join('');
  };
  const put = (x, y, s, turn, body) => `<g transform="translate(${x} ${y}) rotate(${turn}) scale(${s}) translate(-50 -50)">${body}</g>`;
  const PETAL = 'M50 50C30 38 26 12 42 6Q48 12 50 10Q54 4 60 8C74 14 70 38 50 50Z';
  const blossom = (a, b, c) => around(5, P(PETAL, `fill="${a}" stroke="${b}" stroke-width="1.2"`) + L('M50 44Q46 28 45 16M50 44Q54 28 57 16', 1, b)) + O(50, 50, 8, c) + around(10, O(50, 38, 1.7, '#7c2b35'));
  const twig = (c, l) => L('M50 96Q40 60 56 6M46 62Q30 52 24 34M50 40Q66 34 74 18', 2.4, c) + E(22, 28, 7, 15, l, -24) + E(76, 13, 7, 15, l, 28) + E(57, 2, 6, 13, '#5a2229', 6);
  const check = (n, s, c) => times(n, (i) => { const k = i % Math.ceil(300 / s), y = Math.floor(i / Math.ceil(300 / s)); return (k + y) % 2 ? '' : `<path d="M${k * s} ${y * s}h${s}v${s}h-${s}z" fill="${c}"/>`; });
  const flood = (stops, x2 = 0, y2 = 1) => `<defs><linearGradient id="f" x2="${x2}" y2="${y2}">${stops.map((c, i) => `<stop offset="${i / (stops.length - 1)}" stop-color="${c}"/>`).join('')}</linearGradient></defs>` + R('url(#f)');
  const patterns = [
    ['Blossom', R('#c9c5bb') + scatter(77, 12, 92, (x, y, r) => put(x, y, 1.05, r() * 360, twig('#3b2c2a', '#4d4643'))) + scatter(21, 17, 74, (x, y, r) => put(x, y, 0.92 + r() * 0.35, r() * 360, blossom('#fbfaf7', '#c7ccd2', '#c4626d')))],
    ['Cherry night', R('#1d1a26') + scatter(5, 12, 92, (x, y, r) => put(x, y, 1, r() * 360, twig('#8a6a52', '#5c7a5c'))) + scatter(31, 17, 74, (x, y, r) => put(x, y, 0.8 + r() * 0.4, r() * 360, blossom('#f8b9cd', '#e07e9f', '#b32f5b')))],
    ['Wild roses', R('#f7ead9') + scatter(9, 18, 66, (x, y, r) => put(x, y, 0.75 + r() * 0.3, r() * 40 - 20, stickers.Flowers[3].replace(/\$/g, r() > 0.5 ? '#c94f61' : '#e79aa6')))],
    ['White marble', R('#f5f3f0') + scatter(13, 11, 60, (x, y, r) => `<path d="M${x} ${y}q${(r() * 90 - 20).toFixed()} ${(60 + r() * 50).toFixed()} ${(r() * 80).toFixed()} ${(120 + r() * 80).toFixed()}t${(r() * 60).toFixed()} ${(90 + r() * 60).toFixed()}" fill="none" stroke="#8f8b88" stroke-opacity="${(0.12 + r() * 0.4).toFixed(2)}" stroke-width="${(1 + r() * 5).toFixed(1)}"/>`) + L('M210 -10Q150 120 190 210T90 460', 3, '#c79551') + L('M190 210Q250 260 310 250', 2, '#c79551')],
    ['Black marble', R('#191517') + scatter(18, 12, 60, (x, y, r) => `<path d="M${x} ${y}q${(r() * 90 - 40).toFixed()} ${(50 + r() * 50).toFixed()} ${(r() * 80 - 20).toFixed()} ${(110 + r() * 80).toFixed()}" fill="none" stroke="#fff" stroke-opacity="${(0.1 + r() * 0.5).toFixed(2)}" stroke-width="${(0.8 + r() * 2.6).toFixed(1)}"/>`) + L('M60 -10Q130 120 80 230T220 460', 3.4, '#d8a967')],
    ['Leopard', R('#d9a468') + scatter(41, 60, 38, (x, y, r) => put(x, y, 0.38, r() * 360, E(50, 50, 30, 24, '#a8693a') + `<path d="M22 60Q10 20 46 18M62 20Q92 34 82 62M70 78Q48 90 32 78" fill="none" stroke="#231511" stroke-width="15" stroke-linecap="round"/>`))],
    ['Tortoiseshell', R('#c98634') + scatter(52, 26, 52, (x, y, r) => `<ellipse cx="${x}" cy="${y}" rx="${(26 + r() * 30).toFixed()}" ry="${(16 + r() * 22).toFixed()}" transform="rotate(${(r() * 180).toFixed()} ${x} ${y})" fill="#6a3413" fill-opacity=".7"/>`) + scatter(63, 18, 60, (x, y, r) => `<ellipse cx="${x}" cy="${y}" rx="${(14 + r() * 20).toFixed()}" ry="${(10 + r() * 14).toFixed()}" transform="rotate(${(r() * 180).toFixed()} ${x} ${y})" fill="#24100a" fill-opacity=".85"/>`)],
    ['Cow', R('#fbf7f0') + scatter(15, 15, 80, (x, y, r) => `<path transform="translate(${x} ${y}) rotate(${(r() * 360).toFixed()}) scale(${(0.7 + r() * 0.5).toFixed(2)})" d="M-34-8Q-30-36 0-28Q30-38 36-10Q46 14 22 22Q10 40-10 26Q-42 24-34-8Z" fill="#2b2322"/>`)],
    ['Gingham', R('#fff7f2') + times(6, (i) => `<path d="M${i * 60} 0h30V450h-30z" fill="#c94f61" fill-opacity=".5"/>`) + times(8, (i) => `<path d="M0 ${i * 60}H300v30H0z" fill="#c94f61" fill-opacity=".5"/>`)],
    ['Tartan', R('#8e1f2f') + times(3, (i) => `<path d="M${i * 120 + 10} 0h46V450h-46z" fill="#1f3a30" fill-opacity=".75"/><path d="M${i * 120 + 86} 0h5V450h-5z" fill="#f3ce91"/>`) + times(4, (i) => `<path d="M0 ${i * 120 + 10}H300v46H0z" fill="#1f3a30" fill-opacity=".6"/><path d="M0 ${i * 120 + 86}H300v5H0z" fill="#f3ce91"/>`)],
    ['Checkerboard', R('#f8f1e7') + check(54, 50, '#231917')],
    ['Galaxy', flood(['#120a2e', '#43206b', '#b0457f', '#1b1a4d'], 0.6, 1) + scatter(71, 90, 14, (x, y, r) => O(x, y, (0.8 + r() * 2).toFixed(1), '#fff', `fill-opacity="${(0.4 + r() * 0.6).toFixed(2)}"`)) + P(twinkle(80, 110, 26), 'fill="#fff"') + P(twinkle(220, 290, 34), 'fill="#ffe9f4"') + P(twinkle(120, 380, 18), 'fill="#fff"')],
    ['Sunset ombré', flood(['#5b2a63', '#c94f61', '#f2955a', '#fbd58a'])],
    ['Nude ombré', flood(['#fffaf4', '#f8ddd0', '#eab9a6', '#dfa08c'])],
    ['Gold leaf', R('#e9c7b8') + scatter(88, 46, 34, (x, y, r) => `<path transform="translate(${x} ${y}) rotate(${(r() * 360).toFixed()}) scale(${(0.4 + r() * 0.9).toFixed(2)})" d="M-20-6L-8-18L6-12L20-16L16 4L22 16L4 12L-10 18L-14 6Z" fill="${['#d8a43c', '#f0cf78', '#b67f24'][Math.floor(r() * 3)]}"/>`)],
    ['Swirls', R('#f6d9c9') + times(5, (i) => `<path d="M${-60 + i * 90} 470C${-120 + i * 90} 300 ${120 + i * 90} 260 ${40 + i * 90} 120T${70 + i * 90} -30" fill="none" stroke="${['#c94f61', '#fff', '#d8a967', '#8e1f2f', '#fff'][i]}" stroke-width="${i % 2 ? 14 : 26}"/>`)],
  ];
  const wrap = (body, w, h, box) => 'data:image/svg+xml;charset=utf-8,' + encodeURIComponent(`<svg xmlns="http://www.w3.org/2000/svg" width="${w}" height="${h}" viewBox="${box}">${body}</svg>`);
  return {
    stickers, patterns: patterns.map(([name]) => name),
    letter: (key) => (key.startsWith('Letters/') ? stickers.Letters[key.slice(8)] : null),
    tinted: (key) => { const [c, i] = key.split('/'); return c === 'Letters' || !!stickers[c][i]?.includes('$'); },
    has: (key) => { const [c, i] = String(key).split('/'); return Object.prototype.hasOwnProperty.call(stickers, c) && !!stickers[c][i]; },
    sticker: (key, hex) => { const [c, i] = key.split('/'); return wrap(stickers[c][i].replace(/\$/g, hex), 320, 320, '-4 -4 108 108'); },
    pattern: (i) => wrap(patterns[i][1], 600, 900, '0 0 300 450'),
  };
})();
