# Model favorite label taxonomy

Research for a personal OpenRouter-style favorites NOTES field: concise leveled labels so ~6 pinned models can be scanned and picked by task.  
Date: 2026-12-07.  
Scope: labeling / IA only — no product code, no QuotAI UI redesign.

## Question

How should a short free-text / tag NOTES field describe when to use each of these six favorites so the list stays scannable and decisive?

| # | Model | Informal note (user) | Score | Cost |
| --- | --- | --- | --- | --- |
| 1 | GPT-6.2 Sol Max | harder tasks, big research | 57.3% | $1.67 |
| 2 | GPT-6.2 Sol High | hard tasks, research | 53.0% | $1.06 |
| 3 | GPT-6.2 Sol Medium | planning, normal research | 50.5% | $0.79 |
| 4 | GPT-6.1 Terra High | everyday coding | 46.7% | $0.55 |
| 5 | GPT-6.1 Terra Medium | admin, housekeeping, budget | 43.6% | $0.37 |
| 6 | GPT-6.1 Terra Low | budget coding | 34.9% | $0.17 |

User sketch: leveled skill tags like `coding-low/high`, `planning-good`. Goal: a closed, concise vocabulary that answers “which model for this task?” faster than prose.

## Sources consulted

### Production model routers / selectors (primary)

