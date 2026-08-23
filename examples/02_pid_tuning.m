1;  % force script interpretation

% Example 2 -- tune a PID controller against a lightly damped plant.
%
%   octave-cli --no-gui --norc --quiet examples/02_pid_tuning.m
%
% The default gains are deliberately bad (~49% overshoot) so there is something
% to fix live in the canvas.

addpath (fullfile (fileparts (mfilename ("fullpath")), "..", "src"));
outdir = fullfile (fileparts (mfilename ("fullpath")), "out");
if (~exist (outdir, "dir")), mkdir (outdir); end

candidates = { ...
  struct("kp", 6.0, "ki", 3.0, "kd", 0.05), ...   % the "before" -- ~49% overshoot
  struct("kp", 3.0, "ki", 1.5, "kd", 0.60), ...   % over-damped, slow to rise
  struct("kp", 4.0, "ki", 2.0, "kd", 0.40)};      % the "after" -- fast and flat

printf ("%-22s %10s %10s %10s\n", "gains", "overshoot", "rise (s)", "settle (s)");
for k = 1:numel (candidates)
  g = candidates{k};
  r = pid_step ("kp", g.kp, "ki", g.ki, "kd", g.kd, "wn", 4, "zeta", 0.25);
  m = analyze_step (r);
  printf ("Kp %.1f Ki %.1f Kd %.2f %9.1f%% %10.3f %10.3f\n", ...
          g.kp, g.ki, g.kd, m.overshoot_pct, m.rise_time_s, m.settling_time_s);
end

g = candidates{end};
r = run_demo ("pid", g, outdir, "dark");
printf ("\n%s\nfigure: %s\n", r.title, r.figures{1});
