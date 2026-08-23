1;  % force script interpretation

% Earlier detection versus alert fatigue -- you do not get both.
%
%   octave-cli --no-gui --norc --quiet examples/02_early_warning.m
%
% Sweeps the alert threshold for one deteriorating Synthea patient and prints
% what each setting costs. A threshold low enough to catch deterioration fast
% is also low enough to fire on artefacts all shift.

here = fileparts (mfilename ("fullpath"));
addpath (fullfile (here, "..", "src"));
outdir = fullfile (here, "out");
if ~exist (outdir, "dir")
  mkdir (outdir);
end

PATIENT = 19;
v = sim_vitals ("patient", PATIENT);
sm = smooth_series (v.score, 6);          % 30 min trailing average

printf ("patient %d, %d y/o -- baseline HR %.0f, RR %.0f, SBP %.0f\n", ...
        v.patient, v.age, v.base.hr, v.base.rr, v.base.sbp);
printf ("deterioration begins at hour %g\n\n", v.onset);

printf ("%-11s %-22s %s\n", "threshold", "time to recognition", "false alerts/day");
for th = [3 4 5 6 7]
  d = detect_deterioration (v.t, sm, "threshold", th, "persist", 2, "onset", v.onset);
  if d.detected
    ttr = sprintf ("%.2f h", d.time_to_recognition);
  elseif d.saturated
    ttr = "alarm never cleared";
  else
    ttr = "never";
  end
  printf ("%-11g %-22s %.1f\n", th, ttr, d.false_per_day);
end

r = run_scenario ("monitoring", struct ("patient", PATIENT), outdir, "dark");
printf ("\n%s\nfigure: %s\n", r.title, r.figures{1});
