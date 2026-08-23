function t = oc_theme (mode)
  % OC_THEME  Design tokens shared by every figure in this project.
  %   t = oc_theme ("dark") or oc_theme ("light")
  %
  % Notes on the rendering path: figures are exported headlessly through the
  % gnuplot toolkit (the only toolkit that renders without a display on a
  % stock Octave install). gnuplot has no alpha channel, so every "translucent"
  % tone here is pre-blended against the background as a solid RGB value.

  if nargin < 1 || isempty (mode)
    mode = "dark";
  end

  % Colorblind-safe accent palette (Okabe-Ito derived), ordered for contrast.
  t.palette = [ ...
    0.337 0.706 0.914;   % 1 sky    - primary series
    0.902 0.624 0.000;   % 2 amber  - secondary series
    0.000 0.741 0.541;   % 3 teal   - reference / ground truth
    0.941 0.376 0.443;   % 4 rose   - markers, cutoff lines
    0.792 0.569 0.949;   % 5 violet
    0.337 0.831 0.596];  % 6 mint

  t.mode       = mode;
  t.linewidth  = 2.0;
  t.thinwidth  = 1.2;
  t.fontname   = "Helvetica";
  t.fontsize   = 11;
  t.titlesize  = 12;
  t.width_px   = 900;
  t.height_px  = 540;

  if strcmpi (mode, "light")
    t.bg     = [1.000 1.000 1.000];
    t.fg     = [0.13  0.15  0.18];
    t.muted  = [0.42  0.46  0.52];
    t.grid   = [0.87  0.89  0.91];   % pre-blended, very low contrast
    t.faint  = [0.72  0.75  0.79];   % de-emphasised raw traces
    t.band   = [0.88  0.96  0.93];   % "good" region fill
    t.warn   = [0.99  0.89  0.90];   % small emphasis fill (over-capacity wedge)
    t.zone   = [0.995 0.965 0.970];  % large background region tint
  else
    t.bg     = [0.051 0.059 0.078];
    t.fg     = [0.90  0.92  0.95];
    t.muted  = [0.55  0.59  0.66];
    t.grid   = [0.14  0.16  0.20];   % pre-blended, very low contrast
    t.faint  = [0.28  0.31  0.37];   % de-emphasised raw traces
    t.band   = [0.07  0.15  0.14];   % "good" region fill
    t.warn   = [0.25  0.13  0.16];   % small emphasis fill (over-capacity wedge)
    t.zone   = [0.105 0.081 0.098];  % large background region tint
  end
end
