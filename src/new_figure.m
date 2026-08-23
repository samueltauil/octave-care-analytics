function fig = new_figure (t)
  % NEW_FIGURE  Create a headless, themed figure ready for export.
  %
  %   fig = new_figure (theme)
  %
  % Forces the gnuplot toolkit per-figure: it is the only toolkit that renders
  % without a display on a stock Octave install (qt hangs headlessly, fltk
  % refuses to print without DISPLAY). Setting it per-figure rather than
  % globally is required -- the global default does not stick to new figures.

  if nargin < 1 || isempty (t), t = oc_theme (); end

  fig = figure ("visible", "off");
  graphics_toolkit (fig, "gnuplot");
  set (fig, "color", t.bg, "inverthardcopy", "off", ...
            "paperunits", "points", ...
            "papersize", [t.width_px t.height_px], ...
            "paperposition", [0 0 t.width_px t.height_px]);
end
