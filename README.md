# octave-care-analytics

Interactive hospital operations analytics in GNU Octave, driven from a GitHub
Copilot canvas.

Two questions that decide whether a hospital runs well, worked as live models you
can drag sliders on while an agent reads the same numbers and reasons about them:

- **Bed capacity** — how much capacity does length of stay actually buy you?
- **Early warning** — how soon can you spot a deteriorating patient without
  drowning the ward in false alarms?

Everything runs on free software and synthetic data. No MATLAB licence, no
toolboxes, no PHI, nothing to request access to.

![Bed capacity analysis rendered by Octave in the Copilot canvas](assets/capacity_dark.png)

## Quickstart

```bash
git clone https://github.com/<you>/octave-care-analytics
cd octave-care-analytics

bash scripts/setup.sh        # macOS/Linux   (Windows: powershell scripts\setup.ps1)
```

Then open the folder as a project in the Copilot App and ask:

> We're over capacity every winter. Show me what half a day of length of stay is worth.

The canvas opens itself. Drag the **length of stay** slider.

Everything also runs standalone from a shell:

```bash
octave-cli --no-gui --norc --quiet examples/01_capacity_planning.m
octave-cli --no-gui --norc --quiet examples/02_early_warning.m
octave-cli --no-gui --norc --quiet tests/run_tests.m
```

## The two scenarios

### Bed capacity

Lengths of stay are **resampled from 1,807 real inpatient stays** in the Synthea
extract, so the distribution keeps its true right skew: a short median with a long
tail of complex patients. That tail is what makes bed planning hard, and an
exponential fit would flatten it. The `length of stay` slider rescales that real
distribution to a target mean — the shape stays real, the mean is the scenario.

The model is a day-by-day census with Poisson arrivals, a seasonal surge, and a
150-day burn-in that is simulated and discarded so you are always looking at
steady state rather than a warm-up artefact.

Little's Law is the punchline: **mean census ≈ admissions/day × ALOS**. At 45
admissions a day, every day of ALOS is worth about 45 beds.

| ALOS | Mean census | Occupancy | Days over capacity | Bed-days lost |
| ---: | ---: | ---: | ---: | ---: |
| 5.4 | 273 | 103% | 97 | 2,557 |
| 4.8 | 243 | 92% | 38 | 439 |
| 4.3 | 217 | 82% | 0 | 0 |

*(265 staffed beds, 45 admissions/day, 25% seasonal surge)*

### Early warning

A 24-hour bedside stream for one patient, sampled every five minutes. The
patient's resting vitals are a **real row from the Synthea baseline extract**
(1,456 patients); the high-frequency telemetry on top of it is simulated, because
Synthea does not produce continuous monitoring data.

Each sample is scored with the **real NEWS2 table** (RCP National Early Warning
Score 2, SpO2 Scale 1) across respiratory rate, saturation, systolic pressure,
pulse and temperature. A sepsis-like deterioration begins partway through.

The alerting rule is threshold-plus-persistence, smoothed with a **trailing**
moving average — trailing, not centred, because a bedside monitor cannot see the
future, and a centred window would make early warning look better than it is.

The tradeoff is the whole point, and it is unforgiving:

| Alert threshold | Time to recognition | False alerts/day |
| ---: | ---: | ---: |
| 3 | alarm never cleared | 12.0 |
| 4 | 0.75 h | 13.7 |
| 5 | 1.17 h | 0.0 |
| 6 | 1.42 h | 0.0 |
| 7 | 1.58 h | 0.0 |

Set the threshold below the patient's own resting score and the alarm is simply
always on. Set it high and you find them late. This is why early-warning systems
get switched off, and it is a slider you can drag.

## Synthetic data

