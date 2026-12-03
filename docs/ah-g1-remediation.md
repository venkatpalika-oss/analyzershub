# AH-G1 remediation record

Structural repairs authorized on 3 December 2026 against the AH-G0 audit
baseline (`main` at `94b4fab`). Scope: broken internal references, legacy
deployment paths, styling and include loading, footer year, click-to-load
chat, removal of the utteranc.es widget, and two file defects. No content,
design, sitemap, canonical or duplicate-URL changes.

Run `python3 scripts/check-links.py` (and `python3 scripts/test_check_links.py`)
to reproduce the counts below.

## Results

| Measure | Baseline 94b4fab | This branch |
| --- | --- | --- |
| Broken internal link references (AH-G0 definition) | 240 on 97 pages, 76 missing targets | 0 |
| All `check-links.py` problems (adds legacy source URLs, includes, fragments, image format, third-party scripts) | 317 on 118 pages | 0 |
| Automatic Tawk.to loading | 151 pages | 0 (click-to-load) |
| utteranc.es widget | 19 pages | 0 |
| Pages whose stylesheet 404s | 20 | 0 |
| Pages with header slots but no `includes.js` | 4 | 0 |
| Legacy `<base href="/analyzershub/">` | 2 | 0 |
| Sitemap URLs | 31 | 31 (unchanged) |

## Links retargeted to verified equivalents

Each destination names the same manufacturer, model and subject as the link.

| From (missing) | To | Refs |
| --- | --- | --- |
| `analyzers/yokogawa/gc8000/gc8000.html` | `/analyzers/yokogawa/gc8000/` | 19 |
| `analyzers/hobre/wobbe-index/wobbe-index.html` | `/analyzers/hobre/wobbe-index/` | 13 |
| `analyzers/ametek/933/933.html` | `/analyzers/ametek/933/` | 12 |
| `analyzers/ametek/888/888.html` | `/analyzers/ametek/888/` | 10 |
| `analyzers/abb/gc/portable-ngc/portable-ngc.html` | `/analyzers/abb/gc/portable-ngc/` (see note 4) | 9 |
| `analyzers/abb/gc/pgc5000c/pgc5000c.html` | `/analyzers/abb/gc/pgc5000c/` | 7 |
| `analyzers/abb/gc/pgc5007b/pgc5007b.html` | `/analyzers/abb/gc/pgc5007b/` | 7 |
| `analyzers/yokogawa/zr22g.html` | `/analyzers/yokogawa/zr22g/` | 4 |
| `analyzers/yokogawa/tdls8000.html` | `/analyzers/yokogawa/tdls8000/` | 4 |
| `analyzers/yokogawa/ox400.html` | `/analyzers/yokogawa/ox400/` | 1 |
| `sitrans-cv.html` (gc/sitrans-cv/alarms) | `/analyzers/siemens/gc/sitrans-cv/` | 5 |
| `analyzers/siemens/maxum-ii/alarms/{carrier-pressure-low, oven-temperature-fault, valve-actuation-fault}.html` | same file names in `/analyzers/siemens/gc/maxum-ii/alarms/` | 4 |
| `analyzers/siemens/maxum-ii/alarms/detector-not-ready{,-baseline-fault}.html` | `/analyzers/siemens/gc/maxum-ii/alarms/detector-not-ready.html` ("Detector Not Ready / Baseline Fault") | 2 |
| `analyzers/hobre/wobbe-index/alarms/communication-dcs.html` | `/analyzers/hobre/wobbe-index/alarms/communications.html` ("Communication / DCS") | 1 |
| `alarms/ametek/933/decision-trees/high-oxygen-reading.html` | `/alarms/ametek/933/decision-trees/high-o2-bias-air-ingress.html` ("High O2 Bias") | 1 |
| `failures/case-studies/{cems-audit-failure, gc-carrier-gas-contamination, shelter-overheating}.html` | `/case-studies/<same file>` | 3 |
| `#alarm-reference` on `analyzers/rosemount/6888.html` (resolved to the homepage through `<base>`) | `/analyzers/rosemount/6888.html#alarm-reference` | 2 |
| `learn/index.html#cems`, `learn/index.html#refinery` (anchors do not exist) | `/learn/index.html` | 2 |
| `/analyzershub/...` paths on four Agilent pages | same path from `/` | 35 |
| Relative `assets/css/style.css`, `analyzers.html`, "Home" `index.html`, `analyzers/rosemount/6888.html` on 20 pages without `<base>` | root-relative equivalents (includes "Home" links that resolved to the folder index instead of the homepage) | 77 |

