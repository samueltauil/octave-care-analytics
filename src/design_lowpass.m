function f = design_lowpass (varargin)
  % DESIGN_LOWPASS  Windowed-sinc FIR low-pass filter (core Octave only).
  %
  %   f = design_lowpass ("fs", 1000, "fc", 25, "order", 64, "window", "hamming")
  %
  % No signal/control packages required, so this runs on a bare `apt install
  % octave` or a stock Windows install. Returns a struct with the taps `b`,
  % denominator `a` (always 1 for FIR) and the design parameters.

  p = parse_opts (varargin, struct ( ...
        "fs", 1000, "fc", 25, "order", 64, "window", "hamming"));

  if p.fc <= 0 || p.fc >= p.fs/2
    error ("design_lowpass:fc", ...
           "Cutoff must be in (0, fs/2) = (0, %g) Hz, got %g.", p.fs/2, p.fc);
  end
  if p.order < 2
    error ("design_lowpass:order", "Order must be >= 2, got %g.", p.order);
  end

  N = 2 * round (p.order / 2);      % force even order -> odd tap count, linear phase
  n = (0:N)(:);
  m = n - N/2;
  wc = 2 * p.fc / p.fs;             % normalized cutoff (1.0 == Nyquist)

  % Ideal low-pass impulse response = sinc, computed without the signal package.
  h = wc * ones (size (m));
  nz = m != 0;
  h(nz) = sin (pi * wc * m(nz)) ./ (pi * m(nz));

  w = design_window (p.window, N + 1);
  b = h .* w;
  b = b / sum (b);                  % unity DC gain

  f.b      = b(:).';
  f.a      = 1;
  f.fs     = p.fs;
  f.fc     = p.fc;
  f.order  = N;
  f.taps   = N + 1;
  f.window = p.window;
end

function w = design_window (name, L)
  n = (0:L-1)(:);
  switch (lower (name))
    case "hamming"
      w = 0.54 - 0.46 * cos (2*pi*n/(L-1));
    case "hann"
      w = 0.5 - 0.5 * cos (2*pi*n/(L-1));
    case "blackman"
      w = 0.42 - 0.5*cos (2*pi*n/(L-1)) + 0.08*cos (4*pi*n/(L-1));
    case "rect"
      w = ones (L, 1);
    otherwise
      error ("design_lowpass:window", ...
             "Unknown window '%s' (use hamming, hann, blackman or rect).", name);
  end
end
