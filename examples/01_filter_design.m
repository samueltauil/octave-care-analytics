1;  % force script interpretation

% Example 1 -- design a low-pass filter for a noisy sensor signal.
%
% This is the same code path the canvas drives, run straight from the shell:
%   octave-cli --no-gui --norc --quiet examples/01_filter_design.m
%
% Figures land in examples/out/.

addpath (fullfile (fileparts (mfilename ("fullpath")), "..", "src"));
outdir = fullfile (fileparts (mfilename ("fullpath")), "out");
if (~exist (outdir, "dir")), mkdir (outdir); end

% A 7 Hz signal of interest, buried in 60 Hz mains hum, a 220 Hz tone and noise.
s = gen_signal ("fs", 1000, "noise", 0.35);

for fc = [40 25 15]
  f = design_lowpass ("fs", s.fs, "fc", fc, "order", 96, "window", "hamming");
  y = apply_filter (f, s.x);
  m = analyze_filter (f, s);

  printf ("fc = %5.1f Hz | -3dB %5.1f Hz | hum %5.1f dB | SNR %+5.1f dB\n", ...
          fc, m.f3db_hz, m.hum_atten_db, m.snr_gain_db);
end

% Render the last design.
r = run_demo ("filter", struct ("fc", 15, "order", 96), outdir, "dark");
printf ("\n%s\n", r.title);
printf ("figure: %s\n", r.figures{1});
