/* ═══════════════════════════════════════════════════════════
   NAYZEEE BANKING — THE BANKER
   Loaded last. The conversation at the counter: who is talking,
   what the player can ask for, the recordings and the subtitles.
   client/cl_banker.lua turns the camera and moves the face; the
   words are in locales/bankers.lua, the recordings in
   web/sounds/voice/<language>/<voice>/<line>.ogg.
   ═══════════════════════════════════════════════════════════ */

const TALK = { banker: null, options: [], open: false, run: 0, clip: null, cache: {} };

function bankerPost(name, body) {
  return fetch(`https://${RES}/${name}`, { method: 'POST', headers: { 'Content-Type': 'application/json; charset=UTF-8' }, body: JSON.stringify(body || {}) }).catch(() => {});
}

const talkLang = () => {
  const b = TALK.banker;
  return (b && (b.langs.find(l => l.id === b.lang) || b.langs[0])) || { id: 'en', lines: {}, menu: {} };
};

const GESTURE = { bye: 'bye', nevermind: 'bye', closed: 'sorry' };
const gestureFor = (line) => line.startsWith('greet') ? 'hello' : line.startsWith('welcome') ? 'explain' : (GESTURE[line] || 'sure');

/* ── voice and subtitles ──────────────────────────────────── */
function clipFor(line) {
  const b = TALK.banker, url = `sounds/voice/${b.lang}/${b.voice}/${line}.ogg`;
  if (!TALK.cache[url]) { const a = new Audio(url); a.preload = 'auto'; TALK.cache[url] = a; }
  return TALK.cache[url];
}

function subtitle(text) {
  const box = $id('subs');
  if (!text) return box.classList.remove('on');
  const b = TALK.banker;
  if (b && b.subtitles === false) return;
  box.innerHTML = `<b>${esc(b ? b.name : '')}</b><span>${esc(text)}</span>`;
  box.classList.add('on');
}

/** Play one line to its end. With no recording, or no sound, the subtitle
    stays up for as long as it takes to read. */
function playLine(line, text) {
  const b = TALK.banker;
  const read = 700 + text.length * 48;
  if (!(b.volume > 0)) return new Promise(r => { TALK.stop = r; setTimeout(r, read); });
  return new Promise((done) => {
    const clip = clipFor(line);
    let over = false;
    const end = () => { if (over) return; over = true; clip.onended = clip.onerror = null; done(); };
    TALK.stop = () => { try { clip.pause(); } catch (e) { /* nothing playing */ } end(); };
    clip.onended = end;
    clip.onerror = () => setTimeout(end, read);
    clip.volume = Math.max(0, Math.min(1, b.volume));
    try { clip.currentTime = 0; } catch (e) { /* not loaded yet */ }
    const p = clip.play();
    if (p && p.catch) p.catch(() => setTimeout(end, read));
    setTimeout(end, 12000);   // never stuck on a recording that will not end
  });
}

function hush() {
  TALK.run++;
  if (TALK.stop) { const s = TALK.stop; TALK.stop = null; s(); }
  subtitle('');
}

/** Say these lines one after another. A new line cuts off the one before. */
async function say(lines) {
  if (!TALK.banker) return;
  hush();
  const run = TALK.run;
  document.body.classList.add('speak');
  for (let line of lines) {
    let text = talkLang().lines[line];
    // a bank with no greeting of its own uses the plain one
    if (!text && line.startsWith('welcome_')) { line = 'welcome'; text = talkLang().lines[line]; }
    if (!text) continue;
    subtitle(text);
    bankerPost('bankerSpeak', { on: true, gesture: gestureFor(line) });
    await playLine(line, text);
    if (run !== TALK.run) return;
  }
  bankerPost('bankerSpeak', { on: false });
  await new Promise(r => setTimeout(r, 350));
  if (run !== TALK.run) return;
  subtitle('');
  if (!TALK.open) document.body.classList.remove('speak');
}

/* ── the choices ──────────────────────────────────────────── */
const TALK_ICON = { account: 'wallet', card: 'credit-card', loan: 'hand-holding-dollar', savings: 'vault', bills: 'file-invoice-dollar', leave: 'arrow-right-from-bracket' };

function drawTalk() {
  const b = TALK.banker, m = talkLang().menu, box = $id('talk');
  const item = (id, i) => `<button class="tk-o ${id === 'leave' ? 'leave' : ''}" data-talk="${id}" style="--i:${i}">
      <i class="fa-solid fa-${TALK_ICON[id] || 'comment'}"></i>
      <span><b>${esc(m[id] || id)}</b><small>${esc(m[id + '_sub'] || '')}</small></span>
      <kbd>${id === 'leave' ? 'ESC' : i + 1}</kbd></button>`;
  box.innerHTML = `
    <div class="tk-head">
      <span class="tk-mark">${SITE.now && SITE.now.logo ? `<img src="${esc(SITE.now.logo)}" alt="">` : bankMark(SITE.now ? SITE.now.style : 'fleeca')}</span>
      <div><b>${esc(b.name)}</b><small>${esc(m.role || 'Banker')}${SITE.now ? ' · ' + esc(SITE.now.name) : ''}</small></div>
      <div class="tk-lang">${b.langs.length > 1 ? b.langs.map(l => `<button class="${l.id === b.lang ? 'on' : ''}" data-lang="${esc(l.id)}" title="${esc(l.name)}">${esc(l.id)}</button>`).join('') : ''}</div>
    </div>
    <div class="tk-list">${[...TALK.options, 'leave'].map(item).join('')}</div>`;
}

function openTalk(m) {
  applyTheme(m.ui);
  applySite(m.site);
  TALK.banker = m.banker;
  TALK.options = m.options || [];
  TALK.greet = m.greet || [];
  TALK.open = true;
  TALK.picked = false;
  document.body.classList.add('speak', 'talking');
  drawTalk();
  if (m.banker.volume > 0) TALK.options.concat('nevermind').forEach(clipFor);   // ready before they are asked for
  say(TALK.greet);
}

function closeTalk() {
  TALK.open = false;
  document.body.classList.remove('talking');
}

function talkPick(id) {
  if (!TALK.open || TALK.picked) return;
  TALK.picked = true;
  closeTalk();
  if (id === 'leave') { say(['nevermind']); return bankerPost('talkLeave'); }
  say([id]);
  bankerPost('talkPick', { id });
}

$id('talk').addEventListener('click', (e) => {
  const lang = e.target.closest('[data-lang]');
  if (lang) {
    if (lang.dataset.lang === TALK.banker.lang) return;
    TALK.banker.lang = lang.dataset.lang;
    savePrefs({ lang: TALK.banker.lang });
    drawTalk();
    return say(TALK.greet.slice(-1));   // so the change is heard
  }
  const o = e.target.closest('[data-talk]');
  if (o) talkPick(o.dataset.talk);
});

document.addEventListener('keydown', (e) => {
  if (!TALK.open) return;
  if (e.key === 'Escape') return talkPick('leave');
  const n = parseInt(e.key, 10);
  if (n >= 1 && n <= TALK.options.length) talkPick(TALK.options[n - 1]);
});

window.addEventListener('message', (e) => {
  const m = e.data;
  if (!m) return;
  if (m.action === 'talk') openTalk(m);
  else if (m.action === 'talkEnd') { closeTalk(); hush(); document.body.classList.remove('speak'); }
  else if (m.action === 'say') { TALK.banker = m.banker; say([m.line]); }
});
