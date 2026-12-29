// Draws the printed parts of the props (labels, stickers, timer, file grit) into art/labels.
// Run: node art/labels.mjs, then build_props.py
import { createRequire } from 'module';
import { readFileSync } from 'fs';
const { chromium } = createRequire(import.meta.url)('playwright');
const css = readFileSync(new URL('../nayzeee-salon/web/styles.css', import.meta.url), 'utf8').match(/@font-face\{[^}]*\}/g).join('');
const b = await chromium.launch(), p = await b.newPage();
await p.setContent(`<style>${css}*{box-sizing:border-box;margin:0}body{background:#000}#x{position:relative;overflow:hidden;font-family:Inter;color:#2b1810}canvas{position:absolute;inset:0;mix-blend-mode:multiply}i{display:block;background:#2b1810}</style><div id="x"></div>`);
// weave: linen threads. grain: speckle. Both are drawn over the artwork, multiplied.
const shot = async (name, w, h, html, tex = 'weave', amount = 26) => {
  await p.setViewportSize({ width: w, height: h });
  await p.evaluate(async ([html, w, h, tex, amount]) => {
    const x = document.getElementById('x'); x.style.cssText = `width:${w}px;height:${h}px`; x.innerHTML = html; await document.fonts.ready;
    if (!tex) return;
    const c = document.createElement('canvas'); [c.width, c.height] = [w, h]; x.append(c); const g = c.getContext('2d'), d = g.createImageData(w, h); let s = 7; const r = () => ((s = (s * 16807) % 2147483647) / 2147483647);
    const row = Array.from({ length: h }, r), col = Array.from({ length: w }, r);
    for (let j = 0; j < h; j++) for (let i = 0; i < w; i++) { const k = (j * w + i) * 4, v = 255 - amount * (tex === 'weave' ? .35 * row[j] + .35 * col[i] + .3 * r() : r()); d.data[k] = v; d.data[k + 1] = v - amount * .04; d.data[k + 2] = v - amount * .1; d.data[k + 3] = 255; }
    g.putImageData(d, 0, 0);
  }, [html, w, h, tex, amount]);
  await p.screenshot({ path: new URL(`labels/${name}.png`, import.meta.url).pathname });
};
const full = (bg, inner) => `<div style="position:absolute;inset:0;background:${bg}">${inner}</div>`;
const emboss = (inset, ink = '#bfa98d') => `<div style="position:absolute;inset:${inset}px;border:2px solid ${ink};box-shadow:inset 1px 1px 0 #fffaf0,1px 1px 0 #fffaf0;border-radius:6px"></div>`;
// Dye label: the coloured band is a separate piece, so the space at the top is left plain
await shot('dye_label', 1024, 768, full('#f3e8d6', `${emboss(22)}${emboss(32, '#d8c5aa')}
  <div style="position:absolute;left:78px;right:78px;top:262px"><div style="font:400 92px/1 PlayfairDisplay;letter-spacing:-1px">Salon Colour</div><div style="font:700 25px Inter;letter-spacing:8px;margin-top:22px">PERMANENT CREAM</div><i style="height:3px;width:100%;margin:30px 0 24px"></i>
  <div style="display:flex;justify-content:space-between;font-size:23px;line-height:1.55"><div>Mix 1 : 1.5<br>Develop 35 min<br>Strand test first</div><div style="text-align:right">For professional<br>use only<br><b>90 ml &nbsp; 3 fl oz</b></div></div><i style="height:2px;width:100%;margin-top:26px"></i>
  <div style="display:flex;gap:9px;margin-top:22px">${Array.from({ length: 34 }, (_, k) => `<i style="width:${[4, 8, 4, 12, 6][k % 5]}px;height:52px"></i>`).join('')}</div></div>`));
