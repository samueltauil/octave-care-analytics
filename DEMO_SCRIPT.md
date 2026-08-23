# Demo script — "MATLAB-style engineering in Copilot App, on free Octave"

**Runtime:** ~12 minutes. **Audience:** engineers who associate this kind of work with
a MATLAB licence.

**Before you start**
- `bash scripts/setup.sh` (or `scripts\setup.ps1`) — tests must pass.
- Open the repo as a project in the Copilot App so `.github/extensions/`,
  `.github/skills/` and `.github/agents/` are picked up.
- Close any previously open Octave canvas so the first open is a clean one.
- Have the GitHub Actions tab open in a second window.

---

## Beat 1 — The setup (1 min)

> "This is a signal-processing repo. No MATLAB, no toolboxes — stock GNU Octave, core
> functions only. Everything you're about to see, you can clone and run for free."

Show `src/`. Point at `design_lowpass.m`: the windowed sinc and the window functions
are written out by hand because there is no `signal` package.

## Beat 2 — Ask for the analysis (2 min)

Prompt:

> Design a low-pass filter for the noisy sensor signal in this repo and show me the
> time and frequency domain.

The agent opens the **Octave canvas**. The panel renders:
- the two-panel themed figure (time domain, frequency domain),
- a legend of the series,
- a metrics strip: −3 dB point, stopband attenuation, hum rejection, SNR gain,
- the reproducible `.m` snippet.

> "That figure was rendered by Octave, headless, and handed to the panel as SVG."

## Beat 3 — Drag the slider (2 min) ← **the money shot**

Drag the **cutoff** slider from 40 Hz down to 15 Hz. The figure and every metric
update in about a second, with no chat round-trip.

> "This is the part that matters. The canvas isn't a screenshot — it's a live surface.
> I'm exploring the design space myself, and the agent is watching the same state."

Drag **order** up to 128 and watch the stopband deepen.

## Beat 4 — Hand it back to the agent (2 min)

Prompt:

> The 60 Hz hum is still audible. Fix it and tell me what you traded away.

The agent calls `get_model`, reads the *actual* numbers off the current run, changes
the parameters through `set_params`, and explains the tradeoff (sharper transition
costs taps, which costs group delay). The panel updates as it talks.

> "It didn't guess. It read the measurement it just produced."

## Beat 5 — Switch domains: PID tuning (2 min)

Prompt:

> Switch the canvas to the PID demo.

Opens on the deliberately bad gains: **48.6% overshoot**. Drag `kd` up and `kp` down,
or ask the agent to tune it. Land near `Kp 4, Ki 2, Kd 0.4` → **1.9% overshoot**.

Hit **Export** — presentation-ready SVG + PNG + the `.m` snippet land in `assets/`.

## Beat 6 — Everything around the canvas (2 min)

- **Skill:** ask "why can't I just call `hamming()` here?" — the `octave-signals`
  skill answers with the real portability rules, including the headless-graphics
  gotchas that took hours to find.
- **Custom agent:** run `octave-reviewer` on the diff. It reviews numerics and
  Octave portability, not formatting.
- **CI:** show the green `octave-ci` run — `apt install octave`, 31 assertions,
  both figures rendered headlessly and uploaded as artifacts.

## Beat 7 — Close (1 min)

> "A canvas extension is roughly 700 lines of JavaScript. It turned a repo of `.m`
> files into an interactive instrument that the human and the agent drive together —
> on a stack that costs nothing."

---

## If something goes wrong

| Symptom | Fix |
| --- | --- |
| Panel says Octave not found | `export OCTAVE_BIN=/path/to/octave-cli`, reload extensions |
| Panel says repo not found | `export OCTAVE_DEMO_ROOT=/path/to/this/repo` |
| First run is slow (~4 s) | Expected — that's interpreter start-up. Every run after is ~1 s. Do one throwaway run before the demo. |
| Figure is blank | gnuplot is missing: `apt install gnuplot-nox` / `brew install gnuplot` |
