/** Live Advanced no longer lists discrepancy archives (0.27.4); advanced-discrepancies keeps the below-chart notice. Tip disc rows live under Quota Chart → Events. */
(() => {
  const root = document.querySelector('#variant-D');
  const panel = root.querySelector('.panel-window');
  const meters = root.querySelector('.meters');
  const header = root.querySelector('.matrix-header');
  const chart = root.querySelector('.chart-well');
  const discrepancy = root.querySelector('.disc-warning');
  const chartHost = chart.querySelector('.chart-host');
  const advanced = chart.querySelector('.extra-toggle');
  const codex = document.querySelector('#codex-state');
  const blocked = document.querySelector('#blocked-state');
  const appearance = document.querySelector('#appearance');
  const feedback = document.querySelector('#refresh-feedback');
  const url = new URL(location.href);
  const states = new Set(document.querySelector('meta[name=prototype-states]').content.split(' '));
  const initial = states.has(url.searchParams.get('state')) ? url.searchParams.get('state') : 'list';
  const persistedSystem = matchMedia('(prefers-color-scheme: dark)').matches ? 'dark' : 'light';

  document.querySelector('h1').textContent = 'QuotAI dropdown';
  document.querySelector('.proto-banner').textContent = '0.26.3 baseline review';
  document.querySelector('.question').textContent = 'Seeded local preview';
  document.querySelector('.stage-wrap').after(document.querySelector('.proto-note'));
  const catalog = document.createElement('a');
  catalog.href = '../../../index.html';
  catalog.textContent = 'Review catalog';
  document.body.append(catalog);

  panel.dataset.prototypePart = 'Dropdown window';
  header.dataset.prototypePart = 'Refresh and layout toolbar';
  meters.dataset.prototypePart = 'Meter list';
  chart.dataset.prototypePart = 'Live pace chart';
  chart.querySelector('.legend').dataset.prototypePart = 'Chart legend';
  chart.querySelector('.region-tabs').dataset.prototypePart = 'Advanced groups';
  root.querySelector('.app-ver').textContent = 'v0.26.3';
  appearance.value = url.searchParams.get('theme') ?? persistedSystem;
  appearance.dispatchEvent(new Event('change'));
  appearance.addEventListener('change', () => {
    url.searchParams.set('theme', appearance.value);
    remember(document.documentElement.dataset.prototypeState);
  });

  function remember(state) {
    document.documentElement.dataset.prototypeState = state;
    url.searchParams.delete('variant');
    url.searchParams.set('state', state);
    history.replaceState(null, '', url);
    window.dispatchEvent(new Event('prototype:statechange'));
  }

  const layout = document.createElement('div');
  layout.className = 'review-controls';
  layout.innerHTML = '<button type="button" data-view="list" aria-label="Show List View" title="Show List View"><span class="native-icon" data-symbol="list.bullet" aria-hidden="true"></span></button><button type="button" data-view="cards" aria-label="Show Card View" title="Show Card View"><span class="native-icon" data-symbol="cards-layout" aria-hidden="true"></span></button><button type="button" data-view="chart" aria-label="Show Live pace chart" title="Show Live pace chart"><span class="native-icon" data-symbol="chart.xyaxis.line" aria-hidden="true"></span></button><a href="../quotas/index.html?state=history" aria-label="Quota history" title="Quota history"><span class="native-icon" data-symbol="clock.arrow.circlepath" aria-hidden="true"></span></a>';
  // Match Swift statusRow: layout icons · 6pt · divider · 6pt · version (bare 1×12 divider).
  const verDivider = document.createElement('span');
  verDivider.className = 'status-div';
  verDivider.setAttribute('aria-hidden', 'true');
  const appVer = root.querySelector('.app-ver');
  appVer.before(layout);
  layout.after(verDivider);

  const cards = document.createElement('div');
  cards.className = 'review-cards';
  cards.dataset.prototypePart = 'Provider cards';
  meters.after(cards);
  // Corridor fill hues from QuotaUsageSplitBar (under / on / over / exhausted).
  const corridor = {
    under: { color: '#0a84ff', wash: '20%' },
    on: { color: '#2db84e', wash: '25%' },
    over: { color: '#ff9f0b', wash: '29%' },
    exhausted: { color: '#ff453a', wash: '26%' },
    unknown: { color: '#6e6e73', wash: '0%' }
  };
  function corridorStatus(used, elapsed) {
    if (used >= 100) return 'exhausted';
    const delta = used - elapsed;
    if (delta < -8) return 'under';
    if (delta > 8) return 'over';
    return 'on';
  }
  function elapsedSegments(elapsedPct, segmentCount) {
    const count = Math.max(segmentCount || 1, 1);
    const parts = Array.from({ length: count }, (_, index) => {
      // ProviderCardPresentation.segmentFill(elapsedFraction, index, count)
      const frac = Math.min(1, Math.max(0, (elapsedPct / 100) * count - index));
      const pct = Math.round(frac * 1000) / 10;
      if (pct >= 100) return '<span class="is-complete"></span>';
      if (pct <= 0) return '<span></span>';
      return '<span class="is-in-progress" style="--elapsed-fill:' + pct + '%"></span>';
    }).join('');
    return '<div class="card-time-host">'
      + '<div class="card-time" role="progressbar" aria-valuenow="' + elapsedPct + '" aria-hidden="true">' + parts + '</div>'
      + '<b class="card-time-now" style="left:' + elapsedPct + '%" aria-hidden="true"></b>'
      + '</div>';
  }
  function cardMeter(label, used, elapsed, status, reset, segments) {
    const tone = corridor[status] || corridor.unknown;
    const usedClamp = Math.min(Math.max(used, 0), 100);
    const left = Math.max(100 - used, 0);
    const labels = '<span>' + used + '% used</span><span>' + label + '</span><span>' + left + '% left</span>';
    const timing = reset === undefined
      ? ''
      : elapsedSegments(elapsed, segments || 1)
        + '<div class="card-details"><span>' + elapsed + '% elapsed</span><span>Resets in ' + reset + '</span></div>';
    return '<div class="card-meter" style="--meter-color:' + tone.color + ';--wash-mix:' + tone.wash + ';--used:' + usedClamp + '%;--elapsed:' + elapsed + '%"><div class="card-rail"><div class="card-rail-labels dim" aria-hidden="true">' + labels + '</div><div class="card-rail-labels bright">' + labels + '</div></div>' + timing + '</div>';
  }
  // Match AppStorage defaults: week strip on, monthly collapsed.
  let showWeekSessions = true;
  let showMonthlyBilling = false;
  let codexHelpExpanded = false;
  let monthlyInfoExpanded = false;
  let monthlySegmented = false;
  let monthlyShowDays = false;
  let monthlyCalendar = false;

  const billingIcon = {
    segments: '<svg viewBox="0 0 16 16" fill="none" stroke="currentColor" stroke-width="1.2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M1.5 3.5h2.6a1.8 1.8 0 0 1 1.8 1.8v5.4a1.8 1.8 0 0 1-1.8 1.8H1.5"/><path d="M14.5 3.5h-2.6a1.8 1.8 0 0 0-1.8 1.8v5.4a1.8 1.8 0 0 0 1.8 1.8H14.5"/></svg>',
    days: '<svg viewBox="0 0 16 16" fill="none" stroke="currentColor" stroke-width="1.2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><rect x="1.5" y="1.5" width="13" height="13" rx="2.5"/><text x="8" y="11.8" text-anchor="middle" font-size="8.5" font-weight="650" font-family="-apple-system, BlinkMacSystemFont, system-ui, sans-serif" fill="currentColor" stroke="none">31</text></svg>',
    calendar: '<svg viewBox="0 0 16 16" fill="none" stroke="currentColor" stroke-width="1.2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><rect x="1.5" y="1.9" width="13" height="11.8" rx="1.8"/><path d="M1.5 5.4h13M5.05 1.1v2.2M10.95 1.1v2.2"/><circle cx="4.76" cy="8.38" r="0.82" fill="currentColor" stroke="none"/><circle cx="8" cy="8.38" r="0.82" fill="currentColor" stroke="none"/><circle cx="11.24" cy="8.38" r="0.82" fill="currentColor" stroke="none"/><circle cx="4.76" cy="11.15" r="0.82" fill="currentColor" stroke="none"/><circle cx="8" cy="11.15" r="0.82" fill="currentColor" stroke="none"/><circle cx="11.24" cy="11.15" r="0.82" fill="currentColor" stroke="none"/></svg>',
  };

  function provider(label, id, content, trailing) {
    const icon = id === 'codex'
      ? '<img class="codex-mark" src="avatars/codex.svg" alt="" width="12" height="12">'
      : '<span class="m-avatar-tone series-' + id + '" aria-hidden="true"></span>';
    const trail = trailing ? '<div class="card-heading-toggles">' + trailing + '</div>' : '';
    return '<section class="review-card" data-prototype-part="' + label + ' card"><header>' + icon + '<span class="card-title">' + label + '</span>' + trail + '</header>' + content + '</section>';
  }
  function weekStrip() {
    if (!showWeekSessions) return '';
    // Seeded short-window bars (height = % used) inside the Weekly group — CodexWeekSessionsStrip.
    const bars = [[8, 42], [22, 58], [38, 71], [55, 23], [70, 64]];
    const marks = bars.map(([left, height]) =>
      '<i style="left:' + left + '%;height:' + height + '%"></i>').join('');
    return '<div class="card-week-strip" aria-label="5-hour in weekly"><span aria-hidden="true">5-hour in weekly</span>' + marks + '<b class="card-week-now" style="left:44%" aria-hidden="true"></b></div>';
  }
  function monthlyBilling() {
    if (!showMonthlyBilling) return '';
    const segmentsOn = monthlySegmented && !monthlyCalendar;
    const dayNums = monthlyShowDays && !monthlyCalendar
      ? '<div class="card-monthly-days" aria-hidden="true">' + Array.from({ length: 30 }, (_, i) => '<span>' + (i + 14 > 30 ? i - 16 : i + 14) + '</span>').join('') + '</div>'
      : '';
    const segs = segmentsOn
      ? '<div class="card-monthly-segments" aria-hidden="true">' + Array.from({ length: 29 }, () => '<i></i>').join('') + '</div>'
      : '';
    const plot = monthlyCalendar
      ? ''
      : '<div class="card-monthly-plot' + (segmentsOn ? ' is-segmented' : '') + '" aria-hidden="true">'
        + segs
        + '<i style="left:12%;width:18%;height:48%"></i><i style="left:38%;width:18%;height:62%"></i><i style="left:64%;width:18%;height:71%"></i>'
        + '<b style="left:72%"></b></div>';
    const calendar = monthlyCalendar
      ? '<div class="card-monthly-calendar" role="group" aria-label="Billing calendar">'
        + ['Mon','Tue','Wed','Thu','Fri','Sat','Sun'].map(d => '<small>' + d + '</small>').join('')
        + Array.from({ length: 2 }, () => '<span class="empty"></span>').join('')
        + Array.from({ length: 30 }, (_, i) => {
            const day = i + 14 > 30 ? i - 16 : i + 14;
            const ref = day === 6 ? ' is-ref' : '';
            return '<span class="day' + ref + '"><time>' + (monthlyShowDays ? day : '') + '</time><em style="height:' + (20 + ((i * 17) % 60)) + '%"></em></span>';
          }).join('')
        + '</div>'
      : '';
    const info = monthlyInfoExpanded
      ? '<p class="card-monthly-info">Monthly pace compares dated weekly allowance equivalents to an ideal of one weekly allowance every seven elapsed days. Height is window percentage used.</p>'
      : '';
    return '<div class="card-monthly" aria-label="Monthly billing cycle">'
      + '<hr class="card-monthly-rule" aria-hidden="true">'
      + '<header>'
      + '<span class="card-monthly-title">Monthly billing cycle'
      + '<button type="button" class="card-help" data-monthly-info aria-pressed="' + monthlyInfoExpanded + '" aria-label="Monthly billing information" title="Monthly billing information">'
      + '<span class="native-icon" data-symbol="info.circle" aria-hidden="true"></span></button></span>'
      + '<div class="card-monthly-trailing">'
      + '<small>14 Nov – 14 Dec</small>'
      + '<span class="card-monthly-sep" aria-hidden="true">·</span>'
      + '<div class="card-monthly-actions" role="group" aria-label="Monthly billing view">'
      + '<button type="button" class="card-subtle card-billing-toggle" data-monthly-segments aria-pressed="' + segmentsOn + '" aria-label="Segments" title="Segments">' + billingIcon.segments + '</button>'
      + '<button type="button" class="card-subtle card-billing-toggle" data-monthly-days aria-pressed="' + monthlyShowDays + '" aria-label="Days" title="Days">' + billingIcon.days + '</button>'
      + '<button type="button" class="card-subtle card-billing-toggle" data-monthly-calendar aria-pressed="' + monthlyCalendar + '" aria-label="Calendar" title="Calendar">' + billingIcon.calendar + '</button>'
      + '</div></div></header>'
      + info
      + dayNums
      + plot
      + calendar
      + '<div class="card-monthly-pace"><small>Monthly pace · 64% of ideal</small><small>75% of cycle elapsed</small></div>'
      + '</div>';
  }
  function codexTrailing() {
    return '<button type="button" class="card-help" data-codex-help aria-pressed="' + codexHelpExpanded + '" aria-label="Included usage help" title="Included usage help"><span class="native-icon" data-symbol="info.circle" aria-hidden="true"></span></button>'
      + '<button type="button" class="card-subtle" data-codex-week aria-pressed="' + showWeekSessions + '" aria-label="5-hour in weekly" title="5-hour in weekly">5-hour in weekly</button>'
      + '<button type="button" class="card-subtle" data-codex-month aria-pressed="' + showMonthlyBilling + '" aria-label="Monthly billing cycle" title="Monthly billing cycle">Monthly billing cycle</button>';
  }
  function paintCards() {
    const exhausted = codex.value === 'exhausted';
    const stale = codex.value === 'stale';
    const staleTone = 'unknown';
    // Segment counts from ElapsedRingSegmentation: month≈30d, week=7d, 5h=5h.
    const weekly = cardMeter('Weekly', exhausted ? 100 : 37, 15, stale ? staleTone : corridorStatus(exhausted ? 100 : 37, 15), '5d 22h', 7);
    // Insert week strip between usage rail and elapsed (matches ProviderQuotaCardsView).
    const weeklyWithStrip = weekly.replace('</div><div class="card-time-host">', '</div>' + weekStrip() + '<div class="card-time-host">');
    const help = codexHelpExpanded
      ? '<p class="card-help-note">Included usage counts toward both limits.</p>'
      : '';
    cards.innerHTML = provider('Cursor', 'cursor',
        cardMeter('Cursor Models', 72, 83, corridorStatus(72, 83))
        + cardMeter('Other Models', 45, 83, corridorStatus(45, 83), '4d 23h', 30))
      + provider('Grok Bot', 'grok', cardMeter('Weekly', 104, 83, corridorStatus(104, 83), '4d 23h', 7))
      + provider('Codex', 'codex',
        help
        + cardMeter('5-hour', exhausted ? 100 : 23, 25, stale ? staleTone : corridorStatus(exhausted ? 100 : 23, 25), '3h 46m', 5)
        // Hairline before Weekly — matches ProviderQuotaCardsView showDividerBefore.
        + '<hr class="card-window-rule" aria-hidden="true">'
        + weeklyWithStrip
        + monthlyBilling(),
        codexTrailing());
  }
  cards.addEventListener('click', event => {
    const help = event.target.closest('[data-codex-help]');
    const week = event.target.closest('[data-codex-week]');
    const month = event.target.closest('[data-codex-month]');
    const monthlyInfo = event.target.closest('[data-monthly-info]');
    const segments = event.target.closest('[data-monthly-segments]');
    const days = event.target.closest('[data-monthly-days]');
    const calendar = event.target.closest('[data-monthly-calendar]');
    if (help) { codexHelpExpanded = !codexHelpExpanded; paintCards(); }
    else if (week) { showWeekSessions = !showWeekSessions; paintCards(); }
    else if (month) {
      showMonthlyBilling = !showMonthlyBilling;
      if (showMonthlyBilling) {
        monthlySegmented = false;
        monthlyShowDays = false;
        monthlyCalendar = false;
      }
      paintCards();
    }
    else if (monthlyInfo) { monthlyInfoExpanded = !monthlyInfoExpanded; paintCards(); }
    else if (segments) {
      if (monthlyCalendar) monthlyCalendar = false;
      monthlySegmented = !monthlySegmented;
      paintCards();
    }
    else if (days) { monthlyShowDays = !monthlyShowDays; paintCards(); }
    else if (calendar) {
      monthlyCalendar = !monthlyCalendar;
      if (monthlyCalendar) monthlySegmented = false;
      paintCards();
    }
  });

  const offline = document.createElement('p');
  offline.className = 'review-offline';
  offline.hidden = true;
  offline.textContent = 'Could not refresh Codex. Showing the latest saved reading.';
  meters.before(offline);

  for (const action of root.querySelectorAll('button[data-review-action]')) {
    action.onclick = () => {
      if (action.dataset.reviewAction === 'refresh') root.querySelector('[data-refresh-all]').click();
      else feedback.textContent = action.childNodes[0].textContent.trim() + ' · simulated.';
    };
  }

  const pins = document.createElement('div');
  pins.className = 'review-pins';
  pins.dataset.prototypePart = 'Pinned controls';
  pins.innerHTML = '<button type="button" data-cards>Show Card View</button>';
  root.querySelector('.review-action-grid').after(pins);
  pins.querySelector('[data-cards]').onclick = () => update(cards.hidden ? 'cards' : 'list');

  const readings = document.createElement('button');
  readings.type = 'button';
  readings.className = 'filter review-readings';
  readings.innerHTML = '<svg viewBox="0 0 12 10" aria-hidden="true"><circle cx="6" cy="5" r="4" fill="none" stroke="currentColor" stroke-width=".8"/><circle cx="6" cy="5" r="1.35" fill="currentColor"/></svg>';
  readings.setAttribute('aria-label', 'Readings');
  readings.title = 'Readings';
  readings.setAttribute('aria-pressed', 'false');
  const divider = document.createElement('span');
  divider.className = 'chip-div';
  divider.setAttribute('aria-hidden', 'true');
  chart.querySelector('.chip-group.visibility').append(divider, readings);
  const zoom = document.createElement('button');
  zoom.type = 'button';
  zoom.className = 'review-chart-control';
  zoom.textContent = '×2 Reset';
  zoom.hidden = true;
  chartHost.before(zoom);
  const svg = chartHost.querySelector('svg');
  const fullViewBox = svg.getAttribute('viewBox');
  for (const button of chart.querySelectorAll('[data-family]')) {
    button.onclick = () => {
      const pressed = button.getAttribute('aria-pressed') === 'true';
      svg.querySelector('[data-corridor-family="' + button.dataset.family + '"]').toggleAttribute('hidden', pressed);
      button.setAttribute('aria-pressed', String(!pressed));
    };
  }
  const readingGroups = [...svg.querySelectorAll('.review-reading-marks')];
  function displayMarks() {
    const visible = readings.getAttribute('aria-pressed') !== 'true';
    readings.setAttribute('aria-pressed', String(visible));
    for (const group of readingGroups) group.toggleAttribute('hidden', !visible);
  }
  readings.onclick = displayMarks;
  function setZoom(active) {
    const [left, top, width, height] = fullViewBox.split(/\s+/).map(Number);
    svg.setAttribute('preserveAspectRatio', active ? 'none' : 'xMidYMid meet');
    svg.setAttribute('viewBox', active ? [left + width * .25, top, width * .5, height].join(' ') : fullViewBox);
    svg.querySelector('.axis-y').setAttribute('transform', active ? 'translate(' + width * .25 + ' 0)' : '');
    for (const box of svg.querySelectorAll('#review-plot-clip rect, .review-plot-outline')) {
      box.setAttribute('x', active ? left + width * .25 : left);
      box.setAttribute('width', active ? width * .5 : width);
      box.setAttribute('rx', 4 * width / 440 * (active ? .5 : 1));
    }
    zoom.hidden = !active;
  }
  zoom.onclick = () => { setZoom(false); remember('list'); };
  let startX;
  chartHost.addEventListener('pointerdown', event => { startX = event.clientX; });
  chartHost.addEventListener('pointerup', event => {
    if (startX !== undefined && Math.abs(event.clientX - startX) > 30) {
      setZoom(true);
      remember('zoom');
    }
    startX = undefined;
  });

  function activePlot() { return advanced.getAttribute('aria-expanded') === 'true'; }
  function update(state) {
    const cardMode = state === 'cards' || (state !== 'list' && url.searchParams.get('layout') === 'cards');
    if (cardMode) url.searchParams.set('layout', 'cards');
    else url.searchParams.delete('layout');
    meters.hidden = cardMode;
    cards.hidden = !cardMode;
    chart.hidden = state === 'chart-hidden';
    discrepancy.hidden = state !== 'advanced-discrepancies';
    offline.hidden = state !== 'stale';
    pins.hidden = state !== 'pins';
    codex.value = ({ exhausted:'exhausted', missing:'missing', stale:'stale' })[state] ?? 'normal';
    blocked.checked = state === 'blocked';
    codex.dispatchEvent(new Event('change'));
    paintCards();
    const shortWindow = meters.querySelector('[data-series="codex5"]');
    if (shortWindow) {
      shortWindow.disabled = true;
      shortWindow.removeAttribute('aria-label');
      shortWindow.setAttribute('aria-label', 'Codex 5-hour quota');
    }
    pins.querySelector('[data-cards]').textContent = cardMode ? 'Show List View' : 'Show Card View';
    document.querySelector('#variant-D .app-ver').textContent = 'v0.26.3';
    const group = state.startsWith('advanced-');
    if (activePlot() !== group) advanced.click();
    if (group) {
      const labels = [...chart.querySelectorAll('.region-label')];
      const chosen = labels[state === 'advanced-codex' ? 1 : 0];
      if (chosen.getAttribute('aria-expanded') !== 'true') chosen.click();
    }
    if ((readings.getAttribute('aria-pressed') === 'true') !== (state === 'readings')) displayMarks();
    setZoom(state === 'zoom');
    for (const button of layout.querySelectorAll('button')) {
      button.setAttribute('aria-pressed', String(button.dataset.view === 'chart' ? !chart.hidden : button.dataset.view === (cardMode ? 'cards' : 'list')));
    }
    remember(state);
  }

  layout.addEventListener('click', event => {
    const choice = event.target.closest('[data-view]')?.dataset.view;
    if (choice) update(choice === 'chart' ? (chart.hidden ? (cards.hidden ? 'list' : 'cards') : 'chart-hidden') : choice);
  });
  codex.addEventListener('input', () => {
    offline.hidden = codex.value !== 'stale';
    paintCards();
    if (states.has(codex.value)) remember(codex.value);
    else remember(cards.hidden ? 'list' : 'cards');
  });
  blocked.addEventListener('change', () => { if (blocked.checked) remember('blocked'); });
  advanced.addEventListener('click', () => {
    if (!activePlot()) {
      discrepancy.hidden = true;
      remember(cards.hidden ? 'list' : 'cards');
      return;
    }
    const selected = chart.querySelector('.region-label[aria-expanded="true"]');
    const codexGroup = selected?.textContent.includes('Codex');
    discrepancy.hidden = Boolean(codexGroup);
    remember(codexGroup ? 'advanced-codex' : 'advanced-discrepancies');
  });
  chart.querySelector('.region-tabs').addEventListener('click', event => {
    const button = event.target.closest('button');
    if (!button) return;
    const codexGroup = button.closest('.region-tab').textContent.includes('Codex');
    discrepancy.hidden = codexGroup;
    remember(codexGroup ? 'advanced-codex' : 'advanced-discrepancies');
  });
  readings.addEventListener('click', () => remember(readings.getAttribute('aria-pressed') === 'true' ? 'readings' : 'list'));

  update(initial);
})();
