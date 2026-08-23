function plot_style (ax, t, ttl, xl, yl)
  % PLOT_STYLE  Apply the shared visual theme to one axes.
  %
  %   plot_style (ax, theme, title, xlabel, ylabel)
  %
  % Deliberately gnuplot-safe: solid colors only, no alpha, no legend (the
  % Copilot canvas renders the legend as HTML chips, which looks sharper and
  % works around the gnuplot toolkit dropping Octave legends entirely).

  if nargin < 2 || isempty (t), t = oc_theme (); end
  if nargin < 3, ttl = ""; end
  if nargin < 4, xl = ""; end
  if nargin < 5, yl = ""; end

  set (ax, "color", t.bg, ...
           "xcolor", t.muted, "ycolor", t.muted, ...
           "gridcolor", t.grid, "gridalpha", 1, ...
           "fontname", t.fontname, "fontsize", t.fontsize, ...
           "linewidth", 0.8, "box", "off", "layer", "bottom", ...
           "ticklength", [0.006 0.006]);

  grid (ax, "on");
  set (ax, "xminortick", "off", "yminortick", "off");

  if ~isempty (ttl)
    title (ax, ttl, "color", t.fg, "fontsize", t.titlesize, ...
           "fontweight", "bold", "fontname", t.fontname);
  end
  if ~isempty (xl)
    xlabel (ax, xl, "color", t.muted, "fontsize", t.fontsize, "fontname", t.fontname);
  end
  if ~isempty (yl)
    ylabel (ax, yl, "color", t.muted, "fontsize", t.fontsize, "fontname", t.fontname);
  end
end