Clinical inputs come from [Synthea](https://github.com/synthetichealth/synthea),
an open-source synthetic patient generator. Synthea output contains no PHI and is
safe to redistribute, so two small numeric extracts are committed here:

| File | Rows | Contents |
| --- | ---: | --- |
| `data/synthea_stays.csv` | 1,807 | Acute inpatient stays: length of stay, age, ICU flag |
| `data/synthea_baselines.csv` | 1,456 | Per-patient resting vitals for NEWS2 |

They are numeric-only so the Octave side reads them with a plain `dlmread` and no
CSV parsing, and they total about 60 KB. You do not need Java or Synthea to use
this repository.

To regenerate or enlarge them:

```bash
# needs Java 11+; the standalone jar avoids the gradle build entirely
curl -L -o synthea.jar \
  https://github.com/synthetichealth/synthea/releases/download/master-branch-latest/synthea-with-dependencies.jar
java -jar synthea.jar -p 1500 -s 20240101 --exporter.csv.export=true \
  --exporter.fhir.export=false --exporter.baseDirectory=./out

node scripts/extract_synthea.mjs out/csv data
```

A note on what is real: SpO2 and temperature are only charted when there is a
clinical reason to, so requiring them would select almost exclusively for
already-sick patients. They are optional in the extract and written as `-1` when
absent — which is itself a fair reflection of how sparse real EHR vitals are.

## Interacting with the canvas

The panel and the agent drive **one shared state**. Anything you change with a
slider, the agent can read; anything the agent changes shows up in the panel.

| Element | What it does |
| --- | --- |
| Tabs (top left) | Switch scenarios. Switching resets to that scenario's defaults. |
| `◐ Theme` | Toggle dark/light — re-renders in Octave, not just CSS. |
| Status pill | `ready` / `running` / `error`. |
| Figure + legend + metrics | The SVG Octave produced, plus chrome drawn by the panel. Changed metrics are highlighted. |
| Octave console | Collapsed by default; open it when something looks wrong. |
| Snippet + `Copy` | The `.m` lines that reproduce exactly what's on screen. |
| Parameters sidebar | Sliders and selects. Dragging is debounced (~260 ms) and runs are queued, so you can drag freely. |
| `Reset` / `Run` | Back to defaults / force a re-render. |

Plain language maps onto the canvas actions:

| Say something like | Action | Effect |
| --- | --- | --- |
| "show me the capacity picture" | `run` | Opens/switches scenario and renders |
| "cut length of stay to 4.3 days" | `set_params` | Merges into current params, clamped to slider range |
| "how many bed-days are we losing?" | `get_model` | Reads current state **without** re-running |
| "export this for the board pack" | `export` | SVG + PNG + `.m` snippet into `assets/` |

Two things worth knowing:

- **Partial updates merge.** `set_params { alos: 4.3 }` leaves the other
  parameters alone. Switching scenarios resets to that scenario's defaults.
- **The agent should call `get_model` before it reasons about numbers**, because
  you may have moved a slider since its last run.

Each open panel is an independent instance with its own Octave worker and
parameter state, so a second panel gives you a side-by-side comparison.

## How the canvas works

```
Copilot panel  ──HTTP──►  extension.mjs  ──file mailbox──►  octave-cli (src/oc_serve.m)
      ▲                        │                                      │
      └──── SVG + metrics ─────┴──────────────────────────────────────┘
```

- `src/oc_serve.m` is a resident worker: it polls a mailbox directory for JSON
  requests and writes JSON responses back, keeping the interpreter warm. A warm
  render takes about a second; a cold one takes four.
- `src/oc_main.m` is the equivalent one-shot path, used by CI and exports.
- `src/run_scenario.m` is the single entry point both share.

Octave renders only the **data** into a themed SVG; the panel draws all the
**chrome** (title, legend chips, metrics). That is partly aesthetic — HTML text is
sharper and themeable — and partly necessity, because the gnuplot toolkit silently
drops legends.

## Copilot App features exercised

| Feature | Where |
| --- | --- |
| **Canvas extension** | `.github/extensions/octave-canvas/` |
| **Canvas actions** | `run`, `set_params`, `get_model`, `render_figure`, `export` |
| **Skill** | `.github/skills/octave-portability/` — core-only Octave and headless graphics |
| **Custom agent** | `.github/agents/octave-reviewer.md` — reviews numerics, not formatting |
| **GitHub Actions** | `.github/workflows/octave-ci.yml` — `apt install octave`, run the suite, upload figures |

## MATLAB compatibility

The `.m` code runs on both, and deliberately avoids the `signal`, `control` and
`statistics` packages/toolboxes — the Poisson sampler, the NEWS2 table, the
moving average and the empirical resampling are all implemented directly. That is
what keeps CI working on a bare `apt install octave`. Caveats for MATLAB users:

- Figures are created through `new_figure.m`, which forces the **gnuplot**
  toolkit. On MATLAB, drop that call and use the default renderer.
- Double-quoted strings and `printf` are Octave idioms; MATLAB accepts both but
  prefers `'...'` and `fprintf`.
- `parse_opts.m` stands in for `inputParser`/`arguments` blocks.

## Environment variables

| Variable | Purpose |
| --- | --- |
| `OCTAVE_BIN` | Path to `octave-cli` if it isn't on `PATH` |
| `OCTAVE_REPO_ROOT` | Path to this repository, if the extension can't find it |
| `OC_FORMATS` | `svg` (default, fast) or `svg,png` |
| `OC_OUTDIR` | Where `oc_main.m` writes figures |
| `OC_THEME` | `dark` or `light` |

## Repository layout

```
.github/extensions/octave-canvas/   canvas extension (host, worker client, UI, scenario specs)
.github/skills/octave-portability/  skill: core-only Octave + headless graphics
.github/agents/octave-reviewer.md   custom review agent
.github/workflows/octave-ci.yml     CI
data/                               committed Synthea extracts
src/                                the .m library, theme, plotting, worker bridge
tests/run_tests.m                   67 assertions, no framework
examples/                           standalone versions of both scenarios
scripts/                            setup, and the Synthea extractor
WALKTHROUGH.md                      a guided tour, with timings
```

## Licence

MIT — see [LICENSE](LICENSE). Synthea is Apache-2.0; the committed extracts are
synthetic data generated with it.
