/* ═══════════════════════════════════════════════════════════
   NAYZEEE BANKING — THE BANK SITES
   Loaded after app.js. Dresses the bank window as the bank whose
   counter (or machine) the player is at: colours, lettering, logo
   and address, dark or light, the browser bar and the sign-in.
   The site comes from Config.Sites, inside every payload.
   ═══════════════════════════════════════════════════════════ */

const SITE = { now: null, mode: 'dark', hist: [], at: -1, moving: false, signing: null };
const $id = (id) => document.getElementById(id);

const SLUG = { dashboard: 'overview', transactions: 'ledger', savings: 'vault', pending: 'pending', tiers: 'membership',
  shared: 'shared-accounts', cards: 'cards', society: 'business', loans: 'loans', bills: 'bills', scheduled: 'transfers',
  invest: 'investments', statements: 'statements', settings: 'settings' };

function savePrefs(p) {
  fetch(`https://${RES}/prefs`, { method: 'POST', headers: { 'Content-Type': 'application/json; charset=UTF-8' }, body: JSON.stringify(p) }).catch(() => {});
}

/* ── colours ──────────────────────────────────────────────── */
const mixHex = (a, b, t) => {
  const x = hexToRgb(a), y = hexToRgb(b);
  return `rgb(${x.map((v, i) => Math.round(v + (y[i] - v) * t)).join(',')})`;
};
/** Black or white, whichever reads on this colour. */
const inkOn = (hex) => {
  const [r, g, b] = hexToRgb(hex).map(v => { v /= 255; return v <= .03928 ? v / 12.92 : ((v + .055) / 1.055) ** 2.4; });
  return .2126 * r + .7152 * g + .0722 * b > .24 ? '#0a0d10' : '#ffffff';
};
const SITE_VARS = ['--a', '--a-ink', '--bg', '--surface', '--page', '--rail', '--art-base', '--hot', '--hot-ink'];

/** Back to the house look, for the Banking Manager. */
function clearSite() {
  const root = document.documentElement;
  SITE_VARS.forEach(v => root.style.removeProperty(v));
  root.classList.remove('light');
  delete root.dataset.site;
  SITE.now = null;
}

function applySite(site) {
  if (!site) return;
  SITE.now = site;
  SITE.danger = document.documentElement.style.getPropertyValue('--d') || '229 72 77';   // Config.UI.danger
  SITE.mode = site.mode === 'light' ? 'light' : 'dark';
  document.documentElement.dataset.site = site.style;
  setRail(!!site.rail);
  document.querySelectorAll('[data-sitename]').forEach(n => { n.textContent = site.name; });
  $id('urlHost').textContent = site.domain;
  paintSite();
}

/** The bank's logo into this element. A logo at least `wide` times as broad as it
    is tall goes in whole, and as it says the name itself, the name written beside
    it steps aside. Otherwise it is the badge with the name. The drawn mark holds
    the place, and stays when there is no picture or it will not load. */
function siteLogo(node, wide) {
  const s = SITE.now, by = node.parentElement, logo = (s && s.logo) || {}, light = SITE.mode === 'light';
  const full = wide && (light ? logo.light : logo.full), icon = (light && logo.iconLight) || logo.icon;
  const key = [s && s.id, full, icon].join('|');
  if (node.dataset.logo === key) return;      // already showing it
  node.dataset.logo = key;
  const show = (el, whole) => { node.replaceChildren(el); if (by) by.classList.toggle('whole-logo', !!whole); };
  const load = (url, ok) => {
    const img = new Image();
    img.alt = s.name;
    img.onload = () => { if (node.dataset.logo === key) ok(img); };
    img.src = url;
  };
  const badge = () => { if (icon) load(icon, img => show(img)); };
  const hold = document.createElement('template');
  hold.innerHTML = bankMark(s ? s.style : 'fleeca');
  show(hold.content.firstChild);
  if (full) load(full, img => (img.naturalWidth >= img.naturalHeight * wide ? show(img, true) : badge()));
  else badge();
}
function siteLogos() {
  document.querySelectorAll('[data-sitemark]').forEach(n => siteLogo(n, n.classList.contains('brand-m') && !SITE.rail ? 1.9 : 0));
  const si = document.querySelector('.si-mark'), tk = document.querySelector('.tk-mark');
  if (si) siteLogo(si, 1.25);
  if (tk) siteLogo(tk);
}

