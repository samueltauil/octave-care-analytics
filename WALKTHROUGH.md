# Walkthrough: understanding capacity and early warning

Use this guide to run the demo and explain what the results mean. You do not need
previous Octave experience. Allow about 25 to 35 minutes with discussion. For a
shorter demo, follow the prompts in sections 2 through 5, then 7 and 8.

The two scenarios answer different questions. Bed capacity estimates how many
patients need a staffed bed. Early warning explores how an alert rule trades
faster detection against false alerts. Both use synthetic data and simplified
models. Neither is a validated tool for clinical or hospital investment decisions.

## Before you start

1. Install Octave and run the existing checks from the repository root.

   Windows PowerShell:

   ```powershell
   .\scripts\setup.ps1
   ```

   macOS or Linux:

   ```bash
   bash scripts/setup.sh
   ```

2. Open the repository as a project in the Copilot App. The project includes the
   canvas extension, the `octave-portability` skill and the `octave-reviewer`
   custom agent. The models also run from the command line without the app.
3. Run a capacity scenario once before presenting. The worker allows up to two
   minutes for cold graphics initialization. Later runs reuse the interpreter;
   timings depend on the machine, so wait for each result before changing another
   assumption.
4. Open **Bed capacity** and click **Reset**. Confirm 45 daily admissions, a
   4.8-day average stay, 265 staffed beds and a 25% seasonal increase. An existing
   panel may still contain assumptions from an earlier conversation.

The canvas puts explanations beside the controls and under the result cards.
Its labels use plain language; the code still uses terms such as `alos` and
`census`. The sections below connect the two.

## 1. Understand the data before interpreting the chart

Open [the stay extract](data/synthea_stays.csv) and
[the simulator](src/sim_census.m).

Synthea generates fictional patient histories. The 1,807 inpatient stays in this
repository are records from that generator, not observations of real patients.
The 1,456 resting-vital-sign records are synthetic too. This avoids using patient
identifiers or protected health information in the demo, but it does not establish
that the results describe any particular hospital.

The stay lengths have a **right-skewed distribution**: many relatively short stays
and a smaller number of long stays. The mean is higher than the median because
those long stays pull the average upward. A model in which every patient stays
exactly the average would hide this variation.

The simulator samples stay lengths from the extract, with replacement. This is
called **empirical resampling**. It keeps variation from the input distribution
without assuming a particular mathematical distribution for stay lengths. The
average-stay control rescales those sampled lengths. It does not model which
patients a discharge intervention would help or whether earlier discharge is safe.

In the CSV files, `-1` means a measurement was not recorded. It is not a negative
oxygen saturation or temperature. In the monitoring model, missing oxygen
saturation and temperature use explicit normal resting defaults. Those defaults
are modelling assumptions, not measurements.

Ask the audience: "What information disappears if we replace every stay with the
same 4.8 days?" Look for variation and the long-stay tail, not just the mean.

## 2. Establish the capacity baseline

Prompt:

> We're over capacity every winter. Show me what half a day of length of stay is worth.

Confirm the reset assumptions before discussing the answer. The default horizon
is 180 reported days. With the committed data and default capacity seed of 7,
expect roughly 243 patients on an average day, 296 on the busiest day, and 38 days
when demand exceeds the 265 staffed beds.

### Read the result cards

| Canvas label | Meaning | Why it matters |
| --- | --- | --- |
| Average patients | Average daily number needing a bed. The code calls this mean census. | Describes typical demand, not the busiest day. |
| Peak patients | Largest daily demand in this run. | Gives the minimum bed count that would cover this particular simulated season. |
| Average beds used | Average demand divided by staffed beds, expressed as a percentage. Often called occupancy. | An acceptable average can conceal severe shortages on busy days. |
| Days short of beds | Days when demand exceeds the staffed-bed count. | Measures how often the service is under pressure. |
| Bed-days short | Sum of the daily bed shortfalls. | Measures how much unmet demand accumulates, not just how often it happens. |
| Extra beds at peak | Peak demand minus staffed beds, with a minimum of zero. | Covers this run's peak only; it includes no reserve. |

A **staffed bed** has the people needed to care for its patient. An empty room
without staff does not supply the capacity represented by this control.

A **bed-day** means one bed for one day. If demand exceeds capacity by five beds
on each of two days, the shortfall is ten bed-days. The baseline run totals 439
bed-days short. These are not 439 distinct patients and are not a financial cost.
The model does not decide whether those patients board elsewhere, are diverted,
or have their admissions delayed.

