'use strict';
// In-game job creator. Everything here is refused by the server unless the player is an administrator.

const POINT_KINDS = {
  boss: { label: 'Boss menu', icon: 'briefcase' }, stash: { label: 'Stash', icon: 'box-open' },
  wardrobe: { label: 'Wardrobe', icon: 'shirt' }, duty: { label: 'Duty', icon: 'user-clock' },
};
const POINT_MODES = {
  target: { label: 'Target zone', icon: 'bullseye' }, marker: { label: 'Walk-in marker', icon: 'location-dot' },
  npc: { label: 'NPC', icon: 'person' }, prop: { label: 'Prop', icon: 'cube' },
};

/** Segmented picker that stores its choice on the wrapper, read back with pickValue. */
const segments = (name, options, value) => `<div class="seg-pick" data-pick="${name}" data-value="${value}">${Object.entries(options).map(([key, option]) => `<button type="button" data-option="${key}" class="${key === value ? 'on' : ''}">${icon(option.icon)}${option.label}</button>`).join('')}</div>`;
const pickValue = (root, name) => $(`[data-pick=${name}]`, root).dataset.value;
document.addEventListener('click', (event) => {
  const option = event.target.closest('[data-option]');
  if (!option) return;
  const group = option.closest('[data-pick]');
  $$('[data-option]', group).forEach((button) => button.classList.toggle('on', button === option));
  group.dataset.value = option.dataset.option;
  group.dispatchEvent(new Event('change', { bubbles: true }));
});

Pages.companies = {
  title: 'Job creator', subtitle: 'Every company on the server', icon: 'city', group: 'Job creator', mode: 'creator', topics: [],
  mount(root) {
    this.search = '';
    root.innerHTML = `<div class="bar-row">${searchBox('Company name or identifier')}<button class="btn primary" data-do="create">${icon('plus')}New company</button></div>
      <div class="table scroll col"><table><thead><tr><th>Company</th><th>Identifier</th><th>Society</th><th class="right">Ranks</th><th class="right">Points</th><th class="right">Items</th><th class="right">Actions</th></tr></thead><tbody id="jRows"></tbody></table><div id="jEmpty" class="col"></div></div>`;
    $('[data-search]', root).oninput = (event) => { this.search = event.target.value; this.render(); };
    onAction(root, { create: () => this.openCreate(), edit: (button) => busy(button, () => App.selectCompany(button.dataset.name)) });
  },
  async load(auto) {
    const data = await api('creator:jobs', { auto });
    if (!data || !App.isShowing(this)) return;
    this.data = data;
    this.render();
  },
  render() {
    if (!this.data) return;
    const rows = this.data.rows.filter((row) => matches(this.search, row.label, row.name));
    $('#jRows').innerHTML = rows.map((row) => `<tr class="${UI.job?.name === row.name ? 'selected' : ''}"><td><div class="row"><span class="logo" style="--a:${esc(row.accent)};width: calc(32 * var(--u));height: calc(32 * var(--u));font-size: calc(13 * var(--u))">${picture(row.logo, 'building')}</span>${esc(row.label)}</div></td>
      <td class="soft">${esc(row.name)}</td><td class="soft">${esc(row.society)}</td><td class="right num">${row.grades}</td><td class="right num">${row.points || '<span class="chip warn">None yet</span>'}</td><td class="right num">${row.items}</td>
      <td class="right"><button class="btn sm" data-do="edit" data-name="${esc(row.name)}">${icon('pen')}Edit</button></td></tr>`).join('');
    $('#jEmpty').innerHTML = rows.length ? '' : empty('city', this.data.rows.length ? 'No companies match.' : 'No companies yet.');
  },
  openCreate() {
    Modal.open({
      title: 'New company', icon: 'building',
      body: `<div class="form2">${field('Identifier', input('name', '', { max: 40, placeholder: 'bean_cafe' }), 'Lowercase, used in the database')}${field('Display name', input('label', '', { max: 60, placeholder: 'Bean Cafe' }))}</div>
        ${field('Society account', input('society', '', { max: 60, placeholder: `${this.data.suggestedPrefix}bean_cafe` }), 'Leave empty to use the suggested name')}
        ${field('Theme colour', input('accent', UI.config.accentPresets[0], { max: 7 }))}
        <div class="note">${icon('circle-info')}<span>It starts with two ranks, Recruit and Boss. Add ranks, items and points next.</span></div>`,
      submit: { label: 'Create', run: async (values) => {
        const done = await api('creator:create', { ...values, name: values.name.trim().toLowerCase(), society: values.society.trim() || undefined });
        if (done) await App.selectCompany(done.name);
        return !done;
      } },
    });
  },
};