await shot('glue_label', 1024, 512, full('#5b3a28', `<div style="color:#f3e8d6;position:absolute;inset:0">${[0, 512].map((x) => `<div style="position:absolute;left:${x}px;width:512px;top:66px;text-align:center"><div style="font:400 108px/1 PlayfairDisplay">Nail Glue</div><i style="height:3px;width:250px;background:#d8a967;margin:30px auto"></i><div style="font:700 27px Inter;letter-spacing:7px">BRUSH-ON &nbsp; 7 g</div><div style="font-size:22px;margin-top:20px;opacity:.8">Keep away from skin and eyes</div></div>`).join('')}</div><div style="position:absolute;left:0;right:0;top:20px;height:5px;background:#d8a967"></div><div style="position:absolute;left:0;right:0;bottom:20px;height:5px;background:#d8a967"></div>`), 'grain', 60);
const T = '#a9523c', arrows = `<svg width="150" height="190" viewBox="0 0 150 190"><g fill="none" stroke="${T}" stroke-width="13" stroke-linecap="round" stroke-linejoin="round"><path d="M42 145V30M14 60L42 28L70 60M108 145V30M80 60L108 28L136 60M10 176H140"/></g></svg>`,
  glass = `<svg width="130" height="190" viewBox="0 0 130 190"><g fill="none" stroke="${T}" stroke-width="12" stroke-linejoin="round" stroke-linecap="round"><path d="M22 14H108L100 72Q92 108 65 108Q38 108 30 72ZM65 108V170M34 176H96M72 18L58 44L76 56L62 82"/></g></svg>`,
  rain = `<svg width="170" height="190" viewBox="0 0 170 190"><g fill="none" stroke="${T}" stroke-width="12" stroke-linejoin="round" stroke-linecap="round"><path d="M14 100Q20 44 85 44Q150 44 156 100Q138 84 120 100Q102 84 85 100Q68 84 50 100Q32 84 14 100M85 100V160Q85 180 104 176M40 8V20M85 4V22M130 8V20"/></g></svg>`;
await shot('crate_icons', 768, 384, full('#f1e6d5', `<div style="position:absolute;inset:20px;border:5px solid ${T};border-radius:14px"></div><div style="position:absolute;inset:0;display:flex;align-items:center;justify-content:space-evenly;padding:0 46px">${arrows}${glass}${rain}</div>`), 'grain', 22);
await shot('crate_label', 768, 512, full('#f6eee1', `<div style="position:absolute;inset:34px"><div style="display:flex;justify-content:space-between;border-bottom:5px solid;padding-bottom:16px"><div><b style="font-size:34px">SALON SUPPLIES</b><div style="font-size:24px;margin-top:6px">Hair colour and nail polish</div></div><div style="font:700 66px/1 Inter;color:${T}">1/1</div></div>
  <div style="display:flex;justify-content:space-between;margin-top:22px;font-size:24px;line-height:1.6"><div>Handle with care<br>Keep upright<br>Store below 25°C</div><div style="text-align:right">Glass bottles<br>One carton<br>46 x 34 x 30 cm</div></div><div style="display:flex;gap:7px;margin-top:26px;height:120px">${Array.from({ length: 62 }, (_, k) => `<i style="width:${[3, 6, 3, 9, 4, 7][(k * 7) % 6]}px;height:100%"></i>`).join('')}</div></div>`), 'grain', 14);
await shot('uv_timer', 512, 256, full('#0b0909', `<div style="position:absolute;inset:0;display:flex;align-items:center;justify-content:center;gap:26px;color:#ffd9a6"><b style="font:700 170px/1 Inter;letter-spacing:6px;text-shadow:0 0 22px #ff9d3f">60</b><span style="font:700 46px Inter;padding-top:70px">sec</span></div>`), null);
await shot('tray_numbers', 1024, 512, full('#f1ebe2', [0, 1].map((r) => [0, 1, 2, 3, 4].map((c) => `<b style="position:absolute;left:${c * 204.8}px;width:204.8px;text-align:center;font:700 40px/1 Inter;${r ? 'bottom:0' : 'top:0'}">${r * 5 + c + 1}</b>`).join('')).join('')), null);
// Emery board: mineral grit, coarser on one half, with filing dust down the middle
await p.setViewportSize({ width: 256, height: 1024 });
await p.evaluate(() => { const x = document.getElementById('x'); x.style.cssText = 'width:256px;height:1024px'; x.innerHTML = ''; const c = document.createElement('canvas'); [c.width, c.height] = [256, 1024]; c.style.mixBlendMode = 'normal'; x.append(c); const g = c.getContext('2d'), d = g.createImageData(256, 1024); let s = 11; const r = () => ((s = (s * 16807) % 2147483647) / 2147483647);
  for (let j = 0; j < 1024; j++) for (let i = 0; i < 256; i++) { const k = (j * 256 + i) * 4, a = r(), b = r(); let v = 118 + 46 * (a - .5) * 2 + (b > .965 ? 80 : 0) - (b < .05 ? 50 : 0); const e = Math.abs(i - 128 + 16 * Math.sin(j / 90)) / (46 + 14 * Math.sin(j / 37)); if (Math.abs(j - 512) < 400 && e < 1) v += (1 - e) * 78 * (.35 + .65 * r()) * (1 - Math.abs(j - 512) / 420); d.data[k] = v; d.data[k + 1] = v * .955; d.data[k + 2] = v * .89; d.data[k + 3] = 255; } g.putImageData(d, 0, 0); });
await p.screenshot({ path: new URL('labels/file_grit.png', import.meta.url).pathname });
await b.close();
