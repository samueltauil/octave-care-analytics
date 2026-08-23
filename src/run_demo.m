function out = run_demo (name, params, outdir, theme)
  % RUN_DEMO  Single entry point the Copilot canvas calls into.
  %
  %   out = run_demo ("filter", struct ("fc", 25, "order", 64), outdir, "dark")
  %   out = run_demo ("pid",    struct ("kp", 2, "ki", 1.2, "kd", 0.25), outdir)
  %
  % Returns a struct with `figures` (exported file paths), `metrics`
  % (name/value/unit triples for the canvas metrics strip) and `snippet`
  % (a reproducible .m one-liner for the current parameters).

  if nargin < 2 || isempty (params), params = struct (); end
  if nargin < 3 || isempty (outdir),  outdir = tempdir (); end
  if nargin < 4 || isempty (theme),   theme = "dark"; end

  switch (lower (name))
    case "filter"
      out = run_filter (params, outdir, theme);
    case "pid"
      out = run_pid (params, outdir, theme);
    otherwise
      error ("run_demo:unknown", "Unknown demo '%s' (use 'filter' or 'pid').", name);
  end
  out.demo = lower (name);
  out.theme = theme;
end

% ---------------------------------------------------------------------------

function out = run_filter (params, outdir, theme)
  p = merge (struct ("fs", 1000, "fc", 25, "order", 64, "window", "hamming", ...
                     "noise", 0.35, "seed", 42), params);

  s = gen_signal ("fs", p.fs, "noise", p.noise, "seed", p.seed);
  f = design_lowpass ("fs", p.fs, "fc", p.fc, "order", p.order, "window", p.window);
  m = analyze_filter (f, s);

  fig = plot_signal_analysis (s, f, outdir, "theme", theme, "name", "filter_analysis");
  out.figures = fig.files;
  out.series  = fig.series;
  out.title   = sprintf ("Low-pass filter -- fc %g Hz, %d taps (%s)", ...
                         f.fc, f.taps, f.window);
  out.metrics = { ...
    metric("Cutoff",          m.fc_hz,             "Hz",  "%.1f"), ...
    metric("Taps",            m.taps,              "",    "%d"), ...
    metric("-3 dB point",     m.f3db_hz,           "Hz",  "%.1f"), ...
    metric("Stopband",        m.stopband_atten_db, "dB",  "%.1f"), ...
    metric("Hum rejection",   m.hum_atten_db,      "dB",  "%.1f"), ...
    metric("SNR gain",        m.snr_gain_db,       "dB",  "%+.1f")};
  out.raw = m;
  out.snippet = sprintf ( ...
    ["s = gen_signal ('fs', %g, 'noise', %g);\n" ...
     "f = design_lowpass ('fs', %g, 'fc', %g, 'order', %d, 'window', '%s');\n" ...
     "y = apply_filter (f, s.x);"], ...
    p.fs, p.noise, p.fs, p.fc, p.order, p.window);
end

function out = run_pid (params, outdir, theme)
  p = merge (struct ("kp", 6.0, "ki", 3.0, "kd", 0.05, ...
                     "wn", 4.0, "zeta", 0.25, "tfinal", 6.0), params);

  r = pid_step ("kp", p.kp, "ki", p.ki, "kd", p.kd, ...
                "wn", p.wn, "zeta", p.zeta, "tfinal", p.tfinal);
  m = analyze_step (r);

  fig = plot_step_response (r, outdir, "theme", theme, "name", "pid_step");
  out.figures = fig.files;
  out.series  = fig.series;
  out.title   = sprintf ("PID step response -- Kp %.2f, Ki %.2f, Kd %.2f", ...
                         p.kp, p.ki, p.kd);
  out.metrics = { ...
    metric("Overshoot",     m.overshoot_pct,      "%", "%.1f"), ...
    metric("Rise time",     m.rise_time_s,        "s", "%.3f"), ...
    metric("Settling time", m.settling_time_s,    "s", "%.3f"), ...
    metric("SS error",      m.steady_state_error, "",  "%.4f"), ...
    metric("Peak",          m.peak_value,         "",  "%.3f"), ...
    metric("Max effort",    m.max_control_effort, "",  "%.2f")};
  out.raw = m;
  out.snippet = sprintf ( ...
    "r = pid_step ('kp', %g, 'ki', %g, 'kd', %g, 'wn', %g, 'zeta', %g);\nm = analyze_step (r);", ...
    p.kp, p.ki, p.kd, p.wn, p.zeta);
end

% ---------------------------------------------------------------------------

function m = metric (label, value, unit, fmt)
  if isnan (value)
    text = "n/a";
  else
    text = sprintf (fmt, value);
  end
  m = struct ("label", label, "value", value, "unit", unit, "text", text);
end

function base = merge (base, given)
  if ~isstruct (given), return; end
  keys = fieldnames (given);
  for k = 1:numel (keys)
    base.(keys{k}) = given.(keys{k});
  end
end
