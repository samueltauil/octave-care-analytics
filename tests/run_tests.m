1;  % force script interpretation

% Assertion-based test suite. No framework, nothing to install -- runs on a
% bare `apt install octave`. Exits non-zero on any failure so CI catches it.
%
%   octave-cli --no-gui --norc --quiet tests/run_tests.m

here = fileparts (mfilename ("fullpath"));
addpath (fullfile (here, "..", "src"));

global PASS FAIL;
PASS = 0;
FAIL = 0;

function section (name)
  printf ("\n%s\n", name);
end

function check (name, condition)
  global PASS FAIL;
  if condition
    PASS = PASS + 1;
    printf ("  ok   %s\n", name);
  else
    FAIL = FAIL + 1;
    printf ("  FAIL %s\n", name);
  end
end

function tf = threw (fn)
  try
    fn ();
    tf = false;
  catch
    tf = true;
  end
end

outdir = fullfile (tempdir (), "oc_tests");
if ~exist (outdir, "dir")
  mkdir (outdir);
end

% ------------------------------------------------------------ option parsing
section ("options");
o = parse_opts ({"alpha", 3, "beta", "x"}, struct ("alpha", 1, "beta", "y", "gamma", 9));
check ("name/value overrides default", o.alpha == 3);
check ("string option survives", strcmp (o.beta, "x"));
check ("untouched default kept", o.gamma == 9);

% ---------------------------------------------------------- Synthea extracts
section ("synthea extracts");
stays = load_synthea ("stays");
check ("stays load", stays.n > 500);
check ("LOS all positive", all (stays.los_days > 0));
check ("LOS capped at 60 days", all (stays.los_days <= 60));
check ("LOS right-skewed (mean > median)", ...
       mean (stays.los_days) > median (stays.los_days));
check ("some ICU stays flagged", sum (stays.icu) > 0);

base = load_synthea ("baselines");
check ("baselines load", base.n > 500);
check ("ages are adult", all (base.age >= 16 & base.age <= 105));
check ("heart rates plausible", all (base.hr > 20 & base.hr < 250));
check ("missing vitals flagged with -1", any (base.spo2 < 0));
check ("recorded SpO2 is a percentage", ...
       all (base.spo2(base.spo2 >= 0) > 50 & base.spo2(base.spo2 >= 0) <= 100));
check ("caching returns identical data", ...
       isequal (load_synthea ("stays").los_days, stays.los_days));

% --------------------------------------------------------------- NEWS2 score
section ("NEWS2 scoring");
normal = struct ("rr", 16, "spo2", 98, "sbp", 120, "hr", 70, "temp", 36.8);
check ("healthy adult scores 0", news2_score (normal) == 0);

septic = struct ("rr", 26, "spo2", 89, "sbp", 85, "hr", 125, "temp", 39.4);
check ("septic patient scores high", news2_score (septic) == 13);

check ("RR 21-24 scores 2", ...
       news2_score (setfield (normal, "rr", 22)) == 2);
check ("RR 12-20 scores 0", ...
       news2_score (setfield (normal, "rr", 20)) == 0);
check ("SpO2 94-95 scores 1", ...
       news2_score (setfield (normal, "spo2", 95)) == 1);
check ("SBP <= 90 scores 3", ...
       news2_score (setfield (normal, "sbp", 88)) == 3);
check ("HR 91-110 scores 1", ...
       news2_score (setfield (normal, "hr", 100)) == 1);
check ("temp 38.1-39.0 scores 1", ...
       news2_score (setfield (normal, "temp", 38.5)) == 1);

vec = struct ("rr", [16 26], "spo2", [98 89], "sbp", [120 85], ...
              "hr", [70 125], "temp", [36.8 39.4]);
s = news2_score (vec);
check ("scores elementwise over vectors", numel (s) == 2 && s(1) == 0 && s(2) == 13);

% ------------------------------------------------------------- bed occupancy
section ("bed capacity");
c = sim_census ("admits", 40, "alos", 5, "beds", 220, "surge", 0, "days", 240);
check ("census has one entry per day", numel (c.census) == 240);
check ("census is non-negative", all (c.census >= 0));
check ("warm start avoids an empty ward", c.census(1) > 100);
check ("realized ALOS matches request", abs (c.realized_alos - 5) < 0.35);