Pages.general = {
  title: 'General settings', subtitle: 'Identity, access and defaults', icon: 'sliders', group: 'Company setup', mode: 'creator', topics: [], saves: true,
  mount(root) {
    root.innerHTML = `<div class="stack scroll grow" id="cForm" style="padding-right: calc(6 * var(--u))"></div>
      <div class="row" style="flex:none"><button class="btn danger" data-do="remove">${icon('trash')}Delete company</button><span class="grow"></span><button class="btn" data-do="open">${icon('up-right-from-square')}Open boss menu</button><button class="btn primary" data-do="save">Save changes</button></div>`;
    onAction(root, {
      save: () => this.save(), open: (button) => busy(button, () => api('creator:openCompany')),
      remove: () => Settings.deleteJob(this.data, () => App.clearCompany()),
    });
  },
  async load() {
    const data = await api('creator:general');
    if (!data || !App.isShowing(this)) return;
    this.data = data;
    $('#cForm').innerHTML = Settings.html(data, true);
    Settings.bind($('#cForm'));
  },
  async save() { if (await Settings.save($('#cForm'), $('[data-do=save]'))) this.load(); },
  leave() { if (UI.job) Theme.apply(UI.job.accent); },
};

Pages.catalog = {
  title: 'Store catalog', subtitle: 'What this company can order', icon: 'tags', group: 'Company setup', mode: 'creator', topics: ['orders'],
  mount(root) {
    this.search = '';
    root.innerHTML = `<div class="bar-row">${searchBox('Item name or category')}<button class="btn primary" data-do="add">${icon('plus')}Add item</button></div>
      <div class="table scroll col"><table><thead><tr><th>Item</th><th>Category</th><th class="right">Price</th><th>Minimum rank</th><th>Delivery</th><th class="right">Actions</th></tr></thead><tbody id="kRows"></tbody></table><div id="kEmpty" class="col"></div></div>`;
    $('[data-search]', root).oninput = (event) => { this.search = event.target.value; this.render(); };
    const find = (button) => this.data.items.find((item) => item.id === Number(button.dataset.id));
    onAction(root, {
      add: () => this.openItem(null), edit: (button) => this.openItem(find(button)),
      remove: (button) => {
        const item = find(button);
        Modal.confirm({
          title: 'Remove item', label: 'Remove', text: `${item.label} can no longer be ordered. Orders on the way still arrive.`,
          run: async () => { const done = await api('creator:deleteItem', { id: item.id, label: item.label }); if (done) this.load(true); return done; },
        });
      },
    });
  },
  async load(auto) {
    const data = await api('creator:catalog', { auto });
    if (!data || !App.isShowing(this)) return;
    this.data = data;
    this.render();
  },
  render() {
    if (!this.data) return;
    const rows = this.data.items.filter((item) => matches(this.search, item.label, item.item, item.category));
    const rank = (number) => this.data.grades.find((grade) => grade.grade === number)?.label || `Grade ${number}`;
    $('#kRows').innerHTML = rows.map((item) => `<tr><td><div class="row"><span class="ic sm plain">${itemPicture(item.item)}</span><div class="col"><span>${esc(item.label)}</span><span class="muted">${esc(item.item)}</span></div></div></td><td><span class="chip">${esc(item.category)}</span></td><td class="right num">${fmt.money(item.price)}</td>
      <td>${esc(rank(item.minGrade))}</td><td class="num soft">${fmt.eta(item.deliveryMinutes >= 0 ? item.deliveryMinutes : this.data.deliveryMinutes)}</td><td class="right"><div class="actions"><button class="btn icon sm" data-do="edit" data-id="${item.id}">${icon('pen')}</button><button class="btn icon sm danger" data-do="remove" data-id="${item.id}">${icon('trash')}</button></div></td></tr>`).join('');
    $$('#kRows .ic img').forEach((image) => { image.style.cssText = 'max-width:80%;max-height:80%'; });
    $('#kEmpty').innerHTML = rows.length ? '' : empty('tags', this.data.items.length ? 'No items match.' : 'The catalog is empty.');
  },
  openItem(item) {
    const ranks = gradeOptions(this.data.grades);
    Modal.open({
      title: item ? 'Edit item' : 'Add item', icon: 'tags',
      body: `<div class="form2">${field('Item name', input('item', item?.item, { max: 80, placeholder: 'Search your items' }), 'As the inventory knows it')}${field('Display name', input('label', item?.label, { max: 80, placeholder: 'Uses the item label' }))}
        ${field('Category', input('category', item?.category, { max: 40, placeholder: 'general' }))}${field('Unit price', input('price', item ? fmt.number(item.price) : '', { pre: UI.config.currency, max: 12, placeholder: '0' }))}
        ${field('Minimum rank', select('minGrade', ranks, item ? item.minGrade : ranks[0]?.value))}${field('Delivery (minutes)', input('deliveryMinutes', item && item.deliveryMinutes >= 0 ? item.deliveryMinutes : '', { type: 'number', max: 5, placeholder: `Default, ${this.data.deliveryMinutes}` }))}</div>`,
      onOpen: (modal) => {
        const name = $('[data-field=item]', modal.body);
        const label = $('[data-field=label]', modal.body);
        let timer;
        name.oninput = () => {
          clearTimeout(timer);
          if (name.value.trim().length < 2) return Popup.close();
          timer = setTimeout(async () => {
            const found = await api('creator:searchItems', { search: name.value });
            if (!found?.items.length || document.activeElement !== name) return Popup.close();
            Popup.open(name.closest('.input'), found.items.map((entry) => ({ label: entry.label, note: entry.name, name: entry.name })), (entry) => { name.value = entry.name; label.value = entry.label; }, { fit: true });
          }, 220);
        };
        name.onblur = () => Popup.close();
      },
      submit: { label: 'Save item', run: async (values) => {
        const minutes = values.deliveryMinutes === '' ? undefined : Number(values.deliveryMinutes);
        const done = await api('creator:saveItem', { id: item?.id, item: values.item.trim(), label: values.label, category: values.category, price: parseAmount(values.price || '0'), minGrade: Number(values.minGrade), deliveryMinutes: minutes });
        if (done) this.load(true);
        return !done;
      } },
    });
  },
};