### Read the two plots

The upper plot compares the number of patients needing beds with the dashed
staffed-bed line. Shading above that line marks demand the model cannot fit.
The dotted line is an estimate of average demand based on Little's Law.

The lower plot isolates the daily bed shortfall. Its total across all days is the
bed-days-short metric. The upper plot's vertical axis does not start at zero;
read its tick values rather than judging changes from the line's height alone.

The baseline averages about 92% occupancy but still has 38 shortage days.
Average occupancy and peak demand answer different planning questions.

## 3. Explain why length of stay changes bed demand

**Average length of stay**, abbreviated ALOS in the code, is the average time a
patient occupies a bed. **Census** means the number of patients present. In this
uncapped demand model, census can exceed the staffed-bed count; the excess is
unmet demand rather than extra physical beds appearing.

Little's Law relates flow, time and the number present in a stable system:

```text
Average patients present ~= admissions per day x average stay in days
Patients released from average demand ~= admissions per day x reduction in stay
```

The units explain the relationship: patients/day multiplied by days gives
patients. At a constant 45 admissions/day, reducing average stay by half a day
would reduce average demand by about `45 x 0.5 = 22.5` beds. With the default
seasonal increase, the run averages about 51 admissions/day, so the estimate is
closer to `51 x 0.5 = 25.5` beds.

This is an average relationship, not a formula for the busiest day. With seasonal
arrivals and a finite observation period, the dotted reference line is a useful
consistency check rather than a prediction that every daily census will match it.

### How the simulation produces a season

[The simulator](src/sim_census.m) samples a daily admissions count from a Poisson
distribution. That allows counts to vary around the expected rate instead of
admitting exactly 45 patients every day. It assumes independent arrivals under
that daily rate; real hospitals can have more clustering and scheduled activity.

The seasonal increase is a smooth bump in the expected admissions rate. A 40%
increase means the peak expected rate is `45 x 1.4 = 63` admissions/day. It does
not mean 40% more admissions on every day, and a sampled day can exceed 63. The
bump peaks 60% of the way through the horizon; it is not fitted to a local winter.

The model tracks admissions and scheduled discharges each day. It simulates and
discards 150 initial days before reporting the next 180. This **burn-in** reduces
the influence of its approximate starting population. It does not prove that
every possible parameter setting is free of startup effects.

Stays use whole bed-days. Random rounding avoids systematically rounding every
fractional stay upward, which would inflate demand. A minimum stay of one day is
still enforced, so this remains a daily approximation rather than a continuous
patient-flow model.

## 4. Test half a day less in hospital

Move **Average stay** from 4.8 to 4.3 days. Leave the other assumptions unchanged
and wait for the calculation to finish.

| Assumption | Average patients | Peak patients | Days short of beds | Bed-days short |
| --- | ---: | ---: | ---: | ---: |
| 4.8-day average stay | 243 | 296 | 38 | 439 |
| 4.3-day average stay | 217 | 263 | 0 | 0 |

The observed reduction in average demand is about 26 beds, close to the Little's
Law estimate. The reduction in shortages is not proportional to the change in
average stay: once the demand curve drops below capacity, its shortfall becomes
zero. That threshold explains why a modest change can remove many overflow days.

Avoid saying that half a day "solves winter capacity." This run peaks only two
beds below capacity. A different random season could exceed it. The model also
does not show that a real discharge programme can safely shorten stays by half a
day, or that releasing capacity produces an equivalent cash saving.

Optional experiment: raise **Seasonal increase** to 50%. Predict whether the
shortfall will return before looking at the result. Reset before the next step.

## 5. Ask how many beds a larger surge needs

Use an explicit baseline so that "unchanged length of stay" does not accidentally
refer to the improved 4.3-day scenario still on screen.

Prompt:

> Keep average stay at 4.8 days and daily admissions at 45. With 265 staffed beds
> and a 40% seasonal increase, how many beds would cover the peak in this run?

The agent should read the current state, set those assumptions, and inspect the
new result. At 265 beds, this run produces a peak of 325 patients, 81 days short
of beds and 2,068 bed-days short.

Prompt:

> Set staffed beds to 325 and check whether any shortage remains.