% Little's Law: mean census ~= arrivals/day x ALOS. This is the load-bearing
% property of the whole scenario, so hold it to a tight tolerance.
expected = mean (c.admissions) * 5;
check ("Little's Law holds within 8%", ...
       abs (mean (c.census) - expected) / expected < 0.08);

m = analyze_capacity (c);
check ("occupancy matches census/beds", ...
       abs (m.occupancy_pct - 100 * mean (c.census) / 220) < 1e-9);
check ("no overflow when beds are ample", ...
       analyze_capacity (sim_census ("admits", 20, "alos", 3, "beds", 400, ...
                                     "surge", 0)).beddays_over == 0);

% Cutting ALOS must cut the census, and by roughly admits x delta.
lo = sim_census ("admits", 40, "alos", 4, "beds", 220, "surge", 0, "days", 240);
drop = mean (c.census) - mean (lo.census);
check ("shorter ALOS lowers census", drop > 0);
check ("one ALOS day ~= one day of admissions in beds", ...
       abs (drop - mean (c.admissions)) / mean (c.admissions) < 0.15);

check ("surge raises the peak", ...
       max (sim_census ("surge", 40, "days", 180).census) > ...
       max (sim_census ("surge", 0,  "days", 180).census));
check ("same seed reproduces", ...
       isequal (sim_census ("seed", 3).census, sim_census ("seed", 3).census));

% ---------------------------------------------------------------- smoothing
section ("smoothing");
check ("window of 1 is a no-op", isequal (smooth_series ([1 5 2 8], 1), [1 5 2 8]));
check ("constant series is unchanged", ...
       max (abs (smooth_series (3 * ones (1, 20), 5) - 3)) < 1e-12);
check ("smoothing reduces variance", ...
       var (smooth_series (randn (1, 500), 10)) < var (randn (1, 500)));

% Trailing, not centred: a step must not be anticipated before it happens.
step = [zeros(1, 10), ones(1, 10)];
sm = smooth_series (step, 5);
check ("trailing average never sees the future", all (sm(1:10) == 0));
check ("trailing average lags the step", sm(11) < 1 && sm(15) == 1);

% ------------------------------------------------------------- vitals stream
section ("vitals and detection");
v = sim_vitals ("patient", 19);
check ("stream is 24 h at 5 min", numel (v.t) == 288);
check ("baseline comes from Synthea", v.patient >= 1 && v.age >= 16);
check ("no deterioration before onset", ...
       all (v.clean.rr(v.t < v.onset) < v.base.rr + 1.5));
check ("patient deteriorates after onset", v.clean_score(end) > v.clean_score(1) + 5);
check ("SpO2 stays a valid percentage", all (v.raw.spo2 > 0 & v.raw.spo2 <= 100));
check ("patient index wraps", sim_vitals ("patient", 0).patient >= 1);

sm = smooth_series (v.score, 6);
d = detect_deterioration (v.t, sm, "threshold", 4, "persist", 2, "onset", v.onset);
check ("deterioration is detected", d.detected);
check ("recognition is after onset", d.time_to_recognition >= 0);
check ("recognition is within a few hours", d.time_to_recognition < 4);

% The alert-fatigue tradeoff is the point of the scenario: assert it, so a change
% that quietly destroys it fails the build.
lowth  = detect_deterioration (v.t, sm, "threshold", 4, "persist", 2, "onset", v.onset);
highth = detect_deterioration (v.t, sm, "threshold", 7, "persist", 2, "onset", v.onset);
check ("a higher threshold costs recognition time", ...
       highth.time_to_recognition >= lowth.time_to_recognition);
check ("a higher threshold reduces false alerts", ...
       highth.n_false <= lowth.n_false);

slow = smooth_series (v.score, 18);
dslow = detect_deterioration (v.t, slow, "threshold", 4, "persist", 2, "onset", v.onset);
check ("more smoothing delays recognition", ...
       dslow.time_to_recognition >= d.time_to_recognition);

quiet = detect_deterioration (v.t, zeros (1, numel (v.t)), ...
                              "threshold", 4, "persist", 2, "onset", v.onset);
