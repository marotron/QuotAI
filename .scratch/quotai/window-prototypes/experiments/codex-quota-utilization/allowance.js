/*
 * B3 and B4 explore allowance windows across a subscription month. Switch designs with ?variant=.
 * This experiment uses seeded allowance snapshots and seeded history.
 */
(() => {
  const views = {
    baseline: ['Reference', 'The dropdown matrix shows used percentage, elapsed time, pace and reset.'],
    A: ['Reset hint', 'A single line surfaces weekly allowance near its reset when included usage appears available.'],
    B: ['Session planner · Outlined labels', 'White labels with an outline matching the bar fill.'],
    B2: ['Session planner · Split colors', 'White labels over the fill and black over the track.'],
    B3: ['Session planner · Billing timeline', 'Weekly and 5-hour windows plotted across a sample subscription month.'],
    B4: ['Session planner · Billing usage', 'One billing timeline with fill height showing usage in each window.'],
    C: ['Window history', 'An Advanced view shows what QuotAI last observed before a reset or schedule change.'],
  };

  const fixtures = {
    'late-week': { label: 'Weekly reset tomorrow', short: [26, 45], week: [42, 960] },
    'early-week': { label: 'Early in the week', short: [23, 226], week: [15, 8520] },
    'billing-midpoint': {
      label: 'Halfway through billing cycle', short: [26, 45], week: [42, 960],
      billingCycle: { start: Date.parse('2026-11-08T12:46:00Z'), end: Date.parse('2026-12-08T12:46:00Z') },
    },
    'billing-midweek': {
      label: 'Billing cycle starts Wednesday', short: [26, 45], week: [42, 960],
      billingCycle: { start: Date.parse('2026-11-04T12:46:00Z'), end: Date.parse('2026-12-04T12:46:00Z') },
    },
    'short-blocks': { label: '5h limit reached', short: [100, 40], week: [42, 960] },
    'reset-overlap': { label: '5h ends after weekly reset', short: [100, 45], week: [45, 20] },
    'weekly-blocks': { label: 'Weekly limit reached', short: [35, 45], week: [100, 960] },
    'weekly-only': { label: 'Weekly meter only', short: null, week: [67, 720] },
    idle: { label: 'No active use observed', short: [0, null], week: [0, null] },
    stale: { label: 'Stale readings', short: [26, 45], week: [42, 960], stale: true, refreshesTo: 'late-week' },
    missing: { label: 'Weekly timing unavailable', short: [26, 45], week: [42, null] },
    expired: { label: 'Weekly reset passed', short: [26, 45], week: [42, -10], refreshesTo: 'weekly-renewed' },
    'weekly-renewed': { label: 'Weekly reset confirmed', short: [26, 45], week: [0, null] },
    'early-reset': { label: 'Early reset observed', short: [14, 275], week: [2, 10055], interrupted: true },
    blocked: { label: 'Provider reports a block', short: [26, 45], week: [42, 960], blocked: true },
  };
  const previewTime = Date.parse('2026-11-23T12:46:00Z');
  const minute = 60_000;
  const dayInMinutes = 1440;
  const dayInMilliseconds = dayInMinutes * minute;
  const shortWindowMinutes = 5 * 60;
  const weeklyWindowMinutes = 7 * dayInMinutes;
  const sampleBillingCycle = {
    start: Date.parse('2026-10-25T12:46:00Z'),
    end: Date.parse('2026-11-25T12:46:00Z'),
  };
  const sampleWeeklyWindows = [
    ['2026-10-21T09:00:00Z', '2026-10-28T09:00:00Z', 28],
    ['2026-10-29T10:30:00Z', '2026-11-05T10:30:00Z', 82],
    ['2026-11-08T08:00:00Z', '2026-11-15T08:00:00Z', 63],
  ].map(([start, end, used]) => ({ start: Date.parse(start), end: Date.parse(end), used, closed: true }));
  const sampleShortWindows = [
    ['2026-10-26T09:00:00Z', 51], ['2026-10-27T13:30:00Z', 69], ['2026-10-30T09:30:00Z', 91],
    ['2026-11-02T10:00:00Z', 47], ['2026-11-04T13:00:00Z', 100], ['2026-11-09T08:30:00Z', 24],
    ['2026-11-10T14:00:00Z', 74], ['2026-11-12T11:45:00Z', 92], ['2026-11-14T09:00:00Z', 55],
    ['2026-11-17T10:00:00Z', 85], ['2026-11-18T09:00:00Z', 32], ['2026-11-18T15:00:00Z', 58],
    ['2026-11-20T21:30:00Z', 70], ['2026-11-21T14:30:00Z', 36], ['2026-11-22T16:00:00Z', 76],
  ].map(([date, used]) => {
    const start = Date.parse(date);
    return { start, end: start + shortWindowMinutes * minute, used, closed: true };
  });
  const resetDateFormat = new Intl.DateTimeFormat('en-GB', {
    timeZone: 'Europe/London', day: 'numeric', month: 'short',
    hour: '2-digit', minute: '2-digit', hourCycle: 'h23',
  });
  const cycleDateFormat = new Intl.DateTimeFormat('en-GB', {
    timeZone: 'Europe/London', day: 'numeric', month: 'short',
  });
  const londonCalendarDate = new Intl.DateTimeFormat('en-GB', {
    timeZone: 'Europe/London', year: 'numeric', month: 'numeric', day: 'numeric',
  });
  const londonOffset = new Intl.DateTimeFormat('en-GB', {
    timeZone: 'Europe/London', timeZoneName: 'shortOffset',
  });

  const variantIDs = Object.keys(views);
  let variant = Object.hasOwn(views, allowanceParams.get('variant')) ? allowanceParams.get('variant') : 'A';
  const isPlannerVariant = () => ['B', 'B2', 'B3', 'B4'].includes(variant);
  let sample = Object.hasOwn(fixtures, allowanceParams.get('sample')) ? allowanceParams.get('sample') : 'late-week';
  let quotaView = allowanceParams.get('view') === 'list' ? 'list' : 'cards';
  let showViewSwitch = allowanceParams.get('view-switch') !== '0';
  let showChart = allowanceParams.get('chart') !== '0';
  let showLayoutSizes = allowanceParams.get('sizes') === '1';
  let showBillingSegments = allowanceParams.get('segments') === '1';
  let showBillingCalendar = allowanceParams.get('billing-view') === 'calendar';
  let showSegmentMonthNumbers = allowanceParams.get('segment-days') === '1';
  let showBillingCycle = allowanceParams.get('billing-cycle') !== '0';
  let showWeekSessions = allowanceParams.get('week-sessions') !== '0';
  let showCorridorBorderLines = allowanceParams.get('corridor-borders') === '1';
  let showCurrentElapsedMark = allowanceParams.get('current-elapsed') === '1';
  let sampleStartedAt = Date.now();
  let staleTimer;
  let refreshStartedAt;

  // Cursor-family corridor defaults (same endpoints as the pace chart).
  const CORRIDOR = {
    overMaxStartPct: 25,
    overEmptyBeforePct: 95,
    underAfterPct: 25,
    underMinEndPct: 95,
    overCurvePct: 0,
    underCurvePct: 0,
  };

  const panel = document.querySelector('#variant-D .panel-window');
  const grid = panel.querySelector('.meters');
  const viewSwitch = panel.querySelector('#allowance-view-switch');
  const settingsButton = panel.querySelector('#allowance-settings');
  const headerControls = panel.querySelector('.allowance-header-controls');
  const layoutButtons = headerControls.querySelectorAll('[data-quota-view]');
  const chartToggle = headerControls.querySelector('#allowance-chart-toggle');
  const chart = panel.querySelector('#allowance-pace-chart');
  const chartHost = chart.querySelector('.chart-host');
  const advanced = chart.querySelector('.extra-toggle');
  const baselineState = document.querySelector('#codex-state');
  const appearance = document.querySelector('#appearance');
  const feedback = document.querySelector('#refresh-feedback');
  const settings = document.createElement('dialog');
  settings.className = 'allowance-settings';
  settings.setAttribute('aria-labelledby', 'allowance-settings-title');
  settings.innerHTML = `<form method="dialog">
    <h2 id="allowance-settings-title">Display Settings</h2>
    <label>Quota view <select id="allowance-quota-view"><option value="list">List</option><option value="cards">Cards</option></select></label>
    <label><input type="checkbox" id="allowance-show-switch"> Show quota view switch in the menu</label>
    <label><input type="checkbox" id="allowance-corridor-borders"> Corridor border lines</label>
    <label><input type="checkbox" id="allowance-current-elapsed"> Current elapsed mark</label>
    <button type="submit">Done</button>
  </form>`;
  document.body.append(settings);
  const quotaViewSetting = settings.querySelector('#allowance-quota-view');
  const switchSetting = settings.querySelector('#allowance-show-switch');
  const corridorBordersSetting = settings.querySelector('#allowance-corridor-borders');
  const currentElapsedSetting = settings.querySelector('#allowance-current-elapsed');
  settingsButton.addEventListener('click', () => settings.showModal());
  quotaViewSetting.addEventListener('change', () => {
    quotaView = quotaViewSetting.value;
    if (!isPlannerVariant()) variant = 'B';
    render();
  });
  switchSetting.addEventListener('change', () => {
    showViewSwitch = switchSetting.checked;
    render();
  });
  corridorBordersSetting.addEventListener('change', () => {
    showCorridorBorderLines = corridorBordersSetting.checked;
    render();
  });
  currentElapsedSetting.addEventListener('change', () => {
    showCurrentElapsedMark = currentElapsedSetting.checked;
    render();
  });
  viewSwitch.addEventListener('click', () => {
    quotaView = quotaView === 'cards' ? 'list' : 'cards';
    render();
  });
  for (const button of layoutButtons) {
    button.addEventListener('click', () => {
      if (quotaView === button.dataset.quotaView) return;
      quotaView = button.dataset.quotaView;
      render();
    });
  }
  chartToggle.addEventListener('click', () => {
    showChart = !showChart;
    updateChartToggle();
    syncPreviewURL();
  });
  const hint = document.createElement('section');
  hint.className = 'allowance-hint';
  hint.setAttribute('aria-label', 'Weekly allowance');
  const planner = document.createElement('div');
  planner.className = 'allowance-planners';
  const history = document.createElement('section');
  history.className = 'allowance-history';
  history.id = 'allowance-history';
  history.setAttribute('aria-label', 'Codex window history');

  panel.querySelector('.panel-rule').before(hint);
  grid.after(planner);
  chart.after(history);
  panel.querySelector('.app-ver').textContent = 'v0.24.1';

  document.querySelector('.proto-banner').textContent = 'QuotAI design study · seeded data';
  document.querySelector('h1').textContent = 'Making Codex allowance visible';
  document.querySelector('.question').textContent =
    'Compare a quiet reset hint, a session planner and a history of observed windows in the QuotAI dropdown.';
  document.querySelector('.proto-note').hidden = true;
  baselineState.closest('label').hidden = true;
  document.querySelector('#blocked-state').closest('label').hidden = true;
  document.querySelector('.proto-controls > span').hidden = true;
  feedback.hidden = true;
  advanced.setAttribute('aria-controls', history.id);

  const sampleControl = document.createElement('label');
  sampleControl.innerHTML = `Scenario <select id="allowance-sample">${Object.entries(fixtures)
    .map(([key, fixture]) => `<option value="${key}">${fixture.label}</option>`).join('')}</select>`;
  document.querySelector('.proto-controls').prepend(sampleControl);
  const sampleSelect = sampleControl.querySelector('select');
  sampleSelect.value = sample;

  const sizeControl = document.createElement('label');
  sizeControl.className = 'allowance-size-control';
  sizeControl.innerHTML = '<input type="checkbox" aria-controls="allowance-layout-sizes"> Layout sizes';
  document.querySelector('.proto-controls').append(sizeControl);
  const sizeCheckbox = sizeControl.querySelector('input');
  sizeCheckbox.checked = showLayoutSizes;

  const nav = document.createElement('nav');
  nav.className = 'compare-nav allowance-switcher';
  nav.setAttribute('aria-label', 'Compare designs');
  nav.innerHTML = '<button type="button" aria-label="Previous design">←</button><output aria-live="polite"></output><button type="button" aria-label="Next design">→</button>';
  document.body.append(nav);

  const summary = document.createElement('aside');
  summary.className = 'allowance-summary';
  summary.innerHTML = `<h2>Compare designs</h2><div class="allowance-links">${variantIDs.map(key =>
    `<a href="?variant=${key}" data-design="${key}"><strong>${views[key][0]}</strong><span>${views[key][1]}</span></a>`
  ).join('')}</div><p class="allowance-scenario" aria-live="polite"></p>`;
  const stage = document.querySelector('.stage-wrap');
  stage.append(summary);

  const layoutSizes = document.createElement('section');
  layoutSizes.id = 'allowance-layout-sizes';
  layoutSizes.className = 'allowance-layout-sizes';
  layoutSizes.hidden = true;
  layoutSizes.innerHTML = `<h2>Card layout sizes</h2><dl class="allowance-dimensions"></dl>
    <h3>Font sizes</h3><dl class="allowance-font-sizes"></dl>`;
  summary.prepend(layoutSizes);
  const sizeList = layoutSizes.querySelector('.allowance-dimensions');
  const fontSizeList = layoutSizes.querySelector('.allowance-font-sizes');
  const sizeGuides = document.createElementNS('http://www.w3.org/2000/svg', 'svg');
  sizeGuides.classList.add('allowance-size-guides');
  sizeGuides.setAttribute('aria-hidden', 'true');
  stage.append(sizeGuides);

  let previewGuides = [];
  let highlightedPreviewElement = null;
  let highlightedPreviewGuides = [];

  function highlightPreviewElement(element) {
    highlightedPreviewElement?.classList.remove('is-layout-hovered');
    highlightedPreviewElement = null;
    for (const index of highlightedPreviewGuides) {
      previewGuides[index].source.classList.remove('is-preview-highlighted');
      sizeGuides.children[index]?.classList.remove('is-preview-highlighted');
    }
    highlightedPreviewGuides = [];
    if (layoutSizes.hidden) return;

    for (let candidate = element; candidate && panel.contains(candidate); candidate = candidate.parentElement) {
      highlightedPreviewGuides = previewGuides.flatMap(({ match }, index) =>
        match && (typeof match === 'string' ? candidate.matches(match) : candidate === match) ? [index] : []);
      if (highlightedPreviewGuides.length) {
        highlightedPreviewElement = candidate;
        candidate.classList.add('is-layout-hovered');
        break;
      }
    }
    for (const index of highlightedPreviewGuides) {
      previewGuides[index].source.classList.add('is-preview-highlighted');
      sizeGuides.children[index]?.classList.add('is-preview-highlighted');
    }
  }

  panel.addEventListener('pointerover', event => highlightPreviewElement(event.target));
  panel.addEventListener('pointerleave', () => highlightPreviewElement(null));

  chartHost.addEventListener('pointermove', event => {
    if (layoutSizes.hidden) return;
    // The plot's transparent hover rectangle sits above the SVG text.
    const label = Array.from(chartHost.querySelectorAll('text.anno, text.tick, text.axis-label')).find(text => {
      if (!text.getClientRects().length) return false;
      const bounds = text.getBoundingClientRect();
      return event.clientX >= bounds.left && event.clientX <= bounds.right
        && event.clientY >= bounds.top && event.clientY <= bounds.bottom;
    });
    highlightPreviewElement(label ?? event.target);
  });

  function rightEdge(element, fraction = 0.5, inset = 0) {
    const bounds = element.getBoundingClientRect();
    return { x: bounds.right - inset, y: bounds.top + bounds.height * fraction };
  }

  function verticalGap(above, below) {
    const a = above.getBoundingClientRect();
    const b = below.getBoundingClientRect();
    return {
      size: b.top - a.bottom,
      point: { x: Math.min(a.right, b.right), y: (a.bottom + b.top) / 2 },
    };
  }

  function drawSizeGuides(guides) {
    const origin = stage.getBoundingClientRect();
    const panelBox = panel.getBoundingClientRect();
    const legend = layoutSizes.getBoundingClientRect();
    const isBesidePanel = legend.left > panelBox.right;
    const edge = panelBox.right - origin.left;
    sizeGuides.innerHTML = guides.map(({ source, target, secondary }, index) => {
      const row = source.getBoundingClientRect();
      const x = target.x - origin.left;
      const y = target.y - origin.top;
      const labelY = row.top + row.height / 2 - origin.top;
      let path;
      if (isBesidePanel) {
        const labelX = legend.left - origin.left;
        const middle = (edge + labelX) / 2;
        path = `M ${x} ${y} H ${edge} C ${middle} ${y}, ${middle} ${labelY}, ${labelX} ${labelY}`;
      } else {
        const labelX = legend.right - origin.left;
        const gutter = Math.max(edge, labelX) + 3 + 14 * index / guides.length;
        path = `M ${x} ${y} H ${gutter} V ${labelY} H ${labelX}`;
      }
      return `<g class="allowance-size-guide${secondary ? ' secondary-font-guide' : ''}"><path d="${path}"/><circle cx="${x}" cy="${y}" r="1.8"/></g>`;
    }).join('');
  }

  function measureFontSizes() {
    const textRoles = [
      ['Refresh age badges', '.badge-age'],
      ['Refresh timestamps', '.refresh-provider time'],
      ['Version', '.app-ver'],
      ['Card text and buttons', '.allowance-reset-time', null,
        '.allowance-planner :is(h2, h3, small, p, time, button, .allowance-usage-labels span, .codex-calendar-usage)'],
      ['Chart series labels', 'text.anno'],
      ['Chart ticks and axis titles', 'text.tick'],
      ['Chart “Aa” icon', '.legend-text-icon'],
      ['Chart legend captions', '.legend-caption', '.filter.over',
        '.legend-caption, .filter:is(.over, .under, .even, [data-layer="disc"])'],
      ['Chart hover details', '.chart-tip', '.chart-host', '.chart-host .hit, .chart-tip'],
      ['Panel notices', '.warn-body', null, '.disc-warning :is(.warn-when, .warn-title, .warn-body), .allowance-blocked-notice'],
      ['Actions heading', '.panel-rule'],
      ['Menu actions', '.row.action'],
      ['Keyboard shortcuts', '.row.action .kbd'],
    ];
    if (planner.querySelector('.codex-billing-timeline')?.offsetHeight) {
      textRoles.push(['Monthly billing title', '#codex-billing-title']);
    }
    if (planner.querySelector('.codex-billing-calendar')?.offsetHeight) {
      textRoles.push(['Calendar weekday headings', '.codex-calendar-weekday'], ['Calendar tile dates', '.codex-calendar-day time']);
    }
    const groups = new Map();
    for (const [label, selector, linkSelector, match = selector] of textRoles) {
      const element = panel.querySelector(selector);
      if (!element) continue;
      const style = getComputedStyle(element);
      const size = parseFloat(style.getPropertyValue('--chart-text-size').trim() || style.fontSize);
      if (!groups.has(size)) groups.set(size, []);
      const example = linkSelector ? panel.querySelector(linkSelector) : element;
      const bounds = example.getBoundingClientRect();
      const anchor = bounds.width > 0 && bounds.height > 0 ? rightEdge(example) : null;
      groups.get(size).push({ label, example, anchor, match });
    }
    return [...groups].sort(([a], [b]) => a - b);
  }

  function updateLayoutSizes() {
    const svg = chartHost.querySelector('svg');
    const displayedWidth = svg?.getBoundingClientRect().width;
    if (displayedWidth > 0) {
      // SVG user units stretch with the plot. Keep the displayed labels at native size.
      chartHost.style.setProperty('--chart-svg-scale', displayedWidth / svg.viewBox.baseVal.width);
    }
    sizeControl.hidden = planner.hidden;
    const visible = showLayoutSizes && !planner.hidden;
    layoutSizes.hidden = !visible;
    sizeGuides.toggleAttribute('hidden', !visible);
    panel.classList.toggle('show-layout-sizes', visible);
    if (!visible) {
      highlightPreviewElement(null);
      return;
    }

    const cards = Array.from(planner.children);
    const [card, nextCard] = cards;
    const cardStyle = getComputedStyle(card);
    const versionControl = panel.querySelector('.app-ver');
    const headerGap = verticalGap(panel.querySelector('.matrix-header + .sep'), card);
    const cardGap = verticalGap(card, nextCard);
    const bars = card.querySelector('.allowance-bars');
    const usage = card.querySelector('.allowance-usage');
    const usageStyle = getComputedStyle(usage);
    const elapsed = planner.querySelector('.allowance-elapsed');
    const elapsedStyle = getComputedStyle(elapsed);
    const segment = elapsed.lastElementChild;
    const insetAnchor = rightEdge(panel, 0, parseFloat(cardStyle.marginInlineStart) / 2);
    insetAnchor.y = card.getBoundingClientRect().top;
    const rowGap = getComputedStyle(bars).rowGap;
    const rowGapAnchor = rightEdge(usage, 1);
    rowGapAnchor.y += parseFloat(rowGap) / 2;
    const round = number => Math.round(number * 10) / 10;
    const px = pixels => `${round(pixels)} px`;
    const padding = style => `${style.paddingTop} on all sides`;
    const size = element => {
      const { width, height } = element.getBoundingClientRect();
      return `${round(width)} × ${round(height)} px`;
    };
    const measurements = [
      ['Panel width', px(panel.getBoundingClientRect().width), rightEdge(panel, 0.015), panel],
      ['Header control height', px(versionControl.getBoundingClientRect().height), rightEdge(versionControl),
        '.matrix-header :is(button, .app-ver)'],
      ['Header divider to first card', px(headerGap.size), headerGap.point, '.matrix-header + .sep'],
      ['Card inset', cardStyle.marginInlineStart, insetAnchor, '.allowance-planner'],
      ['Card radius', cardStyle.borderRadius, rightEdge(card, 0.025, 2), '.allowance-planner'],
      ['Provider card padding', padding(cardStyle),
        rightEdge(card, 0.17, parseFloat(cardStyle.paddingInlineStart) / 2), '.allowance-planner'],
      ['Usage bar radius', usageStyle.borderRadius, rightEdge(usage, 0.15, 1), '.allowance-usage'],
      ['Usage bar', size(usage), rightEdge(usage), '.allowance-usage'],
      ['Bar spacing', rowGap, rowGapAnchor, '.allowance-bars'],
      ['Elapsed segment spacing / radius', `${elapsedStyle.columnGap} / ${getComputedStyle(segment).borderRadius}`,
        rightEdge(segment, 0.25, segment.getBoundingClientRect().width + parseFloat(elapsedStyle.columnGap) / 2),
        '.allowance-elapsed > span'],
      ['Elapsed bar', size(elapsed), rightEdge(elapsed, 0.75), '.allowance-elapsed'],
      ...cards.map(providerCard => [
        providerCard.querySelector('h2').textContent + ' card', size(providerCard), rightEdge(providerCard, 0.92),
        providerCard,
      ]),
      ['Between cards', px(cardGap.size), cardGap.point, planner],
    ];
    const iconMeasures = [
      ['Provider icons', '.matrix-header .refresh-provider img'],
      ['Refresh arrow icons', '.matrix-header .refresh-all svg', '.matrix-header :is(.refresh-all, .ago-badge) svg'],
      ['List, Cards and chart icons', '.allowance-header-controls svg'],
      ['Card icons', '.allowance-provider-icon', '.allowance-provider-icon, .allowance-card-refresh svg'],
      ['Card info icons', '.allowance-info span'],
      ['Chart control icons', '.legend .legend-avatar', '.legend :is(.legend-avatar, .legend-text-icon, .legend-photo-icon, .sf-ellipsis)'],
    ];
    for (const [label, selector, match = selector] of iconMeasures) {
      const icon = panel.querySelector(selector);
      if (!icon?.getBoundingClientRect().width) continue;
      const style = getComputedStyle(icon);
      measurements.push([label, `${parseFloat(style.width)} × ${parseFloat(style.height)} px`, rightEdge(icon), match]);
    }
    if (!chart.hidden) {
      const chartStyle = getComputedStyle(chart);
      measurements.push(['Chart card padding', padding(chartStyle),
        rightEdge(chart, 0.2, parseFloat(chartStyle.paddingInlineEnd) / 2), chart]);
    }
    const endIcon = chart.querySelector('.end-icon');
    if (endIcon?.getBoundingClientRect().width) {
      measurements.push(['Chart series icons', size(endIcon), rightEdge(endIcon), '.chart-host .end-icon']);
    }
    const cardButton = planner.querySelector('.codex-month-toggle') ?? planner.querySelector('button');
    if (cardButton) {
      measurements.push(['Card button height', px(cardButton.getBoundingClientRect().height), rightEdge(cardButton),
        '.allowance-planner button']);
    }
    const billingPlot = planner.querySelector('.codex-billing-linear');
    const calendar = planner.querySelector('.codex-billing-calendar');
    if (billingPlot?.offsetHeight) {
      measurements.push(['Monthly timeline', size(billingPlot), rightEdge(billingPlot), billingPlot]);
      const segments = billingPlot.querySelector('.codex-timeline-layers.is-segmented');
      if (segments) {
        const bounds = segments.getBoundingClientRect();
        const style = getComputedStyle(segments);
        const slotWidth = bounds.width * parseFloat(style.getPropertyValue('--billing-day-width')) / 100;
        const segmentWidth = slotWidth * parseFloat(style.getPropertyValue('--billing-segment-fill')) / 100;
        const gap = slotWidth - segmentWidth;
        const segmentAnchor = rightEdge(segments, 0.4, gap / 2);
        const gapAnchor = rightEdge(segments, 0.6, slotWidth);
        measurements.push(['Monthly day segment', `${round(segmentWidth)} × ${round(bounds.height)} px`, segmentAnchor, segments],
          ['Monthly segment gap', px(gap), gapAnchor, segments]);
      }
    }
    if (calendar?.offsetHeight) {
      const tiles = Array.from(calendar.querySelectorAll('.codex-calendar-day'));
      const top = tiles[0].getBoundingClientRect().top;
      const tile = tiles.findLast(day => day.getBoundingClientRect().top === top);
      const spacing = getComputedStyle(calendar).gap;
      const gap = rightEdge(tile, 1, 3);
      gap.y += parseFloat(spacing) / 2;
      measurements.push(['Calendar tile', size(tile), rightEdge(tile), '.codex-calendar-day'],
        ['Calendar tile spacing', spacing, gap, calendar]);
    }
    measurements.sort((a, b) => a[2].y - b[2].y);
    const guides = [];
    const connectGuide = (source, target, match, secondary = false) => {
      const index = guides.push({ source, target, match, secondary }) - 1;
      const highlight = () => {
        sizeGuides.children[index]?.classList.toggle('is-highlighted', source.matches(':hover, :focus-visible'));
      };
      source.addEventListener('pointerenter', highlight);
      source.addEventListener('pointerleave', highlight);
      source.addEventListener('focus', highlight);
      source.addEventListener('blur', highlight);
    };
    const makeRow = value => {
      const row = document.createElement('div');
      row.className = 'allowance-size-measurement';
      const term = document.createElement('dt');
      const detail = document.createElement('dd');
      detail.textContent = value;
      row.append(term, detail);
      return { row, term };
    };
    sizeList.replaceChildren(...measurements.map(([name, value, target, match]) => {
      const { row, term } = makeRow(value);
      term.textContent = name;
      row.tabIndex = 0;
      connectGuide(row, target, match);
      return row;
    }));
    fontSizeList.replaceChildren(...measureFontSizes().map(([size, roles]) => {
      const { row, term } = makeRow(px(size));
      const primary = roles.reduce((rightmost, role) =>
        role.anchor && (!rightmost || role.anchor.x > rightmost.anchor.x) ? role : rightmost, null);
      roles.forEach(({ label, example, anchor, match }, index) => {
        const link = document.createElement('a');
        example.id ||= 'allowance-font-' + label.toLowerCase().replace(/[^a-z0-9]+/g, '-');
        example.setAttribute('data-allowance-font-example', '');
        link.href = '#' + example.id;
        link.textContent = label;
        link.addEventListener('click', () => {
          if (chart.contains(example) && chart.hidden) {
            showChart = true;
            updateChartToggle();
            syncPreviewURL();
          }
          if (example.matches('text.anno')) {
            const labels = chart.querySelector('.filter.names[aria-pressed="false"]');
            labels?.click();
          }
        });
        if (index > 0) term.append(' · ');
        term.append(link);
        if (anchor) connectGuide(link, anchor, match, example !== primary.example);
      });
      return row;
    }));
    highlightPreviewElement(null);
    previewGuides = guides;
    drawSizeGuides(guides);
  }

  const sizeObserver = new ResizeObserver(updateLayoutSizes);
  sizeObserver.observe(panel);
  sizeObserver.observe(stage);
  sizeCheckbox.addEventListener('change', () => {
    showLayoutSizes = sizeCheckbox.checked;
    updateLayoutSizes();
    syncPreviewURL();
  });

  function timer(minutes) {
    if (minutes === null) return '—';
    if (minutes <= 0) return 'Reset passed';
    const days = Math.floor(minutes / 1440);
    const hours = Math.floor((minutes % 1440) / 60);
    return [days && `${days}d`, hours && `${hours}h`, !days && minutes % 60 && `${minutes % 60}m`]
      .filter(Boolean).join(' ');
  }

  function elapsed(window, length) {
    return window?.[1] > 0 ? Math.max(0, 100 * (1 - window[1] / length)) : null;
  }

  function usagePace(used, timeUsed) {
    return timeUsed > 0 ? Math.round(100 * used / timeUsed) : null;
  }

  function quotaStatus(used, pace) {
    if (used === 100) return 'exhausted';
    if (pace === null) return 'unknown';
    if (pace > 110) return 'over';
    if (pace < 90) return 'under';
    return 'on';
  }

  const quotaStatuses = {
    exhausted: ['⊗', 'Exhausted'],
    unknown: ['—', 'Pace unavailable'],
    over: ['↑', 'Over pace'],
    under: ['↓', 'Under pace'],
    on: ['✓', 'On pace'],
  };

  function meterCells(key, window, length, fixture) {
    const [used, minutes] = window;
    const timeUsed = elapsed(window, length);
    const pace = usagePace(used, timeUsed);
    const status = quotaStatus(used, pace);
    const [symbol] = quotaStatuses[status];
    const dim = fixture.stale ? ' allowance-stale' : '';
    const fact = (kind, value) => `<span class="fact${dim}"><span class="sf ${kind}" aria-hidden="true"></span> ${value}</span>`;
    return `<button type="button" class="chart-avatar${dim}" data-series="${key}" aria-label="Codex ${length === 300 ? '5h' : '7d'} chart filter"><img class="codex-mark" src="avatars/codex.svg" alt=""></button>
      <span class="m-name${dim}">Codex · ${length === 300 ? '5h' : '7d'}</span>
      ${fact('used', `${used}%`)}<span class="op${dim}">÷</span>
      ${fact('elapsed', timeUsed === null ? '—' : `${Math.round(timeUsed)}%`)}<span class="op${dim}">=</span>
      ${fact('pace', pace === null || used === 100 ? '—' : `${pace}%`)}
      <span class="status${dim}${status === 'over' ? ' over' : ''}" aria-hidden="true">${symbol}</span><span class="op${dim}">→</span>
      ${fact('reset', minutes > 0 ? `${timer(minutes)} left` : timer(minutes))}`;
  }

  function showHint(fixture) {
    const [used, minutes] = fixture.week;
    const show = !fixture.stale && !fixture.blocked && fixture.short?.[0] !== 100 &&
      used > 0 && used <= 75 && minutes > 0 && minutes <= 1440;
    hint.hidden = variant !== 'A' || !show;
    hint.innerHTML = show
      ? `<img class="codex-mark" src="avatars/codex.svg" alt=""><span><strong>${100 - used}% of weekly allowance left</strong><small>Resets in ${timer(minutes)}</small></span>`
      : '';
    return show;
  }

  function curvePower(curvePct) {
    return 1 + Math.min(Math.max(curvePct / 100, 0), 1);
  }

  function overUsedAt(t, thresholds = CORRIDOR) {
    const a = thresholds.overMaxStartPct / 100;
    const b = Math.max(thresholds.overEmptyBeforePct / 100, 1e-6);
    const p = curvePower(thresholds.overCurvePct);
    const s = Math.max(t / b, 0);
    const raw = a + (1 - a) * Math.pow(s, p);
    return Math.max(raw, t + 1 - b);
  }

  function underUsedAt(t, thresholds = CORRIDOR) {
    const c = thresholds.underAfterPct / 100;
    const d = thresholds.underMinEndPct / 100;
    const denom = Math.max(1 - c, 1e-6);
    const p = curvePower(thresholds.underCurvePct);
    const s = Math.max((t - c) / denom, 0);
    const raw = d * Math.pow(s, 1 / p);
    return Math.min(raw, t + d - 1);
  }

  /** Under / over / 100% used-% ticks at the window’s current elapsed. */
  function corridorBorders(elapsedFraction, thresholds = CORRIDOR) {
    const t = Math.min(Math.max(elapsedFraction, 1e-6), 1);
    const borders = [];
    if (t > thresholds.underAfterPct / 100) {
      const u = Math.min(Math.max(underUsedAt(t, thresholds), 0), 1);
      if (u > 0 && u < 1) borders.push({ kind: 'under', s: u });
    }
    const o = Math.min(Math.max(overUsedAt(t, thresholds), 0), 1);
    if (o > 0 && o < 1) borders.push({ kind: 'over', s: o });
    borders.push({ kind: 'exhausted', s: 1 });
    return borders;
  }

  function corridorMarksMarkup(elapsedFraction) {
    if (!showCorridorBorderLines || elapsedFraction === null) return '';
    return corridorBorders(elapsedFraction / 100).map(border =>
      `<i class="allowance-corridor-mark ${border.kind}" style="left:${(border.s * 100).toFixed(2)}%" aria-hidden="true"></i>`
    ).join('');
  }

  function currentElapsedMarkup(elapsedFraction, { dashed = false } = {}) {
    if (!showCurrentElapsedMark || elapsedFraction === null) return '';
    const left = Math.min(100, Math.max(0, elapsedFraction));
    return `<i class="allowance-now-mark${dashed ? ' is-dashed' : ''}" style="left:${left.toFixed(2)}%" aria-hidden="true"></i>`;
  }

  function elapsedBar(label, percent, segments, awaitingReset) {
    const parts = Array.from({ length: segments }, (_, index) => {
      const fill = Math.min(100, Math.max(0, percent * segments - index * 100));
      if (fill === 100) return '<span class="is-complete"></span>';
      if (fill === 0) return '<span></span>';
      return `<span class="is-in-progress" style="--elapsed-fill: ${fill}%"></span>`;
    }).join('');
    return `<div class="allowance-elapsed-host">
      <div class="allowance-elapsed${awaitingReset ? ' is-awaiting-reset' : ''}" role="progressbar"
        aria-label="${label} time elapsed" aria-valuenow="${Math.round(percent)}"${awaitingReset ? ' aria-valuetext="100% elapsed, awaiting refresh"' : ''}>${parts}</div>
      ${currentElapsedMarkup(percent)}
    </div>`;
  }

  function usageBar(label, used, status, awaitingRefresh = false, elapsedFraction = null) {
    const [, statusLabel] = quotaStatuses[status];
    const splitColors = variant !== 'B';
    const left = 100 - used;
    const reading = awaitingRefresh ? ' at last reading' : '';
    const amounts = `${used}% used, ${left}% left${reading}`;
    const labels = `<span class="allowance-usage-used">${used}% used${awaitingRefresh ? ' at last reading' : ''}</span>
      <span>${label}</span><span class="allowance-usage-left">${left}% left</span>`;
    return `<div class="allowance-usage-host">
      <div class="allowance-usage${splitColors ? ' allowance-usage-split' : ''}${awaitingRefresh ? ' is-awaiting-reset' : ''}" data-status="${status}" style="--usage-width: ${used}%"
        role="progressbar" aria-label="${label} allowance used" aria-valuenow="${used}" aria-valuetext="${amounts}, ${statusLabel}" title="${label}: ${used}% used · ${left}% left${reading}">
        <span class="allowance-usage-labels">${labels}</span>
        ${splitColors ? `<span class="allowance-usage-labels allowance-usage-labels-filled" aria-hidden="true">${labels}</span>` : ''}
      </div>
      ${corridorMarksMarkup(elapsedFraction)}
      ${currentElapsedMarkup(elapsedFraction, { dashed: true })}
    </div>`;
  }

  function timingBar(label, minutes, duration, segments, used, localTime = null) {
    const resetAt = minutes === null ? null : previewTime + minutes * 60_000;
    const remaining = resetAt === null ? null : (resetAt - (localTime ?? previewTime)) / 60_000;
    const resetPassed = remaining !== null && remaining <= 0;
    const percent = resetPassed ? 100 : elapsed([used, remaining], duration);
    const reset = remaining > 0 ? new Date(resetAt) : null;
    const time = reset ? `Resets in ${timer(Math.ceil(remaining))}`
      : resetPassed ? 'Reset passed · awaiting refresh'
      : used === 0 ? 'No active countdown observed' : 'Reset time unavailable';
    const elapsedMinutes = Math.floor(Math.min(duration, Math.max(0, duration - remaining)));
    return `${percent === null ? '' : elapsedBar(label, percent, segments, resetPassed && localTime === null)}
      <div class="allowance-timing">
        ${percent === null ? '' : `<small>${Math.round(percent)}% elapsed · ${elapsedMinutes > 0 ? timer(elapsedMinutes) : '0m'}</small>`}
        <small class="allowance-reset-time">${time}${reset ? ` · <time datetime="${reset.toISOString()}" title="UK time">${resetDateFormat.format(reset)}</time>` : ''}</small>
      </div>`;
  }

  function allowanceBar(label, window, duration, segments, localTime = null, between = '') {
    const [used, minutes] = window;
    const percent = elapsed(window, duration);
    const resetPassed = minutes !== null && minutes <= 0;
    const awaitingRefresh = resetPassed || localTime !== null;
    const status = awaitingRefresh ? 'unknown' : quotaStatus(used, usagePace(used, percent));
    const timing = timingBar(label, minutes, duration, segments, used, localTime);
    return `<div class="allowance-bar">
      ${usageBar(label, used, status, awaitingRefresh, percent)}
      ${between}
      ${localTime === null ? timing : `<div class="allowance-live-timing">${timing}</div>`}
    </div>`;
  }

  function windowFromReading(reading, duration) {
    if (!reading || reading[0] <= 0 || reading[1] === null) return null;
    const end = previewTime + reading[1] * minute;
    return { start: end - duration * minute, end, used: reading[0] };
  }

  // 0% = track/bar gray; five darker bands by 20%; 100% = black.
  function timelineTrack(bounds, windows, kind, label, showUsage = false, clipBounds = bounds) {
    const percent = timestamp => 100 * (timestamp - bounds.start) / (bounds.end - bounds.start);
    const windowName = kind === 'short' ? '5-hour' : 'Weekly';
    const segments = windows.map(window => {
      const start = Math.max(clipBounds.start, window.plotStart ?? window.start);
      const end = Math.min(clipBounds.end, window.plotEnd ?? window.end);
      if (start >= end) return '';
      const elapsed = Math.max(0, Math.min(end, previewTime) - start) / (end - start) * 100;
      const dates = `${resetDateFormat.format(window.start)} – ${resetDateFormat.format(window.end)}`;
      const usage = showUsage ? ` · ${window.used}% used ${window.closed ? 'at end' : 'at last reading'}` : '';
      return `<span class="codex-timeline-window" role="listitem" aria-label="${windowName} window · ${dates}${usage}" title="${dates} UK time${usage}"
        style="--window-start: ${percent(start)}%; --window-end: ${100 - percent(end)}%; --window-elapsed: ${elapsed}%; --window-used: ${window.used}%"></span>`;
    }).join('');
    return `<div class="codex-timeline-track codex-timeline-${kind}" role="list" aria-label="${label}">${segments}</div>`;
  }

  function shortWindowsWithinWeeks(shortWindows, weeklyWindows) {
    return shortWindows.flatMap(window => weeklyWindows.map(week => ({
      ...window,
      plotStart: Math.max(window.start, week.start),
      plotEnd: Math.min(window.end, week.end),
    })).filter(window => window.plotStart < window.plotEnd));
  }

  function timelineMarker(bounds, visibleBounds = bounds) {
    if (!showCurrentElapsedMark) return '';
    if (previewTime < visibleBounds.start || previewTime >= visibleBounds.end) return '';
    const position = 100 * (previewTime - bounds.start) / (bounds.end - bounds.start);
    return `<span class="codex-timeline-marker" style="--marker-position: ${position}%" aria-hidden="true"></span>`;
  }

  // Use UTC date keys to advance the civil calendar even when a London day has 23 or 25 hours.
  function calendarDateKey(timestamp) {
    const parts = Object.fromEntries(londonCalendarDate.formatToParts(timestamp).map(({ type, value }) => [type, value]));
    return Date.UTC(Number(parts.year), Number(parts.month) - 1, Number(parts.day));
  }

  function londonMidnight(dateKey) {
    // London changes its offset after midnight. At UTC midnight the offset is still that of local midnight.
    const offset = londonOffset.formatToParts(dateKey).find(part => part.type === 'timeZoneName').value;
    return dateKey - Number(offset.slice(3)) * 60 * minute;
  }

  function weeklyUsageWithin(window, bounds, asOf) {
    const observedEnd = Math.min(window.end, asOf);
    const overlap = Math.min(observedEnd, bounds.end) - Math.max(window.start, bounds.start);
    if (overlap <= 0) return null;
    // Estimate the share of recorded usage in the overlap by time.
    return window.used / 100 * overlap / (observedEnd - window.start);
  }

  function billingCalendar(cycle, weeklyWindows, shortWindows) {
    const firstDate = calendarDateKey(cycle.start);
    const lastDate = calendarDateKey(cycle.end - 1);
    const weekdayLabels = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    const headers = weekdayLabels.map(day => `<small class="codex-calendar-weekday">${day}</small>`).join('');
    const firstColumn = (new Date(firstDate).getUTCDay() + 6) % 7 + 1;
    const referenceDate = calendarDateKey(previewTime);
    const cells = [];
    for (let key = firstDate; key <= lastDate; key += dayInMilliseconds) {
      const date = new Date(key);
      const bounds = { start: londonMidnight(key), end: londonMidnight(key + dayInMilliseconds) };
      const clipped = { start: Math.max(cycle.start, bounds.start), end: Math.min(cycle.end, bounds.end) };
      const dateLabel = cycleDateFormat.format(bounds.start);
      const windowsOnDay = windows => windows.filter(window =>
        (window.plotStart ?? window.start) < clipped.end && (window.plotEnd ?? window.end) > clipped.start);
      const weeks = windowsOnDay(weeklyWindows);
      const sessions = windowsOnDay(shortWindows);
      const portions = weeks.map(window => weeklyUsageWithin(window, clipped, previewTime)).filter(usage => usage !== null);
      const dailyUsage = portions.length ? (100 * portions.reduce((total, usage) => total + usage, 0)).toFixed(1) : null;
      const dayLabel = date.getUTCDate() === 1 ? dateLabel : date.getUTCDate();
      const alignStart = key === firstDate ? ` style="grid-column-start: ${firstColumn}"` : '';
      cells.push(`<div class="codex-calendar-day${key === referenceDate ? ' is-reference-day' : ''}"${alignStart}>
        <time datetime="${date.toISOString().slice(0, 10)}" aria-label="${dateLabel}">${dayLabel}</time>
        ${dailyUsage !== null ? `<span class="codex-calendar-usage" role="img" aria-label="Estimated usage on ${dateLabel}: ${dailyUsage}% of one weekly allowance">${dailyUsage}%</span>` : ''}
        <div class="codex-timeline-plot codex-timeline-overlay">
          <div class="codex-timeline-layers">
            ${weeks.length ? timelineTrack(bounds, weeks, 'weekly', `Weekly windows on ${dateLabel}`, true, clipped) : ''}
            ${sessions.length ? timelineTrack(bounds, sessions, 'short', `5-hour windows on ${dateLabel}`, true, clipped) : ''}
          </div>
          ${timelineMarker(bounds, clipped)}
        </div>
      </div>`);
    }
    return `<div class="codex-billing-calendar${showSegmentMonthNumbers ? ' show-day-numbers' : ''}" id="codex-billing-calendar" role="group" aria-label="Billing calendar, Monday through Sunday"${showBillingCalendar ? '' : ' hidden'}>${headers}${cells.join('')}</div>`;
  }

  // Match List / Cards / chart: 16×16, 1.2 stroke, currentColor.
  const billingIcon = {
    // Two open cells (S9).
    segments: `<svg viewBox="0 0 16 16" fill="none" stroke="currentColor" stroke-width="1.2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M1.5 3.5h2.6a1.8 1.8 0 0 1 1.8 1.8v5.4a1.8 1.8 0 0 1-1.8 1.8H1.5"/><path d="M14.5 3.5h-2.6a1.8 1.8 0 0 0-1.8 1.8v5.4a1.8 1.8 0 0 0 1.8 1.8H14.5"/></svg>`,
    // Day-of-month badge (D2).
    days: `<svg viewBox="0 0 16 16" fill="none" stroke="currentColor" stroke-width="1.2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><rect x="1.5" y="1.5" width="13" height="13" rx="2.5"/><text x="8" y="11.8" text-anchor="middle" font-size="8.5" font-weight="650" font-family="-apple-system, BlinkMacSystemFont, system-ui, sans-serif" fill="currentColor" stroke="none">31</text></svg>`,
    // Month page + dots (C0), enlarged without scaling stroke; lifted to match D2.
    calendar: `<svg viewBox="0 0 16 16" fill="none" stroke="currentColor" stroke-width="1.2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><rect x="1.5" y="1.9" width="13" height="11.8" rx="1.8"/><path d="M1.5 5.4h13M5.05 1.1v2.2M10.95 1.1v2.2"/><circle cx="4.76" cy="8.38" r="0.82" fill="currentColor" stroke="none"/><circle cx="8" cy="8.38" r="0.82" fill="currentColor" stroke="none"/><circle cx="11.24" cy="8.38" r="0.82" fill="currentColor" stroke="none"/><circle cx="4.76" cy="11.15" r="0.82" fill="currentColor" stroke="none"/><circle cx="8" cy="11.15" r="0.82" fill="currentColor" stroke="none"/><circle cx="11.24" cy="11.15" r="0.82" fill="currentColor" stroke="none"/></svg>`,
  };

  function billingSegmentDayNumbers(cycle, dayWidth) {
    // Same slot count as the segmented mask (`--billing-day-width`), not calendar inclusive days.
    const dayCount = Math.round((cycle.end - cycle.start) / dayInMilliseconds);
    const cells = [];
    for (let index = 0; index < dayCount; index++) {
      const mid = cycle.start + (index + 0.5) * dayInMilliseconds;
      const parts = Object.fromEntries(
        londonCalendarDate.formatToParts(mid).map(({ type, value }) => [type, value]));
      cells.push(`<span>${Number(parts.day)}</span>`);
    }
    const visible = !showBillingCalendar && showSegmentMonthNumbers;
    return `<div class="codex-billing-day-numbers" id="codex-billing-day-numbers" aria-hidden="true" style="--billing-day-width: ${dayWidth}%"${visible ? '' : ' hidden'}>${cells.join('')}</div>`;
  }

  function billingPace(cycle, windows, asOf) {
    const until = Math.min(asOf, cycle.end);
    const elapsed = until - cycle.start;
    if (elapsed <= 0) return null;

    const week = weeklyWindowMinutes * minute;
    const used = windows.reduce((total, window) => total + (weeklyUsageWithin(window, cycle, asOf) ?? 0), 0);
    const ideal = elapsed / week;
    return { used, ideal, pace: Math.round(100 * used / ideal), elapsed: Math.round(100 * elapsed / (cycle.end - cycle.start)) };
  }

  function billingPaceDisplay(cycle, windows, fixture) {
    const pace = billingPace(cycle, windows, previewTime);
    if (!pace) return null;
    const missingTiming = fixture.week[1] === null && fixture.week[0] > 0;
    const qualifier = fixture.stale ? ' · At last reading'
      : missingTiming ? ' · Dated windows only' : '';
    const row = `<div class="allowance-timing codex-billing-pace">
      <small>Monthly pace · ${pace.pace}% of ideal</small>
      <small>${pace.elapsed}% of cycle elapsed${qualifier}</small>
    </div>`;
    const note = `<p>
      ${pace.used.toFixed(2)} weekly allowances used ÷ ${pace.ideal.toFixed(2)} at ideal pace = ${pace.pace}%.<br>
      Ideal pace is one full weekly allowance per seven elapsed days. Windows crossing the billing start are prorated by time. Five-hour usage already counts toward weekly usage.
      ${missingTiming ? ' This estimate excludes the current weekly window because its timing is unavailable.' : ''}
      <br>Calendar percentages estimate each day’s share of one weekly allowance by time. Dates without a timed weekly reading have no estimate.
    </p>`;
    return { row, note };
  }

  function codexTimelines(fixture) {
    const showUsage = variant === 'B4';
    const weekly = windowFromReading(fixture.week, weeklyWindowMinutes);
    const short = windowFromReading(fixture.short, shortWindowMinutes);
    const weeklyWindows = weekly ? [...sampleWeeklyWindows, weekly] : sampleWeeklyWindows;
    const shortWindows = short ? [...sampleShortWindows, short] : sampleShortWindows;
    const plottedShortWindows = fixture.short ? shortWindowsWithinWeeks(shortWindows, weeklyWindows) : [];
    const sampleMarker = fixture.stale ? 'Last reading' : 'Now';
    const weekStrip = weekly && fixture.short ? `<section class="codex-week-sessions" id="codex-week-sessions" aria-label="Weekly 5-hour window timeline"${showWeekSessions ? '' : ' hidden'}>
      <div class="codex-timeline-plot">
        ${timelineTrack(weekly, shortWindows, 'short', '5-hour windows in this week', true, weekly)}
        <span class="codex-week-sessions-title" aria-hidden="true">5-hour in weekly</span>
        ${timelineMarker(weekly)}
      </div>
    </section>` : '';
    const billingCycle = fixture.billingCycle ?? sampleBillingCycle;
    const { start, end } = billingCycle;
    const dayWidth = 100 * dayInMilliseconds / (end - start);
    const pace = showUsage ? billingPaceDisplay(billingCycle, weeklyWindows, fixture) : null;
    const monthlyTracks = `${timelineTrack(billingCycle, weeklyWindows, 'weekly', 'Weekly windows in the billing cycle', showUsage)}
      ${fixture.short ? timelineTrack(billingCycle, plottedShortWindows, 'short', '5-hour windows in the billing cycle', showUsage) : ''}`;
    const legend = `<div class="codex-timeline-key">
      ${showUsage ? '<small class="codex-key-weekly-span">Weekly window</small>' : ''}
      <small class="codex-key-weekly">${showUsage ? 'Weekly used' : 'Weekly windows'}</small>
      ${fixture.short ? `<small class="codex-key-short">${showUsage ? '5-hour used' : '5-hour windows'}</small>` : ''}
      <small class="codex-key-now" title="${resetDateFormat.format(previewTime)} UK time">${sampleMarker}</small>
      ${showUsage ? '<small>Height = % used</small>' : '<small class="codex-timeline-source">Sample dates</small>'}
    </div>`;
    const month = `<section class="codex-billing-timeline" id="codex-billing-cycle" aria-labelledby="codex-billing-title"${showUsage && !showBillingCycle ? ' hidden' : ''}>
      <header>
        <div class="codex-billing-heading">
          <h3 id="codex-billing-title">Monthly billing cycle</h3>
          ${showUsage ? infoButton('About monthly billing and pace', 'codex-billing-info') : ''}
        </div>
        <div class="codex-billing-trailing">
          <small>${cycleDateFormat.format(start)} – ${cycleDateFormat.format(end)}</small>
          ${showUsage ? `<span class="codex-billing-sep" aria-hidden="true">·</span>
          <div class="codex-billing-actions" role="group" aria-label="Monthly billing view">
            <button type="button" class="codex-billing-toggle codex-segments-toggle" aria-controls="codex-billing-segments" aria-pressed="${showBillingSegments && !showBillingCalendar}" aria-label="Segments" title="Segments">${billingIcon.segments}</button>
            <button type="button" class="codex-billing-toggle codex-segment-days-toggle" aria-controls="codex-billing-day-numbers codex-billing-calendar" aria-pressed="${showSegmentMonthNumbers}" aria-label="Days" title="Days">${billingIcon.days}</button>
            <button type="button" class="codex-billing-toggle codex-calendar-toggle" aria-controls="codex-billing-calendar" aria-pressed="${showBillingCalendar}" aria-label="Calendar" title="Calendar">${billingIcon.calendar}</button>
          </div>` : ''}
        </div>
      </header>
      ${showUsage ? infoDetails('codex-billing-info', legend + (pace?.note ?? '')) : ''}
      ${showUsage ? billingSegmentDayNumbers(billingCycle, dayWidth) : ''}
      <div class="codex-timeline-plot${showUsage ? ' codex-timeline-overlay codex-billing-linear' : ''}"${showUsage && showBillingCalendar ? ' hidden' : ''}>
        ${showUsage ? `<div id="codex-billing-segments" class="codex-timeline-layers${showBillingSegments ? ' is-segmented' : ''}" style="--billing-day-width: ${dayWidth}%">${monthlyTracks}</div>` : monthlyTracks}
        ${timelineMarker(billingCycle)}
      </div>
      ${showUsage ? billingCalendar(billingCycle, weeklyWindows, plottedShortWindows) : ''}
      ${pace?.row ?? ''}
      ${showUsage ? '' : legend}
    </section>`;
    return { weekStrip, month };
  }

  function plannerMessage(fixture) {
    const [weeklyUsed, weeklyMinutes] = fixture.week;
    const [shortUsed, shortMinutes] = fixture.short ?? [];
    if (fixture.stale) return 'Refresh Codex to see current allowance.';
    if (fixture.blocked) return 'Codex reports that included usage is blocked.';
    if (weeklyMinutes !== null && weeklyMinutes <= 0) return 'Refresh Codex to confirm the weekly reset.';
    if (weeklyUsed === 100) return 'The weekly limit is reached.';
    if (shortUsed === 100 && weeklyMinutes > 0 && shortMinutes >= weeklyMinutes) {
      return 'The 5h limit is reached. Its reset falls after the weekly reset.';
    }
    if (shortUsed === 100) return 'The 5h limit is reached.';
    return '';
  }

  function infoButton(label, target) {
    return `<button type="button" class="allowance-info" aria-label="${label}" aria-expanded="false" aria-controls="${target}"><span aria-hidden="true">i</span></button>`;
  }

  function infoDetails(target, content) {
    return `<div class="allowance-info-details" id="${target}" hidden>${content}</div>`;
  }

  function plannerCard(provider, title, icon, bars, { control = '', notice = '', refresh = false, notes = '', stacked = false } = {}) {
    const titleId = `allowance-${provider}-title`;
    const refreshing = refresh && panel.querySelector(`.compact-refresh [data-refresh="${provider}"]`)?.disabled;
    const refreshButton = refresh ? `<button type="button" class="refresh-all allowance-card-refresh${refreshing ? ' is-refreshing' : ''}"
      data-refresh-card="${provider}" aria-label="Refresh ${title}" title="Refresh ${title}"${refreshing ? ' aria-busy="true" aria-disabled="true"' : ''}>
      <span class="all-idle">${refreshSvg}</span>Refresh
    </button>` : '';
    return `<section class="allowance-planner" aria-labelledby="${titleId}">
      <header class="allowance-heading">
        <img class="allowance-provider-icon${provider === 'codex' ? ' codex-mark' : ''}" src="avatars/${icon}" alt="">
        <h2 id="${titleId}" tabindex="-1">${title}</h2>
        ${control}
      </header>
      ${notes}
      ${bars.length ? `<div class="allowance-bars${stacked ? ' allowance-bars-stacked' : ''}">${bars.join('')}</div>` : ''}
      ${notice ? `<p class="allowance-card-notice"><span>${notice}</span>${refreshButton}</p>` : ''}
    </section>`;
  }

  function showPlanner(fixture) {
    clearInterval(staleTimer);
    planner.hidden = !isPlannerVariant() || quotaView !== 'cards';
    if (planner.hidden) return;

    // The seeded Cursor cycle and Grok week match the matrix reset labels.
    const day = 1440;
    const cursorRemaining = 4 * day + 6 * 60;
    const grokRemaining = 3 * day + 20 * 60;
    const cursorDays = 31;
    const cursorBars = allowanceCursorRows.map(([, label, used, , , status]) =>
      `<div class="allowance-bar">${usageBar(label, used, status)}</div>`);
    cursorBars.push(`<div class="allowance-bar">${timingBar('Cursor billing cycle', cursorRemaining, cursorDays * day, cursorDays)}</div>`);
    const cursor = plannerCard('cursor', 'Cursor', 'cursor.png', cursorBars, { stacked: true });
    const grok = plannerCard('grok', 'Grok Bot', 'grok.png', [
      allowanceBar('Weekly', [SERIES.grok.at(-1)[1], grokRemaining], 7 * day, 7),
    ]);

    const hasBoth = fixture.short && !fixture.stale;
    const codexWindows = [['Weekly', fixture.week, weeklyWindowMinutes, 7]];
    if (fixture.short) codexWindows.unshift(['5-hour', fixture.short, shortWindowMinutes, 5]);
    const currentPreviewTime = () => previewTime + Math.max(0, Date.now() - sampleStartedAt);
    const localTime = fixture.stale ? currentPreviewTime() : null;
    const timelines = (variant === 'B3' || variant === 'B4') ? codexTimelines(fixture) : { weekStrip: '', month: '' };
    const codexBars = codexWindows.map(window =>
      allowanceBar(...window, localTime, window[0] === 'Weekly' ? timelines.weekStrip : ''));
    if (timelines.month) codexBars.push(timelines.month);
    const weekControl = timelines.weekStrip
      ? `<button type="button" class="codex-billing-toggle codex-week-toggle" aria-controls="codex-week-sessions" aria-expanded="${showWeekSessions}">5-hour in weekly</button>`
      : '';
    const billingControl = variant === 'B4' ? `<button type="button" class="codex-billing-toggle codex-month-toggle" aria-controls="codex-billing-cycle" aria-expanded="${showBillingCycle}">Monthly billing cycle</button>` : '';
    const headingToggles = (weekControl || billingControl)
      ? `<div class="codex-billing-actions codex-heading-toggles">${weekControl}${billingControl}</div>`
      : '';
    const codex = plannerCard('codex', 'Codex', 'codex.svg', codexBars, {
      stacked: true,
      control: (hasBoth ? infoButton('About Codex allowance', 'allowance-info-text') : '') + headingToggles,
      notice: plannerMessage(fixture),
      refresh: Boolean(fixture.refreshesTo),
      notes: hasBoth ? infoDetails('allowance-info-text', '<p>Included usage counts toward both limits.</p>') : '',
    });
    planner.innerHTML = cursor + grok + codex;
    if (fixture.stale) {
      const timingSlots = planner.querySelectorAll('.allowance-live-timing');
      staleTimer = setInterval(() => {
        const now = currentPreviewTime();
        codexWindows.forEach(([label, [used, minutes], duration, segments], index) => {
          timingSlots[index].innerHTML = timingBar(label, minutes, duration, segments, used, now);
        });
      }, 1000);
    }
  }

  function updateBillingView() {
    const segmentsActive = showBillingSegments && !showBillingCalendar;
    const calendar = planner.querySelector('#codex-billing-calendar');
    calendar.hidden = !showBillingCalendar;
    calendar.classList.toggle('show-day-numbers', showSegmentMonthNumbers);
    planner.querySelector('.codex-billing-linear').hidden = showBillingCalendar;
    planner.querySelector('#codex-billing-segments').classList.toggle('is-segmented', showBillingSegments);
    planner.querySelector('.codex-segments-toggle').setAttribute('aria-pressed', String(segmentsActive));
    planner.querySelector('.codex-calendar-toggle').setAttribute('aria-pressed', String(showBillingCalendar));
    const daysToggle = planner.querySelector('.codex-segment-days-toggle');
    const dayNumbers = planner.querySelector('.codex-billing-day-numbers');
    if (daysToggle) daysToggle.setAttribute('aria-pressed', String(showSegmentMonthNumbers));
    if (dayNumbers) dayNumbers.hidden = showBillingCalendar || !showSegmentMonthNumbers;
  }

  planner.addEventListener('click', event => {
    const weekToggle = event.target.closest('.codex-week-toggle');
    if (weekToggle) {
      showWeekSessions = !showWeekSessions;
      planner.querySelector('#codex-week-sessions').hidden = !showWeekSessions;
      weekToggle.setAttribute('aria-expanded', String(showWeekSessions));
      syncPreviewURL();
      return;
    }
    const monthToggle = event.target.closest('.codex-month-toggle');
    if (monthToggle) {
      showBillingCycle = !showBillingCycle;
      if (showBillingCycle) {
        showBillingCalendar = false;
        showBillingSegments = false;
        updateBillingView();
      }
      planner.querySelector('#codex-billing-cycle').hidden = !showBillingCycle;
      monthToggle.setAttribute('aria-expanded', String(showBillingCycle));
      syncPreviewURL();
      return;
    }
    const segmentDaysToggle = event.target.closest('.codex-segment-days-toggle');
    if (segmentDaysToggle) {
      showSegmentMonthNumbers = !showSegmentMonthNumbers;
      updateBillingView();
      syncPreviewURL();
      return;
    }
    const billingToggle = event.target.closest('.codex-segments-toggle, .codex-calendar-toggle');
    if (billingToggle) {
      if (billingToggle.matches('.codex-calendar-toggle')) {
        showBillingCalendar = !showBillingCalendar;
      } else {
        showBillingSegments = showBillingCalendar || !showBillingSegments;
        showBillingCalendar = false;
      }
      updateBillingView();
      syncPreviewURL();
      return;
    }
    const button = event.target.closest('.allowance-info');
    if (!button) return;
    const info = document.getElementById(button.getAttribute('aria-controls'));
    info.hidden = !info.hidden;
    button.setAttribute('aria-expanded', String(!info.hidden));
  });

  panel.addEventListener('quota-preview-refresh', ({ detail: { providers, busy } }) => {
    if (!providers.includes('codex')) return;
    const button = planner.querySelector('[data-refresh-card="codex"]');
    if (busy) {
      refreshStartedAt = planner.hidden ? undefined : sampleStartedAt;
      button?.setAttribute('aria-busy', 'true');
      button?.setAttribute('aria-disabled', 'true');
      button?.classList.add('is-refreshing');
      return;
    }
    button?.removeAttribute('aria-busy');
    button?.removeAttribute('aria-disabled');
    button?.classList.remove('is-refreshing');
    const nextSample = fixtures[sample].refreshesTo;
    if (!nextSample || refreshStartedAt !== sampleStartedAt) return;
    const restoreFocus = button && document.activeElement === button;
    selectSample(nextSample);
    if (restoreFocus) planner.querySelector('#allowance-codex-title')?.focus({ preventScroll: true });
  });

  function historyRow(label, event, used, lastSeen) {
    return `<li><div><strong>${label}</strong><span>${event}</span></div>
      <p><strong>${100 - used}% left at last reading</strong><small>${lastSeen}</small></p></li>`;
  }

  function showHistory(fixture) {
    const isHistory = variant === 'C';
    advanced.disabled = !isHistory;
    advanced.setAttribute('aria-expanded', String(isHistory));
    history.hidden = !isHistory;
    const empty = sample === 'idle' || sample === 'missing';
    const weekly = fixture.interrupted
      ? historyRow('Weekly', 'Reset schedule changed', 52, '22 Nov, 12:28 · final usage unknown')
      : historyRow('Weekly', 'Reset observed · 18 Nov', 63, '18 Nov, 12:37 · 9m before scheduled reset');
    const short = historyRow('5-hour', 'Reset observed · 22 Nov', 44, '22 Nov, 17:03 · 7m before scheduled reset');
    history.innerHTML = `<h2>Codex window history</h2>
      ${empty ? '<p>No completed windows observed yet.</p>' : `<ol>${fixture.short && !fixture.interrupted ? short : ''}${weekly}</ol>`}`;
  }

  function renderChart(fixture) {
    for (const [key, window, length] of [['codex5', fixture.short, 300], ['codex7', fixture.week, 10080]]) {
      const point = elapsed(window, length);
      SERIES[key] = !window || point === null || fixture.stale ? [] :
        [[point * 0.3, window[0] * 0.25], [point * 0.6, window[0] * 0.6], [point, window[0]]];
    }
    paintCharts();
    applyChartVisibility(chart);
    applySeriesFilter();
  }

  function updateChartToggle() {
    chart.hidden = isPlannerVariant() && !showChart;
    chartToggle.setAttribute('aria-pressed', String(!chart.hidden));
    chartToggle.title = chart.hidden ? 'Show pace chart' : 'Hide pace chart';
  }

  function render() {
    const fixture = fixtures[sample];
    baselineState.value = fixture.stale ? 'stale' : 'normal';
    document.querySelector('#blocked-state').checked = Boolean(fixture.blocked);
    baselineState.dispatchEvent(new Event('change'));
    [...grid.children].slice(30).forEach(cell => cell.remove());
    if (fixture.short) grid.insertAdjacentHTML('beforeend', meterCells('codex5', fixture.short, 300, fixture));
    grid.insertAdjacentHTML('beforeend', meterCells('codex7', fixture.week, 10080, fixture));
    renderChart(fixture);
    const hintVisible = showHint(fixture);
    showPlanner(fixture);
    grid.hidden = !planner.hidden;
    headerControls.hidden = !isPlannerVariant();
    for (const button of layoutButtons) {
      button.setAttribute('aria-pressed', String(button.dataset.quotaView === quotaView));
    }
    updateChartToggle();
    viewSwitch.hidden = !isPlannerVariant() || !showViewSwitch;
    viewSwitch.textContent = quotaView === 'cards' ? 'Show List View' : 'Show Card View';
    quotaViewSetting.value = quotaView;
    switchSetting.checked = showViewSwitch;
    corridorBordersSetting.checked = showCorridorBorderLines;
    currentElapsedSetting.checked = showCurrentElapsedMark;
    showHistory(fixture);
    updateLayoutSizes();

    syncPreviewURL();
    nav.querySelector('output').textContent = variant === 'baseline' ? 'Reference' : `${variant} · ${views[variant][0]}`;
    let description = fixture.label;
    if (variant === 'A' && !hintVisible) description += ' · The reset hint is hidden.';
    summary.querySelector('.allowance-scenario').textContent = description;
  }

  function syncPreviewURL() {
    const url = new URL(location.href);
    url.searchParams.set('variant', variant);
    url.searchParams.set('sample', sample);
    url.searchParams.set('theme', appearance.value);
    url.searchParams.set('view', quotaView);
    url.searchParams.set('view-switch', showViewSwitch ? '1' : '0');
    if (showChart) url.searchParams.delete('chart');
    else url.searchParams.set('chart', '0');
    if (showLayoutSizes) url.searchParams.set('sizes', '1');
    else url.searchParams.delete('sizes');
    if (showBillingSegments) url.searchParams.set('segments', '1');
    else url.searchParams.delete('segments');
    if (showSegmentMonthNumbers) url.searchParams.set('segment-days', '1');
    else url.searchParams.delete('segment-days');
    if (showBillingCalendar) url.searchParams.set('billing-view', 'calendar');
    else url.searchParams.delete('billing-view');
    if (showBillingCycle) url.searchParams.delete('billing-cycle');
    else url.searchParams.set('billing-cycle', '0');
    if (showWeekSessions) url.searchParams.delete('week-sessions');
    else url.searchParams.set('week-sessions', '0');
    if (showCorridorBorderLines) url.searchParams.set('corridor-borders', '1');
    else url.searchParams.delete('corridor-borders');
    if (showCurrentElapsedMark) url.searchParams.set('current-elapsed', '1');
    else url.searchParams.delete('current-elapsed');
    window.history.replaceState(null, '', url);
    for (const link of summary.querySelectorAll('a[data-design]')) {
      const target = new URL(url);
      target.searchParams.set('variant', link.dataset.design);
      link.href = target;
      if (link.dataset.design === variant) link.setAttribute('aria-current', 'page');
      else link.removeAttribute('aria-current');
    }
  }

  function cycle(offset) {
    const index = variantIDs.indexOf(variant);
    variant = variantIDs[(index + offset + variantIDs.length) % variantIDs.length];
    render();
  }

  const [previous, next] = nav.querySelectorAll('button');
  previous.addEventListener('click', () => cycle(-1));
  next.addEventListener('click', () => cycle(1));
  summary.addEventListener('click', event => {
    const link = event.target.closest('a[data-design]');
    if (!link || event.metaKey || event.ctrlKey || event.shiftKey || event.altKey) return;
    event.preventDefault();
    variant = link.dataset.design;
    render();
  });
  document.addEventListener('keydown', event => {
    if (event.key !== 'ArrowLeft' && event.key !== 'ArrowRight') return;
    event.stopImmediatePropagation();
    if (event.target.closest('input, select, textarea, [contenteditable]')) return;
    event.preventDefault();
    cycle(event.key === 'ArrowLeft' ? -1 : 1);
  }, true);
  function selectSample(nextSample) {
    sample = nextSample;
    sampleSelect.value = sample;
    sampleStartedAt = Date.now();
    render();
  }
  sampleSelect.addEventListener('change', () => selectSample(sampleSelect.value));
  advanced.addEventListener('click', () => {
    history.hidden = !history.hidden;
    advanced.setAttribute('aria-expanded', String(!history.hidden));
  });
  appearance.value = allowanceParams.get('theme') === 'dark' ? 'dark' : 'light';
  appearance.dispatchEvent(new Event('change'));
  appearance.addEventListener('change', render);
  render();
})();
