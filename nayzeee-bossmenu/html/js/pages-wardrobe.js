'use strict';
// Rank uniforms: the outfit list, and the editor that shows changes live on the character.

Pages.wardrobe = {
  title: 'Wardrobe', subtitle: 'Uniforms for every rank', icon: 'shirt', group: 'Operations', topics: ['wardrobe', 'grades', 'company'],
  allowed: () => can('manageOutfits') || UI.mode === 'wardrobe',
  mount(root) {
    this.search = '';
    this.grade = 'all';
    root.innerHTML = `<div class="bar-row">${searchBox('Outfit or rank name')}<button class="btn" data-do="civilian">${icon('person')}Own clothes</button>${UI.mode === 'wardrobe' ? '' : `<button class="btn primary" data-do="add">${icon('plus')}Add outfit</button>`}</div>
      <div class="row wrap" id="wTabs"></div><div class="grid scroll grow" id="wGrid"></div>`;
    $('[data-search]', root).oninput = (event) => { this.search = event.target.value; this.render(); };
    const find = (button) => this.data.outfits.find((outfit) => outfit.id === Number(button.dataset.id));
    onAction(root, {
      add: () => Studio.open(null, this.data.grades),
      edit: (button) => Studio.open(find(button), this.data.grades),
      preview: (button) => Studio.open(find(button), this.data.grades, true),
      tab: (button) => { this.grade = button.dataset.grade; this.render(); },
      wear: (button) => busy(button, () => this.wear('wardrobeWear', { id: Number(button.dataset.id) })),
      civilian: (button) => busy(button, () => this.wear('wardrobeCivilian')),
      remove: (button) => {
        const outfit = find(button);
        Modal.confirm({
          title: 'Delete outfit', label: 'Delete', text: `${outfit.name} is removed for every rank that uses it.`,
          run: async () => { const done = await api('wardrobe:delete', { id: outfit.id }); if (done) this.load(true); return done; },
        });
      },
    });
  },
  async wear(name, data) {
    const done = await local(name, data);
    if (done) Toast.show({ type: 'success', message: done.message });
  },
  async load(auto) {
    const data = await api('wardrobe:list', { auto });
    if (!data || !App.isShowing(this)) return;
    this.data = data;
    this.render();
  },
  render() {
    if (!this.data) return;
    const { outfits, grades, canManage } = this.data;
    const name = (number) => grades.find((grade) => grade.grade === number)?.label || `Grade ${number}`;
    const pill = (key, label, count) => `<button class="pill ${this.grade === String(key) ? 'on' : ''}" data-do="tab" data-grade="${key}">${esc(label)}<span class="n">${count}</span></button>`;
    $('#wTabs').innerHTML = canManage ? pill('all', 'All', outfits.length) + grades.map((grade) => pill(grade.grade, grade.label, outfits.filter((outfit) => outfit.grades.includes(grade.grade)).length)).join('') : '';
    const shown = outfits.filter((outfit) => (this.grade === 'all' || outfit.grades.includes(Number(this.grade))) && matches(this.search, outfit.name, ...outfit.grades.map(name)));
    $('#wGrid').innerHTML = shown.map((outfit) => `<div class="outfit"><div class="top row"><b class="grow clip">${esc(outfit.name)}</b><button class="btn icon sm" data-do="preview" data-id="${outfit.id}" title="Preview">${icon('eye')}</button></div>
      <div class="pic">${icon(outfit.gender === 'female' ? 'person-dress' : 'person')}</div>
      <div class="mid"><span class="label">Allowed ranks</span><div class="row wrap" style="gap: calc(6 * var(--u))">${outfit.grades.map((grade) => `<span class="chip">${esc(name(grade))}</span>`).join('')}</div></div>
      <div class="foot">${outfit.unlocked ? `<button class="btn sm primary" data-do="wear" data-id="${outfit.id}">Wear</button>` : ''}${canManage ? `<button class="btn sm" data-do="edit" data-id="${outfit.id}">Edit</button><button class="btn icon sm danger" style="flex:none" data-do="remove" data-id="${outfit.id}">${icon('trash')}</button>` : ''}</div></div>`).join('')
      || empty('shirt', outfits.length ? 'No outfits match.' : canManage ? 'No outfits yet. Put on the clothes you want and add one.' : 'Your rank has no uniforms yet.');
  },
};