Pages.points = {
  title: 'Placement', subtitle: 'Where staff interact in the world', icon: 'map-location-dot', group: 'Company setup', mode: 'creator', topics: ['company'],
  mount(root) {
    root.innerHTML = `<div class="bar-row"><div id="oNote" class="grow"></div>${Object.entries(POINT_KINDS).map(([key, kind]) => `<button class="btn" data-do="add" data-kind="${key}">${icon(kind.icon)}${kind.label}</button>`).join('')}</div>
      <div class="table scroll col"><table><thead><tr><th>Point</th><th>Appears as</th><th>Position</th><th>Minimum rank</th><th class="right">Actions</th></tr></thead><tbody id="oRows"></tbody></table><div id="oEmpty" class="col"></div></div>`;
    const find = (button) => this.data.rows.find((point) => point.id === Number(button.dataset.id));
    onAction(root, {
      add: (button) => this.openPoint(null, button.dataset.kind), edit: (button) => this.openPoint(find(button)),
      goto: (button) => local('placeGoto', find(button)),
      copy: async (button) => { if (await local('placeCopy', find(button))) Toast.show({ type: 'success', message: 'Coordinates copied.' }); },
      remove: (button) => {
        const point = find(button);
        Modal.confirm({
          title: 'Remove point', label: 'Remove', text: point.kind === 'stash' ? `${point.label} disappears from the world. Its contents stay in the database but can no longer be opened.` : `${point.label} disappears from the world.`,
          run: async () => { const done = await api('creator:deletePoint', { id: point.id }); if (done) this.load(true); return done; },
        });
      },
    });
  },
  async load(auto) {
    const data = await api('creator:points', { auto });
    if (!data || !App.isShowing(this)) return;
    this.data = data;
    const rank = (number) => data.grades.find((grade) => grade.grade === number)?.label || `Grade ${number}`;
    $('#oNote').innerHTML = data.hasTarget ? '<span class="soft">Add a point where you stand, or aim at the exact spot.</span>' : `<div class="note warn">${icon('triangle-exclamation')}<span>No target script is running, so target zones show a key prompt.</span></div>`;
    $('#oRows').innerHTML = data.rows.map((point) => `<tr><td><div class="row"><span class="ic sm info">${icon(POINT_KINDS[point.kind].icon)}</span><div class="col"><span>${esc(point.label)}</span><span class="muted">${POINT_KINDS[point.kind].label}</span></div></div></td>
      <td><span class="chip">${icon(POINT_MODES[point.mode].icon)}${POINT_MODES[point.mode].label}</span> <span class="muted">${esc(point.model)}</span></td><td class="num soft">${[point.x, point.y, point.z].map((value) => value.toFixed(1)).join(', ')}</td><td>${esc(rank(point.minGrade))}</td>
      <td class="right"><div class="actions"><button class="btn icon sm" data-do="copy" data-id="${point.id}" title="Copy coordinates">${icon('copy')}</button><button class="btn icon sm" data-do="goto" data-id="${point.id}" title="Go there">${icon('location-arrow')}</button><button class="btn icon sm" data-do="edit" data-id="${point.id}">${icon('pen')}</button><button class="btn icon sm danger" data-do="remove" data-id="${point.id}">${icon('trash')}</button></div></td></tr>`).join('');
    $('#oEmpty').innerHTML = data.rows.length ? '' : empty('map-location-dot', 'Nothing placed yet. Start with a boss menu point.');
  },
  openPoint(point, kind = point?.kind) {
    const defaults = UI.config.points;
    const spot = point ? { x: point.x, y: point.y, z: point.z, heading: point.heading } : null;
    const ranks = gradeOptions(this.data.grades);
    const state = { spot, mode: point?.mode || 'target' };
    const describe = () => (state.spot ? `${[state.spot.x, state.spot.y, state.spot.z].map((value) => value.toFixed(2)).join(', ')} · ${Math.round(state.spot.heading)}°` : 'Not placed yet');
    const sync = (modal) => {
      const mode = pickValue(modal.body, 'mode');
      const model = $('[data-field=model]', modal.body);
      if (mode !== state.mode) { state.mode = mode; model.value = mode === 'npc' ? defaults.npcModel : mode === 'prop' ? defaults.propModel : ''; }
      $('[data-model]', modal.body).hidden = mode !== 'npc' && mode !== 'prop';
      $('[data-scenario]', modal.body).hidden = mode !== 'npc';
      $('[data-radius]', modal.body).hidden = mode !== 'target';
      $('[data-spot]', modal.body).textContent = describe();
    };
    Modal.open({
      title: `${point ? 'Edit' : 'Add'} ${POINT_KINDS[kind].label.toLowerCase()} point`, icon: POINT_KINDS[kind].icon, size: 'wide',
      body: `${field('Appears as', segments('mode', POINT_MODES, state.mode))}
        <div class="form2">${field('Label', input('label', point?.label, { max: 50, placeholder: POINT_KINDS[kind].label }))}${field('Minimum rank', select('minGrade', ranks, point ? point.minGrade : ranks[0]?.value))}
          <div data-model>${field('Model', input('model', point?.model, { max: 60, icon: 'cube' }))}</div><div data-scenario>${field('Scenario', input('scenario', point?.scenario ?? defaults.npcScenario, { max: 60, icon: 'person' }))}</div>
          <div data-radius>${field('Zone radius (metres)', input('radius', point?.radius ?? 1.2, { max: 4 }))}</div>
          ${kind === 'stash' ? `${field('Slots', input('slots', point?.slots ?? defaults.slots, { type: 'number', max: 3 }))}${field('Weight limit (grams)', input('weight', point?.weight ?? defaults.weight, { type: 'number', max: 9 }))}` : ''}</div>
        <div class="field"><span class="label">Position</span><div class="row"><span class="input grow num" data-spot></span><button type="button" class="btn" data-here>${icon('street-view')}Where I stand</button><button type="button" class="btn primary" data-aim>${icon('crosshairs')}Aim</button></div></div>`,
      onOpen: (modal) => {
        sync(modal);
        modal.body.addEventListener('change', () => sync(modal));
        $('[data-here]', modal.body).onclick = async () => { state.spot = await local('placeHere') || state.spot; sync(modal); };
        $('[data-aim]', modal.body).onclick = async () => {
          const values = readForm(modal.body);
          const result = await local('placeStart', { mode: state.mode, model: values.model.trim(), heading: state.spot?.heading });
          if (result && !result.cancelled) state.spot = result;
          sync(modal);
        };
      },
      submit: { label: 'Save point', run: async (values, modal) => {
        if (!state.spot) { Toast.show({ type: 'warning', message: 'Pick a position first.' }); return true; }
        const number = (value) => (value === undefined ? undefined : Number(value));
        const done = await api('creator:savePoint', {
          id: point?.id, kind, mode: pickValue(modal.body, 'mode'), label: values.label, minGrade: Number(values.minGrade), model: values.model.trim(), scenario: values.scenario.trim(),
          radius: Number(values.radius), slots: number(values.slots), weight: number(values.weight), ...state.spot,
        });
        if (done) this.load(true);
        return !done;
      } },
    });
  },
};
