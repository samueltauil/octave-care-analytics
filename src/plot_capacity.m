function out = plot_capacity (s, outdir, varargin)
  % PLOT_CAPACITY  Themed two-panel capacity figure (census + overflow).
  %
  %   out = plot_capacity (sim_census (), outdir, "theme", "dark")
  %
  % Returns struct with `.files` and `.series` (for the canvas HTML legend).

  p = parse_opts (varargin, struct ("theme", "dark", "name", "capacity"));
  t = oc_theme (p.theme);
  m = analyze_capacity (s);

  fig = new_figure (t);
  x = s.day;
  n = numel (x);

  % ------------------------------------------------------- census vs capacity
  ax1 = axes ("parent", fig, "position", [0.075 0.565 0.895 0.355]);
  hold (ax1, "on");

  % Everything above the staffed-bed line is demand with nowhere to go.
  % gnuplot has no alpha, so the tone is pre-blended in oc_theme.
  top = max (s.census, s.beds);
  fill (ax1, [x, fliplr(x)], [top, s.beds * ones(1, n)], ...
        t.warn, "edgecolor", "none");

  plot (ax1, [x(1) x(end)], [s.beds s.beds], ...
        "color", t.palette(4,:), "linestyle", "--", "linewidth", 1.4);
  plot (ax1, x, s.census, "color", t.palette(1,:), "linewidth", t.linewidth);
  plot (ax1, [x(1) x(end)], [m.littles_census m.littles_census], ...
        "color", t.muted, "linestyle", ":", "linewidth", 1.1);

  hold (ax1, "off");
  % Leave the axis floor below the data rather than at zero: the whole story
  % lives in the band around the staffed-bed line.
  lo = 0.85 * min (min (s.census), s.beds);
  ylim (ax1, [lo, max(1.10 * m.peak_census, 1.10 * s.beds)]);
  xlim (ax1, [x(1) x(end)]);
  plot_style (ax1, t, "Patients needing a bed vs staffed beds", "", "Patients");

  % --------------------------------------------------------------- overflow
  ax2 = axes ("parent", fig, "position", [0.075 0.105 0.895 0.315]);
  hold (ax2, "on");

  over = m.overflow;
  fill (ax2, [x, fliplr(x)], [over, zeros(1, n)], ...
        t.palette(4,:), "edgecolor", "none");
  plot (ax2, [x(1) x(end)], [0 0], "color", t.grid, "linewidth", 0.8);

  hold (ax2, "off");
  ylim (ax2, [0, max(1, 1.2 * max(1, m.worst_overflow))]);
  xlim (ax2, [x(1) x(end)]);
  plot_style (ax2, t, "Daily bed shortfall", "Day", "Beds");

  out.files = save_figure (fig, outdir, p.name, t);
  out.series = { ...
    series("demand above capacity",          t.warn,         "solid"), ...
    series("staffed beds",           t.palette(4,:), "dashed"), ...
    series("patients needing beds",                 t.palette(1,:), "solid"), ...
    series("expected average (Little's Law)", t.muted,     "dotted"), ...
    series("beds short",           t.palette(4,:), "solid")};

  close (fig);
end

function s = series (label, rgb, style)
  s = struct ("label", label, "color", oc_hex (rgb), "style", style);
end
