---
name: octave-portability
description: Write and debug MATLAB-style .m code that must run on stock GNU Octave with no extra packages, including headless figure export. WHEN, use for, Octave, .m file, MATLAB compatible code, headless plot, print -dsvg, graphics_toolkit, gnuplot, octave-cli, poissrnd missing, statistics package, no signal package, figure without display.
---

# Writing Octave code that runs anywhere

This repository targets **stock GNU Octave, core only**. No `statistics`, no
`signal`, no `control`, no `image`. That constraint is deliberate: it keeps CI on a
bare `apt install octave` green and lets anyone reproduce the analysis without a
MATLAB licence.

## Hard rules

1. **No package functions.** `poissrnd`, `exprnd`, `normrnd`, `freqz`, `hamming`,
   `sinc`, `tf`, `step` are all off limits. Implement the small amount of maths you
   need directly. Worked examples in this repository:
   - `sim_census.m` uses Knuth's algorithm for Poisson arrivals, and resamples an
     empirical distribution rather than fitting one.
   - `smooth_series.m` builds a trailing moving average on `cumsum`, so it stays
     O(n) regardless of window size.
   - `news2_score.m` expresses a scoring table as vectorised logical masks.
2. **Every function takes name/value options** through `parse_opts.m` and returns a
   struct. This is what lets the canvas and the agent drive the same code path.
3. **Nothing prints to stdout** except the JSON envelope in `oc_main.m` /
   `oc_serve.m`. Diagnostics go to stderr via `warning`.

## Headless graphics: the part that bites

Getting a figure out of a machine with no display is the whole game.

- `octave-cli` only ships `fltk` and `gnuplot`. **fltk refuses to print without a
  display** (`requires visible figure (DISPLAY='')`). `qt` exists only under the GUI
  `octave` binary and **hangs forever** when driven headlessly. **Use gnuplot.**
- `graphics_toolkit("gnuplot")` set globally **does not apply to figures created
  afterwards**. You must set it *per figure*:
  ```matlab
  fig = figure("visible", "off");
  graphics_toolkit(fig, "gnuplot");   % <- required, not optional
  ```
  `src/new_figure.m` does this; always create figures through it.
- The gnuplot toolkit has **no alpha channel**. Any "translucent" tone must be
  pre-blended against the background as a solid RGB triple (`oc_theme.m` does this,
  and keeps separate tokens for small emphasis fills and large region tints,
  because a colour that reads well over 5% of a panel is overwhelming over 50%).
- The gnuplot toolkit **silently drops legends**. Do not call `legend()`. Return the
  series names and colours as data instead and let whatever displays the figure draw
  the legend.
- Figure background colour is honoured in **SVG output but not PNG**. Prefer
  `print -dsvg`; treat PNG as a fallback.
- **A headless box still needs fonts installed.** Octave measures tick labels
  through FreeType when it builds an axes, whatever the toolkit is, so a minimal
  container or CI image with no fonts fails at `axes()` with
  `__go_axes__: ft_text_renderer: invalid bounding box` long before it reaches
  any plotting code. Install `fontconfig` and a font package such as
  `fonts-dejavu-core`. This is why `.github/workflows/octave-ci.yml` installs
  fonts alongside Octave.
- `print -dsvg` costs ~1 s and `print -dpng -r150` another ~1.2 s. Skip PNG on
  interactive runs (`OC_FORMATS=svg`).

## Parser gotchas

These cost real debugging time. All three have bitten this repository.

- Inside `[]` or `{}` literals, `f (x)` **with a space** is parsed as command syntax
  and is a syntax error or a silent misparse. Write `f(x)`. This is easy to miss
  because the same spacing is idiomatic and correct everywhere else:
  ```matlab
  c = [0, cumsum (x)];   % breaks
  c = [0, cumsum(x)];    % fine
  ```
- A `.m` file whose first statement is a function definition is a *function file*
  and will not auto-execute. Start executable scripts with `1;`.
- **Functions in a script must be defined before the line that calls them.** Octave
  executes a script top to bottom, so a helper at the bottom of the file is not yet
  defined halfway up. Put helpers immediately after the `1;`.
- `octave-cli --no-gui --norc --quiet script.m` is the invocation to use; `--norc`
  keeps a user's `.octaverc` from changing the toolkit underneath you.

## Reading the data files

`data/*.csv` are numeric-only with a single header row precisely so they can be
read with `dlmread(file, ",", 1, 0)` and no CSV parsing. Missing values are `-1`,
not `NaN` or empty, so the file stays fully numeric. If you add a column, keep it
numeric and update `load_synthea.m`.

## Testing

`tests/run_tests.m` is a plain assertion runner with no framework and nothing to
install. Add a case by appending a `check(...)` call; the script exits non-zero on
any failure so CI picks it up.

Assert the *findings*, not just that code ran. The suite checks Little's Law to
within 8% and checks the alert-fatigue tradeoff in both directions, so a change that
quietly invalidates the analysis fails the build. Numerical assertions should use
tolerances, never `==` on floats.
