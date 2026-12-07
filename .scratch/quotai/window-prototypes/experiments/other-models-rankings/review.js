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
  const initial = states.has(url.searchParams.get('state')) ? url.searchParams.get('state') : 'cards';
  const persistedSystem = matchMedia('(prefers-color-scheme: dark)').matches ? 'dark' : 'light';

  document.querySelector('h1').textContent = 'Other Models Rankings';
  document.querySelector('.proto-banner').textContent = 'Experiment · Cards + Rankings';
  document.querySelector('.question').textContent = 'Cursor card Rankings toggles a CursorBench cost×score scatter (top 50). HTML only.';
  document.querySelector('.stage-wrap').after(document.querySelector('.proto-note'));
  const catalog = document.createElement('a');
  catalog.href = '../../index.html';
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
  layout.innerHTML = '<button type="button" data-view="list" aria-label="Show List View" title="Show List View"><span class="native-icon" data-symbol="list.bullet" aria-hidden="true"></span></button><button type="button" data-view="cards" aria-label="Show Card View" title="Show Card View"><span class="native-icon" data-symbol="cards-layout" aria-hidden="true"></span></button><button type="button" data-view="chart" aria-label="Show Live pace chart" title="Show Live pace chart"><span class="native-icon" data-symbol="chart.xyaxis.line" aria-hidden="true"></span></button><a href="../../review/0.26.3/quotas/index.html?state=history" aria-label="Quota history" title="Quota history"><span class="native-icon" data-symbol="clock.arrow.circlepath" aria-hidden="true"></span></a>';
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
  const modelButtonControl = document.createElement('label');
  modelButtonControl.innerHTML = 'Model buttons <select aria-label="Model buttons"><option value="icons">Icons only</option><option value="labels">Icons + labels</option></select>';
  document.querySelector('.proto-controls').append(modelButtonControl);
  const modelButtonStyle = modelButtonControl.querySelector('select');
  modelButtonStyle.value = url.searchParams.get('modelButtons') === 'labels' ? 'labels' : 'icons';
  modelButtonStyle.addEventListener('change', () => {
    if (modelButtonStyle.value === 'labels') url.searchParams.set('modelButtons', 'labels');
    else url.searchParams.delete('modelButtons');
    paintCards();
    remember(document.documentElement.dataset.prototypeState);
  });
  const rankingIconControl = document.createElement('label');
  rankingIconControl.innerHTML = 'Rankings icon <select aria-label="Rankings icon"><option value="chart">Chart and star</option><option value="trophy">Trophy</option><option value="medal">Medal</option></select>';
  document.querySelector('.proto-controls').append(rankingIconControl);
  const rankingIconStyle = rankingIconControl.querySelector('select');
  const requestedRankingIcon = url.searchParams.get('rankingIcon');
  rankingIconStyle.value = ['trophy', 'medal'].includes(requestedRankingIcon) ? requestedRankingIcon : 'chart';
  rankingIconStyle.addEventListener('change', () => {
    if (rankingIconStyle.value === 'chart') url.searchParams.delete('rankingIcon');
    else url.searchParams.set('rankingIcon', rankingIconStyle.value);
    paintCards();
    remember(document.documentElement.dataset.prototypeState);
  });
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
  let showRankings = url.searchParams.get('rankings') === '1';
  let showFavourites = url.searchParams.get('favourites') === '1';
  let rankingsFocusName = null;
  let rankingsOtherOnly = url.searchParams.get('otherOnly') === '1';
  // Per-vendor state (legend pill): show = dots only (default), connect = dots + model lines, off = faded dots, no line.
  // URL keeps both lists, e.g. connect=claude,gpt&off=meta.
  const rankingsConnectedFamilies = new Set((url.searchParams.get('connect') || '').split(',').filter(Boolean));
  const rankingsOffFamilies = new Set((url.searchParams.get('off') || '').split(',').filter(Boolean));
  function rankingsFamilyState(family) {
    if (rankingsConnectedFamilies.has(family)) return 'connect';
    return rankingsOffFamilies.has(family) ? 'off' : 'show';
  }
  function cycleRankingsFamily(family) {
    const next = { show: 'connect', connect: 'off', off: 'show' }[rankingsFamilyState(family)];
    rankingsConnectedFamilies.delete(family);
    rankingsOffFamilies.delete(family);
    if (next === 'connect') rankingsConnectedFamilies.add(family);
    else if (next === 'off') rankingsOffFamilies.add(family);
  }
  const RANK_COST_FULL = 10;
  const RANK_MAX_ZOOM = 10;
  const RANK_MIN_SPAN = RANK_COST_FULL / RANK_MAX_ZOOM;
  let rankingsXLo = 0;
  let rankingsXHi = RANK_COST_FULL;
  const rankingsFixture = window.__CURSORBENCH__ || null;
  // Full list (top 80) drives best overall, favourites and detail lookups (app: fullFixture).
  const rankingsFullModels = rankingsFixture && Array.isArray(rankingsFixture.models) ? rankingsFixture.models : [];
  // Plot list mirrors the app's filtered fixture: top 50 by score with cost <= max cost.
  const rankingsBaseModels = rankingsFullModels.filter(model => model.costPerTask <= RANK_COST_FULL).slice(0, 50);
  let rankingsGeom = null;
  let rankingsBrush = null;
  // Favourites: one shared expanded/editing state, reset when switching Cursor card modes (app recreates the view).
  let favExpandedName = null;
  let favEditing = false;
  let rankingsBestHidden = false;
  let rankingsFavsHidden = false;
  let favBestHidden = false;
  let favNoteEditName = null;
  const FAV_STORAGE_KEY = 'quotai-proto-cursorbench-favourites';
  const FAV_SEED = ['GPT-6.2 Astra Low', 'GPT-6.1 Sol High', 'GPT-6.2 Sol Max'];
  const FAV_NOTE_MAX = 32;

  const billingIcon = {
    segments: '<svg viewBox="0 0 16 16" fill="none" stroke="currentColor" stroke-width="1.2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M1.5 3.5h2.6a1.8 1.8 0 0 1 1.8 1.8v5.4a1.8 1.8 0 0 1-1.8 1.8H1.5"/><path d="M14.5 3.5h-2.6a1.8 1.8 0 0 0-1.8 1.8v5.4a1.8 1.8 0 0 0 1.8 1.8H14.5"/></svg>',
    days: '<svg viewBox="0 0 16 16" fill="none" stroke="currentColor" stroke-width="1.2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><rect x="1.5" y="1.5" width="13" height="13" rx="2.5"/><text x="8" y="11.8" text-anchor="middle" font-size="8.5" font-weight="650" font-family="-apple-system, BlinkMacSystemFont, system-ui, sans-serif" fill="currentColor" stroke="none">31</text></svg>',
    calendar: '<svg viewBox="0 0 16 16" fill="none" stroke="currentColor" stroke-width="1.2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><rect x="1.5" y="1.9" width="13" height="11.8" rx="1.8"/><path d="M1.5 5.4h13M5.05 1.1v2.2M10.95 1.1v2.2"/><circle cx="4.76" cy="8.38" r="0.82" fill="currentColor" stroke="none"/><circle cx="8" cy="8.38" r="0.82" fill="currentColor" stroke="none"/><circle cx="11.24" cy="8.38" r="0.82" fill="currentColor" stroke="none"/><circle cx="4.76" cy="11.15" r="0.82" fill="currentColor" stroke="none"/><circle cx="8" cy="11.15" r="0.82" fill="currentColor" stroke="none"/><circle cx="11.24" cy="11.15" r="0.82" fill="currentColor" stroke="none"/></svg>',
  };

  // Connect icon: zig-zag through four points. The line is always in the DOM; CSS shows it only in the connect state.
  function connectIcon() {
    const line = '<path class="connect-line" d="M2.5 12L6 7.5l3.5 2.5L13.5 4"/>';
    return '<svg viewBox="0 0 16 16" fill="none" stroke="currentColor" stroke-width="1.2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">' + line
      + '<circle cx="2.5" cy="12" r="1.8" fill="currentColor" stroke="none"/><circle cx="6" cy="7.5" r="1.8" fill="currentColor" stroke="none"/><circle cx="9.5" cy="10" r="1.8" fill="currentColor" stroke="none"/><circle cx="13.5" cy="4" r="1.8" fill="currentColor" stroke="none"/></svg>';
  }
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
  function cursorTrailing() {
    const labels = modelButtonStyle.value === 'labels';
    const star = '<svg viewBox="0 0 16 16" fill="currentColor" aria-hidden="true"><path d="M8 1.5 l2.0 4.5 l4.8 0.3 l-3.6 3.1 l1.1 4.7 l-4.3 -2.6 l-4.3 2.6 l1.1 -4.7 l-3.6 -3.1 l4.8 -0.3 z" /></svg>';
    const rankingPaths = {
      chart: '<path d="M2.5 1.5v12h12" /><path d="M2.5 13.5v-3h4v3 M6.5 13.5v-7h4v7 M10.5 13.5v-5h4v5" /><path d="M8.5 1.0 l0.6 1.6 l1.8 0 l-1.4 1.0 l0.6 1.8 l-1.6 -1.0 l-1.6 1.0 l0.6 -1.8 l-1.4 -1.0 l1.8 0 z" fill="currentColor" stroke="none" />',
      trophy: '<path d="M4.5 2.5h7v3.4a3.5 3.5 0 0 1-7 0zM4.5 3.6H2.4v.9a2.8 2.8 0 0 0 2.5 2.8M11.5 3.6h2.1v.9a2.8 2.8 0 0 1-2.5 2.8M8 9.5v2.7M5.2 13.5h5.6M6.1 12.2h3.8" />',
      medal: '<path d="M3.7 2h3l1.3 3.5L5.5 7M12.3 2h-3L8 5.5 10.5 7" /><circle cx="8" cy="10" r="3.5" /><path d="M8 7.7l.5 1.4 1.5.1-1.2.9.4 1.4-1.2-.8-1.2.8.4-1.4-1.2-.9 1.5-.1z" fill="currentColor" stroke="none" />'
    };
    const ranking = '<svg viewBox="0 0 16 16" fill="none" stroke="currentColor" stroke-width="1.0" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">' + rankingPaths[rankingIconStyle.value] + '</svg>';
    return '<span class="models-label">Models:</span>'
      + '<button type="button" class="card-subtle model-button' + (labels ? ' with-label' : '') + '" data-cursor-favourites aria-pressed="' + showFavourites + '" aria-label="Favourites" title="Favourites">' + star + (labels ? 'Favourites' : '') + '</button>'
      + '<button type="button" class="card-subtle model-button' + (labels ? ' with-label' : '') + '" data-cursor-rankings aria-pressed="' + showRankings + '" aria-label="Other Models Rankings" title="Other Models Rankings">' + ranking + (labels ? 'Rankings' : '') + '</button>';
  }
  function formatMoney(value) {
    return '$' + (Math.round(value * 100) / 100).toFixed(2);
  }
  function formatCount(value) {
    return Math.round(value).toLocaleString('en-US');
  }
  // QuotAI billing lab (Other only filter): Composer + Grok only.
  function modelLab(name) {
    const n = String(name || '').toLowerCase();
    if (n.startsWith('grok')) return 'grok';
    if (n.startsWith('composer')) return 'cursor';
    return 'other';
  }
  // Vendor family for point color + legend.
  function modelFamily(name) {
    const n = String(name || '').toLowerCase();
    if (n.startsWith('grok')) return 'grok';
    if (/^(opus|sonnet|haiku|fable)\b/.test(n)) return 'claude'; // Fable is Anthropic
    if (n.startsWith('gemini')) return 'gemini';
    if (/^(gpt|o[1-9])\b/.test(n) || n.startsWith('gpt-')) return 'gpt';
    if (/^muse\b/.test(n)) return 'meta'; // Muse Spark is Meta Superintelligence Labs
    if (isNonUS(n)) return 'nonus';
    return 'other';
  }
  // Non-US lab name stems, matched against the leading letters of each name token (same rule as the app).
  const NON_US_STEMS = new Set([
    'deepseek', 'qwen', 'glm', 'chatglm', 'kimi', 'moonshot', 'minimax', 'baichuan', 'internlm',
    'yi', 'step', 'stepfun', 'ernie', 'hunyuan', 'doubao',
    'mistral', 'mixtral', 'codestral', 'magistral', 'devstral', 'cohere', 'jamba', 'falcon', 'exaone',
    'hyperclova', 'sarvam',
  ]);
  function isNonUS(n) {
    return n.split(/[^a-z0-9]+/).some(token => {
      const stem = token.match(/^[a-z]+/);
      return stem !== null && NON_US_STEMS.has(stem[0]);
    });
  }
  // Model line = name without its trailing effort level (Haiku 5.5 High / Medium / Low → Haiku 5.5).
  const EFFORT_ORDER = { none: 0, minimal: 1, low: 2, medium: 3, high: 4, 'extra high': 5, max: 6 };
  function modelLine(name) {
    const match = String(name || '').match(/^(.*?)\s+(extra high|none|minimal|low|medium|high|max)$/i);
    if (!match) return null;
    return { line: match[1], effort: EFFORT_ORDER[match[2].toLowerCase()] };
  }
  const RANK_FAMILY_ORDER = ['claude', 'gemini', 'gpt', 'grok', 'meta', 'nonus', 'other'];
  const RANK_FAMILY_LABEL = {
    claude: 'Claude',
    gemini: 'Gemini',
    gpt: 'GPT',
    grok: 'Grok',
    meta: 'Meta',
    nonus: 'Non-US',
    other: 'Other',
  };
  function rankZoomFactor(lo, hi) {
    return RANK_COST_FULL / Math.max(hi - lo, 1e-9);
  }
  function rankIsZoomed(lo, hi) {
    return lo > 0.05 || hi < RANK_COST_FULL - 0.05;
  }
  function rankClampDomain(lo, hi) {
    let x0 = lo;
    let x1 = hi;
    if (x1 < x0) { const t = x0; x0 = x1; x1 = t; }
    let span = x1 - x0;
    if (span < RANK_MIN_SPAN) {
      const mid = (x0 + x1) / 2;
      x0 = mid - RANK_MIN_SPAN / 2;
      x1 = mid + RANK_MIN_SPAN / 2;
      span = RANK_MIN_SPAN;
    }
    if (x0 < 0) { x1 -= x0; x0 = 0; }
    if (x1 > RANK_COST_FULL) { x0 -= x1 - RANK_COST_FULL; x1 = RANK_COST_FULL; }
    x0 = Math.max(0, x0);
    x1 = Math.min(RANK_COST_FULL, x1);
    if (x1 - x0 < RANK_MIN_SPAN) {
      return x0 <= 0 ? [0, RANK_MIN_SPAN] : [RANK_COST_FULL - RANK_MIN_SPAN, RANK_COST_FULL];
    }
    return [x0, x1];
  }
  function rankXTicks(lo, hi) {
    if (!rankIsZoomed(lo, hi)) return [0, 2.5, 5, 7.5, 10];
    const span = hi - lo;
    const step = span <= 1.25 ? 0.25 : span <= 2.5 ? 0.5 : span <= 5 ? 1 : 2.5;
    const start = Math.ceil(lo / step - 1e-9) * step;
    const ticks = [];
    for (let t = start; t <= hi + 1e-9; t += step) ticks.push(Math.round(t * 1000) / 1000);
    return ticks;
  }
  function rankYTicks(lo, hi) {
    const span = hi - lo;
    const step = span <= 8 ? 2 : span <= 16 ? 5 : 10;
    const start = Math.ceil(lo / step - 1e-9) * step;
    const ticks = [];
    for (let t = start; t <= hi + 1e-9; t += step) ticks.push(Math.round(t * 10) / 10);
    return ticks.length ? ticks : [lo, hi];
  }
  function loadFavourites() {
    try {
      const raw = JSON.parse(localStorage.getItem(FAV_STORAGE_KEY) || 'null');
      if (Array.isArray(raw)) return raw.filter(entry => entry && typeof entry.model === 'string');
    } catch (_) {}
    return FAV_SEED.map(model => ({ model, note: '' }));
  }
  let favourites = loadFavourites();
  function saveFavourites() {
    try { localStorage.setItem(FAV_STORAGE_KEY, JSON.stringify(favourites)); } catch (_) {}
  }
  function isFavourite(name) { return favourites.some(entry => entry.model === name); }
  function toggleFavourite(name) {
    favourites = isFavourite(name)
      ? favourites.filter(entry => entry.model !== name)
      : favourites.concat([{ model: name, note: '' }]);
    saveFavourites();
  }
  function removeFavourite(name) {
    favourites = favourites.filter(entry => entry.model !== name);
    saveFavourites();
  }
  function setFavouriteNote(name, note) {
    favourites = favourites.map(entry => entry.model === name
      ? { model: name, note: String(note).trim().slice(0, FAV_NOTE_MAX) }
      : entry);
    saveFavourites();
  }
  function fullModelByName(name) {
    return rankingsFullModels.find(model => model.model === name) || null;
  }
  // Favourites resolve against the full list (app: favourites use fullFixture), sorted best → worst.
  function favouriteRows() {
    return favourites
      .map(entry => ({ model: fullModelByName(entry.model), note: entry.note }))
      .filter(item => item.model)
      .sort((a, b) => b.model.score - a.model.score || a.model.model.localeCompare(b.model.model));
  }
  function rankColorVar(family) {
    return 'var(--rank-' + family + ')';
  }
  // Five-point star centred on 0,0; used for favourite markers on the plot and star toggles.
  function starPathD(radius) {
    const points = [];
    for (let i = 0; i < 10; i++) {
      const r = (i % 2 ? 0.4 : 1) * radius;
      const angle = (-90 + i * 36) * Math.PI / 180;
      points.push((r * Math.cos(angle)).toFixed(2) + ' ' + (r * Math.sin(angle)).toFixed(2));
    }
    return 'M' + points.join('L') + 'Z';
  }
  function starSVG(filled, family) {
    return '<svg class="fav-star-icon" viewBox="-8 -8 16 16" width="14" height="14" aria-hidden="true" style="color:' + (filled ? rankColorVar(family) : 'var(--secondary)') + '"><path d="' + starPathD(7) + '" fill="' + (filled ? 'currentColor' : 'none') + '" stroke="currentColor" stroke-width="1.2" stroke-linejoin="round"/></svg>';
  }
  // Shared stats line (app: tokens / steps; fallback "No extra stats").
  function statsHTML(model) {
    const parts = [];
    if (model.tokensPerTask != null) parts.push('<span>' + formatCount(model.tokensPerTask) + ' tokens</span>');
    if (model.stepsPerTask != null) parts.push('<span>' + formatCount(model.stepsPerTask) + ' steps</span>');
    if (!parts.length) parts.push('<span>No extra stats</span>');
    return parts.join('');
  }
  // Detail sub-card (app: CursorBenchRankingsView.detailStrip): star toggle, name, family, score, price; line 2 stats.
  function rankingsDetailHTML(model) {
    if (!model) return '<span class="dim">Hover or click a model · drag on plot to zoom X</span>';
    const family = modelFamily(model.model);
    const fav = isFavourite(model.model);
    const label = fav ? 'Remove from favourites' : 'Add to favourites';
    return '<div class="best-line">'
      + '<button type="button" class="fav-star-button" data-fav-toggle="' + model.model + '" aria-pressed="' + fav + '" aria-label="' + label + '" title="' + label + '">' + starSVG(fav, family) + '</button>'
      + '<span class="best-name">' + model.model + '</span>'
      + '<span class="rank-lab-pill family-' + family + '">' + RANK_FAMILY_LABEL[family] + '</span>'
      + '<span class="best-badges"><span class="best-badge">' + model.score.toFixed(1) + '%</span><span class="best-badge">' + formatMoney(model.costPerTask) + '</span></span>'
      + '</div>'
      + '<div class="best-line best-stats">' + statsHTML(model) + '</div>';
  }
  // Connect lines: visible points of one model line, joined in effort order (lowest → highest), behind the dots.
  // Only vendors switched on in the legend get lines.
  function rankingLines(plotted, xAt, yAt) {
    const groups = new Map();
    plotted.forEach(item => {
      const parsed = modelLine(item.model.model);
      if (!parsed || !rankingsConnectedFamilies.has(item.family)) return;
      if (!groups.has(parsed.line)) groups.set(parsed.line, []);
      groups.get(parsed.line).push({ item, effort: parsed.effort });
    });
    return [...groups.values()]
      .filter(group => group.length > 1)
      .map(group => {
        group.sort((a, b) => a.effort - b.effort);
        const path = group.map(({ item }) => xAt(item.model.costPerTask).toFixed(1) + ',' + yAt(item.model.score).toFixed(1)).join(' ');
        return '<polyline class="rank-line family-' + group[0].item.family + '" points="' + path + '"></polyline>';
      })
      .join('');
  }
  function rankingsBody() {
    const models = rankingsBaseModels;
    if (!models.length) {
      return '<div class="card-rankings" data-prototype-part="Other Models Rankings"><p class="card-rankings-empty">CursorBench fixture missing. Run <code>Scripts/fetch-cursorbench.py</code>.</p></div>';
    }
    const asOf = rankingsFixture.asOf || '—';
    [rankingsXLo, rankingsXHi] = rankClampDomain(rankingsXLo, rankingsXHi);
    const plotted = models
      .map((model, index) => ({
        model,
        index,
        lab: modelLab(model.model),
        family: modelFamily(model.model),
      }))
      .filter(({ model, lab, family }) => model.costPerTask <= RANK_COST_FULL
        && model.costPerTask >= rankingsXLo && model.costPerTask <= rankingsXHi
        && (!rankingsOtherOnly || lab === 'other'));
    const scores = plotted.map(({ model }) => model.score);
    const minScore = scores.length ? Math.min(...scores) : 40;
    const maxScore = scores.length ? Math.max(...scores) : 70;
    const padScore = (maxScore - minScore) * 0.08 || 2;
    const x0 = rankingsXLo;
    const x1 = rankingsXHi;
    const y0 = minScore - padScore;
    const y1 = maxScore + padScore;
    // Match Live pace chart (PaceHistoryChart): plotW 440, plotH = plotW/2, padB 22.
    const plotW = 440;
    const plotH = 220;
    const padL = 0;
    const padR = 0;
    const padT = 0;
    const padB = 22;
    const W = padL + plotW + padR;
    const H = padT + plotH + padB;
    const xAt = cost => padL + ((cost - x0) / Math.max(x1 - x0, 1e-9)) * plotW;
    const yAt = score => padT + (1 - (score - y0) / Math.max(y1 - y0, 1e-9)) * plotH;
    rankingsGeom = { padL, padT, plotW, plotH, x0, x1, y0, y1, W, H };
    // Focus is keyed by model name: favourites outside the plot still drive the detail card (app: detailModel).
    const focusedPlotted = plotted.find(({ model }) => model.model === rankingsFocusName);
    const focus = focusedPlotted ? focusedPlotted.index : -1;
    const favNames = new Set(favourites.map(entry => entry.model));
    const lines = rankingsConnectedFamilies.size ? rankingLines(plotted, xAt, yAt) : '';
    const points = plotted.map(({ model, index, family }) => {
      const cx = xAt(model.costPerTask).toFixed(1);
      const cy = yAt(model.score).toFixed(1);
      const active = (index === focus ? ' is-active' : '') + (rankingsOffFamilies.has(family) ? ' is-off' : '');
      const label = 'aria-label="' + model.model + ', ' + RANK_FAMILY_LABEL[family] + ', score ' + model.score + '%, cost ' + formatMoney(model.costPerTask) + '"';
      if (favNames.has(model.model)) {
        // Favourites plot as family-coloured stars (app: star.fill PointMark).
        const radius = index === focus ? 4.2 : 3.2;
        return '<path class="rank-point rank-fav family-' + family + active + '" data-rank-index="' + index + '" data-family="' + family + '" d="' + starPathD(radius) + '" transform="translate(' + cx + ' ' + cy + ')" tabindex="0" role="button" ' + label + '></path>';
      }
      return '<circle class="rank-point family-' + family + active + '" data-rank-index="' + index + '" data-family="' + family + '" cx="' + cx + '" cy="' + cy + '" r="' + (index === focus ? 3.4 : 2.4) + '" tabindex="0" role="button" ' + label + '></circle>';
    }).join('');
    const xTickVals = rankXTicks(x0, x1);
    const yTickVals = rankYTicks(y0, y1);
    const grid = yTickVals.map(value => {
      const y = yAt(value);
      return '<line class="grid" x1="' + padL + '" y1="' + y.toFixed(1) + '" x2="' + (padL + plotW) + '" y2="' + y.toFixed(1) + '"></line>';
    }).join('') + xTickVals.map(value => {
      const x = xAt(value);
      return '<line class="grid" x1="' + x.toFixed(1) + '" y1="' + padT + '" x2="' + x.toFixed(1) + '" y2="' + (padT + plotH) + '"></line>';
    }).join('');
    // Live inside-axes: mid ticks carry series titles; edge ticks nudge in from spines.
    const xMid = xTickVals[Math.floor(xTickVals.length / 2)];
    const yMid = yTickVals[Math.floor(yTickVals.length / 2)];
    const xTickY = padT + plotH + 12;
    const xTicks = xTickVals.map((value, index) => {
      if (value === xMid) {
        return '<text class="tick" x="' + xAt(value).toFixed(1) + '" y="' + xTickY + '" text-anchor="middle">Cost / task</text>';
      }
      let x = xAt(value);
      let anchor = 'middle';
      if (index === 0) { x += 3; anchor = 'start'; }
      else if (index === xTickVals.length - 1) { x -= 3; anchor = 'end'; }
      return '<text class="tick" x="' + x.toFixed(1) + '" y="' + xTickY + '" text-anchor="' + anchor + '">' + formatMoney(value) + '</text>';
    }).join('');
    const yTicks = yTickVals.map((value, index) => {
      const y = yAt(value);
      if (value === yMid) {
        const lx = padL + 10;
        return '<text class="tick inset" x="' + lx + '" y="' + y.toFixed(1) + '" text-anchor="middle" transform="rotate(90 ' + lx + ' ' + y.toFixed(1) + ')">Score</text>';
      }
      let ty = y + 3;
      if (index === 0) ty -= 6;
      else if (index === yTickVals.length - 1) ty += 6;
      return '<text class="tick inset" x="' + (padL + 4) + '" y="' + ty.toFixed(1) + '">' + value.toFixed(0) + '%</text>';
    }).join('');
    const zoomed = rankIsZoomed(x0, x1);
    const zoomBadge = zoomed
      ? '<button type="button" class="rank-zoom-badge" data-rank-zoom-reset aria-label="Reset zoom" title="Reset zoom to full cost range"><span class="rank-zoom-factor">×' + rankZoomFactor(x0, x1).toFixed(1) + '</span><span class="rank-zoom-reset">Reset</span></button>'
      : '<div class="rank-zoom-badge is-preview" hidden data-rank-zoom-preview><span class="rank-zoom-factor">×1.0</span></div>';
    const familiesPresent = new Set(plotted.map(p => p.family));
    // One pill per vendor: icon + name; the pill cycles Show → Connect → Off.
    const legend = RANK_FAMILY_ORDER
      .filter(family => family !== 'other' || familiesPresent.has('other'))
      .map(family => {
        const state = rankingsFamilyState(family);
        const stateText = { show: 'Show', connect: 'Connect', off: 'Off' }[state];
        return '<button type="button" class="rank-legend-item rank-vpill family-' + family + (familiesPresent.has(family) ? '' : ' is-empty') + '" data-rank-family="' + family + '" data-state="' + state + '" title="' + RANK_FAMILY_LABEL[family] + ': ' + stateText + ' (click to change)" aria-label="' + RANK_FAMILY_LABEL[family] + ', ' + stateText + '">'
          + connectIcon() + '<span>' + RANK_FAMILY_LABEL[family] + '</span></button>';
      }).join('');
    return '<div class="card-rankings" data-prototype-part="Other Models Rankings">'
      + '<div class="card-rankings-meta">'
      + '<span>Models</span>'
      + '<span><a class="card-rankings-link" href="https://cursor.com/cursorbench" target="_blank" rel="noopener">CursorBench 4.1</a> · as of ' + asOf + ' · top ' + models.length + ' · ≤' + formatMoney(RANK_COST_FULL) + '</span>'
      + '</div>'
      + '<div class="card-rankings-toolbar">'
      + '<div class="card-rankings-legend">' + legend + '</div>'
      + '<button type="button" class="card-subtle" data-rank-other-only aria-pressed="' + rankingsOtherOnly + '" aria-label="Other Models only" title="Other Models only">Other only</button>'
      + '</div>'
      + '<div class="chart-host card-rankings-host">'
      + zoomBadge
      + '<svg class="card-rankings-plot" viewBox="0 0 ' + W + ' ' + H + '" role="img" aria-label="CursorBench score versus cost per task">'
      + '<defs><clipPath id="rank-plot-clip"><rect x="' + padL + '" y="' + padT + '" width="' + plotW + '" height="' + plotH + '" rx="4" ry="4"></rect></clipPath></defs>'
      + '<g clip-path="url(#rank-plot-clip)">' + grid + '<g class="rank-lines">' + lines + '</g><g class="rank-points">' + points + '</g></g>'
      + '<rect class="review-plot-outline" x="' + padL + '" y="' + padT + '" width="' + plotW + '" height="' + plotH + '" rx="4" ry="4"></rect>'
      + '<g class="axis-chrome">'
      + xTicks
      + '<g class="axis-y">' + yTicks + '</g></g>'
      + '<g class="rank-brush" hidden>'
      + '<rect class="rank-brush-veil left" x="' + padL + '" y="' + padT + '" height="' + plotH + '" width="0"></rect>'
      + '<rect class="rank-brush-veil right" x="' + padL + '" y="' + padT + '" height="' + plotH + '" width="0"></rect>'
      + '<rect class="rank-brush-sel" x="' + padL + '" y="' + padT + '" height="' + plotH + '" width="0"></rect>'
      + '</g>'
      + '<rect class="hit rank-hit" x="' + padL + '" y="' + padT + '" width="' + plotW + '" height="' + plotH + '"></rect>'
      + '</svg></div>'
      + '<div class="card-rankings-detail" aria-live="polite">' + rankingsDetailHTML(rankingsFocusName ? fullModelByName(rankingsFocusName) : null) + '</div>'
      + bestOverallHTML(rankingsFullModels, '', rankingsBestHidden, 'rankings')
      + favouritesRankingsListHTML()
      + '</div>';
  }
  // Best overall: highest score in the unfiltered fixture (matches CursorBenchBestReferenceRow).
  function bestOverallHTML(models, sideHTML = '', hidden = false, scope = '') {
    const best = models.reduce((current, candidate) => (!current || candidate.score > current.score ? candidate : current), null);
    if (!best) return '';
    const family = modelFamily(best.model);
    const stats = statsHTML(best);
    const label = '<button type="button" class="best-label best-toggle" data-best-toggle="' + scope + '" aria-expanded="' + !hidden + '" title="' + (hidden ? 'Show best overall' : 'Hide best overall') + '">Best overall</button>';
    const head = sideHTML ? '<div class="card-best-head">' + label + sideHTML + '</div>' : '<div class="card-best-head">' + label + '</div>';
    if (hidden) return '<div class="card-best card-best-collapsed">' + head + '</div>';
    return '<div class="card-best">'
      + head
      + '<div class="card-best-overall">'
      + '<div class="best-line">'
      + '<svg class="best-trophy family-' + family + '" viewBox="0 0 16 16" width="14" height="14" aria-hidden="true"><path fill="currentColor" d="M4 2h8v3.5a4 4 0 0 1-8 0V2zM2 3h2v2a2 2 0 0 1-2-2zM14 3h-2v2a2 2 0 0 0 2-2zM7 9.5h2V12h2.5v1.5h-7V12H7z"/></svg>'
      + '<span class="best-name">' + best.model + '</span>'
      + '<span class="rank-lab-pill family-' + family + '">' + RANK_FAMILY_LABEL[family] + '</span>'
      + '<span class="best-badges">'
      + '<span class="best-badge">' + best.score.toFixed(1) + '%</span>'
      + '<span class="best-badge">' + formatMoney(best.costPerTask) + '</span>'
      + '</span>'
      + '</div>'
      + '<div class="best-line best-stats">' + stats + '</div>'
      + '</div>'
      + '</div>';
  }
  function escHTML(value) {
    return String(value).replace(/&/g, '&amp;').replace(/"/g, '&quot;').replace(/</g, '&lt;');
  }
  // Favourite row (app: CursorBenchFavoriteRow): line 1 star/name/family/note/score/price, expanded line 2 stats.
  function favouriteRowHTML(item, context) {
    const { model, note } = item;
    const family = modelFamily(model.model);
    const name = model.model;
    const highlighted = context === 'rankings' && rankingsFocusName === name;
    const expanded = favExpandedName === name;
    const noteEditing = favNoteEditName === name;
    const noteBadge = note && !noteEditing ? '<span class="fav-note">' + escHTML(note) + '</span>' : '';
    const noteInput = noteEditing
      ? '<input type="text" class="fav-note-input" data-fav-note-input="' + name + '" maxlength="' + FAV_NOTE_MAX + '" value="' + escHTML(note) + '" placeholder="note" aria-label="Note for ' + name + '">'
      : '';
    const noteLabel = noteEditing ? 'Save note' : (note ? 'Edit note' : 'Add note');
    const pencil = '<svg viewBox="0 0 12 12" width="10" height="10" aria-hidden="true"><path d="M2 10l.6-2.4 5.6-5.6 1.8 1.8-5.6 5.6z" fill="none" stroke="currentColor" stroke-width="1"/></svg>';
    const editControls = favEditing
      ? '<button type="button" class="fav-icon" data-fav-note="' + name + '" aria-label="' + noteLabel + ' for ' + name + '" title="' + noteLabel + '">' + (noteEditing ? '✓' : pencil) + '</button>'
        + '<button type="button" class="fav-icon" data-fav-remove="' + name + '" aria-label="Remove ' + name + ' from favourites" title="Remove from favourites">×</button>'
      : '';
    return '<div class="fav-row' + (highlighted ? ' is-highlighted' : '') + '">'
      + '<div class="fav-line">'
      + '<button type="button" class="fav-main" data-fav-expand="' + name + '" aria-expanded="' + expanded + '" title="Show details">'
      + starSVG(true, family)
      + '<span class="fav-name">' + name + '</span>'
      + '<span class="rank-lab-pill family-' + family + '">' + RANK_FAMILY_LABEL[family] + '</span>'
      + noteBadge
      + '<span class="fav-spacer"></span>'
      + '<span class="best-badge">' + model.score.toFixed(1) + '%</span>'
      + '<span class="best-badge">' + formatMoney(model.costPerTask) + '</span>'
      + '</button>'
      + noteInput
      + editControls
      + '</div>'
      + (expanded ? '<div class="best-line best-stats fav-stats">' + statsHTML(model) + '</div>' : '')
      + '</div>';
  }
  function editToggleHTML(text = 'Edit list') {
    return '<button type="button" class="card-subtle" data-fav-edit-toggle aria-pressed="' + favEditing + '" aria-label="Edit list" title="Edit list">' + text + '</button>';
  }
  // Rankings card list (app: CursorBenchRankingsView.favoritesList); hidden when there are no favourites.
  function favouritesRankingsListHTML() {
    const rows = favouriteRows();
    if (!rows.length) return '';
    return '<div class="card-favourites-list" data-prototype-part="Favourites list">'
      + '<div class="fav-header"><button type="button" class="fav-title fav-list-toggle" data-fav-list-toggle aria-expanded="' + !rankingsFavsHidden + '" title="' + (rankingsFavsHidden ? 'Show favourites' : 'Hide favourites') + '">Favourites</button><span class="fav-spacer"></span>' + (rankingsFavsHidden ? '<span class="fav-count">' + rows.length + '</span>' : editToggleHTML(favEditing ? 'Done' : 'Edit list')) + '</div>'
      + (rankingsFavsHidden ? '' : rows.map(item => favouriteRowHTML(item, 'rankings')).join(''))
      + '</div>';
  }
  // Standalone Favourites card body (app: CursorBenchFavouritesView): header, best overall, list.
  // Order: Best overall row (label left; benchmark · as of and link icon right), header row (Favourite models left, Edit list right), rows.
  function favouritesBody() {
    const rows = favouriteRows();
    const asOf = rankingsFixture && rankingsFixture.asOf || '—';
    const benchmark = rankingsFixture && rankingsFixture.benchmark || 'CursorBench 4.1';
    const side = '<span class="card-best-meta"><a class="card-rankings-link" href="https://cursor.com/cursorbench" target="_blank" rel="noopener">' + benchmark + '</a> · as of ' + asOf + '</span>';
    return '<div class="card-favourites" data-prototype-part="Favourites">'
      + bestOverallHTML(rankingsFullModels, side, favBestHidden, 'favourites')
      + '<div class="card-favourites-header">'
      + '<span>Favourite models</span>'
      + (rows.length ? editToggleHTML(favEditing ? 'Done' : 'Edit list') : '')
      + '</div>'
      + (rows.length
        ? rows.map(item => favouriteRowHTML(item, 'favourites')).join('')
        : '<p class="fav-empty">Star a model in Rankings to pin it here.</p>')
      + '</div>';
  }
  function resetFavouriteUI() {
    favExpandedName = null;
    favEditing = false;
    favNoteEditName = null;
  }
  function saveFavNote(name) {
    const input = cards.querySelector('[data-fav-note-input="' + name + '"]');
    setFavouriteNote(name, input ? input.value : '');
    favNoteEditName = null;
    paintCards();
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
    const cursorBody = showFavourites
      ? favouritesBody()
      : showRankings
        ? rankingsBody()
        : cardMeter('Cursor Models', 72, 83, corridorStatus(72, 83))
          + cardMeter('Other Models', 45, 83, corridorStatus(45, 83), '4d 23h', 30);
    cards.innerHTML = provider('Cursor', 'cursor', cursorBody, cursorTrailing())
      + provider('Grok Bot', 'grok', cardMeter('Weekly', 104, 83, corridorStatus(104, 83), '4d 23h', 7))
      + provider('Codex', 'codex',
        help
        + cardMeter('5-hour', exhausted ? 100 : 23, 25, stale ? staleTone : corridorStatus(exhausted ? 100 : 23, 25), '3h 46m', 5)
        // Hairline before Weekly — matches ProviderQuotaCardsView showDividerBefore.
        + '<hr class="card-window-rule" aria-hidden="true">'
        + weeklyWithStrip
        + monthlyBilling(),
        codexTrailing());
    if (showRankings) url.searchParams.set('rankings', '1');
    else url.searchParams.delete('rankings');
    if (showFavourites) url.searchParams.set('favourites', '1');
    else url.searchParams.delete('favourites');
    if (showRankings && rankingsOtherOnly) url.searchParams.set('otherOnly', '1');
    else url.searchParams.delete('otherOnly');
    if (showRankings && rankingsConnectedFamilies.size) url.searchParams.set('connect', [...rankingsConnectedFamilies].join(','));
    else url.searchParams.delete('connect');
    if (showRankings && rankingsOffFamilies.size) url.searchParams.set('off', [...rankingsOffFamilies].join(','));
    else url.searchParams.delete('off');
    if (showRankings) bindRankingsZoom();
  }
  function syncRankingsFocus(index) {
    const model = rankingsBaseModels[index];
    rankingsFocusName = model ? model.model : null;
    paintCards();
  }
  function nearestRankPoint(localX, localY) {
    if (!rankingsGeom) return -1;
    const models = rankingsBaseModels;
    const { padL, padT, plotW, plotH, x0, x1, y0, y1 } = rankingsGeom;
    const xAt = cost => padL + ((cost - x0) / Math.max(x1 - x0, 1e-9)) * plotW;
    const yAt = score => padT + (1 - (score - y0) / Math.max(y1 - y0, 1e-9)) * plotH;
    let best = -1;
    let bestDist = 14;
    models.forEach((model, index) => {
      const lab = modelLab(model.model);
      if (model.costPerTask > RANK_COST_FULL || model.costPerTask < x0 || model.costPerTask > x1) return;
      if (rankingsOtherOnly && lab !== 'other') return;
      const dx = xAt(model.costPerTask) - localX;
      const dy = yAt(model.score) - localY;
      const dist = Math.hypot(dx, dy);
      if (dist < bestDist) { bestDist = dist; best = index; }
    });
    return best;
  }
  function updateRankBrushUI(a, b, preview) {
    const host = cards.querySelector('.card-rankings-host');
    const brush = host && host.querySelector('.rank-brush');
    if (!host || !brush || !rankingsGeom) return;
    const { padL, padT, plotW, plotH, x0, x1 } = rankingsGeom;
    const lo = Math.min(a, b);
    const hi = Math.max(a, b);
    const span = hi - lo;
    const ok = span >= RANK_MIN_SPAN - 1e-9;
    const xLo = padL + ((lo - x0) / Math.max(x1 - x0, 1e-9)) * plotW;
    const xHi = padL + ((hi - x0) / Math.max(x1 - x0, 1e-9)) * plotW;
    brush.hidden = false;
    brush.classList.toggle('is-invalid', !ok);
    const left = brush.querySelector('.left');
    const right = brush.querySelector('.right');
    const sel = brush.querySelector('.rank-brush-sel');
    left.setAttribute('x', padL);
    left.setAttribute('width', Math.max(0, xLo - padL));
    right.setAttribute('x', xHi);
    right.setAttribute('width', Math.max(0, padL + plotW - xHi));
    sel.setAttribute('x', Math.min(xLo, xHi));
    sel.setAttribute('width', Math.max(1, Math.abs(xHi - xLo)));
    left.setAttribute('y', padT); left.setAttribute('height', plotH);
    right.setAttribute('y', padT); right.setAttribute('height', plotH);
    sel.setAttribute('y', padT); sel.setAttribute('height', plotH);
    let badge = host.querySelector('[data-rank-zoom-preview]');
    if (!badge) {
      badge = document.createElement('div');
      badge.className = 'rank-zoom-badge is-preview';
      badge.dataset.rankZoomPreview = '';
      badge.innerHTML = '<span class="rank-zoom-factor"></span>';
      host.prepend(badge);
    }
    badge.hidden = false;
    badge.classList.toggle('is-invalid', !ok);
    badge.classList.toggle('is-valid', ok);
    badge.querySelector('.rank-zoom-factor').textContent = '×' + Math.min(rankZoomFactor(lo, hi), 99.9).toFixed(1);
    if (!preview) badge.hidden = true;
  }
  function clearRankBrushUI() {
    const host = cards.querySelector('.card-rankings-host');
    if (!host) return;
    const brush = host.querySelector('.rank-brush');
    if (brush) brush.hidden = true;
    const preview = host.querySelector('[data-rank-zoom-preview]');
    if (preview) preview.hidden = true;
  }
  function bindRankingsZoom() {
    const host = cards.querySelector('.card-rankings-host');
    const svg = host && host.querySelector('.card-rankings-plot');
    const hit = host && host.querySelector('.rank-hit');
    if (!host || !svg || !hit || !rankingsGeom) return;
    let dragStart = null;
    let dragging = false;
    function localFromEvent(event) {
      const pt = svg.createSVGPoint();
      pt.x = event.clientX;
      pt.y = event.clientY;
      const ctm = svg.getScreenCTM();
      if (!ctm) return null;
      return pt.matrixTransform(ctm.inverse());
    }
    function costAt(localX) {
      const { padL, plotW, x0, x1 } = rankingsGeom;
      const t = (localX - padL) / Math.max(plotW, 1e-9);
      return x0 + Math.min(1, Math.max(0, t)) * (x1 - x0);
    }
    hit.onpointerdown = event => {
      if (event.button !== 0) return;
      const local = localFromEvent(event);
      if (!local) return;
      dragStart = { x: local.x, y: local.y, cost: costAt(local.x) };
      dragging = false;
      rankingsBrush = null;
      hit.setPointerCapture(event.pointerId);
    };
    hit.onpointermove = event => {
      if (!dragStart) return;
      const local = localFromEvent(event);
      if (!local) return;
      if (!dragging && Math.abs(local.x - dragStart.x) > 4) dragging = true;
      if (!dragging) return;
      const a = dragStart.cost;
      const b = costAt(local.x);
      rankingsBrush = { a, b };
      updateRankBrushUI(a, b, true);
    };
    hit.onpointerup = event => {
      if (!dragStart) return;
      const local = localFromEvent(event);
      const start = dragStart;
      dragStart = null;
      try { hit.releasePointerCapture(event.pointerId); } catch (_) {}
      if (dragging && rankingsBrush) {
        const lo = Math.min(rankingsBrush.a, rankingsBrush.b);
        const hi = Math.max(rankingsBrush.a, rankingsBrush.b);
        rankingsBrush = null;
        clearRankBrushUI();
        if (hi - lo >= RANK_MIN_SPAN - 1e-9) {
          [rankingsXLo, rankingsXHi] = rankClampDomain(lo, hi);
          paintCards();
          remember(cards.hidden ? 'list' : 'cards');
        }
        return;
      }
      clearRankBrushUI();
      rankingsBrush = null;
      if (!local) return;
      const index = nearestRankPoint(local.x, local.y);
      if (index >= 0) syncRankingsFocus(index);
    };
    hit.onpointercancel = () => {
      dragStart = null;
      dragging = false;
      rankingsBrush = null;
      clearRankBrushUI();
    };
  }
  function toggleModelView(view) {
    if (view === 'rankings') {
      showRankings = !showRankings;
      if (showRankings) showFavourites = false;
      else {
        rankingsFocusName = null;
        rankingsXLo = 0;
        rankingsXHi = RANK_COST_FULL;
      }
    } else {
      showFavourites = !showFavourites;
      if (showFavourites) showRankings = false;
      rankingsFocusName = null;
    }
    resetFavouriteUI();
  }
  cards.addEventListener('click', event => {
    const rankings = event.target.closest('[data-cursor-rankings]');
    const favouritesMode = event.target.closest('[data-cursor-favourites]');
    const favEditToggle = event.target.closest('[data-fav-edit-toggle]');
    const bestToggle = event.target.closest('[data-best-toggle]');
    const favListToggle = event.target.closest('[data-fav-list-toggle]');
    const favExpand = event.target.closest('[data-fav-expand]');
    const favStar = event.target.closest('[data-fav-toggle]');
    const favNote = event.target.closest('[data-fav-note]');
    const favRemove = event.target.closest('[data-fav-remove]');
    const otherOnly = event.target.closest('[data-rank-other-only]');
    const familyChip = event.target.closest('[data-rank-family]');
    const zoomReset = event.target.closest('[data-rank-zoom-reset]');
    const help = event.target.closest('[data-codex-help]');
    const week = event.target.closest('[data-codex-week]');
    const month = event.target.closest('[data-codex-month]');
    const monthlyInfo = event.target.closest('[data-monthly-info]');
    const segments = event.target.closest('[data-monthly-segments]');
    const days = event.target.closest('[data-monthly-days]');
    const calendar = event.target.closest('[data-monthly-calendar]');
    if (rankings) {
      toggleModelView('rankings');
      paintCards();
      remember(cards.hidden ? 'list' : 'cards');
    }
    else if (favouritesMode) {
      toggleModelView('favourites');
      paintCards();
      remember(cards.hidden ? 'list' : 'cards');
    }
    else if (favEditToggle) { favEditing = !favEditing; favNoteEditName = null; paintCards(); }
    else if (bestToggle) {
      if (bestToggle.dataset.bestToggle === 'rankings') rankingsBestHidden = !rankingsBestHidden;
      else favBestHidden = !favBestHidden;
      paintCards();
    }
    else if (favListToggle) { rankingsFavsHidden = !rankingsFavsHidden; favNoteEditName = null; paintCards(); }
    else if (favExpand) {
      const name = favExpand.dataset.favExpand;
      const selecting = favExpandedName !== name;
      favExpandedName = selecting ? name : null;
      // In Rankings, expanding a favourite also focuses it on the chart (app: focusedID).
      if (showRankings) rankingsFocusName = selecting ? name : null;
      paintCards();
    }
    else if (favStar) {
      toggleFavourite(favStar.dataset.favToggle);
      paintCards();
    }
    else if (favRemove) {
      const name = favRemove.dataset.favRemove;
      removeFavourite(name);
      if (favExpandedName === name) favExpandedName = null;
      if (favNoteEditName === name) favNoteEditName = null;
      if (rankingsFocusName === name) rankingsFocusName = null;
      paintCards();
    }
    else if (favNote) {
      const name = favNote.dataset.favNote;
      if (favNoteEditName === name) {
        saveFavNote(name);
      } else {
        favNoteEditName = name;
        paintCards();
        requestAnimationFrame(() => {
          const input = cards.querySelector('[data-fav-note-input="' + name + '"]');
          if (input) input.focus();
        });
      }
    }
    else if (familyChip) {
      cycleRankingsFamily(familyChip.dataset.rankFamily);
      rankingsFocusName = null;
      paintCards();
      remember(cards.hidden ? 'list' : 'cards');
    }
    else if (otherOnly) {
      rankingsOtherOnly = !rankingsOtherOnly;
      rankingsFocusName = null;
      paintCards();
      remember(cards.hidden ? 'list' : 'cards');
    }
    else if (zoomReset) {
      rankingsXLo = 0;
      rankingsXHi = RANK_COST_FULL;
      paintCards();
      remember(cards.hidden ? 'list' : 'cards');
    }
    else if (help) { codexHelpExpanded = !codexHelpExpanded; paintCards(); }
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
  cards.addEventListener('pointerover', event => {
    if (rankingsBrush || event.target.closest('.rank-hit')) return;
    const point = event.target.closest('[data-rank-index]');
    if (!point || !showRankings) return;
    const index = Number(point.dataset.rankIndex);
    const hovered = rankingsBaseModels[index];
    if (hovered && hovered.model === rankingsFocusName) return;
    syncRankingsFocus(index);
  });
  cards.addEventListener('keydown', event => {
    const noteInput = event.target.closest('[data-fav-note-input]');
    if (noteInput) {
      const name = noteInput.dataset.favNoteInput;
      if (event.key === 'Enter') { event.preventDefault(); saveFavNote(name); }
      else if (event.key === 'Escape') { favNoteEditName = null; paintCards(); }
      return;
    }
    const point = event.target.closest('[data-rank-index]');
    if (!point) return;
    if (event.key === 'Enter' || event.key === ' ') {
      event.preventDefault();
      syncRankingsFocus(Number(point.dataset.rankIndex));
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
