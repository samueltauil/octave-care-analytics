# octave-copilot-canvas-demo

A demo repository showing off the newest **GitHub Copilot App** capabilities —
above all **canvas extensions** — on MATLAB-style engineering work, running on
**GNU Octave**. No MATLAB licence, no toolboxes, no paid services. Clone it and
reproduce the whole thing.

![Filter analysis rendered by Octave in the Copilot canvas](assets/filter_dark.png)

## What it is

`.m` files in `src/` do real signal-processing and control-systems work. A custom
canvas extension runs them through Octave headlessly and renders the result in the
Copilot side panel as a themed figure, a legend, a metrics strip and a reproducible
snippet — with sliders you can drag to explore the design space live, while the agent
reads the same state and reasons about it.

**Warm run: ~1 second.** A persistent Octave worker stays resident, so dragging a
slider feels interactive rather than like re-running a script.

## Quickstart

```bash
git clone https://github.com/<you>/octave-copilot-canvas-demo
cd octave-copilot-canvas-demo

bash scripts/setup.sh        # macOS/Linux   (Windows: powershell scripts\setup.ps1)
```

Then open the folder as a project in the Copilot App and ask:

> Design a low-pass filter for the noisy sensor signal in this repo and show me the
> time and frequency domain.

The canvas opens itself. Drag the **cutoff** slider.

Prefer the shell? Everything works standalone:

```bash
octave-cli --no-gui --norc --quiet examples/01_filter_design.m
octave-cli --no-gui --norc --quiet examples/02_pid_tuning.m
octave-cli --no-gui --norc --quiet tests/run_tests.m
```

## Interacting with the canvas

The panel and the agent drive **one shared state**. Anything you change with a
slider, the agent can read; anything the agent changes shows up in the panel.

**The panel**

| Element | What it does |
| --- | --- |
| Tabs (top left) | Switch between the filter and PID demos. Switching resets to that demo's defaults. |
| `◐ Theme` | Toggle dark/light — re-renders the figure in Octave, not just the CSS. |
| Status pill | `ready` / `running` / `error`. |
| Figure + legend + metrics | The SVG Octave produced, plus chrome drawn by the panel. Changed metrics are highlighted. |
| Octave console | Collapsed by default; open it when something looks wrong. |
| Snippet + `Copy` | The `.m` lines that reproduce exactly what's on screen. |
| Parameters sidebar | Sliders and selects. Dragging is debounced (~260 ms) and runs are queued, so you can drag freely. |
| `Reset` / `Run` | Back to defaults / force a re-render. |

**Talking to the agent** — plain language maps onto the canvas actions:

| Say something like | Action | Effect |
| --- | --- | --- |
| "show me the filter analysis" | `run` | Opens/switches demo and renders |
| "drop the cutoff to 15 Hz" | `set_params` | Merges into current params, clamped to slider range |
| "what's the hum rejection now?" | `get_model` | Reads current state **without** re-running |
| "export this for my slides" | `export` | SVG + PNG + `.m` snippet into `assets/` |

Two things worth knowing:

- **Partial updates merge.** `set_params { fc: 40 }` leaves `order`, `noise` and
  `window` alone. Switching demos, however, resets to that demo's defaults.
- **The agent should call `get_model` before it reasons about numbers**, because you
  may have moved a slider since its last run. It reads the measurement rather than
  guessing.

Each open panel is an independent instance with its own Octave worker and its own
parameter state — opening a second one gives you a side-by-side comparison, not a
second view of the same run.



| Feature | Where | What it does here |
| --- | --- | --- |
| **Canvas extension** | `.github/extensions/octave-canvas/` | Live Octave figures, sliders, metrics, export — the centrepiece |
| **Canvas actions** | same | `run`, `set_params`, `get_model`, `render_figure`, `export` — the agent drives the panel and reads results back |
| **Skill** | `.github/skills/octave-signals/` | Teaches the agent core-only Octave and headless-graphics rules |
| **Custom agent** | `.github/agents/octave-reviewer.md` | Reviews numerics and portability, not formatting |
| **Plan mode / autopilot** | — | This repo was built that way |
| **GitHub Actions** | `.github/workflows/octave-ci.yml` | `apt install octave`, run the suite, upload rendered figures |

## The two demos

**Low-pass filter** — a 7 Hz signal buried in 60 Hz mains hum, a 220 Hz tone and
broadband noise. Windowed-sinc FIR design; the panel reports the −3 dB point,
stopband attenuation, hum rejection and SNR gain.
Controls: `fc`, `order`, `noise`, `window`.

**PID step response** — a lightly damped second-order plant with deliberately bad
default gains (48.6% overshoot) so there's something to fix on stage. The panel
reports overshoot, rise time, settling time, steady-state error and control effort.
Controls: `kp`, `ki`, `kd`, `wn`, `zeta`.

## How the canvas works

```
Copilot panel  ──HTTP──►  extension.mjs  ──file mailbox──►  octave-cli (src/oc_serve.m)
      ▲                        │                                      │
      └──── SVG + metrics ─────┴──────────────────────────────────────┘
```

- `src/oc_serve.m` is a resident worker: it polls a mailbox directory for JSON
  requests and writes JSON responses back. That keeps the interpreter warm.
- `src/oc_main.m` is the equivalent one-shot path, used by CI and exports.
- `src/run_demo.m` is the single entry point both share.

Octave renders only the **data** into a themed SVG; the panel draws all the **chrome**
(title, legend chips, metrics). That is partly aesthetic — HTML text is sharper and
themeable — and partly necessity: the gnuplot toolkit silently drops legends.

## MATLAB compatibility

The `.m` code is written to run on both, and deliberately avoids the `signal` and
`control` packages/toolboxes — `sinc`, the window functions, the frequency response
and the plant simulation are all implemented directly. Caveats for MATLAB users:

- Figures are created through `new_figure.m`, which forces the **gnuplot** toolkit.
  On MATLAB, drop that call and use the default renderer.
- Double-quoted strings and `printf` are Octave idioms; MATLAB accepts both but
  prefers `'...'` and `fprintf`.
- `parse_opts.m` stands in for `inputParser`/`arguments` blocks.

## Environment variables

| Variable | Purpose |
| --- | --- |
| `OCTAVE_BIN` | Path to `octave-cli` if it isn't on `PATH` |
| `OCTAVE_DEMO_ROOT` | Path to this repo, if the extension can't find it |
| `OC_FORMATS` | `svg` (default, fast) or `svg,png` |
| `OC_OUTDIR` | Where `oc_main.m` writes figures |
| `OC_THEME` | `dark` or `light` |

## Repository layout

```
.github/extensions/octave-canvas/   canvas extension (extension, worker client, UI, demo specs)
.github/skills/octave-signals/      skill: core-only Octave + headless graphics
.github/agents/octave-reviewer.md   custom review agent
.github/workflows/octave-ci.yml     CI
src/                                the .m library, theme, plotting, worker bridge
tests/run_tests.m                   31 assertions, no framework
examples/                           standalone versions of both demos
scripts/setup.ps1 | setup.sh        install Octave and verify
DEMO_SCRIPT.md                      presenter walkthrough, timed beats
```

## Licence

MIT — see [LICENSE](LICENSE).
