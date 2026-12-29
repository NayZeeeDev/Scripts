// Renders the textures drawn in game (nail art, door sign, truck sign, fallen hair)
// from the interface's own artwork and fonts. Run: node tools/textures.mjs
import { createRequire } from 'module';
import { readFileSync, mkdirSync } from 'fs';
const { chromium } = createRequire(import.meta.url)('playwright');
const web = new URL('../nayzeee-salon/web/', import.meta.url).pathname;
mkdirSync(`${web}img/nails`, { recursive: true });
const app = readFileSync(`${web}app.js`, 'utf8'), css = readFileSync(`${web}styles.css`, 'utf8');
const between = (a, b) => app.slice(app.indexOf(a), app.indexOf(b, app.indexOf(a)));
const b = await chromium.launch(), p = await b.newPage();
await p.setContent(`<style>${css.match(/@font-face\{[^}]*\}/g).join('')}body{margin:0;background:transparent}</style><div id="x"></div>`);
await p.addScriptTag({ content: between('const times =', 'const paths') + between('function motif(i)', 'const tips = [') + ';window.motif = motif;' });
const shot = async (html, w, h, file) => {
  await p.setViewportSize({ width: w, height: h });
  await p.evaluate(async (m) => { document.getElementById('x').innerHTML = m; await document.fonts.ready; }, html);
  await p.screenshot({ path: `${web}img/${file}`, omitBackground: true });
};
const cfg = readFileSync(new URL('../nayzeee-salon/config/services.lua', import.meta.url), 'utf8');
const ids = [...cfg.slice(cfg.indexOf('Config.Designs')).split('\n}')[0].matchAll(/id = '(\w+)'/g)].map((m) => m[1]);
for (const [i, id] of ids.entries()) await shot(`<svg width="128" height="230" viewBox="0 0 50 90" style="display:block">${await p.evaluate((k) => motif(k), i)}</svg>`, 128, 230, `nails/${id}.png`);
const frame = (w, h, body) => `<svg width="${w}" height="${h}" viewBox="0 0 ${w} ${h}" style="display:block"><defs><linearGradient id="wood" x2="1" y2="1"><stop stop-color="#6b422d"/><stop offset=".3" stop-color="#2b1810"/><stop offset=".65" stop-color="#4a2c1d"/><stop offset="1" stop-color="#6b422d"/></linearGradient></defs>${body}</svg>`;
for (const [file, top, word, bg, ink, line] of [['sign_open', 'Come on in, we are', 'OPEN', '#f6ead9', '#2b1810', '#9e2a3b'], ['sign_closed', 'Sorry, we are', 'CLOSED', '#2b1810', '#f6ead9', '#d8a967']])
  await shot(frame(512, 292, `<rect width="512" height="292" rx="26" fill="url(#wood)"/><rect x="15" y="15" width="482" height="262" rx="15" fill="${bg}"/><rect x="25" y="25" width="462" height="242" rx="9" fill="none" stroke="#d8a967" stroke-width="2"/><g text-anchor="middle" fill="${ink}" font-family="PlayfairDisplay"><text x="256" y="100" font-size="34">${top}</text><text x="256" y="205" font-size="98" font-weight="700" letter-spacing="3">${word}</text></g><path d="M196 234H316" stroke="${line}" stroke-width="4" stroke-linecap="round"/>`), 512, 292, `${file}.png`);
await shot(frame(1024, 470, `<rect width="1024" height="470" rx="18" fill="#2b1810"/><rect x="16" y="16" width="992" height="438" rx="11" fill="none" stroke="#d8a967" stroke-width="4"/><g text-anchor="middle" font-family="PlayfairDisplay"><text x="512" y="236" font-size="176" fill="#f6ead9">Vanity</text><text x="512" y="352" font-size="82" fill="#d8a967">Salon Supply</text></g><path d="M392 398H632" stroke="#c2495a" stroke-width="6" stroke-linecap="round"/>`), 1024, 470, 'truck_sign.png');
for (const n of [1, 2, 3]) {   // near-white strands: the game tints them to the hair that was cut
  let s = n * 9973, r = () => ((s = (s * 16807) % 2147483647) / 2147483647), o = '';
  for (let i = 0; i < 46; i++) {
    const x = 40 + r() * 176, y = 40 + r() * 176, a = r() * 6.28, l = 26 + r() * 46, k = (r() - 0.5) * 60, v = 150 + Math.floor(r() * 105);
    o += `<path d="M${x},${y}q${Math.cos(a) * l / 2 - Math.sin(a) * k},${Math.sin(a) * l / 2 + Math.cos(a) * k} ${Math.cos(a) * l},${Math.sin(a) * l}" stroke="rgb(${v},${v},${v})" stroke-width="${(1.6 + r() * 3).toFixed(1)}" fill="none" stroke-linecap="round"/>`;
  }
  await shot(`<svg width="256" height="256">${o}</svg>`, 256, 256, `hair${n}.png`);
}
await b.close();