The same simulated demand now fits. That is **325 total staffed beds**, or **60
additional beds** compared with 265. Peak occupancy is exactly 100%, so this is a
minimum for one simulated season, not a resilient staffing recommendation.
Changing beds changes the capacity line; it does not change arrivals or stays.

For an actual plan, examine multiple random seeds and agree a tolerable shortage
risk. Check staffing, bed types and operational constraints against local data.
This model has no ICU-to-ward transfer restrictions, admission queue, infection
isolation rules or link between crowding and length of stay.

A fixed **random seed** makes a run reproducible with the same code, data and
parameters. It does not make the run typical or certain. Changing average stay
also changes how random draws are consumed, so equal seeds do not guarantee
identical admissions histories across every comparison.

## 6. Understand what the early-warning score represents

Prompt:

> Switch the canvas to the early warning scenario and reset it to defaults.

Confirm patient example 19, alert score 4, two readings in a row, a 30-minute
averaging setting and measurement noise of 1.4. The model generates 24 hours of
readings at five-minute intervals. The simulated decline begins at hour 14.

The resting measurements come from a synthetic patient record. The changing
readings are generated by [sim_vitals.m](src/sim_vitals.m), not recorded bedside
telemetry. They include daily variation, random measurement noise and occasional
sensor spikes. After hour 14, a simulated deterioration raises breathing rate,
pulse and temperature while lowering blood pressure and oxygen saturation.

**NEWS2**, the National Early Warning Score 2, assigns points to physiological
measurements and adds them. In this demo:

| Measurement | What it describes |
| --- | --- |
| Respiratory rate | Breaths per minute. |
| Oxygen saturation, or SpO2 | Estimated percentage of haemoglobin carrying oxygen. |
| Systolic blood pressure | Pressure during the heart's contraction. |
| Pulse | Heartbeats per minute. |
| Temperature | Body temperature in degrees Celsius. |

[news2_score.m](src/news2_score.m) applies the NEWS2 bands for these five
measurements using oxygen-saturation Scale 1. The full clinical system also
includes consciousness or new confusion and supplemental oxygen. This demo
omits those components, so the plotted value is a **physiological subtotal**, not
a complete clinical NEWS2 assessment. It does not diagnose sepsis or determine
an appropriate response for a real patient.

The alert controls below are an experimental rule layered on that subtotal.
They are not a replacement for the RCP escalation guidance or a local protocol.

## 7. Follow a reading through the alert rule

The model uses this sequence:

```text
Vital-sign readings -> NEWS2 subtotal -> average recent scores -> alert rule
```

### Average recent readings instead of reacting to every spike

**Average over** controls a trailing moving average. At the 30-minute setting,
the model averages the latest six available scores once the window is full.
At the beginning of the stream, it uses the readings available so far.

Averaging can reduce the effect of a brief sensor spike. It also mixes the first
signs of real decline with earlier, more stable readings, which can delay an
alert. Longer averaging is not automatically better.

The window is **trailing**: it uses the current and earlier scores only. A centred
window would include future readings. Using those to claim earlier detection
would be **look-ahead bias**; a bedside monitor cannot act on a future reading.

### Require the score to stay high

**Score needed to alert** is the threshold applied to the averaged score.
**Readings needed** is the number of consecutive readings at or above it, also
called persistence.

With two readings required, a qualifying score at 14:30 followed by another at
14:35 can trigger an alert at 14:35. This is a five-minute gap between readings,
not an automatic ten-minute wait. Any intervening reading below the threshold
resets the count.

Once an episode triggers an alert, staying above the threshold does not generate
a new alert at every sample. The score must fall below the threshold before the
rule can alert again. This **re-arming** avoids counting one sustained episode as
dozens of separate alerts.

Point at **decline begins** and the shaded region. **Onset** in the code means this
known start time. Detection delay measures from that point, not from the middle
of the deterioration or from the first high reading.

## 8. Compare false alerts with detection delay

With the default patient and settings, expect:

| Score needed to alert | Detection delay | Alerts before decline | False alerts per day |
| --- | ---: | ---: | ---: |
| 4 | 45 minutes | 8 | 13.7 |
| 5 | 70 minutes | 0 | 0.0 |

Raise the score from 4 to 5 while holding the other controls fixed. For this
patient, the rule stops producing pre-decline alerts but detects the simulated
decline 25 minutes later. The canvas shows detection delay in minutes; the raw
model output keeps `time_to_recognition_h` in hours.

