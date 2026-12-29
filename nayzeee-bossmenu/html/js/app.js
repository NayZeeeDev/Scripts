'use strict';
// Shell: opening, navigation, live updates, keyboard and messages from the game.

const App = {
  current: null,
  isOpen: false,
  isAway: false,
  worldHints: [],
  unread: 0,
  refreshTimer: null,

  /* Opening ---------------------------------------------------------------- */

  open(payload) {
    App.resetView();
    Object.assign(UI, { mode: payload.mode, config: payload.config, me: payload.me, job: payload.job || null });
    App.unread = payload.unread || 0;
    document.documentElement.style.setProperty('--d', payload.config.danger || '229 72 77');
    Theme.apply(UI.job?.accent);
    $('#version').textContent = `v${UI.config.version}`;
    App.isOpen = true;
    $('#shell').hidden = false;
    App.go(App.visiblePages()[0]);
  },

  /** Clears everything a previous company or mode left behind. */
  resetView() {
    Modal.closeAll();
    Popup.close();
    Tip.hide();
    if (Studio.isOpen) Studio.hide();
    Object.values(Pages).forEach((page) => { page.data = null; });
    App.current = null;
    App.setAway(false);
  },

  close() {
    if (!App.isOpen) return;
    App.isOpen = false;
    App.resetView();
    $('#shell').hidden = true;
    $('#page').innerHTML = '';
    App.updateHints();
  },

  requestClose() {
    App.close();
    post('close');
  },

  /** Hides the shell but keeps its state, for the outfit editor and in-world placement. */
  setAway(isAway) {
    App.isAway = isAway;
    $('#shell').classList.toggle('away', isAway);
  },

  /* Navigation ------------------------------------------------------------- */

  visiblePages() {
    if (UI.mode === 'wardrobe') return ['wardrobe'];
    if (UI.mode === 'creator') return UI.job ? ['companies', 'general', 'grades', 'catalog', 'points'] : ['companies'];
    return Object.keys(Pages).filter((id) => Pages[id].mode !== 'creator' && (!Pages[id].allowed || Pages[id].allowed()));
  },

  isShowing(page) { return App.isOpen && App.current === page; },

  go(id) {
    const page = Pages[id];
    if (!page) return;
    App.current?.leave?.();
    Popup.close();
    Tip.hide();
    App.current = page;
    App.currentId = id;
    page.data = null;
    $('#title').textContent = page.title;
    $('#subtitle').textContent = page.subtitle;
    // a fresh element drops the previous page's listeners
    const old = $('#page');
    const root = old.cloneNode(false);
    old.replaceWith(root);
    App.renderRail();
    page.mount(root);
    page.load();
    App.updateHints();
  },

  renderRail() {
    const pages = App.visiblePages();
    const groups = [];
    pages.forEach((id) => {
      const name = UI.mode === 'creator' && id === 'grades' ? 'Company setup' : Pages[id].group;
      let group = groups.find((entry) => entry.name === name);
      if (!group) groups.push(group = { name, ids: [] });
      group.ids.push(id);
    });
    const { me, job, config } = UI;
    const item = (id) => `<button class="nav-item ${App.currentId === id ? 'active' : ''}" data-page="${id}">${icon(Pages[id].icon)}<span class="clip">${Pages[id].title}</span>${id === 'inbox' && App.unread ? `<span class="count hot">${App.unread}</span>` : ''}</button>`;
    $('#rail').innerHTML = `
      <div class="rail-top"><span class="logo">${picture(job?.logo, job ? 'building' : 'city')}</span><div class="grow"><div class="name clip">${esc(job ? job.label : 'All companies')}</div><div class="sub clip">${esc(job ? job.name : 'Server wide')}</div></div></div>
      <nav class="nav scroll">${groups.map((group) => `<div class="nav-group"><span class="label">${group.name}</span><span class="count">${group.ids.length}</span></div>${group.ids.map(item).join('')}`).join('')}</nav>
      <div class="rail-foot">
        ${me.asAdmin && UI.mode === 'boss' ? `<button class="btn sm block" data-back>${icon('arrow-left')}Job creator</button>` : ''}
        ${me.canToggleDuty ? `<button class="duty" data-duty><span>${me.onDuty ? 'On duty' : 'Off duty'}</span><span class="switch ${me.onDuty ? 'on' : ''}"></span></button>` : ''}
        <div class="row"><span class="avatar">${esc(fmt.initials(me.name))}</span><div class="grow"><div class="clip" style="font-weight:600">${esc(me.name)}</div><div class="muted clip" style="font-size: calc(11 * var(--u))">${esc(me.gradeLabel)}</div></div></div>
        <div class="row wrap" style="gap: calc(6 * var(--u))"><span class="chip" title="Framework">${icon('server')}${esc(config.framework)}</span><span class="chip" title="Banking">${icon('building-columns')}${esc(config.banking)}</span><span class="chip" title="Inventory">${icon('box')}${esc(config.inventory)}</span></div>
      </div>`;
  },

  setUnread(count) {
    if (App.unread === count) return;
    App.unread = count;
    App.renderRail();
  },

  setJob(job) {
    UI.job = job;
    Theme.apply(job.accent);
    App.renderRail();
  },

  /* Job creator ------------------------------------------------------------ */

  async selectCompany(name) {
    const data = await api('creator:select', { name });
    if (!data) return;
    UI.job = data.job;
    Theme.apply(data.job.accent);
    App.go('general');
  },
  clearCompany() {
    UI.job = null;
    Theme.apply();
    App.go('companies');
  },
  /** Back from a company opened as administrator to the creator. */
  async openCreator() {
    UI.mode = 'creator';
    App.clearCompany();
  },

  /* Live updates ------------------------------------------------------------ */

  push({ topic, onDuty }) {
    if (!App.isOpen) return;
    if (topic === 'duty') { UI.me.onDuty = onDuty; App.renderRail(); return; }
    if (topic === 'inbox' && App.current !== Pages.inbox) App.setUnread(App.unread + 1);
    if (!App.current?.topics.includes(topic)) return;
    clearTimeout(App.refreshTimer);
    const page = App.current;
    App.refreshTimer = setTimeout(() => { if (App.isShowing(page)) page.load(true); }, 250);
  },

  /* Keyboard ---------------------------------------------------------------- */

  updateHints() {
    if (App.isAway && !Studio.isOpen) return Hints.render(App.worldHints);
    if (Studio.isOpen) return Hints.render([...(Studio.isPreview ? [] : [{ key: ['Ctrl', 'S'], label: 'Save', primary: true }]), { key: 'Drag', label: 'Rotate' }, { key: 'Esc', label: 'Back' }]);
    if (!App.isOpen) return Hints.render(App.worldHints);
    if (Modal.top) return Hints.render([...(Modal.top.canSave ? [{ key: ['Ctrl', 'S'], label: 'Confirm', primary: true }] : []), { key: 'Esc', label: 'Back' }]);
    const hints = [];
    if (App.current?.saves) hints.push({ key: ['Ctrl', 'S'], label: 'Save', primary: true });
    if ($('#page [data-search]')) hints.push({ key: '/', label: 'Search' });
    if (App.visiblePages().length > 1) hints.push({ key: 'Tab', label: 'Next page' });
    hints.push({ key: 'Esc', label: 'Close' });
    return Hints.render(hints);
  },

  escape() {
    if (Popup.element) return Popup.close();
    if (Modal.top) return Modal.top.close();
    if (Studio.isOpen) return Studio.close();
    return App.requestClose();
  },

  save() {
    if (Modal.top) { if (Modal.top.canSave) Modal.top.submit(); return; }
    if (Studio.isOpen) { const button = $('#studio [data-do=save]'); if (button) Studio.save(button); return; }
    if (App.current?.saves) App.current.save();
  },

  keydown(event) {
    if (!App.isOpen || (App.isAway && !Studio.isOpen)) return;
    const isTyping = /^(INPUT|TEXTAREA)$/.test(document.activeElement?.tagName);
    if (event.key === 'Escape') { event.preventDefault(); App.escape(); return; }
    if (event.key.toLowerCase() === 's' && (event.ctrlKey || event.metaKey)) { event.preventDefault(); App.save(); return; }
    if (Modal.top || Studio.isOpen) return;
    if (event.key === '/' && !isTyping) { event.preventDefault(); $('#page [data-search]')?.focus(); return; }
    if (event.key === 'Tab' && !isTyping) {
      event.preventDefault();
      const pages = App.visiblePages();
      const step = event.shiftKey ? -1 : 1;
      App.go(pages[(pages.indexOf(App.currentId) + step + pages.length) % pages.length]);
    }
  },

  /* Messages from the game --------------------------------------------------- */

  MESSAGES: {
    open: (data) => App.open(data),
    close: () => App.close(),
    push: (data) => App.push(data),
    toast: (data) => Toast.show(data),
    hirePrompt: (data) => Invite.show(data),
    hireClosed: () => Invite.hide(),
    copy: (data) => copyText(data.text),
    hints: (data) => { App.worldHints = data.hints || []; App.updateHints(); },
    suspend: (data) => {
      App.setAway(data.suspended);
      $('#modals').hidden = data.suspended;
      App.updateHints();
    },
  },

  init() {
    Studio.init();
    $('#close').addEventListener('click', App.requestClose);
    $('#rail').addEventListener('click', (event) => {
      const page = event.target.closest('[data-page]');
      if (page) return App.go(page.dataset.page);
      if (event.target.closest('[data-back]')) { UI.mode = 'creator'; return App.go('general'); }
      const duty = event.target.closest('[data-duty]');
      if (!duty) return undefined;
      return busy(duty, async () => {
        const data = await api('duty:toggle');
        if (data) { UI.me.onDuty = data.onDuty; App.renderRail(); }
      });
    });
    document.addEventListener('keydown', App.keydown);
    window.addEventListener('message', (event) => App.MESSAGES[event.data?.action]?.(event.data.data || {}));
    // one timer drives every countdown on the page
    setInterval(() => {
      $$('[data-until]').forEach((element) => { element.textContent = fmt.duration(Number(element.dataset.until) - Date.now() / 1000); });
    }, 1000);
    if (IN_GAME) return;
    // plain browser: load sample data and open straight away
    const script = document.createElement('script');
    script.src = 'mock.js';
    document.body.append(script);
  },
};

App.init();
