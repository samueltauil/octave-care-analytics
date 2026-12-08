# Care Traffic Control

Hospital bed capacity and clinical deterioration, modelled in GNU Octave and
driven live from a GitHub Copilot canvas.

Two models you can drag sliders on while an agent reads the same numbers:

- Bed capacity: how much capacity does length of stay actually buy you?
- Early warning: how soon can you spot a deteriorating patient without flooding
  the ward with false alarms?

It runs on free software and synthetic data, so there is no MATLAB licence to buy
and no data access request to file.

![The bed capacity scenario running in a Copilot canvas panel: census plot, legend, metrics strip, reproducible Octave snippet and live parameter sliders](assets/canvas_capacity.png)

The panel above is the canvas itself. Octave renders the figure headlessly, the
panel draws everything around it, and the sliders on the right re-run the model in
about a second.

## Quickstart

```bash
git clone https://github.com/<you>/octave-care-analytics
cd octave-care-analytics

bash scripts/setup.sh        # macOS/Linux   (Windows: powershell scripts\setup.ps1)
```

Then open the folder as a project in the Copilot App and ask:

> We're over capacity every winter. Show me what half a day of length of stay is worth.

The canvas opens itself. Drag the **Average stay** slider.

For the step-by-step teaching guide, worked examples and model limitations, see
[the walkthrough](WALKTHROUGH.md). The canvas explains each control and result card.

Everything also runs standalone from a shell:

```bash
octave-cli --no-gui --norc --quiet examples/01_capacity_planning.m
octave-cli --no-gui --norc --quiet examples/02_early_warning.m
octave-cli --no-gui --norc --quiet tests/run_tests.m
node --test tests/octave_worker.test.mjs tests/canvas_ui.test.mjs  # Node.js 22+
```

## The two scenarios

### Bed capacity

Lengths of stay are resampled from the 1,807 synthetic inpatient stays in the Synthea
extract, so the distribution keeps its right skew: a short median with a long tail
of complex patients. Resampling keeps the input variation rather than imposing
a fitted distribution for stay lengths. The length-of-stay slider rescales the
empirical distribution to a target mean, so the shape stays empirical while the
mean becomes the scenario you are testing.

The model is a day-by-day census with Poisson arrivals and a seasonal surge. The
first 150 days are simulated and discarded, so you are looking at steady state
rather than a warm-up artefact.

Little's Law does most of the work here: mean census is roughly admissions/day ×
ALOS. At 45 admissions a day, one day of ALOS is worth about 45 beds.

| Average stay (days) | Average patients | Average beds used | Days short of beds | Bed-days short |
| ---: | ---: | ---: | ---: | ---: |
| 5.4 | 273 | 103% | 97 | 2,557 |
| 4.8 | 243 | 92% | 38 | 439 |
| 4.3 | 217 | 82% | 0 | 0 |

*(265 staffed beds, 45 admissions/day, 25% seasonal surge)*

### Early warning

A 24-hour bedside stream for one patient, sampled every five minutes. The
patient's resting vitals are a real row from the Synthea baseline extract (1,456
patients). The high-frequency telemetry on top of that is simulated, because
Synthea does not produce continuous monitoring data.

Each sample is scored with the published NEWS2 table (RCP National Early Warning
Score 2, SpO2 Scale 1) across respiratory rate, saturation, systolic pressure,
pulse and temperature. A sepsis-like deterioration begins partway through.

The alerting rule is threshold plus persistence, smoothed with a trailing moving
average. It has to be trailing rather than centred, because a bedside monitor
cannot see the future; a centred window would let the detector react before the
event and make early warning look better than it is.

The tradeoff between the two failure modes is direct:

| Alert score | Detection delay | False alerts per day |
| ---: | ---: | ---: |
| 3 | alarm never cleared | 12.0 |
| 4 | 45 min | 13.7 |
| 5 | 70 min | 0.0 |
| 6 | 85 min | 0.0 |
| 7 | 95 min | 0.0 |

A threshold below the patient's own resting score leaves the alarm permanently on,
so it carries no information at all. A high threshold finds the patient late.
Alert fatigue is the usual reason wards stop trusting these systems, and the
sliders let you see what avoiding it costs.

![The early warning scenario in the canvas panel: NEWS2 score with the deterioration window shaded, eight false alerts before onset, and the true detection 45 minutes after](assets/canvas_monitoring.png)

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

One caveat about the data. SpO2 and temperature are only charted when there is a
clinical reason to, so requiring them would select almost exclusively for
already-sick patients. They are optional in the extract and written as `-1` when
absent, which is a fair reflection of how sparse real EHR vitals are.

## Interacting with the canvas

