function out = plot_signal_analysis (s, f, outdir, varargin)
  % PLOT_SIGNAL_ANALYSIS  Two-panel "before / after" figure for a low-pass design.
  %
  %   out = plot_signal_analysis (sig, filt, outdir, "theme", "dark")
  %
  % Top panel:    time domain -- raw vs ground truth vs filtered.
  % Bottom panel: spectrum of raw vs filtered with the filter response overlaid.
  %
  % Returns struct with `.files` (exported paths) and `.series` (label/color
  % pairs so the canvas can draw a matching HTML legend). Panel positions are
  % set explicitly rather than via subplot so the layout is stable across runs
  % and reads well at canvas width.

  p = parse_opts (varargin, struct ("theme", "dark", "name", "filter_analysis"));
  t = oc_theme (p.theme);

  y = apply_filter (f, s.x);
  r = filter_response (f);

  fig = new_figure (t);

  % ---------------------------------------------------------------- time domain
  ax1 = axes ("parent", fig, "position", [0.075 0.575 0.895 0.345]);
  hold (ax1, "on");
  plot (ax1, s.t, s.x, "color", t.faint, "linewidth", 1.0);
  plot (ax1, s.t, s.target, "color", t.palette(3,:), ...
        "linewidth", t.thinwidth, "linestyle", "--");
  plot (ax1, s.t, y, "color", t.palette(1,:), "linewidth", t.linewidth);
  hold (ax1, "off");
  xlim (ax1, [0 min(0.5, s.t(end))]);
  plot_style (ax1, t, "Time domain", "Time (s)", "Amplitude");

  % ------------------------------------------------------------------- spectrum
  ax2 = axes ("parent", fig, "position", [0.075 0.105 0.895 0.335]);
  [fx, Px] = spectrum_db (s.x, s.fs);
  [fy, Py] = spectrum_db (y,   s.fs);
  ylims = [-80 8];
  hold (ax2, "on");
  plot (ax2, [f.fc f.fc], ylims, "color", t.palette(4,:), "linewidth", t.thinwidth);
  plot (ax2, fx, Px, "color", t.faint, "linewidth", 1.0);
  plot (ax2, fy, Py, "color", t.palette(1,:), "linewidth", t.linewidth);
  plot (ax2, r.freq, r.db, "color", t.palette(2,:), ...
        "linewidth", t.thinwidth, "linestyle", "-.");
  hold (ax2, "off");
  ylim (ax2, ylims);
  xlim (ax2, [0 s.fs/2]);
  plot_style (ax2, t, "Frequency domain", "Frequency (Hz)", "Magnitude (dB)");

  out.files = save_figure (fig, outdir, p.name, t);
  out.series = { ...
    series("raw sensor",      t.faint,        "solid"), ...
    series("ground truth",    t.palette(3,:), "dashed"), ...
    series("filtered",        t.palette(1,:), "solid"), ...
    series("filter response", t.palette(2,:), "dashdot"), ...
    series(sprintf("cutoff %g Hz", f.fc), t.palette(4,:), "solid")};

  close (fig);
end

% ---------------------------------------------------------------------------

function s = series (label, rgb, style)
  s = struct ("label", label, "color", oc_hex (rgb), "style", style);
end

function [fr, db] = spectrum_db (x, fs)
  x = x(:);
  n = numel (x);
  w = 0.5 - 0.5 * cos (2*pi*(0:n-1)'/(n-1));     % hann window, core Octave only
  X = fft (x .* w);
  half = floor (n/2);
  X = X(1:half);
  mag = abs (X) / max (abs (X));
  db = 20 * log10 (max (mag, 1e-12));
  fr = (0:half-1)' * fs / n;
end