## Links removed (no equivalent page exists)

Recorded for owner review. No placeholder pages were created and no alarm or
diagnostic content was written.

| Page | Missing destination | Link text | Treatment | Future page needed? |
| --- | --- | --- | --- | --- |
| `analyzers/abb/az20/alarms/index.html` | `analyzers/abb/az20/alarms/{calibration-fault, heater-fault, reference-gas-fault, sensor-fault, no-oxygen-signal}.html` | 5 alarm names | Kept as plain list text | Yes, if AZ20 alarm guidance is in scope (needs reviewed source) |
| `analyzers/abb/az30/alarms/index.html` | `.../az30/alarms/{no-oxygen-signal, heater-fault, calibration-fault, low-sensor-response, reference-gas-fault}.html` | 5 alarm names | Kept as plain list text | Same as AZ20 |
| `analyzers/abb/az40/alarms/index.html` | `.../az40/alarms/{no-signal, low-signal-strength, calibration-fault, purge-fault}.html` | 4 alarm names | Kept as plain list text | Same as AZ20 |
| `alarms/yokogawa/index.html` | `analyzers/yokogawa/ox400/alarms/` | Open OX400 Alarms → | Button removed; card text kept | Possibly: an OX400 alarm hub (pages exist under `alarms/yokogawa/`, no hub) |
| `alarms/yokogawa/index.html` | `analyzers/yokogawa/tdls8000/alarms/` | Open TDLS8000 Alarms → | Button removed; card text kept | Possibly: a TDLS8000 alarm hub |
| `analyzers/ametek/index.html` | `analyzers/ametek/flash-point/` | Open Analyzer → | Button removed; card text kept | Owner to confirm whether an AMETEK flash point page is intended (`analyzers/flash-point/` does not name AMETEK) |
| `analyzers/yokogawa/ph/flxa402/flxa402.html` | `guides/ph/ph-sensor-failures.html` | Common pH Sensor Failures → | Button removed | Optional guide |
| `analyzers/yokogawa/ph/index.html` | `guides/ph/ph-calibration-guide.html`, `guides/ph/ph-sensor-failures.html` | two guide titles | List items removed (an unlinked guide title would imply the guide exists) | Optional guides |
| `guides/gc/yokogawa-chromatogram-reference.html`, `guides/ph/ph-alarm-decision-tree.html`, `guides/ph/ph-working-principle.html` | `guides/index.html` | Guides (breadcrumb) | Kept as plain text | A guides hub would reconnect 10 guide pages |
| `guides/ph/ph-alarm-decision-tree.html`, `guides/ph/ph-working-principle.html` | `guides/ph/index.html` | pH Measurement (breadcrumb) | Kept as plain text | Optional |
| `case-studies/biogas-moisture-sampling-failure.html` | `case-studies/index.html` | Case Studies (breadcrumb) | Kept as plain text | A case-study hub (4 orphan pages) |
| `learn/cems/module-{1..6}-*.html` | `about.html` | About (header nav) | Nav item removed | An About page, if wanted |

## Notes and items deferred

1. **Truncated source files.** `alarms/abb/calibration-failure.html`,
   `analyzers/biogas/analyzer-selection-guide-india.html`,
   `analyzers/biogas/satat-india-compliance-analyzers.html` and
   `guides/ph/ph-alarm-decision-tree.html` end mid-content in the repository.
   AH-G1 only appended the `includes.js` tag (and dropped the unparseable
   partial tag `<a clas` at the end of the first file). Content restoration
   belongs to AH-G2/AH-G3.
2. **Bare pages for AH-G2 template migration** (no shared header or styling):
   `alarms/ametek/888/decision-trees/{calibration-failure, heater-temperature-fault, high-sulfur-reading, sample-blockage}.html`,
   `analyzers/agilent/gc/{8860/8860, 8890/8890, 990micro/990-micro}.html`
   (inline styles), and the empty files `resources/index.html` (linked from the
   CEMS module and legacy headers), `alarms/yokogawa/decision-trees/zr22g/index.html`,
   `analyzers/siemens/gc/sitrans-cv/alarms-old.html`, and
   `community/contributors.html` (stub).
