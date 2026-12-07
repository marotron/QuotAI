(() => {
  const content = document.querySelector('#content');
  const feedback = document.querySelector('#feedback');
  const tabs = [...document.querySelectorAll('[data-tab]')];
  const cache = new Map();
  let codexEnabled = true;
  let codexConnected = true;
  let codexSigningIn = false;
  const url = new URL(location.href);
  const names = {
    display: 'Display', account: 'Account', refresh: 'Refresh',
    alerts: 'Alerts', email: 'Email', 'menu-pins': 'Menu pins',
  };
  const dialogStates = { 'account-token': 'cursor-token', 'account-delete': 'quota-history-delete', 'account-trim': 'codex-trim-dialog' };
  const states = new Set(document.querySelector('meta[name=prototype-states]').content.split(' '));
  const stateToTab = state => state === 'menu-pins' ? state : state.split('-')[0];

  function update(state) {
    document.documentElement.dataset.prototypeState = state;
    url.searchParams.set('state', state);
    history.replaceState(null, '', url);
    window.dispatchEvent(new Event('prototype:statechange'));
  }

  function announce(message) {
    feedback.textContent = message;
    feedback.hidden = false;
  }

  function field(id) { return content.querySelector('#' + id); }
  function condition(sel, visible) {
    for (const item of content.querySelectorAll(sel)) item.hidden = !visible;
  }
  function sync() {
    if (field('menu-bar-style')) {
      const rings = field('menu-bar-style').value === 'Rings';
      condition('[data-ring-only]', rings);
      condition('[data-display-codex]', codexEnabled || rings);
      condition('[data-enabled-display]', codexEnabled);
      condition('[data-combined-codex]', rings && field('combine-codex').checked);
      condition('[data-single-reading]:not([data-ring-only])', !rings || !field('alternate').checked);
      condition('[data-single-reading][data-ring-only]', rings && !field('alternate').checked);
    }
    if (field('record-quota-history')) {
      const enabled = field('record-quota-history').checked;
      field('keep-previous-resolution').disabled = !enabled;
      field('codex-ratio').disabled = !enabled;
      const accountGroup = field('codex-account-settings');
      for (const row of [...accountGroup.children].slice(1)) row.hidden = !codexEnabled;
      const signs = field('codex-signin');
      signs.textContent = codexConnected ? 'Sign in to another account…' : 'Sign in to Codex…';
      signs.hidden = codexSigningIn;
      field('codex-cancel').hidden = !codexSigningIn;
      field('codex-disconnect').hidden = !codexConnected;
      field('codex-account').hidden = !codexConnected;
      const trimRow = content.querySelector('[data-dialog="codex-trim-dialog"]').closest('.row');
      trimRow.hidden = !codexConnected || !codexEnabled;
      const date = accountGroup.querySelector('input[type=date]');
      date.closest('.row').hidden = !date.value || !codexEnabled;
      field('clear-renewal').closest('.row').hidden = !date.value || !codexEnabled;
      field('set-renewal-row').hidden = Boolean(date.value) || !codexEnabled;
      field('discrepancies').disabled = !enabled;
      field('discrepancy-notification').disabled = !enabled;
      field('discrepancy-notification').closest('.row').hidden = !field('discrepancies').checked;
    }
    if (field('refresh-rate')) {
      field('dynamic-rules').hidden = field('refresh-rate').value !== 'Dynamic';
      field('quiet-detail').hidden = !field('quiet-hours').checked;
      for (const control of content.querySelectorAll('[data-high-use]')) {
        control.closest('.row').nextElementSibling.hidden = !control.checked;
      }
    }
    if (field('corridors')) {
      field('corridor-profile').hidden = !field('corridors').checked;
      paintCorridor();
    }
  }

  function currentState(tab) {
    if (tab === 'display' && field('menu-bar-style').value === 'Rings') {
      return field('combine-codex').checked ? 'display-combined' : 'display-rings';
    }
    if (tab === 'account') {
      if (!codexEnabled) return 'account-disabled';
      if (!codexConnected) return 'account-disconnected';
      if (!content.querySelector('input[type=date]').value) return 'account-no-renewal';
    }
    if (tab === 'refresh') {
      if (field('quiet-hours').checked) return 'refresh-quiet';
      if (field('refresh-rate').value !== 'Dynamic') return 'refresh-fixed';
    }
    if (tab === 'alerts') {
      if (field('corridor-provider').value === 'Grok Bot') return 'alerts-grok';
      if (field('notifications').checked) return 'alerts-notifications';
    }
    return tab;
  }

  function show(state, seed) {
    const key = stateToTab(state);
    const name = names[key];
    if (content.firstChild) {
      const saved = document.createDocumentFragment();
      saved.append(...content.childNodes);
      cache.set(content.dataset.tab, saved);
    }
    if (cache.has(key)) content.append(cache.get(key));
    else content.innerHTML = settingsTabs[name];
    content.dataset.tab = key;
    if (key === 'display' && !field('reduce-transparency')) {
      const row = document.createElement('div');
      row.className = 'row row-with-help';
      row.innerHTML = '<label class="row-control"><span>Reduce transparency</span><input id="reduce-transparency" type="checkbox"></label><div class="row-help">Use solid backgrounds throughout QuotAI.</div>';
      content.querySelector('fieldset').append(row);
    }
    for (const [index, card] of [...content.querySelectorAll('fieldset')].entries()) {
      card.dataset.prototypePart = name + ' group ' + (index + 1);
      for (const control of card.querySelectorAll('[onclick]')) {
        const dialog = control.getAttribute('onclick').match(/'([^']+)'/)?.[1];
        if (dialog) control.dataset.dialog = dialog;
        control.removeAttribute('onclick');
      }
      for (const control of card.querySelectorAll('[onchange]')) control.removeAttribute('onchange');
    }
    for (const button of tabs) button.setAttribute('aria-selected', String(button.dataset.tab === name));
    document.querySelector('#title').textContent = name;
    feedback.hidden = true;
    content.scrollTop = 0;
    if (seed) {
      if (state === 'display-rings' || state === 'display-combined') {
        field('menu-bar-style').value = 'Rings';
        field('show-codex').checked = true;
        field('combine-codex').checked = state === 'display-combined';
      }
      if (state === 'account-disconnected') codexConnected = false;
      if (state === 'account-disabled') {
        codexEnabled = false;
        field('enable-codex').checked = false;
      }
      if (state === 'account-no-renewal') content.querySelector('input[type=date]').value = '';
      if (state === 'refresh-fixed') field('refresh-rate').value = '10 minutes';
      if (state === 'refresh-quiet') field('quiet-hours').checked = true;
      if (state === 'alerts-grok') {
        field('corridor-provider').value = 'Grok Bot';
        setCorridorProfile();
      }
      if (state === 'alerts-notifications') field('notifications').checked = true;
      if (dialogStates[state]) document.getElementById(dialogStates[state]).showModal();
    }
    sync();
    update(seed ? state : currentState(key));
  }

  const corridorDefaults = { Cursor:[25,95,0,25,95,0], 'Grok Bot':[35,85,20,40,95,20] };
  const corridorEdits = new Map();
  function paintCorridor() {
    const profile = field('corridor-provider').value;
    for (const button of content.querySelectorAll('[data-corridor]')) {
      button.setAttribute('aria-pressed', String(button.dataset.corridor === profile));
    }
    field('corridor-period').textContent = profile === 'Cursor' ? '30d' : '7d';
    field('corridor-description').hidden = profile !== 'Cursor';
    const values = [...content.querySelectorAll('.corridor-field')].map(input => Number(input.value));
    const px = percent => 13 + percent * 1.89;
    const py = percent => 102 - percent * .90;
    const over = 'M13 ' + py(values[0]) + ' Q' + px(Math.max(0, 45 - values[2] / 2)) + ' ' + py(values[0] + 26) + ' ' + px(values[1]) + ' 12';
    const under = 'M' + px(values[3]) + ' 102 Q' + px(Math.min(100, 58 + values[5] / 4)) + ' ' + py(44 - values[5] / 3) + ' 202 ' + py(values[4]);
    content.querySelector('[data-over-area]').setAttribute('d', over + ' H13Z');
    content.querySelector('[data-under-area]').setAttribute('d', under + ' V102Z');
    content.querySelector('[data-over-line]').setAttribute('d', over);
    content.querySelector('[data-under-line]').setAttribute('d', under);
  }
  function setCorridorProfile() {
    const name = field('corridor-provider').value;
    const values = corridorEdits.get(name) ?? corridorDefaults[name];
    [...content.querySelectorAll('.corridor-field')].forEach((control, i) => { control.value = values[i]; });
    paintCorridor();
  }

  for (const button of tabs) button.addEventListener('click', () => {
    const key = Object.keys(names).find(key => names[key] === button.dataset.tab);
    show(key, false);
  });
  document.querySelector('.tabs').addEventListener('keydown', event => {
    const step = event.key === 'ArrowLeft' ? -1 : event.key === 'ArrowRight' ? 1 : 0;
    if (!step) return;
    const now = tabs.indexOf(document.activeElement);
    if (now < 0) return;
    event.preventDefault();
    const next = tabs[(now + step + tabs.length) % tabs.length];
    next.click();
    next.focus();
  });
  content.addEventListener('input', ({ target }) => {
    if (!target.matches('.corridor-field')) return;
    corridorEdits.set(field('corridor-provider').value, [...content.querySelectorAll('.corridor-field')].map(field => field.value));
    paintCorridor();
  });
  content.addEventListener('change', ({ target }) => {
    if (target.id === 'enable-codex') {
      codexEnabled = target.checked;
      update(target.checked ? 'account' : 'account-disabled');
    }
    sync();
    if (target.id === 'menu-bar-style' || target.id === 'combine-codex') {
      update(field('menu-bar-style').value === 'Bars' ? 'display' : field('combine-codex').checked ? 'display-combined' : 'display-rings');
    }
    if (target.id === 'refresh-rate' || target.id === 'quiet-hours') {
      update(field('quiet-hours').checked ? 'refresh-quiet' : field('refresh-rate').value === 'Dynamic' ? 'refresh' : 'refresh-fixed');
    }
    if (target.id === 'corridor-provider') {
      setCorridorProfile();
      update(target.value === 'Grok Bot' ? 'alerts-grok' : 'alerts');
    }
    if (target.id === 'notifications') update(target.checked ? 'alerts-notifications' : 'alerts');
  });
  content.addEventListener('click', event => {
    const action = event.target.closest('button');
    if (!action) return;
    if (action.dataset.corridor) {
      field('corridor-provider').value = action.dataset.corridor;
      setCorridorProfile();
      update(action.dataset.corridor === 'Grok Bot' ? 'alerts-grok' : 'alerts');
    } else if (action.dataset.dialog) {
      document.getElementById(action.dataset.dialog).showModal();
      update(Object.keys(dialogStates).find(state => dialogStates[state] === action.dataset.dialog));
    } else if (action.id === 'codex-disconnect') {
      codexConnected = false;
      codexSigningIn = false;
      sync();
      update('account-disconnected');
      announce('Sample account disconnected.');
    } else if (action.id === 'codex-signin') {
      codexSigningIn = true;
      sync();
      announce('Browser sign-in simulated.');
      setTimeout(() => {
        if (!codexSigningIn) return;
        codexSigningIn = false;
        codexConnected = true;
        sync();
        if (content.dataset.tab === 'account') {
          update('account');
          announce('Sample account connected.');
        }
      }, 750);
    } else if (action.id === 'codex-cancel') {
      codexSigningIn = false;
      sync();
      announce('Sample sign-in cancelled.');
    } else if (action.id === 'clear-renewal' || action.id === 'set-renewal') {
      content.querySelector('input[type=date]').value = action.id === 'set-renewal' ? '2027-01-04' : '';
      sync();
      update(action.id === 'set-renewal' ? 'account' : 'account-no-renewal');
    } else if (action.id === 'dynamic-reset') {
      const counts = [15,10,5];
      [...field('dynamic-rules').querySelectorAll('input')].forEach((input, index) => { input.value = counts[index]; });
    } else {
      announce(action.textContent.trim() + ' · simulated.');
    }
  });
  for (const dialog of document.querySelectorAll('dialog')) dialog.addEventListener('close', () => {
    const confirm = dialog.returnValue === 'confirm';
    if (dialog.id === 'cursor-token') dialog.querySelector('textarea').value = '';
    if (confirm) {
      const storage = [...content.querySelectorAll('.row')].find(item => item.textContent.startsWith('Storage used'));
      if (storage && dialog.id === 'quota-history-delete') storage.lastElementChild.textContent = '0 KB';
      announce(dialog.id === 'cursor-token' ? 'Sample token entry cleared.' : 'Sample history action completed.');
    }
    dialog.returnValue = '';
    update(currentState('account'));
  });
  const initial = url.searchParams.get('state');
  show(states.has(initial) ? initial : 'display', true);
})();