- [OpenAI — Model selection](https://developers.openai.com/api/docs/guides/model-selection)
- [OpenAI — API deployment checklist](https://developers.openai.com/api/docs/guides/deployment-checklist) (reasoning effort guidance)
- [Anthropic — Choosing the right model](https://platform.claude.com/docs/en/about-claude/models/choosing-a-model)
- [Anthropic — Models overview](https://platform.claude.com/docs/en/models/overview)
- [Anthropic / claude.dev — Which Claude model should you build with?](https://claude.dev/blog/which-claude-model-should-you-build-with/) (task × model × effort matrix)
- [Google AI Studio — Choosing a model](https://aistudio.google.com/docs/choosing-a-model)
- [Google Cloud — Gemini 3.5 Flash guide (Pro / Flash / Flash-Lite agent tiers)](https://docs.cloud.google.com/gemini-enterprise-agent-platform/models/guides/gemini-3-5-flash)
- [Gemini CLI — `/model` selection](https://github.com/google-gemini/gemini-cli/blob/main/docs/cli/model.md)
- [OpenRouter — Auto Router](https://openrouter.ai/docs/guides/routing/routers/auto-router)
- [OpenRouter — Model routing overview](https://openrouter.ai/docs/guides/routing/routers/overview)
- [OpenRouter blog — How model routing works](https://openrouter.ai/blog/insights/model-routing/)
- [LiteLLM — Retries, fallbacks and cooldowns](https://docs.litellm.ai/docs/router/learn/reliability)
- [LiteLLM — How a deployment is picked](https://docs.litellm.ai/docs/router/learn/selection.md)
- [Continue.dev — Intro to Roles](https://docs.continue.dev/customize/model-roles/00-intro)
- [Continue.dev — config.yaml Reference](https://docs.continue.dev/reference)
- [Aider — Options reference](https://aider.chat/docs/config/options.html) (`--model`, `--weak-model`, `--editor-model`)
- [Aider — Chat modes / architect + editor](https://aider.chat/docs/usage/modes.html)
- [Cursor — How Cursor Router chooses the right model](https://cursor.com/blog/how-cursor-router-works)
- [Cursor — Router changelog (Cost / Balance / Intelligence)](https://cursor.com/changelog/router)

### Information architecture & cognitive scan

- Rosenfeld & Morville, *Information Architecture for the World Wide Web* — faceted classification chapter ([O’Reilly excerpt](https://www.oreilly.com/library/view/information-architecture-for/0596000359/ch09s10.html))
- [Hedden — Faceted Classification and Faceted Taxonomies](https://www.hedden-information.com/faceted-classification-and-faceted-taxonomies/)
- [Rivadeneira et al. — An empirical comparison of tag clouds and tables](https://dl.acm.org/doi/pdf/10.1145/1952222.1952284) (CHI / related)
- [Schrammel et al. — Visual search strategies of tag clouds (eyetracking)](https://schrammel.info/wp-content/uploads/2010/10/visual-search-strategies-of-tag-clouds-results-from-an-eyetracking-study.pdf)
- [Proctor / HCI review — How Relevant is Hick’s Law for HCI?](https://dlnext.acm.org/doi/fullHtml/10.1145/3313831.3376878)
- [Wolfe et al. — Hybrid visual + memory search for words](https://pmc.ncbi.nlm.nih.gov/articles/PMC4925165/)

## Findings (with citations)

### 1. Production guidance is almost always two levers, not one label

Across vendors, “which model?” is framed as **capability tier × within-model effort/thinking**, then optionally **task class**.

| Source | Axes they expose | How they phrase “use when” |
| --- | --- | --- |
| OpenAI | Model family (Astra / Sol / Terra / Luna) × reasoning effort (`low`…`max`) | Concrete vignettes: “Fixing bugs and adding features…” at Sol·Medium; “open-ended problems…” at Astra·Extra high ([model selection](https://developers.openai.com/api/docs/guides/model-selection)). Checklist: low effort for extraction/routing/classification; medium/high for diagnosis, planning, code reasoning ([deployment checklist](https://developers.openai.com/api/docs/guides/deployment-checklist)). |
| Anthropic | Model tier (Fable / Opus / Sonnet / Haiku) × effort; also efficiency-first vs capability-first | Matrix: “When you need… → start with…” + example use cases ([choosing a model](https://platform.claude.com/docs/en/about-claude/models/choosing-a-model)). Explicit: **tune effort before switching models**. |
| Google Gemini | Model tier (Carbon / Neon / Hydrogen / Flash-Lite) × `thinking_level` | “When to choose each model” prose + multi-step pairing (plan on Carbon/Neon → implement on Hydrogen) ([choosing a model](https://aistudio.google.com/docs/choosing-a-model)). Agent docs: Pro = deep reasoning; Flash = workhorse; Flash-Lite = high-volume preprocess ([Flash guide](https://docs.cloud.google.com/gemini-enterprise-agent-platform/models/guides/gemini-3-5-flash)). CLI: Auto vs Manual Pro/Flash ([CLI model.md](https://github.com/google-gemini/gemini-cli/blob/main/docs/cli/model.md)). |
| OpenRouter Auto | Task rating × `cost_tier` (`low` / `medium` / `high`) | Decision model rates task kind, hardness, speed need, vision, etc.; policy picks model **and** reasoning effort inside a cost band ([Auto Router](https://openrouter.ai/docs/guides/routing/routers/auto-router)). Favorites are **bookmarks**, not a routing taxonomy ([routing blog](https://openrouter.ai/blog/insights/model-routing/)). |
| Cursor Router | Complexity (Compass) × task taxonomy (domain × task × modifiers) × optimization mode (Cost / Balance / Intelligence) | First gate: cheap enough?; then which frontier specialty ([how router works](https://cursor.com/blog/how-cursor-router-works); [changelog](https://cursor.com/changelog/router)). |
| LiteLLM | Named model **groups** + ordered fallbacks / `order` priority | Routing is reliability and load-balancing among deployments of a logical name — not human task labels ([selection](https://docs.litellm.ai/docs/router/learn/selection.md), [reliability](https://docs.litellm.ai/docs/router/learn/reliability)). |
| Continue.dev | Fixed **roles**: `chat`, `edit`, `apply`, `autocomplete`, `embed`, `rerank` | Role = product surface, not difficulty. One model per role; no `coding:high` ([roles intro](https://docs.continue.dev/customize/model-roles/00-intro)). |
| Aider | Main / weak / editor tiers | Weak = commit messages + history summary; editor = implement architect plan ([options](https://aider.chat/docs/config/options.html), [modes](https://aider.chat/docs/usage/modes.html)). Role-by-pipeline-stage, not per skill level. |

**Takeaway for NOTES:** vendors already treat **task class** and **difficulty/cost band** as separate. Your Sol Max→Terra Low ladder is mostly the second axis (with Sol vs Terra as family). Informal notes already mix both (“everyday coding” vs “budget coding”). A good personal scheme should make that mix explicit instead of burying it in sentences.

### 2. IA patterns that fit ~6 items

- **Faceted classification** (Ranganathan → Rosenfeld/Morville; Hedden): describe each item on independent dimensions (“How can I describe this?”) rather than forcing one hierarchy. Practical facet count ≈ **3–7**; terms within a facet should be mutually exclusive ([Hedden](https://www.hedden-information.com/faceted-classification-and-faceted-taxonomies/); [Rosenfeld/Morville excerpt](https://www.oreilly.com/library/view/information-architecture-for/0596000359/ch09s10.html)). For six favorites, **two facets** (task type × level) are enough; a third (default-role alias) is optional.
- **Decision matrix** (Anthropic / OpenAI / Gemini “when you need…” tables): one row per need, one recommended start. Excellent for docs; heavy for a NOTES field unless collapsed into tags.
- **RICE-like scoring** (Reach × Impact × Confidence × Effort): useful for *prioritizing features*, not for *picking a tool from a pinned list of six*. Overkill here.
- **Eisenhower axes** (urgent × important): maps poorly onto model choice; cost/difficulty is not urgency.
- **Pipeline roles** (Continue, Aider, LiteLLM groups): best when the *product* routes by stage. Personal favorites are chosen *before* the turn; role tags alone collide when several models are all “coders.”

### 3. Tags vs roles vs sentences vs 2-axis — what wins for this list

| Scheme | Scan speed | Collision risk on this ladder | Fits NOTES free text |
| --- | --- | --- | --- |
| **Leveled skill tags** (`coding:high`) | Fast — short tokens, parallel visual match | Low if vocabulary closed and each model owns distinct (task, level) pairs | Excellent |
| **Role tags** (`default-coder`) | Fast | High — 3+ models are coding-capable; “default” fights budget vs everyday | OK as *one* primary alias only |
| **“Use when” sentences** | Slow — serial reading | Low (rich) | OK for secondary gloss only |
| **2-axis scheme** (task × difficulty/cost) | Fast if rendered as tags or 2 columns | Low — mirrors vendor practice | Best conceptual model; encode as tags in NOTES |

**Verdict:** leveled tags **implement** a 2-axis scheme. Role tags are a useful **single default pointer** (“pick this unless…”), not a full taxonomy. Sentences lose to tags for repeated glance-picking; keep one short gloss optional.

Cursor’s production taxonomy (domain × task × modifiers) plus a complexity gate is the richest form of the same idea — too heavy to hand-maintain in NOTES, but it validates **task facet + hardness**, not role-only ([Cursor blog](https://cursor.com/blog/how-cursor-router-works)). OpenRouter’s `cost_tier` is the hardness/budget facet alone ([Auto Router](https://openrouter.ai/docs/guides/routing/routers/auto-router)).

### 4. Cognitive scan of short lists (~6)

- **n ≈ 6 is small.** HCI literature warns against over-applying Hick’s law to menus: for familiar, labeled choices, visual search and decision dominate more than “log₂(N) alternatives” ([Hick’s Law for HCI](https://dlnext.acm.org/doi/fullHtml/10.1145/3313831.3376878)). Shrinking from 6 → 4 helps little if labels are unclear.
- **Hybrid search:** RT grows ~linearly with visual set size and ~logarithmically with memory-set size when seeking known targets among words ([Wolfe et al.](https://pmc.ncbi.nlm.nih.gov/articles/PMC4925165/)). Implication: keep **target words stable and short** so the “memory set” of labels is tiny and reusable.
- **Tables beat unsorted tag clouds** for finding a target and for max/min judgments ([Rivadeneira et al.](https://dl.acm.org/doi/pdf/10.1145/1952222.1952284)). For six rows already in a favorites table, **aligned columns** (or consistent `facet:level` tokens in one NOTES column) scan better than decorative clouds.
- **Eyetracking on tag layouts:** mix of chaotic then zigzag serial scan; alphabetical order helps once discovered ([Schrammel et al.](https://schrammel.info/wp-content/uploads/2010/10/visual-search-strategies-of-tag-clouds-results-from-an-eyetracking-study.pdf)). Prefer **fixed order of facets** (`coding` before `research` before `admin`) over random tag soup.
- **Fastest practical formats for this use case:**
  1. **Two mental questions** (task type? → needed level?) then match tags — maps to a 2-question decision tree without drawing the tree.
  2. **Aligned tag column** in the existing list (or sticky mental columns).
  3. Full prose sentences — slowest for re-pick.

## Candidate schemes (concrete labels on the 6 models)

Assume NOTES is a short string. Fix spelling: **coding** (not “codding”).

### Scheme A — Faceted leveled tags (task:level)

Closed facets + closed levels. Multiple tags allowed; mark one **primary** with `*` or put it first.

| Model | Example NOTES |
| --- | --- |
| Sol Max | `research:max coding:max *hard` |
| Sol High | `research:high coding:high` |
| Sol Medium | `planning:med research:med` |
| Terra High | `coding:high *everyday` |
| Terra Medium | `admin:med housekeeping:med budget:med` |
| Terra Low | `coding:low budget:low` |

**Pros:** Matches vendor 2-lever practice; scans as tokens; scales if a 7th model appears.  
**Cons:** Needs discipline (closed vocab); `high` on both Sol High and Terra High means different absolute capability — level is **relative to your ladder**, not absolute IQ.

### Scheme B — Role aliases only

| Model | Example NOTES |
| --- | --- |
| Sol Max | `deep-research` |
| Sol High | `hard-research` |
| Sol Medium | `planner` |
| Terra High | `default-coder` |
| Terra Medium | `housekeeper` |
| Terra Low | `budget-coder` |

**Pros:** Very short; one glance.  
**Cons:** Ambiguous overlaps (`hard-research` vs `deep-research`); no room for “this model is also OK for planning”; Continue-style roles don’t encode difficulty.

### Scheme C — One “use when” sentence

| Model | Example NOTES |
| --- | --- |
| Sol Max | Use for harder tasks and big research. |
| Sol High | Use for hard tasks and research. |
| Sol Medium | Use for planning and normal research. |
| Terra High | Use for everyday coding. |
| Terra Medium | Use for admin, housekeeping, budget work. |
| Terra Low | Use for budget coding. |

**Pros:** Zero learning curve; matches current informal notes.  
**Cons:** Slowest to re-scan; near-duplicates (Max vs High) blur under time pressure.

### Scheme D — Explicit 2-axis mini-matrix (encode as `task@level`)

Same as A with a delimiter that reads as a matrix cell:

| Model | Example NOTES |
| --- | --- |
| Sol Max | `research@max` · escalate |
| Sol High | `research@high` `coding@high` |
| Sol Medium | `planning@med` `research@med` |
| Terra High | `coding@high` |
| Terra Medium | `admin@med` |
| Terra Low | `coding@low` |

**Pros:** Forces the two questions.  
**Cons:** Visually similar to A; `@` vs `:` is taste.

### Scheme E — Cost-band primary + task secondary (OpenRouter-like)

Levels mirror OpenRouter `cost_tier` / Cursor Cost·Balance·Intelligence style bands.

| Model | Example NOTES |
| --- | --- |
| Sol Max | `tier:max` research |
| Sol High | `tier:high` research, hard coding |
| Sol Medium | `tier:med` planning |
| Terra High | `tier:bal` coding |
| Terra Medium | `tier:cost` admin |
| Terra Low | `tier:floor` coding |

**Pros:** Aligns with Auto Router cost policies; ladder already sorted by $.  
**Cons:** Task is demoted to prose crumbs; two coding entries still need disambiguation.

## Recommendation

**Primary: Scheme A (faceted leveled tags), with one optional role alias for the everyday default.**

Why for *personal quick-pick* of this exact ladder:

1. The six models are already a **capability/cost ladder**; informal notes already name **tasks**. Scheme A stores both without a second UI.
2. Vendor docs converge on **task class × effort/tier** (OpenAI vignettes + effort; Anthropic matrix + effort-before-upgrade; Gemini when-to-choose + thinking_level; OpenRouter task rating + cost_tier; Cursor Compass + domain/task). Role-only (Continue/Aider) solves a different problem (product surface / pipeline stage).
3. Cognitive evidence favors **short, stable tokens in a table-like column** over sentences or tag clouds; n=6 does not need Hick-style menu surgery — it needs **discriminable labels**.
4. Keep Scheme C as an optional trailing gloss (`— big research`) only where Max vs High still feel too close after tags.

**Practical NOTES pattern (one line):**

```text
[primary-role?] task:level [task:level…] [— short gloss]
```

Example for Terra High: `default-coder coding:high — everyday coding`

**How to pick in two questions:**

1. What am I doing? → `coding` | `research` | `planning` | `admin`
2. How hard / how much may I spend? → `low` | `med` | `high` | `max`

Then take the favorite whose tags cover that cell; if two match, prefer the **cheaper** (lower on the ladder) unless you already know you need more.

## Proposed starter vocabulary

Closed set — do not invent synonyms in NOTES (`coding` not `code`/`dev`; `med` not `medium`/`mid`).

### Task facets (pick 1–2 per model)

| Facet | Means |
| --- | --- |
| `coding` | Implementation, refactors, debugging, tests |
| `research` | Investigation, synthesis, multi-source digs |
| `planning` | Specs, architecture, approach design |
| `admin` | Housekeeping, chores, light ops, triage |
| `budget` | Explicit cost-sensitive / high-volume work (modifier facet; can pair with coding/admin) |

Optional rare facets if needed later (keep empty until used): `vision`, `writing`. Prefer not to grow past ~6 facets ([Hedden](https://www.hedden-information.com/faceted-classification-and-faceted-taxonomies/) 3–7 guidance).

### Level words (mutually exclusive on one facet)

| Level | Ladder meaning (personal) |
| --- | --- |
| `low` | Cheapest that still works; Terra Low band |
| `med` | Balanced everyday / planning / admin |
| `high` | Hard but not “max spend”; Sol High or Terra High depending on task |
| `max` | Hardest / biggest research; Sol Max only |

Do **not** use `good` / `better` — non-ordinal and collide with marketing. Prefer `med` over `good`.

### Optional role aliases (at most one per model)

`default-coder` · `budget-coder` · `planner` · `deep-research` · `housekeeper`

### Suggested assignment for *this* six-model set

| Model | NOTES starter |
| --- | --- |
| GPT-6.2 Sol Max | `deep-research research:max coding:max` |
| GPT-6.2 Sol High | `research:high coding:high` |
| GPT-6.2 Sol Medium | `planner planning:med research:med` |
| GPT-6.1 Terra High | `default-coder coding:high` |
| GPT-6.1 Terra Medium | `housekeeper admin:med budget:med` |
| GPT-6.1 Terra Low | `budget-coder coding:low budget:low` |

## Reference → best model

- **Best overall (CursorBench 4.1, unfiltered, rank 1):** Gemini 4 Neon Extra High, score 65.4, $10.67 per task. Source: `.scratch/quotai/window-prototypes/experiments/other-models-rankings/cursorbench-top80.json` (as of 2026-12-07, from [CursorBench](https://cursor.com/cursorbench)).
- **Best in your favorites:** GPT-6.2 Sol Max, score 57.3, $1.67 per task (rank 14 overall).

## Open questions

1. **Absolute vs relative levels:** Should `coding:high` on Terra High and Sol High mean the same word with different absolute quality, or should Terra stop at `coding:med` so `high`/`max` are Sol-only? (Relative-to-ladder is simpler; Sol-only high/max is clearer when scanning.)
2. **Effort within one model:** OpenAI/Anthropic/Gemini all say tune effort before switching models. Favorites that are the *same* base with Max/High/Medium already *are* effort-like. Should NOTES omit effort synonyms (`max`/`high`/`med`) and only store task facets — relying on the model name for level?
3. **Primary owner of a cell:** If both Sol High and Terra High claim `coding:high`, what rule wins — always cheaper, or always stronger? Document a personal tie-break.
4. **OpenRouter UI constraint:** If NOTES is truly free text with no tag parse, is a tiny delimiter convention (`coding:high`) enough, or is a one-line markdown table in a personal doc better than the favorites NOTES field?
5. **Auto vs manual:** When is the right move “don’t pick — use `openrouter/auto` + `cost_tier`” instead of the ladder ([Auto Router](https://openrouter.ai/docs/guides/routing/routers/auto-router))? Labels won’t help mixed unknown traffic.
6. **Drift:** Model renames and score/% columns change; should the vocabulary bind to *slots* (`research:max`) rather than model marketing names so the NOTES survive a Sol → next-gen swap?
