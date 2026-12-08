function out = plot_monitoring (v, sm, d, outdir, varargin)
  % PLOT_MONITORING  Themed two-panel early-warning figure.
  %
  %   out = plot_monitoring (vitals, smoothed, detection, outdir, "theme", "dark")
  %
  % Top panel: the NEWS2 score stream, raw and smoothed, against the alert
  % threshold, with the moment deterioration begins and the moment it is
  % caught. Bottom panel: every alert the rule fired, so a wall of false
  % alerts before onset is impossible to miss.
  %
  % Returns struct with `.files` and `.series` (for the canvas HTML legend).

  p = parse_opts (varargin, struct ("theme", "dark", "name", "monitoring"));
  t = oc_theme (p.theme);

  fig = new_figure (t);
  x = v.t;
  n = numel (x);
  ytop = max (4, 1.25 * max (v.score));

  % ------------------------------------------------------------ score stream
  ax1 = axes ("parent", fig, "position", [0.075 0.565 0.895 0.355]);
  hold (ax1, "on");

  % The window in which the patient is genuinely deteriorating.
  fill (ax1, [v.onset x(end) x(end) v.onset], [0 0 ytop ytop], ...
        t.zone, "edgecolor", "none");

  plot (ax1, x, v.score, "color", t.faint, "linewidth", t.thinwidth);
  plot (ax1, [x(1) x(end)], [d.threshold d.threshold], ...
        "color", t.palette(4,:), "linestyle", "--", "linewidth", 1.4);
  plot (ax1, x, sm, "color", t.palette(1,:), "linewidth", t.linewidth);
  plot (ax1, [v.onset v.onset], [0 ytop], ...
        "color", t.muted, "linestyle", ":", "linewidth", 1.2);

  if d.detected
    plot (ax1, d.true_alert, d.threshold, "o", ...
          "markeredgecolor", t.palette(3,:), "markerfacecolor", t.palette(3,:), ...
          "markersize", 7);
  end

  hold (ax1, "off");
  ylim (ax1, [0 ytop]);
  xlim (ax1, [x(1) x(end)]);
  plot_style (ax1, t, "NEWS2 subtotal from five vital signs", "", "Score");

  % ----------------------------------------------------------- alerts fired
  ax2 = axes ("parent", fig, "position", [0.075 0.105 0.895 0.315]);
  hold (ax2, "on");

  fill (ax2, [v.onset x(end) x(end) v.onset], [0 0 1.2 1.2], ...
        t.zone, "edgecolor", "none");
  plot (ax2, [x(1) x(end)], [0 0], "color", t.grid, "linewidth", 0.8);

  for k = 1:numel (d.false_alerts)
    plot (ax2, [d.false_alerts(k) d.false_alerts(k)], [0 0.75], ...
          "color", t.palette(4,:), "linewidth", 2.2);
  end
  if d.detected
    plot (ax2, [d.true_alert d.true_alert], [0 1], ...
          "color", t.palette(3,:), "linewidth", 2.4);
  end

  hold (ax2, "off");
  ylim (ax2, [0 1.2]);
  xlim (ax2, [x(1) x(end)]);
  set (ax2, "ytick", []);
  plot_style (ax2, t, "Alert times", "Hours since start", "");

  out.files = save_figure (fig, outdir, p.name, t);
  out.series = { ...
    series("decline in progress",   t.zone,         "solid"), ...
    series("score before averaging",       t.faint,        "solid"), ...
    series("averaged score",  t.palette(1,:), "solid"), ...
    series("score needed to alert", t.palette(4,:), "dashed"), ...
    series("decline begins",           t.muted,        "dotted"), ...
    series("first alert after decline",      t.palette(3,:), "solid"), ...
    series("alert before decline",     t.palette(4,:), "solid")};

  close (fig);
end

function s = series (label, rgb, style)
  s = struct ("label", label, "color", oc_hex (rgb), "style", style);
end