**Alerts before decline** counts alerts before the known start of deterioration.
The model calls them false alerts because the simulated event has not begun.
That label does not mean every such alert in a real ward would be unnecessary;
other problems could warrant attention. Frequent unhelpful alerts can contribute
to **alert fatigue**, where staff become less responsive to alarms.

**False alerts per day** is a rate, not the count across this entire trace. The
default eight pre-decline alerts occur in the 14 stable hours before onset:

```text
8 alerts / 14 hours x 24 hours = about 13.7 alerts/day
```

Now lower the threshold to 3. For this patient, an earlier alarm does not clear
in time to produce a new alert after deterioration starts. The canvas reports
**alarm never cleared**. A permanently active alarm is not proof of useful early
detection.

Try increasing **Average over** or **Readings needed**, one at a time. Predict the
effect before running. Finally try a different patient example: a setting that
looks good for one baseline may perform differently for another. This single
trace cannot establish sensitivity, specificity or clinical effectiveness.

## 9. Explain how the person and agent share the canvas

The controls and the agent act on the same scenario state. The agent should read
that state before reasoning about it, because a person may have moved a slider.

| Action | Purpose | Why it is useful |
| --- | --- | --- |
| `get_model` | Read current assumptions and the latest result. | Grounds an answer in the displayed run rather than a remembered number. |
| `set_params` | Change selected assumptions and run again. | Keeps unspecified settings, so comparisons can change one assumption at a time. |
| `run` | Run again, optionally switching scenario or theme. | Produces a measured result for the chosen assumptions. |
| `render_figure` | Return the current figure's file paths. | Lets another tool use the rendered output. |
| `export` | Save SVG, PNG where export succeeds, and a reproduction snippet. | Keeps a figure and its generating assumptions together. |

Switching scenarios resets to that scenario's defaults. A partial parameter
update does not. Wait for the requested calculation to finish, then confirm the
settings and result belong to the same run before interpreting them.

Prompt:

> Export the current scenario for a presentation, including its Octave snippet.

The export action writes to `assets/` by default. There is no separate Export
button in the panel. **Code to repeat this simulation** and **Copy** provide the
snippet without an export. Keep the repository revision and data with the snippet
so changes to defaults or source data do not silently change a later reproduction.

## 10. Show what runs behind the panel

```text
Person or agent changes assumptions
                |
                v
Extension queues a request -> file mailbox -> resident octave-cli worker
                ^                                      |
                |                                      v
Canvas displays SVG + results <- JSON response <- run_scenario.m
```

A **resident worker** stays running between requests. It avoids starting a new
Octave interpreter for every slider movement. The extension queues requests
because the worker handles one at a time. Slider changes are briefly debounced,
which means the panel waits for a pause in dragging before submitting a run.

The **file mailbox** contains small JSON request and response files. The extension
and worker finish writing a temporary file before renaming it into place, so the
other side does not read a half-written request. This repository uses files
because its Windows Octave stdin-pipe approach was unreliable.

**Headless rendering** means creating a figure without opening a desktop plot
window. [new_figure.m](src/new_figure.m) selects gnuplot per figure.
[save_figure.m](src/save_figure.m) prefers SVG, a vector format that remains sharp
when resized. PNG is a raster fallback. The panel draws its own text legend, and
the plot uses solid pre-blended shading rather than transparency, to accommodate
the chosen renderer. Fonts are still necessary even without a visible window.

The console view is labelled **Run details and errors**. Open it when a failure
needs diagnosis; a successful parameter change should not require reading logs.

## 11. Connect the demo to reusable engineering practices

| Repository resource | What it supplies | What to explain |
| --- | --- | --- |
| [Octave portability skill](.github/skills/octave-portability/SKILL.md) | Reusable instructions for working with this stack. | Skills supply task-specific knowledge; they do not execute the simulation. |
| [Octave reviewer](.github/agents/octave-reviewer.md) | A specialist review role for `.m` changes. | It looks for numerical mistakes such as biased rounding and future-data leakage, rather than formatting preferences. |
| [Canvas extension](.github/extensions/octave-canvas/extension.mjs) | Executable integration between the app and Octave. | The extension supplies the controls, actions and worker connection. |
| [Numerical tests](tests/run_tests.m) | Assertions about model behaviour and rendering. | A script finishing successfully is weaker evidence than checking the relationship it is supposed to preserve. |
| [Canvas UI tests](tests/canvas_ui.test.mjs) | Explanations linked to controls, readable result help and matching line styles. | Clear wording must remain visible and accessible when the panel renders. |
| [Worker tests](tests/octave_worker.test.mjs) | Slow-start, timeout-retry and stale-process-event checks. | Operational recovery matters even when the mathematics is unchanged. |
| [CI workflow](.github/workflows/octave-ci.yml) | Repeatable checks on GitHub Actions. | CI runs the worker tests, installs Octave with gnuplot and fonts, and renders both scenarios as artifacts. |