3. **Chrome is not standardized.** AH-G1 repaired loading only; 275 pages still
   use several header/footer variants. Normalization is AH-G2.
4. `analyzers/abb/gc/portable-ngc/index.html` is the Portable NGC folder page
   but its content is an alarm-tree list (title "ABB Portable NGC Alarms").
   Links to the missing `portable-ngc.html` now land there. Review with the
   duplicate register.
5. `assets/css/style.css` references `url("images/home-hero.png")`, which
   resolves to the missing `assets/css/images/home-hero.png`, so the intended
   hero background never shows. Fixing it would change the look of every hero,
   so it is reported (checker warning) for AH-G2, not changed.
6. `includes.js` highlights the active nav link before the header is injected,
   so the highlight never applies. Left as-is (design behaviour) for AH-G2.
7. **Statements for AH-G3 review** (unsupported figures presented as fact):
   "more than 70% of analyzer issues originate upstream"
   (`failures/sampling-system-failures.html`, `failures/index.html`),
   "90% of pH problems are caused by electrode condition"
   (`analyzers/yokogawa/ph/flxa402/flxa402.html`), "90% of Wobbe alarms
   originate from the sample system" (`analyzers/hobre/wobbe-index/alarm-codes.html`).
8. `blog/_blog-template.html` stays at its path: GitHub Pages' Jekyll build does
   not publish files starting with `_` (live URL returns 404), and
   `scripts/check-seo.py` asserts its location. It is classified as a
   non-public template in `scripts/check-links.py`.

## Privacy changes needing separate approval

- No privacy policy page exists on the site. With chat now opt-in, a short
  privacy notice could state that Tawk.to (live chat) and Formspree (contact
  form) are third-party processors used only when the visitor starts a chat or
  submits the form. Wording requires owner approval.
- `disclaimer.html` does not mention chat or the contact-form processor.

## Proposed survivor URL register (D4, for AH-G2 owner review)

Nothing here was changed in AH-G1. Proposal: keep the folder URL that already
has the model's canonical or inbound links; the other URL later gets a
canonical or a meta-refresh notice after review.

| Topic | Competing URLs | Proposed survivor |
| --- | --- | --- |
| Siemens MAXUM II | `analyzers/siemens/maxum-ii/` (+`maxum-ii.html`, `alarms/`), `analyzers/siemens/gc/maxum-ii/` (`alarms/`, `troubleshooting.html`) | `analyzers/siemens/maxum-ii/`, merging the gc/ alarm trees after review |
| Siemens SITRANS CV | `analyzers/siemens/sitrans-cv/` (`sitrans-cv.html`, `alarms/`), `analyzers/siemens/gc/sitrans-cv/` (index, `alarms/`) | Owner decision: gc/ has the longer page (1,113 words) |
| ABB PGC5000B | `pgc5000b/index.html`, `pgc5000b/pgc5000b.html` (identical text) | `analyzers/abb/gc/pgc5000b/` |
| Agilent 8860, 8890, 990 Micro | `<model>/index.html`, `<model>/<model>.html` | folder `index.html` |
| Yokogawa OX400 alarms | `alarms/yokogawa/ox400-*.html`, `alarms/yokogawa/decision-trees/ox400-*.html`, `alarms/yokogawa/decision-trees/ox400/*.html` (identical text sets) | `alarms/yokogawa/decision-trees/ox400/` |
| Yokogawa ZR22G trees | `decision-trees/zr22g-*.html`, `decision-trees/zr22g/*.html` | `decision-trees/zr22g/` (longer, TCC-1 reviewed) |
| Yokogawa TDLS8000, Rosemount 6888 alarms | `alarms/<vendor>/<model>-*.html`, `alarms/<vendor>/decision-trees/<model>-*.html` | Owner decision after content review |
| ABB AZ10 alarms | `alarms/abb/*.html`, `analyzers/abb/az10/alarms/*.html` (same titles) | `analyzers/abb/az10/alarms/` |
| AMETEK alarm hub | `alarms/index.html`, `alarms/ametek/index.html` (identical text) | `alarms/ametek/index.html`; `alarms/index.html` to become a vendor hub |
| Biogas selection (India) | `guides/biogas/choosing-analyzers-india.html`, `analyzers/biogas/analyzer-selection-guide-india.html` (truncated) | `guides/biogas/choosing-analyzers-india.html` |