/* ── the sidebar: names, or icons only ────────────────────── */
/** Icons only, floating beside the page; the arrow turns to bring the names back. */
function setRail(on) {
  SITE.rail = on;
  $id('bank').classList.toggle('rail', on);
  const btn = $id('railBtn');
  btn.innerHTML = `<i class="fa-solid fa-arrow-${on ? 'right' : 'left'}"></i>`;
  btn.title = on ? 'Show the names' : 'Icons only';
  btn.setAttribute('aria-expanded', String(!on));
  siteLogos();
}
$id('railBtn').addEventListener('click', (e) => {
  e.stopPropagation();
  setRail(!SITE.rail);
  if (S.data && S.data.config.site) S.data.config.site.rail = SITE.rail;
  savePrefs({ rail: SITE.rail });
});

/** The site's colours for the mode it is in. */
function paintSite() {
  const s = SITE.now;
  if (!s) return;
  const light = SITE.mode === 'light';
  const root = document.documentElement;
  const main = (light ? s.accentDark : s.accent) || s.accent;
  const set = (k, v) => root.style.setProperty(k, v);
  root.classList.toggle('light', light);
  const [r, g, b] = hexToRgb(main);
  set('--a', `${r} ${g} ${b}`);
  set('--a-ink', inkOn(main));
  // red text has to be darker to read on white
  set('--d', light ? SITE.danger.split(' ').map(v => Math.round(v * .8)).join(' ') : SITE.danger);
  set('--teal-rgb', `${r},${g},${b}`);
  set('--teal-wash', `rgba(${r},${g},${b},.1)`);
  set('--teal-edge', `rgba(${r},${g},${b},.36)`);
  set('--teal', main);
  set('--teal-hi', light ? main : (s.accentLight || main));
  set('--teal-lo', main);
  set('--bg', light ? mixHex('#f4f6f9', s.accent, .03) : mixHex('#08090b', s.accent, .035));
  set('--surface', light ? '#ffffff' : mixHex('#0b0d10', s.accent, .035));
  set('--page', light ? mixHex('#eff2f6', s.accent, .03) : mixHex('#090b0d', s.accent, .04));
  set('--rail', light ? '#ffffff' : mixHex('#060708', s.accent, .03));
  set('--art-base', light ? mixHex('#e9edf2', s.accent, .12) : mixHex('#07090b', s.accent, .1));
  siteLogos();
  const b2 = $id('modeBtn');
  b2.innerHTML = `<i class="fa-solid fa-${light ? 'moon' : 'sun'}"></i><span>${light ? 'Dark' : 'Light'}</span>`;
}

$id('modeBtn').addEventListener('click', () => {
  SITE.mode = SITE.mode === 'light' ? 'dark' : 'light';
  if (S.data && S.data.config.site) S.data.config.site.mode = SITE.mode;
  paintSite();
  savePrefs({ mode: SITE.mode });
});

/* ── the address bar: it follows the page, back and forward work ── */
function siteAddress(slug) { $id('urlPath').textContent = '/' + slug; }

/** Called by render() on every page shown. */
function siteVisit(page) {
  if (!document.body.classList.contains('signing')) siteAddress(SLUG[page] || page);
  if (!SITE.moving && SITE.hist[SITE.at] !== page) {
    SITE.hist = SITE.hist.slice(0, SITE.at + 1);
    SITE.hist.push(page);
    SITE.at = SITE.hist.length - 1;
  }
  $id('webBack').disabled = SITE.at <= 0;
  $id('webFwd').disabled = SITE.at >= SITE.hist.length - 1;
}
function siteReset() { SITE.hist = []; SITE.at = -1; }

