1;  % force script interpretation

% What does half a day of length of stay actually buy you?
%
%   octave-cli --no-gui --norc --quiet examples/01_capacity_planning.m
%
% Little's Law says the answer is "roughly one day of admissions worth of
% beds". This checks that against a simulation driven by real Synthea lengths
% of stay, then renders the tightest of the scenarios.

here = fileparts (mfilename ("fullpath"));
addpath (fullfile (here, "..", "src"));
outdir = fullfile (here, "out");
if ~exist (outdir, "dir")
  mkdir (outdir);
end

BEDS   = 265;
ADMITS = 45;

printf ("%-6s %-8s %-8s %-10s %-10s %s\n", ...
        "ALOS", "mean", "peak", "occupancy", "days over", "bed-days lost");

previous = NaN;
for alos = [5.4 4.8 4.3 3.8]
  s = sim_census ("admits", ADMITS, "alos", alos, "beds", BEDS, "surge", 25);
  m = analyze_capacity (s);

  printf ("%-6.1f %-8.0f %-8.0f %-10.0f %-10d %.0f", ...
          alos, m.mean_census, m.peak_census, m.occupancy_pct, ...
          m.days_over, m.beddays_over);

  if ~isnan (previous)
    printf ("   (%+.0f beds vs previous row)", m.mean_census - previous);
  end
  printf ("\n");
  previous = m.mean_census;
end

printf ("\nEach day of ALOS is worth about %.0f beds at %d admits/day.\n", ...
        ADMITS, ADMITS);

r = run_scenario ("capacity", struct ("alos", 4.3), outdir, "dark");
printf ("%s\nfigure: %s\n", r.title, r.figures{1});
