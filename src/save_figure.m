function files = save_figure (fig, outdir, name, t)
  % SAVE_FIGURE  Export a figure as a presentation-ready SVG (+ PNG fallback).
  %
  %   files = save_figure (fig, outdir, name, theme)
  %
  % SVG is the primary artifact: it scales crisply to any canvas width and,
  % unlike the PNG path, it honours the figure background color under the
  % gnuplot toolkit. The PNG is emitted as a best-effort fallback for
  % environments that cannot display inline SVG.

  if nargin < 4 || isempty (t), t = oc_theme (); end
  if ~exist (outdir, "dir"), mkdir (outdir); end

  svg = fullfile (outdir, [name ".svg"]);
  png = fullfile (outdir, [name ".png"]);

  % OC_FORMATS lets the caller skip the (slow) PNG pass. The canvas asks for
  % "svg" while dragging a slider; exports and CI ask for "svg,png".
  formats = getenv ("OC_FORMATS");
  if isempty (formats)
    formats = "svg,png";
  end
  want = @(fmt) ~isempty (strfind (formats, fmt));

  files = {};
  if want ("svg")
    try
      print (fig, svg, "-dsvg");
      files{end+1} = svg;
    catch err
      warning ("save_figure:svg", "SVG export failed: %s", err.message);
    end
  end
  if want ("png")
    try
      print (fig, png, "-dpng", "-r150");
      files{end+1} = png;
    catch err
      % Non-fatal: the canvas prefers the SVG anyway.
      warning ("save_figure:png", "PNG export failed: %s", err.message);
    end
  end

  if isempty (files)
    error ("save_figure:failed", "Could not export figure '%s' in any format.", name);
  end
end
