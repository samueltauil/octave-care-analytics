---
name: octave-signals
description: Write and debug MATLAB-style .m code that must run on stock GNU Octave with no extra packages, including headless figure export. WHEN, use for, Octave, .m file, MATLAB compatible code, headless plot, print -dsvg, graphics_toolkit, gnuplot, FIR filter design without the signal package, PID step response without the control package, octave-cli.
---

# Writing Octave code that runs anywhere

This repo targets **stock GNU Octave, core only**. No `signal`, no `control`, no
`image`. That constraint is deliberate: it keeps CI on a bare `apt install octave`
green and lets anyone reproduce the demo without a MATLAB licence.

## Hard rules

1. **No package functions.** `sinc`, `hamming`, `freqz`, `tf`, `step`, `lsim` are all
   off limits. Implement the small amount of maths you need directly —
   see `src/design_lowpass.m` (windowed sinc + windows written inline) and
   `src/filter_response.m` (magnitude response via a zero-padded FFT).
2. **Every function takes name/value options** through `parse_opts.m` and returns a
   struct. This is what lets the canvas and the agent drive the same code path.
3. **Nothing prints to stdout** except the JSON envelope in `oc_main.m` /
   `oc_serve.m`. Diagnostics go to `stderr` via `warning`.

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
  pre-blended against the background as a solid RGB triple (`oc_theme.m` does this).
- The gnuplot toolkit **silently drops legends**. Do not call `legend()`. Return the
  series names/colours as data instead (`{files, series}` from the plot helpers) and
  let the surface that displays the figure draw the legend.
- Figure background colour is honoured in **SVG output but not PNG**. Prefer
  `print -dsvg`; treat PNG as a fallback for tools that cannot take vectors.
- `print -dsvg` costs ~1 s and `print -dpng -r150` another ~1.2 s. Skip PNG on
  interactive runs (`OC_FORMATS=svg`).

## Parser gotchas

- Inside `[]` or `{}` literals, `f (x)` **with a space** is parsed as command syntax
  and is a syntax error. Write `f(x)`.
- A `.m` file whose first statement is a function definition is a *function file* and
  will not auto-execute. Start executable scripts with `1;`.
- `octave-cli --no-gui --norc --quiet script.m` is the invocation to use; `--norc`
  keeps a user's `.octaverc` from changing the toolkit under you.

## Testing

`tests/run_tests.m` is a plain assertion runner (no framework, nothing to install).
Add a case by appending an `assert_*` call; the script exits non-zero on any failure
so CI picks it up. Numerical assertions should use tolerances, never `==`.
