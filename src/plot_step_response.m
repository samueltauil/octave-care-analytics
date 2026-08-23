function out = plot_step_response (r, outdir, varargin)
  % PLOT_STEP_RESPONSE  Themed two-panel PID figure (output + control effort).
  %
  %   out = plot_step_response (resp, outdir, "theme", "dark")
  %
  % Returns struct with `.files` and `.series` (for the canvas HTML legend).

  p = parse_opts (varargin, struct ("theme", "dark", "name", "pid_step"));
  t = oc_theme (p.theme);
  m = analyze_step (r);

  fig = new_figure (t);

  % ------------------------------------------------------------- plant output
  ax1 = axes ("parent", fig, "position", [0.075 0.565 0.895 0.355]);
  band = 0.02 * r.setpoint;
  hold (ax1, "on");
  % 2% settling band as a solid low-contrast region behind the traces
  % (gnuplot has no alpha, so the tone is pre-blended in oc_theme).
  fill (ax1, [r.t(1) r.t(end) r.t(end) r.t(1)], ...
        [r.setpoint-band r.setpoint-band r.setpoint+band r.setpoint+band], ...
        t.band, "edgecolor", "none");
  plot (ax1, [r.t(1) r.t(end)], [r.setpoint r.setpoint], ...
        "color", t.muted, "linestyle", "--", "linewidth", 1.0);
  plot (ax1, r.t, r.y, "color", t.palette(1,:), "linewidth", t.linewidth);
  plot (ax1, m.peak_time_s, m.peak_value, "o", ...
        "markeredgecolor", t.palette(4,:), "markerfacecolor", t.palette(4,:), ...
        "markersize", 5);
  hold (ax1, "off");
  ylim (ax1, [0, max(1.35*r.setpoint, 1.1*m.peak_value)]);
  plot_style (ax1, t, "Closed-loop step response", "", "Output");

  % ----------------------------------------------------------- control effort
  ax2 = axes ("parent", fig, "position", [0.075 0.105 0.895 0.315]);
  hold (ax2, "on");
  plot (ax2, [r.t(1) r.t(end)], [0 0], "color", t.grid, "linewidth", 0.8);
  plot (ax2, r.t, r.u, "color", t.palette(2,:), "linewidth", t.thinwidth);
  hold (ax2, "off");
  plot_style (ax2, t, "Control effort", "Time (s)", "u(t)");

  out.files = save_figure (fig, outdir, p.name, t);
  out.series = { ...
    series("2% settling band", t.band,         "solid"), ...
    series("setpoint",         t.muted,        "dashed"), ...
    series("output",           t.palette(1,:), "solid"), ...
    series("peak",             t.palette(4,:), "solid"), ...
    series("control effort",   t.palette(2,:), "solid")};

  close (fig);
end

function s = series (label, rgb, style)
  s = struct ("label", label, "color", oc_hex (rgb), "style", style);
end
