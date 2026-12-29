'use strict';
// The parts that live over the game world: the key prompt, the guide card on the
// right and the studio portrait. app.js draws every other screen.
(() => {
  const live = typeof window.GetParentResourceName === 'function';
  const el = (tag, cls, text) => {
    const node = document.createElement(tag);
    if (cls) node.className = cls;
    if (text != null) node.textContent = text;
    return node;
  };
  const SVG = 'http://www.w3.org/2000/svg';
  const corners = () =>
    [0, 1, 2, 3].map((i) => {
      const svg = document.createElementNS(SVG, 'svg'),
        use = document.createElementNS(SVG, 'use');
      svg.setAttribute('class', 'corner c' + i);
      use.setAttribute('href', '#corner');
      svg.append(use);
      return svg;
    });

  // Guide: built once, then only its text and bar change, so it can update often.
  const guide = document.querySelector('#guide');
  guide.className = 'frame right';
  const title = el('h2'),
    hint = el('p'),
    bar = el('div', 'meter'),
    fill = el('i'),
    rows = el('div', 'readouts');
  bar.append(fill);
  guide.append(...corners(), el('small', '', 'What to do'), title, hint, bar, rows);
  function showGuide(g) {
    guide.classList.toggle('show', !!g);
    if (!g) return;
    title.textContent = g.title || '';
    hint.textContent = g.hint || '';
    bar.hidden = typeof g.value !== 'number';
    if (!bar.hidden) fill.style.width = Math.max(0, Math.min(1, g.value)) * 100 + '%';
    const list = Array.isArray(g.rows) ? g.rows : [];
    while (rows.children.length > list.length) rows.lastChild.remove();
    while (rows.children.length < list.length) {
      const row = el('div', 'row');
      row.append(el('span'), el('b'));
      rows.append(row);
    }
    list.forEach(([name, value], i) => {
      rows.children[i].firstChild.textContent = name;
      rows.children[i].lastChild.textContent = value;
    });
  }

  const prompt = document.querySelector('#prompt');
  prompt.className = 'frame key';
  function showPrompt(p) {
    prompt.classList.toggle('show', !!p);
    if (!p) return;
    const text = el('div');
    text.append(el('b', '', p.title), el('p', '', p.sub || ''));
    prompt.replaceChildren(...corners(), el('kbd', '', p.key), text);
    if (p.also) prompt.append(el('kbd', 'second', p.also.key), el('span', '', p.also.text));
  }

  // The game's cut-out headshot on a warm studio backdrop, small enough to store.
  function portrait(txd) {
    const send = (image) =>
      fetch(`https://${GetParentResourceName()}/portraitReady`, { method: 'POST', headers: { 'Content-Type': 'application/json; charset=UTF-8' }, body: JSON.stringify({ image }) }).catch(() => {});
    const img = new Image();
    img.crossOrigin = 'anonymous';
    img.onerror = () => send(false);
    img.onload = () => {
      try {
        const c = document.createElement('canvas');
        [c.width, c.height] = [360, 400];
        const x = c.getContext('2d'),
          g = x.createRadialGradient(180, 150, 30, 180, 190, 300);
        g.addColorStop(0, '#d9bfa4');
        g.addColorStop(1, '#8d6a50');
        x.fillStyle = g;
        x.fillRect(0, 0, 360, 400);
        x.drawImage(img, -20, 0, 400, 400);
        send(c.toDataURL('image/jpeg', 0.86));
      } catch {
        send(false);
      }
    };
    img.src = `https://nui-img/${txd}/${txd}?t=${Date.now()}`;
  }

  const handlers = { guide: (m) => showGuide(m.data), prompt: (m) => showPrompt(m.data), portrait: (m) => portrait(m.txd) };
  window.addEventListener('message', ({ data: m }) => {
    if (m && Object.prototype.hasOwnProperty.call(handlers, m.action)) handlers[m.action](m);
  });

  // Outside the game: show what the player would see beside each screen.
  if (!live) {
    const samples = {
      manicure: { title: 'Paint them on', hint: 'Hold left click and glide the brush over each nail' },
      mix: { title: 'Mix the colour', hint: 'Pour, whisk, then test a strand. Dark hair needs Lightener before a lighter shade shows' },
      cut: { title: 'Cut freehand', hint: 'Click to snip. Enter finishes', rows: [['Blades', '31 cm'], ['Target', '12 cm']] },
      colour: { title: 'Paint it through', hint: 'Hold left click and brush every part', value: 0.7 },
    };
    window.addEventListener('salon:screen', ({ detail }) => {
      showGuide(samples[detail]);
      showPrompt(detail === 'shift' && { key: 'E', title: 'Start the consultation', sub: 'Excited', also: { key: 'G', text: 'Handheld mode' } });
    });
    window.dispatchEvent(new CustomEvent('salon:screen', { detail: 'kiosk' }));
  }
})();