check ("a flat stream raises no alerts", isempty (quiet.alerts));
check ("undetected reports NaN recognition", isnan (quiet.time_to_recognition));

% One sustained breach must raise exactly one alert, not one per reading.
t20 = 1:20;
sustained = [zeros(1, 5), 9 * ones(1, 15)];
one = detect_deterioration (t20, sustained, "threshold", 5, "persist", 2, "onset", 1);
check ("a sustained breach fires once", numel (one.alerts) == 1);

% ------------------------------------------------------------------ theming
section ("theme");
td = oc_theme ("dark");
tl = oc_theme ("light");
check ("dark background is dark", mean (td.bg) < 0.2);
check ("light background is light", mean (tl.bg) > 0.9);
check ("palette is shared", isequal (td.palette, tl.palette));
check ("hex conversion", strcmp (oc_hex ([1 0 0]), "#ff0000"));

% ------------------------------------------------------- headless rendering
section ("headless rendering");
for scenario = {"capacity", "monitoring"}
  r = run_scenario (scenario{1}, struct (), outdir, "dark");
  check (sprintf ("%s renders a figure", scenario{1}), ...
         numel (r.figures) >= 1 && exist (r.figures{1}, "file") == 2);
  check (sprintf ("%s reports metrics", scenario{1}), numel (r.metrics) >= 4);
  check (sprintf ("%s returns a legend", scenario{1}), numel (r.series) >= 3);
  check (sprintf ("%s includes a snippet", scenario{1}), ~isempty (r.snippet));
  check (sprintf ("%s explains every result card", scenario{1}), ...
         all (cellfun (@(m) isfield (m, "help") && ischar (m.help) ...
                            && ~isempty (strtrim (m.help)), r.metrics)));
  if strcmp (scenario{1}, "monitoring")
    check ("displayed detection delay uses minutes, raw output keeps hours", ...
           strcmp (r.metrics{1}.unit, " min") ...
           && abs (r.metrics{1}.value - 60 * r.raw.time_to_recognition_h) < 1e-9);
  end
end

check ("unknown scenario is rejected", threw (@() run_scenario ("nope", struct (), outdir)));

% ----------------------------------------------------- export error handling
section ("export error handling");
global OC_PRINT_FAILURES OC_PRINT_CALLS;
fixture = fullfile (here, "fixtures", "export_failure");
old_formats = getenv ("OC_FORMATS");
addpath (fixture, "-begin");
unwind_protect
  setenv ("OC_FORMATS", "svg");
  terminal_error = '__gnuplot_drawnow__: the gnuplot terminal, "svg", is not available';
  OC_PRINT_FAILURES = {terminal_error};
  OC_PRINT_CALLS = 0;
  if (ispc ())
    files = save_figure (0, outdir, "retry");
    check ("Windows terminal detection retries once", ...
           OC_PRINT_CALLS == 2 && numel (files) == 1);
  else
    check ("non-Windows terminal errors are not retried", ...
           threw (@() save_figure (0, outdir, "retry")) && OC_PRINT_CALLS == 1);
  end

  OC_PRINT_FAILURES = {terminal_error, terminal_error};
  OC_PRINT_CALLS = 0;
  check ("persistent terminal failure is surfaced", ...
         threw (@() save_figure (0, outdir, "persistent")));
  check ("terminal retries are bounded", OC_PRINT_CALLS == 1 + ispc ());

  OC_PRINT_FAILURES = {"permission denied"};
  OC_PRINT_CALLS = 0;
  check ("unrelated export errors are surfaced without retry", ...
         threw (@() save_figure (0, outdir, "unrelated")) && OC_PRINT_CALLS == 1);
unwind_protect_cleanup
  rmpath (fixture);
  setenv ("OC_FORMATS", old_formats);
  clear global OC_PRINT_FAILURES OC_PRINT_CALLS;
end_unwind_protect

% ---------------------------------------------------------------------------

printf ("\n%s\n", repmat ("-", 1, 40));
printf ("%d passed, %d failed\n", PASS, FAIL);
if FAIL > 0
  exit (1);
end

% ---------------------------------------------------------------------------