function siteGo(step) {
  const to = SITE.at + step;
  if (to < 0 || to >= SITE.hist.length) return;
  SITE.at = to;
  S.page = SITE.hist[to];
  SITE.moving = true;
  chrome(); render();
  SITE.moving = false;
}
$id('webBack').addEventListener('click', () => siteGo(-1));
$id('webFwd').addEventListener('click', () => siteGo(1));
$id('webHome').addEventListener('click', () => { S.page = 'dashboard'; chrome(); render(); });
$id('webReload').addEventListener('click', async (e) => {
  const b = e.currentTarget;
  b.classList.add('spin');
  await refresh();
  setTimeout(() => b.classList.remove('spin'), 400);
});
$id('btnLogout').addEventListener('click', () => closeUI());
$id('siteBrand').addEventListener('click', () => { S.page = 'dashboard'; chrome(); render(); });

/* ── sign-in ──────────────────────────────────────────────── */
/** Types the customer in, then opens the site. Nothing is asked for: it is a
    page to look at, and a click or any key goes straight through. */
function signIn() {
  const s = SITE.now, box = $id('signin');
  if (!s || !s.signin || !box) return Promise.resolve();
  const t = s.signin.text || {}, total = Math.max(.6, s.signin.seconds) * 1000;
  const id = String((S.data.player.name || 'guest')).toLowerCase().normalize('NFD').replace(/[^a-z0-9 ]/g, '').trim().replace(/\s+/g, '.');

  box.innerHTML = `
    <div class="si-art">${bankArt(s.style)}</div>
    <div class="si-lead">
      <h2>${esc(s.tagline || s.name)}</h2>
      <ul>${(s.points || []).map(p => `<li><i class="fa-solid fa-check"></i>${esc(p)}</li>`).join('')}</ul>
    </div>
    <div class="si-card">
      <div class="si-logo"><span class="si-mark"></span><b>${esc(s.name)}</b></div>
      <h3>${esc(t.title || 'Sign in to your account')}</h3><p>${esc(t.sub || 'Online banking')}</p>
      <div class="si-f on" id="siId"><label>${esc(t.id || 'Customer ID')}</label><div><i class="fa-solid fa-user"></i><span></span></div></div>
      <div class="si-f" id="siPw"><label>${esc(t.password || 'Password')}</label><div><i class="fa-solid fa-lock"></i><span></span></div></div>
      <div class="si-go" id="siGo"><span>${esc(t.button || 'Sign in')}</span><i class="fa-solid fa-arrow-right"></i></div>
    </div>
    <span class="si-skip">${esc(t.skip || 'Click or press any key to skip')}</span>`;
  siteLogos();
  document.body.classList.add('signing');
  box.classList.remove('out');
  siteAddress('sign-in');

  return new Promise((done) => {
    const timers = [];
    const at = (ms, fn) => timers.push(setTimeout(fn, ms));
    const finish = (cut) => {
      if (SITE.signing !== finish) return;
      SITE.signing = null;
      timers.forEach(clearTimeout);
      document.body.classList.remove('signing');
      box.classList.add('out');
      siteAddress(SLUG[S.page] || S.page);
      setTimeout(() => { if (!SITE.signing) { box.innerHTML = ''; box.classList.remove('out'); } }, cut ? 0 : 320);
      done();
    };
    SITE.signing = finish;

    const idBox = box.querySelector('#siId'), pwBox = box.querySelector('#siPw'), go = box.querySelector('#siGo');
    const a = total * .12, idT = total * .36, pwT = total * .22;
    [...id].forEach((c, i) => at(a + idT * (i + 1) / id.length, () => { idBox.querySelector('span').textContent += c; }));
    at(a + idT + 60, () => { idBox.classList.remove('on'); pwBox.classList.add('on'); });
    for (let i = 0; i < 9; i++) at(a + idT + 90 + pwT * (i + 1) / 9, () => { pwBox.querySelector('span').textContent += '•'; });
    at(total * .8, () => { pwBox.classList.remove('on'); go.classList.add('busy'); go.innerHTML = `<i class="fa-solid fa-circle-notch"></i><span>${esc(t.busy || 'Signing in')}</span>`; });
    at(total, () => finish());
  });
}
/** Straight through (a click, a key), or away with it (the window closed). */
function endSignIn(cut) { if (SITE.signing) SITE.signing(cut); }
$id('signin').addEventListener('click', () => endSignIn());
