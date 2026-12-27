// Renders the textures drawn in game (nail designs, door sign, fallen hair)
// from the same artwork as the interface. Run: node tools/textures.mjs
import { createRequire } from 'module';
import { readFileSync, mkdirSync } from 'fs';
const { chromium } = createRequire(import.meta.url)('playwright');
const web = new URL('../nz-salon/web/', import.meta.url).pathname;
mkdirSync(`${web}img/nails`, { recursive: true });
const b = await chromium.launch(), p = await b.newPage();
const font = readFileSync(`${web}fonts/inter.woff2`).toString('base64');
await p.setContent(`<style>@font-face{font-family:Inter;src:url(data:font/woff2;base64,${font});font-weight:100 900}body{margin:0;background:transparent;font-family:Inter}</style><div id="x"></div>`);
await p.addScriptTag({ path: `${web}js/art.js` });
const shot = async (html, w, h, file) => {
  await p.setViewportSize({ width: w, height: h });
  await p.evaluate(async (m) => { document.getElementById('x').innerHTML = m; await document.fonts.ready; }, html);
  await p.screenshot({ path: `${web}img/${file}`, omitBackground: true });
};
for (const id of await p.evaluate(() => Object.keys(Art.DESIGN).filter((k) => k !== 'none'))) {
  const inner = await p.evaluate((k) => Art.DESIGN[k](), id);
  await shot(`<svg width="128" height="256" viewBox="0 0 100 200">${inner}</svg>`, 128, 256, `nails/${id}.png`);
}
for (const [file, top, word, c] of [['sign_open', "Come in, we're", 'OPEN', '#08afa2'], ['sign_closed', "Sorry, we're", 'CLOSED', '#9ea5aa']]) {
  await shot(`<svg width="512" height="292" viewBox="0 0 512 292"><rect x="4" y="4" width="504" height="284" rx="22" fill="#08090a" stroke="${c}" stroke-width="7"/><text x="256" y="96" text-anchor="middle" font-size="34" font-weight="500" fill="#f2f4f5">${top}</text><text x="256" y="206" text-anchor="middle" font-size="102" font-weight="750" letter-spacing="-1" fill="${c}">${word}</text></svg>`, 512, 292, `${file}.png`);
}
for (const n of [1, 2, 3]) {   // near-white strands: the game tints them to the hair that was cut
  let s = n * 9973, r = () => ((s = (s * 16807) % 2147483647) / 2147483647), o = '';
  for (let i = 0; i < 46; i++) {
    const x = 40 + r() * 176, y = 40 + r() * 176, a = r() * 6.28, l = 26 + r() * 46, k = (r() - 0.5) * 60, v = 150 + Math.floor(r() * 105);
    o += `<path d="M${x},${y}q${Math.cos(a) * l / 2 - Math.sin(a) * k},${Math.sin(a) * l / 2 + Math.cos(a) * k} ${Math.cos(a) * l},${Math.sin(a) * l}" stroke="rgb(${v},${v},${v})" stroke-width="${(1.6 + r() * 3).toFixed(1)}" fill="none" stroke-linecap="round"/>`;
  }
  await shot(`<svg width="256" height="256">${o}</svg>`, 256, 256, `hair${n}.png`);
}
const art = new URL('../art/', import.meta.url).pathname;
await p.setViewportSize({ width: 2048, height: 1024 });
await p.evaluate(async () => { document.getElementById('x').innerHTML = `<svg width="2048" height="1024" viewBox="0 0 2048 1024"><rect width="2048" height="1024" fill="#08090a"/><path d="M0,800C420,700 760,900 1180,800S1780,690 2048,770V1024H0Z" fill="#08afa2"/><path d="M0,850C420,750 760,950 1180,850S1780,740 2048,820V1024H0Z" fill="#067f76"/><text x="150" y="440" font-size="250" font-weight="800" letter-spacing="-9" fill="#f2f4f5">NZ Salon</text><text x="162" y="560" font-size="74" font-weight="500" fill="#0fd4c4">Salon supply, delivered</text><g transform="translate(1540 640) scale(2.6)">${[['#c41626', 0], ['#ec247a', 52], ['#96d6be', 104]].map(([c, x]) => `<g transform="translate(${x} 0)"><rect x="8" y="-150" width="24" height="78" rx="6" fill="#212426"/><path d="M0,-52Q0,-72 12,-72H28Q40,-72 40,-52V0H0Z" fill="${c}"/><path d="M8,-46V-8" stroke="#fff" stroke-opacity=".45" stroke-width="4" stroke-linecap="round"/></g>`).join('')}</g><rect x="64" y="64" width="1920" height="896" fill="none" stroke="#fff" stroke-opacity=".35" stroke-width="3" stroke-dasharray="18 14"/><text x="1960" y="110" text-anchor="end" font-size="28" fill="#9ea5aa">Safe area. Delete this guide before exporting</text></svg>`; await document.fonts.ready; });
await p.screenshot({ path: `${art}truck_livery_template.png` });
await p.setViewportSize({ width: 512, height: 512 });
await p.evaluate(async () => { document.getElementById('x').innerHTML = `<svg width="512" height="512" viewBox="0 0 1216 256" preserveAspectRatio="none"><rect width="1216" height="256" fill="#0b0c0d"/><text x="608" y="178" text-anchor="middle" font-size="176" font-weight="750" letter-spacing="-4" fill="#e9fbf9">NZ Salon</text><rect x="318" y="216" width="580" height="9" rx="4.5" fill="#08afa2"/></svg>`; await document.fonts.ready; });
await p.screenshot({ path: `${art}mlo_sign.png` });
await b.close();
