function out = run_scenario (name, params, outdir, theme)
  % RUN_SCENARIO  Single entry point the Copilot canvas calls into.
  %
  %   out = run_scenario ("capacity",   struct ("alos", 4.3), outdir, "dark")
  %   out = run_scenario ("monitoring", struct ("threshold", 5), outdir)
  %
  % Both scenarios come from the HLS Use Case Catalog, Health Providers ->
  % Care Delivery & Clinical Operations:
  %
  %   capacity    Hospital Capacity and Length-of-Stay Optimization
  %   monitoring  Real-Time Clinical Surveillance and Early Warning
  %
  % Returns a struct with `figures` (exported file paths), `series` (legend),
  % `metrics` (for the canvas metrics strip), `raw` and `snippet`.

  if nargin < 2 || isempty (params), params = struct (); end
  if nargin < 3 || isempty (outdir),  outdir = tempdir (); end
  if nargin < 4 || isempty (theme),   theme = "dark"; end

  switch (lower (name))
    case "capacity"
      out = run_capacity (params, outdir, theme);
    case "monitoring"
      out = run_monitoring (params, outdir, theme);
    otherwise
      error ("run_scenario:unknown", ...
             "Unknown scenario '%s' (use 'capacity' or 'monitoring').", name);
  end
  out.scenario = lower (name);
  out.theme = theme;
end

% ---------------------------------------------------------------------------

function out = run_capacity (params, outdir, theme)
  p = merge (struct ("admits", 45, "alos", 4.8, "beds", 265, ...
                     "surge", 25, "days", 180, "seed", 7), params);

  s = sim_census ("admits", p.admits, "alos", p.alos, "beds", p.beds, ...
                  "surge", p.surge, "days", p.days, "seed", p.seed);
  m = analyze_capacity (s);

  fig = plot_capacity (s, outdir, "theme", theme, "name", "capacity");
  out.figures = fig.files;
  out.series  = fig.series;
  out.title   = sprintf ("Bed capacity -- %g admits/day, ALOS %.1f d, %d staffed beds", ...
                         p.admits, p.alos, s.beds);
  out.metrics = { ...
    metric("Mean census",   m.mean_census,   "",      "%.0f"), ...
    metric("Peak census",   m.peak_census,   "",      "%.0f"), ...
    metric("Occupancy",     m.occupancy_pct, "%",     "%.0f"), ...
    metric("Days over",     m.days_over,     " days", "%d"), ...
    metric("Bed-days lost", m.beddays_over,  "",      "%.0f"), ...
    metric("Beds to add",   m.beds_to_add,   "",      "%.0f")};
  out.raw = rmfield (m, "overflow");
  out.snippet = sprintf ( ...
    ["s = sim_census ('admits', %g, 'alos', %g, 'beds', %g, 'surge', %g);\n" ...
     "m = analyze_capacity (s);   %% LOS resampled from %d real Synthea stays"], ...
    p.admits, p.alos, p.beds, p.surge, s.n_stays);
end

function out = run_monitoring (params, outdir, theme)
  p = merge (struct ("patient", 19, "threshold", 4, "window", 30, ...
                     "persist", 2, "noise", 1.4), params);

  v = sim_vitals ("patient", p.patient, "noise", p.noise);

  % The smoothing slider is in minutes; the stream is sampled every dt_min.
  win = max (1, round (p.window / v.dt_min));
  sm = smooth_series (v.score, win);

  d = detect_deterioration (v.t, sm, "threshold", p.threshold, ...
                            "persist", round (p.persist), "onset", v.onset);

  fig = plot_monitoring (v, sm, d, outdir, "theme", theme, "name", "monitoring");
  out.figures = fig.files;
  out.series  = fig.series;
  out.title   = sprintf ("Early warning -- patient %d (%d y/o), NEWS2 >= %g for %d readings", ...
                         v.patient, v.age, p.threshold, round (p.persist));

  if d.detected
    ttr = metric("Time to recognition", d.time_to_recognition, " h", "%.1f");
  elseif d.saturated
    ttr = struct ("label", "Time to recognition", "value", NaN, ...
                  "unit", "", "text", "alarm never cleared");
  else
    ttr = metric("Time to recognition", NaN, "", "%s");
  end

  out.metrics = { ...
    ttr, ...
    metric("False alerts",   d.n_false,       "",       "%d"), ...
    metric("False per day",  d.false_per_day, "",       "%.1f"), ...
    metric("Smoothing",      p.window,        " min",   "%g"), ...
    metric("Threshold",      p.threshold,     " NEWS2", "%g"), ...
    metric("Peak score",     max(v.score),    "",       "%.0f")};

  out.raw = struct ( ...
    "patient", v.patient, "age", v.age, "onset_h", v.onset, ...
    "time_to_recognition_h", d.time_to_recognition, ...
    "detected", d.detected, "false_alerts", d.n_false, ...
    "false_per_day", d.false_per_day, "threshold", d.threshold, ...
    "persist", d.persist, "window_min", p.window, ...
    "peak_score", max (v.score), "baseline", v.base);

  out.snippet = sprintf ( ...
    ["v = sim_vitals ('patient', %d);          %% baseline from Synthea\n" ...
     "sm = smooth_series (v.score, %d);        %% %g min trailing average\n" ...
     "d = detect_deterioration (v.t, sm, 'threshold', %g, 'persist', %d);"], ...
    v.patient, win, p.window, p.threshold, round (p.persist));
end

% ---------------------------------------------------------------------------

function m = metric (label, value, unit, fmt)
  if isnan (value)
    text = "not detected";
    value = NaN;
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