The panel and the agent drive one shared state. Anything you change with a slider,
the agent can read; anything the agent changes shows up in the panel.

| Element | What it does |
| --- | --- |
| Tabs (top left) | Switch scenarios. Switching resets to that scenario's defaults. |
| `◐ Theme` | Toggle dark/light. Re-renders in Octave, not just CSS. |
| Status pill | `ready` / `running` / `error`. |
| Figure, legend, metrics | The SVG Octave produced, plus chrome drawn by the panel. Changed metrics are highlighted. |
| Run details and errors | Collapsed by default; open it when something looks wrong. |
| Code to repeat this simulation and `Copy` | The `.m` lines that reproduce exactly what's on screen. |
| Try different assumptions | Sliders and selects. Dragging is debounced (~260 ms) and runs are queued, so you can drag freely. |
| `Reset` / `Run` | Back to defaults, or force a re-render. |

Plain language maps onto the canvas actions:

| Say something like | Action | Effect |
| --- | --- | --- |
| "show me the capacity picture" | `run` | Opens/switches scenario and renders |
| "cut length of stay to 4.3 days" | `set_params` | Merges into current params, clamped to slider range |
| "how many bed-days are we losing?" | `get_model` | Reads current state without re-running |
| "export this for the board pack" | `export` | SVG, PNG and the `.m` snippet into `assets/` |

Two things worth knowing. Partial updates merge, so `set_params { alos: 4.3 }`
leaves the other parameters alone and only a scenario switch resets them. And the
agent should call `get_model` before it reasons about numbers, because you may
have moved a slider since its last run.

Each open panel is an independent instance with its own Octave worker and
parameter state, so a second panel gives you a side-by-side comparison.

Cold starts allow up to two minutes for Octave's graphics warm-up. If that limit
is exceeded, the canvas reports a timeout and stops that worker. Click `Run` to
retry with a fresh worker; the failed startup is not cached.
The extension sets `GNUTERM=dumb` for its headless processes to avoid opening
an interactive gnuplot terminal during startup. Figure exports still explicitly
select SVG or PNG; your shell's environment is unchanged.
On Windows, an export retries once, with a warning, if gnuplot starts too slowly
for Octave's terminal-capability query. Other export errors are not retried.

## How the canvas works

```
Copilot panel  ──HTTP──►  extension.mjs  ──file mailbox──►  octave-cli (src/oc_serve.m)
      ▲                        │                                      │
      └──── SVG + metrics ─────┴──────────────────────────────────────┘
```

- `src/oc_serve.m` is a resident worker: it polls a mailbox directory for JSON
  requests and writes JSON responses back, keeping the interpreter warm.
  Interactive runs reuse the worker; cold graphics initialization can take over
  a minute, with a two-minute limit.
- `src/oc_main.m` is the equivalent one-shot path, used by CI and standalone
  execution.
- `src/run_scenario.m` is the single entry point both share.

Octave renders only the data into a themed SVG, and the panel draws the chrome
around it: title, legend chips, metrics. That split is partly aesthetic, since
HTML text is sharper and picks up the theme, and partly forced, because the
gnuplot toolkit silently drops Octave legends.

## Copilot App features exercised

| Feature | Where |
| --- | --- |
| Canvas extension | `.github/extensions/octave-canvas/` |
| Canvas actions | `run`, `set_params`, `get_model`, `render_figure`, `export` |
| Skill | `.github/skills/octave-portability/` (core-only Octave and headless graphics) |
| Custom agent | `.github/agents/octave-reviewer.md` (reviews numerics, not formatting) |
| GitHub Actions | `.github/workflows/octave-ci.yml` runs `apt install octave`, the test suite, and uploads figures |

## MATLAB compatibility

The `.m` code runs on both. It avoids the `signal`, `control` and `statistics`
packages, so the Poisson sampler, the NEWS2 table, the moving average and the
empirical resampling are all written out directly. That is what keeps CI working
on a bare `apt install octave`. Caveats for MATLAB users:

- Figures are created through `new_figure.m`, which forces the gnuplot toolkit.
  On MATLAB, drop that call and use the default renderer.
- Double-quoted strings and `printf` are Octave idioms; MATLAB accepts both but
  prefers `'...'` and `fprintf`.
- `parse_opts.m` stands in for `inputParser` and `arguments` blocks.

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
tests/run_tests.m                   numerical and rendering assertions
tests/*.test.mjs                    canvas UI and worker recovery tests
examples/                           standalone versions of both scenarios
scripts/                            setup, and the Synthea extractor
WALKTHROUGH.md                      a guided tour, with timings
```

## Licence

MIT. See [LICENSE](LICENSE). Synthea is Apache-2.0, and the committed extracts are
synthetic data generated with it.
