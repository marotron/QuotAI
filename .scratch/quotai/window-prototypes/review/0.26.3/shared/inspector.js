(() => {
  const tray = document.createElement('details');
  tray.className = 'prototype-inspector';
  tray.innerHTML = `
    <summary>Inspect</summary>
    <div class="inspector-controls">
      <label>Component <select data-target></select></label>
      <output data-dimensions aria-live="polite"></output>
      <label>Preview width <input data-width type="range" min="8" max="1000"></label>
      <label>Preview corner radius <input data-radius type="range" min="0" max="48"></label>
      <div class="inspector-actions">
        <button type="button" data-reset>Reset</button>
        <button type="button" data-copy>Copy state link</button>
      </div>
      <span data-status role="status"></span>
    </div>`;
  document.body.append(tray);

  const find = name => tray.querySelector(`[data-${name}]`);
  const selector = find('target');
  const readout = find('dimensions');
  const width = find('width');
  const radius = find('radius');
  const status = find('status');
  const overrides = new Map();
  let target;
  const resize = new ResizeObserver(measure);

  function measure() {
    if (!target || !tray.open) return;
    const box = target.getBoundingClientRect();
    const style = getComputedStyle(target);
    readout.textContent = `${box.width.toFixed(1)} × ${box.height.toFixed(1)} px · radius ${style.borderTopLeftRadius}`;
  }

  function selectTarget() {
    target?.removeAttribute('data-prototype-inspected');
    resize.disconnect();
    target = [...document.querySelectorAll('[data-prototype-part]')]
      .find(part => part.dataset.prototypePart === selector.value && part.getClientRects().length);
    for (const slider of [width, radius]) slider.disabled = !target;
    if (!target) {
      readout.textContent = 'No visible component in this state.';
      return;
    }
    target.dataset.prototypeInspected = '';
    const style = getComputedStyle(target);
    width.value = Math.round(target.getBoundingClientRect().width);
    radius.value = parseFloat(style.borderTopLeftRadius) || 0;
    resize.observe(target);
    measure();
  }

  function populate() {
    const selected = selector.value;
    const names = [...new Set([...document.querySelectorAll('[data-prototype-part]')]
      .filter(part => part.getClientRects().length)
      .map(part => part.dataset.prototypePart))];
    selector.replaceChildren(...names.map(name => new Option(name, name)));
    if (names.includes(selected)) selector.value = selected;
    selectTarget();
  }

  function change(property, value) {
    if (!target) return;
    if (!overrides.has(target)) overrides.set(target, new Map());
    const original = overrides.get(target);
    if (!original.has(property)) {
      original.set(property, [target.style.getPropertyValue(property), target.style.getPropertyPriority(property)]);
    }
    target.style.setProperty(property, `${value}px`);
    measure();
  }

  function reset() {
    for (const [part, styles] of overrides) {
      for (const [property, [value, important]] of styles) {
        if (value) part.style.setProperty(property, value, important);
        else part.style.removeProperty(property);
      }
    }
    overrides.clear();
    if (tray.open) populate();
    else {
      target?.removeAttribute('data-prototype-inspected');
      resize.disconnect();
      target = null;
    }
  }

  tray.addEventListener('toggle', () => tray.open ? populate() : reset());
  window.addEventListener('prototype:statechange', () => {
    if (tray.open) reset();
  });
  selector.addEventListener('change', selectTarget);
  width.addEventListener('input', () => change('width', width.value));
  radius.addEventListener('input', () => change('border-radius', radius.value));
  find('reset').addEventListener('click', reset);
  find('copy').addEventListener('click', async () => {
    try {
      await navigator.clipboard.writeText(location.href);
      status.textContent = 'Link copied.';
    } catch {
      status.textContent = 'Copy the link from the address bar.';
    }
  });
})();