Ask why calling `poissrnd()` directly would break the portability requirement.
It comes from an optional statistics package, while this project targets core
Octave. The simulator therefore implements its small Poisson sampler locally.

If there is a relevant `.m` diff, ask the `octave-reviewer` agent to review it.
Use an existing or prepared diff rather than changing the model just to create a
demo. Then open an actual CI run and inspect its results and figure artifacts;
do not assume the latest run is green.

The numerical tests check Little's Law within an 8% tolerance in a non-seasonal
case, the effect of reducing average stay, and that trailing smoothing cannot
anticipate a step change. They also check the false-alert/detection-delay tradeoff
for the selected test cases. These are regression checks, not clinical validation.

To run checks yourself from the repository root:

```powershell
octave-cli --no-gui --norc --quiet tests\run_tests.m
node --test tests\octave_worker.test.mjs tests\canvas_ui.test.mjs
```

The canvas JavaScript tests require Node.js 22 or later. On macOS/Linux, use `/`
in the script paths. If `octave-cli` is not on PATH, use the installed executable's full
path; in PowerShell, prefix a quoted executable path with `&`.

## 12. Close with the limits of the answer

Ask the audience to explain why an average occupancy below 100% can coexist with
shortages, and why fewer false alerts can come with later detection. Both answers
should refer to the model's assumptions and the plots, not just a headline number.

A useful handoff records the assumptions, observed result and remaining
uncertainty. For example: "At a 4.8-day average stay and 40% peak seasonal
increase, this simulated season needs 325 staffed beds. That is 60 more than our
starting scenario, with no reserve at the peak. We still need local calibration
and a shortage-risk target before using it as a staffing plan."

## If something goes wrong

| Symptom | What to check |
| --- | --- |
| Octave not found | Install Octave or configure `OCTAVE_BIN` to its executable in the environment inherited by the Copilot App. |
| Repository not found | Configure `OCTAVE_REPO_ROOT` to this repository's directory. |
| First run is slow | Cold graphics startup can take over a minute. Allow up to two minutes and inspect Run details and errors if it fails. |
| Startup timeout | Click Run to start a fresh worker. A timed-out startup is discarded rather than permanently cached. If it repeats, inspect the console and check headless export separately. |
| Figure is blank or SVG export fails | Read the actual error. Check gnuplot installation and discovery; an SVG-terminal query failure can also be transient. Retry, or reopen the panel if needed. Do not treat every blank figure as proof that Octave is missing. |
| `ft_text_renderer: invalid bounding box` | Check fonts. On Debian/Ubuntu, install `fontconfig` and `fonts-dejavu-core`; CI also installs `fonts-freefont-otf`. |
| `Synthea extract not found` | Check that the committed `data/*.csv` files are present. |
| Result differs from the table | Confirm the scenario, all assumptions, code/data revision and seed. Wait for the pending run to finish. |

Setting an environment variable in an unrelated terminal does not update an
already-running app. Relaunch the app from the configured environment when
needed. To isolate model or rendering failures from the canvas integration, run
`examples\01_capacity_planning.m` or `examples\02_early_warning.m` with
`octave-cli --no-gui --norc --quiet` from the repository root.

## Official references

- [Synthea](https://synthetichealth.github.io/synthea/) explains the synthetic
  patient generator and why its records are realistic but not real patients.
- [RCP NEWS2](https://www.rcp.ac.uk/resources/national-early-warning-score-news-2/)
  describes the full scoring system and provides the clinical reference material.
  Use it to distinguish that system from this demo's partial score and alert rule.
- [GNU Octave: printing and saving plots](https://docs.octave.org/latest/Printing-and-Saving-Plots.html)
  documents figure export and output formats.
- [GitHub: agent skills](https://docs.github.com/en/copilot/concepts/customizations/agent-skills)
  explains reusable skill instructions. The project files linked above define
  the particular skill, reviewer and canvas used here.