const Studio = {
  isOpen: false,
  VIEWS: [['full', 'Full', 'person'], ['head', 'Head', 'hat-cowboy'], ['body', 'Body', 'shirt'], ['legs', 'Legs', 'shoe-prints']],

  /** outfit null starts from what the character wears now. */
  async open(outfit, grades, isPreview = false) {
    const look = await local('studioStart', { id: outfit?.id });
    if (!look) return;
    Object.assign(Studio, { isOpen: true, outfit, isPreview, parts: look.parts, gender: look.gender, hasChanges: !outfit, picked: new Set(outfit?.grades || []) });
    App.setAway(true);
    const root = $('#studio');
    root.hidden = false;
    root.innerHTML = `<div class="stage"></div><div class="views">${Studio.VIEWS.map(([key, label, name]) => `<button class="btn" data-do="view" data-view="${key}">${icon(name)}${label}</button>`).join('')}</div>
      <div class="panel"><div class="modal-head"><span class="ic sm info">${icon('shirt')}</span><span class="head grow clip">${isPreview ? esc(outfit.name) : outfit ? 'Edit outfit' : 'New outfit'}</span><button class="btn icon sm" data-do="cancel">${icon('xmark')}</button></div>
        ${isPreview ? '' : `<div class="modal-body" style="padding-bottom:0">${field('Outfit name', input('name', outfit?.name, { max: 50, placeholder: 'Patrol uniform' }))}
          <div class="field"><span class="label">Allowed ranks</span><div class="row wrap" style="gap: calc(6 * var(--u))">${grades.map((grade) => `<button type="button" class="pill ${Studio.picked.has(grade.grade) ? 'on' : ''}" data-do="rank" data-grade="${grade.grade}">${esc(grade.label)}</button>`).join('')}</div></div></div>`}
        <div class="scroll grow" style="padding: calc(14 * var(--u)) 0" id="tParts"></div>
        <div class="modal-foot"><button class="btn" data-do="cancel">${isPreview ? 'Done' : 'Cancel'}</button>${isPreview ? '' : '<button class="btn primary" data-do="save">Save outfit</button>'}</div></div>`;
    Studio.renderParts();
    App.updateHints();
  },
  renderParts() {
    const step = (part, what, value, low, high) => `<div class="stepper"><button data-do="step" data-id="${part.id}" data-prop="${part.isProp}" data-what="${what}" data-by="-1" ${value <= low || Studio.isPreview ? 'disabled' : ''}>${icon('minus')}</button><span>${value < 0 ? 'None' : value}</span><button data-do="step" data-id="${part.id}" data-prop="${part.isProp}" data-what="${what}" data-by="1" ${value >= high || Studio.isPreview ? 'disabled' : ''}>${icon('plus')}</button></div>`;
    $('#tParts').innerHTML = `<div class="part"><span class="label">Piece</span><span class="label" style="width: calc(94 * var(--u));text-align:center">Style</span><span class="label" style="width: calc(94 * var(--u));text-align:center">Colour</span></div>`
      + Studio.parts.map((part) => `<div class="part"><span class="t">${esc(part.label)}</span>${step(part, 'drawable', part.drawable, part.isProp ? -1 : 0, part.maxDrawable)}${step(part, 'texture', part.texture, 0, part.maxTexture)}</div>`).join('');
  },
  async step(button) {
    const part = Studio.parts.find((entry) => entry.id === Number(button.dataset.id) && String(entry.isProp) === button.dataset.prop);
    const next = { id: part.id, isProp: part.isProp, drawable: part.drawable, texture: part.texture };
    next[button.dataset.what] += Number(button.dataset.by);
    if (button.dataset.what === 'drawable') next.texture = 0;
    const look = await local('studioSet', next);
    if (!look) return;
    Studio.parts = look.parts;
    Studio.hasChanges = true;
    const scroll = $('#tParts').scrollTop;
    Studio.renderParts();
    $('#tParts').scrollTop = scroll;
  },
  async save(button) {
    const name = $('#studio [data-field=name]').value;
    if (!name.trim() || !Studio.picked.size) return Toast.show({ type: 'warning', message: 'Give the outfit a name and at least one rank.' });
    await busy(button, async () => {
      const look = Studio.hasChanges ? await local('studioCapture') : undefined;
      if (Studio.hasChanges && !look) return;
      const done = await api('wardrobe:save', { id: Studio.outfit?.id, name, grades: [...Studio.picked], outfit: look });
      if (done) { await Studio.close(); Pages.wardrobe.load(true); }
    });
  },
  async close() {
    if (!Studio.isOpen) return;
    Studio.hide();
    await post('studioStop');
  },
  hide() {
    Studio.isOpen = false;
    $('#studio').hidden = true;
    $('#studio').innerHTML = '';
    App.setAway(false);
    App.updateHints();
  },
  init() {
    const root = $('#studio');
    onAction(root, {
      view: (button) => post('studioCamera', { view: button.dataset.view }),
      cancel: () => Studio.close(), save: (button) => Studio.save(button), step: (button) => Studio.step(button),
      rank: (button) => {
        const grade = Number(button.dataset.grade);
        if (Studio.picked.has(grade)) Studio.picked.delete(grade); else Studio.picked.add(grade);
        button.classList.toggle('on');
      },
    });
    let lastX = null;
    root.addEventListener('mousedown', (event) => { if (event.target.classList.contains('stage')) lastX = event.clientX; });
    window.addEventListener('mouseup', () => { lastX = null; });
    window.addEventListener('mousemove', (event) => {
      if (lastX === null || !Studio.isOpen || Math.abs(event.clientX - lastX) < 4) return;
      post('studioRotate', { delta: (event.clientX - lastX) * 0.4 });
      lastX = event.clientX;
    });
  },
};
