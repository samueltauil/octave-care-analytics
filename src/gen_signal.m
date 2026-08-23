function s = gen_signal (varargin)
  % GEN_SIGNAL  Build a synthetic "noisy sensor" signal.
  %
  %   s = gen_signal ("fs", 1000, "duration", 1.0, "noise", 0.35, ...
  %                   "tones", [7 60 220], "amps", [1.0 0.35 0.25], "seed", 42)
  %
  % Returns a struct with fields: fs, t, clean, x, tones, amps, noise.
  % A low-frequency tone of interest is buried under mains hum and hiss --
  % exactly the situation a low-pass filter is supposed to rescue.

  p = parse_opts (varargin, struct ( ...
        "fs", 1000, "duration", 1.0, "noise", 0.35, ...
        "tones", [7 60 220], "amps", [1.0 0.35 0.25], "seed", 42));

  if numel (p.amps) != numel (p.tones)
    error ("gen_signal:args", "tones and amps must have the same length.");
  end

  rand ("seed", p.seed);
  randn ("seed", p.seed);

  t = (0:1/p.fs:p.duration - 1/p.fs)(:);
  clean = zeros (size (t));
  for k = 1:numel (p.tones)
    clean += p.amps(k) * sin (2*pi*p.tones(k)*t);
  end
  % The "signal of interest" is the lowest tone only.
  [~, idx] = min (p.tones);
  target = p.amps(idx) * sin (2*pi*p.tones(idx)*t);

  s.fs       = p.fs;
  s.t        = t;
  s.clean    = clean;
  s.target   = target;
  s.x        = clean + p.noise * randn (size (t));
  s.tones    = p.tones;
  s.amps     = p.amps;
  s.noise    = p.noise;
end
