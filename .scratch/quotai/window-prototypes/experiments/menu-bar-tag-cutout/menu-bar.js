(() => {
  const form = document.querySelector('form');
  const state = document.querySelector('#state');
  const appearance = document.querySelector('#appearance');
  const meter = document.querySelector('#meter');
  const controls = ['pace', 'other', 'nest', 'quota-left', 'time-left', 'segments'];
  const url = new URL(location.href);
  const requestedTheme = url.searchParams.get('theme');
  appearance.value = ['light', 'dark'].includes(requestedTheme) ? requestedTheme : 'system';

  function applyAppearance() {
    const theme = appearance.value;
    document.documentElement.dataset.appearance = theme;
    const dropdown = new URL('../dropdown/index.html', location.href);
    if (theme !== 'system') dropdown.searchParams.set('theme', theme);
    meter.href = dropdown.href;
  }

  state.value = [...state.options].some(option => option.value === url.searchParams.get('state'))
    ? url.searchParams.get('state') : 'bars';
  for (const id of controls) document.getElementById(id).checked = url.searchParams.get(id) === '1';

  if (['nested-cursor','split-codex'].includes(state.value)) {
    if (!url.searchParams.has('nest')) document.querySelector('#nest').checked = true;
    if (!url.searchParams.has('other')) document.querySelector('#other').checked = true;
  }
  const on = id => document.getElementById(id).checked;
  const palette = { green: '#79d08e', blue: '#69b2fd', red: '#fc8780', orange: '#fcbf5e', gray: '#9c9ca3' };
  const tint = key => on('pace') ? palette[key] : 'currentColor';
  const point = (r, a) => [11 + r * Math.sin(a * Math.PI / 180), 11 - r * Math.cos(a * Math.PI / 180)];
  function arc(radius, start, end, stroke, ink, opacity = 1) {
    if (end <= start) return '';
    if (end - start >= 359.99) return '<circle cx="11" cy="11" r="' + radius + '" fill="none" stroke="' + ink + '" stroke-width="' + stroke + '" opacity="' + opacity + '"/>';
    return '<path d="M' + point(radius, start).join(' ') + ' A' + radius + ' ' + radius + ' 0 ' + (end - start > 180 ? 1 : 0) + ' 1 ' + point(radius, end).join(' ') + '" fill="none" stroke="' + ink + '" stroke-width="' + stroke + '" opacity="' + opacity + '"/>';
  }

  function lobe(start, end, quota, elapsed, color, segments, locked, nested = false) {
    const ink = tint(color);
    const span = end - start, q = nested ? 1.6 : 3.2, tr = 1.6;
    const quotaRadius = nested ? 7.4 : 6.6;
    const qStart = on('quota-left') ? start + span * quota : start;
    const qEnd = on('quota-left') ? end : start + span * quota;
    const timeStart = on('time-left') ? start + span * elapsed : start;
    const timeEnd = on('time-left') ? end : start + span * elapsed;
    let drawing = arc(quotaRadius, start, end, q, 'currentColor', .18) + arc(quotaRadius, qStart, qEnd, q, ink, locked ? .35 : 1);
    const count = on('segments') ? segments : 1;
    for (let i = 0; i < count; i += 1) {
      const gap = count === 1 ? 0 : 2;
      const a = start + span * i / count + gap;
      const b = start + span * (i + 1) / count - gap;
      drawing += arc(9.8, a, b, tr, 'currentColor', .22);
      drawing += arc(9.8, Math.max(timeStart, a), Math.min(timeEnd, b), tr, 'currentColor', locked ? .28 : .92);
    }
    return drawing;
  }

  const svg = (drawing, cls = '') => '<svg class="' + cls + '" viewBox="0 0 22 22" aria-hidden="true">' + drawing + '</svg>';
  const dial = (quota, elapsed, color, segments) => svg(lobe(0, 360, quota, elapsed, color, segments, false));
  function bars(parts) {
    const height = parts.length > 1 ? 4 : 7;
    return svg(parts.map(({ quota, elapsed, color }, i) => {
      const y = (22 - parts.length * height - (parts.length - 1) * 2) / 2 + i * (height + 2);
      const ink = tint(color);
      return '<rect x="1" y="' + y + '" width="20" height="' + height + '" rx="1" fill="' + ink + '" opacity=".25"/>'
        + '<rect x="1" y="' + y + '" width="' + Math.max(0, quota * 20) + '" height="' + height + '" rx="1" fill="' + ink + '"/>'
        + '<rect x="' + (1 + 20 * elapsed) + '" y="' + y + '" width="1" height="' + height + '" fill="currentColor" opacity=".65"/>';
    }).join(''), 'bars');
  }

  function provider(id, content) {
    const src = 'assets/' + id + (id === 'codex' ? '.svg' : '.png');
    return '<span class="provider"><img src="' + src + '" alt="' + id + '">' + content + '</span>';
  }

  function paint() {
    const value = state.value;
    document.documentElement.dataset.prototypeState = value;
    const cursorColor = value === 'unavailable' ? 'gray' : 'blue';
    const weeklyColor = value === 'unavailable' ? 'gray' : 'green';
    const other = on('other');
    const shortQuota = value === 'lockout' ? 1 : value === 'unavailable' ? 0 : .58;
    let cursor, grok, codex;
    if (value === 'bars') {
      cursor = bars([{ quota: .72, elapsed: .83, color: cursorColor }, ...(other ? [{ quota: .45, elapsed: .83, color: cursorColor }] : [])]);
      grok = bars([{ quota: 1, elapsed: .82, color: 'red' }]);
      codex = bars([{ quota: shortQuota, elapsed: .44, color: 'green' }, { quota: .37, elapsed: .13, color: weeklyColor }]);
    } else {
      cursor = other && on('nest')
        ? svg(lobe(0, 360, .72, .83, cursorColor, 30, false, true)
          + arc(5, 0, 360, 1.6, 'currentColor', .18)
          + arc(5, on('quota-left') ? 162 : 0, on('quota-left') ? 360 : 162, 1.6, tint(cursorColor)))
        : dial(.72, .83, cursorColor, 30) + (other ? dial(.45, .83, cursorColor, 30) : '');
      grok = dial(1, .82, 'red', 7);
      if (value === 'split-codex' || value === 'lockout') {
        let ink = lobe(-73, 73, shortQuota, .44, value === 'lockout' ? 'red' : 'green', 5, value === 'lockout');
        ink += lobe(77, 283, .37, .13, weeklyColor, 7, false);
        codex = svg(ink);
      } else if (value === 'idle-weekly') {
        codex = dial(.37, .13, weeklyColor, 7);
      } else {
        codex = dial(shortQuota, value === 'unavailable' ? 0 : .44, value === 'unavailable' ? 'gray' : 'green', 5)
          + dial(value === 'unavailable' ? 0 : .37, value === 'unavailable' ? 0 : .13, weeklyColor, 7);
      }
    }
    meter.innerHTML = provider('cursor', cursor) + provider('grok', grok) + provider('codex', codex);
    window.dispatchEvent(new Event('prototype:statechange'));
  }

  form.addEventListener('submit', event => event.preventDefault());
  form.addEventListener('change', event => {
    if (event.target === state && ['nested-cursor','split-codex'].includes(state.value)) {
      document.querySelector('#nest').checked = true;
      document.querySelector('#other').checked = true;
    }
    if (appearance.value === 'system') url.searchParams.delete('theme');
    else url.searchParams.set('theme', appearance.value);
    applyAppearance();
    url.searchParams.set('state', state.value);
    for (const id of controls) {
      if (on(id)) url.searchParams.set(id, '1');
      else url.searchParams.set(id, '0');
    }
    history.replaceState(null, '', url);
    paint();
  });
  applyAppearance();
  paint();
})();
